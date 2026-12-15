# ================================================================
#  BASE DA INTERFACE: ajudantes, navegação, painel, modos, boost,
#  memória, monitor e tarefas em segundo plano
# ================================================================
$script:Inv = [Globalization.CultureInfo]::InvariantCulture
$script:BC  = New-Object Windows.Media.BrushConverter
# ---------------- Cores vivas (tema troca sem reiniciar) ----------------
$script:Pinceis = @{}
# O PowerShell embrulha objetos criados com New-Object; o WPF precisa do objeto "puro"
function Set-Recurso([string]$Chave, $Valor) { $script:W.Resources[$Chave] = $Valor.PSObject.BaseObject }
function New-Pincel($Cor) { return ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]$Cor)).PSObject.BaseObject }
function Get-CorWpf([string]$Hex) { return [Windows.Media.ColorConverter]::ConvertFromString((Get-Cor $Hex)) }
function Brush([string]$hex) {
    $k = $hex.TrimStart('#').ToUpper()
    if ($k.Length -ne 6) { return $script:BC.ConvertFromString($hex) }
    if (-not $script:Pinceis.ContainsKey($k)) {
        $b = New-Pincel (Get-CorWpf ('#' + $k))
        $script:Pinceis[$k] = $b
        if ($script:W) { Set-Recurso ('C_' + $k) $b }
    }
    return $script:Pinceis[$k]
}
function Register-CoresXaml {
    foreach ($k in $script:ChavesXaml) { [void](Brush ('#' + $k)) }
    $script:OuroBrush = New-Object Windows.Media.LinearGradientBrush
    $script:OuroBrush.StartPoint = '0,0'; $script:OuroBrush.EndPoint = '1,1'
    [void]$script:OuroBrush.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($script:OuroCores[0])), 0))
    [void]$script:OuroBrush.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($script:OuroCores[1])), 1))
    $script:OuroBrush = $script:OuroBrush.PSObject.BaseObject
    Set-Recurso 'Ouro' $script:OuroBrush
    Set-Banner
    Set-BotaoPrimario
}
# Botão principal: no visual Clássico é claro com texto escuro (inspirado no Hydra);
# no Apple, no Pixel e no Modo Gamer usa a cor de destaque
function Set-BotaoPrimario {
    if (-not $script:W) { return }
    if ($script:Estilo -eq 'classico' -and $script:TemaAtivo -eq 'escuro') {
        $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString('#F1F3F6'))
        Set-Recurso 'BtnPrim' $b
        Set-Recurso 'BtnPrimTxt' (New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString('#0F1216')))
    } else {
        Set-Recurso 'BtnPrim' $script:OuroBrush
        Set-Recurso 'BtnPrimTxt' (Brush '#17140E')
    }
}
function Set-Banner {
    $g = New-Object Windows.Media.LinearGradientBrush
    $g.StartPoint = '0,0'; $g.EndPoint = '1,1'
    [void]$g.GradientStops.Add((New-Object Windows.Media.GradientStop (Get-CorWpf '#4A4232'), 0))
    [void]$g.GradientStops.Add((New-Object Windows.Media.GradientStop (Get-CorWpf '#1E1B14'), 0.55))
    [void]$g.GradientStops.Add((New-Object Windows.Media.GradientStop (Get-CorWpf '#16191E'), 1))
    Set-Recurso 'BannerPerfil' $g
}
Register-CoresXaml

function Set-TituloCor {
    try {
        $h = (New-Object Windows.Interop.WindowInteropHelper($script:W)).Handle
        if ($h -eq [IntPtr]::Zero) { return }
        $conv = { param($hex) $x = (Get-Cor $hex).TrimStart('#'); [Convert]::ToInt32($x.Substring(4, 2) + $x.Substring(2, 2) + $x.Substring(0, 2), 16) }
        $escuro = 1; if ($script:TemaAtivo -eq 'claro') { $escuro = 0 }
        [Misa.Nativo]::Titulo($h, $escuro, (& $conv '#121418'), (& $conv '#ECEEF2'), (& $conv '#23272F'))
    } catch {}
}

$script:RGB = $null
function New-RgbBrush {
    $rgb = New-Object Windows.Media.LinearGradientBrush
    $rgb.StartPoint = '0,0'; $rgb.EndPoint = '1,0'
    $rgb.SpreadMethod = 'Repeat'
    $cores = @('#FF2BD6', '#7B5CFF', '#00E5FF', '#2BFF88', '#FFD12B', '#FF2BD6')
    for ($i = 0; $i -lt $cores.Count; $i++) {
        [void]$rgb.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($cores[$i])), ($i / ($cores.Count - 1))))
    }
    $tt = New-Object Windows.Media.TranslateTransform
    $rgb.RelativeTransform = $tt
    return $rgb
}
# O RGB só anda quando está na tela (fora do Modo Gamer ou minimizado, para)
function Set-RgbAnim([bool]$Ligar) {
    if (-not $script:RGBBase) { return }
    $tt = $script:RGBBase.RelativeTransform
    if ($Ligar) {
        $an = New-Anim 0 1 3500
        $an.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($an, 30)
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $an)
    } else { $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null) }
}
function Set-VisualGamer([bool]$Ligado) {
    if ($Ligado) {
        if (-not $script:RGBBase) { $script:RGBBase = New-RgbBrush }
        $script:RGB = $script:RGBBase.PSObject.BaseObject
        Set-RgbAnim $true
        $script:UI.FaixaRGB.Background = $script:RGB
        $script:UI.FaixaRGB.Visibility = 'Visible'
        $script:UI.LogoTile.Background = $script:RGB
        try { $script:UI.BtnTema.Visibility = 'Collapsed' } catch {}
        $script:UI.TxtOlaSub.Text = 'Modo Gamer ativo: jogos otimizados sozinhos e FPS na tela.'
    } else {
        $script:RGB = $null
        Set-RgbAnim $false
        $script:UI.FaixaRGB.Visibility = 'Collapsed'
        $script:UI.LogoTile.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Ouro')
        try { if ($script:TemaClaroLigado) { $script:UI.BtnTema.Visibility = 'Visible' } } catch {}
        $script:UI.TxtOlaSub.Text = 'A plataforma completa de otimização do seu PC.'
    }
}

# Troca de tema ao vivo: cada cor da tela "derrete" até a cor nova (animação de cor de verdade,
# sem foto da tela por cima: nada pisca e as letras continuam nítidas durante a passagem)
function Switch-Tema([string]$Tema, [string]$Destaque) {
    $o = $script:UI
    $script:TemaAtivo = $Tema; $script:DestaqueAtivo = $Destaque
    Initialize-Tema
    # 1) Pincéis congelados não animam: troca já por pincéis novos ANTES de qualquer código pintar
    #    a tela. (Antes isso vinha depois, e o que era pintado por código ficava com a cor do modo
    #    anterior: Economia azul, Turbo amarelo...)
    foreach ($k in @($script:Pinceis.Keys)) {
        if ($script:Pinceis[$k].IsFrozen) { $nb = New-Pincel (Get-CorWpf ('#' + $k)); $script:Pinceis[$k] = $nb; Set-Recurso ('C_' + $k) $nb }
    }
    $ouroVivo = ($script:OuroBrush -and -not $script:OuroBrush.IsFrozen)
    if (-not $ouroVivo) { Register-CoresXaml }
    # 2) O que muda texto/estrutura
    Set-Banner
    Set-VisualGamer ($Tema -eq 'gamer')
    Set-BotaoPrimario
    Set-TituloCor
    try { $o.AnelCpu.Effect.Color = Get-CorWpf '#E5B256'; $o.VelArco.Effect.Color = Get-CorWpf '#D9A441' } catch {}
    Update-Score | Out-Null
    Update-Saudacao
    Show-Modo (Get-ModoAtual)
    # 3) Por último, a animação de cor (lisa do início ao fim)
    $msCor = 480; if ($script:TemaSemAnim) { $msCor = 1 }
    $dur = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($msCor))
    $ease = New-Object Windows.Media.Animation.SineEase; $ease.EasingMode = 'EaseInOut'
    $prop = [Windows.Media.SolidColorBrush]::ColorProperty
    foreach ($k in @($script:Pinceis.Keys)) {
        $b = $script:Pinceis[$k]
        if ($b.IsFrozen) { continue }
        $an = New-Object Windows.Media.Animation.ColorAnimation; $an.To = (Get-CorWpf ('#' + $k)); $an.Duration = $dur; $an.EasingFunction = $ease
        $b.BeginAnimation($prop, $an)
    }
    if ($ouroVivo) {
        $gp = [Windows.Media.GradientStop]::ColorProperty
        $cores = @(([Windows.Media.ColorConverter]::ConvertFromString($script:OuroCores[0])), ([Windows.Media.ColorConverter]::ConvertFromString($script:OuroCores[1])))
        for ($i = 0; $i -lt 2; $i++) {
            $an = New-Object Windows.Media.Animation.ColorAnimation; $an.To = $cores[$i]; $an.Duration = $dur; $an.EasingFunction = $ease
            $script:OuroBrush.GradientStops[$i].BeginAnimation($gp, $an)
        }
    }
}

function Update-Tela {
    try { $script:W.Dispatcher.Invoke([action] {}, [Windows.Threading.DispatcherPriority]::Background) } catch {}
}
function Set-Status([string]$t) {
    $script:UI.TxtStatus.Text = $t
    Update-Tela
}

function New-Tb([string]$Texto, [double]$Tam = 13, [string]$Peso = 'Normal', [string]$Cor = '#ECEEF2') {
    $tb = New-Object Windows.Controls.TextBlock
    if ($script:Estilo -eq 'pixel') { $Tam = Get-TamPixel $Tam }
    $tb.Text = $Texto; $tb.FontSize = $Tam; $tb.FontWeight = $Peso
    $tb.Foreground = Brush $Cor; $tb.TextWrapping = 'Wrap'
    return $tb
}
function New-Icone([int]$Codigo, [double]$Tam = 16, [string]$Cor = '#ECEEF2') {
    $tb = New-Tb ([string][char]$Codigo) $Tam 'Normal' $Cor
    $tb.FontFamily = $script:W.FindResource('Icones')
    [Windows.Media.TextOptions]::SetTextFormattingMode($tb, 'Display')
    if ($script:Estilo -ne 'pixel') { [Windows.Media.TextOptions]::SetTextRenderingMode($tb, 'Grayscale') }
    return $tb
}
function New-Btn([string]$Texto, [bool]$Ouro = $false, $Tag = $null, [scriptblock]$Click = $null) {
    $b = New-Object Windows.Controls.Button
    $b.Content = $Texto
    if ($Ouro) { $b.Style = $script:W.FindResource('BtnOuro') } else { $b.Style = $script:W.FindResource('Btn') }
    $b.Tag = $Tag
    if ($Click) { $b.Add_Click($Click) }
    return $b
}
function New-Card {
    $c = New-Object Windows.Controls.Border
    $c.Style = $script:W.FindResource('Card')
    return $c
}
# Grades de cartões sem margem negativa (a margem negativa fazia o WPF
# cortar a borda de cima e da direita quando o cartão sobe no hover)
function Set-EspacoGrade($Grade, [double]$Vao) {
    $n = [math]::Max(1, $Grade.Columns)
    $i = 0
    foreach ($c in $Grade.Children) {
        $col = $i % $n
        $m = $c.Margin
        $c.Margin = New-Object Windows.Thickness (($col * $Vao / $n), [math]::Max($m.Top, 6), ((($n - 1 - $col) * $Vao) / $n), $m.Bottom)
        $i++
    }
}
# Cartões em "fileiras" que ocupam a largura toda (sem sobrar espaço vazio à direita)
function Set-LarguraAuto($Wrap, [double]$Min, [double]$Vao) {
    $Wrap.Resources['lmin'] = $Min; $Wrap.Resources['lvao'] = $Vao
    $Wrap.Add_SizeChanged({ Update-LarguraAuto $this })
    Update-LarguraAuto $Wrap
}
function Update-LarguraAuto($Wrap) {
    $w = $Wrap.ActualWidth
    if ($w -le 0) { return }
    $min = [double]$Wrap.Resources['lmin']; $vao = [double]$Wrap.Resources['lvao']
    $n = [math]::Max(1, [math]::Floor(($w + 0.5) / ($min + $vao)))
    $item = [math]::Floor($w / $n) - $vao
    foreach ($c in $Wrap.Children) { if ($c -is [Windows.FrameworkElement]) { $c.Width = $item } }
}
function Repair-Grades($No) {
    foreach ($f in [Windows.LogicalTreeHelper]::GetChildren($No)) {
        if ($f -is [Windows.Controls.Primitives.UniformGrid] -and $f.Margin.Right -lt 0) {
            $vao = - $f.Margin.Right
            $f.Margin = New-Object Windows.Thickness ($f.Margin.Left, $f.Margin.Top, 0, $f.Margin.Bottom)
            $f.Tag = 'grade:' + $vao
            Set-EspacoGrade $f $vao
        }
        if ($f -is [Windows.DependencyObject]) { Repair-Grades $f }
    }
}
function New-Selo([string]$Texto, [string]$Fundo, [string]$Frente) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = '7'; $b.Padding = '8,2'; $b.Margin = '0,0,6,0'; $b.VerticalAlignment = 'Center'
    $b.Background = Brush $Fundo
    $b.Child = (New-Tb $Texto 11 'SemiBold' $Frente)
    return $b
}
function New-Linha {
    $g = New-Object Windows.Controls.Grid
    $g.Margin = '0,0,0,2'
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = '*'
    $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
    return $g
}
function New-Separador {
    $s = New-Object Windows.Controls.Border
    $s.Height = 1; $s.Background = Brush '#20242B'; $s.Margin = '0,12,0,12'
    return $s
}
$script:CoresGanho = @{
    'Alto'     = @('#16291F', '#3DD68C')
    'Médio'    = @('#2E2716', '#E5B256')
    'Baixo'    = @('#1B2836', '#5AA9F0')
    'Duvidoso' = @('#2E1A1D', '#F0616D')
}

# ---------------- Navegação ----------------
$script:Paginas = [ordered]@{
    NavPainel = 'PagPainel'; NavPC = 'PagPC'; NavMonitor = 'PagMonitor'; NavTweaks = 'PagTweaks'
    NavStartup = 'PagStartup'; NavBloat = 'PagBloat'; NavPrio = 'PagPrio'; NavLimpeza = 'PagLimpeza'
    NavManut = 'PagManut'; NavInstalar = 'PagInstalar'; NavReparo = 'PagReparo'; NavPlugins = 'PagPlugins'; NavRede = 'PagRede'; NavPerfis = 'PagPerfis'
    NavRestaurar = 'PagRestaurar'; NavJogos = 'PagJogos'; NavInputLag = 'PagInputLag'; NavVelocidade = 'PagVelocidade'; NavFormatacao = 'PagFormatacao'; NavBench = 'PagBench'; NavHistDes = 'PagHistDes'
    NavDrivers = 'PagDrivers'; NavRaioX = 'PagRaioX'; NavIA = 'PagIA'
}
$script:Visitado = @{}
$script:PaginaAtual = 'PagPainel'

# Animações que repetem para sempre só rodam com a página delas aberta
# (escondidas elas continuariam forçando o WPF a redesenhar a tela)
function Set-AnimPaginas([string]$Saindo, [string]$Entrando) {
    if ($Saindo -eq 'PagPC' -and $Entrando -ne 'PagPC') { $script:UI.PcPecas.Children.Clear() }
    try { Set-Giro3D ($Entrando -eq 'PagPC') } catch {}
    Set-PulsoVel ($Entrando -eq 'PagVelocidade')
}
function Set-PulsoVel([bool]$Ligar) {
    try {
        $b = $script:UI.BtnVelIniciar
        [void]$b.ApplyTemplate()
        $pu = $b.Template.FindName('pulso', $b)
        if (-not $pu) { return }
        # Transformação criada aqui (a do modelo pode vir congelada)
        if (-not ($pu.RenderTransform -is [Windows.Media.ScaleTransform]) -or $pu.RenderTransform.IsFrozen) { $pu.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1 }
        $ps = $pu.RenderTransform
        if ($Ligar -and $b.Visibility -eq 'Visible') {
            $an = New-Anim 1 1.32 1600; $an.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            $op = New-Anim 0.4 0 1600; $op.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            foreach ($x in @($an, $op)) { [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($x, 30) }
            $ps.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $an)
            $ps.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $an)
            $pu.BeginAnimation([Windows.UIElement]::OpacityProperty, $op)
        } else {
            $ps.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $null)
            $ps.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $null)
            $pu.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $pu.Opacity = 0
        }
    } catch {}
}
function Show-Pagina([string]$Pag) {
    Set-AnimPaginas $script:PaginaAtual $Pag
    foreach ($p in $script:Paginas.Values) { if ($p -ne $Pag) { $script:UI[$p].Visibility = 'Collapsed' } }
    $el = $script:UI[$Pag]
    $el.Visibility = 'Visible'
    # Transição: a página desliza da direita e os blocos entram em cascata
    $ease = New-Object Windows.Media.Animation.QuarticEase; $ease.EasingMode = 'EaseOut'
    $tt = New-Object Windows.Media.TranslateTransform
    $el.RenderTransform = $tt
    $sl = New-Anim 14 0 280; $sl.EasingFunction = $ease
    $tt.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $sl)
    $fd = New-Anim 0 1 220; $fd.EasingFunction = $ease
    $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $fd)
    Start-Cascata $el
    $script:TimerLimpaAnim.Stop(); $script:TimerLimpaAnim.Start()
    if ($Pag -eq 'PagMonitor') { Reset-AneisMonitor }
    $script:UI.Rolagem.ScrollToTop()
    $script:PaginaAtual = $Pag
    if ($Pag -eq 'PagPainel' -and $script:TimerFxResize) { Update-FxCard; $script:TimerFxResize.Stop(); $script:TimerFxResize.Start() } else { Update-FxCard }
    $script:PaginaPrimeira = -not $script:Visitado.ContainsKey($Pag)
    $script:Visitado[$Pag] = $true
    # O conteúdo pesado só carrega quando a animação já andou (sem engasgo)
    $script:TimerCarga.Stop(); $script:TimerCarga.Start()
}
# Depois que a página entrou: tira as camadas de animação (posição exata no pixel = letras nítidas)
$script:TimerLimpaAnim = New-Object Windows.Threading.DispatcherTimer
$script:TimerLimpaAnim.Interval = [TimeSpan]::FromMilliseconds(620)
$script:TimerLimpaAnim.Add_Tick({
    $this.Stop()
    $el = $script:UI[$script:PaginaAtual]
    if (-not $el) { return }
    $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $el.Opacity = 1; $el.RenderTransform = $null
    foreach ($c in $el.Children) {
        if ($c.Visibility -ne 'Visible') { continue }
        $c.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $c.Opacity = 1
        $t = $c.RenderTransform
        if ($t -is [Windows.Media.TranslateTransform] -and -not $t.IsFrozen) { $t.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $null); $c.RenderTransform = $null }
    }
})
function Start-Cascata($Painel) {
    $i = 0
    foreach ($c in $Painel.Children) {
        if ($c.Visibility -ne 'Visible') { continue }
        $atraso = [math]::Min($i, 6) * 30
        $total = $atraso + 300
        $op = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $op.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($total))
        $mv = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $mv.Duration = $op.Duration
        $ez = New-Object Windows.Media.Animation.QuarticEase; $ez.EasingMode = 'EaseOut'
        foreach ($par in @(@($op, 0, 1), @($mv, 10, 0))) {
            $k0 = New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame; $k0.Value = $par[1]; $k0.KeyTime = [Windows.Media.Animation.KeyTime]::FromPercent(0)
            $k1 = New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame; $k1.Value = $par[1]; $k1.KeyTime = [Windows.Media.Animation.KeyTime]::FromPercent($atraso / $total)
            $k2 = New-Object Windows.Media.Animation.EasingDoubleKeyFrame; $k2.Value = $par[2]; $k2.KeyTime = [Windows.Media.Animation.KeyTime]::FromPercent(1); $k2.EasingFunction = $ez
            [void]$par[0].KeyFrames.Add($k0); [void]$par[0].KeyFrames.Add($k1); [void]$par[0].KeyFrames.Add($k2)
        }
        $c.BeginAnimation([Windows.UIElement]::OpacityProperty, $op)
        $t = $c.RenderTransform
        if (-not ($t -is [Windows.Media.TranslateTransform]) -or $t.IsFrozen) {
            if ($t -and -not $t.Value.IsIdentity) { $i++; continue }
            $t = New-Object Windows.Media.TranslateTransform; $c.RenderTransform = $t
        }
        $t.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $mv)
        $i++
    }
}
$script:TimerCarga = New-Object Windows.Threading.DispatcherTimer
$script:TimerCarga.Interval = [TimeSpan]::FromMilliseconds(300)
$script:TimerCarga.Add_Tick({ $this.Stop(); Invoke-CarregarPagina })
function Invoke-CarregarPagina {
    $Pag = $script:PaginaAtual; $primeira = $script:PaginaPrimeira
    switch ($Pag) {
        'PagPainel'     { try { Update-Ganhos } catch {} }
        'PagPC'         { if (-not $script:UI.Pc3DHost.Child) { try { $nt = $true; if ($script:PerfilPc -and $script:PerfilPc.Notebook -eq $false) { $nt = $false }; $script:Modelo3DTipo = $(if ($nt) { 'note' } else { 'mesa' }); $script:UI.Pc3DHost.Child = New-Cena3D $nt; Set-Giro3D $true } catch {} }
                          if ($primeira) { Load-PC } elseif ($script:UltimoPecas) { Render-Pecas $script:UltimoPecas } }
        'PagTweaks'     { if ($primeira) { Render-Tweaks } else { Sync-Tweaks } }
        'PagStartup'    { if ($primeira) { Load-Startup } }
        'PagBloat'      { if ($primeira) { Load-Bloat } }
        'PagPrio'       { Load-Prio }
        'PagLimpeza'    { if ($primeira) { Start-ScanLimpeza } }
        'PagManut'      { if ($primeira) { Render-Manut } }
        'PagIA'         { Initialize-IA }
        'PagRaioX'      { if ($primeira) { Initialize-RaioX } }
        'PagDrivers'    { if ($primeira) { Load-Drivers } else { Update-DrvSemanal } }
        'PagInstalar'   { if ($primeira) { Render-Catalogo } }
        'PagReparo'     { Show-Reparo }
        'PagPlugins'    { Show-Plugins }
        'PagRede'       { Load-Dns }
        'PagPerfis'     { Load-PerfilCabecalho; Load-Perfis; try { Update-TextoAtualizacao } catch {}; try { Show-InicioWindows } catch {} }
        'PagRestaurar'  { Load-Historico }
        'PagJogos'      { if ($primeira) { Load-Jogos } }
        'PagInputLag'   { Show-InputLag }
        'PagBench'      { Load-Bench }
        'PagHistDes'    { Render-HistDes }
        'PagVelocidade' { if ($primeira) { Initialize-Velocimetro }; Load-VelHist }
        'PagFormatacao' { if ($primeira) { Render-Formatacao } }
    }
}
foreach ($nav in $script:Paginas.Keys) {
    $script:UI[$nav].Add_Checked({ Show-Pagina $script:Paginas[$this.Name] })
}
function Ir-Para([string]$Nav) { $script:UI[$Nav].IsChecked = $true }
$script:UI.LogoArea.Add_MouseLeftButtonUp({ Ir-Para 'NavPainel' })

# ---------------- Pontuação ----------------
function Get-PctAtual {
    $rec = Get-TweaksRec
    if ($rec.Count -eq 0) { return 100 }
    $ok = @($rec | Where-Object { Test-Tweak $_ }).Count
    return [int][math]::Round(100 * $ok / $rec.Count)
}
function Get-ArcoGeo([double]$Cx, [double]$Cy, [double]$R, [double]$Inicio, [double]$Varredura) {
    if ($Varredura -le 0.01) { return $null }
    if ($Varredura -ge 359.99) { $Varredura = 359.99 }
    $a0 = $Inicio * [math]::PI / 180; $a1 = ($Inicio + $Varredura) * [math]::PI / 180
    $x0 = $Cx + $R * [math]::Cos($a0); $y0 = $Cy + $R * [math]::Sin($a0)
    $x1 = $Cx + $R * [math]::Cos($a1); $y1 = $Cy + $R * [math]::Sin($a1)
    $g = 0; if ($Varredura -gt 180) { $g = 1 }
    $i = $script:Inv
    $d = 'M {0},{1} A {2},{2} 0 {3} 1 {4},{5}' -f $x0.ToString('F2', $i), $y0.ToString('F2', $i), $R.ToString('F2', $i), $g, $x1.ToString('F2', $i), $y1.ToString('F2', $i)
    return [Windows.Media.Geometry]::Parse($d)
}
function Set-Arco([int]$Pct) {
    $cor = '#F0616D'; $rot = 'Precisa de atenção'; $tit = 'Seu Windows pode render bem mais'
    if ($Pct -ge 50) { $cor = '#E5B256'; $rot = 'Bom'; $tit = 'Está bom, mas dá para melhorar' }
    if ($Pct -ge 85) { $cor = '#3DD68C'; $rot = 'Excelente'; $tit = 'Seu PC está otimizado' }
    if ($script:RGB) { $script:UI.ArcoScore.Stroke = $script:RGB } else { $script:UI.ArcoScore.Stroke = Brush $cor }
    try { $script:UI.ArcoScore.Effect.Color = [Windows.Media.ColorConverter]::ConvertFromString((Get-Cor $cor)) } catch {}
    $script:UI.TxtScoreRotulo.Text = $rot
    $script:UI.TxtScoreTitulo.Text = $tit
    $script:UI.ArcoScore.Data = Get-ArcoGeo 100 100 93 -90 (360 * $Pct / 100)
}
function Update-Score {
    $rec = Get-TweaksRec
    $ok = @($rec | Where-Object { Test-Tweak $_ }).Count
    $pct = 100; if ($rec.Count -gt 0) { $pct = [int][math]::Round(100 * $ok / $rec.Count) }
    $script:UI.TxtScore.Text = "$pct"
    $falta = $rec.Count - $ok
    if ($falta -gt 0) { $script:UI.TxtScoreInfo.Text = "$ok de $($rec.Count) otimizações recomendadas ativas. O Boost aplica as $falta que faltam de uma vez." }
    else { $script:UI.TxtScoreInfo.Text = "Todas as $($rec.Count) otimizações recomendadas para este PC estão ligadas. A pontuação conta isso, não a velocidade." }
    $script:UI.TxtTwScore.Text = "$ok de $($rec.Count)  ($pct%)"
    Set-Arco $pct
    return $pct
}

# ---------------- Ponto de restauração ----------------
function Start-PontoRestauracao([string]$Desc, [scriptblock]$Depois) {
    Set-Status 'Criando ponto de restauração (pode levar até 1 minuto)...'
    $script:DepoisPonto = $Depois
    Start-Async -Work $script:WorkPontoRestauracao -Arg $Desc -Done {
        param($ok)
        $script:UI.TxtPontos.Text = "$(Get-QtdPontosRestauracao) pontos"
        if ($ok) { Set-Status 'Ponto de restauração criado.' } else { Set-Status 'Pronto.' }
        if ($script:DepoisPonto) { & $script:DepoisPonto ([bool]$ok) }
    }
}
$script:UI.BtnCriarPonto.Add_Click({
    $script:UI.BtnCriarPonto.IsEnabled = $false
    Show-Toast 'Criando ponto de restauração...' 'info'
    Start-PontoRestauracao 'Cloud Boost - ponto manual' {
        param($ok)
        $script:UI.BtnCriarPonto.IsEnabled = $true
        if ($ok) { Show-Toast 'Ponto de restauração criado.' } else { Avisar 'O Windows não conseguiu criar o ponto agora. Confira se a Proteção do Sistema está ligada no disco C:.' 'Não deu certo' 'aviso' }
    }
})
$script:UI.BtnIrLimpeza.Add_Click({ Ir-Para 'NavLimpeza' })
$script:UI.BtnRapCheck.Add_Click({ Ir-Para 'NavPC' })
$script:UI.BtnModoLateral.Add_Click({ Ir-Para 'NavPainel' })
$script:UI.BtnIrVelocidade.Add_Click({ Ir-Para 'NavVelocidade' })

# ---------------- Modos de desempenho ----------------
$script:GuidEquilibrado = '381b4222-f694-41f0-9685-ff5bb260df2e'
$script:Sobreposicoes = @{
    economia   = '961cc777-2547-4f9d-8174-7d86181b8a7a'
    equilibrio = '00000000-0000-0000-0000-000000000000'
    desempenho = 'ded574b5-45a0-4f42-8737-46345c09c238'
}
$script:Modos = [ordered]@{
    economia   = @{ Nome = 'Economia';   Cor = '#3DD68C'; Ctl = 'ModoEconomia' }
    equilibrio = @{ Nome = 'Equilíbrio'; Cor = '#5AA9F0'; Ctl = 'ModoEquilibrio' }
    desempenho = @{ Nome = 'Desempenho'; Cor = '#E5B256'; Ctl = 'ModoDesempenho' }
    turbo      = @{ Nome = 'Turbo';      Cor = '#F0616D'; Ctl = 'ModoTurbo' }
    gamer      = @{ Nome = 'Gamer';      Cor = '#FF3EDB'; Ctl = 'ModoGamer' }
}

function Get-PlanoMisa {
    foreach ($l in (powercfg /list)) {
        if ($l -match 'Misa') {
            $m = [regex]::Match($l, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
            if ($m.Success) { return $m.Value }
        }
    }
    foreach ($base in @('e9a42b02-d5df-448d-aa00-03f14749eb61', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c')) {
        $out = powercfg -duplicatescheme $base 2>$null | Out-String
        $m = [regex]::Match($out, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
        if ($m.Success) {
            powercfg -changename $m.Value 'Misa Turbo' 'Plano do modo Turbo do Misa Control' | Out-Null
            return $m.Value
        }
    }
    return $null
}
function Set-Sobreposicao([string]$Guid) {
    try { $g = [Guid]$Guid; [void][Misa.Nativo]::PowerSetActiveOverlayScheme([ref]$g) } catch {}
}
function Reset-Energia {
    # Volta para o plano que a pessoa usava antes do Cloud Boost (se ainda existir); senão, Equilibrado
    $alvo = $script:GuidEquilibrado
    $orig = Get-Config 'plano_original' ''
    $lista = (powercfg /list | Out-String)
    if ($orig -and $lista -match [regex]::Escape($orig) -and -not (($lista -split "`n" | Where-Object { $_ -match [regex]::Escape($orig) }) -match 'Misa')) { $alvo = $orig }
    powercfg -setactive $alvo 2>$null | Out-Null
    [void](Add-Diario 'Energia' 'Plano de energia' 'Plano original restaurado' '' $alvo 'ok' $null)
    Set-Sobreposicao $script:Sobreposicoes.equilibrio
    foreach ($l in (powercfg /list)) {
        if ($l -match 'Misa') {
            $m = [regex]::Match($l, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
            if ($m.Success) { powercfg -delete $m.Value 2>$null | Out-Null }
        }
    }
}
function Get-ModoAtual {
    $m = Get-Config 'modo' 'equilibrio'
    if ($script:Modos.Contains($m)) { return $m }
    return 'equilibrio'
}
function Show-Modo([string]$Modo) {
    $d = $script:Modos[$Modo]
    $script:UI[$d.Ctl].IsChecked = $true
    Update-FxCard
    $script:UI.TxtModoLateral.Text = $d.Nome
    if ($Modo -eq 'gamer' -and $script:RGB) { $script:UI.DotModo.Fill = $script:RGB } else { $script:UI.DotModo.Fill = Brush $d.Cor }
}
$script:WorkModo = {
    param($a)
    $r = @{ Erro = $null }
    function Set-Sobre([string]$G) { try { $g2 = [Guid]$G; [void][Misa.Nativo]::PowerSetActiveOverlayScheme([ref]$g2) } catch {} }
    # Brilho da tela do notebook (monitores externos não aceitam: ignora)
    function Get-Brilho { try { return [int](Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness -ErrorAction Stop | Select-Object -First 1).CurrentBrightness } catch { return $null } }
    function Set-Brilho([int]$V) {
        try { $m = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop | Select-Object -First 1; Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{ Timeout = [uint32]1; Brightness = [byte]$V } | Out-Null; return $true } catch { return $false }
    }
    # Brilho de antes da troca: cada plano de energia guarda o seu, então ao trocar de plano o Windows
    # mudava o brilho sozinho (ex.: sair do Gamer escurecia a tela). Agora o brilho do usuário é mantido.
    $brilho0 = $null; try { $brilho0 = Get-Brilho } catch {}
    try {
        # Economia de verdade: brilho um pouco menor e economia de energia do Windows ligada na bateria
        if ($a.Modo -eq 'economia' -and $a.Anterior -ne 'economia') {
            $b = Get-Brilho
            if ($null -ne $b -and -not $a.BrilhoAntes) {
                $novo = [math]::Max(25, [int][math]::Round($b * 0.75))
                if ($novo -lt $b -and (Set-Brilho $novo)) { $r.BrilhoAntes = $b }
            }
            powercfg /setdcvalueindex SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 100 2>$null | Out-Null
        }
        if ($a.Anterior -eq 'economia' -and $a.Modo -ne 'economia') {
            if ($a.BrilhoAntes) { [void](Set-Brilho ([int]$a.BrilhoAntes)) }
            $r.BrilhoRestaurado = $true
            powercfg /setdcvalueindex SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 20 2>$null | Out-Null
        }
        $turbo = ($a.Modo -eq 'turbo' -or $a.Modo -eq 'gamer')
        if (($a.Anterior -eq 'turbo' -or $a.Anterior -eq 'gamer') -and -not $turbo) {
            foreach ($sv in @('SysMain', 'WSearch')) {
                $s = Get-Service -Name $sv -ErrorAction SilentlyContinue
                if ($s -and $s.StartType -ne 'Disabled' -and $s.Status -ne 'Running') { Start-Service -Name $sv -ErrorAction SilentlyContinue }
            }
        }
        if (-not $turbo) {
            powercfg -setactive $a.GuidEq | Out-Null
            Set-Sobre $a.Sobre[$a.Modo]
        } else {
            $g = $null
            foreach ($l in (powercfg /list)) {
                if ($l -match 'Misa') { $m = [regex]::Match($l, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'); if ($m.Success) { $g = $m.Value; break } }
            }
            if (-not $g) {
                foreach ($base in @('e9a42b02-d5df-448d-aa00-03f14749eb61', '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c')) {
                    $out = powercfg -duplicatescheme $base 2>$null | Out-String
                    $m = [regex]::Match($out, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
                    if ($m.Success) { $g = $m.Value; powercfg -changename $g 'Misa Turbo' 'Plano do modo Turbo do Misa Control' | Out-Null; break }
                }
            }
            if ($g) { powercfg -setactive $g | Out-Null } else { powercfg -setactive $a.GuidEq | Out-Null; Set-Sobre $a.Sobre['desempenho'] }
            foreach ($sv in @('SysMain', 'WSearch')) { Stop-Service -Name $sv -Force -ErrorAction SilentlyContinue }
        }
        if ($a.Modo -ne 'economia') {
            # Economia de energia do Windows só fica "sempre ligada" no modo Economia
            $x = [regex]::Matches((powercfg /q SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
            if ($x.Count -ge 1 -and [Convert]::ToInt32($x[$x.Count - 1].Groups[1].Value, 16) -ge 100) { powercfg /setdcvalueindex SCHEME_CURRENT SUB_ENERGYSAVER ESBATTTHRESHOLD 20 2>$null | Out-Null; powercfg -setactive SCHEME_CURRENT | Out-Null }
            if ($a.Anterior -ne 'economia' -and $null -ne $brilho0) { Start-Sleep -Milliseconds 300; if ((Get-Brilho) -ne $brilho0) { [void](Set-Brilho $brilho0) } }
        }
        # Ventoinha do modo e, se o resfriamento estiver ligado, Turbo Boost pausado no plano novo
        . ([scriptblock]::Create($a.Fn))
        if (-not $a.Resfriar -and $a.Mapa) { Restore-Boost $a.Mapa; $r.MapaLimpo = $true }
        $r.Asus = Set-VentoinhaModo $a.Ventoinha
        if ($a.Resfriar) { $r.Mapa = Disable-BoostAtivo $a.Mapa; [void](Set-VentoinhaModo 1) }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
# Uma troca por vez; se trocar de novo no meio, a última escolha é a que vale
function Invoke-ModoSistema($Arg) {
    if ($script:ModoTrabalhando) { $script:ModoPendente = $Arg; return }
    $script:ModoTrabalhando = $true
    # "Anterior" é o último modo que o Windows realmente recebeu (troca rápida não se perde)
    if ($script:ModoAplicado) { $Arg.Anterior = $script:ModoAplicado }
    $Arg.BrilhoAntes = Get-Config 'brilho_antes' ''
    $Arg.Fn = $script:FnEnergia
    $Arg.Ventoinha = $script:VentoinhaDoModo[$Arg.Modo]; if ($null -eq $Arg.Ventoinha) { $Arg.Ventoinha = 0 }
    $Arg.Resfriar = (Test-Resfriando)
    $Arg.Mapa = Get-Config 'boost_orig' ''
    $script:ModoEmAplicacao = $Arg.Modo
    Start-Async -Work $script:WorkModo -Arg $Arg -Done {
        param($r)
        $script:ModoTrabalhando = $false
        $script:ModoAplicado = $script:ModoEmAplicacao
        if ($r -and $r.BrilhoAntes) { Set-Config 'brilho_antes' ([string]$r.BrilhoAntes) }
        if ($r -and $r.BrilhoRestaurado) { Set-Config 'brilho_antes' '' }
        if ($r -and $r.Erro) { Write-ErroLog ('Modo: ' + $r.Erro) }
        if ($r -and $r.Mapa) { Set-Config 'boost_orig' ([string]$r.Mapa) }
        if ($r -and $r.MapaLimpo) { Set-Config 'boost_orig' '' }
        $script:TemAsus = [bool]($r -and $r.Asus)
        Update-TextoVentoinha
        if ($script:ModoPendente) { $p = $script:ModoPendente; $script:ModoPendente = $null; Invoke-ModoSistema $p }
    }
}
function Set-Modo([string]$Modo, [bool]$Silencioso = $false) {
    $anterior = Get-ModoAtual
    # Cada modo veste a sua cor: troca ao vivo, sem reiniciar
    $vis = Get-VisualDoModo $Modo
    $trocaVisual = ($vis[0] -ne $script:TemaAtivo -or $vis[1] -ne $script:DestaqueAtivo)
    Set-Config 'modo' $Modo
    if ($Modo -eq 'gamer') { Set-Config 'autojogo' '1'; Set-Config 'fps' '1' }
    # 1) Primeiro a tela: textos, cartões e a animação de cor (nada pesado antes, senão a animação "pula")
    Show-Modo $Modo
    if ($trocaVisual) {
        Switch-Tema $vis[0] $vis[1]
        if ($script:Visitado['PagJogos']) { $script:UI.ChkFps.IsChecked = ((Get-Config 'fps' '0') -eq '1'); $script:UI.ChkAutoJogo.IsChecked = ((Get-Config 'autojogo' '0') -eq '1') }
    }
    if (-not $Silencioso) {
        $msg = @{
            economia   = 'Modo Economia ativo: processador contido, brilho da tela um pouco menor e economia de energia ligada na bateria. Ao sair, o brilho volta.'
            equilibrio = 'Modo Equilíbrio ativo: o padrão inteligente do Windows.'
            desempenho = 'Modo Desempenho ativo: o processador responde na hora. Melhor na tomada.'
            turbo      = 'Modo Turbo ativo: processador no máximo, indexação e pré-carregamento pausados e memória limpa. Volte para Equilíbrio quando terminar.'
            gamer      = 'Modo Gamer ativo: visual RGB, desempenho máximo, jogos otimizados sozinhos e FPS na tela.'
        }
        Show-Toast $msg[$Modo] 'sucesso'
        $script:FxTelaModo = $Modo; $script:TimerFxDepois.Stop(); $script:TimerFxDepois.Start()
    }
    # 2) Depois que a animação andou: o trabalho no Windows (energia, serviços, memória)
    # Leva junto o lote aberto (ex.: Boost), porque o registro da troca só acontece daqui a meio segundo
    $script:ModoDepois = @{ Modo = $Modo; Anterior = $anterior; Lote = $script:LoteAtual }
    $script:TimerModoDepois.Stop(); $script:TimerModoDepois.Start()
}
$script:TimerModoDepois = New-Object Windows.Threading.DispatcherTimer
$script:TimerModoDepois.Interval = [TimeSpan]::FromMilliseconds(560)
$script:TimerModoDepois.Add_Tick({
    $this.Stop()
    $d = $script:ModoDepois; if (-not $d) { return }
    Save-PlanoOriginal
    $loteFora = $script:LoteAtual
    if ($d.Lote -and -not $script:LoteAtual) { $script:LoteAtual = $d.Lote }
    if (($d.Modo -eq 'turbo' -or $d.Modo -eq 'gamer') -and (Test-Resfriando)) {
        Set-Config 'resfriar' ''; Update-BotaoResfriar
        [void](Add-Diario 'Energia' 'Resfriamento' ('Desligado ao entrar no modo ' + $script:Modos[$d.Modo].Nome) 'ligado' 'desligado' 'ok' @{ Tipo = 'resfriar'; Ligar = $true })
    }
    if ($d.Modo -ne $d.Anterior) {
        [void](Add-Diario 'Modo' ('Modo ' + $script:Modos[$d.Modo].Nome) 'Modo trocado' $script:Modos[$d.Anterior].Nome $script:Modos[$d.Modo].Nome 'ok' @{ Tipo = 'modo'; Modo = $d.Anterior })
    }
    $script:LoteAtual = $loteFora
    Invoke-ModoSistema @{ Modo = $d.Modo; Anterior = $d.Anterior; GuidEq = $script:GuidEquilibrado; Sobre = $script:Sobreposicoes }
    if ($d.Modo -eq 'turbo' -or $d.Modo -eq 'gamer') { Start-LimparRam $false $true }
    try { Update-Ganhos } catch {}
    Write-Historico 'Modo de desempenho' $script:Modos[$d.Modo].Nome
})
$script:TimerFxDepois = New-Object Windows.Threading.DispatcherTimer
$script:TimerFxDepois.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerFxDepois.Add_Tick({ $this.Stop(); Start-FxTela $script:FxTelaModo })
foreach ($k in $script:Modos.Keys) {
    $script:UI[$script:Modos[$k].Ctl].Add_Click({ Set-Modo ([string]$this.Tag) })
}

# ---------------- Boost ----------------
function Add-BoostLinha([string]$Texto, [string]$Tipo = 'ok') {
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Orientation = 'Horizontal'; $sp.Margin = '0,3,0,3'
    $cod = 0xE73E; $cor = '#3DD68C'
    if ($Tipo -eq 'aviso') { $cod = 0xE7BA; $cor = '#E5B256' }
    if ($Tipo -eq 'info') { $cod = 0xE946; $cor = '#5AA9F0' }
    $ic = New-Icone $cod 13 $cor; $ic.Margin = '0,2,10,0'
    [void]$sp.Children.Add($ic)
    [void]$sp.Children.Add((New-Tb $Texto 13 'Normal' '#DADDE3'))
    [void]$script:UI.BoostLista.Children.Add($sp)
    $script:UI.BoostRolagem.ScrollToEnd()
}
function Start-Boost {
    $pend = @(Get-TweaksRec | Where-Object { -not (Test-Tweak $_) })
    $txt = "Vou aplicar $($pend.Count) otimizações recomendadas e colocar o PC no modo Desempenho.`n`nAntes, crio um ponto de restauração do Windows, e cada ajuste pode ser desfeito depois em Otimizações ou Restauração."
    if ($pend.Count -eq 0) { $txt = "As otimizações recomendadas já estão todas ativas. Quer mesmo assim garantir o modo Desempenho e criar um ponto de restauração novo?" }
    if (-not (Confirmar $txt 'Aplicar o Boost?' 'Aplicar Boost')) { return }
    if (-not (Enter-Operacao 'Boost')) { return }
    $script:BoostAntes = Get-PctAtual
    $script:BoostPend = $pend
    $o = $script:UI
    $o.BoostTitulo.Text = 'Aplicando o Boost'
    $o.BoostSub.Text = 'Leva menos de um minuto. Pode deixar aberto.'
    $o.BoostBarra.Value = 3
    $o.BoostEtapa.Text = 'Criando ponto de restauração do Windows...'
    $o.BoostLista.Children.Clear()
    $o.BoostResultado.Visibility = 'Collapsed'
    $o.BtnBoostOk.Visibility = 'Collapsed'
    $o.BoostNota.Text = ''
    $o.BoostOverlay.Visibility = 'Visible'
    $o.BoostOverlay.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 180))
    Start-PontoRestauracao 'Cloud Boost - antes do Boost' {
        param($ok)
        $o = $script:UI
        if ($ok) { Add-BoostLinha 'Ponto de restauração criado' }
        else { Add-BoostLinha 'Ponto de restauração não criado agora (as cópias de segurança do Cloud Boost continuam valendo)' 'aviso' }
        $o.BoostBarra.Value = 15
        $total = $script:BoostPend.Count
        $n = 0; $i = 0
        foreach ($t in $script:BoostPend) {
            $i++
            $o.BoostEtapa.Text = "Aplicando: $($t.Nome)"
            Update-Tela
            try { Invoke-Tweak $t; $n++; Add-BoostLinha $t.Nome } catch { Add-BoostLinha ($t.Nome + ' (não aplicado)') 'aviso' }
            $o.BoostBarra.Value = 15 + 75 * $i / [math]::Max(1, $total)
            Update-Tela
            Start-Sleep -Milliseconds 70
        }
        if ((Get-ModoAtual) -ne 'gamer' -and (Get-ModoAtual) -ne 'turbo') {
            $o.BoostEtapa.Text = 'Ativando o modo Desempenho...'
            Update-Tela
            Set-Modo 'desempenho' $true
            Add-BoostLinha 'Modo Desempenho ativado'
        }
        Exit-Operacao
        $script:BoostFalhas = @(Get-TweaksRec | Where-Object { -not (Test-Tweak $_) })
        $o.BoostBarra.Value = 100
        $depois = Update-Score
        if ($script:Visitado['PagTweaks']) { Render-Tweaks }
        $o.BoostTitulo.Text = 'Boost concluído'
        $o.BoostSub.Text = 'Seu Windows está otimizado.'
        $o.BoostEtapa.Text = ''
        $o.BoostAntes.Text = "$($script:BoostAntes)"
        $o.BoostDepois.Text = "$depois"
        $o.BoostQtd.Text = "$n"
        $o.BoostResultado.Visibility = 'Visible'
        $nota = 'Mouse, teclado e animações valem por completo depois de sair e entrar na conta ou reiniciar. Para desfazer qualquer coisa: Otimizações ou Restauração.'
        if ($script:BoostFalhas.Count -gt 0) {
            $nota = ('O Windows não deixou mudar: {0}. Em Otimizações, toque em "O que muda exatamente?" para ver o valor atual. ' -f (($script:BoostFalhas | ForEach-Object { $_.Nome }) -join ', ')) + $nota
            foreach ($f in $script:BoostFalhas) { Write-ErroLog ("Boost: não pegou '{0}'`r`n{1}" -f $f.Nome, (Get-DetalheTweak $f)) }
        }
        $o.BoostNota.Text = $nota
        Set-Status 'Pronto.'
        $o.BtnBoostOk.Visibility = 'Visible'
        Write-Historico 'Boost' "$n otimizações"
    }
}
$script:UI.BtnBoost.Add_Click({ Start-Boost })
$script:UI.BtnBoostOk.Add_Click({ $script:UI.BoostOverlay.Visibility = 'Collapsed' })

# ---------------- Memória ----------------
$script:WorkLimparRam = {
    param($forte)
    $antes = [double](Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
    $r = [Misa.Nativo]::Memoria(2)
    if ($r -ne 0) { foreach ($p in Get-Process) { try { [void][Misa.Nativo]::EmptyWorkingSet($p.Handle) } catch {} } }
    [void][Misa.Nativo]::Memoria(3)
    if ($forte) { [void][Misa.Nativo]::Memoria(4) } else { [void][Misa.Nativo]::Memoria(5) }
    Start-Sleep -Milliseconds 700
    $depois = [double](Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
    return @{ Liberado = [double](($depois - $antes) * 1KB) }
}
$script:RamOcupado = $false
function Start-LimparRam([bool]$Forte = $true, [bool]$Silencioso = $false) {
    if ($script:RamOcupado) { return }
    $script:RamOcupado = $true
    $script:RamSilencioso = $Silencioso
    $script:UI.BtnLimparRam.IsEnabled = $false
    Start-Async -Work $script:WorkLimparRam -Arg $Forte -Done {
        param($r)
        $script:RamOcupado = $false
        $script:UI.BtnLimparRam.IsEnabled = $true
        $lib = 0; if ($r) { $lib = [math]::Max([double]0, [double]$r.Liberado) }
        try { Add-Ganho 'ram' $lib } catch {}
        if (-not $script:RamSilencioso) { Show-Toast ("Memória liberada: " + (Format-Bytes $lib) + ".") }
        else { Set-Status ("Memória liberada: " + (Format-Bytes $lib) + ".") }
    }
}
$script:UI.BtnLimparRam.Add_Click({ Start-LimparRam $true })

$script:ArqAutoRam = Join-Path $script:DataDir 'autoram.txt'
$script:AutoRam = (Test-Path $script:ArqAutoRam)
$script:UltimaAutoRam = [datetime]::MinValue
function Show-AutoRam {
    $script:UI.ChkAutoRam.IsChecked = $script:AutoRam
    if ($script:AutoRam) { $script:UI.TxtAutoRam.Text = 'Automático acima de 85%'; $script:UI.TxtAutoRam.Foreground = Brush '#E5B256' }
    else { $script:UI.TxtAutoRam.Text = 'Automático desligado'; $script:UI.TxtAutoRam.Foreground = Brush '#6E7684' }
}
$script:UI.ChkAutoRam.Add_Click({
    $script:AutoRam = [bool]$this.IsChecked
    if ($script:AutoRam) { Set-Content -LiteralPath $script:ArqAutoRam -Value '85' } else { Remove-Item -LiteralPath $script:ArqAutoRam -ErrorAction SilentlyContinue }
    Show-AutoRam
    if ($script:AutoRam) { Show-Toast 'Com o Cloud Boost aberto (mesmo minimizado), a memória é liberada sozinha quando passar de 85%.' 'info' }
})

# ---------------- Monitor (runspace contínuo) ----------------
$script:Sync = [hashtable]::Synchronized(@{ Run = $true; Ativo = $true })
$script:WorkMonitor = {
    param($sync)
    # Leve de propósito: contadores nativos do Windows (criados uma vez e só
    # lidos depois), sem WMI a cada segundo. Se algum contador não existir
    # neste PC, cai para o método antigo só naquele item.
    Add-Type -AssemblyName System.Windows.Forms, Microsoft.VisualBasic
    $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
    $cores = [Environment]::ProcessorCount
    $maxClk = 0.0
    try { $maxClk = [double](Get-CimInstance Win32_Processor | Select-Object -First 1).MaxClockSpeed } catch {}
    try { $sync.Boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime } catch {}
    function New-Contador([string]$Cat, [string]$Nome, [string]$Inst) {
        try { $c = New-Object System.Diagnostics.PerformanceCounter($Cat, $Nome, $Inst, $true); [void]$c.NextValue(); return $c } catch { return $null }
    }
    $cCpu = New-Contador 'Processor Information' '% Processor Utility' '_Total'
    if (-not $cCpu) { $cCpu = New-Contador 'Processor' '% Processor Time' '_Total' }
    $cClk = New-Contador 'Processor Information' '% Processor Performance' '_Total'
    $cIdle = New-Contador 'PhysicalDisk' '% Idle Time' '_Total'
    $cLe = New-Contador 'PhysicalDisk' 'Disk Read Bytes/sec' '_Total'
    $cGrava = New-Contador 'PhysicalDisk' 'Disk Write Bytes/sec' '_Total'
    $redes = @(); $redesEm = -1
    $gpus = @(); $gpusEm = -1
    $antes = @{}; $antesEm = [DateTime]::UtcNow
    $tempOk = $true; $i = 0
    while ($sync.Run) {
        try {
            $sync.RamTotal = [double]$ci.TotalPhysicalMemory
            $sync.RamUso = [double]$ci.TotalPhysicalMemory - [double]$ci.AvailablePhysicalMemory
            try {
                $pw = [System.Windows.Forms.SystemInformation]::PowerStatus
                $sync.Tomada = ($pw.PowerLineStatus.ToString() -eq 'Online')
                $sync.TemBateria = ($pw.BatteryChargeStatus.ToString() -notmatch 'NoSystemBattery')
                $sync.Bateria = [int]([double]$pw.BatteryLifePercent * 100)
                $sync.BatMin = [int]$pw.BatteryLifeRemaining
            } catch {}
            if (-not $sync.Ativo) {
                # Em segundo plano: uma leitura a cada ~20 s para medir os ganhos de cada modo
                if ($i % 8 -eq 0) {
                    if ($cCpu) { $sync.Cpu = [math]::Min(100, [double]$cCpu.NextValue()) }
                    if ($cClk -and $maxClk -gt 0) { $sync.Clock = $maxClk * [double]$cClk.NextValue() / 100 / 1000 }
                    if ($tempOk) {
                        try {
                            $tz = Get-CimInstance -Namespace 'root/wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Sort-Object CurrentTemperature -Descending | Select-Object -First 1
                            if ($tz) { $sync.Temp = [math]::Round(([double]$tz.CurrentTemperature / 10) - 273.15) } else { $tempOk = $false; $sync.Temp = $null }
                        } catch { $tempOk = $false; $sync.Temp = $null }
                    }
                }
                $sync.Ok = $true; $i++; Start-Sleep -Milliseconds 2500; continue
            }
            $monitor = [bool]$sync.QuerProcs
            # Processador
            if ($cCpu) { $sync.Cpu = [math]::Min(100, [double]$cCpu.NextValue()) }
            else { $sync.Cpu = [double](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime }
            if ($cClk -and $maxClk -gt 0) { $sync.Clock = $maxClk * [double]$cClk.NextValue() / 100 / 1000 }
            # Disco
            if ($cIdle) {
                $sync.Disco = [math]::Max(0, [math]::Min(100, 100 - [double]$cIdle.NextValue()))
                if ($cLe) { $sync.DiscoLe = [double]$cLe.NextValue() }
                if ($cGrava) { $sync.DiscoGrava = [double]$cGrava.NextValue() }
            } elseif ($monitor -or $i % 3 -eq 0) {
                $dk = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'" -ErrorAction SilentlyContinue
                if ($dk) {
                    $sync.Disco = [math]::Max(0, [math]::Min(100, 100 - [double]$dk.PercentIdleTime))
                    $sync.DiscoLe = [double]$dk.DiskReadBytesPersec; $sync.DiscoGrava = [double]$dk.DiskWriteBytesPersec
                }
            }
            # Vídeo (as instâncias mudam conforme os programas abrem: relista a cada 15 s)
            if ($monitor -or $i % 3 -eq 0) {
                if ($gpusEm -lt 0 -or ($i - $gpusEm) -ge 15) {
                    foreach ($c in $gpus) { try { $c.Dispose() } catch {} }
                    $gpus = @()
                    try {
                        $cat = New-Object System.Diagnostics.PerformanceCounterCategory('GPU Engine')
                        foreach ($n in $cat.GetInstanceNames()) { if ($n -like '*engtype_3D') { $c = New-Contador 'GPU Engine' 'Utilization Percentage' $n; if ($c) { $gpus += $c } } }
                    } catch {}
                    $gpusEm = $i
                }
                if ($gpus.Count -gt 0) {
                    $soma = 0.0
                    foreach ($c in $gpus) { try { $soma += [double]$c.NextValue() } catch {} }
                    $sync.Gpu = [math]::Min(100, $soma)
                } else { $sync.Gpu = $null }
            }
            if ($monitor) {
                # Rede
                if ($redesEm -lt 0 -or ($i - $redesEm) -ge 30) {
                    foreach ($c in $redes) { try { $c[0].Dispose(); $c[1].Dispose() } catch {} }
                    $redes = @()
                    try {
                        $cat = New-Object System.Diagnostics.PerformanceCounterCategory('Network Interface')
                        foreach ($n in $cat.GetInstanceNames()) {
                            $d = New-Contador 'Network Interface' 'Bytes Received/sec' $n; $u = New-Contador 'Network Interface' 'Bytes Sent/sec' $n
                            if ($d -and $u) { $redes += , @($d, $u) }
                        }
                    } catch {}
                    $redesEm = $i
                }
                $dn = 0.0; $up = 0.0
                foreach ($c in $redes) { try { $dn += [double]$c[0].NextValue(); $up += [double]$c[1].NextValue() } catch {} }
                $sync.Down = $dn; $sync.Up = $up
                # Temperatura
                if ($tempOk -and ($i % 5 -eq 0)) {
                    try {
                        $tz = Get-CimInstance -Namespace 'root/wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Sort-Object CurrentTemperature -Descending | Select-Object -First 1
                        if ($tz) { $sync.Temp = [math]::Round(([double]$tz.CurrentTemperature / 10) - 273.15) } else { $tempOk = $false; $sync.Temp = $null }
                    } catch { $tempOk = $false; $sync.Temp = $null }
                }
                # Quem usa mais processador: diferença do tempo de CPU de cada programa
                # (mesmo nome somado, como no Gerenciador de Tarefas)
                if ($null -eq $sync.Procs -or $i % 2 -eq 0) {
                    $agora = [DateTime]::UtcNow
                    $dt = ($agora - $antesEm).TotalMilliseconds
                    $novos = @{}; $grupo = @{}
                    foreach ($p in [System.Diagnostics.Process]::GetProcesses()) {
                        try {
                            if ($p.Id -eq 0) { continue }
                            $t = $p.TotalProcessorTime.TotalMilliseconds
                            $novos[$p.Id] = $t
                            $usado = 0.0
                            if ($antes.ContainsKey($p.Id) -and $dt -gt 0) { $usado = [math]::Max(0, $t - [double]$antes[$p.Id]) / $dt * 100 / $cores }
                            $nm = $p.ProcessName
                            if (-not $grupo.ContainsKey($nm)) { $grupo[$nm] = @{ N = $nm; C = 0.0; M = 0.0 } }
                            $grupo[$nm].C += $usado; $grupo[$nm].M += [double]$p.WorkingSet64
                        } catch {} finally { $p.Dispose() }
                    }
                    $primeira = ($antes.Count -eq 0)
                    $antes = $novos; $antesEm = $agora
                    if (-not $primeira) {
                        $lista = @()
                        foreach ($g in ($grupo.Values | Sort-Object { $_.C } -Descending | Select-Object -First 7)) { $lista += @{ N = $g.N; C = [math]::Round($g.C, 1); M = $g.M } }
                        $sync.Procs = $lista
                        $sync.ProcsVer = [int]$sync.ProcsVer + 1
                    }
                }
            } else {
                $antes = @{}
                if ($tempOk -and ($i % 10 -eq 0)) {
                    try {
                        $tz = Get-CimInstance -Namespace 'root/wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Sort-Object CurrentTemperature -Descending | Select-Object -First 1
                        if ($tz) { $sync.Temp = [math]::Round(([double]$tz.CurrentTemperature / 10) - 273.15) } else { $tempOk = $false; $sync.Temp = $null }
                    } catch { $tempOk = $false; $sync.Temp = $null }
                }
            }
            $sync.Ok = $true
        } catch {}
        $i++
        if ($monitor) { Start-Sleep -Milliseconds 1000 } else { Start-Sleep -Milliseconds 1500 }
    }
    foreach ($c in @($cCpu, $cClk, $cIdle, $cLe, $cGrava) + $gpus) { try { if ($c) { $c.Dispose() } } catch {} }
}

$script:Hist = @{ Cpu = New-Object System.Collections.ArrayList; Ram = New-Object System.Collections.ArrayList; Gpu = New-Object System.Collections.ArrayList }
function Push-Hist($lista, $v) {
    [void]$lista.Add([double]$v)
    while ($lista.Count -gt 60) { $lista.RemoveAt(0) }
}
function Draw-Graf($poly, $lista) {
    $pai = $poly.Parent
    $w = $pai.ActualWidth; $h = $pai.ActualHeight
    if ($w -le 0 -or $h -le 0) { return }
    $pts = New-Object Windows.Media.PointCollection
    $n = $lista.Count
    for ($k = 0; $k -lt $n; $k++) {
        $x = $w - ($n - 1 - $k) * ($w / 59)
        $y = $h - 3 - ([double]$lista[$k] / 100) * ($h - 6)
        $pts.Add((New-Object Windows.Point($x, $y)))
    }
    $poly.Points = $pts
}
# Quanto o próprio Cloud Boost gasta (memória e processador), medido no processo dele
$script:ConsumoAnt = $null
function Update-ConsumoApp {
    $pr = [Diagnostics.Process]::GetCurrentProcess()
    $agora = [DateTime]::UtcNow; $cpuT = $pr.TotalProcessorTime.TotalMilliseconds
    $cpu = $null
    if ($script:ConsumoAnt) {
        $dt = ($agora - $script:ConsumoAnt.T).TotalMilliseconds
        if ($dt -gt 0) { $cpu = [math]::Max(0, 100 * ($cpuT - $script:ConsumoAnt.C) / $dt / [Environment]::ProcessorCount) }
    }
    $script:ConsumoAnt = @{ T = $agora; C = $cpuT }
    $mb = [math]::Round($pr.WorkingSet64 / 1MB)
    $script:ConsumoApp = @{ Mb = $mb; Cpu = $cpu }
    # Registro de meia em meia hora, para conferir que o app não pesa
    if (-not $script:ConsumoLogEm -or ($agora - $script:ConsumoLogEm).TotalMinutes -ge 30) {
        $script:ConsumoLogEm = $agora
        if ($null -ne $cpu) { Write-Log 'INFO' ('Consumo do Cloud Boost: {0} MB de RAM, {1:0.0}% do processador ({2})' -f $mb, $cpu, $(if ($script:W.IsVisible -and $script:W.WindowState -ne 'Minimized') { 'aberto' } else { 'na bandeja' })) }
    }
    if ($script:PaginaAtual -eq 'PagMonitor' -and $null -ne $cpu) {
        $script:UI.TxtConsumoApp.Text = ('O próprio Cloud Boost está usando {0} MB de memória e {1:0.0}% do processador. Escondido na bandeja, ele para as animações e devolve a memória ao Windows.' -f $mb, $cpu)
    }
}
function Format-Taxa([double]$b) { return ((Format-Bytes $b) + '/s') }

$script:TimerUI = New-Object Windows.Threading.DispatcherTimer
$script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(1000)
$script:TimerUI.Add_Tick({
    $s = $script:Sync
    $s.Ativo = ((($script:PaginaAtual -eq 'PagPainel' -or $script:PaginaAtual -eq 'PagMonitor') -and $script:W.WindowState -ne 'Minimized' -and $script:W.IsVisible) -or $script:OverlayVisivel)
    $s.QuerProcs = ($script:PaginaAtual -eq 'PagMonitor')
    if (-not $s.Ok) { return }
    $ramPct = 0
    if ($s.RamTotal -gt 0) { $ramPct = [math]::Round(100 * $s.RamUso / $s.RamTotal) }

    # Liberação automática de memória
    if ($script:AutoRam -and $ramPct -ge 85 -and ((Get-Date) - $script:UltimaAutoRam).TotalSeconds -gt 90) {
        $script:UltimaAutoRam = Get-Date
        Start-LimparRam $false $true
        Write-Historico 'Memória automática' "RAM em $ramPct%"
    }

    try { Add-AmostraModo $s } catch {}
    try { Add-AmostraHist $s } catch {}
    try { Test-TempAlta $s.Temp } catch {}
    try { Update-ConsumoApp } catch {}
    if (-not $s.Ativo) { return }
    Push-Hist $script:Hist.Cpu $s.Cpu; Push-Hist $script:Hist.Ram $ramPct
    if ($null -ne $s.Gpu) { Push-Hist $script:Hist.Gpu $s.Gpu }

    # Painel
    $script:UI.TxtRam.Text = "$ramPct%"
    $script:UI.TxtRamInfo.Text = ('{0} de {1} em uso' -f (Format-Bytes $s.RamUso), (Format-Bytes $s.RamTotal))
    $script:UI.BarRam.Value = $ramPct
    if ($ramPct -ge 85) { $script:UI.BarRam.Foreground = Brush '#F0616D' } else { $script:UI.BarRam.Foreground = $script:W.FindResource('Ouro') }
    Update-RamPente $ramPct
    $script:UI.PnCpu.Text = ('{0:N0}%' -f $s.Cpu)
    if ($s.Clock) { $script:UI.PnClock.Text = ('{0:N2} GHz' -f $s.Clock) }
    $script:UI.PnDisco.Text = ('{0:N0}%' -f $s.Disco)
    if ($null -ne $s.Gpu) { $script:UI.PnGpu.Text = ('{0:N0}%' -f $s.Gpu) } else { $script:UI.PnGpu.Text = 'n/d' }
    $script:UI.PnEnergia.Text = Get-TextoEnergia $s $true
    if ($s.Boot) {
        $up = (Get-Date) - $s.Boot
        if ($up.TotalDays -ge 1) { $script:UI.PnUptime.Text = ('{0}d {1}h' -f [int][math]::Floor($up.TotalDays), $up.Hours) } else { $script:UI.PnUptime.Text = ('{0}h {1}min' -f $up.Hours, $up.Minutes) }
    }

    # Monitor
    if ($script:PaginaAtual -eq 'PagMonitor') {
        $script:UI.MonCpu.Text = ('{0:N0}%' -f $s.Cpu)
        Set-Anel $script:UI.AnelCpu ([double]$s.Cpu)
        if ($s.Clock) { $script:UI.MonCpuInfo.Text = ('{0:N2} GHz' -f $s.Clock) }
        $script:UI.MonRam.Text = "$ramPct%"
        Set-Anel $script:UI.AnelRam $ramPct
        $script:UI.MonRamInfo.Text = ('{0} de {1}' -f (Format-Bytes $s.RamUso), (Format-Bytes $s.RamTotal))
        if ($null -ne $s.Gpu) {
            $script:UI.MonGpu.Text = ('{0:N0}%' -f $s.Gpu)
            Set-Anel $script:UI.AnelGpu ([double]$s.Gpu)
        } else { $script:UI.MonGpu.Text = 'n/d' }
        $script:UI.MonDisco.Text = ('{0:N0}%' -f $s.Disco)
        $script:UI.MonDiscoInfo.Text = ('▲ ler   {0}' -f (Format-Taxa $s.DiscoLe)) + "`n" + ('▼ gravar {0}' -f (Format-Taxa $s.DiscoGrava))
        $script:UI.MonRede.Text = ('↓ {0}' -f (Format-Taxa $s.Down))
        $script:UI.MonRedeInfo.Text = ('↑ {0}' -f (Format-Taxa $s.Up))
        if ($null -ne $s.Temp) {
            $script:UI.MonTemp.Text = ('{0} °C' -f $s.Temp)
            $script:UI.TempTampa.Parent.Visibility = 'Visible'
            $w = $script:UI.TempTampa.Parent.ActualWidth
            if ($w -gt 0) { $script:UI.TempTampa.Width = [math]::Max(0, $w * (1 - [math]::Min(100, [double]$s.Temp) / 100)) }
            $msg = 'Normal'
            if ($s.Temp -ge 75) { $msg = 'Quente: confira a ventilação' }
            if ($s.Temp -ge 90) { $msg = 'Muito quente! Pode reduzir o desempenho' }
            $script:UI.MonTempInfo.Text = $msg
        } else {
            $script:UI.MonTemp.Text = 'n/d'
            $script:UI.TempTampa.Parent.Visibility = 'Collapsed'
            $script:UI.MonTempInfo.Text = 'Este PC não informa a temperatura ao Windows.'
        }
        $script:UI.MonEnergia.Text = Get-TextoEnergia $s $false
        $bat = 100; if ($s.TemBateria) { $bat = [math]::Min(100, [math]::Max(0, [int]$s.Bateria)) }
        $script:UI.BatNivel.Width = [math]::Max(2, 136 * $bat / 100)
        $corBat = '#3DD68C'; if ($bat -le 40) { $corBat = '#E5B256' }; if ($bat -le 15) { $corBat = '#F0616D' }
        $script:UI.BatNivel.Background = Brush $corBat
        if ($s.Tomada) { $script:UI.BatRaio.Visibility = 'Visible' } else { $script:UI.BatRaio.Visibility = 'Collapsed' }
        if ($s.TemBateria -and -not $s.Tomada -and $s.BatMin -gt 0) { $script:UI.MonEnergiaInfo.Text = ('Na bateria · cerca de {0}h{1:00} restantes' -f [math]::Floor($s.BatMin / 3600), [math]::Floor(($s.BatMin % 3600) / 60)) }
        elseif ($s.TemBateria -and $s.Tomada) { $script:UI.MonEnergiaInfo.Text = 'Na tomada' }
        elseif (-not $s.TemBateria) { $script:UI.MonEnergiaInfo.Text = 'PC de mesa, sempre na tomada' }
        else { $script:UI.MonEnergiaInfo.Text = 'Na bateria' }
        Draw-Graf $script:UI.GrafCpu $script:Hist.Cpu
        Draw-Graf $script:UI.GrafRam $script:Hist.Ram
        Draw-Graf $script:UI.GrafGpu $script:Hist.Gpu
        if ($s.Procs -and $script:ProcsDesenhados -ne $s.ProcsVer) {
            $script:ProcsDesenhados = $s.ProcsVer
            $script:UI.MonProcs.Children.Clear()
            $max = [math]::Max(1, [double]($s.Procs | ForEach-Object { $_.C } | Measure-Object -Maximum).Maximum)
            foreach ($p in $s.Procs) {
                $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
                foreach ($w in @('220', '*', '170')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
                $t1 = New-Tb $p.N 13 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'; $t1.TextWrapping = 'NoWrap'
                $trilho = New-Object Windows.Controls.Border; $trilho.Height = 6; $trilho.CornerRadius = '3'; $trilho.Background = Brush '#20242B'; $trilho.Margin = '10,0,16,0'; $trilho.VerticalAlignment = 'Center'
                $bar = New-Object Windows.Controls.Border; $bar.CornerRadius = '3'; $bar.HorizontalAlignment = 'Left'; $bar.Background = $script:W.FindResource('Ouro')
                $bar.Width = [math]::Max(4, 300 * $p.C / $max)
                $trilho.Child = $bar
                $t2 = New-Tb ('{0,5:N1}% · {1}' -f $p.C, (Format-Bytes $p.M)) 12.5 'Normal' '#8B93A1'; $t2.FontFamily = 'Cascadia Mono, Consolas'; $t2.TextAlignment = 'Right'
                [Windows.Controls.Grid]::SetColumn($trilho, 1); [Windows.Controls.Grid]::SetColumn($t2, 2)
                [void]$g.Children.Add($t1); [void]$g.Children.Add($trilho); [void]$g.Children.Add($t2)
                [void]$script:UI.MonProcs.Children.Add($g)
            }
        }
    }
})
function Get-TextoEnergia($s, [bool]$Curto) {
    if ($null -eq $s.Tomada) { return '-' }
    if (-not $s.TemBateria) { return 'Tomada' }
    $pct = [math]::Min(100, [math]::Max(0, [int]$s.Bateria))
    if ($s.Tomada -and $Curto) { return "$pct% · tomada" }
    return "$pct%"
}
# Anel do Monitor: desliza suave até o valor novo (sem saltos)
$script:CircAnel = [math]::PI * 170 / 10
function Set-Anel($El, [double]$Pct) {
    $Pct = [math]::Max(0, [math]::Min(100, $Pct))
    $alvo = $script:CircAnel * (1 - $Pct / 100)
    $a = New-Anim $El.StrokeDashOffset $alvo 850
    $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'; $a.EasingFunction = $e
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, 40)
    $El.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $a)
}
function Reset-AneisMonitor {
    foreach ($n in @('AnelCpu', 'AnelRam', 'AnelGpu')) {
        $el = $script:UI[$n]; $el.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null); $el.StrokeDashOffset = $script:CircAnel
    }
}

# ---------------- Tarefas em segundo plano (com painel de progresso) ----------------
$script:Job = [hashtable]::Synchronized(@{ Rodando = $false; Fim = $false; Erro = $null; Linhas = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)) })
$script:JobLido = 0
$script:WorkJob = {
    param($a)
    $job = $a.Job
    try {
        $sb = [scriptblock]::Create($a.Cmd)
        & $sb *>&1 | ForEach-Object {
            $l = ($_ | Out-String) -replace "`0", ''
            foreach ($x in ($l -split "[`r`n]+")) { $x = $x.TrimEnd(); if ($x.Trim()) { [void]$job.Linhas.Add($x) } }
        }
    } catch { $job.Erro = $_.Exception.Message }
    $job.Fim = $true
    return @{ Ok = $true }
}
function Start-Giro {
    $a = New-Anim 0 360 900
    $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $script:UI.JobSpinner.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
}
function Stop-Giro { $script:UI.JobSpinner.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null) }

function Start-Tarefa([string]$Titulo, [string]$Comandos, [scriptblock]$Depois = $null) {
    if ($script:Job.Rodando) { Avisar 'Espere a tarefa atual terminar (ela aparece na parte de baixo da tela).' 'Já tem uma tarefa rodando' 'aviso'; return $false }
    $script:Job.Rodando = $true; $script:Job.Fim = $false; $script:Job.Erro = $null
    $script:Job.Linhas.Clear(); $script:JobLido = 0
    $script:JobPassos = @{ Etapa = 0; Total = 0; Nome = ''; Pct = -1 }
    $script:UI.JobBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $null)
    $script:UI.JobBarra.Value = 0; $script:UI.JobBarraLinha.Visibility = 'Collapsed'
    $script:JobTituloTxt = $Titulo
    $script:JobDepois = $Depois
    $o = $script:UI
    $o.JobTitulo.Text = $Titulo
    $o.JobLinha.Text = 'Iniciando...'
    $o.JobLog.Text = ''
    $o.JobLog.Visibility = 'Collapsed'; $o.BtnJobLog.Content = 'Mostrar detalhes'
    $o.JobOk.Visibility = 'Collapsed'; $o.JobSpinner.Visibility = 'Visible'
    $o.BtnJobFechar.Visibility = 'Collapsed'
    $o.JobPanel.Visibility = 'Visible'
    Start-Giro
    Write-Historico 'Tarefa' $Titulo
    Start-Async -Work $script:WorkJob -Arg @{ Job = $script:Job; Cmd = $Comandos } -Done {
        param($r)
        Update-JobLog
        Stop-Giro
        $o = $script:UI
        $o.JobSpinner.Visibility = 'Collapsed'
        $o.JobOk.Visibility = 'Visible'
        if ($script:Job.Erro) {
            $o.JobOk.Text = [string][char]0xEA39; $o.JobOk.Foreground = Brush '#F0616D'
            $o.JobLinha.Text = 'Erro: ' + $script:Job.Erro
            Show-Toast ($script:JobTituloTxt + ': terminou com erro.') 'erro'
        } else {
            $o.JobOk.Text = [string][char]0xE73E; $o.JobOk.Foreground = Brush '#3DD68C'
            $o.JobTitulo.Text = $script:JobTituloTxt
            $o.JobLinha.Text = 'Pronto! Terminou sem erros.'
            if ($o.JobBarraLinha.Visibility -eq 'Visible') { Set-JobBarra 100 }
            if ($script:JobPassos.Total -gt 1) { $o.JobLinha.Text = ('Todas as {0} etapas terminaram.' -f $script:JobPassos.Total) }
            Show-Toast ('Terminou: ' + $script:JobTituloTxt + '.')
        }
        $o.BtnJobFechar.Visibility = 'Visible'
        $script:Job.Rodando = $false
        if ($script:JobDepois) { & $script:JobDepois }
    }
    return $true
}
# Lê o progresso que DISM, SFC, CHKDSK e afins escrevem e mostra numa barra do app
$script:JobPassos = @{ Etapa = 0; Total = 0; Nome = ''; Pct = -1 }
function Get-NomePasso([string]$t) {
    $t = ($t -replace '^\s*\[\d+/\d+\]\s*', '').Trim().TrimEnd('.')
    $t = $t -replace '\s*\((DISM|SFC|CHKDSK)\)\s*$', ''
    return $t
}
function Get-PctLinha([string]$x) {
    $m = [regex]::Match($x, '(?i)total[^\d]{0,6}(\d{1,3}(?:[.,]\d+)?)\s?%')
    if (-not $m.Success) { $m = [regex]::Match($x, '(\d{1,3}(?:[.,]\d+)?)\s?%') }
    if (-not $m.Success) { return -1 }
    $v = 0.0
    if ([double]::TryParse(($m.Groups[1].Value -replace ',', '.'), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$v)) {
        if ($v -ge 0 -and $v -le 100) { return $v }
    }
    return -1
}
function Set-JobBarra([double]$v) {
    $o = $script:UI
    if ($o.JobBarraLinha.Visibility -ne 'Visible') { $o.JobBarraLinha.Visibility = 'Visible'; $o.JobBarra.Value = 0 }
    $a = New-Anim $o.JobBarra.Value $v 420
    $o.JobBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $a)
    $o.JobPct.Text = ('{0:0}%' -f [math]::Floor($v))
}
# Programas antigos do Windows (SFC, CHKDSK) escrevem em ANSI e o PowerShell lê como OEM:
# "Verificação" virava "VerificaþÒo". Desfaz a troca linha a linha.
$script:Enc850 = [Text.Encoding]::GetEncoding(850)
$script:Enc1252 = [Text.Encoding]::GetEncoding(1252)
function Repair-Acentos([string]$x) {
    if ($x -notmatch '[þÒÝßÚÕÓÛÔÞ]') { return $x }
    $y = $script:Enc1252.GetString($script:Enc850.GetBytes($x))
    if ($y -match '[áéíóúâêôãõçÁÉÍÓÚÃÕÇ]') { return $y }
    return $x
}
function Update-JobLog {
    $l = $script:Job.Linhas
    $n = $l.Count
    if ($n -le $script:JobLido) { return }
    $novas = New-Object System.Collections.Generic.List[string]
    $ps = $script:JobPassos
    $ultima = $null; $pct = -1
    for ($k = $script:JobLido; $k -lt $n; $k++) {
        $x = Repair-Acentos ([string]$l[$k])
        $m = [regex]::Match($x, '^\s*\[(\d+)/(\d+)\]\s*(.+)$')
        if ($m.Success) { $ps.Etapa = [int]$m.Groups[1].Value; $ps.Total = [int]$m.Groups[2].Value; $ps.Nome = Get-NomePasso $x; $ps.Pct = 0; $pct = 0 }
        $p = Get-PctLinha $x
        if ($p -ge 0) { $pct = $p; $ps.Pct = $p }
        # Linhas que só desenham barra de texto ([=====50%===]) não vão para o log nem para a legenda
        if ($x -match '^\s*\[?[=\-\s]*\d{1,3}(?:[.,]\d+)?\s?%[=\-\s]*\]?\s*$') { continue }
        if ($p -ge 0 -and $x.Length -lt 90 -and $x -notmatch '[a-zA-Z]{4,}.*[a-zA-Z]{4,}.*[a-zA-Z]{4,}') { continue }
        [void]$novas.Add($x); $ultima = $x
    }
    $script:JobLido = $n
    if ($novas.Count) {
        $script:UI.JobLog.AppendText(($novas -join "`r`n") + "`r`n")
        $script:UI.JobLog.ScrollToEnd()
    }
    if ($pct -ge 0) {
        $geral = $pct
        if ($ps.Total -gt 1 -and $ps.Etapa -ge 1) { $geral = ((($ps.Etapa - 1) + $pct / 100) / $ps.Total) * 100 }
        Set-JobBarra $geral
    }
    $o = $script:UI
    if ($ps.Total -gt 1 -and $ps.Etapa -ge 1) {
        $txt = 'Etapa {0} de {1} · {2}' -f $ps.Etapa, $ps.Total, $ps.Nome
        if ($ps.Pct -ge 0) { $txt += (' · {0:0}%' -f [math]::Floor($ps.Pct)) }
        $o.JobLinha.Text = $txt
    } elseif ($pct -ge 0 -or $o.JobBarraLinha.Visibility -eq 'Visible') { $o.JobLinha.Text = 'Verificando agora, pode continuar usando o PC...' }
    elseif ($ultima) { $o.JobLinha.Text = $ultima.Trim() }
}
$script:TimerJob = New-Object Windows.Threading.DispatcherTimer
$script:TimerJob.Interval = [TimeSpan]::FromMilliseconds(350)
$script:TimerJob.Add_Tick({ if ($script:Job.Rodando) { Update-JobLog } })
$script:UI.BtnJobLog.Add_Click({
    if ($script:UI.JobLog.Visibility -eq 'Visible') { $script:UI.JobLog.Visibility = 'Collapsed'; $this.Content = 'Mostrar detalhes' }
    else { $script:UI.JobLog.Visibility = 'Visible'; $this.Content = 'Esconder detalhes' }
})
$script:UI.BtnJobFechar.Add_Click({ $script:UI.JobPanel.Visibility = 'Collapsed' })
