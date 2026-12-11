# ================================================================
#  RELATÓRIO DO PC (programa de testes)
#  Um arquivo de texto com o PC, o que o Cloud Boost conseguiu fazer nele, os ganhos
#  medidos e os erros. Pode ser gerado à mão (botão) ou, com permissão,
#  enviado sozinho uma vez por dia para a planilha da equipe.
#  Não leva nome de usuário, senhas, arquivos nem nada pessoal.
# ================================================================
$script:WorkRelatorio = {
    param($a)
    $L = New-Object System.Collections.Generic.List[string]
    function T([string]$x) { [void]$L.Add($x) }
    function Sec([string]$x) { T ''; T ('==== ' + $x + ' ====') }
    $r = @{ Texto = ''; Pc = ''; Win = ''; Cpu = ''; Gpu = ''; Ram = ''; Erro = $null }
    try {
        T ('Relatório do Cloud Boost ' + $a.Versao + ' - ' + (Get-Date -Format 'dd/MM/yyyy HH:mm'))
        T ('ID do PC: ' + $a.Id + '   Administrador: ' + $a.Admin)
        Sec 'COMPUTADOR'
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        $r.Pc = ('{0} {1}' -f $cs.Manufacturer, $cs.Model).Trim()
        $r.Win = ('{0} {1} (build {2}.{3})' -f $os.Caption, $cv.DisplayVersion, $cv.CurrentBuildNumber, $cv.UBR)
        $r.Cpu = ([string]$cpu.Name).Trim()
        $r.Ram = ('{0:N1} GB' -f ($cs.TotalPhysicalMemory / 1GB))
        T ('Modelo: ' + $r.Pc + '   Tipo: ' + $(if ($cs.PCSystemType -eq 2) { 'notebook' } else { 'desktop' }))
        T ('Windows: ' + $r.Win)
        T ('Processador: ' + $r.Cpu + ' - ' + $cpu.NumberOfCores + ' núcleos / ' + $cpu.NumberOfLogicalProcessors + ' threads')
        T ('RAM: ' + $r.Ram)
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
        $r.Gpu = (($gpus | ForEach-Object { $_.Name }) -join ' + ')
        foreach ($g in $gpus) { T ('Vídeo: ' + $g.Name + ' - driver ' + $g.DriverVersion + ' (' + $(try { ([datetime]$g.DriverDate).ToString('MM/yyyy') } catch { '?' }) + ')') }
        foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) { T ('Disco: ' + $d.FriendlyName + ' - ' + $d.MediaType + ' ' + $d.BusType + ' ' + [math]::Round($d.Size / 1GB) + ' GB') }
        $bat = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($bat) { T ('Bateria: ' + $bat.EstimatedChargeRemaining + '%  (status ' + $bat.BatteryStatus + ')') } else { T 'Bateria: não tem' }

        Sec 'O QUE O CLOUD BOOST CONSEGUE CONTROLAR AQUI'
        $asus = 'não (sem o driver ATKACPI da ASUS)'
        try { $d = [Misa.Asus]::Dispositivo(); if ($d -ne 0) { $asus = 'sim (0x{0:X8})' -f $d } } catch {}
        T ('Ventoinha ASUS: ' + $asus)
        $tz = $null; try { $tz = @(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop) } catch {}
        if ($tz -and $tz.Count) { T ('Sensor de temperatura: sim - ' + (($tz | ForEach-Object { '{0:N0} °C' -f (($_.CurrentTemperature / 10) - 273.15) }) -join ', ')) } else { T 'Sensor de temperatura: não (o Windows não informa)' }
        $bri = $null; try { $bri = (Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness -ErrorAction Stop | Select-Object -First 1).CurrentBrightness } catch {}
        if ($null -ne $bri) { T ('Brilho pela tela: sim - ' + $bri + '%') } else { T 'Brilho pela tela: não (monitor externo ou driver sem suporte)' }
        T ('Plano de energia: ' + ((powercfg /getactivescheme) -join ' ').Trim())
        $boost = [regex]::Matches((powercfg /q SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
        if ($boost.Count -ge 2) { T ('Turbo Boost (tomada/bateria): ' + [Convert]::ToInt32($boost[$boost.Count - 2].Groups[1].Value, 16) + ' / ' + [Convert]::ToInt32($boost[$boost.Count - 1].Groups[1].Value, 16) + '   (0 = desligado)') }
        try { T ('Animações do Windows (efeitos,menus,caixas,rolagem,dicas,seleção,minimizar): ' + [Misa.Anim]::Ler() + '   (0 = desligado)') } catch {}
        foreach ($s in @('SysMain', 'WSearch', 'DiagTrack')) { $x = Get-Service $s -ErrorAction SilentlyContinue; if ($x) { T ('Serviço ' + $s + ': ' + $x.Status + ' / ' + $x.StartType) } }

        Sec 'AGORA'
        $cpuUso = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction SilentlyContinue).PercentProcessorTime
        T ('Processador: ' + $cpuUso + '%   Memória em uso: ' + [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100) + '%   Ligado há: ' + [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours, 1) + ' h')
        T ('Processos rodando: ' + @(Get-Process).Count)

        foreach ($bloco in $a.Blocos) { Sec $bloco.T; foreach ($x in @($bloco.L)) { T ([string]$x) } }

        foreach ($f in @(@{ T = 'ERROS (últimas 60 linhas do erro.log)'; A = 'erro.log'; N = 60 }, @{ T = 'VENTOINHA (ventoinha.log)'; A = 'ventoinha.log'; N = 12 })) {
            Sec $f.T
            $arq = Join-Path $a.DataDir $f.A
            if (Test-Path -LiteralPath $arq) { foreach ($x in @(Get-Content -LiteralPath $arq -Tail $f.N -Encoding UTF8)) { T $x } } else { T '(vazio)' }
        }
        $r.Texto = ($L -join "`r`n")
    } catch { $r.Erro = $_.Exception.Message; $r.Texto = ($L -join "`r`n") + "`r`nERRO AO GERAR: " + $r.Erro }
    if ($a.Url) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $corpo = @{ id = $a.Id; versao = $a.Versao; pc = $r.Pc; windows = $r.Win; cpu = $r.Cpu; gpu = $r.Gpu; ram = $r.Ram; evento = $a.Evento; detalhes = $r.Texto.Substring(0, [math]::Min($r.Texto.Length, 45000)) } | ConvertTo-Json -Compress
            $wc = New-Object System.Net.WebClient
            $wc.Encoding = [Text.Encoding]::UTF8
            $wc.Headers.Add('Content-Type', 'application/json; charset=utf-8')
            [void]$wc.UploadString($a.Url, 'POST', $corpo)
            $r.Enviado = $true
        } catch { $r.ErroEnvio = $_.Exception.Message }
    }
    return $r
}

function Get-IdPc {
    $id = Get-Config 'id_pc' ''
    if (-not $id) { $id = ([guid]::NewGuid().ToString('N')).Substring(0, 8).ToUpper(); Set-Config 'id_pc' $id }
    return $id
}

# Dados que só a interface sabe (estado das otimizações, modo, ganhos, inicialização)
function Get-BlocosRelatorio {
    $b = @()
    $l = @('Modo atual: ' + (Get-ModoAtual) + '   Resfriamento: ' + $(if (Test-Resfriando) { 'ligado' } else { 'desligado' }))
    $l += ('Pontuação: ' + (Get-Pontuacao))
    $b += @{ T = 'CLOUD BOOST'; L = $l }
    # O que o motor sabe deste PC e o que ele travou
    $l = @()
    $P = $script:PerfilPc
    if ($P) {
        $l += ('Medido em: {0}' -f $P.Data)
        $l += ('{0} · {1} GB de RAM · {2} ({3} núcleos/{4} threads)' -f $(if ($P.Notebook) { 'Notebook' } else { 'Desktop' }), $P.RamGB, $P.Cpu, $P.Nucleos, $P.Threads)
        $l += ('Vídeo: ' + ((@($P.Gpus) | ForEach-Object { '{0} (WDDM {1}{2})' -f $_.Nome, $_.Wddm, $(if ($_.Dedicada) { ', dedicada' } else { '' }) }) -join ' + '))
        $l += ('Disco do Windows: {0} · Windows build {1} {2} · HVCI: {3} · Hibernação: {4}' -f $P.Disco, $P.Build, $P.Edicao, $P.Hvci, $P.Hibernacao)
    } else { $l += '(perfil ainda não medido)' }
    foreach ($t in $script:Tweaks) { $cp = Get-Compat $t; if ($cp[0] -ne 'ok') { $l += ('{0}: {1} - {2}' -f $(if ($cp[0] -eq 'nao') { 'NÃO SERVE' } else { 'ressalva' }), $t.Nome, $cp[1]) } }
    try { $l += ('Memória do próprio app: {0} MB' -f [math]::Round((Get-Process -Id $PID).PrivateMemorySize64 / 1MB)) } catch {}
    $b += @{ T = 'MOTOR (perfil do PC e compatibilidade)'; L = $l }
    $l = @()
    foreach ($t in $script:Tweaks) {
        $on = $false; try { $on = Test-TweakReal $t } catch {}
        $porMisa = Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml'))
        $l += ('{0} {1}{2}  [{3}]{4}' -f $(if ($on) { '[ligada] ' } else { '[  -   ] ' }), $t.Nome, $(if ($t.Rec) { ' (recomendada)' } else { '' }), $t.Id, $(if ($porMisa) { ' aplicada pelo Cloud Boost' } else { '' }))
    }
    if ($script:SvcIgnorar) { $l += ('Serviços que o Windows não deixou mudar: ' + ($script:SvcIgnorar -join ', ')) }
    $b += @{ T = 'OTIMIZAÇÕES'; L = $l }
    $l = @()
    if (Test-Path -LiteralPath $script:ArqGanhos) { $l += @(Get-Content -LiteralPath $script:ArqGanhos -Encoding UTF8) } else { $l += '(ainda sem medições)' }
    $b += @{ T = 'GANHOS MEDIDOS (ganhos.txt)'; L = $l }
    $l = @(); foreach ($h in @(Get-Historico | Select-Object -Last 25)) { $l += ('{0}  {1}  {2}' -f $h.Data, $h.Acao, $h.Item) }
    $b += @{ T = 'ÚLTIMAS AÇÕES'; L = $l }
    return $b
}

function Start-Relatorio([string]$Evento, [bool]$Salvar) {
    if ($script:RelRodando) { return }
    $script:RelRodando = $true
    $script:RelSalvar = $Salvar
    $url = ''
    if ((Get-Config 'rel_auto' '') -eq '1') { $url = Get-Config 'url_relatorio' '' }
    if ($Salvar) { $script:UI.BtnRelatorio.IsEnabled = $false; $script:UI.BtnRelatorio.Content = 'Gerando...' }
    $arg = @{ Versao = $script:Versao; Id = (Get-IdPc); Admin = (Test-Admin); DataDir = $script:DataDir; Blocos = (Get-BlocosRelatorio); Url = $url; Evento = $Evento }
    Start-Async -Work $script:WorkRelatorio -Arg $arg -Done {
        param($r)
        $script:RelRodando = $false
        $script:UI.BtnRelatorio.IsEnabled = $true; $script:UI.BtnRelatorio.Content = 'Gerar relatório'
        if (-not $r) { return }
        if ($r.Enviado) { Set-Config 'rel_enviado' (Get-Date).ToString('yyyy-MM-dd') }
        if ($r.ErroEnvio) { Write-ErroLog ('Relatório: ' + $r.ErroEnvio) }
        if ($script:RelSalvar) {
            # A Área de Trabalho costuma estar no OneDrive, que bloqueia programas abertos como
            # administrador ("Acesso negado"). Salva em Downloads (fora do OneDrive) ou na pasta
            # do Cloud Boost, e já copia o texto para colar direto no WhatsApp.
            $nome = 'Relatorio Cloud Boost ' + (Get-Date -Format 'dd-MM-yyyy HH-mm') + '.txt'
            $locais = @()
            try { $dl = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path; if ($dl -and $dl -notmatch 'OneDrive') { $locais += $dl } } catch {}
            $locais += (Join-Path $env:USERPROFILE 'Downloads')
            $locais += (Join-Path $script:DataDir 'Relatorios')
            $arq = $null
            foreach ($pasta in $locais) {
                try {
                    if (-not (Test-Path -LiteralPath $pasta)) { [void](New-Item -ItemType Directory -Path $pasta -Force -ErrorAction Stop) }
                    $tent = Join-Path $pasta $nome
                    [IO.File]::WriteAllText($tent, $r.Texto, (New-Object Text.UTF8Encoding $true))
                    $arq = $tent; break
                } catch {}
            }
            $copiado = $false
            try { [Windows.Clipboard]::SetText($r.Texto); $copiado = $true } catch {}
            if ($arq) {
                try { Start-Process explorer.exe ('/select,"' + $arq + '"') } catch {}
                $msg = 'Relatório salvo em ' + (Split-Path $arq -Parent) + '.'
                if ($copiado) { $msg += ' O texto também foi copiado: é só colar no WhatsApp.' }
                Show-Toast $msg
            } elseif ($copiado) {
                Show-Toast 'Não consegui salvar o arquivo, mas o relatório foi copiado: é só colar no WhatsApp.' 'aviso'
            } else {
                Avisar 'Não consegui salvar nem copiar o relatório. Tente de novo com o OneDrive pausado.' 'Não deu certo' 'aviso'
            }
        }
    }
}

function Update-RelAuto {
    $o = $script:UI
    $temUrl = [bool](Get-Config 'url_relatorio' '')
    if ($temUrl) { $o.LinhaRelAuto.Visibility = 'Visible' } else { $o.LinhaRelAuto.Visibility = 'Collapsed' }
    $script:RelCarregando = $true
    $o.ChkRelAuto.IsChecked = ((Get-Config 'rel_auto' '') -eq '1')
    $script:RelCarregando = $false
    # Primeira vez que o programa de testes existe: pergunta uma vez só
    if ($temUrl -and -not (Get-Config 'rel_perguntado' '') -and -not $script:ModoTeste -and $script:W.IsVisible) {
        Set-Config 'rel_perguntado' '1'
        $sim = Confirmar 'O Cloud Boost está em fase de testes. Posso mandar uma vez por dia um relatório técnico deste PC (modelo, o que funcionou, temperatura, ganhos e erros) para a equipe melhorar o app? Não vai nome, senha nem arquivo seu. Dá para desligar quando quiser em Meu perfil.' 'Ajudar nos testes?' 'Sim, quero ajudar' 'Agora não'
        if ($sim) { Set-Config 'rel_auto' '1'; $o.ChkRelAuto.IsChecked = $true; Start-Relatorio 'inicio' $false }
    }
}

$script:UI.BtnRelatorio.Add_Click({ Start-Relatorio 'manual' $true })
$script:UI.ChkRelAuto.Add_Click({
    if ($script:RelCarregando) { return }
    if ($script:UI.ChkRelAuto.IsChecked) { Set-Config 'rel_auto' '1'; Start-Relatorio 'inicio' $false } else { Set-Config 'rel_auto' '' }
})

# Uma vez por dia, alguns minutos depois de abrir (e de novo a cada hora, se o PC ficar ligado)
$script:TimerRelatorio = New-Object Windows.Threading.DispatcherTimer
$script:TimerRelatorio.Interval = [TimeSpan]::FromMinutes(4)
$script:TimerRelatorio.Add_Tick({
    $this.Interval = [TimeSpan]::FromMinutes(60)
    if ($script:ModoTeste) { return }
    if (-not (Get-Config 'rel_perguntado' '')) { Update-RelAuto }
    if ((Get-Config 'rel_auto' '') -ne '1' -or -not (Get-Config 'url_relatorio' '')) { return }
    if ((Get-Config 'rel_enviado' '') -eq (Get-Date).ToString('yyyy-MM-dd')) { return }
    Start-Relatorio 'diario' $false
})
$script:TimerRelatorio.Start()

# Quem já tinha "Menos animações" ligada antes da 3.9: aplica agora os efeitos que valem na hora
try {
    if (-not (Get-Config 'anim_spi' '')) {
        Set-Config 'anim_spi' '1'
        $tw = $script:Tweaks | Where-Object { $_.Id -eq 'animacoes' } | Select-Object -First 1
        if ($tw -and (Test-TweakReal $tw)) { [Misa.Anim]::Desligar() }
    }
} catch {}
Update-RelAuto
