# PVHashing

PVHashing computes hashes and extracts disc serials for Provenance, iFly and iCube. The package includes the ROM header normalizers, streaming and synchronous file hashing APIs, and disc-serial registry from [Provenance](https://github.com/Provenance-Emu/Provenance/tree/749e61c082641492e909282625300b79a56cc10c/PVHashing).

```swift
.package(url: "https://github.com/Provenance-Emu/PVHashing.git", from: "1.0.0")
```

Add the `PVHashing` product to your target. Apple builds use the verified XCFramework on a release tag. Branches and Linux use source. Set `PV_BUILD_FROM_SOURCE=1` to build a tagged version from source on Apple platforms. Source builds use CryptoKit on Apple platforms and swift-crypto on Linux. Apple source builds can opt into the legacy Checksum MD5 path with `-DLEGACY_MD5`.

## Nintendo disc metadata

`NintendoDiscHeaderReader.read(url:)` reads the disc ID, maker, region, disc number, revision, platform and printed title from ISO/GCM, RVZ/WIA, WBFS and Dolphin CISO images. GCZ and TGC signatures are available for format reporting. Read file headers on an appropriate background queue, or use the asynchronous disc-serial registry for serials alone.

Format references are Dolphin's [DiscUtils.h](https://github.com/dolphin-emu/dolphin/blob/44f6a703cbf2c49cbb31264126afc28a0debd827/Source/Core/DiscIO/DiscUtils.h), [WIABlob.h](https://github.com/dolphin-emu/dolphin/blob/44f6a703cbf2c49cbb31264126afc28a0debd827/Source/Core/DiscIO/WIABlob.h), [WbfsBlob.cpp](https://github.com/dolphin-emu/dolphin/blob/44f6a703cbf2c49cbb31264126afc28a0debd827/Source/Core/DiscIO/WbfsBlob.cpp) and [CISOBlob.h](https://github.com/dolphin-emu/dolphin/blob/44f6a703cbf2c49cbb31264126afc28a0debd827/Source/Core/DiscIO/CISOBlob.h).

The source and Apple binaries retain the [Provenance license](LICENSE.md). The optional legacy hashing dependency retains its [Checksum license](Sources/PVHashing/ChecksumLicense.txt).
