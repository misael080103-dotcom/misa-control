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
