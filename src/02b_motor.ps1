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
