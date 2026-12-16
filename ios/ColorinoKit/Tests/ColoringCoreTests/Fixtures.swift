import Foundation
import ColoringCore

/// Locates the shared fixtures in the repository's spec/ folder, so every
/// platform tests against the very same files.
enum Fixtures {
    static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // ColoringCoreTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func url(_ path: String) -> URL {
        repoRoot.appendingPathComponent("spec/fixtures").appendingPathComponent(path)
    }

    static func data(_ path: String) throws -> Data {
        try Data(contentsOf: url(path))
    }

    static func json(_ path: String) throws -> JSONValue {
        try JSONValue.parse(data(path))
    }
}

/// Deterministic random numbers for replay tests.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
