// Microsoft Store 版（MSIX パッケージ）で動いているときだけ使う部分
// ・自動起動: レジストリの Run の代わりに、Store アプリ用の「スタートアップ タスク」を使う
// ・明るさの変更（DDC/CI・WMI）は ZIP 版と同じ方法でそのまま動く
// ZIP 版では、ここのクラスは呼ばれない（Windows Runtime の型も読み込まれない）
using System;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Windows.ApplicationModel;
using Windows.ApplicationModel.Activation;
using Windows.Foundation;

namespace BrightnessScheduler
{
    static class PackageInfo
    {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern int GetCurrentPackageFullName(ref int packageFullNameLength, StringBuilder packageFullName);

        const int APPMODEL_ERROR_NO_PACKAGE = 15700;
        static int state; // 0: 未確認, 1: パッケージ, 2: パッケージではない

        /// Store 版（MSIX パッケージ）として動いているか
        public static bool IsPackaged
        {
            get
            {
                if (state == 0)
                {
                    bool packaged = false;
                    try { int len = 0; packaged = GetCurrentPackageFullName(ref len, null) != APPMODEL_ERROR_NO_PACKAGE; }
                    catch { } // Windows 7 など、関数が無い環境はパッケージではない
                    state = packaged ? 1 : 2;
                }
                return state == 1;
            }
        }
    }

    /// Store 版の自動起動（Package.appxmanifest の StartupTask と TaskId を合わせる）
    static class PackagedStartup
    {
        const string TaskId = "BrightnessSchedulerStartup";

        static StartupTask Task()
        {
            return Wait(StartupTask.GetAsync(TaskId));
        }

        /// 自動起動が登録されている（Windows の設定でオフにされているときも含む）
        public static bool IsRegistered()
        {
            var s = Task().State;
            return s != StartupTaskState.Disabled;
        }

        /// 使う人が Windows の設定でオフにした、または組織のポリシーで禁止されている
        public static bool IsBlockedByWindows()
        {
            var s = Task().State;
            return s == StartupTaskState.DisabledByUser || s == StartupTaskState.DisabledByPolicy;
        }

        public static void SetEnabled(bool enabled)
        {
            var task = Task();
            if (enabled)
            {
                // Windows の設定でオフにされているときは、アプリからはオンにできない（画面の案内から設定を開いてもらう）
                if (task.State == StartupTaskState.Disabled) Wait(task.RequestEnableAsync());
            }
            else if (task.State == StartupTaskState.Enabled)
            {
                task.Disable();
            }
        }

        /// Windows の起動時にスタートアップ タスクとして起動されたか
        public static bool IsStartupLaunch()
        {
            try
            {
                var args = AppInstance.GetActivatedEventArgs();
                return args != null && args.Kind == ActivationKind.StartupTask;
            }
            catch { return false; }
        }

        static T Wait<T>(IAsyncOperation<T> op)
        {
            using (var done = new ManualResetEvent(false))
            {
                op.Completed = delegate { done.Set(); };
                if (!done.WaitOne(10000)) throw new TimeoutException("自動起動の設定の応答がありません。");
            }
            if (op.Status == AsyncStatus.Error) throw op.ErrorCode;
            return op.GetResults();
        }
    }

}
