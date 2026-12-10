# ================================================================
#  EFEITOS DOS MODOS: plantinhas (Economia), ventinho (Equilíbrio),
#  raios (Desempenho), chamas (Turbo) e brilhos RGB (Gamer).
#  Leves: poucas formas, 30 quadros por segundo e tudo para quando
#  o app está minimizado ou fora do Painel.
# ================================================================
$script:Rnd = New-Object System.Random
$script:FxGeo = @{
    folha  = [Windows.Media.Geometry]::Parse('M0,10 C0,3 6,0 13,0 C13,7 8,12 0,10 Z M1.5,9 L10,2.6')
    vento  = [Windows.Media.Geometry]::Parse('M0,6 C14,0 26,0 40,6 S66,12 80,6')
    voltaV = [Windows.Media.Geometry]::Parse('M0,8 C16,8 34,8 44,4 C52,1 54,-5 48,-6 C43,-7 41,-1 46,1')
    raio   = [Windows.Media.Geometry]::Parse('M7,0 L0,11 L5,11 L2,20 L12,7 L7,7 L10,0 Z')
    chama  = [Windows.Media.Geometry]::Parse('M6,0 C9,5 12,8 12,12 C12,16 9,18 6,18 C3,18 0,16 0,12 C0,8 3,5 6,0 Z')
    brilho = [Windows.Media.Geometry]::Parse('M6,0 L7.4,4.6 L12,6 L7.4,7.4 L6,12 L4.6,7.4 L0,6 L4.6,4.6 Z')
}
foreach ($g in $script:FxGeo.Values) { $g.Freeze() }
$script:FxCores = @{
    economia   = @('#34D27F', '#55DE97', '#7BEAAF', '#22A862')
    equilibrio = @('#6DAEFF', '#93C5FF', '#4C9BFF')
    desempenho = @('#F8D24E', '#FBDF7C', '#F5C523')
    turbo      = @('#F2475A', '#FF7A3D', '#FFB13B', '#F56A7A')
    gamer      = @('#FF2BD6', '#7B5CFF', '#00E5FF', '#2BFF88', '#FFD12B')
}

function New-AnimChaves([double[]]$Valores, [double[]]$Pontos, [int]$Ms) {
    $a = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($Ms))
    for ($i = 0; $i -lt $Valores.Count; $i++) {
        $k = New-Object Windows.Media.Animation.LinearDoubleKeyFrame
        $k.Value = $Valores[$i]; $k.KeyTime = [Windows.Media.Animation.KeyTime]::FromPercent($Pontos[$i])
        [void]$a.KeyFrames.Add($k)
    }
    return $a
}

function New-FxForma([string]$Modo, [double]$Tam) {
    $r = $script:Rnd
    $cores = $script:FxCores[$Modo]
    $cor = $cores[$r.Next($cores.Count)]
    $p = New-Object Windows.Shapes.Path
    $p.Stretch = 'Uniform'
    switch ($Modo) {
        'economia' {
            $p.Data = $script:FxGeo.folha; $p.Fill = Brush $cor; $p.Stroke = Brush '#1F7A4A'; $p.StrokeThickness = 0.8
            $p.Width = $Tam; $p.Height = $Tam
        }
        'equilibrio' {
            if ($r.NextDouble() -lt 0.55) { $p.Data = $script:FxGeo.vento } else { $p.Data = $script:FxGeo.voltaV }
            $p.Stroke = Brush $cor; $p.StrokeThickness = [math]::Max(1.6, $Tam / 9)
            $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'
            $p.Width = $Tam * 4.2; $p.Height = $Tam * 0.9
        }
        'desempenho' { $p.Data = $script:FxGeo.raio; $p.Fill = Brush $cor; $p.Width = $Tam * 0.65; $p.Height = $Tam }
        'turbo'      { $p.Data = $script:FxGeo.chama; $p.Fill = Brush $cor; $p.Width = $Tam * 0.65; $p.Height = $Tam }
        default      { $p.Data = $script:FxGeo.brilho; $p.Fill = Brush $cor; $p.Width = $Tam; $p.Height = $Tam }
    }
    $p.RenderTransformOrigin = '0.5,0.5'
    return $p
}

function Start-FxParticula($Canvas, [string]$Modo, [double]$W, [double]$H, [double]$Tam, [bool]$Loop, [int]$Atraso, [int]$Fps) {
    $r = $script:Rnd
    if (-not ($Canvas.Tag -is [System.Collections.ArrayList])) { $Canvas.Tag = New-Object System.Collections.ArrayList }
    $p = New-FxForma $Modo $Tam
    $tg = New-Object Windows.Media.TransformGroup
    $sc = New-Object Windows.Media.ScaleTransform 1, 1
    $rt = New-Object Windows.Media.RotateTransform 0
    $tt = New-Object Windows.Media.TranslateTransform 0, 0
    [void]$tg.Children.Add($sc); [void]$tg.Children.Add($rt); [void]$tg.Children.Add($tt)
    $p.RenderTransform = $tg
    $p.Opacity = 0
    [void]$Canvas.Children.Add($p)
    $X = [Windows.Media.TranslateTransform]::XProperty; $Y = [Windows.Media.TranslateTransform]::YProperty
    $SX = [Windows.Media.ScaleTransform]::ScaleXProperty; $SY = [Windows.Media.ScaleTransform]::ScaleYProperty
    $ANG = [Windows.Media.RotateTransform]::AngleProperty; $OP = [Windows.UIElement]::OpacityProperty
    $lista = New-Object System.Collections.ArrayList
    switch ($Modo) {
        'economia' {
            [Windows.Controls.Canvas]::SetLeft($p, $r.NextDouble() * [math]::Max(1, $W - $Tam))
            [Windows.Controls.Canvas]::SetTop($p, $H)
            $dur = 2800 + $r.Next(1400)
            $sobe = New-Anim 0 (-($H * 0.55 + $r.NextDouble() * $H * 0.55)) $dur
            $e = New-Object Windows.Media.Animation.SineEase; $e.EasingMode = 'EaseOut'; $sobe.EasingFunction = $e
            [void]$lista.Add(@($tt, $Y, $sobe, $true))
            $bal = New-Anim (-6 - $r.Next(8)) (6 + $r.Next(8)) (700 + $r.Next(500)); $bal.AutoReverse = $true; $bal.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            [void]$lista.Add(@($tt, $X, $bal, $false))
            $gira = New-Anim (-40 + $r.Next(20)) (20 + $r.Next(30)) (900 + $r.Next(500)); $gira.AutoReverse = $true; $gira.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            [void]$lista.Add(@($rt, $ANG, $gira, $false))
            [void]$lista.Add(@($p, $OP, (New-AnimChaves @(0, 0.85, 0.85, 0) @(0, 0.18, 0.7, 1) $dur), $true))
            $cresce = New-Anim 0.4 1 ($dur / 2); [void]$lista.Add(@($sc, $SX, $cresce, $true)); [void]$lista.Add(@($sc, $SY, $cresce.Clone(), $true))
        }
        'equilibrio' {
            $larg = $Tam * 4.2
            [Windows.Controls.Canvas]::SetLeft($p, - $larg)
            [Windows.Controls.Canvas]::SetTop($p, $r.NextDouble() * [math]::Max(1, $H - $Tam))
            $dur = 1700 + $r.Next(1100)
            $vai = New-Anim 0 ($W + $larg * 1.3) $dur
            $e = New-Object Windows.Media.Animation.SineEase; $e.EasingMode = 'EaseInOut'; $vai.EasingFunction = $e
            [void]$lista.Add(@($tt, $X, $vai, $true))
            $onda = New-Anim (-4) 5 (600 + $r.Next(300)); $onda.AutoReverse = $true; $onda.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            [void]$lista.Add(@($tt, $Y, $onda, $false))
            [void]$lista.Add(@($p, $OP, (New-AnimChaves @(0, 0.8, 0.8, 0) @(0, 0.25, 0.7, 1) $dur), $true))
        }
        'desempenho' {
            [Windows.Controls.Canvas]::SetLeft($p, $r.NextDouble() * [math]::Max(1, $W - $Tam))
            [Windows.Controls.Canvas]::SetTop($p, $r.NextDouble() * [math]::Max(1, $H - $Tam))
            $dur = 1300 + $r.Next(900)
            [void]$lista.Add(@($p, $OP, (New-AnimChaves @(0, 1, 0.15, 1, 0.9, 0, 0) @(0, 0.06, 0.12, 0.18, 0.32, 0.45, 1) $dur), $true))
            $pop = New-AnimChaves @(0.5, 1.15, 1, 1) @(0, 0.1, 0.25, 1) $dur
            [void]$lista.Add(@($sc, $SX, $pop, $true)); [void]$lista.Add(@($sc, $SY, $pop.Clone(), $true))
            $rt.Angle = -15 + $r.Next(30)
        }
        'turbo' {
            [Windows.Controls.Canvas]::SetLeft($p, $r.NextDouble() * [math]::Max(1, $W - $Tam))
            [Windows.Controls.Canvas]::SetTop($p, $H)
            $dur = 900 + $r.Next(700)
            $sobe = New-Anim 0 (-($H * 0.5 + $r.NextDouble() * $H * 0.6)) $dur
            $e = New-Object Windows.Media.Animation.QuadraticEase; $e.EasingMode = 'EaseIn'; $sobe.EasingFunction = $e
            [void]$lista.Add(@($tt, $Y, $sobe, $true))
            $enc = New-Anim 1.1 0.3 $dur; [void]$lista.Add(@($sc, $SX, $enc, $true)); [void]$lista.Add(@($sc, $SY, $enc.Clone(), $true))
            $trem = New-Anim (-8) 8 (120 + $r.Next(80)); $trem.AutoReverse = $true; $trem.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            [void]$lista.Add(@($rt, $ANG, $trem, $false))
            [void]$lista.Add(@($p, $OP, (New-AnimChaves @(0, 0.95, 0.7, 0) @(0, 0.1, 0.6, 1) $dur), $true))
        }
        default {
            [Windows.Controls.Canvas]::SetLeft($p, $r.NextDouble() * [math]::Max(1, $W - $Tam))
            [Windows.Controls.Canvas]::SetTop($p, $r.NextDouble() * [math]::Max(1, $H - $Tam))
            $dur = 1200 + $r.Next(900)
            $pis = New-AnimChaves @(0, 1.25, 0, 0) @(0, 0.3, 0.6, 1) $dur
            [void]$lista.Add(@($sc, $SX, $pis, $true)); [void]$lista.Add(@($sc, $SY, $pis.Clone(), $true))
            [void]$lista.Add(@($rt, $ANG, (New-Anim 0 140 $dur), $true))
            [void]$lista.Add(@($p, $OP, (New-AnimChaves @(0, 1, 0, 0) @(0, 0.3, 0.6, 1) $dur), $true))
        }
    }
    $ini = [TimeSpan]::FromMilliseconds($Atraso)
    foreach ($a in $lista) {
        $an = $a[2]
        [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($an, $Fps)
        if ($a[3]) {
            $an.BeginTime = $ini
            if ($Loop) { $an.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever }
        }
        $a[0].BeginAnimation($a[1], $an)
        [void]$Canvas.Tag.Add(@($a[0], $a[1]))
    }
}

function Stop-Fx($Canvas) {
    if (-not $Canvas) { return }
    if ($Canvas.Tag -is [System.Collections.ArrayList]) {
        foreach ($par in $Canvas.Tag) { try { $par[0].BeginAnimation($par[1], $null) } catch {} }
    }
    $Canvas.Children.Clear()
    $Canvas.Tag = New-Object System.Collections.ArrayList
}

# Animação de troca de modo: passa pela tela inteira uma vez (cerca de 2 s)
$script:TimerFxTela = New-Object Windows.Threading.DispatcherTimer
$script:TimerFxTela.Interval = [TimeSpan]::FromMilliseconds(3600)
$script:TimerFxTela.Add_Tick({ $this.Stop(); Stop-Fx $script:UI.FxTela })
function Start-FxTela([string]$Modo) {
    if ((Get-Config 'efeitos' '1') -ne '1') { return }
    $cv = $script:UI.FxTela
    Stop-Fx $cv
    $W = $cv.ActualWidth; $H = $cv.ActualHeight
    if ($W -lt 50 -or $H -lt 50) { return }
    $qtd = @{ economia = 16; equilibrio = 11; desempenho = 9; turbo = 22; gamer = 18 }[$Modo]
    if (-not $qtd) { $qtd = 12 }
    for ($i = 0; $i -lt $qtd; $i++) {
        Start-FxParticula $cv $Modo $W $H (16 + $script:Rnd.Next(16)) $false ($script:Rnd.Next(700)) 60
    }
    $script:TimerFxTela.Stop(); $script:TimerFxTela.Start()
}

# Animação curta dentro do cartão do modo: aparece por uns segundos e para
# (o cartão continua com a cor do modo; nada fica animando sem parar)
$script:TimerFxCard = New-Object Windows.Threading.DispatcherTimer
$script:TimerFxCard.Interval = [TimeSpan]::FromMilliseconds(6500)
$script:TimerFxCard.Add_Tick({
    $this.Stop()
    foreach ($k in $script:Modos.Keys) { Stop-Fx (Get-FxCard $k) }
})
function Get-FxCard([string]$Modo) {
    $rb = $script:UI[$script:Modos[$Modo].Ctl]
    if (-not $rb) { return $null }
    [void]$rb.ApplyTemplate()
    return $rb.Template.FindName('fx', $rb)
}
function Update-FxCard {
    $script:TimerFxCard.Stop()
    foreach ($k in $script:Modos.Keys) { Stop-Fx (Get-FxCard $k) }
    if ((Get-Config 'efeitos' '1') -ne '1') { return }
    if ($script:PaginaAtual -ne 'PagPainel') { return }
    if ($script:W -and $script:W.WindowState -eq 'Minimized') { return }
    $m = Get-ModoAtual
    $cv = Get-FxCard $m
    if (-not $cv) { return }
    $W = $cv.ActualWidth; $H = $cv.ActualHeight
    if ($W -lt 20) { return }
    $qtd = @{ economia = 6; equilibrio = 5; desempenho = 5; turbo = 8; gamer = 7 }[$m]
    for ($i = 0; $i -lt $qtd; $i++) {
        Start-FxParticula $cv $m $W $H (9 + $script:Rnd.Next(5)) $false ($i * 520 + $script:Rnd.Next(300)) 60
    }
    $script:TimerFxCard.Start()
}

# Luz do "Modo atual" pulsando devagar (20 quadros por segundo: quase nada de processador)
function Set-LuzModo([bool]$Ligar) {
    $h = $script:UI.DotHalo
    $st = $h.RenderTransform
    if ($st.IsFrozen) { $st = New-Object Windows.Media.ScaleTransform 1, 1; $h.RenderTransform = $st }
    if ($Ligar) {
        $dur = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(2600))
        $sc = New-Object Windows.Media.Animation.DoubleAnimation(1, 2.6, $dur)
        $op = New-Object Windows.Media.Animation.DoubleAnimation(0.55, 0, $dur)
        $e = New-Object Windows.Media.Animation.SineEase; $e.EasingMode = 'EaseOut'; $sc.EasingFunction = $e
        foreach ($x in @($sc, $op)) { $x.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever; [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($x, 20) }
        $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $sc)
        $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $sc)
        $h.BeginAnimation([Windows.UIElement]::OpacityProperty, $op)
    } else {
        $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $null)
        $st.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $null)
        $h.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $h.Opacity = 0
    }
}
# Pausa tudo que anima quando o app está minimizado (não pesa no sistema)
function Set-PausaVisual([bool]$Pausar) {
    if ($Pausar) {
        try { Set-LuzModo $false } catch {}
        foreach ($k in $script:Modos.Keys) { Stop-Fx (Get-FxCard $k) }
        Stop-Fx $script:UI.FxTela
        try { Set-RgbAnim $false } catch {}
    } else {
        if ($script:RGB) { try { Set-RgbAnim $true } catch {} }
        try { Set-LuzModo $true } catch {}
        Update-FxCard
    }
}
