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
