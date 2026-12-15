import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("cliprinse: " + message + "\n").utf8))
    exit(2)
}

var rules = Rules()
var options = CommandLine.arguments.dropFirst().makeIterator()
while let option = options.next() {
    switch option {
    case "--lines":
        guard let value = options.next(), let mode = LineMode(rawValue: value) else {
            fail("expected --lines off|compact|tight|single")
        }
        rules.lines = mode
    case "--keep-links":
        rules.cleanLinks = false
    case "--remove":
        guard let keys = options.next() else { fail("expected --remove key1,key2") }
        rules.extraKeys += " " + keys
    case "-h", "--help":
        print("""
        Usage: cliprinse [--lines off|compact|tight|single] [--keep-links] [--remove key1,key2]
        Read UTF-8 text from stdin and write cleaned text to stdout. Default: compact.
        """)
        exit(0)
    default: fail("unknown option: \(option)")
    }
}
let data = FileHandle.standardInput.readDataToEndOfFile()
guard let input = String(data: data, encoding: .utf8) else { fail("input must be UTF-8") }
FileHandle.standardOutput.write(Data(TextCleaner.clean(input, rules: rules).text.utf8))
