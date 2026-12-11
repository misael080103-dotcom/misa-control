# ================================================================
#  PERMISSÕES DO MISA CONTROL (roda uma vez, como administrador,
#  chamado pelo instalador depois que a pessoa aceita no Windows)
#  - "Cloud Boost": abre sempre como administrador sem o Windows
#    perguntar de novo (tarefa com privilégio máximo, só para este usuário)
#  - "Cloud Boost - Iniciar com o Windows": abre na bandeja ao entrar
# ================================================================
param([string]$Destino, [string]$Usuario, [int]$Admin = 1, [int]$Iniciar = 1)
$ErrorActionPreference = 'Stop'
$log = Join-Path $env:TEMP 'misa_permissoes.log'
try {
    # Fecha o Cloud Boost se estiver aberto (inclusive escondido na bandeja), para atualizar
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { [string]$_.CommandLine -match 'MisaControl\.ps1' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

    $ps1 = Join-Path $Destino 'MisaControl.ps1'
    $args0 = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $ps1 + '"'
    # Iniciador .vbs: abre o app já escondido (o powershell.exe direto pisca uma janela preta)
    $vbs = Join-Path $Destino 'iniciar.vbs'
    $vt = @'
' Abre o Cloud Boost sem mostrar nenhuma janela do PowerShell
Set sh = CreateObject("WScript.Shell")
pasta = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
extra = ""
If WScript.Arguments.Count > 0 Then extra = " " & WScript.Arguments(0)
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & pasta & "\MisaControl.ps1""" & extra, 0, False
'@
    [IO.File]::WriteAllText($vbs, $vt, [Text.Encoding]::ASCII)
    $quem = New-ScheduledTaskPrincipal -UserId $Usuario -LogonType Interactive -RunLevel Highest
    # Prioridade 4 = normal (o padrão das tarefas é "abaixo do normal", o app ficaria lento)
    $cfg = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances Parallel -Priority 4

    if ($Admin -eq 1) {
        $acao = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"' + $vbs + '"') -WorkingDirectory $Destino
        Register-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control' -Action $acao -Principal $quem -Settings $cfg -Description 'Abre o Misa Control como administrador sem perguntar toda vez.' -Force | Out-Null
    } else {
        Unregister-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control' -Confirm:$false -ErrorAction SilentlyContinue
    }

    if ($Iniciar -eq 1) {
        $acao2 = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"' + $vbs + '" -Bandeja') -WorkingDirectory $Destino
        $gat = New-ScheduledTaskTrigger -AtLogOn -User $Usuario
        $gat.Delay = 'PT25S'
        Register-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control - Iniciar com o Windows' -Action $acao2 -Trigger $gat -Principal $quem -Settings $cfg -Description 'Abre o Misa Control na bandeja ao entrar no Windows.' -Force | Out-Null
    } else {
        Unregister-ScheduledTask -TaskPath '\Misa\' -TaskName 'Misa Control - Iniciar com o Windows' -Confirm:$false -ErrorAction SilentlyContinue
    }
    Set-Content -LiteralPath $log -Value 'ok'
    exit 0
} catch {
    Set-Content -LiteralPath $log -Value ('erro: ' + $_.Exception.Message)
    exit 1
}
