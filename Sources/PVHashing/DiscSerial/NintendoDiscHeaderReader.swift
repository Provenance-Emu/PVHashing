import Foundation

/// Console identified by the magic word in a Nintendo optical disc header.
@frozen public enum NintendoDiscPlatform: Equatable, Sendable {
    case gamecube, wii
}

/// Disk image format identified from its signature.
@frozen public enum NintendoDiscContainer: Equatable, Sendable {
    case iso, rvz, wia, wbfs, ciso, gcz, tgc, unknown
}

/// Metadata from the first 128 bytes of a GameCube or Wii disc.
public struct NintendoDiscHeader: Equatable, Sendable {
    public let gameID: String
    public let makerCode: String
    public let discNumber: Int
    public let revision: Int
    public let title: String
    public let platform: NintendoDiscPlatform

    /// The fourth character of a disc ID, such as E for USA or J for Japan.
    public var regionCode: Character? {
        gameID.dropFirst(3).first
    }
}

/// Reads Nintendo disc metadata without opening an emulator core.
public enum NintendoDiscHeaderReader {
    // DiscUtils.h and the container layouts under Dolphin's Source/Core/DiscIO.
    private static let wiiMagic: [UInt8] = [0x5D, 0x1C, 0x9E, 0xA3]
    private static let gameCubeMagic: [UInt8] = [0xC2, 0x33, 0x9F, 0x3D]
    static let magicByteCount = 32
    private static let headerLength = 0x80
    private static let wiaDiscHeaderOffset: UInt64 = 0x48 + 0x10
    private static let cisoDiscHeaderOffset: UInt64 = 0x8000

    /// Identifies a container from its leading bytes. GCZ and TGC signatures
    /// are recognized for format reporting, without extracting their headers.
    public static func container(of data: Data) -> NintendoDiscContainer {
        if let container = wrappedContainer(in: data) { return container }
        return parseDiscHeader(data) == nil ? .unknown : .iso
    }

    /// Reads a disc header from ISO/GCM, RVZ/WIA, WBFS or Dolphin's CISO.
    /// Reads at most 256 bytes and seeks once for containers with embedded headers.
    public static func read(url: URL) -> NintendoDiscHeader? {
        read(url: url, serialOnly: false)
    }

    /// Parses a disc header starting at the first byte of a buffer, including a Data slice.
    public static func parseDiscHeader(_ data: Data) -> NintendoDiscHeader? {
        parseDiscHeader(data, serialOnly: false)
    }

    static func matchesSerialMagic(_ data: Data) -> Bool {
        switch wrappedContainer(in: data) {
        case .rvz, .wia, .wbfs, .ciso: return true
        case .gcz, .tgc: return false
        default: return discPlatform(in: data) != nil
        }
    }

    static func readSerialHeader(url: URL) -> NintendoDiscHeader? {
        read(url: url, serialOnly: true)
    }

    private static func wrappedContainer(in data: Data) -> NintendoDiscContainer? {
        switch Array(data.prefix(4)) {
        case [0x52, 0x56, 0x5A, 0x01]: return .rvz // "RVZ\x01"
        case [0x57, 0x49, 0x41, 0x01]: return .wia // "WIA\x01"
        case [0x57, 0x42, 0x46, 0x53]: return .wbfs // "WBFS"
        case [0x43, 0x49, 0x53, 0x4F]: return .ciso // "CISO"
        case [0x01, 0xC0, 0x0B, 0xB1]: return .gcz
        case [0xAE, 0x0F, 0x38, 0xA2]: return .tgc
        default: return nil
        }
    }

    private static func read(url: URL, serialOnly: Bool) -> NintendoDiscHeader? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        let count = serialOnly ? magicByteCount : headerLength
        guard let prefix = try? handle.read(upToCount: count) else { return nil }

        let offset: UInt64
        switch wrappedContainer(in: prefix) {
        case .rvz, .wia:
            // WIAHeader1 occupies 0x48 bytes. The raw disc header follows the
            // four 32-bit fields at the start of WIAHeader2.
            offset = wiaDiscHeaderOffset
        case .wbfs:
            // WBFS slot zero starts one host sector after the outer header.
            guard prefix.count > 8, (6...20).contains(prefix[8]) else { return nil }
            offset = 1 << prefix[8]
        case .ciso:
            // Dolphin CISO's block map starts at byte 8. Virtual block zero must be present.
            guard prefix.count > 8, prefix[8] == 1 else { return nil }
            offset = cisoDiscHeaderOffset
        case .gcz, .tgc:
            return nil
        default:
            return parseDiscHeader(prefix, serialOnly: serialOnly)
        }

        guard (try? handle.seek(toOffset: offset)) != nil,
              let header = try? handle.read(upToCount: count) else { return nil }
        return parseDiscHeader(header, serialOnly: serialOnly)
    }

    private static func parseDiscHeader(_ data: Data, serialOnly: Bool) -> NintendoDiscHeader? {
        guard data.count >= (serialOnly ? magicByteCount : headerLength),
              let platform = discPlatform(in: data) else { return nil }

        // The legacy serial importer also accepts lowercase homebrew IDs.
        let idBytes = data.prefix(6)
        let validID = idBytes.allSatisfy { byte in
            (0x30...0x39).contains(byte) || (0x41...0x5A).contains(byte) || (serialOnly && (0x61...0x7A).contains(byte))
        }
        guard validID, let gameID = String(bytes: idBytes, encoding: .ascii) else { return nil }

        let fields = data.dropFirst(6)
        let titleBytes = data.dropFirst(magicByteCount).prefix(headerLength - magicByteCount)
            .prefix { $0 != 0 }
            .filter { (0x20...0x7E).contains($0) }
        return NintendoDiscHeader(
            gameID: gameID,
            makerCode: String(gameID.suffix(2)),
            discNumber: Int(fields[fields.startIndex]),
            revision: Int(fields[fields.startIndex + 1]),
            title: (String(bytes: titleBytes, encoding: .ascii) ?? "").trimmingCharacters(in: .whitespaces),
            platform: platform
        )
    }

    private static func discPlatform(in data: Data) -> NintendoDiscPlatform? {
        guard data.count >= magicByteCount else { return nil }
        if data.dropFirst(0x18).prefix(4).elementsEqual(wiiMagic) { return .wii }
        if data.dropFirst(0x1C).prefix(4).elementsEqual(gameCubeMagic) { return .gamecube }
        return nil
    }
}
