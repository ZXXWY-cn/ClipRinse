using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace ClipRinse;

internal record Rules(bool Plain = true, string Mode = "compact", bool Links = true, string Extra = "")
{
    public bool Enabled => Plain || Mode != "off" || Links;
}

internal record Result(string Text, int Breaks, int Keys, bool Format)
{
    public bool Changed => Format || Keys != 0 || Breaks != 0;
    public string Summary {
        get {
            var parts = new List<string>();
            if (Format) parts.Add("已转为纯文本");
            if (Breaks != 0) parts.Add($"移除 {Breaks} 个换行");
            if (Keys != 0) parts.Add($"移除 {Keys} 个追踪参数");
            return Changed ? string.Join("、", parts) : "无需调整文本";
        }
    }
}

internal static class Cleaner
{
    private static readonly HashSet<string> Tracking = new(StringComparer.OrdinalIgnoreCase) {
        "spm", "spm_id_from", "vd_source", "fbclid", "gclid", "dclid", "msclkid",
        "gbraid", "wbraid", "ttclid", "twclid", "yclid", "igshid", "mc_cid", "mc_eid",
        "_ga", "_gl", "srsltid", "li_fat_id", "mkt_tok", "epik"
    };
    private static readonly HashSet<string> Signatures = new(StringComparer.OrdinalIgnoreCase) {
        "signature", "sig", "sign", "x-amz-signature", "x-goog-signature", "oauth_signature",
        "x-oss-signature", "w_rid", "x-signature", "x-bce-signature", "hmac"
    };
    private static readonly Regex Urls = new(
        """(?<![a-z0-9_+.-])(?:https?://|www\.)(?:(?![,;|](?:https?://|www\.))[^\s<>"\x60“”‘’「」『』【】《》，。；！？：、…|])+""",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, TimeSpan.FromSeconds(1));
    private static readonly Regex Newlines = new(@"\r\n|[\r\n\v\f\u0085\u2028\u2029]");

    public static Result Clean(string text, Rules rules, bool rich = false)
    {
        if (rich && !rules.Plain) return new(text, 0, 0, false);
        int keys = 0, breaks = 0;
        if (rules.Links && text.Contains('?')) {
            var extra = new HashSet<string>(Regex.Split(rules.Extra, @"[\s,，;；]+")
                .Where(key => key.Length != 0), StringComparer.OrdinalIgnoreCase);
            try {
                text = Urls.Replace(text, match => Filter(match.Value, extra, ref keys));
            } catch (RegexMatchTimeoutException) { keys = 0; }
        }
        if (rules.Mode != "off" && Newlines.IsMatch(text)) {
            var output = new StringBuilder();
            var pending = new List<string>(2);
            int start = 0;
            foreach (Match match in Newlines.Matches(text)) {
                Append(text[start..match.Index], rules.Mode, pending, output, ref breaks);
                if (pending.Count < (rules.Mode == "compact" ? 2 : 1)) pending.Add(match.Value);
                breaks++;
                start = match.Index + match.Length;
            }
            Append(text[start..], rules.Mode, pending, output, ref breaks);
            if (output.Length == 0) breaks = 0;
            if (breaks > 0) text = output.ToString();
        }
        return new(text, breaks, keys, rich);
    }

    private static void Append(string line, string mode, List<string> pending, StringBuilder output, ref int breaks)
    {
        if (string.IsNullOrWhiteSpace(line)) return;
        if (mode == "single") {
            line = line.Trim();
            if (output.Length != 0 && NeedsSpace(output[^1], line[0])) output.Append(' ');
        } else if (output.Length != 0) {
            foreach (string separator in pending) output.Append(separator);
            breaks -= pending.Count;
        }
        pending.Clear();
        output.Append(line);
    }

    private static bool Cjk(char c) => c is >= '\u3000' and <= '\u30ff' or >= '\u3400' and <= '\u9fff'
        or >= '\uff00' and <= '\uffef';

    private static bool NeedsSpace(char a, char b) => !"，。；、！？：…）】》」』,.!?;:)]".Contains(b)
        && !"（【《「『([".Contains(a) && !(Cjk(a) && Cjk(b));

    private static string Filter(string token, HashSet<string> extra, ref int keys)
    {
        int q = token.IndexOf('?');
        int start = token.StartsWith("www.", StringComparison.OrdinalIgnoreCase) ? 4 :
            token.StartsWith("https:", StringComparison.OrdinalIgnoreCase) ? 8 : 7;
        if (q <= start || token[start] is '/' or ':' || token[..q].Contains('#')) return token;
        int end = token.Length;
        var balance = new int[3];
        foreach (char ch in token) {
            int open = "([{".IndexOf(ch), close = ")]}".IndexOf(ch);
            if (open >= 0) balance[open]++;
            if (close >= 0) balance[close]--;
        }
        while (end > q + 1) {
            char c = token[end - 1];
            if ((c is '*' or '~') && end > q + 2 && token[end - 2] == c) { end -= 2; continue; }
            int close = ")]}".IndexOf(c);
            if (close >= 0 && balance[close] < 0) balance[close]++;
            else if (!".,;:!?'’".Contains(c)) break;
            end--;
        }
        int hash = token.IndexOf('#', q + 1, end - q - 1);
        if (hash >= 0) end = hash;
        int count = 0;
        var kept = new List<string>();
        bool first = true;
        foreach (var raw in token[(q + 1)..end].Split('&')) {
            var field = !first && raw.StartsWith("amp;", StringComparison.Ordinal) ? raw[4..] : raw;
            first = false;
            string name = Uri.UnescapeDataString(field.Split('=', 2)[0]);
            if (Signatures.Contains(name)) return token;
            if (name.StartsWith("utm_", StringComparison.OrdinalIgnoreCase) || Tracking.Contains(name)
                || extra.Contains(name)) count++;
            else if (field.Length != 0) kept.Add(kept.Count == 0 ? field : raw);
        }
        if (count == 0) return token;
        keys += count;
        return token[..q] + (kept.Count == 0 ? "" : "?" + string.Join('&', kept)) + token[end..];
    }
}
