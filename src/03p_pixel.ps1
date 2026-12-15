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
function Get-TamPixel([double]$T) { return [int][math]::Max(13, [math]::Round($T)) }
function Convert-XamlPixel([string]$X) {
    $texto = Get-UriFonte 'Pixelify Sans'
    $titulo = Get-UriFonte 'Silkscreen'
    $X = [regex]::Replace($X, 'CornerRadius="[^"{]*"', 'CornerRadius="0"')
    $X = [regex]::Replace($X, '(<Setter Property="CornerRadius" Value=")[^"]*(")', '${1}0$2')
    $X = [regex]::Replace($X, '<Rectangle\b[^>]*>', { param($m) $m.Value -replace 'Radius([XY])="[^"]*"', 'Radius$1="0"' })
    # Bordas sem suavização: linhas, ícones e texto em degraus, como pixel art
    $X = $X.Replace('TextOptions.TextRenderingMode="ClearType"', 'TextOptions.TextRenderingMode="Aliased" RenderOptions.EdgeMode="Aliased"')
    $X = $X.Replace('TextOptions.TextRenderingMode="Grayscale"', 'TextOptions.TextRenderingMode="Aliased"')
    $X = $X.Replace('Value="Segoe UI Variable Display, Segoe UI"', 'Value="' + $titulo + '"')
    $X = $X.Replace('FontFamily="Segoe UI Variable Text, Segoe UI"', 'FontFamily="' + $texto + '"')
    # Fonte pixelada sem suavização fica ilegível em tamanho pequeno ou quebrado (11,5 / 12,5):
    # todo texto vai para tamanho inteiro, no mínimo 13
    $X = [regex]::Replace($X, '(FontSize="|<Setter Property="FontSize" Value=")(\d+(?:\.\d+)?)"', { param($m) $m.Groups[1].Value + (Get-TamPixel ([double]$m.Groups[2].Value)) + '"' })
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
