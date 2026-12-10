// Abre o Misa Control. Compilado no próprio PC pelo instalador.
// 1) Usa a tarefa "\Misa\Misa Control" (criada no instalador com permissão de administrador):
//    abre como administrador sem o Windows perguntar toda vez.
// 2) Se a tarefa não existir, abre pedindo permissão (o aviso normal do Windows).
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;

class MisaControlLauncher
{
    [DllImport("user32.dll")] static extern bool AllowSetForegroundWindow(int pid);

    [STAThread]
    static void Main()
    {
        string pasta = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
        string script = Path.Combine(pasta, "MisaControl.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("Nao encontrei o arquivo MisaControl.ps1 em:\n" + pasta, "Misa Control");
            return;
        }
        // Deixa a janela do app vir para a frente (quem clicou no atalho foi a pessoa)
        try { AllowSetForegroundWindow(-1); } catch { }
        try
        {
            ProcessStartInfo t = new ProcessStartInfo("schtasks.exe", "/run /tn \"\\Misa\\Misa Control\"");
            t.UseShellExecute = false;
            t.CreateNoWindow = true;
            t.RedirectStandardOutput = true;
            t.RedirectStandardError = true;
            Process p = Process.Start(t);
            p.WaitForExit(8000);
            if (p.HasExited && p.ExitCode == 0) return;
        }
        catch { }
        try
        {
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = "powershell.exe";
            psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + script + "\"";
            psi.UseShellExecute = true;
            psi.Verb = "runas";
            psi.WindowStyle = ProcessWindowStyle.Hidden;
            psi.WorkingDirectory = pasta;
            Process.Start(psi);
        }
        catch { }
    }
}
