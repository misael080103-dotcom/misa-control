# ================================================================
#  INICIALIZAÇÃO DO APP
# ================================================================
Set-Splash 'Quase pronto...'

# Erro dentro de um botão não derruba o app: vira aviso
$script:W.Dispatcher.Add_UnhandledException({
    $_.Handled = $true
    Write-ErroLog ($_.Exception.ToString())
    Set-Status ("Algo deu errado: " + $_.Exception.Message)
})

# Barra de título na cor do tema
$script:W.Add_SourceInitialized({
    Set-TituloCor
    # Aceitar arquivos arrastados do Explorer (jogos .exe)
    try { [Misa.Soltar]::Ligar((New-Object Windows.Interop.WindowInteropHelper($script:W)).Handle) } catch { Write-ErroLog ('Arrastar: ' + $_.Exception.Message) }
})

# Ícone da janela
$ico = $script:IcoMarca
if (-not (Test-Path $ico)) { $ico = Join-Path $script:AppDir 'misa.ico' }
if (Test-Path $ico) { try { $script:W.Icon = [Windows.Media.Imaging.BitmapFrame]::Create((New-Object Uri $ico)) } catch {} }
Update-MarcaInstalada
Update-TarefasSemJanela
$script:UI.TxtVersao.Text = "versão $($script:VersaoNome)" + $(if ($script:Beta) { ' beta' } else { '' })
if ($script:ModoTeste) { $script:UI.TxtVersao.Text = "versão $($script:Versao) · MODO TESTE"; $script:W.Title = 'Cloud Boost (modo teste)' }

# ---------------- Visual RGB do Modo Gamer ----------------
Set-VisualGamer ($script:TemaAtivo -eq 'gamer')

Add-Etapa 'modulos'
# ---------------- Estado inicial ----------------
Set-Splash 'Lendo o estado do Windows...'
$velho = Join-Path $script:BackupDir 'plano_energia.xml'
if (Test-Path $velho) { Remove-Item -LiteralPath $velho -Force -ErrorAction SilentlyContinue }
Write-Log 'INFO' ('Abrindo v' + $script:Versao + $(if (Test-Admin) { ' (administrador)' } else { ' (sem administrador)' }))
Update-EstadoTweaks
Add-Etapa 'estado_otimizacoes'
Start-PerfilPc
foreach ($gd in $script:GradesAuto) {
    try { $f = $script:W.FindName($gd[0]); if ($f) { $f.Tag = 'grade:' + $gd[1]; Set-EspacoGrade $f $gd[1] } } catch { Write-ErroLog ('Grades: ' + $_.Exception.Message) }
}
Add-Etapa 'grades'
try { Set-LarguraAuto $script:UI.ManutPanel 300 14 } catch {}
Initialize-RamPente
Update-Saudacao
Show-Modo (Get-ModoAtual)
Show-AutoRam
Add-Etapa 'estado_tweaks_score'
Update-Score | Out-Null

$script:Visitado['PagLimpeza'] = $true

Add-Etapa 'estado'
# O que não precisa estar pronto antes da janela aparecer fica para logo depois (abre mais rápido e sem engasgo)
$script:TimerDepoisAbrir = New-Object Windows.Threading.DispatcherTimer
$script:TimerDepoisAbrir.Interval = [TimeSpan]::FromMilliseconds(1200)
$script:TimerDepoisAbrir.Add_Tick({
    $this.Stop()
    $rel = [Diagnostics.Stopwatch]::StartNew()
    # Quantidade de pontos de restauração e o cálculo da limpeza (antes atrasavam a abertura)
    Start-Async -Work { try { return @{ N = @(Get-ComputerRestorePoint -ErrorAction Stop).Count } } catch { return @{ N = 0 } } } -Done {
        param($r)
        $n = 0; if ($r) { $n = $r.N }
        $script:UI.TxtPontos.Text = "$n pontos"
    }
    try { Start-ScanLimpeza } catch {}
    # Bibliotecas nativas de versões antigas (agora o nome vem do conteúdo, não da versão)
    foreach ($f in @(Get-ChildItem -LiteralPath $script:DataDir -Filter 'nativo_*.dll' -ErrorAction SilentlyContinue)) {
        if ($f.FullName -ne $script:DllNativo) { try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop } catch {} }
    }
    # Cópias antigas do app que ficaram rodando escondidas (versões antes da 5.4 não terminavam
    # o processo ao se reiniciar pela bandeja): este é o dono da trava, então qualquer outro é sobra
    if ($script:Mutex -and -not $script:ModoTeste) {
        try {
            $sobras = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction Stop | Where-Object {
                $_.ProcessId -ne $PID -and [string]$_.CommandLine -match 'MisaControl\.ps1' -and [string]$_.CommandLine -notmatch '-Teste' })
            foreach ($p in $sobras) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop } catch {} }
            if ($sobras.Count) { Write-Log 'INFO' ('Cópias antigas encerradas: ' + $sobras.Count) }
        } catch {}
    }
    # Coisas que não mudam o que aparece na primeira tela
    try { [void](Test-DefinicoesTweaks) } catch {}
    try { Save-PlanoOriginal } catch {}
    try { Load-VelHist } catch {}
    # Inicialização em cache para as dicas da Cloud IA
    try {
        $script:StartupItens = @{}
        $i = 0
        foreach ($it in @(Get-StartupItems)) { $script:StartupItens["s$i"] = $it; $i++ }
    } catch {}
    # Windows Update: registra o estado e avisa se as automáticas estão desligadas há muito tempo
    try {
        $ultima = $null
        try { $ultima = (New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastInstallationSuccessDate } catch {}
        $pend = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
        $twWu = $script:Tweaks | Where-Object { $_.Id -eq 'wu_desligado' } | Select-Object -First 1
        $desl = ($twWu -and (Test-Tweak $twWu))
        $dias = -1
        if ($ultima -and ([datetime]$ultima).Year -gt 2000) { $dias = [int]((Get-Date) - ([datetime]$ultima).ToLocalTime()).TotalDays }
        Write-Log 'INFO' ('Windows Update: automáticas ' + $(if ($desl) { 'DESLIGADAS' } else { 'ligadas' }) + ' | última instalação há ' + $dias + ' dias | reinício pendente=' + $pend)
        if ($desl -and $dias -ge 30) { Show-Toast ('O Windows está há ' + $dias + ' dias sem atualizar. Abra Configurações > Windows Update e clique em Verificar quando puder.') 'aviso' }
    } catch {}
    Start-AnaliseIa
    try { if (Test-Semanal) { [void](Write-ScriptRevisao) } } catch {}
    try { Update-Ganhos; Start-MedirBoot } catch { Write-ErroLog ('Ganhos: ' + $_.Exception.Message) }
    Write-Log 'INFO' ('Abertura (depois da janela): {0:N0} ms' -f $rel.Elapsed.TotalMilliseconds)
})

# Monitor contínuo
$script:PsMonitor = [powershell]::Create()
$script:PsMonitor.Runspace = New-RunspaceMisa
[void]$script:PsMonitor.AddScript($script:WorkMonitor.ToString())
[void]$script:PsMonitor.AddArgument($script:Sync)
$script:HMonitor = $script:PsMonitor.BeginInvoke()
$script:TimerUI.Start()
$script:TimerJob.Start()
$script:TimerInst.Start()
$script:TimerJogos.Start()

# Entrada suave quando a janela aparece; a abertura animada some
$script:W.Add_ContentRendered({
    $script:SplashSync.Fechar = $true
    Add-Etapa 'janela_na_tela'
    $total = ''; try { $total = (' | total desde o processo {0:N0}' -f ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalMilliseconds) } catch {}
    # Só as partes que demoraram (60 ms ou mais), com quanto cada uma levou
    $ant = 0.0; $lent = @()
    foreach ($e in $script:EtapasAbertura) {
        $pp = $e -split ' '; $ms = [double](($pp[-1]) -replace '[^\d]', '')
        if (($ms - $ant) -ge 60) { $lent += ('{0} {1:N0}' -f $pp[0], ($ms - $ant)) }
        $ant = $ms
    }
    Write-Log 'INFO' ('Abertura: janela em {0:N0} ms{1} | partes lentas: {2}' -f $ant, $total, ($lent -join ', '))
    $script:TimerDepoisAbrir.Start()
    $script:UI.Raiz.Opacity = 1
    $tt = New-Object Windows.Media.TranslateTransform
    $script:UI.Raiz.RenderTransform = $tt
    $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'
    $msA = 420; $msF = 380; if ($script:AberturaRapida) { $msA = 200; $msF = 180 } else { Set-Config 'abriu_antes' '1' }
    $a = New-Anim 14 0 $msA; $a.EasingFunction = $e
    $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $a)
    $f = New-Anim 0 1 $msF; $f.EasingFunction = $e
    try { $script:UI.Raiz.BeginAnimation([Windows.UIElement]::OpacityProperty, $f) } catch {}
    $this.Topmost = $true; $this.Topmost = $false
    $this.Activate()
    $script:TimerPosAbertura.Start()
    # Voltou de uma troca de estilo: abre na página onde a pessoa estava
    $volta = Get-Config 'voltar_pagina' ''
    if ($volta) { Set-Config 'voltar_pagina' '-'; try { if ($volta -ne '-') { $script:UI[$volta].IsChecked = $true } } catch {} }
})
# Depois que a janela assentou: liga o efeito do modo e avisa da revisão semanal
$script:TimerPosAbertura = New-Object Windows.Threading.DispatcherTimer
$script:TimerPosAbertura.Interval = [TimeSpan]::FromMilliseconds(700)
$script:TimerPosAbertura.Add_Tick({
    $this.Stop()
    # A janela já entrou: tira a camada da animação de entrada (letras nítidas)
    $script:UI.Raiz.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $script:UI.Raiz.Opacity = 1; $script:UI.Raiz.RenderTransform = $null
    Update-FxCard
    try { Set-LuzModo $true } catch {}
    $script:TimerAlivio.Start()
    try {
        $u = Get-UltimaRevisao
        if ($u) {
            $marca = $u.Data.ToString('yyyy-MM-dd HH:mm')
            if ((Get-Config 'revisao_vista' '') -ne $marca) {
                Set-Config 'revisao_vista' $marca
                Show-Toast ("Revisão semanal feita {0}, {1}: {2} liberados e o sistema conferido." -f $script:DiasLongos[$u.Data.DayOfWeek.ToString()], $u.Data.ToString('dd/MM'), (Format-Bytes $u.Lib))
            }
        }
    } catch {}
})
# Depois de abrir: devolve ao Windows a memória usada só para carregar o app
# (o PowerShell lê o script inteiro e monta a tela; isso não é mais necessário)
$script:TimerAlivio = New-Object Windows.Threading.DispatcherTimer
$script:TimerAlivio.Interval = [TimeSpan]::FromSeconds(8)
$script:TimerAlivio.Add_Tick({
    # Escondido na bandeja: devolve a memória ao Windows agora e depois a cada 10 min
    # (só enquanto continuar escondido, e só se tiver crescido)
    if ($script:W.IsVisible -and $script:W.WindowState -ne 'Minimized') { $this.Stop(); return }
    $this.Interval = [TimeSpan]::FromMinutes(10)
    try {
        $pr = [Diagnostics.Process]::GetCurrentProcess()
        $antes = [math]::Round($pr.WorkingSet64 / 1MB)
        if ($antes -gt 60) {
            [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()
            [void][Misa.Nativo]::EmptyWorkingSet($pr.Handle)
            $pr.Refresh()
            Write-Log 'INFO' ('Consumo na bandeja: {0} MB -> {1} MB de RAM' -f $antes, [math]::Round($pr.WorkingSet64 / 1MB))
        }
    } catch {}
})
# Minimizado: para as animações e devolve memória ao Windows (o app não pesa)
$script:W.Add_StateChanged({
    if ($this.WindowState -eq 'Minimized') {
        Set-PausaVisual $true
        $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(5000)
        $script:TimerAlivio.Interval = [TimeSpan]::FromSeconds(8); $script:TimerAlivio.Stop(); $script:TimerAlivio.Start()
        try { [GC]::Collect(); [void][Misa.Nativo]::EmptyWorkingSet([Diagnostics.Process]::GetCurrentProcess().Handle) } catch {}
    } else { $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(1000); Set-PausaVisual $false }
})
$script:W.Add_SizeChanged({ if ($script:PaginaAtual -eq 'PagPainel') { $script:TimerFxResize.Stop(); $script:TimerFxResize.Start() } })
$script:TimerFxResize = New-Object Windows.Threading.DispatcherTimer
$script:TimerFxResize.Interval = [TimeSpan]::FromMilliseconds(400)
$script:TimerFxResize.Add_Tick({ $this.Stop(); Update-FxCard })

$script:W.Add_Closing({
    if ($script:Reiniciando) { return }
    # Fechar a janela = continuar na bandeja (como antivírus e otimizadores fazem)
    if (-not $script:Saindo -and -not $script:ModoTeste -and (Get-Config 'bandeja' '1') -eq '1') {
        $_.Cancel = $true
        Hide-ParaBandeja
        return
    }
    if ($script:Job.Rodando -or $script:Inst.Rodando) {
        if (-not (Confirmar 'Uma tarefa ainda está rodando (manutenção ou instalação). Se fechar agora, ela pode ficar pela metade.' 'Fechar mesmo assim?' 'Fechar' 'Continuar aberto')) { $_.Cancel = $true }
    }
})
$script:W.Add_Closed({
    $script:Sync.Run = $false
    try { Save-Ganhos } catch {}
    try { Save-AmostraHist } catch {}
    $script:TimerUI.Stop()
    try { [void](Stop-Fps) } catch {}
    try { if ($script:Overlay) { $script:Overlay.Close() } } catch {}
    try { $script:IconeBandeja.Visible = $false; $script:IconeBandeja.Dispose() } catch {}
    $script:W.Dispatcher.InvokeShutdown()
})

# Abre a janela (ou só o ícone na bandeja, quando inicia com o Windows)
if ($script:IniciarNaBandeja) {
    $script:SplashSync.Fechar = $true
    Set-PausaVisual $true
    $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(3000)
    $script:TimerAlivio.Start()
    $script:TimerDepoisAbrir.Start()
} else {
    $script:W.Show()
}
[Windows.Threading.Dispatcher]::Run()
$script:SplashSync.Fechar = $true
try { $script:Mutex.ReleaseMutex() } catch {}
Start-Sleep -Milliseconds 300
[Environment]::Exit(0)
