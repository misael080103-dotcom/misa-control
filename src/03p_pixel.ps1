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
    $X = [regex]::Replace($X, 'Radius([XY])="[^"]*"', 'Radius$1="0"')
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

