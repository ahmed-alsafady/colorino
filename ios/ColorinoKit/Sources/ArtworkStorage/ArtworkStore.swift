import ColoringCore
import Foundation

/// The single writer for saved artwork (spec/artwork-format-v1.md §5–6).
/// Each artwork lives in `<root>/<artwork_id>/artwork.json`, with the last
/// good copy beside it as `artwork.prev.json`. An actor, so reads and writes
/// never overlap and never run on the main thread.
public actor ArtworkStore {
    public static let fileName = "artwork.json"
    public static let backupName = "artwork.prev.json"

    public enum LoadError: Error, Equatable, Sendable {
        /// Saved by a newer app: never open or overwrite it.
        case newerSchema(Int)
        /// Neither the file nor its backup could be read. Both stay on disk for diagnosis.
        case unreadable(primary: String, backup: String)
    }

    public enum SaveError: Error, Equatable, Sendable {
        case newerSchemaOnDisk(Int)
        case writeFailed(String)
    }

    public struct Loaded: Equatable, Sendable {
        public let artwork: Artwork
        /// True when artwork.json was damaged and the backup was used.
        public let fromBackup: Bool
    }

    public let root: URL
    private let fileManager = FileManager.default

    public init(root: URL) {
        self.root = root
    }

    /// `Application Support/Artworks`, created on first use.
    public static func defaultRoot() throws -> URL {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return support.appendingPathComponent("Artworks", isDirectory: true)
    }

    func folder(_ artworkID: String) -> URL { root.appendingPathComponent(artworkID, isDirectory: true) }

    /// Artwork ids found on disk (Milestone 01 lists artworks by scanning).
    public func artworkIDs() -> [String] {
        let entries = (try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return entries
            .filter { fileManager.fileExists(atPath: $0.appendingPathComponent(Self.fileName).path)
                || fileManager.fileExists(atPath: $0.appendingPathComponent(Self.backupName).path) }
            .map(\.lastPathComponent)
            .sorted()
    }

    /// Reads an artwork, falling back to the backup when artwork.json is damaged.
    public func load(_ artworkID: String) throws(LoadError) -> Loaded? {
        let dir = folder(artworkID)
        let primary = read(dir.appendingPathComponent(Self.fileName))
        switch primary {
        case let .success(artwork):
            return Loaded(artwork: artwork, fromBackup: false)
        case let .failure(.newerSchema(version)):
            throw .newerSchema(version)
        case let .failure(primaryError):
            switch read(dir.appendingPathComponent(Self.backupName)) {
            case let .success(artwork):
                return Loaded(artwork: artwork, fromBackup: true)
            case let .failure(.newerSchema(version)):
                throw .newerSchema(version)
            case let .failure(backupError):
                if case .missing = primaryError, case .missing = backupError { return nil }
                throw .unreadable(primary: String(describing: primaryError), backup: String(describing: backupError))
            }
        }
    }

    /// The most recently updated artwork for an illustration, if any.
    public func latest(for illustrationID: String) -> Loaded? {
        var best: Loaded?
        for id in artworkIDs() {
            guard let loaded = try? load(id), loaded.artwork.illustrationID == illustrationID else { continue }
            if best == nil || loaded.artwork.updatedAt > best!.artwork.updatedAt { best = loaded }
        }
        return best
    }

    /// Deletes every saved artwork of an illustration (a drawing the child
    /// removed). Folders that can't be read are left alone.
    public func deleteAll(for illustrationID: String) throws {
        for id in artworkIDs() {
            guard let loaded = try? load(id), loaded.artwork.illustrationID == illustrationID else { continue }
            try fileManager.removeItem(at: folder(id))
        }
    }

    /// Saves atomically. A readable current file first becomes the backup,
    /// so artwork.prev.json is always the last good copy.
    public func save(_ artwork: Artwork) throws(SaveError) {
        let dir = folder(artwork.artworkID)
        let file = dir.appendingPathComponent(Self.fileName)
        let backup = dir.appendingPathComponent(Self.backupName)
        let data: Data
        do {
            try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            data = try ArtworkCodec.encode(artwork)
        } catch {
            throw .writeFailed(String(describing: error))
        }
        switch read(file) {
        case let .failure(.newerSchema(version)):
            throw .newerSchemaOnDisk(version)
        case .success:
            do {
                if fileManager.fileExists(atPath: backup.path) { try fileManager.removeItem(at: backup) }
                try fileManager.copyItem(at: file, to: backup)
            } catch {
                throw .writeFailed("backup: \(error)")
            }
        case .failure:
            break // nothing good to keep: leave the old backup alone
        }
        do {
            try data.write(to: file, options: .atomic)
        } catch {
            throw .writeFailed(String(describing: error))
        }
    }

    enum ReadFailure: Error, CustomStringConvertible {
        case missing
        case unreadable
        case newerSchema(Int)
        case invalid([ArtworkIssue])

        var description: String {
            switch self {
            case .missing: "missing"
            case .unreadable: "not readable JSON"
            case let .newerSchema(v): "schema_version \(v)"
            case let .invalid(issues): issues.map(\.description).joined(separator: "; ")
            }
        }
    }

    func read(_ url: URL) -> Result<Artwork, ReadFailure> {
        guard let data = try? Data(contentsOf: url) else { return .failure(.missing) }
        do throws(ArtworkReadError) {
            return .success(try ArtworkCodec.decode(data))
        } catch {
            switch error {
            case .unreadable: return .failure(.unreadable)
            case let .newerSchema(v): return .failure(.newerSchema(v))
            case let .invalid(issues): return .failure(.invalid(issues))
            }
        }
    }
}
