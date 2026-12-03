import Foundation
import XCTest
@testable import PVHashing

final class NintendoDiscHeaderReaderTests: XCTestCase {
    func testReadsMetadataFromASlicedGameCubeHeader() throws {
        let disc = header("GALE01", platform: .gamecube)
        let prefixed = Data([1, 2, 3]) + disc
        let slice = prefixed.dropFirst(3)
        XCTAssertEqual(NintendoDiscHeaderReader.container(of: slice), .iso)
        XCTAssertTrue(GameCubeDiscSerialPlugin().matchesMagicBytes(slice))

        let result = try XCTUnwrap(NintendoDiscHeaderReader.parseDiscHeader(slice))
        XCTAssertEqual(result.gameID, "GALE01")
        XCTAssertEqual(result.makerCode, "01")
        XCTAssertEqual(result.regionCode, "E")
        XCTAssertEqual(result.discNumber, 1)
        XCTAssertEqual(result.revision, 2)
        XCTAssertEqual(result.title, "Example Disc")
        XCTAssertEqual(result.platform, .gamecube)
    }

    func testClassifiesISOFromIts32ByteMagicPrefix() {
        let prefix = header("GALE01", platform: .gamecube).prefix(32)
        XCTAssertEqual(NintendoDiscHeaderReader.container(of: prefix), .iso)
        XCTAssertNil(NintendoDiscHeaderReader.parseDiscHeader(prefix))
    }

    func testRVZAndWIAReadTheEmbeddedHeaderAfterTheChunkSize() async throws {
        let rvz = wrapped([0x52, 0x56, 0x5A, 0x01], offset: 0x58, disc: header("GALE01", platform: .gamecube))
        let wia = wrapped([0x57, 0x49, 0x41, 0x01], offset: 0x58, disc: header("RMCP01", platform: .wii))

        try await verifyEmbeddedHeader(rvz, ext: "rvz", id: "GALE01", platform: .gamecube)
        try await verifyEmbeddedHeader(wia, ext: "wia", id: "RMCP01", platform: .wii)
    }

    private func verifyEmbeddedHeader(
        _ fixture: Data,
        ext: String,
        id: String,
        platform: NintendoDiscPlatform
    ) async throws {
        var image = fixture
        image.replaceSubrange(0x54..<0x58, with: [0x00, 0x20, 0x00, 0x00])
        let url = try write(image, ext: ext)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try XCTUnwrap(NintendoDiscHeaderReader.read(url: url))
        XCTAssertEqual(result.gameID, id)
        XCTAssertEqual(result.platform, platform)
        let registry = await DiscSerialExtractorRegistry.shared.extractSerial(from: url)
        XCTAssertEqual(registry?.serial, id)
        let expectedHint = platform == .wii ? "com.provenance.wii" : "com.provenance.gamecube"
        XCTAssertEqual(registry?.systemIdentifierHint, expectedHint)
    }

    func testWBFSSectorShiftControlsTheFirstDiscOffset() throws {
        let disc = header("RMCE01", platform: .wii)
        for shift in [9, 12, 17] {
            var image = wrapped(Array("WBFS".utf8), offset: 1 << shift, disc: disc)
            image[8] = UInt8(shift)
            image[9] = 21
            image[12] = 1
            if shift != 9 {
                image.replaceSubrange(512..<(512 + 0x80), with: header("WRNG01", platform: .wii))
            }
            let url = try write(image, ext: "wbfs")
            defer { try? FileManager.default.removeItem(at: url) }
            XCTAssertEqual(NintendoDiscHeaderReader.read(url: url)?.gameID, "RMCE01")
        }
    }

    func testCISORequiresMappedFirstBlock() async throws {
        var image = wrapped(Array("CISO".utf8), offset: 0x8000, disc: header("GALE01", platform: .gamecube))
        image.replaceSubrange(4..<8, with: [0x00, 0x00, 0x20, 0x00])
        image[8] = 1
        let url = try write(image, ext: "ciso")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertEqual(NintendoDiscHeaderReader.container(of: image), .ciso)
        XCTAssertEqual(NintendoDiscHeaderReader.read(url: url)?.gameID, "GALE01")
        let serial = await DiscSerialExtractorRegistry.shared.extractSerial(from: url)
        XCTAssertEqual(serial?.serial, "GALE01")

        image[8] = 0
        try image.write(to: url)
        XCTAssertNil(NintendoDiscHeaderReader.read(url: url))
        let absent = await DiscSerialExtractorRegistry.shared.extractSerial(from: url)
        XCTAssertNil(absent)
    }

    func testRejectsFormerWrongMagicTruncatedHeadersAndInvalidWBFSShift() throws {
        var wrongMagic = header("GALE01", platform: .gamecube)
        wrongMagic.replaceSubrange(0x1C..<0x20, with: [0xC2, 0x33, 0x6F, 0xA5])
        XCTAssertNil(NintendoDiscHeaderReader.parseDiscHeader(wrongMagic))
        XCTAssertFalse(GameCubeDiscSerialPlugin().matchesMagicBytes(wrongMagic))

        let disc = header("GALE01", platform: .gamecube)
        XCTAssertNil(NintendoDiscHeaderReader.parseDiscHeader(disc.prefix(0x7F)))
        XCTAssertNil(NintendoDiscHeaderReader.parseDiscHeader(header("GA!E01", platform: .gamecube)))

        let wrongOffset = wrapped([0x52, 0x56, 0x5A, 0x01], offset: 0x54, disc: disc)
        var badShift = wrapped(Array("WBFS".utf8), offset: 512, disc: disc)
        badShift[8] = 255
        for (bytes, ext) in [(wrongOffset, "rvz"), (badShift, "wbfs")] {
            let url = try write(bytes, ext: ext)
            defer { try? FileManager.default.removeItem(at: url) }
            XCTAssertNil(NintendoDiscHeaderReader.read(url: url))
        }
    }

    func testLegacySerialAcceptsLowercaseMinimalHeader() async throws {
        let disc = header("home01", platform: .gamecube).prefix(32)
        let url = try write(disc, ext: "gcm")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertNil(NintendoDiscHeaderReader.read(url: url))
        let result = await GameCubeDiscSerialPlugin().extractSerial(from: url, systemHint: nil)
        XCTAssertEqual(result?.serial, "home01")
    }

    func testGCZAndTGCAreRecognizedBySignature() {
        XCTAssertEqual(NintendoDiscHeaderReader.container(of: Data([0x01, 0xC0, 0x0B, 0xB1])), .gcz)
        XCTAssertEqual(NintendoDiscHeaderReader.container(of: Data([0xAE, 0x0F, 0x38, 0xA2])), .tgc)
    }

    private func header(_ id: String, platform: NintendoDiscPlatform) -> Data {
        var data = Data(repeating: 0, count: 0x80)
        data.replaceSubrange(0..<6, with: id.utf8)
        data[6] = 1
        data[7] = 2
        switch platform {
        case .wii: data.replaceSubrange(0x18..<0x1C, with: [0x5D, 0x1C, 0x9E, 0xA3])
        case .gamecube: data.replaceSubrange(0x1C..<0x20, with: [0xC2, 0x33, 0x9F, 0x3D])
        }
        let title = Array(" Example Disc ".utf8)
        data.replaceSubrange(0x20..<(0x20 + title.count), with: title)
        return data
    }

    private func wrapped(_ signature: [UInt8], offset: Int, disc: Data) -> Data {
        var data = Data(repeating: 0, count: offset)
        data.replaceSubrange(0..<4, with: signature)
        data.append(disc)
        return data
    }

    private func write(_ data: Data, ext: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(ext)
        try data.write(to: url)
        return url
    }
}
