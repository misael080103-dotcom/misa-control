# ================================================================
#  DESINSTALAR O MISA CONTROL
#  Chamado por "Configurações > Aplicativos > Aplicativos instalados".
# ================================================================
$ErrorActionPreference = 'SilentlyContinue'
# A revisão semanal é uma tarefa do sistema: remover pede administrador
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"" } catch {}
    exit
}
Add-Type -AssemblyName PresentationFramework

$titulo = 'Desinstalar o Cloud Boost'
$r = [Windows.MessageBox]::Show(("Isto remove o Cloud Boost, os atalhos e a revisão semanal automática.`n`n" +
    "DICA: se quiser o Windows exatamente como era antes, cancele, abra o Cloud Boost e use " +
    "Restauração > ""Desfazer todas as otimizações"". Depois desinstale.`n`nRemover agora?"), $titulo, 'YesNo', 'Question')
if ($r -ne 'Yes') { exit }

# Fecha o app se estiver aberto (inclusive escondido na bandeja)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { [string]$_.CommandLine -match 'MisaControl\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Sleep -Milliseconds 600

Unregister-ScheduledTask -TaskName 'Misa Control - Revisao semanal' -Confirm:$false
Unregister-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control' -Confirm:$false
Unregister-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control - Iniciar com o Windows' -Confirm:$false
foreach ($p in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
    Remove-Item -LiteralPath (Join-Path $p 'Misa Control.lnk') -Force
    Remove-Item -LiteralPath (Join-Path $p 'Cloud Boost.lnk') -Force
}
Remove-Item -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl' -Recurse -Force
Remove-Item -LiteralPath (Join-Path $env:ProgramData 'MisaControl') -Recurse -Force
Remove-Item -LiteralPath (Join-Path $env:LOCALAPPDATA 'MisaControl\app') -Recurse -Force

$dados = Join-Path $env:LOCALAPPDATA 'MisaControl'
$r2 = [Windows.MessageBox]::Show(("Programa removido.`n`nApagar também as configurações, perfis e as cópias de segurança dos ajustes?`n`n" +
    "(Recomendo manter se você ainda tem otimizações ativas: com elas dá para desfazer tudo se reinstalar.)"), $titulo, 'YesNo', 'Question', 'No')
if ($r2 -eq 'Yes') { Remove-Item -LiteralPath $dados -Recurse -Force }
[void][Windows.MessageBox]::Show('Pronto, o Cloud Boost foi desinstalado.', $titulo, 'OK', 'Information')
