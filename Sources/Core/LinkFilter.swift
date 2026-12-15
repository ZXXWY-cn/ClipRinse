import Foundation

struct LinkFilter {
    static let keys: Set<String> = [
        "spm", "spm_id_from", "vd_source", "fbclid", "gclid", "dclid", "msclkid",
        "gbraid", "wbraid", "ttclid", "twclid", "yclid", "igshid", "mc_cid", "mc_eid",
        "_ga", "_gl", "srsltid", "li_fat_id", "mkt_tok", "epik"
    ]
    private static let signatures: Set<String> = [
        "signature", "sig", "sign", "x-amz-signature", "x-goog-signature", "oauth_signature",
        "x-oss-signature", "w_rid", "x-signature", "x-bce-signature", "hmac"
    ]
    private static let links = try! NSRegularExpression(
        pattern: #"(?i)(?<![a-z0-9_+.-])(?:https?://|www\.)(?:(?![,;|](?:https?://|www\.))[^\s<>"\x60“”‘’「」『』【】《》，。；！？：、…|])+"#
    )

    private let keys: Set<String>

    init(extraKeys: String = "") {
        let extra = extraKeys.lowercased().split { $0.isWhitespace || ",，;；".contains($0) }
        keys = Self.keys.union(extra.map(String.init))
    }

    func clean(_ text: String, removed: inout Int) -> String {
        let source = text as NSString
        let matches = Self.links.matches(in: text, range: NSRange(location: 0, length: source.length))
        var output = ""
        var position = 0
        for match in matches {
            let token = source.substring(with: match.range)
            guard let filtered = filter(token, removed: &removed) else { continue }
            output += source.substring(with: NSRange(location: position, length: match.range.location - position))
            output += filtered
            position = NSMaxRange(match.range)
        }
        if position == 0 { return text }
        output += source.substring(from: position)
        return output
    }

    private func filter(_ token: String, removed: inout Int) -> String? {
        guard let q = token.firstIndex(of: "?") else { return nil }
        let base = token[..<q]
        guard !base.contains("#") else { return nil }
        let address: Substring
        if let scheme = base.range(of: "://") {
            address = base[scheme.upperBound...]
        } else {
            address = base.dropFirst(4) // www.
        }
        guard !address.isEmpty, address.first != "/", address.first != ":" else { return nil }

        // Do not swallow sentence punctuation or an enclosing Markdown delimiter.
        var end = token.endIndex
        var balance: [Character: Int] = [")": 0, "]": 0, "}": 0]
        for char in token {
            switch char {
            case "(": balance[")", default: 0] += 1
            case "[": balance["]", default: 0] += 1
            case "{": balance["}", default: 0] += 1
            case ")", "]", "}": balance[char, default: 0] -= 1
            default: break
            }
        }
        let queryStart = token.index(after: q)
        while end > queryStart {
            let prev = token.index(before: end)
            let c = token[prev]
            if (c == "*" || c == "~"), prev > queryStart, token[token.index(before: prev)] == c {
                end = token.index(before: prev)
                continue
            }
            if (balance[c] ?? 0) < 0 {
                balance[c, default: 0] += 1
            } else if !".,;:!?'\u{2019}".contains(c) {
                break
            }
            end = prev
        }
        let rest = token[queryStart..<end]
        let fragment = rest.firstIndex(of: "#") ?? end
        let query = rest[..<fragment]
        // Keep raw values and ordering. URLComponents.queryItems can re-encode signed bytes.
        var kept: [Substring] = []
        var discarded = 0
        for (index, raw) in query.split(separator: "&", omittingEmptySubsequences: false).enumerated() {
            // Text copied out of HTML source may use &amp; instead of &.
            let field = index > 0 && raw.hasPrefix("amp;") ? raw.dropFirst(4) : raw
            let key = String(field.prefix { $0 != "=" })
            let name = (key.removingPercentEncoding ?? key).lowercased()
            if Self.signatures.contains(name) { return nil }
            if name.hasPrefix("utm_") || keys.contains(name) {
                discarded += 1
            } else if !field.isEmpty {
                kept.append(kept.isEmpty ? field : raw)
            }
        }
        guard discarded > 0 else { return nil }
        removed += discarded
        let newQuery = kept.isEmpty ? "" : "?" + kept.joined(separator: "&")
        return String(base) + newQuery + String(token[fragment...])
    }
}
