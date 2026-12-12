// 星缘 Launcher —— 本地自编译启动器，绕过 .bat 的 SmartScreen 询问。
// 编译：csc /target:winexe /out:..\..\启动星缘.exe Launcher.cs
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
        foreach (string a in args)
        {
            if (a == "--debug" || a == "-d") debug = true;
        }

        string useExe = debug ? console : exe;
        if (!File.Exists(useExe))
        {
            MessageBox.Show("找不到 Godot 引擎：\n" + useExe + "\n\n请确认 tools\\Godot4.7.2 目录完整。",
                Title, MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        if (!Directory.Exists(proj))
        {
            MessageBox.Show("找不到游戏工程目录：\n" + proj, Title,
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }

        ProcessStartInfo psi = new ProcessStartInfo();
        psi.FileName = useExe;
        psi.Arguments = "--path \"" + proj + "\"";
        psi.WorkingDirectory = root;
        psi.UseShellExecute = false;
        if (debug)
        {
            psi.CreateNoWindow = false;
        }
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
