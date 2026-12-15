using System;
using System.Windows;
using System.Windows.Interop;
using ClipRinse;

internal static class Program
{
    private static void Check(bool ok, string step)
    {
        if (!ok) throw new Exception("Clipboard check failed: " + step);
    }

    [STAThread]
    private static int Main()
    {
        // This test replaces the Windows clipboard. Never run it on a developer's desktop.
        if (Environment.GetEnvironmentVariable("GITHUB_ACTIONS") != "true"
            || Environment.GetEnvironmentVariable("CLIPRINSE_DISPOSABLE_RUNNER") != "1")
            throw new InvalidOperationException("Requires a disposable GitHub Actions Windows runner.");

        using var source = new HwndSource(new HwndSourceParameters("ClipRinse CI") {
            Width = 1, Height = 1, WindowStyle = 0
        });
        var service = new ClipboardService(source.Handle);
        var rules = new Rules();
        const string input = "https://example.com/?id=42&spm=xx\r\n\r\n\r\n你好";
        const string output = "https://example.com/?id=42\r\n\r\n你好";
        Clipboard.SetText(input);
        service.ResetWatch();
        Check(service.Clean(rules, false, true) == null, "skip existing");
        Clipboard.SetText(input);
        service.Clean(rules, false, true);
        Check(Clipboard.GetText() == output, "clean text");
        Check(service.Clean(rules, false, true) == null && service.CanUndo, "ignore own write");
        service.Undo();
        Check(Clipboard.GetText() == input, "restore");
        Check(service.Clean(rules, false, true) == null, "do not reclean after undo");
        service.Clean(rules, true, true);
        Clipboard.SetText("new");
        Check(!service.CanUndo && service.Undo() != "" && Clipboard.GetText() == "new", "newer copy wins");
        var formatted = new DataObject();
        formatted.SetData(DataFormats.UnicodeText, "Hello");
        formatted.SetData(DataFormats.Rtf, @"{\rtf1\ansi\b Hello}");
        Clipboard.SetDataObject(formatted, true);
        service.Clean(rules, true, true);
        Check(!Clipboard.ContainsText(TextDataFormat.Rtf) && Clipboard.GetText() == "Hello", "strip RTF");
        service.Undo();
        Check(Clipboard.ContainsText(TextDataFormat.Rtf), "restore RTF");
        service.Clean(rules, true, false);
        Check(!service.CanUndo, "no backup");
        var protectedItem = new DataObject();
        protectedItem.SetData(DataFormats.UnicodeText, input);
        protectedItem.SetData("ExcludeClipboardContentFromMonitorProcessing", new System.IO.MemoryStream(new byte[4]));
        Clipboard.SetDataObject(protectedItem, true);
        service.Clean(rules, true, true);
        Check(Clipboard.GetText() == input, "skip protected");
        Clipboard.Clear();
        Console.WriteLine("Windows clipboard checks passed");
        return 0;
    }
}
