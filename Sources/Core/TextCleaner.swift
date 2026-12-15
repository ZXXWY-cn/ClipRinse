import Foundation

enum LineMode: String, CaseIterable {
    case off, compact, tight, single
}

struct Rules: Equatable {
    var plainText = true
    var lines = LineMode.compact
    var cleanLinks = true
    var extraKeys = ""

    var enabled: Bool { plainText || lines != .off || cleanLinks }
}

struct CleanResult {
    var text: String
    var removedBreaks = 0
    var removedKeys = 0
    var strippedFormatting = false

    var changed: Bool { strippedFormatting || removedBreaks != 0 || removedKeys != 0 }
}

enum TextCleaner {
    static func clean(_ input: String, rules: Rules = Rules(), rich: Bool = false) -> CleanResult {
        var result = CleanResult(text: input)
        // A plain-text substitution would destroy or desynchronize the other representations.
        guard !rich || rules.plainText else { return result }
        result.strippedFormatting = rich
        if rules.cleanLinks, input.contains("?") {
            let filter = LinkFilter(extraKeys: rules.extraKeys)
            result.text = filter.clean(input, removed: &result.removedKeys)
        }
        if rules.lines != .off, result.text.rangeOfCharacter(from: .newlines) != nil {
            result.text = normalize(result.text, mode: rules.lines, removed: &result.removedBreaks)
        }
        return result
    }

    private static func normalize(_ input: String, mode: LineMode, removed: inout Int) -> String {
        // Swift treats CRLF as one Character. Retain the separators on surviving lines.
        var output = ""
        var separators: [Character] = []
        var start = input.startIndex
        var breaks = 0
        var kept = 0

        func appendLine(_ line: Substring) {
            guard !line.allSatisfy(\.isWhitespace) else { return }
            if mode == .single {
                let part = line.trimmingCharacters(in: .whitespaces)
                if let end = output.last, let first = part.first,
                   needsSpace(end, first) { output += " " }
                output += part
            } else {
                if !output.isEmpty {
                    for separator in separators {
                        output.append(separator)
                        kept += 1
                    }
                }
                output.append(contentsOf: line)
            }
            separators.removeAll(keepingCapacity: true)
        }

        for i in input.indices where input[i].isNewline {
            appendLine(input[start..<i])
            breaks += 1
            if separators.count < (mode == .compact ? 2 : 1) { separators.append(input[i]) }
            start = input.index(after: i)
        }
        appendLine(input[start...])
        guard !output.isEmpty else { return input }
        removed = breaks - kept
        // Ignore a whitespace-only difference if the number of line breaks didn't change.
        return removed == 0 ? input : output
    }

    private static func needsSpace(_ a: Character, _ b: Character) -> Bool {
        if "，。；、！？：…）】》」』,.!?;:)]".contains(b) || "（【《「『([".contains(a) {
            return false
        }
        func isCJK(_ c: Character) -> Bool {
            guard let v = c.unicodeScalars.first?.value else { return false }
            return (0x3000...0x30ff).contains(v) || (0x3400...0x9fff).contains(v)
                || (0xff00...0xffef).contains(v) || (0x20000...0x323af).contains(v)
        }
        return !(isCJK(a) && isCJK(b))
    }
}
