import Foundation
import PVHashing
import PVLogging
import XCTest

final class PublishedPVHashingTests: XCTestCase {
    func testPackagedHashingAndLogging() async throws {
        VLOG("Running the public PVHashing consumer")
        let payload = Data("abc".utf8)
        let md5 = "900150983cd24fb0d6963f7d28e17f72"
        XCTAssertEqual(payload.md5, md5)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try payload.write(to: url)
        let digest = try await calculateMD5Async(of: url)
        XCTAssertEqual(digest, md5.uppercased())
    }

    func testPublicReaderAndRegistryAgreeOnRVZ() async throws {
        var image = Data(repeating: 0, count: 0x58 + 0x80)
        image.replaceSubrange(0..<4, with: [0x52, 0x56, 0x5A, 0x01])
        image.replaceSubrange(0x58..<0x5E, with: "GALE01".utf8)
        image.replaceSubrange(0x74..<0x78, with: [0xC2, 0x33, 0x9F, 0x3D])

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("rvz")
        defer { try? FileManager.default.removeItem(at: url) }
        try image.write(to: url)

        XCTAssertEqual(NintendoDiscHeaderReader.container(of: image), .rvz)
        let header = try XCTUnwrap(NintendoDiscHeaderReader.read(url: url))
        XCTAssertEqual(header.gameID, "GALE01")
        XCTAssertEqual(header.platform, .gamecube)
        let result = await DiscSerialExtractorRegistry.shared.extractSerial(from: url)
        XCTAssertEqual(result?.serial, header.gameID)
        XCTAssertEqual(result?.systemIdentifierHint, "com.provenance.gamecube")
    }
}
