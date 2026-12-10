# ================================================================
#  DIÁLOGOS E AVISOS (substituem as caixas de mensagem do Windows)
# ================================================================
$script:XamlDialogo = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" ShowInTaskbar="False"
        ResizeMode="NoResize" FontFamily="Segoe UI" Foreground="#ECEEF2" Opacity="0">
  <Grid Background="#B80B0C0F">
    <Grid x:Name="Cartao" Width="480" HorizontalAlignment="Center" VerticalAlignment="Center">
      <Border CornerRadius="20" Background="#16191E">
        <Border.Effect>
          <DropShadowEffect BlurRadius="50" ShadowDepth="0" Opacity="0.55" Color="#000000"/>
        </Border.Effect>
      </Border>
      <Border Padding="30,28,30,24" CornerRadius="20" Background="#16191E" BorderBrush="#2E333D" BorderThickness="1">
      <StackPanel>
        <Border x:Name="IconeFundo" Width="48" Height="48" CornerRadius="24" HorizontalAlignment="Left">
          <TextBlock x:Name="Icone" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="22" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <TextBlock x:Name="Titulo" FontSize="20" FontWeight="Bold" Margin="0,16,0,8" TextWrapping="Wrap"/>
        <ScrollViewer MaxHeight="360" VerticalScrollBarVisibility="Auto">
          <TextBlock x:Name="Texto" FontSize="13.5" Foreground="#B4BAC5" TextWrapping="Wrap" LineHeight="20"/>
        </ScrollViewer>
        <StackPanel x:Name="Botoes" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,24,0,0"/>
      </StackPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@

function New-Anim([double]$De, [double]$Para, [int]$Ms) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation
    $a.From = $De; $a.To = $Para
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($Ms))
    return $a
}

$script:TiposDialogo = @{
    info     = @([char]0xE946, '#5AA9F0', '#1B2836')
    sucesso  = @([char]0xE73E, '#3DD68C', '#16291F')
    aviso    = @([char]0xE7BA, '#E5B256', '#2E2716')
    pergunta = @([char]0xE9CE, '#E5B256', '#2E2716')
    erro     = @([char]0xEA39, '#F0616D', '#2E1A1D')
}

function Show-Dialogo([string]$Titulo, [string]$Texto, [string]$Tipo = 'info', [string]$Sim = 'OK', [string]$Nao = '') {
    $dlg = [Windows.Markup.XamlReader]::Parse((Convert-Cores $script:XamlDialogo))
    # A janela do diálogo não herda os recursos da principal: copia as cores do tema e os estilos
    foreach ($k in @($script:W.Resources.Keys)) { try { $dlg.Resources[$k] = $script:W.Resources[$k] } catch {} }
    try { $dlg.Owner = $script:W } catch {}
    if ($script:W.WindowState -eq 'Maximized') {
        $area = [System.Windows.SystemParameters]::WorkArea
        $dlg.Left = $area.Left; $dlg.Top = $area.Top; $dlg.Width = $area.Width; $dlg.Height = $area.Height
    } else {
        $dlg.Left = $script:W.Left; $dlg.Top = $script:W.Top
        $dlg.Width = $script:W.ActualWidth; $dlg.Height = $script:W.ActualHeight
    }
    $t = $script:TiposDialogo[$Tipo]; if (-not $t) { $t = $script:TiposDialogo['info'] }
    $dlg.FindName('Icone').Text = [string]$t[0]
    $dlg.FindName('Icone').Foreground = Brush $t[1]
    $dlg.FindName('IconeFundo').Background = Brush $t[2]
    $dlg.FindName('Titulo').Text = $Titulo
    $dlg.FindName('Texto').Text = $Texto
    $botoes = $dlg.FindName('Botoes')
    if ($Nao) {
        $bn = New-Btn $Nao $false $false { $w = [Windows.Window]::GetWindow($this); $w.Tag = $false; $w.Close() }
        $bn.Margin = '0,0,10,0'
        [void]$botoes.Children.Add($bn)
    }
    $bs = New-Btn $Sim $true $true { $w = [Windows.Window]::GetWindow($this); $w.Tag = $true; $w.Close() }
    $bs.Margin = '0'; $bs.Padding = '24,10'; $bs.IsDefault = $true
    [void]$botoes.Children.Add($bs)
    $dlg.Tag = $false
    $dlg.Add_KeyDown({ if ($_.Key -eq 'Escape') { $this.Tag = $false; $this.Close() } })
    $dlg.Add_Loaded({
        $a = New-Anim 0 1 140
        $this.BeginAnimation([Windows.Window]::OpacityProperty, $a)
    })
    [void]$dlg.ShowDialog()
    return [bool]$dlg.Tag
}

function Confirmar([string]$Texto, [string]$Titulo = 'Tem certeza?', [string]$Sim = 'Continuar', [string]$Nao = 'Cancelar') {
    return (Show-Dialogo $Titulo $Texto 'pergunta' $Sim $Nao)
}
function Avisar([string]$Texto, [string]$Titulo = 'Misa Control', [string]$Tipo = 'info') {
    [void](Show-Dialogo $Titulo $Texto $Tipo 'OK' '')
}

# ---------- Toast (aviso que aparece e some sozinho) ----------
$script:ToastTimer = New-Object Windows.Threading.DispatcherTimer
$script:ToastTimer.Interval = [TimeSpan]::FromMilliseconds(4200)
$script:ToastTimer.Add_Tick({
    $this.Stop()
    $a = New-Anim 1 0 250
    $a.Add_Completed({ $script:UI.Toast.Visibility = 'Collapsed' })
    $script:UI.Toast.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
})
function Show-Toast([string]$Texto, [string]$Tipo = 'sucesso') {
    $t = $script:TiposDialogo[$Tipo]; if (-not $t) { $t = $script:TiposDialogo['info'] }
    $script:UI.ToastIcone.Text = [string]$t[0]
    $script:UI.ToastIcone.Foreground = Brush $t[1]
    $script:UI.ToastTexto.Text = $Texto
    $script:UI.Toast.Visibility = 'Visible'
    $a = New-Anim 0 1 180
    $script:UI.Toast.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    $script:ToastTimer.Stop(); $script:ToastTimer.Start()
    $script:UI.TxtStatus.Text = $Texto
}
