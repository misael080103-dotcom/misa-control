# ================================================================
#  ABRIR JUNTO COM O WINDOWS
#  Tarefa agendada (como administrador, sem perguntar) que abre o app na bandeja ao entrar.
#  Na primeira abertura, se ela não existir, o app pede permissão uma vez.
# ================================================================
$script:TarefaInicio = 'Misa Control - Iniciar com o Windows'

function Test-InicioWindows {
    try { return [bool](Get-ScheduledTask -TaskPath '\Misa\' -TaskName $script:TarefaInicio -ErrorAction Stop) } catch { return $false }
}

function Set-InicioWindows([bool]$Ligar) {
    if (-not (Test-Admin)) { Avisar 'Para mudar isso, abra o Cloud Boost como administrador.' 'Abrir junto com o Windows' 'aviso'; return $false }
    try {
        if ($Ligar) {
            if (-not (Test-Path -LiteralPath $script:VbsIniciar)) { [IO.File]::WriteAllText($script:VbsIniciar, $script:VbsTexto, [Text.Encoding]::ASCII) }
            $usuario = [Security.Principal.WindowsIdentity]::GetCurrent().Name
            $quem = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Highest
            $cfg = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -Priority 4
            $acao = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"' + $script:VbsIniciar + '" -Bandeja') -WorkingDirectory $script:AppDir
            $gat = New-ScheduledTaskTrigger -AtLogOn -User $usuario
            $gat.Delay = 'PT20S'   # espera o Windows assentar antes de abrir
            Register-ScheduledTask -TaskPath '\Misa\' -TaskName $script:TarefaInicio -Action $acao -Trigger $gat -Principal $quem -Settings $cfg -Description 'Abre o Cloud Boost na bandeja ao entrar no Windows.' -Force -ErrorAction Stop | Out-Null
            Write-Log 'INFO' 'Abrir junto com o Windows: ligado'
            Write-Historico 'Inicialização ligada' 'Cloud Boost'
        } else {
            Unregister-ScheduledTask -TaskPath '\Misa\' -TaskName $script:TarefaInicio -Confirm:$false -ErrorAction SilentlyContinue
            Write-Log 'INFO' 'Abrir junto com o Windows: desligado'
            Write-Historico 'Inicialização desligada' 'Cloud Boost'
        }
        return $true
    } catch {
        Write-ErroLog ('Abrir junto com o Windows: ' + $_.Exception.Message)
        Avisar ('Não consegui mudar: ' + $_.Exception.Message) 'Abrir junto com o Windows' 'erro'
        return $false
    }
}

function Show-InicioWindows {
    $on = Test-InicioWindows
    $script:UI.ChkInicioWin.IsChecked = $on
}

$script:UI.ChkInicioWin.Add_Click({
    $quer = [bool]$this.IsChecked
    if (-not (Set-InicioWindows $quer)) { $quer = -not $quer }
    Set-Config 'inicio_perguntou' '1'
    $this.IsChecked = (Test-InicioWindows)
    if ($quer) { Show-Toast 'Pronto: o Cloud Boost vai abrir na bandeja junto com o Windows.' 'sucesso' }
})

# Primeira abertura: pede permissão uma vez (só se ainda não estiver ligado)
$script:TimerPerguntaInicio = New-Object Windows.Threading.DispatcherTimer
$script:TimerPerguntaInicio.Interval = [TimeSpan]::FromSeconds(4)
$script:TimerPerguntaInicio.Add_Tick({
    $this.Stop()
    if ((Get-Config 'inicio_perguntou' '') -eq '1' -or -not (Test-Admin) -or $script:ModoTeste) { return }
    if (Test-InicioWindows) { Set-Config 'inicio_perguntou' '1'; return }
    if (-not $script:W.IsVisible) { $this.Start(); return }   # espera a janela estar na tela
    Set-Config 'inicio_perguntou' '1'
    if (Confirmar 'Quer que o Cloud Boost abra junto com o Windows? Ele fica escondido na bandeja cuidando do PC, sem janela e gastando pouca memória, e quando você clicar no ícone ele aparece na hora. Dá para mudar depois em Meu perfil.' 'Abrir junto com o Windows?' 'Sim, abrir junto' 'Agora não') {
        if (Set-InicioWindows $true) { Show-Toast 'Pronto: ele vai abrir junto com o Windows.' 'sucesso' }
    }
})
if (-not $script:IniciarNaBandeja) { $script:TimerPerguntaInicio.Start() }
