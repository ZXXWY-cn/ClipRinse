using System;
using System.IO;
using System.Text.Json;
using ClipRinse;

var path = Path.Combine(AppContext.BaseDirectory, "cases.json");
var cases = JsonSerializer.Deserialize<Example[]>(File.ReadAllText(path),
    new JsonSerializerOptions { PropertyNameCaseInsensitive = true })!;
int n = 0;
foreach (var sample in cases) {
    n++;
    var rules = new Rules(sample.Plain, sample.Mode, sample.Links, sample.Extra);
    var actual = Cleaner.Clean(sample.Input, rules, sample.Rich);
    var again = Cleaner.Clean(actual.Text, rules, sample.Rich && !sample.Plain);
    if (actual.Text != sample.Expected || actual.Keys != sample.Keys || actual.Breaks != sample.Breaks
        || actual.Format != (sample.Rich && sample.Plain) || again.Text != actual.Text)
        throw new Exception($"Case {n} failed: got {actual}, expected {sample.Expected}");
}
Console.WriteLine($"Passed {n} shared cases, including idempotence.");

record Example(string Input, string Expected, bool Plain, string Mode, bool Links, string Extra,
               bool Rich, int Breaks, int Keys);
