# ================================================================
#  PÁGINAS: Limpeza, Manutenção, Instalar, Rede, Perfis, Restauração
# ================================================================

# ---------------- LIMPEZA ----------------
$script:LimpTam = @{}
$script:LimpChecks = @{}
$script:LimpTxt = @{}

$script:WorkScanLimpeza = {
    param($cats)
    $tam = @{}
    foreach ($c in $cats) {
        $soma = 0.0
        foreach ($p in $c.Paths) {
            if (-not $p -or $p.Length -lt 6 -or -not (Test-Path -LiteralPath $p)) { continue }
            if ($c.Filtro) { $arqs = Get-ChildItem -LiteralPath $p -Filter $c.Filtro -Force -File -ErrorAction SilentlyContinue }
            else { $arqs = Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue }
            $m = ($arqs | Measure-Object -Property Length -Sum).Sum
            if ($m) { $soma += [double]$m }
        }
        $tam[$c.Id] = $soma
    }
    return @{ Tam = $tam }
}
$script:WorkLimpar = {
    param($cats)
    foreach ($c in $cats) {
        if ($c.Id -eq 'wu') { Stop-Service -Name wuauserv, bits -Force -ErrorAction SilentlyContinue }
        if ($c.Id -eq 'do') { try { Delete-DeliveryOptimizationCache -Force -ErrorAction SilentlyContinue } catch {} }
        if ($c.Id -eq 'lixeira') { try { Clear-RecycleBin -Force -ErrorAction SilentlyContinue } catch {}; continue }
        foreach ($p in $c.Paths) {
            if (-not $p -or $p.Length -lt 6 -or -not (Test-Path -LiteralPath $p)) { continue }
            if ($c.Filtro) { Get-ChildItem -LiteralPath $p -Filter $c.Filtro -Force -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
            else { Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
        }
        if ($c.Id -eq 'wu') { Start-Service -Name bits, wuauserv -ErrorAction SilentlyContinue }
    }
    return @{ Ok = $true }
}

function Render-Limpeza {
    $p = $script:UI.LimpezaPanel
    $p.Children.Clear()
    $i = 0
    foreach ($c in $script:Limpeza) {
        if ($i -gt 0) { [void]$p.Children.Add((New-Separador)) }
        $i++
        $g = New-Linha
        $cb = New-Object Windows.Controls.CheckBox
        $cb.Style = $script:W.FindResource('Marca'); $cb.Margin = '0'
        $cb.IsChecked = $c.Padrao; $cb.Tag = $c.Id; $cb.VerticalContentAlignment = 'Top'
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '6,0,0,0'
        [void]$sp.Children.Add((New-Tb $c.Nome 14 'SemiBold'))
        [void]$sp.Children.Add((New-Tb $c.Desc 12.5 'Normal' '#8B93A1'))
        $cb.Content = $sp
        $cb.Add_Click({ Update-TotalLimpeza })
        $t = New-Tb '...' 14 'SemiBold' '#D9A441'; $t.VerticalAlignment = 'Center'; $t.Margin = '20,0,0,0'
        [Windows.Controls.Grid]::SetColumn($t, 1)
        [void]$g.Children.Add($cb); [void]$g.Children.Add($t)
        [void]$p.Children.Add($g)
        $script:LimpChecks[$c.Id] = $cb
        $script:LimpTxt[$c.Id] = $t
    }
}
function Update-TotalLimpeza {
    $tot = 0.0
    foreach ($id in $script:LimpTam.Keys) {
        if ($script:LimpChecks.ContainsKey($id) -and $script:LimpChecks[$id].IsChecked) { $tot += $script:LimpTam[$id] }
    }
    $script:UI.TxtLimpTotal.Text = Format-Bytes $tot
}
function Start-ScanLimpeza([scriptblock]$Depois = $null) {
    if ($script:LimpChecks.Count -eq 0) { Render-Limpeza }
    foreach ($t in $script:LimpTxt.Values) { $t.Text = '...' }
    $script:UI.TxtLimpTotal.Text = 'calculando...'
    $script:DepoisScan = $Depois
    Start-Async -Work $script:WorkScanLimpeza -Arg $script:Limpeza -Done {
        param($r)
        if ($r) { $script:LimpTam = $r.Tam }
        foreach ($id in $script:LimpTxt.Keys) { $script:LimpTxt[$id].Text = Format-Bytes ([double]$script:LimpTam[$id]) }
        Update-TotalLimpeza
        $padrao = 0.0
        foreach ($c in $script:Limpeza) { if ($c.Padrao) { $padrao += [double]$script:LimpTam[$c.Id] } }
        $script:UI.TxtLixo.Text = Format-Bytes $padrao
        if ($script:DepoisScan) { & $script:DepoisScan }
    }
}
$script:UI.BtnLimpScan.Add_Click({ Start-ScanLimpeza })
$script:UI.BtnRapLimpar.Add_Click({
    $sel = @($script:Limpeza | Where-Object { $_.Padrao })
    $tot = 0.0; foreach ($c in $sel) { $tot += [double]$script:LimpTam[$c.Id] }
    if (-not (Confirmar "Apaga temporários, caches do Windows Update, relatórios de erro e a lixeira. Seus arquivos e senhas não são tocados." ('Liberar ' + (Format-Bytes $tot) + '?') 'Limpar agora')) { return }
    $script:LimpAntes = $tot
    $script:LimpSel = $sel
    $script:UI.BtnRapLimpar.IsEnabled = $false
    Show-Toast 'Limpando...' 'info'
    Start-Async -Work $script:WorkLimpar -Arg $sel -Done {
        param($r)
        Start-ScanLimpeza {
            $depois = 0.0
            foreach ($c in $script:LimpSel) { $depois += [double]$script:LimpTam[$c.Id] }
            $lib = [math]::Max(0, $script:LimpAntes - $depois)
            $script:UI.BtnRapLimpar.IsEnabled = $true
            Write-Historico 'Limpeza rápida' (Format-Bytes $lib)
            Add-Ganho 'limpeza' $lib
            Show-Toast ("Limpeza rápida: " + (Format-Bytes $lib) + " liberados.")
        }
    }
})
$script:UI.BtnLimpRun.Add_Click({
    $sel = @($script:Limpeza | Where-Object { $script:LimpChecks[$_.Id].IsChecked })
    if ($sel.Count -eq 0) { Avisar 'Marque pelo menos um item para limpar.' 'Nada selecionado' 'aviso'; return }
    if (-not (Confirmar ("{0}`n`nIsso não pode ser desfeito." -f (($sel | ForEach-Object { '•  ' + $_.Nome }) -join "`n")) ('Apagar ' + $script:UI.TxtLimpTotal.Text + '?') 'Limpar')) { return }
    $script:LimpAntes = 0.0
    foreach ($c in $sel) { $script:LimpAntes += [double]$script:LimpTam[$c.Id] }
    $script:LimpSel = $sel
    $b = $script:UI.BtnLimpRun
    $b.IsHitTestVisible = $false; $script:UI.BtnLimpScan.IsEnabled = $false
    $b.Content = 'Limpando...'
    $script:UI.TxtLimpSub.Text = 'jogando fora...'
    Start-LixeiraAnim
    $script:LixoInicio = Get-Date
    Set-Status 'Limpando...'
    Start-Async -Work $script:WorkLimpar -Arg $sel -Done {
        param($r)
        Start-ScanLimpeza {
            $depois = 0.0
            foreach ($c in $script:LimpSel) { $depois += [double]$script:LimpTam[$c.Id] }
            $lib = [math]::Max(0, $script:LimpAntes - $depois)
            $script:LimpLib = $lib
            Write-Historico 'Limpeza' (Format-Bytes $lib)
            Add-Ganho 'limpeza' $lib
            # A lixeira anima pelo menos 2 s (limpeza rápida não corta a animação no meio)
            $falta = 2000 - ((Get-Date) - $script:LixoInicio).TotalMilliseconds
            $script:TimerFimLixo.Interval = [TimeSpan]::FromMilliseconds([math]::Max(30, $falta))
            $script:TimerFimLixo.Start()
        }
    }
})

$script:TimerFimLixo = New-Object Windows.Threading.DispatcherTimer
$script:TimerFimLixo.Add_Tick({
    $this.Stop()
    $b = $script:UI.BtnLimpRun
    $b.IsHitTestVisible = $true; $b.Content = 'Limpar selecionados'; $script:UI.BtnLimpScan.IsEnabled = $true
    Stop-LixeiraAnim
    $lib = $script:LimpLib
    $script:UI.TxtLimpSub.Text = ((Format-Bytes $lib) + ' liberados agora. O que sobrou está em uso.')
    Show-Toast ("Limpeza concluída: " + (Format-Bytes $lib) + " liberados. O que sobrou está em uso por algum programa.")
})
# ---------- Lixeira animada (os lixinhos caem dentro enquanto limpa) ----------
function Start-LixeiraAnim {
    $o = $script:UI
    $cv = $o.LixoCaindo
    Stop-Fx $cv
    $e = New-Object Windows.Media.Animation.BackEase; $e.EasingMode = 'EaseOut'; $e.Amplitude = 0.6
    $a = New-Anim 0 -60 380; $a.EasingFunction = $e
    $o.LixoGiro.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    $o.LixoOk.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $o.LixoOk.Opacity = 0
    $cores = @('#D9A441', '#8B93A1', '#5AA9F0', '#F0616D', '#3DD68C', '#C9CED8')
    $r = $script:Rnd
    for ($i = 0; $i -lt 8; $i++) {
        $p = New-Object Windows.Shapes.Rectangle
        $p.Width = 6 + $r.Next(5); $p.Height = 7 + $r.Next(5); $p.RadiusX = 1.5; $p.RadiusY = 1.5
        $p.Fill = Brush $cores[$r.Next($cores.Count)]
        $p.RenderTransformOrigin = '0.5,0.5'
        $tg = New-Object Windows.Media.TransformGroup
        $rt = New-Object Windows.Media.RotateTransform 0; $tt = New-Object Windows.Media.TranslateTransform 0, 0
        [void]$tg.Children.Add($rt); [void]$tg.Children.Add($tt); $p.RenderTransform = $tg
        [Windows.Controls.Canvas]::SetLeft($p, 24 + $r.Next(20)); [Windows.Controls.Canvas]::SetTop($p, -26)
        [void]$cv.Children.Add($p)
        $dur = 620 + $r.Next(260)
        $ini = [TimeSpan]::FromMilliseconds($i * 110)
        $cai = New-Anim 0 50 $dur; $cai.BeginTime = $ini; $cai.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $ez = New-Object Windows.Media.Animation.QuadraticEase; $ez.EasingMode = 'EaseIn'; $cai.EasingFunction = $ez
        $gira = New-Anim 0 (180 + $r.Next(180)) $dur; $gira.BeginTime = $ini; $gira.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $op = New-AnimChaves @(0, 1, 1, 0) @(0, 0.15, 0.72, 1) $dur; $op.BeginTime = $ini; $op.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        foreach ($par in @(@($tt, [Windows.Media.TranslateTransform]::YProperty, $cai), @($rt, [Windows.Media.RotateTransform]::AngleProperty, $gira), @($p, [Windows.UIElement]::OpacityProperty, $op))) {
            $par[0].BeginAnimation($par[1], $par[2])
            [void]$cv.Tag.Add(@($par[0], $par[1]))
        }
    }
    # A lixeira dá umas tremidinhas enquanto enche
    $tr = New-Object Windows.Media.TranslateTransform
    $grp = New-Object Windows.Media.TransformGroup
    [void]$grp.Children.Add((New-Object Windows.Media.ScaleTransform 0.86, 0.86)); [void]$grp.Children.Add($tr)
    $o.Lixeira.RenderTransform = $grp
    $sh = New-Anim -1.2 1.2 90; $sh.AutoReverse = $true; $sh.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($sh, 30)
    $tr.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $sh)
}
function Stop-LixeiraAnim {
    $o = $script:UI
    # Os lixinhos somem devagar em vez de sumir de uma vez
    $fd = New-Anim 1 0 320
    $fd.Add_Completed({ Stop-Fx $script:UI.LixoCaindo; $script:UI.LixoCaindo.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $script:UI.LixoCaindo.Opacity = 1 })
    $o.LixoCaindo.BeginAnimation([Windows.UIElement]::OpacityProperty, $fd)
    try { $o.Lixeira.RenderTransform.Children[1].BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null) } catch {}
    $e = New-Object Windows.Media.Animation.BounceEase; $e.EasingMode = 'EaseOut'; $e.Bounces = 2
    $a = New-Anim -60 0 520; $a.EasingFunction = $e
    $o.LixoGiro.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    $ok = New-AnimChaves @(0, 1, 1, 0) @(0, 0.12, 0.8, 1) 2200
    $o.LixoOk.BeginAnimation([Windows.UIElement]::OpacityProperty, $ok)
    $be = New-Object Windows.Media.Animation.BackEase; $be.EasingMode = 'EaseOut'; $be.Amplitude = 0.8
    $sc = New-Anim 0.3 1 420; $sc.EasingFunction = $be
    $o.LixoOkEscala.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $sc)
    $o.LixoOkEscala.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $sc)
}

# ---------------- MANUTENÇÃO ----------------
$script:Manut = @(
    @{ T = 'Revisão completa'; D = 'Verifica o disco, repara a imagem do Windows (DISM) e os arquivos do sistema (SFC), nessa ordem. Leva de 15 a 40 minutos.'
       C = @'
Write-Host '[1/3] Verificando o disco...' -ForegroundColor Cyan
chkdsk $env:SystemDrive /scan
Write-Host ''
Write-Host '[2/3] Reparando a imagem do Windows (DISM)...' -ForegroundColor Cyan
DISM /Online /Cleanup-Image /RestoreHealth
Write-Host ''
Write-Host '[3/3] Verificando os arquivos do sistema (SFC)...' -ForegroundColor Cyan
sfc /scannow
'@ },
    @{ T = 'Reparar arquivos do sistema'; D = 'SFC: confere cada arquivo do Windows e troca os corrompidos pela cópia original.'
       C = 'sfc /scannow' },
    @{ T = 'Reparar imagem do Windows'; D = 'DISM: conserta a "fonte" que o SFC usa. Rode se o SFC disser que não conseguiu reparar.'
       C = 'DISM /Online /Cleanup-Image /RestoreHealth' },
    @{ T = 'Verificar disco'; D = 'CHKDSK em modo online: procura erros no sistema de arquivos sem precisar reiniciar.'
       C = 'chkdsk $env:SystemDrive /scan' },
    @{ T = 'Limpar componentes antigos'; D = 'Remove versões antigas de atualizações guardadas pelo Windows. Costuma liberar alguns GB.'
       C = 'DISM /Online /Cleanup-Image /StartComponentCleanup' },
    @{ T = 'Otimizar disco'; D = 'Em SSD manda o TRIM; em HD desfragmenta. O Windows escolhe sozinho o certo.'
       C = 'Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq ''Fixed'' } | ForEach-Object { Write-Host (''Unidade '' + $_.DriveLetter + '':'') -ForegroundColor Cyan; Optimize-Volume -DriveLetter $_.DriveLetter -Verbose }' },
    @{ T = 'Resetar a rede'; D = 'Limpa o cache de DNS e reinicia a pilha de rede (Winsock e TCP/IP). Resolve internet que conecta mas não navega. Reinicie depois.'
       C = @'
ipconfig /flushdns
netsh winsock reset
netsh int ip reset
Write-Host ''
Write-Host 'Reinicie o PC para terminar.' -ForegroundColor Yellow
'@ },
    @{ T = 'Consertar o Windows Update'; D = 'Para os serviços de atualização, renomeia os caches corrompidos e liga tudo de novo. Para quando a atualização trava ou dá erro.'
       C = @'
Stop-Service -Name wuauserv, bits, cryptsvc -Force -ErrorAction SilentlyContinue
$sd = Join-Path $env:SystemRoot 'SoftwareDistribution'
$cr = Join-Path $env:SystemRoot 'System32\catroot2'
Remove-Item ($sd + '.old') -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item ($cr + '.old') -Recurse -Force -ErrorAction SilentlyContinue
Rename-Item $sd 'SoftwareDistribution.old' -ErrorAction SilentlyContinue
Rename-Item $cr 'catroot2.old' -ErrorAction SilentlyContinue
Start-Service -Name cryptsvc, bits, wuauserv -ErrorAction SilentlyContinue
Write-Host 'Pronto. Abra o Windows Update e procure atualizações de novo.' -ForegroundColor Yellow
'@ },
    @{ T = 'Recriar cache de ícones'; D = 'Para ícones em branco ou errados. A barra de tarefas some por alguns segundos.'
       C = @'
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
Remove-Item (Join-Path $env:LOCALAPPDATA 'IconCache.db') -Force -ErrorAction SilentlyContinue
Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer') -Filter 'iconcache_*.db' -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
Start-Process explorer.exe
'@ },
    @{ T = 'Relatório da bateria'; D = 'Gera o relatório oficial do Windows com a capacidade real e o histórico de uso da bateria, e abre no navegador.'
       C = @'
$arq = Join-Path (Join-Path $env:USERPROFILE 'Downloads') 'Relatorio da bateria.html'
powercfg /batteryreport /output "$arq"
if (Test-Path $arq) { Start-Process $arq; Write-Host "Salvo na pasta Downloads." }
'@ }
)
function Render-Manut {
    $script:UI.ChkSemanal.IsChecked = (Test-Semanal $true)
    Render-Semanal
    $p = $script:UI.ManutPanel
    $p.Children.Clear()
    $i = 0
    foreach ($m in $script:Manut) {
        $card = New-Card
        $card.Width = 340; $card.Margin = '0,0,14,14'
        $sp = New-Object Windows.Controls.DockPanel
        $b = New-Btn 'Executar' ($i -eq 0) $i {
            $item = $script:Manut[[int]$this.Tag]
            [void](Start-Tarefa $item.T $item.C)
        }
        $b.HorizontalAlignment = 'Left'; $b.Margin = '0,12,0,0'
        [Windows.Controls.DockPanel]::SetDock($b, 'Bottom')
        [void]$sp.Children.Add($b)
        $tx = New-Object Windows.Controls.StackPanel
        [void]$tx.Children.Add((New-Tb $m.T 15 'SemiBold'))
        $d = New-Tb $m.D 12.5 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'
        [void]$tx.Children.Add($d)
        [void]$sp.Children.Add($tx)
        $card.Child = $sp
        $card.Height = 190
        [void]$p.Children.Add($card)
        $i++
    }
    Update-LarguraAuto $p
}

$script:TarefaNome = 'Misa Control - Revisao semanal'
function Test-Semanal([bool]$Atualizar = $false) {
    if ($Atualizar -or $null -eq $script:SemanalCache) { $script:SemanalCache = [bool](Get-ScheduledTask -TaskName $script:TarefaNome -ErrorAction SilentlyContinue) }
    return $script:SemanalCache
}
$script:UI.ChkSemanal.Add_Click({
    try {
        if ($this.IsChecked) {
            Register-Semanal
            Write-Historico 'Revisão semanal ligada' ''
        } else {
            Unregister-ScheduledTask -TaskName $script:TarefaNome -Confirm:$false -ErrorAction SilentlyContinue
            Write-Historico 'Revisão semanal desligada' ''
            Show-Toast 'Revisão semanal desligada.' 'info'
        }
    } catch { Set-Status ("Erro: " + $_.Exception.Message) }
    $this.IsChecked = (Test-Semanal $true)
    Update-SemanalTexto
})

# ---------------- REDE ----------------
$script:WorkPing = {
    param($a)
    $p = New-Object System.Net.NetworkInformation.Ping
    $tempos = New-Object System.Collections.ArrayList
    $perdidos = 0
    for ($i = 0; $i -lt $a.N; $i++) {
        try {
            $r = $p.Send($a.Host, 1500)
            if ($r.Status -eq 'Success') { [void]$tempos.Add([double]$r.RoundtripTime) } else { $perdidos++ }
        } catch { $perdidos++ }
        Start-Sleep -Milliseconds 150
    }
    $res = @{ N = $a.N; Perdidos = $perdidos; Host = $a.Host }
    if ($tempos.Count -gt 0) {
        $res.Media = ($tempos | Measure-Object -Average).Average
        $res.Min = ($tempos | Measure-Object -Minimum).Minimum
        $res.Max = ($tempos | Measure-Object -Maximum).Maximum
        $j = 0.0; for ($k = 1; $k -lt $tempos.Count; $k++) { $j += [math]::Abs($tempos[$k] - $tempos[$k - 1]) }
        if ($tempos.Count -gt 1) { $res.Jitter = $j / ($tempos.Count - 1) } else { $res.Jitter = 0 }
    }
    return $res
}
$script:UI.BtnPing.Add_Click({
    $alvo = $script:UI.TxtPingHost.Text.Trim()
    if (-not $alvo) { return }
    $script:UI.BtnPing.IsEnabled = $false
    $script:UI.TxtPingRes.Text = 'Testando (uns 10 segundos)...'
    Start-Async -Work $script:WorkPing -Arg @{ Host = $alvo; N = 40 } -Done {
        param($r)
        $script:UI.BtnPing.IsEnabled = $true
        if (-not $r -or $null -eq $r.Media) { $script:UI.TxtPingRes.Text = 'Nenhuma resposta. Confira o endereço ou a conexão.'; $script:UI.TxtPingRes.Foreground = Brush '#F0616D'; return }
        $perda = 100 * $r.Perdidos / $r.N
        $v = 'Conexão estável.'; $cor = '#3DD68C'
        if ($r.Media -gt 80 -or $r.Jitter -gt 15) { $v = 'Atraso ou variação altos: em Wi-Fi, chegue mais perto do roteador ou use cabo.'; $cor = '#D9A441' }
        if ($perda -gt 1) { $v = 'Perda de pacotes! Isso causa travadas. Teste no cabo: se continuar, o problema é do provedor.'; $cor = '#F0616D' }
        $script:UI.TxtPingRes.Text = ("Média {0:N0} ms   ·   Mín {1:N0} ms   ·   Máx {2:N0} ms   ·   Jitter {3:N1} ms   ·   Perda {4:N1}% ({5} de {6})`n{7}" -f $r.Media, $r.Min, $r.Max, $r.Jitter, $perda, $r.Perdidos, $r.N, $v)
        $script:UI.TxtPingRes.Foreground = Brush $cor
    }
})

function Get-AdaptadoresAtivos { return @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }) }
$script:WorkDns = {
    $l = @()
    foreach ($a in @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        $d = (Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
        $l += ("{0}: {1}" -f $a.Name, (($d | Select-Object -First 2) -join ', '))
    }
    return @{ L = $l }
}
function Load-Dns {
    if (-not $script:UI.TxtDnsAtual.Text) { $script:UI.TxtDnsAtual.Text = 'Lendo o DNS atual...' }
    Start-Async -Work $script:WorkDns -Done {
        param($r)
        $l = @(); if ($r) { $l = @($r.L) }
        if ($l.Count -eq 0) { $script:UI.TxtDnsAtual.Text = 'Nenhuma conexão ativa.' }
        else { $script:UI.TxtDnsAtual.Text = 'DNS atual  ·  ' + ($l -join '   |   ') }
    }
}
function Set-Dns($servidores, [string]$Rotulo) {
    foreach ($a in (Get-AdaptadoresAtivos)) {
        if ($servidores) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $servidores -ErrorAction SilentlyContinue }
        else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue }
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    Write-Historico 'DNS' $Rotulo
    Load-Dns
    Show-Toast "DNS agora: $Rotulo."
}
$script:UI.BtnDnsCf.Add_Click({ Set-Dns @('1.1.1.1', '1.0.0.1') 'Cloudflare' })
$script:UI.BtnDnsGoogle.Add_Click({ Set-Dns @('8.8.8.8', '8.8.4.4') 'Google' })
$script:UI.BtnDnsAuto.Add_Click({ Set-Dns $null 'automático (do roteador)' })
$script:UI.BtnDnsFlush.Add_Click({ Clear-DnsClientCache -ErrorAction SilentlyContinue; Show-Toast 'Cache de DNS limpo.' })

# ---------------- PERFIS ----------------
function Set-Perfil($ids, [string]$Nome) {
    Set-Status "Aplicando perfil $Nome..."
    foreach ($t in $script:Tweaks) {
        $quer = ($ids -contains $t.Id)
        $tem = Test-Tweak $t
        try {
            if ($quer -and -not $tem) { Invoke-Tweak $t }
            elseif (-not $quer -and (Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml')))) { Undo-Tweak $t }
        } catch {}
    }
    Write-Historico 'Perfil aplicado' $Nome
    Update-Score | Out-Null
    if ($script:Visitado['PagTweaks']) { Render-Tweaks }
    Show-Toast "Perfil $Nome aplicado."
}
$script:UI.BtnPerfRec.Add_Click({
    if (Confirmar 'Liga as mesmas otimizações do Boost e desliga as que não fazem parte dele.' 'Aplicar o perfil Recomendado?' 'Aplicar') { Set-Perfil @($script:Tweaks | Where-Object { $_.Rec } | ForEach-Object { $_.Id }) 'Recomendado' }
})
$script:UI.BtnPerfMax.Add_Click({
    if (Confirmar "Além do Recomendado: sem transparência, sem Inicialização Rápida e apps da Loja bloqueados em segundo plano.`n`nAtenção: o WhatsApp da Loja deixa de notificar com a janela fechada." 'Aplicar Desempenho máximo?' 'Aplicar') {
        Set-Perfil (@($script:Tweaks | Where-Object { $_.Rec } | ForEach-Object { $_.Id }) + @('transparencia', 'inicio_rapido', 'apps_fundo')) 'Desempenho máximo'
    }
})
$script:UI.BtnPerfOrig.Add_Click({ if (Confirmar 'Desfaz tudo o que o Misa Control aplicou nas otimizações.' 'Voltar ao Windows original?' 'Voltar ao original') { Set-Perfil @() 'Windows original' } })

function Load-Perfis {
    $p = $script:UI.PerfisPanel
    $p.Children.Clear()
    $arqs = @(Get-ChildItem -LiteralPath $script:PerfilDir -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
    if ($arqs.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum perfil salvo. Deixe as otimizações do seu jeito e salve aqui.' 13 'Normal' '#8B93A1')); return }
    foreach ($a in $arqs) {
        try { $j = Get-Content -LiteralPath $a.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
        $g = New-Linha; $g.Margin = '0,6,0,6'
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Tb ([string]$j.Nome) 14 'SemiBold'))
        [void]$sp.Children.Add((New-Tb ("{0} ajustes  ·  salvo em {1}" -f @($j.Ids).Count, $j.Data) 12.5 'Normal' '#8B93A1'))
        $bt = New-Object Windows.Controls.StackPanel; $bt.Orientation = 'Horizontal'; $bt.VerticalAlignment = 'Center'
        [void]$bt.Children.Add((New-Btn 'Aplicar' $true $a.FullName {
            $j = Get-Content -LiteralPath $this.Tag -Raw -Encoding UTF8 | ConvertFrom-Json
            if (Confirmar ("Liga os {0} ajustes deste perfil e volta o resto ao original." -f @($j.Ids).Count) ("Aplicar o perfil {0}?" -f $j.Nome) 'Aplicar') { Set-Perfil @($j.Ids) ([string]$j.Nome) }
        }))
        [void]$bt.Children.Add((New-Btn 'Exportar' $false $a.FullName {
            $dlg = New-Object Microsoft.Win32.SaveFileDialog
            $dlg.Filter = 'Perfil Misa Control (*.json)|*.json'; $dlg.FileName = [IO.Path]::GetFileName($this.Tag)
            if ($dlg.ShowDialog() -eq $true) { Copy-Item -LiteralPath $this.Tag -Destination $dlg.FileName -Force; Set-Status 'Perfil exportado.' }
        }))
        $bx = New-Btn 'Excluir' $false $a.FullName {
            if (Confirmar 'O arquivo do perfil é apagado. As otimizações ligadas agora continuam como estão.' 'Excluir este perfil?' 'Excluir') { Remove-Item -LiteralPath $this.Tag -Force; Load-Perfis }
        }
        $bx.Margin = '0'
        [void]$bt.Children.Add($bx)
        [Windows.Controls.Grid]::SetColumn($bt, 1)
        [void]$g.Children.Add($sp); [void]$g.Children.Add($bt)
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnPerfSalvar.Add_Click({
    $nome = $script:UI.TxtPerfNome.Text.Trim()
    if (-not $nome) { Avisar 'Dê um nome ao perfil (ex.: Ao vivo, Jogos, Bateria).' 'Falta o nome' 'aviso'; return }
    $seguro = ($nome -replace '[\\/:*?"<>|]', '_')
    $ids = @($script:Tweaks | Where-Object { Test-Tweak $_ } | ForEach-Object { $_.Id })
    $obj = [ordered]@{ Nome = $nome; Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Ids = $ids }
    $json = ConvertTo-Json -InputObject $obj -Depth 3
    [IO.File]::WriteAllText((Join-Path $script:PerfilDir ($seguro + '.json')), $json, (New-Object System.Text.UTF8Encoding($false)))
    $script:UI.TxtPerfNome.Text = ''
    Show-Toast "Perfil $nome salvo com $($ids.Count) ajustes."
    Load-Perfis
})
$script:UI.BtnPerfImport.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Perfil Misa Control (*.json)|*.json'
    if ($dlg.ShowDialog() -ne $true) { return }
    try {
        $j = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $j.Nome -or $null -eq $j.Ids) { throw 'arquivo inválido' }
        Copy-Item -LiteralPath $dlg.FileName -Destination (Join-Path $script:PerfilDir ([IO.Path]::GetFileName($dlg.FileName))) -Force
        Load-Perfis
        Set-Status 'Perfil importado.'
    } catch { Avisar 'Esse arquivo não é um perfil do Misa Control.' 'Arquivo inválido' 'erro' }
})

# ---------------- RESTAURAÇÃO ----------------
function Load-Historico {
    $p = $script:UI.HistPanel
    $p.Children.Clear()
    $h = @(Get-Historico)
    if ($h.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nada registrado ainda.' 13 'Normal' '#8B93A1')); return }
    $ult = @($h | Select-Object -Last 150)
    [array]::Reverse($ult)
    foreach ($l in $ult) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,3,0,3'
        foreach ($w in @('130', '190', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $a = New-Tb $l.Data 12.5 'Normal' '#6E7684'
        $cor = '#ECEEF2'; if ($l.Acao -like 'Desfeito*') { $cor = '#5AA9F0' } elseif ($l.Acao -like 'Aplicado*') { $cor = '#3DD68C' }
        $b = New-Tb $l.Acao 12.5 'SemiBold' $cor
        $c3 = New-Tb $l.Item 12.5 'Normal' '#C9CED8'
        [Windows.Controls.Grid]::SetColumn($b, 1); [Windows.Controls.Grid]::SetColumn($c3, 2)
        [void]$g.Children.Add($a); [void]$g.Children.Add($b); [void]$g.Children.Add($c3)
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnRestUndoAll.Add_Click($script:BtnUndoAllAcao)
$script:UI.BtnRestPonto.Add_Click({
    $script:UI.BtnRestPonto.IsEnabled = $false
    Show-Toast 'Criando ponto de restauração...' 'info'
    Start-PontoRestauracao 'Misa Control - ponto manual' {
        param($ok)
        $script:UI.BtnRestPonto.IsEnabled = $true
        if ($ok) { Show-Toast 'Ponto de restauração criado.' } else { Avisar 'O Windows não conseguiu criar o ponto agora.' 'Não deu certo' 'aviso' }
    }
})
$script:UI.BtnRestRstrui.Add_Click({ Start-Process 'rstrui.exe' })
