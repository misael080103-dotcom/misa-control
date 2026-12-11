# ================================================================
#  INSTALADOR DO MISA CONTROL
#  Instala para o usuário atual (não precisa de administrador):
#  %LOCALAPPDATA%\MisaControl\app + atalhos + "Aplicativos instalados".
# ================================================================
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$Versao   = '5.0'
$Origem   = Split-Path -Parent $PSCommandPath
$Destino  = Join-Path $env:LOCALAPPDATA 'MisaControl\app'
$ChaveDes = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl'

# Versão já instalada (se houver)
$Instalada = $null
try { $Instalada = (Get-ItemProperty -Path $ChaveDes -ErrorAction Stop).DisplayVersion } catch {}
if (-not $Instalada -and (Test-Path (Join-Path $Destino 'MisaControl.ps1'))) {
    $l = Select-String -LiteralPath (Join-Path $Destino 'MisaControl.ps1') -Pattern "^\`$script:Versao = '([^']+)'" -List -ErrorAction SilentlyContinue
    if ($l) { $Instalada = $l.Matches[0].Groups[1].Value } else { $Instalada = 'anterior' }
}

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Instalar o Cloud Boost" Width="580" Height="700" WindowStartupLocation="CenterScreen"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="NoResize"
        FontFamily="Segoe UI Variable Text, Segoe UI" UseLayoutRounding="True">
  <Window.Resources>
    <LinearGradientBrush x:Key="Ouro" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#5BD8FF" Offset="0"/><GradientStop Color="#2F8CFF" Offset="0.55"/><GradientStop Color="#1F6FE6" Offset="1"/>
    </LinearGradientBrush>
    <Style x:Key="BtnOuro" TargetType="Button">
      <Setter Property="Foreground" Value="#17140E"/><Setter Property="FontSize" Value="15"/><Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Height" Value="48"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="12" Background="{StaticResource Ouro}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="22,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.9"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.75"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#ECEEF2"/><Setter Property="FontSize" Value="14"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Height" Value="48"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="12" Background="#20242B" BorderBrush="#2E333D" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="22,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#262B34"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Marca" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#C9CED8"/><Setter Property="FontSize" Value="13.5"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,0,12"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="caixa" Width="20" Height="20" CornerRadius="6" BorderThickness="1.5" BorderBrush="#3A404C" Background="#1A1D23" Margin="0,0,11,0">
                <TextBlock x:Name="v" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="12" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter VerticalAlignment="Center"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="caixa" Property="Background" Value="#2F8CFF"/>
                <Setter TargetName="caixa" Property="BorderBrush" Value="#2F8CFF"/>
                <Setter TargetName="v" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Border x:Name="Fundo" CornerRadius="18" Background="#0E1013" BorderBrush="#262B34" BorderThickness="1" Margin="14">
    <Border.Effect><DropShadowEffect BlurRadius="24" ShadowDepth="0" Opacity="0.55" Color="#000000"/></Border.Effect>
    <Grid>
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

      <!-- Barra de cima (arrastar / fechar) -->
      <Grid x:Name="Topo" Background="Transparent" Height="44">
        <TextBlock Text="Instalação" Foreground="#6E7684" FontSize="12" VerticalAlignment="Center" Margin="22,0,0,0"/>
        <Button x:Name="BtnX" HorizontalAlignment="Right" Width="46" Height="36" Margin="0,4,8,0" Cursor="Hand">
          <Button.Template>
            <ControlTemplate TargetType="Button">
              <Border x:Name="b" CornerRadius="8" Background="Transparent">
                <TextBlock Text="&#xE8BB;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="11" Foreground="#9AA2AF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
              <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#C42B1C"/></Trigger></ControlTemplate.Triggers>
            </ControlTemplate>
          </Button.Template>
        </Button>
      </Grid>

      <StackPanel Grid.Row="1" Margin="40,6,40,0">
        <!-- Logo -->
        <Grid HorizontalAlignment="Center" Width="96" Height="96" Margin="0,4,0,18">
          <Border x:Name="Halo" CornerRadius="28" Background="{StaticResource Ouro}" Opacity="0.35" RenderTransformOrigin="0.5,0.5">
            <Border.Effect><BlurEffect Radius="26"/></Border.Effect>
            <Border.RenderTransform><ScaleTransform x:Name="HaloEsc" ScaleX="1" ScaleY="1"/></Border.RenderTransform>
          </Border>
          <Border CornerRadius="26" Background="{StaticResource Ouro}">
            <Viewbox Width="96" Height="96"><Grid Width="44" Height="44">
              <Ellipse Width="13" Height="13" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="10,18.5,0,0" Fill="#FFFFFF"/>
              <Ellipse Width="17" Height="17" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="15,11,0,0" Fill="#FFFFFF"/>
              <Ellipse Width="12" Height="12" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="24.5,19.5,0,0" Fill="#FFFFFF"/>
              <Rectangle Width="14" Height="7.5" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="16.5,24,0,0" Fill="#FFFFFF"/>
              <Path Data="M 23.5,29.2 L 23.5,19.8 M 19.6,23.6 L 23.5,19.6 L 27.4,23.6" Stroke="#1F6FE6" StrokeThickness="2.8" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
            </Grid></Viewbox>
          </Border>
        </Grid>
        <TextBlock HorizontalAlignment="Center" FontSize="30" FontWeight="Bold" Foreground="#F6F7F9">
          <Run Text="Cloud"/><Run Text=" Boost" Foreground="#3C9BFE" FontWeight="SemiBold"/>
        </TextBlock>
        <TextBlock x:Name="TxtVersao" HorizontalAlignment="Center" FontSize="13" Foreground="#8B93A1" Margin="0,4,0,0"/>
        <TextBlock x:Name="TxtSub" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" FontSize="13.5" Foreground="#AAB1BD" Margin="0,16,0,0"
                   Text="Otimizador do Windows: limpeza, manutenção, modos de desempenho, jogos com FPS na tela e uma assistente que explica tudo. Sem assinatura e tudo pode ser desfeito."/>

        <!-- Opções -->
        <Border x:Name="Opcoes" CornerRadius="14" Background="#16191E" BorderBrush="#23272F" BorderThickness="1" Padding="20,18,20,8" Margin="0,24,0,0">
          <StackPanel>
            <CheckBox x:Name="ChkDesktop" Style="{StaticResource Marca}" Content="Criar atalho na Área de Trabalho" IsChecked="True"/>
            <CheckBox x:Name="ChkAbrir" Style="{StaticResource Marca}" Content="Abrir o Cloud Boost quando terminar" IsChecked="True"/>
            <Border Height="1" Background="#23272F" Margin="0,2,0,14"/>
            <TextBlock Text="PERMISSÕES" FontSize="11" FontWeight="Bold" Foreground="#58A9FF" Margin="0,0,0,10"/>
            <CheckBox x:Name="ChkAdmin" Style="{StaticResource Marca}" Content="Abrir sempre como administrador, sem o Windows perguntar toda vez" IsChecked="True"/>
            <CheckBox x:Name="ChkIniciar" Style="{StaticResource Marca}" Content="Iniciar com o Windows (fica na bandeja cuidando do PC)" IsChecked="True"/>
            <TextBlock x:Name="TxtLocal" FontSize="11.5" Foreground="#6E7684" TextWrapping="Wrap" Margin="0,0,0,10"/>
          </StackPanel>
        </Border>

        <!-- Progresso -->
        <StackPanel x:Name="Progresso" Margin="0,26,0,0" Visibility="Collapsed">
          <Grid Height="8">
            <Border CornerRadius="4" Background="#20242B"/>
            <Border x:Name="Barra" CornerRadius="4" Background="{StaticResource Ouro}" HorizontalAlignment="Left" Width="0"/>
          </Grid>
          <TextBlock x:Name="TxtEtapa" FontSize="13.5" Foreground="#C9CED8" Margin="0,12,0,0" HorizontalAlignment="Center"/>
          <StackPanel x:Name="Etapas" Margin="40,16,0,0"/>
        </StackPanel>

        <!-- Fim -->
        <StackPanel x:Name="Fim" Margin="0,22,0,0" Visibility="Collapsed">
          <Border Width="54" Height="54" CornerRadius="27" Background="#3DD68C" HorizontalAlignment="Center" RenderTransformOrigin="0.5,0.5">
            <Border.RenderTransform><ScaleTransform x:Name="OkEsc" ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
            <TextBlock Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="24" Foreground="#0E1013" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <TextBlock x:Name="TxtFim" HorizontalAlignment="Center" FontSize="19" FontWeight="SemiBold" Foreground="#F6F7F9" Margin="0,14,0,0" Text="Tudo pronto!"/>
          <TextBlock x:Name="TxtFimSub" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" FontSize="13" Foreground="#8B93A1" Margin="0,6,0,0"/>
        </StackPanel>
      </StackPanel>

      <!-- Botões -->
      <Grid Grid.Row="2" Margin="40,0,40,32">
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="12"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Button x:Name="BtnCancelar" Style="{StaticResource Btn}" Content="Cancelar"/>
        <Button x:Name="BtnInstalar" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Instalar"/>
      </Grid>
    </Grid>
  </Border>
</Window>
'@
$W = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$UI = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object { $n = $_.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml'); if ($n) { $UI[$n] = $W.FindName($n) } }

function New-Anim([double]$De, [double]$Para, [int]$Ms) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation($De, $Para, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($Ms))))
    $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'; $a.EasingFunction = $e
    return $a
}

if ($Instalada) {
    $UI.TxtVersao.Text = "Versão $Versao  ·  você tem a $Instalada instalada"
    $UI.BtnInstalar.Content = 'Atualizar'
    $UI.TxtSub.Text = 'Seus ajustes, perfis, jogos e histórico continuam como estão. Feche o Cloud Boost antes de atualizar.'
} else {
    $UI.TxtVersao.Text = "Versão $Versao  ·  Windows 10 e 11"
}
$UI.TxtLocal.Text = "O Cloud Boost precisa de acesso de administrador para mexer em energia, serviços, memória e drivers. Com as permissões marcadas, o Windows pergunta uma única vez agora e nunca mais. Instala só para você, em $Destino."

# Halo do logo respirando (só nesta janela, para quando instala)
$h = New-Anim 1 1.12 1600; $h.AutoReverse = $true; $h.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
[Windows.Media.Animation.Timeline]::SetDesiredFrameRate($h, 30)
$UI.HaloEsc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $h)
$UI.HaloEsc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $h)

$UI.Topo.Add_MouseLeftButtonDown({ try { $W.DragMove() } catch {} })
$UI.BtnX.Add_Click({ if (-not $script:Rodando) { $W.Close() } })
$UI.BtnCancelar.Add_Click({ if (-not $script:Rodando) { $W.Close() } })

# ---------------- Etapas ----------------
$script:Rodando = $false
$script:Passo = 0
$script:Alvo = $null
$script:Csc = $null
$script:Erros = New-Object System.Collections.ArrayList
$Nomes = @('Configurando as permissões', 'Copiando os arquivos', 'Criando o aplicativo', 'Criando os atalhos', 'Registrando no Windows')
$script:Linhas = @()
foreach ($n in $Nomes) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.Margin = '0,0,0,8'
    $ic = New-Object Windows.Controls.TextBlock; $ic.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; $ic.Text = [string][char]0xEA3A; $ic.FontSize = 13; $ic.Width = 24; $ic.Foreground = '#3A404C'; $ic.VerticalAlignment = 'Center'
    $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $n; $tx.FontSize = 13; $tx.Foreground = '#6E7684'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
    [void]$UI.Etapas.Children.Add($sp)
    $script:Linhas += , @($ic, $tx)
}
function Set-Etapa([int]$i, [string]$Estado) {
    $l = $script:Linhas[$i]
    switch ($Estado) {
        'rodando' { $l[0].Text = [string][char]0xEA3A; $l[0].Foreground = '#58A9FF'; $l[1].Foreground = '#ECEEF2' }
        'ok'      { $l[0].Text = [string][char]0xE73E; $l[0].Foreground = '#3DD68C'; $l[1].Foreground = '#AAB1BD' }
        'aviso'   { $l[0].Text = [string][char]0xE7BA; $l[0].Foreground = '#58A9FF'; $l[1].Foreground = '#AAB1BD' }
    }
    $UI.TxtEtapa.Text = $Nomes[$i] + '...'
    $larg = $UI.Progresso.ActualWidth
    $alvo = $larg * ($i + $(if ($Estado -eq 'rodando') { 0.5 } else { 1 })) / $Nomes.Count
    $UI.Barra.BeginAnimation([Windows.FrameworkElement]::WidthProperty, (New-Anim $UI.Barra.ActualWidth $alvo 380))
}

function Start-Permissoes {
    $adm = 0; if ($UI.ChkAdmin.IsChecked) { $adm = 1 }
    $ini = 0; if ($UI.ChkIniciar.IsChecked) { $ini = 1 }
    $usuario = "$env:USERDOMAIN\$env:USERNAME"
    Remove-Item -LiteralPath (Join-Path $env:TEMP 'misa_permissoes.log') -Force -ErrorAction SilentlyContinue
    $arg = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Destino "{1}" -Usuario "{2}" -Admin {3} -Iniciar {4}' -f (Join-Path $Origem 'Permissoes.ps1'), $Destino, $usuario, $adm, $ini
    try { return (Start-Process -FilePath 'powershell.exe' -ArgumentList $arg -Verb RunAs -WindowStyle Hidden -PassThru) }
    catch { return $null }
}
function Invoke-Copiar {
    if (-not (Test-Path $Destino)) { New-Item -ItemType Directory -Path $Destino -Force | Out-Null }
    foreach ($a in @('MisaControl.ps1', 'misa.ico', 'Desinstalar.ps1', 'Permissoes.ps1')) {
        Copy-Item -LiteralPath (Join-Path $Origem $a) -Destination $Destino -Force -ErrorAction Stop
    }
    # Canal de atualização automática (se esta cópia tiver um)
    $canal = Join-Path $Origem 'canal.txt'
    if (Test-Path -LiteralPath $canal) { Copy-Item -LiteralPath $canal -Destination $Destino -Force }
    Get-ChildItem -LiteralPath $Destino -File | Unblock-File -ErrorAction SilentlyContinue
}
function Start-Compilar {
    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
    $exe = Join-Path $Destino 'MisaControl.exe'
    if (Test-Path $exe) { Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue }
    if (-not (Test-Path $csc)) { return $null }
    $arg = '/nologo /target:winexe /out:"{0}" /win32icon:"{1}" /win32manifest:"{2}" /reference:System.Windows.Forms.dll "{3}"' -f $exe, (Join-Path $Destino 'misa.ico'), (Join-Path $Origem 'app.manifest'), (Join-Path $Origem 'Launcher.cs')
    return (Start-Process -FilePath $csc -ArgumentList $arg -WindowStyle Hidden -PassThru)
}
function Invoke-Atalhos {
    $exe = Join-Path $Destino 'MisaControl.exe'
    $ps1 = Join-Path $Destino 'MisaControl.ps1'
    $s = New-Object -ComObject WScript.Shell
    $pastas = @(Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs')
    $desk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Cloud Boost.lnk'
    if ($UI.ChkDesktop.IsChecked) { $pastas += [Environment]::GetFolderPath('Desktop') }
    elseif (Test-Path $desk) { Remove-Item -LiteralPath $desk -Force -ErrorAction SilentlyContinue }
    foreach ($p in @((Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), [Environment]::GetFolderPath('Desktop'))) { Remove-Item -LiteralPath (Join-Path $p 'Misa Control.lnk') -Force -ErrorAction SilentlyContinue }
    foreach ($p in $pastas) {
        $l = $s.CreateShortcut((Join-Path $p 'Cloud Boost.lnk'))
        if (Test-Path $exe) { $l.TargetPath = $exe; $l.Arguments = '' }
        else { $l.TargetPath = 'powershell.exe'; $l.Arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $ps1 + '"' }
        $l.IconLocation = (Join-Path $Destino 'misa.ico') + ',0'
        $l.WorkingDirectory = $Destino
        $l.Description = 'Cloud Boost - otimizador do Windows'
        $l.Save()
    }
    if (Test-Path $exe) { $script:Alvo = $exe } else { $script:Alvo = $ps1 }
}
function Invoke-Registrar {
    if (-not (Test-Path $ChaveDes)) { New-Item -Path $ChaveDes -Force | Out-Null }
    $des = Join-Path $Destino 'Desinstalar.ps1'
    $kb = [int](((Get-ChildItem -LiteralPath $Destino -File | Measure-Object -Property Length -Sum).Sum) / 1KB)
    $vals = @{
        DisplayName = 'Cloud Boost'; DisplayVersion = $Versao; Publisher = 'Misael Rodrigues'
        DisplayIcon = (Join-Path $Destino 'misa.ico'); InstallLocation = $Destino
        InstallDate = (Get-Date).ToString('yyyyMMdd')
        UninstallString = ('powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $des + '"')
        Comments = 'Otimizador do Windows'
    }
    foreach ($k in $vals.Keys) { Set-ItemProperty -Path $ChaveDes -Name $k -Value $vals[$k] -Type String }
    foreach ($k in @('NoModify', 'NoRepair')) { Set-ItemProperty -Path $ChaveDes -Name $k -Value 1 -Type DWord }
    Set-ItemProperty -Path $ChaveDes -Name 'EstimatedSize' -Value $kb -Type DWord
}

$script:Timer = New-Object Windows.Threading.DispatcherTimer
$script:Timer.Interval = [TimeSpan]::FromMilliseconds(220)
$script:Timer.Add_Tick({
    try {
        switch ($script:Passo) {
            0 { Set-Etapa 0 'rodando'; $script:Perm = Start-Permissoes; $script:Inicio = Get-Date; $script:Passo = 1 }
            1 {
                if ($script:Perm -and -not $script:Perm.HasExited -and ((Get-Date) - $script:Inicio).TotalSeconds -lt 60) { return }
                $ok = $false
                try { $ok = ($script:Perm -and $script:Perm.HasExited -and $script:Perm.ExitCode -eq 0) } catch {}
                if (-not $ok) { try { $ok = ((Get-Content -LiteralPath (Join-Path $env:TEMP 'misa_permissoes.log') -TotalCount 1 -ErrorAction Stop) -eq 'ok') } catch {} }
                if ($ok) { Set-Etapa 0 'ok' }
                else { Set-Etapa 0 'aviso'; [void]$script:Erros.Add('Permissões não configuradas (o aviso do Windows foi recusado?). O app funciona igual, mas o Windows vai pedir permissão toda vez que abrir. Rode o instalador de novo para configurar.') }
                $script:Passo = 2
            }
            2 { Set-Etapa 1 'rodando'; $script:Passo = 3 }
            3 { Invoke-Copiar; Set-Etapa 1 'ok'; $script:Passo = 4 }
            4 { Set-Etapa 2 'rodando'; $script:Csc = Start-Compilar; $script:Inicio = Get-Date; $script:Passo = 5 }
            5 {
                if ($script:Csc -and -not $script:Csc.HasExited -and ((Get-Date) - $script:Inicio).TotalSeconds -lt 40) { return }
                if (Test-Path (Join-Path $Destino 'MisaControl.exe')) { Set-Etapa 2 'ok' }
                else { Set-Etapa 2 'aviso'; [void]$script:Erros.Add('O atalho vai abrir pelo PowerShell (não deu para criar o MisaControl.exe neste PC). Funciona igual.') }
                $script:Passo = 6
            }
            6 { Set-Etapa 3 'rodando'; $script:Passo = 7 }
            7 { Invoke-Atalhos; Set-Etapa 3 'ok'; $script:Passo = 8 }
            8 { Set-Etapa 4 'rodando'; $script:Passo = 9 }
            9 {
                try { Invoke-Registrar; Set-Etapa 4 'ok' } catch { Set-Etapa 4 'aviso'; [void]$script:Erros.Add('Não deu para aparecer em "Aplicativos instalados". Para remover, use o Desinstalar.ps1 da pasta do app.') }
                $script:Passo = 10
            }
            10 { $script:Timer.Stop(); Show-Fim }
        }
    } catch {
        $script:Timer.Stop(); $script:Rodando = $false
        $UI.TxtEtapa.Text = 'Erro: ' + $_.Exception.Message
        $UI.TxtEtapa.Foreground = '#F0616D'
        $UI.BtnInstalar.Content = 'Tentar de novo'; $UI.BtnInstalar.IsEnabled = $true; $UI.BtnCancelar.IsEnabled = $true
        $script:Passo = 0
    }
})

function Show-Fim {
    $script:Rodando = $false
    $UI.Progresso.Visibility = 'Collapsed'
    $UI.Fim.Visibility = 'Visible'
    $e = New-Object Windows.Media.Animation.BackEase; $e.EasingMode = 'EaseOut'; $e.Amplitude = 0.7
    $a = New-Object Windows.Media.Animation.DoubleAnimation(0.3, 1, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(480)))); $a.EasingFunction = $e
    $UI.OkEsc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $a)
    $UI.OkEsc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $a)
    if ($Instalada) { $UI.TxtFim.Text = "Atualizado para a $Versao!" } else { $UI.TxtFim.Text = 'Cloud Boost instalado!' }
    $txt = 'Ele está no Menu Iniciar'
    if ($UI.ChkDesktop.IsChecked) { $txt += ' e na Área de Trabalho' }
    $txt += '. Para fixar na barra de tarefas: abra, clique com o botão direito no ícone e "Fixar na barra de tarefas".'
    if ($script:Erros.Count -gt 0) { $txt += "`n`n" + ($script:Erros -join "`n") }
    $UI.TxtFimSub.Text = $txt
    $UI.BtnCancelar.Content = 'Fechar'; $UI.BtnCancelar.IsEnabled = $true
    $UI.BtnInstalar.Content = 'Abrir o Cloud Boost'; $UI.BtnInstalar.IsEnabled = $true
    $script:Terminou = $true
    if ($UI.ChkAbrir.IsChecked) {
        # Mostra o "pronto" por um instante e abre o app
        $script:TimerAbrir = New-Object Windows.Threading.DispatcherTimer
        $script:TimerAbrir.Interval = [TimeSpan]::FromMilliseconds(1600)
        $script:TimerAbrir.Add_Tick({ $script:TimerAbrir.Stop(); Start-App; $W.Close() })
        $script:TimerAbrir.Start()
    }
}
function Start-App {
    try {
        if ($script:Alvo -like '*.exe') { Start-Process -FilePath $script:Alvo -WorkingDirectory $Destino }
        else { Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $script:Alvo + '"') -WorkingDirectory $Destino }
    } catch {}
}

$UI.BtnInstalar.Add_Click({
    if ($script:Terminou) { if ($script:TimerAbrir) { $script:TimerAbrir.Stop() }; Start-App; $W.Close(); return }
    # Avisa se o Cloud Boost está aberto (a atualização vale depois de reabrir)
    $aberto = $false
    try { $m = [System.Threading.Mutex]::OpenExisting('Local\MisaControl_Instancia', [System.Security.AccessControl.MutexRights]::Synchronize); $m.Dispose(); $aberto = $true } catch {}
    if (-not $aberto) { $aberto = (@(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -in @('Misa Control', 'Cloud Boost') }).Count -gt 0) }
    if ($aberto -and -not $UI.ChkAdmin.IsChecked -and -not $UI.ChkIniciar.IsChecked) {
        $r = [Windows.MessageBox]::Show('O Cloud Boost está aberto. Feche ele antes (botão direito no ícone perto do relógio > Sair) para a nova versão valer.' + "`n`nJá fechei, continuar?", 'Cloud Boost', 'YesNo', 'Information')
        if ($r -ne 'Yes') { return }
    }
    $script:Rodando = $true
    $UI.BtnInstalar.IsEnabled = $false; $UI.BtnCancelar.IsEnabled = $false
    $UI.Opcoes.Visibility = 'Collapsed'; $UI.TxtSub.Visibility = 'Collapsed'
    $UI.Progresso.Visibility = 'Visible'
    $script:Timer.Start()
})

[void]$W.ShowDialog()
