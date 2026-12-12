// 星缘 · Xingyuan 启动器
// 本机自编译的窗口程序，用作游戏入口：绕过 .bat 的 SmartScreen 询问。
// 编译：csc /codepage:65001 /target:winexe /win32icon:xingyuan.ico /out:..\..\启动星缘.exe Launcher.cs
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Program
{
    private const string Title = "星缘 · Xingyuan";

    [STAThread]
    private static void Main(string[] args)
    {
        string root = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
        string exe = Path.Combine(root, @"tools\Godot4.7.2\Godot_v4.7.2-stable_win64.exe");
        string console = Path.Combine(root, @"tools\Godot4.7.2\Godot_v4.7.2-stable_win64_console.exe");
        string proj = Path.Combine(root, "Xingyuan");

        bool debug = false;
        bool smoke = false;
        var extra = new System.Collections.Generic.List<string>();
        foreach (string a in args)
        {
            if (a == "--debug" || a == "-d") { debug = true; continue; }
            if (a == "--smoke") { smoke = true; continue; }
            extra.Add(a);
        }

        string useExe = debug ? console : exe;
        if (!File.Exists(useExe))
        {
            MessageBox.Show("找不到 Godot 引擎：\n" + useExe +
                "\n\n请确认 tools\\Godot4.7.2 目录完整。", Title,
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        if (!Directory.Exists(proj))
        {
            MessageBox.Show("找不到游戏工程目录：\n" + proj, Title,
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }

        var psi = new ProcessStartInfo();
        psi.FileName = useExe;
        psi.Arguments = "--path \"" + proj + "\"" + (smoke ? " --smoke" : "");
        foreach (string a in extra) psi.Arguments += " " + a;
        psi.WorkingDirectory = root;
        psi.UseShellExecute = false;
        psi.CreateNoWindow = !debug;
        try
        {
            Process.Start(psi);
        }
        catch (Exception ex)
        {
            MessageBox.Show("启动失败：\n" + ex.Message, Title,
                MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
