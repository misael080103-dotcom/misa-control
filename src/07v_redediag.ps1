# ================================================================
#  DIAGNÓSTICO DE REDE EM CAMADAS
#  Do PC para fora: Wi-Fi (sinal) > roteador > internet > DNS, e VPN.
#  Só mede (ping, resolução de nomes e leitura do Wi-Fi); não muda nada.
# ================================================================
$script:RedeSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

$script:WorkRedeDiag = {
    param($a)
    $S = $a.Sync
    $r = @{ Erro = $null; Vpn = @(); VpnRota = $false; Wifi = $null; Cabo = $false; Gw = $null; GwPing = $null; Net = @{}; Dns = $null; DnsErros = 0 }
    function Ping-Varias([string]$Alvo, [int]$N) {
        $p = New-Object System.Net.NetworkInformation.Ping
        $t = New-Object System.Collections.ArrayList; $perd = 0
        for ($i = 0; $i -lt $N; $i++) {
            try { $x = $p.Send($Alvo, 1500); if ($x.Status -eq 'Success') { [void]$t.Add([double]$x.RoundtripTime) } else { $perd++ } } catch { $perd++ }
            Start-Sleep -Milliseconds 120
        }
        $res = @{ N = $N; Perdidos = $perd; Media = $null; Jitter = $null; Max = $null }
        if ($t.Count) {
            $res.Media = ($t | Measure-Object -Average).Average; $res.Max = ($t | Measure-Object -Maximum).Maximum
            $j = 0.0; for ($k = 1; $k -lt $t.Count; $k++) { $j += [math]::Abs($t[$k] - $t[$k - 1]) }
            $res.Jitter = $(if ($t.Count -gt 1) { $j / ($t.Count - 1) } else { 0 })
        }
        return $res
    }
    try {
        $S.Fase = 'Lendo as conexões...'; $S.Pct = 5
        $ativos = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
        $padraoVpn = 'VPN|TAP-|WireGuard|Wintun|Tunnel|OpenVPN|Fortinet|Cisco AnyConnect|McAfee|Norton|Proton|Kaspersky|Surfshark|Nord'
        foreach ($ad in $ativos) {
            $desc = [string]$ad.InterfaceDescription + ' ' + [string]$ad.Name
            if ($desc -match $padraoVpn) { $r.Vpn += [string]$ad.Name }
            elseif ([string]$ad.PhysicalMediaType -match '802\.3' -or $desc -match 'Ethernet|GbE|Realtek PCIe') { if ($desc -notmatch 'Virtual|Hyper-V|VMware|VirtualBox|Bluetooth') { $r.Cabo = $true } }
        }
        # Rota padrão: por onde a internet sai de verdade
        # Pergunta ao Windows qual placa ele usaria para chegar a 1.1.1.1: pega também as VPNs que
        # dividem a rota em 0.0.0.0/1 + 128.0.0.0/1 (como a do McAfee), que não aparecem como 0.0.0.0/0
        $rotas = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object { $_.RouteMetric + $_.InterfaceMetric })
        $saida = ''
        try { $fr = @(Find-NetRoute -RemoteIPAddress '1.1.1.1' -ErrorAction Stop); $saida = [string]($fr | Where-Object { $_.InterfaceAlias } | Select-Object -First 1).InterfaceAlias } catch {}
        if (-not $saida -and $rotas.Count) { $saida = [string]$rotas[0].InterfaceAlias }
        if ($saida -and $r.Vpn -contains $saida) { $r.VpnRota = $true }
        foreach ($pre in @('0.0.0.0/1', '128.0.0.0/1')) {
            foreach ($x in @(Get-NetRoute -DestinationPrefix $pre -ErrorAction SilentlyContinue)) { if ($r.Vpn -contains [string]$x.InterfaceAlias) { $r.VpnRota = $true } }
        }
        $r.Saida = $saida
        # Roteador: o gateway da placa física (não o da VPN)
        foreach ($ro in $rotas) {
            if ($r.Vpn -contains [string]$ro.InterfaceAlias) { continue }
            if ($ro.NextHop -and $ro.NextHop -ne '0.0.0.0') { $r.Gw = [string]$ro.NextHop; break }
        }
        # Wi-Fi: sinal, banda, canal e velocidade do link (netsh funciona em qualquer idioma com estes padrões)
        $S.Fase = 'Lendo o Wi-Fi...'; $S.Pct = 10
        try {
            $txt = (& netsh wlan show interfaces) 2>$null
            if ($txt -and ($txt -join "`n") -match '(?m)^\s*(Estado|State)\s*:\s*(conectado|connected)') {
                $w = @{}
                foreach ($l in $txt) {
                    if ($l -match '^\s*SSID\s*:\s*(.+)$') { $w.Ssid = $Matches[1].Trim() }
                    elseif ($l -match '^\s*(Sinal|Signal)\s*:\s*(\d+)\s*%') { $w.Sinal = [int]$Matches[2] }
                    elseif ($l -match '^\s*(Canal|Channel)\s*:\s*(\d+)') { $w.Canal = [int]$Matches[2] }
                    elseif ($l -match '^\s*(Banda|Band)\s*:\s*(.+)$') { $w.Banda = $Matches[2].Trim() }
                    elseif ($l -match '^\s*(Tipo de r.dio|Radio type)\s*:\s*(.+)$') { $w.Radio = $Matches[2].Trim() }
                    elseif ($l -match '(recep|Receive rate).*:\s*([\d\.,]+)') { $w.Recebe = [double]($Matches[2] -replace ',', '.') }
                }
                if (-not $w.Banda -and $w.Canal) { $w.Banda = $(if ($w.Canal -gt 14) { '5 GHz' } else { '2,4 GHz' }) }
                $r.Wifi = $w
            }
        } catch {}
        if ($r.Gw) { $S.Fase = 'Testando o roteador...'; $S.Pct = 18; $r.GwPing = Ping-Varias $r.Gw 25 }
        $S.Fase = 'Testando a internet (Cloudflare)...'; $S.Pct = 42; $r.Net['1.1.1.1'] = Ping-Varias '1.1.1.1' 25
        $S.Fase = 'Testando a internet (Google)...'; $S.Pct = 66; $r.Net['8.8.8.8'] = Ping-Varias '8.8.8.8' 25
        # DNS: tempo para descobrir o endereço de sites conhecidos (sem o cache do PC)
        $S.Fase = 'Testando o DNS...'; $S.Pct = 88
        $nomes = @('www.google.com', 'www.youtube.com', 'www.microsoft.com', 'www.whatsapp.com', 'www.instagram.com')
        # Qual DNS a placa de saída usa agora (para medir todos do mesmo jeito: direto no servidor)
        $atual = $null
        try { if ($saida) { $atual = @((Get-DnsClientServerAddress -InterfaceAlias $saida -AddressFamily IPv4 -ErrorAction Stop).ServerAddresses)[0] } } catch {}
        $r.DnsAtualIp = $atual
        $r.DnsAtualNome = $(if ($atual -in @('1.1.1.1', '1.0.0.1')) { 'Cloudflare' } elseif ($atual -in @('8.8.8.8', '8.8.4.4')) { 'Google' } else { 'do roteador' })
        $tempos = @()
        foreach ($nome in $nomes) {
            try {
                $sw = [Diagnostics.Stopwatch]::StartNew()
                if ($atual) { [void](Resolve-DnsName -Name $nome -Type A -Server $atual -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop) }
                else { [void](Resolve-DnsName -Name $nome -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop) }
                $tempos += $sw.Elapsed.TotalMilliseconds
            } catch { $r.DnsErros++ }
        }
        if ($tempos.Count) { $r.Dns = ($tempos | Measure-Object -Average).Average }
        # Compara com Cloudflare e Google na mesma hora, sem trocar nada: só sugere troca se for mais rápido de verdade
        $r.DnsAlt = @{}
        if (-not $r.VpnRota) {
            foreach ($alt in @(@('Cloudflare', '1.1.1.1'), @('Google', '8.8.8.8'))) {
                if ($alt[0] -eq $r.DnsAtualNome) { continue }
                $tt = @()
                foreach ($nome in $nomes) {
                    try { $sw = [Diagnostics.Stopwatch]::StartNew(); [void](Resolve-DnsName -Name $nome -Type A -Server $alt[1] -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop); $tt += $sw.Elapsed.TotalMilliseconds } catch {}
                }
                if ($tt.Count -ge 3) { $r.DnsAlt[$alt[0]] = ($tt | Measure-Object -Average).Average }
            }
        }
        $S.Pct = 100; $S.Fase = 'Pronto'
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-RedeDiag {
    $o = $script:UI
    if ($script:RedeDiagRodando) { return }
    $script:RedeDiagRodando = $true
    $o.BtnRedeDiag.IsEnabled = $false
    $o.RedeDiagGrade.Visibility = 'Collapsed'; $o.RedeDiagVeredito.Visibility = 'Collapsed'
    $o.RedeDiagBarra.Value = 0; $o.RedeDiagBarraLinha.Visibility = 'Visible'
    $script:RedeSync.Pct = 0; $script:RedeSync.Fase = 'Começando...'
    $script:TimerRedeDiag.Start()
    Start-Async -Work $script:WorkRedeDiag -Arg @{ Sync = $script:RedeSync } -Done {
        param($r)
        $script:RedeDiagRodando = $false
        $script:TimerRedeDiag.Stop()
        $o = $script:UI
        $o.BtnRedeDiag.IsEnabled = $true; $o.BtnRedeDiag.Content = 'Diagnosticar de novo'
        $o.RedeDiagBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtRedeDiag.Text = 'O diagnóstico não terminou: ' + $e
            Write-ErroLog ('Diagnóstico de rede: ' + $e)
            return
        }
        Show-RedeDiag $r
    }
}
$script:TimerRedeDiag = New-Object Windows.Threading.DispatcherTimer
$script:TimerRedeDiag.Interval = [TimeSpan]::FromMilliseconds(300)
$script:TimerRedeDiag.Add_Tick({
    $o = $script:UI
    $o.RedeDiagBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $o.RedeDiagBarra.Value ([double]$script:RedeSync.Pct) 280))
    $o.RedeDiagFase.Text = [string]$script:RedeSync.Fase
})

# Cartão de uma camada: título, número grande, detalhe e cor do estado
function New-CartaoRede([string]$Titulo, [string]$Valor, [string]$Detalhe, [string]$Estado) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $c = New-Card; $c.Margin = '0,0,0,10'
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
    $t1 = New-Tb $Titulo.ToUpper() 11 'SemiBold' $cores[$Estado]; $t1.HorizontalAlignment = 'Center'
    $t2 = New-Tb $Valor 22 'Bold'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,6,0,0'
    $t3 = New-Tb $Detalhe 11.5 'Normal' '#8B93A1'; $t3.HorizontalAlignment = 'Center'; $t3.TextAlignment = 'Center'; $t3.TextWrapping = 'Wrap'; $t3.Margin = '0,3,0,0'
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$sp.Children.Add($t3)
    $c.Child = $sp
    return $c
}
function Get-EstadoPing($p, [double]$Bom, [double]$Ruim) {
    if (-not $p -or $null -eq $p.Media) { return 'ruim' }
    $perda = 100 * $p.Perdidos / $p.N
    if ($perda -gt 2 -or $p.Media -gt $Ruim) { return 'ruim' }
    if ($perda -gt 0 -or $p.Media -gt $Bom -or $p.Jitter -gt 15) { return 'atencao' }
    return 'ok'
}
function Format-Ping($p) {
    if (-not $p -or $null -eq $p.Media) { return @('sem resposta', 'nenhum pacote voltou') }
    $perda = 100 * $p.Perdidos / $p.N
    return @(('{0:N0} ms' -f $p.Media), ('variação {0:N0} ms · perda {1:N0}%' -f $p.Jitter, $perda))
}
function Show-RedeDiag($r) {
    $o = $script:UI
    $g = $o.RedeDiagGrade; $g.Children.Clear()
    # 1) Conexão local
    if ($r.Wifi) {
        $w = $r.Wifi
        $est = 'ok'; if ($w.Sinal -lt 40) { $est = 'ruim' } elseif ($w.Sinal -lt 65) { $est = 'atencao' }
        $det = @(); if ($w.Banda) { $det += $w.Banda }; if ($w.Recebe) { $det += ('{0:N0} Mbps' -f $w.Recebe) }
        [void]$g.Children.Add((New-CartaoRede 'Wi-Fi' ('{0}% de sinal' -f $w.Sinal) ($det -join ' · ') $est))
    } elseif ($r.Cabo) {
        [void]$g.Children.Add((New-CartaoRede 'Conexão' 'Cabo' 'a mais estável' 'ok'))
    } else {
        [void]$g.Children.Add((New-CartaoRede 'Conexão' '—' 'não identifiquei Wi-Fi nem cabo' 'info'))
    }
    # 2) Roteador
    $estGw = 'info'
    if ($r.Gw) { $estGw = Get-EstadoPing $r.GwPing 8 30; $f = Format-Ping $r.GwPing; [void]$g.Children.Add((New-CartaoRede 'Roteador' $f[0] $f[1] $estGw)) }
    else { [void]$g.Children.Add((New-CartaoRede 'Roteador' '—' 'não encontrei o roteador' 'info')) }
    # 3) Internet: o melhor dos dois destinos
    $net = @($r.Net.Values | Where-Object { $null -ne $_.Media } | Sort-Object { $_.Media })
    $melhor = $null; if ($net.Count) { $melhor = $net[0] } else { $melhor = $r.Net['1.1.1.1'] }
    $estNet = Get-EstadoPing $melhor 60 120
    $f = Format-Ping $melhor; [void]$g.Children.Add((New-CartaoRede 'Internet' $f[0] $f[1] $estNet))
    # 4) DNS
    $estDns = 'ok'
    if ($null -eq $r.Dns) { $estDns = 'ruim'; [void]$g.Children.Add((New-CartaoRede 'DNS' 'falhou' 'não consegui descobrir os endereços' 'ruim')) }
    else {
        if ($r.Dns -gt 150 -or $r.DnsErros -gt 1) { $estDns = 'ruim' } elseif ($r.Dns -gt 70) { $estDns = 'atencao' }
        $detDns = 'o seu (' + $r.DnsAtualNome + '), para achar cada site'
        if ($r.DnsAlt -and $r.DnsAlt.Count) { $detDns = 'o seu: ' + $r.DnsAtualNome + ' · ' + (@($r.DnsAlt.GetEnumerator() | Sort-Object Name | ForEach-Object { '{0} {1:N0} ms' -f $_.Name, $_.Value }) -join ' · ') }
        [void]$g.Children.Add((New-CartaoRede 'DNS' ('{0:N0} ms' -f $r.Dns) $detDns $estDns))
    }
    Set-EspacoGrade $g 12
    $g.Visibility = 'Visible'

    # DNS alternativo só conta se for bem mais rápido (20% e 15 ms)
    $dnsMelhor = $null
    if ($r.Dns -and $r.DnsAlt -and $r.DnsAlt.Count) {
        $b = @($r.DnsAlt.GetEnumerator() | Sort-Object Value)[0]
        if ($b.Value -lt $r.Dns * 0.8 -and ($r.Dns - $b.Value) -gt 15) { $dnsMelhor = $b }
    }
    # Veredito: da camada mais perto do PC para a mais longe
    $msg = ''; $cor = '#3DD68C'
    $perdaNet = 0; if ($melhor) { $perdaNet = 100 * $melhor.Perdidos / $melhor.N }
    $vpnSuspeita = ($r.Vpn.Count -gt 0 -and $estGw -ne 'ruim' -and ($estNet -eq 'ruim' -or ($melhor -and $melhor.Media -gt 80)))
    if (($r.VpnRota -and $melhor -and $melhor.Media -gt 80) -or $vpnSuspeita) {
        $msg = 'A VPN (' + ($r.Vpn -join ', ') + ') está ligada e a internet passa por ela: o roteador responde rápido, mas tudo depois dele fica lento. Isso explica o atraso alto. Para jogar, chamadas e música online, desligue a VPN e rode o diagnóstico de novo.'
        $cor = '#F0B429'
    } elseif ($r.Wifi -and $r.Wifi.Sinal -lt 40) {
        $msg = 'O problema está no Wi-Fi: o sinal está fraco (' + $r.Wifi.Sinal + '%). Chegue mais perto do roteador, tire obstáculos do caminho ou use cabo.'
        $cor = '#F0616D'
    } elseif ($estGw -eq 'ruim') {
        $msg = 'O problema está entre o PC e o roteador (Wi-Fi ou o próprio roteador). Teste com cabo; se melhorar, é o Wi-Fi. Reiniciar o roteador também costuma ajudar.'
        $cor = '#F0616D'
    } elseif ($estNet -eq 'ruim') {
        $msg = 'O roteador responde bem, mas a internet não: o problema está no provedor. Se continuar, vale ligar para a operadora com estes números.'
        $cor = '#F0616D'
    } elseif ($estDns -ne 'ok' -and $dnsMelhor) {
        $msg = ('A conexão está boa, mas o DNS está devagar ({0:N0} ms). O {1} respondeu em {2:N0} ms agora há pouco: vale usar o botão dele aqui embaixo (dá para desfazer).' -f $r.Dns, $dnsMelhor.Name, $dnsMelhor.Value)
        $cor = '#F0B429'
    } elseif ($estDns -ne 'ok' -and $r.DnsAlt -and $r.DnsAlt.Count) {
        $msg = ('Conexão boa. O seu DNS ({1}) leva {0:N0} ms, e os outros não foram mais rápidos agora: o atual já é a melhor opção, não precisa trocar.' -f $r.Dns, $r.DnsAtualNome)
    } elseif ($estDns -eq 'ruim') {
        $msg = 'A conexão está boa, mas o DNS está lento: os sites demoram para começar a abrir.'
        $cor = '#F0B429'
    } elseif ($estGw -eq 'atencao' -or $estNet -eq 'atencao' -or ($r.Wifi -and $r.Wifi.Sinal -lt 65)) {
        $msg = 'Funciona, mas com oscilação. Em jogo ou chamada isso pode aparecer como pequenas travadas.'
        if ($r.Wifi) { $msg += ' No Wi-Fi, a rede de 5 GHz e ficar mais perto do roteador ajudam.' }
        $cor = '#F0B429'
    } else {
        $msg = 'Tudo certo: Wi-Fi, roteador, internet e DNS respondendo bem.'
    }
    if ($r.VpnRota -and -not ($melhor -and $melhor.Media -gt 80)) { $msg += ' A VPN (' + ($r.Vpn -join ', ') + ') está ligada, mas sem prejudicar o atraso agora.' }
    $o.TxtRedeVeredito.Text = $msg
    $o.TxtRedeVeredito.Foreground = Brush $cor
    $o.RedeDiagVeredito.Visibility = 'Visible'
    $o.TxtRedeDiag.Text = 'Diagnóstico de ' + (Get-Date).ToString('dd/MM HH:mm') + '. Só mede: nada foi mudado no PC.'
    $ld = '-'; if ($melhor -and $null -ne $melhor.Media) { $ld = ('{0:N0} ms' -f $melhor.Media) }
    Write-Log 'INFO' ('Diagnóstico de rede: wifi=' + $(if ($r.Wifi) { [string]$r.Wifi.Sinal + '%' } else { '-' }) + ' gw=' + $(if ($r.GwPing -and $r.GwPing.Media) { [math]::Round($r.GwPing.Media) } else { '-' }) + ' internet=' + $ld + ' dns=' + $(if ($r.Dns) { [math]::Round($r.Dns) } else { '-' }) + ' vpn=' + ($r.Vpn -join ',') + ' rota_vpn=' + $r.VpnRota + ' saida=' + $r.Saida + ' dns_alt=' + (@($r.DnsAlt.GetEnumerator() | ForEach-Object { $_.Name + ':' + [math]::Round($_.Value) }) -join ','))
}
$script:UI.BtnRedeDiag.Add_Click({ Start-RedeDiag })
