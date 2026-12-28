import Foundation

/// Resolves host locales without changing global language preferences.
public enum BadgeText {
  private static let catalog: [String: [String: String]] = {
    for owner in [Bundle(for: HMBTransport.self), Bundle.main] {
      if let path = owner.url(forResource: "HypeMuseBadge", withExtension: "bundle"),
        let bundle = Bundle(url: path),
        let url = bundle.url(forResource: "badge", withExtension: "json"),
        let bytes = try? Data(contentsOf: url),
        let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: bytes) {
        return decoded
      }
    }
    return [:]
  }()

  public static func lookup(_ key: String, locale: Locale = .current) -> String {
    let parts = locale.identifier.replacingOccurrences(of: "_", with: "-").lowercased().split(separator: "-")
    var tag = String(parts.first ?? "en")
    if tag == "zh" || tag == "cmn" {
      let traditional = parts.contains("hant") || (!parts.contains("hans") && parts.contains { ["tw", "hk", "mo"].contains($0) })
      tag = traditional ? "zh-Hant" : "zh"
    } else if tag == "en" && parts.contains("gb") {
      tag = "en-GB"
    } else if tag == "in" { tag = "id" }
    return catalog[tag]?[key] ?? catalog["en"]?[key] ?? key
  }

  static func failure(_ error: Error, locale: Locale) -> String {
    let key: String
    switch (error as? BadgeError)?.code ?? "" {
    case "PERMISSION", "UNAUTHORIZED", "PERMISSION_DENIED": key = "denied"
    case "BUSY": key = "busy"
    case "TIMEOUT", "UNCONFIRMED": key = "noAck"
    case "DISCONNECTED", "NOT_CONNECTED": key = "lost"
    case "INVALID_PHOTO", "FORMAT": key = "photo"
    case "BAD_TARGET": key = "invalid"
    default: key = "retry"
    }
    return lookup(key, locale: locale)
  }
}
