# ================================================================
#  ENERGIA E CARREGADOR (no Raio-X)
#  Separa as causas de "fica trocando entre tomada e bateria":
#  mau contato (volta em segundos), carregador se protegendo (volta em minutos,
#  calor ou carga demais), carregador fraco (não carrega na tomada) e bateria gasta.
#  Fontes: eventos 105 do Kernel-Power (o Windows anota cada troca), relatório da
#  bateria (powercfg) e o que a bateria informa agora (root\wmi BatteryStatus).
# ================================================================
$script:WorkEnergia = {
    param($a)
    $r = @{ Trocas = @(); Bateria = $null; Agora = $null; Erro = $null; TemBateria = $true }
    try {
        # 1) Histórico de tomada/bateria dos últimos 7 dias
        $desde = (Get-Date).AddDays(-7)
        $ev = @()
        try { $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 105; StartTime = $desde } -ErrorAction Stop) } catch {}
        $l = New-Object System.Collections.ArrayList
        foreach ($e in $ev) {
            try {
                $x = [xml]$e.ToXml(); $d = @{}
                foreach ($n in $x.Event.EventData.Data) { $d[[string]$n.Name] = [string]$n.'#text' }
                $ac = ($d['AcOnline'] -eq 'true' -or $d['AcOnline'] -eq '1')
                $pct = $null
                if ($d['RemainingCapacity'] -and $d['FullChargeCapacity'] -and [double]$d['FullChargeCapacity'] -gt 0) { $pct = [int](100 * [double]$d['RemainingCapacity'] / [double]$d['FullChargeCapacity']) }
                [void]$l.Add(@{ T = $e.TimeCreated; Ac = $ac; Pct = $pct })
            } catch {}
        }
        $r.Trocas = @($l | Sort-Object { $_.T })
        # 2) Saúde da bateria
        $arq = Join-Path $env:TEMP 'cloudboost_bateria.xml'
        try {
            & powercfg.exe /batteryreport /xml /output $arq 2>$null | Out-Null
            if (Test-Path $arq) {
                $x = [xml](Get-Content -LiteralPath $arq -Raw)
                $b = @($x.BatteryReport.Batteries.Battery)[0]
                if ($b) { $r.Bateria = @{ Projeto = [double]$b.DesignCapacity; Atual = [double]$b.FullChargeCapacity; Ciclos = [string]$b.CycleCount; Modelo = ([string]$b.Manufacturer + ' ' + [string]$b.Id).Trim() } }
                Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue
            }
        } catch {}
        # 3) Agora: está na tomada? carregando a quanto?
        try {
            $bs = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus -ErrorAction Stop)[0]
            if ($bs) { $r.Agora = @{ Tomada = [bool]$bs.PowerOnline; Carregando = [bool]$bs.Charging; Taxa = [int]$bs.ChargeRate; Gasto = [int]$bs.DischargeRate; Volts = [double]$bs.Voltage / 1000 } }
        } catch {}
        try { $wb = @(Get-CimInstance Win32_Battery -ErrorAction Stop); if (-not $wb.Count) { $r.TemBateria = $false } else { $r.Pct = [int]$wb[0].EstimatedChargeRemaining } } catch {}
        try { $t = @(Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | ForEach-Object { ($_.CurrentTemperature / 10) - 273.15 }); if ($t.Count) { $r.Temp = [int]($t | Measure-Object -Maximum).Maximum } } catch {}
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-AnaliseEnergia {
    $o = $script:UI
    if ($script:EnergiaRodando) { return }
    $script:EnergiaRodando = $true
    $o.BtnEnergia.IsEnabled = $false
    $o.TxtEnergiaStatus.Text = 'Lendo o histórico de energia e o relatório da bateria (uns 10 segundos)...'
    $o.TxtEnergiaStatus.Visibility = 'Visible'
    foreach ($e in @($o.EnergiaGrade, $o.EnergiaVeredito)) { $e.Visibility = 'Collapsed' }
    $o.EnergiaLista.Children.Clear()
    Start-Async -Work $script:WorkEnergia -Done {
        param($r)
        $script:EnergiaRodando = $false
        $o = $script:UI
        $o.BtnEnergia.IsEnabled = $true; $o.BtnEnergia.Content = 'Analisar de novo'
        $o.TxtEnergiaStatus.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $o.TxtEnergiaVeredito.Text = 'Não consegui ler os dados de energia: ' + $(if ($r) { $r.Erro } else { 'a análise parou no meio' }) + '.'
            $o.EnergiaVeredito.Visibility = 'Visible'; return
        }
        try { Show-AnaliseEnergia $r } catch { Write-ErroLog ('Energia: ' + $_.Exception.Message) }
    }
}

function Show-AnaliseEnergia($r) {
    $o = $script:UI
    if (-not $r.TemBateria) {
        $o.TxtEnergiaVeredito.Text = 'Este PC não tem bateria (é de mesa ou está sem ela), então não há troca entre tomada e bateria para analisar.'
        $o.EnergiaVeredito.Visibility = 'Visible'; return
    }
    # Quedas da tomada e quanto tempo levou para voltar
    $t = @($r.Trocas); $quedas = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $t.Count; $i++) {
        if ($t[$i].Ac) { continue }
        $volta = $null
        for ($j = $i + 1; $j -lt $t.Count; $j++) { if ($t[$j].Ac) { $volta = ($t[$j].T - $t[$i].T).TotalSeconds; break } }
        [void]$quedas.Add(@{ T = $t[$i].T; Volta = $volta; Pct = $t[$i].Pct })
    }
    $rapidas = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -le 15 })
    $medias = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -gt 15 -and $_.Volta -le 180 })
    $suspeitas = $rapidas.Count + $medias.Count
    $hoje = @($quedas | Where-Object { $_.T -ge (Get-Date).Date -and $null -ne $_.Volta -and $_.Volta -le 180 }).Count
    $saude = $null
    if ($r.Bateria -and $r.Bateria.Projeto -gt 0 -and $r.Bateria.Atual -gt 0) { $saude = [int](100 * $r.Bateria.Atual / $r.Bateria.Projeto) }

    # Cartões
    $g = $o.EnergiaGrade; $g.Children.Clear()
    $eQ = 'ok'; if ($suspeitas -ge 5) { $eQ = 'ruim' } elseif ($suspeitas -gt 0) { $eQ = 'atencao' }
    [void]$g.Children.Add((New-CartaoPerda 'Quedas da tomada (7 dias)' ([string]$suspeitas) $(if ($hoje) { '· ' + $hoje + ' hoje' } else { '' }) $eQ))
    $eS = 'info'; $vS = '—'
    if ($null -ne $saude) { $vS = [string]$saude; $eS = 'ok'; if ($saude -lt 50) { $eS = 'ruim' } elseif ($saude -lt 70) { $eS = 'atencao' } }
    [void]$g.Children.Add((New-CartaoPerda 'Saúde da bateria' $vS '%' $eS))
    $vC = '—'; $eC = 'info'
    if ($r.Agora) {
        if ($r.Agora.Tomada -and $r.Agora.Taxa -gt 0) { $vC = '{0:N1}' -f ($r.Agora.Taxa / 1000); $eC = 'ok' }
        elseif ($r.Agora.Tomada) { $vC = '0'; $eC = $(if ($r.Pct -ge 95) { 'ok' } else { 'atencao' }) }
        else { $vC = 'na bateria'; $eC = 'info' }
    }
    [void]$g.Children.Add((New-CartaoPerda 'Carregando agora' $vC $(if ($vC -match '^[0-9]') { 'W' } else { '' }) $eC))
    $vT = '—'; $eT = 'info'; if ($r.Temp) { $vT = [string]$r.Temp; $eT = 'ok'; if ($r.Temp -ge 90) { $eT = 'ruim' } elseif ($r.Temp -ge 80) { $eT = 'atencao' } }
    [void]$g.Children.Add((New-CartaoPerda 'Temperatura' $vT '°C' $eT))
    $g.Visibility = 'Visible'

    # As últimas quedas, com o tempo que a tomada levou para voltar
    $lista = $o.EnergiaLista; $lista.Children.Clear()
    $ult = @($quedas | Where-Object { $null -ne $_.Volta -and $_.Volta -le 180 } | Select-Object -Last 8)
    if ($ult.Count) {
        $cab = New-Tb 'Últimas quedas da tomada' 12 'SemiBold' '#7D8594'; $cab.Margin = '0,6,0,4'
        [void]$lista.Children.Add($cab)
        for ($k = $ult.Count - 1; $k -ge 0; $k--) {
            $q = $ult[$k]
            $dur = $(if ($q.Volta -lt 60) { ('{0:N0} s' -f $q.Volta) } else { ('{0:N1} min' -f ($q.Volta / 60)) })
            $txt = $q.T.ToString('dd/MM HH:mm:ss') + '   ·   voltou em ' + $dur + $(if ($null -ne $q.Pct) { '   ·   bateria em ' + $q.Pct + '%' } else { '' })
            $tb = New-Tb $txt 13 'Normal' $(if ($q.Volta -le 15) { '#F0616D' } else { '#F0B429' })
            $tb.Margin = '0,2,0,2'
            [void]$lista.Children.Add($tb)
        }
    }

    # Veredito
    $l = New-Object System.Collections.ArrayList; $cor = '#3DD68C'
    if ($suspeitas -eq 0) {
        [void]$l.Add('Nos últimos 7 dias o Windows não registrou nenhuma queda rápida da tomada.')
        if (-not $t.Count) { [void]$l.Add('(Este PC não guardou o histórico de trocas. Se o problema acontecer de novo, rode a análise logo depois.)') }
    } elseif ($rapidas.Count -ge $medias.Count) {
        $cor = '#F0616D'
        [void]$l.Add(('Mais provável: MAU CONTATO. Em {0} das {1} quedas a tomada voltou em menos de 15 segundos, sinal de que a energia falha por um instante e volta: cabo, plugue ou a entrada de energia do notebook.' -f $rapidas.Count, $suspeitas))
        [void]$l.Add('Para confirmar: com o notebook ligado na tomada, mexa devagar o plugue na entrada e depois o cabo perto do carregador. Se trocar para bateria quando mexe, achou o ponto. Se for na entrada do notebook (o plugue fica frouxo), é conserto de assistência; se for no cabo, troque o carregador.')
    } else {
        $cor = '#F0B429'
        [void]$l.Add(('Mais provável: O CARREGADOR ESTÁ SE DESLIGANDO SOZINHO. Em {0} das {1} quedas a tomada levou de 15 segundos a 3 minutos para voltar: é o tempo de um carregador que se protege por calor ou por carga demais e depois religa.' -f $medias.Count, $suspeitas))
        [void]$l.Add('Para confirmar: deixe o carregador em lugar ventilado (fora do tapete, da cama ou de baixo do notebook), não carregue o celular pelo notebook enquanto usa, e veja se para. Se continuar, teste com outro carregador original de mesma potência.')
    }
    if ($suspeitas -gt 0) { [void]$l.Add('Carregar o celular pela USB do notebook soma até uns 10 W ao que o carregador precisa entregar. Com o PC exigindo bastante, um carregador no limite (ou já cansado) desarma.') }
    if ($null -ne $saude) {
        if ($saude -lt 50) { [void]$l.Add(('A bateria está gasta: guarda só {0}% da carga de quando era nova ({1} ciclos). Não causa a troca de tomada, mas faz a carga cair rápido; vale trocar.' -f $saude, $r.Bateria.Ciclos)) }
        elseif ($saude -lt 70) { [void]$l.Add(('A bateria já perdeu parte da capacidade: guarda {0}% da carga original.' -f $saude)) }
        else { [void]$l.Add(('A bateria está bem: guarda {0}% da carga original.' -f $saude)) }
    }
    if ($r.Agora -and $r.Agora.Tomada -and $r.Agora.Taxa -eq 0 -and $r.Pct -lt 90) { [void]$l.Add('Agora mesmo está na tomada, mas não está carregando (bateria abaixo de 90%). Se a ASUS estiver com o limite de carga ligado (MyASUS > Modo de cuidado da bateria), isso é normal; se não, é sinal de carregador fraco ou com defeito.') }
    if ($suspeitas -gt 0) { [void]$l.Add('Se trocar o carregador e mexer no plugue não mudarem nada, aí sim o problema pode estar na placa (no circuito de carga). Leve a uma assistência com este resultado.') }
    $o.TxtEnergiaVeredito.Text = ($l -join "`n`n"); $o.TxtEnergiaVeredito.Foreground = Brush $cor
    $o.EnergiaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Energia: {0} quedas suspeitas em 7 dias ({1} rápidas, {2} médias) | saúde da bateria {3}% | carregando {4}' -f $suspeitas, $rapidas.Count, $medias.Count, $saude, $vC)
}

$script:UI.BtnEnergia.Add_Click({ Start-AnaliseEnergia })
