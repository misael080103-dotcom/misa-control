# ================================================================
#  PLUGINS
#  Programas extras ligados ao Cloud Boost (o primeiro é o Organizador).
#  A lista vem do GitHub (plugins/catalogo.json), então plugin novo ou versão nova
#  aparece sem atualizar o app. Cada plugin fica em %LOCALAPPDATA%\MisaControl\plugins\<id>,
#  é conferido pelo SHA-256 antes de usar e só roda quando a pessoa clica.
# ================================================================
$script:PlugDir = Join-Path $script:DataDir 'plugins'
$script:BasePlugins = 'https://raw.githubusercontent.com/misael080103-dotcom/misa-control/refs/heads/feature/cloud-boost-evolution/plugins/'
# Cópia de segurança da lista, para quando estiver sem internet
$script:CatalogoPadrao = @(
    @{ id = 'organizador'; nome = 'Organizador'; versao = '1.0.2'; arquivo = 'Organizador.exe'; url = 'organizador/Organizador.exe'
       sha256 = ''; icone = 'E8B7'
       descricao = 'Organiza a Área de Trabalho, a pasta Downloads ou qualquer pasta, separando por tipo (imagens, músicas, documentos, instaladores...). Mostra para onde vai cada item antes de mover, não apaga nada e desfaz com um clique.'
       externo = '%LOCALAPPDATA%\Programs\Organizador\Organizador.exe'
       acoes = @(@{ texto = 'Organizar a Área de Trabalho'; arg = '{desktop}' }, @{ texto = 'Organizar Downloads'; arg = '{downloads}' }, @{ texto = 'Escolher pasta...'; arg = '{escolher}' }) }
)

$script:WorkCatalogo = {
    param($a)
    $r = @{ Lista = $null; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient; $wc.Encoding = [Text.Encoding]::UTF8
        $txt = $wc.DownloadString($a.Url + '?t=' + [DateTime]::UtcNow.Ticks)
        $j = $txt | ConvertFrom-Json
        if (@($j.plugins).Count) {
            if (-not (Test-Path $a.Dir)) { [void](New-Item -ItemType Directory -Path $a.Dir -Force) }
            [IO.File]::WriteAllText((Join-Path $a.Dir 'catalogo.json'), $txt, (New-Object Text.UTF8Encoding($false)))
            $r.Lista = @($j.plugins)
        }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:WorkBaixarPlugin = {
    param($a)
    $r = @{ Ok = $false; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        if (-not (Test-Path $a.Dir)) { [void](New-Item -ItemType Directory -Path $a.Dir -Force) }
        $dest = Join-Path $a.Dir $a.Arquivo; $tmp = $dest + '.baixando'
        (New-Object System.Net.WebClient).DownloadFile($a.Url, $tmp)
        $h = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
        if (-not $a.Sha -or $h -ne $a.Sha.ToUpper()) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue; $r.Erro = 'o arquivo chegou diferente do esperado (conferência de segurança)'; return $r }
        # Fecha a versão antiga aberta, para conseguir trocar
        $nome = [IO.Path]::GetFileNameWithoutExtension($a.Arquivo)
        foreach ($p in @(Get-Process -Name $nome -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $dest })) { try { [void]$p.CloseMainWindow(); if (-not $p.WaitForExit(4000)) { $p.Kill() } } catch {} }
        Move-Item -LiteralPath $tmp -Destination $dest -Force
        $r.Ok = $true
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Get-CatalogoPlugins {
    $arq = Join-Path $script:PlugDir 'catalogo.json'
    if (Test-Path $arq) { try { $j = Get-Content -LiteralPath $arq -Raw -Encoding UTF8 | ConvertFrom-Json; if (@($j.plugins).Count) { return @($j.plugins) } } catch {} }
    return @($script:CatalogoPadrao | ForEach-Object { [pscustomobject]$_ })
}

function Get-EstadoPlugin($p) {
    $proprio = Join-Path (Join-Path $script:PlugDir $p.id) $p.arquivo
    $e = @{ Exe = $null; Versao = $null; Externo = $false }
    if (Test-Path -LiteralPath $proprio) { $e.Exe = $proprio }
    elseif ($p.externo) {
        $ext = [Environment]::ExpandEnvironmentVariables([string]$p.externo)
        if (Test-Path -LiteralPath $ext) { $e.Exe = $ext; $e.Externo = $true }
    }
    if ($e.Exe) { try { $e.Versao = [version]([Diagnostics.FileVersionInfo]::GetVersionInfo($e.Exe).FileVersion) } catch {} }
    return $e
}

function Show-Plugins([bool]$Forcar = $false) {
    if (-not (Test-Path $script:PlugDir)) { [void](New-Item -ItemType Directory -Path $script:PlugDir -Force) }
    $script:PlugLista = Get-CatalogoPlugins
    Render-Plugins
    # A lista do GitHub é buscada uma vez por abertura do app (ou no botão)
    if ($script:PlugBuscou -and -not $Forcar) { return }
    $script:PlugBuscou = $true
    $script:UI.BtnPlugAtu.IsEnabled = $false
    Start-Async -Work $script:WorkCatalogo -Arg @{ Url = $script:BasePlugins + 'catalogo.json'; Dir = $script:PlugDir } -Done {
        param($r)
        $script:UI.BtnPlugAtu.IsEnabled = $true
        if ($r.Lista) { $script:PlugLista = $r.Lista; Render-Plugins }
        elseif ($r.Erro) { Write-Log 'AVISO' ('Plugins: lista do GitHub indisponível: ' + $r.Erro) }
    }
}

function Render-Plugins {
    $o = $script:UI; $l = $o.PlugLista; $l.Children.Clear()
    $inst = 0
    foreach ($p in @($script:PlugLista)) {
        $e = Get-EstadoPlugin $p
        if ($e.Exe) { $inst++ }
        $novo = $null; try { $novo = [version]$p.versao } catch {}
        $temAtu = ($e.Exe -and -not $e.Externo -and $novo -and $e.Versao -and $novo -gt $e.Versao)

        $card = New-Card
        $st = New-Object Windows.Controls.StackPanel
        # Cabeçalho: ícone, nome, versão e botão principal
        $cab = New-Object Windows.Controls.Grid
        foreach ($w in @('Auto', '*', 'Auto')) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $w; $cab.ColumnDefinitions.Add($cd) }
        $ico = New-Icone ([Convert]::ToInt32([string]$(if ($p.icone) { $p.icone } else { 'EA86' }), 16)) 26 '#F8D24E'
        $ico.VerticalAlignment = 'Center'; $ico.Margin = '0,0,14,0'; [void]$cab.Children.Add($ico)
        $tit = New-Object Windows.Controls.StackPanel; $tit.VerticalAlignment = 'Center'
        [void]$tit.Children.Add((New-Tb ([string]$p.nome) 16 'SemiBold'))
        $estado = $(if (-not $e.Exe) { 'Não instalado · versão ' + $p.versao }
            elseif ($e.Externo) { 'Já instalado no PC (fora da pasta de plugins) · versão ' + $(if ($e.Versao) { $e.Versao.ToString(3) } else { '?' }) }
            elseif ($temAtu) { 'Instalado ' + $e.Versao.ToString(3) + ' · nova versão ' + $p.versao + ' disponível' }
            else { 'Instalado · versão ' + $(if ($e.Versao) { $e.Versao.ToString(3) } else { $p.versao }) })
        $sub = New-Tb $estado 12 'Normal' $(if ($temAtu) { '#F8D24E' } elseif ($e.Exe) { '#3DD68C' } else { '#8B93A1' }); $sub.Margin = '0,2,0,0'
        [void]$tit.Children.Add($sub)
        [Windows.Controls.Grid]::SetColumn($tit, 1); [void]$cab.Children.Add($tit)
        $btns = New-Object Windows.Controls.StackPanel; $btns.Orientation = 'Horizontal'; $btns.VerticalAlignment = 'Center'
        if (-not $e.Exe) { [void]$btns.Children.Add((New-Btn 'Instalar' $true $p.id { Install-Plugin ([string]$this.Tag) })) }
        else {
            if ($temAtu) { $b = New-Btn 'Atualizar' $true $p.id { Install-Plugin ([string]$this.Tag) }; $b.Margin = '0,0,8,0'; [void]$btns.Children.Add($b) }
            $b = New-Btn 'Abrir' (-not $temAtu) $p.id { Start-Plugin ([string]$this.Tag) '' }; [void]$btns.Children.Add($b)
            if (-not $e.Externo) { $b = New-Btn 'Remover' $false $p.id { Remove-Plugin ([string]$this.Tag) }; $b.Margin = '8,0,0,0'; [void]$btns.Children.Add($b) }
        }
        [Windows.Controls.Grid]::SetColumn($btns, 2); [void]$cab.Children.Add($btns)
        [void]$st.Children.Add($cab)
        $d = New-Tb ([string]$p.descricao) 13 'Normal' '#B8BFCC'; $d.Margin = '0,12,0,0'; [void]$st.Children.Add($d)
        # Atalhos do plugin (só depois de instalado)
        if ($e.Exe -and @($p.acoes).Count) {
            $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,14,0,0'; $wp.HorizontalAlignment = 'Center'
            foreach ($ac in @($p.acoes)) {
                $b = New-Btn ([string]$ac.texto) $false ([string]$p.id + '|' + [string]$ac.arg) { $t = ([string]$this.Tag).Split('|', 2); Start-Plugin $t[0] $t[1] }
                $b.Margin = '4,0,4,0'; [void]$wp.Children.Add($b)
            }
            [void]$st.Children.Add($wp)
        }
        $card.Child = $st
        [void]$l.Children.Add($card)
    }
    $n = @($script:PlugLista).Count
    $o.TxtPlugResumo.Text = ('{0} plugin(s) disponível(is), {1} instalado(s). Ficam em {2}' -f $n, $inst, $script:PlugDir)
}

function Find-Plugin([string]$Id) { return @($script:PlugLista | Where-Object { $_.id -eq $Id })[0] }

function Install-Plugin([string]$Id) {
    $p = Find-Plugin $Id; if (-not $p -or $script:PlugBaixando) { return }
    if (-not $p.sha256) { Avisar 'A lista de plugins ainda não chegou do GitHub. Confira a internet e clique em "Procurar novos".' 'Plugins' 'aviso'; return }
    $script:PlugBaixando = $true; $script:PlugIdBaixando = $Id
    Show-Toast ('Baixando o ' + $p.nome + '...') 'info'
    Start-Async -Work $script:WorkBaixarPlugin -Arg @{ Url = $script:BasePlugins + $p.url; Dir = (Join-Path $script:PlugDir $p.id); Arquivo = $p.arquivo; Sha = $p.sha256 } -Done {
        param($r)
        $script:PlugBaixando = $false; $Id = $script:PlugIdBaixando
        if ($r.Ok) {
            Write-Log 'INFO' ('Plugin instalado: ' + $Id)
            [void](Add-Diario 'Plugins' ([string](Find-Plugin $Id).nome) 'Instalado' $null 'pasta de plugins' 'ok' $null 'Para tirar: Plugins > Remover.')
            Show-Toast ('Pronto: ' + (Find-Plugin $Id).nome + ' instalado.') 'sucesso'
        } else {
            Write-Log 'ERRO' ('Plugin ' + $Id + ': ' + $r.Erro)
            Avisar ('Não consegui instalar: ' + $r.Erro + '. Se o antivírus bloqueou, veja o item de antivírus no suporte.') 'Plugins' 'erro'
        }
        Render-Plugins
    }
}

function Start-Plugin([string]$Id, [string]$Arg) {
    $p = Find-Plugin $Id; if (-not $p) { return }
    $e = Get-EstadoPlugin $p
    if (-not $e.Exe) { Render-Plugins; return }
    $pasta = $null
    switch ($Arg) {
        '{desktop}'   { $pasta = $null }   # sem pasta o Organizador já abre na Área de Trabalho, com as categorias dela
        '{downloads}' { try { $pasta = (New-Object -ComObject Shell.Application).Namespace('shell:Downloads').Self.Path } catch {}; if (-not $pasta) { $pasta = Join-Path $env:USERPROFILE 'Downloads' } }
        '{escolher}'  {
            $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
            $dlg.Description = 'Escolha a pasta para o ' + $p.nome
            if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return }
            $pasta = $dlg.SelectedPath
        }
    }
    try {
        $dir = Split-Path -Parent $e.Exe
        if ($pasta) { Start-Process -FilePath $e.Exe -ArgumentList ('"' + $pasta.TrimEnd('\') + '"') -WorkingDirectory $dir }
        else { Start-Process -FilePath $e.Exe -WorkingDirectory $dir }
        Write-Log 'INFO' ('Plugin aberto: ' + $Id + $(if ($pasta) { ' em ' + $pasta } else { '' }))
    } catch { Avisar ('Não consegui abrir o ' + $p.nome + ': ' + $_.Exception.Message) 'Plugins' 'erro' }
}

function Remove-Plugin([string]$Id) {
    $p = Find-Plugin $Id; if (-not $p) { return }
    if (-not (Confirmar ('Remover o ' + $p.nome + ' da pasta de plugins? Seus arquivos e pastas organizados continuam onde estão.') 'Remover plugin' 'Remover')) { return }
    $dir = Join-Path $script:PlugDir $p.id
    try {
        $nome = [IO.Path]::GetFileNameWithoutExtension($p.arquivo)
        foreach ($pr in @(Get-Process -Name $nome -ErrorAction SilentlyContinue | Where-Object { $_.Path -like ($dir + '\*') })) { try { [void]$pr.CloseMainWindow(); if (-not $pr.WaitForExit(4000)) { $pr.Kill() } } catch {} }
        Remove-Item -LiteralPath (Join-Path $dir $p.arquivo) -Force -ErrorAction Stop
        Write-Log 'INFO' ('Plugin removido: ' + $Id)
        Show-Toast ($p.nome + ' removido.') 'sucesso'
    } catch { Avisar ('Não consegui remover: ' + $_.Exception.Message) 'Plugins' 'erro' }
    Render-Plugins
}

$script:UI.BtnPlugAtu.Add_Click({ Show-Plugins $true })
$script:UI.BtnPlugPasta.Add_Click({
    if (-not (Test-Path $script:PlugDir)) { [void](New-Item -ItemType Directory -Path $script:PlugDir -Force) }
    Start-Process explorer.exe -ArgumentList ('"' + $script:PlugDir + '"')
})
