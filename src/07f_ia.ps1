# ================================================================
#  MISA IA (assistente offline) + FORMATAÇÃO GUIADA
#  Tudo é analisado aqui no PC: nada sai da máquina.
# ================================================================
$script:IaResultado = $null

$script:WorkIa = {
    param($a)
    $r = @{ Pontos = @{}; Achados = @{}; Programas = @(); Principal = $null }
    # Programas instalados
    $nomes = @()
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($i in @(Get-ItemProperty -Path $k -ErrorAction SilentlyContinue)) {
            if ($i.DisplayName -and -not $i.SystemComponent -and $i.DisplayName -notmatch '^(KB\d|Update for|Security Update|Microsoft Visual C\+\+|Microsoft \.NET|Windows SDK)') { $nomes += [string]$i.DisplayName }
        }
    }
    $nomes = @($nomes | Sort-Object -Unique)
    $r.Programas = $nomes
    # Programas usados nos últimos 14 dias (pasta Prefetch do Windows)
    $recentes = @()
    $limite = (Get-Date).AddDays(-14)
    $uso = New-Object int[] 168
    foreach ($pf in @(Get-ChildItem -Path "$env:SystemRoot\Prefetch" -Filter '*.pf' -ErrorAction SilentlyContinue)) {
        if ($pf.LastWriteTime -ge $limite) {
            $recentes += ($pf.Name -replace '-[0-9A-F]{8}\.pf$', '')
            $uso[[int]$pf.LastWriteTime.DayOfWeek * 24 + $pf.LastWriteTime.Hour]++
        }
    }
    $r.Uso = $uso
    try { $r.AppsLoja = @(Get-AppxPackage -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'WhatsApp|Telegram|Spotify|Instagram|Messenger|Discord' } | ForEach-Object { $_.Name }) } catch {}
    try { $ch = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes); $r.Notebook = (@($ch | Where-Object { $_ -in 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32 }).Count -gt 0) } catch {}
    try {
        $dn = (Get-Partition -DriveLetter $env:SystemDrive.Substring(0, 1) -ErrorAction Stop).DiskNumber
        $pd = Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.DeviceId -eq [string]$dn } | Select-Object -First 1
        if ($pd) { $r.Ssd = ([string]$pd.MediaType -eq 'SSD' -or [string]$pd.BusType -eq 'NVMe') }
    } catch {}
    $rodando = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName.ToUpper() })
    foreach ($cat in $a.Cats.Keys) {
        $rx = $a.Cats[$cat]; $rxExe = $a.Exes[$cat]
        $inst = @($nomes | Where-Object { $_ -match $rx })
        $usados = @($recentes | Where-Object { $_ -match $rxExe } | Sort-Object -Unique)
        $ativos = @($rodando | Where-Object { $_ -match $rxExe } | Sort-Object -Unique)
        $r.Pontos[$cat] = $inst.Count + 3 * $usados.Count + 2 * $ativos.Count
        $r.Achados[$cat] = @($inst | Select-Object -First 5)
    }
    $melhor = $null; $max = 0
    foreach ($e in $r.Pontos.GetEnumerator()) { if ($e.Value -gt $max) { $max = $e.Value; $melhor = $e.Key } }
    $r.Principal = $melhor
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        $r.Fabricante = [string]$cs.Manufacturer; $r.Modelo = [string]$cs.Model
        $r.Ram = [double]$cs.TotalPhysicalMemory
        $bb = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
        if ($r.Fabricante -match 'To be filled|System manufacturer|Default') { $r.Fabricante = [string]$bb.Manufacturer; $r.Modelo = [string]$bb.Product }
    } catch {}
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $r.DiasLigado = ((Get-Date) - $os.LastBootUpTime).TotalDays
        $v = Get-Volume -DriveLetter ($env:SystemDrive.Substring(0, 1)) -ErrorAction SilentlyContinue
        if ($v -and $v.Size -gt 0) { $r.Livre = 100 * $v.SizeRemaining / $v.Size }
    } catch {}
    # Para recomendar a edição do Windows na formatação
    try { $r.Edicao = [string](Get-CimInstance Win32_OperatingSystem).Caption } catch {}
    try { $r.ChaveFirmware = [string](Get-CimInstance SoftwareLicensingService).OA3xOriginalProductKeyDescription } catch {}
    try { $tpm = Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop; if ($tpm) { $r.Tpm2 = ([string]$tpm.SpecVersion -match '^2\.') } else { $r.Tpm2 = $false } } catch { $r.Tpm2 = $null }
    try { $r.CpuNome = [string](Get-CimInstance Win32_Processor | Select-Object -First 1).Name } catch {}
    return $r
}

function Start-AnaliseIa([scriptblock]$Depois = $null) {
    $cats = @{}; foreach ($k in $script:CategoriasUso.Keys) { $cats[$k] = $script:CategoriasUso[$k].Rx }
    $script:DepoisIa = $Depois
    Start-Async -Work $script:WorkIa -Arg @{ Cats = $cats; Exes = $script:ExesPorCategoria } -Done {
        param($r)
        $script:IaResultado = $r
        Show-IaPainel
        if ($script:Visitado['PagFormatacao']) { Update-FormIa }
        if ($script:Visitado['PagTweaks']) { Render-Tweaks }
        if ($script:Visitado['PagStartup']) { Update-IaStartup }
        if ($script:Visitado['PagManut']) { Update-SemanalTexto }
        if ($script:Visitado['PagPrio']) { Update-IaPrio }
        if ($script:DepoisIa) { & $script:DepoisIa }
    }
}

function Get-IaFrase {
    $r = $script:IaResultado
    if (-not $r -or -not $r.Principal) { return $null }
    $cat = $script:CategoriasUso[$r.Principal]
    $apps = @($r.Achados[$r.Principal] | Select-Object -First 3) -join ', '
    $nome = Get-NomeUsuario
    if ($nome) { $txt = "$nome, pelo" } else { $txt = 'Pelo' }
    $txt += " que vi no seu PC, você usa bastante para $($cat.Nome.ToLower())"
    if ($apps) { $txt += " ($apps)" }
    $txt += '. Quer que eu monte um perfil de otimização pensado nisso?'
    return $txt
}
function Show-IaPainel {
    $r = $script:IaResultado
    $frase = Get-IaFrase
    $disp = Get-Config 'ia_dispensado' ''
    $recente = $false
    if ($disp) { try { $recente = (((Get-Date) - [datetime]::ParseExact($disp, 'yyyy-MM-dd', $null)).TotalDays -lt 7) } catch {} }
    if (-not $frase -or $recente -or (Get-Config 'ia_perfil' '') -eq $r.Principal) {
        # Sem perfil para sugerir: mostra uma dica útil, se houver
        $dica = Get-IaDicas | Select-Object -First 1
        if ($dica -and -not $recente) {
            $script:UI.IaTexto.Text = $dica
            $script:UI.BtnIaPerfil.Visibility = 'Collapsed'
            $script:UI.IaCard.Visibility = 'Visible'
        } else { $script:UI.IaCard.Visibility = 'Collapsed' }
        return
    }
    $script:UI.IaTexto.Text = $frase
    $script:UI.BtnIaPerfil.Visibility = 'Visible'
    $script:UI.IaCard.Visibility = 'Visible'
    $script:UI.IaCard.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 400))
}
function Get-IaDicas {
    $d = @()
    $r = $script:IaResultado
    $s = $script:Sync
    if ($r -and $r.DiasLigado -gt 7) { $d += ("O PC está ligado há {0:N0} dias sem reiniciar. Reiniciar limpa a memória e aplica atualizações pendentes." -f $r.DiasLigado) }
    if ($r -and $r.Livre -and $r.Livre -lt 15) { $d += ("O disco do Windows está com só {0:N0}% livre. Uma limpeza ajuda bastante." -f $r.Livre) }
    if ($script:StartupItens) {
        $at = @($script:StartupItens.Values | Where-Object { $_.Ativo }).Count
        if ($at -gt 8) { $d += "$at programas abrem junto com o Windows. Na Inicialização eu mostro quais podem esperar." }
    }
    if ($s.RamTotal -gt 0 -and ($s.RamUso / $s.RamTotal) -gt 0.85) { $d += 'A memória está acima de 85%. Ligar a liberação automática no Painel ajuda.' }
    if ((Get-Pontuacao) -lt 85) { $d += 'Ainda há otimizações recomendadas desligadas. O Boost aplica todas de uma vez, com ponto de restauração antes.' }
    try {
        $sp = @(Get-SugestoesPrio | Where-Object { $_.Val -ne 5 })
        if ($sp.Count -gt 0) { $nm = Get-NomeExeAmigavel $sp[0].Exe; if (-not $nm) { $nm = $sp[0].Exe }; $d += "Dica: coloque o $nm com prioridade $($script:PrioNomes[$sp[0].Val]) em Prioridade de programas. Ele passa na frente quando o PC estiver ocupado." }
    } catch {}
    try { if (-not (Test-Semanal)) { $d += 'Ligue a revisão semanal em Manutenção: eu escolho o melhor horário pelo seu uso e ela só roda com o PC parado.' } } catch {}
    if ($null -ne $s.Temp -and $s.Temp -ge 85) { $d += "O processador está em $($s.Temp) °C. Deixe as saídas de ar livres; um suporte com ventilação ajuda muito no notebook." }
    return $d
}
$script:UI.BtnIaFechar.Add_Click({
    Set-Config 'ia_dispensado' (Get-Date).ToString('yyyy-MM-dd')
    $script:UI.IaCard.Visibility = 'Collapsed'
})
$script:UI.BtnIaVer.Add_Click({
    $r = $script:IaResultado
    if (-not $r) { Avisar 'Ainda estou analisando o PC. Tente de novo em alguns segundos.' 'Misa IA' 'info'; return }
    $l = @()
    $l += 'Como você usa o PC (pelos programas instalados e usados nos últimos 14 dias):'
    $l += ''
    $ord = @($r.Pontos.GetEnumerator() | Sort-Object Value -Descending)
    $max = [math]::Max(1, [double]$ord[0].Value)
    foreach ($e in $ord) {
        $c = $script:CategoriasUso[$e.Key]
        $barra = ('█' * [int][math]::Round(12 * $e.Value / $max)).PadRight(12, '░')
        $l += ('{0}  {1}' -f $barra, $c.Nome)
        $ap = @($r.Achados[$e.Key]) -join ', '
        if ($ap) { $l += ('      ' + $ap) }
    }
    $dicas = @(Get-IaDicas)
    if ($dicas.Count -gt 0) { $l += ''; $l += 'O que eu faria agora:'; foreach ($x in $dicas) { $l += ('•  ' + $x) } }
    $l += ''; $l += ('{0} programas instalados analisados. Nada sai do seu PC.' -f @($r.Programas).Count)
    Avisar ($l -join "`n") 'Análise da Misa IA' 'info'
})

function Get-ExesPerfil([string]$Cat) {
    $padroes = @{
        audio   = @("$env:ProgramData\Ableton\*\Program\Ableton Live*.exe", "$env:ProgramFiles\Image-Line\FL Studio*\FL64.exe", "$env:ProgramFiles\REAPER (x64)\reaper.exe", "$env:ProgramFiles\Steinberg\Cubase*\Cubase*.exe", "$env:ProgramFiles\PreSonus\Studio One*\Studio One.exe", "$env:ProgramFiles\Bitwig Studio\Bitwig Studio.exe")
        criacao = @("$env:ProgramFiles\obs-studio\bin\64bit\obs64.exe", "$env:ProgramFiles\Adobe\*\Adobe Premiere Pro.exe", "$env:ProgramFiles\Blackmagic Design\DaVinci Resolve\Resolve.exe")
    }
    $l = @()
    foreach ($p in @($padroes[$Cat])) { if ($p) { $l += @(Get-ChildItem -Path $p -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) } }
    return @($l | Sort-Object -Unique)
}
$script:UI.BtnIaPerfil.Add_Click({
    $r = $script:IaResultado; if (-not $r -or -not $r.Principal) { return }
    $cat = $r.Principal
    $exes = @(Get-ExesPerfil $cat)
    $plano = @('Ligar as otimizações recomendadas (com ponto de restauração antes)')
    switch ($cat) {
        'audio'    { $plano += 'Modo Desempenho, para o processador não "dormir" no meio da música'; if ($exes.Count) { $plano += ('Prioridade acima do normal para: ' + ($exes -join ', ')) } }
        'jogos'    { $plano += 'Modo Desempenho'; $plano += 'Otimização automática quando um jogo abrir' }
        'criacao'  { $plano += 'Modo Desempenho'; if ($exes.Count) { $plano += ('Prioridade acima do normal para: ' + ($exes -join ', ')) } }
        'trabalho' { $plano += 'Modo Equilíbrio (rápido e econômico)'; $plano += 'Sugestões de programas para tirar da inicialização' }
    }
    $plano += ('Salvar tudo como o perfil "' + $script:CategoriasUso[$cat].Nome + ' (Misa IA)"')
    if (-not (Confirmar (($plano | ForEach-Object { '•  ' + $_ }) -join "`n") 'Montar seu perfil?' 'Montar perfil')) { return }
    $script:IaCat = $cat; $script:IaExes = $exes
    Show-Toast 'Montando seu perfil...' 'info'
    Start-PontoRestauracao 'Misa Control - perfil da Misa IA' {
        param($ok)
        $cat = $script:IaCat
        $n = Invoke-Recomendados
        switch ($cat) {
            'audio'    { Set-Modo 'desempenho' $true }
            'jogos'    { Set-Modo 'desempenho' $true; Set-Config 'autojogo' '1' }
            'criacao'  { Set-Modo 'desempenho' $true }
            'trabalho' { Set-Modo 'equilibrio' $true }
        }
        foreach ($e in $script:IaExes) {
            Set-RegValue (Join-Path (Join-Path $script:IFEO $e) 'PerfOptions') 'CpuPriorityClass' 'DWord' 6
            Write-Historico 'Prioridade Acima do normal' $e
        }
        Update-Score | Out-Null
        $nomePerfil = $script:CategoriasUso[$cat].Nome + ' (Misa IA)'
        $ids = @($script:Tweaks | Where-Object { Test-Tweak $_ } | ForEach-Object { $_.Id })
        $obj = [ordered]@{ Nome = $nomePerfil; Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Ids = $ids }
        $seguro = ($nomePerfil -replace '[\\/:*?"<>|]', '_')
        [IO.File]::WriteAllText((Join-Path $script:PerfilDir ($seguro + '.json')), (ConvertTo-Json -InputObject $obj -Depth 3), (New-Object System.Text.UTF8Encoding($false)))
        Set-Config 'ia_perfil' $cat
        Write-Historico 'Perfil aplicado' $nomePerfil
        $script:UI.IaCard.Visibility = 'Collapsed'
        $extra = ''
        if ($cat -eq 'jogos') { $extra = "`n`nDica: o Modo Gamer (no Painel) deixa o visual RGB e mostra o FPS nos jogos." }
        if ($cat -eq 'trabalho') { $extra = "`n`nDica: veja minhas sugestões em Inicialização." }
        Avisar ("Perfil ""$nomePerfil"" montado: $n otimizações novas, modo de desempenho ajustado" + $(if ($script:IaExes.Count) { ' e prioridade para ' + ($script:IaExes -join ', ') } else { '' }) + ".$extra") 'Perfil pronto' 'sucesso'
    }
})

# ---------------- Conselheiro da inicialização ----------------
function Get-StartupDispensaveis {
    if (-not $script:StartupItens) { return @() }
    return @($script:StartupItens.GetEnumerator() | Where-Object { $_.Value.Ativo -and (Get-InfoStartup $_.Value).V -eq 'esperar' } | ForEach-Object { $_.Key })
}
function Update-IaStartup {
    $ch = @(Get-StartupDispensaveis)
    if ($ch.Count -eq 0) { $script:UI.IaStartupCard.Visibility = 'Collapsed'; return }
    $nomes = @($ch | ForEach-Object { (Get-InfoStartup $script:StartupItens[$_]).Nome } | Sort-Object -Unique | Select-Object -First 5) -join ', '
    $mais = ''; if ($ch.Count -gt 5) { $mais = " e mais $($ch.Count - 5)" }
    $pesados = @($ch | Where-Object { (Get-InfoStartup $script:StartupItens[$_]).Imp -eq 'alto' }).Count
    $txt = "Encontrei $($ch.Count) programas que abrem com o Windows mas podem esperar você abrir: $nomes$mais."
    $nums = @('Nenhum', 'Um', 'Dois', 'Três', 'Quatro', 'Cinco', 'Seis', 'Sete', 'Oito', 'Nove', 'Dez')
    if ($pesados -eq 1) { $txt += ' Um deles pesa bastante na hora de ligar.' }
    elseif ($pesados -gt 1) { $n = [string]$pesados; if ($pesados -lt $nums.Count) { $n = $nums[$pesados] }; $txt += " $n deles pesam bastante na hora de ligar." }
    $txt += ' Desligar deixa o PC pronto mais rápido, e nada é desinstalado: dá para religar aqui mesmo.'
    $script:UI.IaStartupTexto.Text = $txt
    $script:UI.IaStartupCard.Visibility = 'Visible'
}
$script:UI.BtnIaStartup.Add_Click({
    $ch = Get-StartupDispensaveis
    foreach ($k in $ch) { try { Set-StartupItem $script:StartupItens[$k] $false } catch {} }
    Load-Startup
    Show-Toast "$($ch.Count) programas não abrem mais com o Windows. Dá para religar qualquer um aqui mesmo."
})

# ================================================================
#  FORMATAÇÃO GUIADA
# ================================================================
$script:Etapas = @(
    @{ Id = 'backup'; T = 'Faça backup do que é seu'
       D = 'Copie para um HD externo, pendrive ou nuvem: Área de Trabalho, Documentos, Imagens, Vídeos, Músicas e Downloads. Formatar apaga o disco do Windows inteiro.'
       B = @(@('Ver tamanho das pastas', 'tamanhos'), @('Abrir minha pasta', 'abrir_usuario')) },
    @{ Id = 'lista'; T = 'Salve a lista dos seus programas'
       D = 'Gere o arquivo de reinstalação (fica na pasta Downloads) e copie junto com o backup. Depois de formatar, o Misa Control reinstala tudo sozinho a partir dele.'
       B = @(, @('Gerar arquivo de reinstalação', 'exportar')) },
    @{ Id = 'licencas'; T = 'Anote logins e licenças'
       D = 'Programas pagos pedem conta ou serial de novo. Confira também se o Windows volta ativado sozinho.'
       B = @(, @('Verificar licença do Windows', 'licenca')) },
    @{ Id = 'pendrive'; T = 'Crie o pendrive de instalação'
       D = 'Baixe a Ferramenta de Criação de Mídia no site oficial da Microsoft e crie um pendrive de 8 GB ou mais (tudo nele é apagado).'
       B = @(, @('Baixar o Windows 11 (site oficial)', 'baixar_windows')) },
    @{ Id = 'drivers'; T = 'Baixe os drivers antes'
       D = 'Principalmente o de Wi-Fi e rede: guarde no pendrive. Sem ele, o PC pode voltar sem internet.'
       B = @(, @('Abrir o site de suporte', 'suporte')) },
    @{ Id = 'instalar'; T = 'Instale o Windows'
       D = 'Com o pendrive conectado, ligue o PC apertando a tecla do menu de boot e escolha o pendrive. Na instalação, escolha "Personalizada", apague só as partições do disco onde está o Windows e instale no espaço não alocado.'
       B = @() },
    @{ Id = 'depois'; T = 'Depois de instalar'
       D = 'Conecte à internet, rode o Windows Update e instale os drivers. Então abra o Misa Control: ele aplica o Boost, tira o bloatware e reinstala seus programas.'
       B = @(@('Preparar o Windows agora', 'preparar'), @('Reinstalar do arquivo', 'importar'), @('Abrir o Windows Update', 'windows_update')) }
)
$script:FormDicas = @{}

function Get-Fabricante {
    $r = $script:IaResultado
    if (-not $r -or -not $r.Fabricante) { return $null }
    foreach ($f in $script:Fabricantes) { if ($r.Fabricante -match $f.Rx) { return $f } }
    return $null
}
function Get-EtapasFeitas { return @((Get-Config 'formatacao' '') -split ',' | Where-Object { $_ }) }
function Update-FormProgresso {
    $f = Get-EtapasFeitas
    $script:UI.FormProgresso.Text = ('{0} de {1} concluídas' -f @($f | Where-Object { $script:Etapas.Id -contains $_ }).Count, $script:Etapas.Count)
}
function Update-FormIa {
    $r = $script:IaResultado
    if (-not $r) { return }
    $nome = Get-NomeUsuario
    $fab = Get-Fabricante
    $pc = ($r.Fabricante + ' ' + $r.Modelo).Trim()
    if ($nome) { $abre = "$nome, preparei" } else { $abre = 'Preparei' }
    $atencao = @($script:PedemAtencao | Where-Object { $rx = $_.Rx; @($r.Programas | Where-Object { $_ -match $rx }).Count -gt 0 })
    $txt = "$abre o passo a passo para o seu $pc. Encontrei $(@($r.Programas).Count) programas instalados"
    if ($atencao.Count -gt 0) { $txt += "; $($atencao.Count) deles pedem atenção antes de formatar (veja a etapa 3)" }
    $txt += '. Siga na ordem e marque cada etapa quando terminar.'
    $script:UI.FormIa.Text = $txt
    $script:FormDicas['licencas'] = (@($atencao | ForEach-Object { '•  ' + $_.Dica }) -join "`n")
    if ($fab) {
        $script:FormDicas['drivers'] = "Seu PC é $($fab.Nome) ($($r.Modelo)): os drivers ficam no site de suporte da $($fab.Nome). Procure pelo modelo exato."
        $script:FormDicas['instalar'] = "No seu $($fab.Nome): menu de boot = tecla $($fab.Boot) logo ao ligar. Para entrar na BIOS = $($fab.Bios)."
    } else {
        $script:FormDicas['drivers'] = "Seu PC: $pc. Procure o modelo no site do fabricante."
        $script:FormDicas['instalar'] = 'Teclas comuns de menu de boot: F12, F11, F9, F8 ou Esc, logo ao ligar.'
    }
    $script:FormDicas['pendrive'] = Get-RecomendacaoWindows $r
    foreach ($e in $script:Etapas) { if ($script:FormDicaTxt -and $script:FormDicaTxt.ContainsKey($e.Id)) { Set-FormDica $e.Id } }
}
# Qual Windows instalar: a edição que ativa sozinha, se o PC aguenta o 11 e por que não usar versões "leves"
function Get-RecomendacaoWindows($r) {
    $gb = 0; if ($r.Ram) { $gb = [math]::Round([double]$r.Ram / 1GB) }
    # Processador compatível com o Windows 11 (Intel 8ª geração em diante, Ryzen 2000 em diante)
    $cpuOk = $null; $cpu = [string]$r.CpuNome
    if ($cpu -match 'Core\(TM\) Ultra|Core Ultra') { $cpuOk = $true }
    elseif ($cpu -match 'i\d-(\d{4,5})') { $n = $matches[1]; $gen = [int]$n.Substring(0, 1); if ($n.Length -eq 5 -or $n.StartsWith('1')) { $gen = [int]$n.Substring(0, 2) }; $cpuOk = ($gen -ge 8) }
    elseif ($cpu -match 'Ryzen \d+ (PRO )?(\d)\d{3}') { $cpuOk = ([int]$matches[2] -ge 2) }
    $compat = ($r.Tpm2 -ne $false -and $cpuOk -ne $false)
    $ed = $null
    if ($r.ChaveFirmware -match 'Professional|Pro') { $ed = 'Pro'; $porque = 'a licença do Windows Pro está gravada na placa do seu PC: ele ativa sozinho, sem digitar chave' }
    elseif ($r.ChaveFirmware -match 'Core|Home') { $ed = 'Home'; $porque = 'a licença do Windows Home está gravada na placa do seu PC: instalando o Home ele ativa sozinho' }
    elseif ($r.Edicao -match 'Pro') { $ed = 'Pro'; $porque = 'é a edição que você usa hoje: a ativação volta sozinha pela sua conta Microsoft' }
    elseif ($r.Edicao -match 'Home') { $ed = 'Home'; $porque = 'é a edição que você usa hoje: a ativação volta sozinha pela sua conta Microsoft' }
    $t = ''
    if ($compat) { $t = 'Recomendo o Windows 11' } else { $t = 'Seu PC não passa nos requisitos oficiais do Windows 11 (TPM 2.0 ou processador). Recomendo reinstalar a mesma versão que você tem hoje' }
    if ($ed) { $t += " $ed, porque $porque." } else { $t += ', na mesma edição que você usa hoje (Home ou Pro), para ativar sozinho.' }
    if ($gb -gt 0) { $t += " Com $gb GB de RAM ele roda " + $(if ($gb -ge 8) { 'bem.' } else { 'no limite: feche programas pesados.' }) }
    $t += "`nHome ou Pro? No desempenho é igual. O Pro só acrescenta BitLocker, Área de Trabalho Remota e máquinas virtuais (Hyper-V)."
    $t += "`nEvite Windows " + [char]0x201C + 'leve' + [char]0x201D + ' modificado (Tiny11, Ghost Spectre, versões "Lite"): vêm de sites não oficiais, podem trazer vírus e param de receber atualizações de segurança. O Windows oficial com o Misa Control fica tão leve quanto, e dá para desfazer tudo.'
    return $t
}
function Set-FormDica([string]$Id) {
    $t = $script:FormDicaTxt[$Id]
    $d = $script:FormDicas[$Id]
    if ($d) { $t.Text = $d; $t.Parent.Visibility = 'Visible' } else { $t.Parent.Visibility = 'Collapsed' }
}
function Render-Formatacao {
    $p = $script:UI.FormPanel
    $p.Children.Clear()
    $script:FormDicaTxt = @{}
    $feitas = Get-EtapasFeitas
    $n = 0
    foreach ($e in $script:Etapas) {
        $n++
        $card = New-Card
        $g = New-Object Windows.Controls.Grid
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = 'Auto'
        $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = '*'
        $c3 = New-Object Windows.Controls.ColumnDefinition; $c3.Width = 'Auto'
        $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2); $g.ColumnDefinitions.Add($c3)
        $num = New-Object Windows.Controls.Border
        $num.Width = 38; $num.Height = 38; $num.CornerRadius = '19'; $num.VerticalAlignment = 'Top'
        $num.Background = Brush '#2E2716'
        $nt = New-Tb "$n" 16 'Bold' '#E5B256'; $nt.HorizontalAlignment = 'Center'; $nt.VerticalAlignment = 'Center'
        $num.Child = $nt
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '18,0,18,0'
        [void]$sp.Children.Add((New-Tb $e.T 16 'SemiBold'))
        $d = New-Tb $e.D 13 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'; $d.LineHeight = 19
        [void]$sp.Children.Add($d)
        $bd = New-Object Windows.Controls.Border
        $bd.Margin = '0,10,0,0'; $bd.Padding = '12,9'; $bd.CornerRadius = '10'; $bd.Background = Brush '#1E1B14'; $bd.Visibility = 'Collapsed'
        $dica = New-Tb '' 12.5 'Normal' '#E5B256'; $dica.LineHeight = 18
        $bd.Child = $dica
        [void]$sp.Children.Add($bd)
        $script:FormDicaTxt[$e.Id] = $dica
        if ($e.B.Count -gt 0) {
            $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,12,0,0'
            $primeiro = $true
            foreach ($b in $e.B) {
                $bt = New-Btn $b[0] $primeiro $b[1] { Invoke-AcaoFormatacao $this.Tag $this }
                $bt.Margin = '0,0,8,0'; $bt.Padding = '14,8'
                [void]$wp.Children.Add($bt)
                $primeiro = $false
            }
            [void]$sp.Children.Add($wp)
        }
        $ck = New-Object Windows.Controls.CheckBox
        $ck.Style = $script:W.FindResource('Marca'); $ck.Content = 'Feito'; $ck.Margin = '0'; $ck.VerticalAlignment = 'Top'
        $ck.Tag = $e.Id; $ck.IsChecked = ($feitas -contains $e.Id)
        $ck.Add_Click({
            $f = @(Get-EtapasFeitas | Where-Object { $_ -ne $this.Tag })
            if ($this.IsChecked) { $f += $this.Tag }
            Set-Config 'formatacao' ($f -join ',')
            Update-FormProgresso
        })
        [Windows.Controls.Grid]::SetColumn($sp, 1); [Windows.Controls.Grid]::SetColumn($ck, 2)
        [void]$g.Children.Add($num); [void]$g.Children.Add($sp); [void]$g.Children.Add($ck)
        $card.Child = $g
        [void]$p.Children.Add($card)
    }
    Update-FormProgresso
    if ($script:IaResultado) { Update-FormIa } else { Start-AnaliseIa }
}

$script:WorkTamanhos = {
    $r = @()
    foreach ($n in @('Desktop', 'MyDocuments', 'MyPictures', 'MyVideos', 'MyMusic')) {
        $p = [Environment]::GetFolderPath($n)
        if ($p -and (Test-Path $p)) { $t = (Get-ChildItem -LiteralPath $p -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; $r += , @((Split-Path $p -Leaf), [double]$t) }
    }
    $dl = Join-Path $env:USERPROFILE 'Downloads'
    if (Test-Path $dl) { $t = (Get-ChildItem -LiteralPath $dl -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum; $r += , @('Downloads', [double]$t) }
    return @{ Itens = $r }
}
function Invoke-AcaoFormatacao([string]$Acao, $Botao) {
    switch ($Acao) {
        'abrir_usuario' { Start-Process explorer.exe $env:USERPROFILE }
        'tamanhos' {
            $script:FormDicas['backup'] = 'Calculando o tamanho das pastas...'; Set-FormDica 'backup'
            Start-Async -Work $script:WorkTamanhos -Done {
                param($r)
                $tot = 0.0; $l = @()
                foreach ($i in $r.Itens) { $tot += $i[1]; $l += ('{0}: {1}' -f $i[0], (Format-Bytes $i[1])) }
                $script:FormDicas['backup'] = (($l -join '   ·   ') + "`nTotal: " + (Format-Bytes $tot) + '. Um HD externo ou pendrive com folga acima disso resolve.')
                Set-FormDica 'backup'
            }
        }
        'exportar' {
            if (-not $script:Winget) { try { $script:Winget = (Get-Command winget -ErrorAction Stop).Source } catch {} }
            $desk = Get-PastaSegura
            $txt = Join-Path $desk 'Misa Control - lista de programas.txt'
            $lista = @(); if ($script:IaResultado) { $lista = @($script:IaResultado.Programas) }
            Set-Content -LiteralPath $txt -Value (@("Programas instalados em $env:COMPUTERNAME - $((Get-Date).ToString('dd/MM/yyyy'))", '') + $lista) -Encoding UTF8
            if ($script:Winget) {
                $json = Join-Path $desk 'Misa Control - reinstalar programas.json'
                [void](Start-Tarefa 'Gerando o arquivo de reinstalação' ("& '{0}' export -o '{1}' --accept-source-agreements" -f $script:Winget, $json) {
                    Show-Toast 'Arquivos salvos na pasta Downloads: a lista completa (.txt) e o arquivo de reinstalação (.json). Copie os dois junto com o backup.'
                })
            } else { Show-Toast 'Lista de programas salva na pasta Downloads.' }
            Write-Historico 'Formatação' 'Lista de programas gerada'
        }
        'licenca' {
            $info = 'Não consegui verificar.'
            try {
                $sls = Get-CimInstance -ClassName SoftwareLicensingService -ErrorAction Stop
                $ativo = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction Stop | Where-Object { $_.LicenseStatus -eq 1 }).Count -gt 0
                if ($sls.OA3xOriginalProductKey) { $info = 'A chave do Windows está gravada na placa-mãe do seu PC. Depois de formatar, ele se ativa sozinho ao conectar na internet (use a mesma edição: Home ou Pro).' }
                elseif ($ativo) { $info = 'O Windows está ativado com licença digital. Se a licença estiver ligada à sua conta Microsoft, ele se reativa sozinho; confira em Configurações > Ativação.' }
                else { $info = 'O Windows não aparece como ativado. Tenha a chave do produto em mãos antes de formatar.' }
            } catch {}
            Avisar $info 'Licença do Windows' 'info'
        }
        'baixar_windows' { Start-Process 'https://www.microsoft.com/pt-br/software-download/windows11' }
        'suporte' {
            $f = Get-Fabricante
            if ($f) { Start-Process $f.Site } else { Start-Process ('https://www.google.com/search?q=' + [uri]::EscapeDataString((($script:IaResultado.Fabricante + ' ' + $script:IaResultado.Modelo).Trim()) + ' drivers suporte')) }
        }
        'windows_update' { Start-Process 'ms-settings:windowsupdate' }
        'importar' {
            if (-not $script:Winget) { try { $script:Winget = (Get-Command winget -ErrorAction Stop).Source } catch {} }
            if (-not $script:Winget) { Avisar 'O winget ainda não está disponível. Abra a Microsoft Store e atualize o "Instalador de Aplicativo".' 'Falta o winget' 'aviso'; return }
            $dlg = New-Object Microsoft.Win32.OpenFileDialog
            $dlg.Filter = 'Arquivo de reinstalação (*.json)|*.json'
            if ($dlg.ShowDialog() -ne $true) { return }
            [void](Start-Tarefa 'Reinstalando seus programas' ("& '{0}' import -i '{1}' --accept-source-agreements --accept-package-agreements --ignore-unavailable --disable-interactivity" -f $script:Winget, $dlg.FileName))
        }
        'preparar' { Start-PrepararWindows }
    }
}

function Start-PrepararWindows {
    $sel = @()
    if ($script:Tiles -and $script:Tiles.Count -gt 0) { $sel = @(Get-SelecaoInstalar) }
    if ($sel.Count -eq 0) { $sel = @($script:Catalogo | Where-Object { $script:CatalogoEssenciais -contains $_.Id }) }
    $txt = "•  Criar um ponto de restauração`n•  Aplicar o Boost e o modo Desempenho`n•  Remover o bloatware essencial`n•  Instalar: " + (($sel | ForEach-Object { $_.Nome }) -join ', ')
    $txt += "`n`nPara escolher outros programas, marque-os antes em Instalar programas."
    if (-not (Confirmar $txt 'Preparar o Windows?' 'Começar')) { return }
    $script:PosSel = $sel
    $o = $script:UI
    $o.BoostTitulo.Text = 'Preparando o Windows'
    $o.BoostSub.Text = 'Pode continuar usando o PC.'
    $o.BoostBarra.Value = 5
    $o.BoostEtapa.Text = 'Criando ponto de restauração...'
    $o.BoostLista.Children.Clear()
    $o.BoostResultado.Visibility = 'Collapsed'; $o.BtnBoostOk.Visibility = 'Collapsed'; $o.BoostNota.Text = ''
    $o.BoostOverlay.Visibility = 'Visible'
    Start-PontoRestauracao 'Misa Control - pos-formatacao' {
        param($ok)
        $o = $script:UI
        if ($ok) { Add-BoostLinha 'Ponto de restauração criado' } else { Add-BoostLinha 'Ponto de restauração não criado agora' 'aviso' }
        $o.BoostBarra.Value = 30
        $o.BoostEtapa.Text = 'Aplicando as otimizações...'; Update-Tela
        $n = Invoke-Recomendados
        Set-Modo 'desempenho' $true
        Update-Score | Out-Null
        Add-BoostLinha "$n otimizações aplicadas e modo Desempenho ativo"
        $o.BoostBarra.Value = 55
        $o.BoostEtapa.Text = 'Removendo bloatware (pode levar um minuto)...'
        $pk = @($script:Bloat | Where-Object { $_.Nivel -eq 'Essencial' } | ForEach-Object { $_.Pkg })
        Start-Async -Work $script:WorkRemoverAppx -Arg @{ Pkgs = $pk; Prov = $true } -Done {
            param($r)
            $n = 0; if ($r) { $n = $r.N }
            Add-BoostLinha "$n apps de fábrica removidos"
            if (-not $script:Visitado['PagInstalar']) { $script:Visitado['PagInstalar'] = $true; Render-Catalogo }
            Complete-PosFormatacao
        }
    }
}
