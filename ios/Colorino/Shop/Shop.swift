import ContentCatalog
import Foundation
import Observation
import StoreKit

/// A verified store transaction that has not been finished yet. Consumables
/// (name pages) are finished only after their page is saved (ADR 014).
struct StoreTransaction: Sendable {
    let productID: String
    let transactionID: String
    /// The token the purchase was made with; links a name page purchase to its request.
    let token: UUID?
    let finish: @Sendable () async -> Void
}

/// What happened to a purchase the parent started.
enum PurchaseOutcome: Sendable {
    case purchased(StoreTransaction), cancelled, pending, failed
}

/// Something the store reports outside a purchase call.
enum StoreEvent: Sendable {
    /// Entitlements may have changed (a refund, Ask to Buy for a pack, another device).
    case entitlementsChanged
    /// A consumable bought earlier (Ask to Buy approved, or unfinished after a crash).
    case consumable(StoreTransaction)
}

/// The store the shop talks to. StoreKit 2 in the app; an in-memory fake in
/// UI tests (`--fake-store`, DEBUG only).
protocol StoreBackend: Sendable {
    /// Localized prices, by product id. Missing products are left out.
    func displayPrices(for productIDs: [String]) async -> [String: String]
    /// Product ids with a verified, unrevoked entitlement.
    func ownedProductIDs() async -> Set<String>
    /// Buys a product. A purchased transaction is returned unfinished: the
    /// caller delivers what was bought, then calls `finish`.
    func purchase(_ productID: String, token: UUID?) async -> PurchaseOutcome
    /// Asks the store to sync purchases (may show a sign-in). False on failure.
    func restore() async -> Bool
    /// Transactions arriving outside a purchase call, starting with any
    /// unfinished consumables. Non-consumables are finished by the backend.
    func transactionUpdates() -> AsyncStream<StoreEvent>
}

/// StoreKit 2: non-consumable packs verified on the device (ADR 013).
struct StoreKitBackend: StoreBackend {
    func displayPrices(for productIDs: [String]) async -> [String: String] {
        guard let products = try? await Product.products(for: productIDs) else { return [:] }
        return Dictionary(products.map { ($0.id, $0.displayPrice) }, uniquingKeysWith: { first, _ in first })
    }

    func ownedProductIDs() async -> Set<String> {
        var owned = Set<String>()
        for await result in Transaction.currentEntitlements {
            if case let .verified(transaction) = result, transaction.revocationDate == nil {
                owned.insert(transaction.productID)
            }
        }
        return owned
    }

    private static func pending(_ transaction: Transaction) -> StoreTransaction {
        StoreTransaction(
            productID: transaction.productID,
            transactionID: String(transaction.id),
            token: transaction.appAccountToken,
            finish: { await transaction.finish() }
        )
    }

    func purchase(_ productID: String, token: UUID?) async -> PurchaseOutcome {
        do {
            guard let product = try await Product.products(for: [productID]).first else { return .failed }
            var options: Set<Product.PurchaseOption> = []
            if let token { options.insert(.appAccountToken(token)) }
            switch try await product.purchase(options: options) {
            case let .success(.verified(transaction)):
                return .purchased(Self.pending(transaction))
            case .success(.unverified):
                return .failed
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }

    func restore() async -> Bool {
        do {
            try await AppStore.sync()
            return true
        } catch {
            return false
        }
    }

    func transactionUpdates() -> AsyncStream<StoreEvent> {
        AsyncStream { continuation in
            @Sendable func handle(_ result: VerificationResult<Transaction>) async {
                guard case let .verified(transaction) = result else { return }
                if transaction.productType == .consumable {
                    if transaction.revocationDate == nil { continuation.yield(.consumable(Self.pending(transaction))) }
                } else {
                    await transaction.finish()
                    continuation.yield(.entitlementsChanged)
                }
            }
            let task = Task {
                for await result in Transaction.unfinished { await handle(result) }
                for await result in Transaction.updates { await handle(result) }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

#if DEBUG
/// A store that answers at once, for UI tests. Starts with `owned` product ids.
actor FakeStoreBackend: StoreBackend {
    private var owned: Set<String>

    init(owned: Set<String>) {
        self.owned = owned
    }

    func displayPrices(for productIDs: [String]) async -> [String: String] {
        Dictionary(productIDs.map { ($0, "$1.99") }, uniquingKeysWith: { first, _ in first })
    }

    func ownedProductIDs() async -> Set<String> { owned }

    func purchase(_ productID: String, token: UUID?) async -> PurchaseOutcome {
        if !productID.contains(".name.") { owned.insert(productID) }
        return .purchased(StoreTransaction(productID: productID, transactionID: UUID().uuidString, token: token, finish: {}))
    }

    func restore() async -> Bool { true }

    nonisolated func transactionUpdates() -> AsyncStream<StoreEvent> {
        AsyncStream { _ in }
    }
}
#endif

/// The packs this device owns, their prices, and buying and restoring.
/// Ownership comes only from the store's verified entitlements; it is never
/// saved by the app (docs/TECHNICAL_ARCHITECTURE.md §8).
@MainActor
@Observable
final class Shop {
    enum Notice: Equatable {
        case purchased(String), pending, failed, restored, nothingToRestore, restoreFailed
    }

    let catalog: Catalog
    private(set) var ownedPacks: Set<String> = []
    /// Prices by pack id.
    private(set) var prices: [String: String] = [:]
    private(set) var busyPack: String?
    private(set) var restoring = false
    private(set) var loaded = false
    var notice: Notice?

    @ObservationIgnored private let backend: StoreBackend
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var accessCache: (owned: Set<String>, access: [String: PageAccess])?
    /// Delivers a consumable bought outside a purchase call; true when it was
    /// delivered and the transaction may be finished. Set by the app.
    @ObservationIgnored var deliverConsumable: (@MainActor (StoreTransaction) async -> Bool)?

    init(catalog: Catalog, backend: StoreBackend) {
        self.catalog = catalog
        self.backend = backend
    }

    /// Loads ownership and prices, then follows transaction updates.
    func start() async {
        guard updates == nil else { return }
        let stream = backend.transactionUpdates()
        updates = Task { [weak self] in
            for await event in stream {
                switch event {
                case .entitlementsChanged:
                    await self?.refreshOwnership()
                case let .consumable(transaction):
                    if await self?.deliverConsumable?(transaction) == true { await transaction.finish() }
                }
            }
        }
        await refreshOwnership()
        loaded = true
        let byProduct = await backend.displayPrices(for: catalog.packs.map(\.productID))
        var byPack: [String: String] = [:]
        for pack in catalog.packs {
            if let price = byProduct[pack.productID] { byPack[pack.id] = price }
        }
        prices = byPack
    }

    func refreshOwnership() async {
        let products = await backend.ownedProductIDs()
        ownedPacks = Set(products.compactMap { catalog.pack(forProductID: $0)?.id })
    }

    func owns(_ pack: Pack) -> Bool { ownedPacks.contains(pack.id) }

    /// A page's access with the packs owned now.
    func access(of pageID: String) -> PageAccess {
        if let cache = accessCache, cache.owned == ownedPacks { return cache.access[pageID] ?? .free }
        let access = catalog.pageAccess(ownedPacks: ownedPacks)
        accessCache = (ownedPacks, access)
        return access[pageID] ?? .free
    }

    /// Whether every page of the book opens.
    func isUnlocked(_ book: Book) -> Bool {
        guard let pack = book.packID else { return true }
        return ownedPacks.contains(pack)
    }

    /// Call only after the parental gate.
    func buy(_ pack: Pack) async {
        guard busyPack == nil, !owns(pack) else { return }
        busyPack = pack.id
        defer { busyPack = nil }
        switch await backend.purchase(pack.productID, token: nil) {
        case let .purchased(transaction):
            await transaction.finish()
            await refreshOwnership()
            notice = .purchased(pack.id)
        case .pending:
            notice = .pending
        case .failed:
            notice = .failed
        case .cancelled:
            break
        }
    }

    /// Localized prices of other products (name pages), by product id.
    func prices(for productIDs: [String]) async -> [String: String] {
        await backend.displayPrices(for: productIDs)
    }

    /// Buys a consumable and returns it unfinished, so the caller can save
    /// what was bought first. Call only after the parental gate.
    func buyConsumable(_ productID: String, token: UUID) async -> PurchaseOutcome {
        await backend.purchase(productID, token: token)
    }

    /// Call only after the parental gate.
    func restore() async {
        guard !restoring else { return }
        restoring = true
        defer { restoring = false }
        let before = ownedPacks
        guard await backend.restore() else {
            notice = .restoreFailed
            return
        }
        await refreshOwnership()
        notice = ownedPacks.subtracting(before).isEmpty && ownedPacks.isEmpty ? .nothingToRestore : .restored
    }
}
