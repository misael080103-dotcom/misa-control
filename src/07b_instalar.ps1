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
        $script:UI.TxtWinget.Text = 'O winget não foi encontrado. Instale o "Instalador de Aplicativo" (App Installer) pela Microsoft Store e abra o Misa Control de novo.'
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
    foreach ($t in @($script:Tweaks | Where-Object { $_.Rec })) {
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
