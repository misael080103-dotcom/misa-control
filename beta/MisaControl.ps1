# ================================================================
#  CLOUD BOOST (antigo Misa Control) - Otimizador do Windows de Misael Rodrigues
#  Feito do zero por Misael Rodrigues. Tudo que ele aplica pode ser desfeito.
#  Requer Windows 10/11 e PowerShell 5.1 (já vem no Windows).
# ================================================================
# -Bandeja: abre direto na bandeja (usado ao iniciar com o Windows)
# -Teste: abre sem administrador, só para revisar a interface (as otimizações não são aplicadas)
param([switch]$Bandeja, [switch]$Teste)

$ErrorActionPreference = 'Continue'
# Mede quanto cada parte da abertura demora (vai para o misa.log)
$script:RelogioAbertura = [Diagnostics.Stopwatch]::StartNew()
$script:EtapasAbertura = New-Object System.Collections.ArrayList
function Add-Etapa([string]$Nome) { try { [void]$script:EtapasAbertura.Add(('{0} {1:N0}' -f $Nome, $script:RelogioAbertura.Elapsed.TotalMilliseconds)) } catch {} }
$script:Versao = '5.6.13'
# Nome mostrado para as pessoas (o número de cima é o interno, usado para comparar atualizações)
$script:VersaoNome = '1.3.1'
$script:Beta = $false
$script:ModoTeste = [bool]$Teste
$script:IniciarNaBandeja = [bool]$Bandeja

# ---------- Elevação: o app precisa rodar como administrador ----------
$identidade = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal  = New-Object Security.Principal.WindowsPrincipal($identidade)
$script:EhAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
function Test-Admin { return [bool]$script:EhAdmin }
if (-not $Teste -and -not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $extra = ''; if ($Bandeja) { $extra = ' -Bandeja' }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"" + $extra)
    exit
}

# ---------- Um Cloud Boost por vez ----------
# Se já estiver aberto (mesmo escondido na bandeja), só pede para a janela aparecer e sai.
$script:EvMostrar = $null
if (-not $Teste) { try {
    $segM = New-Object System.Security.AccessControl.MutexSecurity
    $todos = New-Object System.Security.Principal.SecurityIdentifier([System.Security.Principal.WellKnownSidType]::WorldSid, $null)
    $segM.AddAccessRule((New-Object System.Security.AccessControl.MutexAccessRule($todos, [System.Security.AccessControl.MutexRights]::Synchronize, 'Allow')))
    $criado = $false
    $script:Mutex = [System.Threading.Mutex]::new($false, 'Local\MisaControl_Instancia', [ref]$criado, $segM)
    $dono = $false
    try { $dono = $script:Mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $dono = $true }
    if (-not $dono) {
        if (-not $Bandeja) {
            try { $ev = [System.Threading.EventWaitHandle]::OpenExisting('Local\MisaControl_Mostrar'); [void]$ev.Set() } catch {}
        }
        exit
    }
    $script:EvMostrar = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, 'Local\MisaControl_Mostrar')
} catch {} }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
Add-Etapa 'core_wpf'

# ---------- Pastas de dados ----------
$script:AppDir     = Split-Path -Parent $PSCommandPath
$script:DataDir    = Join-Path $env:LOCALAPPDATA 'MisaControl'
$script:BackupDir  = Join-Path $script:DataDir 'backups'
$script:PerfilDir  = Join-Path $script:DataDir 'perfis'
$script:Historico  = Join-Path $script:DataDir 'historico.csv'
foreach ($d in @($script:DataDir, $script:BackupDir, $script:PerfilDir)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}
# Configurações: lidas do disco uma vez e guardadas na memória (sem ler arquivo a cada segundo)
$script:CacheConfig = @{}
function Get-Config([string]$Nome, [string]$Padrao) {
    if ($script:CacheConfig.ContainsKey($Nome)) { $v = $script:CacheConfig[$Nome] }
    else {
        $v = $null
        $a = Join-Path $script:DataDir ($Nome + '.txt')
        if ([IO.File]::Exists($a)) { try { $v = ([string]([IO.File]::ReadAllLines($a, [Text.Encoding]::UTF8) | Select-Object -First 1)).Trim() } catch {} }
        $script:CacheConfig[$Nome] = $v
    }
    if ($v) { return $v }
    return $Padrao
}
function Set-Config([string]$Nome, [string]$Valor) {
    $script:CacheConfig[$Nome] = $Valor
    try { [IO.File]::WriteAllText((Join-Path $script:DataDir ($Nome + '.txt')), $Valor, (New-Object Text.UTF8Encoding($true))) } catch {}
}

# ================================================================
#  TEMAS: escuro / claro / gamer  +  cor de destaque
#  As cores do XAML (escritas no tema escuro) são trocadas na hora de carregar.
# ================================================================
$script:Modo = Get-Config 'modo' 'equilibrio'
$script:Tema = Get-Config 'tema' 'escuro'
if ($script:Tema -notin @('escuro', 'claro')) { $script:Tema = 'escuro' }
# Tema claro pausado (pedido do Misael): volta quando for refeito por inteiro
$script:TemaClaroLigado = $false
if (-not $script:TemaClaroLigado -and $script:Tema -eq 'claro') { $script:Tema = 'escuro'; Set-Config 'tema' 'escuro' }
$script:Destaque = Get-Config 'destaque' 'cloud'
# Marca Cloud Boost: quem estava no dourado antigo (padrão da marca anterior) passa para o Cloud uma vez
if ((Get-Config 'marca_cloud' '') -ne '1') { if ($script:Destaque -eq 'ouro') { $script:Destaque = 'cloud'; Set-Config 'destaque' 'cloud' }; Set-Config 'marca_cloud' '1' }
# Cada modo tem a sua cor (pode desligar no perfil e usar uma cor fixa)
$script:CorDoModo = @{ economia = 'verde'; equilibrio = 'cloud'; desempenho = 'amarelo'; turbo = 'vermelho'; gamer = 'gamer' }
function Get-VisualDoModo([string]$Modo) {
    if ($Modo -eq 'gamer') { return @('gamer', 'gamer') }
    $d = $script:Destaque
    if ((Get-Config 'corpormodo' '1') -eq '1' -and $script:CorDoModo.ContainsKey($Modo)) { $d = $script:CorDoModo[$Modo] }
    return @($script:Tema, $d)
}
$v0 = Get-VisualDoModo $script:Modo
$script:TemaAtivo = $v0[0]; $script:DestaqueAtivo = $v0[1]

# Estilo do app: 'apple' (Liquid Glass, cinzas do macOS e cores do sistema) ou 'classico' (o visual até a 1.0)
$script:Estilo = [string](Get-Config 'estilo' 'apple'); if ($script:Estilo -notin @('apple', 'classico', 'pixel')) { $script:Estilo = 'apple' }
# Tema pixel art: fontes livres (licença OFL) baixadas do repositório na primeira vez que o tema é escolhido
$script:DirFontes = Join-Path $script:DataDir 'fontes'
$script:FontesPixel = @(
    @{ Arq = 'PixelifySans.ttf'; Sha = '9BA86CD010A4DE309D263CEFF8E8044092C9DB7EFDA869620CB9FF1C4389E8A5' },
    @{ Arq = 'Silkscreen.ttf'; Sha = 'C845473330B94C2079CE9AF01C51AC8BA2D99C24F4D14C039843BBB8E642EBD8' }
)
function Test-FontesPixel {
    foreach ($f in $script:FontesPixel) {
        $c = Join-Path $script:DirFontes $f.Arq
        if (-not (Test-Path $c)) { return $false }
        try { if ((Get-FileHash -LiteralPath $c -Algorithm SHA256).Hash -ne $f.Sha) { return $false } } catch { return $false }
    }
    return $true
}
if ($script:Estilo -eq 'pixel' -and -not (Test-FontesPixel)) { $script:Estilo = 'apple' }
$script:Destaques = @{
    cloud     = $(if ($script:Estilo -eq 'pixel' -and (Get-Config 'pixel_paleta' 'sweetie') -eq 'pico8') { @('29ADFF', '83DDFF', '29ADFF', '1D7FD0', '000000') } elseif ($script:Estilo -eq 'pixel') { @('41A6F6', '73EFF7', '41A6F6', '3B5DC9', '1A1C2C') } elseif ($script:Estilo -eq 'apple') { @('0A84FF', '409CFF', '0A84FF', '0A84FF', 'FFFFFF') } else { @('2F8CFF', '58A9FF', '5BD8FF', '1F6FE6', '04121F') })
    ouro      = @('D9A441', 'E5B256', 'F2C46A', 'C98E2C', '17140E')
    ciano     = @('22C3DD', '4FD4EA', '6FE3F5', '1495AE', '04161A')
    esmeralda = @('2FC97D', '52D894', '74E6AB', '1F9A5E', '04170D')
    rubi      = @('E5485F', 'EC6B7E', 'F48A99', 'B8314A', '1C0509')
    roxo      = @('9B6BFF', 'B08CFF', 'C6A9FF', '7646E0', '0F0824')
    gamer     = @('00E5FF', '5CF0FF', 'FF4FD8', '00C8F0', '05040A')
    verde     = @('34D27F', '55DE97', '7BEAAF', '22A862', '03160B')
    azul      = @('4C9BFF', '6DAEFF', '93C5FF', '2F78E0', '03101F')
    amarelo   = @('F5C523', 'F8D24E', 'FBDF7C', 'D9A50C', '191402')
    vermelho  = @('F2475A', 'F56A7A', 'F8909C', 'C72C40', '1C0408')
}
$script:MapaClaro = @{
    '0E1013' = 'F3F4F7'; '121418' = 'FFFFFF'; '14161B' = 'FFFFFF'; '16191E' = 'FFFFFF'; '181B21' = 'F6F7F9'
    '1A1D23' = 'EEF0F4'; '1D2026' = 'E4E7EC'; '20242B' = 'EEF0F4'; '20242C' = 'EEF0F4'; '22262E' = 'ECEEF2'
    '23272F' = 'E4E7EC'; '262B34' = 'E6E9EE'; '2E333D' = 'D6DAE1'; '3A404C' = 'C3C9D3'; '101216' = 'F4F5F8'
    '101217' = 'F7F8FA'; '12141A' = 'FFFFFF'; '0B0C0F' = 'F4F5F8'; '1C2027' = 'FFFFFF'; '0F1114' = 'F3F4F7'
    'ECEEF2' = '15181D'; 'F6F7F9' = '111317'; 'F0F2F5' = '15181D'; 'FFFFFF' = '15181D'; 'F4F5F7' = '15181D'
    'DADDE3' = '2E333D'; 'C9CED8' = '3A404C'; 'B4BAC5' = '4A5260'; 'AAB1BD' = '4A5260'; '9AA2AF' = '5D6573'
    '8B93A1' = '5F6775'; '7D8594' = '636B79'; '6E7684' = '6B7381'
    '3DD68C' = '1F9D5C'; 'F0B429' = 'B07A06'; 'F0616D' = 'D43B4B'; '5AA9F0' = '2D7CD6'; 'C08CF0' = '8B4FD0'; 'F5B83D' = 'C98A0E'; '9DB7FE' = '4A6FD8'
    '16291F' = 'DDF5E8'; '1B2836' = 'E1EEFB'; '2E1A1D' = 'FBE3E6'; '2F6B4C' = '9BD9B8'; '6B2F36' = 'E8A3AC'
    '2A2A2A' = 'ECEEF2'; '0E2A33' = 'DDF4F9'
}
# Padrão Apple (tema escuro): cinzas neutros do macOS, cores do sistema e texto com o contraste da Apple
$script:MapaApple = @{
    '0E1013' = '1C1C1E'; '0F1114' = '1C1C1E'; '0B0C0F' = '161618'; '101216' = '1E1E20'; '101217' = '1E1E20'
    '121418' = '232325'; '12141A' = '232325'; '14161B' = '2A2A2C'; '15181D' = '2C2C2E'; '16191E' = '2C2C2E'
    '181B21' = '323234'; '1A1D23' = '343436'; '1C2027' = '2C2C2E'; '1D2026' = '38383A'; '20242B' = '3A3A3C'
    '20242C' = '3A3A3C'; '22262E' = '3A3A3C'; '23272F' = '38383A'; '262B34' = '3A3A3C'; '2E333D' = '48484A'; '3A404C' = '545456'
    'ECEEF2' = 'F5F5F7'; 'F6F7F9' = 'F5F5F7'; 'F0F2F5' = 'F5F5F7'; 'DADDE3' = 'E5E5EA'; 'C9CED8' = 'D1D1D6'; 'B4BAC5' = 'C7C7CC'
    'AAB1BD' = 'AEAEB2'; '9AA2AF' = 'A1A1A6'; '8B93A1' = '98989D'; '7D8594' = '8E8E93'; '6E7684' = '7C7C80'
    '3DD68C' = '30D158'; 'F0616D' = 'FF453A'; '5AA9F0' = '409CFF'; 'F0B429' = 'FF9F0A'; 'C08CF0' = 'BF5AF2'
    '16291F' = '1C3324'; '1B2836' = '1A2C42'; '2E1A1D' = '3A1F1F'
}
# Tema pixel art: paleta Sweetie 16 (retrô, 16 cores)
$script:MapaPixel = @{
    '0E1013' = '1A1C2C'; '0F1114' = '1A1C2C'; '0B0C0F' = '14152A'; '101216' = '1F2236'; '101217' = '1F2236'
    '121418' = '232846'; '12141A' = '232846'; '14161B' = '29304A'; '15181D' = '333C57'; '16191E' = '333C57'
    '181B21' = '3A4462'; '1A1D23' = '3D4868'; '1C2027' = '333C57'; '1D2026' = '566C86'; '20242B' = '3B4566'
    '20242C' = '3B4566'; '22262E' = '3B4566'; '23272F' = '566C86'; '262B34' = '45507A'; '2E333D' = '566C86'; '3A404C' = '6B829E'
    'ECEEF2' = 'F4F4F4'; 'F6F7F9' = 'F4F4F4'; 'F0F2F5' = 'F4F4F4'; 'DADDE3' = 'E4E8EC'; 'C9CED8' = 'C8D6E0'; 'B4BAC5' = 'B4C8D4'
    'AAB1BD' = 'A8BFCC'; '9AA2AF' = '9DB4C2'; '8B93A1' = '94B0C2'; '7D8594' = '849DB0'; '6E7684' = '74899C'
    '3DD68C' = 'A7F070'; 'F0616D' = 'EF7D57'; '5AA9F0' = '73EFF7'; 'F0B429' = 'FFCD75'; 'C08CF0' = 'C27BC2'
    '16291F' = '1E3B2C'; '1B2836' = '1E3550'; '2E1A1D' = '4A2030'
}
# Paleta PICO-8 (a do videogame de fantasia): fundo preto, azul-marinho e cores vivas
$script:MapaPico = @{
    '0E1013' = '000000'; '0F1114' = '000000'; '0B0C0F' = '000000'; '101216' = '0B1226'; '101217' = '0B1226'
    '121418' = '111D35'; '12141A' = '111D35'; '14161B' = '162443'; '15181D' = '1D2B53'; '16191E' = '1D2B53'
    '181B21' = '25366A'; '1A1D23' = '25366A'; '1C2027' = '1D2B53'; '1D2026' = '5F574F'; '20242B' = '2B3C6E'
    '20242C' = '2B3C6E'; '22262E' = '2B3C6E'; '23272F' = '83769C'; '262B34' = '34477F'; '2E333D' = '5F574F'; '3A404C' = '83769C'
    'ECEEF2' = 'FFF1E8'; 'F6F7F9' = 'FFF1E8'; 'F0F2F5' = 'FFF1E8'; 'DADDE3' = 'F2E6DE'; 'C9CED8' = 'C2C3C7'; 'B4BAC5' = 'C2C3C7'
    'AAB1BD' = 'B4B5BA'; '9AA2AF' = 'A7A8AE'; '8B93A1' = 'A3A0B4'; '7D8594' = '948DAA'; '6E7684' = '83769C'
    '3DD68C' = '00E436'; 'F0616D' = 'FF004D'; '5AA9F0' = '29ADFF'; 'F0B429' = 'FFA300'; 'C08CF0' = 'FF77A8'
    '16291F' = '0B3A1E'; '1B2836' = '0E2A4A'; '2E1A1D' = '3A0A1E'
}
$script:PaletaPixel = [string](Get-Config 'pixel_paleta' 'sweetie')
$script:MapaGamer = @{
    '0E1013' = '08070E'; '121418' = '0C0A15'; '14161B' = '0D0B16'; '16191E' = '12101F'; '181B21' = '151227'
    '1A1D23' = '18152B'; '1D2026' = '1D1933'; '20242B' = '1E1A36'; '20242C' = '1E1A36'; '22262E' = '221D3D'
    '23272F' = '2A2248'; '262B34' = '2C2550'; '2E333D' = '3A2F63'; '3A404C' = '4A3D7A'; '101216' = '0A0912'
    '101217' = '0B0A14'; '12141A' = '0B0A14'; '0B0C0F' = '07060C'; '1C2027' = '15122A'; '0F1114' = '08070E'
}
function Mix-Cor([string]$A, [string]$B, [double]$t) {
    $ra = [Convert]::ToInt32($A.Substring(0, 2), 16); $ga = [Convert]::ToInt32($A.Substring(2, 2), 16); $ba = [Convert]::ToInt32($A.Substring(4, 2), 16)
    $rb = [Convert]::ToInt32($B.Substring(0, 2), 16); $gb = [Convert]::ToInt32($B.Substring(2, 2), 16); $bb = [Convert]::ToInt32($B.Substring(4, 2), 16)
    return ('{0:X2}{1:X2}{2:X2}' -f [int]($rb + ($ra - $rb) * $t), [int]($gb + ($ga - $gb) * $t), [int]($bb + ($ba - $bb) * $t))
}
function Initialize-Tema {
    $d = $script:Destaques[$script:DestaqueAtivo]; if (-not $d) { $d = $script:Destaques['cloud'] }
    $card = '16191E'; $base = @{}
    if ($script:Estilo -eq 'apple') { $card = '2C2C2E'; $base = $script:MapaApple }
    elseif ($script:Estilo -eq 'pixel' -and $script:PaletaPixel -eq 'pico8') { $card = '1D2B53'; $base = $script:MapaPico }
    elseif ($script:Estilo -eq 'pixel') { $card = '333C57'; $base = $script:MapaPixel }
    if ($script:TemaAtivo -eq 'claro') { $card = 'FFFFFF'; $base = $script:MapaClaro }
    if ($script:TemaAtivo -eq 'gamer') { $card = '12101F'; $base = $script:MapaGamer }
    $k = 1.0; if ($script:TemaAtivo -eq 'claro') { $k = 1.25 }
    $m = @{}
    foreach ($e in $base.GetEnumerator()) { $m[$e.Key] = $e.Value }
    $m['D9A441'] = $d[0]; $m['E5B256'] = $d[1]; $m['F2C46A'] = $d[2]; $m['C98E2C'] = $d[3]; $m['17140E'] = $d[4]
    # Botões dourados guardam o brilho original da cor em qualquer tema
    $script:OuroCores = @(('#' + $d[2]), ('#' + $d[3]))
    # Tema claro: os tons claros do destaque viram texto escuro o bastante para ler no branco
    if ($script:TemaAtivo -eq 'claro') { $m['F2C46A'] = Mix-Cor $d[2] '000000' 0.6; $m['E5B256'] = Mix-Cor $d[1] '000000' 0.64 }
    $m['1E1B14'] = Mix-Cor $d[0] $card (0.08 * $k)
    $m['2E2716'] = Mix-Cor $d[0] $card (0.15 * $k)
    $m['3A3220'] = Mix-Cor $d[0] $card (0.22 * $k)
    $m['4A4232'] = Mix-Cor $d[0] $card (0.32 * $k)
    $m['5A4A26'] = Mix-Cor $d[0] $card (0.42 * $k)
    # Fundo levemente tingido com a cor do modo (a interface inteira "veste" a cor)
    if ($script:TemaAtivo -ne 'gamer') {
        $tinta = $(if ($script:Estilo -ne 'classico') { 0.0 } else { 0.045 }); if ($script:TemaAtivo -eq 'claro') { $tinta = 0.07 }
        foreach ($chave in $script:MapaGamer.Keys) {
            $alvo = $chave; if ($m.ContainsKey($chave)) { $alvo = $m[$chave] }
            $m[$chave] = Mix-Cor $d[0] $alvo $tinta
        }
    }
    $script:MapaCores = $m
}
Initialize-Tema
function Convert-Cores([string]$Texto) {
    return [regex]::Replace($Texto, '#([0-9A-Fa-f]{6})(?![0-9A-Fa-f])', [System.Text.RegularExpressions.MatchEvaluator] {
        param($mt)
        $k = $mt.Groups[1].Value.ToUpper()
        if ($script:MapaCores.ContainsKey($k)) { return '#' + $script:MapaCores[$k] }
        return $mt.Value
    })
}
function Get-Cor([string]$Hex) { return (Convert-Cores $Hex) }
# Na janela principal as cores viram "recursos dinâmicos": dá para trocar o tema ao vivo
$script:ChavesXaml = New-Object System.Collections.Generic.HashSet[string]
function Convert-XamlDinamico([string]$Texto) {
    $t = $Texto -replace '\{StaticResource Ouro\}', '{DynamicResource Ouro}'
    $t = [regex]::Replace($t, '(\s(?:Background|Foreground|BorderBrush|Fill|Stroke|CaretBrush|Value))="#([0-9A-Fa-f]{6})"', [System.Text.RegularExpressions.MatchEvaluator] {
        param($mt)
        $k = $mt.Groups[2].Value.ToUpper()
        [void]$script:ChavesXaml.Add($k)
        return ($mt.Groups[1].Value + '="{DynamicResource C_' + $k + '}"')
    })
    return (Convert-Cores $t)
}

# ================================================================
#  ABERTURA ANIMADA (roda em outra thread enquanto o app carrega)
# ================================================================
$script:SplashSync = [hashtable]::Synchronized(@{ Fechar = $false; Texto = 'Preparando...' })
$script:XamlSplash = Convert-Cores @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="480" Height="310" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" Opacity="0">
  <Window.Triggers>
    <EventTrigger RoutedEvent="Window.Loaded">
      <BeginStoryboard>
        <Storyboard>
          <DoubleAnimation Storyboard.TargetProperty="Opacity" From="0" To="1" Duration="0:0:0.35"/>
          <DoubleAnimation Storyboard.TargetName="Escala" Storyboard.TargetProperty="ScaleX" From="0.6" To="1" Duration="0:0:0.7">
            <DoubleAnimation.EasingFunction><BackEase Amplitude="0.5" EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
          </DoubleAnimation>
          <DoubleAnimation Storyboard.TargetName="Escala" Storyboard.TargetProperty="ScaleY" From="0.6" To="1" Duration="0:0:0.7">
            <DoubleAnimation.EasingFunction><BackEase Amplitude="0.5" EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
          </DoubleAnimation>
          <DoubleAnimation Storyboard.TargetName="Brilho" Storyboard.TargetProperty="Opacity" From="0.15" To="0.65" Duration="0:0:1.1" AutoReverse="True" RepeatBehavior="Forever"/>
          <DoubleAnimation Storyboard.TargetName="Corredor" Storyboard.TargetProperty="X" From="-90" To="280" Duration="0:0:1.2" RepeatBehavior="Forever">
            <DoubleAnimation.EasingFunction><SineEase EasingMode="EaseInOut"/></DoubleAnimation.EasingFunction>
          </DoubleAnimation>
          <DoubleAnimation Storyboard.TargetName="Nome" Storyboard.TargetProperty="Opacity" From="0" To="1" BeginTime="0:0:0.25" Duration="0:0:0.5"/>
        </Storyboard>
      </BeginStoryboard>
    </EventTrigger>
  </Window.Triggers>
  <Border CornerRadius="26" Background="#16191E" BorderBrush="#2E333D" BorderThickness="1" Margin="18">
    <Border.Effect><DropShadowEffect BlurRadius="40" ShadowDepth="0" Opacity="0.6" Color="#000000"/></Border.Effect>
    <Grid>
      <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
        <Grid Width="92" Height="92" HorizontalAlignment="Center" RenderTransformOrigin="0.5,0.5">
          <Grid.RenderTransform><ScaleTransform x:Name="Escala" ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
          <Ellipse x:Name="Brilho" Width="130" Height="130" Margin="-19" Fill="#2F8CFE" Opacity="0.3">
            <Ellipse.Effect><BlurEffect Radius="40"/></Ellipse.Effect>
          </Ellipse>
          <Border CornerRadius="26">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                <GradientStop Color="#5BD8FE" Offset="0"/><GradientStop Color="#1F6FE5" Offset="1"/>
              </LinearGradientBrush>
            </Border.Background>
            <Viewbox Width="92" Height="92">
            <Grid Width="44" Height="44">
              <Ellipse Width="13" Height="13" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="10,18.5,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="17" Height="17" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="15,11,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="12" Height="12" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="24.5,19.5,0,0" Fill="#FEFEFE"/>
              <Rectangle Width="14" Height="7.5" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="16.5,24,0,0" Fill="#FEFEFE"/>
              <Path Data="M 23.6,18 L 26.6,18 L 24.3,22.4 L 26.7,22.4 L 21.1,30 L 22.3,24.7 L 19.8,24.7 Z" Fill="#1F6FE5" Stroke="#1F6FE5" StrokeThickness="0.7" StrokeLineJoin="Round"/>
            </Grid>
            </Viewbox>
          </Border>
        </Grid>
        <TextBlock x:Name="Nome" FontSize="28" Foreground="#ECEEF2" HorizontalAlignment="Center" Margin="0,22,0,0" Opacity="0">
          <Run Text="Cloud" FontWeight="Bold"/><Run Text=" Boost" FontWeight="Light" Foreground="#3C9BFE"/>
        </TextBlock>
        <TextBlock x:Name="Status" Text="Preparando..." FontSize="12.5" Foreground="#8B93A1" HorizontalAlignment="Center" Margin="0,6,0,18"/>
        <Border Width="260" Height="4" CornerRadius="2" Background="#23272F" ClipToBounds="True">
          <Border Width="90" HorizontalAlignment="Left" CornerRadius="2" Background="#2F8CFE">
            <Border.RenderTransform><TranslateTransform x:Name="Corredor" X="-90"/></Border.RenderTransform>
          </Border>
        </Border>
      </StackPanel>
    </Grid>
  </Border>
</Window>
'@
$script:WorkSplash = {
    param($a)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $s = $a.Sync
    $w = [Windows.Markup.XamlReader]::Parse($a.Xaml)
    $st = $w.FindName('Status')
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(80)
    $t.Tag = @{ W = $w; S = $s; St = $st; Fechando = $false }
    $t.Add_Tick({
        $x = $this.Tag
        $x.St.Text = [string]$x.S.Texto
        if ($x.S.Fechar -and -not $x.Fechando) {
            $x.Fechando = $true
            $an = New-Object Windows.Media.Animation.DoubleAnimation
            $an.From = 1; $an.To = 0; $an.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(260))
            $an.Add_Completed({ $x.W.Close() }.GetNewClosure())
            $x.W.BeginAnimation([Windows.Window]::OpacityProperty, $an)
        }
    })
    $t.Start()
    [void]$w.ShowDialog()
    $t.Stop()
}
if (-not $script:IniciarNaBandeja) { try {
    $rsSplash = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rsSplash.ApartmentState = 'STA'
    $rsSplash.ThreadOptions = 'ReuseThread'
    $rsSplash.Open()
    $script:PsSplash = [powershell]::Create()
    $script:PsSplash.Runspace = $rsSplash
    [void]$script:PsSplash.AddScript($script:WorkSplash.ToString()).AddArgument(@{ Sync = $script:SplashSync; Xaml = $script:XamlSplash })
    [void]$script:PsSplash.BeginInvoke()
} catch {} }
function Set-Splash([string]$t) { $script:SplashSync.Texto = $t }

# ================================================================
#  FUNÇÕES NATIVAS (compiladas uma vez e guardadas em cache)
# ================================================================
Set-Splash 'Carregando o motor...'
$codigoNativo = @'
using System;
using System.Runtime.InteropServices;
namespace Misa {
  public static class Nativo {
    [DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr hProcess);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string appID);
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr hWnd, int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr hWnd, int index, int value);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);
    [DllImport("powrprof.dll")] public static extern uint PowerSetActiveOverlayScheme(ref Guid g);
    [DllImport("powrprof.dll")] public static extern uint PowerGetEffectiveOverlayScheme(out Guid g);
    [DllImport("ntdll.dll")] static extern int NtSetSystemInformation(int infoClass, ref int info, int length);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr h, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct TOKEN_PRIVILEGES { public int Count; public long Luid; public int Attr; }
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll, ref TOKEN_PRIVILEGES state, int len, IntPtr prev, IntPtr retLen);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
    public static bool Privilegio(string nome) {
      IntPtr t;
      if (!OpenProcessToken(GetCurrentProcess(), 0x28, out t)) return false;
      TOKEN_PRIVILEGES tp = new TOKEN_PRIVILEGES();
      tp.Count = 1; tp.Attr = 2;
      if (!LookupPrivilegeValue(null, nome, out tp.Luid)) return false;
      return AdjustTokenPrivileges(t, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
    }
    // 2 = esvaziar working sets | 3 = gravar lista modificada | 4 = limpar standby | 5 = limpar standby de baixa prioridade
    public static int Memoria(int comando) {
      Privilegio("SeProfileSingleProcessPrivilege");
      Privilegio("SeIncreaseQuotaPrivilege");
      int c = comando;
      return NtSetSystemInformation(80, ref c, 4);
    }
    // Barra de título: escuro (1/0), cor de fundo, cor do texto e da borda em 0x00BBGGRR
    public static void Titulo(IntPtr hwnd, int escuro, int fundo, int texto, int borda) {
      DwmSetWindowAttribute(hwnd, 20, ref escuro, 4);
      DwmSetWindowAttribute(hwnd, 35, ref fundo, 4);
      DwmSetWindowAttribute(hwnd, 36, ref texto, 4);
      DwmSetWindowAttribute(hwnd, 34, ref borda, 4);
    }
    // Janela que deixa o clique passar (contador de FPS por cima do jogo)
    public static void Atravessavel(IntPtr hwnd) {
      int ex = GetWindowLong(hwnd, -20);
      SetWindowLong(hwnd, -20, ex | 0x20 | 0x80000 | 0x80);
    }
    // Volta a aceitar o mouse (para arrastar o contador)
    public static void Solido(IntPtr hwnd) {
      int ex = GetWindowLong(hwnd, -20);
      SetWindowLong(hwnd, -20, (ex & ~0x20) | 0x80000 | 0x80);
    }
  }
  // Arrastar arquivos do Explorer para o app. O app roda como administrador e o Windows
  // bloqueia o arrastar "moderno" vindo de programas comuns; o jeito clássico (WM_DROPFILES)
  // funciona liberando essas mensagens. Tudo aqui em C#: nada de PowerShell a cada mensagem.
  public static class Soltar {
    delegate IntPtr WndProc(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetWindowLongPtr(IntPtr h, int idx, WndProc p);
    [DllImport("user32.dll", EntryPoint = "CallWindowProcW")] static extern IntPtr CallWindowProc(IntPtr prev, IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool ChangeWindowMessageFilterEx(IntPtr h, uint msg, uint action, IntPtr info);
    [DllImport("shell32.dll")] static extern void DragAcceptFiles(IntPtr h, bool aceita);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern uint DragQueryFile(IntPtr hDrop, uint i, System.Text.StringBuilder buf, uint cch);
    [DllImport("shell32.dll")] static extern void DragFinish(IntPtr hDrop);
    static WndProc novo; static IntPtr antigo = IntPtr.Zero;
    public static volatile int Contador = 0;
    public static string[] Arquivos = new string[0];
    public static void Ligar(IntPtr hwnd) {
      if (antigo != IntPtr.Zero) return;
      ChangeWindowMessageFilterEx(hwnd, 0x233, 1, IntPtr.Zero);
      ChangeWindowMessageFilterEx(hwnd, 0x4A, 1, IntPtr.Zero);
      ChangeWindowMessageFilterEx(hwnd, 0x49, 1, IntPtr.Zero);
      DragAcceptFiles(hwnd, true);
      novo = new WndProc(Proc);
      antigo = SetWindowLongPtr(hwnd, -4, novo);
    }
    static IntPtr Proc(IntPtr h, uint m, IntPtr w, IntPtr l) {
      if (m == 0x233) {
        uint n = DragQueryFile(w, 0xFFFFFFFF, null, 0);
        string[] lista = new string[n];
        for (uint i = 0; i < n; i++) { System.Text.StringBuilder sb = new System.Text.StringBuilder(1024); DragQueryFile(w, i, sb, 1024); lista[i] = sb.ToString(); }
        DragFinish(w);
        Arquivos = lista; Contador++;
        return IntPtr.Zero;
      }
      return CallWindowProc(antigo, h, m, w, l);
    }
  }
  // Atalho global (funciona até dentro do jogo): conta quantas vezes foi apertado
  public static class Atalho {
    [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam; public IntPtr lParam; public uint time; public int x; public int y; }
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    public static volatile int Contador = 0;
    public static volatile bool Registrado = false;
    public static int[] Cont = new int[8];
    static System.Threading.Thread fio;
    public static void Iniciar(uint mod, uint vk) { IniciarVarios(new uint[] { mod }, new uint[] { vk }); }
    // Vários atalhos na mesma linha de mensagens (id 1, 2, 3...): Cont[id-1] conta cada um
    public static void IniciarVarios(uint[] mods, uint[] vks) {
      if (fio != null) return;
      fio = new System.Threading.Thread(delegate () {
        for (int i = 0; i < vks.Length && i < 8; i++) { bool ok = RegisterHotKey(IntPtr.Zero, i + 1, mods[i] | 0x4000, vks[i]); if (i == 0) Registrado = ok; }
        MSG m;
        while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) {
          if (m.message == 0x0312) { int id = (int)m.wParam; if (id == 1) Contador++; if (id >= 1 && id <= 8) System.Threading.Interlocked.Increment(ref Cont[id - 1]); }
        }
      });
      fio.IsBackground = true;
      fio.Start();
    }
  }
  // Animações do Windows aplicadas na hora (sem sair da conta)
  public static class Anim {
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiSet(uint a, uint b, IntPtr p, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiGet(uint a, uint b, ref int p, uint f);
    [StructLayout(LayoutKind.Sequential)] struct AI { public uint cb; public int min; }
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW")] static extern bool SpiAI(uint a, uint b, ref AI p, uint f);
    // Efeitos de animação (Win11), menus, caixas, rolagem suave, dicas, esmaecer seleção
    static readonly uint[] Get = new uint[] { 0x1042, 0x1002, 0x1004, 0x1006, 0x1016, 0x1014 };
    public static string Ler() {
      var l = new System.Collections.Generic.List<string>();
      foreach (uint g in Get) { int v = 1; SpiGet(g, 0, ref v, 0); l.Add(v != 0 ? "1" : "0"); }
      AI ai = new AI(); ai.cb = 8; SpiAI(0x48, 8, ref ai, 0); l.Add(ai.min != 0 ? "1" : "0");
      return string.Join(",", l.ToArray());
    }
    public static void Gravar(string estado) {
      string[] p = (estado ?? "").Split(',');
      for (int i = 0; i < Get.Length; i++) {
        bool on = (i < p.Length) ? p[i] == "1" : true;
        SpiSet(Get[i] + 1, 0, new IntPtr(on ? 1 : 0), 3);
      }
      AI ai = new AI(); ai.cb = 8; ai.min = (p.Length > Get.Length && p[Get.Length] == "0") ? 0 : 1;
      SpiAI(0x49, 8, ref ai, 3);
    }
    public static void Desligar() { Gravar("0,0,0,0,0,0,0"); }
    // Sombra das janelas e do cursor (SPI_GET/SETDROPSHADOW e CURSORSHADOW)
    public static string LerSombras() {
      int a = 1, b = 1; SpiGet(0x1024, 0, ref a, 0); SpiGet(0x101A, 0, ref b, 0);
      return (a != 0 ? "1" : "0") + "," + (b != 0 ? "1" : "0");
    }
    public static void GravarSombras(string e) {
      string[] p = (e ?? "1,1").Split(',');
      SpiSet(0x1025, 0, new IntPtr(p[0] == "0" ? 0 : 1), 3);
      SpiSet(0x101B, 0, new IntPtr(p.Length > 1 && p[1] == "0" ? 0 : 1), 3);
    }
  }
  // Perfil da ventoinha dos notebooks ASUS (o mesmo que o Fn+F troca), pelo driver ATKACPI
  public static class Asus {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFile(string n, uint acc, uint share, IntPtr sec, uint disp, uint flags, IntPtr tpl);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool DeviceIoControl(IntPtr h, uint code, byte[] inb, uint inLen, byte[] outb, uint outLen, ref uint ret, IntPtr ov);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    const uint DSTS = 0x53545344, DEVS = 0x53564544;
    public const uint ModoVivo = 0x00110019, ModoRog = 0x00120075;
    static int Chamar(uint metodo, uint dev, int valor, bool comValor) {
      IntPtr h = CreateFile(@"\\.\ATKACPI", 0xC0000000, 3, IntPtr.Zero, 3, 0x80, IntPtr.Zero);
      if (h == IntPtr.Zero || h == new IntPtr(-1)) return -1;
      try {
        int n = comValor ? 8 : 4;
        byte[] inb = new byte[8 + n];
        BitConverter.GetBytes(metodo).CopyTo(inb, 0);
        BitConverter.GetBytes((uint)n).CopyTo(inb, 4);
        BitConverter.GetBytes(dev).CopyTo(inb, 8);
        if (comValor) BitConverter.GetBytes(valor).CopyTo(inb, 12);
        byte[] outb = new byte[16]; uint r = 0;
        if (!DeviceIoControl(h, 0x0022240C, inb, (uint)inb.Length, outb, 16, ref r, IntPtr.Zero)) return -1;
        return BitConverter.ToInt32(outb, 0);
      } finally { CloseHandle(h); }
    }
    // A ASUS usa um "endereço" diferente conforme o modelo:
    //   0x00110018 = fan boost (VivoBook/Zenbook mais antigos): 0 normal, 1 forte, 2 silencioso
    //   0x00120075 = modo térmico (ROG/TUF):                    0 normal, 1 turbo, 2 silencioso
    //   0x00110019 = modo térmico (VivoBook novos):              0 normal, 1 silencioso, 2 forte
    public static string Ultimo = "";
    static readonly uint[] Disps = new uint[] { 0x00110018, 0x00120075, 0x00110019 };
    public static bool Presente(uint d) { int st = Chamar(DSTS, d, 0, false); return st >= 0 && (st & 0x10000) != 0; }
    public static uint Dispositivo() { foreach (uint d in Disps) if (Presente(d)) return d; return 0; }
    // 0 = padrão, 1 = desempenho (ventoinha forte), 2 = silencioso. Manda para todos que o notebook tem.
    public static bool Perfil(int v) {
      bool ok = false; var sb = new System.Text.StringBuilder();
      foreach (uint d in Disps) {
        int st = Chamar(DSTS, d, 0, false);
        sb.AppendFormat("dev 0x{0:X8} status 0x{1:X8}", d, st);
        if (st >= 0 && (st & 0x10000) != 0) {
          int val = v;
          if (d == ModoVivo) { if (v == 1) val = 2; else if (v == 2) val = 1; }
          int r = Chamar(DEVS, d, val, true);
          int depois = Chamar(DSTS, d, 0, false);
          sb.AppendFormat(" -> enviou {0}, resposta {1}, agora 0x{2:X8}", val, r, depois);
          if (r >= 0) ok = true;
        }
        sb.Append("; ");
      }
      Ultimo = sb.ToString();
      return ok;
    }
  }
  // Janela no estilo Apple: barra de título escura e material translúcido do Windows 11 (Mica)
  // Taxa de atualização da tela principal: a atual, a máxima na resolução atual, e trocar
  public static class Tela {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct Modo {
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Nome;
      public short VerEsp, VerDrv, Tam, Extra; public int Campos; public int PosX, PosY; public int Orient, Fixo;
      public short Cor, Duplex, ResY, TT, Agrupa;
      [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Form;
      public short Pixels; public int Bits, Largura, Altura, Flags, Hz;
      public int Icm1, Icm2, Midia, Ponto, R1, R2, Pan1, Pan2;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string d, int n, ref Modo m);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettings(ref Modo m, int f);
    static Modo Novo() { Modo m = new Modo(); m.Tam = (short)Marshal.SizeOf(typeof(Modo)); return m; }
    // { Hz atual, Hz máximo, largura, altura }
    public static int[] Info() {
      Modo a = Novo(); if (!EnumDisplaySettings(null, -1, ref a)) return new int[] { 0, 0, 0, 0 };
      int max = a.Hz; Modo m = Novo();
      for (int i = 0; EnumDisplaySettings(null, i, ref m); i++) { if (m.Largura == a.Largura && m.Altura == a.Altura && m.Bits == a.Bits && m.Hz > max) max = m.Hz; m = Novo(); }
      return new int[] { a.Hz, max, a.Largura, a.Altura };
    }
    public static int Definir(int hz) {
      Modo a = Novo(); if (!EnumDisplaySettings(null, -1, ref a)) return -1;
      a.Hz = hz; a.Campos = 0x400000;
      return ChangeDisplaySettings(ref a, 1);
    }
  }
  public static class Vidro {
    [StructLayout(LayoutKind.Sequential)] public struct Margens { public int L, R, T, B; }
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int t);
    [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref Margens m);
    public static bool TituloEscuro(IntPtr h) { int v = 1; return DwmSetWindowAttribute(h, 20, ref v, 4) == 0; }
    public static bool Mica(IntPtr h, int tipo) {
      Margens m = new Margens(); m.L = -1; m.R = -1; m.T = -1; m.B = -1;
      if (DwmExtendFrameIntoClientArea(h, ref m) != 0) return false;
      int v = tipo; return DwmSetWindowAttribute(h, 38, ref v, 4) == 0;
    }
  }
}
'@
Add-Etapa 'core_antes_nativo'
# O nome do arquivo vem do conteúdo do código: só recompila quando o código C# muda, não a cada atualização
$hashNativo = ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($codigoNativo))) -replace '-', '').Substring(0, 12).ToLower()
$dllNativo = Join-Path $script:DataDir ('nativo_' + $hashNativo + '.dll')
$script:DllNativo = $dllNativo
try {
    if (-not (Test-Path $dllNativo)) { Add-Type -TypeDefinition $codigoNativo -OutputAssembly $dllNativo -OutputType Library -ErrorAction Stop }
    if (-not ('Misa.Nativo' -as [type])) { Add-Type -Path $dllNativo -ErrorAction Stop }
} catch {
    if (-not ('Misa.Nativo' -as [type])) { Add-Type -TypeDefinition $codigoNativo }
}
Add-Etapa 'core_nativo'
try { [void][Misa.Nativo]::SetCurrentProcessExplicitAppUserModelID('MisaRodrigues.MisaControl') } catch {}
try { $c = [Misa.Nativo]::GetConsoleWindow(); if ($c -ne [IntPtr]::Zero) { [void][Misa.Nativo]::ShowWindow($c, 0) } } catch {}

# ---------- Registro de erros (o console fica escondido) ----------
# Pasta para salvar arquivos para a pessoa. A Área de Trabalho costuma estar no OneDrive, que nega
# acesso a programas abertos como administrador; Downloads quase nunca está.
function Get-PastaSegura {
    $l = @()
    try { $dl = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path; if ($dl -and $dl -notmatch 'OneDrive') { $l += $dl } } catch {}
    $l += (Join-Path $env:USERPROFILE 'Downloads')
    foreach ($p in $l) { try { if (Test-Path -LiteralPath $p) { $t = Join-Path $p ('.misa_' + [guid]::NewGuid().ToString('N')); [IO.File]::WriteAllText($t, ''); Remove-Item -LiteralPath $t -Force; return $p } } catch {} }
    $d = Join-Path $script:DataDir 'Arquivos'; if (-not (Test-Path $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
    return $d
}
function Write-ErroLog($ex) {
    try {
        $msg = "[{0}] {1}" -f (Get-Date).ToString('dd/MM/yyyy HH:mm:ss'), $ex
        Add-Content -LiteralPath (Join-Path $script:DataDir 'erro.log') -Value $msg -Encoding UTF8
    } catch {}
    try { Write-Log 'ERRO' ([string]$ex) } catch {}
}
trap {
    Write-ErroLog ($_.Exception.Message + "`r`n" + $_.InvocationInfo.PositionMessage)
    $script:SplashSync.Fechar = $true
    [void][System.Windows.MessageBox]::Show("O Cloud Boost encontrou um erro e precisa fechar:`n`n" + $_.Exception.Message + "`n`nDetalhes em %LOCALAPPDATA%\MisaControl\erro.log", 'Cloud Boost', 'OK', 'Error')
    [Environment]::Exit(1)
}

# ================================================================
#  REGISTRO (direto pela API do Windows, sempre na visão 64 bits)
# ================================================================
function Split-RegPath([string]$Path) {
    $p = $Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
    $hive = $null; $sub = $null
    if ($p -match '^(HKLM:|HKEY_LOCAL_MACHINE)\\?(.*)$') { $hive = [Microsoft.Win32.RegistryHive]::LocalMachine; $sub = $Matches[2] }
    elseif ($p -match '^(HKCU:|HKEY_CURRENT_USER)\\?(.*)$') { $hive = [Microsoft.Win32.RegistryHive]::CurrentUser; $sub = $Matches[2] }
    return @($hive, $sub)
}
function Open-RegKey([string]$Path, [bool]$Escrita = $false, [bool]$Criar = $false) {
    $h = Split-RegPath $Path
    if ($null -eq $h[0]) { return $null }
    $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($h[0], [Microsoft.Win32.RegistryView]::Registry64)
    if ($Criar) { return $base.CreateSubKey($h[1], $true) }
    return $base.OpenSubKey($h[1], $Escrita)
}
function Get-RegValue([string]$Path, [string]$Name) {
    try {
        $k = Open-RegKey $Path
        if (-not $k) { return $null }
        $v = $k.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $k.Close()
        # Vírgula: devolve byte[]/string[] inteiros (sem ela o PowerShell desmonta a lista
        # e a Inicialização mostrava programas desligados como ligados)
        if ($v -is [array]) { return , $v }
        return $v
    } catch { return $null }
}
function Test-RegValue([string]$Path, [string]$Name) {
    try {
        $k = Open-RegKey $Path
        if (-not $k) { return $false }
        $r = ($k.GetValueNames() -contains $Name)
        $k.Close()
        return $r
    } catch { return $false }
}
function Get-RegKind([string]$Path, [string]$Name) {
    try { $k = Open-RegKey $Path; $r = $k.GetValueKind($Name).ToString(); $k.Close(); return $r } catch { return 'String' }
}
function Set-RegValue([string]$Path, [string]$Name, [string]$Type, $Value) {
    $k = Open-RegKey $Path $true $true
    $kind = [Microsoft.Win32.RegistryValueKind]$Type
    switch ($Type) {
        'DWord'  { $v = [int]$Value }
        'QWord'  { $v = [long]$Value }
        'Binary' { $v = [byte[]]$Value }
        'MultiString' { $v = [string[]]$Value }
        default  { $v = [string]$Value }
    }
    $k.SetValue($Name, $v, $kind)
    $k.Close()
}
function Remove-RegValue([string]$Path, [string]$Name) {
    try { $k = Open-RegKey $Path $true; if ($k) { $k.DeleteValue($Name, $false); $k.Close() } } catch {}
}

# ---------- Histórico ----------
function Write-Historico([string]$Acao, [string]$Item) {
    $linha = [pscustomobject]@{ Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Acao = $Acao; Item = $Item }
    try { $linha | Export-Csv -LiteralPath $script:Historico -Append -NoTypeInformation -Encoding UTF8 } catch {}
}
function Get-Historico {
    if (-not (Test-Path $script:Historico)) { return @() }
    try { return @(Import-Csv -LiteralPath $script:Historico -Encoding UTF8) } catch { return @() }
}

# ---------- Utilidades ----------
function Format-Bytes([double]$b) {
    if ($b -ge 1GB) { return ('{0:N1} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    if ($b -ge 1KB) { return ('{0:N0} KB' -f ($b / 1KB)) }
    return ('{0:N0} B' -f $b)
}

function New-RunspaceMisa {
    $iss = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
    try { $iss.ExecutionPolicy = [Microsoft.PowerShell.ExecutionPolicy]::Bypass } catch {}
    $rs = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace($iss)
    $rs.Open()
    return $rs
}

# Executa um trabalho pesado fora da tela (não trava a janela).
# $Work roda em outro runspace: só enxerga o que recebe em $Arg.
function Start-Async([scriptblock]$Work, $Arg = $null, [scriptblock]$Done = {}) {
    $ps = [powershell]::Create()
    $ps.Runspace = New-RunspaceMisa
    [void]$ps.AddScript($Work.ToString())
    if ($null -ne $Arg) { [void]$ps.AddArgument($Arg) }
    $handle = $ps.BeginInvoke()
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(200)
    $timer.Tag = @{ PS = $ps; H = $handle; Done = $Done }
    $timer.Add_Tick({
        $t = $this.Tag
        if ($t.H.IsCompleted) {
            $this.Stop()
            $res = $null
            try { $out = $t.PS.EndInvoke($t.H); if ($out.Count -gt 0) { $res = $out[$out.Count - 1] } } catch { $res = $null }
            if ($res -is [System.Management.Automation.PSObject]) { $res = $res.PSObject.BaseObject }
            $rsp = $t.PS.Runspace; $t.PS.Dispose(); try { $rsp.Dispose() } catch {}
            try { & $t.Done $res } catch { Write-ErroLog $_.Exception.Message; Set-Status ("Erro: " + $_.Exception.Message) }
        }
    })
    $timer.Start()
}

# ---------- Ponto de restauração ----------
$script:WorkPontoRestauracao = {
    param($desc)
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
        New-ItemProperty -Path $k -Name 'SystemRestorePointCreationFrequency' -PropertyType DWord -Value 0 -Force | Out-Null
        Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        return $true
    } catch { return $false }
}
function Get-QtdPontosRestauracao {
    try { return @(Get-ComputerRestorePoint -ErrorAction Stop).Count } catch { return 0 }
}

function Restart-App([bool]$NaBandeja = $false) {
    try { $script:Mutex.ReleaseMutex() } catch {}
    $extra = ''; if ($NaBandeja) { $extra = ' -Bandeja' }
    # Sem janela nenhuma: o processo novo nem cria console (antes piscava uma janela do PowerShell)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Join-Path $PSHOME 'powershell.exe')
    $psi.Arguments = ("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"" + $extra)
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = (Split-Path -Parent $PSCommandPath)
    try { [void][System.Diagnostics.Process]::Start($psi) }
    catch { Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"" + $extra) }
    $script:Reiniciando = $true
    # Encerra este processo de qualquer jeito: uma janela que nunca apareceu (app aberto direto
    # na bandeja) não dispara o fechamento, e o processo antigo ficava rodando junto com o novo.
    try { $script:Sync.Run = $false } catch {}
    try { $script:IconeBandeja.Visible = $false; $script:IconeBandeja.Dispose() } catch {}
    try { if ($script:Overlay) { $script:Overlay.Close() } } catch {}
    try { $script:W.Close() } catch {}
    try { $script:W.Dispatcher.BeginInvoke([Action]{ $script:W.Dispatcher.InvokeShutdown() }) | Out-Null } catch {}
    $t = New-Object System.Threading.Timer({ [Environment]::Exit(0) }, $null, 2500, [System.Threading.Timeout]::Infinite)
    $script:TimerSaidaForcada = $t
}

# ================================================================
#  CENTRAL DE RESTAURAÇÃO: DIÁRIO DE ALTERAÇÕES, LOG E TRAVA DE OPERAÇÃO
#  Toda mudança no sistema vira uma linha no diário (JSON por linha):
#  o que era antes, o que ficou, quando, se deu certo e como desfazer.
#  Mudanças feitas juntas (um Boost, um perfil) recebem o mesmo "lote",
#  para desfazer o conjunto de uma vez. Não depende dos pontos de
#  restauração do Windows (eles continuam sendo criados como reforço).
# ================================================================
$script:DirRestauro = Join-Path $script:DataDir 'Restauracao'
if (-not (Test-Path $script:DirRestauro)) { [void](New-Item -ItemType Directory -Path $script:DirRestauro -Force) }
$script:ArqDiario = Join-Path $script:DirRestauro 'diario.jsonl'
$script:ArqDesfeitos = Join-Path $script:DirRestauro 'desfeitos.txt'
$script:ArqLog = Join-Path $script:DataDir 'misa.log'
$script:LoteAtual = $null

# ---------- Log com níveis (INFO, AVISO, ERRO), até ~1 MB com um arquivo anterior guardado ----------
function Write-Log([string]$Nivel, [string]$Msg) {
    try {
        if ((Test-Path $script:ArqLog) -and (Get-Item $script:ArqLog).Length -gt 1MB) {
            Move-Item -LiteralPath $script:ArqLog -Destination ($script:ArqLog + '.anterior') -Force
        }
        $l = '{0}  {1,-5}  {2}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Nivel, ($Msg -replace "`r?`n", ' | ')
        Add-Content -LiteralPath $script:ArqLog -Value $l -Encoding UTF8
    } catch {}
}

# ---------- Lotes ----------
function Start-Lote([string]$Nome) {
    $script:LoteAtual = @{ Id = (Get-Date).ToString('yyyyMMdd-HHmmss') + '-' + (Get-Random -Maximum 9999).ToString('0000'); Nome = $Nome }
    Write-Log 'INFO' ('Início: ' + $Nome)
}
function Stop-Lote {
    if ($script:LoteAtual) { Write-Log 'INFO' ('Fim: ' + $script:LoteAtual.Nome) }
    $script:LoteAtual = $null
}

# ---------- Diário ----------
# Desfazer: hashtable com Tipo e os dados para voltar. Tipos: tweak, reaplicar, reg, startup, dns, modo, resfriar.
# Sem Desfazer = não reversível pelo app (ex.: app removido, arquivo limpo).
function Add-Diario {
    param([string]$Cat, [string]$Item, [string]$Acao, $Antes = $null, $Depois = $null, [string]$Resultado = 'ok', $Desfazer = $null, [string]$Obs = '')
    $e = [ordered]@{
        id = ([guid]::NewGuid().ToString('N')).Substring(0, 10)
        data = (Get-Date).ToString('s')
        cat = $Cat; item = $Item; acao = $Acao
        antes = $Antes; depois = $Depois
        resultado = $Resultado
        lote = $(if ($script:LoteAtual) { $script:LoteAtual.Id } else { '' })
        loteNome = $(if ($script:LoteAtual) { $script:LoteAtual.Nome } else { '' })
        desfazer = $Desfazer
        obs = $Obs
        versao = $script:Versao
    }
    try { Add-Content -LiteralPath $script:ArqDiario -Value ($e | ConvertTo-Json -Compress -Depth 8) -Encoding UTF8 } catch { Write-Log 'ERRO' ('Diário: ' + $_.Exception.Message) }
    $nivel = 'INFO'; if ($Resultado -eq 'falhou') { $nivel = 'ERRO' } elseif ($Resultado -eq 'parcial') { $nivel = 'AVISO' }
    Write-Log $nivel ('{0} | {1} | {2} | {3}' -f $Cat, $Acao, $Item, $Resultado)
    return $e.id
}
function Get-Desfeitos {
    if (-not (Test-Path $script:ArqDesfeitos)) { return @{} }
    $h = @{}; foreach ($l in @(Get-Content -LiteralPath $script:ArqDesfeitos -ErrorAction SilentlyContinue)) { if ($l) { $h[$l.Trim()] = $true } }
    return $h
}
function Get-Diario([int]$Max = 400) {
    if (-not (Test-Path $script:ArqDiario)) { return @() }
    $des = Get-Desfeitos
    $l = @()
    foreach ($x in @(Get-Content -LiteralPath $script:ArqDiario -Encoding UTF8 -Tail $Max -ErrorAction SilentlyContinue)) {
        if (-not $x) { continue }
        try { $e = $x | ConvertFrom-Json; $e | Add-Member -NotePropertyName desfeito -NotePropertyValue ([bool]$des[$e.id]) -Force; $l += $e } catch {}
    }
    return $l
}

# Converte o que veio do JSON (PSCustomObject) em hashtable para os tipos de desfazer
function ConvertTo-Hash($Obj) {
    if ($null -eq $Obj) { return $null }
    if ($Obj -is [hashtable]) { return $Obj }
    $h = @{}; foreach ($pr in $Obj.PSObject.Properties) { $h[$pr.Name] = $pr.Value }
    return $h
}

# Desfaz uma linha do diário. Devolve $true se conseguiu.
function Undo-Diario($e) {
    $d = ConvertTo-Hash $e.desfazer
    if (-not $d) { return $false }
    $ok = $true
    try {
        switch ([string]$d.Tipo) {
            'tweak' {
                $t = Get-Tweak $d.Id
                if ($t -and (Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml')))) { Undo-Tweak $t } else { $ok = $false }
            }
            'reaplicar' { $t = Get-Tweak $d.Id; if ($t) { Invoke-Tweak $t } else { $ok = $false } }
            'reg' {
                if ($d.Existia) {
                    $v = $d.V
                    if ($d.T -eq 'Binary' -and $v -is [string]) { $v = [Convert]::FromBase64String($v) }
                    Set-RegValue $d.P $d.N $d.T $v
                } else { Remove-RegValue $d.P $d.N }
            }
            'startup' {
                if ($d.Existia -and $d.Bytes) { Set-RegValue $d.Apr $d.Nome 'Binary' ([Convert]::FromBase64String($d.Bytes)) }
                elseif (-not $d.Existia) { Remove-RegValue $d.Apr $d.Nome }
            }
            'dns' {
                foreach ($a in @($d.Adaptadores)) {
                    $a = ConvertTo-Hash $a
                    if ($a.Auto -or -not $a.Servidores) { Set-DnsClientServerAddress -InterfaceIndex ([int]$a.Idx) -ResetServerAddresses -ErrorAction SilentlyContinue }
                    else { Set-DnsClientServerAddress -InterfaceIndex ([int]$a.Idx) -ServerAddresses @($a.Servidores) -ErrorAction SilentlyContinue }
                }
                Clear-DnsClientCache -ErrorAction SilentlyContinue
            }
            'modo' { Set-Modo ([string]$d.Modo) $true }
            'resfriar' { Set-Resfriamento ([bool]$d.Ligar) $true }
            default { $ok = $false }
        }
    } catch { $ok = $false; Write-Log 'ERRO' ('Desfazer ' + $e.item + ': ' + $_.Exception.Message) }
    if ($ok) {
        try { Add-Content -LiteralPath $script:ArqDesfeitos -Value $e.id -Encoding UTF8 } catch {}
        # Otimização, modo e resfriamento já se registram sozinhos ao mudar; os outros ganham uma linha aqui
        if ([string]$d.Tipo -notin @('tweak', 'reaplicar', 'modo', 'resfriar')) {
        [void](Add-Diario 'Restauração' $e.item ('Desfeito: ' + $e.acao) $e.depois $e.antes 'ok' $null ('Desfez a alteração de ' + ([datetime]$e.data).ToString('dd/MM HH:mm')))
        }
    }
    return $ok
}

# ---------- Trava: uma operação grande por vez (Boost, perfil, desfazer tudo, desfazer conjunto) ----------
$script:OperacaoAtual = $null
$script:OperacaoDesde = [datetime]::MinValue
function Enter-Operacao([string]$Nome) {
    # Trava esquecida por um erro no meio não pode bloquear o app para sempre
    if ($script:OperacaoAtual -and ((Get-Date) - $script:OperacaoDesde).TotalMinutes -gt 4) {
        Write-Log 'AVISO' ('Trava de "' + $script:OperacaoAtual + '" liberada por tempo')
        $script:OperacaoAtual = $null
    }
    if ($script:OperacaoAtual) {
        try { Show-Toast ('Espere terminar: ' + $script:OperacaoAtual + '.') 'aviso' } catch {}
        Write-Log 'AVISO' ('Bloqueado "' + $Nome + '" porque "' + $script:OperacaoAtual + '" está rodando')
        return $false
    }
    $script:OperacaoAtual = $Nome
    $script:OperacaoDesde = Get-Date
    Start-Lote $Nome
    return $true
}
function Exit-Operacao { $script:OperacaoAtual = $null; Stop-Lote }

# ---------- Estado original guardado antes da primeira mudança ----------
function Save-PlanoOriginal {
    if (Get-Config 'plano_original' '') { return }
    try {
        $m = [regex]::Match((powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
        if ($m.Success) { Set-Config 'plano_original' $m.Value.ToLower(); Write-Log 'INFO' ('Plano de energia original guardado: ' + $m.Value) }
    } catch {}
}
Add-Etapa '01b_diario'

# ================================================================
#  MARCA CLOUD BOOST
#  O ícone vem do misa.ico instalado pelo instalador do Cloud Boost. Pastas, tarefas e arquivos internos
#  continuam com o nome antigo (MisaControl) para não quebrar nada.
# ================================================================
# Cada versão do ícone tem o próprio arquivo (o antigo pode estar em uso pela bandeja ou pelo Explorer)
$script:IcoMarca = $null
# Ícone novo (o misa.ico que o instalador do Cloud Boost coloca na pasta do app)
$script:IcoMarcaSha = '1511C07FA76CB8F8A7D9FD7752EED73AF1E7F0BB55E85EE8DCE21FA87DD7636D'
function Install-IconeMarca {
    try {
        # O ícone vem do arquivo instalado (sem ícone embutido no script: antivírus desconfiam disso)
        $id = $script:IcoMarcaSha.Substring(0, 8).ToLower()
        $script:IcoMarca = Join-Path $script:DataDir ('cloudboost_' + $id + '.ico')
        if (-not (Test-Path -LiteralPath $script:IcoMarca)) {
            $src = Join-Path $script:AppDir 'misa.ico'
            $ok = $false
            try { $ok = ((Test-Path -LiteralPath $src) -and (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq $script:IcoMarcaSha) } catch {}
            if ($ok) { Copy-Item -LiteralPath $src -Destination $script:IcoMarca -Force }
            else {
                # Instalação antiga sem o ícone novo: usa o que já existir
                $velho = [string](Get-Config 'marca_ico' '')
                if ($velho -and (Test-Path -LiteralPath $velho)) { $script:IcoMarca = $velho } else { $script:IcoMarca = $src }
                return
            }
        }
        # Ícone mudou: atalhos e "Aplicativos instalados" passam a usar o novo
        if ((Get-Config 'marca_ico' '') -ne $script:IcoMarca) {
            $sh = New-Object -ComObject WScript.Shell
            foreach ($p in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
                $lnk = Join-Path $p 'Cloud Boost.lnk'
                if (Test-Path -LiteralPath $lnk) { $l = $sh.CreateShortcut($lnk); $l.IconLocation = $script:IcoMarca + ',0'; $l.Save() }
            }
            $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl'
            if (Test-Path $k) { Set-ItemProperty -Path $k -Name 'DisplayIcon' -Value $script:IcoMarca -ErrorAction SilentlyContinue }
            # Apaga os ícones antigos que não estiverem em uso
            foreach ($f in @(Get-ChildItem -LiteralPath $script:DataDir -Filter 'cloudboost*.ico' -ErrorAction SilentlyContinue)) {
                if ($f.FullName -ne $script:IcoMarca) { try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop } catch {} }
            }
            Set-Config 'marca_ico' $script:IcoMarca
        }
    } catch {
        Write-ErroLog ('Ícone da marca: ' + $_.Exception.Message)
        if (-not $script:IcoMarca -or -not (Test-Path -LiteralPath $script:IcoMarca)) { $script:IcoMarca = Join-Path $script:AppDir 'misa.ico' }
    }
}
# Uma vez: atalhos, "Aplicativos instalados" e desinstalador passam a se chamar Cloud Boost
function Update-MarcaInstalada {
    if ((Get-Config 'marca_atalhos' '') -eq '1') { return }
    try {
        $sh = New-Object -ComObject WScript.Shell
        foreach ($p in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
            $velho = Join-Path $p 'Misa Control.lnk'; $novo = Join-Path $p 'Cloud Boost.lnk'
            if (-not (Test-Path -LiteralPath $velho)) { continue }
            $l = $sh.CreateShortcut($velho)
            $n = $sh.CreateShortcut($novo)
            $n.TargetPath = $l.TargetPath; $n.Arguments = $l.Arguments; $n.WorkingDirectory = $l.WorkingDirectory
            $n.IconLocation = $script:IcoMarca + ',0'; $n.Description = 'Cloud Boost - otimizador do Windows'
            $n.Save()
            if (Test-Path -LiteralPath $novo) { Remove-Item -LiteralPath $velho -Force -ErrorAction SilentlyContinue }
        }
        $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl'
        if (Test-Path $k) {
            Set-ItemProperty -Path $k -Name 'DisplayName' -Value 'Cloud Boost' -ErrorAction SilentlyContinue
            Set-ItemProperty -Path $k -Name 'DisplayIcon' -Value $script:IcoMarca -ErrorAction SilentlyContinue
        }
        # O desinstalador instalado passa a apagar também o atalho novo
        $des = Join-Path $script:AppDir 'Desinstalar.ps1'
        if (Test-Path $des) {
            $t = [IO.File]::ReadAllText($des)
            $velhaLinha = "Remove-Item -LiteralPath (Join-Path `$p 'Misa Control.lnk') -Force"
            if ($t.Contains($velhaLinha) -and -not $t.Contains('Cloud Boost.lnk')) {
                $t = $t.Replace($velhaLinha, $velhaLinha + "`r`n    Remove-Item -LiteralPath (Join-Path `$p 'Cloud Boost.lnk') -Force")
                [IO.File]::WriteAllText($des, $t, (New-Object Text.UTF8Encoding $true))
            }
        }
        Set-Config 'marca_atalhos' '1'
        Write-Log 'INFO' 'Marca Cloud Boost: atalhos, ícone e desinstalador atualizados'
    } catch { Write-ErroLog ('Marca nos atalhos: ' + $_.Exception.Message) }
}

# ---------- Abrir sem piscar janela do PowerShell ----------
# As tarefas que abrem o app como administrador chamavam o powershell.exe direto,
# e o Windows mostra a janela preta por um instante. Um iniciador .vbs abre já escondido.
$script:VbsIniciar = Join-Path $script:AppDir 'iniciar.vbs'
$script:VbsTexto = @'
' Abre o Cloud Boost sem mostrar nenhuma janela do PowerShell
Set sh = CreateObject("WScript.Shell")
pasta = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
extra = ""
If WScript.Arguments.Count > 0 Then extra = " " & WScript.Arguments(0)
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & pasta & "\MisaControl.ps1""" & extra, 0, False
'@
function Update-TarefasSemJanela {
    if ((Get-Config 'tarefas_vbs' '') -eq '1') { return }
    if (-not (Test-Admin)) { return }
    try {
        if (-not (Test-Path -LiteralPath $script:VbsIniciar)) { [IO.File]::WriteAllText($script:VbsIniciar, $script:VbsTexto, [Text.Encoding]::ASCII) }
        $mudou = 0
        foreach ($t in @(@('Misa Control', ''), @('Misa Control - Iniciar com o Windows', ' -Bandeja'))) {
            $tf = Get-ScheduledTask -TaskPath '\Misa\' -TaskName $t[0] -ErrorAction SilentlyContinue
            if (-not $tf) { continue }
            $a = @($tf.Actions)[0]
            if ($a -and [string]$a.Execute -match 'wscript') { continue }
            $arg = '"' + $script:VbsIniciar + '"' + $t[1]
            $nova = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument $arg -WorkingDirectory $script:AppDir
            Set-ScheduledTask -TaskPath '\Misa\' -TaskName $t[0] -Action $nova -ErrorAction Stop | Out-Null
            $mudou++
        }
        Set-Config 'tarefas_vbs' '1'
        if ($mudou) { Write-Log 'INFO' ('Abertura sem janela do PowerShell: ' + $mudou + ' tarefa(s) atualizada(s)') }
    } catch { Write-ErroLog ('Tarefas sem janela: ' + $_.Exception.Message) }
}
Install-IconeMarca
Add-Etapa '01c_marca'

# ================================================================
#  CATÁLOGO DE AJUSTES
#  Ganho: Alto / Médio / Baixo / Duvidoso (honestidade acima de tudo)
#  Rec = entra no Boost (recomendado)
# ================================================================

$P_MM   = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$P_ADV  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$P_CDM  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'

$script:Tweaks = @(
    # ---------------- DESEMPENHO ----------------
    @{ Id = 'power_throttling'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $true
       Nome = 'Desligar o Power Throttling'
       Desc = 'Impede o Windows de "frear" programas que ele acha que estão em segundo plano. Evita travadinhas em apps que rodam minimizados. Gasta um pouco mais de bateria.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; N = 'PowerThrottlingOff'; T = 'DWord'; V = 1 }) }

    @{ Id = 'responsividade'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Prioridade para o que você está usando'
       Desc = 'Reserva menos processador para tarefas de fundo (padrão do Windows: 20%) e tira o limite de rede durante mídia e jogos.'
       Reg = @(
           @{ P = $P_MM; N = 'SystemResponsiveness'; T = 'DWord'; V = 10 },
           @{ P = $P_MM; N = 'NetworkThrottlingIndex'; T = 'DWord'; V = -1 }) }

    @{ Id = 'prioridade_jogos'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Agendador de multimídia priorizando jogos'
       Desc = 'Dá prioridade alta de CPU e GPU para a categoria "Games" do agendador de multimídia do Windows.'
       Reg = @(
           @{ P = "$P_MM\Tasks\Games"; N = 'GPU Priority'; T = 'DWord'; V = 8 },
           @{ P = "$P_MM\Tasks\Games"; N = 'Priority'; T = 'DWord'; V = 6 },
           @{ P = "$P_MM\Tasks\Games"; N = 'Scheduling Category'; T = 'String'; V = 'High' },
           @{ P = "$P_MM\Tasks\Games"; N = 'SFIO Priority'; T = 'String'; V = 'High' }) }

    @{ Id = 'win32prio'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Janela da frente com mais processador'
       Desc = 'Ajusta como o Windows divide o processador: o programa em primeiro plano recebe fatias de tempo maiores.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; N = 'Win32PrioritySeparation'; T = 'DWord'; V = 38 }) }

    @{ Id = 'menus_rapidos'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Menus instantâneos'
       Desc = 'Tira o atraso de 400 ms que o Windows coloca antes de abrir submenus. A sensação de rapidez é imediata.'
       Reg = @(@{ P = 'HKCU:\Control Panel\Desktop'; N = 'MenuShowDelay'; T = 'String'; V = '0' }) }

    @{ Id = 'visual_leve'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $false
       Nome = 'Visual leve (melhor desempenho)'
       Desc = 'Tira a transparência, as sombras das janelas e do cursor e as animações do Windows. Dá para ver a diferença na hora; ajuda bastante em PC com vídeo integrado ou pouca RAM.'
       Reg = @(
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N = 'EnableTransparency'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N = 'VisualFXSetting'; T = 'DWord'; V = 3 })
       Backup = { @{ Anim = [Misa.Anim]::Ler(); Sombras = [Misa.Anim]::LerSombras() } }
       Apply  = { try { [Misa.Anim]::Desligar(); [Misa.Anim]::GravarSombras('0,0') } catch {} }
       Revert = { param($c) try {
           if ($c -and $c.Anim) { [Misa.Anim]::Gravar([string]$c.Anim); [Misa.Anim]::GravarSombras([string]$c.Sombras) }
           else { [Misa.Anim]::Gravar('1,1,1,1,1,1,1'); [Misa.Anim]::GravarSombras('1,1') }
       } catch {} } }

    @{ Id = 'animacoes'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Menos animações'
       Desc = 'Desliga os efeitos de animação do Windows: abrir e minimizar janelas, menus, dicas e rolagem suave. Vale na hora; a barra de tarefas muda depois de reiniciar.'
       Reg = @(
           @{ P = $P_ADV; N = 'TaskbarAnimations'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Control Panel\Desktop\WindowMetrics'; N = 'MinAnimate'; T = 'String'; V = '0' })
       Backup = { [Misa.Anim]::Ler() }
       Apply  = { try { [Misa.Anim]::Desligar() } catch {} }
       Revert = { param($c) try { if ($c) { [Misa.Anim]::Gravar([string]$c) } else { [Misa.Anim]::Gravar('1,1,1,1,1,1,1') } } catch {} } }

    @{ Id = 'transparencia'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar transparência'
       Desc = 'Tira o efeito de vidro do Iniciar e da barra de tarefas. Alivia um pouco o vídeo integrado, mas muda o visual.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N = 'EnableTransparency'; T = 'DWord'; V = 0 }) }

    @{ Id = 'apps_fundo'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $false
       Nome = 'Bloquear apps da Loja em segundo plano'
       Desc = 'Apps da Microsoft Store param de rodar escondidos. Atenção: WhatsApp e outros apps da Loja deixam de notificar com a janela fechada.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; N = 'LetAppsRunInBackground'; T = 'DWord'; V = 2 }) }

    @{ Id = 'inicio_rapido'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a Inicialização Rápida'
       Desc = 'Com ela ligada, "Desligar" não zera o Windows de verdade (é meia hibernação). Desligando, cada boot começa limpo, mas leva alguns segundos a mais.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; N = 'HiberbootEnabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'sysmain'; Cat = 'Desempenho'; Ganho = 'Duvidoso'; Rec = $false
       Nome = 'Desligar o SysMain (Superfetch)'
       Desc = 'Em SSD o ganho é quase nulo e em alguns PCs os programas abrem mais devagar. Só use se o disco vive em 100%.'
       Svc = @(@{ N = 'SysMain'; Start = 'Disabled' }) }

    @{ Id = 'indexacao'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a indexação de pesquisa'
       Desc = 'Para o serviço que vasculha seus arquivos para a busca. Alivia o disco, mas a pesquisa do Iniciar fica bem mais lenta.'
       Svc = @(@{ N = 'WSearch'; Start = 'Disabled' }) }

    @{ Id = 'compressao_mem'; Cat = 'Memória'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a compressão de memória'
       Desc = 'Com bastante RAM (16 GB ou mais), o Windows não precisa gastar processador comprimindo memória. Com pouca RAM, deixe ligada.'
       Lento = $true
       Check = { try { -not (Get-MMAgent).MemoryCompression } catch { $false } }
       Apply = { Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
       Revert = { param($x) Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
       Detalhe = 'Disable-MMAgent -MemoryCompression. Desfazer: Enable-MMAgent -MemoryCompression. Vale depois de reiniciar.'
       Reiniciar = $true }

    @{ Id = 'paginacao_kernel'; Cat = 'Memória'; Ganho = 'Baixo'; Rec = $false; Reiniciar = $true
       Nome = 'Núcleo do Windows sempre na RAM'
       Desc = 'Impede que partes do próprio Windows sejam jogadas para o disco. Só faz sentido com 16 GB ou mais.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; N = 'DisablePagingExecutive'; T = 'DWord'; V = 1 }) }

    @{ Id = 'vbs'; Cat = 'Memória'; Ganho = 'Médio'; Rec = $false; Reiniciar = $true
       Nome = 'Desligar a Integridade de Memória (VBS/HVCI)'
       Desc = 'A própria Microsoft recomenda desligar para quem quer desempenho em jogos: ganha de 5 a 10% em alguns. Em troca, o PC fica menos protegido contra drivers maliciosos.'
       Risco = 'Isso desliga uma proteção de segurança do Windows (Integridade de Memória). O PC fica mais exposto a drivers maliciosos. Só ligue se você joga e sabe de onde vêm os seus programas. Dá para desfazer a qualquer momento.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; N = 'Enabled'; T = 'DWord'; V = 0 }) }

    # ---------------- JOGOS E VÍDEO ----------------
    @{ Id = 'gamedvr'; Cat = 'Jogos e vídeo'; Ganho = 'Médio'; Rec = $true
       Nome = 'Desligar a gravação em segundo plano (Game DVR)'
       Desc = 'O Xbox Game Bar fica gravando os últimos minutos de jogo o tempo todo. Desligar libera vídeo e disco.'
       Reg = @(
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_Enabled'; T = 'DWord'; V = 0 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; N = 'AllowGameDVR'; T = 'DWord'; V = 0 }) }

    @{ Id = 'modo_jogo'; Cat = 'Jogos e vídeo'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Modo de Jogo ligado'
       Desc = 'O Windows segura atualizações e tarefas de fundo enquanto um jogo está aberto.'
       Reg = @(
           @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AutoGameModeEnabled'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AllowAutoGameMode'; T = 'DWord'; V = 1 }) }

    @{ Id = 'janela_otimizada'; Cat = 'Jogos e vídeo'; Ganho = 'Médio'; Rec = $true
       Nome = 'Otimização para jogos em janela'
       Desc = 'Jogos em janela/sem borda passam a usar o modo de apresentação moderno: menos atraso e opção de VRR.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; N = 'DirectXUserGlobalSettings'; T = 'String'; V = 'SwapEffectUpgradeEnable=1;' }) }

    @{ Id = 'hags'; Cat = 'Jogos e vídeo'; Ganho = 'Duvidoso'; Rec = $false; Reiniciar = $true
       Nome = 'Agendamento de GPU acelerado por hardware'
       Desc = 'Ajuda em alguns PCs e piora em outros. Precisa de driver compatível e de reiniciar. Teste e compare.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N = 'HwSchMode'; T = 'DWord'; V = 2 }) }

    @{ Id = 'fse'; Cat = 'Jogos e vídeo'; Ganho = 'Duvidoso'; Rec = $false
       Nome = 'Tela cheia exclusiva (desligar otimizações de tela cheia)'
       Desc = 'Alguns jogos antigos ficam mais leves; nos modernos costuma não mudar nada e o Alt+Tab fica mais lento.'
       Reg = @(
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_FSEBehaviorMode'; T = 'DWord'; V = 2 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_HonorUserFSEBehaviorMode'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_FSEBehavior'; T = 'DWord'; V = 2 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_DXGIHonorFSEWindowsCompatible'; T = 'DWord'; V = 1 }) }

    # ---------------- MOUSE E TECLADO ----------------
    @{ Id = 'mouse_accel'; Cat = 'Mouse e teclado'; Ganho = 'Alto'; Rec = $true
       Nome = 'Mouse sem aceleração'
       Desc = 'Desliga o "Aumentar precisão do ponteiro": a mesma distância na mesa sempre move a mesma distância na tela. Faz diferença real na mira. O touchpad não é afetado.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseSpeed'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold1'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold2'; T = 'String'; V = '0' }) }

    @{ Id = 'mouse_fila'; Cat = 'Mouse e teclado'; Ganho = 'Duvidoso'; Rec = $false; Reiniciar = $true
       Nome = 'Fila de dados do mouse menor'
       Desc = 'Muito vendido como "menos input lag", mas não há medição séria que comprove. Está aqui só para você saber que é placebo.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters'; N = 'MouseDataQueueSize'; T = 'DWord'; V = 20 }) }

    @{ Id = 'teclado_rapido'; Cat = 'Mouse e teclado'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Repetição de tecla mais rápida'
       Desc = 'Menor atraso antes de repetir e repetição na velocidade máxima ao segurar uma tecla.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Keyboard'; N = 'KeyboardDelay'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Keyboard'; N = 'KeyboardSpeed'; T = 'String'; V = '31' }) }

    @{ Id = 'teclas_aderencia'; Cat = 'Mouse e teclado'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Sem pop-up de Teclas de Aderência'
       Desc = 'Apertar Shift 5 vezes (ou segurar) não abre mais a janela de acessibilidade no meio do jogo ou da música.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Accessibility\StickyKeys'; N = 'Flags'; T = 'String'; V = '506' },
           @{ P = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; N = 'Flags'; T = 'String'; V = '58' },
           @{ P = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; N = 'Flags'; T = 'String'; V = '122' }) }

    # ---------------- PRIVACIDADE, IA E PROPAGANDA ----------------
    @{ Id = 'telemetria'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Telemetria no mínimo'
       Desc = 'Reduz o envio de dados de uso para a Microsoft e desliga o serviço de rastreamento (DiagTrack).'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N = 'AllowTelemetry'; T = 'DWord'; V = 0 })
       Svc = @(@{ N = 'DiagTrack'; Start = 'Disabled' }, @{ N = 'dmwappushservice'; Start = 'Disabled' }) }

    @{ Id = 'copilot'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar o Copilot do Windows'
       Desc = 'Tira o Copilot da barra de tarefas e bloqueia o atalho dele.'
       Reg = @(
           @{ P = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; T = 'DWord'; V = 1 },
           @{ P = $P_ADV; N = 'ShowCopilotButton'; T = 'DWord'; V = 0 }) }

    @{ Id = 'recall'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar o Recall'
       Desc = 'Impede o Windows de tirar "fotos" da sua tela para a linha do tempo de IA.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; T = 'DWord'; V = 1 }) }

    @{ Id = 'ia_apps'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a IA dentro dos apps do Windows'
       Desc = 'Tira os recursos de IA do Paint e do Bloco de Notas, o "Clique para Fazer" e a barra lateral de IA do Edge.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableCocreator'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableGenerativeFill'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableImageCreator'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\WindowsNotepad'; N = 'DisableAIFeatures'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableClickToDo'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; N = 'HubsSidebarEnabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'propagandas'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Sem propagandas e sugestões do Windows'
       Desc = 'Para de instalar apps patrocinados sozinho e de mostrar "dicas" e anúncios no Iniciar, na tela de bloqueio e nas Configurações.'
       Reg = @(
           @{ P = $P_CDM; N = 'SilentInstalledAppsEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SystemPaneSuggestionsEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SoftLandingEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-338388Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-338389Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-353694Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-353696Enabled'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; N = 'Enabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'bing_iniciar'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Pesquisa do Iniciar sem Bing'
       Desc = 'A busca do Iniciar procura só no seu PC: fica mais rápida e não manda o que você digita para a internet.'
       Reg = @(@{ P = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; T = 'DWord'; V = 1 }) }

    @{ Id = 'widgets'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar Widgets (notícias e clima)'
       Desc = 'Remove o painel de notícias que fica carregando em segundo plano.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; N = 'AllowNewsAndInterests'; T = 'DWord'; V = 0 }) }

    @{ Id = 'atividades'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Não registrar histórico de atividades'
       Desc = 'O Windows para de guardar e enviar a lista do que você abriu.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; N = 'PublishUserActivities'; T = 'DWord'; V = 0 }) }

    # ---------------- SISTEMA E ATUALIZAÇÕES ----------------
    @{ Id = 'sem_reinicio'; Cat = 'Sistema e atualizações'; Ganho = 'Alto'; Rec = $true
       Nome = 'Windows Update não reinicia sozinho'
       Desc = 'Com você logado, o Windows nunca reinicia por conta própria para instalar atualização. Nada de reinício no meio de uma apresentação, gravação ou partida.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'NoAutoRebootWithLoggedOnUsers'; T = 'DWord'; V = 1 }) }

    @{ Id = 'p2p_update'; Cat = 'Sistema e atualizações'; Ganho = 'Médio'; Rec = $true
       Nome = 'Atualizações sem compartilhar sua internet'
       Desc = 'Desliga a Otimização de Entrega, que usa seu upload para enviar atualizações a outros PCs.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; N = 'DODownloadMode'; T = 'DWord'; V = 0 }) }

    @{ Id = 'wu_drivers'; Cat = 'Sistema e atualizações'; Ganho = 'Médio'; Rec = $false
       Nome = 'Windows Update não troca drivers'
       Desc = 'O Windows Update continua trazendo as correções, mas para de instalar drivers por conta própria. Bom para quem usa interface de áudio, mesa ou driver de vídeo escolhido a dedo.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; N = 'ExcludeWUDriversInQualityUpdate'; T = 'DWord'; V = 1 }) }

    @{ Id = 'wu_desligado'; Cat = 'Sistema e atualizações'; Ganho = 'Alto'; Rec = $false
       Nome = 'Desligar as atualizações automáticas do Windows'
       Desc = 'O Windows para de baixar e instalar atualizações sozinho. Elas só entram quando você abrir Configurações > Windows Update e clicar em Verificar. Desligue esta opção de vez em quando para pôr o PC em dia.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'NoAutoUpdate'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'AUOptions'; T = 'DWord'; V = 2 }) }

    @{ Id = 'servicos_extras'; Cat = 'Sistema e atualizações'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Serviços pouco usados em modo manual'
       Desc = 'Mapas offline, Fax, Demonstração de loja e Relatório de erros só iniciam se algum programa pedir. Nada é removido.'
       Svc = @(
           @{ N = 'MapsBroker'; Start = 'Manual' },
           @{ N = 'Fax'; Start = 'Manual' },
           @{ N = 'RetailDemo'; Start = 'Manual' },
           @{ N = 'WerSvc'; Start = 'Manual' }) }
)

# ---------------- MOTOR ----------------
$script:ArqSvcIgnorar = Join-Path $script:DataDir 'svc_ignorar.txt'
$script:SvcIgnorar = @()
if (Test-Path $script:ArqSvcIgnorar) { $script:SvcIgnorar = @(Get-Content -LiteralPath $script:ArqSvcIgnorar | Where-Object { $_ }) }
$script:Estado = @{}
# Otimizações que o Windows não deixa gravar neste PC (chave protegida). Saem da pontuação e do Boost
# até alguma gravação dar certo, para o painel não ficar eternamente em "21 de 22".
$script:ArqTwBloqueados = Join-Path $script:DataDir 'tw_bloqueados.txt'
$script:TwBloqueados = @()
if (Test-Path $script:ArqTwBloqueados) { $script:TwBloqueados = @(Get-Content -LiteralPath $script:ArqTwBloqueados | Where-Object { $_ }) }
function Test-TweakBloqueado($t) { return ($script:TwBloqueados -contains $t.Id) }
function Get-TweaksRec { return @($script:Tweaks | Where-Object { $_.Rec -and -not (Test-TweakBloqueado $_) -and -not (Test-TweakIncompativel $_) }) }
function Set-TweakBloqueado($t, [bool]$Bloq) {
    $tem = ($script:TwBloqueados -contains $t.Id)
    if ($Bloq -and -not $tem) { $script:TwBloqueados += $t.Id }
    elseif (-not $Bloq -and $tem) { $script:TwBloqueados = @($script:TwBloqueados | Where-Object { $_ -ne $t.Id }) }
    else { return }
    try { Set-Content -LiteralPath $script:ArqTwBloqueados -Value $script:TwBloqueados } catch {}
}

function Get-Tweak([string]$Id) { return ($script:Tweaks | Where-Object { $_.Id -eq $Id } | Select-Object -First 1) }

function Test-TweakReal($t) {
    try {
        if ($t.Check) { return [bool](& $t.Check) }
        # Só conta como ligada se pelo menos uma parte foi conferida de verdade
        # (serviço protegido ou inexistente não pode fazer a otimização parecer ativa)
        $conferidos = 0
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            if ([string](Get-RegValue $r.P $r.N) -ne [string]$r.V) { return $false }
            $conferidos++
        }
        foreach ($s in @($t.Svc)) {
            if (-not $s) { continue }
            if ($script:SvcIgnorar -contains $s.N) { continue }
            # Lido direto do registro: muito mais rápido que Get-Service, que consulta o gerenciador de serviços
            $ini = Get-RegValue ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $s.N) 'Start'
            if ($null -eq $ini) { continue }
            $tipo = switch ([int]$ini) { 2 { 'Automatic' } 3 { 'Manual' } 4 { 'Disabled' } default { 'Outro' } }
            if ($tipo -ne $s.Start) { return $false }
            $conferidos++
        }
        return ($conferidos -gt 0)
    } catch { return $false }
}
function Test-Tweak($t) {
    if (-not $script:Estado.ContainsKey($t.Id)) { $script:Estado[$t.Id] = Test-TweakReal $t }
    return [bool]$script:Estado[$t.Id]
}
function Update-EstadoTweaks {
    $script:Estado = @{}
    foreach ($t in $script:Tweaks) {
        # Conferências lentas (CIM): na abertura usa o último valor conhecido e confere de verdade em segundo plano
        if ($t.Lento -and -not $script:LentosConferidos) {
            $c = [string](Get-Config ('estado_' + $t.Id) '')
            if ($c -ne '') { $script:Estado[$t.Id] = ($c -eq '1'); continue }
        }
        $script:Estado[$t.Id] = Test-TweakReal $t
        if ($t.Lento) { Set-Config ('estado_' + $t.Id) $(if ($script:Estado[$t.Id]) { '1' } else { '0' }) }
    }
    if (-not $script:LentosConferidos) {
        $script:LentosConferidos = $true
        Start-Async -Work { try { return @{ Ok = $true; Comp = [bool](Get-MMAgent).MemoryCompression } } catch { return @{ Ok = $false } } } -Done {
            param($r)
            if (-not ($r -and $r.Ok)) { return }
            $v = -not $r.Comp
            Set-Config 'estado_compressao_mem' $(if ($v) { '1' } else { '0' })
            if ($script:Estado['compressao_mem'] -ne $v) { $script:Estado['compressao_mem'] = $v; try { Update-Score | Out-Null } catch {} }
        }
    }
}

# Fotografia do que a otimização mexe (para o diário: antes e depois)
function Get-EstadoTweak($t) {
    $l = @()
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $v = '(não existe)'; if (Test-RegValue $r.P $r.N) { $x = Get-RegValue $r.P $r.N; if ($x -is [array]) { $v = ($x -join ',') } else { $v = [string]$x } }
        $l += ('{0}\{1} = {2}' -f $r.P, $r.N, $v)
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
        $l += ('Serviço {0} = {1}' -f $s.N, $(if ($svc) { $svc.StartType.ToString() } else { 'não existe' }))
    }
    if ($t.Check) { $l += ('Conferência própria = ' + $(try { [bool](& $t.Check) } catch { 'erro' })) }
    return , $l
}

function Invoke-Tweak($t) {
    # O motor nunca aplica o que não serve para este PC (vale para Boost, perfis, IA e botão)
    $cp = Get-Compat $t
    if ($cp[0] -eq 'nao') {
        [void](Add-Diario 'Otimização' $t.Nome 'Não aplicada' '' '' 'falhou' $null ('Não serve para este PC: ' + $cp[1]))
        throw ('Não serve para este PC: ' + $cp[1])
    }
    $antesDiario = Get-EstadoTweak $t
    $arq = Join-Path $script:BackupDir ($t.Id + '.xml')
    if (-not (Test-Path $arq)) {
        $b = @{ Reg = @(); Svc = @(); Custom = $null }
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            $existe = Test-RegValue $r.P $r.N
            $tipo = $r.T; $valor = $null
            if ($existe) { $valor = Get-RegValue $r.P $r.N; $tipo = Get-RegKind $r.P $r.N }
            $b.Reg += @{ P = $r.P; N = $r.N; Existia = $existe; T = $tipo; V = $valor }
        }
        foreach ($s in @($t.Svc)) {
            if (-not $s) { continue }
            $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
            if ($svc) { $b.Svc += @{ N = $s.N; Start = $svc.StartType.ToString() } }
        }
        if ($t.Backup) { try { $b.Custom = & $t.Backup } catch {} }
        $b | Export-Clixml -LiteralPath $arq
    }
    $falhasReg = @(); $partesReg = 0
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $partesReg++
        try { Set-RegValue $r.P $r.N $r.T $r.V } catch {
            Write-ErroLog ("Registro bloqueado: {0}\{1} - {2}" -f $r.P, $r.N, $_.Exception.Message)
            $falhasReg += ('{0}\{1}: {2}' -f $r.P, $r.N, $_.Exception.Message)
        }
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        if (Get-Service -Name $s.N -ErrorAction SilentlyContinue) {
            Set-Service -Name $s.N -StartupType $s.Start -ErrorAction SilentlyContinue
            if ($s.Start -eq 'Disabled') { Stop-Service -Name $s.N -Force -ErrorAction SilentlyContinue }
            $agora = (Get-Service -Name $s.N -ErrorAction SilentlyContinue).StartType.ToString()
            if ($agora -ne $s.Start -and $script:SvcIgnorar -notcontains $s.N) {
                # Serviço protegido pelo Windows: não conta na pontuação
                $script:SvcIgnorar += $s.N
                Set-Content -LiteralPath $script:ArqSvcIgnorar -Value $script:SvcIgnorar
            }
        }
    }
    $erroApply = $null
    if ($t.Apply) { try { & $t.Apply } catch { $erroApply = $_.Exception.Message } }
    $script:Estado[$t.Id] = Test-TweakReal $t
    Write-Historico 'Aplicado' $t.Nome
    $res = 'ok'; if (-not $script:Estado[$t.Id]) { $res = 'parcial' }; if ($erroApply) { $res = 'falhou' }
    $obs = ''; if ($erroApply) { $obs = $erroApply } elseif ($res -eq 'parcial') { $obs = 'O Windows não aceitou todas as partes (veja "O que muda exatamente?").' }
    if ($falhasReg.Count) { $obs = ($obs + ' Motivo: ' + ($falhasReg -join ' ; ')).Trim() }
    # Todas as gravações de registro recusadas e nada mais a fazer: o Windows protege essa chave aqui
    if ($script:Estado[$t.Id]) { Set-TweakBloqueado $t $false }
    $naoPegou = @(@($t.Reg) | Where-Object { $_ -and [string](Get-RegValue $_.P $_.N) -ne [string]$_.V }).Count
    if ($naoPegou -and -not $falhasReg.Count) { $obs += ' A gravação foi aceita, mas o valor sumiu logo depois (o Windows ou outro programa desfez).' }
    if ($partesReg -gt 0 -and $naoPegou -eq $partesReg -and -not $t.Svc -and -not $t.Apply) {
        Set-TweakBloqueado $t $true
        $obs += ' O Windows protege essa configuração neste PC; ela saiu da pontuação e do Boost.'
    }
    [void](Add-Diario 'Otimização' $t.Nome 'Aplicada' $antesDiario (Get-EstadoTweak $t) $res @{ Tipo = 'tweak'; Id = $t.Id } $obs)
    if ($erroApply) { throw $erroApply }
}

function Undo-Tweak($t) {
    $antesDiario = Get-EstadoTweak $t
    $arq = Join-Path $script:BackupDir ($t.Id + '.xml')
    $b = $null; $voltouIgual = $false
    if (Test-Path $arq) {
        $b = Import-Clixml -LiteralPath $arq
        $origReg = @(@($b.Reg) | Where-Object { $_ })
        $voltouIgual = ($origReg.Count -gt 0 -and -not $b.Svc -and -not $t.Revert -and @($origReg | Where-Object { -not $_.Existia }).Count -eq 0 -and
            @(@($t.Reg) | Where-Object { $_ } | Where-Object { $x = $_; $o2 = $origReg | Where-Object { $_.P -eq $x.P -and $_.N -eq $x.N } | Select-Object -First 1; -not $o2 -or [string]$o2.V -ne [string]$x.V }).Count -eq 0)
        foreach ($r in @($b.Reg)) {
            if (-not $r) { continue }
            try { if ($r.Existia) { Set-RegValue $r.P $r.N $r.T $r.V } else { Remove-RegValue $r.P $r.N } } catch {}
        }
        foreach ($s in @($b.Svc)) {
            if (-not $s) { continue }
            $tipo = $s.Start
            if ($tipo -notin @('Automatic', 'Manual', 'Disabled')) { $tipo = 'Manual' }
            Set-Service -Name $s.N -StartupType $tipo -ErrorAction SilentlyContinue
            if ($tipo -eq 'Automatic') { Start-Service -Name $s.N -ErrorAction SilentlyContinue }
        }
        if ($t.Revert) { & $t.Revert $b.Custom }
        Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue
    } else {
        foreach ($r in @($t.Reg)) { if ($r) { Remove-RegValue $r.P $r.N } }
        if ($t.Revert) { & $t.Revert $null }
    }
    $script:Estado[$t.Id] = Test-TweakReal $t
    Write-Historico 'Desfeito' $t.Nome
    $res = 'ok'; $obs = ''
    if ($script:Estado[$t.Id]) {
        if ($b -and $voltouIgual) {
            # O "antes do Cloud Boost" já era igual à otimização (outro programa tinha aplicado):
            # voltou certinho para como estava; um novo clique volta ao padrão do Windows.
            $obs = 'Voltou para como estava antes do Cloud Boost, e esses valores já eram os da otimização (outro programa tinha aplicado). Desligue de novo para voltar ao padrão do Windows.'
        } else { $res = 'parcial' }
    }
    [void](Add-Diario 'Otimização' $t.Nome 'Desfeita' $antesDiario (Get-EstadoTweak $t) $res @{ Tipo = 'reaplicar'; Id = $t.Id } $obs)
}

# Autoteste: confere se cada otimização está bem escrita (registra no misa.log; não aplica nada)
function Test-DefinicoesTweaks {
    $prob = @(); $ids = @{}
    foreach ($t in $script:Tweaks) {
        if (-not $t.Id) { $prob += 'otimização sem Id'; continue }
        if ($ids[$t.Id]) { $prob += ('Id repetido: ' + $t.Id) }; $ids[$t.Id] = $true
        if (-not $t.Nome -or -not $t.Desc) { $prob += ($t.Id + ': sem nome ou descrição') }
        if (-not $t.Reg -and -not $t.Svc -and -not $t.Apply) { $prob += ($t.Id + ': não mexe em nada') }
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            if ($r.P -notmatch '^(HKLM|HKCU):\\') { $prob += ($t.Id + ': caminho de registro inválido ' + $r.P) }
            if ($r.T -notin @('DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString')) { $prob += ($t.Id + ': tipo inválido ' + $r.T) }
            if (-not $r.N) { $prob += ($t.Id + ': valor sem nome') }
        }
        foreach ($s in @($t.Svc)) { if ($s -and $s.Start -notin @('Automatic', 'Manual', 'Disabled')) { $prob += ($t.Id + ': início de serviço inválido ' + $s.Start) } }
    }
    if ($prob.Count) { foreach ($p in $prob) { Write-Log 'ERRO' ('Autoteste: ' + $p) } } else { Write-Log 'INFO' ('Autoteste: ' + $script:Tweaks.Count + ' otimizações válidas') }
    return $prob
}

function Get-Pontuacao {
    $rec = Get-TweaksRec
    if ($rec.Count -eq 0) { return 100 }
    $ok = @($rec | Where-Object { Test-Tweak $_ }).Count
    return [int][math]::Round(100 * $ok / $rec.Count)
}

function Get-DetalheTweak($t) {
    $linhas = @()
    if ($t.Detalhe) { $linhas += $t.Detalhe; $linhas += '' }
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $atual = '(não existe)'
        if (Test-RegValue $r.P $r.N) { $atual = [string](Get-RegValue $r.P $r.N) }
        $ok = ''; if ([string](Get-RegValue $r.P $r.N) -eq [string]$r.V) { $ok = '  ✓' }
        $linhas += ('{0}\{1}' -f $r.P, $r.N)
        $linhas += ('    desejado: {0}   ·   agora: {1}{2}' -f $r.V, $atual, $ok)
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
        $agora = 'não existe neste PC'; if ($svc) { $agora = $svc.StartType.ToString() }
        $extra = ''; if ($script:SvcIgnorar -contains $s.N) { $extra = '  (protegido pelo Windows, não conta na pontuação)' }
        $linhas += ('Serviço {0}: desejado {1}   ·   agora: {2}{3}' -f $s.N, $s.Start, $agora, $extra)
    }
    if ($t.Reiniciar) { $linhas += ''; $linhas += 'Precisa reiniciar o PC para valer.' }
    $linhas += ''; $linhas += 'Antes de aplicar, o Cloud Boost guarda o valor original para poder desfazer.'
    return ($linhas -join "`n")
}
Add-Etapa '02_tweaks'

# ================================================================
#  MOTOR INTELIGENTE
#  1) Perfil do PC: o hardware e o Windows medidos de verdade (em segundo
#     plano ao abrir, guardado em perfil_pc.json para valer já na próxima vez).
#  2) Ficha de cada otimização: justificativa técnica, benefício, risco e
#     uma regra de compatibilidade que olha o perfil do PC.
#  3) Regra "nao" = incompatível: nunca é aplicada (nem pelo Boost, perfis
#     ou IA) e não conta na pontuação. "cuidado" = pode, mas com ressalva.
# ================================================================
$script:ArqPerfilPc = Join-Path $script:DataDir 'perfil_pc.json'
$script:PerfilPc = $null
try { if (Test-Path $script:ArqPerfilPc) { $script:PerfilPc = Get-Content -LiteralPath $script:ArqPerfilPc -Raw -Encoding UTF8 | ConvertFrom-Json } } catch {}

$script:WorkPerfilPc = {
    $P = @{ Data = (Get-Date).ToString('s') }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
        $P.Bateria = ($bat.Count -gt 0)
        $P.Notebook = ($cs.PCSystemType -eq 2) -or $P.Bateria
        $P.RamGB = [int][math]::Round([double]$cs.TotalPhysicalMemory / 1GB)
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $P.Cpu = ([string]$cpu.Name).Trim(); $P.Nucleos = [int]$cpu.NumberOfCores; $P.Threads = [int]$cpu.NumberOfLogicalProcessors
        $P.CpuMarca = $(if ($P.Cpu -match 'AMD') { 'AMD' } elseif ($P.Cpu -match 'Intel') { 'Intel' } else { 'outra' })
        # Vídeo: o primeiro número da versão do driver é a versão do WDDM (ex.: 31.0.101... = WDDM 3.1)
        $gpus = @()
        foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) {
            if ([string]$g.Name -match 'Basic Display|Remote|Virtual|Parsec|Meta') { continue }
            $w = 0; try { $w = [int](([string]$g.DriverVersion).Split('.')[0]) } catch {}
            $gpus += @{ Nome = [string]$g.Name; Wddm = $w; Dedicada = ([string]$g.Name -match 'NVIDIA|Radeon RX|Radeon Pro|Radeon \(TM\) RX|Arc\(TM\) A|Arc A|Arc B') }
        }
        $P.Gpus = $gpus
        $P.GpuDedicada = (@($gpus | Where-Object { $_.Dedicada }).Count -gt 0)
        $P.WddmMax = 0; foreach ($g in $gpus) { if ($g.Wddm -gt $P.WddmMax) { $P.WddmMax = $g.Wddm } }
        # Disco do Windows
        try {
            $part = Get-Partition -DriveLetter C -ErrorAction Stop
            $d = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
            $P.Disco = ('{0} ({1}, {2})' -f $d.FriendlyName, $d.MediaType, $d.BusType)
            $P.Ssd = ([string]$d.MediaType -eq 'SSD' -or [string]$d.BusType -eq 'NVMe')
            $P.Hdd = ([string]$d.MediaType -eq 'HDD')
        } catch { $P.Ssd = $true; $P.Hdd = $false }
        # Windows
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        $P.Build = [int]$cv.CurrentBuildNumber
        $P.Win11 = ($P.Build -ge 22000)
        $P.Edicao = [string]$cv.EditionID
        $P.Versao = [string]$cv.DisplayVersion
        # Integridade de Memória (HVCI) rodando agora?
        try { $dg = Get-CimInstance -Namespace root/Microsoft/Windows/DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop; $P.Hvci = (@($dg.SecurityServicesRunning) -contains 2) } catch { $P.Hvci = $null }
        # Hibernação (sem ela a Inicialização Rápida não existe)
        try { $h = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction Stop).HibernateEnabled; $P.Hibernacao = ($h -ne 0) } catch { $P.Hibernacao = $true }
    } catch { $P.Erro = $_.Exception.Message }
    return $P
}

function Start-PerfilPc {
    Start-Async -Work $script:WorkPerfilPc -Done {
        param($P)
        if (-not $P -or $P.Erro) { if ($P) { Write-Log 'AVISO' ('Perfil do PC: ' + $P.Erro) }; return }
        try { ($P | ConvertTo-Json -Depth 5) | Set-Content -LiteralPath $script:ArqPerfilPc -Encoding UTF8 } catch {}
        $script:PerfilPc = (($P | ConvertTo-Json -Depth 5) | ConvertFrom-Json)
        Write-Log 'INFO' ('Perfil do PC: {0} GB, {1}, vídeo {2} (WDDM {3}), {4}, build {5}, {6}' -f $P.RamGB, $(if ($P.Notebook) { 'notebook' } else { 'desktop' }), (($P.Gpus | ForEach-Object { $_.Nome }) -join ' + '), $P.WddmMax, $(if ($P.Ssd) { 'SSD' } else { 'HD' }), $P.Build, $P.Edicao)
        try { Update-EstadoTweaks; Update-Score | Out-Null; if ($script:Visitado['PagTweaks']) { Render-Tweaks } } catch {}
    }
}

# ---------- Ficha técnica de cada otimização ----------
# Compat recebe o perfil ($P) e devolve @('ok'|'cuidado'|'nao', 'motivo para este PC')
$script:Fichas = @{
    power_throttling = @{ Por = 'O Windows reduz a frequência (EcoQoS) de programas que considera em segundo plano. Um app minimizado, como DAW, render ou download, fica mais lento.'; Benef = 'Sem travadinhas em programas que trabalham minimizados.'; Risco = 'Um pouco mais de consumo de bateria.'
        Compat = { param($P) if ($P.Notebook) { @('cuidado', 'Notebook: na bateria gasta um pouco mais (o modo Economia compensa).') } else { @('ok', 'PC de mesa: sem contra.') } } }
    responsividade = @{ Por = 'SystemResponsiveness define quanto do processador o agendador multimídia (MMCSS) reserva para tarefas de fundo; o padrão é 20%. NetworkThrottlingIndex limita a rede durante mídia.'; Benef = 'Mais processador para o programa em uso e rede sem limite durante mídia e jogos.'; Risco = 'Praticamente nenhum.' }
    prioridade_jogos = @{ Por = 'A categoria "Games" do MMCSS passa a ter prioridade alta de CPU e de GPU.'; Benef = 'Jogos que usam o MMCSS ganham prioridade.'; Risco = 'Nenhum relevante.' }
    win32prio = @{ Por = 'Win32PrioritySeparation = 0x26: fatias de tempo curtas e variáveis, com reforço triplo para o programa em primeiro plano.'; Benef = 'O programa em foco responde mais rápido.'; Risco = 'Tarefas em segundo plano andam um pouco mais devagar.' }
    menus_rapidos = @{ Por = 'MenuShowDelay: o Windows espera 400 ms antes de abrir um submenu.'; Benef = 'Submenus abrem na hora.'; Risco = 'Nenhum.' }
    visual_leve = @{ Por = 'Transparência, sombras e animações são desenhadas pela placa de vídeo (DWM) a cada quadro.'; Benef = 'Resposta visual mais imediata; alivia vídeo integrado e pouca RAM.'; Risco = 'Visual mais simples.'
        Compat = { param($P) if (-not $P.GpuDedicada -or $P.RamGB -lt 12) { @('ok', 'Vídeo integrado ou pouca RAM: aqui faz diferença.') } else { @('ok', 'Com placa de vídeo dedicada o ganho é pequeno.') } } }
    animacoes = @{ Por = 'Efeitos de animação do Windows (SPI de animação de janelas, menus e rolagem).'; Benef = 'Janelas e menus aparecem na hora.'; Risco = 'Visual mais "seco".' }
    transparencia = @{ Por = 'EnableTransparency: efeito de vidro (desfoque) no Iniciar e na barra de tarefas.'; Benef = 'Alivia o vídeo integrado.'; Risco = 'Muda o visual.' }
    apps_fundo = @{ Por = 'GlobalUserDisabled impede apps da Microsoft Store de rodar em segundo plano.'; Benef = 'Menos processos e memória ocupada.'; Risco = 'Apps da Loja (WhatsApp, Teams) param de avisar mensagens com a janela fechada.' }
    inicio_rapido = @{ Por = 'A Inicialização Rápida hiberna o núcleo do Windows ao desligar. Desligando, cada boot recarrega os drivers do zero.'; Benef = 'Boot limpo: interfaces de áudio USB e drivers voltam certinhos.'; Risco = 'Ligar leva alguns segundos a mais.'
        Compat = { param($P) if ($P.Hibernacao -eq $false) { @('nao', 'A hibernação está desligada neste PC, então a Inicialização Rápida já não funciona.') } else { @('ok', '') } } }
    sysmain = @{ Por = 'O SysMain (Superfetch) carrega na RAM os programas que você mais usa, antes de você abrir.'; Benef = 'Em HD que vive em 100% de uso, alivia o disco.'; Risco = 'Programas abrem mais devagar.'
        Compat = { param($P) if ($P.Ssd) { @('cuidado', 'Windows em SSD: desligar não ganha nada.') } else { @('ok', 'Windows em HD: pode ajudar se o disco vive em 100%.') } } }
    indexacao = @{ Por = 'O Windows Search lê os seus arquivos para a pesquisa do Iniciar ser instantânea.'; Benef = 'Alivia o disco, principalmente em HD.'; Risco = 'A pesquisa do Iniciar fica bem mais lenta.'
        Compat = { param($P) if ($P.Ssd) { @('cuidado', 'Em SSD a indexação quase não pesa.') } else { @('ok', 'Em HD alivia o disco.') } } }
    compressao_mem = @{ Por = 'O gerenciador de memória comprime páginas na RAM em vez de mandá-las para o disco, gastando processador.'; Benef = 'Menos processador gasto quando sobra RAM.'; Risco = 'Com pouca RAM, mais uso do disco e travadas.'
        Compat = { param($P) if ($P.RamGB -lt 16) { @('nao', "Precisa de 16 GB de RAM; este PC tem $($P.RamGB) GB.") } else { @('ok', "$($P.RamGB) GB de RAM: seguro.") } } }
    paginacao_kernel = @{ Por = 'DisablePagingExecutive mantém o código do núcleo do Windows sempre na RAM.'; Benef = 'Pequeno ganho de resposta.'; Risco = 'Ocupa memória fixa.'
        Compat = { param($P) if ($P.RamGB -lt 16) { @('nao', "Precisa de 16 GB de RAM; este PC tem $($P.RamGB) GB.") } else { @('ok', "$($P.RamGB) GB de RAM: seguro.") } } }
    vbs = @{ Por = 'A Integridade de Memória (HVCI) verifica drivers dentro de um hipervisor, o que custa desempenho.'; Benef = '5 a 10% em alguns jogos.'; Risco = 'Menos proteção contra drivers maliciosos.'
        Compat = { param($P) if ($P.Hvci -eq $false -and -not (Test-Path (Join-Path $script:BackupDir 'vbs.xml'))) { @('nao', 'A Integridade de Memória já está desligada neste PC: não há o que desligar.') } else { @('cuidado', 'Reduz uma proteção do Windows.') } } }
    gamedvr = @{ Por = 'O Game DVR do Xbox Game Bar grava continuamente os últimos minutos.'; Benef = 'Libera vídeo e disco.'; Risco = 'Perde o "gravar o que acabou de acontecer".' }
    modo_jogo = @{ Por = 'O Modo de Jogo segura atualizações e tarefas de fundo com um jogo aberto.'; Benef = 'Menos interrupções durante o jogo.'; Risco = 'Nenhum relevante.' }
    janela_otimizada = @{ Por = 'Jogos DirectX 10/11 em janela passam a usar o modelo de apresentação "flip" (menos atraso, VRR).'; Benef = 'Menos atraso em jogos em janela ou sem borda.'; Risco = 'Raro: algum jogo antigo pode piscar.'
        Compat = { param($P) if ($P.Build -lt 22621) { @('nao', 'Recurso do Windows 11 22H2 em diante.') } else { @('ok', '') } } }
    hags = @{ Por = 'Com o agendamento por hardware, a própria placa de vídeo gerencia a fila de quadros. Precisa de WDDM 2.7 ou mais novo.'; Benef = 'Menos atraso em alguns jogos.'; Risco = 'Em alguns PCs piora (estalos de áudio, travadas). Teste e compare.'
        Compat = { param($P) if ($P.WddmMax -and $P.WddmMax -lt 27) { @('nao', "O driver de vídeo deste PC é WDDM $([math]::Floor($P.WddmMax / 10)).$($P.WddmMax % 10); precisa de 2.7 ou mais novo.") } else { @('cuidado', 'Compatível, mas o efeito varia: teste e compare.') } } }
    fse = @{ Por = 'Desliga as "otimizações de tela cheia", voltando à tela cheia exclusiva antiga.'; Benef = 'Alguns jogos antigos ficam mais leves.'; Risco = 'Alt+Tab mais lento; jogos modernos não mudam.'
        Compat = { param($P) @('cuidado', 'Só ajuda jogos antigos.') } }
    mouse_accel = @{ Por = '"Aumentar precisão do ponteiro" aplica uma curva de aceleração ao movimento.'; Benef = 'Mira consistente: a mesma distância na mesa vira a mesma distância na tela.'; Risco = 'O mouse parece mais lento no começo.' }
    mouse_fila = @{ Por = 'MouseDataQueueSize: tamanho da fila do driver do mouse.'; Benef = 'Nenhum comprovado.'; Risco = 'Pede reinício e não muda nada medível.'
        Compat = { param($P) @('cuidado', 'Placebo conhecido.') } }
    teclado_rapido = @{ Por = 'KeyboardDelay e KeyboardSpeed: atraso e velocidade da repetição de teclas.'; Benef = 'Repetição de tecla mais rápida.'; Risco = 'Nenhum.' }
    teclas_aderencia = @{ Por = 'Desliga o atalho de Shift 5 vezes das Teclas de Aderência.'; Benef = 'Sem pop-up no meio do jogo ou da música.'; Risco = 'Quem usa o recurso precisa ligar pelas Configurações.' }
    telemetria = @{ Por = 'AllowTelemetry 0 e o serviço DiagTrack desligado. No Home e no Pro, o Windows trata 0 como o nível mínimo permitido ("Obrigatório").'; Benef = 'Menos dados enviados e um serviço a menos rodando.'; Risco = 'Nenhum para o uso normal.' }
    copilot = @{ Por = 'Política TurnOffWindowsCopilot.'; Benef = 'Tira o Copilot da barra e do atalho.'; Risco = 'Quem usa o Copilot perde o atalho.'
        Compat = { param($P) if (-not $P.Win11) { @('nao', 'O Copilot do Windows é do Windows 11.') } else { @('ok', '') } } }
    recall = @{ Por = 'Política DisableAIDataAnalysis: impede o Recall de salvar fotos da tela.'; Benef = 'Privacidade e menos uso de disco.'; Risco = 'Nenhum.'
        Compat = { param($P) if ($P.Build -lt 26100) { @('nao', 'O Recall só existe no Windows 11 24H2 em diante.') } else { @('ok', 'Só tem efeito em PCs Copilot+, mas não atrapalha nos outros.') } } }
    ia_apps = @{ Por = 'Políticas do Paint, do Bloco de Notas, do "Clique para Fazer" e da barra lateral do Edge.'; Benef = 'Menos processos de IA rodando.'; Risco = 'Perde os recursos de IA desses apps.'
        Compat = { param($P) if (-not $P.Win11) { @('nao', 'Esses recursos são do Windows 11.') } else { @('ok', '') } } }
    propagandas = @{ Por = 'Políticas de "experiências do consumidor" e sugestões do Windows.'; Benef = 'Nada de apps patrocinados instalados sozinhos nem anúncios no Iniciar.'; Risco = 'Nenhum.' }
    bing_iniciar = @{ Por = 'Políticas que tiram a pesquisa na web do Iniciar.'; Benef = 'Pesquisa mais rápida e local.'; Risco = 'Perde os resultados da web no Iniciar.' }
    widgets = @{ Por = 'Política AllowNewsAndInterests = 0.'; Benef = 'Um painel a menos carregando em segundo plano.'; Risco = 'Perde o painel de notícias e clima.' }
    atividades = @{ Por = 'Política PublishUserActivities = 0.'; Benef = 'O Windows não guarda nem envia a lista do que você abriu.'; Risco = 'Nenhum.' }
    sem_reinicio = @{ Por = 'Política NoAutoRebootWithLoggedOnUsers do Windows Update.'; Benef = 'Nenhum reinício surpresa no meio do trabalho, do jogo ou da gravação.'; Risco = 'Atualizações de segurança só entram quando você reiniciar.' }
    p2p_update = @{ Por = 'A Otimização de Entrega (DODownloadMode) usa o seu upload para mandar atualizações a outros PCs.'; Benef = 'Upload livre e menos uso de disco.'; Risco = 'Nenhum.' }
    wu_drivers = @{ Por = 'Política ExcludeWUDriversInQualityUpdate do Windows Update.'; Benef = 'O driver da interface de áudio, da placa de vídeo e dos outros aparelhos só muda quando você quiser.'; Risco = 'Drivers novos precisam ser baixados à mão, pelo site do fabricante ou pelo Gerenciador de Dispositivos.' }
    wu_desligado = @{ Por = 'Políticas NoAutoUpdate = 1 e AUOptions = 2 do Windows Update. O serviço continua existindo, então o Microsoft Store e o Defender seguem funcionando.'; Benef = 'Nenhum download ou instalação surpresa pesando no disco, na internet ou no processador durante o jogo ou a gravação.'; Risco = 'As correções de segurança do Windows param de entrar até você verificar à mão. O Cloud Boost avisa quando fizer 30 dias sem atualizar.' }
    servicos_extras = @{ Por = 'Mapas offline, Fax, Demonstração de loja e Relatório de erros passam de automático para manual.'; Benef = 'Menos serviços rodando à toa.'; Risco = 'Nenhum: eles iniciam se algum programa pedir.' }
}
foreach ($t in $script:Tweaks) {
    $f = $script:Fichas[$t.Id]
    if (-not $f) { continue }
    $t.Por = $f.Por; $t.Benef = $f.Benef; $t.Risco2 = $f.Risco
    if ($f.Compat) { $t.Compat = $f.Compat }
}

# Compatibilidade da otimização com ESTE PC. Sem perfil ainda: tudo "ok" (não bloqueia nada por falta de dado).
function Get-Compat($t) {
    if (-not $t.Compat -or -not $script:PerfilPc) { return @('ok', '') }
    try { $r = @(& $t.Compat $script:PerfilPc); if ($r.Count -ge 2) { return @([string]$r[0], [string]$r[1]) } } catch {}
    return @('ok', '')
}
function Test-TweakIncompativel($t) { return ((Get-Compat $t)[0] -eq 'nao') }

# Ficha completa (usada no "O que muda exatamente?")
function Get-FichaTweak($t) {
    $l = @()
    if ($t.Por) { $l += 'POR QUE: ' + $t.Por }
    if ($t.Benef) { $l += 'BENEFÍCIO: ' + $t.Benef }
    if ($t.Risco2) { $l += 'RISCO: ' + $t.Risco2 }
    $c = Get-Compat $t
    $txtC = @{ ok = 'compatível'; cuidado = 'compatível, com ressalva'; nao = 'NÃO serve para este PC' }[$c[0]]
    $l += ('NESTE PC: ' + $txtC + $(if ($c[1]) { ' (' + $c[1] + ')' } else { '' }))
    $l += ('ESTADO: ' + $(if (Test-Tweak $t) { 'ligada' } else { 'desligada' }) + $(if (Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml'))) { ', com cópia do valor original guardada' } else { '' }))
    return ($l -join "`n`n")
}
Add-Etapa '02b_motor'

# ================================================================
#  DADOS: Debloat, Limpeza, Catálogo de programas
# ================================================================

# Nivel: Essencial = lixo seguro de remover | Opcional = depende do uso
$script:Bloat = @(
    @{ Pkg = 'Microsoft.BingNews';                    Nome = 'Notícias (Microsoft Start)'; Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.BingWeather';                 Nome = 'Clima';                      Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.BingSearch';                  Nome = 'Pesquisa Bing';              Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.GetHelp';                     Nome = 'Obter Ajuda';                Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Getstarted';                  Nome = 'Dicas';                      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.MicrosoftSolitaireCollection';Nome = 'Paciência (Solitaire)';      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.People';                      Nome = 'Pessoas';                    Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.WindowsFeedbackHub';          Nome = 'Hub de Comentários';         Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.WindowsMaps';                 Nome = 'Mapas';                      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.ZuneVideo';                   Nome = 'Filmes e TV';                Nivel = 'Essencial' },
    @{ Pkg = 'Clipchamp.Clipchamp';                   Nome = 'Clipchamp (editor de vídeo)';Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.MicrosoftOfficeHub';          Nome = 'Microsoft 365 (atalho do Office)'; Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.PowerAutomateDesktop';        Nome = 'Power Automate';             Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.549981C3F5F10';               Nome = 'Cortana';                    Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Windows.DevHome';             Nome = 'Dev Home';                   Nivel = 'Essencial' },
    @{ Pkg = 'MicrosoftCorporationII.MicrosoftFamily';Nome = 'Família Microsoft';          Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Todos';                       Nome = 'Microsoft To Do';            Nivel = 'Opcional' },
    @{ Pkg = 'MicrosoftTeams';                        Nome = 'Teams (pessoal, antigo)';    Nivel = 'Opcional' },
    @{ Pkg = 'MSTeams';                               Nome = 'Teams (pessoal)';            Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.OutlookForWindows';           Nome = 'Novo Outlook';               Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.Copilot';                     Nome = 'Copilot (app)';              Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.MicrosoftStickyNotes';        Nome = 'Notas Autoadesivas';         Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.ZuneMusic';                   Nome = 'Media Player';               Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.YourPhone';                   Nome = 'Vincular ao Celular';        Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.GamingApp';                   Nome = 'Xbox (app)';                 Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.XboxGamingOverlay';           Nome = 'Xbox Game Bar';              Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.WindowsSoundRecorder';        Nome = 'Gravador de Som';            Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.WindowsAlarms';               Nome = 'Relógio e Alarmes';          Nivel = 'Opcional' },
    @{ Pkg = 'MicrosoftCorporationII.QuickAssist';    Nome = 'Assistência Rápida';         Nivel = 'Opcional' }
)

# Categorias de limpeza. Padrao = já vem marcada
$script:Limpeza = @(
    @{ Id = 'tmp_user'; Nome = 'Temporários do usuário'; Desc = 'Arquivos que os programas deixam para trás.'; Padrao = $true
       Paths = @($env:TEMP) },
    @{ Id = 'tmp_win'; Nome = 'Temporários do Windows'; Desc = 'Pasta Temp do sistema.'; Padrao = $true
       Paths = @("$env:SystemRoot\Temp") },
    @{ Id = 'wu'; Nome = 'Cache do Windows Update'; Desc = 'Instaladores de atualizações que já foram aplicadas.'; Padrao = $true
       Paths = @("$env:SystemRoot\SoftwareDistribution\Download") },
    @{ Id = 'do'; Nome = 'Cache da Otimização de Entrega'; Desc = 'Pedaços de atualizações guardados para compartilhar.'; Padrao = $true
       Paths = @("$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache") },
    @{ Id = 'wer'; Nome = 'Relatórios de erro e despejos de memória'; Desc = 'Registros de programas que travaram.'; Padrao = $true
       Paths = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:LOCALAPPDATA\CrashDumps", "$env:SystemRoot\Minidump") },
    @{ Id = 'thumbs'; Nome = 'Cache de miniaturas'; Desc = 'O Windows recria sozinho conforme você abre as pastas.'; Padrao = $false
       Paths = @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer"); Filtro = 'thumbcache_*.db' },
    @{ Id = 'lixeira'; Nome = 'Lixeira'; Desc = 'Esvazia a lixeira de todas as unidades.'; Padrao = $true
       Paths = @("$env:SystemDrive\`$Recycle.Bin") },
    @{ Id = 'navegadores'; Nome = 'Cache dos navegadores'; Desc = 'Chrome, Edge e Brave. Feche os navegadores antes. Logins e senhas não são apagados.'; Padrao = $false
       Paths = @(
           "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache\Cache_Data",
           "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache\Cache_Data",
           "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Cache\Cache_Data") }
)

# Catálogo do instalador (winget). Src = 'msstore' para apps da Loja
$script:Catalogo = @(
    @{ Cat = 'Navegadores';    Nome = 'Google Chrome';       Id = 'Google.Chrome'; Dom = 'chrome.com' },
    @{ Cat = 'Navegadores';    Nome = 'Brave';               Id = 'Brave.Brave'; Dom = 'brave.com' },
    @{ Cat = 'Navegadores';    Nome = 'Firefox';             Id = 'Mozilla.Firefox'; Dom = 'firefox.com' },
    @{ Cat = 'Navegadores';    Nome = 'Opera GX';            Id = 'Opera.OperaGX'; Dom = 'opera.com' },
    @{ Cat = 'Comunicação';    Nome = 'WhatsApp';            Id = '9NKSQGP7F2NH'; Src = 'msstore'; Dom = 'whatsapp.com' },
    @{ Cat = 'Comunicação';    Nome = 'Telegram';            Id = 'Telegram.TelegramDesktop'; Dom = 'telegram.org' },
    @{ Cat = 'Comunicação';    Nome = 'Discord';             Id = 'Discord.Discord'; Dom = 'discord.com' },
    @{ Cat = 'Comunicação';    Nome = 'Zoom';                Id = 'Zoom.Zoom'; Dom = 'zoom.us' },
    @{ Cat = 'Essenciais';     Nome = '7-Zip';               Id = '7zip.7zip'; Dom = '7-zip.org' },
    @{ Cat = 'Essenciais';     Nome = 'WinRAR';              Id = 'RARLab.WinRAR'; Dom = 'win-rar.com' },
    @{ Cat = 'Essenciais';     Nome = 'VLC';                 Id = 'VideoLAN.VLC'; Dom = 'videolan.org' },
    @{ Cat = 'Essenciais';     Nome = 'Adobe Acrobat Reader';Id = 'Adobe.Acrobat.Reader.64-bit'; Dom = 'adobe.com' },
    @{ Cat = 'Essenciais';     Nome = 'Visual C++ 2015-2022';Id = 'Microsoft.VCRedist.2015+.x64'; Dom = 'visualstudio.microsoft.com' },
    @{ Cat = 'Essenciais';     Nome = '.NET Desktop 8';      Id = 'Microsoft.DotNet.DesktopRuntime.8'; Dom = 'dotnet.microsoft.com' },
    @{ Cat = 'Essenciais';     Nome = 'Google Drive';        Id = 'Google.GoogleDrive'; Dom = 'drive.google.com' },
    @{ Cat = 'Utilitários';    Nome = 'Notepad++';           Id = 'Notepad++.Notepad++'; Dom = 'notepad-plus-plus.org' },
    @{ Cat = 'Utilitários';    Nome = 'Everything (busca)';  Id = 'voidtools.Everything'; Dom = 'voidtools.com' },
    @{ Cat = 'Personalização'; Nome = 'TranslucentTB';       Id = 'CharlesMilette.TranslucentTB'; Dom = 'github.com' },
    @{ Cat = 'Personalização'; Nome = 'Lively Wallpaper';    Id = 'rocksdanister.LivelyWallpaper'; Dom = 'rocksdanister.com' },
    @{ Cat = 'Personalização'; Nome = 'Rainmeter';           Id = 'Rainmeter.Rainmeter'; Dom = 'rainmeter.net' },
    @{ Cat = 'Utilitários';    Nome = 'PowerToys';           Id = 'Microsoft.PowerToys'; Dom = 'learn.microsoft.com' },
    @{ Cat = 'Utilitários';    Nome = 'ShareX (prints)';     Id = 'ShareX.ShareX'; Dom = 'getsharex.com' },
    @{ Cat = 'Utilitários';    Nome = 'AnyDesk';             Id = 'AnyDesk.AnyDesk'; Dom = 'anydesk.com' },
    @{ Cat = 'Utilitários';    Nome = 'CPU-Z';               Id = 'CPUID.CPU-Z'; Dom = 'cpuid.com' },
    @{ Cat = 'Utilitários';    Nome = 'CrystalDiskInfo';     Id = 'CrystalDewWorld.CrystalDiskInfo'; Dom = 'crystalmark.info' },
    @{ Cat = 'Utilitários';    Nome = 'HWiNFO';              Id = 'REALiX.HWiNFO'; Dom = 'hwinfo.com' },
    @{ Cat = 'Utilitários';    Nome = 'Malwarebytes';        Id = 'Malwarebytes.Malwarebytes'; Dom = 'malwarebytes.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'Spotify';             Id = 'Spotify.Spotify'; Dom = 'spotify.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'OBS Studio';          Id = 'OBSProject.OBSStudio'; Dom = 'obsproject.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'Audacity';            Id = 'Audacity.Audacity'; Dom = 'audacityteam.org' },
    @{ Cat = 'Música e vídeo'; Nome = 'REAPER';              Id = 'Cockos.REAPER'; Dom = 'reaper.fm' },
    @{ Cat = 'Música e vídeo'; Nome = 'Native Access';       Id = 'NativeInstruments.NativeAccess'; Dom = 'native-instruments.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'ASIO4ALL';            Id = 'MichaelTippach.ASIO4ALL'; Dom = 'asio4all.org' },
    @{ Cat = 'Jogos';          Nome = 'Steam';               Id = 'Valve.Steam'; Dom = 'steampowered.com' },
    @{ Cat = 'Jogos';          Nome = 'Epic Games';          Id = 'EpicGames.EpicGamesLauncher'; Dom = 'epicgames.com' },
    @{ Cat = 'Jogos';          Nome = 'EA App';              Id = 'ElectronicArts.EADesktop'; Dom = 'ea.com' },
    @{ Cat = 'Jogos';          Nome = 'Ubisoft Connect';     Id = 'Ubisoft.Connect'; Dom = 'ubisoft.com' },
    @{ Cat = 'Jogos';          Nome = 'GOG Galaxy';          Id = 'GOG.Galaxy'; Dom = 'gog.com' },
    @{ Cat = 'Escritório';     Nome = 'LibreOffice';         Id = 'TheDocumentFoundation.LibreOffice'; Dom = 'libreoffice.org' },
    @{ Cat = 'Escritório';     Nome = 'SumatraPDF';          Id = 'SumatraPDF.SumatraPDF'; Dom = 'sumatrapdfreader.org' },
    @{ Cat = 'Escritório';     Nome = 'VS Code';             Id = 'Microsoft.VisualStudioCode'; Dom = 'code.visualstudio.com' },
    @{ Cat = 'Escritório';     Nome = 'Git';                 Id = 'Git.Git'; Dom = 'git-scm.com' },
    @{ Cat = 'Escritório';     Nome = 'Python 3';            Id = 'Python.Python.3.12'; Dom = 'python.org' }
)
$script:CatalogoEssenciais = @('Google.Chrome', '7zip.7zip', 'VideoLAN.VLC', 'Microsoft.VCRedist.2015+.x64', '9NKSQGP7F2NH')

# ================================================================
#  BASE DE CONHECIMENTO DA CLOUD IA (offline)
# ================================================================
$script:CategoriasUso = [ordered]@{
    audio    = @{ Nome = 'Música e áudio'; Icone = 0xEC4F; Cor = '#9B6BFF'
                  Rx = 'Ableton|Kontakt|Native Instruments|Native Access|FL Studio|REAPER|Cubase|Studio One|Pro Tools|Audacity|ASIO|Focusrite|Behringer|Steinberg|iZotope|Waves|Omnisphere|Spectrasonics|Arturia|Komplete|Mixcraft|Bitwig|Soundcraft|Nord |MainStage|Cakewalk|Voicemeeter|Superior Drummer|EZdrummer|Addictive' }
    jogos    = @{ Nome = 'Jogos'; Icone = 0xE7FC; Cor = '#F0616D'
                  Rx = 'Steam|Epic Games|Riot|VALORANT|League of Legends|Battle\.net|EA app|EA Desktop|Ubisoft|GOG Galaxy|Xbox|Minecraft|Roblox|Rockstar|Fortnite|Counter-Strike|Free Fire|BlueStacks|Overwolf|GeForce Experience|Razer|Logitech G HUB|SteelSeries' }
    criacao  = @{ Nome = 'Vídeo e criação'; Icone = 0xE714; Cor = '#3DD68C'
                  Rx = 'OBS Studio|Premiere|After Effects|DaVinci|CapCut|Photoshop|Illustrator|Lightroom|Canva|Blender|VEGAS|Filmora|ShareX|Streamlabs|HandBrake|Kdenlive|Shotcut' }
    trabalho = @{ Nome = 'Trabalho e dia a dia'; Icone = 0xE821; Cor = '#5AA9F0'
                  Rx = 'Microsoft Office|Microsoft 365|LibreOffice|Teams|Zoom|Slack|AnyDesk|TeamViewer|Acrobat|WhatsApp|Outlook|Google Drive|Dropbox|OneDrive|Notion|Trello|Power BI' }
}
$script:ExesPorCategoria = @{
    audio    = 'ABLETON|KONTAKT|NATIVE ACCESS|FL64|FL\.EXE|REAPER|CUBASE|STUDIO ONE|AUDACITY|VOICEMEETER|MAINSTAGE|BITWIG'
    jogos    = 'STEAM|EPICGAMES|RIOTCLIENT|VALORANT|LEAGUE|BATTLE\.NET|EADESKTOP|UBISOFT|MINECRAFT|ROBLOX|FORTNITE|CS2|GTA5|HD-PLAYER|OVERWOLF'
    criacao  = 'OBS64|OBS32|PREMIERE|AFTERFX|RESOLVE|CAPCUT|PHOTOSHOP|BLENDER|VEGAS|FILMORA|STREAMLABS'
    trabalho = 'WINWORD|EXCEL|POWERPNT|SOFFICE|TEAMS|ZOOM|SLACK|ANYDESK|ACROBAT|ACRORD32|WHATSAPP|OUTLOOK|OLK'
}
# Programas que costumam abrir com o Windows sem precisar
$script:InicioDispensavel = 'Spotify|Steam|Discord|EpicGames|Epic Games|Teams|Skype|Adobe|CCleaner|uTorrent|qBittorrent|BitTorrent|Opera|Brave|Chrome|Google Update|MicrosoftEdge|Zoom|Telegram|WhatsApp|Battle\.net|EADesktop|EA app|Ubisoft|GOG|Riot|iTunes|Overwolf|AnyDesk|TeamViewer|Dropbox|Google Drive|GoogleDrive|Cortana|Lghub|Razer|Spotify Web Helper|Messenger|Wallpaper Engine|Medal|Parsec'
# Nunca sugerir desligar
$script:InicioEssencial = 'SecurityHealth|Windows Security|Realtek|Synaptics|ASUS|Intel|NVIDIA|AMD|Radeon|Dolby|MaxxAudio|Focusrite|Bluetooth|Elan|Touchpad|IgfxTray|HotKey|Armoury|MyASUS|Lenovo|Dell|HP |OneDrive|Defender'

# Fabricantes: teclas de boot e site de suporte (guia de formatação)
$script:Fabricantes = @(
    @{ Rx = 'ASUS';            Nome = 'ASUS';     Boot = 'Esc';      Bios = 'F2';       Site = 'https://www.asus.com/br/support/' },
    @{ Rx = 'Dell';            Nome = 'Dell';     Boot = 'F12';      Bios = 'F2';       Site = 'https://www.dell.com/support/home/pt-br' },
    @{ Rx = 'Lenovo';          Nome = 'Lenovo';   Boot = 'F12 (ou o botão Novo)'; Bios = 'F2 ou F1'; Site = 'https://pcsupport.lenovo.com/br/pt' },
    @{ Rx = 'HP|Hewlett';      Nome = 'HP';       Boot = 'F9';       Bios = 'F10';      Site = 'https://support.hp.com/br-pt/drivers' },
    @{ Rx = 'Acer';            Nome = 'Acer';     Boot = 'F12';      Bios = 'F2';       Site = 'https://www.acer.com/br-pt/support' },
    @{ Rx = 'Samsung';         Nome = 'Samsung';  Boot = 'F10';      Bios = 'F2';       Site = 'https://www.samsung.com/br/support/' },
    @{ Rx = 'Positivo';        Nome = 'Positivo'; Boot = 'F7';       Bios = 'Del';      Site = 'https://www.meupositivo.com.br/suporte/' },
    @{ Rx = 'Avell';           Nome = 'Avell';    Boot = 'F7';       Bios = 'F2';       Site = 'https://avell.com.br/suporte' },
    @{ Rx = 'MSI|Micro-Star';  Nome = 'MSI';      Boot = 'F11';      Bios = 'Del';      Site = 'https://br.msi.com/support' },
    @{ Rx = 'Gigabyte';        Nome = 'Gigabyte'; Boot = 'F12';      Bios = 'Del';      Site = 'https://www.gigabyte.com/br/Support' }
)
# Programas que pedem login, serial ou backup de dados antes de formatar
$script:PedemAtencao = @(
    @{ Rx = 'Ableton';             Dica = 'Ableton Live: anote o login da conta Ableton e salve a pasta User Library (Documentos\Ableton).' },
    @{ Rx = 'Native Access|Kontakt|Native Instruments'; Dica = 'Native Instruments: anote o login do Native Access e o local das bibliotecas do Kontakt (são grandes, dá para copiar para um HD externo e só reapontar depois).' },
    @{ Rx = 'Omnisphere|Spectrasonics'; Dica = 'Omnisphere: guarde o código de autorização e a pasta STEAM da Spectrasonics.' },
    @{ Rx = 'Microsoft Office|Microsoft 365'; Dica = 'Office: confira em qual conta Microsoft ele está, para reinstalar pela conta.' },
    @{ Rx = 'Adobe';               Dica = 'Adobe: os programas voltam pela conta Adobe; salve presets e projetos locais.' },
    @{ Rx = 'Steam';               Dica = 'Steam: os jogos podem ser copiados da pasta steamapps para não baixar tudo de novo.' },
    @{ Rx = 'Epic Games';          Dica = 'Epic Games: dá para reaproveitar a pasta dos jogos e usar "Localizar" no launcher.' },
    @{ Rx = 'WhatsApp';            Dica = 'WhatsApp: as conversas ficam no celular; no PC é só escanear o QR de novo.' },
    @{ Rx = 'AnyDesk|TeamViewer';  Dica = 'Acesso remoto: anote o ID e a senha de acesso não supervisionado, se usar.' }
)
Add-Etapa '03_dados'

# ================================================================
#  TEMA PIXEL ART
#  Fonte pixelada (Pixelify Sans nos textos, Silkscreen nos títulos), paleta Sweetie 16,
#  cantos retos, cartões com borda de 2 px e sombra dura, como num videogame antigo.
#  As fontes são livres (licença OFL) e vêm do repositório do Cloud Boost.
# ================================================================
function Get-UriFonte([string]$Familia) {
    return ([Uri]((Join-Path $script:DirFontes 'x') -replace 'x$', '')).AbsoluteUri + '#' + $Familia
}

# Aplicado ao texto da interface antes de montar a janela (só no tema pixel)
function Convert-XamlPixel([string]$X) {
    $texto = Get-UriFonte 'Pixelify Sans'
    $titulo = Get-UriFonte 'Silkscreen'
    $X = [regex]::Replace($X, 'CornerRadius="[^"{]*"', 'CornerRadius="0"')
    $X = [regex]::Replace($X, '(<Setter Property="CornerRadius" Value=")[^"]*(")', '${1}0$2')
    $X = [regex]::Replace($X, '<Rectangle\b[^>]*>', { param($m) $m.Value -replace 'Radius([XY])="[^"]*"', 'Radius$1="0"' })
    # Bordas sem suavização: linhas, ícones e texto em degraus, como pixel art
    $X = $X.Replace('TextOptions.TextRenderingMode="ClearType"', 'TextOptions.TextRenderingMode="Aliased" RenderOptions.EdgeMode="Aliased"')
    $X = $X.Replace('Value="Segoe UI Variable Display, Segoe UI"', 'Value="' + $titulo + '"')
    $X = $X.Replace('FontFamily="Segoe UI Variable Text, Segoe UI"', 'FontFamily="' + $texto + '"')
    # Cartões: borda de 2 px e sombra dura (sem desfoque), deslocada para baixo e para a direita
    $a = '<Style x:Key="Card" TargetType="Border">'
    $X = $X.Replace($a, $a + '<Setter Property="Effect"><Setter.Value><DropShadowEffect BlurRadius="0" ShadowDepth="4" Direction="315" Opacity="0.55" Color="#000000"/></Setter.Value></Setter>')
    $i = $X.IndexOf($a)
    if ($i -ge 0) {
        $j = $X.IndexOf('</Style>', $i)
        $bloco = $X.Substring($i, $j - $i).Replace('<Setter Property="BorderThickness" Value="0"/>', '<Setter Property="BorderThickness" Value="2"/>')
        $X = $X.Substring(0, $i) + $bloco + $X.Substring($j)
    }
    return $X
}

# Baixa e confere as fontes (em segundo plano); devolve $true quando estão prontas
$script:WorkFontes = {
    param($a)
    $r = @{ Ok = $false; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        if (-not (Test-Path $a.Dir)) { [void](New-Item -ItemType Directory -Path $a.Dir -Force) }
        $wc = New-Object System.Net.WebClient
        foreach ($f in $a.Fontes) {
            $dest = Join-Path $a.Dir $f.Arq
            $tmp = $dest + '.baixando'
            $wc.DownloadFile($a.Base + $f.Arq, $tmp)
            $h = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
            if ($h -ne $f.Sha) { Remove-Item $tmp -Force -ErrorAction SilentlyContinue; $r.Erro = 'a fonte ' + $f.Arq + ' chegou diferente do esperado'; return $r }
            Move-Item -LiteralPath $tmp -Destination $dest -Force
        }
        $r.Ok = $true
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
$script:BaseFontes = 'https://raw.githubusercontent.com/misael080103-dotcom/misa-control/refs/heads/feature/cloud-boost-evolution/assets/fontes/'


# Desenhos em pixel art (quadradinhos de 2 px no logo e de 4 px na vassoura)
$script:GeoPixel = @{
    LogoBranco = 'M16,10h2v2h-2zM18,10h2v2h-2zM20,10h2v2h-2zM22,10h2v2h-2zM14,12h2v2h-2zM16,12h2v2h-2zM18,12h2v2h-2zM20,12h2v2h-2zM22,12h2v2h-2zM24,12h2v2h-2zM12,14h2v2h-2zM14,14h2v2h-2zM16,14h2v2h-2zM18,14h2v2h-2zM20,14h2v2h-2zM26,14h2v2h-2zM28,14h2v2h-2zM6,16h2v2h-2zM8,16h2v2h-2zM10,16h2v2h-2zM12,16h2v2h-2zM14,16h2v2h-2zM16,16h2v2h-2zM18,16h2v2h-2zM24,16h2v2h-2zM26,16h2v2h-2zM28,16h2v2h-2zM30,16h2v2h-2zM4,18h2v2h-2zM6,18h2v2h-2zM8,18h2v2h-2zM10,18h2v2h-2zM12,18h2v2h-2zM14,18h2v2h-2zM16,18h2v2h-2zM22,18h2v2h-2zM24,18h2v2h-2zM26,18h2v2h-2zM28,18h2v2h-2zM30,18h2v2h-2zM32,18h2v2h-2zM4,20h2v2h-2zM6,20h2v2h-2zM8,20h2v2h-2zM10,20h2v2h-2zM12,20h2v2h-2zM14,20h2v2h-2zM26,20h2v2h-2zM28,20h2v2h-2zM30,20h2v2h-2zM32,20h2v2h-2zM34,20h2v2h-2zM36,20h2v2h-2zM2,22h2v2h-2zM4,22h2v2h-2zM6,22h2v2h-2zM8,22h2v2h-2zM10,22h2v2h-2zM12,22h2v2h-2zM14,22h2v2h-2zM16,22h2v2h-2zM18,22h2v2h-2zM24,22h2v2h-2zM26,22h2v2h-2zM28,22h2v2h-2zM30,22h2v2h-2zM32,22h2v2h-2zM34,22h2v2h-2zM36,22h2v2h-2zM2,24h2v2h-2zM4,24h2v2h-2zM6,24h2v2h-2zM8,24h2v2h-2zM10,24h2v2h-2zM12,24h2v2h-2zM14,24h2v2h-2zM16,24h2v2h-2zM22,24h2v2h-2zM24,24h2v2h-2zM26,24h2v2h-2zM28,24h2v2h-2zM30,24h2v2h-2zM32,24h2v2h-2zM34,24h2v2h-2zM36,24h2v2h-2zM38,24h2v2h-2zM2,26h2v2h-2zM4,26h2v2h-2zM6,26h2v2h-2zM8,26h2v2h-2zM10,26h2v2h-2zM12,26h2v2h-2zM14,26h2v2h-2zM20,26h2v2h-2zM22,26h2v2h-2zM24,26h2v2h-2zM26,26h2v2h-2zM28,26h2v2h-2zM30,26h2v2h-2zM32,26h2v2h-2zM34,26h2v2h-2zM36,26h2v2h-2zM38,26h2v2h-2zM2,28h2v2h-2zM4,28h2v2h-2zM6,28h2v2h-2zM8,28h2v2h-2zM10,28h2v2h-2zM12,28h2v2h-2zM14,28h2v2h-2zM18,28h2v2h-2zM20,28h2v2h-2zM22,28h2v2h-2zM24,28h2v2h-2zM26,28h2v2h-2zM28,28h2v2h-2zM30,28h2v2h-2zM32,28h2v2h-2zM34,28h2v2h-2zM36,28h2v2h-2zM38,28h2v2h-2zM4,30h2v2h-2zM6,30h2v2h-2zM8,30h2v2h-2zM10,30h2v2h-2zM12,30h2v2h-2zM14,30h2v2h-2zM16,30h2v2h-2zM18,30h2v2h-2zM20,30h2v2h-2zM22,30h2v2h-2zM24,30h2v2h-2zM26,30h2v2h-2zM28,30h2v2h-2zM30,30h2v2h-2zM32,30h2v2h-2zM34,30h2v2h-2zM36,30h2v2h-2zM6,32h2v2h-2zM8,32h2v2h-2zM10,32h2v2h-2zM12,32h2v2h-2zM14,32h2v2h-2zM16,32h2v2h-2zM18,32h2v2h-2zM20,32h2v2h-2zM22,32h2v2h-2zM24,32h2v2h-2zM26,32h2v2h-2zM28,32h2v2h-2zM30,32h2v2h-2zM32,32h2v2h-2zM34,32h2v2h-2z'
    LogoRaio   = 'M22,14h2v2h-2zM24,14h2v2h-2zM20,16h2v2h-2zM22,16h2v2h-2zM18,18h2v2h-2zM20,18h2v2h-2zM16,20h2v2h-2zM18,20h2v2h-2zM20,20h2v2h-2zM22,20h2v2h-2zM24,20h2v2h-2zM20,22h2v2h-2zM22,22h2v2h-2zM18,24h2v2h-2zM20,24h2v2h-2zM16,26h2v2h-2zM18,26h2v2h-2zM16,28h2v2h-2z'
    VassCabo   = 'M32,4h4v4h-4zM32,8h4v4h-4zM32,12h4v4h-4zM32,16h4v4h-4zM32,20h4v4h-4zM32,24h4v4h-4zM32,28h4v4h-4z'
    VassFaixa  = 'M24,32h4v4h-4zM28,32h4v4h-4zM32,32h4v4h-4zM36,32h4v4h-4z'
    VassPalha  = 'M24,36h4v4h-4zM28,36h4v4h-4zM32,36h4v4h-4zM36,36h4v4h-4zM20,40h4v4h-4zM24,40h4v4h-4zM28,40h4v4h-4zM32,40h4v4h-4zM36,40h4v4h-4zM40,40h4v4h-4zM20,44h4v4h-4zM28,44h4v4h-4zM32,44h4v4h-4zM40,44h4v4h-4zM16,48h4v4h-4zM20,48h4v4h-4zM28,48h4v4h-4zM32,48h4v4h-4zM40,48h4v4h-4zM44,48h4v4h-4zM16,52h4v4h-4zM24,52h4v4h-4zM28,52h4v4h-4zM32,52h4v4h-4zM36,52h4v4h-4zM44,52h4v4h-4z'
    VassRisco  = 'M24,44h4v4h-4zM36,44h4v4h-4zM24,48h4v4h-4zM36,48h4v4h-4zM20,52h4v4h-4zM40,52h4v4h-4z'
}
function New-PathPixel([string]$Geo, [string]$Recurso, [string]$Cor) {
    $p = New-Object Windows.Shapes.Path
    $p.Data = [Windows.Media.Geometry]::Parse($Geo)
    if ($Recurso) { $p.SetResourceReference([Windows.Shapes.Shape]::FillProperty, $Recurso) } else { $p.Fill = Brush $Cor }
    $p.SnapsToDevicePixels = $true
    return $p
}
# Troca o logo e a vassoura pelas versões em pixel art (só no tema pixel)
function Set-DesenhosPixel {
    $o = $script:UI
    try {
        $o.LogoTile.Effect = $null
        $o.LogoTile.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'C_D9A441')
        $g = New-Object Windows.Controls.Grid; $g.Width = 44; $g.Height = 44
        [void]$g.Children.Add((New-PathPixel $script:GeoPixel.LogoBranco $null '#FEFEFE'))
        [void]$g.Children.Add((New-PathPixel $script:GeoPixel.LogoRaio 'C_D9A441' $null))
        $o.LogoTile.Child = $g
    } catch { Write-ErroLog ('Logo pixel: ' + $_.Exception.Message) }
    try {
        $c = $o.LixoTampa; $c.Children.Clear()
        foreach ($par in @(@('VassCabo', 'C_D9A441'), @('VassFaixa', 'C_8B93A1'), @('VassPalha', 'C_D9A441'), @('VassRisco', 'C_20242B'))) {
            [void]$c.Children.Add((New-PathPixel $script:GeoPixel[$par[0]] $par[1] $null))
        }
    } catch { Write-ErroLog ('Vassoura pixel: ' + $_.Exception.Message) }
}
Add-Etapa '03p_pixel'

# ================================================================
#  INTERFACE (XAML) - v3
# ================================================================
Set-Splash 'Montando a interface...'
$script:XamlTexto = Convert-XamlDinamico @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Cloud Boost" Width="1280" Height="800" MinWidth="1100" MinHeight="680"
        WindowStartupLocation="CenterScreen" Background="#0E1013" FontFamily="Segoe UI Variable Text, Segoe UI" Foreground="#ECEEF2"
        UseLayoutRounding="True" TextOptions.TextFormattingMode="Ideal" RenderOptions.BitmapScalingMode="HighQuality" RenderOptions.ClearTypeHint="Enabled" TextOptions.TextRenderingMode="ClearType">
  <Window.Resources>
    <Visibility x:Key="MenuTextoVis">Visible</Visibility>
    <FontFamily x:Key="Icones">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <LinearGradientBrush x:Key="Ouro" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#F2C46A" Offset="0"/>
      <GradientStop Color="#C98E2C" Offset="1"/>
    </LinearGradientBrush>

    <Style TargetType="ToolTip">
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="HasDropShadow" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToolTip">
            <Border Background="#1C2027" BorderBrush="#3A404C" BorderThickness="1" CornerRadius="8" Padding="11,6" Margin="0,4,0,0">
              <ContentPresenter TextElement.Foreground="#ECEEF2"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#16191E"/>
      <Setter Property="BorderBrush" Value="#23272F"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="CornerRadius" Value="20"/>
      <Setter Property="Padding" Value="22"/>
      <Setter Property="Margin" Value="0,0,0,14"/>
    </Style>
    <Style x:Key="Titulo" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/>
      <Setter Property="FontSize" Value="34"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Foreground" Value="#F6F7F9"/>
    </Style>
    <Style x:Key="Sub" TargetType="TextBlock">
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Foreground" Value="#8B93A1"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="Margin" Value="0,6,0,22"/>
      <Setter Property="MaxWidth" Value="900"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
    </Style>
    <Style x:Key="Rotulo" TargetType="TextBlock">
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#7D8594"/>
    </Style>
    <Style x:Key="Secao" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/>
      <Setter Property="FontSize" Value="17"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#F0F2F5"/>
    </Style>

    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Background" Value="#20242C"/>
      <Setter Property="BorderBrush" Value="#2E333D"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="0" CornerRadius="18" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#2E333D"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.8"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnOuro" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Foreground" Value="#17140E"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{StaticResource Ouro}" CornerRadius="18" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.9"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.75"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnBoost" TargetType="Button" BasedOn="{StaticResource BtnOuro}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{StaticResource Ouro}" CornerRadius="24" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.9"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="b" Property="Opacity" Value="0.78"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnLink" TargetType="Button">
      <Setter Property="Foreground" Value="#D9A441"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <ContentPresenter x:Name="c"/>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="c" Property="Opacity" Value="0.75"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#DADDE3"/>
      <Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Margin" Value="12,1"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="GroupName" Value="Nav"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Grid>
              <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="12,7">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="30"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock x:Name="ic" Text="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}"
                             FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="16" VerticalAlignment="Center" Foreground="#E5B256"/>
                  <ContentPresenter Grid.Column="1" VerticalAlignment="Center" Visibility="{DynamicResource MenuTextoVis}"/>
                </Grid>
              </Border>
              <Border x:Name="barra" Width="3" CornerRadius="2" HorizontalAlignment="Left" Margin="0,8" Background="#D9A441" Visibility="Hidden"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#1A1D23"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#D9A441"/>
                <Setter TargetName="ic" Property="Foreground" Value="#17140E"/>
                <Setter Property="Foreground" Value="#17140E"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Modo" TargetType="RadioButton">
      <Setter Property="GroupName" Value="Modos"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Margin" Value="0,0,12,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#16191E" BorderBrush="#23272F" BorderThickness="1.5" CornerRadius="16">
              <Grid>
                <Canvas x:Name="fx" ClipToBounds="True" Margin="3" IsHitTestVisible="False"/>
                <ContentPresenter Margin="18,16"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#4A4232"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
                <Setter TargetName="b" Property="Background" Value="#1E1B14"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Visual Apple: modos como um seletor segmentado (placa clara em relevo no escolhido) -->
    <Style x:Key="ModoApple" TargetType="RadioButton">
      <Setter Property="GroupName" Value="Modos"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="Margin" Value="2"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" CornerRadius="14">
              <Grid>
                <Canvas x:Name="fx" ClipToBounds="True" Margin="3" IsHitTestVisible="False"/>
                <ContentPresenter Margin="16,13"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#1A1D23"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#2E333D"/>
                <Setter TargetName="b" Property="Effect">
                  <Setter.Value><DropShadowEffect BlurRadius="10" ShadowDepth="1.5" Direction="270" Opacity="0.35" Color="#000000" RenderingBias="Performance"/></Setter.Value>
                </Setter>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Pilula" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="#C9CED8"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="#20242C" BorderBrush="#2E333D" BorderThickness="1" CornerRadius="18" Padding="16,8">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#3A3220"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
                <Setter Property="Foreground" Value="#F2C46A"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Toggle" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="trilho" Width="46" Height="25" CornerRadius="12.5" Background="#2E333D">
              <Ellipse x:Name="bola" Width="19" Height="19" Fill="#C9CED8" HorizontalAlignment="Left" Margin="3,0"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="trilho" Property="Background" Value="{StaticResource Ouro}"/>
                <Setter TargetName="bola" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="bola" Property="Fill" Value="#17140E"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="trilho" Property="Opacity" Value="0.5"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Marca" TargetType="CheckBox">
      <Setter Property="Foreground" Value="#DADDE3"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Margin" Value="0,4,18,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border x:Name="caixa" Width="20" Height="20" CornerRadius="6" Background="#12141A" BorderBrush="#3A404C" BorderThickness="1.5" VerticalAlignment="Top" Margin="0,1,0,0">
                <TextBlock x:Name="v" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="12" Foreground="#17140E"
                           HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Hidden"/>
              </Border>
              <ContentPresenter Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="caixa" Property="Background" Value="#D9A441"/>
                <Setter TargetName="caixa" Property="BorderBrush" Value="#D9A441"/>
                <Setter TargetName="v" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="caixa" Property="BorderBrush" Value="#D9A441"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Barra" TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Border CornerRadius="4" Background="#262B34" ClipToBounds="True">
              <Grid>
                <Border x:Name="PART_Track"/>
                <Border x:Name="PART_Indicator" HorizontalAlignment="Left" CornerRadius="4" Background="{TemplateBinding Foreground}"/>
              </Grid>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Setter Property="Foreground" Value="{StaticResource Ouro}"/>
    </Style>

    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#101217"/>
      <Setter Property="Foreground" Value="#ECEEF2"/>
      <Setter Property="BorderBrush" Value="#2E333D"/>
      <Setter Property="CaretBrush" Value="#D9A441"/>
      <Setter Property="Padding" Value="10,8"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="10">
              <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalScrollBarVisibility="{TemplateBinding ScrollViewer.VerticalScrollBarVisibility}" HorizontalScrollBarVisibility="{TemplateBinding ScrollViewer.HorizontalScrollBarVisibility}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#D9A441"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Amostra" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,12,0"/>
      <Setter Property="GroupName" Value="Cor"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Grid Width="38" Height="38" Background="Transparent" UseLayoutRounding="False">
              <Ellipse x:Name="aro" Width="36" Height="36" HorizontalAlignment="Center" VerticalAlignment="Center" Stroke="Transparent" StrokeThickness="2.5"/>
              <Ellipse Width="26" Height="26" HorizontalAlignment="Center" VerticalAlignment="Center" Fill="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="aro" Property="Stroke" Value="#3A404C"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="aro" Property="Stroke" Value="#ECEEF2"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <ControlTemplate x:Key="PolegarRolagem" TargetType="Thumb">
      <Border x:Name="t" CornerRadius="4" Background="#2E333D" Margin="2"/>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter TargetName="t" Property="Background" Value="#3A404C"/>
        </Trigger>
        <Trigger Property="IsDragging" Value="True">
          <Setter TargetName="t" Property="Background" Value="#D9A441"/>
        </Trigger>
      </ControlTemplate.Triggers>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb Template="{StaticResource PolegarRolagem}"/>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/>
          <Setter Property="MinWidth" Value="0"/>
          <Setter Property="Height" Value="10"/>
          <Setter Property="MinHeight" Value="10"/>
          <Setter Property="Template">
            <Setter.Value>
              <ControlTemplate TargetType="ScrollBar">
                <Grid Background="Transparent">
                  <Track x:Name="PART_Track" IsDirectionReversed="False">
                    <Track.Thumb>
                      <Thumb Template="{StaticResource PolegarRolagem}"/>
                    </Track.Thumb>
                  </Track>
                </Grid>
              </ControlTemplate>
            </Setter.Value>
          </Setter>
        </Trigger>
      </Style.Triggers>
    </Style>
  </Window.Resources>

  <Grid x:Name="Raiz" Opacity="0">
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="Auto"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Rectangle x:Name="FundoJanela" Grid.ColumnSpan="2" Fill="#0E1013" IsHitTestVisible="False"/>

    <!-- ================= MENU LATERAL ================= -->
    <Border x:Name="Menu" Width="256" Background="Transparent" BorderBrush="#1D2026" BorderThickness="0,0,1,0">
      <Grid>
      <Border x:Name="MenuFundo" Background="#121418" IsHitTestVisible="False"/>
      <DockPanel>
        <Grid x:Name="LogoArea" DockPanel.Dock="Top" Margin="17,24,17,20" Background="Transparent" Cursor="Hand" ToolTip="Voltar ao Painel">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <Border x:Name="LogoTile" Width="44" Height="44" CornerRadius="13">
            <Border.Background>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#5BD8FE" Offset="0"/><GradientStop Color="#1F6FE5" Offset="1"/></LinearGradientBrush>
            </Border.Background>
            <Border.Effect>
              <DropShadowEffect Color="#2F8CFE" BlurRadius="22" ShadowDepth="0" Opacity="0.4"/>
            </Border.Effect>
            <Grid Width="44" Height="44">
              <Ellipse Width="13" Height="13" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="10,18.5,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="17" Height="17" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="15,11,0,0" Fill="#FEFEFE"/>
              <Ellipse Width="12" Height="12" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="24.5,19.5,0,0" Fill="#FEFEFE"/>
              <Rectangle Width="14" Height="7.5" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="16.5,24,0,0" Fill="#FEFEFE"/>
              <Path Data="M 23.6,18 L 26.6,18 L 24.3,22.4 L 26.7,22.4 L 21.1,30 L 22.3,24.7 L 19.8,24.7 Z" Fill="#1F6FE5" Stroke="#1F6FE5" StrokeThickness="0.7" StrokeLineJoin="Round"/>
            </Grid>
          </Border>
          <StackPanel x:Name="LogoTextos" Grid.Column="1" Margin="13,0,0,0" VerticalAlignment="Center">
            <TextBlock FontSize="19" Foreground="#FFFFFF">
              <Run Text="Cloud" FontWeight="Bold"/><Run Text=" Boost" FontWeight="Light" Foreground="#3C9BFE"/>
            </TextBlock>
            <TextBlock x:Name="TxtVersao" Text="versão 2.0" FontSize="11" Foreground="#6E7684" Margin="1,1,0,0"/>
          </StackPanel>
        </Grid>

        <Border x:Name="ModoAtualCard" DockPanel.Dock="Bottom" Margin="16,8,16,16" Padding="16,13" CornerRadius="14" Background="#181B21" BorderBrush="#23272F" BorderThickness="1">
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel>
              <TextBlock Text="Modo atual" Style="{StaticResource Rotulo}"/>
              <StackPanel Orientation="Horizontal" Margin="0,5,0,0">
                <Grid Width="9" Height="9" VerticalAlignment="Center" Margin="0,0,8,0">
                  <Ellipse x:Name="DotHalo" Width="9" Height="9" Fill="{Binding Fill, ElementName=DotModo}" Opacity="0" RenderTransformOrigin="0.5,0.5" IsHitTestVisible="False">
                    <Ellipse.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                  </Ellipse>
                  <Ellipse x:Name="DotModo" Width="9" Height="9" Fill="#5AA9F0"/>
                </Grid>
                <TextBlock x:Name="TxtModoLateral" Text="Equilíbrio" FontSize="14" FontWeight="SemiBold"/>
              </StackPanel>
            </StackPanel>
            <Button x:Name="BtnModoLateral" Grid.Column="1" Style="{StaticResource BtnLink}" Content="Trocar" VerticalAlignment="Center"/>
          </Grid>
        </Border>
        <Button x:Name="BtnMenu" DockPanel.Dock="Bottom" Margin="0,2,0,6" HorizontalAlignment="Center" Cursor="Hand" ToolTip="Recolher o menu" Focusable="False">
          <Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template>
          <Border x:Name="MenuPill" Width="30" Height="30" CornerRadius="15" Background="Transparent">
            <Grid>
              <TextBlock x:Name="IcoMenu" Text="&#xE76B;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#8B93A1" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              <TextBlock x:Name="TxtMenu" Visibility="Collapsed"/>
            </Grid>
          </Border>
        </Button>

        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel>
            <TextBlock Text="Principal" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,2,0,6"/>
            <RadioButton x:Name="NavPainel" Style="{StaticResource Nav}" Tag="&#xE80F;" Content="Painel" IsChecked="True"/>
            <RadioButton x:Name="NavPC" Style="{StaticResource Nav}" Tag="&#xE7F4;" Content="Meu PC e Check-up"/>
            <RadioButton x:Name="NavRaioX" Style="{StaticResource Nav}" Tag="&#xE721;" Content="Raio-X do PC"/>
            <RadioButton x:Name="NavIA" Style="{StaticResource Nav}" Tag="&#xE8BD;" Content="Assistente"/>
            <RadioButton x:Name="NavMonitor" Style="{StaticResource Nav}" Tag="&#xE9D9;" Content="Monitor em tempo real"/>
            <TextBlock Text="Otimizar" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavTweaks" Style="{StaticResource Nav}" Tag="&#xE945;" Content="Otimizações"/>
            <RadioButton x:Name="NavStartup" Style="{StaticResource Nav}" Tag="&#xE7E8;" Content="Inicialização"/>
            <RadioButton x:Name="NavBloat" Style="{StaticResource Nav}" Tag="&#xE74D;" Content="Apps desnecessários"/>
            <RadioButton x:Name="NavPrio" Style="{StaticResource Nav}" Tag="&#xE8CB;" Content="Prioridade de programas"/>
            <RadioButton x:Name="NavJogos" Style="{StaticResource Nav}" Tag="&#xE7FC;" Content="Jogos"/>
            <RadioButton x:Name="NavInputLag" Style="{StaticResource Nav}" Tag="&#xE962;" Content="Input lag"/>
            <TextBlock Text="Ferramentas" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavLimpeza" Style="{StaticResource Nav}" Tag="&#xEA99;" Content="Limpeza"/>
            <RadioButton x:Name="NavManut" Style="{StaticResource Nav}" Tag="&#xE90F;" Content="Manutenção"/>
            <RadioButton x:Name="NavDrivers" Style="{StaticResource Nav}" Tag="&#xE964;" Content="Drivers"/>
            <RadioButton x:Name="NavInstalar" Style="{StaticResource Nav}" Tag="&#xE896;" Content="Instalar programas"/>
            <RadioButton x:Name="NavReparo" Style="{StaticResource Nav}" Tag="&#xE90F;" Content="Reparo do Windows"/>
            <RadioButton x:Name="NavBench" Style="{StaticResource Nav}" Tag="&#xE9D9;" Content="Benchmark"/>
            <RadioButton x:Name="NavHistDes" Style="{StaticResource Nav}" Tag="&#xE9D2;" Content="Histórico de desempenho"/>
            <RadioButton x:Name="NavVelocidade" Style="{StaticResource Nav}" Tag="&#xEC4A;" Content="Teste de velocidade"/>
            <RadioButton x:Name="NavRede" Style="{StaticResource Nav}" Tag="&#xE774;" Content="Rede e ping"/>
            <TextBlock Text="Sistema" Style="{StaticResource Rotulo}" Visibility="{DynamicResource MenuTextoVis}" Margin="28,16,0,6"/>
            <RadioButton x:Name="NavPerfis" Style="{StaticResource Nav}" Tag="&#xE77B;" Content="Meu perfil"/>
            <RadioButton x:Name="NavFormatacao" Style="{StaticResource Nav}" Tag="&#xE7B8;" Content="Formatação guiada"/>
            <RadioButton x:Name="NavRestaurar" Style="{StaticResource Nav}" Tag="&#xE81C;" Content="Restauração"/>
          </StackPanel>
        </ScrollViewer>
      </DockPanel>
      </Grid>
    </Border>

    <!-- ================= CONTEÚDO ================= -->
    <Grid x:Name="Conteudo" Grid.Column="1">
      <Grid.RowDefinitions>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <Rectangle x:Name="BordaRolagem" Panel.ZIndex="5" Height="26" VerticalAlignment="Top" Margin="0,0,14,0" Fill="#0E1013" IsHitTestVisible="False" Visibility="Collapsed">
        <Rectangle.OpacityMask>
          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
            <GradientStop Color="#FF000000" Offset="0"/>
            <GradientStop Color="#00000000" Offset="1"/>
          </LinearGradientBrush>
        </Rectangle.OpacityMask>
      </Rectangle>
      <ScrollViewer x:Name="Rolagem" VerticalScrollBarVisibility="Auto">
        <Grid Margin="40,32,40,12">

          <!-- ========== PAINEL ========== -->
          <StackPanel x:Name="PagPainel">
            <DockPanel>
              <StackPanel DockPanel.Dock="Right" VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnRapLimpar" Style="{StaticResource Btn}">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xEA99;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/>
                    <TextBlock Text="Limpeza rápida"/>
                  </StackPanel>
                </Button>
                <Button x:Name="BtnRapCheck" Style="{StaticResource Btn}" Margin="0">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/>
                    <TextBlock Text="Check-up"/>
                  </StackPanel>
                </Button>
              </StackPanel>
                <Button x:Name="BtnPainelAtu" Style="{StaticResource Btn}" Margin="0,8,0,0" HorizontalAlignment="Stretch">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock x:Name="IcoPainelAtu" Text="&#xE895;" FontFamily="{StaticResource Icones}" Width="16" Height="16" TextAlignment="Center" LineHeight="16" LineStackingStrategy="BlockLineHeight" Margin="0,1,8,0" RenderTransformOrigin="0.5,0.5">
                      <TextBlock.RenderTransform><RotateTransform x:Name="GiroPainelAtu" Angle="0"/></TextBlock.RenderTransform>
                    </TextBlock>
                    <TextBlock x:Name="TxtPainelAtu" Text="Procurar atualização"/>
                  </StackPanel>
                </Button>
              </StackPanel>
              <StackPanel>
                <TextBlock x:Name="TxtOla" Text="Olá!" Style="{StaticResource Titulo}"/>
                <TextBlock x:Name="TxtOlaSub" Text="A plataforma completa de otimização do seu PC." Style="{StaticResource Sub}" Margin="0,4,0,20"/>
              </StackPanel>
            </DockPanel>

            <Border x:Name="IaCard" Style="{StaticResource Card}" Padding="20,16" BorderBrush="#4A4232" Visibility="Collapsed">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="46" Height="46" CornerRadius="23" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,20,0" VerticalAlignment="Center">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="IaTexto" Text="" FontSize="14" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnIaPerfil" Style="{StaticResource BtnOuro}" Content="Montar meu perfil"/>
                  <Button x:Name="BtnIaVer" Style="{StaticResource Btn}" Content="Ver análise"/>
                  <Button x:Name="BtnIaFechar" Style="{StaticResource BtnLink}" Content="Agora não" VerticalAlignment="Center" Margin="6,0,0,0"/>
                </StackPanel>
              </Grid>
            </Border>

            <Border x:Name="AtuCard" Style="{StaticResource Card}" BorderBrush="#2E4A66" Background="#141C26" Visibility="Collapsed" Margin="0,0,0,18">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" VerticalAlignment="Center" Margin="0,0,16,0">
                  <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#5BD8FE" Offset="0"/><GradientStop Color="#1F6FE5" Offset="1"/></LinearGradientBrush></Border.Background>
                  <TextBlock x:Name="AtuIcone" Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#FEFEFE" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock x:Name="AtuRotulo" Text="Atualização" Style="{StaticResource Rotulo}" Foreground="#5AA9F0"/>
                  <TextBlock x:Name="AtuTitulo" Text="" FontSize="14.5" FontWeight="SemiBold" Margin="0,3,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="AtuTexto" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnAtuAgora" Style="{StaticResource BtnOuro}" Content="Reiniciar agora"/>
                  <Button x:Name="BtnAtuDepois" Style="{StaticResource Btn}" Content="Depois" Margin="0"/>
                </StackPanel>
              </Grid>
            </Border>

            <Border x:Name="SugCard" Style="{StaticResource Card}" BorderBrush="#2E4A66" Background="#141C26" Visibility="Collapsed" Margin="0,0,0,18">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="#1B2836" VerticalAlignment="Center" Margin="0,0,16,0">
                  <TextBlock x:Name="SugIcone" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#5AA9F0" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock Text="Sugestão da Cloud IA" Style="{StaticResource Rotulo}" Foreground="#5AA9F0"/>
                  <TextBlock x:Name="SugTitulo" Text="" FontSize="14.5" FontWeight="SemiBold" Margin="0,3,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="SugTexto" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnSugAplicar" Style="{StaticResource BtnOuro}" Content="Fazer isso"/>
                  <Button x:Name="BtnSugIgnorar" Style="{StaticResource Btn}" Content="Agora não"/>
                  <Button x:Name="BtnSugNunca" Style="{StaticResource BtnLink}" Content="Não sugerir isso" VerticalAlignment="Center" Margin="6,0,0,0"/>
                </StackPanel>
              </Grid>
            </Border>

            <TextBlock Text="Modo de desempenho" Style="{StaticResource Rotulo}" Margin="2,0,0,10"/>
            <Border x:Name="ModosBandeja" Margin="0,0,0,18">
            <UniformGrid x:Name="ModosGrade" Columns="5" Margin="0,0,-12,0">
              <RadioButton x:Name="ModoEconomia" Style="{StaticResource Modo}" Tag="economia">
                <StackPanel>
                  <TextBlock Text="&#xEBAA;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#3DD68C"/>
                  <TextBlock Text="Economia" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Bateria rende mais e o PC esquenta menos." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoEquilibrio" Style="{StaticResource Modo}" Tag="equilibrio">
                <StackPanel>
                  <TextBlock Text="&#xE9F5;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#5AA9F0"/>
                  <TextBlock Text="Equilíbrio" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="O dia a dia: rápido quando precisa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoDesempenho" Style="{StaticResource Modo}" Tag="desempenho">
                <StackPanel>
                  <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#F8D24E"/>
                  <TextBlock Text="Desempenho" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Processador sempre pronto. Ideal na tomada." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoTurbo" Style="{StaticResource Modo}" Tag="turbo">
                <StackPanel>
                  <TextBlock Text="&#xEC4A;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#F0616D"/>
                  <TextBlock Text="Turbo" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Tudo no máximo e memória limpa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
              <RadioButton x:Name="ModoGamer" Style="{StaticResource Modo}" Tag="gamer">
                <StackPanel>
                  <TextBlock Text="&#xE7FC;" FontFamily="{StaticResource Icones}" FontSize="21" Foreground="#FF3EDB"/>
                  <TextBlock Text="Gamer" FontSize="15" FontWeight="SemiBold" Margin="0,9,0,3"/>
                  <TextBlock Text="Visual RGB, jogos otimizados e FPS na tela." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                </StackPanel>
              </RadioButton>
            </UniformGrid>
            </Border>

            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="16"/>
                <ColumnDefinition Width="320"/>
              </Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}" Padding="28,24">
                <Grid>
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                  </Grid.ColumnDefinitions>
                  <Grid Width="200" Height="200">
                    <Ellipse Stroke="#20242B" StrokeThickness="14"/>
                    <Path x:Name="ArcoScore" Stroke="#D9A441" StrokeThickness="14" StrokeStartLineCap="Round" StrokeEndLineCap="Round">
                      
                    </Path>
                    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                      <TextBlock x:Name="TxtScore" Text="0" FontSize="54" FontWeight="Bold" HorizontalAlignment="Center"/>
                      <TextBlock x:Name="TxtScoreRotulo" Text="" FontSize="13" Foreground="#8B93A1" HorizontalAlignment="Center" Margin="0,-4,0,0"/>
                    </StackPanel>
                  </Grid>
                  <StackPanel Grid.Column="1" Margin="30,0,0,0" VerticalAlignment="Center">
                    <TextBlock Text="Pontuação do PC" Style="{StaticResource Rotulo}" Cursor="Help" ToolTip="Como funciona: de 0 a 100, é a parte das otimizações recomendadas para ESTE PC que está ligada. Ex.: 21 de 21 ligadas = 100. As que não servem para o seu hardware, as opcionais e as que o Windows bloqueia não contam. Não mede velocidade: para medir, use o Benchmark."/>
                    <TextBlock x:Name="TxtScoreTitulo" Text="" FontSize="22" FontWeight="SemiBold" Margin="0,6,0,4" TextWrapping="Wrap"/>
                    <TextBlock x:Name="TxtScoreInfo" Text="" Foreground="#8B93A1" FontSize="13" TextWrapping="Wrap"/>
                    <Button x:Name="BtnBoost" Style="{StaticResource BtnBoost}" FontSize="15.5" Padding="30,13" Margin="0,20,0,0" HorizontalAlignment="Left">
                      <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="17" VerticalAlignment="Center" Margin="0,0,10,0"/>
                        <TextBlock Text="Boost agora"/>
                      </StackPanel>
                    </Button>
                    <TextBlock Text="Cria um ponto de restauração antes. Tudo pode ser desfeito." Foreground="#6E7684" FontSize="11.5" Margin="2,10,0,0" TextWrapping="Wrap"/>
                  </StackPanel>
                </Grid>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}" Padding="22,20">
                <StackPanel>
                  <DockPanel>
                    <CheckBox x:Name="ChkAutoRam" DockPanel.Dock="Right" Style="{StaticResource Toggle}" ToolTip="Liberar memória sozinho quando passar de 85%"/>
                    <TextBlock Text="Memória RAM" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
                  </DockPanel>
                  <Grid Margin="0,6,0,0">
                    <TextBlock x:Name="TxtRam" Text="..." FontSize="34" FontWeight="Bold" VerticalAlignment="Center"/>
                    <Canvas x:Name="RamPente" Width="132" Height="38" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                  </Grid>
                  <TextBlock x:Name="TxtRamInfo" Text="" Foreground="#8B93A1" FontSize="12.5"/>
                  <ProgressBar x:Name="BarRam" Style="{StaticResource Barra}" Margin="0,12,0,0" Maximum="100"/>
                  <TextBlock x:Name="TxtAutoRam" Text="Automático desligado" Foreground="#6E7684" FontSize="11.5" Margin="0,10,0,0"/>
                  <Button x:Name="BtnLimparRam" Style="{StaticResource Btn}" Content="Liberar memória agora" HorizontalAlignment="Stretch" Margin="0,16,0,0" Padding="14,10"/>
                </StackPanel>
              </Border>
            </Grid>

            <UniformGrid Columns="3" Margin="0,0,-14,0">
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnIrLimpeza" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Limpar ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Para limpar" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtLixo" Text="..." FontSize="22" FontWeight="Bold" Margin="0,5,0,0"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnCriarPonto" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Criar ponto ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Restauração" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtPontos" Text="..." FontSize="22" FontWeight="Bold" Margin="0,5,0,0"/>
                  </StackPanel>
                </DockPanel>
              </Border>
              <Border Style="{StaticResource Card}" Padding="20,16" Margin="0,0,14,14">
                <DockPanel>
                  <Button x:Name="BtnIrVelocidade" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Testar ›" VerticalAlignment="Center"/>
                  <StackPanel>
                    <TextBlock Text="Internet" Style="{StaticResource Rotulo}"/>
                    <TextBlock x:Name="TxtNet" Text="Ainda não testada" FontSize="15" FontWeight="SemiBold" Margin="0,7,0,0" TextTrimming="CharacterEllipsis"/>
                  </StackPanel>
                </DockPanel>
              </Border>
            </UniformGrid>

            <Border Style="{StaticResource Card}" Padding="24,18">
              <UniformGrid Columns="6">
                <StackPanel>
                  <TextBlock Text="Processador" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnCpu" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Frequência" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnClock" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Disco" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnDisco" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Vídeo" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnGpu" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Energia" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnEnergia" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                </StackPanel>
                <StackPanel>
                  <TextBlock Text="Ligado há" Style="{StaticResource Rotulo}"/>
                  <TextBlock x:Name="PnUptime" Text="-" FontSize="21" FontWeight="SemiBold" Margin="0,4,0,0"/>
                </StackPanel>
              </UniformGrid>
            </Border>

            <!-- Ganhos reais: tudo medido no próprio PC -->
            <Border Style="{StaticResource Card}" Padding="24,20">
              <StackPanel>
                <DockPanel Margin="0,0,0,14">
                  <TextBlock x:Name="GnDesde" DockPanel.Dock="Right" Foreground="#6E7684" FontSize="12" VerticalAlignment="Center"/>
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#D9A441" VerticalAlignment="Center" Margin="0,1,10,0"/>
                    <TextBlock Text="Ganhos reais no seu PC" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                    <Border CornerRadius="7" Padding="8,2" Margin="10,0,0,0" Background="#16291F" VerticalAlignment="Center">
                      <TextBlock Text="MEDIDO, NÃO ESTIMADO" FontSize="10.5" FontWeight="Bold" Foreground="#3DD68C"/>
                    </Border>
                  </StackPanel>
                </DockPanel>
                <UniformGrid Columns="4">
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Ligar o Windows" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnBoot" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnBootInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Memória liberada" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnRam" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnRamInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Espaço limpo" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnLimpo" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnLimpoInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                  <StackPanel HorizontalAlignment="Center">
                    <TextBlock Text="Fora da inicialização" Style="{StaticResource Rotulo}" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="GnStartup" Text="-" FontSize="21" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,5,0,2"/>
                    <TextBlock x:Name="GnStartupInfo" Text="" FontSize="11.5" Foreground="#8B93A1" HorizontalAlignment="Center" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="190"/>
                  </StackPanel>
                </UniformGrid>
                <Border Margin="0,16,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <DockPanel>
                    <TextBlock x:Name="GnModoIcone" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#E5B256" VerticalAlignment="Top" Margin="0,2,10,0"/>
                    <TextBlock x:Name="GnModo" Text="" FontSize="12.5" Foreground="#C9CED8" TextWrapping="Wrap"/>
                  </DockPanel>
                </Border>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== MEU PC ========== -->
          <StackPanel x:Name="PagPC" Visibility="Collapsed">
            <TextBlock Text="Meu PC e Check-up" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada peça da sua máquina, o que dá para melhorar e o que está fora do lugar." Style="{StaticResource Sub}"/>
            <Border x:Name="Pc3DCard" Style="{StaticResource Card}" Padding="0" Height="250" ClipToBounds="True">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="430"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Ellipse Width="270" Height="34" VerticalAlignment="Bottom" Margin="0,0,0,24" IsHitTestVisible="False">
                  <Ellipse.Fill>
                    <RadialGradientBrush><GradientStop Color="#99000000" Offset="0"/><GradientStop Color="#00000000" Offset="1"/></RadialGradientBrush>
                  </Ellipse.Fill>
                </Ellipse>
                <Border x:Name="Pc3DHost" Background="Transparent" ToolTip="Arraste para girar"/>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="0,0,30,0">
                  <TextBlock Text="Seu computador" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="Pc3DNome" Text="Lendo..." FontSize="26" FontWeight="Bold" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="Pc3DSub" Text="" Foreground="#8B93A1" FontSize="13" TextWrapping="Wrap" LineHeight="20" Margin="0,8,0,0"/>
                  <TextBlock Text="Arraste o modelo para girar" Foreground="#6E7684" FontSize="11.5" Margin="0,14,0,0"/>
                </StackPanel>
              </Grid>
            </Border>
            <UniformGrid x:Name="PcPecas" Columns="5"/>
            <Grid Margin="0,0,0,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="16"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Dá para fazer upgrade?" Style="{StaticResource Secao}"/>
                  <TextBlock Text="O que pode ser trocado ou adicionado neste PC." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,12"/>
                  <StackPanel x:Name="PcUpgrade">
                    <TextBlock Text="Analisando..." Foreground="#8B93A1"/>
                  </StackPanel>
                </StackPanel>
              </Border>
              <Border Grid.Column="2" Style="{StaticResource Card}">
                <StackPanel>
                  <TextBlock Text="Está no máximo?" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Quanto do potencial do hardware o Windows está aproveitando." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,12"/>
                  <Grid>
                    <Grid.ColumnDefinitions>
                      <ColumnDefinition Width="Auto"/>
                      <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <Grid Width="118" Height="118" VerticalAlignment="Top">
                      <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                      <Path x:Name="PotArco" Stroke="#3DD68C" StrokeThickness="10" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                      <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                        <TextBlock x:Name="PotPct" Text="-" FontSize="28" FontWeight="Bold" HorizontalAlignment="Center"/>
                        <TextBlock Text="Do potencial" Style="{StaticResource Rotulo}" FontSize="9" HorizontalAlignment="Center"/>
                      </StackPanel>
                    </Grid>
                    <StackPanel x:Name="PotLista" Grid.Column="1" Margin="20,0,0,0"/>
                  </Grid>
                </StackPanel>
              </Border>
            </Grid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Top">
                    <RadioButton x:Name="CmpConsoles" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Consoles e PCs" IsChecked="True"/>
                    <RadioButton x:Name="CmpJogos" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Jogos"/>
                    <RadioButton x:Name="CmpProgramas" Style="{StaticResource Pilula}" GroupName="Cmp" Content="Programas" Margin="0"/>
                  </WrapPanel>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Comparar meu PC" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Com o que ele se parece e o que roda bem nele." Foreground="#8B93A1" FontSize="12.5" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Margin="0,14,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#E5B256" Margin="0,1,10,0" VerticalAlignment="Top"/>
                    <TextBlock x:Name="CmpResumo" Grid.Column="1" Text="Analisando as peças..." Foreground="#E5B256" FontSize="13" TextWrapping="Wrap" LineHeight="19"/>
                  </Grid>
                </Border>
                <StackPanel x:Name="CmpPanel" Margin="0,14,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnPcAtualizar" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Verificar de novo" Margin="0"/>
                  <TextBlock Text="Check-up" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="CheckupPanel" Margin="0,12,0,0">
                  <TextBlock Text="Analisando..." Foreground="#8B93A1"/>
                </StackPanel>
              </StackPanel>
            </Border>
            <StackPanel x:Name="PcPanel"/>
          </StackPanel>

          <!-- ========== MONITOR ========== -->
          <StackPanel x:Name="PagMonitor" Visibility="Collapsed">
            <TextBlock Text="Monitor em tempo real" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Painel de controle do hardware, atualizado a cada segundo. Só mede com esta tela aberta, para não pesar." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="26,26" Background="#101216">
              <UniformGrid Columns="3">
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelCpu" Stroke="#E5B256" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonCpu" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Processador" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonCpuInfo" Text="" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafCpu" Stroke="#E5B256" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelRam" Stroke="#5AA9F0" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonRam" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Memória" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonRamInfo" Text="" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafRam" Stroke="#5AA9F0" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
                <StackPanel HorizontalAlignment="Center">
                  <Grid Width="180" Height="180">
                    <Ellipse Stroke="#20242B" StrokeThickness="10"/>
                    <Ellipse Stroke="#23272F" StrokeThickness="1" Margin="20" StrokeDashArray="2 4"/>
                    <Ellipse x:Name="AnelGpu" Stroke="#3DD68C" StrokeThickness="10" StrokeDashCap="Round" StrokeDashArray="53.407 53.407" StrokeDashOffset="53.407" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><RotateTransform Angle="-90"/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Grid HorizontalAlignment="Center" VerticalAlignment="Center">
                      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                      <TextBlock x:Name="MonGpu" Text="-" FontSize="38" FontWeight="Bold" HorizontalAlignment="Center" TextAlignment="Center"/>
                      <TextBlock Grid.Row="1" Text="Vídeo (GPU)" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,-2,0,0"/>
                    </Grid>
                  </Grid>
                  <TextBlock x:Name="MonGpuInfo" Text="motor 3D" Foreground="#8B93A1" FontSize="12.5" HorizontalAlignment="Center" TextAlignment="Center" Margin="0,12,0,8" FontFamily="Cascadia Mono, Consolas"/>
                  <Border Width="230" Height="48" Background="#0B0C0F" CornerRadius="8" ClipToBounds="True">
                    <Polyline x:Name="GrafGpu" Stroke="#3DD68C" StrokeThickness="1.8"/>
                  </Border>
                </StackPanel>
              </UniformGrid>
            </Border>
            <UniformGrid Columns="4" Margin="0,0,-14,0">
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE9CA;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,1,7,0"/>
                    <TextBlock Text="Temperatura" Style="{StaticResource Rotulo}"/>
                  </StackPanel>
                  <TextBlock x:Name="MonTemp" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,10"/>
                  <Border Width="150" Height="6" CornerRadius="3" ClipToBounds="True">
                    <Border.Background>
                      <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                        <GradientStop Color="#3DD68C" Offset="0"/><GradientStop Color="#E5B256" Offset="0.6"/><GradientStop Color="#F0616D" Offset="1"/>
                      </LinearGradientBrush>
                    </Border.Background>
                    <Border x:Name="TempTampa" HorizontalAlignment="Right" Width="0" Background="#23272F"/>
                  </Border>
                  <TextBlock x:Name="MonTempInfo" Text="" Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" TextAlignment="Center" Margin="0,9,0,0"/>
                  <Button x:Name="BtnResfriar" Style="{StaticResource BtnOuro}" Content="Resfriar agora" HorizontalAlignment="Center" Margin="0,12,0,0" Padding="16,7"
                          ToolTip="Pausa o Turbo Boost do processador e põe a ventoinha no máximo. Clique de novo para voltar ao normal."/>
                  <TextBlock x:Name="TxtResfriar" Visibility="Collapsed" Text="" Foreground="#3DD68C" FontSize="11.5" TextWrapping="Wrap" TextAlignment="Center" Margin="0,8,0,0"/>
                  <TextBlock x:Name="TxtVentoinha" Text="" Foreground="#6E7684" FontSize="11.5" TextAlignment="Center" Margin="0,6,0,0"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xEDA2;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,1,7,0"/>
                    <TextBlock Text="Disco" Style="{StaticResource Rotulo}"/>
                  </StackPanel>
                  <TextBlock x:Name="MonDisco" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,6"/>
                  <TextBlock x:Name="MonDiscoInfo" Text="" Foreground="#8B93A1" FontSize="12" FontFamily="Cascadia Mono, Consolas" TextAlignment="Center" TextWrapping="Wrap"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE774;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,1,7,0"/>
                    <TextBlock Text="Rede" Style="{StaticResource Rotulo}"/>
                  </StackPanel>
                  <TextBlock x:Name="MonRede" Text="-" FontSize="24" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,12,0,6"/>
                  <TextBlock x:Name="MonRedeInfo" Text="" Foreground="#8B93A1" FontSize="13" FontFamily="Cascadia Mono, Consolas" HorizontalAlignment="Center"/>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Card}" Margin="0,0,14,14" Padding="18,18">
                <StackPanel HorizontalAlignment="Center">
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                    <TextBlock Text="&#xE83F;" FontFamily="{StaticResource Icones}" FontSize="12" Foreground="#7D8594" Margin="0,1,7,0"/>
                    <TextBlock Text="Energia" Style="{StaticResource Rotulo}"/>
                  </StackPanel>
                  <TextBlock x:Name="MonEnergia" Text="-" FontSize="30" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,10,0,10"/>
                  <Grid Width="150" Height="14" HorizontalAlignment="Center">
                    <Border BorderBrush="#3A404C" BorderThickness="1.5" CornerRadius="4" Margin="0,0,5,0">
                      <Grid Margin="2">
                        <Border Background="#20242B" CornerRadius="2"/>
                        <Border x:Name="BatNivel" HorizontalAlignment="Left" Width="0" CornerRadius="2" Background="#3DD68C"/>
                      </Grid>
                    </Border>
                    <Border Width="3" Height="6" HorizontalAlignment="Right" CornerRadius="1" Background="#3A404C"/>
                  </Grid>
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,9,0,0">
                    <TextBlock x:Name="BatRaio" Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#E5B256" VerticalAlignment="Center" Margin="0,1,5,0" Visibility="Collapsed"/>
                    <TextBlock x:Name="MonEnergiaInfo" Text="" Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" TextAlignment="Center" MaxWidth="160"/>
                  </StackPanel>
                </StackPanel>
              </Border>
            </UniformGrid>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Quem está usando mais processador agora" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <TextBlock x:Name="TxtConsumoApp" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,0,0,10"/>
                <StackPanel x:Name="MonProcs"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== OTIMIZAÇÕES ========== -->
          <StackPanel x:Name="PagTweaks" Visibility="Collapsed">
            <TextBlock Text="Otimizações" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada chave liga ou desliga na hora. O selo mostra o ganho real esperado, sem exagero. &quot;Duvidoso&quot; quer dizer que a internet vende como milagre, mas não há prova." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                  <Button x:Name="BtnTwRec" Style="{StaticResource BtnOuro}" Content="Aplicar recomendados"/>
                  <Button x:Name="BtnTwUndo" Style="{StaticResource Btn}" Content="Desfazer todos" Margin="0"/>
                </StackPanel>
                <StackPanel VerticalAlignment="Center">
                  <TextBlock x:Name="TxtTwScore" Text="" FontSize="18" FontWeight="SemiBold"/>
                  <TextBlock Text="Recomendados ativos" Foreground="#8B93A1" FontSize="12.5"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Padding="20,16">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,16,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="TwIaTexto" Text="Analisando o seu uso..." FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,10" LineHeight="20"/>
                  <WrapPanel>
                    <RadioButton x:Name="TwFiltroTodos" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="todos" Content="Todas" IsChecked="True"/>
                    <RadioButton x:Name="TwFiltroRec" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="rec" Content="Recomendo"/>
                    <RadioButton x:Name="TwFiltroOpc" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="opc" Content="Opcionais"/>
                    <RadioButton x:Name="TwFiltroEvitar" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="evitar" Content="Melhor não mexer"/>
                    <RadioButton x:Name="TwFiltroGamer" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="gamer" Content="Gamer e input lag"/>
                    <RadioButton x:Name="TwFiltroLigadas" Style="{StaticResource Pilula}" GroupName="TwFiltro" Tag="ligadas" Content="Ligadas"/>
                  </WrapPanel>
                  <Grid Margin="0,10,0,0" MaxWidth="520" HorizontalAlignment="Left">
                    <TextBox x:Name="TwBusca" Padding="34,8,12,8" FontSize="13.5"/>
                    <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icones}" FontSize="14" Foreground="#7D8594" VerticalAlignment="Center" Margin="12,0,0,0" IsHitTestVisible="False"/>
                    <TextBlock x:Name="TwBuscaDica" Text="Buscar: o que você quer resolver? (ex.: jogo travando, mouse, privacidade)" Foreground="#6E7684" FontSize="13" VerticalAlignment="Center" Margin="36,0,12,0" IsHitTestVisible="False" TextTrimming="CharacterEllipsis"/>
                  </Grid>
                </StackPanel>
                <Button x:Name="BtnTwIa" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Aplicar o que eu recomendo" VerticalAlignment="Top"/>
              </Grid>
            </Border>
            <StackPanel x:Name="TweaksPanel"/>
          </StackPanel>

          <!-- ========== INICIALIZAÇÃO ========== -->
          <StackPanel x:Name="PagStartup" Visibility="Collapsed">
            <TextBlock Text="Inicialização" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Escolha o que abre junto com o Windows. Desligar aqui não desinstala nada: é o mesmo mecanismo do Gerenciador de Tarefas." Style="{StaticResource Sub}"/>
            <Border x:Name="IaStartupCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Visibility="Collapsed">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,16,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="IaStartupTexto" Text="" FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
                <Button x:Name="BtnIaStartup" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Desligar sugeridos" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,12">
                  <Button x:Name="BtnStartupRefresh" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Atualizar lista" Margin="0"/>
                  <TextBlock x:Name="TxtStartupInfo" Text="" Foreground="#8B93A1" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="StartupPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== DEBLOAT ========== -->
          <StackPanel x:Name="PagBloat" Visibility="Collapsed">
            <TextBlock Text="Apps desnecessários" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Também chamado de &quot;debloat&quot;: tira os apps que já vêm de fábrica no Windows e que quase ninguém usa (jogos de propaganda, notícias, Xbox, Cortana etc.). Eles ocupam espaço e alguns rodam escondidos. Só aparecem os que estão no seu PC. &quot;Marcar só os essenciais&quot; escolhe os que podem sair sem medo. Se sentir falta de algum, é só baixar de novo na Microsoft Store." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <WrapPanel Margin="0,0,0,12">
                  <Button x:Name="BtnBloatEssencial" Style="{StaticResource Btn}" Content="Marcar só os essenciais"/>
                  <Button x:Name="BtnBloatNenhum" Style="{StaticResource Btn}" Content="Desmarcar tudo"/>
                  <Button x:Name="BtnBloatRemover" Style="{StaticResource BtnOuro}" Content="Remover selecionados"/>
                </WrapPanel>
                <CheckBox x:Name="ChkBloatProv" Style="{StaticResource Marca}" Content="Também impedir que voltem quando criar outra conta de usuário" IsChecked="True"/>
                <StackPanel x:Name="BloatPanel" Margin="0,10,0,0"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== PRIORIDADE ========== -->
          <StackPanel x:Name="PagPrio" Visibility="Collapsed">
            <TextBlock Text="Prioridade de programas" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Quando o processador está ocupado, o Windows decide quem vai primeiro na fila. Aqui você coloca os seus programas importantes na frente. Fica gravado no Windows: vale sempre que o programa abrir, mesmo com o Cloud Boost fechado." Style="{StaticResource Sub}"/>
            <Border x:Name="PrioIaCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Visibility="Collapsed">
              <StackPanel>
                <StackPanel Orientation="Horizontal">
                  <Border Width="34" Height="34" CornerRadius="17" Background="{StaticResource Ouro}" Margin="0,0,12,0">
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel VerticalAlignment="Center">
                    <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                    <TextBlock Text="Programas do seu PC que ganham com prioridade" FontSize="14.5" FontWeight="SemiBold"/>
                  </StackPanel>
                </StackPanel>
                <StackPanel x:Name="PrioIaLista" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Escolha o nível" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <UniformGrid Columns="3" Margin="0,0,-12,16">
                  <RadioButton x:Name="PrioAlta" Style="{StaticResource Modo}" GroupName="Prio">
                    <StackPanel>
                      <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#F0616D"/>
                      <TextBlock Text="Alta (máxima)" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Fura a fila. Para a DAW ao vivo ou um jogo pesado. Se o programa travar, o PC fica lento até fechar ele." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                  <RadioButton x:Name="PrioAcima" Style="{StaticResource Modo}" GroupName="Prio" IsChecked="True">
                    <StackPanel>
                      <TextBlock Text="&#xE74A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#E5B256"/>
                      <TextBlock Text="Acima do normal" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Passa na frente dos programas comuns sem atrapalhar o resto. Seguro para qualquer programa." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                  <RadioButton x:Name="PrioAbaixo" Style="{StaticResource Modo}" GroupName="Prio">
                    <StackPanel>
                      <TextBlock Text="&#xE74B;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#5AA9F0"/>
                      <TextBlock Text="Abaixo do normal" FontSize="14.5" FontWeight="SemiBold" Margin="0,8,0,3"/>
                      <TextBlock Text="Cede a vez. Para coisas de fundo que atrapalham: sincronizadores, torrent, atualizadores." FontSize="11.5" Foreground="#8B93A1" TextWrapping="Wrap"/>
                    </StackPanel>
                  </RadioButton>
                </UniformGrid>
                <Button x:Name="BtnPrioAdd" Style="{StaticResource BtnOuro}" Content="Escolher programa (.exe)" HorizontalAlignment="Left"/>
                <TextBlock Text="Não existe opção &quot;Tempo real&quot; de propósito: ela pode travar até o mouse e o teclado." Foreground="#6E7684" FontSize="12" TextWrapping="Wrap" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <TextBlock Text="Com prioridade definida" Style="{StaticResource Rotulo}" Margin="2,4,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel x:Name="PrioPanel"/>
            </Border>
          </StackPanel>

          <!-- ========== LIMPEZA ========== -->
          <StackPanel x:Name="PagLimpeza" Visibility="Collapsed">
            <TextBlock Text="Limpeza" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mostra quanto cada item ocupa antes de apagar. Arquivos em uso são pulados automaticamente." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,8">
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnLimpScan" Style="{StaticResource Btn}" Content="Calcular de novo"/>
                    <Button x:Name="BtnLimpRun" Style="{StaticResource BtnOuro}" Content="Limpar selecionados" Margin="0"/>
                  </StackPanel>
                  <StackPanel Orientation="Horizontal">
                    <Border Width="64" Height="64" CornerRadius="16" Background="#20242B" Margin="0,0,18,0" VerticalAlignment="Center">
                      <Canvas x:Name="Lixeira" Width="64" Height="64" ClipToBounds="True">
                        <Canvas x:Name="LixoTampa" Width="64" Height="64">
                          <Canvas.RenderTransform><RotateTransform x:Name="LixoGiro" CenterX="32" CenterY="9" Angle="-14"/></Canvas.RenderTransform>
                          <Path Data="M32,9 L32,33" Stroke="#D9A441" StrokeThickness="3.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                          <Path Data="M25.5,32 L38.5,32 L38.5,37 L25.5,37 Z" Fill="#D9A441" StrokeLineJoin="Round"/>
                          <Path Data="M25,38 L39,38 L45,53 Q32,56 19,53 Z" Fill="#D9A441" Stroke="#D9A441" StrokeThickness="1" StrokeLineJoin="Round" Opacity="0.92"/>
                          <Path Data="M28,41 L26,51 M32,41 L32,52 M36,41 L38,51" Stroke="#20242B" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Opacity="0.55"/>
                        </Canvas>
                        <Canvas x:Name="LixoCaindo" Width="64" Height="64" Panel.ZIndex="5"/>
                        <Border x:Name="LixoOk" Canvas.Left="17" Canvas.Top="17" Width="30" Height="30" CornerRadius="15" Background="#3DD68C" Opacity="0" RenderTransformOrigin="0.5,0.5" Panel.ZIndex="6">
                          <Border.RenderTransform><ScaleTransform x:Name="LixoOkEscala" ScaleX="0.3" ScaleY="0.3"/></Border.RenderTransform>
                          <TextBlock Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#0E1013" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                      </Canvas>
                    </Border>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="TxtLimpTotal" Text="..." FontSize="28" FontWeight="Bold"/>
                      <TextBlock x:Name="TxtLimpSub" Text="podem ser liberados (itens marcados)" Foreground="#8B93A1" FontSize="12.5"/>
                    </StackPanel>
                  </StackPanel>
                </DockPanel>
                <StackPanel x:Name="LimpezaPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== MANUTENÇÃO ========== -->
          <StackPanel x:Name="PagManut" Visibility="Collapsed">
            <TextBlock Text="Manutenção" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Reparos nativos do Windows. Rodam aqui dentro, com o progresso embaixo da tela, e você pode continuar usando o PC." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="ChkSemanal" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Revisão semanal automática" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Uma vez por semana o Windows confere e repara os arquivos do sistema, limpa os temporários e otimiza o disco, sozinho. Só começa com o PC parado há 10 minutos, nunca no meio do uso." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Margin="0,14,0,0" Padding="14,11" CornerRadius="12" Background="#1E1B14">
                  <Grid>
                    <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                    <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="15" Foreground="#E5B256" Margin="0,1,10,0" VerticalAlignment="Top"/>
                    <TextBlock x:Name="SemanalIa" Grid.Column="1" Text="" Foreground="#E5B256" FontSize="12.5" TextWrapping="Wrap" LineHeight="18"/>
                  </Grid>
                </Border>
                <TextBlock Text="Dia" Style="{StaticResource Rotulo}" Margin="0,14,0,8"/>
                <WrapPanel x:Name="SemanalDias"/>
                <TextBlock Text="Horário" Style="{StaticResource Rotulo}" Margin="0,12,0,8"/>
                <WrapPanel x:Name="SemanalHoras"/>
                <TextBlock x:Name="SemanalUltima" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,12,0,0"/>
              </StackPanel>
            </Border>
            <WrapPanel x:Name="ManutPanel" Margin="0,0,-14,0"/>
          </StackPanel>

          <!-- ========== INSTALAR ========== -->
          <!-- ========== DRIVERS ========== -->
          <StackPanel x:Name="PagIA" Visibility="Collapsed">
            <TextBlock Text="Assistente" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Pergunte sobre o seu PC. O assistente roda aqui dentro, sem internet e sem custo, e responde com as peças, os testes e o Raio-X deste computador." Style="{StaticResource Sub}"/>
            <Border x:Name="IaChaveCard" Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Ligar a Cloud IA" Style="{StaticResource Secao}"/>
                <TextBlock Text="A conversa usa a inteligência artificial do Claude, da Anthropic, que cobra por uso (centavos por pergunta). Crie uma chave em console.anthropic.com > API Keys, cole aqui e pronto. A chave fica guardada protegida pelo Windows, só nesta conta." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <DockPanel>
                  <Button x:Name="BtnIaSite" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Criar chave" Margin="10,0,0,0"/>
                  <Button x:Name="BtnIaChave" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Salvar chave" Margin="10,0,0,0"/>
                  <PasswordBox x:Name="TxtIaChave" Height="38" Padding="10,8" Background="#101217" Foreground="#ECEEF2" BorderBrush="#2E333D" CaretBrush="#D9A441" VerticalContentAlignment="Center"/>
                </DockPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}" Padding="22,20">
              <StackPanel>
                <StackPanel x:Name="IaConversa"/>
                <WrapPanel x:Name="IaSugestoes" Margin="0,4,0,14"/>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <TextBox x:Name="TxtIaPergunta" AcceptsReturn="False" TextWrapping="Wrap" MaxHeight="120" VerticalScrollBarVisibility="Auto" Padding="14,11"/>
                  <TextBlock x:Name="IaDica" Text="Escreva sua pergunta e aperte Enter..." Foreground="#6E7684" Margin="16,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  <Button x:Name="BtnIaEnviar" Grid.Column="1" Style="{StaticResource BtnOuro}" Content="Perguntar" Margin="10,0,0,0"/>
                </Grid>
                <DockPanel Margin="0,10,0,0">
                  <Button x:Name="BtnIaLimpar" DockPanel.Dock="Right" Style="{StaticResource BtnLink}" Content="Nova conversa"/>
                  <TextBlock x:Name="TxtIaStatus" Text="" Foreground="#6E7684" FontSize="11.5" VerticalAlignment="Center"/>
                </DockPanel>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagRaioX" Visibility="Collapsed">
            <TextBlock Text="Raio-X do PC" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mede o computador por uns 30 segundos e mostra o que está deixando ele lento, do mais grave para o menos grave. Onde for seguro, dá para corrigir com um clique." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <Grid Width="88" Height="88" VerticalAlignment="Center" Margin="0,0,8,0">
                    <Ellipse x:Name="RxAnel" Width="64" Height="64" Stroke="{DynamicResource Ouro}" StrokeThickness="2" Opacity="0" RenderTransformOrigin="0.5,0.5">
                      <Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform>
                    </Ellipse>
                    <Border Width="64" Height="64" CornerRadius="32" Background="#2E2716">
                      <Border.Clip><EllipseGeometry Center="32,32" RadiusX="32" RadiusY="32"/></Border.Clip>
                      <Grid>
                        <TextBlock x:Name="RxIcone" Text="&#xE7F4;" FontFamily="{StaticResource Icones}" FontSize="28" Foreground="#E5B256" HorizontalAlignment="Center" VerticalAlignment="Center" Opacity="0"/>
                        <Rectangle x:Name="RxLaser" Height="3" VerticalAlignment="Top" Opacity="0">
                          <Rectangle.Fill><SolidColorBrush Color="#E5B256"/></Rectangle.Fill>
                          <Rectangle.OpacityMask>
                            <LinearGradientBrush StartPoint="0,0.5" EndPoint="1,0.5">
                              <GradientStop Color="#00000000" Offset="0"/><GradientStop Color="#FF000000" Offset="0.5"/><GradientStop Color="#00000000" Offset="1"/>
                            </LinearGradientBrush>
                          </Rectangle.OpacityMask>
                          <Rectangle.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Color="#E5B256" Opacity="1"/></Rectangle.Effect>
                          <Rectangle.RenderTransform><TranslateTransform/></Rectangle.RenderTransform>
                        </Rectangle>
                        <TextBlock x:Name="RxNota" Text="?" FontSize="24" FontWeight="Bold" Foreground="#E5B256" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Grid>
                    </Border>
                  </Grid>
                  <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                    <TextBlock x:Name="RxTitulo" Text="Pronto para examinar o seu PC" FontSize="16" FontWeight="SemiBold" Margin="0,3,0,0"/>
                    <TextBlock x:Name="RxResumo" Text="Deixe os programas que você usa abertos, como no dia a dia, para a medição ser real." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                    <Button x:Name="BtnRxRelatorio" Style="{StaticResource Btn}" Margin="0,0,8,0" ToolTip="Gera um arquivo de texto na Área de Trabalho com tudo o que o suporte precisa ver.">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9F9;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/><TextBlock Text="Relatório"/></StackPanel>
                    </Button>
                    <Button x:Name="BtnRxPowerShell" Style="{StaticResource Btn}" Margin="0,0,8,0" ToolTip="Abre o PowerShell como administrador, para quando o suporte pedir um comando.">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE756;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/><TextBlock Text="PowerShell"/></StackPanel>
                    </Button>
                    <Button x:Name="BtnRaioX" Style="{StaticResource BtnOuro}" Content="Fazer o Raio-X"/>
                  </StackPanel>
                </Grid>
                <Grid x:Name="RxBarraLinha" Visibility="Collapsed" Margin="82,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RxBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RxFase" Grid.Column="1" Text="" Width="210" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center"/>
                </Grid>
              </StackPanel>
            </Border>
            <StackPanel x:Name="RxLista"/>
            <Border Style="{StaticResource Card}" Margin="0,4,0,0">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnEnergia" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Analisar energia" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Energia e carregador" Style="{StaticResource Secao}"/>
                    <TextBlock Text="O notebook fica trocando entre tomada e bateria? Aqui dá para ver se é mau contato no cabo ou na entrada, o carregador se desligando por calor ou excesso de carga, ou a bateria gasta. Usa o histórico que o próprio Windows guarda dos últimos 7 dias." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <TextBlock x:Name="TxtEnergiaStatus" Text="" Foreground="#8B93A1" FontSize="12" Margin="0,12,0,0" Visibility="Collapsed"/>
                <UniformGrid x:Name="EnergiaGrade" Columns="4" Margin="0,14,0,0" Visibility="Collapsed"/>
                <StackPanel x:Name="EnergiaLista" Margin="0,6,0,0"/>
                <Border x:Name="EnergiaVeredito" CornerRadius="10" Padding="16,14" Margin="0,10,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtEnergiaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" LineHeight="20"/>
                </Border>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagDrivers" Visibility="Collapsed">
            <TextBlock Text="Drivers" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Confere os drivers do seu PC e instala as atualizações oficiais pelo Windows Update: o mesmo canal que a Microsoft e os fabricantes (Intel, Realtek, AMD, NVIDIA...) usam. Nada de site desconhecido. Antes de instalar, cria um ponto de restauração." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                <Border Width="44" Height="44" CornerRadius="22" Background="{StaticResource Ouro}" VerticalAlignment="Top" Margin="0,0,16,0">
                  <TextBlock x:Name="DrvIaIcone" Text="&#xE964;" FontFamily="{StaticResource Icones}" FontSize="19" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
                    <TextBlock.RenderTransform><RotateTransform Angle="0"/></TextBlock.RenderTransform>
                  </TextBlock>
                </Border>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="TxtDrvIa" Text="Lendo os drivers do seu PC..." FontSize="13.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                </StackPanel>
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                  <Button x:Name="BtnDrvBuscar" Style="{StaticResource Btn}" Content="Procurar atualizações"/>
                  <Button x:Name="BtnDrvInstalar" Style="{StaticResource BtnOuro}" Content="Atualizar todos" Margin="0" Visibility="Collapsed"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border x:Name="DrvAtualCard" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Atualizações oficiais disponíveis" Style="{StaticResource Secao}" Margin="0,0,0,10"/>
                <StackPanel x:Name="DrvAtualizacoes"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <CheckBox x:Name="ChkDrvSemanal" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock Text="Atualizar drivers sozinho toda semana" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Junto com a revisão semanal (com o PC parado), procura atualizações oficiais de drivers e instala, com um ponto de restauração antes. Se algum driver der problema, dá para voltar." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  <TextBlock x:Name="TxtDrvUltima" Text="" Foreground="#6E7684" FontSize="12" Margin="0,6,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,10">
                  <Button x:Name="BtnDrvGerenciador" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Gerenciador de Dispositivos" Margin="0"/>
                  <TextBlock Text="Saúde dos dispositivos" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="DrvSaude"><TextBlock Text="Conferindo..." Foreground="#8B93A1" FontSize="12.5"/></StackPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel Margin="0,0,0,10">
                  <Button x:Name="BtnDrvSite" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Site do fabricante" Margin="0" Visibility="Collapsed"/>
                  <TextBlock Text="Seus drivers principais" Style="{StaticResource Secao}" VerticalAlignment="Center"/>
                </DockPanel>
                <StackPanel x:Name="DrvLista"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagReparo" Visibility="Collapsed">
            <TextBlock Text="Reparo do Windows" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Jogo ou programa reclamando que falta um arquivo? Tudo aqui vem direto da Microsoft, pelo instalador oficial do Windows. Nunca baixe DLL avulsa de site: é um jeito comum de pegar vírus." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Falta um arquivo .dll?" Style="{StaticResource Secao}"/>
                <TextBlock Text="Digite o nome que apareceu no erro. O Cloud Boost descobre de qual pacote oficial ele faz parte e instala." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <DockPanel>
                  <Button x:Name="BtnDll" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Resolver" Margin="10,0,0,0"/>
                  <TextBox x:Name="TxtDll" Padding="12,8,12,8" FontSize="13.5" VerticalContentAlignment="Center" ToolTip="Exemplos: MSVCP140.dll, VCRUNTIME140_1.dll, d3dx9_43.dll, XINPUT1_3.dll, MSVCR100.dll"/>
                </DockPanel>
                <TextBlock x:Name="TxtDllRes" Text="" FontSize="13" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRepTudo" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Instalar tudo que falta" VerticalAlignment="Center" Margin="16,0,0,0" Visibility="Collapsed"/>
                  <StackPanel>
                    <TextBlock Text="Pacotes que jogos e programas precisam" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtRepResumo" Text="Conferindo o que está instalado..." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RepBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RepBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RepFase" Grid.Column="1" Text="" MinWidth="220" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <StackPanel x:Name="RepLista" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnRepManut" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Abrir a Manutenção" VerticalAlignment="Center" Margin="16,0,0,0"/>
                <StackPanel>
                  <TextBlock Text="Arquivos do próprio Windows corrompidos" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Se o erro é de um arquivo do Windows (e não de um jogo ou programa), o reparo oficial confere todos e baixa os originais da Microsoft. Fica na Manutenção: Reparar o Windows (DISM e SFC)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagInstalar" Visibility="Collapsed">
            <TextBlock Text="Instalar programas" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Clique nos programas para marcar e instale tudo de uma vez, direto pelos instaladores oficiais. Os que você já tem aparecem como instalados." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnInstEss" Style="{StaticResource Btn}" Content="Marcar essenciais"/>
                    <Button x:Name="BtnInstNenhum" Style="{StaticResource Btn}" Content="Limpar seleção"/>
                    <Button x:Name="BtnInstSel" Style="{StaticResource BtnOuro}" Content="Instalar selecionados" Margin="0"/>
                  </StackPanel>
                  <Grid Width="280" HorizontalAlignment="Left">
                    <TextBox x:Name="TxtBusca" Padding="34,8,10,8"/>
                    <TextBlock Text="&#xE721;" FontFamily="{StaticResource Icones}" Foreground="#6E7684" Margin="12,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                    <TextBlock x:Name="BuscaDica" Text="Procurar programa..." Foreground="#6E7684" Margin="36,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
                  </Grid>
                </DockPanel>
                <Border x:Name="InstProgresso" Visibility="Collapsed" Margin="0,16,0,0" Padding="16,14" CornerRadius="12" Background="#1E1B14" BorderBrush="#4A4232" BorderThickness="1">
                  <StackPanel>
                    <DockPanel>
                      <TextBlock x:Name="TxtInstConta" DockPanel.Dock="Right" Text="" Foreground="#E5B256" FontWeight="SemiBold"/>
                      <TextBlock x:Name="TxtInstAtual" Text="" FontWeight="SemiBold"/>
                    </DockPanel>
                    <ProgressBar x:Name="BarInst" Style="{StaticResource Barra}" Margin="0,10,0,0" Maximum="100"/>
                  </StackPanel>
                </Border>
                <TextBlock x:Name="TxtWinget" Text="" Foreground="#F0616D" FontSize="12.5" TextWrapping="Wrap" Margin="0,10,0,0"/>
                <StackPanel x:Name="CatalogoPanel"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnInstUpgrade" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Atualizar tudo" Margin="0" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock Text="Atualizar todos os programas" Style="{StaticResource Secao}"/>
                  <TextBlock Text="Procura versões novas de tudo o que está instalado e atualiza em segundo plano." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
          </StackPanel>

          <!-- ========== REDE ========== -->
          <StackPanel x:Name="PagRede" Visibility="Collapsed">
            <TextBlock Text="Rede e ping" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Descubra se o problema é a internet, o Wi-Fi ou o PC." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                    <Button x:Name="BtnAcelerar" Style="{StaticResource Btn}" Content="Verificar" Margin="0,0,8,0"/>
                    <Button x:Name="BtnOtimRede" Style="{StaticResource BtnOuro}" Content="Otimizar conexão"/>
                  </StackPanel>
                  <StackPanel>
                    <TextBlock Text="Acelerar a internet" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Nenhum programa aumenta a velocidade do seu plano. O que dá para fazer é tirar o que segura a internet aqui dentro: VPN, Wi-Fi fraco, algo baixando por trás e ajustes do Windows. Diga a velocidade do seu plano para comparar." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
                  <TextBlock Text="Meu plano:" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                  <TextBox x:Name="TxtPlano" Width="90" ToolTip="Velocidade de download do plano contratado, em Mbps (está no contrato ou no app da operadora)."/>
                  <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="8,0,0,0"/>
                </StackPanel>
                <DockPanel x:Name="OtimRedeLinha" Margin="0,12,0,0" Visibility="Collapsed">
                  <Button x:Name="BtnDesfazerRede" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Desfazer" VerticalAlignment="Top" Margin="16,0,0,0"/>
                  <TextBlock x:Name="TxtOtimRede" Text="" FontSize="13" TextWrapping="Wrap" LineHeight="20"/>
                </DockPanel>
                <TextBlock x:Name="TxtAcelStatus" Text="" Foreground="#8B93A1" FontSize="12" Margin="0,12,0,0" Visibility="Collapsed"/>
                <StackPanel x:Name="AcelLista" Margin="0,8,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRedeDiag" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Diagnosticar a conexão" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Diagnóstico completo" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtRedeDiag" Text="Testa por partes, do PC até a internet: sinal do Wi-Fi, roteador, internet, DNS e VPN. Assim dá para saber onde está o problema. Leva uns 20 segundos." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RedeDiagBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RedeDiagBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RedeDiagFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <UniformGrid x:Name="RedeDiagGrade" Columns="4" Margin="0,14,0,0" Visibility="Collapsed"/>
                <Border x:Name="RedeDiagVeredito" CornerRadius="10" Padding="14,12" Margin="0,4,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtRedeVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnPing" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Iniciar teste" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Perda de pacotes" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Manda pacotes pequenos no ritmo de um jogo online (15 por segundo, durante 10 segundos) e mede quantos se perdem, quantos chegam atrasados, o ping e a variação. Perda acima de 1% já causa travadas em jogo e em chamada." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <StackPanel Orientation="Horizontal" Margin="0,14,0,0">
                  <TextBlock Text="Destino" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                  <TextBox x:Name="TxtPingHost" Text="1.1.1.1" Width="240" ToolTip="Pode ser um IP ou um endereço, como o servidor do seu jogo. 1.1.1.1 é a Cloudflare."/>
                </StackPanel>
                <Grid x:Name="PerdaBarraLinha" Visibility="Collapsed" Margin="0,16,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="PerdaBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="PerdaFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <UniformGrid x:Name="PerdaGrade" Columns="4" Margin="0,16,0,0" Visibility="Collapsed"/>
                <Border x:Name="PerdaGrafBorda" Visibility="Collapsed" Height="74" CornerRadius="10" Background="#0B0C0F" Padding="10,8" Margin="0,2,0,0">
                  <UniformGrid x:Name="PerdaGraf" Rows="1"/>
                </Border>
                <TextBlock x:Name="PerdaLegenda" Visibility="Collapsed" Text="Cada barra é um pacote, na ordem em que saiu: azul chegou, amarelo chegou atrasado, vermelho se perdeu." FontSize="11.5" Foreground="#7D8594" HorizontalAlignment="Center" Margin="0,8,0,0"/>
                <Border x:Name="PerdaVeredito" CornerRadius="10" Padding="14,12" Margin="0,12,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtPerdaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
                <Rectangle Height="1" Fill="#23272F" Margin="0,20,0,18"/>
                <DockPanel>
                  <Button x:Name="BtnRota" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Analisar o caminho" VerticalAlignment="Center" Margin="16,0,0,0"/>
                  <StackPanel>
                    <TextBlock Text="Onde está a perda?" Style="{StaticResource Secao}" FontSize="15"/>
                    <TextBlock Text="Descobre cada roteador entre você e o destino e testa todos ao mesmo tempo (uns 30 segundos). Perda que começa num salto e continua até o fim é real. Perda só num salto do meio é aquele roteador ignorando o teste, e não afeta você." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="RotaBarraLinha" Visibility="Collapsed" Margin="0,16,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="RotaBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="RotaFase" Grid.Column="1" Text="" MinWidth="200" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
                <StackPanel x:Name="RotaLista" Margin="0,12,0,0"/>
                <Border x:Name="RotaVeredito" CornerRadius="10" Padding="14,12" Margin="0,8,0,0" Background="#20242B" Visibility="Collapsed">
                  <TextBlock x:Name="TxtRotaVeredito" Text="" FontSize="13.5" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="DNS" Style="{StaticResource Secao}"/>
                <TextBlock x:Name="TxtDnsAtual" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,4,0,12" TextWrapping="Wrap"/>
                <WrapPanel>
                  <Button x:Name="BtnDnsCf" Style="{StaticResource Btn}" Content="Usar Cloudflare (1.1.1.1)"/>
                  <Button x:Name="BtnDnsGoogle" Style="{StaticResource Btn}" Content="Usar Google (8.8.8.8)"/>
                  <Button x:Name="BtnDnsAuto" Style="{StaticResource Btn}" Content="Voltar ao automático"/>
                  <Button x:Name="BtnDnsFlush" Style="{StaticResource Btn}" Content="Limpar cache de DNS"/>
                </WrapPanel>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== PERFIS ========== -->
          <StackPanel x:Name="PagPerfis" Visibility="Collapsed">
            <TextBlock Text="Meu perfil" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Seu nível, suas conquistas, a aparência do app e os perfis de otimização." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="0" ClipToBounds="True">
              <Grid>
                <Grid.RowDefinitions>
                  <RowDefinition Height="118"/>
                  <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Border CornerRadius="16,16,0,0" Background="{DynamicResource BannerPerfil}"/>
                <Grid Grid.Row="1" Margin="28,-58,28,24">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <Grid Width="116" Height="116" VerticalAlignment="Top">
                    <Ellipse Fill="#16191E"/>
                    <Ellipse x:Name="PerfAvatar" Margin="5" Fill="{StaticResource Ouro}"/>
                    <TextBlock x:Name="PerfIniciais" Text="M" FontSize="44" FontWeight="Bold" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Grid>
                  <StackPanel Grid.Column="1" Margin="22,64,0,0">
                    <TextBlock x:Name="PerfNome" Text="" FontSize="26" FontWeight="Bold"/>
                    <StackPanel Orientation="Horizontal" Margin="0,6,0,0">
                      <Border CornerRadius="8" Padding="10,3" Background="#2E2716">
                        <TextBlock x:Name="PerfNivel" Text="Nível 1" FontWeight="Bold" Foreground="#E5B256" FontSize="12.5"/>
                      </Border>
                      <TextBlock x:Name="PerfDesde" Text="" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="12,0,0,0"/>
                    </StackPanel>
                    <ProgressBar x:Name="PerfXp" Style="{StaticResource Barra}" Width="320" HorizontalAlignment="Left" Margin="0,12,0,0" Maximum="100"/>
                    <TextBlock x:Name="PerfXpTexto" Text="" Foreground="#6E7684" FontSize="11.5" Margin="0,5,0,0"/>
                    <WrapPanel x:Name="PerfBadges" Margin="0,14,0,0"/>
                  </StackPanel>
                  <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top" Margin="0,66,0,0">
                    <Button x:Name="BtnPerfFoto" Style="{StaticResource Btn}" Content="Trocar foto"/>
                    <Button x:Name="BtnPerfNome" Style="{StaticResource Btn}" Content="Editar nome" Margin="0"/>
                  </StackPanel>
                </Grid>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Aparência" Style="{StaticResource Secao}"/>
                <TextBlock Text="Escolha o tema e a cor do app. Troca na hora." Foreground="#8B93A1" FontSize="12.5" Margin="0,4,0,14"/>
                <TextBlock Text="Tema" Style="{StaticResource Rotulo}" Margin="0,0,0,8" Visibility="Collapsed"/>
                <WrapPanel Margin="0,0,0,16" Visibility="Collapsed">
                  <RadioButton x:Name="TemaEscuro" Style="{StaticResource Pilula}" GroupName="Tema" Content="Escuro" Tag="escuro"/>
                  <RadioButton x:Name="TemaClaro" Style="{StaticResource Pilula}" GroupName="Tema" Content="Claro" Tag="claro"/>
                </WrapPanel>
                <DockPanel Margin="0,0,0,16">
                  <CheckBox x:Name="ChkCorModo" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Cor acompanha o modo" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Economia verde, Equilíbrio azul Cloud, Desempenho amarelo, Turbo vermelho e Gamer RGB." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <TextBlock Text="Cor fixa (quando a cor não acompanha o modo)" Style="{StaticResource Rotulo}" Margin="0,0,0,8"/>
                <WrapPanel>
                  <RadioButton x:Name="CorCloud" Style="{StaticResource Amostra}" Tag="#2F8CFE" ToolTip="Cloud (padrão)"/>
                  <RadioButton x:Name="CorOuro" Style="{StaticResource Amostra}" Tag="#D9A442" ToolTip="Ouro"/>
                  <RadioButton x:Name="CorCiano" Style="{StaticResource Amostra}" Tag="#22C3DD" ToolTip="Ciano"/>
                  <RadioButton x:Name="CorEsmeralda" Style="{StaticResource Amostra}" Tag="#2FC97D" ToolTip="Esmeralda"/>
                  <RadioButton x:Name="CorRubi" Style="{StaticResource Amostra}" Tag="#E5485F" ToolTip="Rubi"/>
                  <RadioButton x:Name="CorRoxo" Style="{StaticResource Amostra}" Tag="#9B6BFF" ToolTip="Roxo"/>
                </WrapPanel>
                <TextBlock Text="O Modo Gamer usa sempre o visual RGB próprio." Foreground="#6E7684" FontSize="11.5" Margin="0,12,0,0"/>
                <StackPanel Margin="0,16,0,0">
                  <TextBlock Text="Estilo do app" FontSize="13.5" FontWeight="SemiBold"/>
                  <TextBlock Text="Apple: vidro e cinzas do macOS. Clássico: o visual original do Cloud Boost. Pixel art: fonte pixelada e cores retrô, como videogame antigo." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,10"/>
                  <WrapPanel>
                    <RadioButton x:Name="EstApple" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="apple" Content="Apple (Liquid Glass)"/>
                    <RadioButton x:Name="EstClassico" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="classico" Content="Clássico"/>
                    <RadioButton x:Name="EstPixel" Style="{StaticResource Pilula}" GroupName="Estilo" Tag="pixel" Content="Pixel art"/>
                  </WrapPanel>
                  <WrapPanel x:Name="PaletaPixelLinha" Margin="0,10,0,0" Visibility="Collapsed">
                    <TextBlock Text="Cores do pixel art:" Foreground="#8B93A1" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                    <RadioButton x:Name="PalSweetie" Style="{StaticResource Pilula}" GroupName="PaletaPixel" Tag="sweetie" Content="Sweetie 16"/>
                    <RadioButton x:Name="PalPico" Style="{StaticResource Pilula}" GroupName="PaletaPixel" Tag="pico8" Content="PICO-8"/>
                  </WrapPanel>
                  <TextBlock x:Name="TxtEstiloInfo" Text="" Foreground="#7D8594" FontSize="11.5" TextWrapping="Wrap" Margin="0,8,0,0"/>
                </StackPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkEfeitos" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Animações dos modos" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Plantinhas, ventinho, raios, chamas e brilhos. Aparecem por alguns segundos quando você troca de modo e depois param." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkSugestoes" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Sugestões da Cloud IA no Painel" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Quando fizer sentido (bateria baixa, PC quente, memória cheia, DAW ou jogo aberto), aparece uma sugestão no Painel. Nada muda sem você clicar. Ligar de novo traz de volta as sugestões que você calou." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Margin="0,16,0,0">
                  <CheckBox x:Name="ChkBandeja" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Continuar na bandeja ao fechar" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock Text="Fechando a janela, o Cloud Boost fica perto do relógio cuidando do PC (memória automática, jogos e ganhos) sem pesar. Para sair de vez: botão direito no ícone &gt; Sair." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <TextBlock Text="Atualizações" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <DockPanel>
                <Button x:Name="BtnAtualizar" DockPanel.Dock="Right" Style="{StaticResource Btn}" Content="Procurar atualização" Margin="0" VerticalAlignment="Center"/>
                <StackPanel Margin="0,0,16,0">
                  <TextBlock x:Name="TxtAtuTitulo" Text="Cloud Boost" FontSize="14" FontWeight="SemiBold"/>
                  <TextBlock x:Name="TxtAtuInfo" Text="" Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                </StackPanel>
              </DockPanel>
            </Border>
            <TextBlock Text="Relatório do PC" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <Button x:Name="BtnRelatorio" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Gerar relatório" Margin="0" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Como o Cloud Boost está funcionando neste PC" FontSize="14" FontWeight="SemiBold"/>
                    <TextBlock Text="Salva um arquivo na pasta Downloads com o PC, o que está ligado, os ganhos medidos e os erros, e já copia o texto. É só colar no WhatsApp de quem cuida do app. Não leva nome, senha nem arquivos seus." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel x:Name="LinhaRelAuto" Margin="0,16,0,0">
                  <CheckBox x:Name="ChkRelAuto" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Enviar o relatório sozinho (programa de testes)" FontSize="13.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtRelAuto" Text="Uma vez por dia o mesmo relatório vai direto para a equipe do Cloud Boost, sem você precisar fazer nada." Foreground="#8B93A1" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <TextBlock Text="Perfis de otimização" Style="{StaticResource Rotulo}" Margin="2,10,0,10"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Prontos" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <WrapPanel>
                  <Button x:Name="BtnPerfRec" Style="{StaticResource Btn}" Content="Recomendado (dia a dia)"/>
                  <Button x:Name="BtnPerfMax" Style="{StaticResource Btn}" Content="Desempenho máximo (na tomada)"/>
                  <Button x:Name="BtnPerfOrig" Style="{StaticResource Btn}" Content="Windows original"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Meus perfis" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <WrapPanel Margin="0,0,0,12">
                  <TextBox x:Name="TxtPerfNome" Width="240" Margin="0,0,8,0" ToolTip="Nome do perfil"/>
                  <Button x:Name="BtnPerfSalvar" Style="{StaticResource BtnOuro}" Content="Salvar ajustes atuais"/>
                  <Button x:Name="BtnPerfImport" Style="{StaticResource Btn}" Content="Importar arquivo"/>
                </WrapPanel>
                <StackPanel x:Name="PerfisPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== RESTAURAÇÃO ========== -->
          <StackPanel x:Name="PagRestaurar" Visibility="Collapsed">
            <TextBlock Text="Central de Restauração" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Cada mudança que o app faz fica registrada aqui: como estava antes, como ficou, quando e se deu certo. Dá para desfazer uma por uma ou o conjunto inteiro." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock x:Name="RestResumo" Text="" FontSize="13.5" Foreground="#C9CED8" TextWrapping="Wrap" Margin="0,0,0,14"/>
                <WrapPanel>
                  <Button x:Name="BtnRestUndoAll" Style="{StaticResource BtnOuro}" Content="Desfazer todas as otimizações"/>
                  <Button x:Name="BtnRestPonto" Style="{StaticResource Btn}" Content="Criar ponto de restauração"/>
                  <Button x:Name="BtnRestRstrui" Style="{StaticResource Btn}" Content="Abrir Restauração do Sistema"/>
                  <Button x:Name="BtnRestExportar" Style="{StaticResource Btn}" Content="Exportar o registro"/>
                </WrapPanel>
              </StackPanel>
            </Border>
            <DockPanel Margin="2,6,0,10">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                <RadioButton x:Name="RestFiltroTudo" Style="{StaticResource Pilula}" Content="Tudo" IsChecked="True" GroupName="RestFiltro"/>
                <RadioButton x:Name="RestFiltroVolta" Style="{StaticResource Pilula}" Content="Dá para desfazer" GroupName="RestFiltro"/>
              </StackPanel>
              <TextBlock Text="Alterações registradas" Style="{StaticResource Rotulo}" VerticalAlignment="Center"/>
            </DockPanel>
            <StackPanel x:Name="DiarioPanel"/>
            <Border x:Name="HistAntigoCard" Style="{StaticResource Card}" Visibility="Collapsed">
              <StackPanel>
                <TextBlock Text="Histórico anterior" Style="{StaticResource Secao}" Margin="0,0,0,4"/>
                <TextBlock Text="Ações de antes da Central de Restauração. Para desfazer, use Otimizações ou o botão acima." Foreground="#8B93A1" FontSize="12.5" Margin="0,0,0,12"/>
                <StackPanel x:Name="HistPanel"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagBench" Visibility="Collapsed">
            <TextBlock Text="Benchmark" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Testes reais do processador, da memória e do disco, medidos agora neste PC. Cada resultado guarda as condições do teste e é comparado com a sua referência (o primeiro teste, ou o que você escolher)." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnBenchCpu" Style="{StaticResource Btn}" Content="Só processador"/>
                    <Button x:Name="BtnBenchRam" Style="{StaticResource Btn}" Content="Só memória"/>
                    <Button x:Name="BtnBenchDisco" Style="{StaticResource Btn}" Content="Só disco"/>
                    <Button x:Name="BtnBenchTudo" Style="{StaticResource BtnOuro}" Content="Testar tudo" Margin="0"/>
                  </StackPanel>
                  <StackPanel Margin="0,0,16,0" VerticalAlignment="Center">
                    <TextBlock x:Name="BenchTitulo" Text="Pronto para testar" FontSize="16" FontWeight="SemiBold"/>
                    <TextBlock x:Name="BenchSub" Text="Leva uns 40 segundos. Para comparar de verdade, teste sempre do mesmo jeito: na tomada, no mesmo modo e com os mesmos programas abertos." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,3,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Grid x:Name="BenchBarraLinha" Visibility="Collapsed" Margin="0,14,0,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <ProgressBar x:Name="BenchBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
                  <TextBlock x:Name="BenchFase" Grid.Column="1" Text="" MinWidth="220" TextAlignment="Right" FontSize="12" Foreground="#8B93A1" VerticalAlignment="Center" Margin="12,0,0,0"/>
                </Grid>
              </StackPanel>
            </Border>
            <UniformGrid x:Name="BenchGrade" Columns="3" Margin="0,0,0,0"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Placa de vídeo" Style="{StaticResource Secao}"/>
                <TextBlock Text="A placa de vídeo não tem um teste sintético aqui de propósito: número de teste sintético quase nunca bate com o jogo. O jeito confiável é medir o FPS e o 1% low num jogo real, no mesmo trecho, antes e depois (Jogos &gt; FPS na tela)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Testes anteriores" Style="{StaticResource Secao}" Margin="0,0,0,10"/>
                <StackPanel x:Name="BenchHist"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagHistDes" Visibility="Collapsed">
            <TextBlock Text="Histórico de desempenho" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Processador, memória e temperatura ao longo do tempo, em médias de 5 minutos. Usa a mesma medição do Monitor, sem custo extra: o app só guarda uma leitura a cada 10 segundos enquanto está aberto (inclusive na bandeja) e apaga o que passar de 30 dias." Style="{StaticResource Sub}"/>
            <StackPanel Orientation="Horizontal" Margin="2,0,0,12">
              <RadioButton x:Name="HistP24" Style="{StaticResource Pilula}" Content="24 horas" IsChecked="True" GroupName="HistPer"/>
              <RadioButton x:Name="HistP7" Style="{StaticResource Pilula}" Content="7 dias" GroupName="HistPer"/>
              <RadioButton x:Name="HistP30" Style="{StaticResource Pilula}" Content="30 dias" GroupName="HistPer"/>
            </StackPanel>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <StackPanel Orientation="Horizontal" Margin="0,0,0,12">
                  <Rectangle Width="12" Height="3" Fill="#5AA9F0" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Processador (%)" FontSize="12" Foreground="#C9CED8" Margin="0,0,18,0"/>
                  <Rectangle Width="12" Height="3" Fill="#C08CF0" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Memória (%)" FontSize="12" Foreground="#C9CED8" Margin="0,0,18,0"/>
                  <Rectangle Width="12" Height="3" Fill="#F0B429" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock Text="Temperatura (°C)" FontSize="12" Foreground="#C9CED8"/>
                </StackPanel>
                <Grid Height="240">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="34"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Grid>
                    <TextBlock Text="100" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Top" HorizontalAlignment="Right" Margin="0,-6,6,0"/>
                    <TextBlock Text="50" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Center" HorizontalAlignment="Right" Margin="0,0,6,0"/>
                    <TextBlock Text="0" FontSize="10.5" Foreground="#6E7684" VerticalAlignment="Bottom" HorizontalAlignment="Right" Margin="0,0,6,-6"/>
                  </Grid>
                  <Border Grid.Column="1" BorderBrush="#2A2E36" BorderThickness="0,0,0,1">
                    <Canvas x:Name="HistGrafico" ClipToBounds="True"/>
                  </Border>
                </Grid>
                <Grid Margin="34,6,0,0">
                  <TextBlock x:Name="HistIni" Text="" FontSize="11" Foreground="#6E7684" HorizontalAlignment="Left"/>
                  <TextBlock x:Name="HistFim" Text="agora" FontSize="11" Foreground="#6E7684" HorizontalAlignment="Right"/>
                </Grid>
              </StackPanel>
            </Border>
            <UniformGrid x:Name="HistResumo" Columns="4"/>
          </StackPanel>

          <!-- ========== VELOCIDADE ========== -->
          <StackPanel x:Name="PagVelocidade" Visibility="Collapsed">
            <TextBlock Text="Teste de velocidade" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Mede download, upload, ping e jitter pelos servidores da Cloudflare mais próximos de você." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" Padding="30,26">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="300"/>
                </Grid.ColumnDefinitions>
                <Grid Width="380" Height="320" HorizontalAlignment="Center">
                  <Canvas x:Name="VelCanvas" Width="380" Height="320"/>
                  <Path x:Name="VelTrilho" Stroke="#20242B" StrokeThickness="18" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                  <Path x:Name="VelArco" Stroke="#D9A441" StrokeThickness="18" StrokeStartLineCap="Round" StrokeEndLineCap="Round">
                  </Path>
                  <Canvas Width="380" Height="320" IsHitTestVisible="False">
                    <Polygon x:Name="VelPonteiro" Points="190,184 190,176 300,180" Fill="#ECEEF2" RenderTransformOrigin="0,0">
                      <Polygon.RenderTransform><RotateTransform x:Name="VelGiro" CenterX="190" CenterY="180" Angle="150"/></Polygon.RenderTransform>
                    </Polygon>
                    <Ellipse Canvas.Left="180" Canvas.Top="170" Width="20" Height="20" Fill="#ECEEF2"/>
                  </Canvas>
                  <StackPanel VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,6">
                    <TextBlock x:Name="VelNumero" Text="0" FontSize="50" FontWeight="Bold" FontFamily="Cascadia Mono, Consolas" HorizontalAlignment="Center"/>
                    <TextBlock x:Name="VelFase" Text="Pronto para testar" Style="{StaticResource Rotulo}" HorizontalAlignment="Center" Foreground="#E5B256"/>
                  </StackPanel>
                  <Button x:Name="BtnVelIniciar" Width="112" Height="112" Cursor="Hand" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,40,0,0">
                    <Button.Template>
                      <ControlTemplate TargetType="Button">
                        <Grid>
                          <Ellipse x:Name="pulso" Fill="{DynamicResource Ouro}" RenderTransformOrigin="0.5,0.5" Opacity="0.35">
                            <Ellipse.RenderTransform><ScaleTransform x:Name="ps" ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                          </Ellipse>
                          <Ellipse x:Name="anel" Fill="{DynamicResource Ouro}" RenderTransformOrigin="0.5,0.5">
                            <Ellipse.RenderTransform><ScaleTransform ScaleX="1" ScaleY="1"/></Ellipse.RenderTransform>
                            <Ellipse.Effect><DropShadowEffect BlurRadius="26" ShadowDepth="0" Opacity="0.55" Color="#D9A441"/></Ellipse.Effect>
                          </Ellipse>
                          <StackPanel HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False">
                            <TextBlock Text="&#xE768;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center"/>
                            <TextBlock Text="INICIAR" FontSize="17" FontWeight="Bold" Foreground="#17140E" HorizontalAlignment="Center" Margin="0,4,0,0"/>
                          </StackPanel>
                        </Grid>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="anel" Property="RenderTransform">
                              <Setter.Value><ScaleTransform ScaleX="1.05" ScaleY="1.05"/></Setter.Value>
                            </Setter>
                          </Trigger>
                          <Trigger Property="IsPressed" Value="True">
                            <Setter TargetName="anel" Property="Opacity" Value="0.85"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Button.Template>
                  </Button>
                </Grid>
                <StackPanel Grid.Column="1" VerticalAlignment="Center">
                  <UniformGrid Columns="2">
                    <StackPanel Margin="0,0,0,18">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE896;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,1,6,0"/><TextBlock Text="Download" Style="{StaticResource Rotulo}"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelDown" Text="-" FontSize="30" FontWeight="Bold"/>
                        <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Receber: sites, vídeos e downloads." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0,0,0,18">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE898;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,1,6,0"/><TextBlock Text="Upload" Style="{StaticResource Rotulo}"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelUp" Text="-" FontSize="30" FontWeight="Bold"/>
                        <TextBlock Text="Mbps" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Enviar: lives, chamadas e arquivos para a nuvem." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE916;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,1,6,0"/><TextBlock Text="Ping" Style="{StaticResource Rotulo}"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelPing" Text="-" FontSize="24" FontWeight="Bold"/>
                        <TextBlock Text="ms" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Tempo de resposta. Menor é melhor (jogos)." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                    <StackPanel Margin="0">
                      <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE9D9;" FontFamily="{StaticResource Icones}" FontSize="11" Foreground="#7D8594" Margin="0,1,6,0"/><TextBlock Text="Jitter" Style="{StaticResource Rotulo}"/></StackPanel>
                      <StackPanel Orientation="Horizontal">
                        <TextBlock x:Name="VelJitter" Text="-" FontSize="24" FontWeight="Bold"/>
                        <TextBlock Text="ms" Foreground="#8B93A1" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/>
                      </StackPanel>
                      <TextBlock Text="Quanto o ping oscila. Menor = chamadas sem picotar." Foreground="#6E7684" FontSize="11" TextWrapping="Wrap" Margin="0,0,10,0"/>
                    </StackPanel>
                  </UniformGrid>
                  <Border Height="1" Background="#20242B" Margin="0,22,0,16"/>
                  <TextBlock x:Name="VelIsp" Text="Provedor: -" FontSize="13" TextWrapping="Wrap"/>
                  <TextBlock x:Name="VelLocal" Text="Servidor: -" FontSize="13" Foreground="#8B93A1" Margin="0,4,0,0" TextWrapping="Wrap"/>
                  <TextBlock x:Name="VelVeredito" Text="" FontSize="13" Foreground="#E5B256" Margin="0,12,0,0" TextWrapping="Wrap"/>
                  <WrapPanel x:Name="VelBomPara" Margin="0,10,0,0"/>
                  <Button x:Name="BtnVelDeNovo" Style="{StaticResource Btn}" Content="Testar de novo" HorizontalAlignment="Left" Margin="0,16,0,0" Visibility="Collapsed"/>
                </StackPanel>
              </Grid>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Últimos testes" Style="{StaticResource Secao}" Margin="0,0,0,12"/>
                <StackPanel x:Name="VelHist"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== JOGOS ========== -->
          <StackPanel x:Name="PagInputLag" Visibility="Collapsed">
            <TextBlock Text="Input lag" Style="{StaticResource Titulo}"/>
            <TextBlock Text="O atraso entre você mexer o mouse ou apertar a tecla e a tela mostrar. Cada ajuste aqui pode ser ligado e desligado à vontade: ligue, teste no jogo e compare." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Tela" Style="{StaticResource Secao}"/>
                <DockPanel Margin="0,10,0,0">
                  <Button x:Name="BtnHzMax" DockPanel.Dock="Right" Style="{StaticResource BtnOuro}" Content="Usar o máximo" VerticalAlignment="Center" Margin="16,0,0,0" Visibility="Collapsed"/>
                  <StackPanel>
                    <TextBlock x:Name="TxtHzTitulo" Text="Taxa de atualização da tela" FontSize="14.5" FontWeight="SemiBold"/>
                    <TextBlock x:Name="TxtHz" Text="Lendo a tela..." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
            </Border>
            <StackPanel x:Name="InputLagPainel"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="O que nenhum programa resolve (e pesa mais)" Style="{StaticResource Secao}"/>
                <TextBlock Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,8,0,0" LineHeight="20" Text="• V-Sync ligado no jogo soma bastante atraso: desligue, ou use o modo de baixa latência do jogo.&#x0a;• Mouse a 125 Hz: mouses de jogo vão a 500 ou 1000 Hz, ajustados no programa do fabricante.&#x0a;• Mouse e teclado Bluetooth têm mais atraso que os com fio ou com receptor USB próprio.&#x0a;• Na internet, o atraso de jogo online é o ping: cabo em vez de Wi-Fi e a página Rede e ping."/>
              </StackPanel>
            </Border>
          </StackPanel>

          <StackPanel x:Name="PagJogos" Visibility="Collapsed">
            <TextBlock Text="Jogos" Style="{StaticResource Titulo}"/>
            <TextBlock Text="Sua biblioteca da Steam e da Epic. Cada jogo pode ter o seu perfil (Competitivo, Desempenho, Equilibrado ou do seu jeito): ele é aplicado quando o jogo abre e desfeito quando fecha. O Latency Lab mede cada sessão." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232" Background="#1E1B14">
              <StackPanel>
                <Grid>
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <Border Width="44" Height="44" CornerRadius="22" Background="{StaticResource Ouro}" VerticalAlignment="Top" Margin="0,0,16,0">
                    <TextBlock Text="&#xE90F;" FontFamily="{StaticResource Icones}" FontSize="19" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <StackPanel Grid.Column="1" VerticalAlignment="Center">
                    <TextBlock Text="Jogo não abre? Falta arquivo?" Style="{StaticResource Secao}"/>
                    <TextBlock x:Name="TxtJogoReparo" Text="Erros como &quot;VCRUNTIME140.dll não encontrado&quot;, &quot;d3dx9_43.dll&quot; ou &quot;xinput1_3.dll&quot; são peças do Windows que o jogo espera e não vieram junto. O Cloud Boost procura no registro do Windows quais arquivos faltaram e instala os pacotes oficiais da Microsoft que trazem eles." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                  <Button x:Name="BtnJogoReparo" Grid.Column="2" Style="{StaticResource BtnOuro}" Content="Procurar e corrigir" Margin="16,0,0,0" VerticalAlignment="Center"/>
                </Grid>
                <StackPanel x:Name="JogoReparoLista" Margin="60,10,0,0"/>
              </StackPanel>
            </Border>
            <WrapPanel x:Name="JogosPanel" Margin="0,0,-14,4"/>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <DockPanel>
                  <CheckBox x:Name="ChkFps" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Contador de FPS nos jogos" Style="{StaticResource Secao}"/>
                    <TextBlock Text="FPS, 1% low, processador, vídeo e temperatura no canto da tela. Usa o PresentMon (ferramenta oficial da Intel, baixada uma vez). Funciona em jogos em janela ou tela cheia sem borda." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <Border Height="1" Background="#20242B" Margin="0,14,0,14"/>
                <DockPanel>
                  <CheckBox x:Name="ChkAutoJogo" DockPanel.Dock="Right" Style="{StaticResource Toggle}" VerticalAlignment="Center"/>
                  <StackPanel Margin="0,0,16,0">
                    <TextBlock Text="Otimizar sozinho quando um jogo abrir" Style="{StaticResource Secao}"/>
                    <TextBlock Text="Com o Cloud Boost aberto (mesmo fechado na bandeja), qualquer jogo da lista ganha prioridade alta e memória limpa assim que abre." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <WrapPanel Margin="0,16,0,0">
                  <Button x:Name="BtnJogoAdd" Style="{StaticResource Btn}" Content="Adicionar jogo (.exe)"/>
                  <Button x:Name="BtnFpsTeste" Style="{StaticResource Btn}" Content="Testar o contador"/>
                  <Button x:Name="BtnJogosAtualizar" Style="{StaticResource Btn}" Content="Procurar jogos de novo"/>
                </WrapPanel>
                <Grid Margin="0,12,0,0" Height="58">
                  <Rectangle RadiusX="12" RadiusY="12" Stroke="#3A404C" StrokeThickness="1.5" StrokeDashArray="5,4" Fill="#14161B"/>
                  <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
                    <TextBlock Text="&#xE8B5;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#E5B256" VerticalAlignment="Center" Margin="0,0,10,0"/>
                    <TextBlock Text="Ou arraste o .exe (ou o atalho) do jogo e solte em qualquer lugar desta janela" FontSize="13" Foreground="#AAB1BD" VerticalAlignment="Center"/>
                  </StackPanel>
                </Grid>
                <TextBlock x:Name="TxtFpsStatus" Text="" Foreground="#8B93A1" FontSize="12.5" Margin="0,10,0,0" TextWrapping="Wrap"/>
                <Border Height="1" Background="#20242B" Margin="0,14,0,14"/>
                <TextBlock Text="Posição do contador" Style="{StaticResource Secao}"/>
                <TextBlock Text="Escolha um canto ou arraste com o mouse para onde quiser. Atalhos que funcionam no meio do jogo: Ctrl + Shift + F mostra ou esconde; Ctrl + Shift + F7 move com o mouse (dois cliques fixa); Ctrl + Shift + F8 e F9 deixam mais ou menos transparente; Ctrl + Shift + F10 e F11 diminuem ou aumentam." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" Margin="0,4,0,12"/>
                <WrapPanel>
                  <Button x:Name="BtnOvSE" Style="{StaticResource Btn}" Tag="se" ToolTip="Canto superior esquerdo" Padding="12,9"><TextBlock Text="↖" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvSD" Style="{StaticResource Btn}" Tag="sd" ToolTip="Canto superior direito" Padding="12,9"><TextBlock Text="↗" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvIE" Style="{StaticResource Btn}" Tag="ie" ToolTip="Canto inferior esquerdo" Padding="12,9"><TextBlock Text="↙" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvID" Style="{StaticResource Btn}" Tag="id" ToolTip="Canto inferior direito" Padding="12,9"><TextBlock Text="↘" FontFamily="Segoe UI Symbol" FontSize="15"/></Button>
                  <Button x:Name="BtnOvMover" Style="{StaticResource BtnOuro}">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE7C2;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/><TextBlock x:Name="TxtOvMover" Text="Mover com o mouse"/></StackPanel>
                  </Button>
                  <Button x:Name="BtnOvEsconder" Style="{StaticResource Btn}">
                    <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE711;" FontFamily="{StaticResource Icones}" Margin="0,1,8,0"/><TextBlock Text="Esconder agora"/></StackPanel>
                  </Button>
                </WrapPanel>
              </StackPanel>
            </Border>
            <Border Style="{StaticResource Card}">
              <StackPanel>
                <TextBlock Text="Latency Lab: suas sessões de jogo" Style="{StaticResource Secao}" HorizontalAlignment="Center"/>
                <TextBlock Text="Cada jogo da lista é medido do começo ao fim. 1% low é o FPS nos piores momentos: quanto mais perto do FPS médio, mais liso. Engasgos são quadros que demoraram mais que o dobro do normal (aquela travadinha que dá para sentir)." Foreground="#8B93A1" FontSize="12.5" TextWrapping="Wrap" TextAlignment="Center" Margin="0,4,0,12"/>
                <StackPanel x:Name="LabLista"/>
              </StackPanel>
            </Border>
          </StackPanel>

          <!-- ========== FORMATAÇÃO ========== -->
          <StackPanel x:Name="PagFormatacao" Visibility="Collapsed">
            <TextBlock Text="Formatação guiada" Style="{StaticResource Titulo}"/>
            <TextBlock Text="O passo a passo para formatar do jeito certo, sem perder nada. A Cloud IA olha o seu PC e adapta cada etapa." Style="{StaticResource Sub}"/>
            <Border Style="{StaticResource Card}" BorderBrush="#4A4232">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border Width="42" Height="42" CornerRadius="21" Background="{StaticResource Ouro}" VerticalAlignment="Top">
                  <TextBlock Text="&#xE99A;" FontFamily="{StaticResource Icones}" FontSize="20" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Border>
                <StackPanel Grid.Column="1" Margin="16,0,0,0">
                  <TextBlock Text="Cloud IA" Style="{StaticResource Rotulo}" Foreground="#E5B256"/>
                  <TextBlock x:Name="FormIa" Text="Analisando o seu PC..." FontSize="13.5" TextWrapping="Wrap" Margin="0,4,0,0" LineHeight="20"/>
                </StackPanel>
              </Grid>
            </Border>
            <DockPanel Margin="2,4,0,12">
              <TextBlock x:Name="FormProgresso" DockPanel.Dock="Right" Text="" Foreground="#E5B256" FontWeight="SemiBold"/>
              <TextBlock Text="Etapas" Style="{StaticResource Rotulo}"/>
            </DockPanel>
            <StackPanel x:Name="FormPanel"/>
          </StackPanel>

        </Grid>
      </ScrollViewer>

      <Border x:Name="FaixaRGB" Height="3" VerticalAlignment="Top" Visibility="Collapsed" IsHitTestVisible="False"/>

      <!-- ===== Painel de tarefa em andamento (manutenção, instalação) ===== -->
      <Border x:Name="JobPanel" Grid.Row="1" Visibility="Collapsed" Background="#14161B" BorderBrush="#23272F" BorderThickness="0,1,0,0" Padding="40,14,40,16">
        <StackPanel>
          <DockPanel>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
              <Button x:Name="BtnJobLog" Style="{StaticResource BtnLink}" Content="Mostrar detalhes" Margin="0,0,16,0"/>
              <Button x:Name="BtnJobFechar" Style="{StaticResource BtnLink}" Content="Fechar" Visibility="Collapsed"/>
            </StackPanel>
            <Grid Width="22" Height="22" Margin="0,0,12,0">
              <Path x:Name="JobSpinner" Data="M 11,2 A 9,9 0 1 1 2,11" Stroke="#E5B256" StrokeThickness="2.6" StrokeStartLineCap="Round" StrokeEndLineCap="Round" RenderTransformOrigin="0.5,0.5">
                <Path.RenderTransform>
                  <RotateTransform x:Name="JobGiro" Angle="0"/>
                </Path.RenderTransform>
              </Path>
              <TextBlock x:Name="JobOk" Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="#3DD68C" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <StackPanel VerticalAlignment="Center">
              <TextBlock x:Name="JobTitulo" Text="" FontSize="14" FontWeight="SemiBold"/>
              <TextBlock x:Name="JobLinha" Text="" FontSize="12" Foreground="#8B93A1" TextTrimming="CharacterEllipsis"/>
            </StackPanel>
          </DockPanel>
          <Grid x:Name="JobBarraLinha" Visibility="Collapsed" Margin="34,10,0,0">
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <ProgressBar x:Name="JobBarra" Style="{StaticResource Barra}" Height="6" Maximum="100" VerticalAlignment="Center" Foreground="{DynamicResource Ouro}"/>
            <TextBlock x:Name="JobPct" Grid.Column="1" Text="0%" MinWidth="44" Margin="12,0,0,0" TextAlignment="Right" FontSize="13" FontWeight="SemiBold" Foreground="#ECEEF2" VerticalAlignment="Center"/>
          </Grid>
          <TextBox x:Name="JobLog" Visibility="Collapsed" Height="170" Margin="0,12,0,0" IsReadOnly="True" FontFamily="Cascadia Mono, Consolas" FontSize="12"
                   VerticalScrollBarVisibility="Auto" TextWrapping="NoWrap" Background="#0B0C0F"/>
        </StackPanel>
      </Border>

      <Border Grid.Row="2" Background="#121418" BorderBrush="#1D2026" BorderThickness="0,1,0,0" Padding="40,8">
        <TextBlock x:Name="TxtStatus" Text="Pronto." Foreground="#7D8594" FontSize="12"/>
      </Border>

      <!-- ===== Aviso flutuante (toast) ===== -->
      <Grid x:Name="Toast" Grid.RowSpan="3" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,28,52" MaxWidth="420"
            Visibility="Collapsed" Opacity="0" IsHitTestVisible="False">
        <!-- sombra num fundo separado: o texto fica fora do efeito e continua nítido -->
        <Border CornerRadius="14" Background="#1C2027">
          <Border.Effect>
            <DropShadowEffect BlurRadius="30" ShadowDepth="6" Opacity="0.45" Color="#000000"/>
          </Border.Effect>
        </Border>
        <Border Padding="18,14" CornerRadius="14" Background="#1C2027" BorderBrush="#2E333D" BorderThickness="1">
          <StackPanel Orientation="Horizontal">
            <TextBlock x:Name="ToastIcone" Text="&#xE73E;" FontFamily="{StaticResource Icones}" FontSize="18" Foreground="#3DD68C" VerticalAlignment="Top" Margin="0,1,12,0"/>
            <TextBlock x:Name="ToastTexto" Text="" FontSize="13.5" TextWrapping="Wrap" MaxWidth="340"/>
          </StackPanel>
        </Border>
      </Grid>
    </Grid>

    <!-- ===== Tela do Boost ===== -->
    <Grid x:Name="BoostOverlay" Grid.ColumnSpan="2" Visibility="Collapsed" Background="#D90B0C0F">
      <Grid Width="560" VerticalAlignment="Center" HorizontalAlignment="Center">
      <Border CornerRadius="22" Background="#16191E">
        <Border.Effect>
          <DropShadowEffect BlurRadius="60" ShadowDepth="0" Opacity="0.5" Color="#000000"/>
        </Border.Effect>
      </Border>
      <Border Padding="34,30" CornerRadius="22" Background="#16191E" BorderBrush="#4A4232" BorderThickness="1">
        <StackPanel>
          <StackPanel Orientation="Horizontal">
            <Border Width="46" Height="46" CornerRadius="14" Background="{StaticResource Ouro}">
              <TextBlock Text="&#xE945;" FontFamily="{StaticResource Icones}" FontSize="22" Foreground="#17140E" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel Margin="16,0,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="BoostTitulo" Text="Boost" FontSize="22" FontWeight="Bold"/>
              <TextBlock x:Name="BoostSub" Text="" FontSize="13" Foreground="#8B93A1"/>
            </StackPanel>
          </StackPanel>
          <ProgressBar x:Name="BoostBarra" Style="{StaticResource Barra}" Margin="0,24,0,0" Maximum="100"/>
          <TextBlock x:Name="BoostEtapa" Text="" FontSize="13" Foreground="#C9CED8" Margin="0,10,0,0"/>
          <Grid x:Name="BoostResultado" Visibility="Collapsed" Margin="0,22,0,0">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>
            <StackPanel>
              <TextBlock Text="Antes" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostAntes" Text="0" FontSize="34" FontWeight="Bold" Foreground="#8B93A1"/>
            </StackPanel>
            <StackPanel Grid.Column="1">
              <TextBlock Text="Depois" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostDepois" Text="0" FontSize="34" FontWeight="Bold" Foreground="#3DD68C"/>
            </StackPanel>
            <StackPanel Grid.Column="2">
              <TextBlock Text="Ajustes" Style="{StaticResource Rotulo}"/>
              <TextBlock x:Name="BoostQtd" Text="0" FontSize="34" FontWeight="Bold" Foreground="#E5B256"/>
            </StackPanel>
          </Grid>
          <Border Margin="0,18,0,0" MaxHeight="190" CornerRadius="12" Background="#101216" Padding="14,10">
            <ScrollViewer x:Name="BoostRolagem" VerticalScrollBarVisibility="Auto">
              <StackPanel x:Name="BoostLista"/>
            </ScrollViewer>
          </Border>
          <TextBlock x:Name="BoostNota" Text="" FontSize="12" Foreground="#8B93A1" TextWrapping="Wrap" Margin="0,14,0,0"/>
          <Button x:Name="BtnBoostOk" Style="{StaticResource BtnOuro}" Content="Concluir" HorizontalAlignment="Right" Margin="0,18,0,0" Padding="30,11" Visibility="Collapsed"/>
        </StackPanel>
      </Border>
      </Grid>
    </Grid>
    <Image x:Name="Transicao" Grid.ColumnSpan="2" Visibility="Collapsed" IsHitTestVisible="False" Stretch="Fill" RenderTransformOrigin="0.5,0.5"/>
    <Canvas x:Name="FxTela" Grid.Column="1" IsHitTestVisible="False" ClipToBounds="True"/>
    <Button x:Name="BtnTema" Visibility="Collapsed" Grid.Column="1" Panel.ZIndex="50" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,16,30,0" Width="38" Height="38" Cursor="Hand" ToolTip="Tema claro ou escuro (atalho: T)" Focusable="False">
      <Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template>
      <Border x:Name="TemaPill" CornerRadius="19" Background="#181B21" BorderBrush="#2E333D" BorderThickness="1">
        <Grid>
          <TextBlock x:Name="IcoSol" Text="&#xE706;" FontFamily="{StaticResource Icones}" FontSize="17" Foreground="#F5B83D" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
            <TextBlock.RenderTransform><TransformGroup><ScaleTransform ScaleX="1" ScaleY="1"/><RotateTransform Angle="0"/></TransformGroup></TextBlock.RenderTransform>
          </TextBlock>
          <TextBlock x:Name="IcoLua" Text="&#xE708;" FontFamily="{StaticResource Icones}" FontSize="16" Foreground="#9DB7FE" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5">
            <TextBlock.RenderTransform><TransformGroup><ScaleTransform ScaleX="1" ScaleY="1"/><RotateTransform Angle="0"/></TransformGroup></TextBlock.RenderTransform>
          </TextBlock>
        </Grid>
      </Border>
    </Button>
    <Image x:Name="FxTema" Grid.ColumnSpan="2" Panel.ZIndex="999" IsHitTestVisible="False" Stretch="Fill" Visibility="Collapsed"/>
  </Grid>
</Window>
'@

if ($script:Estilo -eq 'pixel') { $script:XamlTexto = Convert-XamlPixel $script:XamlTexto }
# Grades com espaço entre os cartões: marcadas aqui, no texto, para o ajuste não precisar varrer a janela inteira
$script:GradesAuto = New-Object System.Collections.ArrayList
$script:XamlTexto = [regex]::Replace($script:XamlTexto, '<UniformGrid\b[^>]*>', {
    param($m)
    $t = $m.Value
    $mg = [regex]::Match($t, 'Margin="(-?[\d.]+),(-?[\d.]+),-([\d.]+),(-?[\d.]+)"')
    if (-not $mg.Success) { return $t }
    $nome = [regex]::Match($t, 'x:Name="([^"]+)"').Groups[1].Value
    if (-not $nome) { $nome = 'GradeAuto' + $script:GradesAuto.Count; $t = $t.Replace('<UniformGrid', '<UniformGrid x:Name="' + $nome + '"') }
    [void]$script:GradesAuto.Add(@($nome, [double]$mg.Groups[3].Value))
    return $t.Replace($mg.Value, ('Margin="{0},{1},0,{2}"' -f $mg.Groups[1].Value, $mg.Groups[2].Value, $mg.Groups[4].Value)) + ''
})
[xml]$script:Xaml = $script:XamlTexto
Add-Etapa 'antes_tela'
$script:W = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $script:Xaml))
Add-Etapa 'tela_montada'
$script:UI = @{}
$script:Xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.Attributes | Where-Object { $_.LocalName -eq 'Name' } | Select-Object -First 1
    if ($n) { $o = $script:W.FindName($n.Value); if ($o) { $script:UI[$n.Value] = $o } }
}
Add-Etapa '04_xaml'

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
function Avisar([string]$Texto, [string]$Titulo = 'Cloud Boost', [string]$Tipo = 'info') {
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
Add-Etapa '04b_dialogos'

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
    $tb.Text = $Texto; $tb.FontSize = $Tam; $tb.FontWeight = $Peso
    $tb.Foreground = Brush $Cor; $tb.TextWrapping = 'Wrap'
    return $tb
}
function New-Icone([int]$Codigo, [double]$Tam = 16, [string]$Cor = '#ECEEF2') {
    $tb = New-Tb ([string][char]$Codigo) $Tam 'Normal' $Cor
    $tb.FontFamily = $script:W.FindResource('Icones')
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
    NavManut = 'PagManut'; NavInstalar = 'PagInstalar'; NavReparo = 'PagReparo'; NavRede = 'PagRede'; NavPerfis = 'PagPerfis'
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
        'PagRede'       { Load-Dns }
        'PagPerfis'     { Load-PerfilCabecalho; Load-Perfis; try { Update-TextoAtualizacao } catch {} }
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
Add-Etapa '05_ui_base'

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
Add-Etapa '05b_fx'

# ================================================================
#  PÁGINAS: Meu PC, Otimizações, Inicialização, Debloat, Prioridade
# ================================================================

# ---------------- MEU PC E CHECK-UP ----------------
$script:WorkPC = {
    $r = @{ Secoes = @(); Check = @() }
    function Add-Check($s, $t, $d) { $script:chk += , @{ S = $s; T = $t; D = $d } }
    $script:chk = @()
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $cs   = Get-CimInstance Win32_ComputerSystem
    $os   = Get-CimInstance Win32_OperatingSystem
    $bb   = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
    $bios = Get-CimInstance Win32_BIOS | Select-Object -First 1
    $mem  = @(Get-CimInstance Win32_PhysicalMemory)
    $gpus = @(Get-CimInstance Win32_VideoController)
    $cv   = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $fabLimpo = ([string]$cs.Manufacturer) -replace '(?i)ASUSTeK COMPUTER INC\.?', 'ASUS' -replace '(?i)Hewlett-Packard|HP Inc\.?', 'HP' -replace '(?i)Dell Inc\.?', 'Dell' -replace '(?i)^LENOVO$', 'Lenovo' -replace '(?i)Micro-Star International Co\., Ltd\.?', 'MSI' -replace '(?i)SAMSUNG ELECTRONICS CO\., LTD\.?', 'Samsung' -replace '(?i)Acer Inc\.?', 'Acer'
    $modLimpo = ([string]$cs.Model) -replace '(?i)_?ASUSLaptop', ' ' -replace '_', ' ' -replace '\s+', ' '
    $vistos = New-Object System.Collections.ArrayList
    foreach ($pt in $modLimpo.Trim().Split(' ')) { if ($pt -and -not $vistos.Contains($pt)) { [void]$vistos.Add($pt) } }
    $modLimpo = ($vistos -join ' ')
    $nomePc = ("{0} {1}" -f $fabLimpo, $modLimpo).Trim()
    $fabPlaca = ([string]$bb.Manufacturer) -replace '(?i)ASUSTeK COMPUTER INC\.?', 'ASUS' -replace '(?i)Hewlett-Packard|HP Inc\.?', 'HP' -replace '(?i)Dell Inc\.?', 'Dell' -replace '(?i)^LENOVO$', 'Lenovo' -replace '(?i)Micro-Star International Co\., Ltd\.?', 'MSI'

    $r.Secoes += , @{ T = 'Sistema'; I = @(
        , @('Computador', $nomePc)
        , @('Windows', ("{0} ({1}, build {2}.{3})" -f $os.Caption, $cv.DisplayVersion, $os.BuildNumber, $cv.UBR))
        , @('Placa-mãe', ("{0} {1}" -f $fabPlaca, $bb.Product))
        , @('BIOS', ("{0} - {1}" -f $bios.Manufacturer, $bios.SMBIOSBIOSVersion))
        , @('Ligado desde', $os.LastBootUpTime.ToString('dd/MM/yyyy HH:mm'))) }

    $r.Secoes += , @{ T = 'Processador'; I = @(
        , @('Modelo', $cpu.Name.Trim())
        , @('Núcleos / threads', ("{0} núcleos, {1} threads" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors))
        , @('Frequência base', ("{0:N2} GHz" -f ($cpu.MaxClockSpeed / 1000)))) }

    $totalRam = [double]$cs.TotalPhysicalMemory
    $memItens = @(, @('Total', ("{0:N1} GB" -f ($totalRam / 1GB))))
    foreach ($m in $mem) {
        $memItens += , @(("Pente {0}" -f $m.DeviceLocator), ("{0:N0} GB  {1} MHz  {2} {3}" -f ($m.Capacity / 1GB), $m.ConfiguredClockSpeed, $m.Manufacturer, ([string]$m.PartNumber).Trim()))
    }
    $r.Secoes += , @{ T = 'Memória RAM'; I = $memItens }

    $gItens = @()
    foreach ($g in $gpus) {
        $dt = ''; try { $dt = $g.DriverDate.ToString('dd/MM/yyyy') } catch {}
        $gItens += , @($g.Name, ("Driver {0} ({1})  {2}x{3}" -f $g.DriverVersion, $dt, $g.CurrentHorizontalResolution, $g.CurrentVerticalResolution))
    }
    $r.Secoes += , @{ T = 'Vídeo'; I = $gItens }

    $dItens = @()
    $discos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    foreach ($d in $discos) {
        $dItens += , @($d.FriendlyName, ("{0}  {1:N0} GB  {2}  Saúde: {3}" -f $d.MediaType, ($d.Size / 1GB), $d.BusType, $d.HealthStatus))
    }
    foreach ($v in @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })) {
        $dItens += , @(("Unidade {0}:" -f $v.DriveLetter), ("{0:N0} GB livres de {1:N0} GB" -f ($v.SizeRemaining / 1GB), ($v.Size / 1GB)))
    }
    $r.Secoes += , @{ T = 'Armazenamento'; I = $dItens }

    # ---- Check-up ----
    if ($mem.Count -ge 2) {
        $tams = @($mem | ForEach-Object { [math]::Round($_.Capacity / 1GB) } | Select-Object -Unique)
        if ($tams.Count -eq 1) { Add-Check 'ok' 'Dual channel ativo' ("{0} pentes iguais trabalhando em paralelo." -f $mem.Count) }
        else { Add-Check 'info' 'Dual channel parcial' ("Pentes de tamanhos diferentes ({0} GB). A parte igual roda em dual channel e o resto em single. É normal em notebook com memória soldada." -f (($mem | ForEach-Object { [math]::Round($_.Capacity / 1GB) }) -join ' + ')) }
    } elseif ($mem.Count -eq 1) {
        Add-Check 'aviso' 'Single channel (1 pente só)' 'Um segundo pente igual dobra a velocidade da memória. Em vídeo integrado o ganho em jogos chega a 20-30%.'
    }
    $notebook = $false
    try {
        $enc = Get-CimInstance Win32_SystemEnclosure | Select-Object -First 1
        foreach ($t in @($enc.ChassisTypes)) { if (@(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32) -contains [int]$t) { $notebook = $true } }
    } catch {}
    if (-not $notebook -and @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue).Count -gt 0) { $notebook = $true }
    $r.Notebook = $notebook
    $m0 = $mem | Select-Object -First 1
    $memLenta = ($m0 -and $m0.Speed -and $m0.ConfiguredClockSpeed -and ($m0.ConfiguredClockSpeed -lt $m0.Speed))
    $r.MemLenta = $memLenta
    if ($memLenta -and $notebook) {
        Add-Check 'info' ('Memória a ' + $m0.ConfiguredClockSpeed + ' MHz') ("Os pentes suportam {1} MHz, mas no notebook quem manda é a placa e o pente mais lento (geralmente o soldado). Não dá para mudar na BIOS: é o máximo deste modelo." -f $m0.ConfiguredClockSpeed, $m0.Speed)
    } elseif ($memLenta) {
        Add-Check 'aviso' 'Memória abaixo da velocidade nominal' ("Rodando a {0} MHz, mas suporta {1} MHz. Ative o XMP/EXPO na BIOS para liberar." -f $m0.ConfiguredClockSpeed, $m0.Speed)
    } elseif ($m0) { Add-Check 'ok' 'Memória na velocidade certa' ("{0} MHz." -f $m0.ConfiguredClockSpeed) }
    if ($totalRam -lt 7.5GB) { Add-Check 'aviso' 'Pouca memória RAM' 'Menos de 8 GB: abrir navegador com muitas abas e programas pesados ao mesmo tempo vai travar.' }

    $letra = $env:SystemDrive.Substring(0, 1)
    $vol = Get-Volume -DriveLetter $letra -ErrorAction SilentlyContinue
    if ($vol -and $vol.Size -gt 0) {
        $livre = 100 * $vol.SizeRemaining / $vol.Size
        if ($livre -lt 10) { Add-Check 'ruim' 'Disco do Windows quase cheio' ("Só {0:N0}% livre. Abaixo de 10% o Windows fica lento e as atualizações falham. Use a Limpeza." -f $livre) }
        elseif ($livre -lt 20) { Add-Check 'aviso' 'Pouco espaço no disco do Windows' ("{0:N0}% livre. O ideal é manter pelo menos 20%." -f $livre) }
        else { Add-Check 'ok' 'Espaço em disco' ("{0:N0}% livre no {1}:." -f $livre, $letra) }
    }
    try {
        $part = Get-Partition -DriveLetter $letra -ErrorAction Stop
        $pd = $discos | Where-Object { [string]$_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
        if ($pd) {
            if ($pd.MediaType -eq 'HDD') { Add-Check 'aviso' 'Windows em HD mecânico' 'Trocar por um SSD é o upgrade que mais deixa o PC rápido.' }
            else { Add-Check 'ok' 'Windows em SSD' ("{0}" -f $pd.FriendlyName) }
            if ($pd.HealthStatus -ne 'Healthy') { Add-Check 'ruim' 'Disco com problema de saúde' ("O Windows marcou o disco como '{0}'. Faça backup dos seus arquivos." -f $pd.HealthStatus) }
        }
    } catch {}
    $trim = (fsutil behavior query DisableDeleteNotify 2>$null | Out-String)
    if ($trim -match 'NTFS DisableDeleteNotify\s*=\s*0') { Add-Check 'ok' 'TRIM ligado' 'O SSD se mantém rápido com o tempo.' }
    elseif ($trim -match 'NTFS DisableDeleteNotify\s*=\s*1') { Add-Check 'aviso' 'TRIM desligado' 'Rode "Otimizar disco" em Manutenção ou ligue com: fsutil behavior set DisableDeleteNotify 0' }

    $up = (Get-Date) - $os.LastBootUpTime
    if ($up.TotalDays -gt 7) { Add-Check 'aviso' ("Ligado há {0:N0} dias" -f $up.TotalDays) 'Reiniciar de vez em quando limpa a memória e aplica atualizações pendentes. (Desligar com a Inicialização Rápida ligada não conta.)' }
    else { Add-Check 'ok' 'Reiniciado recentemente' ("Ligado há {0:N0} h." -f $up.TotalHours) }

    $plano = (powercfg /getactivescheme | Out-String)
    $nomePlano = ''; $mp = [regex]::Match($plano, '\((.+)\)'); if ($mp.Success) { $nomePlano = $mp.Groups[1].Value }
    if ($plano -match 'Econom|saver') { Add-Check 'aviso' 'Plano de energia em economia' ("Plano ativo: {0}. Troque para o modo Equilíbrio ou Desempenho (Modo atual, no canto de baixo do menu)." -f $nomePlano) }
    else { Add-Check 'ok' 'Plano de energia' ("Ativo: {0}" -f $nomePlano) }

    foreach ($g in $gpus) {
        try {
            $idade = ((Get-Date) - $g.DriverDate).TotalDays
            if ($idade -gt 400) { Add-Check 'aviso' 'Driver de vídeo antigo' ("{0}: driver de {1}. Atualize pelo site do fabricante (Intel, NVIDIA ou AMD)." -f $g.Name, $g.DriverDate.ToString('MM/yyyy')) }
            else { Add-Check 'ok' 'Driver de vídeo em dia' ("{0} ({1})" -f $g.Name, $g.DriverDate.ToString('MM/yyyy')) }
        } catch {}
    }

    try {
        $full = (Get-CimInstance -Namespace 'root/wmi' -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1).FullChargedCapacity
        $proj = (Get-CimInstance -Namespace 'root/wmi' -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1).DesignedCapacity
        if ($full -and $proj) {
            $saude = [math]::Round(100 * $full / $proj)
            if ($saude -gt 100) { $saude = 100 }
            $sb = 'ok'; if ($saude -lt 80) { $sb = 'aviso' }; if ($saude -lt 60) { $sb = 'ruim' }
            Add-Check $sb ("Saúde da bateria: {0}%" -f $saude) ("Carrega {0:N0} de {1:N0} mWh de fábrica. Relatório completo em Manutenção." -f $full, $proj)
        }
    } catch {}

    $rp = $null; try { $rp = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -ErrorAction Stop).RPSessionInterval } catch {}
    if ($rp -eq 1) { Add-Check 'ok' 'Proteção do Sistema ligada' 'Pontos de restauração funcionando.' }
    else { Add-Check 'aviso' 'Proteção do Sistema desligada' 'Clique em "Criar ponto agora" no Painel: o Cloud Boost liga a proteção no disco C:.' }

    if (-not $cs.AutomaticManagedPagefile) { Add-Check 'aviso' 'Memória virtual configurada à mão' 'Se não foi você que mudou, volte para "Gerenciar automaticamente". Tamanho errado causa travamentos.' }

    # ---- Peças (cartões ilustrados) ----
    # Com dois vídeos (integrado + placa dedicada), mostra a placa mais forte; ignora adaptadores virtuais
    $reais = @($gpus | Where-Object { [string]$_.Name -notmatch 'Basic Display|Remote|Virtual|Parsec|Citrix|DisplayLink|Mirage|Meta Virtual' })
    if ($reais.Count -eq 0) { $reais = $gpus }
    $gpu0 = $reais | Sort-Object { if ([string]$_.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon RX|Radeon Pro|Arc\b') { 0 } else { 1 } } | Select-Object -First 1
    $gpuTela = @($gpus | Where-Object { $_.CurrentHorizontalResolution }) | Select-Object -First 1
    if (-not $gpuTela) { $gpuTela = $gpu0 }
    $sisDisco = $null
    try { $part2 = Get-Partition -DriveLetter $letra -ErrorAction Stop; $sisDisco = $discos | Where-Object { [string]$_.DeviceId -eq [string]$part2.DiskNumber } | Select-Object -First 1 } catch {}
    if (-not $sisDisco) { $sisDisco = $discos | Select-Object -First 1 }
    $tipoPc = 'PC de mesa'; if ($notebook) { $tipoPc = 'Notebook' }
    # Desenho e nome certos para cada tipo de disco: SSD NVMe, SSD SATA ou HD mecânico
    $midia = [string]$sisDisco.MediaType; $bus = [string]$sisDisco.BusType
    if ($bus -eq 'NVMe') { $tipoDisco = 'ssd'; $midiaTxt = 'SSD' }
    elseif ($midia -eq 'HDD') { $tipoDisco = 'hd'; $midiaTxt = 'HD' }
    elseif ($midia -eq 'SSD') { $tipoDisco = 'ssd25'; $midiaTxt = 'SSD' }
    else { $tipoDisco = 'ssd25'; $midiaTxt = 'Disco' }
    $r.Pecas = @(
        @{ Tipo = 'sistema'; T = 'SISTEMA'; L1 = $nomePc; L2 = ("{0} · {1}" -f $tipoPc, ($os.Caption -replace 'Microsoft ', '')) },
        @{ Tipo = 'cpu'; T = 'PROCESSADOR'; L1 = (($cpu.Name -replace '\(R\)|\(TM\)|CPU|@.*$', '' -replace '\s+', ' ').Trim()); L2 = ("{0} núcleos · {1} threads" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors) },
        @{ Tipo = 'ram'; T = 'MEMÓRIA'; L1 = ("{0:N0} GB" -f ($totalRam / 1GB)); L2 = ("{0} pente(s) · {1} MHz" -f $mem.Count, $m0.ConfiguredClockSpeed) },
        @{ Tipo = 'gpu'; T = 'VÍDEO'; L1 = (([string]$gpu0.Name) -replace '\(R\)|\(TM\)', ''); L2 = $(if ($gpuTela.CurrentHorizontalResolution) { "{0}x{1}" -f $gpuTela.CurrentHorizontalResolution, $gpuTela.CurrentVerticalResolution } elseif ($reais.Count -gt 1) { "+ {0} outro(s)" -f ($reais.Count - 1) } else { "" }) },
        @{ Tipo = $tipoDisco; T = 'ARMAZENAMENTO'; L1 = ([string]$sisDisco.FriendlyName); L2 = ("{0} · {1:N0} GB · {2}" -f $midiaTxt, ($sisDisco.Size / 1GB), $bus) }
    )
    # Dados para o assistente (tipo e formato da memória, para buscar peça compatível)
    $tipoMem = switch ([int]$m0.SMBIOSMemoryType) { 24 { 'DDR3' } 26 { 'DDR4' } 30 { 'LPDDR4' } 34 { 'DDR5' } 35 { 'LPDDR5' } default { '' } }
    $fmtMem = switch ([int]$m0.FormFactor) { 12 { 'SODIMM' } 8 { 'DIMM' } default { '' } }
    $r.Assist = @{ Modelo = $nomePc; Notebook = ($tipoPc -match 'Notebook'); Cpu = $r.Pecas[1].L1; Gpu = $r.Pecas[3].L1
        RamGB = [int][math]::Round($totalRam / 1GB); RamTipo = $tipoMem; RamFormato = $fmtMem; RamMhz = [int]$m0.ConfiguredClockSpeed; Pentes = @($mem).Count
        Disco = $r.Pecas[4].L1; DiscoInfo = $r.Pecas[4].L2 }
    # ---- Upgrade ----
    $up = @()
    $slotsTot = 0; $maxGB = 0
    try {
        $arr = Get-CimInstance Win32_PhysicalMemoryArray | Where-Object { $_.Use -eq 3 } | Select-Object -First 1
        if ($arr) { $slotsTot = [int]$arr.MemoryDevices; if ($arr.MaxCapacityEx) { $maxGB = [math]::Round([double]$arr.MaxCapacityEx / 1MB) } elseif ($arr.MaxCapacity) { $maxGB = [math]::Round([double]$arr.MaxCapacity / 1MB) } }
    } catch {}
    $emSlot = @($mem | Where-Object { $_.DeviceLocator -match 'DIMM|SODIMM|Slot' }).Count
    $soldados = $mem.Count - $emSlot
    $txtMax = ''; if ($maxGB -gt ($totalRam / 1GB)) { $txtMax = " A placa informa suportar até $maxGB GB (confira no manual)." }
    if ($notebook) {
        if ($emSlot -gt 0) { $up += @{ S = 'sim'; T = 'Memória RAM'; D = ("{0} GB soldados + {1} pente(s) em slot. Dá para trocar o pente do slot por um maior.{2}" -f [math]::Round(($totalRam / 1GB) - (($mem | Where-Object { $_.DeviceLocator -match 'DIMM|SODIMM|Slot' } | Measure-Object Capacity -Sum).Sum / 1GB)), $emSlot, $txtMax) } }
        else { $up += @{ S = 'nao'; T = 'Memória RAM'; D = 'A memória parece toda soldada na placa: não dá para aumentar.' } }
        $up += @{ S = 'talvez'; T = 'Armazenamento'; D = ('Dá para trocar o SSD por um maior. Muitos notebooks têm também espaço para um segundo SSD ou HD: confira no manual do ' + $modLimpo + '.') }
        $up += @{ S = 'nao'; T = 'Processador'; D = 'Soldado na placa-mãe: em notebook não dá para trocar.' }
        $up += @{ S = 'nao'; T = 'Vídeo'; D = 'Soldado na placa-mãe. Placa de vídeo externa só por eGPU (Thunderbolt), e com perda de desempenho.' }
    } else {
        $livres = $slotsTot - $mem.Count
        if ($livres -gt 0) { $up += @{ S = 'sim'; T = 'Memória RAM'; D = ("{0} slot(s) livre(s): dá para adicionar pentes. Use pentes iguais aos atuais para manter o dual channel.{1}" -f $livres, $txtMax) } }
        else { $up += @{ S = 'talvez'; T = 'Memória RAM'; D = ("Todos os slots ocupados: o upgrade é trocar por pentes maiores.{0}" -f $txtMax) } }
        $up += @{ S = 'sim'; T = 'Armazenamento'; D = 'Dá para adicionar mais SSDs (M.2 ou SATA).' }
        $up += @{ S = 'talvez'; T = 'Processador'; D = 'Dá para trocar por outro do mesmo soquete. Veja a lista de compatibilidade da placa-mãe.' }
        $up += @{ S = 'sim'; T = 'Vídeo'; D = 'Dá para instalar ou trocar a placa de vídeo. Confira a fonte e o espaço no gabinete.' }
    }
    $r.Upgrade = $up
    # ---- Potencial (parte de hardware) ----
    $pot = @()
    if ($memLenta -and -not $notebook) { $pot += @{ Ok = $false; T = 'Memória abaixo da velocidade'; D = 'Ative o XMP/EXPO na BIOS.' } } else { $pot += @{ Ok = $true; T = 'Memória na velocidade máxima'; D = '' } }
    $pot += @{ Ok = ($mem.Count -ge 2); T = 'Dual channel'; D = 'Com um pente só a memória anda pela metade.' }
    $pot += @{ Ok = ($sisDisco -and ($sisDisco.MediaType -eq 'SSD' -or [string]$sisDisco.BusType -eq 'NVMe')); T = 'Windows em SSD'; D = 'Um SSD é o upgrade que mais faz diferença.' }
    $livrePct = 0; if ($vol -and $vol.Size -gt 0) { $livrePct = 100 * $vol.SizeRemaining / $vol.Size }
    $pot += @{ Ok = ($livrePct -ge 20); T = 'Espaço livre no disco'; D = 'Abaixo de 20% o Windows fica mais lento.' }
    $drvOk = $true; try { if (((Get-Date) - $gpu0.DriverDate).TotalDays -gt 400) { $drvOk = $false } } catch {}
    $pot += @{ Ok = $drvOk; T = 'Driver de vídeo em dia'; D = 'Atualize pelo site do fabricante.' }
    $r.Pot = $pot

    $r.Check = $script:chk
    return $r
}

function Load-PC {
    $script:UI.CheckupPanel.Children.Clear()
    [void]$script:UI.CheckupPanel.Children.Add((New-Tb 'Analisando o PC...' 13 'Normal' '#8B93A1'))
    $script:UI.PcPanel.Children.Clear()
    Set-Status 'Lendo informações do hardware...'
    Start-Async -Work $script:WorkPC -Done {
        param($r)
        $script:UltimoPC = $r
        $script:UI.CheckupPanel.Children.Clear()
        if (-not $r) { [void]$script:UI.CheckupPanel.Children.Add((New-Tb 'Não foi possível ler as informações.' 13 'Normal' '#F0616D')); return }
        try { Render-Pecas $r; Render-Upgrade $r.Upgrade; Render-Potencial $r } catch { Write-ErroLog ('Peças: ' + $_.Exception.Message) }
        try { Render-Comparacao $r } catch { Write-ErroLog ('Comparação: ' + $_.Exception.Message) }
        $icone = @{ ok = @([string][char]0xE73E, '#3DD68C'); info = @([string][char]0xE946, '#5AA9F0'); aviso = @([string][char]0xE7BA, '#D9A441'); ruim = @([string][char]0xEA39, '#F0616D') }
        # Itens a corrigir primeiro
        $ordem = @{ ruim = 0; aviso = 1; info = 2; ok = 3 }
        $itens = @($r.Check | Sort-Object { $ordem[$_.S] })
        # Inicialização entra no check-up também
        $ini = @(Get-StartupItems | Where-Object { $_.Ativo }).Count
        if ($ini -gt 10) { $itens = @(@{ S = 'aviso'; T = "$ini programas abrem com o Windows"; D = 'Desligue o que não usa todo dia em Inicialização.' }) + $itens }
        foreach ($c in $itens) {
            $g = New-Linha; $g.Margin = '0,6,0,6'
            $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
            $ic = New-Tb $icone[$c.S][0] 16 'Normal' $icone[$c.S][1]
            $ic.FontFamily = $script:W.FindResource('Icones'); $ic.Margin = '0,1,12,0'; $ic.VerticalAlignment = 'Top'
            $tx = New-Object Windows.Controls.StackPanel
            [void]$tx.Children.Add((New-Tb $c.T 14 'SemiBold'))
            [void]$tx.Children.Add((New-Tb $c.D 12.5 'Normal' '#8B93A1'))
            $tx.MaxWidth = 780
            [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
            [void]$g.Children.Add($sp)
            [void]$script:UI.CheckupPanel.Children.Add($g)
        }
        foreach ($sec in $r.Secoes) {
            $card = New-Card
            $sp = New-Object Windows.Controls.StackPanel
            $h = New-Tb $sec.T 16 'SemiBold'; $h.Margin = '0,0,0,8'
            [void]$sp.Children.Add($h)
            foreach ($it in $sec.I) {
                $g = New-Object Windows.Controls.Grid; $g.Margin = '0,3,0,3'
                $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = '220'
                $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = '*'
                $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
                $a = New-Tb ([string]$it[0]) 13 'Normal' '#8B93A1'
                $b = New-Tb ([string]$it[1]) 13 'SemiBold'
                [Windows.Controls.Grid]::SetColumn($b, 1)
                [void]$g.Children.Add($a); [void]$g.Children.Add($b)
                [void]$sp.Children.Add($g)
            }
            $card.Child = $sp
            [void]$script:UI.PcPanel.Children.Add($card)
        }
        Set-Status 'Check-up concluído.'
    }
}
$script:UI.BtnPcAtualizar.Add_Click({ Load-PC })

# ---------------- OTIMIZAÇÕES ----------------
$script:ToggleTweak = @{}
function Sync-Tweaks {
    foreach ($k in $script:ToggleTweak.Keys) { $script:ToggleTweak[$k].IsChecked = (Test-Tweak (Get-Tweak $k)) }
    Update-Score | Out-Null
}
function Render-Tweaks {
    $p = $script:UI.TweaksPanel
    $p.Children.Clear()
    $script:ToggleTweak = @{}
    $cats = @()
    foreach ($t in $script:Tweaks) { if ($cats -notcontains $t.Cat) { $cats += $t.Cat } }
    $script:TwGrupos = @()
    foreach ($cat in $cats) {
        $h = New-Tb $cat 18 'SemiBold'; $h.Margin = '2,8,0,10'
        [void]$p.Children.Add($h)
        $card = New-Card
        $lista = New-Object Windows.Controls.StackPanel
        $script:TwGrupos += , @($h, $card, $lista)
        $primeiro = $true
        foreach ($t in @($script:Tweaks | Where-Object { $_.Cat -eq $cat })) {
            if (-not $primeiro) { [void]$lista.Children.Add((New-Separador)) }
            $primeiro = $false
            $g = New-Linha
            $esq = New-Object Windows.Controls.StackPanel; $esq.Margin = '0,0,24,0'
            $topo = New-Object Windows.Controls.WrapPanel
            $nome = New-Tb $t.Nome 14.5 'SemiBold'; $nome.Margin = '0,0,10,0'; $nome.TextWrapping = 'NoWrap'
            [void]$topo.Children.Add($nome)
            $cg = $script:CoresGanho[$t.Ganho]
            [void]$topo.Children.Add((New-Selo ("Ganho: " + $t.Ganho) $cg[0] $cg[1]))
            if ($t.Rec) { [void]$topo.Children.Add((New-Selo 'Boost' '#2A2A2A' '#C9CED8')) }
            if (Test-TweakBloqueado $t) { $sb = New-Selo 'Bloqueado pelo Windows neste PC' '#2B2410' '#F0B429'; $sb.ToolTip = 'O Windows não deixou gravar essa configuração aqui. Ela não conta na pontuação.'; [void]$topo.Children.Add($sb) }
            if ($t.Reiniciar) { [void]$topo.Children.Add((New-Selo 'Reiniciar' '#2A2A2A' '#C9CED8')) }
            $vd = Get-IaVeredito $t
            $ev = $script:EstiloVeredito[$vd[0]]
            [void]$topo.Children.Add((New-Selo $ev[0] $ev[1] $ev[2]))
            [void]$esq.Children.Add($topo)
            $d = New-Tb $t.Desc 12.5 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'
            [void]$esq.Children.Add($d)
            $ia = New-Object Windows.Controls.StackPanel; $ia.Orientation = 'Horizontal'; $ia.Margin = '0,6,0,0'
            $iaIc = New-Icone 0xE99A 12 $ev[2]; $iaIc.Margin = '0,2,6,0'; $iaIc.VerticalAlignment = 'Top'
            $iaTx = New-Tb $vd[1] 12.5 'Normal' $ev[2]; $iaTx.MaxWidth = 720
            [void]$ia.Children.Add($iaIc); [void]$ia.Children.Add($iaTx)
            [void]$esq.Children.Add($ia)
            $g.Tag = $vd[0]; $g.Uid = $t.Id
            $mais = New-Tb 'O que muda exatamente?' 12 'SemiBold' '#D9A441'
            $mais.Margin = '0,5,0,0'; $mais.Cursor = 'Hand'; $mais.Tag = $t.Id; $mais.HorizontalAlignment = 'Left'
            $mais.Add_MouseLeftButtonUp({ $tw = Get-Tweak $this.Tag; Avisar ((Get-FichaTweak $tw) + "`n`n— O QUE MUDA NO WINDOWS —`n" + (Get-DetalheTweak $tw)) $tw.Nome 'info' })
            [void]$esq.Children.Add($mais)
            $tg = New-Object Windows.Controls.CheckBox
            $tg.Style = $script:W.FindResource('Toggle'); $tg.VerticalAlignment = 'Center'
            $tg.Tag = $t.Id
            $tg.IsChecked = (Test-Tweak $t)
            if ($vd[0] -eq 'incompat' -and -not $tg.IsChecked) { $tg.IsEnabled = $false; $tg.Opacity = 0.45; [Windows.Controls.ToolTipService]::SetShowOnDisabled($tg, $true); $tg.ToolTip = 'Não serve para este PC: ' + $vd[1] }
            $script:ToggleTweak[$t.Id] = $tg
            $tg.Add_Click({
                $tw = Get-Tweak $this.Tag
                # Clique duplo rápido desfazia duas vezes (a segunda já sem a cópia original): ignora o segundo
                if ($script:UltCliqueTweak -and ((Get-Date) - $script:UltCliqueTweak).TotalMilliseconds -lt 450) { $this.IsChecked = (Test-Tweak $tw); return }
                $script:UltCliqueTweak = Get-Date
                if ($this.IsChecked -and $tw.Risco -and -not (Confirmar $tw.Risco ('Ligar "' + $tw.Nome + '"?') 'Ligar mesmo assim')) { $this.IsChecked = $false; return }
                try {
                    if ($this.IsChecked) { Invoke-Tweak $tw; Set-Status ("Aplicado: " + $tw.Nome) }
                    else { Undo-Tweak $tw; Set-Status ("Desfeito: " + $tw.Nome) }
                } catch { Set-Status ("Erro: " + $_.Exception.Message) }
                $this.IsChecked = (Test-Tweak $tw)
                Update-Score | Out-Null
                if ($tw.Reiniciar) { Set-Status ($script:UI.TxtStatus.Text + "  (reinicie para valer)") }
            })
            [Windows.Controls.Grid]::SetColumn($tg, 1)
            [void]$g.Children.Add($esq); [void]$g.Children.Add($tg)
            [void]$lista.Children.Add($g)
        }
        $card.Child = $lista
        [void]$p.Children.Add($card)
    }
    Update-Score | Out-Null
    Update-FiltroTweaks
    Update-ResumoIaTweaks
}
$script:UI.BtnTwRec.Add_Click({ Start-Boost })
# Ajustes que mexem com atraso de entrada e jogos (o filtro "Gamer e input lag")
$script:TwGamer = @('power_throttling', 'responsividade', 'prioridade_jogos', 'win32prio', 'gamedvr', 'modo_jogo', 'janela_otimizada', 'hags', 'fse', 'mouse_accel', 'mouse_fila', 'teclado_rapido', 'teclas_aderencia')
# Busca por intenção: palavras do dia a dia levam aos ajustes certos, mesmo sem aparecer no nome
$script:TwSinonimos = @{
    'lag' = $script:TwGamer; 'input' = $script:TwGamer; 'atraso' = $script:TwGamer; 'jogo' = $script:TwGamer; 'jogos' = $script:TwGamer; 'fps' = $script:TwGamer; 'gamer' = $script:TwGamer
    'trava' = @('power_throttling', 'responsividade', 'apps_fundo', 'sysmain', 'indexacao', 'compressao_mem', 'gamedvr', 'win32prio'); 'travando' = @('power_throttling', 'responsividade', 'apps_fundo', 'sysmain', 'indexacao', 'compressao_mem', 'gamedvr', 'win32prio')
    'lento' = @('visual_leve', 'animacoes', 'transparencia', 'apps_fundo', 'inicio_rapido', 'menus_rapidos', 'sysmain', 'indexacao'); 'lerdo' = @('visual_leve', 'animacoes', 'transparencia', 'apps_fundo', 'inicio_rapido', 'menus_rapidos')
    'bateria' = @('apps_fundo', 'power_throttling', 'transparencia', 'animacoes'); 'audio' = @('responsividade', 'power_throttling', 'wu_drivers'); 'ableton' = @('responsividade', 'power_throttling', 'wu_drivers')
    'update' = @('sem_reinicio', 'p2p_update', 'wu_drivers', 'wu_desligado'); 'atualizacao' = @('sem_reinicio', 'p2p_update', 'wu_drivers', 'wu_desligado'); 'driver' = @('wu_drivers'); 'drivers' = @('wu_drivers')
    'propaganda' = @('propagandas', 'bing_iniciar', 'widgets'); 'anuncio' = @('propagandas', 'bing_iniciar', 'widgets'); 'ia' = @('copilot', 'recall', 'ia_apps')
}
function Get-SemAcento([string]$T) {
    $n = $T.ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    return (-join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' }))
}
function Test-TweakBusca($T, [string[]]$Palavras) {
    if (-not $Palavras.Count) { return $true }
    $texto = Get-SemAcento ($T.Nome + ' ' + $T.Desc + ' ' + $T.Cat)
    foreach ($p in $Palavras) {
        if ($texto.Contains($p)) { continue }
        if ($script:TwSinonimos.ContainsKey($p) -and $script:TwSinonimos[$p] -contains $T.Id) { continue }
        return $false
    }
    return $true
}
function Update-FiltroTweaks {
    $f = 'todos'
    foreach ($n in @('TwFiltroTodos', 'TwFiltroRec', 'TwFiltroOpc', 'TwFiltroEvitar', 'TwFiltroGamer', 'TwFiltroLigadas')) { if ($script:UI[$n].IsChecked) { $f = [string]$script:UI[$n].Tag } }
    if (-not $script:TwGrupos) { return }
    $busca = Get-SemAcento ([string]$script:UI.TwBusca.Text)
    $palavras = @($busca -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 2 -and $_ -notin @('de', 'do', 'da', 'no', 'na', 'meu', 'minha', 'que', 'com', 'pra', 'para', 'esta', 'ta', 'um', 'uma', 'o', 'a') })
    foreach ($gr in $script:TwGrupos) {
        $vis = 0; $ultimoVisivel = $null
        foreach ($el in $gr[2].Children) {
            if ($el -is [Windows.Controls.Grid]) {
                $tw = Get-Tweak $el.Uid
                $mostra = ($f -eq 'todos' -or $el.Tag -eq $f -or ($f -eq 'evitar' -and $el.Tag -eq 'incompat'))
                if ($f -eq 'gamer') { $mostra = ($script:TwGamer -contains $el.Uid) }
                if ($f -eq 'ligadas') { $mostra = [bool]($tw -and (Test-Tweak $tw)) }
                if ($mostra -and $tw) { $mostra = Test-TweakBusca $tw $palavras }
                if ($mostra) { $el.Visibility = 'Visible'; $vis++ } else { $el.Visibility = 'Collapsed' }
            }
        }
        # separadores: só entre linhas visíveis
        $antes = $false
        foreach ($el in $gr[2].Children) {
            if ($el -is [Windows.Controls.Grid]) { if ($el.Visibility -eq 'Visible') { $antes = $true } }
            else { $el.Visibility = 'Collapsed' }
        }
        $primeira = $true
        for ($k = 0; $k -lt $gr[2].Children.Count; $k++) {
            $el = $gr[2].Children[$k]
            if ($el -is [Windows.Controls.Grid] -and $el.Visibility -eq 'Visible') {
                if (-not $primeira -and $k -gt 0) { $gr[2].Children[$k - 1].Visibility = 'Visible' }
                $primeira = $false
            }
        }
        $v = 'Collapsed'; if ($vis -gt 0) { $v = 'Visible' }
        $gr[0].Visibility = $v; $gr[1].Visibility = $v
    }
}
foreach ($n in @('TwFiltroTodos', 'TwFiltroRec', 'TwFiltroOpc', 'TwFiltroEvitar', 'TwFiltroGamer', 'TwFiltroLigadas')) { $script:UI[$n].Add_Click({ Update-FiltroTweaks }) }
# Busca enquanto digita (espera uma pausa curta para não refazer a lista a cada letra)
$script:TimerBuscaTw = New-Object Windows.Threading.DispatcherTimer
$script:TimerBuscaTw.Interval = [TimeSpan]::FromMilliseconds(220)
$script:TimerBuscaTw.Add_Tick({ $this.Stop(); Update-FiltroTweaks })
$script:UI.TwBusca.Add_TextChanged({
    $script:UI.TwBuscaDica.Visibility = $(if ($this.Text) { 'Collapsed' } else { 'Visible' })
    $script:TimerBuscaTw.Stop(); $script:TimerBuscaTw.Start()
})

function Undo-Tudo {
    $n = 0
    foreach ($t in $script:Tweaks) {
        if (Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml'))) {
            Set-Status ("Desfazendo: " + $t.Nome)
            try { Undo-Tweak $t; $n++ } catch {}
        }
    }
    return $n
}
$script:BtnUndoAllAcao = {
    if (-not (Confirmar "Todas as otimizações do Cloud Boost voltam para como o Windows estava antes, e o modo de desempenho volta para Equilíbrio." 'Desfazer tudo?' 'Desfazer tudo')) { return }
    if (-not (Enter-Operacao 'Desfazer tudo')) { return }
    try {
    $n = Undo-Tudo
    try { Set-Resfriamento $false $true } catch {}
    Reset-Energia
    Set-Modo 'equilibrio' $true
    Update-Score | Out-Null
    if ($script:Visitado['PagTweaks']) { Render-Tweaks }
    if ($script:PaginaAtual -eq 'PagRestaurar') { Load-Historico }
    Update-Score | Out-Null
    } finally { Exit-Operacao }
    Avisar "$n otimizações desfeitas e energia de volta ao padrão. Algumas mudanças voltam por completo depois de reiniciar." 'Pronto, tudo como antes' 'sucesso'
}
$script:UI.BtnTwUndo.Add_Click($script:BtnUndoAllAcao)

# ---------------- INICIALIZAÇÃO ----------------
$script:FontesStartup = @(
    @{ Tipo = 'reg'; Local = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Apr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Org = 'Seu usuário' },
    @{ Tipo = 'reg'; Local = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Apr = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Org = 'Todos os usuários' },
    @{ Tipo = 'reg'; Local = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Apr = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Org = 'Todos os usuários' },
    @{ Tipo = 'pasta'; Local = [Environment]::GetFolderPath('Startup'); Apr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Org = 'Pasta Inicializar' },
    @{ Tipo = 'pasta'; Local = [Environment]::GetFolderPath('CommonStartup'); Apr = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Org = 'Pasta Inicializar (todos)' }
)
function Get-StartupItems {
    $lista = @()
    foreach ($f in $script:FontesStartup) {
        $nomes = @()
        if ($f.Tipo -eq 'reg') {
            if (-not (Test-Path -LiteralPath $f.Local)) { continue }
            $k = Get-Item -LiteralPath $f.Local
            foreach ($n in $k.GetValueNames()) { if ($n) { $nomes += , @($n, [string]$k.GetValue($n)) } }
        } else {
            if (-not $f.Local -or -not (Test-Path -LiteralPath $f.Local)) { continue }
            foreach ($a in @(Get-ChildItem -LiteralPath $f.Local -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' })) { $nomes += , @($a.Name, $a.FullName) }
        }
        foreach ($par in $nomes) {
            $ativo = $true
            $v = Get-RegValue $f.Apr $par[0]
            if ($v -is [byte[]] -and $v.Length -gt 0 -and (($v[0] -band 1) -eq 1)) { $ativo = $false }
            $lista += [pscustomobject]@{ Nome = $par[0]; Cmd = $par[1]; Org = $f.Org; Apr = $f.Apr; Ativo = $ativo }
        }
    }
    return $lista
}
function Set-StartupItem($item, [bool]$Ativo) {
    $existia = Test-RegValue $item.Apr $item.Nome
    $b0 = $null; if ($existia) { $x = Get-RegValue $item.Apr $item.Nome; if ($x -is [byte[]]) { $b0 = [Convert]::ToBase64String($x) } }
    if ($Ativo) { $bytes = [byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
    else { $bytes = [byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes((Get-Date).ToFileTime())) }
    Set-RegValue $item.Apr $item.Nome 'Binary' $bytes
    if ($Ativo) { Write-Historico 'Inicialização ligada' $item.Nome } else { Write-Historico 'Inicialização desligada' $item.Nome }
    $acao = $(if ($Ativo) { 'Ligado na inicialização' } else { 'Desligado da inicialização' })
    [void](Add-Diario 'Inicialização' $item.Nome $acao $(if ($existia) { 'aprovação: ' + $b0 } else { 'sem registro de aprovação' }) $(if ($Ativo) { 'ligado' } else { 'desligado' }) 'ok' @{ Tipo = 'startup'; Apr = $item.Apr; Nome = $item.Nome; Existia = $existia; Bytes = $b0 })
}
function Load-Startup {
    $p = $script:UI.StartupPanel
    $p.Children.Clear()
    $itens = @(Get-StartupItems | Sort-Object Nome)
    $script:StartupItens = @{}
    $ativos = @($itens | Where-Object { $_.Ativo }).Count
    $script:UI.TxtStartupInfo.Text = "$ativos de $($itens.Count) programas abrem com o Windows."
    $i = 0
    $grupos = [ordered]@{ esperar = @(); decide = @(); manter = @() }
    foreach ($it in $itens) {
        $chave = "s$i"; $script:StartupItens[$chave] = $it; $i++
        $info = Get-InfoStartup $it
        $grupos[$info.V] += , @($chave, $it, $info)
    }
    $titulos = @{
        esperar = @('Podem esperar você abrir', 'A Cloud IA sugere desligar: não fazem falta logo que o PC liga.', '#E5B256')
        decide  = @('Você decide', 'Úteis para alguns, dispensáveis para outros.', '#5AA9F0')
        manter  = @('Melhor deixar ligados', 'Drivers, segurança e coisas que você usa todo dia.', '#3DD68C')
    }
    foreach ($gk in $grupos.Keys) {
        $lista = $grupos[$gk]
        if ($lista.Count -eq 0) { continue }
        $tt = $titulos[$gk]
        $cab = New-Object Windows.Controls.StackPanel; $cab.Margin = '0,10,0,8'
        $h = New-Object Windows.Controls.StackPanel; $h.Orientation = 'Horizontal'
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 9; $dot.Height = 9; $dot.Fill = Brush $tt[2]; $dot.Margin = '0,0,9,0'; $dot.VerticalAlignment = 'Center'
        [void]$h.Children.Add($dot); [void]$h.Children.Add((New-Tb ("{0}  ({1})" -f $tt[0], $lista.Count) 15 'SemiBold'))
        [void]$cab.Children.Add($h)
        $sub = New-Tb $tt[1] 12.5 'Normal' '#8B93A1'; $sub.Margin = '18,2,0,0'
        [void]$cab.Children.Add($sub)
        [void]$p.Children.Add($cab)
        foreach ($x in $lista) {
            $chave = $x[0]; $it = $x[1]; $info = $x[2]
            $linha = New-Object Windows.Controls.Border
            $linha.Background = Brush '#1A1D23'; $linha.CornerRadius = '12'; $linha.Padding = '14,12'; $linha.Margin = '0,0,0,8'
            $linha.ToolTip = $it.Cmd
            $g = New-Object Windows.Controls.Grid
            foreach ($w in @('Auto', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
            $ic = New-Object Windows.Controls.Border; $ic.Width = 40; $ic.Height = 40; $ic.CornerRadius = '10'; $ic.Background = Brush '#23272F'; $ic.Margin = '0,0,14,0'; $ic.VerticalAlignment = 'Top'
            if ($info.Img) {
                $im = New-Object Windows.Controls.Image; $im.Source = $info.Img; $im.Width = 26; $im.Height = 26
                [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality'); $ic.Child = $im
            } else {
                $ini = '?'; if ($info.Nome) { $ini = $info.Nome.Substring(0, 1).ToUpper() }
                $l = New-Tb $ini 17 'Bold' '#E5B256'; $l.HorizontalAlignment = 'Center'; $l.VerticalAlignment = 'Center'; $ic.Child = $l
            }
            $esq = New-Object Windows.Controls.StackPanel; $esq.Margin = '0,0,20,0'
            $topo = New-Object Windows.Controls.WrapPanel
            $n = New-Tb $info.Nome 14 'SemiBold'; $n.Margin = '0,0,10,0'
            [void]$topo.Children.Add($n)
            if ($info.Tipo) { [void]$topo.Children.Add((New-Selo $info.Tipo '#22262E' '#9AA2AF')) }
            [void]$esq.Children.Add($topo)
            $d = New-Tb $info.Desc 12.5 'Normal' '#8B93A1'; $d.Margin = '0,3,0,0'
            [void]$esq.Children.Add($d)
            if ($info.Impacto) {
                $im2 = New-Tb ('Ao ligar o PC: ' + $info.Impacto) 11.5 'SemiBold' $tt[2]; $im2.Margin = '0,4,0,0'
                [void]$esq.Children.Add($im2)
            }
            $tg = New-Object Windows.Controls.CheckBox
            $tg.Style = $script:W.FindResource('Toggle'); $tg.VerticalAlignment = 'Center'
            $tg.Tag = $chave; $tg.IsChecked = $it.Ativo
            $tg.Add_Click({
                $item = $script:StartupItens[$this.Tag]
                # Clique duplo rápido virava "desliga e liga" no mesmo segundo: ignora o segundo clique
                if ($script:UltCliqueStartup -and ((Get-Date) - $script:UltCliqueStartup).TotalMilliseconds -lt 450) { $this.IsChecked = $item.Ativo; return }
                $script:UltCliqueStartup = Get-Date
                try { Set-StartupItem $item ([bool]$this.IsChecked); $item.Ativo = [bool]$this.IsChecked } catch { Set-Status ("Erro: " + $_.Exception.Message) }
                $at = @($script:StartupItens.Values | Where-Object { $_.Ativo }).Count
                $script:UI.TxtStartupInfo.Text = "$at de $($script:StartupItens.Count) programas abrem com o Windows."
                $nm = (Get-InfoStartup $item).Nome
                Set-Status ($nm + ': ' + $(if ($this.IsChecked) { 'vai abrir com o Windows.' } else { 'não abre mais com o Windows.' }))
                Update-IaStartup
            })
            [Windows.Controls.Grid]::SetColumn($esq, 1); [Windows.Controls.Grid]::SetColumn($tg, 2)
            [void]$g.Children.Add($ic); [void]$g.Children.Add($esq); [void]$g.Children.Add($tg)
            $linha.Child = $g
            [void]$p.Children.Add($linha)
        }
    }
    if ($itens.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum programa na inicialização.' 13 'Normal' '#8B93A1')) }
    Update-IaStartup
}
$script:UI.BtnStartupRefresh.Add_Click({ Load-Startup })

# ---------------- DEBLOAT ----------------
$script:WorkListaAppx = {
    $nomes = @(Get-AppxPackage -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    return @{ Nomes = $nomes }
}
function Load-Bloat {
    $p = $script:UI.BloatPanel
    $p.Children.Clear()
    [void]$p.Children.Add((New-Tb 'Procurando apps instalados...' 13 'Normal' '#8B93A1'))
    Start-Async -Work $script:WorkListaAppx -Done {
        param($r)
        $p = $script:UI.BloatPanel
        $p.Children.Clear()
        $inst = @(); if ($r) { $inst = @($r.Nomes) }
        $achados = @($script:Bloat | Where-Object { $inst -contains $_.Pkg })
        if ($achados.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum app da lista está instalado. Seu Windows já está limpo.' 13 'Normal' '#3DD68C')); return }
        foreach ($nivel in @('Essencial', 'Opcional')) {
            $grupo = @($achados | Where-Object { $_.Nivel -eq $nivel })
            if ($grupo.Count -eq 0) { continue }
            $txt = 'Pode remover sem medo'; if ($nivel -eq 'Opcional') { $txt = 'Depende do seu uso' }
            $h = New-Tb ("{0}  ·  {1}" -f $nivel, $txt) 13 'SemiBold' '#D9A441'; $h.Margin = '0,8,0,6'
            [void]$p.Children.Add($h)
            $wp = New-Object Windows.Controls.WrapPanel
            foreach ($b in $grupo) {
                $cb = New-Object Windows.Controls.CheckBox
                $cb.Style = $script:W.FindResource('Marca'); $cb.Width = 260
                $cb.Content = $b.Nome; $cb.Tag = $b
                $cb.IsChecked = ($nivel -eq 'Essencial')
                [void]$wp.Children.Add($cb)
            }
            [void]$p.Children.Add($wp)
        }
    }
}
function Get-BloatChecks {
    $l = @()
    foreach ($el in $script:UI.BloatPanel.Children) {
        if ($el -is [Windows.Controls.WrapPanel]) { foreach ($cb in $el.Children) { $l += $cb } }
    }
    return $l
}
$script:UI.BtnBloatEssencial.Add_Click({ foreach ($cb in (Get-BloatChecks)) { $cb.IsChecked = ($cb.Tag.Nivel -eq 'Essencial') } })
$script:UI.BtnBloatNenhum.Add_Click({ foreach ($cb in (Get-BloatChecks)) { $cb.IsChecked = $false } })
$script:WorkRemoverAppx = {
    param($a)
    $n = 0; $ok = @(); $falha = @()
    foreach ($pkg in $a.Pkgs) {
        $pk = Get-AppxPackage -Name $pkg -ErrorAction SilentlyContinue
        if ($pk) { try { $pk | Remove-AppxPackage -ErrorAction Stop; $n++; $ok += $pkg } catch { $falha += $pkg } }
        if ($a.Prov) {
            Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $pkg } |
                ForEach-Object { try { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction Stop | Out-Null } catch {} }
        }
    }
    return @{ N = $n; Ok = $ok; Falha = $falha }
}
$script:UI.BtnBloatRemover.Add_Click({
    $sel = @(Get-BloatChecks | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
    if ($sel.Count -eq 0) { Avisar 'Marque pelo menos um app para remover.' 'Nada selecionado' 'aviso'; return }
    if (-not (Confirmar ("{1}`n`nSe sentir falta de algum, é só baixar de novo na Microsoft Store." -f $sel.Count, (($sel | ForEach-Object { '•  ' + $_.Nome }) -join "`n")) ("Remover {0} apps?" -f $sel.Count) 'Remover')) { return }
    $script:UI.BtnBloatRemover.IsEnabled = $false
    $script:BloatSel = $sel
    Set-Status 'Removendo apps (pode levar um minuto)...'
    Start-Async -Work $script:WorkRemoverAppx -Arg @{ Pkgs = @($sel | ForEach-Object { $_.Pkg }); Prov = [bool]$script:UI.ChkBloatProv.IsChecked } -Done {
        param($r)
        $script:UI.BtnBloatRemover.IsEnabled = $true
        foreach ($b in $script:BloatSel) {
            Write-Historico 'App removido' $b.Nome
            $res = 'ok'; if ($r -and @($r.Falha) -contains $b.Pkg) { $res = 'falhou' } elseif ($r -and @($r.Ok) -notcontains $b.Pkg) { $res = 'parcial' }
            [void](Add-Diario 'Apps' $b.Nome 'Removido' 'instalado' $(if ($res -eq 'ok') { 'removido' } else { 'não removido' }) $res $null 'Não volta pelo Cloud Boost: reinstale pela Microsoft Store se sentir falta.')
        }
        $n = 0; if ($r) { $n = $r.N }
        Show-Toast "$n apps removidos."
        Load-Bloat
    }
})

# ---------------- PRIORIDADE ----------------
$script:IFEO = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
$script:PrioNomes = @{ 1 = 'Baixa'; 5 = 'Abaixo do normal'; 2 = 'Normal'; 6 = 'Acima do normal'; 3 = 'Alta' }


function Load-Prio {
    $p = $script:UI.PrioPanel
    $p.Children.Clear()
    $achou = 0
    foreach ($k in @(Get-ChildItem -LiteralPath $script:IFEO -ErrorAction SilentlyContinue)) {
        $po = Join-Path $k.PSPath 'PerfOptions'
        if (-not (Test-Path -LiteralPath $po)) { continue }
        $v = Get-RegValue $po 'CpuPriorityClass'
        if ($null -eq $v) { continue }
        $achou++
        $g = New-Linha; $g.Margin = '0,6,0,6'
        $sp = New-Object Windows.Controls.StackPanel
        $amig = Get-NomeExeAmigavel $k.PSChildName
        $tnm = $k.PSChildName; if ($amig) { $tnm = "$amig  ($($k.PSChildName))" }
        [void]$sp.Children.Add((New-Tb $tnm 14 'SemiBold'))
        $nomeP = $script:PrioNomes[[int]$v]; if (-not $nomeP) { $nomeP = "valor $v" }
        $explica = @{ 3 = 'fura a fila do processador (máxima segura)'; 6 = 'passa na frente dos programas comuns'; 5 = 'cede a vez para os outros'; 1 = 'só usa o processador que sobrar' }[[int]$v]
        [void]$sp.Children.Add((New-Tb ("Prioridade " + $nomeP + $(if ($explica) { ': ' + $explica } else { '' })) 12.5 'Normal' '#8B93A1'))
        $btn = New-Btn 'Remover' $false $k.PSChildName {
            $exe = $this.Tag
            $base = Join-Path $script:IFEO $exe
            $v0 = Get-RegValue (Join-Path $base 'PerfOptions') 'CpuPriorityClass'
            if ($null -ne $v0) { [void](Add-Diario 'Prioridade' $exe 'Prioridade removida' "CpuPriorityClass = $v0" 'normal (sem ajuste)' 'ok' @{ Tipo = 'reg'; P = (Join-Path $base 'PerfOptions'); N = 'CpuPriorityClass'; T = 'DWord'; Existia = $true; V = $v0 }) }
            Remove-Item -LiteralPath (Join-Path $base 'PerfOptions') -Recurse -Force -ErrorAction SilentlyContinue
            $kk = Get-Item -LiteralPath $base -ErrorAction SilentlyContinue
            if ($kk -and $kk.ValueCount -eq 0 -and $kk.SubKeyCount -eq 0) { Remove-Item -LiteralPath $base -Force -ErrorAction SilentlyContinue }
            Write-Historico 'Prioridade removida' $exe
            Set-Status "$exe volta a abrir com prioridade normal."
            Load-Prio
        }
        $btn.Margin = '0'; $btn.VerticalAlignment = 'Center'
        [Windows.Controls.Grid]::SetColumn($btn, 1)
        [void]$g.Children.Add($sp); [void]$g.Children.Add($btn)
        [void]$p.Children.Add($g)
    }
    if ($achou -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum programa com prioridade definida ainda.' 13 'Normal' '#8B93A1')) }
    Update-IaPrio
}
$script:UI.BtnPrioAdd.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Programas (*.exe)|*.exe'
    $dlg.Title = 'Escolha o programa'
    if ($dlg.ShowDialog() -ne $true) { return }
    $exe = [IO.Path]::GetFileName($dlg.FileName)
    $bloqueados = @('csrss.exe', 'smss.exe', 'wininit.exe', 'winlogon.exe', 'lsass.exe', 'services.exe', 'svchost.exe', 'dwm.exe', 'explorer.exe', 'audiodg.exe')
    if ($bloqueados -contains $exe.ToLower()) { Avisar "$exe é um processo do Windows e não deve ter a prioridade alterada." 'Esse não pode' 'aviso'; return }
    $val = 6
    if ($script:UI.PrioAlta.IsChecked) { $val = 3 } elseif ($script:UI.PrioAbaixo.IsChecked) { $val = 5 }
    $pp = Join-Path (Join-Path $script:IFEO $exe) 'PerfOptions'
    $existia = Test-RegValue $pp 'CpuPriorityClass'; $v0 = Get-RegValue $pp 'CpuPriorityClass'
    Set-RegValue $pp 'CpuPriorityClass' 'DWord' $val
    Write-Historico ('Prioridade ' + $script:PrioNomes[$val]) $exe
    [void](Add-Diario 'Prioridade' $exe ('Prioridade ' + $script:PrioNomes[$val]) $(if ($existia) { "CpuPriorityClass = $v0" } else { 'normal (sem ajuste)' }) "CpuPriorityClass = $val" 'ok' @{ Tipo = 'reg'; P = $pp; N = 'CpuPriorityClass'; T = 'DWord'; Existia = $existia; V = $v0 })
    Show-Toast "$exe vai abrir sempre com prioridade $($script:PrioNomes[$val]). Feche e abra o programa para valer."
    Load-Prio
})
Add-Etapa '06_paginas_a'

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
  <Rectangle Canvas.Left="26" Canvas.Top="16" Width="68" Height="58" RadiusX="9" RadiusY="9" Fill="#20242B" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Rectangle x:Name="Brilho" Canvas.Left="38" Canvas.Top="27" Width="44" Height="36" RadiusX="6" RadiusY="6" Fill="{DynamicResource Ouro}">
    <Rectangle.Effect><BlurEffect Radius="14"/></Rectangle.Effect>
  </Rectangle>
  <Rectangle Canvas.Left="42" Canvas.Top="31" Width="36" Height="28" RadiusX="5" RadiusY="5" Fill="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="50" Canvas.Top="38" Width="20" Height="14" RadiusX="2" RadiusY="2" Fill="#17140E" Opacity="0.35"/>
</Canvas>
'@
    ram = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Brilho" Storyboard.TargetProperty="X" From="-30" To="130" Duration="0:0:2.2" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="4" Canvas.Top="22" Width="112" Height="40" RadiusX="4" RadiusY="4" Fill="#16291F" Stroke="#2F6B4C" StrokeThickness="1.5"/>
  <Rectangle Canvas.Left="11" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="28" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="45" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="66" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="83" Canvas.Top="28" Width="14" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="100" Canvas.Top="28" Width="12" Height="19" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="8" Canvas.Top="54" Width="104" Height="6" Fill="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="60" Canvas.Top="54" Width="6" Height="9" Fill="#16191E"/>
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
  <Rectangle Canvas.Left="2" Canvas.Top="14" Width="6" Height="58" RadiusX="2" RadiusY="2" Fill="#8B93A1"/>
  <Rectangle Canvas.Left="8" Canvas.Top="18" Width="108" Height="48" RadiusX="7" RadiusY="7" Fill="#20242B" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Ellipse Canvas.Left="20" Canvas.Top="24" Width="36" Height="36" Fill="#101216" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Path Canvas.Left="20" Canvas.Top="24" Width="36" Height="36" Data="M 18.0,18.0 Q 23.0,3.0 31.0,7.0 Q 25.0,13.0 18.0,18.0 Z M 18.0,18.0 Q 33.8,18.1 32.5,27.0 Q 24.9,23.1 18.0,18.0 Z M 18.0,18.0 Q 22.8,33.1 13.9,34.5 Q 15.3,26.2 18.0,18.0 Z M 18.0,18.0 Q 5.1,27.2 1.0,19.3 Q 9.4,17.9 18.0,18.0 Z M 18.0,18.0 Q 5.3,8.6 11.6,2.2 Q 15.4,9.8 18.0,18.0 Z" Fill="#5AA9F0" Opacity="0.85" RenderTransformOrigin="0.5,0.5">
    <Path.RenderTransform><RotateTransform x:Name="Fan1"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="34" Canvas.Top="38" Width="8" Height="8" Fill="#2E333D"/>
  <Ellipse Canvas.Left="66" Canvas.Top="24" Width="36" Height="36" Fill="#101216" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Path Canvas.Left="66" Canvas.Top="24" Width="36" Height="36" Data="M 18.0,18.0 Q 23.0,3.0 31.0,7.0 Q 25.0,13.0 18.0,18.0 Z M 18.0,18.0 Q 33.8,18.1 32.5,27.0 Q 24.9,23.1 18.0,18.0 Z M 18.0,18.0 Q 22.8,33.1 13.9,34.5 Q 15.3,26.2 18.0,18.0 Z M 18.0,18.0 Q 5.1,27.2 1.0,19.3 Q 9.4,17.9 18.0,18.0 Z M 18.0,18.0 Q 5.3,8.6 11.6,2.2 Q 15.4,9.8 18.0,18.0 Z" Fill="#5AA9F0" Opacity="0.85" RenderTransformOrigin="0.5,0.5">
    <Path.RenderTransform><RotateTransform x:Name="Fan2"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="80" Canvas.Top="38" Width="8" Height="8" Fill="#2E333D"/>
  <Rectangle Canvas.Left="30" Canvas.Top="66" Width="62" Height="6" RadiusX="1" RadiusY="1" Fill="{DynamicResource Ouro}"/>
</Canvas>
'@
    ssd = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Led" Storyboard.TargetProperty="Opacity" From="0.15" To="1" Duration="0:0:0.35" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="4" Canvas.Top="30" Width="110" Height="28" RadiusX="4" RadiusY="4" Fill="#20242B" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Ellipse Canvas.Left="1" Canvas.Top="39" Width="8" Height="10" Fill="#16191E"/>
  <Rectangle Canvas.Left="14" Canvas.Top="35" Width="20" Height="18" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="40" Canvas.Top="35" Width="30" Height="18" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <Rectangle Canvas.Left="74" Canvas.Top="35" Width="30" Height="18" RadiusX="2" RadiusY="2" Fill="#0B0C0F"/>
  <TextBlock Canvas.Left="45" Canvas.Top="38" Text="NVMe" FontSize="8" FontWeight="Bold" Foreground="#8B93A1"/>
  <Rectangle Canvas.Left="112" Canvas.Top="33" Width="6" Height="22" Fill="{DynamicResource Ouro}"/>
  <Ellipse x:Name="Led" Canvas.Left="20" Canvas.Top="24" Width="6" Height="6" Fill="#3DD68C">
    <Ellipse.Effect><DropShadowEffect BlurRadius="8" ShadowDepth="0" Color="#3DD68C" Opacity="0.9"/></Ellipse.Effect>
  </Ellipse>
</Canvas>
'@
    ssd25 = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Led" Storyboard.TargetProperty="Opacity" From="0.15" To="1" Duration="0:0:0.4" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="22" Canvas.Top="10" Width="76" Height="70" RadiusX="7" RadiusY="7" Fill="#20242B" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Rectangle Canvas.Left="32" Canvas.Top="22" Width="56" Height="30" RadiusX="4" RadiusY="4" Fill="#0B0C0F"/>
  <TextBlock Canvas.Left="47" Canvas.Top="29" Text="SSD" FontSize="12" FontWeight="Bold" Foreground="{DynamicResource Ouro}"/>
  <Rectangle Canvas.Left="34" Canvas.Top="62" Width="52" Height="6" RadiusX="1" RadiusY="1" Fill="#2E333D"/>
  <Ellipse x:Name="Led" Canvas.Left="86" Canvas.Top="61" Width="6" Height="6" Fill="#3DD68C">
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
  <Rectangle Canvas.Left="20" Canvas.Top="4" Width="80" Height="82" RadiusX="7" RadiusY="7" Fill="#20242B" Stroke="#3A404C" StrokeThickness="1.5"/>
  <Grid Canvas.Left="28" Canvas.Top="10" Width="56" Height="56" RenderTransformOrigin="0.5,0.5">
    <Grid.RenderTransform><RotateTransform x:Name="Prato"/></Grid.RenderTransform>
    <Ellipse Fill="#2E333D" Stroke="#3A404C" StrokeThickness="1"/>
    <Ellipse Margin="10" Stroke="#3A404C" StrokeThickness="0.8"/>
    <Path Data="M 28,4 A 24,24 0 0 1 50,20" Stroke="#8B93A1" StrokeThickness="1.4" Opacity="0.6"/>
    <Ellipse Width="12" Height="12" Fill="#16191E"/>
  </Grid>
  <Path Data="M 88,70 L 66,40" Stroke="{DynamicResource Ouro}" StrokeThickness="3.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" RenderTransformOrigin="0.88,0.89">
    <Path.RenderTransform><RotateTransform x:Name="Braco"/></Path.RenderTransform>
  </Path>
  <Ellipse Canvas.Left="84" Canvas.Top="66" Width="9" Height="9" Fill="{DynamicResource Ouro}"/>
  <TextBlock Canvas.Left="30" Canvas.Top="70" Text="HD" FontSize="10" FontWeight="Bold" Foreground="#8B93A1"/>
</Canvas>
'@
    sistema = @'
<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="120" Height="90">
  <Canvas.Triggers><EventTrigger RoutedEvent="Canvas.Loaded"><BeginStoryboard><Storyboard Timeline.DesiredFrameRate="30">
    <DoubleAnimation Storyboard.TargetName="Logo" Storyboard.TargetProperty="Opacity" From="0.45" To="1" Duration="0:0:1.4" AutoReverse="True" RepeatBehavior="Forever"/>
  </Storyboard></BeginStoryboard></EventTrigger></Canvas.Triggers>
  <Rectangle Canvas.Left="20" Canvas.Top="8" Width="80" Height="54" RadiusX="5" RadiusY="5" Fill="#101216" Stroke="#3A404C" StrokeThickness="3"/>
  <Canvas x:Name="Logo" Canvas.Left="49" Canvas.Top="24">
    <Canvas.Effect><DropShadowEffect BlurRadius="12" ShadowDepth="0" Color="#5AA9F0" Opacity="0.9"/></Canvas.Effect>
    <Rectangle Width="10" Height="10" Fill="#5AA9F0"/>
    <Rectangle Canvas.Left="12" Width="10" Height="10" Fill="#5AA9F0"/>
    <Rectangle Canvas.Top="12" Width="10" Height="10" Fill="#5AA9F0"/>
    <Rectangle Canvas.Left="12" Canvas.Top="12" Width="10" Height="10" Fill="#5AA9F0"/>
  </Canvas>
  <Path Data="M 12,64 L 108,64 L 116,74 L 4,74 Z" Fill="#2E333D"/>
  <Rectangle Canvas.Left="50" Canvas.Top="66" Width="20" Height="3" RadiusX="1.5" RadiusY="1.5" Fill="#8B93A1"/>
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
Add-Etapa '06b_pecas'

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
            $lib = [math]::Max([double]0, [double]$script:LimpAntes - [double]$depois)
            $script:UI.BtnRapLimpar.IsEnabled = $true
            Write-Historico 'Limpeza rápida' (Format-Bytes $lib); [void](Add-Diario 'Limpeza' 'Limpeza rápida' 'Arquivos apagados' '' (Format-Bytes $lib) 'ok' $null 'Temporários e caches não voltam (e não fazem falta).')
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
            $lib = [math]::Max([double]0, [double]$script:LimpAntes - [double]$depois)
            $script:LimpLib = $lib
            Write-Historico 'Limpeza' (Format-Bytes $lib); [void](Add-Diario 'Limpeza' 'Limpeza' 'Arquivos apagados' '' (Format-Bytes $lib) 'ok' $null 'Temporários e caches não voltam (e não fazem falta).')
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
# ---------- Vassoura animada (varre de um lado para o outro e levanta poeirinha) ----------
function Start-LixeiraAnim {
    $o = $script:UI
    $cv = $o.LixoCaindo
    Stop-Fx $cv
    $o.LixoOk.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $o.LixoOk.Opacity = 0
    $o.LixoTampa.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $o.LixoTampa.Opacity = 1
    # Vai e volta, como quem varre
    $va = New-Anim -16 16 430; $va.AutoReverse = $true; $va.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $ez = New-Object Windows.Media.Animation.SineEase; $ez.EasingMode = 'EaseInOut'; $va.EasingFunction = $ez
    $o.LixoGiro.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $va)
    # Poeirinha saindo da ponta da vassoura, alternando os lados a cada passada
    $cores = @('#8B93A1', '#AAB1BD', '#D9A441')
    $r = $script:Rnd
    for ($i = 0; $i -lt 8; $i++) {
        $p = New-Object Windows.Shapes.Ellipse
        $tam = 3 + $r.Next(3); $p.Width = $tam; $p.Height = $tam
        $p.Fill = Brush $cores[$r.Next($cores.Count)]; $p.Opacity = 0
        $tt = New-Object Windows.Media.TranslateTransform 0, 0; $p.RenderTransform = $tt
        [Windows.Controls.Canvas]::SetLeft($p, 30 + $r.Next(4)); [Windows.Controls.Canvas]::SetTop($p, 50 + $r.Next(4))
        [void]$cv.Children.Add($p)
        $lado = $(if ($i % 2) { 1 } else { -1 })
        $ini = [TimeSpan]::FromMilliseconds($i * 107)
        $dx = New-Anim 0 ($lado * (12 + $r.Next(9))) 860; $dx.BeginTime = $ini; $dx.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $sai = New-Object Windows.Media.Animation.QuadraticEase; $sai.EasingMode = 'EaseOut'; $dx.EasingFunction = $sai
        $dy = New-Anim 0 (-5 - $r.Next(8)) 860; $dy.BeginTime = $ini; $dy.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $op = New-AnimChaves @(0, 0.85, 0) @(0, 0.25, 1) 860; $op.BeginTime = $ini; $op.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        foreach ($par in @(@($tt, [Windows.Media.TranslateTransform]::XProperty, $dx), @($tt, [Windows.Media.TranslateTransform]::YProperty, $dy), @($p, [Windows.UIElement]::OpacityProperty, $op))) {
            [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($par[2], 40)
            $par[0].BeginAnimation($par[1], $par[2])
            [void]$cv.Tag.Add(@($par[0], $par[1]))
        }
    }
}
function Stop-LixeiraAnim {
    $o = $script:UI
    # Os lixinhos somem devagar em vez de sumir de uma vez
    $fd = New-Anim 1 0 320
    $fd.Add_Completed({ Stop-Fx $script:UI.LixoCaindo; $script:UI.LixoCaindo.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $script:UI.LixoCaindo.Opacity = 1 })
    $o.LixoCaindo.BeginAnimation([Windows.UIElement]::OpacityProperty, $fd)
    # A vassoura volta para a posição de descanso e dá lugar ao "pronto"
    $e = New-Object Windows.Media.Animation.BackEase; $e.EasingMode = 'EaseOut'; $e.Amplitude = 0.5
    $a = New-Anim $o.LixoGiro.Angle -14 420; $a.EasingFunction = $e
    $o.LixoGiro.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    $o.LixoTampa.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-AnimChaves @(1, 0.15, 0.15, 1) @(0, 0.12, 0.8, 1) 2200))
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
    # Guarda o DNS de cada adaptador antes (automático ou fixo) para dar para voltar certinho
    $antes = @(); $txtAntes = @()
    foreach ($a in (Get-AdaptadoresAtivos)) {
        $srv = @(); try { $srv = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction Stop).ServerAddresses) } catch {}
        $auto = $true
        try { $ns = Get-RegValue ('HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + $a.InterfaceGuid) 'NameServer'; if ($ns) { $auto = $false } } catch {}
        $antes += @{ Idx = $a.ifIndex; Servidores = $srv; Auto = $auto }
        $txtAntes += ('{0}: {1}' -f $a.Name, $(if ($auto) { 'automático (' + ($srv -join ', ') + ')' } else { $srv -join ', ' }))
    }
    foreach ($a in (Get-AdaptadoresAtivos)) {
        if ($servidores) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $servidores -ErrorAction SilentlyContinue }
        else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue }
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    Write-Historico 'DNS' $Rotulo
    [void](Add-Diario 'Rede' ('DNS ' + $Rotulo) 'Trocado' $txtAntes $Rotulo 'ok' @{ Tipo = 'dns'; Adaptadores = $antes })
    Load-Dns
    Show-Toast "DNS agora: $Rotulo."
}
$script:UI.BtnDnsCf.Add_Click({ Set-Dns @('1.1.1.1', '1.0.0.1') 'Cloudflare' })
$script:UI.BtnDnsGoogle.Add_Click({ Set-Dns @('8.8.8.8', '8.8.4.4') 'Google' })
$script:UI.BtnDnsAuto.Add_Click({ Set-Dns $null 'automático (do roteador)' })
$script:UI.BtnDnsFlush.Add_Click({ Clear-DnsClientCache -ErrorAction SilentlyContinue; Show-Toast 'Cache de DNS limpo.' })

# ---------------- PERFIS ----------------
function Set-Perfil($ids, [string]$Nome) {
    if (-not (Enter-Operacao ('Perfil ' + $Nome))) { return }
    try {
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
    } finally { Exit-Operacao }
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
$script:UI.BtnPerfOrig.Add_Click({ if (Confirmar 'Desfaz tudo o que o Cloud Boost aplicou nas otimizações.' 'Voltar ao Windows original?' 'Voltar ao original') { Set-Perfil @() 'Windows original' } })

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
            $dlg.Filter = 'Perfil Cloud Boost (*.json)|*.json'; $dlg.FileName = [IO.Path]::GetFileName($this.Tag)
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
    $dlg.Filter = 'Perfil Cloud Boost (*.json)|*.json'
    if ($dlg.ShowDialog() -ne $true) { return }
    try {
        $j = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $j.Nome -or $null -eq $j.Ids) { throw 'arquivo inválido' }
        Copy-Item -LiteralPath $dlg.FileName -Destination (Join-Path $script:PerfilDir ([IO.Path]::GetFileName($dlg.FileName))) -Force
        Load-Perfis
        Set-Status 'Perfil importado.'
    } catch { Avisar 'Esse arquivo não é um perfil do Cloud Boost.' 'Arquivo inválido' 'erro' }
})

# ---------------- RESTAURAÇÃO ----------------
function Load-HistoricoAntigo {
    $p = $script:UI.HistPanel
    $p.Children.Clear()
    $h = @(Get-Historico)
    if ($h.Count -eq 0) { $script:UI.HistAntigoCard.Visibility = 'Collapsed'; return }
    $script:UI.HistAntigoCard.Visibility = 'Visible'
    $ult = @($h | Select-Object -Last 60)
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

# ---------------- CENTRAL DE RESTAURAÇÃO ----------------
$script:CorCat = @{ 'Otimização' = '#5AA9F0'; 'Modo' = '#E5B256'; 'Energia' = '#F0B429'; 'Inicialização' = '#3DD68C'; 'Prioridade' = '#C08CF0'; 'Rede' = '#5AD6D6'; 'Apps' = '#F0616D'; 'Limpeza' = '#8B93A1'; 'Restauração' = '#8B93A1' }
function Format-Valor($v) {
    if ($null -eq $v -or [string]$v -eq '') { return '' }
    if ($v -is [array] -or $v -is [System.Collections.IEnumerable] -and $v -isnot [string]) { return ((@($v) | ForEach-Object { [string]$_ }) -join "`n") }
    return [string]$v
}
function New-LinhaDiario($e) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,6,0,6'
    foreach ($w in @('96', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
    $quando = ''; try { $quando = ([datetime]$e.data).ToString('dd/MM  HH:mm') } catch {}
    $t1 = New-Tb $quando 12 'Normal' '#6E7684'; $t1.VerticalAlignment = 'Top'; $t1.Margin = '0,2,0,0'
    $sp = New-Object Windows.Controls.StackPanel
    # Selo + título numa grade: o título quebra a linha em vez de ser cortado
    $topo = New-Object Windows.Controls.Grid
    foreach ($w in @('Auto', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $topo.ColumnDefinitions.Add($c) }
    $cor = $script:CorCat[[string]$e.cat]; if (-not $cor) { $cor = '#8B93A1' }
    $chip = New-Selo ([string]$e.cat) '#20242B' $cor; $chip.Margin = '0,0,8,0'; $chip.VerticalAlignment = 'Top'
    [void]$topo.Children.Add($chip)
    $tit = New-Tb ('{0}: {1}' -f $e.acao, $e.item) 13 'SemiBold' '#ECEEF2'; $tit.TextWrapping = 'Wrap'
    if ($e.desfeito) { $tit.Opacity = 0.55; $tit.TextDecorations = [Windows.TextDecorations]::Strikethrough }
    [Windows.Controls.Grid]::SetColumn($tit, 1)
    [void]$topo.Children.Add($tit)
    [void]$sp.Children.Add($topo)
    $a = Format-Valor $e.antes; $d = Format-Valor $e.depois
    if ($a -or $d) {
        $txt = ''
        if ($a) { $txt += 'Antes: ' + $a }
        if ($d) { if ($txt) { $txt += "`n" }; $txt += 'Depois: ' + $d }
        $det = New-Tb $txt 11.5 'Normal' '#8B93A1'; $det.Margin = '0,4,0,0'; $det.TextWrapping = 'Wrap'
        $det.FontFamily = New-Object Windows.Media.FontFamily 'Cascadia Mono, Consolas'
        [void]$sp.Children.Add($det)
    }
    $res = [string]$e.resultado
    if ($res -ne 'ok' -or $e.obs) {
        $cr = '#8B93A1'; $pre = ''
        if ($res -eq 'falhou') { $cr = '#F0616D'; $pre = 'Não deu certo. ' } elseif ($res -eq 'parcial') { $cr = '#F0B429'; $pre = 'Em parte. ' }
        $ob = New-Tb ($pre + [string]$e.obs) 11.5 'Normal' $cr; $ob.Margin = '0,3,0,0'; $ob.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($ob)
    }
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$g.Children.Add($t1); [void]$g.Children.Add($sp)
    if ($e.desfeito) {
        $x = New-Tb 'Desfeito' 12 'SemiBold' '#5AA9F0'
    } elseif ($e.desfazer) {
        $x = New-Btn 'Desfazer' $false $e { Invoke-DesfazerDiario @($this.Tag) ('"' + $this.Tag.item + '"') }
    } elseif ($e.cat -ne 'Restauração') {
        $x = New-Tb 'Não volta pelo app' 11.5 'Normal' '#6E7684'
    } else { $x = $null }
    if ($x) { $x.Margin = '14,0,0,0'; $x.VerticalAlignment = 'Top'; [Windows.Controls.Grid]::SetColumn($x, 2); [void]$g.Children.Add($x) }
    return $g
}
function Invoke-DesfazerDiario($Itens, [string]$Rotulo) {
    $lista = @($Itens | Where-Object { $_.desfazer -and -not $_.desfeito })
    if ($lista.Count -eq 0) { return }
    $txt = $(if ($lista.Count -eq 1) { 'Volta ' + $Rotulo + ' para como estava antes.' } else { ('Volta {0} alterações de {1} para como estavam, da mais nova para a mais antiga.' -f $lista.Count, $Rotulo) })
    if (-not (Confirmar $txt 'Desfazer?' 'Desfazer')) { return }
    if (-not (Enter-Operacao ('Desfazer ' + $Rotulo))) { return }
    $ok = 0; $falhou = 0
    try {
        foreach ($e in ($lista | Sort-Object { $_.data } -Descending)) { if (Undo-Diario $e) { $ok++ } else { $falhou++ } }
    } finally { Exit-Operacao }
    Update-EstadoTweaks
    try { Sync-Tweaks } catch {}
    Update-Score | Out-Null
    if ($script:Visitado['PagTweaks']) { Render-Tweaks }
    Load-Historico
    if ($falhou -gt 0) { Avisar ("$ok desfeito(s). $falhou não puderam voltar (provavelmente já tinham sido desfeitos de outro jeito).") 'Quase tudo' 'aviso' }
    else { Show-Toast $(if ($ok -eq 1) { 'Desfeito. Está como antes.' } else { "$ok alterações desfeitas." }) }
}
function Get-AssinaturaDiario {
    $a = ''
    foreach ($f in @($script:ArqDiario, $script:ArqDesfeitos)) {
        try { $i = [IO.FileInfo]$f; if ($i.Exists) { $a += [string]$i.Length + ':' + [string]$i.LastWriteTimeUtc.Ticks + '|' } else { $a += '0|' } } catch { $a += '?|' }
    }
    return $a + [string]$script:UI.RestFiltroVolta.IsChecked
}
function Load-Historico {
    $o = $script:UI
    $p = $o.DiarioPanel
    # Nada mudou desde a última vez: mantém a lista pronta (a página abre sem engasgo)
    $ass = Get-AssinaturaDiario
    if ($p.Children.Count -and $ass -eq $script:AssinaturaDiario) { return }
    $script:AssinaturaDiario = $ass
    $p.Children.Clear()
    $todas = @(Get-Diario 500)
    $volta = @($todas | Where-Object { $_.desfazer -and -not $_.desfeito })
    $o.RestResumo.Text = $(if ($todas.Count -eq 0) { 'Ainda não há alterações registradas. A partir de agora, cada mudança aparece aqui.' } else { ('{0} alterações registradas · {1} podem ser desfeitas. Pontos de restauração do Windows: {2}.' -f $todas.Count, $volta.Count, (Get-QtdPontosRestauracao)) })
    $lista = $todas
    if ($o.RestFiltroVolta.IsChecked) { $lista = $volta }
    [array]::Reverse($lista)
    $lista = @($lista | Select-Object -First 200)
    if ($lista.Count -eq 0) {
        $c = New-Card; $c.Child = New-Tb $(if ($todas.Count) { 'Nada para desfazer agora.' } else { 'Nada registrado ainda.' }) 13 'Normal' '#8B93A1'
        [void]$p.Children.Add($c)
    }
    # Agrupa as alterações feitas juntas (mesmo lote: Boost, perfil...) num cartão só
    $i = 0
    while ($i -lt $lista.Count) {
        $e = $lista[$i]
        $grupo = @($e); $j = $i + 1
        if ($e.lote) { while ($j -lt $lista.Count -and $lista[$j].lote -eq $e.lote) { $grupo += $lista[$j]; $j++ } }
        $c = New-Card
        $sp = New-Object Windows.Controls.StackPanel
        if ($e.lote -and $grupo.Count -gt 1) {
            $cab = New-Object Windows.Controls.DockPanel; $cab.Margin = '0,0,0,6'
            $pend = @($grupo | Where-Object { $_.desfazer -and -not $_.desfeito })
            if ($pend.Count -gt 1) {
                $bt = New-Btn ('Desfazer o conjunto (' + $pend.Count + ')') $true @{ G = $grupo; N = $e.loteNome } { Invoke-DesfazerDiario $this.Tag.G $this.Tag.N }
                [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$cab.Children.Add($bt)
            }
            $tt = New-Object Windows.Controls.StackPanel
            [void]$tt.Children.Add((New-Tb ([string]$e.loteNome) 14.5 'SemiBold' '#ECEEF2'))
            $quando = ''; try { $quando = ([datetime]$grupo[-1].data).ToString('dd/MM/yyyy HH:mm') } catch {}
            [void]$tt.Children.Add((New-Tb ('{0} · {1} alterações' -f $quando, $grupo.Count) 12 'Normal' '#8B93A1'))
            [void]$cab.Children.Add($tt)
            [void]$sp.Children.Add($cab)
            [void]$sp.Children.Add((New-Separador))
        }
        foreach ($x in $grupo) { [void]$sp.Children.Add((New-LinhaDiario $x)) }
        $c.Child = $sp
        [void]$p.Children.Add($c)
        $i = $j
    }
    Load-HistoricoAntigo
}
$script:UI.RestFiltroTudo.Add_Click({ Load-Historico })
$script:UI.RestFiltroVolta.Add_Click({ Load-Historico })
$script:UI.BtnRestExportar.Add_Click({
    try {
        $l = @('Registro de alterações do Cloud Boost - ' + (Get-Date).ToString('dd/MM/yyyy HH:mm'), '')
        foreach ($e in @(Get-Diario 5000)) {
            $l += ('[{0}] {1} | {2}: {3} | resultado: {4}{5}' -f $e.data, $e.cat, $e.acao, $e.item, $e.resultado, $(if ($e.desfeito) { ' | DESFEITO' } else { '' }))
            if (Format-Valor $e.antes) { $l += ('    antes:  ' + ((Format-Valor $e.antes) -replace "`n", ' ; ')) }
            if (Format-Valor $e.depois) { $l += ('    depois: ' + ((Format-Valor $e.depois) -replace "`n", ' ; ')) }
            if ($e.obs) { $l += ('    obs:    ' + $e.obs) }
        }
        $arq = Join-Path (Get-PastaSegura) ('Registro Cloud Boost ' + (Get-Date -Format 'dd-MM-yyyy HH-mm') + '.txt')
        [IO.File]::WriteAllLines($arq, $l, (New-Object Text.UTF8Encoding $true))
        Start-Process explorer.exe ('/select,"' + $arq + '"')
        Show-Toast ('Registro salvo em ' + (Split-Path $arq -Parent) + '.')
    } catch { Avisar ('Não consegui exportar: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
})
$script:UI.BtnRestUndoAll.Add_Click($script:BtnUndoAllAcao)
$script:UI.BtnRestPonto.Add_Click({
    $script:UI.BtnRestPonto.IsEnabled = $false
    Show-Toast 'Criando ponto de restauração...' 'info'
    Start-PontoRestauracao 'Cloud Boost - ponto manual' {
        param($ok)
        $script:UI.BtnRestPonto.IsEnabled = $true
        if ($ok) { Show-Toast 'Ponto de restauração criado.' } else { Avisar 'O Windows não conseguiu criar o ponto agora.' 'Não deu certo' 'aviso' }
    }
})
$script:UI.BtnRestRstrui.Add_Click({ Start-Process 'rstrui.exe' })
Add-Etapa '07_paginas_b'

# ================================================================
#  INSTALAR PROGRAMAS (cartões com logo, instalação dentro do app)
# ================================================================
$script:IconDir = Join-Path $script:DataDir 'icones3'
if (-not (Test-Path $script:IconDir)) { New-Item -ItemType Directory -Path $script:IconDir -Force | Out-Null }
$script:Tiles = @{}
$script:Instalados = @()
$script:Inst = [hashtable]::Synchronized(@{ Status = [hashtable]::Synchronized(@{}); Atual = ''; Feitos = 0; Total = 0; Fim = $true; Rodando = $false })
$script:Winget = $null
try { $script:Winget = (Get-Command winget -ErrorAction Stop).Source } catch {}

function Get-ArqIcone($item) { return (Join-Path $script:IconDir (($item.Id -replace '[^\w\.\-]', '_') + '.png')) }

$script:CoresLetra = @('#E5B256', '#5AA9F0', '#3DD68C', '#F0616D', '#9B6BFF', '#22C3DD')
function Set-IconeTile($t) {
    $arq = Get-ArqIcone $t.Item
    $t.Caixa.Child = $null
    if ((Test-Path $arq) -and (Get-Item $arq).Length -gt 150) {
        try {
            $bmp = New-Object Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit()
            $bmp.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bmp.UriSource = New-Object Uri $arq
            $bmp.EndInit()
            # O Google devolve um globo de 16 px quando não acha o logo: aí usamos a letra
            if ($bmp.PixelWidth -ge 32) {
                $img = New-Object Windows.Controls.Image
                $img.Source = $bmp; $img.Width = 26; $img.Height = 26; $img.Stretch = 'Uniform'
                $img.HorizontalAlignment = 'Center'; $img.VerticalAlignment = 'Center'
                [Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'HighQuality')
                $t.Caixa.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(246, 247, 249))
                $t.Caixa.Child = $img
                return
            }
        } catch {}
    }
    $i = [math]::Abs($t.Item.Nome.GetHashCode()) % $script:CoresLetra.Count
    $cor = $script:CoresLetra[$i]
    $t.Caixa.Background = Brush '#20242B'
    $letra = New-Tb ($t.Item.Nome.Substring(0, 1).ToUpper()) 18 'Bold' $cor
    $letra.HorizontalAlignment = 'Center'; $letra.VerticalAlignment = 'Center'
    $t.Caixa.Child = $letra
}

function Set-VisualTile($t) {
    $st = $script:Inst.Status[$t.Item.Id]
    $txt = $t.Item.Cat; $cor = '#6E7684'
    $borda = '#23272F'; $fundo = '#16191E'; $marca = 'Collapsed'
    if ($t.Sel) { $borda = '#D9A441'; $fundo = '#1E1B14'; $marca = 'Visible'; $txt = 'Marcado para instalar'; $cor = '#E5B256' }
    if ($script:Instalados -contains $t.Item.Id) { $txt = 'Instalado'; $cor = '#3DD68C' }
    switch -Wildcard ($st) {
        'fila'       { $txt = 'Na fila'; $cor = '#8B93A1' }
        'instalando' { $txt = 'Instalando...'; $cor = '#E5B256'; $borda = '#D9A441' }
        'ok'         { $txt = 'Instalado agora'; $cor = '#3DD68C'; $borda = '#2F6B4C'; $marca = 'Collapsed' }
        'ja'         { $txt = 'Já estava instalado'; $cor = '#3DD68C'; $marca = 'Collapsed' }
        'erro*'      { $txt = 'Falhou (' + ($st -replace '^erro:', '') + ')'; $cor = '#F0616D'; $borda = '#6B2F36'; $marca = 'Collapsed' }
    }
    $t.Status.Text = $txt; $t.Status.Foreground = Brush $cor
    $t.Borda.BorderBrush = Brush $borda; $t.Borda.Background = Brush $fundo
    $t.Marca.Visibility = $marca
}

function Render-Catalogo {
    $p = $script:UI.CatalogoPanel
    $p.Children.Clear()
    $script:Tiles = @{}
    if (-not $script:Winget) {
        $script:UI.TxtWinget.Text = 'O winget não foi encontrado. Instale o "Instalador de Aplicativo" (App Installer) pela Microsoft Store e abra o Cloud Boost de novo.'
    }
    $cats = @(); foreach ($c in $script:Catalogo) { if ($cats -notcontains $c.Cat) { $cats += $c.Cat } }
    foreach ($cat in $cats) {
        $h = New-Tb $cat.ToUpper() 11 'Bold' '#7D8594'; $h.Margin = '2,18,0,10'; $h.Tag = $cat
        [void]$p.Children.Add($h)
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Tag = $cat; $wp.Margin = '0,0,-10,0'
        foreach ($c in @($script:Catalogo | Where-Object { $_.Cat -eq $cat })) {
            $b = New-Object Windows.Controls.Border
            $b.Width = 222; $b.Height = 70; $b.CornerRadius = '14'; $b.BorderThickness = '1.5'
            $b.Margin = '0,0,10,10'; $b.Padding = '12,0'; $b.Cursor = 'Hand'
            $g = New-Object Windows.Controls.Grid
            $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = 'Auto'
            $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = '*'
            $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
            $caixa = New-Object Windows.Controls.Border
            $caixa.Width = 42; $caixa.Height = 42; $caixa.CornerRadius = '11'; $caixa.Background = Brush '#22262E'
            $caixa.VerticalAlignment = 'Center'
            $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '12,0,0,0'; $sp.VerticalAlignment = 'Center'
            $nome = New-Tb $c.Nome 13.5 'SemiBold'; $nome.TextWrapping = 'NoWrap'; $nome.TextTrimming = 'CharacterEllipsis'
            $status = New-Tb $c.Cat 11.5 'Normal' '#6E7684'; $status.TextWrapping = 'NoWrap'; $status.TextTrimming = 'CharacterEllipsis'
            [void]$sp.Children.Add($nome); [void]$sp.Children.Add($status)
            [Windows.Controls.Grid]::SetColumn($sp, 1)
            $marca = New-Object Windows.Controls.Border
            $marca.Width = 18; $marca.Height = 18; $marca.CornerRadius = '9'; $marca.Background = $script:W.FindResource('Ouro')
            $marca.HorizontalAlignment = 'Right'; $marca.VerticalAlignment = 'Top'; $marca.Margin = '0,8,-4,0'
            $v = New-Icone 0xE73E 10 '#17140E'; $v.HorizontalAlignment = 'Center'; $v.VerticalAlignment = 'Center'
            $marca.Child = $v
            [Windows.Controls.Grid]::SetColumnSpan($marca, 2)
            [void]$g.Children.Add($caixa); [void]$g.Children.Add($sp); [void]$g.Children.Add($marca)
            $b.Child = $g
            $b.Tag = $c.Id
            $b.Add_MouseLeftButtonUp({
                $t = $script:Tiles[$this.Tag]
                if ($script:Inst.Rodando) { return }
                if ($script:Instalados -contains $t.Item.Id) { Show-Toast ($t.Item.Nome + ' já está instalado. Para atualizar, use "Atualizar tudo".') 'info'; return }
                $t.Sel = -not $t.Sel
                $script:Inst.Status.Remove($t.Item.Id)
                Set-VisualTile $t
                Update-ContaSelecao
            })
            $t = @{ Item = $c; Borda = $b; Caixa = $caixa; Status = $status; Marca = $marca; Sel = $false }
            $script:Tiles[$c.Id] = $t
            Set-IconeTile $t
            Set-VisualTile $t
            [void]$wp.Children.Add($b)
        }
        [void]$p.Children.Add($wp)
        Set-LarguraAuto $wp 222 10
    }
    Update-ContaSelecao
    Start-BaixarIcones
    Start-VerInstalados
}

function Update-ContaSelecao {
    $n = @($script:Tiles.Values | Where-Object { $_.Sel }).Count
    if ($n -gt 0) { $script:UI.BtnInstSel.Content = "Instalar selecionados ($n)" } else { $script:UI.BtnInstSel.Content = 'Instalar selecionados' }
}

# Logos: baixados uma vez e guardados em %LOCALAPPDATA%\MisaControl\icones
$script:WorkIcones = {
    param($lista)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $ok = @()
    foreach ($i in $lista) {
        try { $wc.DownloadFile(('https://www.google.com/s2/favicons?domain={0}&sz=256' -f $i.Dom), $i.Arq); $ok += $i.Id } catch {}
    }
    return @{ Ok = $ok }
}
function Start-BaixarIcones {
    $faltam = @()
    foreach ($t in $script:Tiles.Values) {
        $arq = Get-ArqIcone $t.Item
        if (-not (Test-Path $arq) -and $t.Item.Dom) { $faltam += @{ Id = $t.Item.Id; Dom = $t.Item.Dom; Arq = $arq } }
    }
    if ($faltam.Count -eq 0) { return }
    Start-Async -Work $script:WorkIcones -Arg $faltam -Done {
        param($r)
        if ($r) { foreach ($id in $r.Ok) { if ($script:Tiles.ContainsKey($id)) { Set-IconeTile $script:Tiles[$id] } } }
    }
}

# Descobre o que já está instalado (winget export)
$script:WorkInstalados = {
    param($wg)
    $tmp = Join-Path $env:TEMP ('misa_lista_' + [guid]::NewGuid().ToString('N') + '.json')
    try {
        $p = Start-Process -FilePath $wg -ArgumentList @('export', '-o', "`"$tmp`"", '--accept-source-agreements') -WindowStyle Hidden -Wait -PassThru
        if (-not (Test-Path $tmp)) { return @{ Ids = @() } }
        $j = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8 | ConvertFrom-Json
        $ids = @()
        foreach ($s in @($j.Sources)) { foreach ($pk in @($s.Packages)) { $ids += [string]$pk.PackageIdentifier } }
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        return @{ Ids = $ids }
    } catch { return @{ Ids = @() } }
}
function Start-VerInstalados {
    if (-not $script:Winget) { return }
    $script:UI.TxtWinget.Foreground = Brush '#8B93A1'
    $script:UI.TxtWinget.Text = 'Verificando o que já está instalado...'
    Start-Async -Work $script:WorkInstalados -Arg $script:Winget -Done {
        param($r)
        $script:UI.TxtWinget.Text = ''
        if ($r) { $script:Instalados = @($r.Ids) }
        foreach ($t in $script:Tiles.Values) {
            if ($script:Instalados -contains $t.Item.Id) { $t.Sel = $false }
            Set-VisualTile $t
        }
        Update-ContaSelecao
    }
}

$script:UI.TxtBusca.Add_TextChanged({
    $q = $this.Text.Trim().ToLower()
    if ($q) { $script:UI.BuscaDica.Visibility = 'Collapsed' } else { $script:UI.BuscaDica.Visibility = 'Visible' }
    foreach ($el in $script:UI.CatalogoPanel.Children) {
        if ($el -is [Windows.Controls.WrapPanel]) {
            $vis = 0
            foreach ($b in $el.Children) {
                $t = $script:Tiles[$b.Tag]
                if (-not $q -or $t.Item.Nome.ToLower().Contains($q)) { $b.Visibility = 'Visible'; $vis++ } else { $b.Visibility = 'Collapsed' }
            }
            if ($vis -gt 0) { $el.Visibility = 'Visible' } else { $el.Visibility = 'Collapsed' }
        }
    }
    foreach ($el in $script:UI.CatalogoPanel.Children) {
        if ($el -is [Windows.Controls.TextBlock]) {
            $wp = $script:UI.CatalogoPanel.Children | Where-Object { $_ -is [Windows.Controls.WrapPanel] -and $_.Tag -eq $el.Tag } | Select-Object -First 1
            $el.Visibility = $wp.Visibility
        }
    }
})

$script:UI.BtnInstEss.Add_Click({
    if ($script:Inst.Rodando) { return }
    foreach ($t in $script:Tiles.Values) {
        $t.Sel = (($script:CatalogoEssenciais -contains $t.Item.Id) -and -not ($script:Instalados -contains $t.Item.Id))
        Set-VisualTile $t
    }
    Update-ContaSelecao
})
$script:UI.BtnInstNenhum.Add_Click({
    if ($script:Inst.Rodando) { return }
    foreach ($t in $script:Tiles.Values) { $t.Sel = $false; Set-VisualTile $t }
    Update-ContaSelecao
})

# ---- Fila de instalação (winget escondido, um programa por vez) ----
$script:WorkInstalar = {
    param($a)
    $st = $a.Inst
    $ja = @(-1978335189, -1978335135, -1978334963, -1978334965)
    foreach ($i in $a.Itens) { $st.Status[$i.Id] = 'fila' }
    foreach ($i in $a.Itens) {
        $st.Status[$i.Id] = 'instalando'; $st.Atual = $i.Nome
        $args2 = @('install', '--id', $i.Id, '-e', '--silent', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
        if ($i.Src) { $args2 += @('--source', $i.Src) }
        try {
            $p = Start-Process -FilePath $a.Wg -ArgumentList $args2 -WindowStyle Hidden -Wait -PassThru
            $code = [int]$p.ExitCode
            if ($code -eq 0 -or $code -eq 3010) { $st.Status[$i.Id] = 'ok' }
            elseif ($ja -contains $code) { $st.Status[$i.Id] = 'ja' }
            else { $st.Status[$i.Id] = 'erro:' + ('0x{0:X8}' -f $code) }
        } catch { $st.Status[$i.Id] = 'erro:sem winget' }
        $st.Feitos = $st.Feitos + 1
    }
    $st.Fim = $true
    return @{ Ok = $true }
}
function Start-Instalacao($itens) {
    if (-not $script:Winget) { Avisar 'O winget não foi encontrado neste PC. Instale o "Instalador de Aplicativo" pela Microsoft Store.' 'Falta o winget' 'erro'; return }
    if ($script:Inst.Rodando) { return }
    $script:Inst.Rodando = $true; $script:Inst.Fim = $false
    $script:Inst.Feitos = 0; $script:Inst.Total = $itens.Count; $script:Inst.Atual = ''
    $script:Inst.Status.Clear()
    foreach ($i in $itens) { $script:Inst.Status[$i.Id] = 'fila' }
    $script:UI.InstProgresso.Visibility = 'Visible'
    $script:UI.BtnInstSel.IsEnabled = $false
    foreach ($t in $script:Tiles.Values) { Set-VisualTile $t }
    Write-Historico 'Instalação' (($itens | ForEach-Object { $_.Nome }) -join ', ')
    $lista = @($itens | ForEach-Object { @{ Id = $_.Id; Nome = $_.Nome; Src = $_.Src } })
    Start-Async -Work $script:WorkInstalar -Arg @{ Inst = $script:Inst; Itens = $lista; Wg = $script:Winget } -Done {
        param($r)
        Update-ProgressoInstalacao
        $script:Inst.Rodando = $false
        $script:UI.BtnInstSel.IsEnabled = $true
        $ok = @($script:Inst.Status.Values | Where-Object { $_ -eq 'ok' -or $_ -eq 'ja' }).Count
        $falhas = @($script:Inst.Status.GetEnumerator() | Where-Object { [string]$_.Value -like 'erro*' })
        foreach ($t in $script:Tiles.Values) {
            $s = $script:Inst.Status[$t.Item.Id]
            if ($s -eq 'ok' -or $s -eq 'ja') { $t.Sel = $false; if ($script:Instalados -notcontains $t.Item.Id) { $script:Instalados += $t.Item.Id } }
            Set-VisualTile $t
        }
        Update-ContaSelecao
        $script:UI.TxtInstAtual.Text = 'Instalação concluída'
        if ($falhas.Count -eq 0) { Show-Toast "Pronto! $ok programas instalados." }
        else {
            $nomes = ($falhas | ForEach-Object { $script:Tiles[$_.Key].Item.Nome }) -join ', '
            Avisar "$ok instalados. Não deu certo: $nomes.`n`nTente de novo daqui a pouco (às vezes o site do programa está fora do ar) ou instale manualmente." 'Alguns programas falharam' 'aviso'
        }
    }
}
function Update-ProgressoInstalacao {
    $st = $script:Inst
    if ($st.Total -le 0) { return }
    $script:UI.BarInst.Value = 100 * $st.Feitos / $st.Total
    $script:UI.TxtInstConta.Text = ('{0} de {1}' -f [math]::Min($st.Feitos + 1, $st.Total), $st.Total)
    if ($st.Atual) { $script:UI.TxtInstAtual.Text = 'Instalando ' + $st.Atual + '...' }
    foreach ($t in $script:Tiles.Values) { if ($st.Status.ContainsKey($t.Item.Id)) { Set-VisualTile $t } }
}
$script:TimerInst = New-Object Windows.Threading.DispatcherTimer
$script:TimerInst.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerInst.Add_Tick({ if ($script:Inst.Rodando -and $script:PaginaAtual -eq 'PagInstalar') { Update-ProgressoInstalacao } })

function Get-SelecaoInstalar { return @($script:Tiles.Values | Where-Object { $_.Sel } | ForEach-Object { $_.Item }) }
$script:UI.BtnInstSel.Add_Click({
    $sel = Get-SelecaoInstalar
    if ($sel.Count -eq 0) { Avisar 'Clique nos cartões dos programas que você quer para marcar.' 'Nenhum programa marcado' 'aviso'; return }
    Start-Instalacao $sel
})
$script:UI.BtnInstUpgrade.Add_Click({
    if (-not $script:Winget) { Avisar 'O winget não foi encontrado neste PC.' 'Falta o winget' 'erro'; return }
    $cmd = "& '$($script:Winget)' upgrade --all --silent --accept-source-agreements --accept-package-agreements --include-unknown --disable-interactivity"
    [void](Start-Tarefa 'Atualizando todos os programas' $cmd)
})

# ---- Windows recém-formatado ----
function Invoke-Recomendados {
    $n = 0
    foreach ($t in (Get-TweaksRec)) {
        if (-not (Test-Tweak $t)) { try { Invoke-Tweak $t; $n++ } catch {} }
    }
    return $n
}
function Complete-PosFormatacao {
    $o = $script:UI
    $o.BoostBarra.Value = 100
    if ($script:PosSel.Count -gt 0) {
        Add-BoostLinha "Instalação de $($script:PosSel.Count) programas iniciada" 'info'
        Start-Instalacao $script:PosSel
        $o.BoostNota.Text = 'Os programas estão sendo instalados um por um. Acompanhe o progresso aqui em Instalar programas.'
    } else { $o.BoostNota.Text = 'Nenhum programa estava marcado para instalar.' }
    $o.BoostTitulo.Text = 'Windows preparado'
    $o.BoostSub.Text = 'Base pronta. Reinicie quando puder.'
    $o.BoostEtapa.Text = ''
    $o.BtnBoostOk.Visibility = 'Visible'
    Write-Historico 'Windows preparado' ("{0} programas" -f $script:PosSel.Count)
}
Add-Etapa '07b_instalar'

# ================================================================
#  TESTE DE VELOCIDADE (velocímetro no estilo Speedtest)
# ================================================================
$script:VelEscala = @(0, 5, 10, 25, 50, 100, 250, 500, 1000)
$script:ArqVel = Join-Path $script:DataDir 'velocidade.csv'
$script:Vel = [hashtable]::Synchronized(@{ Fase = ''; Mbps = 0.0; Fim = $true })
$script:VelAtual = 0.0

function Get-FracVel([double]$v) {
    $e = $script:VelEscala
    if ($v -le 0) { return 0 }
    for ($i = 0; $i -lt $e.Count - 1; $i++) {
        if ($v -lt $e[$i + 1]) { return ($i + ($v - $e[$i]) / ($e[$i + 1] - $e[$i])) / ($e.Count - 1) }
    }
    return 1
}
function Initialize-Velocimetro {
    $c = $script:UI.VelCanvas
    $c.Children.Clear()
    $n = $script:VelEscala.Count
    for ($i = 0; $i -lt $n; $i++) {
        $ang = (150 + 240 * $i / ($n - 1)) * [math]::PI / 180
        $x = 190 + 106 * [math]::Cos($ang); $y = 180 + 106 * [math]::Sin($ang)
        $t = New-Tb ([string]$script:VelEscala[$i]) 12 'SemiBold' '#8B93A1'
        $t.Width = 40; $t.TextAlignment = 'Center'
        [Windows.Controls.Canvas]::SetLeft($t, $x - 20); [Windows.Controls.Canvas]::SetTop($t, $y - 9)
        [void]$c.Children.Add($t)
    }
    $script:UI.VelTrilho.Data = Get-ArcoGeo 190 180 140 150 240
    # Arco inteiro desenhado uma vez; o "quanto aparece" é animado pelo tracejado (60 quadros, sem redesenhar)
    $script:VelArcoLen = (140 * 240 * [math]::PI / 180) / 18
    $a = $script:UI.VelArco
    $a.Data = Get-ArcoGeo 190 180 140 150 240
    $a.StrokeDashCap = 'Round'
    $dc = New-Object Windows.Media.DoubleCollection; $dc.Add($script:VelArcoLen); $dc.Add(200); $a.StrokeDashArray = $dc
    $a.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null); $a.StrokeDashOffset = $script:VelArcoLen
    $a.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $a.Opacity = 0
    $script:UI.VelPonteiro.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
    $script:UI.VelPonteiro.RenderTransform.Angle = 150
}

$script:WorkVelocidade = {
    param($s)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
    $ref = 'https://speed.cloudflare.com/'
    try {
        $s.Fase = 'ping'
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Headers['User-Agent'] = $ua
            $wc.Headers['Referer'] = $ref
            $wc.Encoding = [Text.Encoding]::UTF8
            $m = $wc.DownloadString('https://speed.cloudflare.com/meta') | ConvertFrom-Json
            $s.Isp = [string]$m.asOrganization
            $s.Local = (@($m.city, $m.region, $m.colo) | Where-Object { $_ }) -join ' · '
        } catch {}
        $p = New-Object System.Net.NetworkInformation.Ping
        $t = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt 12; $i++) {
            try { $r = $p.Send('1.1.1.1', 1500); if ($r.Status -eq 'Success') { [void]$t.Add([double]$r.RoundtripTime) } } catch {}
            Start-Sleep -Milliseconds 80
        }
        if ($t.Count -gt 0) {
            $s.Ping = ($t | Measure-Object -Minimum).Minimum
            $j = 0.0; for ($k = 1; $k -lt $t.Count; $k++) { $j += [math]::Abs($t[$k] - $t[$k - 1]) }
            if ($t.Count -gt 1) { $s.Jitter = $j / ($t.Count - 1) } else { $s.Jitter = 0 }
        }

        # Download: 9 segundos, descartando o primeiro (aquecimento da conexão)
        $s.Fase = 'download'; $s.Mbps = 0
        $buf = New-Object byte[] 131072
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $total = 0L; $base = 0L; $tBase = 0.0; $ult = 0
        while ($sw.Elapsed.TotalSeconds -lt 9) {
            $req = [Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000')
            $req.UserAgent = $ua; $req.Referer = $ref; $req.Timeout = 15000; $req.ReadWriteTimeout = 15000
            $resp = $req.GetResponse(); $st = $resp.GetResponseStream()
            while (($n = $st.Read($buf, 0, $buf.Length)) -gt 0) {
                $total += $n
                $seg = $sw.Elapsed.TotalSeconds
                if ($base -eq 0 -and $seg -ge 1) { $base = $total; $tBase = $seg }
                if ($sw.ElapsedMilliseconds - $ult -ge 120) {
                    $ult = $sw.ElapsedMilliseconds
                    if ($base -gt 0 -and $seg - $tBase -gt 0.2) { $s.Mbps = ($total - $base) * 8 / ($seg - $tBase) / 1e6 } else { $s.Mbps = $total * 8 / [math]::Max(0.05, $seg) / 1e6 }
                }
                if ($seg -ge 9) { break }
            }
            $st.Close(); $resp.Close()
        }
        $seg = $sw.Elapsed.TotalSeconds
        if ($base -gt 0) { $s.Down = ($total - $base) * 8 / ($seg - $tBase) / 1e6 } else { $s.Down = $total * 8 / $seg / 1e6 }
        $s.Mbps = $s.Down

        # Upload: blocos de 4 MB durante 8 segundos
        $s.Fase = 'upload'; $s.Mbps = 0
        $bloco = New-Object byte[] 65536
        (New-Object Random).NextBytes($bloco)
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $total = 0L; $ult = 0
        while ($sw.Elapsed.TotalSeconds -lt 8) {
            $req = [Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__up')
            $req.Method = 'POST'; $req.UserAgent = $ua; $req.Referer = $ref; $req.ContentType = 'application/octet-stream'
            $req.ContentLength = 64 * $bloco.Length; $req.AllowWriteStreamBuffering = $false; $req.Timeout = 20000
            $rs = $req.GetRequestStream()
            for ($k = 0; $k -lt 64; $k++) {
                $rs.Write($bloco, 0, $bloco.Length)
                $total += $bloco.Length
                if ($sw.ElapsedMilliseconds - $ult -ge 120) { $ult = $sw.ElapsedMilliseconds; $s.Mbps = $total * 8 / $sw.Elapsed.TotalSeconds / 1e6 }
            }
            $rs.Close()
            try { $req.GetResponse().Close() } catch {}
        }
        $s.Up = $total * 8 / $sw.Elapsed.TotalSeconds / 1e6
        $s.Mbps = $s.Up
        $s.Fase = 'fim'
    } catch { $s.Erro = $_.Exception.Message }
    $s.Fim = $true
    return @{ Ok = $true }
}

# O WPF desliza o ponteiro e o arco até a leitura nova (o PowerShell só dá o alvo)
function Move-Ponteiro([double]$f) {
    $dur = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(180))
    $an = New-Object Windows.Media.Animation.DoubleAnimation; $an.To = 150 + 240 * $f; $an.Duration = $dur
    $script:UI.VelPonteiro.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $an)
    $ar = $script:UI.VelArco
    $ad = New-Object Windows.Media.Animation.DoubleAnimation; $ad.To = $script:VelArcoLen * (1 - $f); $ad.Duration = $dur
    $ar.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $ad)
    # Zerado: o arco some (senão a ponta arredondada fica como uma bolinha parada)
    $ao = New-Object Windows.Media.Animation.DoubleAnimation; $ao.Duration = $dur
    if ($f -le 0.004) { $ao.To = 0 } else { $ao.To = 1 }
    $ar.BeginAnimation([Windows.UIElement]::OpacityProperty, $ao)
}
$script:TimerVel = New-Object Windows.Threading.DispatcherTimer
$script:TimerVel.Interval = [TimeSpan]::FromMilliseconds(160)
$script:TimerVel.Add_Tick({
    $s = $script:Vel
    $alvo = 0.0
    if ($s.Fase -eq 'download' -or $s.Fase -eq 'upload') { $alvo = [double]$s.Mbps }
    $script:VelAtual += ($alvo - $script:VelAtual) * 0.3
    Move-Ponteiro (Get-FracVel $script:VelAtual)
    $v = $script:VelAtual
    if ($v -lt 100) { $script:UI.VelNumero.Text = ('{0:N1}' -f $v) } else { $script:UI.VelNumero.Text = ('{0:N0}' -f $v) }
    switch ($s.Fase) {
        'ping'     { $script:UI.VelFase.Text = 'MEDINDO O PING...' }
        'download' { $script:UI.VelFase.Text = '↓  DOWNLOAD  ·  Mbps'; $script:UI.VelArco.Stroke = Brush '#D9A441' }
        'upload'   { $script:UI.VelFase.Text = '↑  UPLOAD  ·  Mbps'; $script:UI.VelArco.Stroke = Brush '#9B6BFF' }
    }
    if ($null -ne $s.Ping) { $script:UI.VelPing.Text = ('{0:N0}' -f $s.Ping); $script:UI.VelJitter.Text = ('{0:N1}' -f $s.Jitter) }
    if ($null -ne $s.Down) { $script:UI.VelDown.Text = ('{0:N1}' -f $s.Down) }
    if ($null -ne $s.Up) { $script:UI.VelUp.Text = ('{0:N1}' -f $s.Up) }
    if ($s.Isp) { $script:UI.VelIsp.Text = 'Provedor: ' + $s.Isp }
    if ($s.Local) { $script:UI.VelLocal.Text = 'Servidor: Cloudflare · ' + $s.Local }
    if ($s.Fim -and $script:VelAtual -lt 0.3) { $this.Stop(); Move-Ponteiro 0; $script:UI.VelNumero.Text = '0'; Show-VelPronto }
})
# Depois do teste o ponteiro volta a zero e o botão Iniciar reaparece; os resultados ficam ao lado
function Show-VelPronto {
    $o = $script:UI
    $o.BtnVelDeNovo.Visibility = 'Collapsed'
    $o.VelFase.Text = 'PRONTO PARA TESTAR DE NOVO'
    $o.BtnVelIniciar.Opacity = 0
    $o.BtnVelIniciar.Visibility = 'Visible'
    $a = New-Anim 0 1 380
    $a.FillBehavior = 'Stop'
    $a.Add_Completed({ $script:UI.BtnVelIniciar.Opacity = 1 })
    $o.BtnVelIniciar.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    Set-PulsoVel $true
}

function Start-Velocidade {
    if (-not $script:Vel.Fim) { return }
    if (-not $script:Visitado['PagVelocidade']) { Initialize-Velocimetro; $script:Visitado['PagVelocidade'] = $true }
    foreach ($k in @('Down', 'Up', 'Ping', 'Jitter', 'Isp', 'Local', 'Erro')) { $script:Vel.Remove($k) }
    $script:Vel.Fase = 'ping'; $script:Vel.Mbps = 0.0; $script:Vel.Fim = $false
    $o = $script:UI
    Set-PulsoVel $false; $o.BtnVelIniciar.Visibility = 'Collapsed'; $o.BtnVelDeNovo.Visibility = 'Collapsed'
    foreach ($t in @($o.VelDown, $o.VelUp, $o.VelPing, $o.VelJitter)) { $t.Text = '-' }
    $o.VelVeredito.Text = ''
    $o.VelBomPara.Children.Clear()
    $script:VelAtual = 0.0
    $script:TimerVel.Start()
    Start-Async -Work $script:WorkVelocidade -Arg $script:Vel -Done {
        param($r)
        $s = $script:Vel; $o = $script:UI
        $s.Fase = 'fim'
        if ($s.Erro -and $null -eq $s.Down) {
            $o.VelVeredito.Text = 'Não deu para medir: ' + $s.Erro
            $o.VelVeredito.Foreground = Brush '#F0616D'
            return
        }
        $d = [double]$s.Down; $u = [double]$s.Up; $pg = [double]$s.Ping
        $txt = 'Lenta: vídeos e downloads vão sofrer.'
        if ($d -ge 25) { $txt = 'Boa para o dia a dia e vídeos em HD.' }
        if ($d -ge 100) { $txt = 'Ótima: dá conta de jogos, streaming em 4K e chamadas ao mesmo tempo.' }
        if ($pg -gt 60) { $txt += ' O ping está alto para jogos online.' }
        if ($u -lt 5) { $txt += ' Upload baixo atrapalha lives e chamadas de vídeo.' }
        $o.VelVeredito.Text = $txt
        $o.VelVeredito.Foreground = Brush '#E5B256'
        Show-BomPara $d $u $pg ([double]$s.Jitter)
        $linha = [pscustomobject]@{ Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Down = ('{0:N1}' -f $d); Up = ('{0:N1}' -f $u); Ping = ('{0:N0}' -f $pg); Jitter = ('{0:N1}' -f [double]$s.Jitter); Isp = [string]$s.Isp }
        try { $linha | Export-Csv -LiteralPath $script:ArqVel -Append -NoTypeInformation -Encoding UTF8 } catch {}
        Write-Historico 'Teste de velocidade' ("Download {0} Mbps · Upload {1} Mbps · Ping {2} ms" -f $linha.Down, $linha.Up, $linha.Ping)
        Load-VelHist
        Show-Toast ("Internet: ↓ {0} Mbps  ·  ↑ {1} Mbps  ·  ping {2} ms" -f $linha.Down, $linha.Up, $linha.Ping)
    }
}
function Load-VelHist {
    $p = $script:UI.VelHist
    $p.Children.Clear()
    $h = @(); if (Test-Path $script:ArqVel) { try { $h = @(Import-Csv -LiteralPath $script:ArqVel -Encoding UTF8) } catch {} }
    if ($h.Count -gt 0) { $u = $h[$h.Count - 1]; $script:UI.TxtNet.Text = ("↓ {0}  ·  ↑ {1} Mbps" -f $u.Down, $u.Up) }
    if ($h.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum teste ainda.' 13 'Normal' '#8B93A1')); return }
    $ult = @($h | Select-Object -Last 8); [array]::Reverse($ult)
    foreach ($l in $ult) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,4,0,4'
        foreach ($w in @('150', '140', '140', '100', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $cols = @(
            (New-Tb $l.Data 12.5 'Normal' '#6E7684'),
            (New-Tb ('↓ ' + $l.Down + ' Mbps') 13 'SemiBold'),
            (New-Tb ('↑ ' + $l.Up + ' Mbps') 13 'SemiBold'),
            (New-Tb ($l.Ping + ' ms') 13 'Normal' '#C9CED8'),
            (New-Tb (Repair-Texto $l.Isp) 12.5 'Normal' '#8B93A1'))
        for ($i = 0; $i -lt $cols.Count; $i++) { [Windows.Controls.Grid]::SetColumn($cols[$i], $i); [void]$g.Children.Add($cols[$i]) }
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnVelIniciar.Add_Click({ Start-Velocidade })
$script:UI.BtnVelDeNovo.Add_Click({ Start-Velocidade })

# Texto salvo com acentuação quebrada (ex.: TELEFÃ”NICA) volta ao normal
function Repair-Texto([string]$t) {
    if ($t -and $t -match 'Ã|Â') {
        try { return [Text.Encoding]::UTF8.GetString([Text.Encoding]::GetEncoding(1252).GetBytes($t)) } catch {}
    }
    return $t
}
# O que dá para fazer com essa internet
function Show-BomPara([double]$D, [double]$U, [double]$P, [double]$J) {
    $o = $script:UI.VelBomPara
    $o.Children.Clear()
    $itens = @(
        @('Netflix e YouTube em 4K', ($D -ge 25)),
        @('Chamadas de vídeo', ($U -ge 3 -and $J -lt 30)),
        @('Jogos online', ($P -lt 50 -and $J -lt 20)),
        @('Live em 1080p', ($U -ge 8)),
        @('Baixar jogos grandes rápido', ($D -ge 200))
    )
    foreach ($i in $itens) {
        $b = New-Object Windows.Controls.Border
        $b.CornerRadius = '9'; $b.Padding = '9,4'; $b.Margin = '0,0,6,6'
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        if ($i[1]) { $b.Background = Brush '#16291F'; $ic = New-Icone 0xE73E 11 '#3DD68C'; $tx = New-Tb $i[0] 11.5 'SemiBold' '#3DD68C' }
        else { $b.Background = Brush '#2E1A1D'; $ic = New-Icone 0xE711 11 '#F0616D'; $tx = New-Tb $i[0] 11.5 'SemiBold' '#F0616D' }
        $ic.Margin = '0,1,6,0'
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
        $b.Child = $sp
        [void]$o.Children.Add($b)
    }
}
Add-Etapa '07c_velocidade'

# ================================================================
#  MEU PERFIL (foto, nível, conquistas e aparência)
# ================================================================
$script:ArqAvatar = Join-Path $script:DataDir 'avatar.png'

# Sem nome de fábrica: cada pessoa coloca o seu em "Meu perfil > Editar nome"
function Get-NomeUsuario { return ([string](Get-Config 'nome' '')).Trim() }
function Get-Cumprimento {
    $h = (Get-Date).Hour
    if ($h -ge 5 -and $h -lt 12) { return 'Bom dia' }
    if ($h -ge 12 -and $h -lt 18) { return 'Boa tarde' }
    return 'Boa noite'
}
function Update-Saudacao {
    $nome = Get-NomeUsuario
    $c = Get-Cumprimento
    $script:SaudacaoAtual = $c
    $script:UI.TxtOla.Inlines.Clear()
    if ($nome) {
        $script:UI.TxtOla.Inlines.Add((New-Object Windows.Documents.Run ($c + ', ')))
        $run = New-Object Windows.Documents.Run ($nome + '!')
    } else {
        $p = $c.Split(' ')
        $script:UI.TxtOla.Inlines.Add((New-Object Windows.Documents.Run ($p[0] + ' ')))
        $run = New-Object Windows.Documents.Run ($p[1] + '!')
    }
    if ($script:RGB) { $run.Foreground = $script:RGB } else { $run.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'Ouro') }
    $script:UI.TxtOla.Inlines.Add($run)
}
# Troca "Bom dia" por "Boa tarde" sozinho quando o app fica aberto (ou na bandeja) por horas
$script:TimerSaudacao = New-Object Windows.Threading.DispatcherTimer
$script:TimerSaudacao.Interval = [TimeSpan]::FromMinutes(1)
$script:TimerSaudacao.Add_Tick({ if ((Get-Cumprimento) -ne $script:SaudacaoAtual) { Update-Saudacao } })
$script:TimerSaudacao.Start()

function Show-Entrada([string]$Titulo, [string]$Texto, [string]$Valor) {
    $dlg = [Windows.Markup.XamlReader]::Parse((Convert-Cores $script:XamlDialogo))
    foreach ($k in @($script:W.Resources.Keys)) { try { $dlg.Resources[$k] = $script:W.Resources[$k] } catch {} }
    try { $dlg.Owner = $script:W } catch {}
    if ($script:W.WindowState -eq 'Maximized') {
        $area = [System.Windows.SystemParameters]::WorkArea
        $dlg.Left = $area.Left; $dlg.Top = $area.Top; $dlg.Width = $area.Width; $dlg.Height = $area.Height
    } else { $dlg.Left = $script:W.Left; $dlg.Top = $script:W.Top; $dlg.Width = $script:W.ActualWidth; $dlg.Height = $script:W.ActualHeight }
    $t = $script:TiposDialogo['info']
    $dlg.FindName('Icone').Text = [string][char]0xE70F
    $dlg.FindName('Icone').Foreground = Brush $t[1]
    $dlg.FindName('IconeFundo').Background = Brush $t[2]
    $dlg.FindName('Titulo').Text = $Titulo
    $dlg.FindName('Texto').Text = $Texto
    $caixa = New-Object Windows.Controls.TextBox
    $caixa.Text = $Valor; $caixa.Margin = '0,16,0,0'; $caixa.FontSize = 15
    $botoes = $dlg.FindName('Botoes')
    $pai = $botoes.Parent
    $pai.Children.Insert($pai.Children.IndexOf($botoes), $caixa)
    $bn = New-Btn 'Cancelar' $false $false { $w = [Windows.Window]::GetWindow($this); $w.Tag = $false; $w.Close() }
    $bn.Margin = '0,0,10,0'
    $bs = New-Btn 'Salvar' $true $true { $w = [Windows.Window]::GetWindow($this); $w.Tag = $true; $w.Close() }
    $bs.Margin = '0'; $bs.Padding = '24,10'; $bs.IsDefault = $true
    [void]$botoes.Children.Add($bn); [void]$botoes.Children.Add($bs)
    $dlg.Tag = $false
    $dlg.Add_KeyDown({ if ($_.Key -eq 'Escape') { $this.Tag = $false; $this.Close() } })
    $dlg.Add_Loaded({ $this.BeginAnimation([Windows.Window]::OpacityProperty, (New-Anim 0 1 140)) })
    $dlg.Add_ContentRendered({ $this.Tag = $false })
    $caixa.Add_Loaded({ $this.Focus(); $this.SelectAll() })
    [void]$dlg.ShowDialog()
    if ($dlg.Tag) { return $caixa.Text.Trim() }
    return $null
}

function Get-Xp {
    $xp = 0
    $pesos = @{ 'Aplicado' = 10; 'Boost' = 40; 'Limpeza' = 15; 'Limpeza rápida' = 15; 'Tarefa' = 20; 'Manutenção' = 20; 'Teste de velocidade' = 5; 'Instalação' = 15; 'Perfil aplicado' = 10; 'Windows preparado' = 50; 'App removido' = 5; 'Modo de desempenho' = 2 }
    $h = Get-Historico
    foreach ($l in $h) { if ($pesos.ContainsKey($l.Acao)) { $xp += $pesos[$l.Acao] } else { $xp += 1 } }
    return @{ Xp = $xp; Hist = $h }
}
function New-Insignia([int]$Icone, [string]$Texto, [string]$Cor) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = '10'; $b.Padding = '10,6'; $b.Margin = '0,0,8,8'
    $b.Background = Brush '#20242B'; $b.BorderBrush = Brush $Cor; $b.BorderThickness = '1'
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    $ic = New-Icone $Icone 13 $Cor; $ic.Margin = '0,1,7,0'
    [void]$sp.Children.Add($ic)
    [void]$sp.Children.Add((New-Tb $Texto 12.5 'SemiBold'))
    $b.Child = $sp
    return $b
}
function Load-PerfilCabecalho {
    $o = $script:UI
    # O cabeçalho lê o histórico inteiro (CSV): só refaz quando algo mudou, e a página abre sem engasgo
    $ass = ''
    foreach ($f in @($script:Historico, $script:ArqAvatar)) { try { $i = [IO.FileInfo]$f; if ($i.Exists) { $ass += [string]$i.Length + ':' + [string]$i.LastWriteTimeUtc.Ticks } } catch {}; $ass += '|' }
    $ass += [string](Get-NomeUsuario) + '|' + [string](Get-ModoAtual)
    if ($o.PerfBadges.Children.Count -and $ass -eq $script:AssinaturaPerfil) { return }
    $nome = Get-NomeUsuario
    if ($nome) {
        $o.PerfNome.Text = $nome; $o.PerfNome.Opacity = 1
        $o.PerfIniciais.FontFamily = $o.PerfNome.FontFamily
        $o.PerfIniciais.Text = $nome.Substring(0, 1).ToUpper()
    } else {
        $o.PerfNome.Text = 'Sem nome'; $o.PerfNome.Opacity = 0.55
        $o.PerfIniciais.FontFamily = $script:W.FindResource('Icones')
        $o.PerfIniciais.Text = [string][char]0xE77B
    }
    if (Test-Path $script:ArqAvatar) {
        try {
            $bmp = New-Object Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit(); $bmp.CacheOption = 'OnLoad'; $bmp.CreateOptions = 'IgnoreImageCache'
            $bmp.UriSource = New-Object Uri $script:ArqAvatar; $bmp.DecodePixelWidth = 240; $bmp.EndInit()
            $ib = New-Object Windows.Media.ImageBrush $bmp
            $ib.Stretch = 'UniformToFill'
            $o.PerfAvatar.Fill = $ib
            $o.PerfIniciais.Visibility = 'Collapsed'
        } catch {}
    }
    $x = Get-Xp
    $xp = $x.Xp
    $nivel = [int][math]::Floor([math]::Sqrt($xp / 50)) + 1
    $ini = 50 * [math]::Pow($nivel - 1, 2); $fim = 50 * [math]::Pow($nivel, 2)
    $o.PerfNivel.Text = "Nível $nivel"
    $o.PerfXp.Value = 100 * ($xp - $ini) / [math]::Max(1, ($fim - $ini))
    $o.PerfXpTexto.Text = ("{0} XP  ·  faltam {1} para o nível {2}" -f $xp, ($fim - $xp), ($nivel + 1))
    if ($x.Hist.Count -gt 0) { $o.PerfDesde.Text = 'Usando desde ' + ($x.Hist[0].Data -split ' ')[0] } else { $o.PerfDesde.Text = 'Novo por aqui' }
    # Conquistas
    $o.PerfBadges.Children.Clear()
    $acoes = @($x.Hist | ForEach-Object { $_.Acao })
    if ((Get-Pontuacao) -ge 85) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE945 'PC otimizado' '#E5B256')) }
    if ((Get-ModoAtual) -eq 'gamer' -or ($script:Jogos -and $script:Jogos.Count -gt 0)) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE7FC 'Gamer' '#FF3EDB')) }
    if ($script:IaResultado -and $script:IaResultado.Pontos.audio -gt 0) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEC4F 'Músico' '#9B6BFF')) }
    if (@($acoes | Where-Object { $_ -like 'Limpeza*' }).Count -ge 3) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEA99 'Faxineiro' '#3DD68C')) }
    if (@($acoes | Where-Object { $_ -eq 'Tarefa' -or $_ -eq 'Manutenção' }).Count -ge 2) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE90F 'Mecânico' '#5AA9F0')) }
    if (@($acoes | Where-Object { $_ -eq 'Boost' }).Count -ge 1) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEC4A 'Primeiro Boost' '#F0616D')) }
    if ($x.Hist.Count -ge 100) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE734 'Veterano' '#E5B256')) }
    if ($o.PerfBadges.Children.Count -eq 0) { [void]$o.PerfBadges.Children.Add((New-Tb 'Use o app para ganhar conquistas.' 12.5 'Normal' '#6E7684')) }
    # Aparência atual
    $o.TemaEscuro.IsChecked = ($script:Tema -eq 'escuro'); $o.TemaClaro.IsChecked = ($script:Tema -eq 'claro')
    $mapa = @{ cloud = 'CorCloud'; ouro = 'CorOuro'; ciano = 'CorCiano'; esmeralda = 'CorEsmeralda'; rubi = 'CorRubi'; roxo = 'CorRoxo' }
    if ($mapa.ContainsKey($script:Destaque)) { $o[$mapa[$script:Destaque]].IsChecked = $true }
    $o.ChkCorModo.IsChecked = ((Get-Config 'corpormodo' '1') -eq '1')
    $o.ChkEfeitos.IsChecked = ((Get-Config 'efeitos' '1') -eq '1')
    $o.ChkBandeja.IsChecked = ((Get-Config 'bandeja' '1') -eq '1')
    $o.ChkSugestoes.IsChecked = ((Get-Config 'sugestoes' '1') -eq '1')
    $script:AssinaturaPerfil = $ass
}

$script:UI.BtnPerfFoto.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Imagens (*.png;*.jpg;*.jpeg;*.bmp)|*.png;*.jpg;*.jpeg;*.bmp'
    $dlg.Title = 'Escolha sua foto de perfil'
    if ($dlg.ShowDialog() -ne $true) { return }
    try {
        Copy-Item -LiteralPath $dlg.FileName -Destination $script:ArqAvatar -Force
        Load-PerfilCabecalho
        Show-Toast 'Foto de perfil atualizada.'
    } catch { Avisar 'Não consegui usar essa imagem.' 'Ops' 'erro' }
})
$script:UI.BtnPerfNome.Add_Click({
    $novo = Show-Entrada 'Como quer ser chamado?' 'Esse nome aparece na saudação do Painel e no seu perfil.' (Get-NomeUsuario)
    if ($novo) {
        Set-Config 'nome' $novo
        Load-PerfilCabecalho
        Update-Saudacao
        Show-Toast "Prazer, $novo!"
    }
})

function Set-Aparencia([string]$Chave, [string]$Valor) {
    $atual = $script:Tema; if ($Chave -eq 'destaque') { $atual = $script:Destaque }
    if ($Valor -eq $atual) { return }
    Set-Config $Chave $Valor
    if ($Chave -eq 'tema') { $script:Tema = $Valor } else { $script:Destaque = $Valor }
    if ($Chave -eq 'destaque' -and (Get-Config 'corpormodo' '1') -eq '1') {
        Set-Config 'corpormodo' '0'; $script:UI.ChkCorModo.IsChecked = $false
    }
    if ((Get-ModoAtual) -eq 'gamer') { Show-Toast 'Salvo. A nova aparência aparece quando você sair do Modo Gamer.' 'info'; return }
    $vis = Get-VisualDoModo (Get-ModoAtual)
    Switch-Tema $vis[0] $vis[1]
    Load-PerfilCabecalho
}
foreach ($n in @('TemaEscuro', 'TemaClaro')) { $script:UI[$n].Add_Click({ Set-Aparencia 'tema' ([string]$this.Tag) }) }
$script:CoresBotoes = @{ CorCloud = 'cloud'; CorOuro = 'ouro'; CorCiano = 'ciano'; CorEsmeralda = 'esmeralda'; CorRubi = 'rubi'; CorRoxo = 'roxo' }
foreach ($n in $script:CoresBotoes.Keys) { $script:UI[$n].Add_Click({ Set-Aparencia 'destaque' $script:CoresBotoes[$this.Name] }) }

$script:UI.ChkCorModo.Add_Click({
    if ($this.IsChecked) { Set-Config 'corpormodo' '1' } else { Set-Config 'corpormodo' '0' }
    $vis = Get-VisualDoModo (Get-ModoAtual)
    if ($vis[0] -ne $script:TemaAtivo -or $vis[1] -ne $script:DestaqueAtivo) { Switch-Tema $vis[0] $vis[1] }
})
$script:UI.ChkBandeja.Add_Click({
    if ($this.IsChecked) { Set-Config 'bandeja' '1'; Show-Toast 'Ao fechar, o Cloud Boost fica na bandeja cuidando do PC.' 'info' }
    else { Set-Config 'bandeja' '0'; Show-Toast 'Ao fechar, o Cloud Boost sai de vez.' 'info' }
})
$script:UI.ChkEfeitos.Add_Click({
    if ($this.IsChecked) { Set-Config 'efeitos' '1' } else { Set-Config 'efeitos' '0' }
    Update-FxCard
})

$script:UI.ChkSugestoes.Add_Click({
    if ($this.IsChecked) { Set-Config 'sugestoes' '1'; Set-Config 'sug_off' ''; Show-Toast 'Sugestões ligadas (inclusive as que você tinha calado).' 'info' }
    else { Set-Config 'sugestoes' '0'; try { Hide-Sugestao } catch {} }
})
Add-Etapa '07d_perfil'

# ================================================================
#  JOGOS: biblioteca, jogar otimizado, otimização automática e FPS
# ================================================================
Add-Type -AssemblyName System.Drawing
$script:CapaDir = Join-Path $script:DataDir 'capas'
$script:ToolsDir = Join-Path $script:DataDir 'ferramentas'
foreach ($d in @($script:CapaDir, $script:ToolsDir)) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null } }
$script:ArqJogosManuais = Join-Path $script:DataDir 'jogos.json'
$script:PresentMon = Join-Path $script:ToolsDir 'PresentMon.exe'
$script:Jogos = @()
$script:JogoAtivo = $null
$script:JogoAlvo = $null

$script:WorkAcharJogos = {
    param($a)
    $lista = @()
    # Steam
    try {
        $sp = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
        if ($sp) {
            $sp = $sp -replace '/', '\'
            $libs = @($sp)
            $vdf = Join-Path $sp 'steamapps\libraryfolders.vdf'
            if (Test-Path $vdf) {
                foreach ($l in (Get-Content -LiteralPath $vdf)) {
                    if ($l -match '"path"\s+"([^"]+)"') { $p = $Matches[1] -replace '\\\\', '\'; if ($libs -notcontains $p) { $libs += $p } }
                }
            }
            foreach ($lib in $libs) {
                foreach ($acf in @(Get-ChildItem -Path (Join-Path $lib 'steamapps') -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue)) {
                    $t = Get-Content -LiteralPath $acf.FullName -Raw
                    $id = ''; $nome = ''; $dir = ''
                    if ($t -match '"appid"\s+"(\d+)"') { $id = $Matches[1] }
                    if ($t -match '"name"\s+"([^"]+)"') { $nome = $Matches[1] }
                    if ($t -match '"installdir"\s+"([^"]+)"') { $dir = $Matches[1] }
                    if (-not $id -or -not $nome) { continue }
                    if ($nome -match 'Steamworks|Redistributable|Proton|SteamVR|Steam Linux Runtime|Soundtrack|Dedicated Server|Wallpaper Engine|Benchmark') { continue }
                    $lista += @{ Id = "steam_$id"; Nome = $nome; Fonte = 'Steam'; Pasta = (Join-Path $lib "steamapps\common\$dir"); Exe = ''; Lancar = "steam://rungameid/$id"
                                 Capa = "https://cdn.cloudflare.steamstatic.com/steam/apps/$id/header.jpg" }
                }
            }
        }
    } catch {}
    # Epic Games
    $man = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    foreach ($f in @(Get-ChildItem -LiteralPath $man -Filter '*.item' -ErrorAction SilentlyContinue)) {
        try {
            $j = Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json
            if (-not $j.DisplayName -or $j.DisplayName -match 'Unreal Engine') { continue }
            $exe = ''; if ($j.LaunchExecutable) { $exe = Join-Path $j.InstallLocation $j.LaunchExecutable }
            $lista += @{ Id = "epic_$($j.AppName)"; Nome = [string]$j.DisplayName; Fonte = 'Epic'; Pasta = [string]$j.InstallLocation; Exe = $exe
                         Lancar = ("com.epicgames.launcher://apps/{0}%3A{1}%3A{2}?action=launch&silent=true" -f $j.CatalogNamespace, $j.CatalogItemId, $j.AppName); Capa = '' }
        } catch {}
    }
    # Adicionados à mão
    if (Test-Path $a.Manuais) {
        try {
            $todos = Get-Content -LiteralPath $a.Manuais -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($m in $todos) {
                if ($m.Exe -and (Test-Path $m.Exe)) {
                    $lista += @{ Id = 'manual_' + ([string]$m.Exe).ToLower().GetHashCode(); Nome = [string]$m.Nome; Fonte = 'Adicionado'; Pasta = (Split-Path $m.Exe -Parent); Exe = [string]$m.Exe; Lancar = [string]$m.Exe; Capa = '' }
                }
            }
        } catch {}
    }
    return @{ Lista = @($lista | Sort-Object { $_.Nome }) }
}

function Read-JogosManuais {
    $lista = @()
    try {
        if (Test-Path $script:ArqJogosManuais) {
            $todos = Get-Content -LiteralPath $script:ArqJogosManuais -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($m in $todos) { if ($m.Exe) { $lista += $m } }
        }
    } catch {}
    return ,$lista
}
function Load-Jogos {
    $script:UI.JogosPanel.Children.Clear()
    [void]$script:UI.JogosPanel.Children.Add((New-Tb 'Procurando seus jogos...' 13 'Normal' '#8B93A1'))
    $script:UI.ChkFps.IsChecked = ((Get-Config 'fps' '0') -eq '1')
    $script:UI.ChkAutoJogo.IsChecked = ((Get-Config 'autojogo' '0') -eq '1')
    Update-StatusFps
    Start-Async -Work $script:WorkAcharJogos -Arg @{ Manuais = $script:ArqJogosManuais } -Done {
        param($r)
        $script:Jogos = @(); if ($r) { $script:Jogos = @($r.Lista) }
        Render-Jogos
        Start-BaixarCapas
    }
    Render-Lab
}
function Update-StatusFps {
    $t = ''
    if ($script:UI.ChkFps.IsChecked) {
        if (Test-Path $script:PresentMon) { $t = 'Contador de FPS pronto.' } else { $t = 'O PresentMon ainda não foi baixado: ele é baixado quando você ligar o contador.' }
    }
    if ($script:JogoAtivo) { $t = "Jogando agora: $($script:JogoAtivo.Jogo.Nome)" }
    $script:UI.TxtFpsStatus.Text = $t
}

function Get-ArqCapa($j) { return (Join-Path $script:CapaDir ($j.Id + '.jpg')) }
function Set-CapaJogo($j, $caixa) {
    $caixa.Child = $null
    $arq = Get-ArqCapa $j
    if ((Test-Path $arq) -and (Get-Item $arq).Length -gt 1000) {
        try {
            $bmp = New-Object Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit(); $bmp.CacheOption = 'OnLoad'; $bmp.UriSource = New-Object Uri $arq; $bmp.DecodePixelWidth = 600; $bmp.EndInit()
            $ib = New-Object Windows.Media.ImageBrush $bmp; $ib.Stretch = 'UniformToFill'
            $caixa.Background = $ib
            return
        } catch {}
    }
    $gb = New-Object Windows.Media.LinearGradientBrush
    $gb.StartPoint = '0,0'; $gb.EndPoint = '1,1'
    [void]$gb.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString((Get-Cor '#3A3220'))), 0))
    [void]$gb.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString((Get-Cor '#16191E'))), 1))
    $caixa.Background = $gb
    $exe = $j.Exe
    if ($exe -and (Test-Path $exe)) {
        try {
            $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($exe)
            $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ico.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
            $img = New-Object Windows.Controls.Image
            $img.Source = $src; $img.Width = 56; $img.Height = 56
            $caixa.Child = $img
            return
        } catch {}
    }
    $l = New-Tb ($j.Nome.Substring(0, 1).ToUpper()) 46 'Bold' '#E5B256'
    $l.HorizontalAlignment = 'Center'; $l.VerticalAlignment = 'Center'
    $caixa.Child = $l
}
$script:CapasCaixas = @{}
function Render-Jogos {
    $p = $script:UI.JogosPanel
    $p.Children.Clear()
    $script:CapasCaixas = @{}
    if ($script:Jogos.Count -eq 0) {
        $c = New-Card; $c.Width = 600; $c.HorizontalAlignment = 'Left'
        $c.Child = (New-Tb 'Nenhum jogo da Steam ou da Epic encontrado. Use "Adicionar jogo (.exe)" para colocar qualquer jogo aqui.' 13.5 'Normal' '#8B93A1')
        [void]$p.Children.Add($c)
        return
    }
    foreach ($j in $script:Jogos) {
        $card = New-Object Windows.Controls.Border
        $card.Width = 292; $card.Margin = '0,0,14,14'; $card.CornerRadius = '16'
        $card.Background = Brush '#16191E'; $card.BorderBrush = Brush '#23272F'; $card.BorderThickness = '1'
        $card.ClipToBounds = $true
        $sp = New-Object Windows.Controls.StackPanel
        $capa = New-Object Windows.Controls.Border
        $capa.Height = 136; $capa.CornerRadius = '15,15,0,0'
        Set-CapaJogo $j $capa
        $script:CapasCaixas[$j.Id] = $capa
        [void]$sp.Children.Add($capa)
        $info = New-Object Windows.Controls.StackPanel; $info.Margin = '16,12,16,16'
        $nm = New-Tb $j.Nome 14.5 'SemiBold'; $nm.TextTrimming = 'CharacterEllipsis'; $nm.TextWrapping = 'NoWrap'
        [void]$info.Children.Add($nm)
        $fonte = New-Object Windows.Controls.WrapPanel; $fonte.Margin = '0,6,0,12'
        [void]$fonte.Children.Add((New-Selo $j.Fonte '#20242B' '#9AA2AF'))
        if ($script:JogoAtivo -and $script:JogoAtivo.Jogo.Id -eq $j.Id) { [void]$fonte.Children.Add((New-Selo 'Jogando agora' '#16291F' '#3DD68C')) }
        [void]$info.Children.Add($fonte)
        $bts = New-Object Windows.Controls.StackPanel; $bts.Orientation = 'Horizontal'
        $bj = New-Btn 'Jogar otimizado' $true $j.Id { Start-JogoOtimizado $this.Tag }
        [void]$bts.Children.Add($bj)
        if ($j.Fonte -eq 'Adicionado') {
            $br = New-Btn 'Remover' $false $j.Exe {
                $lista = @(Read-JogosManuais | ForEach-Object { $_ } | Where-Object { $_.Exe -ne $this.Tag })
                ConvertTo-Json -InputObject $lista | Set-Content -LiteralPath $script:ArqJogosManuais -Encoding UTF8
                Load-Jogos
            }
            $br.Margin = '0'
            [void]$bts.Children.Add($br)
        }
        [void]$info.Children.Add($bts)
        # Perfil do jogo (Gaming Suite)
        $pfj = Get-PerfilJogo $j.Id
        $painel = New-PainelPerfil $j
        $bp = New-Btn ('Perfil: ' + $pfj.Nome) $false $painel {
            if ($this.Tag.Visibility -eq 'Visible') { $this.Tag.Visibility = 'Collapsed' } else { $this.Tag.Visibility = 'Visible' }
        }
        $bp.Margin = '0,8,0,0'; $bp.HorizontalAlignment = 'Left'
        [void]$info.Children.Add($bp)
        [void]$info.Children.Add($painel)
        [void]$sp.Children.Add($info)
        $card.Child = $sp
        [void]$p.Children.Add($card)
    }
}
$script:WorkCapas = {
    param($lista)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $wc = New-Object System.Net.WebClient
    $ok = @()
    foreach ($i in $lista) { try { $wc.DownloadFile($i.Url, $i.Arq); $ok += $i.Id } catch {} }
    return @{ Ok = $ok }
}
function Start-BaixarCapas {
    $faltam = @()
    foreach ($j in $script:Jogos) { if ($j.Capa -and -not (Test-Path (Get-ArqCapa $j))) { $faltam += @{ Id = $j.Id; Url = $j.Capa; Arq = (Get-ArqCapa $j) } } }
    if ($faltam.Count -eq 0) { return }
    Start-Async -Work $script:WorkCapas -Arg $faltam -Done {
        param($r)
        if ($r) { foreach ($id in $r.Ok) { $j = $script:Jogos | Where-Object { $_.Id -eq $id } | Select-Object -First 1; if ($j -and $script:CapasCaixas.ContainsKey($id)) { Set-CapaJogo $j $script:CapasCaixas[$id] } } }
    }
}

function Add-JogoManual([string]$Caminho) {
    # Atalho (.lnk/.url de jogo instalado): usa o .exe para onde ele aponta
    if ($Caminho -match '\.lnk$') {
        try { $alvo = (New-Object -ComObject WScript.Shell).CreateShortcut($Caminho).TargetPath; if ($alvo) { $Caminho = $alvo } } catch {}
    }
    if ($Caminho -notmatch '\.exe$' -or -not (Test-Path -LiteralPath $Caminho)) {
        Avisar 'Solte o arquivo .exe do jogo (ou um atalho que aponte para ele). Atalhos da Steam/Epic na Área de Trabalho são links: esses jogos já aparecem aqui sozinhos.' 'Não é um jogo' 'aviso'
        return
    }
    if (@(Read-JogosManuais | Where-Object { $_.Exe -eq $Caminho }).Count -gt 0) { Show-Toast 'Esse jogo já está na biblioteca.' 'info'; return }
    $sugestao = [IO.Path]::GetFileNameWithoutExtension($Caminho)
    try { $vi = [Diagnostics.FileVersionInfo]::GetVersionInfo($Caminho); if ($vi.ProductName) { $sugestao = $vi.ProductName.Trim() } } catch {}
    $nome = Show-Entrada 'Nome do jogo' 'Como esse jogo deve aparecer na sua biblioteca?' $sugestao
    if (-not $nome) { return }
    $lista = @(Read-JogosManuais | ForEach-Object { $_ })
    $lista += [pscustomobject]@{ Nome = $nome; Exe = $Caminho }
    ConvertTo-Json -InputObject @($lista) | Set-Content -LiteralPath $script:ArqJogosManuais -Encoding UTF8
    Show-Toast "$nome adicionado à biblioteca."
    if ($script:PaginaAtual -ne 'PagJogos') { $script:UI.NavJogos.IsChecked = $true }
    Load-Jogos
}
$script:UI.BtnJogoAdd.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Jogo (*.exe)|*.exe'; $dlg.Title = 'Escolha o executável do jogo'
    if ($dlg.ShowDialog() -ne $true) { return }
    Add-JogoManual $dlg.FileName
})
# Arquivos soltos na janela (o C# guarda a lista; aqui só olha se chegou algo novo)
$script:SoltosVistos = 0
$script:TimerSoltar = New-Object Windows.Threading.DispatcherTimer
$script:TimerSoltar.Interval = [TimeSpan]::FromMilliseconds(350)
$script:TimerSoltar.Add_Tick({
    try { $c = [Misa.Soltar]::Contador } catch { $this.Stop(); return }
    if ($c -eq $script:SoltosVistos) { return }
    $script:SoltosVistos = $c
    foreach ($a in @([Misa.Soltar]::Arquivos)) { Add-JogoManual $a; break }
})
$script:TimerSoltar.Start()
$script:UI.BtnJogosAtualizar.Add_Click({ Load-Jogos })
$script:UI.ChkAutoJogo.Add_Click({
    if ($this.IsChecked) { Set-Config 'autojogo' '1'; Show-Toast 'Quando um jogo da lista abrir, ele ganha prioridade alta e memória limpa sozinho.' 'info' }
    else { Set-Config 'autojogo' '0' }
})

function Start-JogoOtimizado([string]$Id) {
    $j = $script:Jogos | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    if (-not $j) { return }
    $m = Get-ModoAtual
    $script:ModoAntesJogo = @{ Id = $j.Id; Modo = $m }
    $pf = Get-PerfilJogo $j.Id
    $alvo = 'turbo'; if ($pf.Chave -ne 'padrao') { $alvo = $pf.Modo }
    if ($alvo -and $m -ne $alvo -and $m -ne 'gamer') { Set-Modo $alvo $true }
    Start-LimparRam $true $true
    $script:JogoAlvo = $j
    try { Start-Process $j.Lancar } catch { Avisar ("Não consegui abrir o jogo: " + $_.Exception.Message) 'Ops' 'erro'; return }
    Write-Historico 'Jogo otimizado' $j.Nome
    Show-Toast ("Abrindo {0} com o perfil {1}. Quando o jogo fechar, o modo de antes volta sozinho." -f $j.Nome, $pf.Nome)
}

# ---------------- Vigia de jogos ----------------
$script:Lancadores = @('steam', 'steamwebhelper', 'epicgameslauncher', 'epicwebhelper', 'explorer', 'powershell')
function Find-JogoRodando {
    $alvos = @($script:Jogos)
    if ($alvos.Count -eq 0) { return $null }
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.Id -ne $PID })) {
        if ($script:Lancadores -contains $p.ProcessName.ToLower()) { continue }
        $cam = $null; try { $cam = $p.Path } catch {}
        if (-not $cam) { continue }
        foreach ($j in $alvos) {
            if (($j.Exe -and $cam -ieq $j.Exe) -or ($j.Pasta -and $cam.StartsWith($j.Pasta.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase))) {
                return @{ Jogo = $j; Pid = $p.Id; Proc = ($p.ProcessName + '.exe'); Inicio = (Get-Date) }
            }
        }
    }
    return $null
}
$script:TimerJogos = New-Object Windows.Threading.DispatcherTimer
$script:TimerJogos.Interval = [TimeSpan]::FromSeconds(3)
$script:TimerJogos.Add_Tick({
    $auto = ((Get-Config 'autojogo' '0') -eq '1') -or (Test-TemPerfisJogo)
    if (-not $auto -and -not $script:JogoAlvo -and -not $script:JogoAtivo) { return }
    if ($script:Jogos.Count -eq 0) {
        if (-not $script:JogosBuscando) {
            $script:JogosBuscando = $true
            Start-Async -Work $script:WorkAcharJogos -Arg @{ Manuais = $script:ArqJogosManuais } -Done { param($r); if ($r) { $script:Jogos = @($r.Lista) } }
        }
        return
    }
    if ($script:JogoAtivo) {
        if (-not (Get-Process -Id $script:JogoAtivo.Pid -ErrorAction SilentlyContinue)) {
            $j = $script:JogoAtivo; $script:JogoAtivo = $null; $script:JogoAlvo = $null
            $resumo = Stop-Fps
            Restore-ModoJogo $j
            $min = [int]((Get-Date) - $j.Inicio).TotalMinutes
            $txt = "Sessão de $($j.Jogo.Nome) encerrada ($min min)."
            if ($resumo) { $txt += " FPS médio: $resumo." }
            Show-Toast $txt 'info'
            Write-Historico 'Sessão de jogo' $txt
            Update-StatusFps
            if ($script:PaginaAtual -eq 'PagJogos') { Render-Jogos; Start-BaixarCapas }
        }
        return
    }
    $achado = Find-JogoRodando
    if ($achado) {
        $script:JogoAtivo = $achado
        Invoke-PerfilJogo $achado
        Update-StatusFps
        if ($script:PaginaAtual -eq 'PagJogos') { Render-Jogos; Start-BaixarCapas }
    }
})

# ---------------- PresentMon (contador de FPS) ----------------
$script:WorkBaixarPresentMon = {
    param($destino)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try {
        $wc = New-Object System.Net.WebClient
        $wc.Headers['User-Agent'] = 'MisaControl'
        $j = $wc.DownloadString('https://api.github.com/repos/GameTechDev/PresentMon/releases/latest') | ConvertFrom-Json
        $asset = @($j.assets | Where-Object { $_.name -match '^PresentMon-[\d\.]+-x64\.exe$' }) | Select-Object -First 1
        if (-not $asset) { $asset = @($j.assets | Where-Object { $_.name -match 'x64\.exe$' -and $_.name -notmatch 'Capture|Setup|Installer' }) | Select-Object -First 1 }
        if (-not $asset) { return @{ Erro = 'Não achei o arquivo do PresentMon na página oficial.' } }
        $tmp = $destino + '.baixando'
        $wc2 = New-Object System.Net.WebClient
        $wc2.Headers['User-Agent'] = 'MisaControl'
        $wc2.DownloadFile($asset.browser_download_url, $tmp)
        Move-Item -LiteralPath $tmp -Destination $destino -Force
        return @{ Ok = $true; Versao = [string]$j.tag_name }
    } catch { return @{ Erro = $_.Exception.Message } }
}
function Start-BaixarPresentMon([scriptblock]$Depois = $null) {
    if (Test-Path $script:PresentMon) { if ($Depois) { & $Depois }; return }
    if (-not (Confirmar "O contador de FPS usa o PresentMon, a ferramenta gratuita e oficial da Intel para medir quadros por segundo. Ele é baixado uma vez do GitHub oficial (poucos MB) e fica em %LOCALAPPDATA%\MisaControl\ferramentas." 'Baixar o PresentMon?' 'Baixar')) { $script:UI.ChkFps.IsChecked = $false; Set-Config 'fps' '0'; return }
    $script:DepoisPresentMon = $Depois
    Show-Toast 'Baixando o PresentMon...' 'info'
    $script:UI.TxtFpsStatus.Text = 'Baixando o PresentMon...'
    Start-Async -Work $script:WorkBaixarPresentMon -Arg $script:PresentMon -Done {
        param($r)
        if ($r -and $r.Ok) {
            Show-Toast ("PresentMon {0} pronto. O FPS aparece quando um jogo abrir." -f $r.Versao)
            Write-Historico 'PresentMon baixado' $r.Versao
            if ($script:DepoisPresentMon) { & $script:DepoisPresentMon }
        } else {
            $e = 'erro desconhecido'; if ($r) { $e = $r.Erro }
            Avisar ("Não consegui baixar o PresentMon: $e") 'Contador de FPS' 'erro'
            $script:UI.ChkFps.IsChecked = $false; Set-Config 'fps' '0'
        }
        Update-StatusFps
    }
}
$script:UI.ChkFps.Add_Click({
    if ($this.IsChecked) { Set-Config 'fps' '1'; Start-BaixarPresentMon { Update-StatusFps } }
    else { Set-Config 'fps' '0'; if ($script:Fps.Run -and $script:Fps.Medindo) { Hide-Overlay } else { [void](Stop-Fps) }; Update-StatusFps }
})

$script:Fps = [hashtable]::Synchronized(@{ Run = $false })
$script:WorkFps = {
    param($a)
    $s = $a.Sync
    function Start-PM([string]$extra) {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $a.Exe
        $psi.Arguments = ('--process_name "{0}" --output_stdout --no_console_stats --stop_existing_session --session_name MisaControlFPS --terminate_on_proc_exit {1}' -f $a.Proc, $extra)
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
        return [System.Diagnostics.Process]::Start($psi)
    }
    try {
        $p = Start-PM '--v1_metrics'
        $s.Pid = $p.Id
        $hdr = $p.StandardOutput.ReadLine()
        if (-not $hdr -or $hdr -notmatch ',') {
            try { $p.Kill() } catch {}
            $p = Start-PM ''
            $s.Pid = $p.Id
            $hdr = $p.StandardOutput.ReadLine()
        }
        if (-not $hdr -or $hdr -notmatch ',') {
            $err = ''; try { $err = $p.StandardError.ReadToEnd() } catch {}
            $s.Erro = ('O PresentMon não iniciou. ' + $err).Trim()
            return @{ Ok = $false }
        }
        $cols = $hdr.Split(',')
        $idx = -1
        foreach ($nome in @('MsBetweenPresents', 'msBetweenPresents', 'FrameTime', 'MsBetweenDisplayChange')) {
            for ($k = 0; $k -lt $cols.Count; $k++) { if ($cols[$k].Trim() -ieq $nome) { $idx = $k; break } }
            if ($idx -ge 0) { break }
        }
        if ($idx -lt 0) { $s.Erro = 'Formato do PresentMon não reconhecido.'; try { $p.Kill() } catch {}; return @{ Ok = $false } }
        $inv = [Globalization.CultureInfo]::InvariantCulture
        $janela = New-Object System.Collections.Generic.List[double]
        $todos = New-Object System.Collections.Generic.List[single]
        $soma = 0.0; $n = 0L
        $sw = [Diagnostics.Stopwatch]::StartNew(); $ult = 0
        while ($s.Run) {
            $l = $p.StandardOutput.ReadLine()
            if ($null -eq $l) { break }
            $c = $l.Split(',')
            if ($c.Count -le $idx) { continue }
            $ms = 0.0
            if ([double]::TryParse($c[$idx], [Globalization.NumberStyles]::Float, $inv, [ref]$ms) -and $ms -gt 0.2 -and $ms -lt 1000) {
                $janela.Add($ms); if ($janela.Count -gt 1200) { $janela.RemoveAt(0) }
                if ($todos.Count -lt 3000000) { $todos.Add([single]$ms) }
                $soma += $ms; $n++
                if ($sw.ElapsedMilliseconds - $ult -ge 500) {
                    $ult = $sw.ElapsedMilliseconds
                    $acc = 0.0; $q = 0
                    for ($k = $janela.Count - 1; $k -ge 0 -and $acc -lt 1000; $k--) { $acc += $janela[$k]; $q++ }
                    if ($acc -gt 0) { $s.Fps = $q * 1000 / $acc }
                    $ord = $janela.ToArray(); [array]::Sort($ord)
                    $p99 = $ord[[int][math]::Floor(($ord.Count - 1) * 0.99)]
                    if ($p99 -gt 0) { $s.Low = 1000 / $p99 }
                    if ($soma -gt 0) { $s.Media = $n * 1000 / $soma }
                }
            }
        }
        try { if (-not $p.HasExited) { $p.Kill() } } catch {}
    } catch { $s.Erro = $_.Exception.Message }
    # Latency Lab: números da sessão inteira (só a partir de 30 s de jogo)
    $st = $null
    try {
        if ($todos -and $todos.Count -gt 300) {
            $arr = $todos.ToArray(); $tot = 0.0; foreach ($x in $arr) { $tot += $x }
            if ($tot -ge 30000) {
                [array]::Sort($arr)
                $q = { param($f) $arr[[int][math]::Floor(($arr.Length - 1) * $f)] }
                $med = & $q 0.5
                $lim = [math]::Max(2 * $med, $med + 10)
                $eng = 0; foreach ($x in $todos) { if ($x -gt $lim) { $eng++ } }
                $st = @{ Frames = $arr.Length; Segundos = [math]::Round($tot / 1000); FpsMedio = [math]::Round($arr.Length * 1000 / $tot, 1)
                         Low1 = [math]::Round(1000 / (& $q 0.99), 1); Low01 = [math]::Round(1000 / (& $q 0.999), 1)
                         FrameMed = [math]::Round($med, 2); Frame99 = [math]::Round((& $q 0.99), 2)
                         Engasgos = $eng; EngMin = [math]::Round($eng / ($tot / 60000), 1) }
            }
        }
    } catch {}
    return @{ Ok = $true; Stats = $st; Sessao = $a.Sessao }
}
function Start-Fps([string]$Proc, [bool]$Overlay = $true, $Sessao = $null) {
    [void](Stop-Fps)
    $script:Fps = [hashtable]::Synchronized(@{ Run = $true; Proc = $Proc; Medindo = ($null -ne $Sessao) })
    if ($Overlay) { Show-Overlay }
    Start-Async -Work $script:WorkFps -Arg @{ Sync = $script:Fps; Exe = $script:PresentMon; Proc = $Proc; Sessao = $Sessao } -Done {
        param($r)
        if ($script:Fps.Erro) { $script:UI.TxtFpsStatus.Text = 'Contador de FPS: ' + $script:Fps.Erro; Write-ErroLog ('FPS: ' + $script:Fps.Erro) }
        if ($r -and $r.Sessao) { Save-SessaoLab $r.Sessao $r.Stats }
    }
}
function Stop-Fps {
    $media = $null
    if ($script:Fps.Media) { $media = ('{0:N0}' -f $script:Fps.Media) }
    $script:Fps.Run = $false
    if ($script:Fps.Pid) { try { Stop-Process -Id $script:Fps.Pid -Force -ErrorAction SilentlyContinue } catch {} }
    Hide-Overlay
    return $media
}

# ---------------- Janela do contador (por cima do jogo) ----------------
$script:XamlOverlay = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False"
        ShowActivated="False" Focusable="False" SizeToContent="WidthAndHeight" Left="16" Top="16" FontFamily="Cascadia Mono, Consolas">
  <Border x:Name="OvCaixa" CornerRadius="12" Padding="14,9" Background="#D90A0910" BorderBrush="#5500E5FF" BorderThickness="1">
    <StackPanel>
    <StackPanel Orientation="Horizontal">
      <StackPanel Orientation="Horizontal" Margin="0,0,16,0">
        <TextBlock x:Name="OvFps" Text="--" FontSize="26" FontWeight="Bold" Foreground="#3DD68C"/>
        <TextBlock Text=" FPS" FontSize="11" Foreground="#9AA2AF" VerticalAlignment="Bottom" Margin="0,0,0,5"/>
      </StackPanel>
      <StackPanel VerticalAlignment="Center">
        <TextBlock x:Name="OvLinha1" Text="" FontSize="12" Foreground="#ECEEF2"/>
        <TextBlock x:Name="OvLinha2" Text="" FontSize="12" Foreground="#9AA2AF"/>
      </StackPanel>
    </StackPanel>
    <TextBlock x:Name="OvDica" Text="Arraste para mover  ·  duplo clique para fixar" FontFamily="Segoe UI" FontSize="11" Foreground="#00E5FF" Margin="0,6,0,0" Visibility="Collapsed"/>
    </StackPanel>
  </Border>
</Window>
'@
$script:Overlay = $null
$script:OverlayVisivel = $false
function Show-Overlay {
    if (-not $script:Overlay) {
        $script:Overlay = [Windows.Markup.XamlReader]::Parse($script:XamlOverlay)
        $script:Overlay.Add_SourceInitialized({ try { [Misa.Nativo]::Atravessavel((New-Object Windows.Interop.WindowInteropHelper($this)).Handle) } catch {} })
        $script:Overlay.Add_MouseLeftButtonDown({
            if (-not $script:OvMovendo) { return }
            if ($_.ClickCount -ge 2) { Stop-MoverOverlay; return }
            try { $this.DragMove() } catch {}
        })
        $script:Overlay.Add_Loaded({ Set-PosOverlay })
        Set-EscalaOverlay
    }
    $script:Overlay.Show()
    Set-PosOverlay
    $script:OverlayVisivel = $true
    $script:TimerOverlay.Start()
}
function Hide-Overlay {
    if ($script:OvMovendo) { Stop-MoverOverlay }
    $script:OverlayVisivel = $false
    $script:TimerOverlay.Stop()
    if ($script:Overlay) { $script:Overlay.Hide() }
}
# Posição salva (ou um dos cantos). Fica sempre dentro da tela.
function Set-PosOverlay {
    $o = $script:Overlay; if (-not $o) { return }
    $wa = [Windows.SystemParameters]::WorkArea
    $w = $o.ActualWidth; $h = $o.ActualHeight
    if ($w -le 0) { $w = 300; $h = 60 }
    $pos = Get-Config 'fps_pos' 'se'
    $x = $wa.Left + 16; $y = $wa.Top + 16
    switch ($pos) {
        'sd' { $x = $wa.Right - $w - 16 }
        'ie' { $y = $wa.Bottom - $h - 16 }
        'id' { $x = $wa.Right - $w - 16; $y = $wa.Bottom - $h - 16 }
        default {
            if ($pos -match '^(-?[\d.]+);(-?[\d.]+)$') { $x = [double]::Parse($matches[1], $script:Inv); $y = [double]::Parse($matches[2], $script:Inv) }
        }
    }
    $vl = [Windows.SystemParameters]::VirtualScreenLeft; $vt = [Windows.SystemParameters]::VirtualScreenTop
    $vw = [Windows.SystemParameters]::VirtualScreenWidth; $vh = [Windows.SystemParameters]::VirtualScreenHeight
    $o.Left = [math]::Max($vl, [math]::Min($x, $vl + $vw - $w))
    $o.Top = [math]::Max($vt, [math]::Min($y, $vt + $vh - $h))
}
function Start-MoverOverlay {
    Show-Overlay
    $o = $script:Overlay
    $script:OvMovendo = $true
    try { [Misa.Nativo]::Solido((New-Object Windows.Interop.WindowInteropHelper($o)).Handle) } catch {}
    $o.FindName('OvDica').Visibility = 'Visible'
    $cx = $o.FindName('OvCaixa'); $cx.BorderThickness = '2'; $cx.BorderBrush = $script:BC.ConvertFromString('#FF00E5FF'); $o.Cursor = 'SizeAll'
    $script:UI.TxtOvMover.Text = 'Pronto, fixar aqui'
    Show-Toast 'Arraste o contador para onde quiser. Para fixar, dê dois cliques nele ou clique em "Pronto, fixar aqui".' 'info'
}
function Stop-MoverOverlay {
    $o = $script:Overlay
    $script:OvMovendo = $false
    if (-not $o) { return }
    try { [Misa.Nativo]::Atravessavel((New-Object Windows.Interop.WindowInteropHelper($o)).Handle) } catch {}
    $o.FindName('OvDica').Visibility = 'Collapsed'
    $cx = $o.FindName('OvCaixa'); $cx.BorderThickness = '1'; $cx.BorderBrush = $script:BC.ConvertFromString('#5500E5FF'); $o.Cursor = $null
    Set-Config 'fps_pos' ($o.Left.ToString('F0', $script:Inv) + ';' + $o.Top.ToString('F0', $script:Inv))
    $script:UI.TxtOvMover.Text = 'Mover com o mouse'
    Show-Toast 'Posição do contador salva.'
    if (-not $script:JogoAtivo) { $script:TimerTesteOv2.Stop(); $script:TimerTesteOv2.Start() }
}
$script:TimerTesteOv2 = New-Object Windows.Threading.DispatcherTimer
$script:TimerTesteOv2.Interval = [TimeSpan]::FromSeconds(4)
$script:TimerTesteOv2.Add_Tick({ $this.Stop(); if (-not $script:JogoAtivo -and -not $script:OvMovendo) { Hide-Overlay } })
foreach ($n in @('BtnOvSE', 'BtnOvSD', 'BtnOvIE', 'BtnOvID')) {
    $script:UI[$n].Add_Click({
        Set-Config 'fps_pos' ([string]$this.Tag)
        if ($script:OvMovendo) { $script:OvMovendo = $false; Stop-MoverOverlay }
        Show-Overlay; Set-PosOverlay
        if (-not $script:JogoAtivo) { $script:TimerTesteOv2.Stop(); $script:TimerTesteOv2.Start() }
    })
}
$script:UI.BtnOvMover.Add_Click({ if ($script:OvMovendo) { Stop-MoverOverlay } else { Start-MoverOverlay } })
$script:UI.BtnOvEsconder.Add_Click({ Hide-Overlay; Show-Toast 'Contador escondido. Ctrl + Shift + F mostra de novo.' 'info' })
function Switch-Overlay {
    if ($script:OverlayVisivel) { Hide-Overlay } else { Show-Overlay }
}
# Atalho Ctrl + Shift + F (lido de 4 em 4 décimos de segundo, sem pesar)
# Atalhos do contador, funcionam com o jogo aberto:
#   Ctrl+Shift+F mostra/esconde · Ctrl+Shift+F7 mover com o mouse (dois cliques fixa)
#   Ctrl+Shift+F8/F9: mais transparente / mais visível · Ctrl+Shift+F10/F11: menor / maior
#   (teclas F para não brigar com atalhos de outros programas, como o mudo do Discord)
$script:AtalhoVisto = @(0, 0, 0, 0, 0, 0)
function Set-AjusteOverlay([string]$Tipo, [double]$Passo) {
    if (-not $script:Overlay) { Show-Overlay }
    $ov = $script:Overlay
    if ($Tipo -eq 'opac') {
        $v = [math]::Round([math]::Min(1.0, [math]::Max(0.3, $ov.Opacity + $Passo)), 2)
        $ov.Opacity = $v; Set-Config 'fps_opac' ([string]$v)
    } else {
        $v = [math]::Round([math]::Min(2.0, [math]::Max(0.6, [double](Get-Config 'fps_escala' '1') + $Passo)), 2)
        Set-Config 'fps_escala' ([string]$v); Set-EscalaOverlay
    }
    if (-not $script:OverlayVisivel) { Show-Overlay }
}
function Set-EscalaOverlay {
    $ov = $script:Overlay; if (-not $ov) { return }
    $e = 1.0; [void][double]::TryParse((Get-Config 'fps_escala' '1'), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$e)
    try { $ov.Content.LayoutTransform = New-Object Windows.Media.ScaleTransform $e, $e } catch {}
    $op = 1.0; [void][double]::TryParse((Get-Config 'fps_opac' '1'), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$op)
    $ov.Opacity = $op
}
$script:TimerAtalho = New-Object Windows.Threading.DispatcherTimer
$script:TimerAtalho.Interval = [TimeSpan]::FromMilliseconds(200)
$script:TimerAtalho.Add_Tick({
    for ($i = 0; $i -lt 6; $i++) {
        $c = [Misa.Atalho]::Cont[$i]
        if ($c -eq $script:AtalhoVisto[$i]) { continue }
        $script:AtalhoVisto[$i] = $c
        switch ($i) {
            0 { Switch-Overlay }
            1 { if ($script:OvMovendo) { Stop-MoverOverlay } else { Start-MoverOverlay } }
            2 { Set-AjusteOverlay 'opac' 0.1 }
            3 { Set-AjusteOverlay 'opac' -0.1 }
            4 { Set-AjusteOverlay 'escala' 0.1 }
            5 { Set-AjusteOverlay 'escala' -0.1 }
        }
    }
})
try {
    [Misa.Atalho]::IniciarVarios([uint32[]]@(6, 6, 6, 6, 6, 6), [uint32[]]@(0x46, 0x76, 0x78, 0x77, 0x7A, 0x79))
    $script:TimerAtalho.Start()
} catch { Write-ErroLog ('Atalho: ' + $_.Exception.Message) }
$script:TimerOverlay = New-Object Windows.Threading.DispatcherTimer
$script:TimerOverlay.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerOverlay.Add_Tick({
    $o = $script:Overlay; if (-not $o) { return }
    $f = $script:Fps; $s = $script:Sync
    $tf = $o.FindName('OvFps')
    if ($f.Fps) {
        $tf.Text = ('{0:N0}' -f $f.Fps)
        $cor = '#F0616D'; if ($f.Fps -ge 30) { $cor = '#E5B256' }; if ($f.Fps -ge 60) { $cor = '#3DD68C' }
        $tf.Foreground = $script:BC.ConvertFromString($cor)
    } else { $tf.Text = '--' }
    $low = '--'; if ($f.Low) { $low = ('{0:N0}' -f $f.Low) }
    $gpu = 'n/d'; if ($null -ne $s.Gpu) { $gpu = ('{0:N0}%' -f $s.Gpu) }
    $tmp = ''; if ($null -ne $s.Temp) { $tmp = ('  {0}°C' -f $s.Temp) }
    $ram = 0; if ($s.RamTotal -gt 0) { $ram = [math]::Round(100 * $s.RamUso / $s.RamTotal) }
    $o.FindName('OvLinha1').Text = ('1% low {0}   CPU {1:N0}%   GPU {2}' -f $low, $s.Cpu, $gpu)
    $o.FindName('OvLinha2').Text = ('RAM {0}%{1}   Cloud Boost' -f $ram, $tmp)
})
$script:UI.BtnFpsTeste.Add_Click({
    Show-Overlay
    Show-Toast 'O contador apareceu na tela. Ele some em 10 segundos (num jogo, o FPS aparece no lugar dos tracinhos). Para mudar de lugar, use os botões de posição.' 'info'
    $script:TimerTesteOv = New-Object Windows.Threading.DispatcherTimer
    $script:TimerTesteOv.Interval = [TimeSpan]::FromSeconds(10)
    $script:TimerTesteOv.Add_Tick({ $this.Stop(); if (-not $script:JogoAtivo) { Hide-Overlay } })
    $script:TimerTesteOv.Start()
})
Add-Etapa '07e_jogos'

# ================================================================
#  CLOUD IA (assistente offline) + FORMATAÇÃO GUIADA
#  Tudo é analisado aqui no PC: nada sai da máquina.
# ================================================================
$script:IaResultado = $null

$script:WorkIa = {
    param($a)
    $r = @{ Pontos = @{}; Achados = @{}; Programas = @(); Principal = $null }
    # Programas instalados
    $nomes = @()
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($i in @(Get-ItemProperty -Path $k -ErrorAction SilentlyContinue)) {
            if ($i.DisplayName -and -not $i.SystemComponent -and $i.DisplayName -notmatch '^(KB\d|Update for|Security Update|Microsoft Visual C\+\+|Microsoft \.NET|Windows SDK)') { $nomes += [string]$i.DisplayName }
        }
    }
    $nomes = @($nomes | Sort-Object -Unique)
    $r.Programas = $nomes
    # Programas usados nos últimos 14 dias (pasta Prefetch do Windows)
    $recentes = @()
    $limite = (Get-Date).AddDays(-14)
    $uso = New-Object int[] 168
    foreach ($pf in @(Get-ChildItem -Path "$env:SystemRoot\Prefetch" -Filter '*.pf' -ErrorAction SilentlyContinue)) {
        if ($pf.LastWriteTime -ge $limite) {
            $recentes += ($pf.Name -replace '-[0-9A-F]{8}\.pf$', '')
            $uso[[int]$pf.LastWriteTime.DayOfWeek * 24 + $pf.LastWriteTime.Hour]++
        }
    }
    $r.Uso = $uso
    try { $r.AppsLoja = @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'WhatsApp|Telegram|Spotify|Instagram|Messenger|Discord' } | ForEach-Object { $_.Name }) } catch {}
    try { $ch = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes); $r.Notebook = (@($ch | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }).Count -gt 0) } catch {}
    try {
        $dn = (Get-Partition -DriveLetter $env:SystemDrive.Substring(0, 1) -ErrorAction Stop).DiskNumber
        $pd = Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$dn } | Select-Object -First 1
        if ($pd) { $r.Ssd = ([string]$pd.MediaType -eq 'SSD' -or [string]$pd.BusType -eq 'NVMe') }
    } catch {}
    $rodando = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName.ToUpper() })
    foreach ($cat in $a.Cats.Keys) {
        $rx = $a.Cats[$cat]; $rxExe = $a.Exes[$cat]
        $inst = @($nomes | Where-Object { $_ -match $rx })
        $usados = @($recentes | Where-Object { $_ -match $rxExe } | Sort-Object -Unique)
        $ativos = @($rodando | Where-Object { $_ -match $rxExe } | Sort-Object -Unique)
        $r.Pontos[$cat] = $inst.Count + 3 * $usados.Count + 2 * $ativos.Count
        $r.Achados[$cat] = @($inst | Select-Object -First 5)
    }
    $melhor = $null; $max = 0
    foreach ($e in $r.Pontos.GetEnumerator()) { if ($e.Value -gt $max) { $max = $e.Value; $melhor = $e.Key } }
    $r.Principal = $melhor
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $r.Fabricante = [string]$cs.Manufacturer; $r.Modelo = [string]$cs.Model
        $r.Ram = [double]$cs.TotalPhysicalMemory
        $bb = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
        if ($r.Fabricante -match 'To be filled|System manufacturer|Default') { $r.Fabricante = [string]$bb.Manufacturer; $r.Modelo = [string]$bb.Product }
    } catch {}
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $r.DiasLigado = ((Get-Date) - $os.LastBootUpTime).TotalDays
        $v = Get-Volume -DriveLetter ($env:SystemDrive.Substring(0, 1)) -ErrorAction SilentlyContinue
        if ($v -and $v.Size -gt 0) { $r.Livre = 100 * $v.SizeRemaining / $v.Size }
    } catch {}
    # Para recomendar a edição do Windows na formatação
    try { $r.Edicao = [string](Get-CimInstance Win32_OperatingSystem).Caption } catch {}
    try { $r.ChaveFirmware = [string](Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKeyDescription } catch {}
    try { $tpm = Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop; if ($tpm) { $r.Tpm2 = ([string]$tpm.SpecVersion -match '^2\.') } else { $r.Tpm2 = $false } } catch { $r.Tpm2 = $null }
    try { $r.CpuNome = [string](Get-CimInstance Win32_Processor | Select-Object -First 1).Name } catch {}
    return $r
}

function Start-AnaliseIa([scriptblock]$Depois = $null) {
    $cats = @{}; foreach ($k in $script:CategoriasUso.Keys) { $cats[$k] = $script:CategoriasUso[$k].Rx }
    $script:DepoisIa = $Depois
    Start-Async -Work $script:WorkIa -Arg @{ Cats = $cats; Exes = $script:ExesPorCategoria } -Done {
        param($r)
        $script:IaResultado = $r
        Show-IaPainel
        if ($script:Visitado['PagFormatacao']) { Update-FormIa }
        if ($script:Visitado['PagTweaks']) { Render-Tweaks }
        if ($script:Visitado['PagStartup']) { Update-IaStartup }
        if ($script:Visitado['PagManut']) { Update-SemanalTexto }
        if ($script:Visitado['PagPrio']) { Update-IaPrio }
        if ($script:DepoisIa) { & $script:DepoisIa }
    }
}

function Get-IaFrase {
    $r = $script:IaResultado
    if (-not $r -or -not $r.Principal) { return $null }
    $cat = $script:CategoriasUso[$r.Principal]
    $apps = @($r.Achados[$r.Principal] | Select-Object -First 3) -join ', '
    $nome = Get-NomeUsuario
    if ($nome) { $txt = "$nome, pelo" } else { $txt = 'Pelo' }
    $txt += " que vi no seu PC, você usa bastante para $($cat.Nome.ToLower())"
    if ($apps) { $txt += " ($apps)" }
    $txt += '. Quer que eu monte um perfil de otimização pensado nisso?'
    return $txt
}
function Show-IaPainel {
    $r = $script:IaResultado
    $frase = Get-IaFrase
    $disp = Get-Config 'ia_dispensado' ''
    $recente = $false
    if ($disp) { try { $recente = (((Get-Date) - [datetime]::ParseExact($disp, 'yyyy-MM-dd', $null)).TotalDays -lt 7) } catch {} }
    if (-not $frase -or $recente -or (Get-Config 'ia_perfil' '') -eq $r.Principal) {
        # Sem perfil para sugerir: mostra uma dica útil, se houver
        $dica = Get-IaDicas | Select-Object -First 1
        if ($dica -and -not $recente) {
            $script:UI.IaTexto.Text = $dica
            $script:UI.BtnIaPerfil.Visibility = 'Collapsed'
            $script:UI.IaCard.Visibility = 'Visible'
        } else { $script:UI.IaCard.Visibility = 'Collapsed' }
        return
    }
    $script:UI.IaTexto.Text = $frase
    $script:UI.BtnIaPerfil.Visibility = 'Visible'
    $script:UI.IaCard.Visibility = 'Visible'
    $script:UI.IaCard.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 400))
}
function Get-IaDicas {
    $d = @()
    $r = $script:IaResultado
    $s = $script:Sync
    if ($r -and $r.DiasLigado -gt 7) { $d += ("O PC está ligado há {0:N0} dias sem reiniciar. Reiniciar limpa a memória e aplica atualizações pendentes." -f $r.DiasLigado) }
    if ($r -and $r.Livre -and $r.Livre -lt 15) { $d += ("O disco do Windows está com só {0:N0}% livre. Uma limpeza ajuda bastante." -f $r.Livre) }
    if ($script:StartupItens) {
        $at = @($script:StartupItens.Values | Where-Object { $_.Ativo }).Count
        if ($at -gt 8) { $d += "$at programas abrem junto com o Windows. Na Inicialização eu mostro quais podem esperar." }
    }
    if ($s.RamTotal -gt 0 -and ($s.RamUso / $s.RamTotal) -gt 0.85) { $d += 'A memória está acima de 85%. Ligar a liberação automática no Painel ajuda.' }
    if ((Get-Pontuacao) -lt 85) { $d += 'Ainda há otimizações recomendadas desligadas. O Boost aplica todas de uma vez, com ponto de restauração antes.' }
    try {
        $sp = @(Get-SugestoesPrio | Where-Object { $_.Val -ne 5 })
        if ($sp.Count -gt 0) { $nm = Get-NomeExeAmigavel $sp[0].Exe; if (-not $nm) { $nm = $sp[0].Exe }; $d += "Dica: coloque o $nm com prioridade $($script:PrioNomes[$sp[0].Val]) em Prioridade de programas. Ele passa na frente quando o PC estiver ocupado." }
    } catch {}
    try { if (-not (Test-Semanal)) { $d += 'Ligue a revisão semanal em Manutenção: eu escolho o melhor horário pelo seu uso e ela só roda com o PC parado.' } } catch {}
    if ($null -ne $s.Temp -and $s.Temp -ge 85) { $d += "O processador está em $($s.Temp) °C. Deixe as saídas de ar livres; um suporte com ventilação ajuda muito no notebook." }
    return $d
}
$script:UI.BtnIaFechar.Add_Click({
    Set-Config 'ia_dispensado' (Get-Date).ToString('yyyy-MM-dd')
    $script:UI.IaCard.Visibility = 'Collapsed'
})
$script:UI.BtnIaVer.Add_Click({
    $r = $script:IaResultado
    if (-not $r) { Avisar 'Ainda estou analisando o PC. Tente de novo em alguns segundos.' 'Cloud IA' 'info'; return }
    $l = @()
    $l += 'Como você usa o PC (pelos programas instalados e usados nos últimos 14 dias):'
    $l += ''
    $ord = @($r.Pontos.GetEnumerator() | Sort-Object Value -Descending)
    $max = [math]::Max(1, [double]$ord[0].Value)
    foreach ($e in $ord) {
        $c = $script:CategoriasUso[$e.Key]
        $barra = ('█' * [int][math]::Round(12 * $e.Value / $max)).PadRight(12, '░')
        $l += ('{0}  {1}' -f $barra, $c.Nome)
        $ap = @($r.Achados[$e.Key]) -join ', '
        if ($ap) { $l += ('      ' + $ap) }
    }
    $dicas = @(Get-IaDicas)
    if ($dicas.Count -gt 0) { $l += ''; $l += 'O que eu faria agora:'; foreach ($x in $dicas) { $l += ('•  ' + $x) } }
    $l += ''; $l += ('{0} programas instalados analisados. Nada sai do seu PC.' -f @($r.Programas).Count)
    Avisar ($l -join "`n") 'Análise da Cloud IA' 'info'
})

function Get-ExesPerfil([string]$Cat) {
    $padroes = @{
        audio   = @("$env:ProgramData\Ableton\*\Program\Ableton Live*.exe", "$env:ProgramFiles\Image-Line\FL Studio*\FL64.exe", "$env:ProgramFiles\REAPER (x64)\reaper.exe", "$env:ProgramFiles\Steinberg\Cubase*\Cubase*.exe", "$env:ProgramFiles\PreSonus\Studio One*\Studio One.exe", "$env:ProgramFiles\Bitwig Studio\Bitwig Studio.exe")
        criacao = @("$env:ProgramFiles\obs-studio\bin\64bit\obs64.exe", "$env:ProgramFiles\Adobe\*\Adobe Premiere Pro.exe", "$env:ProgramFiles\Blackmagic Design\DaVinci Resolve\Resolve.exe")
    }
    $l = @()
    foreach ($p in @($padroes[$Cat])) { if ($p) { $l += @(Get-ChildItem -Path $p -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) } }
    return @($l | Sort-Object -Unique)
}
$script:UI.BtnIaPerfil.Add_Click({
    $r = $script:IaResultado; if (-not $r -or -not $r.Principal) { return }
    $cat = $r.Principal
    $exes = @(Get-ExesPerfil $cat)
    $plano = @('Ligar as otimizações recomendadas (com ponto de restauração antes)')
    switch ($cat) {
        'audio'    { $plano += 'Modo Desempenho, para o processador não "dormir" no meio da música'; if ($exes.Count) { $plano += ('Prioridade acima do normal para: ' + ($exes -join ', ')) } }
        'jogos'    { $plano += 'Modo Desempenho'; $plano += 'Otimização automática quando um jogo abrir' }
        'criacao'  { $plano += 'Modo Desempenho'; if ($exes.Count) { $plano += ('Prioridade acima do normal para: ' + ($exes -join ', ')) } }
        'trabalho' { $plano += 'Modo Equilíbrio (rápido e econômico)'; $plano += 'Sugestões de programas para tirar da inicialização' }
    }
    $plano += ('Salvar tudo como o perfil "' + $script:CategoriasUso[$cat].Nome + ' (Cloud IA)"')
    if (-not (Confirmar (($plano | ForEach-Object { '•  ' + $_ }) -join "`n") 'Montar seu perfil?' 'Montar perfil')) { return }
    $script:IaCat = $cat; $script:IaExes = $exes
    Show-Toast 'Montando seu perfil...' 'info'
    Start-PontoRestauracao 'Cloud Boost - perfil da Cloud IA' {
        param($ok)
        $cat = $script:IaCat
        $n = Invoke-Recomendados
        switch ($cat) {
            'audio'    { Set-Modo 'desempenho' $true }
            'jogos'    { Set-Modo 'desempenho' $true; Set-Config 'autojogo' '1' }
            'criacao'  { Set-Modo 'desempenho' $true }
            'trabalho' { Set-Modo 'equilibrio' $true }
        }
        foreach ($e in $script:IaExes) {
            Set-RegValue (Join-Path (Join-Path $script:IFEO $e) 'PerfOptions') 'CpuPriorityClass' 'DWord' 6
            Write-Historico 'Prioridade Acima do normal' $e
        }
        Update-Score | Out-Null
        $nomePerfil = $script:CategoriasUso[$cat].Nome + ' (Cloud IA)'
        $ids = @($script:Tweaks | Where-Object { Test-Tweak $_ } | ForEach-Object { $_.Id })
        $obj = [ordered]@{ Nome = $nomePerfil; Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Ids = $ids }
        $seguro = ($nomePerfil -replace '[\\/:*?"<>|]', '_')
        [IO.File]::WriteAllText((Join-Path $script:PerfilDir ($seguro + '.json')), (ConvertTo-Json -InputObject $obj -Depth 3), (New-Object System.Text.UTF8Encoding($false)))
        Set-Config 'ia_perfil' $cat
        Write-Historico 'Perfil aplicado' $nomePerfil
        $script:UI.IaCard.Visibility = 'Collapsed'
        $extra = ''
        if ($cat -eq 'jogos') { $extra = "`n`nDica: o Modo Gamer (no Painel) deixa o visual RGB e mostra o FPS nos jogos." }
        if ($cat -eq 'trabalho') { $extra = "`n`nDica: veja minhas sugestões em Inicialização." }
        Avisar ("Perfil ""$nomePerfil"" montado: $n otimizações novas, modo de desempenho ajustado" + $(if ($script:IaExes.Count) { ' e prioridade para ' + ($script:IaExes -join ', ') } else { '' }) + ".$extra") 'Perfil pronto' 'sucesso'
    }
})

# ---------------- Conselheiro da inicialização ----------------
function Get-StartupDispensaveis {
    if (-not $script:StartupItens) { return @() }
    return @($script:StartupItens.GetEnumerator() | Where-Object { $_.Value.Ativo -and (Get-InfoStartup $_.Value).V -eq 'esperar' } | ForEach-Object { $_.Key })
}
function Update-IaStartup {
    $ch = @(Get-StartupDispensaveis)
    if ($ch.Count -eq 0) { $script:UI.IaStartupCard.Visibility = 'Collapsed'; return }
    $nomes = @($ch | ForEach-Object { (Get-InfoStartup $script:StartupItens[$_]).Nome } | Sort-Object -Unique | Select-Object -First 5) -join ', '
    $mais = ''; if ($ch.Count -gt 5) { $mais = " e mais $($ch.Count - 5)" }
    $pesados = @($ch | Where-Object { (Get-InfoStartup $script:StartupItens[$_]).Imp -eq 'alto' }).Count
    $txt = "Encontrei $($ch.Count) programas que abrem com o Windows mas podem esperar você abrir: $nomes$mais."
    $nums = @('Nenhum', 'Um', 'Dois', 'Três', 'Quatro', 'Cinco', 'Seis', 'Sete', 'Oito', 'Nove', 'Dez')
    if ($pesados -eq 1) { $txt += ' Um deles pesa bastante na hora de ligar.' }
    elseif ($pesados -gt 1) { $n = [string]$pesados; if ($pesados -lt $nums.Count) { $n = $nums[$pesados] }; $txt += " $n deles pesam bastante na hora de ligar." }
    $txt += ' Desligar deixa o PC pronto mais rápido, e nada é desinstalado: dá para religar aqui mesmo.'
    $script:UI.IaStartupTexto.Text = $txt
    $script:UI.IaStartupCard.Visibility = 'Visible'
}
$script:UI.BtnIaStartup.Add_Click({
    $ch = Get-StartupDispensaveis
    foreach ($k in $ch) { try { Set-StartupItem $script:StartupItens[$k] $false } catch {} }
    Load-Startup
    Show-Toast "$($ch.Count) programas não abrem mais com o Windows. Dá para religar qualquer um aqui mesmo."
})

# ================================================================
#  FORMATAÇÃO GUIADA
# ================================================================
$script:Etapas = @(
    @{ Id = 'backup'; T = 'Faça backup do que é seu'
       D = 'Copie para um HD externo, pendrive ou nuvem: Área de Trabalho, Documentos, Imagens, Vídeos, Músicas e Downloads. Formatar apaga o disco do Windows inteiro.'
       B = @(@('Ver tamanho das pastas', 'tamanhos'), @('Abrir minha pasta', 'abrir_usuario')) },
    @{ Id = 'lista'; T = 'Salve a lista dos seus programas'
       D = 'Gere o arquivo de reinstalação (fica na pasta Downloads) e copie junto com o backup. Depois de formatar, o Cloud Boost reinstala tudo sozinho a partir dele.'
       B = @(, @('Gerar arquivo de reinstalação', 'exportar')) },
    @{ Id = 'licencas'; T = 'Anote logins e licenças'
       D = 'Programas pagos pedem conta ou serial de novo. Confira também se o Windows volta ativado sozinho.'
       B = @(, @('Verificar licença do Windows', 'licenca')) },
    @{ Id = 'pendrive'; T = 'Crie o pendrive de instalação'
       D = 'Baixe a Ferramenta de Criação de Mídia no site oficial da Microsoft e crie um pendrive de 8 GB ou mais (tudo nele é apagado).'
       B = @(, @('Baixar o Windows 11 (site oficial)', 'baixar_windows')) },
    @{ Id = 'drivers'; T = 'Baixe os drivers antes'
       D = 'Principalmente o de Wi-Fi e rede: guarde no pendrive. Sem ele, o PC pode voltar sem internet.'
       B = @(, @('Abrir o site de suporte', 'suporte')) },
    @{ Id = 'instalar'; T = 'Instale o Windows'
       D = 'Com o pendrive conectado, ligue o PC apertando a tecla do menu de boot e escolha o pendrive. Na instalação, escolha "Personalizada", apague só as partições do disco onde está o Windows e instale no espaço não alocado.'
       B = @() },
    @{ Id = 'depois'; T = 'Depois de instalar'
       D = 'Conecte à internet, rode o Windows Update e instale os drivers. Então abra o Cloud Boost: ele aplica o Boost, tira o bloatware e reinstala seus programas.'
       B = @(@('Preparar o Windows agora', 'preparar'), @('Reinstalar do arquivo', 'importar'), @('Abrir o Windows Update', 'windows_update')) }
)
$script:FormDicas = @{}

function Get-Fabricante {
    $r = $script:IaResultado
    if (-not $r -or -not $r.Fabricante) { return $null }
    foreach ($f in $script:Fabricantes) { if ($r.Fabricante -match $f.Rx) { return $f } }
    return $null
}
function Get-EtapasFeitas { return @((Get-Config 'formatacao' '') -split ',' | Where-Object { $_ }) }
function Update-FormProgresso {
    $f = Get-EtapasFeitas
    $script:UI.FormProgresso.Text = ('{0} de {1} concluídas' -f @($f | Where-Object { $script:Etapas.Id -contains $_ }).Count, $script:Etapas.Count)
}
function Update-FormIa {
    $r = $script:IaResultado
    if (-not $r) { return }
    $nome = Get-NomeUsuario
    $fab = Get-Fabricante
    $pc = ($r.Fabricante + ' ' + $r.Modelo).Trim()
    if ($nome) { $abre = "$nome, preparei" } else { $abre = 'Preparei' }
    $atencao = @($script:PedemAtencao | Where-Object { $rx = $_.Rx; @($r.Programas | Where-Object { $_ -match $rx }).Count -gt 0 })
    $txt = "$abre o passo a passo para o seu $pc. Encontrei $(@($r.Programas).Count) programas instalados"
    if ($atencao.Count -gt 0) { $txt += "; $($atencao.Count) deles pedem atenção antes de formatar (veja a etapa 3)" }
    $txt += '. Siga na ordem e marque cada etapa quando terminar.'
    $script:UI.FormIa.Text = $txt
    $script:FormDicas['licencas'] = (@($atencao | ForEach-Object { '•  ' + $_.Dica }) -join "`n")
    if ($fab) {
        $script:FormDicas['drivers'] = "Seu PC é $($fab.Nome) ($($r.Modelo)): os drivers ficam no site de suporte da $($fab.Nome). Procure pelo modelo exato."
        $script:FormDicas['instalar'] = "No seu $($fab.Nome): menu de boot = tecla $($fab.Boot) logo ao ligar. Para entrar na BIOS = $($fab.Bios)."
    } else {
        $script:FormDicas['drivers'] = "Seu PC: $pc. Procure o modelo no site do fabricante."
        $script:FormDicas['instalar'] = 'Teclas comuns de menu de boot: F12, F11, F9, F8 ou Esc, logo ao ligar.'
    }
    $script:FormDicas['pendrive'] = Get-RecomendacaoWindows $r
    foreach ($e in $script:Etapas) { if ($script:FormDicaTxt -and $script:FormDicaTxt.ContainsKey($e.Id)) { Set-FormDica $e.Id } }
}
# Qual Windows instalar: a edição que ativa sozinha, se o PC aguenta o 11 e por que não usar versões "leves"
function Get-RecomendacaoWindows($r) {
    $gb = 0; if ($r.Ram) { $gb = [math]::Round([double]$r.Ram / 1GB) }
    # Processador compatível com o Windows 11 (Intel 8ª geração em diante, Ryzen 2000 em diante)
    $cpuOk = $null; $cpu = [string]$r.CpuNome
    if ($cpu -match 'Core\(TM\) Ultra|Core Ultra') { $cpuOk = $true }
    elseif ($cpu -match 'i\d-(\d{4,5})') { $n = $matches[1]; $gen = [int]$n.Substring(0, 1); if ($n.Length -eq 5 -or $n.StartsWith('1')) { $gen = [int]$n.Substring(0, 2) }; $cpuOk = ($gen -ge 8) }
    elseif ($cpu -match 'Ryzen \d+ (PRO )?(\d)\d{3}') { $cpuOk = ([int]$matches[2] -ge 2) }
    $compat = ($r.Tpm2 -ne $false -and $cpuOk -ne $false)
    $ed = $null
    if ($r.ChaveFirmware -match 'Professional|Pro') { $ed = 'Pro'; $porque = 'a licença do Windows Pro está gravada na placa do seu PC: ele ativa sozinho, sem digitar chave' }
    elseif ($r.ChaveFirmware -match 'Core|Home') { $ed = 'Home'; $porque = 'a licença do Windows Home está gravada na placa do seu PC: instalando o Home ele ativa sozinho' }
    elseif ($r.Edicao -match 'Pro') { $ed = 'Pro'; $porque = 'é a edição que você usa hoje: a ativação volta sozinha pela sua conta Microsoft' }
    elseif ($r.Edicao -match 'Home') { $ed = 'Home'; $porque = 'é a edição que você usa hoje: a ativação volta sozinha pela sua conta Microsoft' }
    $t = ''
    if ($compat) { $t = 'Recomendo o Windows 11' } else { $t = 'Seu PC não passa nos requisitos oficiais do Windows 11 (TPM 2.0 ou processador). Recomendo reinstalar a mesma versão que você tem hoje' }
    if ($ed) { $t += " $ed, porque $porque." } else { $t += ', na mesma edição que você usa hoje (Home ou Pro), para ativar sozinho.' }
    if ($gb -gt 0) { $t += " Com $gb GB de RAM ele roda " + $(if ($gb -ge 8) { 'bem.' } else { 'no limite: feche programas pesados.' }) }
    $t += "`nHome ou Pro? No desempenho é igual. O Pro só acrescenta BitLocker, Área de Trabalho Remota e máquinas virtuais (Hyper-V)."
    $t += "`nEvite Windows " + [char]0x201C + 'leve' + [char]0x201D + ' modificado (Tiny11, Ghost Spectre, versões "Lite"): vêm de sites não oficiais, podem trazer vírus e param de receber atualizações de segurança. O Windows oficial com o Cloud Boost fica tão leve quanto, e dá para desfazer tudo.'
    return $t
}
function Set-FormDica([string]$Id) {
    $t = $script:FormDicaTxt[$Id]
    $d = $script:FormDicas[$Id]
    if ($d) { $t.Text = $d; $t.Parent.Visibility = 'Visible' } else { $t.Parent.Visibility = 'Collapsed' }
}
function Render-Formatacao {
    $p = $script:UI.FormPanel
    $p.Children.Clear()
    $script:FormDicaTxt = @{}
    $feitas = Get-EtapasFeitas
    $n = 0
    foreach ($e in $script:Etapas) {
        $n++
        $card = New-Card
        $g = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = 'Auto'
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = '*'
        $c3 = New-Object Windows.Controls.ColumnDefinition; $c3.Width = 'Auto'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2); $g.ColumnDefinitions.Add($c3)
        $num = New-Object Windows.Controls.Border
        $num.Width = 38; $num.Height = 38; $num.CornerRadius = '19'; $num.VerticalAlignment = 'Top'
        $num.Background = Brush '#2E2716'
        $nt = New-Tb "$n" 16 'Bold' '#E5B256'; $nt.HorizontalAlignment = 'Center'; $nt.VerticalAlignment = 'Center'
        $num.Child = $nt
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '18,0,18,0'
        [void]$sp.Children.Add((New-Tb $e.T 16 'SemiBold'))
        $d = New-Tb $e.D 13 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'; $d.LineHeight = 19
        [void]$sp.Children.Add($d)
        $bd = New-Object Windows.Controls.Border
        $bd.Margin = '0,10,0,0'; $bd.Padding = '12,9'; $bd.CornerRadius = '10'; $bd.Background = Brush '#1E1B14'; $bd.Visibility = 'Collapsed'
        $dica = New-Tb '' 12.5 'Normal' '#E5B256'; $dica.LineHeight = 18
        $bd.Child = $dica
        [void]$sp.Children.Add($bd)
        $script:FormDicaTxt[$e.Id] = $dica
        if ($e.B.Count -gt 0) {
            $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,12,0,0'
            $primeiro = $true
            foreach ($b in $e.B) {
                $bt = New-Btn $b[0] $primeiro $b[1] { Invoke-AcaoFormatacao $this.Tag $this }
                $bt.Margin = '0,0,8,0'; $bt.Padding = '14,8'
                [void]$wp.Children.Add($bt)
                $primeiro = $false
            }
            [void]$sp.Children.Add($wp)
        }
        $ck = New-Object Windows.Controls.CheckBox
        $ck.Style = $script:W.FindResource('Marca'); $ck.Content = 'Feito'; $ck.Margin = '0'; $ck.VerticalAlignment = 'Top'
        $ck.Tag = $e.Id; $ck.IsChecked = ($feitas -contains $e.Id)
        $ck.Add_Click({
            $f = @(Get-EtapasFeitas | Where-Object { $_ -ne $this.Tag })
            if ($this.IsChecked) { $f += $this.Tag }
            Set-Config 'formatacao' ($f -join ',')
            Update-FormProgresso
        })
        [Windows.Controls.Grid]::SetColumn($sp, 1); [Windows.Controls.Grid]::SetColumn($ck, 2)
        [void]$g.Children.Add($num); [void]$g.Children.Add($sp); [void]$g.Children.Add($ck)
        $card.Child = $g
        [void]$p.Children.Add($card)
    }
    Update-FormProgresso
    if ($script:IaResultado) { Update-FormIa } else { Start-AnaliseIa }
}

$script:WorkTamanhos = {
    $r = @()
    foreach ($n in @('Desktop', 'MyDocuments', 'MyPictures', 'MyVideos', 'MyMusic')) {
        $p = [Environment]::GetFolderPath($n)
        if ($p -and (Test-Path $p)) { $t = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; $r += , @((Split-Path $p -Leaf), [double]$t) }
    }
    $dl = Join-Path $env:USERPROFILE 'Downloads'
    if (Test-Path $dl) { $t = (Get-ChildItem -LiteralPath $dl -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; $r += , @('Downloads', [double]$t) }
    return @{ Itens = $r }
}
function Invoke-AcaoFormatacao([string]$Acao, $Botao) {
    switch ($Acao) {
        'abrir_usuario' { Start-Process explorer.exe $env:USERPROFILE }
        'tamanhos' {
            $script:FormDicas['backup'] = 'Calculando o tamanho das pastas...'; Set-FormDica 'backup'
            Start-Async -Work $script:WorkTamanhos -Done {
                param($r)
                $tot = 0.0; $l = @()
                foreach ($i in $r.Itens) { $tot += $i[1]; $l += ('{0}: {1}' -f $i[0], (Format-Bytes $i[1])) }
                $script:FormDicas['backup'] = (($l -join '   ·   ') + "`nTotal: " + (Format-Bytes $tot) + '. Um HD externo ou pendrive com folga acima disso resolve.')
                Set-FormDica 'backup'
            }
        }
        'exportar' {
            if (-not $script:Winget) { try { $script:Winget = (Get-Command winget -ErrorAction Stop).Source } catch {} }
            $desk = Get-PastaSegura
            $txt = Join-Path $desk 'Cloud Boost - lista de programas.txt'
            $lista = @(); if ($script:IaResultado) { $lista = @($script:IaResultado.Programas) }
            Set-Content -LiteralPath $txt -Value (@("Programas instalados em $env:COMPUTERNAME - $((Get-Date).ToString('dd/MM/yyyy'))", '') + $lista) -Encoding UTF8
            if ($script:Winget) {
                $json = Join-Path $desk 'Cloud Boost - reinstalar programas.json'
                [void](Start-Tarefa 'Gerando o arquivo de reinstalação' ("& '{0}' export -o '{1}' --accept-source-agreements" -f $script:Winget, $json) {
                    Show-Toast 'Arquivos salvos na pasta Downloads: a lista completa (.txt) e o arquivo de reinstalação (.json). Copie os dois junto com o backup.'
                })
            } else { Show-Toast 'Lista de programas salva na pasta Downloads.' }
            Write-Historico 'Formatação' 'Lista de programas gerada'
        }
        'licenca' {
            $info = 'Não consegui verificar.'
            try {
                $sls = Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction Stop
                $ativo = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction Stop | Where-Object { $_.LicenseStatus -eq 1 }).Count -gt 0
                if ($sls.OA3xOriginalProductKey) { $info = 'A chave do Windows está gravada na placa-mãe do seu PC. Depois de formatar, ele se ativa sozinho ao conectar na internet (use a mesma edição: Home ou Pro).' }
                elseif ($ativo) { $info = 'O Windows está ativado com licença digital. Se a licença estiver ligada à sua conta Microsoft, ele se reativa sozinho; confira em Configurações > Ativação.' }
                else { $info = 'O Windows não aparece como ativado. Tenha a chave do produto em mãos antes de formatar.' }
            } catch {}
            Avisar $info 'Licença do Windows' 'info'
        }
        'baixar_windows' { Start-Process 'https://www.microsoft.com/pt-br/software-download/windows11' }
        'suporte' {
            $f = Get-Fabricante
            if ($f) { Start-Process $f.Site } else { Start-Process ('https://www.google.com/search?q=' + [uri]::EscapeDataString((($script:IaResultado.Fabricante + ' ' + $script:IaResultado.Modelo).Trim()) + ' drivers suporte')) }
        }
        'windows_update' { Start-Process 'ms-settings:windowsupdate' }
        'importar' {
            if (-not $script:Winget) { try { $script:Winget = (Get-Command winget -ErrorAction Stop).Source } catch {} }
            if (-not $script:Winget) { Avisar 'O winget ainda não está disponível. Abra a Microsoft Store e atualize o "Instalador de Aplicativo".' 'Falta o winget' 'aviso'; return }
            $dlg = New-Object Microsoft.Win32.OpenFileDialog
            $dlg.Filter = 'Arquivo de reinstalação (*.json)|*.json'
            if ($dlg.ShowDialog() -ne $true) { return }
            [void](Start-Tarefa 'Reinstalando seus programas' ("& '{0}' import -i '{1}' --accept-source-agreements --accept-package-agreements --ignore-unavailable --disable-interactivity" -f $script:Winget, $dlg.FileName))
        }
        'preparar' { Start-PrepararWindows }
    }
}

function Start-PrepararWindows {
    $sel = @()
    if ($script:Tiles -and $script:Tiles.Count -gt 0) { $sel = @(Get-SelecaoInstalar) }
    if ($sel.Count -eq 0) { $sel = @($script:Catalogo | Where-Object { $script:CatalogoEssenciais -contains $_.Id }) }
    $txt = "•  Criar um ponto de restauração`n•  Aplicar o Boost e o modo Desempenho`n•  Remover o bloatware essencial`n•  Instalar: " + (($sel | ForEach-Object { $_.Nome }) -join ', ')
    $txt += "`n`nPara escolher outros programas, marque-os antes em Instalar programas."
    if (-not (Confirmar $txt 'Preparar o Windows?' 'Começar')) { return }
    $script:PosSel = $sel
    $o = $script:UI
    $o.BoostTitulo.Text = 'Preparando o Windows'
    $o.BoostSub.Text = 'Pode continuar usando o PC.'
    $o.BoostBarra.Value = 5
    $o.BoostEtapa.Text = 'Criando ponto de restauração...'
    $o.BoostLista.Children.Clear()
    $o.BoostResultado.Visibility = 'Collapsed'; $o.BtnBoostOk.Visibility = 'Collapsed'; $o.BoostNota.Text = ''
    $o.BoostOverlay.Visibility = 'Visible'
    Start-PontoRestauracao 'Cloud Boost - pos-formatacao' {
        param($ok)
        $o = $script:UI
        if ($ok) { Add-BoostLinha 'Ponto de restauração criado' } else { Add-BoostLinha 'Ponto de restauração não criado agora' 'aviso' }
        $o.BoostBarra.Value = 30
        $o.BoostEtapa.Text = 'Aplicando as otimizações...'; Update-Tela
        $n = Invoke-Recomendados
        Set-Modo 'desempenho' $true
        Update-Score | Out-Null
        Add-BoostLinha "$n otimizações aplicadas e modo Desempenho ativo"
        $o.BoostBarra.Value = 55
        $o.BoostEtapa.Text = 'Removendo bloatware (pode levar um minuto)...'
        $pk = @($script:Bloat | Where-Object { $_.Nivel -eq 'Essencial' } | ForEach-Object { $_.Pkg })
        Start-Async -Work $script:WorkRemoverAppx -Arg @{ Pkgs = $pk; Prov = $true } -Done {
            param($r)
            $n = 0; if ($r) { $n = $r.N }
            Add-BoostLinha "$n apps de fábrica removidos"
            if (-not $script:Visitado['PagInstalar']) { $script:Visitado['PagInstalar'] = $true; Render-Catalogo }
            Complete-PosFormatacao
        }
    }
}
Add-Etapa '07f_ia'

# ================================================================
#  CLOUD IA 2: recomenda otimizações pelo seu uso, explica a
#  inicialização em português, sugere prioridades, escolhe o
#  horário da revisão semanal e compara o PC com consoles,
#  jogos e programas. Tudo offline.
# ================================================================
Add-Type -AssemblyName System.Drawing

# ---------------- Contexto do usuário ----------------
function Get-ContextoIa {
    $r = $script:IaResultado
    $c = @{ Cat = $null; RamGB = 0; Ssd = $true; Notebook = $false; WhatsLoja = $false }
    if ($r) {
        $c.Cat = $r.Principal
        if ($r.Ram) { $c.RamGB = [int][math]::Round([double]$r.Ram / 1GB) }
        if ($null -ne $r.Ssd) { $c.Ssd = [bool]$r.Ssd }
        $c.Notebook = [bool]$r.Notebook
        $c.WhatsLoja = (@(@($r.AppsLoja) | Where-Object { $_ -match 'WhatsApp' }).Count -gt 0)
    }
    $perfil = Get-Config 'ia_perfil' ''
    if ($perfil -and $script:CategoriasUso.Contains($perfil)) { $c.Cat = $perfil }
    if ($c.RamGB -eq 0 -and $script:Sync.RamTotal) { $c.RamGB = [int][math]::Round([double]$script:Sync.RamTotal / 1GB) }
    return $c
}

# ---------------- Otimizações: o que a IA recomenda para VOCÊ ----------------
$script:EstiloVeredito = @{
    rec    = @('IA: recomendo', '#16291F', '#3DD68C')
    opc    = @('IA: opcional', '#1B2836', '#5AA9F0')
    evitar = @('IA: melhor não', '#2E1A1D', '#F0616D')
    incompat = @('Não serve para este PC', '#20242B', '#8B93A1')
}
function Get-IaVeredito($t) {
    # Primeiro o motor: se o hardware não permite, nem chega a ser opção
    $cp = Get-Compat $t
    if ($cp[0] -eq 'nao') { return @('incompat', $cp[1]) }
    $c = Get-ContextoIa
    $audio = ($c.Cat -eq 'audio'); $jogos = ($c.Cat -eq 'jogos')
    $uso = 'o seu uso'; if ($c.Cat) { $uso = $script:CategoriasUso[$c.Cat].Nome.ToLower() }
    switch ($t.Id) {
        'power_throttling' {
            if ($audio) { return @('rec', 'Essencial para música: o Windows não "freia" a DAW e os plugins quando a janela fica atrás de outra.') }
            if ($c.Notebook) { return @('rec', 'Deixa o PC mais esperto. Na bateria gasta um pouco mais, e o modo Economia compensa.') }
        }
        'prioridade_jogos' { if (-not $jogos) { return @('opc', "Pensado para jogos. Para $uso quase não muda nada, mas também não atrapalha.") } }
        'apps_fundo' {
            if ($c.WhatsLoja) { return @('evitar', 'Seu WhatsApp é da Microsoft Store: com isso ligado ele deixa de avisar mensagens com a janela fechada.') }
            return @('opc', 'Nenhum app importante da Loja roda escondido no seu PC. Pode ligar se quiser.')
        }
        'transparencia' { return @('opc', 'Só visual. Alivia um pouco o vídeo integrado, mas o Windows fica menos bonito.') }
        'inicio_rapido' {
            if ($audio) { return @('rec', 'Com interface de áudio USB, cada boot limpo faz o driver voltar certinho: menos estalos e menos "interface não encontrada".') }
            return @('opc', 'Cada boot começa do zero (mais estável), em troca de alguns segundos a mais para ligar.')
        }
        'sysmain' {
            if ($c.Ssd) { return @('evitar', 'Seu Windows está em SSD: desligar não ganha nada e alguns programas podem abrir mais devagar.') }
            return @('opc', 'Seu disco é HD: só desligue se ele viver em 100% de uso.')
        }
        'indexacao' {
            if ($c.Ssd) { return @('evitar', 'No SSD a indexação quase não pesa, e sem ela a pesquisa do Iniciar fica lenta.') }
            return @('opc', 'Em HD alivia o disco, mas a pesquisa do Iniciar fica lenta.')
        }
        'compressao_mem' {
            if ($c.RamGB -ge 16) {
                if ($audio) { return @('rec', "Com $($c.RamGB) GB sobra memória: o processador para de comprimir RAM e fica livre para o áudio.") }
                return @('opc', "Com $($c.RamGB) GB de RAM é seguro desligar. O ganho é pequeno.")
            }
            return @('evitar', "Com $($c.RamGB) GB de RAM a compressão ajuda: deixe ligada.")
        }
        'paginacao_kernel' {
            if ($c.RamGB -ge 16) { return @('opc', "Com $($c.RamGB) GB dá para ligar com segurança. Ganho pequeno.") }
            return @('evitar', 'Precisa de 16 GB de RAM ou mais.')
        }
        'vbs' {
            if ($jogos) { return @('opc', 'Ganha alguns FPS, mas o PC fica menos protegido contra drivers maliciosos.') }
            return @('evitar', "Para $uso o ganho é pequeno e você perde uma proteção importante do Windows.")
        }
        'hags' {
            if ($audio) { return @('evitar', 'Em alguns notebooks causa estalos e picos de latência no áudio. Para quem toca, melhor deixar como está.') }
            return @('opc', 'Varia de PC para PC: teste e compare.')
        }
        'fse' {
            if ($jogos) { return @('opc', 'Só ajuda alguns jogos antigos.') }
            return @('evitar', 'Fora de jogos antigos não muda nada, e o Alt+Tab fica mais lento.')
        }
        'mouse_fila' { return @('evitar', 'Mito da internet: não muda a resposta do mouse e ainda pede para reiniciar.') }
    }
    if ($t.Rec) { return @('rec', 'Seguro para qualquer uso. Faz parte do Boost.') }
    if ($t.Ganho -eq 'Duvidoso') { return @('evitar', 'Ganho não comprovado. Só mexa se souber o motivo.') }
    return @('opc', 'Questão de gosto. Não faz diferença grande no seu caso.')
}
function Update-ResumoIaTweaks {
    $c = Get-ContextoIa
    $n = @{ rec = 0; opc = 0; evitar = 0; incompat = 0 }; $faltam = 0; $contra = 0
    foreach ($t in $script:Tweaks) {
        $v = (Get-IaVeredito $t)[0]; $n[$v]++
        if ($v -eq 'rec' -and -not (Test-Tweak $t)) { $faltam++ }
        if ($v -in @('evitar', 'incompat') -and (Test-Tweak $t)) { $contra++ }
    }
    $quem = 'Ainda estou conhecendo o seu PC'
    if ($script:IaResultado) {
        $uso = 'uso geral'; if ($c.Cat) { $uso = $script:CategoriasUso[$c.Cat].Nome.ToLower() }
        $disco = 'HD'; if ($c.Ssd) { $disco = 'SSD' }
        $tipo = 'PC de mesa'; if ($c.Notebook) { $tipo = 'notebook' }
        $quem = "Olhei o seu uso ($uso) e o seu $tipo ($($c.RamGB) GB de RAM, Windows em $disco)"
    }
    $txt = "$quem. Recomendo $($n.rec) otimizações"
    if ($faltam -eq 1) { $txt += ' (1 ainda desligada)' } elseif ($faltam -gt 1) { $txt += " ($faltam ainda desligadas)" } else { $txt += ' (todas já ativas)' }
    $txt += ", deixo $($n.opc) como opcionais e em $($n.evitar) é melhor não mexer no seu caso."
    if ($n.incompat -eq 1) { $txt += ' 1 não serve para o hardware deste PC e fica travada.' } elseif ($n.incompat -gt 1) { $txt += " $($n.incompat) não servem para o hardware deste PC e ficam travadas." }
    if ($contra -eq 1) { $txt += ' Atenção: 1 delas está ligada e eu desligaria (veja em "Melhor não mexer").' }
    elseif ($contra -gt 1) { $txt += " Atenção: $contra delas estão ligadas e eu desligaria (veja em ""Melhor não mexer"")." }
    $script:UI.TwIaTexto.Text = $txt
    if ($faltam -gt 0 -or $contra -gt 0) { $script:UI.BtnTwIa.Visibility = 'Visible' } else { $script:UI.BtnTwIa.Visibility = 'Collapsed' }
}
$script:UI.BtnTwIa.Add_Click({
    $lista = @($script:Tweaks | Where-Object { (Get-IaVeredito $_)[0] -eq 'rec' -and -not (Test-Tweak $_) })
    $desfazer = @($script:Tweaks | Where-Object { (Get-IaVeredito $_)[0] -in @('evitar', 'incompat') -and (Test-Tweak $_) })
    if ($lista.Count -eq 0 -and $desfazer.Count -eq 0) { Show-Toast 'O seu PC já está do jeito que eu recomendo.'; return }
    $txt = ''
    if ($lista.Count -gt 0) { $txt += "Ligar:`n" + (($lista | ForEach-Object { '•  ' + $_.Nome }) -join "`n") }
    if ($desfazer.Count -gt 0) { if ($txt) { $txt += "`n`n" }; $txt += "Desfazer (melhor não no seu caso):`n" + (($desfazer | ForEach-Object { '•  ' + $_.Nome }) -join "`n") }
    if (-not (Confirmar $txt 'Deixar o PC como a Cloud IA recomenda?' 'Aplicar')) { return }
    if (-not (Enter-Operacao 'Sugestões da Cloud IA')) { return }
    $script:IaTwLista = $lista; $script:IaTwDesfazer = $desfazer
    Show-Toast 'Criando ponto de restauração antes...' 'info'
    Start-PontoRestauracao 'Cloud Boost - sugestões da Cloud IA' {
        param($ok)
        $n = 0; $rein = $false
        foreach ($t in $script:IaTwLista) { try { Invoke-Tweak $t; $n++; if ($t.Reiniciar) { $rein = $true } } catch {} }
        foreach ($t in $script:IaTwDesfazer) { try { Undo-Tweak $t; $n++; if ($t.Reiniciar) { $rein = $true } } catch {} }
        Exit-Operacao
        Update-EstadoTweaks
        Sync-Tweaks
        Update-Score | Out-Null
        Update-ResumoIaTweaks
        Write-Historico 'Sugestões da Cloud IA' "$n otimizações"
        $msg = "$n ajuste(s) feitos como a Cloud IA recomenda."; if ($rein) { $msg += ' Algumas valem depois de reiniciar.' }
        Show-Toast $msg
    }
})

# ---------------- Inicialização em português ----------------
$script:StartupConhecidos = @(
    @{ Rx = 'SecurityHealth|Windows Defender|MSASCui'; Nome = 'Segurança do Windows'; Tipo = 'Sistema'; Desc = 'O ícone do antivírus do Windows na barra de tarefas.'; V = 'manter'; Imp = '' },
    @{ Rx = 'Audio Control Panel|AudioControlPanel|Ableton USB'; Nome = 'Painel da interface de áudio'; Tipo = 'Áudio'; Desc = 'Controla a sua interface de áudio USB (buffer e latência). Ligado, o Ableton já encontra a interface pronta.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Bt ?Midi|BLE ?MIDI|MIDIberry|Bluetooth MIDI'; Nome = 'Conector MIDI por Bluetooth'; Tipo = 'Áudio'; Desc = 'Conecta teclados e controladores MIDI sem fio. Para quem toca, melhor manter.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Focusrite|Behringer|\bUMC|Audient|Universal Control|MOTU|Steinberg|Yamaha Steinberg|Roland|M-Audio|Arturia'; Nome = ''; Tipo = 'Áudio'; Desc = 'Programa da sua interface ou equipamento de áudio. Mantenha para o som funcionar certinho.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Realtek|RtkAud|RAVCpl|MaxxAudio|Dolby|Nahimic|\bDTS\b'; Nome = ''; Tipo = 'Driver de som'; Desc = 'Efeitos e painel do som do PC. Mantenha.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Synaptics|ETDCtrl|\bElan|SynTP|Precision Touchpad'; Nome = 'Touchpad'; Tipo = 'Driver'; Desc = 'Gestos do touchpad. Sem ele o touchpad pode ficar limitado.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'IntelGraphicsSoftware|igfx|Intel.*Graphics|Intel.*Command Center'; Nome = 'Central de vídeo Intel'; Tipo = 'Driver de vídeo'; Desc = 'Só o painel de ajustes do vídeo Intel: o driver funciona sem ele. Abre quando você precisar ajustar algo.'; V = 'decide'; Imp = 'baixo' },
    @{ Rx = 'NVIDIA|nvcontainer|NvBackend'; Nome = ''; Tipo = 'Driver de vídeo'; Desc = 'Recursos da placa NVIDIA. Mantenha.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Radeon|AMD Software|RadeonSoftware'; Nome = ''; Tipo = 'Driver de vídeo'; Desc = 'Recursos da placa AMD. Mantenha.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'Armoury|MyASUS|AsusOptimization|ASUS'; Nome = ''; Tipo = 'Fabricante'; Desc = 'Teclas de atalho, bateria e ventoinhas do notebook. Melhor manter.'; V = 'manter'; Imp = 'baixo' },
    @{ Rx = 'brave\.exe'; Nome = 'Brave'; Tipo = 'Navegador'; Desc = 'Deixa o Brave pré-carregado escondido para abrir um pouquinho mais rápido. Sem isso ele abre normal quando você clicar.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'chrome\.exe'; Nome = 'Google Chrome'; Tipo = 'Navegador'; Desc = 'Deixa o Chrome pré-carregado escondido para abrir mais rápido. Sem isso ele abre normal quando você clicar.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'msedge\.exe|MicrosoftEdge'; Nome = 'Microsoft Edge'; Tipo = 'Navegador'; Desc = 'Pré-carrega o Edge escondido, mesmo que você não use ele.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'opera(gx)?\.exe|\\Opera'; Nome = 'Opera'; Tipo = 'Navegador'; Desc = 'Pré-carrega o Opera escondido.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'steam\.exe|steamwebhelper|\\Steam\\'; Nome = 'Steam'; Tipo = 'Jogos'; Desc = 'Loja e biblioteca de jogos. Só precisa abrir na hora de jogar, e ao abrir sozinho já começa a baixar atualizações.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'EpicGames'; Nome = 'Epic Games'; Tipo = 'Jogos'; Desc = 'Loja de jogos da Epic. Abre quando você for jogar.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'Battle\.net|EADesktop|EA app|Ubisoft|GalaxyClient|RiotClient'; Nome = ''; Tipo = 'Jogos'; Desc = 'Launcher de jogos. Só precisa na hora de jogar.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'utweb|uTorrent'; Nome = 'uTorrent Web'; Tipo = 'Downloads'; Desc = 'Programa de torrent. Aberto, fica usando internet e disco em segundo plano.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'qbittorrent|BitTorrent'; Nome = ''; Tipo = 'Downloads'; Desc = 'Programa de torrent. Aberto, fica usando internet e disco.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = '\bFing\b'; Nome = 'Fing'; Tipo = 'Rede'; Desc = 'Mostra os aparelhos conectados no seu Wi-Fi. Não precisa ficar aberto o tempo todo.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'Discord'; Nome = 'Discord'; Tipo = 'Comunicação'; Desc = 'Chat e voz. Se você não conversa nele o dia inteiro, pode abrir só quando for usar.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'Spotify'; Nome = 'Spotify'; Tipo = 'Música'; Desc = 'Abre o Spotify escondido. Pode abrir quando for ouvir.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = '\bTeams\b|ms-teams'; Nome = 'Microsoft Teams'; Tipo = 'Comunicação'; Desc = 'Só vale abrir sozinho se você usa para trabalho todo dia.'; V = 'decide'; Imp = 'alto' },
    @{ Rx = 'Zoom'; Nome = 'Zoom'; Tipo = 'Comunicação'; Desc = 'Abre o Zoom escondido. As reuniões funcionam igual sem isso.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'Telegram'; Nome = 'Telegram'; Tipo = 'Comunicação'; Desc = 'Você recebe mensagens no PC assim que liga. Se não precisa, pode esperar.'; V = 'decide'; Imp = 'baixo' },
    @{ Rx = 'WhatsApp'; Nome = 'WhatsApp'; Tipo = 'Comunicação'; Desc = 'Você recebe mensagens no PC assim que liga. Se não precisa, pode esperar.'; V = 'decide'; Imp = 'baixo' },
    @{ Rx = 'OneDrive'; Nome = 'OneDrive'; Tipo = 'Nuvem'; Desc = 'Sincroniza seus arquivos com a nuvem da Microsoft. Se você guarda coisas nele, mantenha.'; V = 'decide'; Imp = 'médio' },
    @{ Rx = 'GoogleDrive|Google Drive'; Nome = 'Google Drive'; Tipo = 'Nuvem'; Desc = 'Sincroniza seus arquivos com o Google Drive. Se usa, mantenha.'; V = 'decide'; Imp = 'médio' },
    @{ Rx = 'Dropbox'; Nome = 'Dropbox'; Tipo = 'Nuvem'; Desc = 'Sincroniza seus arquivos com o Dropbox. Se usa, mantenha.'; V = 'decide'; Imp = 'médio' },
    @{ Rx = 'AnyDesk|TeamViewer|RustDesk'; Nome = ''; Tipo = 'Acesso remoto'; Desc = 'Só precisa abrir sozinho se alguém acessa o seu PC de fora.'; V = 'decide'; Imp = 'baixo' },
    @{ Rx = 'Creative Cloud|CCXProcess|Adobe'; Nome = 'Adobe Creative Cloud'; Tipo = 'Criação'; Desc = 'Atualizador da Adobe. Os programas abrem normal sem ele.'; V = 'esperar'; Imp = 'alto' },
    @{ Rx = 'CCleaner'; Nome = 'CCleaner'; Tipo = 'Limpeza'; Desc = 'O Cloud Boost já faz a limpeza. Não precisa abrir com o Windows.'; V = 'esperar'; Imp = 'médio' },
    @{ Rx = 'LGHUB|Logitech|Razer|Corsair|iCUE|SteelSeries'; Nome = ''; Tipo = 'Periféricos'; Desc = 'Luzes e botões extras do mouse/teclado. Sem ele, eles funcionam no modo padrão.'; V = 'decide'; Imp = 'médio' },
    @{ Rx = 'Overwolf|Medal|Wallpaper ?Engine'; Nome = ''; Tipo = 'Extras'; Desc = 'Extra que fica rodando em segundo plano.'; V = 'esperar'; Imp = 'médio' }
)
$script:CacheInfoStartup = @{}
$script:CacheIcones = @{}
function Get-ExeDoStartup($it) {
    $cmd = [Environment]::ExpandEnvironmentVariables([string]$it.Cmd).Trim()
    if ($cmd -match '\.lnk"?$') {
        $lnk = $cmd.Trim('"')
        if (Test-Path -LiteralPath $lnk) {
            try {
                if (-not $script:WShell) { $script:WShell = New-Object -ComObject WScript.Shell }
                $alvo = $script:WShell.CreateShortcut($lnk).TargetPath
                if ($alvo) { return $alvo }
            } catch {}
        }
        return $lnk
    }
    if ($cmd -match '^"([^"]+)"') { return $matches[1] }
    if ($cmd -match '^(.+?\.exe)') { return $matches[1] }
    return $cmd
}
function Get-IconeExe([string]$Caminho) {
    if (-not $Caminho -or -not ($Caminho -match '\.(exe|lnk)$') -or -not (Test-Path -LiteralPath $Caminho)) { return $null }
    if ($script:CacheIcones.ContainsKey($Caminho)) { return $script:CacheIcones[$Caminho] }
    $img = $null
    try {
        $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($Caminho)
        if ($ic) {
            $img = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
            $img.Freeze()
            $ic.Dispose()
        }
    } catch {}
    $script:CacheIcones[$Caminho] = $img
    return $img
}
function Get-InfoStartup($it) {
    $k = [string]$it.Nome + '|' + [string]$it.Cmd
    if ($script:CacheInfoStartup.ContainsKey($k)) { return $script:CacheInfoStartup[$k] }
    $exe = Get-ExeDoStartup $it
    $alvo = ([string]$it.Nome + ' ' + $exe + ' ' + [string]$it.Cmd)
    $fd = $null; $empresa = $null
    if ($exe -and (Test-Path -LiteralPath $exe)) {
        try { $vi = [Diagnostics.FileVersionInfo]::GetVersionInfo($exe); $fd = $vi.FileDescription; if (-not $fd) { $fd = $vi.ProductName }; $empresa = $vi.CompanyName } catch {}
    }
    if ($fd) { $fd = ($fd -replace '\(R\)|\(TM\)|®|™', '').Trim() }
    $info = $null
    foreach ($c in $script:StartupConhecidos) {
        if ($alvo -match $c.Rx) {
            $nome = $c.Nome; if (-not $nome) { if ($fd) { $nome = $fd } else { $nome = ($it.Nome -replace '\.lnk$', '') } }
            $info = @{ Nome = $nome; Tipo = $c.Tipo; Desc = $c.Desc; V = $c.V; Imp = $c.Imp }
            break
        }
    }
    if (-not $info) {
        $nome = $fd; if (-not $nome) { $nome = ($it.Nome -replace '\.lnk$', '') }
        $v = 'decide'; $desc = 'Não conheço bem este programa. Se você não usa logo que liga o PC, pode desligar: nada é desinstalado.'
        if ($alvo -match $script:InicioEssencial) { $v = 'manter'; $desc = 'Parece ser de driver ou do fabricante do PC. Melhor manter.' }
        elseif ($alvo -match $script:InicioDispensavel) { $v = 'esperar'; $desc = 'Programa comum que não precisa abrir sozinho. Pode esperar você abrir.' }
        if ($empresa) { $desc = "De $($empresa.Trim()). $desc" }
        $info = @{ Nome = $nome; Tipo = ''; Desc = $desc; V = $v; Imp = '' }
    }
    $info.Impacto = @{ 'alto' = 'pesa bastante'; 'médio' = 'pesa um pouco'; 'baixo' = 'quase nada' }[[string]$info.Imp]
    $info.Img = Get-IconeExe $exe
    $info.Exe = $exe
    $script:CacheInfoStartup[$k] = $info
    return $info
}

# ---------------- Prioridade: sugestões da IA ----------------
function Get-NomeExeAmigavel([string]$Exe) {
    $mapa = [ordered]@{
        '^ableton live' = 'Ableton Live'; '^fl(64)?\.exe' = 'FL Studio'; '^reaper' = 'REAPER'; '^cubase' = 'Cubase'; '^studio one' = 'Studio One'
        '^bitwig' = 'Bitwig Studio'; '^obs(64|32)' = 'OBS Studio'; '^resolve' = 'DaVinci Resolve'; 'premiere' = 'Adobe Premiere'
        '^utweb' = 'uTorrent Web'; '^qbittorrent' = 'qBittorrent'; '^onedrive' = 'OneDrive'; '^chrome' = 'Google Chrome'; '^brave' = 'Brave'
        '^msedge' = 'Microsoft Edge'; '^discord' = 'Discord'; '^steam' = 'Steam'; '^spotify' = 'Spotify'; '^holyrics' = 'Holyrics'; '^propresenter' = 'ProPresenter'
    }
    foreach ($e in $mapa.GetEnumerator()) { if ($Exe -match $e.Key) { return $e.Value } }
    return $null
}
function Get-SugestoesPrio {
    $c = Get-ContextoIa
    $audio = ($c.Cat -eq 'audio')
    $lista = @(
        @{ P = @("$env:ProgramData\Ableton\*\Program\Ableton Live*.exe"); Val = $(if ($audio) { 3 } else { 6 }); Por = 'Sua DAW. Com prioridade alta o áudio não engasga quando outro programa pesa (ideal ao vivo).' },
        @{ P = @("$env:ProgramFiles\Image-Line\FL Studio*\FL64.exe"); Val = $(if ($audio) { 3 } else { 6 }); Por = 'DAW: o áudio não engasga quando outro programa pesa.' },
        @{ P = @("$env:ProgramFiles\REAPER (x64)\reaper.exe", "$env:ProgramFiles\Steinberg\Cubase*\Cubase*.exe", "$env:ProgramFiles\PreSonus\Studio One*\Studio One.exe", "$env:ProgramFiles\Bitwig Studio\Bitwig Studio.exe"); Val = $(if ($audio) { 3 } else { 6 }); Por = 'DAW: o áudio não engasga quando outro programa pesa.' },
        @{ P = @("$env:ProgramFiles\obs-studio\bin\64bit\obs64.exe"); Val = 6; Por = 'Gravações e lives sem perder quadros.' },
        @{ P = @("$env:ProgramFiles\Blackmagic Design\DaVinci Resolve\Resolve.exe", "$env:ProgramFiles\Adobe\*\Adobe Premiere Pro.exe"); Val = 6; Por = 'Edição de vídeo mais fluida na linha do tempo.' },
        @{ P = @("$env:ProgramFiles\Holyrics\Holyrics.exe", "${env:ProgramFiles(x86)}\Holyrics\Holyrics.exe", "$env:ProgramFiles\Renewed Vision\ProPresenter\ProPresenter.exe"); Val = 6; Por = 'Projeção e telão sem travadinhas.' },
        @{ P = @("$env:APPDATA\uTorrent Web\utweb.exe", "$env:ProgramFiles\qBittorrent\qbittorrent.exe"); Val = 5; Por = 'Baixa arquivos em segundo plano. Cedendo a vez, não atrapalha o resto.' },
        @{ P = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe"); Val = 5; Por = 'Sincroniza arquivos em segundo plano: pode ceder a vez.' }
    )
    $res = @()
    foreach ($s in $lista) {
        foreach ($p in $s.P) {
            $achado = @(Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($achado.Count -gt 0) {
                $exe = $achado[0].Name
                $atual = Get-RegValue (Join-Path (Join-Path $script:IFEO $exe) 'PerfOptions') 'CpuPriorityClass'
                if ($null -eq $atual -or [int]$atual -ne $s.Val) { $res += @{ Exe = $exe; Val = $s.Val; Por = $s.Por; Atual = $atual } }
                break
            }
        }
    }
    return $res
}
function Update-IaPrio {
    $p = $script:UI.PrioIaLista
    $p.Children.Clear()
    $sug = @(Get-SugestoesPrio)
    if ($sug.Count -eq 0) { $script:UI.PrioIaCard.Visibility = 'Collapsed'; return }
    $script:UI.PrioIaCard.Visibility = 'Visible'
    $cores = @{ 3 = '#F0616D'; 6 = '#E5B256'; 5 = '#5AA9F0' }
    foreach ($s in $sug) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,4,0,8'
        foreach ($w in @('*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $sp = New-Object Windows.Controls.StackPanel
        $topo = New-Object Windows.Controls.WrapPanel
        $nm = Get-NomeExeAmigavel $s.Exe; if (-not $nm) { $nm = $s.Exe }
        $t1 = New-Tb $nm 14 'SemiBold'; $t1.Margin = '0,0,10,0'
        [void]$topo.Children.Add($t1)
        [void]$topo.Children.Add((New-Selo ('Sugiro: ' + $script:PrioNomes[$s.Val]) '#20242B' $cores[$s.Val]))
        [void]$sp.Children.Add($topo)
        $d = New-Tb $s.Por 12.5 'Normal' '#8B93A1'; $d.Margin = '0,3,0,0'
        [void]$sp.Children.Add($d)
        $b = New-Btn 'Aplicar' $true ($s.Exe + '|' + $s.Val) {
            $par = ([string]$this.Tag).Split('|')
            Set-RegValue (Join-Path (Join-Path $script:IFEO $par[0]) 'PerfOptions') 'CpuPriorityClass' 'DWord' ([int]$par[1])
            Write-Historico ('Prioridade ' + $script:PrioNomes[[int]$par[1]]) $par[0]
            Show-Toast ("{0} vai abrir sempre com prioridade {1}. Feche e abra o programa para valer." -f $par[0], $script:PrioNomes[[int]$par[1]])
            Load-Prio
        }
        $b.Margin = '0'; $b.VerticalAlignment = 'Center'
        [Windows.Controls.Grid]::SetColumn($b, 1)
        [void]$g.Children.Add($sp); [void]$g.Children.Add($b)
        [void]$p.Children.Add($g)
    }
}

# ---------------- Revisão semanal: a IA escolhe o horário ----------------
$script:DiasSemana = [ordered]@{ Monday = 'Seg'; Tuesday = 'Ter'; Wednesday = 'Qua'; Thursday = 'Qui'; Friday = 'Sex'; Saturday = 'Sáb'; Sunday = 'Dom' }
$script:DiasLongos = @{ Monday = 'segunda'; Tuesday = 'terça'; Wednesday = 'quarta'; Thursday = 'quinta'; Friday = 'sexta'; Saturday = 'sábado'; Sunday = 'domingo' }
$script:HorasSemanal = @('09:00', '12:00', '13:00', '15:00', '18:00', '21:00')
$script:ArqRevisao = Join-Path $env:ProgramData 'MisaControl\ultima_revisao.txt'
function Get-SugestaoSemanal {
    $dias = @('Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday')
    $r = @{ Dia = 'Tuesday'; Hora = '13:00'; Dados = $false }
    $uso = $null; if ($script:IaResultado) { $uso = @($script:IaResultado.Uso) }
    if ($uso -and $uso.Count -eq 168) {
        $melhor = 0; $dm = -1
        for ($d = 1; $d -le 6; $d++) {
            $soma = 0; for ($h = 0; $h -lt 24; $h++) { $soma += [int]$uso[$d * 24 + $h] }
            if ($soma -gt $melhor) { $melhor = $soma; $dm = $d }
        }
        if ($dm -ge 0 -and $melhor -ge 3) {
            $hs = New-Object System.Collections.ArrayList
            for ($h = 8; $h -lt 23; $h++) { for ($k = 0; $k -lt [int]$uso[$dm * 24 + $h]; $k++) { [void]$hs.Add($h) } }
            if ($hs.Count -gt 0) {
                $med = [int]$hs[[int][math]::Floor($hs.Count / 2)]
                $mais = $script:HorasSemanal | Sort-Object { [math]::Abs([int]$_.Substring(0, 2) - $med) } | Select-Object -First 1
                $r.Dia = $dias[$dm]; $r.Hora = $mais; $r.Dados = $true
            }
        }
    }
    return $r
}
function Get-UltimaRevisao {
    if (-not (Test-Path -LiteralPath $script:ArqRevisao)) { return $null }
    try {
        $l = ([string](Get-Content -LiteralPath $script:ArqRevisao -TotalCount 1)).Split('|')
        return @{ Data = [datetime]::ParseExact($l[0], 'yyyy-MM-dd HH:mm', $null); Lib = [double]$l[1] }
    } catch { return $null }
}
function Render-Semanal {
    $o = $script:UI
    $sug = Get-SugestaoSemanal
    $dia = Get-Config 'semanal_dia' $sug.Dia; $hora = Get-Config 'semanal_hora' $sug.Hora
    $o.SemanalDias.Children.Clear(); $o.SemanalHoras.Children.Clear()
    foreach ($d in $script:DiasSemana.Keys) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $script:W.FindResource('Pilula'); $rb.GroupName = 'SemDia'; $rb.Content = $script:DiasSemana[$d]; $rb.Tag = $d
        $rb.IsChecked = ($d -eq $dia)
        $rb.Add_Click({ Set-Config 'semanal_dia' ([string]$this.Tag); Update-SemanalTexto; if (Test-Semanal) { Register-Semanal $true } })
        [void]$o.SemanalDias.Children.Add($rb)
    }
    foreach ($h in $script:HorasSemanal) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $script:W.FindResource('Pilula'); $rb.GroupName = 'SemHora'; $rb.Content = $h; $rb.Tag = $h
        $rb.IsChecked = ($h -eq $hora)
        $rb.Add_Click({ Set-Config 'semanal_hora' ([string]$this.Tag); Update-SemanalTexto; if (Test-Semanal) { Register-Semanal $true } })
        [void]$o.SemanalHoras.Children.Add($rb)
    }
    Update-SemanalTexto
}
function Update-SemanalTexto {
    $o = $script:UI
    $sug = Get-SugestaoSemanal
    $dia = Get-Config 'semanal_dia' $sug.Dia; $hora = Get-Config 'semanal_hora' $sug.Hora
    $txt = "Sugestão da Cloud IA: $($script:DiasLongos[$sug.Dia]) às $($sug.Hora)."
    if ($sug.Dados) { $txt += ' Pelos últimos 14 dias, é quando o seu PC costuma estar ligado. Domingo fica de fora.' }
    else { $txt += ' Ainda não tenho histórico suficiente; uso um horário de almoço, que costuma ter o PC ligado e parado.' }
    if ($dia -ne $sug.Dia -or $hora -ne $sug.Hora) { $txt += " Você escolheu $($script:DiasLongos[$dia]) às $hora." }
    $o.SemanalIa.Text = $txt
    $u = Get-UltimaRevisao
    if ($u) {
        $o.SemanalUltima.Text = ("Última revisão: {0}, {1} às {2} · {3} liberados." -f $script:DiasLongos[$u.Data.DayOfWeek.ToString()], $u.Data.ToString('dd/MM'), $u.Data.ToString('HH:mm'), (Format-Bytes $u.Lib))
    } elseif (Test-Semanal) { $o.SemanalUltima.Text = 'Ligada. A primeira revisão ainda não rodou.' }
    else { $o.SemanalUltima.Text = '' }
}
$script:ScriptRevisao = @'
# Revisão semanal do Cloud Boost (roda como SYSTEM, com o PC parado)
$ErrorActionPreference = 'SilentlyContinue'
$pasta = Join-Path $env:ProgramData 'MisaControl'
$letra = $env:SystemDrive.Substring(0, 1)
$antes = (Get-PSDrive -Name $letra).Free
$limite = (Get-Date).AddDays(-2)
$temps = @(Join-Path $env:SystemRoot 'Temp')
foreach ($u in @(Get-ChildItem (Join-Path $env:SystemDrive 'Users') -Directory -Force)) { $temps += (Join-Path $u.FullName 'AppData\Local\Temp') }
foreach ($t in $temps) {
    if (Test-Path -LiteralPath $t) { Get-ChildItem -LiteralPath $t -Force -Recurse -File | Where-Object { $_.LastWriteTime -lt $limite } | Remove-Item -Force }
}
Get-ChildItem (Join-Path $env:ProgramData 'Microsoft\Windows\WER') -Recurse -Force -File | Remove-Item -Force
# Drivers: atualizações oficiais do Windows Update (se o usuário ligou)
if (([string](Get-Content -LiteralPath (Join-Path $pasta 'drivers_auto.txt') -TotalCount 1)).Trim() -eq '1') {
    try {
        Checkpoint-Computer -Description 'Cloud Boost - revisao semanal (drivers)' -RestorePointType MODIFY_SETTINGS
        $sess = New-Object -ComObject Microsoft.Update.Session
        $sess.ClientApplicationID = 'Misa Control'
        $res = $sess.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        $coll = New-Object -ComObject Microsoft.Update.UpdateColl
        for ($i = 0; $i -lt $res.Updates.Count; $i++) { $u = $res.Updates.Item($i); if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$coll.Add($u) }
        $nDrv = 0
        if ($coll.Count -gt 0) {
            $dl = $sess.CreateUpdateDownloader(); $dl.Updates = $coll; [void]$dl.Download()
            $ins = $sess.CreateUpdateInstaller(); $ins.Updates = $coll; $rr = $ins.Install()
            for ($i = 0; $i -lt $coll.Count; $i++) { if ($rr.GetUpdateResult($i).ResultCode -eq 2) { $nDrv++ } }
        }
        Set-Content -LiteralPath (Join-Path $pasta 'ultima_drivers.txt') -Value ((Get-Date).ToString('dd/MM/yyyy HH:mm') + '|' + $nDrv)
    } catch {}
}
DISM /Online /Cleanup-Image /RestoreHealth | Out-Null
sfc /scannow | Out-Null
Optimize-Volume -DriveLetter $letra | Out-Null
$depois = (Get-PSDrive -Name $letra).Free
$lib = [math]::Max(0, [double]$depois - [double]$antes)
Set-Content -LiteralPath (Join-Path $pasta 'ultima_revisao.txt') -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm') + '|' + $lib)
'@
# Grava (ou atualiza) o script da revisão semanal; versões novas do app trazem passos novos
function Write-ScriptRevisao {
    $pasta = Join-Path $env:ProgramData 'MisaControl'
    if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Path $pasta -Force | Out-Null }
    $arq = Join-Path $pasta 'revisao.ps1'
    [IO.File]::WriteAllText($arq, $script:ScriptRevisao, (New-Object System.Text.UTF8Encoding($true)))
    return $arq
}
function Register-Semanal([bool]$Silencioso = $false) {
    $sug = Get-SugestaoSemanal
    $dia = Get-Config 'semanal_dia' $sug.Dia; $hora = Get-Config 'semanal_hora' $sug.Hora
    $pasta = Join-Path $env:ProgramData 'MisaControl'
    if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Path $pasta -Force | Out-Null }
    $arq = Write-ScriptRevisao
    $acao = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $arq + '"')
    $gat = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $dia -At $hora
    $quem = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $cfg = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfIdle -IdleDuration (New-TimeSpan -Minutes 10) -IdleWaitTimeout (New-TimeSpan -Hours 3) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 2)
    $cfg.IdleSettings.StopOnIdleEnd = $true
    $cfg.IdleSettings.RestartOnIdle = $true
    Register-ScheduledTask -TaskName $script:TarefaNome -Action $acao -Trigger $gat -Principal $quem -Settings $cfg -Description 'Revisão semanal criada pelo Cloud Boost' -Force | Out-Null
    if (-not $Silencioso) { Show-Toast ("Revisão semanal ligada: toda {0} às {1}, só com o PC parado." -f $script:DiasLongos[$dia], $hora) }
    else { Show-Toast ("Revisão semanal remarcada para {0} às {1}." -f $script:DiasLongos[$dia], $hora) }
    Update-SemanalTexto
}

# ---------------- Comparar meu PC ----------------
# Escala: PS4 = 100 (vídeo) e i7-1165G7 = 100 (processador). Estimativas.
$script:TabelaGpu = @(
    @('RTX ?5090', 1200), @('RTX ?5080', 850), @('RTX ?5070 ?Ti', 700), @('RTX ?5070', 600), @('RTX ?5060 ?Ti', 470), @('RTX ?5060', 420),
    @('RTX ?4090', 950), @('RTX ?4080', 750), @('RTX ?4070 ?(Ti|SUPER)', 620), @('RTX ?4070', 520), @('RTX ?4060 ?Ti', 420), @('RTX ?4060', 360), @('RTX ?4050', 290),
    @('RTX ?3090', 620), @('RTX ?3080', 550), @('RTX ?3070', 420), @('RTX ?3060 ?Ti', 380), @('RTX ?3060', 320), @('RTX ?3050', 230),
    @('RTX ?2080', 400), @('RTX ?2070', 340), @('RTX ?2060', 270), @('GTX ?1660', 230), @('GTX ?1650 ?(SUPER|Ti)', 175), @('GTX ?1650', 145),
    @('GTX ?1080', 330), @('GTX ?1070', 260), @('GTX ?1060', 190), @('GTX ?1050 ?Ti', 135), @('GTX ?1050', 110), @('GTX ?9[6-8]0', 130),
    @('MX ?[45]\d0', 95), @('MX ?[23]\d0', 65), @('MX ?1\d0', 50),
    @('RX ?9070', 700), @('RX ?79\d0', 780), @('RX ?78\d0', 560), @('RX ?77\d0', 480), @('RX ?76\d0', 340), @('RX ?69\d0', 560), @('RX ?68\d0', 480), @('RX ?67\d0', 400),
    @('RX ?66\d0', 320), @('RX ?65\d0', 160), @('RX ?5[67]\d0', 300), @('RX ?5500', 200), @('RX ?5[78]0', 190), @('RX ?5[45]0', 100),
    @('Arc.*B5\d0', 360), @('Arc.*A7\d0', 330), @('Arc.*A5\d0', 240), @('Arc.*A3\d0', 140), @('Arc(\(TM\))? (130|140)V', 170), @('Arc', 120),
    @('890M|880M', 200), @('780M', 180), @('760M', 150), @('680M', 145), @('660M', 110),
    @('Iris.*Xe', 75), @('Iris.*Plus', 45), @('Iris', 40), @('UHD', 30), @('HD Graphics', 22), @('Vega ?(8|10|11)|Radeon\(TM\) Graphics|Radeon Graphics', 60), @('Vega', 45)
)
$script:Consoles = @(
    @('Nintendo Switch', 25), @('Steam Deck', 55), @('Xbox One', 70), @('PlayStation 4', 100), @('Xbox Series S', 220),
    @('PlayStation 5', 360), @('Xbox Series X', 390)
)
$script:RefCpu = @(
    @('PC de escritório (i3 de 10ª geração)', 55), @('PC gamer de entrada (Ryzen 5 5600)', 150), @('PC intermediário (i5-13400)', 190), @('PC topo de linha (i9-14900K)', 420)
)
$script:RefGpuPc = @(
    @('PC gamer de entrada (RTX 3050)', 230), @('PC gamer médio (RTX 4060)', 360), @('PC gamer topo (RTX 4080)', 750)
)
$script:JogosRef = @(
    @('Roblox', 15, 40), @('League of Legends', 15, 40), @('Minecraft', 25, 70), @('The Sims 4', 25, 70), @('Valorant', 30, 70),
    @('Rocket League', 40, 110), @('Fortnite', 45, 170), @('GTA V', 55, 140), @('Counter-Strike 2', 85, 170), @('Forza Horizon 5', 100, 230),
    @('EA Sports FC', 110, 220), @('Elden Ring', 140, 270), @('Call of Duty: Warzone', 150, 280), @('Red Dead Redemption 2', 150, 300), @('Cyberpunk 2077', 190, 380)
)
# Programas: processador, RAM (GB), vídeo
$script:ProgramasRef = @(
    @('Navegador, Office e Zoom', 25, 4, 10), @('Holyrics / ProPresenter (projeção)', 40, 8, 30), @('Ableton Live (projetos ao vivo)', 60, 8, 20),
    @('Ableton com Kontakt e Omnisphere pesados', 110, 16, 20), @('FL Studio / REAPER', 55, 8, 20), @('Photoshop', 60, 8, 40), @('OBS: live em 1080p', 90, 8, 70),
    @('CapCut / edição simples', 70, 8, 60), @('Premiere / DaVinci em 1080p', 110, 16, 120), @('Edição de vídeo em 4K', 190, 32, 250), @('Blender (3D)', 130, 16, 160),
    @('Máquina virtual', 100, 16, 20)
)
function Get-ScoreGpu([string]$Nome) {
    foreach ($l in $script:TabelaGpu) { if ($Nome -match $l[0]) { return [double]$l[1] } }
    return 60.0
}
function Get-ScoreCpu([string]$Nome, [int]$Threads) {
    if ($Threads -le 0) { $Threads = 4 }
    $gf = 0.9; $sf = 1.0
    if ($Nome -match 'Ultra') { $gf = 1.2; $sf = 1.0 }
    elseif ($Nome -match 'i\d-(\d{4,5})([A-Z]*\d?)') {
        $num = $matches[1]; $suf = $matches[2]
        $gen = [int]$num.Substring(0, 1)
        if ($num.Length -eq 5) { $gen = [int]$num.Substring(0, 2) }
        elseif ($num.StartsWith('1')) { $gen = [int]$num.Substring(0, 2) }
        $gf = 0.6; if ($gen -ge 8) { $gf = 0.7 }; if ($gen -ge 10) { $gf = 0.8 }; if ($gen -ge 11) { $gf = 0.95 }; if ($gen -ge 12) { $gf = 1.15 }; if ($gen -ge 14) { $gf = 1.2 }
        if ($suf -match '^U') { $sf = 0.85 } elseif ($suf -match '^G\d') { $sf = 0.95 } elseif ($suf -match '^H') { $sf = 1.1 } else { $sf = 1.2 }
    } elseif ($Nome -match 'Ryzen \d+ (PRO )?(\d)(\d)\d\d([A-Z]*)') {
        $ser = [int]$matches[2]; $suf = $matches[4]
        $gf = 0.75; if ($ser -ge 3) { $gf = 0.85 }; if ($ser -ge 5) { $gf = 1.0 }; if ($ser -ge 6) { $gf = 1.05 }; if ($ser -ge 7) { $gf = 1.2 }; if ($ser -ge 8) { $gf = 1.3 }
        if ($suf -match '^U') { $sf = 0.85 } elseif ($suf -match '^H') { $sf = 1.05 } else { $sf = 1.15 }
    } elseif ($Nome -match 'Celeron|Pentium|Athlon|N\d{3,4}') { $gf = 0.45 }
    return [math]::Round(21 * [math]::Pow($Threads, 0.8) * $gf * $sf)
}
function Get-PerfilHardware($r) {
    $cpu = ($r.Pecas | Where-Object { $_.Tipo -eq 'cpu' } | Select-Object -First 1)
    $gpu = ($r.Pecas | Where-Object { $_.Tipo -eq 'gpu' } | Select-Object -First 1)
    $ram = ($r.Pecas | Where-Object { $_.Tipo -eq 'ram' } | Select-Object -First 1)
    $th = 4; if ($cpu -and $cpu.L2 -match '(\d+) threads') { $th = [int]$matches[1] }
    $gb = 8; if ($ram -and $ram.L1 -match '(\d+)') { $gb = [int]$matches[1] }
    return @{ CpuNome = [string]$cpu.L1; GpuNome = [string]$gpu.L1; Cpu = (Get-ScoreCpu ([string]$cpu.L1) $th); Gpu = (Get-ScoreGpu ([string]$gpu.L1)); Ram = $gb }
}
function New-BarraCmp([string]$Nome, [double]$Valor, [double]$Max, [bool]$Voce) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,4,0,4'
    foreach ($w in @('250', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
    $cor = '#C9CED8'; $peso = 'Normal'; if ($Voce) { $cor = '#E5B256'; $peso = 'Bold' }
    $t = New-Tb $Nome 13 $peso $cor; $t.VerticalAlignment = 'Center'; $t.TextTrimming = 'CharacterEllipsis'; $t.TextWrapping = 'NoWrap'
    $trilho = New-Object Windows.Controls.Border; $trilho.Height = 14; $trilho.CornerRadius = '7'; $trilho.Background = Brush '#20242B'
    $barra = New-Object Windows.Controls.Grid
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = New-Object Windows.GridLength ([math]::Max(0.02, $Valor / $Max)), 'Star'
    $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = New-Object Windows.GridLength ([math]::Max(0.0001, 1 - $Valor / $Max)), 'Star'
    $barra.ColumnDefinitions.Add($c1); $barra.ColumnDefinitions.Add($c2)
    $f = New-Object Windows.Controls.Border; $f.CornerRadius = '7'
    if ($Voce) { $f.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Ouro') } else { $f.Background = Brush '#3A404C' }
    $f.RenderTransformOrigin = '0,0.5'
    $sc = New-Object Windows.Media.ScaleTransform 0, 1; $f.RenderTransform = $sc
    $e = New-Object Windows.Media.Animation.QuarticEase; $e.EasingMode = 'EaseOut'
    $a = New-Anim 0 1 900; $a.EasingFunction = $e
    $sc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $a)
    [void]$barra.Children.Add($f)
    $trilho.Child = $barra
    [Windows.Controls.Grid]::SetColumn($trilho, 1)
    [void]$g.Children.Add($t); [void]$g.Children.Add($trilho)
    return $g
}
function New-LinhaVeredito([string]$Nome, [string]$Rotulo, [string]$Cor, [string]$Fundo, [string]$Detalhe) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
    foreach ($w in @('*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
    $sp = New-Object Windows.Controls.StackPanel
    [void]$sp.Children.Add((New-Tb $Nome 13.5 'SemiBold'))
    if ($Detalhe) { $d = New-Tb $Detalhe 11.5 'Normal' '#8B93A1'; [void]$sp.Children.Add($d) }
    $s = New-Selo $Rotulo $Fundo $Cor; $s.Margin = '12,0,0,0'
    [Windows.Controls.Grid]::SetColumn($s, 1)
    [void]$g.Children.Add($sp); [void]$g.Children.Add($s)
    return $g
}
function Get-VereditoRazao([double]$Razao) {
    if ($Razao -ge 1.3) { return @('Roda liso', '#3DD68C', '#16291F') }
    if ($Razao -ge 1.0) { return @('Roda bem', '#5AA9F0', '#1B2836') }
    if ($Razao -ge 0.7) { return @('Roda no limite', '#F0B429', '#2B2410') }
    return @('Pesado demais', '#F0616D', '#2E1A1D')
}
function Render-Comparacao($r) {
    if ($r) { $script:HwCmp = Get-PerfilHardware $r }
    $h = $script:HwCmp; if (-not $h) { return }
    $o = $script:UI
    $p = $o.CmpPanel
    $p.Children.Clear()
    $aba = 'consoles'; if ($o.CmpJogos.IsChecked) { $aba = 'jogos' } elseif ($o.CmpProgramas.IsChecked) { $aba = 'programas' }
    # Resumo da IA
    $abaixo = $null; $acima = $null
    foreach ($c in $script:Consoles) { if ($c[1] -le $h.Gpu) { $abaixo = $c[0] } elseif (-not $acima) { $acima = $c[0] } }
    $txtGpu = "Para jogos, o vídeo do seu PC ($($h.GpuNome))"
    if ($abaixo -and $acima) { $txtGpu += " fica entre um $abaixo e um $acima." }
    elseif ($acima) { $txtGpu += " fica abaixo de um $acima." }
    else { $txtGpu += ' passa de todos os consoles atuais.' }
    $nivel = 'de escritório'; if ($h.Cpu -ge 80) { $nivel = 'intermediário' }; if ($h.Cpu -ge 170) { $nivel = 'forte' }; if ($h.Cpu -ge 300) { $nivel = 'topo de linha' }
    $txtCpu = " Para trabalhar e criar, o processador ($($h.CpuNome)) é de nível $nivel, com $($h.Ram) GB de RAM."
    $o.CmpResumo.Text = $txtGpu + $txtCpu
    switch ($aba) {
        'consoles' {
            $t1 = New-Tb 'PARA JOGOS (vídeo)' 11 'Bold' '#7D8594'; $t1.Margin = '0,0,0,6'; [void]$p.Children.Add($t1)
            $itens = @($script:Consoles + $script:RefGpuPc + , @('Seu PC', $h.Gpu)) | Sort-Object { [double]$_[1] } -Descending
            $max = [double](@($itens | ForEach-Object { [double]$_[1] }) | Measure-Object -Maximum).Maximum
            foreach ($i in $itens) { [void]$p.Children.Add((New-BarraCmp $i[0] ([double]$i[1]) $max ($i[0] -eq 'Seu PC'))) }
            $t2 = New-Tb 'PARA TRABALHAR E CRIAR (processador)' 11 'Bold' '#7D8594'; $t2.Margin = '0,18,0,6'; [void]$p.Children.Add($t2)
            $itens = @($script:RefCpu + , @('Seu PC', $h.Cpu)) | Sort-Object { [double]$_[1] } -Descending
            $max = [double](@($itens | ForEach-Object { [double]$_[1] }) | Measure-Object -Maximum).Maximum
            foreach ($i in $itens) { [void]$p.Children.Add((New-BarraCmp $i[0] ([double]$i[1]) $max ($i[0] -eq 'Seu PC'))) }
        }
        'jogos' {
            foreach ($j in $script:JogosRef) {
                $baixo = [double]$j[1]; $alto = [double]$j[2]
                if ($h.Gpu -ge $alto * 1.1) { $v = @('Roda liso', '#3DD68C', '#16291F'); $d = '1080p no gráfico médio/alto, 60 FPS ou mais' }
                elseif ($h.Gpu -ge $baixo) { $v = @('Roda no baixo', '#5AA9F0', '#1B2836'); $d = '1080p no gráfico baixo, perto de 60 FPS' }
                elseif ($h.Gpu -ge $baixo * 0.65) { $v = @('Roda no mínimo', '#F0B429', '#2B2410'); $d = 'resolução reduzida e gráfico mínimo, 30 a 45 FPS' }
                else { $v = @('Pesado demais', '#F0616D', '#2E1A1D'); $d = 'precisa de placa de vídeo dedicada' }
                [void]$p.Children.Add((New-LinhaVeredito $j[0] $v[0] $v[1] $v[2] $d))
            }
        }
        'programas' {
            foreach ($pr in $script:ProgramasRef) {
                $raz = [math]::Min([math]::Min($h.Cpu / [double]$pr[1], $h.Ram / [double]$pr[2]), $h.Gpu / [double]$pr[3])
                $v = Get-VereditoRazao $raz
                $falta = ''
                if ($h.Ram / [double]$pr[2] -lt 1) { $falta = "pede $($pr[2]) GB de RAM" }
                elseif ($h.Gpu / [double]$pr[3] -lt 1) { $falta = 'o vídeo integrado limita' }
                elseif ($h.Cpu / [double]$pr[1] -lt 1) { $falta = 'o processador fica no talo' }
                [void]$p.Children.Add((New-LinhaVeredito $pr[0] $v[0] $v[1] $v[2] $falta))
            }
        }
    }
    $nota = New-Tb 'Estimativa pelas peças do seu PC, com a memória em dual channel. Drivers, temperatura e o modo de desempenho mudam o resultado real.' 11.5 'Normal' '#6E7684'
    $nota.Margin = '0,14,0,0'
    [void]$p.Children.Add($nota)
}
foreach ($n in @('CmpConsoles', 'CmpJogos', 'CmpProgramas')) { $script:UI[$n].Add_Click({ Render-Comparacao $null }) }
Add-Etapa '07g_ia2'

# ================================================================
#  GANHOS REAIS: tudo medido no próprio PC (nada estimado)
#  - tempo para ligar o Windows (registro de desempenho do Windows)
#  - memória liberada e espaço limpo (somados a cada uso)
#  - programas fora da inicialização
#  - processador e temperatura em cada modo, comparados ao Equilíbrio
# ================================================================
$script:ArqGanhos = Join-Path $script:DataDir 'ganhos.txt'
$script:Inv = [Globalization.CultureInfo]::InvariantCulture
$script:Ganhos = @{}

function Read-Ganhos {
    $g = @{}
    if (Test-Path -LiteralPath $script:ArqGanhos) {
        foreach ($l in [IO.File]::ReadAllLines($script:ArqGanhos)) {
            $i = $l.IndexOf('=')
            if ($i -gt 0) { $g[$l.Substring(0, $i)] = $l.Substring($i + 1) }
        }
    }
    if (-not $g.ContainsKey('Desde')) {
        # Para quem já usava: começa a contar do primeiro registro do histórico
        $d = Get-Date
        try {
            $h = @(Get-Historico)
            if ($h.Count -gt 0) { $d = [datetime]::ParseExact($h[0].Data, 'dd/MM/yyyy HH:mm', $script:Inv) }
        } catch {}
        $g['Desde'] = $d.ToString('yyyy-MM-dd HH:mm', $script:Inv)
        $script:Ganhos = $g
        Save-Ganhos
    }
    $script:Ganhos = $g
}
function Save-Ganhos {
    try {
        $linhas = foreach ($k in ($script:Ganhos.Keys | Sort-Object)) { $k + '=' + [string]$script:Ganhos[$k] }
        [IO.File]::WriteAllLines($script:ArqGanhos, [string[]]$linhas)
    } catch {}
}
function Get-GanhoNum([string]$K) {
    $v = 0.0
    if ($script:Ganhos.ContainsKey($K)) { [void][double]::TryParse([string]$script:Ganhos[$K], [Globalization.NumberStyles]::Float, $script:Inv, [ref]$v) }
    return $v
}
function Set-GanhoNum([string]$K, [double]$V) { $script:Ganhos[$K] = $V.ToString('R', $script:Inv) }
function Get-GanhosDesde { return [datetime]::ParseExact([string]$script:Ganhos['Desde'], 'yyyy-MM-dd HH:mm', $script:Inv) }

# Soma um ganho (memória liberada, espaço limpo)
function Add-Ganho([string]$Tipo, [double]$Bytes) {
    if ($Bytes -le 0) { return }
    Set-GanhoNum ($Tipo + '_total') ((Get-GanhoNum ($Tipo + '_total')) + $Bytes)
    Set-GanhoNum ($Tipo + '_vezes') ((Get-GanhoNum ($Tipo + '_vezes')) + 1)
    Save-Ganhos
    if ($script:PaginaAtual -eq 'PagPainel') { Update-Ganhos }
}

# Amostra do modo atual: processador sob uso (acima de 20%) e temperatura.
# Chamada pelo relógio da interface a cada ~20 s, mesmo com o app minimizado.
$script:UltAmostra = [datetime]::MinValue
$script:AmostrasSemSalvar = 0
function Add-AmostraModo($s) {
    if (((Get-Date) - $script:UltAmostra).TotalSeconds -lt 20) { return }
    if ($null -eq $s.Cpu) { return }
    $script:UltAmostra = Get-Date
    $m = Get-ModoAtual
    if ($s.Clock -and [double]$s.Cpu -ge 20) {
        Set-GanhoNum ("clk_$m" + '_s') ((Get-GanhoNum ("clk_$m" + '_s')) + [double]$s.Clock)
        Set-GanhoNum ("clk_$m" + '_n') ((Get-GanhoNum ("clk_$m" + '_n')) + 1)
    }
    if ($s.Temp -and [double]$s.Temp -gt 15 -and [double]$s.Temp -lt 110) {
        Set-GanhoNum ("tmp_$m" + '_s') ((Get-GanhoNum ("tmp_$m" + '_s')) + [double]$s.Temp)
        Set-GanhoNum ("tmp_$m" + '_n') ((Get-GanhoNum ("tmp_$m" + '_n')) + 1)
    }
    $script:AmostrasSemSalvar++
    if ($script:AmostrasSemSalvar -ge 6) { $script:AmostrasSemSalvar = 0; Save-Ganhos }
}
function Get-MediaModo([string]$Tipo, [string]$Modo, [int]$Min) {
    $n = Get-GanhoNum ("$Tipo" + "_$Modo" + '_n')
    if ($n -lt $Min) { return $null }
    return (Get-GanhoNum ("$Tipo" + "_$Modo" + '_s')) / $n
}

# Tempo para ligar: evento 100 do Windows (Diagnostics-Performance), em milissegundos
$script:WorkBoot = {
    param($desde)
    $r = @{ Antes = $null; Depois = $null; NDepois = 0; Erro = $null }
    try {
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 80 -ErrorAction Stop)
        $lista = New-Object System.Collections.ArrayList
        foreach ($e in $ev) {
            try {
                $x = [xml]$e.ToXml()
                $bt = ($x.Event.EventData.Data | Where-Object { $_.Name -eq 'BootTime' } | Select-Object -First 1).'#text'
                if ($bt -and [double]$bt -gt 3000 -and [double]$bt -lt 900000) { [void]$lista.Add(@{ T = $e.TimeCreated; Ms = [double]$bt }) }
            } catch {}
        }
        # Mediana: um boot com atualização do Windows não estraga a conta
        function Get-Mediana($v) { $o = @($v | Sort-Object); if ($o.Count -eq 0) { return $null }; return [double]$o[[int][math]::Floor($o.Count / 2)] }
        $antes = @($lista | Where-Object { $_.T -lt $desde } | Select-Object -First 5 | ForEach-Object { $_.Ms })
        $depois = @($lista | Where-Object { $_.T -ge $desde } | Select-Object -First 3 | ForEach-Object { $_.Ms })
        $r.Antes = Get-Mediana $antes
        $r.Depois = Get-Mediana $depois
        $r.NDepois = $depois.Count
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
function Format-Duracao([double]$Ms) {
    $s = [math]::Round($Ms / 1000)
    if ($s -lt 60) { return "$s s" }
    return ('{0}min {1:00}s' -f [math]::Floor($s / 60), ($s % 60))
}
$script:BootMedido = $null
function Start-MedirBoot {
    Start-Async -Work $script:WorkBoot -Arg (Get-GanhosDesde) -Done {
        param($r)
        $script:BootMedido = $r
        if ($r -and $r.Antes) { Set-GanhoNum 'boot_antes' $r.Antes }
        if ($r -and $r.Depois) { Set-GanhoNum 'boot_agora' $r.Depois }
        Save-Ganhos
        Update-Ganhos
    }
}

function Update-Ganhos {
    $o = $script:UI
    $o.GnDesde.Text = 'desde ' + (Get-GanhosDesde).ToString('dd/MM/yyyy')
    # Ligar o Windows
    $antes = Get-GanhoNum 'boot_antes'; $agora = Get-GanhoNum 'boot_agora'
    if ($antes -gt 0 -and $agora -gt 0) {
        $o.GnBoot.Text = Format-Duracao $agora
        $dif = ($antes - $agora) / $antes * 100
        if ($dif -ge 3) { $o.GnBootInfo.Text = ('era {0}: {1:N0}% mais rápido' -f (Format-Duracao $antes), $dif); $o.GnBootInfo.Foreground = Brush '#3DD68C' }
        elseif ($dif -le -3) { $o.GnBootInfo.Text = ('era {0}: algo novo está pesando na inicialização' -f (Format-Duracao $antes)); $o.GnBootInfo.Foreground = Brush '#E5B256' }
        else { $o.GnBootInfo.Text = ('era {0}: praticamente igual' -f (Format-Duracao $antes)); $o.GnBootInfo.Foreground = Brush '#8B93A1' }
    } elseif ($agora -gt 0) {
        $o.GnBoot.Text = Format-Duracao $agora
        $o.GnBootInfo.Text = 'o Windows não guardou o tempo de antes'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    } elseif ($antes -gt 0) {
        $o.GnBoot.Text = Format-Duracao $antes
        $o.GnBootInfo.Text = 'era assim antes. Reinicie o PC para medir agora'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    } else {
        $o.GnBoot.Text = '-'
        $o.GnBootInfo.Text = 'medindo no próximo reinício'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    }
    # Memória e limpeza
    $o.GnRam.Text = Format-Bytes (Get-GanhoNum 'ram_total')
    $n = [int](Get-GanhoNum 'ram_vezes'); $o.GnRamInfo.Text = $(if ($n -gt 0) { "em $n liberações" } else { 'ainda nenhuma liberação' })
    $o.GnLimpo.Text = Format-Bytes (Get-GanhoNum 'limpeza_total')
    $n = [int](Get-GanhoNum 'limpeza_vezes'); $o.GnLimpoInfo.Text = $(if ($n -gt 0) { "em $n limpezas" } else { 'ainda nenhuma limpeza' })
    # Inicialização
    if ($script:StartupItens -and $script:StartupItens.Count -gt 0) {
        $fora = @($script:StartupItens.Values | Where-Object { -not $_.Ativo }).Count
        $o.GnStartup.Text = "$fora de $($script:StartupItens.Count)"
        $o.GnStartupInfo.Text = $(if ($fora -gt 0) { 'programas esperam você abrir' } else { 'todos abrem com o Windows' })
    } else { $o.GnStartup.Text = '-'; $o.GnStartupInfo.Text = '' }
    # Modo atual comparado ao Equilíbrio
    $m = Get-ModoAtual
    $nome = $script:Modos[$m].Nome
    $o.GnModoIcone.Foreground = Brush $script:Modos[$m].Cor
    $cAqui = Get-MediaModo 'clk' $m 12; $cBase = Get-MediaModo 'clk' 'equilibrio' 12
    $tAqui = Get-MediaModo 'tmp' $m 8; $tBase = Get-MediaModo 'tmp' 'equilibrio' 8
    $txt = ''
    if ($m -eq 'equilibrio') {
        if ($cAqui) { $txt = ('Equilíbrio é a referência: processador a {0:N2} GHz em média quando você está usando' -f $cAqui) + $(if ($tAqui) { (' e {0:N0} °C.' -f $tAqui) } else { '.' }) + ' Os outros modos são comparados com ele.' }
        else { $txt = 'Equilíbrio é a referência dos outros modos. Ainda estou medindo o processador e a temperatura do seu PC neste modo.' }
    } elseif ($cAqui -and $cBase) {
        $dc = ($cAqui - $cBase) / $cBase * 100
        if ($m -eq 'economia') {
            $txt = ('{0}: processador a {1:N2} GHz em média ({2:N0}% mais contido que no Equilíbrio)' -f $nome, $cAqui, [math]::Abs($dc))
            if ($tAqui -and $tBase) { $txt += (' e {0:N0} °C mais frio' -f ($tBase - $tAqui)) }
            $txt += '. A bateria rende mais.'
        } else {
            $sinal = $(if ($dc -ge 0) { 'mais rápido' } else { 'mais lento' })
            $txt = ('{0}: processador a {1:N2} GHz em média quando você usa, {2:N0}% {3} que no Equilíbrio' -f $nome, $cAqui, [math]::Abs($dc), $sinal)
            if ($tAqui -and $tBase) { $dt = $tAqui - $tBase; if ($dt -ge 1) { $txt += (', esquentando {0:N0} °C a mais' -f $dt) } }
            $txt += '.'
            if ($dc -lt 3) { $txt += ' Neste PC a diferença é pequena: o Equilíbrio já entrega quase tudo.' }
        }
    } else {
        $txt = "Medindo o modo $($nome): use o PC alguns minutos neste modo e no Equilíbrio que eu mostro aqui a diferença real, em GHz e °C."
    }
    $o.GnModo.Text = $txt
}

Read-Ganhos
Add-Etapa '07h_ganhos'

# ================================================================
#  SEGUNDO PLANO (bandeja do Windows)
#  Fechar a janela não encerra: o Cloud Boost continua perto do
#  relógio cuidando do PC (memória automática, jogos, revisão,
#  medição dos ganhos), com a interface descarregada e quase sem
#  uso de processador. "Sair" no menu do ícone encerra de verdade.
# ================================================================
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$script:Saindo = $false

function Show-JanelaPrincipal {
    $w = $script:W
    if (-not $w.IsVisible) { $w.Show() }
    if ($w.WindowState -eq 'Minimized') { $w.WindowState = 'Normal' }
    # Traz para a frente mesmo quando outro programa está em foco
    $w.Topmost = $true; $w.Topmost = $false
    [void]$w.Activate()
    $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(1000)
    Set-PausaVisual $false
}
function Hide-ParaBandeja([bool]$Silencioso = $false) {
    $script:W.Hide()
    Set-PausaVisual $true
    $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(5000)
    if (-not $Silencioso -and (Get-Config 'bandeja_avisou' '0') -ne '1') {
        Set-Config 'bandeja_avisou' '1'
        try { $script:IconeBandeja.ShowBalloonTip(5000, 'O Cloud Boost continua aqui', 'Ele segue cuidando do PC em segundo plano (memória, jogos e ganhos). Para abrir: clique no ícone. Para sair: botão direito > Sair.', [System.Windows.Forms.ToolTipIcon]::Info) } catch {}
    }
    $script:TimerAlivio.Interval = [TimeSpan]::FromSeconds(8)
    $script:TimerAlivio.Stop(); $script:TimerAlivio.Start()
}
function Stop-MisaControl {
    $script:Saindo = $true
    try { $script:IconeBandeja.Visible = $false; $script:IconeBandeja.Dispose() } catch {}
    $script:W.Close()
}

# ---------------- Ícone e menu ----------------
$script:IconeBandeja = New-Object System.Windows.Forms.NotifyIcon
try {
    $ico = $script:IcoMarca; if (-not (Test-Path $ico)) { $ico = Join-Path $script:AppDir 'misa.ico' }
    if (Test-Path $ico) { $script:IconeBandeja.Icon = New-Object System.Drawing.Icon($ico, 32, 32) } else { $script:IconeBandeja.Icon = [System.Drawing.SystemIcons]::Application }
} catch { $script:IconeBandeja.Icon = [System.Drawing.SystemIcons]::Application }
$script:IconeBandeja.Text = 'Cloud Boost'

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$menu.ShowImageMargin = $false
$itAbrir = $menu.Items.Add('Abrir o Cloud Boost')
$itAbrir.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$itAbrir.Add_Click({ Show-JanelaPrincipal })
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itModo = New-Object System.Windows.Forms.ToolStripMenuItem('Modo de desempenho')
$script:ItensModo = @{}
foreach ($k in $script:Modos.Keys) {
    $it = New-Object System.Windows.Forms.ToolStripMenuItem($script:Modos[$k].Nome)
    $it.Tag = $k
    $it.Add_Click({ Set-Modo ([string]$this.Tag) })
    [void]$itModo.DropDownItems.Add($it)
    $script:ItensModo[$k] = $it
}
[void]$menu.Items.Add($itModo)
$script:ItResfriar = New-Object System.Windows.Forms.ToolStripMenuItem 'Resfriar o PC'
$script:ItResfriar.Add_Click({ Set-Resfriamento (-not (Test-Resfriando)) })
[void]$menu.Items.Add($script:ItResfriar)
$itRam = $menu.Items.Add('Liberar memória agora')
$itRam.Add_Click({ Start-LimparRam $true $false })
$itLimpa = $menu.Items.Add('Limpeza rápida')
$itLimpa.Add_Click({ $script:UI.BtnRapLimpar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itSair = $menu.Items.Add('Sair do Cloud Boost')
$itSair.Add_Click({ Stop-MisaControl })
# Marca o modo atual quando o menu abre
$menu.Add_Opening({
    $m = Get-ModoAtual
    foreach ($k in $script:ItensModo.Keys) { $script:ItensModo[$k].Checked = ($k -eq $m) }
})
$script:IconeBandeja.ContextMenuStrip = $menu
$script:IconeBandeja.Add_MouseClick({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Show-JanelaPrincipal } })
$script:IconeBandeja.Add_BalloonTipClicked({ Show-JanelaPrincipal })
if (-not $script:ModoTeste) { $script:IconeBandeja.Visible = $true }

# ---------------- Outro clique no atalho com o app já aberto ----------------
# A segunda cópia avisa por um sinal e sai; aqui a janela aparece.
$script:TimerSinal = New-Object Windows.Threading.DispatcherTimer
$script:TimerSinal.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerSinal.Add_Tick({
    if ($script:EvMostrar -and $script:EvMostrar.WaitOne(0)) { Show-JanelaPrincipal }
})
if ($script:EvMostrar) { $script:TimerSinal.Start() }
Add-Etapa '07i_bandeja'

# ================================================================
#  DRIVERS: lista os principais, procura atualizações OFICIAIS no
#  Windows Update (canal da Microsoft e dos fabricantes) e instala
#  com ponto de restauração antes. Também roda na revisão semanal.
# ================================================================
$script:ArqDrvAuto = Join-Path $env:ProgramData 'MisaControl\drivers_auto.txt'
$script:ArqDrvUltima = Join-Path $env:ProgramData 'MisaControl\ultima_drivers.txt'
$script:DrvSync = [hashtable]::Synchronized(@{ Fase = '' })
$script:DrvBuscando = $false
$script:DrvAchados = @()

$script:WorkDrvLista = {
    param($a)
    $r = @{ Lista = @(); Gpu = $null; Problemas = @(); VideoBasico = $false; AudioGenerico = @() }
    # Dispositivos com erro no Gerenciador de Dispositivos (o mesmo código do ponto de exclamação amarelo)
    foreach ($e in @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 45 })) {
        $r.Problemas += @{ Nome = [string]$(if ($e.Name) { $e.Name } else { $e.DeviceID }); Codigo = [int]$e.ConfigManagerErrorCode; Classe = [string]$e.PNPClass }
    }
    $classes = @{ DISPLAY = 'Vídeo'; NET = 'Rede'; MEDIA = 'Som'; BLUETOOTH = 'Bluetooth'; SCSIADAPTER = 'Armazenamento'; HDC = 'Armazenamento'; CAMERA = 'Câmera'; IMAGE = 'Câmera'; BIOMETRIC = 'Biometria'; FIRMWARE = 'BIOS' }
    $vistos = @{}
    foreach ($d in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)) {
        $c = ([string]$d.DeviceClass).ToUpper()
        if (-not $classes.ContainsKey($c)) { continue }
        $n = [string]$d.DeviceName
        if (-not $n -or $vistos.ContainsKey($n)) { continue }
        if ($c -eq 'DISPLAY' -and $n -match 'Microsoft Basic Display') { $r.VideoBasico = $true }
        if ($n -match 'WAN Miniport|Kernel Debug|Teredo|Virtual|Hyper-V|Personal Area|RAS Async|Wi-Fi Direct|Remote|Microsoft Basic|IP-HTTPS|6to4') { continue }
        if ($c -eq 'MEDIA' -and [string]$d.DriverProviderName -match '^Microsoft' -and $n -match 'USB Audio') { $r.AudioGenerico += $n }
        $vistos[$n] = 1
        $data = $null; try { $data = [datetime]$d.DriverDate } catch {}
        $r.Lista += @{ Nome = $n; Classe = $classes[$c]; Fab = [string]$d.Manufacturer; Prov = [string]$d.DriverProviderName; Versao = [string]$d.DriverVersion; Data = $data }
        if ($c -eq 'DISPLAY') { if (-not $r.Gpu -or $n -match 'NVIDIA|GeForce|Radeon|Arc') { $r.Gpu = $n } }
    }
    return $r
}
$script:WorkDrvBuscar = {
    param($a)
    $r = @{ Lista = @(); Erro = $null }
    try {
        $sess = New-Object -ComObject Microsoft.Update.Session
        $sess.ClientApplicationID = 'Misa Control'
        $se = $sess.CreateUpdateSearcher()
        $res = $se.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        for ($i = 0; $i -lt $res.Updates.Count; $i++) {
            $u = $res.Updates.Item($i)
            $r.Lista += @{ Id = [string]$u.Identity.UpdateID; Titulo = [string]$u.Title; Classe = [string]$u.DriverClass; Fab = [string]$u.DriverManufacturer; Data = $u.DriverVerDate; Tam = [double]$u.MaxDownloadSize }
        }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
$script:WorkDrvInstalar = {
    param($a)
    $r = @{ N = 0; Falhas = 0; Reiniciar = $false; Erro = $null }
    try {
        $sess = New-Object -ComObject Microsoft.Update.Session
        $sess.ClientApplicationID = 'Misa Control'
        $a.Sync.Fase = 'conferindo'
        $res = $sess.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        $coll = New-Object -ComObject Microsoft.Update.UpdateColl
        for ($i = 0; $i -lt $res.Updates.Count; $i++) {
            $u = $res.Updates.Item($i)
            if ($a.Ids -contains [string]$u.Identity.UpdateID) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$coll.Add($u) }
        }
        if ($coll.Count -eq 0) { return $r }
        $a.Sync.Fase = 'baixando'
        $dl = $sess.CreateUpdateDownloader(); $dl.Updates = $coll; [void]$dl.Download()
        $a.Sync.Fase = 'instalando'
        $in = $sess.CreateUpdateInstaller(); $in.Updates = $coll
        $rr = $in.Install()
        for ($i = 0; $i -lt $coll.Count; $i++) { $rc = $rr.GetUpdateResult($i).ResultCode; if ($rc -eq 2 -or $rc -eq 3) { $r.N++ } else { $r.Falhas++ } }
        $r.Reiniciar = [bool]$rr.RebootRequired
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

# Ícone girando enquanto trabalha
function Set-DrvGirando([bool]$Ligar) {
    $rt = $script:UI.DrvIaIcone.RenderTransform
    if ($rt.IsFrozen) { $rt = New-Object Windows.Media.RotateTransform 0; $script:UI.DrvIaIcone.RenderTransform = $rt }
    if ($Ligar) {
        $a = New-Anim 0 360 1100; $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    } else { $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null) }
}

$script:IconesClasse = @{ 'Vídeo' = 0xE7F4; 'Rede' = 0xE701; 'Som' = 0xE767; 'Bluetooth' = 0xE702; 'Armazenamento' = 0xEDA2; 'Câmera' = 0xE722; 'Biometria' = 0xE928; 'BIOS' = 0xE950 }
$script:OrdemClasse = @{ 'Vídeo' = 1; 'Som' = 2; 'Rede' = 3; 'Bluetooth' = 4; 'Armazenamento' = 5; 'Câmera' = 6; 'Biometria' = 7; 'BIOS' = 8 }
function Get-SeloDriver($d) {
    if (-not $d.Data) { return @('Sem data', '#22262E', '#9AA2AF') }
    if ($d.Prov -match '^Microsoft' -and $d.Data.Year -le 2006) { return @('Padrão do Windows', '#22262E', '#9AA2AF') }
    $anos = ((Get-Date) - $d.Data).TotalDays / 365
    if ($anos -lt 2) { return @('Em dia', '#16291F', '#3DD68C') }
    if ($anos -lt 4) { return @('Pode ter mais novo', '#1B2836', '#5AA9F0') }
    return @('Antigo', '#2B2410', '#F0B429')
}
function Render-DrvLista($r) {
    $p = $script:UI.DrvLista
    $p.Children.Clear()
    $script:DrvLidos = $r
    if (-not $r -or $r.Lista.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Não consegui ler a lista de drivers.' 13 'Normal' '#8B93A1')); return }
    $lista = @($r.Lista | Sort-Object { $script:OrdemClasse[$_.Classe] }, { $_.Nome })
    $i = 0
    foreach ($d in $lista) {
        if ($i -gt 0) { [void]$p.Children.Add((New-Separador)) }
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,6,0,6'
        foreach ($w in @('Auto', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $cod = $script:IconesClasse[$d.Classe]; if (-not $cod) { $cod = 0xE964 }
        $ic = New-Object Windows.Controls.Border; $ic.Width = 36; $ic.Height = 36; $ic.CornerRadius = '10'; $ic.Background = Brush '#20242B'; $ic.Margin = '0,0,14,0'
        $t = New-Icone $cod 16 '#E5B256'; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; $ic.Child = $t
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $topo = New-Object Windows.Controls.WrapPanel
        $nm = New-Tb $d.Nome 13.5 'SemiBold'; $nm.Margin = '0,0,8,0'
        [void]$topo.Children.Add($nm); [void]$topo.Children.Add((New-Selo $d.Classe '#22262E' '#9AA2AF'))
        [void]$sp.Children.Add($topo)
        $dt = '-'; if ($d.Data) { $dt = $d.Data.ToString('dd/MM/yyyy') }
        $fab = $d.Prov; if (-not $fab) { $fab = $d.Fab }
        $l2 = New-Tb ("{0}  ·  versão {1}  ·  {2}" -f $fab, $d.Versao, $dt) 12 'Normal' '#8B93A1'; $l2.Margin = '0,3,0,0'
        [void]$sp.Children.Add($l2)
        $sl = Get-SeloDriver $d
        $selo = New-Selo $sl[0] $sl[1] $sl[2]; $selo.Margin = '12,0,0,0'
        [Windows.Controls.Grid]::SetColumn($sp, 1); [Windows.Controls.Grid]::SetColumn($selo, 2)
        [void]$g.Children.Add($ic); [void]$g.Children.Add($sp); [void]$g.Children.Add($selo)
        [void]$p.Children.Add($g)
        $i++
    }
    # Vídeo: os fabricantes publicam versões mais novas no site antes de chegar ao Windows Update
    $b = $script:UI.BtnDrvSite
    $b.Visibility = 'Collapsed'
    if ($r.Gpu -match 'NVIDIA|GeForce') { $b.Content = 'NVIDIA App (vídeo)'; $b.Tag = 'https://www.nvidia.com/pt-br/software/nvidia-app/'; $b.Visibility = 'Visible' }
    elseif ($r.Gpu -match 'Radeon|AMD') { $b.Content = 'AMD Adrenalin (vídeo)'; $b.Tag = 'https://www.amd.com/pt/support/download/drivers.html'; $b.Visibility = 'Visible' }
    elseif ($r.Gpu -match 'Intel') { $b.Content = 'Assistente da Intel (vídeo)'; $b.Tag = 'https://www.intel.com.br/content/www/br/pt/support/detect.html'; $b.Visibility = 'Visible' }
}
# Códigos do Gerenciador de Dispositivos, em português simples
$script:CodigosDispositivo = @{
    1 = 'não está configurado direito'; 3 = 'driver corrompido ou faltou memória'; 10 = 'não consegue iniciar'
    12 = 'conflito de recursos com outro dispositivo'; 14 = 'precisa reiniciar o PC'; 18 = 'precisa reinstalar o driver'
    19 = 'configuração com problema no registro'; 21 = 'está sendo removido'; 22 = 'desativado (alguém desligou)'
    24 = 'sem driver ou não está presente'; 28 = 'sem driver instalado'; 31 = 'o driver não carregou'
    32 = 'o serviço do driver está desativado'; 37 = 'o driver falhou ao iniciar'; 39 = 'driver corrompido ou faltando'
    43 = 'o Windows parou o dispositivo porque ele relatou um problema'; 48 = 'driver bloqueado por incompatibilidade'
    52 = 'o Windows não conseguiu verificar a assinatura do driver'
}
function Add-LinhaSaude($Painel, [string]$Titulo, [string]$Texto, [string]$Cor, [int]$Icone) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
    foreach ($w in @('Auto', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
    $ic = New-Icone $Icone 16 $Cor; $ic.Margin = '0,2,12,0'; $ic.VerticalAlignment = 'Top'
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Tb $Titulo 13.5 'SemiBold'; $t1.TextWrapping = 'Wrap'
    [void]$sp.Children.Add($t1)
    if ($Texto) { $t2 = New-Tb $Texto 12 'Normal' '#8B93A1'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'; [void]$sp.Children.Add($t2) }
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
    [void]$Painel.Children.Add($g)
}
function Render-DrvSaude($r) {
    $p = $script:UI.DrvSaude; $p.Children.Clear()
    if (-not $r) { [void]$p.Children.Add((New-Tb 'Não consegui ler os dispositivos.' 13 'Normal' '#8B93A1')); return }
    $n = 0
    # Mesmo nome e mesmo código viram uma linha só ("2 dispositivos")
    foreach ($grp in @($r.Problemas | Group-Object { $_.Nome + '|' + $_.Codigo } | Sort-Object { $_.Group[0].Codigo -eq 22 }, { $_.Group[0].Nome })) {
        $e = $grp.Group[0]
        $txt = $script:CodigosDispositivo[$e.Codigo]; if (-not $txt) { $txt = 'o Windows marcou um problema' }
        $cor = '#F0B429'; if ($e.Codigo -eq 22) { $cor = '#8B93A1' }
        $nome = $e.Nome; if ($grp.Count -gt 1) { $nome += ' (' + $grp.Count + ' dispositivos)' }
        $fazer = ''
        if ($e.Codigo -in @(10, 18, 24, 28, 31, 37, 39)) {
            $fazer = ' O que fazer: reinstale o driver ou o programa que trouxe esse dispositivo (a versão mais nova, do site oficial). Se não usa mais, desinstale.'
            if ($e.Nome -match 'Virtual|VB-Audio|Voicemeeter|VB-Cable') { $fazer += ' Drivers de áudio virtual antigos costumam ser barrados pela Integridade de memória do Windows: a versão nova resolve.' }
        } elseif ($e.Codigo -in @(48, 52)) {
            $fazer = ' O que fazer: o Windows bloqueou esse driver por segurança. Procure a versão nova no site do fabricante; não desligue a proteção para forçar.'
        } elseif ($e.Codigo -eq 14) { $fazer = ' O que fazer: reinicie o PC.' }
        Add-LinhaSaude $p $nome ('Código ' + $e.Codigo + ': ' + $txt + '.' + $fazer) $cor 0xE7BA
        $n++
    }
    if ($r.VideoBasico) {
        Add-LinhaSaude $p 'Vídeo usando o driver básico da Microsoft' 'A placa de vídeo está sem o driver do fabricante: a tela fica lenta e jogos e vídeos sofrem. Use "Procurar atualizações" ou o site do fabricante.' '#F0616D' 0xE7F4
        $n++
    }
    foreach ($a in @($r.AudioGenerico)) {
        Add-LinhaSaude $p ($a + ': driver genérico do Windows') 'Funciona, mas para tocar e gravar com pouca latência na DAW o certo é o driver ASIO do fabricante da interface de áudio.' '#5AA9F0' 0xE767
        $n++
    }
    if ($n -eq 0) { Add-LinhaSaude $p 'Todos os dispositivos funcionando' 'Nenhum aviso no Gerenciador de Dispositivos, e vídeo e som com drivers de fabricante.' '#3DD68C' 0xE73E }
    $script:DrvProblemas = @($r.Problemas | Where-Object { $_.Codigo -ne 22 }).Count + [int]$r.VideoBasico
}
$script:UI.BtnDrvGerenciador.Add_Click({ try { Start-Process 'devmgmt.msc' } catch {} })
$script:UI.BtnDrvSite.Add_Click({ try { Start-Process ([string]$this.Tag) } catch {} })

function Get-ResumoDrivers {
    $r = $script:DrvLidos
    if (-not $r) { return '' }
    $antigos = @($r.Lista | Where-Object { (Get-SeloDriver $_)[0] -eq 'Antigo' })
    $txt = "Seu PC tem $($r.Lista.Count) drivers principais"
    if ($script:DrvProblemas -gt 0) { $txt += "; $($script:DrvProblemas) dispositivo(s) com aviso no Gerenciador de Dispositivos" }
    if ($antigos.Count -gt 0) { $txt += "; $($antigos.Count) com mais de 4 anos (" + (($antigos | Select-Object -First 2 | ForEach-Object { $_.Nome }) -join ', ') + ')' }
    return $txt + '.'
}
function Load-Drivers {
    $script:UI.TxtDrvIa.Text = 'Lendo os drivers do seu PC...'
    Update-DrvSemanal
    Start-Async -Work $script:WorkDrvLista -Done {
        param($r)
        Render-DrvLista $r
        Render-DrvSaude $r
        Start-DrvBusca
    }
}
function Start-DrvBusca {
    if ($script:DrvBuscando) { return }
    $script:DrvBuscando = $true
    $o = $script:UI
    $o.BtnDrvBuscar.IsEnabled = $false; $o.BtnDrvInstalar.Visibility = 'Collapsed'
    $o.TxtDrvIa.Text = (Get-ResumoDrivers) + ' Agora estou procurando atualizações oficiais no Windows Update (pode levar 1 ou 2 minutos)...'
    Set-DrvGirando $true
    Start-Async -Work $script:WorkDrvBuscar -Done {
        param($r)
        $script:DrvBuscando = $false
        $o = $script:UI
        Set-DrvGirando $false
        $o.BtnDrvBuscar.IsEnabled = $true
        $res = Get-ResumoDrivers
        if (-not $r -or $r.Erro) {
            $o.TxtDrvIa.Text = "$res Não consegui falar com o Windows Update agora (sem internet ou o serviço está ocupado). Tente de novo daqui a pouco."
            $o.DrvAtualCard.Visibility = 'Collapsed'
            return
        }
        $script:DrvAchados = @($r.Lista)
        Set-Config 'drv_verificado' (Get-Date).ToString('dd/MM/yyyy HH:mm')
        if ($script:DrvAchados.Count -eq 0) {
            $extra = ''; if ($res -match 'mais de 4 anos') { $extra = ' Os mais antigos são os mais novos que o fabricante publicou para o seu modelo: estão certos assim.' }
            $o.TxtDrvIa.Text = "$res Tudo em dia: não há nenhuma atualização oficial de driver para o seu PC agora.$extra"
            $o.DrvAtualCard.Visibility = 'Collapsed'
        } else {
            $o.TxtDrvIa.Text = "$res Encontrei $($script:DrvAchados.Count) atualização(ões) oficial(is) de driver. Marque o que quer instalar e clique em Atualizar."
            Render-DrvAchados
            $o.DrvAtualCard.Visibility = 'Visible'
            $o.BtnDrvInstalar.Visibility = 'Visible'
        }
    }
}
$script:DrvChecks = @{}
function Render-DrvAchados {
    $p = $script:UI.DrvAtualizacoes
    $p.Children.Clear(); $script:DrvChecks = @{}
    foreach ($u in $script:DrvAchados) {
        $ck = New-Object Windows.Controls.CheckBox
        $ck.Style = $script:W.FindResource('Marca'); $ck.IsChecked = $true; $ck.Margin = '0,4,0,8'
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Tb $u.Titulo 13.5 'SemiBold'))
        $det = @()
        if ($u.Classe) { $det += $u.Classe }
        if ($u.Fab) { $det += $u.Fab }
        if ($u.Data) { try { $det += ([datetime]$u.Data).ToString('dd/MM/yyyy') } catch {} }
        if ($u.Tam -gt 0) { $det += (Format-Bytes $u.Tam) }
        $d = New-Tb ($det -join '  ·  ') 12 'Normal' '#8B93A1'; $d.Margin = '0,2,0,0'
        [void]$sp.Children.Add($d)
        $ck.Content = $sp
        $script:DrvChecks[$u.Id] = $ck
        [void]$p.Children.Add($ck)
    }
}
$script:UI.BtnDrvBuscar.Add_Click({ Start-DrvBusca })
$script:UI.BtnDrvInstalar.Add_Click({
    $ids = @($script:DrvChecks.Keys | Where-Object { $script:DrvChecks[$_].IsChecked })
    if ($ids.Count -eq 0) { Avisar 'Marque pelo menos uma atualização.' 'Nada selecionado' 'aviso'; return }
    $nomes = @($script:DrvAchados | Where-Object { $ids -contains $_.Id } | ForEach-Object { '•  ' + $_.Titulo })
    if (-not (Confirmar (($nomes -join "`n") + "`n`nAntes eu crio um ponto de restauração. Se algum driver der problema, dá para voltar.") ("Instalar {0} driver(s)?" -f $ids.Count) 'Instalar')) { return }
    $script:DrvIds = $ids
    $o = $script:UI
    $o.BtnDrvInstalar.IsEnabled = $false; $o.BtnDrvBuscar.IsEnabled = $false
    $o.TxtDrvIa.Text = 'Criando o ponto de restauração...'
    Set-DrvGirando $true
    Start-PontoRestauracao 'Cloud Boost - antes de atualizar drivers' {
        param($ok)
        $script:DrvSync.Fase = 'conferindo'
        $script:TimerDrv.Start()
        Start-Async -Work $script:WorkDrvInstalar -Arg @{ Ids = $script:DrvIds; Sync = $script:DrvSync } -Done {
            param($r)
            $script:TimerDrv.Stop()
            $o = $script:UI
            Set-DrvGirando $false
            $o.BtnDrvInstalar.IsEnabled = $true; $o.BtnDrvBuscar.IsEnabled = $true
            if (-not $r -or $r.Erro) {
                $msg = 'O Windows Update não conseguiu instalar agora.'; if ($r -and $r.Erro) { $msg += ' (' + $r.Erro + ')' }
                $o.TxtDrvIa.Text = $msg
                Write-ErroLog ('Drivers: ' + $msg)
                return
            }
            Write-Historico 'Drivers atualizados' ("{0} instalados" -f $r.N)
            $txt = "Pronto: $($r.N) driver(s) atualizado(s)."
            if ($r.Falhas -gt 0) { $txt += " $($r.Falhas) não instalaram (o Windows tenta de novo sozinho depois)." }
            $o.TxtDrvIa.Text = $txt
            Show-Toast $txt
            $o.DrvAtualCard.Visibility = 'Collapsed'; $o.BtnDrvInstalar.Visibility = 'Collapsed'
            Start-Async -Work $script:WorkDrvLista -Done { param($x); Render-DrvLista $x }
            if ($r.Reiniciar) {
                if (Confirmar 'Alguns drivers só passam a valer depois de reiniciar o PC. Salve o que estiver aberto antes.' 'Reiniciar agora?' 'Reiniciar' 'Depois') { Restart-Computer -Force }
            }
        }
    }
})
$script:TimerDrv = New-Object Windows.Threading.DispatcherTimer
$script:TimerDrv.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerDrv.Add_Tick({
    $f = @{ conferindo = 'Conferindo as atualizações...'; baixando = 'Baixando os drivers do Windows Update...'; instalando = 'Instalando os drivers... (a tela pode piscar um instante, é normal)' }[[string]$script:DrvSync.Fase]
    if ($f) { $script:UI.TxtDrvIa.Text = $f }
})

# Atualização semanal automática (junto com a revisão semanal)
function Update-DrvSemanal {
    $o = $script:UI
    $ligado = $false
    try { $ligado = ((Test-Path -LiteralPath $script:ArqDrvAuto) -and ([string](Get-Content -LiteralPath $script:ArqDrvAuto -TotalCount 1)).Trim() -eq '1') } catch {}
    $o.ChkDrvSemanal.IsChecked = ($ligado -and (Test-Semanal))
    $txt = ''
    try {
        if (Test-Path -LiteralPath $script:ArqDrvUltima) {
            $l = ([string](Get-Content -LiteralPath $script:ArqDrvUltima -TotalCount 1)).Split('|')
            $txt = "Última verificação automática: $($l[0]) · $($l[1]) driver(s) instalado(s)."
        }
    } catch {}
    $v = Get-Config 'drv_verificado' ''
    if (-not $txt -and $v) { $txt = "Última verificação: $v." }
    $o.TxtDrvUltima.Text = $txt
}
$script:UI.ChkDrvSemanal.Add_Click({
    $pasta = Split-Path -Parent $script:ArqDrvAuto
    if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Path $pasta -Force | Out-Null }
    if ($this.IsChecked) {
        Set-Content -LiteralPath $script:ArqDrvAuto -Value '1'
        try { Register-Semanal $true; [void](Test-Semanal $true) } catch { Set-Status ('Erro: ' + $_.Exception.Message) }
        if ($script:Visitado['PagManut']) { $script:UI.ChkSemanal.IsChecked = (Test-Semanal $true) }
        Show-Toast 'Toda semana, com o PC parado, eu procuro e instalo as atualizações oficiais de drivers.'
    } else {
        Set-Content -LiteralPath $script:ArqDrvAuto -Value '0'
        Show-Toast 'Drivers não são mais atualizados sozinhos. A revisão semanal continua.' 'info'
    }
    Update-DrvSemanal
})
Add-Etapa '07j_drivers'

# ================================================================
#  ATUALIZAÇÃO AUTOMÁTICA
#  O app lê um arquivo pequeno na internet (o "canal") que diz a versão
#  mais nova, o link do MisaControl.ps1 e o código de conferência (SHA-256):
#    { "versao": "3.7", "url": "https://.../MisaControl.ps1",
#      "sha256": "ABC...", "notas": "O que mudou" }
#  O endereço do canal fica no arquivo canal.txt, na pasta do app.
#  Baixa sozinho, confere, troca o arquivo e reinicia (na bandeja, sem perguntar).
# ================================================================
$script:ArqCanal = Join-Path $script:AppDir 'canal.txt'
function Get-CanalAtualizacao {
    try {
        if (Test-Path -LiteralPath $script:ArqCanal) {
            $u = ([string](Get-Content -LiteralPath $script:ArqCanal -TotalCount 1)).Trim()
            if ($u -match '^https://') { return $u }
        }
    } catch {}
    return $null
}

$script:WorkAtualizar = {
    param($a)
    $r = @{ Nova = $null; Notas = ''; Aplicada = $false; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = [Text.Encoding]::UTF8
        $wc.Headers.Add('User-Agent', 'MisaControl/' + $a.Versao)
        $m = $wc.DownloadString($a.Canal + '?t=' + [DateTime]::UtcNow.Ticks) | ConvertFrom-Json
        $r.Relatorio = [string]$m.relatorio
        # O canal pode mandar o app mudar de canal (ex.: fim dos testes, volta para o oficial).
        # Só aceita endereços do repositório do Misa.
        if ($m.canal -and [string]$m.canal -match '^https://raw\.githubusercontent\.com/misael080103-dotcom/misa-control/' -and [string]$m.canal -ne $a.Canal) { $r.NovoCanal = [string]$m.canal }
        $nova = [string]$m.versao
        if (-not $nova -or ([version]$nova -le [version]$a.Versao)) { return $r }
        $r.Nova = $nova; $r.Notas = [string]$m.notas
        # Nome mostrado para as pessoas (o número interno serve só para comparar versões)
        $r.Nome = $(if ($m.nome) { [string]$m.nome } else { $nova })
        if ($a.SoVer) { return $r }
        # Baixa para um arquivo temporário e confere antes de trocar
        $tmp = Join-Path $env:TEMP ('MisaControl_' + $nova + '.ps1')
        $wc.DownloadFile([string]$m.url, $tmp)
        $hash = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
        if ($m.sha256 -and $hash -ne ([string]$m.sha256).ToUpper()) { throw 'o arquivo baixado não confere (SHA-256 diferente)' }
        $txt = [IO.File]::ReadAllText($tmp)
        if ($txt -notmatch ("\`$script:Versao = '" + [regex]::Escape($nova) + "'")) { throw 'o arquivo baixado não é o Cloud Boost ' + $nova }
        # Guarda a versão atual (dá para voltar) e troca
        Copy-Item -LiteralPath $a.Alvo -Destination ($a.Alvo + '.anterior') -Force
        Copy-Item -LiteralPath $tmp -Destination $a.Alvo -Force
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        $r.Aplicada = $true
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Update-TextoAtualizacao([string]$Extra = '') {
    $o = $script:UI
    $o.TxtAtuTitulo.Text = "Cloud Boost $($script:VersaoNome)"
    $canal = Get-CanalAtualizacao
    if (-not $canal) {
        $o.TxtAtuInfo.Text = 'A atualização automática chega na próxima versão. Até lá, as versões novas vêm pelo instalador.'
        $o.BtnAtualizar.IsEnabled = $false
        return
    }
    $o.BtnAtualizar.IsEnabled = $true
    $ult = Get-Config 'atu_verificado' ''
    $t = 'Atualização automática ligada: confere de hora em hora e avisa no Painel com o botão de instalar. Na bandeja, instala sozinha.'
    if ($ult) { $t += " Última verificação: $ult." }
    if ($Extra) { $t = $Extra }
    $o.TxtAtuInfo.Text = $t
}

function Start-VerificarAtualizacao([bool]$Manual = $false, [bool]$Aplicar = $false) {
    $canal = Get-CanalAtualizacao
    if (-not $canal -or $script:AtuRodando) { return }
    $script:AtuRodando = $true; $script:AtuManual = $Manual
    # Com a janela aberta, só procura e avisa no Painel; instala quando a pessoa aperta o botão.
    # Escondido na bandeja, instala direto.
    $soVer = (-not $Aplicar -and $script:W.IsVisible)
    if ($Manual -and -not $Aplicar) { $script:UI.BtnAtualizar.IsEnabled = $false; Update-TextoAtualizacao 'Procurando atualização...' }
    Start-Async -Work $script:WorkAtualizar -Arg @{ Canal = $canal; Versao = $script:Versao; Alvo = (Join-Path $script:AppDir 'MisaControl.ps1'); SoVer = $soVer } -Done {
        param($r)
        $script:AtuRodando = $false
        if ($r -and $r.Relatorio -match '^https://script\.google\.com/') { Set-Config 'url_relatorio' $r.Relatorio; Update-RelAuto }
        if ($r -and $r.NovoCanal) {
            try { Set-Content -LiteralPath $script:ArqCanal -Value $r.NovoCanal -Encoding ASCII; Write-Log 'INFO' ('Canal de atualização trocado para ' + $r.NovoCanal) } catch { Write-ErroLog ('Trocar canal: ' + $_.Exception.Message) }
        }
        Set-Config 'atu_verificado' (Get-Date).ToString('dd/MM/yyyy HH:mm')
        $script:UI.BtnAtualizar.IsEnabled = $true
        $script:UI.BtnPainelAtu.IsEnabled = $true; $script:UI.TxtPainelAtu.Text = 'Procurar atualização'; Set-GiroAtu $false
        if (-not $r -or $r.Erro) {
            $msg = 'Não consegui verificar agora (sem internet?).'
            if ($r -and $r.Erro) { Write-ErroLog ('Atualização: ' + $r.Erro); if ($r.Nova) { $msg = "Achei a versão $($r.Nome), mas $($r.Erro). Nada foi trocado." } }
            Update-TextoAtualizacao $msg
            if ($script:AtuManual) { Show-Toast $msg 'aviso' }
            if ($script:AtuDisponivel) { Show-AtuDisponivel $(if ($script:AtuNome) { $script:AtuNome } else { $script:AtuDisponivel }) $script:AtuNotas; $script:UI.AtuTexto.Text = $msg }
            return
        }
        if (-not $r.Nova) {
            Update-TextoAtualizacao
            if ($script:AtuManual) { Show-Toast "Você já está na versão mais nova ($($script:VersaoNome))." }
            return
        }
        if (-not $r.Aplicada) {
            # Só procurou: avisa no Painel com o botão de instalar
            $script:AtuDisponivel = $r.Nova; $script:AtuNotas = $r.Notas; $script:AtuNome = $r.Nome
            Update-TextoAtualizacao "Versão $($r.Nome) disponível. Instale pelo aviso no Painel."
            Show-AtuDisponivel $r.Nome $r.Notas
            if ($script:AtuManual -and $script:PaginaAtual -ne 'PagPainel') { $script:UI.NavPainel.IsChecked = $true }
            return
        }
        Write-Historico 'Atualização instalada' ("{0} -> {1}" -f $script:Versao, $r.Nova)
        Write-Log 'INFO' ('Atualização baixada e conferida: ' + $script:Versao + ' -> ' + $r.Nova)
        Update-TextoAtualizacao "Versão $($r.Nome) instalada. Ela começa a valer quando o Cloud Boost reiniciar."
        # Depois de reiniciar, o Painel mostra o que mudou
        Set-Config 'atu_feita' ($r.Nova + '|' + ([string]$r.Notas -replace '[\r\n|]+', ' '))
        $script:AtuPendente = $r.Nova
        # Instalada: reinicia (escondido, se estava na bandeja)
        Restart-App (-not $script:W.IsVisible)
    }
}
$script:UI.BtnAtualizar.Add_Click({ Start-VerificarAtualizacao $true })
# Ícone das setas girando enquanto procura; ao parar, termina a volta suavemente
function Set-GiroAtu([bool]$Girar) {
    $g = $script:UI.GiroPainelAtu
    $p = [Windows.Media.RotateTransform]::AngleProperty
    if ($Girar) {
        $a = New-Anim 0 360 900; $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $g.BeginAnimation($p, $a)
    } else {
        $atual = $g.Angle % 360
        $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseOut'
        $a = New-Anim $atual 360 450; $a.EasingFunction = $e; $a.FillBehavior = 'Stop'
        $a.Add_Completed({ $script:UI.GiroPainelAtu.Angle = 0 })
        $g.BeginAnimation($p, $a)
    }
}
# Atalho no Painel (sem precisar ir ao Meu perfil)
$script:UI.BtnPainelAtu.Add_Click({
    if ($script:AtuRodando) { return }
    if (-not (Get-CanalAtualizacao)) { Show-Toast 'Este app não tem atualização automática configurada. Reinstale pelo instalador mais novo.' 'aviso'; return }
    $this.IsEnabled = $false; $script:UI.TxtPainelAtu.Text = 'Procurando...'; Set-GiroAtu $true
    Start-VerificarAtualizacao $true
})

# Confere 40 segundos depois de abrir e depois de hora em hora (o arquivo do canal é minúsculo)
$script:TimerAtualizar = New-Object Windows.Threading.DispatcherTimer
$script:TimerAtualizar.Interval = [TimeSpan]::FromSeconds(40)
$script:TimerAtualizar.Add_Tick({
    $this.Interval = [TimeSpan]::FromHours(1)
    if ($script:JogoAtivo) { return }
    Start-VerificarAtualizacao $false (-not $script:W.IsVisible)
})

# ---------- Aviso no Painel ----------
function Show-CartaoAtu([string]$Rotulo, [string]$Titulo, [string]$Texto, [bool]$Botoes) {
    $o = $script:UI
    $o.AtuRotulo.Text = $Rotulo; $o.AtuTitulo.Text = $Titulo; $o.AtuTexto.Text = $Texto
    $v = $(if ($Botoes) { 'Visible' } else { 'Collapsed' })
    $o.BtnAtuAgora.Visibility = $v; $o.BtnAtuDepois.Content = $(if ($Botoes) { 'Depois' } else { 'Ok' }); $o.BtnAtuDepois.Visibility = 'Visible'
    if ($o.AtuCard.Visibility -ne 'Visible') {
        $o.AtuCard.Opacity = 0; $o.AtuCard.Visibility = 'Visible'
        $o.AtuCard.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 350))
    }
}
function Show-AtuDisponivel([string]$Nova, [string]$Notas) {
    $txt = 'Instala em poucos segundos e o app reabre sozinho. Seus ajustes continuam iguais.'
    if ($Notas) { $txt = 'O que muda: ' + $Notas }
    Show-CartaoAtu 'Nova atualização' ("Cloud Boost $Nova disponível") $txt $true
    $script:UI.BtnAtuAgora.Content = 'Atualizar agora'; $script:UI.BtnAtuAgora.IsEnabled = $true
}
$script:UI.BtnAtuAgora.Add_Click({
    if (-not $script:AtuDisponivel) { return }
    $this.IsEnabled = $false; $this.Content = 'Atualizando...'
    $script:UI.AtuTexto.Text = 'Baixando e conferindo o arquivo. O app reabre sozinho em seguida.'
    Start-VerificarAtualizacao $true $true
})
$script:UI.BtnAtuDepois.Add_Click({
    $script:UI.AtuCard.Visibility = 'Collapsed'
    if ($script:AtuDisponivel) { Show-Toast 'Tudo bem. Quando a janela for para a bandeja, a atualização instala sozinha.' 'info' }
})
# "Depois": reinicia escondido assim que a janela for para a bandeja
$script:W.Add_IsVisibleChanged({
    if (-not $this.IsVisible -and $script:AtuDisponivel -and -not $script:Reiniciando -and -not $script:JogoAtivo) { Start-VerificarAtualizacao $false $true }
})
# Logo depois de atualizar: mostra o que mudou
$feita = Get-Config 'atu_feita' ''
if ($feita) {
    Set-Config 'atu_feita' ''
    $pp = $feita.Split('|', 2)
    if ($pp[0] -eq $script:Versao) {
        $nt = ''; if ($pp.Count -gt 1) { $nt = $pp[1].Trim() }
        Show-CartaoAtu 'Atualizado' ("Agora você está no Cloud Boost $($script:VersaoNome)") $(if ($nt) { 'O que mudou: ' + $nt } else { 'Tudo pronto.' }) $false
        Write-Log 'INFO' ('Atualizado para ' + $script:Versao)
    }
}
if (Get-CanalAtualizacao) { $script:TimerAtualizar.Start() }
Add-Etapa '07k_atualizar'

# ================================================================
#  VENTOINHA POR MODO + MODO RESFRIAMENTO
#  - Ventoinha: perfil da ASUS (silencioso / padrão / desempenho), o mesmo do Fn+F.
#    Outras marcas não deixam o Windows mexer na ventoinha; nelas o app usa a
#    política de resfriamento do Windows (ventoinha primeiro ou processador primeiro).
#  - Resfriamento: desliga o Turbo Boost do processador (o que mais esquenta),
#    põe a ventoinha no máximo que o notebook permite e desfaz tudo ao desligar.
# ================================================================
$script:FnEnergia = @'
function Get-GuidAtivo { $m = [regex]::Match((powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}'); if ($m.Success) { return $m.Value.ToLower() } ; return '' }
function Get-Boost([string]$G) {
    $x = [regex]::Matches((powercfg /q $G SUB_PROCESSOR PERFBOOSTMODE 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
    if ($x.Count -lt 2) { return $null }
    return @([Convert]::ToInt32($x[$x.Count - 2].Groups[1].Value, 16), [Convert]::ToInt32($x[$x.Count - 1].Groups[1].Value, 16))
}
function Set-Boost([string]$G, [int]$Ac, [int]$Dc) {
    powercfg /setacvalueindex $G SUB_PROCESSOR PERFBOOSTMODE $Ac 2>$null | Out-Null
    powercfg /setdcvalueindex $G SUB_PROCESSOR PERFBOOSTMODE $Dc 2>$null | Out-Null
}
# Mapa "guid=ac,dc;..." com o valor original de cada plano, para devolver certinho depois
function Read-Mapa([string]$t) { $h = @{}; foreach ($p in ($t -split ';')) { if ($p -match '^(.+)=(\d+),(\d+)$') { $h[$matches[1]] = @([int]$matches[2], [int]$matches[3]) } }; return $h }
function Write-Mapa($h) { return (($h.Keys | ForEach-Object { '{0}={1},{2}' -f $_, $h[$_][0], $h[$_][1] }) -join ';') }
function Disable-BoostAtivo([string]$Mapa) {
    $h = Read-Mapa $Mapa; $g = Get-GuidAtivo
    if ($g) {
        if (-not $h.ContainsKey($g)) { $b = Get-Boost $g; if ($b) { $h[$g] = $b } }
        Set-Boost $g 0 0
        powercfg /setacvalueindex $g SUB_PROCESSOR SYSCOOLPOL 1 2>$null | Out-Null
        powercfg /setdcvalueindex $g SUB_PROCESSOR SYSCOOLPOL 1 2>$null | Out-Null
        powercfg -setactive $g | Out-Null
    }
    return (Write-Mapa $h)
}
function Restore-Boost([string]$Mapa) {
    $h = Read-Mapa $Mapa
    foreach ($g in $h.Keys) { Set-Boost $g $h[$g][0] $h[$g][1] }
    powercfg -setactive SCHEME_CURRENT | Out-Null
}
# Ventoinha do modo: 2 silenciosa, 0 padrão, 1 forte
function Set-VentoinhaModo([int]$Perfil) {
    $asus = $false
    try { $asus = [Misa.Asus]::Perfil($Perfil) } catch {}
    # Registro para conferir o que o notebook respondeu (LOCALAPPDATA\MisaControl\ventoinha.log)
    try {
        $arq = Join-Path $env:LOCALAPPDATA 'MisaControl\ventoinha.log'
        if ((Test-Path $arq) -and (Get-Item $arq).Length -gt 60KB) { Remove-Item $arq -Force }
        Add-Content -LiteralPath $arq -Value ('{0}  pedido {1}  {2}' -f (Get-Date -Format 'dd/MM HH:mm:ss'), $Perfil, [Misa.Asus]::Ultimo) -Encoding UTF8
    } catch {}
    # Política do Windows: "ativa" liga a ventoinha antes de frear o processador
    $pol = 1; if ($Perfil -eq 2) { $pol = 0 }
    powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL $pol 2>$null | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL $pol 2>$null | Out-Null
    powercfg -setactive SCHEME_CURRENT | Out-Null
    return $asus
}
'@
$script:VentoinhaDoModo = @{ economia = 2; equilibrio = 0; desempenho = 1; turbo = 1; gamer = 1 }
$script:NomeVentoinha = @{ 2 = 'silenciosa'; 0 = 'padrão'; 1 = 'forte' }

$script:WorkResfriar = {
    param($a)
    $r = @{ Erro = $null; Mapa = $a.Mapa; Asus = $false }
    try {
        . ([scriptblock]::Create($a.Fn))
        if ($a.Ligar) {
            $r.Mapa = Disable-BoostAtivo $a.Mapa
            $r.Asus = Set-VentoinhaModo 1
        } else {
            Restore-Boost $a.Mapa
            $r.Mapa = ''
            $r.Asus = Set-VentoinhaModo $a.PerfilModo
        }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Test-Resfriando { return ((Get-Config 'resfriar' '') -eq '1') }

function Update-BotaoResfriar {
    $o = $script:UI
    if (Test-Resfriando) {
        $o.BtnResfriar.Content = 'Parar resfriamento'
        $o.BtnResfriar.Style = $script:W.FindResource('Btn')
        $o.TxtResfriar.Text = 'Resfriando: Turbo Boost pausado e ventoinha no máximo.'
        $o.TxtResfriar.Visibility = 'Visible'
    } else {
        $o.BtnResfriar.Content = 'Resfriar agora'
        $o.BtnResfriar.Style = $script:W.FindResource('BtnOuro')
        $o.TxtResfriar.Visibility = 'Collapsed'
    }
    try { $script:ItResfriar.Checked = (Test-Resfriando) } catch {}
}

function Set-Resfriamento([bool]$Ligar, [bool]$Silencioso = $false) {
    if ($script:ResfriarTrabalhando) { return }
    if ($Ligar -eq (Test-Resfriando)) { Update-BotaoResfriar; return }
    if (-not (Test-Admin)) { if (-not $Silencioso) { Avisar 'O resfriamento precisa do app aberto como administrador.' 'Sem permissão' 'aviso' }; return }
    $script:ResfriarTrabalhando = $true
    $script:ResfriarSilencioso = $Silencioso
    if ($Ligar) { Set-Config 'resfriar' '1' } else { Set-Config 'resfriar' '' }
    Update-BotaoResfriar
    $perfil = $script:VentoinhaDoModo[(Get-ModoAtual)]; if ($null -eq $perfil) { $perfil = 0 }
    Start-Async -Work $script:WorkResfriar -Arg @{ Ligar = $Ligar; Mapa = (Get-Config 'boost_orig' ''); Fn = $script:FnEnergia; PerfilModo = $perfil } -Done {
        param($r)
        $script:ResfriarTrabalhando = $false
        Set-Config 'boost_orig' ([string]$r.Mapa)
        if ($r.Erro) { Write-ErroLog ('Resfriamento: ' + $r.Erro) }
        Update-TextoVentoinha
        $lig = Test-Resfriando
        [void](Add-Diario 'Energia' 'Resfriamento' $(if ($lig) { 'Ligado' } else { 'Desligado' }) $(if ($lig) { 'Turbo Boost normal' } else { 'Turbo Boost pausado' }) $(if ($lig -and $r.Asus) { 'Turbo Boost pausado, ventoinha forte' } elseif ($lig) { 'Turbo Boost pausado (a ventoinha deste notebook é controlada pelo fabricante)' } else { 'valores originais devolvidos' }) $(if ($r.Erro) { 'falhou' } else { 'ok' }) @{ Tipo = 'resfriar'; Ligar = (-not $lig) } ([string]$r.Erro))
        if ($script:ResfriarSilencioso) { return }
        if (Test-Resfriando) {
            $t = 'Resfriamento ligado: o processador para de acelerar acima do normal'
            if ($r.Asus) { $t += ' e a ventoinha foi para o máximo.' } else { $t += '. A temperatura deve cair em 1 a 2 minutos.' }
            Show-Toast $t
            Write-Historico 'Resfriamento ligado' ''
        } else {
            Show-Toast 'Resfriamento desligado: tudo de volta como era.' 'info'
            Write-Historico 'Resfriamento desligado' ''
        }
    }
}
$script:UI.BtnResfriar.Add_Click({ Set-Resfriamento (-not (Test-Resfriando)) })

# Aviso quando o PC passa de 90 °C por um tempo (uma vez a cada 20 minutos)
$script:TempAlta = 0
$script:TempAvisoEm = [datetime]::MinValue
function Test-TempAlta($Temp) {
    if ($null -eq $Temp) { return }
    if ([double]$Temp -ge 90) { $script:TempAlta++ } else { $script:TempAlta = 0 }
    if ($script:TempAlta -ge 20 -and -not (Test-Resfriando) -and ((Get-Date) - $script:TempAvisoEm).TotalMinutes -ge 20) {
        $script:TempAvisoEm = Get-Date; $script:TempAlta = 0
        $m = Get-ModoAtual
        if ($m -eq 'gamer' -or $m -eq 'turbo') { return }
        Show-Toast ('Seu PC está a {0} °C. Em "Monitor em tempo real" tem o botão Resfriar agora.' -f $Temp) 'aviso'
    }
}

function Update-TextoVentoinha {
    $m = Get-ModoAtual
    $p = $script:VentoinhaDoModo[$m]; if ($null -eq $p) { $p = 0 }
    if (Test-Resfriando) { $p = 1 }
    if ($script:TemAsus) { $script:UI.TxtVentoinha.Text = 'Ventoinha: ' + $script:NomeVentoinha[$p] }
    else { $script:UI.TxtVentoinha.Text = '' }
}
Update-BotaoResfriar
Add-Etapa '07l_resfriar'

# ================================================================
#  RELATÓRIO DO PC (programa de testes)
#  Um arquivo de texto com o PC, o que o Cloud Boost conseguiu fazer nele, os ganhos
#  medidos e os erros. Pode ser gerado à mão (botão) ou, com permissão,
#  enviado sozinho uma vez por dia para a planilha da equipe.
#  Não leva nome de usuário, senhas, arquivos nem nada pessoal.
# ================================================================
$script:WorkRelatorio = {
    param($a)
    $L = New-Object System.Collections.Generic.List[string]
    function T([string]$x) { [void]$L.Add($x) }
    function Sec([string]$x) { T ''; T ('==== ' + $x + ' ====') }
    $r = @{ Texto = ''; Pc = ''; Win = ''; Cpu = ''; Gpu = ''; Ram = ''; Erro = $null }
    try {
        T ('Relatório do Cloud Boost ' + $a.Versao + ' - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm'))
        T ('ID do PC: ' + $a.Id + '   Administrador: ' + $a.Admin)
        Sec 'COMPUTADOR'
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        $r.Pc = ('{0} {1}' -f $cs.Manufacturer, $cs.Model).Trim()
        $r.Win = ('{0} {1} (build {2}.{3})' -f $os.Caption, $cv.DisplayVersion, $cv.CurrentBuildNumber, $cv.UBR)
        $r.Cpu = ([string]$cpu.Name).Trim()
        $r.Ram = ('{0:N1} GB' -f ($cs.TotalPhysicalMemory / 1GB))
        T ('Modelo: ' + $r.Pc + '   Tipo: ' + $(if ($cs.PCSystemType -eq 2) { 'notebook' } else { 'desktop' }))
        T ('Windows: ' + $r.Win)
        T ('Processador: ' + $r.Cpu + ' - ' + $cpu.NumberOfCores + ' núcleos / ' + $cpu.NumberOfLogicalProcessors + ' threads')
        T ('RAM: ' + $r.Ram)
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
        $r.Gpu = (($gpus | ForEach-Object { $_.Name }) -join ' + ')
        foreach ($g in $gpus) { T ('Vídeo: ' + $g.Name + ' - driver ' + $g.DriverVersion + ' (' + $(try { ([datetime]$g.DriverDate).ToString('MM/yyyy') } catch { '?' }) + ')') }
        foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) { T ('Disco: ' + $d.FriendlyName + ' - ' + $d.MediaType + ' ' + $d.BusType + ' ' + [math]::Round($d.Size / 1GB) + ' GB') }
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bat) { T ('Bateria: ' + $bat.EstimatedChargeRemaining + '%  (status ' + $bat.BatteryStatus + ')') } else { T 'Bateria: não tem' }

        Sec 'O QUE O CLOUD BOOST CONSEGUE CONTROLAR AQUI'
        $asus = 'não (sem o driver ATKACPI da ASUS)'
        try { $d = [Misa.Asus]::Dispositivo(); if ($d -ne 0) { $asus = 'sim (0x{0:X8})' -f $d } } catch {}
        T ('Ventoinha ASUS: ' + $asus)
        $tz = $null; try { $tz = @(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop) } catch {}
        if ($tz -and $tz.Count) { T ('Sensor de temperatura: sim - ' + (($tz | ForEach-Object { '{0:N0} °C' -f (($_.CurrentTemperature / 10) - 273.15) }) -join ', ')) } else { T 'Sensor de temperatura: não (o Windows não informa)' }
        $bri = $null; try { $bri = (Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness -ErrorAction Stop | Select-Object -First 1).CurrentBrightness } catch {}
        if ($null -ne $bri) { T ('Brilho pela tela: sim - ' + $bri + '%') } else { T 'Brilho pela tela: não (monitor externo ou driver sem suporte)' }
        T ('Plano de energia: ' + ((powercfg /getactivescheme) -join ' ').Trim())
        $boost = [regex]::Matches((powercfg /q SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
        if ($boost.Count -ge 2) { T ('Turbo Boost (tomada/bateria): ' + [Convert]::ToInt32($boost[$boost.Count - 2].Groups[1].Value, 16) + ' / ' + [Convert]::ToInt32($boost[$boost.Count - 1].Groups[1].Value, 16) + '   (0 = desligado)') }
        try { T ('Animações do Windows (efeitos,menus,caixas,rolagem,dicas,seleção,minimizar): ' + [Misa.Anim]::Ler() + '   (0 = desligado)') } catch {}
        foreach ($s in @('SysMain', 'WSearch', 'DiagTrack')) { $x = Get-Service $s -ErrorAction SilentlyContinue; if ($x) { T ('Serviço ' + $s + ': ' + $x.Status + ' / ' + $x.StartType) } }

        Sec 'AGORA'
        $cpuUso = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction SilentlyContinue).PercentProcessorTime
        T ('Processador: ' + $cpuUso + '%   Memória em uso: ' + [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100) + '%   Ligado há: ' + [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours, 1) + ' h')
        T ('Processos rodando: ' + @(Get-Process).Count)

        foreach ($bloco in $a.Blocos) { Sec $bloco.T; foreach ($x in @($bloco.L)) { T ([string]$x) } }

        foreach ($f in @(@{ T = 'ERROS (últimas 60 linhas do erro.log)'; A = 'erro.log'; N = 60 }, @{ T = 'VENTOINHA (ventoinha.log)'; A = 'ventoinha.log'; N = 12 })) {
            Sec $f.T
            $arq = Join-Path $a.DataDir $f.A
            if (Test-Path -LiteralPath $arq) { foreach ($x in @(Get-Content -LiteralPath $arq -Tail $f.N -Encoding UTF8)) { T $x } } else { T '(vazio)' }
        }
        $r.Texto = ($L -join "`r`n")
    } catch { $r.Erro = $_.Exception.Message; $r.Texto = ($L -join "`r`n") + "`r`nERRO AO GERAR: " + $r.Erro }
    if ($a.Url) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $corpo = @{ id = $a.Id; versao = $a.Versao; pc = $r.Pc; windows = $r.Win; cpu = $r.Cpu; gpu = $r.Gpu; ram = $r.Ram; evento = $a.Evento; detalhes = $r.Texto.Substring(0, [math]::Min($r.Texto.Length, 45000)) } | ConvertTo-Json -Compress
            $wc = New-Object System.Net.WebClient
            $wc.Encoding = [Text.Encoding]::UTF8
            $wc.Headers.Add('Content-Type', 'application/json; charset=utf-8')
            [void]$wc.UploadString($a.Url, 'POST', $corpo)
            $r.Enviado = $true
        } catch { $r.ErroEnvio = $_.Exception.Message }
    }
    return $r
}

function Get-IdPc {
    $id = Get-Config 'id_pc' ''
    if (-not $id) { $id = ([guid]::NewGuid().ToString('N')).Substring(0, 8).ToUpper(); Set-Config 'id_pc' $id }
    return $id
}

# Dados que só a interface sabe (estado das otimizações, modo, ganhos, inicialização)
function Get-BlocosRelatorio {
    $b = @()
    $l = @('Modo atual: ' + (Get-ModoAtual) + '   Resfriamento: ' + $(if (Test-Resfriando) { 'ligado' } else { 'desligado' }))
    $l += ('Pontuação: ' + (Get-Pontuacao))
    $b += @{ T = 'CLOUD BOOST'; L = $l }
    # O que o motor sabe deste PC e o que ele travou
    $l = @()
    $P = $script:PerfilPc
    if ($P) {
        $l += ('Medido em: {0}' -f $P.Data)
        $l += ('{0} · {1} GB de RAM · {2} ({3} núcleos/{4} threads)' -f $(if ($P.Notebook) { 'Notebook' } else { 'Desktop' }), $P.RamGB, $P.Cpu, $P.Nucleos, $P.Threads)
        $l += ('Vídeo: ' + ((@($P.Gpus) | ForEach-Object { '{0} (WDDM {1}{2})' -f $_.Nome, $_.Wddm, $(if ($_.Dedicada) { ', dedicada' } else { '' }) }) -join ' + '))
        $l += ('Disco do Windows: {0} · Windows build {1} {2} · HVCI: {3} · Hibernação: {4}' -f $P.Disco, $P.Build, $P.Edicao, $P.Hvci, $P.Hibernacao)
    } else { $l += '(perfil ainda não medido)' }
    foreach ($t in $script:Tweaks) { $cp = Get-Compat $t; if ($cp[0] -ne 'ok') { $l += ('{0}: {1} - {2}' -f $(if ($cp[0] -eq 'nao') { 'NÃO SERVE' } else { 'ressalva' }), $t.Nome, $cp[1]) } }
    try { $l += ('Memória do próprio app: {0} MB' -f [math]::Round((Get-Process -Id $PID).PrivateMemorySize64 / 1MB)) } catch {}
    $b += @{ T = 'MOTOR (perfil do PC e compatibilidade)'; L = $l }
    $l = @()
    foreach ($t in $script:Tweaks) {
        $on = $false; try { $on = Test-TweakReal $t } catch {}
        $porMisa = Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml'))
        $l += ('{0} {1}{2}  [{3}]{4}' -f $(if ($on) { '[ligada] ' } else { '[  -   ] ' }), $t.Nome, $(if ($t.Rec) { ' (recomendada)' } else { '' }), $t.Id, $(if ($porMisa) { ' aplicada pelo Cloud Boost' } else { '' }))
    }
    if ($script:SvcIgnorar) { $l += ('Serviços que o Windows não deixou mudar: ' + ($script:SvcIgnorar -join ', ')) }
    $b += @{ T = 'OTIMIZAÇÕES'; L = $l }
    $l = @()
    if (Test-Path -LiteralPath $script:ArqGanhos) { $l += @(Get-Content -LiteralPath $script:ArqGanhos -Encoding UTF8) } else { $l += '(ainda sem medições)' }
    $b += @{ T = 'GANHOS MEDIDOS (ganhos.txt)'; L = $l }
    $l = @(); foreach ($h in @(Get-Historico | Select-Object -Last 25)) { $l += ('{0}  {1}  {2}' -f $h.Data, $h.Acao, $h.Item) }
    $b += @{ T = 'ÚLTIMAS AÇÕES'; L = $l }
    return $b
}

function Start-Relatorio([string]$Evento, [bool]$Salvar) {
    if ($script:RelRodando) { return }
    $script:RelRodando = $true
    $script:RelSalvar = $Salvar
    $url = ''
    if ((Get-Config 'rel_auto' '') -eq '1') { $url = Get-Config 'url_relatorio' '' }
    if ($Salvar) { $script:UI.BtnRelatorio.IsEnabled = $false; $script:UI.BtnRelatorio.Content = 'Gerando...' }
    $arg = @{ Versao = $script:Versao; Id = (Get-IdPc); Admin = (Test-Admin); DataDir = $script:DataDir; Blocos = (Get-BlocosRelatorio); Url = $url; Evento = $Evento }
    Start-Async -Work $script:WorkRelatorio -Arg $arg -Done {
        param($r)
        $script:RelRodando = $false
        $script:UI.BtnRelatorio.IsEnabled = $true; $script:UI.BtnRelatorio.Content = 'Gerar relatório'
        if (-not $r) { return }
        if ($r.Enviado) { Set-Config 'rel_enviado' (Get-Date).ToString('yyyy-MM-dd') }
        if ($r.ErroEnvio) { Write-ErroLog ('Relatório: ' + $r.ErroEnvio) }
        if ($script:RelSalvar) {
            # A Área de Trabalho costuma estar no OneDrive, que bloqueia programas abertos como
            # administrador ("Acesso negado"). Salva em Downloads (fora do OneDrive) ou na pasta
            # do Cloud Boost, e já copia o texto para colar direto no WhatsApp.
            $nome = 'Relatorio Cloud Boost ' + (Get-Date -Format 'dd-MM-yyyy HH-mm') + '.txt'
            $locais = @()
            try { $dl = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path; if ($dl -and $dl -notmatch 'OneDrive') { $locais += $dl } } catch {}
            $locais += (Join-Path $env:USERPROFILE 'Downloads')
            $locais += (Join-Path $script:DataDir 'Relatorios')
            $arq = $null
            foreach ($pasta in $locais) {
                try {
                    if (-not (Test-Path -LiteralPath $pasta)) { [void](New-Item -ItemType Directory -Path $pasta -Force -ErrorAction Stop) }
                    $tent = Join-Path $pasta $nome
                    [IO.File]::WriteAllText($tent, $r.Texto, (New-Object Text.UTF8Encoding $true))
                    $arq = $tent; break
                } catch {}
            }
            $copiado = $false
            try { [Windows.Clipboard]::SetText($r.Texto); $copiado = $true } catch {}
            if ($arq) {
                try { Start-Process explorer.exe ('/select,"' + $arq + '"') } catch {}
                $msg = 'Relatório salvo em ' + (Split-Path $arq -Parent) + '.'
                if ($copiado) { $msg += ' O texto também foi copiado: é só colar no WhatsApp.' }
                Show-Toast $msg
            } elseif ($copiado) {
                Show-Toast 'Não consegui salvar o arquivo, mas o relatório foi copiado: é só colar no WhatsApp.' 'aviso'
            } else {
                Avisar 'Não consegui salvar nem copiar o relatório. Tente de novo com o OneDrive pausado.' 'Não deu certo' 'aviso'
            }
        }
    }
}

function Update-RelAuto {
    $o = $script:UI
    $temUrl = [bool](Get-Config 'url_relatorio' '')
    if ($temUrl) { $o.LinhaRelAuto.Visibility = 'Visible' } else { $o.LinhaRelAuto.Visibility = 'Collapsed' }
    $script:RelCarregando = $true
    $o.ChkRelAuto.IsChecked = ((Get-Config 'rel_auto' '') -eq '1')
    $script:RelCarregando = $false
    # Primeira vez que o programa de testes existe: pergunta uma vez só
    if ($temUrl -and -not (Get-Config 'rel_perguntado' '') -and -not $script:ModoTeste -and $script:W.IsVisible) {
        Set-Config 'rel_perguntado' '1'
        $sim = Confirmar 'O Cloud Boost está em fase de testes. Posso mandar uma vez por dia um relatório técnico deste PC (modelo, o que funcionou, temperatura, ganhos e erros) para a equipe melhorar o app? Não vai nome, senha nem arquivo seu. Dá para desligar quando quiser em Meu perfil.' 'Ajudar nos testes?' 'Sim, quero ajudar' 'Agora não'
        if ($sim) { Set-Config 'rel_auto' '1'; $o.ChkRelAuto.IsChecked = $true; Start-Relatorio 'inicio' $false }
    }
}

$script:UI.BtnRelatorio.Add_Click({ Start-Relatorio 'manual' $true })
$script:UI.ChkRelAuto.Add_Click({
    if ($script:RelCarregando) { return }
    if ($script:UI.ChkRelAuto.IsChecked) { Set-Config 'rel_auto' '1'; Start-Relatorio 'inicio' $false } else { Set-Config 'rel_auto' '' }
})

# Uma vez por dia, alguns minutos depois de abrir (e de novo a cada hora, se o PC ficar ligado)
$script:TimerRelatorio = New-Object Windows.Threading.DispatcherTimer
$script:TimerRelatorio.Interval = [TimeSpan]::FromMinutes(4)
$script:TimerRelatorio.Add_Tick({
    $this.Interval = [TimeSpan]::FromMinutes(60)
    if ($script:ModoTeste) { return }
    if (-not (Get-Config 'rel_perguntado' '')) { Update-RelAuto }
    if ((Get-Config 'rel_auto' '') -ne '1' -or -not (Get-Config 'url_relatorio' '')) { return }
    if ((Get-Config 'rel_enviado' '') -eq (Get-Date).ToString('yyyy-MM-dd')) { return }
    Start-Relatorio 'diario' $false
})
$script:TimerRelatorio.Start()

# Quem já tinha "Menos animações" ligada antes da 3.9: aplica agora os efeitos que valem na hora
try {
    if (-not (Get-Config 'anim_spi' '')) {
        Set-Config 'anim_spi' '1'
        $tw = $script:Tweaks | Where-Object { $_.Id -eq 'animacoes' } | Select-Object -First 1
        if ($tw -and (Test-TweakReal $tw)) { [Misa.Anim]::Desligar() }
    }
} catch {}
Update-RelAuto
Add-Etapa '07m_relatorio'

# ================================================================
#  RAIO-X DO PC
#  Mede o computador por ~30 s e lista o que está deixando ele lento,
#  do mais grave para o menos grave. Só lê; nada muda sem um clique.
#  Fontes: processos (CPU, RAM e disco por programa), eventos do próprio
#  Windows (programas que atrasam o boot, erros de disco e de hardware,
#  desligamentos inesperados), contadores do processador (limite de
#  desempenho por calor/energia), Central de Segurança (antivírus),
#  saúde dos discos, drivers de vídeo e programas instalados.
# ================================================================
$script:RxSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

$script:WorkRaioX = {
    param($a)
    $S = $a.Sync
    $r = @{ Itens = New-Object System.Collections.ArrayList; Erro = $null; Info = @{} }
    function Add-Item([string]$Nivel, [string]$Titulo, [string]$Texto, [string]$Acao = '', [string]$AcaoTxt = '', [string]$Dado = '') {
        [void]$r.Itens.Add(@{ Nivel = $Nivel; Titulo = $Titulo; Texto = $Texto; Acao = $Acao; AcaoTxt = $AcaoTxt; Dado = $Dado })
    }
    # Nomes de processo do Windows: aparecem na lista, mas com explicação, não como "culpado"
    $explica = @{
        'msmpeng' = 'Antivírus do Windows (Defender) fazendo verificação. Costuma ser temporário.'
        'mpdefendercoreservice' = 'Defender (proteção em tempo real).'
        'tiworker' = 'Windows Update instalando atualizações. Passa sozinho; não desligue o PC.'
        'trustedinstaller' = 'Windows Update instalando atualizações.'
        'searchindexer' = 'Indexação da pesquisa do Windows.'
        'searchprotocolhost' = 'Indexação da pesquisa do Windows.'
        'compattelrunner' = 'Telemetria de compatibilidade da Microsoft.'
        'msedgewebview2' = 'Parte de navegador usada por outros apps (Widgets, Teams, WhatsApp...).'
        'antimalware service executable' = 'Antivírus do Windows.'
        'mcshield' = 'Antivírus McAfee.'; 'mfemms' = 'Antivírus McAfee.'; 'mcafee' = 'McAfee.'; 'modulecoreservice' = 'McAfee.'
        'nortonsecurity' = 'Antivírus Norton.'; 'avastsvc' = 'Antivírus Avast.'; 'avgsvc' = 'Antivírus AVG.'
        'dwm' = 'Desenho da tela do Windows (transparência e animações pesam aqui).'
        'system' = 'Núcleo do Windows (drivers). Alto por muito tempo pode ser driver com problema.'
        'memory compression' = 'Compressão de memória: sinal de RAM no limite.'
        'onedrive' = 'OneDrive sincronizando arquivos.'
        'chrome' = 'Google Chrome (cada aba é um processo).'; 'msedge' = 'Microsoft Edge.'; 'brave' = 'Navegador Brave.'; 'firefox' = 'Firefox.'
        'claude' = 'App do Claude.'; 'teams' = 'Microsoft Teams.'; 'ms-teams' = 'Microsoft Teams.'; 'discord' = 'Discord.'; 'spotify' = 'Spotify.'; 'whatsapp' = 'WhatsApp.'
    }
    try {
        # ---------- 1. Processos (duas fotos com 12 s de intervalo) ----------
        $S.Pct = 3; $S.Fase = 'Medindo os programas abertos...'
        $os = Get-CimInstance Win32_OperatingSystem
        $cs = Get-CimInstance Win32_ComputerSystem
        $nucleos = [Environment]::ProcessorCount
        $foto = {
            $h = @{}
            foreach ($p in @(Get-CimInstance Win32_Process -Property ProcessId, Name, KernelModeTime, UserModeTime, ReadTransferCount, WriteTransferCount, WorkingSetSize, PrivatePageCount -ErrorAction SilentlyContinue)) {
                $h[[int]$p.ProcessId] = $p
            }
            $h
        }
        $f1 = & $foto; $t1 = Get-Date
        $perf = @()
        for ($i = 0; $i -lt 6; $i++) {
            Start-Sleep -Seconds 2
            $S.Pct = 6 + $i * 6
            try { $perf += Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -ErrorAction Stop } catch {}
        }
        $f2 = & $foto; $seg = ((Get-Date) - $t1).TotalSeconds
        $porNome = @{}
        foreach ($id in $f2.Keys) {
            $b = $f2[$id]; if (-not $f1.ContainsKey($id)) { continue }
            $a1 = $f1[$id]
            $n = ([string]$b.Name) -replace '\.exe$', ''
            if ($n -eq 'Idle' -or $n -eq 'System Idle Process') { continue }
            $cpu = (([double]$b.KernelModeTime + [double]$b.UserModeTime) - ([double]$a1.KernelModeTime + [double]$a1.UserModeTime)) / 1e7 / $seg / $nucleos * 100
            $io = (([double]$b.ReadTransferCount + [double]$b.WriteTransferCount) - ([double]$a1.ReadTransferCount + [double]$a1.WriteTransferCount)) / $seg
            if (-not $porNome.ContainsKey($n)) { $porNome[$n] = @{ Nome = $n; Cpu = 0.0; Ram = 0.0; Io = 0.0; Qtd = 0 } }
            $x = $porNome[$n]; $x.Cpu += [math]::Max(0, $cpu); $x.Io += [math]::Max(0, $io); $x.Ram += [double]$b.WorkingSetSize; $x.Qtd++
        }
        $procs = @($porNome.Values)
        $cpuTotal = 0; foreach ($p in $procs) { $cpuTotal += $p.Cpu }
        $r.Info.CpuTotal = [math]::Round([math]::Min(100, $cpuTotal))
        $ramTotal = [double]$cs.TotalPhysicalMemory
        $ramUso = 1 - ([double]$os.FreePhysicalMemory * 1KB) / $ramTotal
        $r.Info.RamPct = [math]::Round($ramUso * 100)

        $S.Pct = 45; $S.Fase = 'Vendo quem pesa mais...'
        $topCpu = @($procs | Sort-Object Cpu -Descending | Select-Object -First 4)
        foreach ($p in $topCpu) {
            if ($p.Cpu -lt 12) { continue }
            $k = $p.Nome.ToLower(); $ex = $explica[$k]
            $nivel = 'atencao'; if ($p.Cpu -ge 35) { $nivel = 'grave' }
            $txt = ('Usou {0:N0}% do processador durante a medição' -f $p.Cpu)
            if ($p.Qtd -gt 1) { $txt += (' (em {0} processos)' -f $p.Qtd) }
            $txt += '.'
            if ($ex) { $txt += ' ' + $ex }
            Add-Item $nivel ('"' + $p.Nome + '" está pesando no processador') $txt 'prio' 'Prioridade de programas' $p.Nome
        }
        foreach ($p in @($procs | Sort-Object Ram -Descending | Select-Object -First 3)) {
            $gb = $p.Ram / 1GB
            if ($gb -lt 1.2 -or ($p.Ram / $ramTotal) -lt 0.12) { continue }
            $k = $p.Nome.ToLower(); $ex = $explica[$k]
            $txt = ('Está ocupando {0:N1} GB de memória ({1:N0}% da sua RAM)' -f $gb, ($p.Ram / $ramTotal * 100))
            if ($p.Qtd -gt 3) { $txt += (', somando {0} processos' -f $p.Qtd) }
            $txt += '.'
            if ($ex) { $txt += ' ' + $ex }
            if ($k -match 'chrome|msedge|brave|firefox|opera') { $txt += ' Fechar abas paradas ou usar a economia de memória do navegador ajuda muito.' }
            Add-Item 'atencao' ('"' + $p.Nome + '" está usando muita memória') $txt '' '' $p.Nome
        }
        foreach ($p in @($procs | Sort-Object Io -Descending | Select-Object -First 2)) {
            if ($p.Io -lt 15MB) { continue }
            $k = $p.Nome.ToLower(); $ex = $explica[$k]
            $txt = ('Lendo e gravando {0:N0} MB por segundo no disco.' -f ($p.Io / 1MB))
            if ($ex) { $txt += ' ' + $ex }
            Add-Item 'atencao' ('"' + $p.Nome + '" está ocupando o disco') $txt '' '' $p.Nome
        }

        # ---------- 2. Memória ----------
        $S.Pct = 50; $S.Fase = 'Conferindo a memória...'
        $gbRam = $ramTotal / 1GB
        if ($ramUso -ge 0.88) { Add-Item 'grave' 'A memória RAM está no limite' ('Está {0:N0}% ocupada. Quando passa de 85%, o Windows começa a usar o disco como memória e tudo trava.' -f ($ramUso * 100)) 'ram' 'Liberar memória' }
        elseif ($ramUso -ge 0.78) { Add-Item 'atencao' 'A memória RAM está quase cheia' ('Está {0:N0}% ocupada agora.' -f ($ramUso * 100)) 'ram' 'Liberar memória' }
        if ($gbRam -lt 7.5) { Add-Item 'atencao' ('Só {0:N0} GB de RAM' -f $gbRam) 'Para o Windows 11 com navegador e WhatsApp abertos, 8 GB é o mínimo confortável e 16 GB é o ideal. Veja em "Meu PC" se dá para colocar mais.' 'pc' 'Ver em Meu PC' }
        try {
            $pg = @(Get-CimInstance Win32_PageFileUsage -ErrorAction Stop)
            $usoPg = 0; foreach ($x in $pg) { $usoPg += [double]$x.CurrentUsage }
            $r.Info.PaginacaoMB = $usoPg
            if ($usoPg -gt 3072 -and $ramUso -gt 0.7) { Add-Item 'atencao' 'O Windows está usando o disco como memória' ('Tem {0:N1} GB na memória virtual. É mais um sinal de RAM curta para o que você usa.' -f ($usoPg / 1024)) }
        } catch {}

        # ---------- 3. Processador: limite por calor ou energia ----------
        $S.Pct = 55; $S.Fase = 'Conferindo o processador...'
        if ($perf.Count) {
            $lim = ($perf | Measure-Object -Property PercentPerformanceLimit -Average).Average
            $desemp = ($perf | Measure-Object -Property PercentProcessorPerformance -Average).Average
            $r.Info.Limite = [math]::Round($lim); $r.Info.Desempenho = [math]::Round($desemp)
            if ($lim -gt 0 -and $lim -lt 80) { Add-Item 'grave' 'O processador está sendo freado' ('Durante a medição ele só pôde usar {0:N0}% da velocidade. Isso acontece por calor, por economia de energia (bateria, modo Economia) ou carregador fraco.' -f $lim) 'resfriar' 'Ir para o Monitor' }
        }
        $temp = $null
        try {
            $tz = @(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop)
            if ($tz.Count) { $temp = [math]::Round((($tz | Measure-Object -Property CurrentTemperature -Maximum).Maximum / 10) - 273.15) }
        } catch {}
        $r.Info.Temp = $temp
        if ($null -ne $temp -and $temp -ge 90) { Add-Item 'grave' ('Temperatura alta: {0} °C' -f $temp) 'Acima de 90 °C o processador reduz a velocidade para se proteger. Use o Resfriar no Monitor e confira se as saídas de ar não estão tapadas (cama, sofá, poeira).' 'resfriar' 'Ir para o Monitor' }
        elseif ($null -ne $temp -and $temp -ge 82) { Add-Item 'atencao' ('Temperatura alta: {0} °C' -f $temp) 'Está perto do limite em que o processador começa a frear.' 'resfriar' 'Ir para o Monitor' }

        # ---------- 4. Energia ----------
        $plano = ((powercfg /getactivescheme) -join ' ')
        if ($plano -match 'a1841308-3541-4fab-bc81-f71556f20b4a') { Add-Item 'atencao' 'O plano de energia está em "Economia de energia"' 'Esse plano deixa o processador lento de propósito. Para o dia a dia, use o modo Equilíbrio do Misa.' 'painel' 'Trocar o modo' }
        # VPN ligada: a internet passa por outro lugar (às vezes outro país) e fica lenta
        try {
            $vpn = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'VPN|TAP-|WireGuard|Wintun|NordLynx|OpenVPN|Fortinet|Cisco AnyConnect|McAfee|Norton' -or $_.Name -match 'VPN') })
            if ($vpn.Count) { Add-Item 'atencao' ('VPN ligada: ' + (($vpn | ForEach-Object { $_.Name }) -join ', ')) 'A sua internet está passando pela VPN, muitas vezes por servidores em outro país. Isso aumenta muito o ping e derruba a velocidade (jogos, chamadas, downloads). Se você não precisa dela agora, desligue no programa da VPN.' }
        } catch {}
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bat -and $bat.BatteryStatus -eq 1) { $r.Info.Bateria = $true }

        # ---------- 5. Discos ----------
        $S.Pct = 62; $S.Fase = 'Conferindo os discos...'
        try {
            $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
            $livre = [double]$c.FreeSpace / [double]$c.Size
            if ($livre -lt 0.08) { Add-Item 'grave' ('Disco C: quase cheio ({0:N0} GB livres)' -f ($c.FreeSpace / 1GB)) 'Com menos de 10% livre o Windows fica lento, não atualiza e pode travar. Faça a limpeza e tire arquivos grandes do C:.' 'limpeza' 'Abrir a Limpeza' }
            elseif ($livre -lt 0.15) { Add-Item 'atencao' ('Pouco espaço no C: ({0:N0} GB livres)' -f ($c.FreeSpace / 1GB)) 'O ideal é manter pelo menos 15% livre.' 'limpeza' 'Abrir a Limpeza' }
        } catch {}
        try {
            $part = Get-Partition -DriveLetter C -ErrorAction Stop
            $sis = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
            if ($sis) {
                $r.Info.Disco = ('{0} ({1} {2})' -f $sis.FriendlyName, $sis.MediaType, $sis.BusType)
                if ([string]$sis.MediaType -eq 'HDD') { Add-Item 'grave' 'O Windows está num HD mecânico' 'É a causa número 1 de PC lento hoje. Trocar por um SSD (a partir de uns R$ 150) deixa o PC várias vezes mais rápido para ligar e abrir programas. É o melhor upgrade que existe.' 'pc' 'Ver em Meu PC' }
            }
            foreach ($d in @(Get-PhysicalDisk)) {
                if ([string]$d.HealthStatus -ne 'Healthy') { Add-Item 'grave' ('O disco "' + $d.FriendlyName + '" está com problema de saúde') ('O Windows informa estado "' + $d.HealthStatus + '". Faça backup dos seus arquivos o quanto antes.') }
                try {
                    $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop
                    if ($rc.Wear -ge 80) { Add-Item 'atencao' ('SSD "' + $d.FriendlyName + '" com ' + $rc.Wear + '% de desgaste') 'Ainda funciona, mas está perto do fim da vida útil. Mantenha backup.' }
                    if ($rc.Temperature -ge 70) { Add-Item 'atencao' ('Disco esquentando: ' + $rc.Temperature + ' °C') 'SSD acima de 70 °C reduz a velocidade para se proteger.' }
                } catch {}
            }
        } catch {}

        # ---------- 6. Boot: o próprio Windows anota quem atrasa ----------
        $S.Pct = 70; $S.Fase = 'Lendo o que atrasa o boot...'
        try {
            $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100, 101; StartTime = (Get-Date).AddDays(-45) } -ErrorAction Stop)
            $boots = @()
            $lentos = @{}
            foreach ($e in $ev) {
                $x = [xml]$e.ToXml(); $d = @{}
                foreach ($n in $x.Event.EventData.Data) { $d[[string]$n.Name] = [string]$n.'#text' }
                if ($e.Id -eq 100) { if ($d['BootTime']) { $boots += [double]$d['BootTime'] } }
                else {
                    $nome = $d['FriendlyName']; if (-not $nome) { $nome = $d['Name'] }
                    if (-not $nome) { continue }
                    if (-not $lentos.ContainsKey($nome)) { $lentos[$nome] = @{ Nome = $nome; Arq = $d['Name']; Atraso = @() } }
                    $lentos[$nome].Atraso += [double]$d['DegradationTime']
                }
            }
            if ($boots.Count) {
                $ord = @($boots | Sort-Object); $med = $ord[[int][math]::Floor($ord.Count / 2)] / 1000
                $r.Info.Boot = [math]::Round($med)
                if ($med -ge 90) { Add-Item 'grave' ('O Windows leva {0:N0} s para ligar' -f $med) 'É bem acima do normal para SSD (20 a 40 s). Veja abaixo quais programas o próprio Windows aponta como culpados e desligue-os da inicialização.' 'startup' 'Abrir a Inicialização' }
                elseif ($med -ge 50) { Add-Item 'atencao' ('O Windows leva {0:N0} s para ligar' -f $med) 'Dá para melhorar desligando programas da inicialização.' 'startup' 'Abrir a Inicialização' }
            }
            foreach ($l in @($lentos.Values | ForEach-Object { $_.Media = (($_.Atraso | Measure-Object -Average).Average); $_ } | Sort-Object Media -Descending | Select-Object -First 4)) {
                if ($l.Media -lt 1500) { continue }
                $nivel = 'atencao'; if ($l.Media -ge 8000) { $nivel = 'grave' }
                Add-Item $nivel ('"' + $l.Nome + '" atrasa a inicialização') ('O Windows registrou que ele atrasa o boot em {0:N1} s, em média ({1} vezes nos últimos 45 dias).' -f ($l.Media / 1000), $l.Atraso.Count) 'startup' 'Abrir a Inicialização' $l.Nome
            }
        } catch {}
        $nStart = [int]$a.Startup
        if ($nStart -ge 12) { Add-Item 'atencao' ("$nStart programas abrem junto com o Windows") 'Cada um deixa o boot mais lento e fica gastando memória o dia todo. Desligue os que você não usa sempre.' 'startup' 'Abrir a Inicialização' }

        # ---------- 7. Antivírus ----------
        $S.Pct = 78; $S.Fase = 'Conferindo o antivírus...'
        try {
            $avs = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop)
            $terc = @($avs | Where-Object { $_.displayName -notmatch 'Windows Defender|Microsoft Defender' })
            $ativos = @($avs | Where-Object { (([int]$_.productState -shr 12) -band 0xF) -eq 1 })
            if ($terc.Count) {
                $nomes = (($terc | ForEach-Object { $_.displayName }) | Select-Object -Unique) -join ', '
                Add-Item 'atencao' ('Antivírus extra instalado: ' + $nomes) 'Esses antivírus (muitos vêm de fábrica como teste) pesam bastante: verificam tudo que abre e ficam com vários serviços rodando. O Defender, que já vem no Windows, protege bem e é mais leve. Se você não paga por ele, vale desinstalar.' 'apps' 'Abrir Programas instalados'
            }
            if ($ativos.Count -ge 2) { Add-Item 'grave' 'Dois antivírus ligados ao mesmo tempo' 'Dois antivírus em tempo real brigam entre si e deixam o PC bem mais lento. Deixe só um.' 'apps' 'Abrir Programas instalados' }
            if ($avs.Count -eq 0 -or $ativos.Count -eq 0) { Add-Item 'atencao' 'Nenhum antivírus ativo' 'A proteção em tempo real está desligada. Ligue o Defender em Segurança do Windows.' 'defender' 'Abrir Segurança do Windows' }
        } catch {}

        # ---------- 8. Programas de fábrica e "otimizadores" que pesam ----------
        $S.Pct = 84; $S.Fase = 'Procurando programas que pesam...'
        $inst = @()
        foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
            try { $inst += @(Get-ItemProperty $k -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName } | ForEach-Object { [string]$_.DisplayName }) } catch {}
        }
        $pesados = @($inst | Where-Object { $_ -match 'WildTangent|Advanced SystemCare|Driver Booster|DriverEasy|Driver Easy|PC Cleaner|Reimage|Restoro|Glary|Wise Care|Avast Cleanup|AVG TuneUp|Norton Utilities|Segurazo|ByteFence|WebCompanion|Wave Browser|OneLaunch|Shift Browser' } | Select-Object -Unique)
        if ($pesados.Count) { Add-Item 'atencao' ('Programas que pesam ou atrapalham: ' + (($pesados | Select-Object -First 4) -join ', ')) 'Vêm de fábrica ou de instalações "de carona" e ficam rodando à toa. Otimizadores e "atualizadores de driver" de terceiros brigam com o Cloud Boost e com o Windows.' 'apps' 'Abrir Programas instalados' }

        # ---------- 9. Vídeo ----------
        $S.Pct = 88; $S.Fase = 'Conferindo o vídeo...'
        foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)) {
            if ([string]$g.Name -match 'Microsoft Basic Display') { Add-Item 'grave' 'O vídeo está sem driver' 'O Windows está usando o driver genérico: a tela fica lenta e jogos nem abrem. Instale o driver de vídeo em "Drivers".' 'drivers' 'Abrir Drivers' }
            if ($g.ConfigManagerErrorCode -and $g.ConfigManagerErrorCode -ne 0) { Add-Item 'grave' ('Problema no vídeo: ' + $g.Name) ('O Windows informa erro ' + $g.ConfigManagerErrorCode + ' neste dispositivo. Reinstale o driver.') 'drivers' 'Abrir Drivers' }
        }
        try {
            $ruins = @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop | Where-Object { $_.Name })
            if ($ruins.Count) { Add-Item 'atencao' ('{0} dispositivo(s) com problema de driver' -f $ruins.Count) ((($ruins | Select-Object -First 3 | ForEach-Object { $_.Name }) -join ', ') + '. Dispositivo com erro pode causar travadas.') 'drivers' 'Abrir Drivers' }
        } catch {}

        # ---------- 10. Erros registrados pelo Windows (últimos 14 dias) ----------
        $S.Pct = 93; $S.Fase = 'Lendo os erros do Windows...'
        $desde = (Get-Date).AddDays(-14)
        # Erros de disco: só conta os do disco do Windows. Leitor de cartão, pendrive e HD externo
        # também geram esses eventos e davam alarme falso. O evento 153 é só "tentou de novo e deu certo".
        try {
            $numSis = -1; try { $numSis = [int](Get-Partition -DriveLetter C -ErrorAction Stop).DiskNumber } catch {}
            $evd = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7, 51, 153; StartTime = $desde } -MaxEvents 500 -ErrorAction Stop)
            $doSis = @($evd | Where-Object { $numSis -lt 0 -or ([string]$_.Message -match ('Harddisk' + $numSis + '\\DR') -or [string]$_.Message -match ('PhysicalDrive' + $numSis + '\b') -or [string]$_.Message -match ('(Disk|Disco) ' + $numSis + '\b')) })
            $erros = @($doSis | Where-Object { $_.Id -ne 153 }).Count
            $tentativas = @($doSis | Where-Object { $_.Id -eq 153 }).Count
            $outros = $evd.Count - $doSis.Count
            if ($erros -ge 3) { Add-Item 'grave' ('{0} erros de leitura no disco do Windows em 2 semanas' -f $erros) 'O disco está falhando ao ler ou gravar. Isso causa travadas longas e pode virar perda de arquivos. Faça backup e rode o "Verificar disco" em Manutenção.' 'manut' 'Abrir Manutenção' }
            elseif ($tentativas -ge 30) { Add-Item 'atencao' ('O disco precisou repetir {0} leituras em 2 semanas' -f $tentativas) 'Ele conseguiu na segunda tentativa, então não perdeu nada, mas cada repetição é uma travadinha. Costuma ser economia de energia do SSD ou driver de armazenamento antigo; atualizar o driver em "Drivers" costuma resolver.' 'drivers' 'Abrir Drivers' }
            if ($outros -ge 20 -and $erros -lt 3) { $r.Info.DiscoExterno = $outros }
        } catch {}
        try {
            $whea = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $desde } -MaxEvents 200 -ErrorAction Stop)
            if ($whea.Count -ge 5) { Add-Item 'atencao' ('{0} avisos de hardware em 2 semanas' -f $whea.Count) 'O processador, a memória ou o barramento estão relatando erros corrigidos. Pouco é normal; muitos indicam peça com problema ou superaquecimento.' }
        } catch {}
        try {
            $quedas = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; ProviderName = 'Microsoft-Windows-Kernel-Power'; StartTime = $desde } -MaxEvents 50 -ErrorAction Stop)
            if ($quedas.Count -ge 2) { Add-Item 'atencao' ('O PC desligou sozinho {0} vezes em 2 semanas' -f $quedas.Count) 'Desligamentos sem aviso costumam ser calor, fonte/carregador ou travamento total.' }
        } catch {}
        try {
            $crash = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)
            $grupo = @($crash | ForEach-Object { ([string]$_.Properties[0].Value) } | Group-Object | Sort-Object Count -Descending | Select-Object -First 1)
            if ($grupo.Count -and $grupo[0].Count -ge 4) { Add-Item 'atencao' ('"' + $grupo[0].Name + '" fechou sozinho ' + $grupo[0].Count + ' vezes') 'Programa que trava toda hora pode estar desatualizado ou com instalação corrompida. Atualize ou reinstale.' }
        } catch {}

        # ---------- 10b. Coisas escondidas e quebradas (o que costuma derrubar o Explorer) ----------
        $S.Pct = 95; $S.Fase = 'Procurando itens escondidos e serviços quebrados...'
        # Load/Run da chave antiga do Windows: quase nenhum programa legítimo usa; vírus usam para se esconder
        foreach ($raiz in @('HKCU:', 'HKLM:')) {
            $ch = $raiz + '\Software\Microsoft\Windows NT\CurrentVersion\Windows'
            foreach ($nome in @('Load', 'Run')) {
                try {
                    $v = [string](Get-ItemProperty -LiteralPath $ch -Name $nome -ErrorAction Stop).$nome
                    if ($v.Trim()) { Add-Item 'grave' ('Programa escondido iniciando com o Windows: ' + $v.Trim()) ('Ele está na chave "' + $nome + '" do registro, um lugar antigo que quase nenhum programa legítimo usa e que não aparece na Inicialização. Pode causar erros no Explorer. Dá para desativar com "desfazer".') 'ocultoload' 'Desativar' ($ch + '|' + $nome) }
                } catch {}
            }
        }
        # Winlogon: o que o Windows abre ao entrar na conta (tem que ser o Explorer e o userinit)
        $wl = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        try {
            $wk = Get-ItemProperty -LiteralPath $wl -ErrorAction Stop
            $sh = ([string]$wk.Shell).Trim()
            if ($sh -and $sh -notmatch '^(explorer\.exe|C:\\Windows\\explorer\.exe)$') { Add-Item 'grave' ('A entrada do Windows abre outro programa junto: ' + $sh) 'O normal é só "explorer.exe". Programa extra aqui roda antes de tudo e pode travar a barra de tarefas e as pastas.' 'winlogon' 'Voltar ao normal' ($wl + '|Shell') }
            $ui = ([string]$wk.Userinit).Trim()
            if ($ui -and $ui -notmatch '^C:\\Windows\\system32\\userinit\.exe,?$') { Add-Item 'grave' ('A entrada do Windows foi alterada: ' + $ui) 'O normal é só o userinit.exe do Windows. Qualquer coisa a mais roda ao entrar na conta.' 'winlogon' 'Voltar ao normal' ($wl + '|Userinit') }
        } catch {}
        try {
            $shu = [string](Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon' -Name Shell -ErrorAction Stop).Shell
            if ($shu.Trim() -and $shu.Trim() -notmatch '^explorer\.exe$') { Add-Item 'grave' ('A sua conta abre outro programa no lugar do Explorer: ' + $shu.Trim()) 'Isso costuma deixar a área de trabalho e a barra de tarefas com erro.' 'winlogon' 'Voltar ao normal' ('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon|Shell') }
        } catch {}
        # Programas e tarefas que rodam de pasta temporária
        $temp = '\\AppData\\Local\\Temp\\|\\Windows\\Temp\\|\\Temp\\'
        foreach ($rk in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce')) {
            try {
                $it = Get-ItemProperty -LiteralPath $rk -ErrorAction Stop
                foreach ($pp in $it.PSObject.Properties) {
                    if ($pp.Name -like 'PS*') { continue }
                    if ([string]$pp.Value -match $temp) { Add-Item 'atencao' ('"' + $pp.Name + '" inicia com o Windows a partir de uma pasta temporária') ('Programa de verdade não roda de pasta temporária: costuma ser sobra de instalador ou algo indesejado. Caminho: ' + [string]$pp.Value) 'startup' 'Abrir a Inicialização' }
                }
            } catch {}
        }
        try {
            $tarefas = @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.State -ne 'Disabled' -and (@($_.Actions | ForEach-Object { [string]$_.Execute + ' ' + [string]$_.Arguments }) -join ' ') -match $temp })
            foreach ($tk in @($tarefas | Select-Object -First 3)) { Add-Item 'atencao' ('Tarefa agendada roda de pasta temporária: ' + $tk.TaskName) ('Fica em ' + $tk.TaskPath + '. Tarefa legítima não costuma rodar de pasta temporária. Confira no Agendador de Tarefas e desative se não reconhecer.') 'tarefas' 'Abrir o Agendador' }
        } catch {}
        # O Explorer travando e janelas de erro
        try {
            $exp = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = $desde } -MaxEvents 400 -ErrorAction Stop | Where-Object { [string]$_.Properties[0].Value -eq 'explorer.exe' })
            if ($exp.Count -ge 2) {
                $mods = @($exp | Where-Object { $_.Id -eq 1000 } | ForEach-Object { [string]$_.Properties[3].Value } | Where-Object { $_ } | Group-Object | Sort-Object Count -Descending | Select-Object -First 2 | ForEach-Object { $_.Name + ' (' + $_.Count + 'x)' })
                $txt = 'A barra de tarefas, o menu Iniciar e as pastas dependem dele.'
                if ($mods.Count) { $txt += ' Parte que falhou: ' + ($mods -join ', ') + '. Se não for um arquivo do Windows (como ntdll.dll ou windows.storage.dll), é de algum programa instalado que se encaixa no Explorer.' }
                Add-Item $(if ($exp.Count -ge 5) { 'grave' } else { 'atencao' }) ('O Explorer travou ou fechou ' + $exp.Count + ' vezes em 2 semanas') $txt 'relatorio' 'Gerar relatório'
            }
        } catch {}
        try {
            $pop = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Application Popup'; Id = 26; StartTime = $desde } -MaxEvents 100 -ErrorAction Stop)
            if ($pop.Count -ge 3) {
                $ex = ([string]$pop[0].Message -replace '\s+', ' '); if ($ex.Length -gt 140) { $ex = $ex.Substring(0, 140) + '...' }
                Add-Item 'atencao' ([string]$pop.Count + ' janelas de erro do Windows em 2 semanas') ('A mais recente: ' + $ex) 'relatorio' 'Gerar relatório'
            }
        } catch {}
        # Serviços quebrados: falham ao iniciar, caem sozinhos ou apontam para um programa que não existe mais
        try {
            $sc = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7000, 7009, 7023, 7031, 7034; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)
            $gs = @($sc | ForEach-Object { [string]$_.Properties[0].Value } | Where-Object { $_ } | Group-Object | Sort-Object Count -Descending | Where-Object { $_.Count -ge 3 } | Select-Object -First 3)
            if ($gs.Count) { Add-Item 'atencao' ('Serviço falhando sem parar: ' + (($gs | ForEach-Object { $_.Name + ' (' + $_.Count + 'x)' }) -join ', ')) 'Serviço que não consegue iniciar ou cai sozinho deixa o Windows tentando de novo e de novo. Costuma ser sobra de programa desinstalado ou driver com problema.' 'servicos' 'Abrir Serviços' }
        } catch {}
        try {
            $orf = @(Get-CimInstance Win32_Service -Filter "StartMode='Auto'" -ErrorAction Stop | Where-Object {
                $c = [string]$_.PathName
                if (-not $c -or $c -match 'svchost\.exe|\\system32\\|\\SysWOW64\\') { return $false }
                $arq = $(if ($c.StartsWith('"')) { $c.Split('"')[1] } else { ($c -split '\s+-|\s+/')[0].Trim() })
                $arq = [Environment]::ExpandEnvironmentVariables($arq)
                $arq -and -not (Test-Path -LiteralPath $arq)
            })
            if ($orf.Count) { Add-Item 'atencao' ('Serviço apontando para programa que não existe mais: ' + (($orf | Select-Object -First 3 | ForEach-Object { $_.DisplayName }) -join ', ')) 'Sobra de programa desinstalado: o Windows tenta abrir esse serviço a cada inicialização e falha.' 'servicos' 'Abrir Serviços' }
        } catch {}

        # ---------- 11. Visual e uso ----------
        $S.Pct = 97; $S.Fase = 'Finalizando...'
        $uptime = ((Get-Date) - $os.LastBootUpTime).TotalDays
        if ($uptime -ge 7) { Add-Item 'atencao' ('O PC não reinicia há {0:N0} dias' -f $uptime) 'O "Desligar" do Windows 11 não zera a memória (inicialização rápida). Reiniciar de verdade uma vez por semana resolve lentidões acumuladas.' }
        if (-not $a.VisualLeve) {
            $fraco = ($gbRam -lt 12) -or (@(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'NVIDIA|Radeon RX|Arc A' }).Count -eq 0)
            if ($fraco) { Add-Item 'dica' 'Dá para deixar o Windows mais leve' 'Transparência, sombras e animações gastam vídeo e processador. Nos PCs com vídeo integrado, o Visual leve deixa a resposta da tela bem mais imediata.' 'visual' 'Ligar o Visual leve' }
        }
        $S.Pct = 100
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:CoresNivel = @{
    grave   = @('#2E1A1D', '#F0616D', 0xEA39, 'Grave')
    atencao = @('#2B2410', '#F0B429', 0xE7BA, 'Atenção')
    dica    = @('#1B2836', '#5AA9F0', 0xE82F, 'Dica')
}

# Animação de raio-x: um feixe verde varre o computador de cima a baixo e um anel pulsa
function Set-AnimRaioX([bool]$Ligar) {
    $o = $script:UI
    $laser = $o.RxLaser; $an = $o.RxAnel
    if (-not ($laser.RenderTransform -is [Windows.Media.TranslateTransform]) -or $laser.RenderTransform.IsFrozen) { $laser.RenderTransform = New-Object Windows.Media.TranslateTransform }
    if (-not ($an.RenderTransform -is [Windows.Media.ScaleTransform]) -or $an.RenderTransform.IsFrozen) { $an.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1 }
    $op = [Windows.UIElement]::OpacityProperty
    if ($Ligar) {
        $o.RxNota.Visibility = 'Collapsed'
        $o.RxIcone.BeginAnimation($op, (New-Anim 0 1 300))
        $laser.Opacity = 1
        $mv = New-Anim 6 56 900; $mv.AutoReverse = $true; $mv.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $e = New-Object Windows.Media.Animation.SineEase; $e.EasingMode = 'EaseInOut'; $mv.EasingFunction = $e
        $laser.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $mv)
        $esc = New-Anim 1 1.35 1400; $esc.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $an.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $esc)
        $an.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $esc)
        $fo = New-Anim 0.8 0 1400; $fo.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $an.BeginAnimation($op, $fo)
    } else {
        $laser.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $null)
        $an.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $null)
        $an.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $null)
        $an.BeginAnimation($op, $null); $an.Opacity = 0
        $laser.Opacity = 0
        $o.RxIcone.BeginAnimation($op, $null); $o.RxIcone.Opacity = 0
        $o.RxNota.Visibility = 'Visible'
        $o.RxNota.BeginAnimation($op, (New-Anim 0 1 380))
    }
}

function Initialize-RaioX {
    $u = Get-Config 'raiox_ultimo' ''
    if ($u) { $script:UI.RxResumo.Text = "Último Raio-X: $u. Faça de novo para ver como está agora." }
}

$script:TimerRaioX = New-Object Windows.Threading.DispatcherTimer
$script:TimerRaioX.Interval = [TimeSpan]::FromMilliseconds(250)
$script:TimerRaioX.Add_Tick({
    $o = $script:UI
    $v = [double]$script:RxSync.Pct
    $a = New-Anim $o.RxBarra.Value $v 240
    $o.RxBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $a)
    $o.RxFase.Text = [string]$script:RxSync.Fase
})

function Start-RaioX {
    if ($script:RxRodando) { return }
    $script:RxRodando = $true
    $o = $script:UI
    $o.BtnRaioX.IsEnabled = $false; $o.BtnRaioX.Content = 'Examinando...'
    $o.RxTitulo.Text = 'Examinando o seu PC'
    $o.RxResumo.Text = 'Continue usando normalmente. Leva uns 30 segundos.'
    $o.RxNota.Text = ''
    Set-AnimRaioX $true
    $o.RxLista.Children.Clear()
    $o.RxBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, $null); $o.RxBarra.Value = 0
    $o.RxBarraLinha.Visibility = 'Visible'
    $script:RxSync.Pct = 0; $script:RxSync.Fase = 'Começando...'
    $script:TimerRaioX.Start()
    $nStart = 0; try { $nStart = @(Get-StartupItems | Where-Object { $_.Ativo }).Count } catch {}
    $vl = $false; try { $tw = $script:Tweaks | Where-Object { $_.Id -eq 'visual_leve' } | Select-Object -First 1; $vl = Test-TweakReal $tw } catch {}
    Start-Async -Work $script:WorkRaioX -Arg @{ Sync = $script:RxSync; Startup = $nStart; VisualLeve = $vl } -Done {
        param($r)
        $script:RxRodando = $false
        $script:TimerRaioX.Stop()
        Set-AnimRaioX $false
        $o = $script:UI
        $o.BtnRaioX.IsEnabled = $true; $o.BtnRaioX.Content = 'Fazer de novo'
        $o.RxBarraLinha.Visibility = 'Collapsed'
        if (-not $r) { $o.RxTitulo.Text = 'Não consegui terminar o Raio-X'; return }
        if ($r.Erro) { Write-ErroLog ('Raio-X: ' + $r.Erro) }
        Set-Config 'raiox_ultimo' (Get-Date).ToString('dd/MM/yyyy HH:mm')
        Render-RaioX $r
        Write-Historico 'Raio-X' ('{0} itens encontrados' -f @($r.Itens).Count)
    }
}
$script:UI.BtnRaioX.Add_Click({ Start-RaioX })

function Render-RaioX($r) {
    $script:UltimoRaioX = $r
    $o = $script:UI
    $itens = @($r.Itens)
    $ordem = @{ grave = 0; atencao = 1; dica = 2 }
    $itens = @($itens | Sort-Object { $ordem[$_.Nivel] })
    $graves = @($itens | Where-Object { $_.Nivel -eq 'grave' }).Count
    $aten = @($itens | Where-Object { $_.Nivel -eq 'atencao' }).Count
    $nota = [math]::Max(0, 100 - 18 * $graves - 7 * $aten)
    $o.RxNota.Text = [string]$nota
    if ($graves -gt 0) { $o.RxNota.Foreground = Brush '#F0616D'; $o.RxTitulo.Text = $(if ($graves -eq 1) { 'Achei 1 problema sério' } else { "Achei $graves problemas sérios" }) }
    elseif ($aten -gt 0) { $o.RxNota.Foreground = Brush '#F0B429'; $o.RxTitulo.Text = $(if ($aten -eq 1) { 'Seu PC está bem, com 1 ponto de atenção' } else { "Seu PC está bem, com $aten pontos de atenção" }) }
    else { $o.RxNota.Foreground = Brush '#3DD68C'; $o.RxTitulo.Text = 'Nada deixando o seu PC lento agora' }
    $info = $r.Info
    $partes = @()
    if ($null -ne $info.CpuTotal) { $partes += ('processador {0}%' -f $info.CpuTotal) }
    if ($null -ne $info.RamPct) { $partes += ('memória {0}%' -f $info.RamPct) }
    if ($null -ne $info.Temp) { $partes += ('{0} °C' -f $info.Temp) }
    if ($info.Boot) { $partes += ('boot de {0} s' -f $info.Boot) }
    if ($null -ne $info.Limite -and $info.Limite -gt 0) { $partes += ('{0}% da velocidade liberada' -f $info.Limite) }
    $o.RxResumo.Text = 'Durante a medição: ' + ($partes -join ' · ') + '.'
    $o.RxLista.Children.Clear()
    if ($itens.Count -eq 0) {
        $c = New-Card
        $c.Child = New-Tb 'Nenhum programa pesado, disco e memória com folga, temperatura normal e nenhum erro registrado pelo Windows. Se mesmo assim o PC parecer lento, faça o Raio-X na hora em que a lentidão aparecer.' 13 'Normal' '#8B93A1'
        [void]$o.RxLista.Children.Add($c)
        return
    }
    foreach ($it in $itens) {
        $cn = $script:CoresNivel[$it.Nivel]; if (-not $cn) { $cn = $script:CoresNivel['dica'] }
        $c = New-Card
        $g = New-Object Windows.Controls.Grid
        foreach ($w in @('Auto', '*', 'Auto')) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $w; $g.ColumnDefinitions.Add($cd) }
        $ic = New-Object Windows.Controls.Border; $ic.Width = 40; $ic.Height = 40; $ic.CornerRadius = '20'; $ic.Background = Brush $cn[0]; $ic.Margin = '0,0,16,0'; $ic.VerticalAlignment = 'Top'
        $t = New-Icone $cn[2] 17 $cn[1]; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; $ic.Child = $t
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $topo = New-Object Windows.Controls.WrapPanel
        $tt = New-Tb $it.Titulo 14 'SemiBold'; $tt.Margin = '0,0,10,0'
        [void]$topo.Children.Add($tt); [void]$topo.Children.Add((New-Selo $cn[3] $cn[0] $cn[1]))
        [void]$sp.Children.Add($topo)
        $tx = New-Tb $it.Texto 12.5 'Normal' '#8B93A1'; $tx.Margin = '0,4,0,0'
        [void]$sp.Children.Add($tx)
        [Windows.Controls.Grid]::SetColumn($sp, 1)
        [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
        if ($it.Acao) {
            $b = New-Btn $it.AcaoTxt ($it.Nivel -eq 'grave') @{ Acao = $it.Acao; Dado = $it.Dado } { Invoke-AcaoRaioX $this }
            $b.Margin = '16,0,0,0'; $b.VerticalAlignment = 'Center'
            [Windows.Controls.Grid]::SetColumn($b, 2); [void]$g.Children.Add($b)
        }
        $c.Child = $g
        [void]$o.RxLista.Children.Add($c)
    }
}

function Invoke-AcaoRaioX($Botao) {
    $t = $Botao.Tag
    $o = $script:UI
    switch ($t.Acao) {
        'startup'  { $o.NavStartup.IsChecked = $true }
        'prio'     { $o.NavPrio.IsChecked = $true }
        'limpeza'  { $o.NavLimpeza.IsChecked = $true }
        'manut'    { $o.NavManut.IsChecked = $true }
        'drivers'  { $o.NavDrivers.IsChecked = $true }
        'pc'       { $o.NavPC.IsChecked = $true }
        'painel'   { $o.NavPainel.IsChecked = $true }
        'resfriar' { $o.NavMonitor.IsChecked = $true }
        'ram'      { Start-LimparRam $true $false; $Botao.IsEnabled = $false; $Botao.Content = 'Memória liberada' }
        'apps'     { try { Start-Process 'ms-settings:appsfeatures' } catch {} }
        'defender' { try { Start-Process 'windowsdefender:' } catch {} }
        'ocultoload' { Disable-ItemOculto $Botao }
        'winlogon' { Repair-Winlogon $Botao }
        'servicos' { try { Start-Process 'services.msc' } catch {} }
        'tarefas'  { try { Start-Process 'taskschd.msc' } catch {} }
        'relatorio' { New-RelatorioDiagnostico }
        'visual'   {
            $tw = $script:Tweaks | Where-Object { $_.Id -eq 'visual_leve' } | Select-Object -First 1
            if ($tw) {
                try { Invoke-Tweak $tw; Show-Toast 'Visual leve ligado. Para voltar: Otimizações > Visual leve.'; $Botao.IsEnabled = $false; $Botao.Content = 'Ligado' } catch { Avisar ('Não deu para ligar: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
            }
        }
    }
}
Add-Etapa '07n_raiox'

# ================================================================
#  JOGO NÃO ABRE / FALTA ARQUIVO
#  Lê no registro do Windows quais DLLs os jogos e programas não acharam
#  (aviso "arquivo não encontrado", travamentos em módulos do sistema) e
#  confere se as peças mais pedidas existem. Corrige instalando SÓ os
#  pacotes oficiais da Microsoft (e o OpenAL), pelo winget.
#  Arquivo que faltar do PRÓPRIO jogo não se baixa de qualquer lugar:
#  isso é com o "Verificar integridade" da Steam/Epic.
# ================================================================
$script:PacotesJogo = [ordered]@{
    'vc2015x64' = @{ Id = 'Microsoft.VCRedist.2015+.x64'; Nome = 'Visual C++ 2015-2022 (64 bits)' }
    'vc2015x86' = @{ Id = 'Microsoft.VCRedist.2015+.x86'; Nome = 'Visual C++ 2015-2022 (32 bits)' }
    'vc2013x64' = @{ Id = 'Microsoft.VCRedist.2013.x64'; Nome = 'Visual C++ 2013 (64 bits)' }
    'vc2013x86' = @{ Id = 'Microsoft.VCRedist.2013.x86'; Nome = 'Visual C++ 2013 (32 bits)' }
    'vc2012x64' = @{ Id = 'Microsoft.VCRedist.2012.x64'; Nome = 'Visual C++ 2012 (64 bits)' }
    'vc2012x86' = @{ Id = 'Microsoft.VCRedist.2012.x86'; Nome = 'Visual C++ 2012 (32 bits)' }
    'vc2010x64' = @{ Id = 'Microsoft.VCRedist.2010.x64'; Nome = 'Visual C++ 2010 (64 bits)' }
    'vc2010x86' = @{ Id = 'Microsoft.VCRedist.2010.x86'; Nome = 'Visual C++ 2010 (32 bits)' }
    'vc2008x64' = @{ Id = 'Microsoft.VCRedist.2008.x64'; Nome = 'Visual C++ 2008 (64 bits)' }
    'vc2008x86' = @{ Id = 'Microsoft.VCRedist.2008.x86'; Nome = 'Visual C++ 2008 (32 bits)' }
    'vc2005x64' = @{ Id = 'Microsoft.VCRedist.2005.x64'; Nome = 'Visual C++ 2005 (64 bits)' }
    'vc2005x86' = @{ Id = 'Microsoft.VCRedist.2005.x86'; Nome = 'Visual C++ 2005 (32 bits)' }
    'directx'   = @{ Id = 'Microsoft.DirectX'; Nome = 'DirectX (pacote dos jogos antigos)' }
    'xna'       = @{ Id = 'Microsoft.XNARedist'; Nome = 'XNA Framework 4.0' }
    'dotnet'    = @{ Id = 'Microsoft.DotNet.DesktopRuntime.8'; Nome = '.NET 8 (programas e launchers)' }
    'openal'    = @{ Id = 'OpenAL.OpenAL'; Nome = 'OpenAL (som de jogos)' }
}

$script:WorkJogoScan = {
    param($a)
    $r = @{ Faltando = New-Object System.Collections.ArrayList; Pacotes = @{}; Erro = $null }
    function Get-Pacote([string]$dll, [bool]$x86) {
        $d = $dll.ToLower(); $s = $(if ($x86) { 'x86' } else { 'x64' })
        if ($d -match '^(vcruntime140|vcruntime140_1|msvcp140|msvcp140_1|msvcp140_2|concrt140|vccorlib140|vcomp140)\.dll$') { return 'vc2015' + $s }
        if ($d -match '^(msvcr120|msvcp120|vcomp120)\.dll$') { return 'vc2013' + $s }
        if ($d -match '^(msvcr110|msvcp110|vcomp110)\.dll$') { return 'vc2012' + $s }
        if ($d -match '^(msvcr100|msvcp100|vcomp100)\.dll$') { return 'vc2010' + $s }
        if ($d -match '^(msvcr90|msvcp90)\.dll$') { return 'vc2008' + $s }
        if ($d -match '^(msvcr80|msvcp80)\.dll$') { return 'vc2005' + $s }
        if ($d -match '^(d3dx9_\d+|d3dx10(_\d+)?|d3dx11_\d+|xinput1_[123]|xinput9_1_0|xaudio2_[0-7]|x3daudio1_\d|xactengine\d_\d|d3dcompiler_(3\d|4[0-3])|xapofx1_\d)\.dll$') { return 'directx' }
        if ($d -match '^openal32\.dll$') { return 'openal' }
        if ($d -match '^(mscoree|hostfxr|hostpolicy|coreclr)\.dll$') { return 'dotnet' }
        if ($d -match '^microsoft\.xna') { return 'xna' }
        return $null
    }
    function Add-Falta([string]$dll, [string]$quem, [bool]$x86, [bool]$Conferido = $false) {
        $p = Get-Pacote $dll $x86
        foreach ($f in $r.Faltando) { if ($f.Dll -eq $dll.ToLower() -and $f.Quem -eq $quem) { return } }
        [void]$r.Faltando.Add(@{ Dll = $dll.ToLower(); Quem = $quem; Pacote = $p; Conferido = $Conferido })
        if ($p) { $r.Pacotes[$p] = $true; if ($p -like 'vc*x64') { $r.Pacotes[($p -replace 'x64$', 'x86')] = $true } }
    }
    try {
        $desde = (Get-Date).AddDays(-60)
        # 1. Aviso do Windows "O arquivo X.dll não foi encontrado" (Application Popup)
        try {
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Application Popup'; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)) {
                $m = [string]$e.Message
                $exe = ''; $me = [regex]::Match($m, '([\w\-\. ]+\.exe)'); if ($me.Success) { $exe = $me.Groups[1].Value.Trim() }
                foreach ($mm in [regex]::Matches($m, '([\w\-\.]+\.dll)')) { Add-Falta $mm.Groups[1].Value $exe $false }
            }
        } catch {}
        # 2. Programas que travaram dentro de uma peça do sistema (Application Error 1000)
        try {
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $desde } -MaxEvents 400 -ErrorAction Stop)) {
                $exe = [string]$e.Properties[0].Value; $mod = [string]$e.Properties[3].Value
                if ($mod -and (Get-Pacote $mod $false)) { Add-Falta $mod $exe $false }
            }
        } catch {}
        # 3. Visual C++ antigo faltando (SideBySide) e .NET
        try {
            $sxs = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'SideBySide'; StartTime = $desde } -MaxEvents 100 -ErrorAction Stop)
            foreach ($e in $sxs) { if ([string]$e.Message -match 'VC90') { Add-Falta 'msvcr90.dll' 'SideBySide' $false } elseif ([string]$e.Message -match 'VC80') { Add-Falta 'msvcr80.dll' 'SideBySide' $false } }
        } catch {}
        try {
            $net = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime'; Id = 1026; StartTime = $desde } -MaxEvents 50 -ErrorAction Stop)
            if ($net.Count -ge 2) { $r.Pacotes['dotnet'] = $true }
        } catch {}
        # 4. As peças mais pedidas existem no Windows?
        $s64 = Join-Path $env:WINDIR 'System32'; $s32 = Join-Path $env:WINDIR 'SysWOW64'
        foreach ($d in @('vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp140.dll', 'msvcr120.dll', 'msvcr110.dll', 'msvcr100.dll', 'd3dx9_43.dll', 'xinput1_3.dll', 'd3dcompiler_43.dll', 'xactengine3_7.dll')) {
            if (-not (Test-Path (Join-Path $s64 $d))) { Add-Falta $d '64 bits' $false $true }
            if ($d -ne 'vcruntime140_1.dll' -and (Test-Path $s32) -and -not (Test-Path (Join-Path $s32 $d))) { Add-Falta $d '32 bits' $true $true }
        }
    } catch { $r.Erro = $_.Exception.Message }
    $r.Lista = @($r.Pacotes.Keys)
    return $r
}

function Start-JogoScan {
    $o = $script:UI
    $o.BtnJogoReparo.IsEnabled = $false; $o.BtnJogoReparo.Content = 'Procurando...'
    $o.JogoReparoLista.Children.Clear()
    Start-Async -Work $script:WorkJogoScan -Done {
        param($r)
        $o = $script:UI
        $o.BtnJogoReparo.IsEnabled = $true
        $p = $o.JogoReparoLista
        $p.Children.Clear()
        if (-not $r) { $o.BtnJogoReparo.Content = 'Procurar e corrigir'; return }
        if ($r.Erro) { Write-ErroLog ('Reparo de jogos: ' + $r.Erro) }
        $script:JogoPacotes = @($r.Lista | Where-Object { $script:PacotesJogo.Contains($_) })
        $faltas = @($r.Faltando)
        if ($faltas.Count -eq 0) {
            [void]$p.Children.Add((New-Tb 'Não achei nenhum arquivo do Windows faltando nem jogo travando por causa disso nos últimos 60 dias.' 13 'SemiBold' '#3DD68C'))
            $t = New-Tb 'Se um jogo continua sem abrir, dá para instalar o pacote completo (Visual C++ de todas as versões + DirectX) mesmo assim: é oficial e não atrapalha nada. Se o erro for de um arquivo do próprio jogo, use "Verificar integridade dos arquivos" na Steam ou "Verificar" na Epic.' 12.5 'Normal' '#8B93A1'
            $t.Margin = '0,4,0,0'; [void]$p.Children.Add($t)
            $script:JogoPacotes = @('vc2015x64', 'vc2015x86', 'vc2013x64', 'vc2013x86', 'vc2012x64', 'vc2012x86', 'vc2010x64', 'vc2010x86', 'directx')
            $o.BtnJogoReparo.Content = 'Instalar o pacote completo'
            $script:JogoModo = 'instalar'
            return
        }
        $pedidos = @($faltas | Where-Object { -not $_.Conferido })
        if ($pedidos.Count) { $tit = ('Achei {0} arquivo(s) que programas pediram e o Windows não tinha:' -f $pedidos.Count); $cor = '#F0B429' }
        else { $tit = 'Nenhum jogo reclamou de arquivo faltando, mas faltam peças que muitos jogos pedem:'; $cor = '#5AA9F0' }
        $t = New-Tb $tit 13 'SemiBold' $cor; [void]$p.Children.Add($t)
        foreach ($f in (@($pedidos) + @($faltas | Where-Object { $_.Conferido }) | Select-Object -First 8)) {
            $txt = '•  ' + $f.Dll
            if ($f.Conferido) { $txt += ' (' + $f.Quem + ') não está instalado' } elseif ($f.Quem) { $txt += '  —  pedido por ' + $f.Quem }
            if ($f.Pacote) { $txt += '  →  ' + $script:PacotesJogo[$f.Pacote].Nome } else { $txt += '  →  arquivo do próprio jogo (use "Verificar integridade" na Steam/Epic)' }
            $l = New-Tb $txt 12.5 'Normal' '#ECEEF2'; $l.Margin = '0,3,0,0'; [void]$p.Children.Add($l)
        }
        if ($faltas.Count -gt 8) { [void]$p.Children.Add((New-Tb ('e mais {0}.' -f ($faltas.Count - 8)) 12 'Normal' '#8B93A1')) }
        if ($script:JogoPacotes.Count) { $o.BtnJogoReparo.Content = ('Instalar {0} pacote(s) oficial(is)' -f $script:JogoPacotes.Count); $script:JogoModo = 'instalar' }
        else { $o.BtnJogoReparo.Content = 'Procurar de novo' }
    }
}

function Start-JogoReparo {
    if (-not $script:Winget) { Avisar 'O winget não foi encontrado. Instale o "Instalador de Aplicativo" pela Microsoft Store e tente de novo.' 'Falta o winget' 'aviso'; return }
    $lista = @($script:JogoPacotes)
    if (-not $lista.Count) { return }
    $n = $lista.Count; $i = 0
    $cmd = New-Object System.Text.StringBuilder
    foreach ($k in $lista) {
        $i++
        $pk = $script:PacotesJogo[$k]
        [void]$cmd.AppendLine(("Write-Output '[{0}/{1}] Instalando {2}'" -f $i, $n, ($pk.Nome -replace "'", "''")))
        [void]$cmd.AppendLine(("& '{0}' install --id '{1}' -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1" -f $script:Winget, $pk.Id))
    }
    $ok = Start-Tarefa 'Corrigindo arquivos dos jogos' $cmd.ToString() {
        $script:JogoModo = ''
        $script:UI.BtnJogoReparo.IsEnabled = $true
        $script:UI.BtnJogoReparo.Content = 'Procurar de novo'
        $script:UI.JogoReparoLista.Children.Clear()
        [void]$script:UI.JogoReparoLista.Children.Add((New-Tb 'Pronto! Pacotes oficiais instalados. Abra o jogo de novo; se pedir, reinicie o PC antes.' 13 'SemiBold' '#3DD68C'))
    }
    if ($ok -ne $false) { $script:UI.BtnJogoReparo.IsEnabled = $false; $script:UI.BtnJogoReparo.Content = 'Instalando...' }
}

$script:UI.BtnJogoReparo.Add_Click({
    if ($script:JogoModo -eq 'instalar') { Start-JogoReparo } else { Start-JogoScan }
})
Add-Etapa '07o_jogoreparo'

# ================================================================
#  PERGUNTE À CLOUD IA (conversa de verdade)
#  Usa a API do Claude (Anthropic). Antes de cada conversa, monta um
#  "retrato" técnico do PC (o mesmo do Relatório do PC + o último Raio-X)
#  e manda junto, para a resposta falar do computador da pessoa.
#  A chave fica protegida pelo Windows (DPAPI), só nesta conta.
# ================================================================
$script:IaHist = New-Object System.Collections.ArrayList
$script:IaContexto = ''
$script:IaModelo = 'claude-sonnet-5-5'

function Get-ChaveIA {
    $c = Get-Config 'ia_chave' ''
    if (-not $c) { return '' }
    try {
        $ss = ConvertTo-SecureString $c -ErrorAction Stop
        $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($ss)
        try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
    } catch { return '' }
}
function Set-ChaveIA([string]$Chave) {
    if (-not $Chave) { Set-Config 'ia_chave' ''; return }
    $ss = ConvertTo-SecureString $Chave -AsPlainText -Force
    Set-Config 'ia_chave' (ConvertFrom-SecureString $ss)
}

$script:IaSistema = @'
Você é a Cloud IA, a assistente do Cloud Boost, um otimizador do Windows brasileiro.
Fale português do Brasil, de um jeito simples e direto, como um amigo que entende muito de computador.
Você recebe abaixo um retrato técnico do PC da pessoa (peças, Windows, temperatura, o que está ligado, último Raio-X e erros). Use esses dados de verdade nas respostas: cite o modelo, a quantidade de RAM, a placa de vídeo, o que o Raio-X achou. Nunca invente peças ou números que não estão no retrato; se faltar um dado, diga que não sabe.
Regras:
- Seja honesta. Se uma peça não dá para trocar (processador e vídeo soldados em notebook), diga. Se um jogo não vai rodar bem, diga e explique o motivo.
- Para upgrades, diga o que trocar primeiro, por quê, e uma faixa de preço aproximada no Brasil, avisando que preço muda.
- Quando o Cloud Boost resolver a questão, indique a tela exata: Raio-X do PC, Otimizações, Inicialização, Limpeza, Manutenção, Drivers, Jogos, Monitor em tempo real, Prioridade de programas, Meu PC.
- Nada perigoso: não sugira desligar o antivírus sem colocar outro, nem mexer na BIOS sem explicar o risco, nem baixar programa de site duvidoso.
- Respostas curtas: no máximo uns 8 parágrafos curtos ou uma lista. Sem tabelas. Pode usar listas com hífen.
'@

$script:WorkIaContexto = {
    param($a)
    # Reaproveita o relatório completo, sem enviar para lugar nenhum
    $sb = [scriptblock]::Create($a.WorkRel)
    $r = & $sb $a.Rel
    return $r.Texto
}

$script:WorkIaPergunta = {
    param($a)
    $r = @{ Texto = ''; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $corpo = @{
            model      = $a.Modelo
            max_tokens = 1200
            system     = $a.Sistema
            messages   = @($a.Msgs)
        } | ConvertTo-Json -Depth 6
        $req = [Net.HttpWebRequest]::Create('https://api.anthropic.com/v1/messages')
        $req.Method = 'POST'; $req.ContentType = 'application/json'; $req.Timeout = 90000
        $req.Headers.Add('x-api-key', $a.Chave)
        $req.Headers.Add('anthropic-version', '2023-06-01')
        $bytes = [Text.Encoding]::UTF8.GetBytes($corpo)
        $st = $req.GetRequestStream(); $st.Write($bytes, 0, $bytes.Length); $st.Close()
        try { $resp = $req.GetResponse() } catch [Net.WebException] {
            $resp = $_.Exception.Response
            if (-not $resp) { throw 'sem conexão com a internet' }
            $sr = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8); $txt = $sr.ReadToEnd(); $sr.Close()
            $cod = [int]$resp.StatusCode
            $msg = ''; try { $msg = ($txt | ConvertFrom-Json).error.message } catch {}
            if ($cod -eq 401) { throw 'a chave não foi aceita. Confira se copiou inteira' }
            if ($cod -eq 429) { throw 'muitas perguntas seguidas. Espere um minutinho' }
            if ($cod -eq 400 -and $msg -match 'credit') { throw 'a conta da Anthropic está sem crédito' }
            if ($cod -ge 500) { throw 'o serviço de IA está fora do ar agora. Tente daqui a pouco' }
            throw ("erro {0}: {1}" -f $cod, $msg)
        }
        $sr = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8); $txt = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        $j = $txt | ConvertFrom-Json
        $partes = @($j.content | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text })
        $r.Texto = ($partes -join "`n").Trim()
    } catch { $r.Erro = [string]$_.Exception.Message; if (-not $r.Erro) { $r.Erro = [string]$_ } }
    return $r
}

# ---------- Desenho da conversa ----------
function Convert-TextoIA([string]$t) {
    # Tira marcações de markdown que ficariam feias como texto
    $t = $t -replace '\*\*(.+?)\*\*', '$1' -replace '(?m)^#{1,6}\s*', '' -replace '`', ''
    $t = $t -replace '(?m)^\s*[\*\-]\s+', '•  '
    return $t.Trim()
}
function Add-BalaoIA([string]$Quem, [string]$Texto) {
    $o = $script:UI
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = '14'; $b.Padding = '16,12'; $b.Margin = '0,0,0,12'; $b.MaxWidth = 720
    $tb = New-Tb $Texto 13.5 'Normal' '#ECEEF2'
    $tb.LineHeight = 21
    if ($Quem -eq 'eu') {
        $b.HorizontalAlignment = 'Right'; $b.Background = Brush '#20242B'
        $b.Child = $tb
    } else {
        $b.HorizontalAlignment = 'Left'; $b.Background = Brush '#1E1B14'; $b.BorderBrush = Brush '#4A4232'; $b.BorderThickness = '1'
        $sp = New-Object Windows.Controls.StackPanel
        $rot = New-Tb 'Assistente' 11 'SemiBold' '#E5B256'; $rot.Margin = '0,0,0,4'
        [void]$sp.Children.Add($rot); [void]$sp.Children.Add($tb)
        $b.Child = $sp
    }
    $b.Opacity = 0
    [void]$o.IaConversa.Children.Add($b)
    $b.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 260))
    $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
    return $tb
}

$script:IaSugestoesTxt = @(
    'Quais peças eu deveria trocar primeiro?',
    'Por que meu PC está lento?',
    'Que jogos rodam bem no meu PC?',
    'Como deixar o Ableton sem estalos?',
    'Meu PC está esquentando muito?'
)
function Initialize-IA {
    $o = $script:UI
    $tem = [bool](Get-ChaveIA)
    if ($tem) { $o.IaChaveCard.Visibility = 'Collapsed' } else { $o.IaChaveCard.Visibility = 'Visible' }
    if ($o.IaSugestoes.Children.Count -eq 0) {
        foreach ($s in $script:IaSugestoesTxt) {
            $b = New-Btn $s $false $s { Send-PerguntaIA ([string]$this.Tag) }
            $b.Margin = '0,0,8,8'
            [void]$o.IaSugestoes.Children.Add($b)
        }
    }
    if ($o.IaConversa.Children.Count -eq 0) {
        [void](Add-BalaoIA 'ia' 'Oi! Eu conheço o seu PC por dentro. Pergunte o que quiser: o que trocar, por que está lento, se um jogo roda, como deixar o áudio sem estalos...')
    }
    if ($tem -and -not $script:IaContexto -and -not $script:IaLendo) { Start-ContextoIA }
}
function Start-ContextoIA {
    $script:IaLendo = $true
    $script:UI.TxtIaStatus.Text = 'Lendo o seu PC...'
    $rel = @{ Versao = $script:Versao; Id = (Get-IdPc); Admin = (Test-Admin); DataDir = $script:DataDir; Blocos = (Get-BlocosRelatorio); Url = ''; Evento = '' }
    Start-Async -Work $script:WorkIaContexto -Arg @{ WorkRel = $script:WorkRelatorio.ToString(); Rel = $rel } -Done {
        param($t)
        $script:IaLendo = $false
        $script:IaContexto = [string]$t
        $script:UI.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.'
        if ($script:IaPendente -eq '§') { $script:IaPendente = $null; Invoke-EnvioIA }
    }
}
function Get-ContextoRaioX {
    $r = $script:UltimoRaioX
    if (-not $r) { return 'Raio-X: ainda não foi feito nesta sessão.' }
    $l = @('ÚLTIMO RAIO-X:')
    foreach ($it in @($r.Itens)) { $l += ('- [' + $it.Nivel + '] ' + $it.Titulo + ': ' + $it.Texto) }
    if (@($r.Itens).Count -eq 0) { $l += '- nada encontrado' }
    return ($l -join "`n")
}

function Send-PerguntaIA([string]$Texto) {
    $o = $script:UI
    $Texto = ([string]$Texto).Trim()
    if (-not $Texto -or $script:IaPensando) { return }
    $chave = Get-ChaveIA
    if (-not $chave) { $o.IaChaveCard.Visibility = 'Visible'; Show-Toast 'Cole a chave da IA para começar a conversar.' 'aviso'; return }
    $o.TxtIaPergunta.Text = ''
    [void](Add-BalaoIA 'eu' $Texto)
    [void]$script:IaHist.Add(@{ role = 'user'; content = $Texto })
    if (-not $script:IaContexto) {
        $script:IaPendente = '§'  # marcador: já está no histórico, só falta enviar
        if (-not $script:IaLendo) { Start-ContextoIA }
        $script:IaPensando = $false
        $o.TxtIaStatus.Text = 'Lendo o seu PC antes de responder...'
        return
    }
    Invoke-EnvioIA
}
function Invoke-EnvioIA {
    $o = $script:UI
    $chave = Get-ChaveIA
    $script:IaPensando = $true
    $o.BtnIaEnviar.IsEnabled = $false; $o.BtnIaEnviar.Content = 'Pensando...'
    $o.TxtIaStatus.Text = 'A Cloud IA está pensando...'
    $script:IaBalaoPensando = Add-BalaoIA 'ia' '...'
    $sis = $script:IaSistema + "`n`nRETRATO DO PC (gerado agora pelo Cloud Boost):`n" + $script:IaContexto + "`n`n" + (Get-ContextoRaioX)
    $msgs = @($script:IaHist | Select-Object -Last 14)
    while ($msgs.Count -and $msgs[0].role -ne 'user') { $msgs = @($msgs | Select-Object -Skip 1) }
    Start-Async -Work $script:WorkIaPergunta -Arg @{ Chave = $chave; Modelo = $script:IaModelo; Sistema = $sis; Msgs = $msgs } -Done {
        param($r)
        $o = $script:UI
        $script:IaPensando = $false
        $o.BtnIaEnviar.IsEnabled = $true; $o.BtnIaEnviar.Content = 'Perguntar'
        $balao = $script:IaBalaoPensando
        if (-not $r -or $r.Erro) {
            $e = 'não consegui responder'; if ($r -and $r.Erro) { $e = $r.Erro }
            $balao.Text = 'Não consegui responder agora: ' + $e + '.'
            $balao.Foreground = Brush '#F0B429'
            $o.TxtIaStatus.Text = ''
            # Tira a pergunta do histórico para não ficar sem resposta
            if ($script:IaHist.Count -and $script:IaHist[$script:IaHist.Count - 1].role -eq 'user') { $script:IaHist.RemoveAt($script:IaHist.Count - 1) }
            if ($r -and $r.Erro -match 'chave') { $o.IaChaveCard.Visibility = 'Visible' }
            return
        }
        [void]$script:IaHist.Add(@{ role = 'assistant'; content = $r.Texto })
        $balao.Text = Convert-TextoIA $r.Texto
        $o.TxtIaStatus.Text = 'As respostas usam os dados deste PC. A IA pode errar: confira antes de comprar peças.'
        $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
    }
}

$script:IaPendente = $null

$script:UI.BtnIaEnviar.Add_Click({ Send-PerguntaIA $script:UI.TxtIaPergunta.Text })
$script:UI.TxtIaPergunta.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq 'Return' -and -not ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Shift)) { $e.Handled = $true; Send-PerguntaIA $script:UI.TxtIaPergunta.Text }
})
$script:UI.TxtIaPergunta.Add_TextChanged({ if ($this.Text) { $script:UI.IaDica.Visibility = 'Collapsed' } else { $script:UI.IaDica.Visibility = 'Visible' } })
$script:UI.BtnIaLimpar.Add_Click({
    $script:IaHist.Clear(); $script:UI.IaConversa.Children.Clear()
    [void](Add-BalaoIA 'ia' 'Conversa nova. O que você quer saber do seu PC?')
})
$script:UI.BtnIaSite.Add_Click({ try { Start-Process 'https://console.anthropic.com/settings/keys' } catch {} })
$script:UI.BtnIaChave.Add_Click({
    $k = ([string]$script:UI.TxtIaChave.Password).Trim()
    if ($k -notmatch '^sk-ant-') { Avisar 'Essa não parece uma chave da Anthropic. Ela começa com "sk-ant-".' 'Chave inválida' 'aviso'; return }
    Set-ChaveIA $k
    $script:UI.TxtIaChave.Password = ''
    $script:UI.IaChaveCard.Visibility = 'Collapsed'
    Show-Toast 'Cloud IA ligada. Pode perguntar!'
    if (-not $script:IaContexto -and -not $script:IaLendo) { Start-ContextoIA }
})
Add-Etapa '07p_iachat'

# ================================================================
#  ASSISTENTE CLOUD (nativo, sem internet e sem custo)
#  Responde com os dados reais deste PC: peças, último Raio-X, temperatura,
#  disco, testes de internet e o que está ligado. Cada resposta traz botões
#  que levam para a página certa ou abrem a busca da peça compatível.
#  Substitui a conversa pela API paga (07p_iachat), que fica desligada.
# ================================================================
$script:IaSugestoesTxt = @('O que eu deveria trocar primeiro?', 'Por que meu PC está lento?', 'Como tirar o input lag nos jogos?', 'Como deixar o Ableton sem estalos?', 'Meu PC está esquentando?', 'Minha internet está boa?')

function Open-Pagina([string]$Nav) { try { $script:UI[$Nav].IsChecked = $true } catch {} }
function Open-Busca([string]$Texto) { try { Start-Process ('https://www.google.com/search?q=' + [Uri]::EscapeDataString($Texto)) } catch {} }

function Get-RespostaAssistente([string]$Pergunta) {
    $q = ' ' + (Get-SemAcento $Pergunta) + ' '
    $pc = $null; if ($script:UltimoPC) { $pc = $script:UltimoPC.Assist }
    $r = @{ Texto = ''; Acoes = @() }
    $tem = { param($lista) foreach ($p in $lista) { if ($q -match $p) { return $true } }; return $false }

    if (& $tem @('troc', 'upgrade', 'comprar', 'compra', 'peca', '\bram\b', 'memoria', '\bssd\b', 'melhorar o pc', 'melhorar meu')) {
        if (-not $pc) { $r.Texto = 'Ainda estou lendo as peças do seu PC. Pergunte de novo em alguns segundos.'; return $r }
        $l = @('Pelo que eu li do seu ' + $pc.Modelo + ':')
        foreach ($u in @($script:UltimoPC.Upgrade)) {
            $sinal = switch ($u.S) { 'sim' { 'Dá' } 'talvez' { 'Talvez' } default { 'Não dá' } }
            $l += ('•  ' + $u.T + ' (' + $sinal + '): ' + $u.D)
        }
        $prio = ''
        if ($pc.RamGB -lt 16) { $prio = 'O que mais faz diferença para você é a memória: com ' + $pc.RamGB + ' GB, o Windows já usa boa parte. 16 GB é o mínimo confortável hoje.' }
        elseif ($pc.DiscoInfo -notmatch 'SSD') { $prio = 'O que mais faz diferença é trocar o HD por um SSD: o PC liga e abre programas várias vezes mais rápido.' }
        else { $prio = 'Com ' + $pc.RamGB + ' GB e SSD, o seu PC já está bem servido. Upgrade só vale se faltar espaço ou se você usar projetos muito pesados.' }
        $l += ''; $l += $prio
        $r.Texto = $l -join "`n"
        if ($pc.RamTipo) {
            $busca = 'memória ' + $pc.RamTipo + ' ' + $pc.RamFormato + ' ' + $pc.RamMhz + 'MHz 16GB'
            $r.Acoes += @{ T = 'Buscar memória compatível'; A = [scriptblock]::Create("Open-Busca '$busca'") }
        }
        if ($pc.DiscoInfo -match 'NVMe') { $r.Acoes += @{ T = 'Buscar SSD NVMe compatível'; A = { Open-Busca 'SSD NVMe M.2 2280 1TB' } } }
        $r.Acoes += @{ T = 'Ver as peças do PC'; A = { Open-Pagina 'NavPC' } }
        return $r
    }
    if (& $tem @('.dll', ' dll', 'falta arquivo', 'faltando arquivo', 'arquivo faltando', 'visual c', 'directx', 'vcruntime', 'msvcp')) {
        $r.Texto = 'Quando um jogo ou programa diz que falta um arquivo .dll, quase sempre é um pacote da Microsoft (Visual C++, DirectX ou .NET). No Reparo do Windows você digita o nome do arquivo e o Cloud Boost instala o pacote certo, direto da Microsoft. Não baixe DLL avulsa de site: é um jeito comum de pegar vírus.'
        $r.Acoes += @{ T = 'Abrir o Reparo do Windows'; A = { Open-Pagina 'NavReparo' } }
        return $r
    }
    if (& $tem @('lento', 'lerdo', 'travand', 'trava', 'devagar', 'demora', 'pesado')) {
        $rx = $script:UltimoRaioX
        if ($rx -and @($rx.Itens).Count) {
            $l = @('O último Raio-X achou isto, do mais grave para o menos grave:')
            foreach ($it in @($rx.Itens | Select-Object -First 4)) { $l += ('•  ' + $it.Titulo + ': ' + $it.Texto) }
            $l += ''; $l += 'Os itens com botão no Raio-X dá para corrigir com um clique.'
            $r.Texto = $l -join "`n"
        } elseif ($rx) { $r.Texto = 'O último Raio-X não achou nada deixando o PC lento. Se a lentidão é num programa específico, me diga qual.' }
        else { $r.Texto = 'Para eu saber de verdade, preciso medir: o Raio-X olha o PC por uns 30 segundos, com os seus programas abertos, e mostra o que está pesando.' }
        $r.Acoes += @{ T = 'Abrir o Raio-X'; A = { Open-Pagina 'NavRaioX' } }
        $r.Acoes += @{ T = 'Ver as otimizações'; A = { Open-Pagina 'NavTweaks' } }
        return $r
    }
    if (& $tem @('input', '\blag\b', 'jogo', 'jogar', '\bfps\b', 'game', 'gamer', 'atraso')) {
        $l = @('Para jogar com menos atraso:')
        $l += '•  Use o modo Gamer: deixa o jogo em primeiro plano e segura o que roda por trás.'
        $l += '•  Em Otimizações, o filtro "Gamer e input lag" junta os ajustes de mouse, teclado e prioridade. Ligue os que eu recomendo.'
        $l += '•  Na tela: taxa de atualização no máximo e V-Sync desligado no jogo fazem mais diferença que qualquer ajuste do Windows.'
        $l += '•  Na internet: cabo em vez de Wi-Fi. O teste de perda de pacotes em Rede e ping mostra se a sua conexão aguenta.'
        if ($pc -and $pc.Gpu -match 'Intel|UHD|Iris|Radeon\(TM\) Graphics|Vega') { $l += ''; $l += ('Sobre o seu vídeo: ' + $pc.Gpu + ' é integrado. Jogos leves e competitivos rodam bem em configurações baixas e médias; lançamentos pesados vão sofrer.') }
        $r.Texto = $l -join "`n"
        $r.Acoes += @{ T = 'Ajustes de input lag'; A = { Open-Pagina 'NavTweaks'; $script:UI.TwFiltroGamer.IsChecked = $true; Update-FiltroTweaks } }
        $r.Acoes += @{ T = 'Ir para Jogos'; A = { Open-Pagina 'NavJogos' } }
        return $r
    }
    if (& $tem @('ableton', 'kontakt', 'audio', 'estalo', 'musica', 'daw', 'latencia de audio', 'som')) {
        $l = @('Para áudio sem estalos (Ableton, Kontakt):')
        $l += '•  Use o modo Desempenho na tomada: o processador não fica baixando a velocidade no meio da música.'
        $l += '•  Ligue "Windows Update não troca drivers": ele não troca o driver da sua interface de áudio sozinho.'
        $l += '•  No Ableton, use o driver ASIO da interface e buffer de 128 a 256 amostras para tocar ao vivo.'
        $l += '•  Desligue o Wi-Fi e o Bluetooth durante a gravação, se der: são os que mais causam picos de latência em notebook.'
        $r.Texto = $l -join "`n"
        $r.Acoes += @{ T = 'Ligar o modo Desempenho'; A = { Set-Modo 'desempenho' } }
        $r.Acoes += @{ T = 'Ver as otimizações'; A = { Open-Pagina 'NavTweaks' } }
        return $r
    }
    if (& $tem @('esquent', 'quente', 'temperatura', 'calor', 'ventoinha', 'cooler')) {
        $t = $script:Sync.Temp
        if ($t) {
            $nivel = 'normal'; if ($t -ge 90) { $nivel = 'alta demais: o processador já começa a se segurar para não esquentar' } elseif ($t -ge 75) { $nivel = 'alta, mas dentro do que um notebook aguenta sob carga' }
            $r.Texto = ('Agora o processador está a ' + $t + ' °C, o que é ' + $nivel + '.' + "`n`n" + '•  Use o notebook numa superfície dura (cama e almofada tampam a entrada de ar).' + "`n" + '•  O modo Economia segura o processador e baixa a temperatura.' + "`n" + '•  Se passar de 90 °C com frequência, vale uma limpeza interna e troca da pasta térmica.')
        } else { $r.Texto = 'Este PC não informa a temperatura ao Windows, então não consigo medir daqui. Se a ventoinha vive no máximo, use o modo Economia e evite usar o notebook sobre a cama.' }
        $r.Acoes += @{ T = 'Abrir o Monitor'; A = { Open-Pagina 'NavMonitor' } }
        return $r
    }
    if (& $tem @('internet', '\bping\b', 'wi-fi', 'wifi', '\brede\b', 'conexao', 'velocidade da net', '\bnet\b')) {
        $r.Texto = 'Para saber se a sua internet está boa, dois testes: o Teste de velocidade mede download, upload e ping; o teste de Perda de pacotes, em Rede e ping, mede se a conexão aguenta um jogo online sem travar e mostra onde está o problema (seu roteador, o provedor ou mais longe).'
        $r.Acoes += @{ T = 'Teste de velocidade'; A = { Open-Pagina 'NavVelocidade' } }
        $r.Acoes += @{ T = 'Perda de pacotes'; A = { Open-Pagina 'NavRede' } }
        return $r
    }
    if (& $tem @('espaco', 'disco cheio', 'limpar', 'limpeza', 'armazenamento', 'lixo')) {
        $txt = ''
        try { $c = Get-PSDrive C -ErrorAction Stop; $txt = ('O disco C: tem {0:N0} GB livres de {1:N0} GB. ' -f ($c.Free / 1GB), (($c.Used + $c.Free) / 1GB)) } catch {}
        $r.Texto = $txt + 'A Limpeza mostra quanto cada item ocupa antes de apagar e pula o que está em uso. Para arquivos grandes seus (vídeos, projetos), o melhor é mover para um HD externo ou para a nuvem.'
        $r.Acoes += @{ T = 'Abrir a Limpeza'; A = { Open-Pagina 'NavLimpeza' } }
        return $r
    }
    if (& $tem @('bateria', 'carga', 'tomada')) {
        $r.Texto = 'Para a bateria render mais: modo Economia (segura o processador e baixa um pouco o brilho), menos programas abrindo com o Windows e o Wi-Fi e o Bluetooth desligados quando não estiver usando.'
        $r.Acoes += @{ T = 'Ver a inicialização'; A = { Open-Pagina 'NavStartup' } }
        return $r
    }
    if (& $tem @('driver')) {
        $r.Texto = 'A página Drivers confere os drivers principais, mostra se algum dispositivo está com problema e instala as atualizações oficiais pelo Windows Update, com ponto de restauração antes.'
        $r.Acoes += @{ T = 'Abrir Drivers'; A = { Open-Pagina 'NavDrivers' } }
        return $r
    }
    if (& $tem @('update', 'atualizac', 'atualizar o windows')) {
        $r.Texto = 'Em Otimizações > Sistema e atualizações você escolhe: Windows Update sem reiniciar sozinho, sem trocar drivers, ou com as atualizações automáticas desligadas (aí elas só entram quando você mandar, e eu aviso depois de 30 dias).'
        $r.Acoes += @{ T = 'Abrir as otimizações'; A = { Open-Pagina 'NavTweaks'; $script:UI.TwBusca.Text = 'update' } }
        return $r
    }
    if (& $tem @('meu pc', 'computador', 'configurac', 'especificac', 'pecas', 'hardware', 'processador', 'placa de video')) {
        if (-not $pc) { $r.Texto = 'Ainda estou lendo as peças do seu PC. Pergunte de novo em alguns segundos.'; return $r }
        $r.Texto = ('O seu PC: ' + $pc.Modelo + "`n•  Processador: " + $pc.Cpu + "`n•  Memória: " + $pc.RamGB + ' GB ' + $pc.RamTipo + ' a ' + $pc.RamMhz + ' MHz (' + $pc.Pentes + ' pente(s))' + "`n•  Vídeo: " + $pc.Gpu + "`n•  Disco: " + $pc.Disco + ' (' + $pc.DiscoInfo + ')')
        $r.Acoes += @{ T = 'Ver tudo em Meu PC'; A = { Open-Pagina 'NavPC' } }
        return $r
    }
    $r.Texto = 'Isso eu ainda não sei responder. Eu entendo de: peças e upgrade, lentidão, jogos e input lag, áudio (Ableton e Kontakt), temperatura, internet, espaço em disco, bateria, drivers e Windows Update. Tente perguntar sobre um desses.'
    return $r
}

function Add-AcoesAssistente($Acoes) {
    if (-not @($Acoes).Count) { return }
    $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,14'
    foreach ($a in $Acoes) {
        $b = New-Btn $a.T $false $null $a.A
        $b.Margin = '0,0,8,0'
        [void]$wp.Children.Add($b)
    }
    [void]$script:UI.IaConversa.Children.Add($wp)
}

# Substitui as funções da conversa paga: tudo roda aqui dentro, na hora
function Initialize-IA {
    $o = $script:UI
    $o.IaChaveCard.Visibility = 'Collapsed'
    if ($o.IaSugestoes.Children.Count -eq 0) {
        foreach ($s in $script:IaSugestoesTxt) {
            $b = New-Btn $s $false $s { Send-PerguntaIA ([string]$this.Tag) }
            $b.Margin = '0,0,8,8'
            [void]$o.IaSugestoes.Children.Add($b)
        }
    }
    if ($o.IaConversa.Children.Count -eq 0) {
        [void](Add-BalaoIA 'ia' 'Oi! Sou o assistente do Cloud Boost. Eu leio as peças, os testes e o Raio-X deste PC e respondo com base nisso, sem internet e sem custo. Pergunte o que trocar, por que está lento, como jogar sem lag...')
    }
    if (-not $script:UltimoPC -and -not $script:AssistLendo) {
        $script:AssistLendo = $true
        $o.TxtIaStatus.Text = 'Lendo as peças do seu PC...'
        Start-Async -Work $script:WorkPC -Done { param($r); $script:AssistLendo = $false; if ($r) { $script:UltimoPC = $r }; $script:UI.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.' }
    } elseif ($script:UltimoPC) { $o.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.' }
}
function Send-PerguntaIA([string]$Texto) {
    $o = $script:UI
    $Texto = ([string]$Texto).Trim()
    if (-not $Texto) { return }
    $o.TxtIaPergunta.Text = ''
    [void](Add-BalaoIA 'eu' $Texto)
    $resp = $null
    try { $resp = Get-RespostaAssistente $Texto } catch { $resp = @{ Texto = 'Tive um problema para responder isso: ' + $_.Exception.Message; Acoes = @() }; Write-ErroLog ('Assistente: ' + $_.Exception.Message) }
    [void](Add-BalaoIA 'ia' $resp.Texto)
    Add-AcoesAssistente $resp.Acoes
    $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
}
Add-Etapa '07pb_assistente'

# ================================================================
#  MODELO 3D DO PC (Meu PC)
#  Notebook ou PC de mesa montado com caixas 3D (Viewport3D do WPF, na
#  placa de vídeo). A tela do modelo é uma imagem pronta (desenhada uma
#  vez só). Gira devagar só com a página aberta; arrastar gira à mão.
# ================================================================
$script:Giro3D = $null
$script:Modelo3DTipo = ''

function New-Material3D([string]$Cor, [double]$Brilho = 0) {
    $g = New-Object Windows.Media.Media3D.MaterialGroup
    $g.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial (New-Pincel ([Windows.Media.ColorConverter]::ConvertFromString($Cor)))))
    if ($Brilho -gt 0) {
        $sp = New-Object Windows.Media.Media3D.SpecularMaterial ((New-Pincel ([Windows.Media.Color]::FromArgb([byte](255 * $Brilho), 255, 255, 255)))), 45
        $g.Children.Add($sp)
    }
    $g.Freeze()
    return $g
}
function New-Caixa3D([double]$cx, [double]$cy, [double]$cz, [double]$w, [double]$h, [double]$d, $Mat) {
    $m = New-Object Windows.Media.Media3D.MeshGeometry3D
    $x0 = $cx - $w / 2; $x1 = $cx + $w / 2; $y0 = $cy - $h / 2; $y1 = $cy + $h / 2; $z0 = $cz - $d / 2; $z1 = $cz + $d / 2
    $faces = @(
        @(@($x0, $y0, $z1), @($x1, $y0, $z1), @($x1, $y1, $z1), @($x0, $y1, $z1)),
        @(@($x1, $y0, $z0), @($x0, $y0, $z0), @($x0, $y1, $z0), @($x1, $y1, $z0)),
        @(@($x0, $y0, $z0), @($x0, $y0, $z1), @($x0, $y1, $z1), @($x0, $y1, $z0)),
        @(@($x1, $y0, $z1), @($x1, $y0, $z0), @($x1, $y1, $z0), @($x1, $y1, $z1)),
        @(@($x0, $y1, $z1), @($x1, $y1, $z1), @($x1, $y1, $z0), @($x0, $y1, $z0)),
        @(@($x0, $y0, $z0), @($x1, $y0, $z0), @($x1, $y0, $z1), @($x0, $y0, $z1))
    )
    $uv = @(@(0, 1), @(1, 1), @(1, 0), @(0, 0))
    $i = 0
    foreach ($f in $faces) {
        for ($k = 0; $k -lt 4; $k++) {
            $m.Positions.Add((New-Object Windows.Media.Media3D.Point3D $f[$k][0], $f[$k][1], $f[$k][2]))
            $m.TextureCoordinates.Add((New-Object Windows.Point $uv[$k][0], $uv[$k][1]))
        }
        foreach ($n in @(0, 1, 2, 0, 2, 3)) { $m.TriangleIndices.Add($i + $n) }
        $i += 4
    }
    $m.Freeze()
    $gm = New-Object Windows.Media.Media3D.GeometryModel3D $m, $Mat
    $gm.BackMaterial = $Mat
    return $gm
}

# Tela do modelo: desenhada uma vez numa imagem (barato para a placa de vídeo)
function New-ImagemTela3D {
    $g = New-Object Windows.Controls.Grid
    $g.Width = 640; $g.Height = 400
    $lg = New-Object Windows.Media.LinearGradientBrush
    $lg.StartPoint = '0,0'; $lg.EndPoint = '1,1'
    $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ((Get-CorWpf '#1B2836')), 0))
    $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ((Get-CorWpf '#0B0C0F')), 1))
    $g.Background = $lg
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; $sp.HorizontalAlignment = 'Center'
    $logo = New-Object Windows.Controls.Border; $logo.Width = 150; $logo.Height = 150; $logo.CornerRadius = '34'
    $logo.Background = $script:OuroBrush.Clone()
    $m = New-Object Windows.Controls.TextBlock; $m.Text = 'M'; $m.FontSize = 104; $m.FontWeight = 'Bold'; $m.Foreground = Brush '#17140E'
    $m.HorizontalAlignment = 'Center'; $m.VerticalAlignment = 'Center'
    $logo.Child = $m
    $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Cloud Boost'; $t.FontSize = 40; $t.FontWeight = 'SemiBold'; $t.Foreground = Brush '#ECEEF2'
    $t.HorizontalAlignment = 'Center'; $t.Margin = '0,22,0,0'
    [void]$sp.Children.Add($logo); [void]$sp.Children.Add($t)
    [void]$g.Children.Add($sp)
    $g.Measure((New-Object Windows.Size 640, 400)); $g.Arrange((New-Object Windows.Rect 0, 0, 640, 400)); $g.UpdateLayout()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 640, 400, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($g); $bmp.Freeze()
    $ib = New-Object Windows.Media.ImageBrush $bmp; $ib.Freeze()
    $mg = New-Object Windows.Media.Media3D.MaterialGroup
    $mg.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial $ib))
    $mg.Children.Add((New-Object Windows.Media.Media3D.EmissiveMaterial $ib))
    $mg.Freeze()
    return $mg
}

function New-Notebook3D {
    $grp = New-Object Windows.Media.Media3D.Model3DGroup
    $corpo = New-Material3D '#4A505B' 0.45
    $escuro = New-Material3D '#14161A' 0.08
    $tecla = New-Material3D '#262A31' 0.2
    $tela = New-ImagemTela3D
    # Base, área do teclado com teclas, touchpad
    $grp.Children.Add((New-Caixa3D 0 0 0 3.4 0.16 2.3 $corpo))
    $grp.Children.Add((New-Caixa3D 0 0.085 -0.38 3.0 0.012 1.05 $escuro))
    for ($l = 0; $l -lt 4; $l++) {
        for ($c = 0; $c -lt 12; $c++) {
            $grp.Children.Add((New-Caixa3D (-1.32 + $c * 0.24) 0.1 (-0.78 + $l * 0.25) 0.2 0.025 0.2 $tecla))
        }
    }
    $grp.Children.Add((New-Caixa3D 0 0.085 0.6 1.15 0.012 0.66 $escuro))
    # Tampa aberta (gira na dobradiça de trás)
    $tampa = New-Object Windows.Media.Media3D.Model3DGroup
    $tampa.Children.Add((New-Caixa3D 0 1.08 0 3.4 2.16 0.08 $corpo))
    $tampa.Children.Add((New-Caixa3D 0 1.1 0.045 3.22 1.98 0.01 $escuro))
    $tampa.Children.Add((New-Caixa3D 0 1.12 0.052 3.06 1.82 0.006 $tela))
    $tg = New-Object Windows.Media.Media3D.Transform3DGroup
    $tg.Children.Add((New-Object Windows.Media.Media3D.RotateTransform3D (New-Object Windows.Media.Media3D.AxisAngleRotation3D (New-Object Windows.Media.Media3D.Vector3D 1, 0, 0), -14)))
    $tg.Children.Add((New-Object Windows.Media.Media3D.TranslateTransform3D 0, 0.08, -1.13))
    $tampa.Transform = $tg
    $grp.Children.Add($tampa)
    $grp.Transform = New-Object Windows.Media.Media3D.TranslateTransform3D 0, -0.7, 0.3
    return $grp
}
function New-Desktop3D {
    $grp = New-Object Windows.Media.Media3D.Model3DGroup
    $corpo = New-Material3D '#2A2E36' 0.35
    $escuro = New-Material3D '#16191E' 0.1
    $luz = New-Object Windows.Media.Media3D.MaterialGroup
    $luz.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial (Brush '#5AA9F0')))
    $luz.Children.Add((New-Object Windows.Media.Media3D.EmissiveMaterial (Brush '#5AA9F0')))
    $tela = New-ImagemTela3D
    # Monitor no pé
    $grp.Children.Add((New-Caixa3D -0.55 1.25 0 3.2 1.9 0.1 $corpo))
    $grp.Children.Add((New-Caixa3D -0.55 1.27 0.056 3.0 1.72 0.008 $tela))
    $grp.Children.Add((New-Caixa3D -0.55 0.12 -0.1 0.22 0.42 0.12 $corpo))
    $grp.Children.Add((New-Caixa3D -0.55 -0.12 -0.05 1.1 0.06 0.7 $corpo))
    # Gabinete com faixa de luz
    $grp.Children.Add((New-Caixa3D 1.75 0.62 -0.3 0.95 2.0 2.0 $corpo))
    $grp.Children.Add((New-Caixa3D 1.75 0.62 0.705 0.8 1.8 0.01 $escuro))
    $grp.Children.Add((New-Caixa3D 1.75 1.4 0.712 0.6 0.04 0.01 $luz))
    $grp.Transform = New-Object Windows.Media.Media3D.TranslateTransform3D -0.3, -0.75, 0
    return $grp
}

function New-Cena3D([bool]$Notebook) {
    $vp = New-Object Windows.Controls.Viewport3D
    $vp.ClipToBounds = $true
    $vp.IsHitTestVisible = $false
    $cam = New-Object Windows.Media.Media3D.PerspectiveCamera
    $cam.Position = New-Object Windows.Media.Media3D.Point3D 0, 2.9, 10.2
    $cam.LookDirection = New-Object Windows.Media.Media3D.Vector3D 0, -0.27, -1
    $cam.FieldOfView = 34
    $vp.Camera = $cam
    $luzes = New-Object Windows.Media.Media3D.Model3DGroup
    # Luz de estúdio: ambiente baixa, luz principal quente de cima, preenchimento frio e contraluz
    $luzes.Children.Add((New-Object Windows.Media.Media3D.AmbientLight ([Windows.Media.Color]::FromRgb(52, 56, 64))))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(235, 232, 225)), (New-Object Windows.Media.Media3D.Vector3D -0.45, -1, -0.55)))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(70, 96, 140)), (New-Object Windows.Media.Media3D.Vector3D 0.9, -0.25, 0.4)))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(60, 64, 74)), (New-Object Windows.Media.Media3D.Vector3D 0, 0.3, 1)))
    $mvL = New-Object Windows.Media.Media3D.ModelVisual3D; $mvL.Content = $luzes
    $vp.Children.Add($mvL)
    if ($Notebook) { $modelo = New-Notebook3D } else { $modelo = New-Desktop3D }
    $rot = New-Object Windows.Media.Media3D.AxisAngleRotation3D (New-Object Windows.Media.Media3D.Vector3D 0, 1, 0), -28
    $mv = New-Object Windows.Media.Media3D.ModelVisual3D
    $mv.Content = $modelo
    $mv.Transform = New-Object Windows.Media.Media3D.RotateTransform3D $rot
    $vp.Children.Add($mv)
    $script:Giro3D = $rot
    return $vp
}

function Update-Pc3D($r) {
    $o = $script:UI
    $sis = $r.Pecas | Where-Object { $_.Tipo -eq 'sistema' } | Select-Object -First 1
    $cpu = $r.Pecas | Where-Object { $_.Tipo -eq 'cpu' } | Select-Object -First 1
    $ram = $r.Pecas | Where-Object { $_.Tipo -eq 'ram' } | Select-Object -First 1
    $gpu = $r.Pecas | Where-Object { $_.Tipo -eq 'gpu' } | Select-Object -First 1
    if ($sis) { $o.Pc3DNome.Text = $sis.L1 }
    $l = @()
    if ($cpu) { $l += $cpu.L1 }
    if ($ram -and $gpu) { $l += ($ram.L1 + ' de RAM · ' + $gpu.L1) }
    if ($sis) { $l += $sis.L2 }
    $o.Pc3DSub.Text = ($l -join "`n")
    $note = $true; if ($sis -and $sis.L2 -notmatch 'Notebook') { $note = $false }
    $tipo = $(if ($note) { 'note' } else { 'mesa' })
    if ($script:Modelo3DTipo -ne $tipo -or -not $o.Pc3DHost.Child) {
        $script:Modelo3DTipo = $tipo
        $o.Pc3DHost.Child = New-Cena3D $note
    }
    Set-Giro3D ($script:PaginaAtual -eq 'PagPC')
}

# Giro lento contínuo, só com a página aberta
function Set-Giro3D([bool]$Ligar) {
    $rot = $script:Giro3D
    if (-not $rot) { return }
    $p = [Windows.Media.Media3D.AxisAngleRotation3D]::AngleProperty
    $atual = $rot.Angle
    $rot.BeginAnimation($p, $null); $rot.Angle = $atual
    if ($Ligar -and -not $script:Arrastando3D) {
        $a = New-Object Windows.Media.Animation.DoubleAnimation $atual, ($atual + 360), (New-Object Windows.Duration ([TimeSpan]::FromSeconds(28)))
        $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, 30)
        $rot.BeginAnimation($p, $a)
    }
}

# Arrastar para girar; volta a girar sozinho 2,5 s depois de soltar
$script:TimerVolta3D = New-Object Windows.Threading.DispatcherTimer
$script:TimerVolta3D.Interval = [TimeSpan]::FromMilliseconds(2500)
$script:TimerVolta3D.Add_Tick({ $this.Stop(); Set-Giro3D ($script:PaginaAtual -eq 'PagPC') })
$script:UI.Pc3DHost.Add_MouseLeftButtonDown({
    param($s, $e)
    $script:Arrastando3D = $true
    $script:X3D = $e.GetPosition($s).X
    $script:TimerVolta3D.Stop()
    Set-Giro3D $false
    [void]$s.CaptureMouse()
})
$script:UI.Pc3DHost.Add_MouseMove({
    param($s, $e)
    if (-not $script:Arrastando3D -or -not $script:Giro3D) { return }
    $x = $e.GetPosition($s).X
    $script:Giro3D.Angle += ($x - $script:X3D) * 0.6
    $script:X3D = $x
})
$script:UI.Pc3DHost.Add_MouseLeftButtonUp({
    param($s, $e)
    $script:Arrastando3D = $false
    $s.ReleaseMouseCapture()
    $script:TimerVolta3D.Start()
})
Add-Etapa '07q_3d'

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
Add-Etapa '07s_adaptativo'

# ================================================================
#  BENCHMARK (testes reais de processador, memória e disco)
#  O código de medição é C#, compilado só na primeira vez que o teste roda
#  (se o Windows recusar, só o benchmark fica indisponível; o app segue).
#  - Processador: SHA-256 em 1 MB, em MB/s, num núcleo e em todos ao mesmo tempo.
#  - Memória: cópia de 256 MB, em GB/s.
#  - Disco: arquivo de 512 MB no disco do Windows, SEM o cache do Windows
#    (gravação e leitura sequenciais em MB/s e leitura aleatória de 4 KB em IOPS).
#  Cada teste guarda as condições: modo, tomada/bateria, temperatura, pontuação.
#  Comparação sempre contra a referência; variação de até 5% é ruído normal.
# ================================================================
$script:CodigoBench = @'
using System;
using System.Runtime.InteropServices;
namespace Misa {
  // Testes de desempenho de verdade (sem números inventados): processador, memória e disco
  public static class Bench {
    static double HashPorSeg(int ms) {
      var sha = System.Security.Cryptography.SHA256.Create();
      byte[] b = new byte[1 << 20]; new Random(7).NextBytes(b);
      sha.ComputeHash(b);
      var sw = System.Diagnostics.Stopwatch.StartNew(); long n = 0;
      while (sw.ElapsedMilliseconds < ms) { sha.ComputeHash(b); n++; }
      return n / sw.Elapsed.TotalSeconds; // MB/s de SHA-256
    }
    public static double CpuUm(int ms) { return HashPorSeg(ms); }
    public static double CpuTodos(int ms) {
      int t = Environment.ProcessorCount; double[] r = new double[t];
      var th = new System.Threading.Thread[t];
      for (int i = 0; i < t; i++) { int k = i; th[k] = new System.Threading.Thread(() => { r[k] = HashPorSeg(ms); }); th[k].Start(); }
      double soma = 0; for (int i = 0; i < t; i++) { th[i].Join(); soma += r[i]; }
      return soma;
    }
    // Cópia de memória: GB/s (lê + grava conta uma vez, como os testes "copy")
    public static double Ram(int mb, int ms) {
      byte[] a = new byte[mb << 20], b = new byte[mb << 20];
      Buffer.BlockCopy(a, 0, b, 0, a.Length);
      // 3 rodadas, vale a melhor: um programa acordando no meio não derruba o resultado
      double melhor = 0;
      for (int r = 0; r < 3; r++) {
        var sw = System.Diagnostics.Stopwatch.StartNew(); long bytes = 0;
        while (sw.ElapsedMilliseconds < ms / 3) { Buffer.BlockCopy(a, 0, b, 0, a.Length); bytes += a.Length; }
        double v = bytes / sw.Elapsed.TotalSeconds / 1e9; if (v > melhor) melhor = v;
      }
      return melhor;
    }
    // Disco sem o cache do Windows (FILE_FLAG_NO_BUFFERING + buffer alinhado em 4 KB)
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateFile(string n, uint acc, uint share, IntPtr sec, uint disp, uint flags, IntPtr tpl);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool ReadFile(IntPtr h, IntPtr buf, uint n, out uint lidos, IntPtr ov);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteFile(IntPtr h, IntPtr buf, uint n, out uint esc, IntPtr ov);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetFilePointerEx(IntPtr h, long dist, IntPtr novo, uint modo);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool FlushFileBuffers(IntPtr h);
    const uint LER = 0x80000000, GRAVAR = 0x40000000, SEM_CACHE = 0x20000000, DIRETO = 0x80000000;
    // Devolve { gravação MB/s, leitura MB/s, leitura aleatória 4K IOPS }
    public static double[] Disco(string arquivo, int mb, int msAleatorio) {
      double[] r = new double[3];
      uint bloco = 4u << 20;
      // Memória comum do .NET, alinhada à mão em 4 KB (exigência da leitura sem cache)
      IntPtr bruto = Marshal.AllocHGlobal((int)bloco + 4096);
      IntPtr buf = new IntPtr((bruto.ToInt64() + 4095) & ~4095L);
      try {
        byte[] lixo = new byte[bloco]; new Random(3).NextBytes(lixo); Marshal.Copy(lixo, 0, buf, (int)bloco);
        int blocos = Math.Max(1, (mb << 20) / (int)bloco);
        IntPtr h = CreateFile(arquivo, GRAVAR, 0, IntPtr.Zero, 2, SEM_CACHE | DIRETO, IntPtr.Zero);
        if (h == new IntPtr(-1)) throw new Exception("não consegui criar o arquivo de teste (" + Marshal.GetLastWin32Error() + ")");
        var sw = System.Diagnostics.Stopwatch.StartNew(); uint x;
        for (int i = 0; i < blocos; i++) { if (!WriteFile(h, buf, bloco, out x, IntPtr.Zero)) { CloseHandle(h); throw new Exception("falha ao gravar (" + Marshal.GetLastWin32Error() + ")"); } }
        FlushFileBuffers(h); r[0] = (double)blocos * 4 / sw.Elapsed.TotalSeconds; CloseHandle(h);
        h = CreateFile(arquivo, LER, 1, IntPtr.Zero, 3, SEM_CACHE, IntPtr.Zero);
        if (h == new IntPtr(-1)) throw new Exception("não consegui abrir o arquivo de teste");
        sw.Restart();
        for (int i = 0; i < blocos; i++) { if (!ReadFile(h, buf, bloco, out x, IntPtr.Zero) || x == 0) break; }
        r[1] = (double)blocos * 4 / sw.Elapsed.TotalSeconds;
        var rnd = new Random(11); long setores = ((long)blocos * bloco) / 4096; long ops = 0;
        sw.Restart();
        while (sw.ElapsedMilliseconds < msAleatorio) {
          long pos = (long)(rnd.NextDouble() * setores) * 4096;
          SetFilePointerEx(h, pos, IntPtr.Zero, 0);
          if (!ReadFile(h, buf, 4096, out x, IntPtr.Zero)) break; ops++;
        }
        r[2] = ops / sw.Elapsed.TotalSeconds;
        CloseHandle(h);
      } finally {
        Marshal.FreeHGlobal(bruto);
        try { System.IO.File.Delete(arquivo); } catch { }
      }
      return r;
    }
  }
}
'@
$script:BenchAppAberto = Get-Date
$script:ArqBench = Join-Path $script:DataDir 'benchmark.jsonl'
$script:BenchSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

function Initialize-BenchTipo {
    if ('Misa.Bench' -as [type]) { return $true }
    try { Add-Type -TypeDefinition $script:CodigoBench -ErrorAction Stop; return $true }
    catch { $script:BenchErro = $_.Exception.Message; Write-ErroLog ('Benchmark (compilar): ' + $_.Exception.Message); return $false }
}

$script:WorkBench = {
    param($a)
    $S = $a.Sync
    $r = @{ Erro = $null }
    try {
        if ($a.Cpu) {
            $S.Fase = 'Processador: um núcleo...'; $S.Pct = 5
            $r.Cpu1 = [math]::Round([Misa.Bench]::CpuUm(4000), 1)
            $S.Fase = 'Processador: todos os núcleos...'; $S.Pct = 25
            $r.CpuN = [math]::Round([Misa.Bench]::CpuTodos(5000), 1)
        }
        if ($a.Ram) {
            $S.Fase = 'Memória...'; $S.Pct = 50
            $r.Ram = [math]::Round([Misa.Bench]::Ram(256, 4500), 2)
            [GC]::Collect()
        }
        if ($a.Disco) {
            $S.Fase = 'Disco: gravando e lendo 512 MB...'; $S.Pct = 62
            $livre = (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':')) -ErrorAction SilentlyContinue).Free
            if ($livre -and $livre -lt 2GB) { throw 'menos de 2 GB livres no disco do Windows; libere espaço para testar o disco' }
            $arq = Join-Path $env:TEMP ('misa_bench_' + [guid]::NewGuid().ToString('N').Substring(0, 6) + '.tmp')
            $d = [Misa.Bench]::Disco($arq, 512, 4000)
            $r.DiscoGrava = [math]::Round($d[0]); $r.DiscoLe = [math]::Round($d[1]); $r.Iops = [math]::Round($d[2])
        }
        $S.Pct = 100; $S.Fase = 'Pronto'
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:ItensBench = @(
    @{ K = 'Cpu1'; T = 'Processador · 1 núcleo'; U = 'MB/s'; Ic = 0xE950; Dica = 'Rapidez de um núcleo: abrir programas, jogos que usam poucos núcleos, plugins de áudio.' }
    @{ K = 'CpuN'; T = 'Processador · todos'; U = 'MB/s'; Ic = 0xE950; Dica = 'Todos os núcleos juntos: renderizar, exportar, compactar, muitas faixas na DAW.' }
    @{ K = 'Ram'; T = 'Memória'; U = 'GB/s'; Ic = 0xE964; Dica = 'Velocidade da RAM. Dual channel e frequência mudam muito este número.' }
    @{ K = 'DiscoLe'; T = 'Disco · leitura'; U = 'MB/s'; Ic = 0xEDA2; Dica = 'Leitura sequencial sem cache: abrir arquivos grandes, carregar jogos.' }
    @{ K = 'DiscoGrava'; T = 'Disco · gravação'; U = 'MB/s'; Ic = 0xEDA2; Dica = 'Gravação sequencial sem cache: copiar, salvar e exportar arquivos grandes.' }
    @{ K = 'Iops'; T = 'Disco · aleatório 4K'; U = 'IOPS'; Ic = 0xEDA2; Dica = 'Leituras pequenas espalhadas: é o que deixa o Windows "esperto" no dia a dia.' }
)

function Get-BenchHist {
    if (-not (Test-Path $script:ArqBench)) { return @() }
    $l = @(); foreach ($x in @(Get-Content -LiteralPath $script:ArqBench -Encoding UTF8 -ErrorAction SilentlyContinue)) { if ($x) { try { $l += ($x | ConvertFrom-Json) } catch {} } }
    return $l
}
# Referência: a escolhida pelo usuário ou o primeiro teste que mediu aquele item
function Get-BenchRef([string]$K, $Hist) {
    $id = Get-Config 'bench_ref' ''
    if ($id) { $x = $Hist | Where-Object { $_.id -eq $id } | Select-Object -First 1; if ($x -and $null -ne $x.$K) { return $x } }
    return ($Hist | Where-Object { $null -ne $_.$K } | Select-Object -First 1)
}

function Start-Bench([bool]$Cpu, [bool]$Ram, [bool]$Disco) {
    $o = $script:UI
    if ($script:BenchRodando) { return }
    if (-not (Initialize-BenchTipo)) { Avisar ('O teste não pôde ser preparado neste PC: ' + $script:BenchErro) 'Benchmark indisponível' 'aviso'; return }
    if (-not (Enter-Operacao 'Benchmark')) { return }
    $script:BenchRodando = $true
    foreach ($b in @($o.BtnBenchTudo, $o.BtnBenchCpu, $o.BtnBenchRam, $o.BtnBenchDisco)) { $b.IsEnabled = $false }
    $o.BenchTitulo.Text = 'Testando... não mexa no PC até terminar'
    $o.BenchSub.Text = 'Abrir programas durante o teste deixa o resultado menor do que o real.'
    if ($ocupado) { $o.BenchSub.Text = 'Atenção: o PC está ocupado agora (ou o app acabou de abrir). O resultado deve sair menor que o real; para comparar, repita daqui a pouco.' }
    $o.BenchBarra.Value = 0; $o.BenchBarraLinha.Visibility = 'Visible'
    $script:BenchSync.Pct = 0; $script:BenchSync.Fase = 'Começando...'
    $script:BenchCond = @{
        modo = (Get-ModoAtual); tomada = $null; temp0 = $script:Sync.Temp; pontuacao = (Get-Pontuacao)
        resfriando = (Test-Resfriando); cpu0 = $null
    }
    if ($null -ne $script:Sync.Cpu) { $script:BenchCond.cpu0 = [int][math]::Round([double]$script:Sync.Cpu) }
    # Recém-aberto ou ocupado: o teste roda, mas avisa que vai dar menos que o real
    $ocupado = ($script:BenchCond.cpu0 -ge 25) -or (((Get-Date) - $script:BenchAppAberto).TotalSeconds -lt 90)
    try { $script:BenchCond.tomada = ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus.ToString() -eq 'Online') } catch {}
    $script:TimerBench.Start()
    Start-Async -Work $script:WorkBench -Arg @{ Sync = $script:BenchSync; Cpu = $Cpu; Ram = $Ram; Disco = $Disco } -Done {
        param($r)
        $script:BenchRodando = $false
        $script:TimerBench.Stop()
        Exit-Operacao
        $o = $script:UI
        foreach ($b in @($o.BtnBenchTudo, $o.BtnBenchCpu, $o.BtnBenchRam, $o.BtnBenchDisco)) { $b.IsEnabled = $true }
        $o.BenchBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.BenchTitulo.Text = 'O teste não terminou'
            $o.BenchSub.Text = $e
            Write-ErroLog ('Benchmark: ' + $e)
            return
        }
        $c = $script:BenchCond
        $reg = [ordered]@{ id = ([guid]::NewGuid().ToString('N')).Substring(0, 8); data = (Get-Date).ToString('s'); versao = $script:Versao
            modo = $c.modo; tomada = $c.tomada; resfriando = $c.resfriando; cpu0 = $c.cpu0; temp0 = $c.temp0; temp1 = $script:Sync.Temp; pontuacao = $c.pontuacao }
        foreach ($i in $script:ItensBench) { if ($null -ne $r[$i.K]) { $reg[$i.K] = $r[$i.K] } }
        try { Add-Content -LiteralPath $script:ArqBench -Value ($reg | ConvertTo-Json -Compress) -Encoding UTF8 } catch {}
        Write-Log 'INFO' ('Benchmark: ' + (($script:ItensBench | Where-Object { $null -ne $r[$_.K] } | ForEach-Object { '{0}={1} {2}' -f $_.K, $r[$_.K], $_.U }) -join ', ') + " | modo $($c.modo)")
        $o.BenchTitulo.Text = 'Teste concluído'
        $o.BenchSub.Text = 'Resultados abaixo, comparados com a sua referência. Até 5% de diferença é variação normal entre um teste e outro.'
        Load-Bench
    }
}
$script:TimerBench = New-Object Windows.Threading.DispatcherTimer
$script:TimerBench.Interval = [TimeSpan]::FromMilliseconds(300)
$script:TimerBench.Add_Tick({
    $o = $script:UI
    $o.BenchBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $o.BenchBarra.Value ([double]$script:BenchSync.Pct) 280))
    $o.BenchFase.Text = [string]$script:BenchSync.Fase
})

function Format-NumBench($v, [string]$U) {
    if ($null -eq $v) { return '—' }
    if ($U -eq 'GB/s') { return ('{0:N1}' -f [double]$v) }
    return ('{0:N0}' -f [double]$v)
}
function Load-Bench {
    $o = $script:UI
    $h = @(Get-BenchHist)
    $ult = $h | Select-Object -Last 1
    $o.BenchGrade.Children.Clear()
    foreach ($i in $script:ItensBench) {
        $c = New-Card; $c.Margin = '0,0,0,12'
        $sp = New-Object Windows.Controls.StackPanel
        $topo = New-Object Windows.Controls.StackPanel; $topo.Orientation = 'Horizontal'; $topo.HorizontalAlignment = 'Center'
        $ic = New-Icone $i.Ic 13 '#8B93A1'; $ic.Margin = '0,1,8,0'
        [void]$topo.Children.Add($ic); [void]$topo.Children.Add((New-Tb $i.T.ToUpper() 11 'SemiBold' '#8B93A1'))
        [void]$sp.Children.Add($topo)
        $v = $null; if ($ult) { $v = $ult.($i.K) }
        $linha = New-Object Windows.Controls.StackPanel; $linha.Orientation = 'Horizontal'; $linha.Margin = '0,8,0,0'; $linha.HorizontalAlignment = 'Center'
        [void]$linha.Children.Add((New-Tb (Format-NumBench $v $i.U) 26 'Bold'))
        $un = New-Tb (' ' + $i.U) 12.5 'Normal' '#8B93A1'; $un.VerticalAlignment = 'Bottom'; $un.Margin = '4,0,0,5'
        [void]$linha.Children.Add($un)
        [void]$sp.Children.Add($linha)
        $ref = Get-BenchRef $i.K $h
        $txt = 'Ainda sem teste.'; $cor = '#6E7684'
        if ($null -ne $v -and $ref -and $ref.id -ne $ult.id -and [double]$ref.($i.K) -gt 0) {
            $d = 100 * ([double]$v - [double]$ref.($i.K)) / [double]$ref.($i.K)
            if ([math]::Abs($d) -lt 5) { $txt = ('{0:+0;-0;0}% · igual à referência (variação normal)' -f $d); $cor = '#8B93A1' }
            elseif ($d -gt 0) { $txt = ('{0:+0}% melhor que a referência ({1})' -f $d, (Format-NumBench $ref.($i.K) $i.U)); $cor = '#3DD68C' }
            else { $txt = ('{0:0}% pior que a referência ({1})' -f $d, (Format-NumBench $ref.($i.K) $i.U)); $cor = '#F0B429' }
        } elseif ($null -ne $v) { $txt = 'Este teste é a referência. Teste de novo depois de otimizar para comparar.' }
        $t = New-Tb $txt 11.5 'Normal' $cor; $t.Margin = '0,6,0,0'; $t.TextWrapping = 'Wrap'; $t.TextAlignment = 'Center'
        [void]$sp.Children.Add($t)
        $c.Child = $sp; $c.ToolTip = $i.Dica
        [void]$o.BenchGrade.Children.Add($c)
    }
    Set-EspacoGrade $o.BenchGrade 12
    # Histórico
    $p = $o.BenchHist; $p.Children.Clear()
    if ($h.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum teste ainda.' 13 'Normal' '#8B93A1')); return }
    $refId = Get-Config 'bench_ref' ''
    $lista = @($h); [array]::Reverse($lista)
    foreach ($x in ($lista | Select-Object -First 20)) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
        foreach ($w in @('*', 'Auto')) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $w; $g.ColumnDefinitions.Add($cd) }
        $sp = New-Object Windows.Controls.StackPanel
        $quando = ''; try { $quando = ([datetime]$x.data).ToString('dd/MM/yyyy HH:mm') } catch {}
        $nomeModo = $script:Modos[[string]$x.modo].Nome; if (-not $nomeModo) { $nomeModo = [string]$x.modo }
        $cond = '{0} · modo {1} · {2}{3}{4}' -f $quando, $nomeModo, $(if ($x.tomada) { 'na tomada' } elseif ($x.tomada -eq $false) { 'na bateria' } else { '' }), $(if ($x.temp0) { (' · ' + $x.temp0 + ' → ' + $x.temp1 + ' °C') } else { '' }), $(if ($x.resfriando) { ' · resfriando' } else { '' })
        if ($x.cpu0 -ge 25) { $cond += ' · PC ocupado (' + $x.cpu0 + '%)' }
        $tt = New-Tb $cond 12.5 'SemiBold' '#ECEEF2'
        if ($x.id -eq $refId -or (-not $refId -and $x.id -eq $h[0].id)) { $tt.Text += '   (referência)'; $tt.Foreground = Brush '#E5B256' }
        [void]$sp.Children.Add($tt)
        $vals = @(); foreach ($i in $script:ItensBench) { if ($null -ne $x.($i.K)) { $vals += ('{0}: {1} {2}' -f $i.T, (Format-NumBench $x.($i.K) $i.U), $i.U) } }
        $vv = New-Tb ($vals -join '   ·   ') 11.5 'Normal' '#8B93A1'; $vv.TextWrapping = 'Wrap'; $vv.Margin = '0,2,0,0'
        [void]$sp.Children.Add($vv)
        [void]$g.Children.Add($sp)
        $b = New-Btn 'Usar como referência' $false $x.id { Set-Config 'bench_ref' ([string]$this.Tag); Show-Toast 'Referência trocada.' 'info'; Load-Bench }
        $b.VerticalAlignment = 'Center'; $b.Margin = '12,0,0,0'
        [Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($b)
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnBenchTudo.Add_Click({ Start-Bench $true $true $true })
$script:UI.BtnBenchCpu.Add_Click({ Start-Bench $true $false $false })
$script:UI.BtnBenchRam.Add_Click({ Start-Bench $false $true $false })
$script:UI.BtnBenchDisco.Add_Click({ Start-Bench $false $false $true })
Add-Etapa '07t_benchmark'

# ================================================================
#  HISTÓRICO DE DESEMPENHO
#  Aproveita a leitura que o Monitor já faz (nada de medição extra):
#  guarda uma amostra a cada 10 s e grava a média a cada 5 minutos
#  em historico_desempenho.csv. Mantém 30 dias.
# ================================================================
$script:ArqHistDes = Join-Path $script:DataDir 'historico_desempenho.csv'
$script:HistAcc = @{ N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0; TempMax = $null; GpuS = 0.0; GpuN = 0; CpuMax = 0.0 }
$script:HistUltAmostra = [datetime]::MinValue
$script:HistUltGravacao = Get-Date
$script:HistPeriodo = 24

function Add-AmostraHist($s) {
    if ($null -eq $s.Cpu) { return }
    $agora = Get-Date
    if (($agora - $script:HistUltAmostra).TotalSeconds -lt 10) { return }
    $script:HistUltAmostra = $agora
    $a = $script:HistAcc
    $a.N++; $a.Cpu += [double]$s.Cpu
    if ([double]$s.Cpu -gt $a.CpuMax) { $a.CpuMax = [double]$s.Cpu }
    if ($s.RamTotal -gt 0) { $a.Ram += 100 * [double]$s.RamUso / [double]$s.RamTotal }
    if ($s.Temp -and [double]$s.Temp -gt 15 -and [double]$s.Temp -lt 110) {
        $a.TempS += [double]$s.Temp; $a.TempN++
        if ($null -eq $a.TempMax -or [double]$s.Temp -gt $a.TempMax) { $a.TempMax = [double]$s.Temp }
    }
    if ($null -ne $s.Gpu) { $a.GpuS += [double]$s.Gpu; $a.GpuN++ }
    if (($agora - $script:HistUltGravacao).TotalMinutes -ge 5 -and $a.N -ge 3) { Save-AmostraHist }
}
function Save-AmostraHist {
    $a = $script:HistAcc
    if ($a.N -lt 1) { return }
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $t = ''; $tm = ''; $g = ''
    if ($a.TempN -gt 0) { $t = ($a.TempS / $a.TempN).ToString('0.0', $ci); $tm = ([double]$a.TempMax).ToString('0', $ci) }
    if ($a.GpuN -gt 0) { $g = ($a.GpuS / $a.GpuN).ToString('0.0', $ci) }
    $linha = '{0};{1};{2};{3};{4};{5};{6};{7}' -f (Get-Date).ToString('s'), ($a.Cpu / $a.N).ToString('0.0', $ci), $a.CpuMax.ToString('0', $ci), ($a.Ram / $a.N).ToString('0.0', $ci), $t, $tm, $g, (Get-ModoAtual)
    try {
        if (-not (Test-Path $script:ArqHistDes)) { Set-Content -LiteralPath $script:ArqHistDes -Value 'data;cpu;cpu_max;ram;temp;temp_max;gpu;modo' -Encoding UTF8 }
        Add-Content -LiteralPath $script:ArqHistDes -Value $linha -Encoding UTF8
    } catch {}
    $script:HistAcc = @{ N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0; TempMax = $null; GpuS = 0.0; GpuN = 0; CpuMax = 0.0 }
    $script:HistUltGravacao = Get-Date
    if ($script:PaginaAtual -eq 'PagHistDes') { Render-HistDes }
}
# Uma vez por abertura: tira o que passou de 30 dias
function Optimize-HistDes {
    try {
        if (-not (Test-Path $script:ArqHistDes)) { return }
        $l = @(Get-Content -LiteralPath $script:ArqHistDes -Encoding UTF8)
        if ($l.Count -lt 2) { return }
        $corte = (Get-Date).AddDays(-30).ToString('s')
        $novas = @($l[0]) + @($l | Select-Object -Skip 1 | Where-Object { $_ -and $_.Substring(0, [math]::Min(19, $_.Length)) -ge $corte })
        if ($novas.Count -lt $l.Count) { Set-Content -LiteralPath $script:ArqHistDes -Value $novas -Encoding UTF8 }
    } catch {}
}
function Get-HistDes([int]$Horas) {
    $r = New-Object System.Collections.Generic.List[object]
    if (-not (Test-Path $script:ArqHistDes)) { return , $r }
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $desde = (Get-Date).AddHours(-$Horas)
    foreach ($x in (Get-Content -LiteralPath $script:ArqHistDes -Encoding UTF8 | Select-Object -Skip 1)) {
        $c = $x.Split(';'); if ($c.Count -lt 8) { continue }
        $d = [datetime]::MinValue; if (-not [datetime]::TryParse($c[0], $ci, 'None', [ref]$d)) { continue }
        if ($d -lt $desde) { continue }
        $n = { param($v) if ($v -eq '') { $null } else { [double]::Parse($v, $ci) } }
        $r.Add(@{ D = $d; Cpu = (& $n $c[1]); CpuMax = (& $n $c[2]); Ram = (& $n $c[3]); Temp = (& $n $c[4]); TempMax = (& $n $c[5]); Gpu = (& $n $c[6]); Modo = $c[7] })
    }
    return , $r
}
# Junta pontos em blocos para o gráfico não passar de ~240 pontos
function Group-HistDes($Pts, [int]$Horas) {
    $min = [math]::Max(5, [math]::Ceiling($Horas * 60 / 240))
    if ($min -le 5) { return , $Pts }
    $out = New-Object System.Collections.Generic.List[object]
    $grupo = $null; $chave = $null
    foreach ($p in $Pts) {
        $k = [math]::Floor($p.D.Ticks / ([TimeSpan]::FromMinutes($min).Ticks))
        if ($k -ne $chave) {
            if ($grupo) { $out.Add($grupo) }
            $grupo = @{ D = $p.D; N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0 }; $chave = $k
        }
        $grupo.N++; $grupo.Cpu += $p.Cpu; $grupo.Ram += $p.Ram
        if ($null -ne $p.Temp) { $grupo.TempS += $p.Temp; $grupo.TempN++ }
    }
    if ($grupo) { $out.Add($grupo) }
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($g in $out) {
        $t = $null; if ($g.TempN -gt 0) { $t = $g.TempS / $g.TempN }
        $res.Add(@{ D = $g.D; Cpu = $g.Cpu / $g.N; Ram = $g.Ram / $g.N; Temp = $t })
    }
    return , $res
}
function Render-HistDes {
    $o = $script:UI
    $cv = $o.HistGrafico
    $cv.Children.Clear()
    $o.HistResumo.Children.Clear()
    $h = $script:HistPeriodo
    $pts = Get-HistDes $h
    $o.HistIni.Text = $(if ($h -le 24) { 'há 24 horas' } elseif ($h -le 168) { 'há 7 dias' } else { 'há 30 dias' })
    $w = $cv.ActualWidth; $alt = $cv.ActualHeight
    if ($w -lt 20 -or $alt -lt 20) { $script:HistRedesenhar = $true; return }
    if ($pts.Count -lt 2) {
        $t = New-Tb 'Ainda juntando dados. O primeiro ponto aparece 5 minutos depois de abrir o app; com algumas horas o gráfico fica completo.' 13 'Normal' '#8B93A1'
        $t.Width = $w; $t.TextAlignment = 'Center'; $t.TextWrapping = 'Wrap'
        [Windows.Controls.Canvas]::SetTop($t, $alt / 2 - 20); [void]$cv.Children.Add($t)
        return
    }
    $g = Group-HistDes $pts $h
    $ini = (Get-Date).AddHours(-$h); $span = [double]((Get-Date) - $ini).TotalSeconds
    $lacuna = [math]::Max(16, [math]::Ceiling($h * 60 / 240) * 3)
    # linhas de grade (25, 50, 75)
    foreach ($y in @(0.25, 0.5, 0.75)) {
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $alt * $y; $ln.Y2 = $alt * $y
        $ln.Stroke = Brush '#22262D'; $ln.StrokeThickness = 1; $tr = New-Object Windows.Media.DoubleCollection; $tr.Add(4.0); $tr.Add(4.0); $ln.StrokeDashArray = $tr
        [void]$cv.Children.Add($ln)
    }
    foreach ($serie in @(@{ K = 'Ram'; C = '#C08CF0' }, @{ K = 'Temp'; C = '#F0B429' }, @{ K = 'Cpu'; C = '#5AA9F0' })) {
        $pl = $null; $ultD = $null
        foreach ($p in $g) {
            $v = $p[$serie.K]
            if ($null -eq $v -or ($ultD -and ($p.D - $ultD).TotalMinutes -gt $lacuna)) { $pl = $null }
            $ultD = $p.D
            if ($null -eq $v) { continue }
            if (-not $pl) {
                $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $serie.C; $pl.StrokeThickness = 1.8
                $pl.StrokeLineJoin = 'Round'; [void]$cv.Children.Add($pl)
            }
            $x = $w * ($p.D - $ini).TotalSeconds / $span
            $yv = $alt - ($alt * [math]::Min(100, [math]::Max(0, [double]$v)) / 100)
            $pl.Points.Add((New-Object Windows.Point ($x, $yv)))
        }
    }
    # Resumo do período
    $cpu = ($pts | ForEach-Object { $_.Cpu } | Measure-Object -Average).Average
    $cpuMax = ($pts | ForEach-Object { $_.CpuMax } | Measure-Object -Maximum).Maximum
    $ram = ($pts | ForEach-Object { $_.Ram } | Measure-Object -Average).Average
    $tv = @($pts | Where-Object { $null -ne $_.Temp })
    $tMed = $null; $tMax = $null
    if ($tv.Count) { $tMed = ($tv | ForEach-Object { $_.Temp } | Measure-Object -Average).Average; $tMax = ($tv | ForEach-Object { $_.TempMax } | Measure-Object -Maximum).Maximum }
    $horas = $pts.Count * 5 / 60
    $cards = @(
        ,@('PROCESSADOR', ('{0:0}%' -f $cpu), ('pico de {0:0}%' -f $cpuMax), '#5AA9F0')
        ,@('MEMÓRIA', ('{0:0}%' -f $ram), 'média em uso', '#C08CF0')
        ,@('TEMPERATURA', $(if ($null -ne $tMed) { '{0:0} °C' -f $tMed } else { '—' }), $(if ($null -ne $tMax) { 'máxima de {0:0} °C' -f $tMax } else { 'sensor não informa' }), '#F0B429')
        ,@('TEMPO MEDIDO', $(if ($horas -lt 1) { '{0:0} min' -f ($horas * 60) } else { '{0:0.#} h' -f $horas }), 'com o app aberto', '#8B93A1')
    )
    foreach ($c in $cards) {
        $b = New-Card; $b.Margin = '0,0,0,12'
        $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
        $t1 = New-Tb $c[0] 11 'SemiBold' $c[3]; $t1.HorizontalAlignment = 'Center'
        $t2 = New-Tb $c[1] 24 'Bold'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,6,0,0'
        $t3 = New-Tb $c[2] 11.5 'Normal' '#8B93A1'; $t3.HorizontalAlignment = 'Center'; $t3.Margin = '0,2,0,0'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$sp.Children.Add($t3)
        $b.Child = $sp; [void]$o.HistResumo.Children.Add($b)
    }
    Set-EspacoGrade $o.HistResumo 12
}
$script:UI.HistGrafico.Add_SizeChanged({ if ($script:PaginaAtual -eq 'PagHistDes') { Render-HistDes } })
$script:UI.HistP24.Add_Checked({ $script:HistPeriodo = 24; Render-HistDes })
$script:UI.HistP7.Add_Checked({ $script:HistPeriodo = 168; Render-HistDes })
$script:UI.HistP30.Add_Checked({ $script:HistPeriodo = 720; Render-HistDes })
Optimize-HistDes
Add-Etapa '07u_historico'

# ================================================================
#  DIAGNÓSTICO DE REDE EM CAMADAS
#  Do PC para fora: Wi-Fi (sinal) > roteador > internet > DNS, e VPN.
#  Só mede (ping, resolução de nomes e leitura do Wi-Fi); não muda nada.
# ================================================================
$script:RedeSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

$script:WorkRedeDiag = {
    param($a)
    $S = $a.Sync
    $r = @{ Erro = $null; Vpn = @(); VpnRota = $false; Wifi = $null; Cabo = $false; Gw = $null; GwPing = $null; Net = @{}; Dns = $null; DnsErros = 0 }
    function Ping-Varias([string]$Alvo, [int]$N) {
        $p = New-Object System.Net.NetworkInformation.Ping
        $t = New-Object System.Collections.ArrayList; $perd = 0
        for ($i = 0; $i -lt $N; $i++) {
            try { $x = $p.Send($Alvo, 1500); if ($x.Status -eq 'Success') { [void]$t.Add([double]$x.RoundtripTime) } else { $perd++ } } catch { $perd++ }
            Start-Sleep -Milliseconds 120
        }
        $res = @{ N = $N; Perdidos = $perd; Media = $null; Jitter = $null; Max = $null }
        if ($t.Count) {
            $res.Media = ($t | Measure-Object -Average).Average; $res.Max = ($t | Measure-Object -Maximum).Maximum
            $j = 0.0; for ($k = 1; $k -lt $t.Count; $k++) { $j += [math]::Abs($t[$k] - $t[$k - 1]) }
            $res.Jitter = $(if ($t.Count -gt 1) { $j / ($t.Count - 1) } else { 0 })
        }
        return $res
    }
    try {
        $S.Fase = 'Lendo as conexões...'; $S.Pct = 5
        $ativos = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
        $padraoVpn = 'VPN|TAP-|WireGuard|Wintun|Tunnel|OpenVPN|Fortinet|Cisco AnyConnect|McAfee|Norton|Proton|Kaspersky|Surfshark|Nord'
        foreach ($ad in $ativos) {
            $desc = [string]$ad.InterfaceDescription + ' ' + [string]$ad.Name
            if ($desc -match $padraoVpn) { $r.Vpn += [string]$ad.Name }
            elseif ([string]$ad.PhysicalMediaType -match '802\.3' -or $desc -match 'Ethernet|GbE|Realtek PCIe') { if ($desc -notmatch 'Virtual|Hyper-V|VMware|VirtualBox|Bluetooth') { $r.Cabo = $true } }
        }
        # Rota padrão: por onde a internet sai de verdade
        # Pergunta ao Windows qual placa ele usaria para chegar a 1.1.1.1: pega também as VPNs que
        # dividem a rota em 0.0.0.0/1 + 128.0.0.0/1 (como a do McAfee), que não aparecem como 0.0.0.0/0
        $rotas = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object { $_.RouteMetric + $_.InterfaceMetric })
        $saida = ''
        try { $fr = @(Find-NetRoute -RemoteIPAddress '1.1.1.1' -ErrorAction Stop); $saida = [string]($fr | Where-Object { $_.InterfaceAlias } | Select-Object -First 1).InterfaceAlias } catch {}
        if (-not $saida -and $rotas.Count) { $saida = [string]$rotas[0].InterfaceAlias }
        if ($saida -and $r.Vpn -contains $saida) { $r.VpnRota = $true }
        foreach ($pre in @('0.0.0.0/1', '128.0.0.0/1')) {
            foreach ($x in @(Get-NetRoute -DestinationPrefix $pre -ErrorAction SilentlyContinue)) { if ($r.Vpn -contains [string]$x.InterfaceAlias) { $r.VpnRota = $true } }
        }
        $r.Saida = $saida
        # Roteador: o gateway da placa física (não o da VPN)
        foreach ($ro in $rotas) {
            if ($r.Vpn -contains [string]$ro.InterfaceAlias) { continue }
            if ($ro.NextHop -and $ro.NextHop -ne '0.0.0.0') { $r.Gw = [string]$ro.NextHop; break }
        }
        # Wi-Fi: sinal, banda, canal e velocidade do link (netsh funciona em qualquer idioma com estes padrões)
        $S.Fase = 'Lendo o Wi-Fi...'; $S.Pct = 10
        try {
            $txt = (& netsh wlan show interfaces) 2>$null
            if ($txt -and ($txt -join "`n") -match '(?m)^\s*(Estado|State)\s*:\s*(conectado|connected)') {
                $w = @{}
                foreach ($l in $txt) {
                    if ($l -match '^\s*SSID\s*:\s*(.+)$') { $w.Ssid = $Matches[1].Trim() }
                    elseif ($l -match '^\s*(Sinal|Signal)\s*:\s*(\d+)\s*%') { $w.Sinal = [int]$Matches[2] }
                    elseif ($l -match '^\s*(Canal|Channel)\s*:\s*(\d+)') { $w.Canal = [int]$Matches[2] }
                    elseif ($l -match '^\s*(Banda|Band)\s*:\s*(.+)$') { $w.Banda = $Matches[2].Trim() }
                    elseif ($l -match '^\s*(Tipo de r.dio|Radio type)\s*:\s*(.+)$') { $w.Radio = $Matches[2].Trim() }
                    elseif ($l -match '(recep|Receive rate).*:\s*([\d\.,]+)') { $w.Recebe = [double]($Matches[2] -replace ',', '.') }
                }
                if (-not $w.Banda -and $w.Canal) { $w.Banda = $(if ($w.Canal -gt 14) { '5 GHz' } else { '2,4 GHz' }) }
                $r.Wifi = $w
            }
        } catch {}
        if ($r.Gw) { $S.Fase = 'Testando o roteador...'; $S.Pct = 18; $r.GwPing = Ping-Varias $r.Gw 25 }
        $S.Fase = 'Testando a internet (Cloudflare)...'; $S.Pct = 42; $r.Net['1.1.1.1'] = Ping-Varias '1.1.1.1' 25
        $S.Fase = 'Testando a internet (Google)...'; $S.Pct = 66; $r.Net['8.8.8.8'] = Ping-Varias '8.8.8.8' 25
        # DNS: tempo para descobrir o endereço de sites conhecidos (sem o cache do PC)
        $S.Fase = 'Testando o DNS...'; $S.Pct = 88
        $nomes = @('www.google.com', 'www.youtube.com', 'www.microsoft.com', 'www.whatsapp.com', 'www.instagram.com')
        # Qual DNS a placa de saída usa agora (para medir todos do mesmo jeito: direto no servidor)
        $atual = $null
        try { if ($saida) { $atual = @((Get-DnsClientServerAddress -InterfaceAlias $saida -AddressFamily IPv4 -ErrorAction Stop).ServerAddresses)[0] } } catch {}
        $r.DnsAtualIp = $atual
        $r.DnsAtualNome = $(if ($atual -in @('1.1.1.1', '1.0.0.1')) { 'Cloudflare' } elseif ($atual -in @('8.8.8.8', '8.8.4.4')) { 'Google' } else { 'do roteador' })
        $tempos = @()
        foreach ($nome in $nomes) {
            try {
                $sw = [Diagnostics.Stopwatch]::StartNew()
                if ($atual) { [void](Resolve-DnsName -Name $nome -Type A -Server $atual -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop) }
                else { [void](Resolve-DnsName -Name $nome -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop) }
                $tempos += $sw.Elapsed.TotalMilliseconds
            } catch { $r.DnsErros++ }
        }
        if ($tempos.Count) { $r.Dns = ($tempos | Measure-Object -Average).Average }
        # Compara com Cloudflare e Google na mesma hora, sem trocar nada: só sugere troca se for mais rápido de verdade
        $r.DnsAlt = @{}
        if (-not $r.VpnRota) {
            foreach ($alt in @(@('Cloudflare', '1.1.1.1'), @('Google', '8.8.8.8'))) {
                if ($alt[0] -eq $r.DnsAtualNome) { continue }
                $tt = @()
                foreach ($nome in $nomes) {
                    try { $sw = [Diagnostics.Stopwatch]::StartNew(); [void](Resolve-DnsName -Name $nome -Type A -Server $alt[1] -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop); $tt += $sw.Elapsed.TotalMilliseconds } catch {}
                }
                if ($tt.Count -ge 3) { $r.DnsAlt[$alt[0]] = ($tt | Measure-Object -Average).Average }
            }
        }
        $S.Pct = 100; $S.Fase = 'Pronto'
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-RedeDiag {
    $o = $script:UI
    if ($script:RedeDiagRodando) { return }
    $script:RedeDiagRodando = $true
    $o.BtnRedeDiag.IsEnabled = $false
    $o.RedeDiagGrade.Visibility = 'Collapsed'; $o.RedeDiagVeredito.Visibility = 'Collapsed'
    $o.RedeDiagBarra.Value = 0; $o.RedeDiagBarraLinha.Visibility = 'Visible'
    $script:RedeSync.Pct = 0; $script:RedeSync.Fase = 'Começando...'
    $script:TimerRedeDiag.Start()
    Start-Async -Work $script:WorkRedeDiag -Arg @{ Sync = $script:RedeSync } -Done {
        param($r)
        $script:RedeDiagRodando = $false
        $script:TimerRedeDiag.Stop()
        $o = $script:UI
        $o.BtnRedeDiag.IsEnabled = $true; $o.BtnRedeDiag.Content = 'Diagnosticar de novo'
        $o.RedeDiagBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtRedeDiag.Text = 'O diagnóstico não terminou: ' + $e
            Write-ErroLog ('Diagnóstico de rede: ' + $e)
            return
        }
        Show-RedeDiag $r
    }
}
$script:TimerRedeDiag = New-Object Windows.Threading.DispatcherTimer
$script:TimerRedeDiag.Interval = [TimeSpan]::FromMilliseconds(300)
$script:TimerRedeDiag.Add_Tick({
    $o = $script:UI
    $o.RedeDiagBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $o.RedeDiagBarra.Value ([double]$script:RedeSync.Pct) 280))
    $o.RedeDiagFase.Text = [string]$script:RedeSync.Fase
})

# Cartão de uma camada: título, número grande, detalhe e cor do estado
function New-CartaoRede([string]$Titulo, [string]$Valor, [string]$Detalhe, [string]$Estado) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $c = New-Card; $c.Margin = '0,0,0,10'
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
    $t1 = New-Tb $Titulo.ToUpper() 11 'SemiBold' $cores[$Estado]; $t1.HorizontalAlignment = 'Center'
    $t2 = New-Tb $Valor 22 'Bold'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,6,0,0'
    $t3 = New-Tb $Detalhe 11.5 'Normal' '#8B93A1'; $t3.HorizontalAlignment = 'Center'; $t3.TextAlignment = 'Center'; $t3.TextWrapping = 'Wrap'; $t3.Margin = '0,3,0,0'
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$sp.Children.Add($t3)
    $c.Child = $sp
    return $c
}
function Get-EstadoPing($p, [double]$Bom, [double]$Ruim) {
    if (-not $p -or $null -eq $p.Media) { return 'ruim' }
    $perda = 100 * $p.Perdidos / $p.N
    if ($perda -gt 2 -or $p.Media -gt $Ruim) { return 'ruim' }
    if ($perda -gt 0 -or $p.Media -gt $Bom -or $p.Jitter -gt 15) { return 'atencao' }
    return 'ok'
}
function Format-Ping($p) {
    if (-not $p -or $null -eq $p.Media) { return @('sem resposta', 'nenhum pacote voltou') }
    $perda = 100 * $p.Perdidos / $p.N
    return @(('{0:N0} ms' -f $p.Media), ('variação {0:N0} ms · perda {1:N0}%' -f $p.Jitter, $perda))
}
function Show-RedeDiag($r) {
    $o = $script:UI
    $g = $o.RedeDiagGrade; $g.Children.Clear()
    # 1) Conexão local
    if ($r.Wifi) {
        $w = $r.Wifi
        $est = 'ok'; if ($w.Sinal -lt 40) { $est = 'ruim' } elseif ($w.Sinal -lt 65) { $est = 'atencao' }
        $det = @(); if ($w.Banda) { $det += $w.Banda }; if ($w.Recebe) { $det += ('{0:N0} Mbps' -f $w.Recebe) }
        [void]$g.Children.Add((New-CartaoRede 'Wi-Fi' ('{0}% de sinal' -f $w.Sinal) ($det -join ' · ') $est))
    } elseif ($r.Cabo) {
        [void]$g.Children.Add((New-CartaoRede 'Conexão' 'Cabo' 'a mais estável' 'ok'))
    } else {
        [void]$g.Children.Add((New-CartaoRede 'Conexão' '—' 'não identifiquei Wi-Fi nem cabo' 'info'))
    }
    # 2) Roteador
    $estGw = 'info'
    if ($r.Gw) { $estGw = Get-EstadoPing $r.GwPing 8 30; $f = Format-Ping $r.GwPing; [void]$g.Children.Add((New-CartaoRede 'Roteador' $f[0] $f[1] $estGw)) }
    else { [void]$g.Children.Add((New-CartaoRede 'Roteador' '—' 'não encontrei o roteador' 'info')) }
    # 3) Internet: o melhor dos dois destinos
    $net = @($r.Net.Values | Where-Object { $null -ne $_.Media } | Sort-Object { $_.Media })
    $melhor = $null; if ($net.Count) { $melhor = $net[0] } else { $melhor = $r.Net['1.1.1.1'] }
    $estNet = Get-EstadoPing $melhor 60 120
    $f = Format-Ping $melhor; [void]$g.Children.Add((New-CartaoRede 'Internet' $f[0] $f[1] $estNet))
    # 4) DNS
    $estDns = 'ok'
    if ($null -eq $r.Dns) { $estDns = 'ruim'; [void]$g.Children.Add((New-CartaoRede 'DNS' 'falhou' 'não consegui descobrir os endereços' 'ruim')) }
    else {
        if ($r.Dns -gt 150 -or $r.DnsErros -gt 1) { $estDns = 'ruim' } elseif ($r.Dns -gt 70) { $estDns = 'atencao' }
        $detDns = 'o seu (' + $r.DnsAtualNome + '), para achar cada site'
        if ($r.DnsAlt -and $r.DnsAlt.Count) { $detDns = 'o seu: ' + $r.DnsAtualNome + ' · ' + (@($r.DnsAlt.GetEnumerator() | Sort-Object Name | ForEach-Object { '{0} {1:N0} ms' -f $_.Name, $_.Value }) -join ' · ') }
        [void]$g.Children.Add((New-CartaoRede 'DNS' ('{0:N0} ms' -f $r.Dns) $detDns $estDns))
    }
    Set-EspacoGrade $g 12
    $g.Visibility = 'Visible'

    # DNS alternativo só conta se for bem mais rápido (20% e 15 ms)
    $dnsMelhor = $null
    if ($r.Dns -and $r.DnsAlt -and $r.DnsAlt.Count) {
        $b = @($r.DnsAlt.GetEnumerator() | Sort-Object Value)[0]
        if ($b.Value -lt $r.Dns * 0.8 -and ($r.Dns - $b.Value) -gt 15) { $dnsMelhor = $b }
    }
    # Veredito: da camada mais perto do PC para a mais longe
    $msg = ''; $cor = '#3DD68C'
    $perdaNet = 0; if ($melhor) { $perdaNet = 100 * $melhor.Perdidos / $melhor.N }
    $vpnSuspeita = ($r.Vpn.Count -gt 0 -and $estGw -ne 'ruim' -and ($estNet -eq 'ruim' -or ($melhor -and $melhor.Media -gt 80)))
    if (($r.VpnRota -and $melhor -and $melhor.Media -gt 80) -or $vpnSuspeita) {
        $msg = 'A VPN (' + ($r.Vpn -join ', ') + ') está ligada e a internet passa por ela: o roteador responde rápido, mas tudo depois dele fica lento. Isso explica o atraso alto. Para jogar, chamadas e música online, desligue a VPN e rode o diagnóstico de novo.'
        $cor = '#F0B429'
    } elseif ($r.Wifi -and $r.Wifi.Sinal -lt 40) {
        $msg = 'O problema está no Wi-Fi: o sinal está fraco (' + $r.Wifi.Sinal + '%). Chegue mais perto do roteador, tire obstáculos do caminho ou use cabo.'
        $cor = '#F0616D'
    } elseif ($estGw -eq 'ruim') {
        $msg = 'O problema está entre o PC e o roteador (Wi-Fi ou o próprio roteador). Teste com cabo; se melhorar, é o Wi-Fi. Reiniciar o roteador também costuma ajudar.'
        $cor = '#F0616D'
    } elseif ($estNet -eq 'ruim') {
        $msg = 'O roteador responde bem, mas a internet não: o problema está no provedor. Se continuar, vale ligar para a operadora com estes números.'
        $cor = '#F0616D'
    } elseif ($estDns -ne 'ok' -and $dnsMelhor) {
        $msg = ('A conexão está boa, mas o DNS está devagar ({0:N0} ms). O {1} respondeu em {2:N0} ms agora há pouco: vale usar o botão dele aqui embaixo (dá para desfazer).' -f $r.Dns, $dnsMelhor.Name, $dnsMelhor.Value)
        $cor = '#F0B429'
    } elseif ($estDns -ne 'ok' -and $r.DnsAlt -and $r.DnsAlt.Count) {
        $msg = ('Conexão boa. O seu DNS ({1}) leva {0:N0} ms, e os outros não foram mais rápidos agora: o atual já é a melhor opção, não precisa trocar.' -f $r.Dns, $r.DnsAtualNome)
    } elseif ($estDns -eq 'ruim') {
        $msg = 'A conexão está boa, mas o DNS está lento: os sites demoram para começar a abrir.'
        $cor = '#F0B429'
    } elseif ($estGw -eq 'atencao' -or $estNet -eq 'atencao' -or ($r.Wifi -and $r.Wifi.Sinal -lt 65)) {
        $msg = 'Funciona, mas com oscilação. Em jogo ou chamada isso pode aparecer como pequenas travadas.'
        if ($r.Wifi) { $msg += ' No Wi-Fi, a rede de 5 GHz e ficar mais perto do roteador ajudam.' }
        $cor = '#F0B429'
    } else {
        $msg = 'Tudo certo: Wi-Fi, roteador, internet e DNS respondendo bem.'
    }
    if ($r.VpnRota -and -not ($melhor -and $melhor.Media -gt 80)) { $msg += ' A VPN (' + ($r.Vpn -join ', ') + ') está ligada, mas sem prejudicar o atraso agora.' }
    $o.TxtRedeVeredito.Text = $msg
    $o.TxtRedeVeredito.Foreground = Brush $cor
    $o.RedeDiagVeredito.Visibility = 'Visible'
    $o.TxtRedeDiag.Text = 'Diagnóstico de ' + (Get-Date).ToString('dd/MM HH:mm') + '. Só mede: nada foi mudado no PC.'
    $ld = '-'; if ($melhor -and $null -ne $melhor.Media) { $ld = ('{0:N0} ms' -f $melhor.Media) }
    Write-Log 'INFO' ('Diagnóstico de rede: wifi=' + $(if ($r.Wifi) { [string]$r.Wifi.Sinal + '%' } else { '-' }) + ' gw=' + $(if ($r.GwPing -and $r.GwPing.Media) { [math]::Round($r.GwPing.Media) } else { '-' }) + ' internet=' + $ld + ' dns=' + $(if ($r.Dns) { [math]::Round($r.Dns) } else { '-' }) + ' vpn=' + ($r.Vpn -join ',') + ' rota_vpn=' + $r.VpnRota + ' saida=' + $r.Saida + ' dns_alt=' + (@($r.DnsAlt.GetEnumerator() | ForEach-Object { $_.Name + ':' + [math]::Round($_.Value) }) -join ','))
}
$script:UI.BtnRedeDiag.Add_Click({ Start-RedeDiag })
Add-Etapa '07v_redediag'

# ================================================================
#  GAMING SUITE + LATENCY LAB
#  Perfis por jogo: aplicados quando o jogo abre, desfeitos quando fecha
#  (o modo de antes volta; a prioridade morre junto com o jogo).
#  Latency Lab: cada sessão medida pelo PresentMon vira um registro com
#  FPS médio, 1% low, 0,1% low, frame time e engasgos.
# ================================================================
$script:ArqPerfisJogo = Join-Path $script:DataDir 'perfis_jogos.json'
$script:ArqSessoesLab = Join-Path $script:DataDir 'sessoes_jogos.jsonl'
$script:PerfisJogo = [ordered]@{
    padrao       = @{ Nome = 'Padrão';       Modo = '';           Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Prioridade alta e memória limpa, sem trocar o modo. É o que o Cloud Boost sempre fez.' }
    competitivo  = @{ Nome = 'Competitivo';  Modo = 'turbo';      Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Resposta máxima: modo Turbo, prioridade alta e memória limpa. Melhor na tomada; esquenta mais.' }
    desempenho   = @{ Nome = 'Desempenho';   Modo = 'desempenho'; Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Modo Desempenho, prioridade alta e memória limpa. Bom equilíbrio entre FPS e temperatura.' }
    equilibrado  = @{ Nome = 'Equilibrado';  Modo = 'equilibrio'; Prio = 'AboveNormal'; Ram = $false; Medir = $true; Desc = 'Modo Equilíbrio e um pouco mais de prioridade. Para jogos leves ou na bateria.' }
    personalizado = @{ Nome = 'Personalizado'; Modo = '';         Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Você escolhe cada parte abaixo.' }
}
$script:PerfisJogoCache = $null

function Read-PerfisJogo {
    if ($null -ne $script:PerfisJogoCache) { return $script:PerfisJogoCache }
    $h = @{}
    try {
        if (Test-Path $script:ArqPerfisJogo) {
            $j = Get-Content -LiteralPath $script:ArqPerfisJogo -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) {
                $v = $p.Value
                $h[$p.Name] = @{ perfil = [string]$v.perfil; modo = [string]$v.modo; prio = [string]$v.prio; ram = [bool]$v.ram; medir = [bool]$v.medir }
            }
        }
    } catch {}
    $script:PerfisJogoCache = $h
    return $h
}
function Save-PerfisJogo($h) {
    $script:PerfisJogoCache = $h
    try { ConvertTo-Json -InputObject $h -Depth 4 | Set-Content -LiteralPath $script:ArqPerfisJogo -Encoding UTF8 } catch {}
}
function Test-TemPerfisJogo { return ((Read-PerfisJogo).Count -gt 0) }

# O que vale para o jogo: o perfil escolhido, ou o Padrão
function Get-PerfilJogo([string]$Id) {
    $h = Read-PerfisJogo
    $chave = 'padrao'; $salvo = $null
    if ($h.ContainsKey($Id)) { $salvo = $h[$Id]; if ($script:PerfisJogo.Contains($salvo.perfil)) { $chave = $salvo.perfil } }
    $b = $script:PerfisJogo[$chave]
    $r = @{ Chave = $chave; Nome = $b.Nome; Modo = $b.Modo; Prio = $b.Prio; Ram = $b.Ram; Medir = $b.Medir; Desc = $b.Desc }
    if ($chave -eq 'personalizado' -and $salvo) { $r.Modo = $salvo.modo; $r.Prio = $salvo.prio; $r.Ram = $salvo.ram; $r.Medir = $salvo.medir }
    return $r
}
function Set-PerfilJogo([string]$Id, [string]$Chave, $Extra = $null) {
    $h = Read-PerfisJogo
    if ($Chave -eq 'padrao') { [void]$h.Remove($Id) }
    else {
        $v = @{ perfil = $Chave; modo = ''; prio = 'High'; ram = $true; medir = $true }
        if ($h.ContainsKey($Id) -and $h[$Id].perfil -eq 'personalizado') { $v = $h[$Id].Clone(); $v.perfil = $Chave }
        if ($Extra) { foreach ($k in $Extra.Keys) { $v[$k] = $Extra[$k] } }
        $h[$Id] = $v
    }
    Save-PerfisJogo $h
}

# Jogo abriu: aplica o perfil
function Invoke-PerfilJogo($achado) {
    $pf = Get-PerfilJogo $achado.Jogo.Id
    $achado.Perfil = $pf.Nome
    $achado.ModoAntes = Get-ModoAtual
    if ($script:ModoAntesJogo -and $script:ModoAntesJogo.Id -eq $achado.Jogo.Id) { $achado.ModoAntes = $script:ModoAntesJogo.Modo }
    $script:ModoAntesJogo = $null
    $achado.TrocouModo = $false
    $atual = Get-ModoAtual
    if ($pf.Modo -and $atual -ne 'gamer') {
        if ($atual -ne $pf.Modo) { Set-Modo $pf.Modo $true }
        $achado.ModoAplicado = $pf.Modo
        $achado.TrocouModo = ($achado.ModoAntes -ne $pf.Modo)
    } elseif ($achado.ModoAntes -ne $atual) {
        # "Jogar otimizado" já trocou para o Turbo antes de o jogo abrir
        $achado.ModoAplicado = $atual; $achado.TrocouModo = $true
    }
    try { (Get-Process -Id $achado.Pid).PriorityClass = $pf.Prio } catch {}
    if ($pf.Ram) { Start-LimparRam $false $true }
    $partes = @()
    if ($pf.Modo) { $partes += ('modo ' + $script:Modos[$pf.Modo].Nome) }
    $partes += $(if ($pf.Prio -eq 'High') { 'prioridade alta' } else { 'prioridade acima do normal' })
    if ($pf.Ram) { $partes += 'memória limpa' }
    Show-Toast ('{0}: perfil {1} ({2}).' -f $achado.Jogo.Nome, $pf.Nome, ($partes -join ', '))
    Write-Historico 'Jogo detectado' ($achado.Jogo.Nome + ' · perfil ' + $pf.Nome)
    Write-Log 'INFO' ('Jogo: ' + $achado.Jogo.Nome + ' | perfil ' + $pf.Nome + ' | modo antes ' + $achado.ModoAntes + ' | ' + ($partes -join ', '))
    # Contador na tela e/ou medição da sessão (as duas usam o PresentMon)
    $mostrar = ((Get-Config 'fps' '0') -eq '1')
    if (Test-Path $script:PresentMon) {
        if ($mostrar -or $pf.Medir) {
            $sessao = $null
            if ($pf.Medir) {
                $tom = $null; try { $tom = ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus.ToString() -eq 'Online') } catch {}
                $sessao = @{ Id = $achado.Jogo.Id; Jogo = $achado.Jogo.Nome; Perfil = $pf.Nome; Modo = (Get-ModoAtual); Inicio = (Get-Date).ToString('s'); Tomada = $tom; Temp0 = $script:Sync.Temp }
            }
            Start-Fps $achado.Proc $mostrar $sessao
        }
    } elseif ($pf.Medir -and -not $script:AvisouMedir) {
        $script:AvisouMedir = $true
        Show-Toast 'Para o Latency Lab medir as sessões, ligue uma vez o "Contador de FPS nos jogos": ele baixa o PresentMon.' 'info'
    }
}
# Jogo fechou: devolve o modo de antes (se ninguém trocou no meio)
function Restore-ModoJogo($j) {
    if (-not $j -or -not $j.TrocouModo -or -not $j.ModoAntes) { return }
    if ((Get-ModoAtual) -ne $j.ModoAplicado) { return }
    Set-Modo $j.ModoAntes $true
    Show-Toast ('Jogo fechado: modo {0} de volta.' -f $script:Modos[$j.ModoAntes].Nome) 'info'
    Write-Log 'INFO' ('Jogo fechado: modo ' + $j.ModoAntes + ' restaurado')
}

# ---------------- Latency Lab ----------------
function Save-SessaoLab($Sessao, $St) {
    if (-not $St) { Write-Log 'INFO' ('Latency Lab: sessão de ' + $Sessao.Jogo + ' curta demais para medir (menos de 30 s)'); return }
    $reg = [ordered]@{ data = $Sessao.Inicio; id = $Sessao.Id; jogo = $Sessao.Jogo; perfil = $Sessao.Perfil; modo = $Sessao.Modo; tomada = $Sessao.Tomada
        temp0 = $Sessao.Temp0; temp1 = $script:Sync.Temp; versao = $script:Versao }
    foreach ($k in @('Segundos', 'Frames', 'FpsMedio', 'Low1', 'Low01', 'FrameMed', 'Frame99', 'Engasgos', 'EngMin')) { $reg[$k] = $St[$k] }
    try { Add-Content -LiteralPath $script:ArqSessoesLab -Value ($reg | ConvertTo-Json -Compress) -Encoding UTF8 } catch {}
    Write-Log 'INFO' ('Latency Lab: ' + $Sessao.Jogo + ' | ' + $Sessao.Perfil + ' | FPS ' + $St.FpsMedio + ' | 1% ' + $St.Low1 + ' | 0,1% ' + $St.Low01 + ' | engasgos/min ' + $St.EngMin)
    Show-Toast ('Sessão medida: {0:N0} FPS de média, 1% low {1:N0}.' -f $St.FpsMedio, $St.Low1) 'info'
    if ($script:PaginaAtual -eq 'PagJogos') { Render-Lab }
}
function Get-SessoesLab {
    $l = @()
    if (Test-Path $script:ArqSessoesLab) {
        foreach ($x in @(Get-Content -LiteralPath $script:ArqSessoesLab -Encoding UTF8 -ErrorAction SilentlyContinue)) { if ($x) { try { $l += ($x | ConvertFrom-Json) } catch {} } }
    }
    return $l
}
function New-BlocoLab([string]$Rotulo, [string]$Valor, [string]$Cor = '#ECEEF2') {
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.Margin = '4,0,4,0'
    $a = New-Tb $Valor 17 'Bold' $Cor; $a.HorizontalAlignment = 'Center'
    $b = New-Tb $Rotulo 11 'Normal' '#8B93A1'; $b.HorizontalAlignment = 'Center'
    [void]$sp.Children.Add($a); [void]$sp.Children.Add($b)
    return $sp
}
function Format-DeltaLab([double]$Agora, [double]$Antes, [bool]$MaiorMelhor = $true) {
    if ($Antes -le 0) { return $null }
    $d = 100 * ($Agora - $Antes) / $Antes
    if (-not $MaiorMelhor) { $d = -$d }
    if ([math]::Abs($d) -lt 5) { return @('igual', '#8B93A1') }
    if ($d -gt 0) { return @(('{0:+0}%' -f $d), '#3DD68C') }
    return @(('{0:0}%' -f $d), '#F0B429')
}
function Render-Lab {
    $p = $script:UI.LabLista; $p.Children.Clear()
    $todas = @(Get-SessoesLab)
    if ($todas.Count -eq 0) {
        $t = New-Tb 'Nenhuma sessão medida ainda. Com o contador de FPS ligado uma vez (para baixar o PresentMon), cada jogo da lista é medido sozinho do começo ao fim, mesmo com o contador escondido.' 12.5 'Normal' '#8B93A1'
        $t.TextWrapping = 'Wrap'; $t.TextAlignment = 'Center'
        [void]$p.Children.Add($t); return
    }
    $lista = @($todas); [array]::Reverse($lista)
    $i = 0
    foreach ($s in ($lista | Select-Object -First 15)) {
        if ($i -gt 0) { [void]$p.Children.Add((New-Separador)) }
        $i++
        $box = New-Object Windows.Controls.StackPanel; $box.Margin = '0,8,0,8'
        $quando = ''; try { $quando = ([datetime]$s.data).ToString('dd/MM HH:mm') } catch {}
        $min = [math]::Round([double]$s.Segundos / 60)
        $energia = $(if ($s.tomada) { 'tomada' } elseif ($s.tomada -eq $false) { 'bateria' } else { '' })
        $t1 = New-Tb $s.jogo 14 'SemiBold'; $t1.HorizontalAlignment = 'Center'
        $nomeModo = $script:Modos[[string]$s.modo].Nome; if (-not $nomeModo) { $nomeModo = [string]$s.modo }
        $info = '{0} · perfil {1} · modo {2} · {3} min{4}{5}' -f $quando, $s.perfil, $nomeModo, $min, $(if ($energia) { ' · ' + $energia } else { '' }), $(if ($s.temp1) { ' · ' + $s.temp1 + ' °C no fim' } else { '' })
        $t2 = New-Tb $info 11.5 'Normal' '#8B93A1'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,2,0,8'
        [void]$box.Children.Add($t1); [void]$box.Children.Add($t2)
        $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = 5
        [void]$ug.Children.Add((New-BlocoLab 'FPS médio' ('{0:N0}' -f [double]$s.FpsMedio)))
        [void]$ug.Children.Add((New-BlocoLab '1% low' ('{0:N0}' -f [double]$s.Low1)))
        [void]$ug.Children.Add((New-BlocoLab '0,1% low' ('{0:N0}' -f [double]$s.Low01)))
        [void]$ug.Children.Add((New-BlocoLab 'frame time' ('{0:N1} ms' -f [double]$s.FrameMed)))
        $corEng = '#3DD68C'; if ([double]$s.EngMin -ge 10) { $corEng = '#F0616D' } elseif ([double]$s.EngMin -ge 2) { $corEng = '#F0B429' }
        [void]$ug.Children.Add((New-BlocoLab 'engasgos/min' ('{0:N1}' -f [double]$s.EngMin) $corEng))
        [void]$box.Children.Add($ug)
        # Comparação com a sessão anterior do mesmo jogo
        $ant = @($todas | Where-Object { $_.id -eq $s.id -and $_.data -lt $s.data } | Sort-Object data) | Select-Object -Last 1
        if ($ant) {
            $partes = @()
            foreach ($c in @(@('FPS médio', 'FpsMedio', $true), @('1% low', 'Low1', $true), @('engasgos', 'EngMin', $false))) {
                $dl = Format-DeltaLab ([double]$s.($c[1])) ([double]$ant.($c[1])) $c[2]
                if ($dl) { $partes += ($c[0] + ' ' + $dl[0]) }
            }
            if ($partes.Count) {
                $txt = 'Contra a sessão anterior (perfil ' + $ant.perfil + '): ' + ($partes -join ' · ') + '. Até 5% é variação normal.'
                $t3 = New-Tb $txt 11.5 'Normal' '#AAB1BD'; $t3.HorizontalAlignment = 'Center'; $t3.TextAlignment = 'Center'; $t3.TextWrapping = 'Wrap'; $t3.Margin = '0,8,0,0'
                [void]$box.Children.Add($t3)
            }
        }
        [void]$p.Children.Add($box)
    }
}

# ---------------- Escolha do perfil no cartão do jogo ----------------
function New-PainelPerfil($j) {
    $pf = Get-PerfilJogo $j.Id
    $painel = New-Object Windows.Controls.StackPanel; $painel.Margin = '0,12,0,0'; $painel.Visibility = 'Collapsed'
    $desc = New-Tb $pf.Desc 11.5 'Normal' '#8B93A1'; $desc.TextWrapping = 'Wrap'; $desc.Margin = '0,0,0,8'
    $pilulas = New-Object Windows.Controls.WrapPanel
    $estilo = $script:W.FindResource('Pilula')
    foreach ($k in $script:PerfisJogo.Keys) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $estilo; $rb.Content = $script:PerfisJogo[$k].Nome; $rb.FontSize = 12; $rb.Margin = '0,0,6,6'
        $rb.GroupName = 'perfil_' + $j.Id; $rb.Tag = @{ Id = $j.Id; Chave = $k }
        $rb.IsChecked = ($k -eq $pf.Chave)
        $rb.Add_Click({
            $t = $this.Tag
            Set-PerfilJogo $t.Id $t.Chave
            if ($t.Chave -ne 'padrao' -and -not (Test-Path $script:PresentMon) -and $script:PerfisJogo[$t.Chave].Medir) {
                Show-Toast 'Perfil salvo. Para medir as sessões, ligue o contador de FPS uma vez (baixa o PresentMon).' 'info'
            } else { Show-Toast ('Perfil {0} salvo para este jogo.' -f $script:PerfisJogo[$t.Chave].Nome) }
            Render-Jogos; Start-BaixarCapas
        })
        [void]$pilulas.Children.Add($rb)
    }
    [void]$painel.Children.Add($desc); [void]$painel.Children.Add($pilulas)
    if ($pf.Chave -eq 'personalizado') {
        $opcoes = @(
            @{ T = 'Trocar para o modo Turbo'; K = 'modo'; Liga = 'turbo'; Desl = ''; Atual = ($pf.Modo -eq 'turbo') }
            @{ T = 'Prioridade alta (senão, acima do normal)'; K = 'prio'; Liga = 'High'; Desl = 'AboveNormal'; Atual = ($pf.Prio -eq 'High') }
            @{ T = 'Limpar a memória ao abrir'; K = 'ram'; Liga = $true; Desl = $false; Atual = [bool]$pf.Ram }
            @{ T = 'Medir a sessão (Latency Lab)'; K = 'medir'; Liga = $true; Desl = $false; Atual = [bool]$pf.Medir }
        )
        foreach ($op in $opcoes) {
            $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,0'
            $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $script:W.FindResource('Toggle'); $cb.IsChecked = $op.Atual
            $cb.Tag = @{ Id = $j.Id; Op = $op }; $cb.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($cb, 'Right')
            $cb.Add_Click({
                $t = $this.Tag; $v = $t.Op.Desl; if ($this.IsChecked) { $v = $t.Op.Liga }
                Set-PerfilJogo $t.Id 'personalizado' @{ ($t.Op.K) = $v }
            })
            $lb = New-Tb $op.T 12 'Normal'; $lb.VerticalAlignment = 'Center'; $lb.TextWrapping = 'Wrap'; $lb.Margin = '0,0,8,0'
            [void]$dp.Children.Add($cb); [void]$dp.Children.Add($lb)
            [void]$painel.Children.Add($dp)
        }
        $painel.Visibility = 'Visible'
    }
    return $painel
}
Add-Etapa '07w_gamesuite'

# ================================================================
#  BOTÃO DE TEMA CLARO / ESCURO
#  Sol e lua que giram ao trocar, e o tema novo se espalha numa onda
#  circular a partir do botão. Atalho: T. O app lembra a escolha.
# ================================================================
function Set-IconesTema([bool]$Animar) {
    $o = $script:UI
    $claro = ($script:Tema -eq 'claro')
    $o.BtnTema.ToolTip = $(if ($claro) { 'Tema claro ligado. Clique para o escuro (atalho: T)' } else { 'Tema escuro ligado. Clique para o claro (atalho: T)' })
    # No escuro aparece a lua; no claro, o sol
    $mostrar = $o.IcoLua; $esconder = $o.IcoSol
    if ($claro) { $mostrar = $o.IcoSol; $esconder = $o.IcoLua }
    $dur = 450; if (-not $Animar) { $dur = 1 }
    foreach ($par in @(@($mostrar, 1.0, 0.0, -90.0), @($esconder, 0.0, 1.0, 90.0))) {
        $el = $par[0]; $paraOpac = $par[1]
        $tg = $el.RenderTransform
        if ($tg.IsFrozen) { $tg = $tg.Clone(); $el.RenderTransform = $tg }
        $esc = $tg.Children[0]; $rot = $tg.Children[1]
        $vis = ($paraOpac -gt 0.5)
        $ease = New-Object Windows.Media.Animation.BackEase; $ease.EasingMode = 'EaseOut'; $ease.Amplitude = 0.45
        $aOp = New-Anim $el.Opacity $paraOpac $dur
        $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $aOp)
        $alvoEsc = $(if ($vis) { 1.0 } else { 0.5 })
        $alvoRot = $(if ($vis) { 0.0 } else { $par[3] })
        $deRot = $(if ($vis) { -$par[3] } else { 0.0 }); if (-not $Animar) { $deRot = $alvoRot }
        $aE = New-Anim $(if ($vis) { 0.5 } else { 1.0 }) $alvoEsc $dur; $aE.EasingFunction = $ease
        $aR = New-Anim $deRot $alvoRot $dur; $aR.EasingFunction = $ease
        $esc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $aE)
        $esc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $aE)
        $rot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $aR)
    }
}

function Switch-TemaClaroEscuro {
    $o = $script:UI
    if ($script:TrocandoTema) { return }
    $novo = $(if ($script:Tema -eq 'claro') { 'escuro' } else { 'claro' })
    if ((Get-ModoAtual) -eq 'gamer') { Set-Aparencia 'tema' $novo; Set-IconesTema $true; return }
    $animar = ((Get-Config 'efeitos' '1') -eq '1') -and $script:W.IsVisible
    if (-not $animar) { Set-Aparencia 'tema' $novo; Set-IconesTema $false; return }
    $script:TrocandoTema = $true
    try {
        # 1) Foto da tela atual (com o fundo da janela), do tamanho real em pixels
        $raiz = $o.Raiz
        $w = $raiz.ActualWidth; $h = $raiz.ActualHeight
        $dpi = [Windows.Media.VisualTreeHelper]::GetDpi($script:W)
        $dv = New-Object Windows.Media.DrawingVisual
        $dc = $dv.RenderOpen()
        $dc.DrawRectangle($script:W.Background, $null, (New-Object Windows.Rect 0, 0, $w, $h))
        $vb = New-Object Windows.Media.VisualBrush $raiz
        $dc.DrawRectangle($vb, $null, (New-Object Windows.Rect 0, 0, $w, $h))
        $dc.Close()
        $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($w * $dpi.DpiScaleX)), ([int]($h * $dpi.DpiScaleY)), (96 * $dpi.DpiScaleX), (96 * $dpi.DpiScaleY), ([Windows.Media.PixelFormats]::Pbgra32)
        $bmp.Render($dv); $bmp.Freeze()
        $fx = $o.FxTema
        $fx.Source = $bmp
        # 2) Buraco circular na foto, no centro do botão, que cresce até cobrir a tela
        $c = $o.BtnTema.TranslatePoint((New-Object Windows.Point ($o.BtnTema.ActualWidth / 2), ($o.BtnTema.ActualHeight / 2)), $raiz)
        $raio = [math]::Sqrt([math]::Pow([math]::Max($c.X, $w - $c.X), 2) + [math]::Pow([math]::Max($c.Y, $h - $c.Y), 2)) + 4
        $circ = New-Object Windows.Media.EllipseGeometry $c, 0, 0
        $clip = New-Object Windows.Media.CombinedGeometry ([Windows.Media.GeometryCombineMode]::Exclude), (New-Object Windows.Media.RectangleGeometry (New-Object Windows.Rect 0, 0, $w, $h)), $circ
        $fx.Clip = $clip
        $fx.Visibility = 'Visible'
        # 3) Troca o tema por baixo da foto, de uma vez (a onda é a animação; duas juntas engasgam)
        $script:TemaSemAnim = $true
        try { Set-Aparencia 'tema' $novo } finally { $script:TemaSemAnim = $false }
        Set-IconesTema $true
        $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseInOut'
        $an = New-Anim 0 $raio 950; $an.EasingFunction = $ease
        $an.Add_Completed({
            $script:UI.FxTema.Visibility = 'Collapsed'; $script:UI.FxTema.Source = $null; $script:UI.FxTema.Clip = $null
            $script:TrocandoTema = $false
        })
        $circ.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusXProperty, $an)
        $circ.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusYProperty, $an)
    } catch {
        Write-ErroLog ('Troca de tema: ' + $_.Exception.Message)
        $o.FxTema.Visibility = 'Collapsed'; $o.FxTema.Source = $null
        $script:TrocandoTema = $false
        if ($script:Tema -ne $novo) { Set-Aparencia 'tema' $novo }
        Set-IconesTema $false
    }
    # Os botões de tema em Meu perfil acompanham
    $o.TemaEscuro.IsChecked = ($script:Tema -eq 'escuro'); $o.TemaClaro.IsChecked = ($script:Tema -eq 'claro')
}
$script:UI.BtnTema.Add_Click({ Switch-TemaClaroEscuro })
$script:UI.TemaPill.Add_MouseEnter({ $this.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_3A404C') })
$script:UI.TemaPill.Add_MouseLeave({ $this.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_2E333D') })

# ---------- Menu que recolhe (fica só com os ícones) ----------
function Set-MenuRecolhido([bool]$Recolher, [bool]$Animar = $true) {
    $o = $script:UI
    $script:MenuRecolhido = $Recolher
    Set-Config 'menu_recolhido' $(if ($Recolher) { '1' } else { '0' })
    $alvo = $(if ($Recolher) { 78.0 } else { 256.0 })
    $o.IcoMenu.Text = $(if ($Recolher) { [string][char]0xE76C } else { [string][char]0xE76B })
    $o.BtnMenu.ToolTip = $(if ($Recolher) { 'Abrir o menu' } else { 'Recolher o menu' })
    if ($Recolher) {
        # Some o texto antes de fechar: nada fica cortado no meio do caminho
        $script:W.Resources['MenuTextoVis'] = [Windows.Visibility]::Collapsed
        $o.LogoTextos.Visibility = 'Collapsed'; $o.ModoAtualCard.Visibility = 'Collapsed'
    }
    # Fluidez: durante a animação a área das páginas não se remonta a cada quadro (só desliza)
    $cont = $o.Conteudo
    if ($Animar -and $cont.ActualWidth -gt 0) { $cont.Width = $cont.ActualWidth; $cont.HorizontalAlignment = 'Left' }
    $ms = $(if ($Animar) { 220 } else { 1 })
    $de = $o.Menu.ActualWidth; if ($de -le 0) { $de = $alvo }
    $an = New-Anim $de $alvo $ms
    $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseInOut'; $an.EasingFunction = $ease
    $an.Add_Completed({
        $o2 = $script:UI
        $o2.Conteudo.Width = [double]::NaN; $o2.Conteudo.HorizontalAlignment = 'Stretch'
        if (-not $script:MenuRecolhido) {
            $script:W.Resources['MenuTextoVis'] = [Windows.Visibility]::Visible
            $o2.LogoTextos.Visibility = 'Visible'; $o2.ModoAtualCard.Visibility = 'Visible'
        }
    })
    $o.Menu.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $an)
    # Recolhido: o nome de cada item aparece ao passar o mouse
    foreach ($k in @($o.Keys)) {
        $c = $o[$k]
        if ($k -like 'Nav*' -and $c -is [Windows.Controls.RadioButton]) {
            $c.ToolTip = $(if ($Recolher) { [string]$c.Content } else { $null })
            [Windows.Controls.ToolTipService]::SetInitialShowDelay($c, 250)
        }
    }
}
$script:UI.BtnMenu.Add_Click({ Set-MenuRecolhido (-not $script:MenuRecolhido) })
$script:UI.MenuPill.Add_MouseEnter({ $this.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'C_1A1D23') })
$script:UI.MenuPill.Add_MouseLeave({ $this.Background = [Windows.Media.Brushes]::Transparent })
if ((Get-Config 'menu_recolhido' '0') -eq '1') { Set-MenuRecolhido $true $false }
# Atalho T (fora de campos de texto)
$script:W.Add_PreviewKeyDown({
    if (-not $script:TemaClaroLigado) { return }
    if ($_.Key -ne 'T' -or [Windows.Input.Keyboard]::Modifiers -ne 'None') { return }
    $f = [Windows.Input.Keyboard]::FocusedElement
    if ($f -is [Windows.Controls.Primitives.TextBoxBase] -or $f -is [Windows.Controls.PasswordBox] -or $f -is [Windows.Controls.ComboBox]) { return }
    $_.Handled = $true
    Switch-TemaClaroEscuro
})
# Os botões de Meu perfil também atualizam o botão do menu
foreach ($n in @('TemaEscuro', 'TemaClaro')) { $script:UI[$n].Add_Click({ Set-IconesTema $true }) }
Set-IconesTema $false
Add-Etapa '07x_tema'

# ================================================================
#  PERDA DE PACOTES (ritmo de jogo) E "ONDE ESTÁ A PERDA?" (caminho até o destino)
# ================================================================
$script:PerdaSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

# Manda 15 pacotes por segundo, sem esperar a resposta do anterior (como um jogo faz)
$script:WorkPerda = {
    param($a)
    $s = $a.Sync
    $r = @{ Host = $a.Host; Rtt = @(); Erro = $null }
    try {
        $ip = $null
        try { $ip = @([Net.Dns]::GetHostAddresses($a.Host) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0] } catch {}
        if (-not $ip) { $r.Erro = 'não achei o endereço "' + $a.Host + '"'; return $r }
        $buf = New-Object byte[] 32
        $tarefas = New-Object System.Collections.ArrayList
        $passo = [int](1000 / $a.Ritmo)
        $rel = [Diagnostics.Stopwatch]::StartNew()
        for ($i = 0; $i -lt $a.N; $i++) {
            $p = New-Object System.Net.NetworkInformation.Ping
            [void]$tarefas.Add($p.SendPingAsync($ip, 1000, $buf))
            $s.Pct = [int](95 * ($i + 1) / $a.N)
            $s.Fase = 'Pacote ' + ($i + 1) + ' de ' + $a.N
            $falta = ($i + 1) * $passo - $rel.ElapsedMilliseconds
            if ($falta -gt 0) { Start-Sleep -Milliseconds $falta }
        }
        $s.Fase = 'Esperando os últimos pacotes...'
        try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tarefas.ToArray(), 2500) } catch {}
        $l = New-Object System.Collections.ArrayList
        foreach ($t in $tarefas) {
            $v = -1.0
            try { if ($t.Status -eq 'RanToCompletion' -and $t.Result.Status -eq 'Success') { $v = [double]$t.Result.RoundtripTime } } catch {}
            [void]$l.Add($v)
        }
        $r.Rtt = $l.ToArray()
        $r.Ip = $ip.ToString()
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

# Descobre os saltos (TTL crescente) e depois testa todos juntos, em rodadas
$script:WorkRota = {
    param($a)
    $s = $a.Sync
    $r = @{ Host = $a.Host; Saltos = @(); Chegou = $false; Erro = $null }
    try {
        $ip = $null
        try { $ip = @([Net.Dns]::GetHostAddresses($a.Host) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0] } catch {}
        if (-not $ip) { $r.Erro = 'não achei o endereço "' + $a.Host + '"'; return $r }
        $buf = New-Object byte[] 32
        $saltos = New-Object System.Collections.ArrayList
        $p = New-Object System.Net.NetworkInformation.Ping
        for ($ttl = 1; $ttl -le 20; $ttl++) {
            $s.Pct = [int](35 * $ttl / 20); $s.Fase = 'Descobrindo o caminho: salto ' + $ttl
            $op = New-Object System.Net.NetworkInformation.PingOptions -ArgumentList $ttl, $true
            $end = $null; $fim = $false
            for ($t = 0; $t -lt 2 -and -not $end; $t++) {
                try {
                    $x = $p.Send($ip, 1000, $buf, $op)
                    if ($x.Status -eq 'TtlExpired' -or $x.Status -eq 'Success') { $end = $x.Address.ToString(); $fim = ($x.Status -eq 'Success') }
                } catch {}
            }
            [void]$saltos.Add(@{ N = $ttl; Ip = $end; Enviados = 0; Perdidos = 0; Soma = 0.0; Ok = 0 })
            if ($fim) { $r.Chegou = $true; break }
        }
        $rodadas = 20
        for ($k = 0; $k -lt $rodadas; $k++) {
            $s.Pct = 35 + [int](63 * ($k + 1) / $rodadas); $s.Fase = 'Testando todos os saltos: rodada ' + ($k + 1) + ' de ' + $rodadas
            $tarefas = @{}
            foreach ($h in $saltos) {
                if (-not $h.Ip) { continue }
                $pp = New-Object System.Net.NetworkInformation.Ping
                $tarefas[$h.N] = $pp.SendPingAsync($h.Ip, 1000, $buf)
            }
            try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($tarefas.Values), 1500) } catch {}
            foreach ($h in $saltos) {
                if (-not $tarefas.ContainsKey($h.N)) { continue }
                $t = $tarefas[$h.N]; $h.Enviados++
                $ok = $false
                try { if ($t.Status -eq 'RanToCompletion' -and $t.Result.Status -eq 'Success') { $ok = $true; $h.Soma += [double]$t.Result.RoundtripTime; $h.Ok++ } } catch {}
                if (-not $ok) { $h.Perdidos++ }
            }
            Start-Sleep -Milliseconds 120
        }
        $r.Saltos = $saltos.ToArray()
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:TimerPerda = New-Object Windows.Threading.DispatcherTimer
$script:TimerPerda.Interval = [TimeSpan]::FromMilliseconds(250)
$script:TimerPerda.Add_Tick({
    $o = $script:UI
    $b = $o.PerdaBarra; $f = $o.PerdaFase
    if ($script:PerdaModo -eq 'rota') { $b = $o.RotaBarra; $f = $o.RotaFase }
    $b.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $b.Value ([double]$script:PerdaSync.Pct) 240))
    $f.Text = [string]$script:PerdaSync.Fase
})

function New-CartaoPerda([string]$Titulo, [string]$Valor, [string]$Unid, [string]$Estado) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $c = New-Card; $c.Margin = '0,0,10,10'; $c.Padding = '16,14'
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
    $t1 = New-Tb $Titulo 12 'SemiBold' $cores[$Estado]; $t1.HorizontalAlignment = 'Center'
    $linha = New-Object Windows.Controls.TextBlock; $linha.HorizontalAlignment = 'Center'; $linha.Margin = '0,6,0,0'
    $r1 = New-Object Windows.Documents.Run $Valor; $r1.FontSize = 24; $r1.FontWeight = 'Bold'; $r1.Foreground = Brush '#ECEEF2'
    $r2 = New-Object Windows.Documents.Run (' ' + $Unid); $r2.FontSize = 13; $r2.Foreground = Brush '#8B93A1'
    [void]$linha.Inlines.Add($r1); [void]$linha.Inlines.Add($r2)
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($linha)
    $c.Child = $sp
    return $c
}

function Start-PerdaPacotes {
    $o = $script:UI
    if ($script:PerdaRodando) { return }
    $alvo = $o.TxtPingHost.Text.Trim(); if (-not $alvo) { $alvo = '1.1.1.1'; $o.TxtPingHost.Text = $alvo }
    $script:PerdaRodando = $true; $script:PerdaModo = 'perda'
    $o.BtnPing.IsEnabled = $false; $o.BtnRota.IsEnabled = $false
    foreach ($e in @($o.PerdaGrade, $o.PerdaGrafBorda, $o.PerdaLegenda, $o.PerdaVeredito)) { $e.Visibility = 'Collapsed' }
    $o.PerdaBarra.Value = 0; $o.PerdaBarraLinha.Visibility = 'Visible'
    $script:PerdaSync.Pct = 0; $script:PerdaSync.Fase = 'Começando...'
    $script:TimerPerda.Start()
    Start-Async -Work $script:WorkPerda -Arg @{ Sync = $script:PerdaSync; Host = $alvo; N = 150; Ritmo = 15 } -Done {
        param($r)
        $script:PerdaRodando = $false; $script:TimerPerda.Stop()
        $o = $script:UI
        $o.BtnPing.IsEnabled = $true; $o.BtnRota.IsEnabled = $true; $o.BtnPing.Content = 'Testar de novo'
        $o.PerdaBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtPerdaVeredito.Text = 'O teste não terminou: ' + $e + '.'; $o.TxtPerdaVeredito.Foreground = Brush '#F0616D'
            $o.PerdaVeredito.Visibility = 'Visible'
            Write-Log 'AVISO' ('Perda de pacotes: ' + $e)
            return
        }
        Show-PerdaPacotes $r
    }
}

function Show-PerdaPacotes($r) {
    $o = $script:UI
    $rtt = @($r.Rtt); $n = $rtt.Count
    $ok = @($rtt | Where-Object { $_ -ge 0 })
    $perdidos = $n - $ok.Count
    $perda = 0.0; if ($n) { $perda = 100.0 * $perdidos / $n }
    $media = $null; $jitter = 0.0; $mediana = 0.0
    if ($ok.Count) {
        $media = ($ok | Measure-Object -Average).Average
        $ord = @($ok | Sort-Object); $mediana = [double]$ord[[int][math]::Floor($ord.Count / 2)]
        $soma = 0.0; for ($k = 1; $k -lt $ok.Count; $k++) { $soma += [math]::Abs([double]$ok[$k] - [double]$ok[$k - 1]) }
        if ($ok.Count -gt 1) { $jitter = $soma / ($ok.Count - 1) }
    }
    # Atrasado: chegou, mas muito depois do normal desta conexão (jogo sente como travada)
    $limite = [math]::Max(100.0, 2.5 * $mediana)
    $atrasados = @($ok | Where-Object { $_ -gt $limite }).Count
    $pctAtraso = 0.0; if ($n) { $pctAtraso = 100.0 * $atrasados / $n }

    $g = $o.PerdaGrade; $g.Children.Clear()
    $e1 = 'ok'; if ($perda -gt 2) { $e1 = 'ruim' } elseif ($perda -gt 0) { $e1 = 'atencao' }
    $e2 = 'ok'; if ($pctAtraso -gt 3) { $e2 = 'ruim' } elseif ($pctAtraso -gt 0) { $e2 = 'atencao' }
    $e3 = 'info'; $vMedia = '—'
    if ($null -ne $media) { $vMedia = '{0:N0}' -f $media; $e3 = 'ok'; if ($media -gt 120) { $e3 = 'ruim' } elseif ($media -gt 60) { $e3 = 'atencao' } }
    $e4 = 'ok'; if ($jitter -gt 30) { $e4 = 'ruim' } elseif ($jitter -gt 10) { $e4 = 'atencao' }
    [void]$g.Children.Add((New-CartaoPerda 'Perda' ('{0:N1}' -f $perda) '%' $e1))
    [void]$g.Children.Add((New-CartaoPerda 'Atrasados' ('{0:N1}' -f $pctAtraso) '%' $e2))
    [void]$g.Children.Add((New-CartaoPerda 'Ping médio' $vMedia 'ms' $e3))
    [void]$g.Children.Add((New-CartaoPerda 'Variação (jitter)' ('{0:N1}' -f $jitter) 'ms' $e4))
    $g.Visibility = 'Visible'

    # Gráfico: uma barra por pacote, na ordem em que saiu
    $graf = $o.PerdaGraf; $graf.Children.Clear(); $graf.Columns = [math]::Max(1, $n)
    $teto = [math]::Max(40.0, [math]::Min(400.0, 2.0 * $limite))
    foreach ($v in $rtt) {
        $b = New-Object Windows.Controls.Border
        $b.Margin = '0.6,0'; $b.CornerRadius = 1.5; $b.VerticalAlignment = 'Bottom'
        if ($v -lt 0) { $b.Height = 56; $b.Background = Brush '#F0616D' }
        else {
            $b.Height = [math]::Max(4.0, [math]::Min(56.0, 56.0 * $v / $teto))
            if ($v -gt $limite) { $b.Background = Brush '#F0B429' } else { $b.Background = Brush '#5AA9F0' }
        }
        [void]$graf.Children.Add($b)
    }
    $o.PerdaGrafBorda.Visibility = 'Visible'; $o.PerdaLegenda.Visibility = 'Visible'

    $txt = 'Conexão estável: nenhum pacote perdido e ping regular.'; $cor = '#3DD68C'
    if ($null -eq $media) { $txt = 'Nenhum pacote voltou. Confira o destino ou se a internet está ligada.'; $cor = '#F0616D' }
    elseif ($perda -gt 1) { $txt = ('{0} de {1} pacotes se perderam. Isso causa travadas e "teleporte" no jogo. Use "Analisar o caminho" abaixo para ver onde a perda começa.' -f $perdidos, $n); $cor = '#F0616D' }
    elseif ($perda -gt 0 -or $pctAtraso -gt 3 -or $jitter -gt 15) { $txt = 'Funciona, mas com oscilações. No Wi-Fi, chegue mais perto do roteador ou teste no cabo e compare.'; $cor = '#F0B429' }
    $o.TxtPerdaVeredito.Text = $txt; $o.TxtPerdaVeredito.Foreground = Brush $cor
    $o.PerdaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Perda de pacotes ({0}): perda {1:N1}% | atrasados {2:N1}% | média {3} ms | jitter {4:N1} ms' -f $r.Host, $perda, $pctAtraso, $vMedia, $jitter)
}

function Test-IpPrivado([string]$Ip) {
    return ($Ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.)')
}

function Start-RotaPerda {
    $o = $script:UI
    if ($script:PerdaRodando) { return }
    $alvo = $o.TxtPingHost.Text.Trim(); if (-not $alvo) { $alvo = '1.1.1.1'; $o.TxtPingHost.Text = $alvo }
    $script:PerdaRodando = $true; $script:PerdaModo = 'rota'
    $o.BtnPing.IsEnabled = $false; $o.BtnRota.IsEnabled = $false
    $o.RotaLista.Children.Clear(); $o.RotaVeredito.Visibility = 'Collapsed'
    $o.RotaBarra.Value = 0; $o.RotaBarraLinha.Visibility = 'Visible'
    $script:PerdaSync.Pct = 0; $script:PerdaSync.Fase = 'Começando...'
    $script:TimerPerda.Start()
    Start-Async -Work $script:WorkRota -Arg @{ Sync = $script:PerdaSync; Host = $alvo } -Done {
        param($r)
        $script:PerdaRodando = $false; $script:TimerPerda.Stop()
        $o = $script:UI
        $o.BtnPing.IsEnabled = $true; $o.BtnRota.IsEnabled = $true; $o.BtnRota.Content = 'Analisar de novo'
        $o.RotaBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'a análise parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtRotaVeredito.Text = 'A análise não terminou: ' + $e + '.'; $o.TxtRotaVeredito.Foreground = Brush '#F0616D'
            $o.RotaVeredito.Visibility = 'Visible'
            return
        }
        Show-RotaPerda $r
    }
}

function Show-RotaPerda($r) {
    $o = $script:UI
    $lista = $o.RotaLista; $lista.Children.Clear()
    $saltos = @($r.Saltos)
    $resp = @($saltos | Where-Object { $_.Ip })
    $ultimo = $null; if ($resp.Count) { $ultimo = $resp[$resp.Count - 1] }
    # Cabeçalho
    $cab = New-Object Windows.Controls.Grid; $cab.Margin = '0,0,0,4'
    foreach ($w in @(40, 150, 0, 90, 80)) { $cd = New-Object Windows.Controls.ColumnDefinition; if ($w) { $cd.Width = $w } else { $cd.Width = '*' }; [void]$cab.ColumnDefinitions.Add($cd) }
    $col = 0
    foreach ($t in @('Salto', 'Endereço', 'Onde fica', 'Ping', 'Perda')) {
        $tb = New-Tb $t 11.5 'SemiBold' '#7D8594'; [Windows.Controls.Grid]::SetColumn($tb, $col)
        if ($col -ge 3) { $tb.HorizontalAlignment = 'Right' }
        [void]$cab.Children.Add($tb); $col++
    }
    [void]$lista.Children.Add($cab)
    $primeiroRuim = $null
    foreach ($h in $saltos) {
        $perda = $null; $ping = $null
        if ($h.Ip -and $h.Enviados) { $perda = 100.0 * $h.Perdidos / $h.Enviados; if ($h.Ok) { $ping = $h.Soma / $h.Ok } }
        $onde = 'Internet'
        if (-not $h.Ip) { $onde = 'Não responde a testes (normal)' }
        elseif ($h.N -eq 1) { $onde = 'Seu roteador' }
        elseif ($ultimo -and $h.N -eq $ultimo.N -and $r.Chegou) { $onde = 'Destino' }
        elseif (Test-IpPrivado $h.Ip) { $onde = 'Rede do provedor' }
        elseif ($h.N -le 3) { $onde = 'Provedor' }
        $linha = New-Object Windows.Controls.Grid; $linha.Margin = '0,3,0,3'
        foreach ($w in @(40, 150, 0, 90, 80)) { $cd = New-Object Windows.Controls.ColumnDefinition; if ($w) { $cd.Width = $w } else { $cd.Width = '*' }; [void]$linha.ColumnDefinitions.Add($cd) }
        $corPerda = '#3DD68C'
        if ($null -eq $perda) { $corPerda = '#7D8594' } elseif ($perda -ge 10) { $corPerda = '#F0616D' } elseif ($perda -gt 0) { $corPerda = '#F0B429' }
        $vals = @([string]$h.N, $(if ($h.Ip) { $h.Ip } else { '*' }), $onde, $(if ($null -ne $ping) { '{0:N0} ms' -f $ping } else { '—' }), $(if ($null -ne $perda) { '{0:N0}%' -f $perda } else { '—' }))
        for ($c = 0; $c -lt 5; $c++) {
            $cor = '#ECEEF2'; if ($c -eq 0 -or $c -eq 2) { $cor = '#8B93A1' }; if ($c -eq 4) { $cor = $corPerda }
            $tb = New-Tb $vals[$c] 13 $(if ($c -eq 4) { 'SemiBold' } else { 'Normal' }) $cor
            [Windows.Controls.Grid]::SetColumn($tb, $c); if ($c -ge 3) { $tb.HorizontalAlignment = 'Right' }
            [void]$linha.Children.Add($tb)
        }
        [void]$lista.Children.Add($linha)
        # Perda real: começa num salto e continua nos seguintes até o destino
        if ($null -eq $primeiroRuim -and $null -ne $perda -and $perda -ge 5) {
            $seguintes = @($resp | Where-Object { $_.N -gt $h.N })
            $continua = $true
            foreach ($x in $seguintes) { if ($x.Enviados -and (100.0 * $x.Perdidos / $x.Enviados) -lt 5) { $continua = $false } }
            if ($continua) { $primeiroRuim = $h }
        }
    }
    $txt = ''; $cor = '#3DD68C'
    if (-not $resp.Count) { $txt = 'Nenhum roteador do caminho respondeu. Confira a conexão e tente de novo.'; $cor = '#F0616D' }
    elseif (-not $primeiroRuim) {
        $txt = 'Sem perda real no caminho até o destino.'
        if (-not $r.Chegou) { $txt += ' O destino não respondeu ao teste de caminho, então a última parte não pôde ser medida.'; $cor = '#F0B429' }
        elseif (@($resp | Where-Object { $_.Enviados -and $_.Perdidos }).Count) { $txt += ' A perda que aparece em algum salto do meio é aquele roteador ignorando o teste: não afeta você.' }
    } else {
        $cor = '#F0616D'
        $onde = 'longe, já na internet: fora da sua casa e da rede do seu provedor. Costuma passar sozinho; se for sempre, o servidor do jogo pode estar longe ou congestionado.'
        if ($primeiroRuim.N -eq 1) { $onde = 'no seu roteador ou no Wi-Fi. Teste no cabo, chegue mais perto do roteador ou reinicie ele.' }
        elseif ($primeiroRuim.N -le 3 -or (Test-IpPrivado $primeiroRuim.Ip)) { $onde = 'na rede do seu provedor de internet. Vale ligar para a operadora e mostrar este resultado.' }
        $txt = ('A perda começa no salto {0} ({1}) e vai até o fim. O problema está {2}' -f $primeiroRuim.N, $primeiroRuim.Ip, $onde)
    }
    $o.TxtRotaVeredito.Text = $txt; $o.TxtRotaVeredito.Foreground = Brush $cor
    $o.RotaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Caminho até ' + $r.Host + ': ' + $resp.Count + ' saltos respondendo | chegou=' + $r.Chegou + $(if ($primeiroRuim) { ' | perda começa no salto ' + $primeiroRuim.N } else { ' | sem perda real' }))
}

$script:UI.BtnPing.Add_Click({ Start-PerdaPacotes })
$script:UI.BtnRota.Add_Click({ Start-RotaPerda })
Add-Etapa '07y_perda'

# ================================================================
#  ENERGIA E CARREGADOR (no Raio-X)
#  Separa as causas de "fica trocando entre tomada e bateria":
#  mau contato (volta em segundos), carregador se protegendo (volta em minutos,
#  calor ou carga demais), carregador fraco (não carrega na tomada) e bateria gasta.
#  Fontes: eventos 105 do Kernel-Power (o Windows anota cada troca), relatório da
#  bateria (powercfg) e o que a bateria informa agora (root\wmi BatteryStatus).
# ================================================================
$script:WorkEnergia = {
    param($a)
    $r = @{ Trocas = @(); Bateria = $null; Agora = $null; Erro = $null; TemBateria = $true }
    try {
        # 1) Histórico de tomada/bateria dos últimos 7 dias
        $desde = (Get-Date).AddDays(-7)
        $ev = @()
        try { $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 105; StartTime = $desde } -ErrorAction Stop) } catch {}
        $l = New-Object System.Collections.ArrayList
        foreach ($e in $ev) {
            try {
                $x = [xml]$e.ToXml(); $d = @{}
                foreach ($n in $x.Event.EventData.Data) { $d[[string]$n.Name] = [string]$n.'#text' }
                $ac = ($d['AcOnline'] -eq 'true' -or $d['AcOnline'] -eq '1')
                $pct = $null
                if ($d['RemainingCapacity'] -and $d['FullChargeCapacity'] -and [double]$d['FullChargeCapacity'] -gt 0) { $pct = [int](100 * [double]$d['RemainingCapacity'] / [double]$d['FullChargeCapacity']) }
                [void]$l.Add(@{ T = $e.TimeCreated; Ac = $ac; Pct = $pct })
            } catch {}
        }
        $r.Trocas = @($l | Sort-Object { $_.T })
        # 2) Saúde da bateria
        $arq = Join-Path $env:TEMP 'cloudboost_bateria.xml'
        try {
            & powercfg.exe /batteryreport /xml /output $arq 2>$null | Out-Null
            if (Test-Path $arq) {
                $x = [xml](Get-Content -LiteralPath $arq -Raw)
                $b = @($x.BatteryReport.Batteries.Battery)[0]
                if ($b) { $r.Bateria = @{ Projeto = [double]$b.DesignCapacity; Atual = [double]$b.FullChargeCapacity; Ciclos = [string]$b.CycleCount; Modelo = ([string]$b.Manufacturer + ' ' + [string]$b.Id).Trim() } }
                Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue
            }
        } catch {}
        # 3) Agora: está na tomada? carregando a quanto?
        try {
            $bs = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction Stop)[0]
            if ($bs) { $r.Agora = @{ Tomada = [bool]$bs.PowerOnline; Carregando = [bool]$bs.Charging; Taxa = [int]$bs.ChargeRate; Gasto = [int]$bs.DischargeRate; Volts = [double]$bs.Voltage / 1000 } }
        } catch {}
        try { $wb = @(Get-CimInstance Win32_Battery -ErrorAction Stop); if (-not $wb.Count) { $r.TemBateria = $false } else { $r.Pct = [int]$wb[0].EstimatedChargeRemaining } } catch {}
        try { $t = @(Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | ForEach-Object { ($_.CurrentTemperature / 10) - 273.15 }); if ($t.Count) { $r.Temp = [int]($t | Measure-Object -Maximum).Maximum } } catch {}
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-AnaliseEnergia {
    $o = $script:UI
    if ($script:EnergiaRodando) { return }
    $script:EnergiaRodando = $true
    $o.BtnEnergia.IsEnabled = $false
    $o.TxtEnergiaStatus.Text = 'Lendo o histórico de energia e o relatório da bateria (uns 10 segundos)...'
    $o.TxtEnergiaStatus.Visibility = 'Visible'
    foreach ($e in @($o.EnergiaGrade, $o.EnergiaVeredito)) { $e.Visibility = 'Collapsed' }
    $o.EnergiaLista.Children.Clear()
    Start-Async -Work $script:WorkEnergia -Done {
        param($r)
        $script:EnergiaRodando = $false
        $o = $script:UI
        $o.BtnEnergia.IsEnabled = $true; $o.BtnEnergia.Content = 'Analisar de novo'
        $o.TxtEnergiaStatus.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $o.TxtEnergiaVeredito.Text = 'Não consegui ler os dados de energia: ' + $(if ($r) { $r.Erro } else { 'a análise parou no meio' }) + '.'
            $o.EnergiaVeredito.Visibility = 'Visible'; return
        }
        try { Show-AnaliseEnergia $r } catch { Write-ErroLog ('Energia: ' + $_.Exception.Message) }
    }
}

function Show-AnaliseEnergia($r) {
    $o = $script:UI
    if (-not $r.TemBateria) {
        $o.TxtEnergiaVeredito.Text = 'Este PC não tem bateria (é de mesa ou está sem ela), então não há troca entre tomada e bateria para analisar.'
        $o.EnergiaVeredito.Visibility = 'Visible'; return
    }
    # Quedas da tomada e quanto tempo levou para voltar
    $t = @($r.Trocas); $quedas = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $t.Count; $i++) {
        if ($t[$i].Ac) { continue }
        $volta = $null
        for ($j = $i + 1; $j -lt $t.Count; $j++) { if ($t[$j].Ac) { $volta = ($t[$j].T - $t[$i].T).TotalSeconds; break } }
        [void]$quedas.Add(@{ T = $t[$i].T; Volta = $volta; Pct = $t[$i].Pct })
    }
    $rapidas = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -le 15 })
    $medias = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -gt 15 -and $_.Volta -le 180 })
    $suspeitas = $rapidas.Count + $medias.Count
    $hoje = @($quedas | Where-Object { $_.T -ge (Get-Date).Date -and $null -ne $_.Volta -and $_.Volta -le 180 }).Count
    $saude = $null
    if ($r.Bateria -and $r.Bateria.Projeto -gt 0 -and $r.Bateria.Atual -gt 0) { $saude = [int](100 * $r.Bateria.Atual / $r.Bateria.Projeto) }

    # Cartões
    $g = $o.EnergiaGrade; $g.Children.Clear()
    $eQ = 'ok'; if ($suspeitas -ge 5) { $eQ = 'ruim' } elseif ($suspeitas -gt 0) { $eQ = 'atencao' }
    [void]$g.Children.Add((New-CartaoPerda 'Quedas da tomada (7 dias)' ([string]$suspeitas) $(if ($hoje) { '· ' + $hoje + ' hoje' } else { '' }) $eQ))
    $eS = 'info'; $vS = '—'
    if ($null -ne $saude) { $vS = [string]$saude; $eS = 'ok'; if ($saude -lt 50) { $eS = 'ruim' } elseif ($saude -lt 70) { $eS = 'atencao' } }
    [void]$g.Children.Add((New-CartaoPerda 'Saúde da bateria' $vS '%' $eS))
    $vC = '—'; $eC = 'info'
    if ($r.Agora) {
        if ($r.Agora.Tomada -and $r.Agora.Taxa -gt 0) { $vC = '{0:N1}' -f ($r.Agora.Taxa / 1000); $eC = 'ok' }
        elseif ($r.Agora.Tomada) { $vC = '0'; $eC = $(if ($r.Pct -ge 95) { 'ok' } else { 'atencao' }) }
        else { $vC = 'na bateria'; $eC = 'info' }
    }
    [void]$g.Children.Add((New-CartaoPerda 'Carregando agora' $vC $(if ($vC -match '^[0-9]') { 'W' } else { '' }) $eC))
    $vT = '—'; $eT = 'info'; if ($r.Temp) { $vT = [string]$r.Temp; $eT = 'ok'; if ($r.Temp -ge 90) { $eT = 'ruim' } elseif ($r.Temp -ge 80) { $eT = 'atencao' } }
    [void]$g.Children.Add((New-CartaoPerda 'Temperatura' $vT '°C' $eT))
    $g.Visibility = 'Visible'

    # As últimas quedas, com o tempo que a tomada levou para voltar
    $lista = $o.EnergiaLista; $lista.Children.Clear()
    $ult = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -le 180 } | Select-Object -Last 8)
    if ($ult.Count) {
        $cab = New-Tb 'Últimas quedas da tomada' 12 'SemiBold' '#7D8594'; $cab.Margin = '0,6,0,4'
        [void]$lista.Children.Add($cab)
        for ($k = $ult.Count - 1; $k -ge 0; $k--) {
            $q = $ult[$k]
            $dur = $(if ($q.Volta -lt 60) { ('{0:N0} s' -f $q.Volta) } else { ('{0:N1} min' -f ($q.Volta / 60)) })
            $txt = $q.T.ToString('dd/MM HH:mm:ss') + '   ·   voltou em ' + $dur + $(if ($null -ne $q.Pct) { '   ·   bateria em ' + $q.Pct + '%' } else { '' })
            $tb = New-Tb $txt 13 'Normal' $(if ($q.Volta -le 15) { '#F0616D' } else { '#F0B429' })
            $tb.Margin = '0,2,0,2'
            [void]$lista.Children.Add($tb)
        }
    }

    # Veredito
    $l = New-Object System.Collections.ArrayList; $cor = '#3DD68C'
    if ($suspeitas -eq 0) {
        [void]$l.Add('Nos últimos 7 dias o Windows não registrou nenhuma queda rápida da tomada.')
        if (-not $t.Count) { [void]$l.Add('(Este PC não guardou o histórico de trocas. Se o problema acontecer de novo, rode a análise logo depois.)') }
    } elseif ($rapidas.Count -ge $medias.Count) {
        $cor = '#F0616D'
        [void]$l.Add(('Mais provável: MAU CONTATO. Em {0} das {1} quedas a tomada voltou em menos de 15 segundos, sinal de que a energia falha por um instante e volta: cabo, plugue ou a entrada de energia do notebook.' -f $rapidas.Count, $suspeitas))
        [void]$l.Add('Para confirmar: com o notebook ligado na tomada, mexa devagar o plugue na entrada e depois o cabo perto do carregador. Se trocar para bateria quando mexe, achou o ponto. Se for na entrada do notebook (o plugue fica frouxo), é conserto de assistência; se for no cabo, troque o carregador.')
    } else {
        $cor = '#F0B429'
        [void]$l.Add(('Mais provável: O CARREGADOR ESTÁ SE DESLIGANDO SOZINHO. Em {0} das {1} quedas a tomada levou de 15 segundos a 3 minutos para voltar: é o tempo de um carregador que se protege por calor ou por carga demais e depois religa.' -f $medias.Count, $suspeitas))
        [void]$l.Add('Para confirmar: deixe o carregador em lugar ventilado (fora do tapete, da cama ou de baixo do notebook), não carregue o celular pelo notebook enquanto usa, e veja se para. Se continuar, teste com outro carregador original de mesma potência.')
    }
    if ($suspeitas -gt 0) { [void]$l.Add('Carregar o celular pela USB do notebook soma até uns 10 W ao que o carregador precisa entregar. Com o PC exigindo bastante, um carregador no limite (ou já cansado) desarma.') }
    if ($null -ne $saude) {
        if ($saude -lt 50) { [void]$l.Add(('A bateria está gasta: guarda só {0}% da carga de quando era nova ({1} ciclos). Não causa a troca de tomada, mas faz a carga cair rápido; vale trocar.' -f $saude, $r.Bateria.Ciclos)) }
        elseif ($saude -lt 70) { [void]$l.Add(('A bateria já perdeu parte da capacidade: guarda {0}% da carga original.' -f $saude)) }
        else { [void]$l.Add(('A bateria está bem: guarda {0}% da carga original.' -f $saude)) }
    }
    if ($r.Agora -and $r.Agora.Tomada -and $r.Agora.Taxa -eq 0 -and $r.Pct -lt 90) { [void]$l.Add('Agora mesmo está na tomada, mas não está carregando (bateria abaixo de 90%). Se a ASUS estiver com o limite de carga ligado (MyASUS > Modo de cuidado da bateria), isso é normal; se não, é sinal de carregador fraco ou com defeito.') }
    if ($suspeitas -gt 0) { [void]$l.Add('Se trocar o carregador e mexer no plugue não mudarem nada, aí sim o problema pode estar na placa (no circuito de carga). Leve a uma assistência com este resultado.') }
    $o.TxtEnergiaVeredito.Text = ($l -join "`n`n"); $o.TxtEnergiaVeredito.Foreground = Brush $cor
    $o.EnergiaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Energia: {0} quedas suspeitas em 7 dias ({1} rápidas, {2} médias) | saúde da bateria {3}% | carregando {4}' -f $suspeitas, $rapidas.Count, $medias.Count, $saude, $vC)
}

$script:UI.BtnEnergia.Add_Click({ Start-AnaliseEnergia })
Add-Etapa '07ye_energia'

# ================================================================
#  ACELERAR A INTERNET (página Rede e ping)
#  Mostra o que segura a internet dentro de casa e corrige o que é do Windows:
#  VPN na rota, Wi-Fi fraco ou em 2,4 GHz, downloads escondidos (BITS),
#  Wi-Fi economizando energia na tomada e o ajuste automático do TCP desligado.
#  Compara o último teste de velocidade com o plano contratado.
# ================================================================
$script:WifiSub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'
$script:WifiSet = '12bbebe6-58d6-4636-95bb-3217ef867c1a'

$script:WorkAcelerar = {
    param($a)
    $r = @{ Vpn = $null; Cabo = $false; Wifi = $null; Bits = 0; TcpAuto = ''; WifiEco = $null; Erro = $null }
    try {
        # VPN: por qual placa a internet sai de verdade
        $padrao = 'VPN|TAP-|WireGuard|Wintun|OpenVPN|Fortinet|AnyConnect|McAfee|Norton|Proton|Kaspersky|Surfshark|Nord'
        try {
            $alias = [string](@(Find-NetRoute -RemoteIPAddress '1.1.1.1' -ErrorAction Stop) | Where-Object { $_.InterfaceAlias } | Select-Object -First 1).InterfaceAlias
            if ($alias) {
                $ad = Get-NetAdapter -Name $alias -ErrorAction SilentlyContinue
                $desc = [string]$ad.InterfaceDescription + ' ' + $alias
                if ($desc -match $padrao) { $r.Vpn = $alias }
                elseif ([string]$ad.PhysicalMediaType -match '802\.3') { $r.Cabo = $true }
            }
        } catch {}
        # Wi-Fi: sinal, canal (acima de 14 é 5 GHz) e velocidade do link
        try {
            $w = (netsh wlan show interfaces) -join "`n"
            if ($w -match '(?m)^\s*(Estado|State)\s*:\s*(conectado|connected)') {
                $wf = @{}
                if ($w -match '(?m)^\s*(Sinal|Signal)\s*:\s*(\d+)%') { $wf.Sinal = [int]$Matches[2] }
                if ($w -match '(?m)^\s*(Canal|Channel)\s*:\s*(\d+)') { $wf.Canal = [int]$Matches[2] }
                if ($w -match '(?m)^\s*(Taxa de recep\S*|Receive rate)\s*\(Mbps\)\s*:\s*([\d.,]+)') { $wf.Link = [double]($Matches[2] -replace ',', '.') }
                $r.Wifi = $wf
            }
        } catch {}
        # Downloads escondidos (Windows Update, lojas e outros usam o BITS)
        try { $r.Bits = @(Get-BitsTransfer -AllUsers -ErrorAction Stop | Where-Object { [string]$_.JobState -match 'Transferring|Connecting' }).Count } catch {}
        # Ajuste automático do TCP (quanto dado vem de uma vez num download)
        try { $r.TcpAuto = [string](Get-NetTCPSetting -SettingName Internet -ErrorAction Stop).AutoTuningLevelLocal } catch {}
        # Wi-Fi economizando energia na tomada (0 = desempenho máximo)
        try {
            $q = (powercfg /q SCHEME_CURRENT $a.Sub $a.Set 2>$null | Out-String)
            $m = [regex]::Matches($q, '0x([0-9a-fA-F]{8})')
            if ($m.Count -ge 2) { $r.WifiEco = [Convert]::ToInt32($m[$m.Count - 2].Groups[1].Value, 16) }
        } catch {}
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-Acelerar {
    $o = $script:UI
    if ($script:AcelRodando) { return }
    $plano = 0; [void][int]::TryParse(($o.TxtPlano.Text -replace '[^\d]', ''), [ref]$plano)
    if ($plano -gt 0) { Set-Config 'plano_mbps' ([string]$plano) }
    $script:AcelRodando = $true; $o.BtnAcelerar.IsEnabled = $false
    $o.TxtAcelStatus.Text = 'Verificando a conexão...'; $o.TxtAcelStatus.Visibility = 'Visible'
    $o.AcelLista.Children.Clear()
    Start-Async -Work $script:WorkAcelerar -Arg @{ Sub = $script:WifiSub; Set = $script:WifiSet } -Done {
        param($r)
        $script:AcelRodando = $false
        $o = $script:UI; $o.BtnAcelerar.IsEnabled = $true; $o.BtnAcelerar.Content = 'Verificar de novo'; $o.TxtAcelStatus.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) { [void]$o.AcelLista.Children.Add((New-Tb ('Não consegui verificar: ' + $(if ($r) { $r.Erro } else { 'parou no meio' })) 13 'Normal' '#F0616D')); return }
        try { Show-Acelerar $r } catch { Write-ErroLog ('Acelerar: ' + $_.Exception.Message) }
    }
}

# Uma linha: ícone de estado, título, explicação e, se der para corrigir, um botão
function Add-LinhaAcel([string]$Estado, [string]$Titulo, [string]$Texto, [string]$Botao, [scriptblock]$Acao) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $icones = @{ ok = [string][char]0xE73E; atencao = [string][char]0xE7BA; ruim = [string][char]0xEA39; info = [string][char]0xE946 }
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,8,0,8'
    foreach ($w in @('Auto', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; [void]$g.ColumnDefinitions.Add($c) }
    $ic = New-Tb $icones[$Estado] 15 'Normal' $cores[$Estado]; $ic.FontFamily = $script:W.FindResource('Icones'); $ic.Margin = '0,2,12,0'; $ic.VerticalAlignment = 'Top'
    $sp = New-Object Windows.Controls.StackPanel; [Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-Tb $Titulo 13.5 'SemiBold'))
    $t2 = New-Tb $Texto 12.5 'Normal' '#8B93A1'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'; [void]$sp.Children.Add($t2)
    [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
    if ($Botao -and $Acao) { $b = New-Btn $Botao $false $null $Acao; $b.Margin = '16,0,0,0'; $b.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($b, 2); [void]$g.Children.Add($b) }
    [void]$script:UI.AcelLista.Children.Add($g)
}

function Show-Acelerar($r) {
    $o = $script:UI; $o.AcelLista.Children.Clear()
    $plano = [int](Get-Config 'plano_mbps' '0')
    # Último teste de velocidade comparado com o plano
    $u = $null; if (Test-Path $script:ArqVel) { try { $u = @(Import-Csv -LiteralPath $script:ArqVel -Encoding UTF8 | Select-Object -Last 1)[0] } catch {} }
    if ($u) {
        $down = 0.0; [void][double]::TryParse(([string]$u.Down -replace ',', '.'), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$down)
        if ($plano -gt 0) {
            $pct = [int](100 * $down / $plano)
            $e = 'ok'; if ($pct -lt 50) { $e = 'ruim' } elseif ($pct -lt 80) { $e = 'atencao' }
            Add-LinhaAcel $e ('Último teste: {0:N0} de {1} Mbps ({2}% do plano)' -f $down, $plano, $pct) $(if ($pct -ge 80) { 'Você está recebendo o que paga. Acima de 80% do plano é o normal no Wi-Fi.' } else { 'Abaixo do esperado. Veja os itens abaixo; se estiver tudo certo e continuar baixo no cabo, é com a operadora.' }) 'Testar agora' { Open-Pagina 'NavVelocidade' }
        } else { Add-LinhaAcel 'info' ('Último teste: {0:N0} Mbps de download' -f $down) 'Preencha "Meu plano" acima e verifique de novo para ver quanto do plano você está recebendo.' 'Testar agora' { Open-Pagina 'NavVelocidade' } }
    } else { Add-LinhaAcel 'info' 'Ainda sem teste de velocidade' 'Faça um teste para comparar com o seu plano.' 'Testar agora' { Open-Pagina 'NavVelocidade' } }
    # VPN
    if ($r.Vpn) { Add-LinhaAcel 'ruim' ('A internet está passando pela VPN (' + $r.Vpn + ')') 'A VPN manda tudo por um servidor longe: neste PC ela já derrubou a velocidade de 221 para 50 Mbps e o ping de 6 para 350 ms. Desligue quando não precisar dela.' $null $null }
    else { Add-LinhaAcel 'ok' 'Sem VPN no caminho' 'A internet sai direto, sem desvio.' $null $null }
    # Conexão
    if ($r.Cabo) { Add-LinhaAcel 'ok' 'Conectado no cabo' 'A forma mais rápida e estável de conexão.' $null $null }
    elseif ($r.Wifi) {
        $wf = $r.Wifi; $banda = $(if ($wf.Canal -gt 14) { '5 GHz' } else { '2,4 GHz' })
        $e = 'ok'; $txt = 'Sinal bom em ' + $banda + '.'
        if ($wf.Sinal -lt 50) { $e = 'ruim'; $txt = 'Sinal fraco (' + $wf.Sinal + '%): o Wi-Fi baixa a velocidade para não perder a conexão. Chegue mais perto do roteador ou use um repetidor ou cabo.' }
        elseif ($banda -eq '2,4 GHz') { $e = 'atencao'; $txt = 'Conectado em 2,4 GHz, que é mais lento e disputado. Se o roteador tiver uma rede 5 GHz (às vezes com "5G" no nome), conecte nela.' }
        if ($wf.Link) { $txt += (' Velocidade do link agora: {0:N0} Mbps.' -f $wf.Link) }
        if ($wf.Link -and $plano -gt 0 -and $wf.Link -lt $plano) { $e = 'atencao'; $txt += ' O link do Wi-Fi está abaixo do seu plano: nessa posição o Wi-Fi não consegue entregar tudo.' }
        Add-LinhaAcel $e ('Wi-Fi: sinal ' + $wf.Sinal + '% em ' + $banda) $txt $null $null
    }
    # Downloads escondidos
    if ($r.Bits -gt 0) { Add-LinhaAcel 'atencao' ([string]$r.Bits + ' download(s) acontecendo por trás') 'O Windows Update ou alguma loja está baixando agora e dividindo a internet. Espere terminar antes de testar ou jogar.' 'Ver otimizações de atualização' { Open-Pagina 'NavTweaks'; $script:UI.TwBusca.Text = 'update' } }
    else { Add-LinhaAcel 'ok' 'Nada baixando por trás' 'Nenhum download escondido do Windows dividindo a internet agora.' $null $null }
    # Ajuste automático do TCP
    if ($r.TcpAuto -and $r.TcpAuto -ne 'Normal') {
        Add-LinhaAcel 'ruim' ('Ajuste automático do TCP: ' + $r.TcpAuto) 'Com ele fora do normal, o Windows limita quanto dado vem de uma vez e o download fica preso abaixo do plano. Costuma ser deixado assim por otimizadores antigos.' 'Voltar ao normal' {
            try { & netsh.exe int tcp set global autotuninglevel=normal | Out-Null; [void](Add-Diario 'Rede' 'Ajuste automático do TCP' 'Voltou ao normal' 'diferente do normal' 'normal' 'ok' $null ''); Show-Toast 'Ajuste automático do TCP de volta ao normal.' 'sucesso'; Start-Acelerar } catch { Show-Toast ('Não consegui mudar: ' + $_.Exception.Message) 'erro' }
        }
    } elseif ($r.TcpAuto) { Add-LinhaAcel 'ok' 'Ajuste automático do TCP: normal' 'O Windows ajusta sozinho o tamanho dos pedaços do download, como deve ser.' $null $null }
    # Wi-Fi economizando energia na tomada
    if (-not $r.Cabo -and $null -ne $r.WifiEco) {
        if ($r.WifiEco -ne 0) {
            Add-LinhaAcel 'atencao' 'Wi-Fi economizando energia na tomada' 'O adaptador "cochila" entre um pacote e outro: o ping varia e a conexão oscila. Na tomada não há motivo para economizar (na bateria continua economizando).' 'Desligar a economia' {
                try {
                    $planos = [regex]::Matches((powercfg /list | Out-String), '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})')
                    foreach ($p in $planos) { & powercfg.exe /setacvalueindex $p.Value $script:WifiSub $script:WifiSet 0 2>$null | Out-Null }
                    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
                    [void](Add-Diario 'Rede' 'Wi-Fi sem economia de energia na tomada' 'Ligado' 'economizando' 'desempenho máximo na tomada' 'ok' $null '')
                    Show-Toast 'Wi-Fi em desempenho máximo na tomada.' 'sucesso'; Start-Acelerar
                } catch { Show-Toast ('Não consegui mudar: ' + $_.Exception.Message) 'erro' }
            }
        } else { Add-LinhaAcel 'ok' 'Wi-Fi em desempenho máximo na tomada' 'O adaptador não economiza energia quando o notebook está carregando.' $null $null }
    }
    # DNS: atalho para o diagnóstico que já existe
    Add-LinhaAcel 'info' 'DNS (sites abrindo mais rápido)' 'O DNS não aumenta o download, mas faz os sites começarem a abrir mais rápido. O diagnóstico da conexão, logo abaixo, testa e sugere o melhor para você.' $null $null
    Write-Log 'INFO' ('Acelerar internet: vpn=' + $r.Vpn + ' cabo=' + $r.Cabo + ' wifi=' + $(if ($r.Wifi) { [string]$r.Wifi.Sinal + '%/canal ' + $r.Wifi.Canal } else { '-' }) + ' bits=' + $r.Bits + ' tcp=' + $r.TcpAuto + ' wifi_eco=' + $r.WifiEco + ' plano=' + $plano)
}

$p0 = [string](Get-Config 'plano_mbps' ''); if ($p0 -and $p0 -ne '0') { $script:UI.TxtPlano.Text = $p0 }
$script:UI.BtnAcelerar.Add_Click({ Start-Acelerar })

# ---------------- Otimizar conexão (um clique) ----------------
# Ajustes da placa de rede pela palavra-chave do driver (não depende do idioma); só os que a placa tem
# e só com valores que o próprio driver aceita. Os valores originais ficam guardados para desfazer.
$script:AjustesPlaca = @(
    @{ Chave = 'RoamingPreferredBandType'; Valor = '2'; Nome = 'Preferir a rede de 5 GHz'; Tipo = 'wifi' },
    @{ Chave = 'RoamAggressiveness'; Valor = '0'; Nome = 'Sem caçar outra antena (roaming no mínimo)'; Tipo = 'wifi' },
    @{ Chave = 'MIMOPowerSaveMode'; Valor = '3'; Nome = 'Todas as antenas ligadas (sem economia MIMO)'; Tipo = 'wifi' },
    @{ Chave = '*EEE'; Valor = '0'; Nome = 'Sem "Ethernet verde" (economia do cabo)'; Tipo = 'cabo' },
    @{ Chave = 'EEELinkAdvertisement'; Valor = '0'; Nome = 'Sem "Ethernet verde" (economia do cabo)'; Tipo = 'cabo' },
    @{ Chave = 'GreenEthernet'; Valor = '0'; Nome = 'Sem "Ethernet verde" (economia do cabo)'; Tipo = 'cabo' }
)
$script:WorkOtimRede = {
    param($a)
    $r = @{ Feitos = @(); Orig = @(); Erro = $null }
    try {
        # 1) TCP automático
        try { if ([string](Get-NetTCPSetting -SettingName Internet -ErrorAction Stop).AutoTuningLevelLocal -ne 'Normal') { & netsh.exe int tcp set global autotuninglevel=normal | Out-Null; $r.Feitos += 'Ajuste automático do TCP de volta ao normal (download sem limite)'; $r.Orig += @{ Tipo = 'tcp' } } } catch {}
        # 2) Wi-Fi sem economia na tomada, em todos os planos de energia
        try {
            $planos = [regex]::Matches((powercfg /list | Out-String), '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})')
            $mudou = $false
            foreach ($p in $planos) {
                $m = [regex]::Matches((powercfg /q $p.Value $a.Sub $a.Set 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
                if ($m.Count -ge 2) {
                    $v = [Convert]::ToInt32($m[$m.Count - 2].Groups[1].Value, 16)
                    if ($v -ne 0) { & powercfg.exe /setacvalueindex $p.Value $a.Sub $a.Set 0 2>$null | Out-Null; $r.Orig += @{ Tipo = 'energia'; Plano = $p.Value; Valor = $v }; $mudou = $true }
                }
            }
            & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
            if ($mudou) { $r.Feitos += 'Wi-Fi em desempenho máximo na tomada (ping mais estável)' }
        } catch {}
        # 3) Ajustes da placa (Wi-Fi e cabo), um driver de cada vez
        $placas = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Bluetooth|Virtual|VPN' })
        foreach ($pl in $placas) {
            $ehWifi = ([string]$pl.PhysicalMediaType -match '802\.11|Native 802' -or $pl.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|802\.11')
            $props = @(Get-NetAdapterAdvancedProperty -Name $pl.Name -AllProperties -ErrorAction SilentlyContinue)
            foreach ($aj in $a.Ajustes) {
                if (($aj.Tipo -eq 'wifi') -ne $ehWifi) { continue }
                $pr = $props | Where-Object { $_.RegistryKeyword -eq $aj.Chave } | Select-Object -First 1
                if (-not $pr) { continue }
                $atual = [string]@($pr.RegistryValue)[0]
                if ($atual -eq $aj.Valor) { continue }
                if ($pr.ValidRegistryValues -and (@($pr.ValidRegistryValues) -notcontains $aj.Valor)) { continue }
                try {
                    Set-NetAdapterAdvancedProperty -Name $pl.Name -RegistryKeyword $aj.Chave -RegistryValue $aj.Valor -NoRestart -ErrorAction Stop
                    $r.Orig += @{ Tipo = 'placa'; Placa = $pl.Name; Chave = $aj.Chave; Valor = $atual }
                    $r.Feitos += ($aj.Nome + ' (' + $pl.Name + ')')
                    $r.Reiniciar += @($pl.Name)
                } catch {}
            }
        }
        foreach ($n in @($r.Reiniciar | Select-Object -Unique)) { try { Restart-NetAdapter -Name $n -Confirm:$false -ErrorAction Stop } catch {} }
        # 4) Cache de DNS limpo
        try { Clear-DnsClientCache -ErrorAction Stop; $r.Feitos += 'Cache de DNS limpo (sites que travavam para abrir)' } catch {}
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-OtimRede {
    $o = $script:UI
    if ($script:OtimRedeRodando) { return }
    $script:OtimRedeRodando = $true; $o.BtnOtimRede.IsEnabled = $false; $o.BtnAcelerar.IsEnabled = $false
    $o.TxtAcelStatus.Text = 'Otimizando a conexão. O Wi-Fi pode cair por alguns segundos e voltar sozinho...'; $o.TxtAcelStatus.Visibility = 'Visible'
    Start-Async -Work $script:WorkOtimRede -Arg @{ Sub = $script:WifiSub; Set = $script:WifiSet; Ajustes = $script:AjustesPlaca } -Done {
        param($r)
        $script:OtimRedeRodando = $false
        $o = $script:UI; $o.BtnOtimRede.IsEnabled = $true; $o.BtnAcelerar.IsEnabled = $true; $o.TxtAcelStatus.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) { Show-Toast ('Não consegui otimizar: ' + $(if ($r) { $r.Erro } else { 'parou no meio' })) 'erro'; return }
        $feitos = @($r.Feitos)
        if (@($r.Orig).Count) {
            # Guarda os originais (soma com os de antes, sem perder o primeiro valor de cada ajuste)
            $ant = @(); try { $ant = @((Get-Config 'rede_orig' '[]') | ConvertFrom-Json) } catch {}
            $tudo = @($ant) + @($r.Orig | ForEach-Object { [pscustomobject]$_ })
            Set-Config 'rede_orig' (ConvertTo-Json @($tudo) -Compress -Depth 3)
            [void](Add-Diario 'Rede' 'Otimizar conexão' 'Aplicado' 'padrão do Windows e do driver' (($feitos | Where-Object { $_ -notmatch 'DNS' }) -join '; ') 'ok' $null '')
        }
        $txt = $(if ($feitos.Count) { 'Pronto. O que foi feito:' + "`n• " + ($feitos -join "`n• ") } else { 'A sua conexão já estava com tudo no lugar: não havia nada para mudar.' })
        $o.TxtOtimRede.Text = $txt; $o.TxtOtimRede.Foreground = Brush '#ECEEF2'
        $o.BtnDesfazerRede.Visibility = $(if ((Get-Config 'rede_orig' '[]') -ne '[]') { 'Visible' } else { 'Collapsed' })
        $o.OtimRedeLinha.Visibility = 'Visible'
        Write-Log 'INFO' ('Otimizar conexão: ' + ($feitos -join ' | '))
        Show-Toast 'Conexão otimizada.' 'sucesso'
        Start-Acelerar
    }
}

$script:WorkDesfazRede = {
    param($a)
    $placas = @()
    foreach ($x in $a.Orig) {
        try {
            if ($x.Tipo -eq 'energia') { & powercfg.exe /setacvalueindex $x.Plano $a.Sub $a.Set $x.Valor 2>$null | Out-Null }
            elseif ($x.Tipo -eq 'placa') { Set-NetAdapterAdvancedProperty -Name $x.Placa -RegistryKeyword $x.Chave -RegistryValue $x.Valor -NoRestart -ErrorAction Stop; $placas += $x.Placa }
            # 'tcp': o normal é o padrão do Windows, não volta ao valor limitado
        } catch {}
    }
    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
    foreach ($n in @($placas | Select-Object -Unique)) { try { Restart-NetAdapter -Name $n -Confirm:$false -ErrorAction Stop } catch {} }
    return $true
}
function Undo-OtimRede {
    $orig = @(); try { $orig = @((Get-Config 'rede_orig' '[]') | ConvertFrom-Json) } catch {}
    if (-not $orig.Count) { return }
    $script:UI.BtnDesfazerRede.IsEnabled = $false
    $script:UI.TxtOtimRede.Text = 'Desfazendo. O Wi-Fi pode cair por alguns segundos...'
    $lista = @($orig | ForEach-Object { @{ Tipo = [string]$_.Tipo; Plano = [string]$_.Plano; Valor = [string]$_.Valor; Placa = [string]$_.Placa; Chave = [string]$_.Chave } })
    Start-Async -Work $script:WorkDesfazRede -Arg @{ Orig = $lista; Sub = $script:WifiSub; Set = $script:WifiSet } -Done {
        param($r)
        Set-Config 'rede_orig' '[]'
        [void](Add-Diario 'Rede' 'Otimizar conexão' 'Desfeito' 'otimizado' 'valores originais do driver' 'ok' $null '')
        $script:UI.TxtOtimRede.Text = 'Desfeito: a placa de rede e o Wi-Fi voltaram aos valores de antes.'
        $script:UI.BtnDesfazerRede.IsEnabled = $true; $script:UI.BtnDesfazerRede.Visibility = 'Collapsed'
        Show-Toast 'Ajustes de rede desfeitos.' 'sucesso'
    }
}

$script:UI.BtnOtimRede.Add_Click({ Start-OtimRede })
$script:UI.BtnDesfazerRede.Add_Click({ Undo-OtimRede })
if ((Get-Config 'rede_orig' '[]') -ne '[]') { $script:UI.OtimRedeLinha.Visibility = 'Visible'; $script:UI.TxtOtimRede.Text = 'A conexão está otimizada pelo Cloud Boost.' }
Add-Etapa '07yf_acelerar'

# ================================================================
#  INPUT LAG (página própria)
#  Os ajustes de atraso de entrada à vista, separados em Mouse, Teclado e
#  Tela e sistema. As chaves usam os mesmos ajustes das Otimizações (ligar
#  aqui aparece ligado lá). Mais a taxa de atualização da tela no máximo.
# ================================================================
$script:GruposInputLag = @(
    @{ T = 'Mouse'; Ids = @('mouse_accel', 'mouse_fila') },
    @{ T = 'Teclado'; Ids = @('teclado_rapido', 'teclas_aderencia') },
    @{ T = 'Tela e sistema'; Ids = @('fse', 'hags', 'gamedvr', 'modo_jogo', 'janela_otimizada', 'win32prio', 'prioridade_jogos', 'responsividade', 'power_throttling') }
)

function Show-InputLag {
    $o = $script:UI
    Update-TaxaTela
    $p = $o.InputLagPainel; $p.Children.Clear()
    foreach ($gr in $script:GruposInputLag) {
        $tws = @($gr.Ids | ForEach-Object { Get-Tweak $_ } | Where-Object { $_ })
        if (-not $tws.Count) { continue }
        $card = New-Card
        $lista = New-Object Windows.Controls.StackPanel
        $ligados = @($tws | Where-Object { Test-Tweak $_ }).Count
        $cab = New-Object Windows.Controls.DockPanel
        $cont = New-Tb ('{0} de {1} ligados' -f $ligados, $tws.Count) 12 'SemiBold' $(if ($ligados -eq $tws.Count) { '#3DD68C' } else { '#8B93A1' })
        [Windows.Controls.DockPanel]::SetDock($cont, 'Right'); $cont.VerticalAlignment = 'Center'
        $tit = New-Object Windows.Controls.TextBlock; $tit.Text = $gr.T; $tit.Style = $script:W.FindResource('Secao')
        [void]$cab.Children.Add($cont); [void]$cab.Children.Add($tit)
        [void]$lista.Children.Add($cab)
        foreach ($t in $tws) {
            [void]$lista.Children.Add((New-Separador))
            $g = New-Linha
            $esq = New-Object Windows.Controls.StackPanel; $esq.Margin = '0,0,24,0'
            [void]$esq.Children.Add((New-Tb $t.Nome 14.5 'SemiBold'))
            $d = New-Tb $t.Desc 12.5 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'; $d.TextWrapping = 'Wrap'
            [void]$esq.Children.Add($d)
            $tg = New-Object Windows.Controls.CheckBox
            $tg.Style = $script:W.FindResource('Toggle'); $tg.VerticalAlignment = 'Center'; $tg.Tag = $t.Id
            $tg.IsChecked = (Test-Tweak $t)
            $tg.Add_Click({
                $tw = Get-Tweak $this.Tag
                if ($this.IsChecked -and $tw.Risco -and -not (Confirmar $tw.Risco ('Ligar "' + $tw.Nome + '"?') 'Ligar mesmo assim')) { $this.IsChecked = $false; return }
                try {
                    if ($this.IsChecked) { Invoke-Tweak $tw; Set-Status ('Aplicado: ' + $tw.Nome) } else { Undo-Tweak $tw; Set-Status ('Desfeito: ' + $tw.Nome) }
                } catch { Set-Status ('Erro: ' + $_.Exception.Message) }
                $this.IsChecked = (Test-Tweak $tw)
                # Mantém a página Otimizações em dia
                if ($script:ToggleTweak -and $script:ToggleTweak[$tw.Id]) { $script:ToggleTweak[$tw.Id].IsChecked = $this.IsChecked }
                Update-Score | Out-Null
                if ($tw.Reiniciar) { Set-Status ($script:UI.TxtStatus.Text + '  (reinicie para valer)') }
            })
            [Windows.Controls.Grid]::SetColumn($tg, 1)
            [void]$g.Children.Add($esq); [void]$g.Children.Add($tg)
            [void]$lista.Children.Add($g)
        }
        $card.Child = $lista
        [void]$p.Children.Add($card)
    }
}

# Taxa de atualização: a tela pode estar abaixo do que aceita (muita gente joga a 60 Hz sem saber)
function Update-TaxaTela {
    $o = $script:UI
    $i = $null; try { $i = [Misa.Tela]::Info() } catch {}
    if (-not $i -or $i[0] -le 0) { $o.TxtHz.Text = 'Não consegui ler a taxa de atualização desta tela.'; $o.BtnHzMax.Visibility = 'Collapsed'; return }
    $o.TxtHzTitulo.Text = ('Taxa de atualização: {0} Hz' -f $i[0])
    if ($i[1] -gt $i[0]) {
        $o.TxtHz.Text = ('A sua tela aceita até {0} Hz nesta resolução ({1}×{2}), mas está em {3} Hz. Usar o máximo é o ajuste de input lag que mais se sente: a imagem atualiza mais vezes por segundo e cada movimento aparece antes.' -f $i[1], $i[2], $i[3], $i[0])
        $o.TxtHz.Foreground = Brush '#F0B429'
        $o.BtnHzMax.Content = ('Usar {0} Hz' -f $i[1]); $o.BtnHzMax.Tag = $i[1]; $o.BtnHzMax.Visibility = 'Visible'
    } else {
        $o.TxtHz.Text = ('A tela já está na taxa máxima que aceita nesta resolução ({0}×{1}).' -f $i[2], $i[3])
        $o.TxtHz.Foreground = Brush '#3DD68C'
        $o.BtnHzMax.Visibility = 'Collapsed'
    }
}

$script:UI.BtnHzMax.Add_Click({
    $novo = [int]$this.Tag
    $antes = 0; try { $antes = ([Misa.Tela]::Info())[0] } catch {}
    $r = -1; try { $r = [Misa.Tela]::Definir($novo) } catch {}
    if ($r -eq 0) {
        [void](Add-Diario 'Tela' 'Taxa de atualização' 'Trocada' ([string]$antes + ' Hz') ([string]$novo + ' Hz') 'ok' $null 'Para voltar: Configurações > Sistema > Tela > Tela avançada.')
        Show-Toast ('Tela em ' + $novo + ' Hz.') 'sucesso'
        Write-Log 'INFO' ('Taxa de atualização: ' + $antes + ' -> ' + $novo + ' Hz')
    } else { Show-Toast 'O Windows não aceitou essa taxa nesta tela.' 'erro'; Write-Log 'AVISO' ('Taxa de atualização: ChangeDisplaySettings devolveu ' + $r) }
    Update-TaxaTela
})
Add-Etapa '07yg_inputlag'

# ================================================================
#  VISUAL APPLE (LIQUID GLASS)
#  Barra lateral de vidro flutuando sobre o conteúdo, janela com o material translúcido
#  do Windows 11 (Mica) e barra de título escura. Desligado, fica o visual clássico.
# ================================================================
$script:MicaLigada = $false

function Set-VisualApple {
    $o = $script:UI
    if ($script:Estilo -ne 'apple') { return }
    # Barra lateral solta das bordas, com cantos redondos, filete de luz e sombra suave
    $o.Menu.Margin = '10,10,2,10'
    $o.Menu.CornerRadius = 18
    $o.MenuFundo.CornerRadius = 18
    $o.Menu.BorderThickness = 1
    $o.Menu.BorderBrush = $script:BC.ConvertFromString('#24FFFFFF')
    $sombra = New-Object Windows.Media.Effects.DropShadowEffect
    $sombra.BlurRadius = 26; $sombra.ShadowDepth = 4; $sombra.Direction = 270; $sombra.Opacity = 0.32; $sombra.Color = [Windows.Media.Colors]::Black
    $sombra.RenderingBias = 'Performance'
    $o.Menu.Effect = $sombra
    $o.BordaRolagem.Visibility = 'Visible'
    # Modos: bandeja segmentada
    $o.ModosBandeja.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'C_0B0C0F')
    $o.ModosBandeja.CornerRadius = 18; $o.ModosBandeja.Padding = '4'
    $o.ModosGrade.Margin = '0'
    $st = $script:W.FindResource('ModoApple')
    foreach ($n in @('ModoEconomia', 'ModoEquilibrio', 'ModoDesempenho', 'ModoTurbo', 'ModoGamer')) { $o[$n].Style = $st }
}

# Chamado quando a janela ganha o identificador do Windows (antes de aparecer)
function Set-VidroJanela {
    try {
        $h = (New-Object Windows.Interop.WindowInteropHelper $script:W).Handle
        if ($h -eq [IntPtr]::Zero) { return }
        [void][Misa.Vidro]::TituloEscuro($h)
        if ($script:Estilo -ne 'apple' -or (Get-Config 'mica' '1') -ne '1') { return }
        $build = 0; try { $build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuildNumber } catch {}
        if ($build -lt 22621) { return }
        $fonte = [Windows.Interop.HwndSource]::FromHwnd($h)
        $fonte.CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
        if ([Misa.Vidro]::Mica($h, 2)) {
            $script:MicaLigada = $true
            $script:W.Background = [Windows.Media.Brushes]::Transparent
            # O fundo continua com a cor do tema, só um pouco transparente: o vidro aparece por trás
            $script:UI.FundoJanela.Opacity = 0.84
            $script:UI.MenuFundo.Opacity = 0.7
            Write-Log 'INFO' ('Visual Apple: vidro (Mica) ligado, build ' + $build)
        } else {
            $fonte.CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Black
            Write-Log 'AVISO' 'Visual Apple: o Windows não aceitou o vidro (Mica); seguindo com fundo sólido'
        }
    } catch { Write-Log 'AVISO' ('Visual Apple: ' + $_.Exception.Message) }
}

Set-VisualApple
if ($script:Estilo -eq 'pixel') { Set-DesenhosPixel }
$script:W.Add_SourceInitialized({ Set-VidroJanela })

# Volta a barra lateral e a janela para o visual clássico (sem reabrir o app)
function Set-VisualClassico {
    $o = $script:UI
    $o.Menu.Margin = '0'; $o.Menu.CornerRadius = 0; $o.MenuFundo.CornerRadius = 0
    $o.Menu.BorderThickness = '0,0,1,0'; $o.Menu.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_1D2026')
    $o.Menu.Effect = $null
    $o.BordaRolagem.Visibility = 'Collapsed'
    $o.ModosBandeja.Background = $null; $o.ModosBandeja.Padding = '0'; $o.ModosGrade.Margin = '0'
    $st = $script:W.FindResource('Modo')
    foreach ($n in @('ModoEconomia', 'ModoEquilibrio', 'ModoDesempenho', 'ModoTurbo', 'ModoGamer')) { $o[$n].Style = $st }
    if ($script:MicaLigada) {
        try {
            $h = (New-Object Windows.Interop.WindowInteropHelper $script:W).Handle
            [void][Misa.Vidro]::Mica($h, 1)
            [Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Black
        } catch {}
        $script:W.SetResourceReference([Windows.Controls.Control]::BackgroundProperty, 'C_0E1013')
        $o.FundoJanela.Opacity = 1; $o.MenuFundo.Opacity = 1
        $script:MicaLigada = $false
    }
}

function Switch-Estilo([string]$Novo) {
    if ($Novo -eq $script:Estilo) { return }
    # O pixel art troca fontes e cantos da tela inteira: precisa reabrir o app (entrando ou saindo dele)
    if ($Novo -eq 'pixel' -or $script:Estilo -eq 'pixel') {
        if ($Novo -eq 'pixel' -and -not (Test-FontesPixel)) {
            $script:UI.TxtEstiloInfo.Text = 'Baixando as fontes do pixel art (uns 110 KB)...'
            Start-Async -Work $script:WorkFontes -Arg @{ Dir = $script:DirFontes; Fontes = $script:FontesPixel; Base = $script:BaseFontes } -Done {
                param($r)
                if ($r -and $r.Ok) { Set-EstiloReabrir 'pixel' }
                else {
                    $e = 'sem internet?'; if ($r -and $r.Erro) { $e = $r.Erro }
                    $script:UI.TxtEstiloInfo.Text = 'Não consegui baixar as fontes (' + $e + '). Tente de novo mais tarde.'
                    Write-Log 'AVISO' ('Fontes do pixel art: ' + $e)
                    Set-PilulaEstilo
                }
            }
            return
        }
        Set-EstiloReabrir $Novo
        return
    }
    $script:Estilo = $Novo
    Set-Config 'estilo' $Novo
    $script:Destaques['cloud'] = $(if ($Novo -eq 'apple') { @('0A84FF', '409CFF', '0A84FF', '0A84FF', 'FFFFFF') } else { @('2F8CFF', '58A9FF', '5BD8FF', '1F6FE6', '04121F') })
    if ($Novo -eq 'apple') { Set-VisualApple; Set-VidroJanela } else { Set-VisualClassico }
    # As cores mudam com a mesma animação da troca de modo
    Switch-Tema $script:TemaAtivo $script:DestaqueAtivo
    Write-Log 'INFO' ('Estilo do app trocado para ' + $Novo + ' (sem reabrir)')
}
function Set-EstiloReabrir([string]$Novo) {
    Set-Config 'estilo' $Novo
    Write-Log 'INFO' ('Estilo do app trocado para ' + $Novo + ' (reabrindo)')
    $script:UI.TxtEstiloInfo.Text = 'Trocando o estilo: o Cloud Boost vai reabrir em um segundo.'
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(900)
    $t.Add_Tick({ $this.Stop(); Restart-App $false })
    $t.Start()
}
function Set-PilulaEstilo {
    $o = $script:UI
    $o.EstApple.IsChecked = ($script:Estilo -eq 'apple'); $o.EstClassico.IsChecked = ($script:Estilo -eq 'classico'); $o.EstPixel.IsChecked = ($script:Estilo -eq 'pixel')
}

Set-PilulaEstilo
foreach ($n in @('EstApple', 'EstClassico', 'EstPixel')) { $script:UI[$n].Add_Click({ Switch-Estilo ([string]$this.Tag) }) }

# Paleta do pixel art: troca na hora (só cores)
function Set-PaletaPixel([string]$Nova) {
    if ($Nova -eq $script:PaletaPixel) { return }
    $script:PaletaPixel = $Nova; Set-Config 'pixel_paleta' $Nova
    $script:Destaques['cloud'] = $(if ($Nova -eq 'pico8') { @('29ADFF', '83DDFF', '29ADFF', '1D7FD0', '000000') } else { @('41A6F6', '73EFF7', '41A6F6', '3B5DC9', '1A1C2C') })
    Switch-Tema $script:TemaAtivo $script:DestaqueAtivo
    Write-Log 'INFO' ('Paleta do pixel art: ' + $Nova)
}
if ($script:Estilo -eq 'pixel') {
    $script:UI.PaletaPixelLinha.Visibility = 'Visible'
    $script:UI.PalSweetie.IsChecked = ($script:PaletaPixel -ne 'pico8'); $script:UI.PalPico.IsChecked = ($script:PaletaPixel -eq 'pico8')
}
foreach ($n in @('PalSweetie', 'PalPico')) { $script:UI[$n].Add_Click({ Set-PaletaPixel ([string]$this.Tag) }) }
Add-Etapa '07z_apple'

# ================================================================
#  DIAGNÓSTICO (Raio-X): corrigir item escondido, relatório e PowerShell
#  - Desativar programa escondido nas chaves Load/Run (com confirmação e desfazer)
#  - Voltar a entrada do Windows (Winlogon) ao normal (com confirmação e desfazer)
#  - Relatório em texto na Área de Trabalho, para mandar ao suporte
#  - PowerShell com os poderes de administrador do app, depois de um aviso
# ================================================================
function Get-DadoReg([string]$Dado) {
    $i = $Dado.LastIndexOf('|')
    if ($i -lt 1) { return $null }
    return @{ P = $Dado.Substring(0, $i); N = $Dado.Substring($i + 1) }
}

function Disable-ItemOculto($Botao) {
    $d = Get-DadoReg ([string]$Botao.Tag.Dado); if (-not $d) { return }
    $v = $null; try { $v = [string](Get-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop).($d.N) } catch {}
    if (-not $v) { Show-Toast 'Esse item já não está mais lá.'; $Botao.IsEnabled = $false; return }
    if (-not (Confirmar ("O Windows vai parar de abrir isto ao ligar:`n`n" + $v + "`n`nO arquivo não é apagado. Se for algo seu, dá para voltar em Restauração.") 'Desativar o item escondido?' 'Desativar')) { return }
    try {
        Remove-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop
        [void](Add-Diario 'Raio-X' ('Item escondido na chave ' + $d.N) 'Desativado' $v '(removido)' 'ok' @{ Tipo = 'reg'; P = $d.P; N = $d.N; T = 'String'; V = $v; Existia = $true } 'Vale depois de reiniciar o PC.')
        Write-Log 'INFO' ('Raio-X: item escondido desativado em ' + $d.P + '\' + $d.N + ' = ' + $v)
        $Botao.IsEnabled = $false; $Botao.Content = 'Desativado'
        Show-Toast 'Desativado. Reinicie o PC para valer.' 'sucesso'
    } catch { Avisar ('Não deu para desativar: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

function Repair-Winlogon($Botao) {
    $d = Get-DadoReg ([string]$Botao.Tag.Dado); if (-not $d) { return }
    $v = $null; try { $v = [string](Get-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop).($d.N) } catch {}
    # O normal: Shell = explorer.exe e Userinit = userinit.exe na máquina; Shell na conta do usuário não deve existir
    $conta = $d.P -like 'HKCU:*'
    $padrao = $(if ($d.N -eq 'Userinit') { 'C:\Windows\system32\userinit.exe,' } else { 'explorer.exe' })
    $msg = "Agora está assim:`n" + $v + "`n`nVai ficar " + $(if ($conta) { 'sem nada extra (o Windows usa o Explorer normal).' } else { 'no padrão do Windows: ' + $padrao }) + "`n`nDá para voltar em Restauração. Vale depois de reiniciar o PC."
    if (-not (Confirmar $msg 'Voltar a entrada do Windows ao normal?' 'Voltar ao normal')) { return }
    try {
        if ($conta) { Remove-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop }
        else { Set-ItemProperty -LiteralPath $d.P -Name $d.N -Value $padrao -Type String -ErrorAction Stop }
        [void](Add-Diario 'Raio-X' ('Entrada do Windows (' + $d.N + ')') 'Voltou ao normal' $v $(if ($conta) { '(removido)' } else { $padrao }) 'ok' @{ Tipo = 'reg'; P = $d.P; N = $d.N; T = 'String'; V = $v; Existia = $true } 'Vale depois de reiniciar o PC.')
        Write-Log 'INFO' ('Raio-X: Winlogon ' + $d.N + ' corrigido (era: ' + $v + ')')
        $Botao.IsEnabled = $false; $Botao.Content = 'Corrigido'
        Show-Toast 'Corrigido. Reinicie o PC para valer.' 'sucesso'
    } catch { Avisar ('Não deu para corrigir: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

# ---------- Relatório para o suporte ----------
$script:WorkRelatorio = {
    param($a)
    $L = New-Object System.Collections.ArrayList
    function T([string]$x) { [void]$L.Add($x) }
    $desde = (Get-Date).AddDays(-14)
    T ('RELATÓRIO DO CLOUD BOOST  ·  ' + (Get-Date).ToString('dd/MM/yyyy HH:mm'))
    T ('Versão do app: ' + $a.Versao)
    try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop; T ('Windows: ' + $os.Caption + ' (build ' + $os.BuildNumber + ')  ·  ligado desde ' + $os.LastBootUpTime.ToString('dd/MM HH:mm')) } catch {}
    try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop; T ('PC: ' + $cs.Manufacturer + ' ' + $cs.Model + '  ·  ' + [math]::Round($cs.TotalPhysicalMemory / 1GB) + ' GB de RAM') } catch {}
    T ''
    T '== ACHADOS DO ÚLTIMO RAIO-X =='
    if ($a.Itens.Count) { foreach ($i in $a.Itens) { T ('[' + $i.Nivel + '] ' + $i.Titulo); T ('    ' + $i.Texto) } } else { T '(o Raio-X ainda não rodou nesta abertura)' }
    T ''
    T '== EXPLORER: TRAVAMENTOS (14 dias) =='
    try {
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = $desde } -MaxEvents 400 -ErrorAction Stop | Where-Object { [string]$_.Properties[0].Value -eq 'explorer.exe' } | Select-Object -First 15)
        if ($ev.Count) { foreach ($e in $ev) { T ($e.TimeCreated.ToString('dd/MM HH:mm') + '  evento ' + $e.Id + '  parte: ' + [string]$e.Properties[3].Value + '  código: ' + [string]$e.Properties[6].Value) } } else { T 'Nenhum.' }
    } catch { T 'Nenhum.' }
    T ''
    T '== JANELAS DE ERRO DO WINDOWS (14 dias) =='
    try { foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Application Popup'; Id = 26; StartTime = $desde } -MaxEvents 10 -ErrorAction Stop)) { T ($e.TimeCreated.ToString('dd/MM HH:mm') + '  ' + ([string]$e.Message -replace '\s+', ' ')) } } catch { T 'Nenhuma.' }
    T ''
    T '== SERVIÇOS COM FALHA (14 dias) =='
    try {
        $sc = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7000, 7009, 7023, 7031, 7034; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)
        foreach ($g in @($sc | ForEach-Object { [string]$_.Properties[0].Value } | Group-Object | Sort-Object Count -Descending | Select-Object -First 10)) { T ($g.Name + ': ' + $g.Count + 'x') }
        if (-not $sc.Count) { T 'Nenhum.' }
    } catch { T 'Nenhum.' }
    T ''
    T '== O QUE ABRE COM O WINDOWS =='
    foreach ($ch in @('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows')) {
        foreach ($n in @('Load', 'Run')) { try { $v = [string](Get-ItemProperty -LiteralPath $ch -Name $n -ErrorAction Stop).$n; if ($v.Trim()) { T ('!! ' + $ch + ' \ ' + $n + ' = ' + $v) } } catch {} }
    }
    try { $w = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction Stop; T ('Winlogon Shell = ' + $w.Shell); T ('Winlogon Userinit = ' + $w.Userinit) } catch {}
    foreach ($rk in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        try { $it = Get-ItemProperty -LiteralPath $rk -ErrorAction Stop; foreach ($pp in $it.PSObject.Properties) { if ($pp.Name -notlike 'PS*') { T ($pp.Name + ' = ' + [string]$pp.Value) } } } catch {}
    }
    T ''
    T '== REGISTRO DO APP (últimas linhas) =='
    foreach ($arq in @('misa.log', 'erro.log')) {
        $c = Join-Path $a.Dir $arq
        if (Test-Path $c) { T ('--- ' + $arq); foreach ($ln in @(Get-Content -LiteralPath $c -Tail 60 -Encoding UTF8 -ErrorAction SilentlyContinue)) { T $ln } }
    }
    $desk = [Environment]::GetFolderPath('Desktop')
    $nome = 'Relatorio Cloud Boost ' + (Get-Date).ToString('dd-MM-yyyy HH-mm') + '.txt'
    $caminho = Join-Path $desk $nome
    try { [IO.File]::WriteAllLines($caminho, [string[]]$L.ToArray(), (New-Object Text.UTF8Encoding $true)); return @{ Ok = $true; Caminho = $caminho } }
    catch { return @{ Ok = $false; Erro = $_.Exception.Message } }
}

function New-RelatorioDiagnostico {
    $o = $script:UI
    if ($script:RelRodando) { return }
    $script:RelRodando = $true; $o.BtnRxRelatorio.IsEnabled = $false
    Set-Status 'Montando o relatório (uns 10 segundos)...'
    $itens = @(); if ($script:UltimoRaioX) { $itens = @($script:UltimoRaioX.Itens | ForEach-Object { @{ Nivel = [string]$_.Nivel; Titulo = [string]$_.Titulo; Texto = [string]$_.Texto } }) }
    Start-Async -Work $script:WorkRelatorio -Arg @{ Versao = ($script:VersaoNome + ' (' + $script:Versao + ')'); Itens = $itens; Dir = $script:DataDir } -Done {
        param($r)
        $script:RelRodando = $false; $script:UI.BtnRxRelatorio.IsEnabled = $true
        if ($r -and $r.Ok) {
            Set-Status ('Relatório salvo na Área de Trabalho: ' + (Split-Path $r.Caminho -Leaf))
            Show-Toast 'Relatório salvo na Área de Trabalho. Mande esse arquivo para o suporte.' 'sucesso'
            try { Start-Process 'explorer.exe' ('/select,"' + $r.Caminho + '"') } catch {}
            Write-Log 'INFO' ('Relatório de diagnóstico gerado: ' + $r.Caminho)
        } else { Avisar ('Não consegui salvar o relatório: ' + $(if ($r) { $r.Erro } else { 'parou no meio' })) 'Não deu certo' 'aviso' }
    }
}

# ---------- PowerShell de administrador ----------
function Open-PowerShellAdmin {
    $msg = "O PowerShell vai abrir com os mesmos poderes de administrador do Cloud Boost.`n`nUse só para comandos que você entende ou que o suporte pediu. Um comando errado pode mexer em qualquer parte do Windows."
    if (-not (Confirmar $msg 'Abrir o PowerShell de administrador?' 'Abrir')) { return }
    try {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList '-NoExit', '-NoLogo' -WorkingDirectory $env:USERPROFILE
        Write-Log 'INFO' 'PowerShell de administrador aberto pelo Raio-X'
    } catch { Avisar ('Não consegui abrir: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

$script:UI.BtnRxRelatorio.Add_Click({ New-RelatorioDiagnostico })
$script:UI.BtnRxPowerShell.Add_Click({ Open-PowerShellAdmin })
Add-Etapa '07za_diagnostico'

# ================================================================
#  REPARO DO WINDOWS
#  Arquivo faltando (DLL) -> descobre o pacote oficial da Microsoft e instala pelo winget.
#  Lista os pacotes que jogos e programas precisam (Visual C++, DirectX, .NET) e o que falta.
#  Nada vem de site de DLL: tudo pelo instalador oficial do Windows.
# ================================================================
# Cada pacote: como saber se está instalado (nome no Painel de Controle, arquivo ou chave) e o id no winget
$script:PacotesReparo = @(
    @{ Id = 'Microsoft.VCRedist.2015+.x64'; Nome = 'Visual C++ 2015 a 2022 (64 bits)'; Nomes = 'Visual C\+\+ 20(15|17|19|22).*(x64|Redistributable \(x64\))'; Uso = 'A maioria dos jogos e programas atuais' },
    @{ Id = 'Microsoft.VCRedist.2015+.x86'; Nome = 'Visual C++ 2015 a 2022 (32 bits)'; Nomes = 'Visual C\+\+ 20(15|17|19|22).*(x86|Redistributable \(x86\))'; Uso = 'Jogos e programas de 32 bits' },
    @{ Id = 'Microsoft.VCRedist.2013.x64'; Nome = 'Visual C++ 2013 (64 bits)'; Nomes = 'Visual C\+\+ 2013.*x64'; Uso = 'Jogos de 2013 a 2016' },
    @{ Id = 'Microsoft.VCRedist.2013.x86'; Nome = 'Visual C++ 2013 (32 bits)'; Nomes = 'Visual C\+\+ 2013.*x86'; Uso = 'Jogos de 2013 a 2016' },
    @{ Id = 'Microsoft.VCRedist.2012.x64'; Nome = 'Visual C++ 2012 (64 bits)'; Nomes = 'Visual C\+\+ 2012.*x64'; Uso = 'Programas de 2012 a 2015' },
    @{ Id = 'Microsoft.VCRedist.2012.x86'; Nome = 'Visual C++ 2012 (32 bits)'; Nomes = 'Visual C\+\+ 2012.*x86'; Uso = 'Programas de 2012 a 2015' },
    @{ Id = 'Microsoft.VCRedist.2010.x64'; Nome = 'Visual C++ 2010 (64 bits)'; Nomes = 'Visual C\+\+ 2010.*x64'; Uso = 'Jogos e programas mais antigos' },
    @{ Id = 'Microsoft.VCRedist.2010.x86'; Nome = 'Visual C++ 2010 (32 bits)'; Nomes = 'Visual C\+\+ 2010.*x86'; Uso = 'Jogos e programas mais antigos' },
    @{ Id = 'Microsoft.VCRedist.2008.x64'; Nome = 'Visual C++ 2008 (64 bits)'; Nomes = 'Visual C\+\+ 2008.*x64'; Uso = 'Programas antigos' },
    @{ Id = 'Microsoft.VCRedist.2008.x86'; Nome = 'Visual C++ 2008 (32 bits)'; Nomes = 'Visual C\+\+ 2008.*x86'; Uso = 'Programas antigos' },
    @{ Id = 'Microsoft.VCRedist.2005.x64'; Nome = 'Visual C++ 2005 (64 bits)'; Nomes = 'Visual C\+\+ 2005.*(x64)'; Uso = 'Programas bem antigos' },
    @{ Id = 'Microsoft.VCRedist.2005.x86'; Nome = 'Visual C++ 2005 (32 bits)'; Nomes = 'Visual C\+\+ 2005 Redistributable($| \(x86\))'; Uso = 'Programas bem antigos' },
    @{ Id = 'Microsoft.DirectX'; Nome = 'DirectX (bibliotecas extras de jogos)'; Arquivo = 'd3dx9_43.dll'; Uso = 'Jogos que pedem d3dx9, xinput1_3, d3dcompiler_43' },
    @{ Id = 'Microsoft.DotNet.DesktopRuntime.8'; Nome = '.NET Desktop 8'; Nomes = 'Windows Desktop Runtime - 8\.'; Uso = 'Programas novos feitos em .NET' },
    @{ Id = 'NetFx3'; Nome = '.NET Framework 3.5'; Chave = $true; Uso = 'Programas e jogos antigos (vem do Windows Update)' }
)
# Arquivo que aparece no erro -> pacote que o traz
$script:DllPacote = [ordered]@{
    '^(msvcp140|vcruntime140|vcruntime140_1|msvcp140_1|msvcp140_2|concrt140|vccorlib140|ucrtbase|api-ms-win-crt-.*)\.dll$' = @('Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86')
    '^(msvcp120|msvcr120|vccorlib120)\.dll$' = @('Microsoft.VCRedist.2013.x64', 'Microsoft.VCRedist.2013.x86')
    '^(msvcp110|msvcr110|vccorlib110)\.dll$' = @('Microsoft.VCRedist.2012.x64', 'Microsoft.VCRedist.2012.x86')
    '^(msvcp100|msvcr100)\.dll$' = @('Microsoft.VCRedist.2010.x64', 'Microsoft.VCRedist.2010.x86')
    '^(msvcp90|msvcr90)\.dll$' = @('Microsoft.VCRedist.2008.x64', 'Microsoft.VCRedist.2008.x86')
    '^(msvcp80|msvcr80)\.dll$' = @('Microsoft.VCRedist.2005.x64', 'Microsoft.VCRedist.2005.x86')
    '^(d3dx9_\d+|d3dx10_\d+|d3dx11_\d+|xinput1_[123]|xaudio2_[0-7]|x3daudio1_\d|d3dcompiler_(3\d|4[0-3])|xactengine.*)\.dll$' = @('Microsoft.DirectX')
    '^(mscoree|mscorlib)\.dll$' = @('NetFx3')
}

$script:WorkReparoEstado = {
    param($a)
    $nomes = @()
    foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        try { $nomes += @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.DisplayName } | Where-Object { $_ }) } catch {}
    }
    $r = @{}
    foreach ($p in $a.Pacotes) {
        $ok = $false
        if ($p.Nomes) { $ok = [bool](@($nomes | Where-Object { $_ -match $p.Nomes }).Count) }
        elseif ($p.Arquivo) { $ok = (Test-Path (Join-Path $env:WINDIR ('System32\' + $p.Arquivo))) }
        elseif ($p.Chave) { try { $ok = ([int](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5' -Name Install -ErrorAction Stop).Install -eq 1) } catch {} }
        $r[$p.Id] = $ok
    }
    return $r
}

$script:WorkReparoInstalar = {
    param($a)
    $s = $a.Sync; $res = @{}
    $n = 0
    foreach ($id in $a.Ids) {
        $n++; $s.Pct = [int](100 * ($n - 1) / $a.Ids.Count); $s.Fase = ('Instalando {0} de {1}...' -f $n, $a.Ids.Count)
        try {
            if ($id -eq 'NetFx3') {
                $p = Start-Process -FilePath 'dism.exe' -ArgumentList '/Online', '/Enable-Feature', '/FeatureName:NetFx3', '/All', '/NoRestart', '/Quiet' -WindowStyle Hidden -Wait -PassThru
                $res[$id] = ($p.ExitCode -in @(0, 3010))
            } else {
                $p = Start-Process -FilePath $a.Winget -ArgumentList 'install', '--id', $id, '-e', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity' -WindowStyle Hidden -Wait -PassThru
                # 0 = instalou; -1978335189 = já estava na versão mais nova
                $res[$id] = ($p.ExitCode -in @(0, 3010, -1978335189))
            }
        } catch { $res[$id] = $false }
    }
    $s.Pct = 100
    return $res
}
$script:RepSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })
$script:TimerRep = New-Object Windows.Threading.DispatcherTimer
$script:TimerRep.Interval = [TimeSpan]::FromMilliseconds(400)
$script:TimerRep.Add_Tick({ $script:UI.RepBarra.Value = $script:RepSync.Pct; $script:UI.RepFase.Text = [string]$script:RepSync.Fase })

function Show-Reparo {
    if ($script:RepRodando) { return }
    $script:UI.TxtRepResumo.Text = 'Conferindo o que está instalado...'
    Start-Async -Work $script:WorkReparoEstado -Arg @{ Pacotes = $script:PacotesReparo } -Done {
        param($r)
        $script:RepEstado = $r
        Render-Reparo
    }
}

function Render-Reparo {
    $o = $script:UI; $l = $o.RepLista; $l.Children.Clear()
    if (-not $script:RepEstado) { return }
    $falta = @($script:PacotesReparo | Where-Object { -not $script:RepEstado[$_.Id] })
    $o.TxtRepResumo.Text = $(if ($falta.Count) { ('{0} de {1} instalados. Os que faltam só fazem diferença se algum jogo ou programa pedir, mas instalar não pesa: são bibliotecas pequenas da Microsoft.' -f ($script:PacotesReparo.Count - $falta.Count), $script:PacotesReparo.Count) } else { 'Todos instalados.' })
    $o.BtnRepTudo.Visibility = $(if ($falta.Count -and $script:Winget) { 'Visible' } else { 'Collapsed' })
    if (-not $script:Winget) { $o.TxtRepResumo.Text += ' O instalador oficial do Windows (winget) não foi encontrado: instale o "Instalador de Aplicativo" pela Microsoft Store.' }
    foreach ($p in $script:PacotesReparo) {
        $ok = [bool]$script:RepEstado[$p.Id]
        $g = New-Linha; $g.Margin = '0,6,0,6'
        $esq = New-Object Windows.Controls.StackPanel
        [void]$esq.Children.Add((New-Tb $p.Nome 13.5 'SemiBold'))
        $d = New-Tb $p.Uso 12 'Normal' '#8B93A1'; $d.Margin = '0,2,0,0'; [void]$esq.Children.Add($d)
        [void]$g.Children.Add($esq)
        if ($ok) { $st = New-Tb 'Instalado' 12.5 'SemiBold' '#3DD68C'; $st.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($st, 1); [void]$g.Children.Add($st) }
        elseif ($script:Winget -or $p.Id -eq 'NetFx3') {
            $b = New-Btn 'Instalar' $false $p.Id { Start-InstalarReparo @([string]$this.Tag) }
            $b.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($b)
        }
        [void]$l.Children.Add($g)
    }
}

function Start-InstalarReparo([string[]]$Ids) {
    if ($script:RepRodando -or -not $Ids.Count) { return }
    if (-not $script:Winget -and @($Ids | Where-Object { $_ -ne 'NetFx3' }).Count) { Avisar 'O instalador oficial do Windows (winget) não foi encontrado. Instale o "Instalador de Aplicativo" pela Microsoft Store e tente de novo.' 'Falta o winget' 'aviso'; return }
    $o = $script:UI
    $script:RepRodando = $true; $o.BtnRepTudo.IsEnabled = $false; $o.BtnDll.IsEnabled = $false
    $o.RepBarra.Value = 0; $o.RepBarraLinha.Visibility = 'Visible'; $script:RepSync.Pct = 0; $script:RepSync.Fase = 'Começando...'
    $script:TimerRep.Start()
    Start-Async -Work $script:WorkReparoInstalar -Arg @{ Ids = $Ids; Winget = $script:Winget; Sync = $script:RepSync } -Done {
        param($r)
        $script:RepRodando = $false; $script:TimerRep.Stop()
        $o = $script:UI; $o.BtnRepTudo.IsEnabled = $true; $o.BtnDll.IsEnabled = $true; $o.RepBarraLinha.Visibility = 'Collapsed'
        $ok = @($r.Keys | Where-Object { $r[$_] }); $falhou = @($r.Keys | Where-Object { -not $r[$_] })
        foreach ($id in $r.Keys) {
            $nome = [string](@($script:PacotesReparo | Where-Object { $_.Id -eq $id })[0].Nome)
            [void](Add-Diario 'Reparo' $nome $(if ($r[$id]) { 'Instalado' } else { 'Falhou' }) 'faltando' $(if ($r[$id]) { 'instalado (Microsoft)' } else { 'não instalou' }) $(if ($r[$id]) { 'ok' } else { 'erro' }) $null 'Pacote oficial da Microsoft. Para remover: Configurações > Aplicativos.')
        }
        Write-Log 'INFO' ('Reparo do Windows: instalados ' + ($ok -join ', ') + $(if ($falhou.Count) { ' | falharam ' + ($falhou -join ', ') } else { '' }))
        if ($falhou.Count) { Show-Toast ('Instalei ' + $ok.Count + '; ' + $falhou.Count + ' não instalaram (sem internet?).') 'aviso' } else { Show-Toast 'Pronto: tudo instalado. Abra o jogo ou programa de novo.' 'sucesso' }
        if ($script:DllPendente) { $script:UI.TxtDllRes.Text = 'Pronto. Abra de novo o jogo ou programa que deu o erro.'; $script:UI.TxtDllRes.Foreground = Brush '#3DD68C'; $script:DllPendente = $false }
        Show-Reparo
    }
}

function Resolve-DllFaltando {
    $o = $script:UI
    $nome = ([string]$o.TxtDll.Text).Trim().ToLower() -replace '^.*[\\/]', ''
    if (-not $nome) { return }
    if ($nome -notmatch '\.dll$') { $nome += '.dll' }
    $o.TxtDllRes.Visibility = 'Visible'
    $ids = $null
    foreach ($k in $script:DllPacote.Keys) { if ($nome -match $k) { $ids = $script:DllPacote[$k]; break } }
    if (-not $ids) {
        $o.TxtDllRes.Foreground = Brush '#F0B429'
        $o.TxtDllRes.Text = ('"' + $nome + '" não é de nenhum pacote comum da Microsoft: costuma ser do próprio jogo ou programa. Reinstale ou repare o programa (na Steam: Propriedades > Arquivos instalados > Verificar integridade). Se for um arquivo do Windows, use o reparo da Manutenção abaixo. Não baixe a DLL de sites.')
        return
    }
    $nomes = ($ids | ForEach-Object { $i = $_; [string](@($script:PacotesReparo | Where-Object { $_.Id -eq $i })[0].Nome) }) -join ' e '
    $falta = @($ids | Where-Object { -not ($script:RepEstado -and $script:RepEstado[$_]) })
    $o.TxtDllRes.Foreground = Brush '#ECEEF2'
    if (-not $falta.Count) {
        $o.TxtDllRes.Text = ('"' + $nome + '" vem do ' + $nomes + ', que já está instalado. Vou reinstalar para corrigir arquivos danificados.')
        $falta = $ids
    } else { $o.TxtDllRes.Text = ('"' + $nome + '" vem do ' + $nomes + '. Instalando direto da Microsoft...') }
    $script:DllPendente = $true
    Start-InstalarReparo $falta
}

$script:UI.BtnDll.Add_Click({ Resolve-DllFaltando })
$script:UI.TxtDll.Add_KeyDown({ if ($_.Key -eq 'Return') { Resolve-DllFaltando } })
$script:UI.BtnRepTudo.Add_Click({ Start-InstalarReparo @($script:PacotesReparo | Where-Object { -not $script:RepEstado[$_.Id] } | ForEach-Object { $_.Id }) })
$script:UI.BtnRepManut.Add_Click({ $script:UI.NavManut.IsChecked = $true })
Add-Etapa '07zb_reparo'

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
    $a = New-Anim 14 0 420; $a.EasingFunction = $e
    $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $a)
    $f = New-Anim 0 1 380; $f.EasingFunction = $e
    try { $script:UI.Raiz.BeginAnimation([Windows.UIElement]::OpacityProperty, $f) } catch {}
    $this.Topmost = $true; $this.Topmost = $false
    $this.Activate()
    $script:TimerPosAbertura.Start()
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
