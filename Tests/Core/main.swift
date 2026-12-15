import Foundation

struct Example: Codable {
    let input: String
    let expected: String
    let mode: String
    let extra: String
    let plain, links, rich: Bool
    let keys, breaks: Int
}

let data = try Data(contentsOf: URL(fileURLWithPath: "Tests/cases.json"))
let examples = try JSONDecoder().decode([Example].self, from: data)
for (index, example) in examples.enumerated() {
    let rules = Rules(plainText: example.plain, lines: LineMode(rawValue: example.mode)!,
                      cleanLinks: example.links, extraKeys: example.extra)
    let result = TextCleaner.clean(example.input, rules: rules, rich: example.rich)
    let repeatResult = TextCleaner.clean(result.text, rules: rules, rich: example.rich && !rules.plainText)
    guard result.text == example.expected, result.removedKeys == example.keys,
          result.removedBreaks == example.breaks, repeatResult.text == result.text,
          result.strippedFormatting == (example.rich && rules.plainText) else {
        fatalError("Case \(index + 1): \(example.input.debugDescription) -> \(result), expected \(example.expected.debugDescription)")
    }
}
print("✓ \(examples.count) core cases, including idempotence")
