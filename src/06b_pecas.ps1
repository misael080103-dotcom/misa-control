# ================================================================
#  DESENHOS ANIMADOS DAS PEÇAS (Meu PC) + PENTE DE RAM DO PAINEL
# ================================================================
$script:Desenhos = @{
    cpu = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Brilho" Storyboard.TargetProperty="Opacity" From="0.15" To="0.85" Duration="0:0:1.2" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Path Data="M 34,8 L 34,16 M 34,74 L 34,82 M 42,8 L 42,16 M 42,74 L 42,82 M 50,8 L 50,16 M 50,74 L 50,82 M 58,8 L 58,16 M 58,74 L 58,82 M 66,8 L 66,16 M 66,74 L 66,82 M 74,8 L 74,16 M 74,74 L 74,82 M 82,8 L 82,16 M 82,74 L 82,82 M 18,26 L 26,26 M 94,26 L 102,26 M 18,34 L 26,34 M 94,34 L 102,34 M 18,42 L 26,42 M 94,42 L 102,42 M 18,50 L 26,50 M 94,50 L 102,50 M 18,58 L 26,58 M 94,58 L 102,58 M 18,66 L 26,66 M 94,66 L 102,66" Stroke="{DynamicResource Ouro}" StrokeThickness="3" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0.85"/>
  <Rectangle Canvas.Left="26" Canvas.Top="16" Width="68" Height="58" RadiusX="9" RadiusY="9" Fill="{DynamicResource C_20242B}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Rectangle x:Name="Brilho" Canvas.Left="38" Canvas.Top="27" Width="44" Height="36" RadiusX="6" RadiusY="6" Fill="{DynamicResource Ouro}">
    <Rectangle.Effect><BlurEffect Radius="14"/></Rectangle.Effect>
  </Rectangle>
  <Rectangle Canvas.Left="42" Canvas.Top="31" Width="36" Height="28" RadiusX="5" RadiusY="5" Fill="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="50" Canvas.Top="38" Width="20" Height="14" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_17140E}" Opacity="0.35"/>
</Canvas>
'@
    ram = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Brilho" Storyboard.TargetProperty="X" From="-30" To="130" Duration="0:0:2.2" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="4" Canvas.Top="22" Width="112" Height="40" RadiusX="4" RadiusY="4" Fill="{DynamicResource C_16291F}" Stroke="{DynamicResource C_2F6B4C}" StrokeThickness="1.5"/>
  <Rectangle Canvas.Left="11" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="28" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="45" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="66" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="83" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="100" Canvas.Top="28" Width="12" Height="19" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="8" Canvas.Top="54" Width="104" Height="6" Fill="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="60" Canvas.Top="54" Width="6" Height="9" Fill="{DynamicResource C_16191E}"/>
  <Canvas Canvas.Left="4" Canvas.Top="22" Width="112" Height="40" ClipToBounds="True">
    <Rectangle Width="22" Height="40" Opacity="0.22">
      <Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#00FFFFFF" Offset="0"/><GradientStop Color="#FFFFFFFF" Offset="0.5"/><GradientStop Color="#00FFFFFF" Offset="1"/></LinearGradientBrush></Rectangle.Fill>
      <Rectangle.RenderTransform><TranslateTransform x:Name="Brilho" X="-30"/></Rectangle.RenderTransform>
    </Rectangle>
  </Canvas>
</Canvas>
'@
    gpu = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Fan1" Storyboard.TargetProperty="Angle" From="0" To="360" Duration="0:0:1.1" RepeatBehavior="Forever"/>
    <DoubleAnimation Storyboard.TargetName="Fan2" Storyboard.TargetProperty="Angle" From="0" To="360" Duration="0:0:1.3" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="2" Canvas.Top="14" Width="6" Height="58" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_8B93A1}"/>
  <Rectangle Canvas.Left="8" Canvas.Top="18" Width="108" Height="48" RadiusX="7" RadiusY="7" Fill="{DynamicResource C_20242B}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Ellipse Canvas.Left="20" Canvas.Top="24" Width="36" Height="36" Fill="{DynamicResource C_101216}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Path Canvas.Left="20" Canvas.Top="24" Width="36" Height="36" Data="M 18.0,18.0 Q 23.0,3.0 31.0,7.0 Q 25.0,13.0 18.0,18.0 Z M 18.0,18.0 Q 33.8,18.1 32.5,27.0 Q 24.9,23.1 18.0,18.0 Z M 18.0,18.0 Q 22.8,33.1 13.9,34.5 Q 15.3,26.2 18.0,18.0 Z M 18.0,18.0 Q 5.1,27.2 1.0,19.3 Q 9.4,17.9 18.0,18.0 Z M 18.0,18.0 Q 5.3,8.6 11.6,2.2 Q 15.4,9.8 18.0,18.0 Z" Fill="{DynamicResource C_5AA9F0}" Opacity="0.85" RenderTransformOrigin="0.5,0.5">
    <Path.RenderTransform><RotateTransform x:Name="Fan1"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="34" Canvas.Top="38" Width="8" Height="8" Fill="{DynamicResource C_2E333D}"/>
  <Ellipse Canvas.Left="66" Canvas.Top="24" Width="36" Height="36" Fill="{DynamicResource C_101216}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Path Canvas.Left="66" Canvas.Top="24" Width="36" Height="36" Data="M 18.0,18.0 Q 23.0,3.0 31.0,7.0 Q 25.0,13.0 18.0,18.0 Z M 18.0,18.0 Q 33.8,18.1 32.5,27.0 Q 24.9,23.1 18.0,18.0 Z M 18.0,18.0 Q 22.8,33.1 13.9,34.5 Q 15.3,26.2 18.0,18.0 Z M 18.0,18.0 Q 5.1,27.2 1.0,19.3 Q 9.4,17.9 18.0,18.0 Z M 18.0,18.0 Q 5.3,8.6 11.6,2.2 Q 15.4,9.8 18.0,18.0 Z" Fill="{DynamicResource C_5AA9F0}" Opacity="0.85" RenderTransformOrigin="0.5,0.5">
    <Path.RenderTransform><RotateTransform x:Name="Fan2"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="80" Canvas.Top="38" Width="8" Height="8" Fill="{DynamicResource C_2E333D}"/>
  <Rectangle Canvas.Left="30" Canvas.Top="66" Width="62" Height="6" RadiusX="1" RadiusY="1" Fill="{DynamicResource Ouro}"/>
</Canvas>
'@
    ssd = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Led" Storyboard.TargetProperty="Opacity" From="0.15" To="1" Duration="0:0:0.35" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="4" Canvas.Top="30" Width="110" Height="28" RadiusX="4" RadiusY="4" Fill="{DynamicResource C_20242B}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Ellipse Canvas.Left="1" Canvas.Top="39" Width="8" Height="10" Fill="{DynamicResource C_16191E}"/>
  <Rectangle Canvas.Left="14" Canvas.Top="35" Width="20" Height="18" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="40" Canvas.Top="35" Width="30" Height="18" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <Rectangle Canvas.Left="74" Canvas.Top="35" Width="30" Height="18" RadiusX="2" RadiusY="2" Fill="{DynamicResource C_0B0C0F}"/>
  <TextBlock Canvas.Left="45" Canvas.Top="38" Text="NVMe" FontSize="8" FontWeight="Bold" Foreground="{DynamicResource C_8B93A1}"/>
  <Rectangle Canvas.Left="112" Canvas.Top="33" Width="6" Height="22" Fill="{DynamicResource Ouro}"/>
  <Ellipse x:Name="Led" Canvas.Left="20" Canvas.Top="24" Width="6" Height="6" Fill="{DynamicResource C_3DD68C}">
    <Ellipse.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="0" Color="#3DD68C" Opacity="0.9"/></Ellipse.Effect>
  </Ellipse>
</Canvas>
'@
    ssd25 = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Led" Storyboard.TargetProperty="Opacity" From="0.15" To="1" Duration="0:0:0.4" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="22" Canvas.Top="10" Width="76" Height="70" RadiusX="7" RadiusY="7" Fill="{DynamicResource C_20242B}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Rectangle Canvas.Left="32" Canvas.Top="22" Width="56" Height="30" RadiusX="4" RadiusY="4" Fill="{DynamicResource C_0B0C0F}"/>
  <TextBlock Canvas.Left="47" Canvas.Top="29" Text="SSD" FontSize="12" FontWeight="Bold" Foreground="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="34" Canvas.Top="62" Width="52" Height="6" RadiusX="1" RadiusY="1" Fill="{DynamicResource C_2E333D}"/>
  <Ellipse x:Name="Led" Canvas.Left="86" Canvas.Top="61" Width="6" Height="6" Fill="{DynamicResource C_3DD68C}">
    <Ellipse.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="0" Color="#3DD68C" Opacity="0.9"/></Ellipse.Effect>
  </Ellipse>
</Canvas>
'@
    hd = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Prato" Storyboard.TargetProperty="Angle" From="0" To="360" Duration="0:0:1.6" RepeatBehavior="Forever"/>
    <DoubleAnimation Storyboard.TargetName="Braco" Storyboard.TargetProperty="Angle" From="-8" To="14" Duration="0:0:0.9" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="20" Canvas.Top="4" Width="80" Height="82" RadiusX="7" RadiusY="7" Fill="{DynamicResource C_20242B}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1.5"/>
  <Grid Canvas.Left="28" Canvas.Top="10" Width="56" Height="56" RenderTransformOrigin="0.5,0.5">
    <Grid.RenderTransform><RotateTransform x:Name="Prato"/></Grid.RenderTransform>
    <Ellipse Fill="{DynamicResource C_2E333D}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="1"/>
    <Ellipse Margin="10" Stroke="{DynamicResource C_3A404C}" StrokeThickness="0.8"/>
    <Path Data="M 28,4 A 24,24 0 0 1 50,20" Stroke="{DynamicResource C_8B93A1}" StrokeThickness="1.4" Opacity="0.6"/>
    <Ellipse Width="12" Height="12" Fill="{DynamicResource C_16191E}"/>
  </Grid>
  <Path Data="M 88,70 L 66,40" Stroke="{DynamicResource Ouro}" StrokeThickness="3.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" RenderTransformOrigin="0.88,0.89">
    <Path.RenderTransform><RotateTransform x:Name="Braco"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="84" Canvas.Top="66" Width="9" Height="9" Fill="{DynamicResource Ouro}"/>
  <TextBlock Canvas.Left="30" Canvas.Top="70" Text="HD" FontSize="10" FontWeight="Bold" Foreground="{DynamicResource C_8B93A1}"/>
</Canvas>
'@
    sistema = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Logo" Storyboard.TargetProperty="Opacity" From="0.45" To="1" Duration="0:0:1.4" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="20" Canvas.Top="8" Width="80" Height="54" RadiusX="5" RadiusY="5" Fill="{DynamicResource C_101216}" Stroke="{DynamicResource C_3A404C}" StrokeThickness="3"/>
  <Canvas x:Name="Logo" Canvas.Left="49" Canvas.Top="24">
    <Canvas.Effect><DropShadowEffect BlurRadius="12" ShadowDepth="0" Color="#5AA9F0" Opacity="0.9"/></Canvas.Effect>
    <Rectangle Width="10" Height="10" Fill="{DynamicResource C_5AA9F0}"/>
    <Rectangle Canvas.Left="12" Width="10" Height="10" Fill="{DynamicResource C_5AA9F0}"/>
    <Rectangle Canvas.Top="12" Width="10" Height="10" Fill="{DynamicResource C_5AA9F0}"/>
    <Rectangle Canvas.Left="12" Canvas.Top="12" Width="10" Height="10" Fill="{DynamicResource C_5AA9F0}"/>
  </Canvas>
  <Path Data="M 12,64 L 108,64 L 116,74 L 4,74 Z" Fill="{DynamicResource C_2E333D}"/>
  <Rectangle Canvas.Left="50" Canvas.Top="66" Width="20" Height="3" RadiusX="1.5" RadiusY="1.5" Fill="{DynamicResource C_8B93A1}"/>
</Canvas>
'@
}
$script:CoresDesenhos = @('#0B0C0F', '#101216', '#16191E', '#16291F', '#17140E', '#20242B', '#2E333D', '#2F6B4C', '#3A404C', '#3DD68C', '#5AA9F0', '#8B93A1')

function New-Desenho([string]$Nome) {
    foreach ($c in $script:CoresDesenhos) { [void](Brush $c) }
    return [Windows.Markup.XamlReader]::Parse($script:Desenhos[$Nome])
}

function Render-Pecas($r) {
    $script:UltimoPecas = $r
    try { Update-Pc3D $r } catch { Write-ErroLog ('3D: ' + $_.Exception.Message) }
    $g = $script:UI.PcPecas
    $g.Children.Clear()
    $i = 0
    foreach ($p in $r.Pecas) {
        $card = New-Card
        $card.Margin = '0,8,0,14'; $card.Padding = '16,18,16,16'; $card.Cursor = 'Hand'
        $sp = New-Object Windows.Controls.StackPanel
        $vb = New-Object Windows.Controls.Viewbox
        $vb.Height = 74; $vb.Stretch = 'Uniform'
        try { $vb.Child = New-Desenho $p.Tipo } catch {}
        [void]$sp.Children.Add($vb)
        $t = New-Tb $p.T 11 'Bold' '#7D8594'; $t.Margin = '0,14,0,4'; $t.HorizontalAlignment = 'Center'
        [void]$sp.Children.Add($t)
        $l1 = New-Tb $p.L1 13.5 'SemiBold'; $l1.TextAlignment = 'Center'; $l1.MaxHeight = 40; $l1.TextTrimming = 'CharacterEllipsis'
        [void]$sp.Children.Add($l1)
        $l2 = New-Tb $p.L2 11.5 'Normal' '#8B93A1'; $l2.TextAlignment = 'Center'; $l2.Margin = '0,3,0,0'
        [void]$sp.Children.Add($l2)
        $card.Child = $sp
        $tt = New-Object Windows.Media.TranslateTransform
        $card.RenderTransform = $tt
        $card.Add_MouseEnter({
            $this.BorderBrush = Brush '#D9A441'
            $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'
            $a = New-Anim $this.RenderTransform.Y -6 180; $a.EasingFunction = $e
            $this.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $a)
        })
        $card.Add_MouseLeave({
            $this.BorderBrush = Brush '#23272F'
            $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'
            $a = New-Anim $this.RenderTransform.Y 0 220; $a.EasingFunction = $e
            $this.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $a)
        })
        # Entrada em cascata
        $card.Opacity = 0
        $f = New-Anim 0 1 380; $f.BeginTime = [TimeSpan]::FromMilliseconds(90 * $i)
        $card.BeginAnimation([Windows.UIElement]::OpacityProperty, $f)
        $s = New-Anim 22 0 420; $s.BeginTime = [TimeSpan]::FromMilliseconds(90 * $i)
        $ez = New-Object Windows.Media.Animation.QuarticEase; $ez.EasingMode = 'EaseOut'; $s.EasingFunction = $ez
        $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $s)
        [void]$g.Children.Add($card)
        $i++
    }
    Set-EspacoGrade $g 14
}

function Render-Upgrade($lista) {
    $p = $script:UI.PcUpgrade
    $p.Children.Clear()
    $estilo = @{ sim = @(0xE73E, '#3DD68C', 'Dá'); talvez = @(0xE946, '#5AA9F0', 'Talvez'); nao = @(0xE711, '#6E7684', 'Não dá') }
    foreach ($u in $lista) {
        $e = $estilo[$u.S]
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,6,0,6'
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = 'Auto'
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = '*'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
        $ic = New-Icone $e[0] 15 $e[1]; $ic.Margin = '0,2,12,0'; $ic.VerticalAlignment = 'Top'
        $sp = New-Object Windows.Controls.StackPanel
        $topo = New-Object Windows.Controls.WrapPanel
        $nm = New-Tb $u.T 14 'SemiBold'; $nm.Margin = '0,0,8,0'
        [void]$topo.Children.Add($nm)
        [void]$topo.Children.Add((New-Selo $e[2] '#20242B' $e[1]))
        [void]$sp.Children.Add($topo)
        $d = New-Tb $u.D 12.5 'Normal' '#8B93A1'; $d.Margin = '0,3,0,0'
        [void]$sp.Children.Add($d)
        [Windows.Controls.Grid]::SetColumn($sp, 1)
        [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
        [void]$p.Children.Add($g)
    }
}

function Render-Potencial($r) {
    $itens = @($r.Pot)
    $pct = Get-Pontuacao
    $itens += @{ Ok = ($pct -ge 85); T = 'Otimizações do Windows'; D = 'Use o Boost no Painel.' }
    $m = Get-ModoAtual
    $itens += @{ Ok = ($m -ne 'economia'); T = 'Modo de desempenho'; D = 'O modo Economia segura o processador.' }
    $ini = 0; if ($script:StartupItens) { $ini = @($script:StartupItens.Values | Where-Object { $_.Ativo }).Count }
    $itens += @{ Ok = ($ini -le 8); T = 'Inicialização enxuta'; D = "$ini programas abrem com o Windows." }
    $t = $script:Sync.Temp
    if ($null -ne $t) { $itens += @{ Ok = ($t -lt 80); T = 'Temperatura sob controle'; D = 'Quente demais: o processador reduz a velocidade sozinho.' } }
    $ok = @($itens | Where-Object { $_.Ok }).Count
    $p = [int][math]::Round(100 * $ok / [math]::Max(1, $itens.Count))
    $script:UI.PotPct.Text = "$p%"
    $cor = '#3DD68C'; if ($p -lt 85) { $cor = '#E5B256' }; if ($p -lt 60) { $cor = '#F0616D' }
    $script:UI.PotArco.Stroke = Brush $cor
    # anima o arco enchendo
    $script:PotAlvo = $p; $script:PotAtual = 0
    $script:TimerPot = New-Object Windows.Threading.DispatcherTimer
    $script:TimerPot.Interval = [TimeSpan]::FromMilliseconds(16)
    $script:TimerPot.Add_Tick({
        $script:PotAtual += [math]::Max(0.6, ($script:PotAlvo - $script:PotAtual) * 0.12)
        if ($script:PotAtual -ge $script:PotAlvo) { $script:PotAtual = $script:PotAlvo; $this.Stop() }
        $script:UI.PotArco.Data = Get-ArcoGeo 59 59 54 -90 (3.6 * $script:PotAtual)
    })
    $script:TimerPot.Start()
    $l = $script:UI.PotLista
    $l.Children.Clear()
    foreach ($x in @($itens | Sort-Object { $_.Ok })) {
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.Margin = '0,3,0,3'
        if ($x.Ok) { $ic = New-Icone 0xE73E 12 '#3DD68C' } else { $ic = New-Icone 0xE7BA 12 '#E5B256' }
        $ic.Margin = '0,2,9,0'; $ic.VerticalAlignment = 'Top'
        $tx = New-Object Windows.Controls.StackPanel
        [void]$tx.Children.Add((New-Tb $x.T 13 'SemiBold'))
        if (-not $x.Ok -and $x.D) { [void]$tx.Children.Add((New-Tb $x.D 11.5 'Normal' '#8B93A1')) }
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
        [void]$l.Children.Add($sp)
    }
}

# ---------------- Pente de RAM do Painel (os chips acendem com o uso) ----------------
$script:RamChips = @()
function Initialize-RamPente {
    $c = $script:UI.RamPente
    $c.Children.Clear()
    $pcb = New-Object Windows.Shapes.Rectangle
    $pcb.Width = 132; $pcb.Height = 26; $pcb.RadiusX = 3; $pcb.RadiusY = 3
    $pcb.Fill = Brush '#16291F'; $pcb.Stroke = Brush '#2F6B4C'; $pcb.StrokeThickness = 1.2
    [Windows.Controls.Canvas]::SetTop($pcb, 2)
    [void]$c.Children.Add($pcb)
    $script:RamChips = @()
    for ($i = 0; $i -lt 8; $i++) {
        $ch = New-Object Windows.Shapes.Rectangle
        $ch.Width = 12; $ch.Height = 15; $ch.RadiusX = 1.5; $ch.RadiusY = 1.5
        $ch.Fill = Brush '#0B0C0F'
        $x = 6 + $i * 15.6; if ($i -ge 4) { $x += 2 }
        [Windows.Controls.Canvas]::SetLeft($ch, $x); [Windows.Controls.Canvas]::SetTop($ch, 6)
        [void]$c.Children.Add($ch)
        $script:RamChips += $ch
    }
    $ct = New-Object Windows.Shapes.Rectangle
    $ct.Width = 124; $ct.Height = 5; $ct.Fill = $script:OuroBrush
    [Windows.Controls.Canvas]::SetLeft($ct, 4); [Windows.Controls.Canvas]::SetTop($ct, 30)
    [void]$c.Children.Add($ct)
    $nt = New-Object Windows.Shapes.Rectangle
    $nt.Width = 4; $nt.Height = 8; $nt.Fill = Brush '#16191E'
    [Windows.Controls.Canvas]::SetLeft($nt, 68); [Windows.Controls.Canvas]::SetTop($nt, 29)
    [void]$c.Children.Add($nt)
}
function Update-RamPente([double]$Pct) {
    if ($script:RamChips.Count -eq 0) { return }
    $acesos = [math]::Ceiling($Pct / 12.5)
    for ($i = 0; $i -lt $script:RamChips.Count; $i++) {
        if ($i -lt $acesos) {
            if ($Pct -ge 85) { $script:RamChips[$i].Fill = Brush '#F0616D' } else { $script:RamChips[$i].Fill = $script:OuroBrush }
        } else { $script:RamChips[$i].Fill = Brush '#0B0C0F' }
    }
}
