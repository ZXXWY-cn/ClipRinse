using System;
using System.ComponentModel;
using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace ClipRinse;

internal record Preferences(bool Automatic, bool Plain, bool Lines, int Mode, bool Links, string Extra, bool AllowUndo)
{
    internal static readonly Preferences Default = new(false, true, true, 0, true, "", true);
    private static readonly string PathName = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ClipRinse", "settings.json");

    internal static Preferences Load()
    {
        try { return JsonSerializer.Deserialize<Preferences>(File.ReadAllText(PathName)) ?? Default; }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException) { return Default; }
    }

    public bool Save()
    {
        try {
            Directory.CreateDirectory(Path.GetDirectoryName(PathName)!);
            File.WriteAllText(PathName + ".tmp", JsonSerializer.Serialize(this));
            File.Move(PathName + ".tmp", PathName, true);
            return true;
        } catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { return false; }
    }
}

public partial class MainWindow : Window
{
    private const string Example = "分享一篇好文章\r\n\r\n\r\nhttps://example.com/read?id=42&utm_source=chat&spm=share";
    private const string Ready = "关闭窗口后，ClipRinse 会留在系统托盘";
    private static readonly string[] Modes = { "compact", "tight", "single" };
    private readonly DispatcherTimer watch = new() { Interval = TimeSpan.FromMilliseconds(300) };
    private readonly DispatcherTimer save = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private readonly Forms.NotifyIcon tray = new();
    private readonly Forms.ContextMenuStrip menu = new();
    private readonly Forms.ToolStripMenuItem toggleItem = new();
    private readonly Forms.ToolStripMenuItem cleanItem = new("净化当前剪贴板");
    private readonly Forms.ToolStripMenuItem undoItem = new("撤销上次净化");
    private ClipboardService clipboard = null!;
    private Rules rules = new();
    private bool updating, quitting;
    private long noticeUntil;

    public MainWindow()
    {
        InitializeComponent();
        var settings = Preferences.Load();
        Apply(settings);
        Input.Text = Example;
        Status.Text = Ready;
        SourceInitialized += (_, _) => {
            clipboard = new ClipboardService(new WindowInteropHelper(this).Handle);
            SetupTray();
            Update(false);
            watch.Start();
        };
        foreach (var box in new[] { Automatic, Plain, Lines, Links, AllowUndo }) {
            box.Checked += Changed;
            box.Unchecked += Changed;
        }
        Mode.SelectionChanged += Changed;
        Extra.TextChanged += Changed;
        Input.TextChanged += (_, _) => Preview();
        CleanNow.Click += (_, _) => Clean();
        Undo.Click += (_, _) => Restore();
        Copy.Click += (_, _) => Notice(clipboard.Copy(Output.Text));
        KeyDown += (_, e) => {
            if (e.Key == Key.Enter && Keyboard.Modifiers == ModifierKeys.Control && rules.Enabled) {
                e.Handled = true;
                Clean();
            }
        };
        watch.Tick += (_, _) => {
            if (Automatic.IsChecked == true) {
                var message = clipboard.Clean(rules, false, AllowUndo.IsChecked == true);
                if (message != null) Notice(message);
            }
            Undo.IsEnabled = clipboard.CanUndo;
            if (Environment.TickCount64 >= noticeUntil) Status.Text = Ready;
        };
        save.Tick += (_, _) => { save.Stop(); Save(); };
    }

    private void Apply(Preferences settings)
    {
        updating = true;
        Automatic.IsChecked = settings.Automatic;
        Plain.IsChecked = settings.Plain;
        Lines.IsChecked = settings.Lines;
        Links.IsChecked = settings.Links;
        Mode.SelectedIndex = Math.Clamp(settings.Mode, 0, Modes.Length - 1);
        Extra.Text = settings.Extra ?? "";
        AllowUndo.IsChecked = settings.AllowUndo;
        updating = false;
    }

    private void Save()
    {
        var settings = new Preferences(Automatic.IsChecked == true, Plain.IsChecked == true, Lines.IsChecked == true,
            Mode.SelectedIndex, Links.IsChecked == true, Extra.Text, AllowUndo.IsChecked == true);
        if (!settings.Save()) Notice("设置未能保存，本次运行仍然有效");
    }

    private void Changed(object sender, RoutedEventArgs e)
    {
        if (updating || clipboard == null) return;
        if (sender == Automatic && Automatic.IsChecked == true) clipboard.ResetWatch();
        Update(true);
    }

    private void Update(bool persist)
    {
        updating = true;
        Mode.IsEnabled = Lines.IsChecked == true;
        rules = new(Plain.IsChecked == true, Mode.IsEnabled ? Modes[Math.Max(Mode.SelectedIndex, 0)] : "off",
                    Links.IsChecked == true, Extra.Text);
        if (!rules.Enabled) Automatic.IsChecked = false;
        Automatic.IsEnabled = CleanNow.IsEnabled = rules.Enabled;
        if (AllowUndo.IsChecked != true) clipboard.Forget();
        bool active = Automatic.IsChecked == true;
        ActiveText.Text = !rules.Enabled ? "请先开启一条规则" : active ? "已开启，复制时自动处理" : "已暂停，仅手动处理";
        toggleItem.Text = active ? "暂停自动净化" : "开启自动净化";
        toggleItem.Enabled = cleanItem.Enabled = rules.Enabled;
        tray.Text = active ? "ClipRinse · 自动净化中" : "ClipRinse · 已暂停";
        Undo.IsEnabled = clipboard.CanUndo;
        Preview();
        updating = false;
        if (persist) { save.Stop(); save.Start(); }
    }

    private void Preview()
    {
        var result = Cleaner.Clean(Input.Text, rules);
        Output.Text = result.Text;
        Copy.IsEnabled = result.Text.Length > 0;
        Summary.Text = result.Text.Length == 0 ? "" : result.Summary;
    }

    private void SetupTray()
    {
        tray.Icon = System.Drawing.Icon.ExtractAssociatedIcon(Environment.ProcessPath!) ?? System.Drawing.SystemIcons.Application;
        tray.DoubleClick += (_, _) => Reveal();
        toggleItem.Click += (_, _) => Automatic.IsChecked = Automatic.IsChecked != true;
        cleanItem.Click += (_, _) => Clean();
        undoItem.Click += (_, _) => Restore();
        menu.Opening += (_, _) => undoItem.Enabled = clipboard.CanUndo;
        menu.Items.Add("打开 ClipRinse", null, (_, _) => Reveal());
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(toggleItem);
        menu.Items.Add(cleanItem);
        menu.Items.Add(undoItem);
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add("退出 ClipRinse", null, (_, _) => ExitApp());
        tray.ContextMenuStrip = menu;
        tray.Visible = true;
    }

    private void Notice(string text)
    {
        Status.Text = text;
        noticeUntil = Environment.TickCount64 + 5000;
        Undo.IsEnabled = clipboard.CanUndo;
    }
    private void Clean() => Notice(clipboard.Clean(rules, true, AllowUndo.IsChecked == true) ?? "无需处理");
    private void Restore() => Notice(clipboard.Undo());
    private void LoadSample(object sender, RoutedEventArgs e) => Input.Text = Example;
    private void ClearSample(object sender, RoutedEventArgs e) { Input.Clear(); Input.Focus(); }
    private void Reset(object sender, RoutedEventArgs e)
    {
        Apply(Preferences.Default with { Automatic = Automatic.IsChecked == true, Extra = Extra.Text,
                                         AllowUndo = AllowUndo.IsChecked == true });
        Update(true);
        Notice("已恢复默认规则，保留自定义参数");
    }

    public void Reveal() { Show(); WindowState = WindowState.Normal; Activate(); }
    protected override void OnClosing(CancelEventArgs e)
    {
        if (!quitting) {
            e.Cancel = true;
            Hide();
            Input.Text = Example;
            Input.IsUndoEnabled = false;
            Input.IsUndoEnabled = true;
        }
        base.OnClosing(e);
    }
    private void Quit(object sender, RoutedEventArgs e) => ExitApp();
    private void ExitApp()
    {
        quitting = true;
        watch.Stop();
        save.Stop();
        Save();
        tray.Visible = false;
        tray.Dispose();
        menu.Dispose();
        Application.Current.Shutdown();
    }
}
