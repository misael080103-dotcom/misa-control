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
$script:Versao = '5.6.15'
# Nome mostrado para as pessoas (o número de cima é o interno, usado para comparar atualizações)
$script:VersaoNome = '1.3.3'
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
    $t.Tag = @{ W = $w; S = $s; St = $st; Fechando = $false; Ms = $(if ($a.Rapida) { 130 } else { 260 }) }
    $t.Add_Tick({
        $x = $this.Tag
        $x.St.Text = [string]$x.S.Texto
        if ($x.S.Fechar -and -not $x.Fechando) {
            $x.Fechando = $true
            $an = New-Object Windows.Media.Animation.DoubleAnimation
            $an.From = 1; $an.To = 0; $an.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($x.Ms))
            $an.Add_Completed({ $x.W.Close() }.GetNewClosure())
            $x.W.BeginAnimation([Windows.Window]::OpacityProperty, $an)
        }
    })
    $t.Start()
    [void]$w.ShowDialog()
    $t.Stop()
}
# Da segunda abertura em diante a entrada é mais curta (quem já conhece o app quer entrar logo)
$script:AberturaRapida = ((Get-Config 'abriu_antes' '') -eq '1')
if ($script:AberturaRapida) {
    $script:XamlSplash = $script:XamlSplash -replace 'Duration="0:0:0.35"', 'Duration="0:0:0.15"' -replace 'Duration="0:0:0.7"', 'Duration="0:0:0.3"' -replace 'BeginTime="0:0:0.25" Duration="0:0:0.5"', 'BeginTime="0:0:0.05" Duration="0:0:0.25"'
}
if (-not $script:IniciarNaBandeja) { try {
    $rsSplash = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace()
    $rsSplash.ApartmentState = 'STA'
    $rsSplash.ThreadOptions = 'ReuseThread'
    $rsSplash.Open()
    $script:PsSplash = [powershell]::Create()
    $script:PsSplash.Runspace = $rsSplash
    [void]$script:PsSplash.AddScript($script:WorkSplash.ToString()).AddArgument(@{ Sync = $script:SplashSync; Xaml = $script:XamlSplash; Rapida = $script:AberturaRapida })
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
