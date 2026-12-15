// Verify both signatures against the app's public key, independently of the
// signing tool and local credentials. Also works on freshly downloaded assets.
import CryptoKit
import Foundation

func fail(_ reason: String) -> Never {
    fputs("Release verification failed: \(reason)\n", stderr)
    exit(1)
}

guard CommandLine.arguments.count == 3 else { fail("expected ZIP and appcast paths") }
let archive = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let feed = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
let infoData = try Data(contentsOf: URL(fileURLWithPath: "Resources/Info.plist"))
guard let info = try PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any],
      let publicKey = Data(base64Encoded: info["SUPublicEDKey"] as? String ?? ""),
      let marker = feed.range(of: Data("<!-- sparkle-signatures:".utf8), options: .backwards) else { fail("missing signature or key") }
let key = try Curve25519.Signing.PublicKey(rawRepresentation: publicKey)
let footer = String(decoding: feed[marker.upperBound...], as: UTF8.self).split(separator: "\n")
guard footer.count == 3, footer[0].hasPrefix("edSignature: "), footer[1] == "length: \(marker.lowerBound)", footer[2] == "-->",
      let signature = Data(base64Encoded: String(footer[0].dropFirst("edSignature: ".count))),
      key.isValidSignature(signature, for: feed[..<marker.lowerBound]) else { fail("invalid appcast signature") }
let doc = try XMLDocument(data: feed, options: .nodeLoadExternalEntitiesNever)
guard let channel = doc.rootElement()?.elements(forName: "channel").first,
      channel.elements(forName: "sparkle:bundleIdentifier").first?.stringValue == info["CFBundleIdentifier"] as? String,
      let item = channel.elements(forName: "item").first,
      item.elements(forName: "sparkle:version").first?.stringValue == info["CFBundleVersion"] as? String,
      let file = item.elements(forName: "enclosure").first,
      file.attribute(forName: "length")?.stringValue == String(archive.count),
      let signed = Data(base64Encoded: file.attribute(forName: "sparkle:edSignature")?.stringValue ?? ""),
      key.isValidSignature(signed, for: archive) else { fail("wrong release or invalid archive signature") }
print("Appcast and update archive verified against SUPublicEDKey")
