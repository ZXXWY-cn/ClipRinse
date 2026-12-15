using System;
using System.Threading;
using System.Windows;

namespace ClipRinse;

public partial class App : Application
{
    private readonly Mutex mutex = new(false, @"Local\ClipRinse.Instance");
    private readonly EventWaitHandle activate = new(false, EventResetMode.AutoReset, @"Local\ClipRinse.Activate");
    private RegisteredWaitHandle? waiter;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        bool first;
        try { first = mutex.WaitOne(0); }
        catch (AbandonedMutexException) { first = true; }
        if (!first) { activate.Set(); Shutdown(); return; }
        var window = new MainWindow();
        MainWindow = window;
        waiter = ThreadPool.RegisterWaitForSingleObject(activate,
            (_, _) => Dispatcher.BeginInvoke(new Action(window.Reveal)), null, Timeout.Infinite, false);
        window.Show();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        waiter?.Unregister(null);
        if (waiter != null) mutex.ReleaseMutex();
        mutex.Dispose();
        activate.Dispose();
        base.OnExit(e);
    }
}
