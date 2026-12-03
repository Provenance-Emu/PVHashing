//
//  GameCubeDiscSerialPlugin.swift
//  PVHashing
//
//  Extracts disc IDs from Nintendo GameCube and Wii disc images.
//

import Foundation
import PVLogging

/// Extracts the six-character Nintendo disc ID through the shared header reader.
public struct GameCubeDiscSerialPlugin: DiscSerialExtractorPlugin {
    public let supportedExtensions: Set<String> = ["iso", "gcm", "wbfs", "rvz", "wia", "ciso"]
    public let magicByteCount = NintendoDiscHeaderReader.magicByteCount

    public func matchesMagicBytes(_ headerBytes: Data) -> Bool {
        NintendoDiscHeaderReader.matchesSerialMagic(headerBytes)
    }

    public func extractSerial(from url: URL, systemHint: String?) async -> DiscSerialResult? {
        await Task.detached(priority: .utility) { () -> DiscSerialResult? in
            guard let header = NintendoDiscHeaderReader.readSerialHeader(url: url) else {
                VLOG("GameCubeDiscSerialPlugin: no readable Nintendo disc header in \(url.lastPathComponent)")
                return nil
            }
            let hint = header.platform == .wii ? "com.provenance.wii" : "com.provenance.gamecube"
            ILOG("GameCubeDiscSerialPlugin: found disc ID '\(header.gameID)' (\(hint)) in \(url.lastPathComponent)")
            return DiscSerialResult(serial: header.gameID, systemIdentifierHint: hint)
        }.value
    }
}
