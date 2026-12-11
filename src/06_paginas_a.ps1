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
