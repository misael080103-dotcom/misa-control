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
