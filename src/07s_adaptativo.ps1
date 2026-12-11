# ================================================================
#  MOTOR ADAPTATIVO
#  A cada 45 s olha o momento (tomada ou bateria, carga, temperatura,
#  memória, DAW ou jogo aberto) e, se fizer sentido, mostra UMA sugestão
#  no Painel. Nada muda sozinho: só com "Fazer isso". "Agora não" cala a
#  sugestão por 1 hora; "Não sugerir isso" cala para sempre (dá para
#  religar em Meu perfil). Leitura leve: nada de varrer o disco.
# ================================================================
$script:SugAtual = $null
$script:SugSoneca = @{}

function Get-SugOff { return @((Get-Config 'sug_off' '') -split ',' | Where-Object { $_ }) }

$script:WorkContexto = {
    param($a)
    $c = @{}
    try {
        $pw = [System.Windows.Forms.SystemInformation]::PowerStatus
        $c.Bateria = ($pw.BatteryChargeStatus.ToString() -notmatch 'NoSystemBattery')
        $c.Tomada = ($pw.PowerLineStatus.ToString() -eq 'Online')
        $c.Carga = [int][math]::Round($pw.BatteryLifePercent * 100)
    } catch {}
    try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop; $c.RamPct = [int][math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100) } catch {}
    $nomes = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName })
    $daws = @{ 'Ableton Live' = 'Ableton Live'; 'FL64' = 'FL Studio'; 'FL' = 'FL Studio'; 'reaper' = 'REAPER'; 'Cubase' = 'Cubase'; 'Studio One' = 'Studio One'; 'Bitwig Studio' = 'Bitwig' }
    foreach ($n in $nomes) { foreach ($k in $daws.Keys) { if ($n -like ($k + '*')) { $c.Daw = $daws[$k]; break } }; if ($c.Daw) { break } }
    return $c
}

# Regras em ordem de prioridade. Cada uma: Id, teste (contexto + modo), textos e ação.
$script:RegrasSug = @(
    @{ Id = 'calor'; Ic = 0xE9CA
       Teste = { param($c, $m) $c.Temp -ge 88 -and -not (Test-Resfriando) -and $m -ne 'gamer' }
       Tit = { param($c) "O PC está a $($c.Temp) °C" }
       Txt = { param($c) 'Acima de 90 °C o processador se freia sozinho. O Resfriamento pausa o Turbo Boost e põe a ventoinha no forte até você desligar.' }
       Btn = 'Ligar o Resfriamento'; Acao = { Set-Resfriamento $true } }
    @{ Id = 'bateria_baixa'; Ic = 0xEBA4
       Teste = { param($c, $m) $c.Bateria -and -not $c.Tomada -and $c.Carga -le 30 -and $m -ne 'economia' }
       Tit = { param($c) "Bateria em $($c.Carga)%" }
       Txt = { param($c) 'O modo Economia segura o processador e abaixa um pouco o brilho: a bateria rende bem mais. Ao voltar para a tomada, eu sugiro sair dele.' }
       Btn = 'Modo Economia'; Acao = { Set-Modo 'economia' } }
    @{ Id = 'bateria_forte'; Ic = 0xEBA6
       Teste = { param($c, $m) $c.Bateria -and -not $c.Tomada -and $c.Carga -gt 30 -and $m -in @('turbo', 'gamer') }
       Tit = { param($c) 'Modo de tomada ligado na bateria' }
       Txt = { param($c) "O modo $($script:Modos[(Get-ModoAtual)].Nome) gasta a bateria rápido e esquenta. Fora da tomada, o Equilíbrio é o melhor." }
       Btn = 'Voltar ao Equilíbrio'; Acao = { Set-Modo 'equilibrio' } }
    @{ Id = 'tomada'; Ic = 0xE83E
       Teste = { param($c, $m) $c.Tomada -and $m -eq 'economia' }
       Tit = { param($c) 'Voltou para a tomada' }
       Txt = { param($c) 'Não precisa mais segurar o processador nem o brilho.' }
       Btn = 'Voltar ao Equilíbrio'; Acao = { Set-Modo 'equilibrio' } }
    @{ Id = 'ram'; Ic = 0xE964
       Teste = { param($c, $m) $c.RamPct -ge 88 }
       Tit = { param($c) "Memória em $($c.RamPct)%" }
       Txt = { param($c) 'Perto do limite, o Windows começa a usar o disco como memória e tudo trava. Liberar agora tira a memória parada dos programas.' }
       Btn = 'Liberar memória'; Acao = { Start-LimparRam $true $false } }
    @{ Id = 'daw'; Ic = 0xE8D6
       Teste = { param($c, $m) $c.Daw -and $m -in @('economia', 'equilibrio') }
       Tit = { param($c) "$($c.Daw) aberto" }
       Txt = { param($c) 'No modo Desempenho o processador responde na hora, e o áudio não engasga quando o projeto pesa.' }
       Btn = 'Modo Desempenho'; Acao = { Set-Modo 'desempenho' } }
    @{ Id = 'jogo'; Ic = 0xE7FC
       Teste = { param($c, $m) $c.Jogo -and $m -notin @('turbo', 'gamer') }
       Tit = { param($c) "$($c.Jogo) aberto" }
       Txt = { param($c) 'O modo Gamer coloca o processador no máximo, limpa a memória e mostra o FPS por cima do jogo.' }
       Btn = 'Modo Gamer'; Acao = { Set-Modo 'gamer' } }
)

function Show-Sugestao($Regra, $c) {
    $o = $script:UI
    $script:SugAtual = $Regra
    $o.SugIcone.Text = [string][char][int]$Regra.Ic
    $o.SugTitulo.Text = (& $Regra.Tit $c)
    $o.SugTexto.Text = (& $Regra.Txt $c)
    $o.BtnSugAplicar.Content = $Regra.Btn
    if ($o.SugCard.Visibility -ne 'Visible') {
        $o.SugCard.Opacity = 0; $o.SugCard.Visibility = 'Visible'
        $o.SugCard.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 320))
    }
}
function Hide-Sugestao { $script:SugAtual = $null; $script:UI.SugCard.Visibility = 'Collapsed' }

function Update-Sugestao {
    if ((Get-Config 'sugestoes' '1') -ne '1' -or $script:ModoTeste) { Hide-Sugestao; return }
    if ($script:SugLendo) { return }
    $script:SugLendo = $true
    Start-Async -Work $script:WorkContexto -Done {
        param($c)
        $script:SugLendo = $false
        if (-not $c) { return }
        $c.Temp = $script:Sync.Temp
        if ($script:JogoAtivo) { $c.Jogo = $script:JogoAtivo.Jogo.Nome }
        $m = Get-ModoAtual
        $off = Get-SugOff
        $esc = $null
        foreach ($r in $script:RegrasSug) {
            if ($off -contains $r.Id) { continue }
            if ($script:SugSoneca[$r.Id] -and (Get-Date) -lt $script:SugSoneca[$r.Id]) { continue }
            $ok = $false; try { $ok = [bool](& $r.Teste $c $m) } catch {}
            if ($ok) { $esc = $r; break }
        }
        if ($esc) { Show-Sugestao $esc $c } elseif ($script:SugAtual) { Hide-Sugestao }
    }
}

$script:UI.BtnSugAplicar.Add_Click({
    $r = $script:SugAtual; if (-not $r) { return }
    Write-Log 'INFO' ('Sugestão aceita: ' + $r.Id)
    Hide-Sugestao
    $script:SugSoneca[$r.Id] = (Get-Date).AddMinutes(20)
    try { & $r.Acao } catch { Write-ErroLog ('Sugestão ' + $r.Id + ': ' + $_.Exception.Message) }
})
$script:UI.BtnSugIgnorar.Add_Click({
    $r = $script:SugAtual; if (-not $r) { return }
    $script:SugSoneca[$r.Id] = (Get-Date).AddHours(1)
    Write-Log 'INFO' ('Sugestão adiada 1 h: ' + $r.Id)
    Hide-Sugestao
})
$script:UI.BtnSugNunca.Add_Click({
    $r = $script:SugAtual; if (-not $r) { return }
    $off = @(Get-SugOff) + $r.Id
    Set-Config 'sug_off' (($off | Select-Object -Unique) -join ',')
    Write-Log 'INFO' ('Sugestão desligada: ' + $r.Id)
    Hide-Sugestao
    Show-Toast 'Combinado, não sugiro mais isso. Para voltar: Meu perfil > Sugestões da Cloud IA.' 'info'
})

$script:TimerSugestao = New-Object Windows.Threading.DispatcherTimer
$script:TimerSugestao.Interval = [TimeSpan]::FromSeconds(8)
$script:TimerSugestao.Add_Tick({
    $this.Interval = [TimeSpan]::FromSeconds(45)
    if (-not $script:W.IsVisible) { return }
    Update-Sugestao
})
$script:TimerSugestao.Start()

# ---------- Autocuidado do próprio app ----------
# Em 08/12 o Windows recusou desenhar a janela por falta de memória (OutOfMemory no WPF) depois de
# muito tempo na bandeja. A cada 10 min o app anota quanto usa e, se passar de 900 MB enquanto só
# está na bandeja, reinicia a si mesmo em silêncio (as configurações ficam todas).
$script:TimerAutocuidado = New-Object Windows.Threading.DispatcherTimer
$script:TimerAutocuidado.Interval = [TimeSpan]::FromMinutes(10)
$script:TimerAutocuidado.Add_Tick({
    try {
        $eu = Get-Process -Id $PID
        $mb = [math]::Round($eu.PrivateMemorySize64 / 1MB)
        Write-Log 'INFO' ('Memória do app: {0} MB (janela {1})' -f $mb, $(if ($script:W.IsVisible) { 'aberta' } else { 'na bandeja' }))
        if ($mb -gt 900 -and -not $script:W.IsVisible -and -not $script:OperacaoAtual -and -not $script:ModoTeste) {
            Write-Log 'AVISO' ("Autocuidado: $mb MB na bandeja, reiniciando para liberar")
            Restart-App $true
        }
    } catch {}
})
$script:TimerAutocuidado.Start()
