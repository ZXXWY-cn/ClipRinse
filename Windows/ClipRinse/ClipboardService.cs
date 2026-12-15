using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace ClipRinse;

// Keep the clipboard open from the version check through the write. Never retain
// handles owned by Windows; the undo record contains copies of standard text formats.
internal sealed class ClipboardService(IntPtr owner)
{
    private const uint Unicode = 13;
    private static readonly uint Html = RegisterClipboardFormat("HTML Format");
    private static readonly uint Rtf = RegisterClipboardFormat("Rich Text Format");
    private static readonly uint RtfPlain = RegisterClipboardFormat("Rich Text Format Without Objects");
    private static readonly uint[] Protected = {
        2, 3, 6, 8, 14, 15, 17, // bitmaps, metafiles and file drops
        RegisterClipboardFormat("PNG"), RegisterClipboardFormat("FileGroupDescriptorW"),
        RegisterClipboardFormat("FileGroupDescriptor"), RegisterClipboardFormat("FileContents"),
        RegisterClipboardFormat("ExcludeClipboardContentFromMonitorProcessing"),
        RegisterClipboardFormat("CanIncludeInClipboardHistory"),
        RegisterClipboardFormat("CanUploadToCloudClipboard"),
        RegisterClipboardFormat("Clipboard Viewer Ignore"),
        RegisterClipboardFormat("Password Excluded"),
        RegisterClipboardFormat("Biff8"), RegisterClipboardFormat("Biff12")
    };
    private static readonly uint[] TextTypes = {
        Unicode, Html, Rtf, RtfPlain, RegisterClipboardFormat("UniformResourceLocatorW"),
        RegisterClipboardFormat("UniformResourceLocator")
    };
    private uint seen = GetClipboardSequenceNumber();
    private Dictionary<uint, byte[]>? original;
    private long expires;
    private uint written;
    private bool replaced;

    private void Finish()
    {
        CloseClipboard();
        if (!replaced) return;
        replaced = false;
        // Windows can synthesize additional text formats when the clipboard closes.
        uint finalVersion = GetClipboardSequenceNumber();
        if (GetClipboardOwner() != owner) return;
        seen = finalVersion;
        if (original != null) written = finalVersion;
    }

    public void ResetWatch() => seen = GetClipboardSequenceNumber();
    public void Forget() => original = null;
    public bool CanUndo {
        get {
            if (original != null && (Environment.TickCount64 >= expires || written != GetClipboardSequenceNumber()))
                Forget();
            return original != null;
        }
    }

    public string? Clean(Rules rules, bool manual, bool allowUndo)
    {
        string? Skip(string reason) => manual ? reason : null;
        if (!rules.Enabled || (!manual && seen == GetClipboardSequenceNumber())) return null;
        // On contention leave 'seen' untouched so the next timer tick can retry.
        if (!OpenClipboard(owner)) return Skip("剪贴板正忙，请重试");
        try {
            ResetWatch();
            foreach (uint type in Protected)
                if (IsClipboardFormatAvailable(type)) return Skip("已跳过文件、图片或受保护内容");
            bool rich = IsClipboardFormatAvailable(Html) || IsClipboardFormatAvailable(Rtf)
                || IsClipboardFormatAvailable(RtfPlain);
            if (!IsClipboardFormatAvailable(Unicode) || (rich && !rules.Plain))
                return Skip("请复制一段可处理的文本");
            var data = Read(Unicode, 1024 * 1024 + 2);
            if (data == null) return Skip("已跳过过大或无法读取的内容");
            string text = Encoding.Unicode.GetString(data).Split('\0', 2)[0];
            if (string.IsNullOrWhiteSpace(text) || text.Contains('\ufffc') || Encoding.UTF8.GetByteCount(text) > 524288)
                return Skip("已跳过空白、附件或过长文本");
            var result = Cleaner.Clean(text, rules, rich);
            if (!result.Changed) return Skip("当前文本无需净化");
            var saved = new Dictionary<uint, byte[]> { [Unicode] = data };
            int remaining = 8 * 1024 * 1024 - data.Length;
            foreach (var type in TextTypes) {
                if (type == Unicode || !IsClipboardFormatAvailable(type)) continue;
                var bytes = Read(type, remaining);
                if (bytes == null) return Skip("文本附带的格式过大或无法读取");
                saved[type] = bytes;
                remaining -= bytes.Length;
            }
            Forget();
            if (!Replace(Plain(result.Text), saved)) return "写入失败，请重试";
            original = allowUndo ? saved : null;
            expires = Environment.TickCount64 + 60_000;
            written = seen;
            return result.Summary;
        } finally { Finish(); }
    }

    public string Undo()
    {
        if (!OpenClipboard(owner)) return "剪贴板正忙，请重试";
        try {
            if (!CanUndo || original == null) return "原内容已过期或剪贴板已更新";
            var current = Read(Unicode, 2 * 1024 * 1024);
            if (current == null) return "无法读取当前内容";
            bool ok = Replace(original, new() { [Unicode] = current });
            Forget();
            return ok ? "已恢复上次净化前的文本" : "恢复失败，请重试";
        } finally { Finish(); }
    }

    public string Copy(string text)
    {
        if (text.Length == 0 || !OpenClipboard(owner)) return "无法复制，请重试";
        try {
            Forget();
            return Replace(Plain(text), null) ? "已复制预览结果" : "写入失败，请重试";
        } finally { Finish(); }
    }

    private static Dictionary<uint, byte[]> Plain(string text) =>
        new() { [Unicode] = Encoding.Unicode.GetBytes(text + '\0') };

    private static byte[]? Read(uint type, int limit)
    {
        var handle = GetClipboardData(type);
        if (handle == IntPtr.Zero) return null;
        nuint length = GlobalSize(handle);
        if (length == 0 || length > (nuint)limit) return null;
        var source = GlobalLock(handle);
        if (source == IntPtr.Zero) return null;
        try {
            var data = new byte[(int)length];
            Marshal.Copy(source, data, 0, data.Length);
            return data;
        } finally { GlobalUnlock(handle); }
    }

    private bool Replace(Dictionary<uint, byte[]> content, Dictionary<uint, byte[]>? fallback)
    {
        var handles = new Dictionary<uint, IntPtr>();
        try {
            foreach (var pair in content) {
                var memory = GlobalAlloc(0x42, (nuint)pair.Value.Length); // GMEM_MOVEABLE | GMEM_ZEROINIT
                if (memory == IntPtr.Zero) return false;
                handles[pair.Key] = memory;
                var address = GlobalLock(memory);
                if (address == IntPtr.Zero) return false;
                try { Marshal.Copy(pair.Value, 0, address, pair.Value.Length); }
                finally { GlobalUnlock(memory); }
            }
            if (!EmptyClipboard()) return false;
            foreach (var type in content.Keys) {
                if (SetClipboardData(type, handles[type]) == IntPtr.Zero) {
                    if (fallback != null) Replace(fallback, null);
                    return false;
                }
                handles.Remove(type); // ownership transferred
            }
            ResetWatch();
            replaced = true;
            return true;
        } finally {
            foreach (var handle in handles.Values) GlobalFree(handle);
        }
    }

    [DllImport("user32.dll")] private static extern bool OpenClipboard(IntPtr window);
    [DllImport("user32.dll")] private static extern IntPtr GetClipboardOwner();
    [DllImport("user32.dll")] private static extern bool CloseClipboard();
    [DllImport("user32.dll")] private static extern bool EmptyClipboard();
    [DllImport("user32.dll")] private static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] private static extern bool IsClipboardFormatAvailable(uint type);
    [DllImport("user32.dll")] private static extern IntPtr GetClipboardData(uint type);
    [DllImport("user32.dll")] private static extern IntPtr SetClipboardData(uint type, IntPtr handle);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern uint RegisterClipboardFormat(string name);
    [DllImport("kernel32.dll")] private static extern IntPtr GlobalAlloc(uint flags, nuint bytes);
    [DllImport("kernel32.dll")] private static extern IntPtr GlobalLock(IntPtr handle);
    [DllImport("kernel32.dll")] private static extern bool GlobalUnlock(IntPtr handle);
    [DllImport("kernel32.dll")] private static extern IntPtr GlobalFree(IntPtr handle);
    [DllImport("kernel32.dll")] private static extern nuint GlobalSize(IntPtr handle);
}
