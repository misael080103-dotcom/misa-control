# ================================================================
#  PERDA DE PACOTES (ritmo de jogo) E "ONDE ESTÁ A PERDA?" (caminho até o destino)
# ================================================================
$script:PerdaSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

# Manda 15 pacotes por segundo, sem esperar a resposta do anterior (como um jogo faz)
$script:WorkPerda = {
    param($a)
    $s = $a.Sync
    $r = @{ Host = $a.Host; Rtt = @(); Erro = $null }
    try {
        $ip = $null
        try { $ip = @([Net.Dns]::GetHostAddresses($a.Host) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0] } catch {}
        if (-not $ip) { $r.Erro = 'não achei o endereço "' + $a.Host + '"'; return $r }
        $buf = New-Object byte[] 32
        $tarefas = New-Object System.Collections.ArrayList
        $passo = [int](1000 / $a.Ritmo)
        $rel = [Diagnostics.Stopwatch]::StartNew()
        for ($i = 0; $i -lt $a.N; $i++) {
            $p = New-Object System.Net.NetworkInformation.Ping
            [void]$tarefas.Add($p.SendPingAsync($ip, 1000, $buf))
            $s.Pct = [int](95 * ($i + 1) / $a.N)
            $s.Fase = 'Pacote ' + ($i + 1) + ' de ' + $a.N
            $falta = ($i + 1) * $passo - $rel.ElapsedMilliseconds
            if ($falta -gt 0) { Start-Sleep -Milliseconds $falta }
        }
        $s.Fase = 'Esperando os últimos pacotes...'
        try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tarefas.ToArray(), 2500) } catch {}
        $l = New-Object System.Collections.ArrayList
        foreach ($t in $tarefas) {
            $v = -1.0
            try { if ($t.Status -eq 'RanToCompletion' -and $t.Result.Status -eq 'Success') { $v = [double]$t.Result.RoundtripTime } } catch {}
            [void]$l.Add($v)
        }
        $r.Rtt = $l.ToArray()
        $r.Ip = $ip.ToString()
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

# Descobre os saltos (TTL crescente) e depois testa todos juntos, em rodadas
$script:WorkRota = {
    param($a)
    $s = $a.Sync
    $r = @{ Host = $a.Host; Saltos = @(); Chegou = $false; Erro = $null }
    try {
        $ip = $null
        try { $ip = @([Net.Dns]::GetHostAddresses($a.Host) | Where-Object { $_.AddressFamily -eq 'InterNetwork' })[0] } catch {}
        if (-not $ip) { $r.Erro = 'não achei o endereço "' + $a.Host + '"'; return $r }
        $buf = New-Object byte[] 32
        $saltos = New-Object System.Collections.ArrayList
        $p = New-Object System.Net.NetworkInformation.Ping
        for ($ttl = 1; $ttl -le 20; $ttl++) {
            $s.Pct = [int](35 * $ttl / 20); $s.Fase = 'Descobrindo o caminho: salto ' + $ttl
            $op = New-Object System.Net.NetworkInformation.PingOptions -ArgumentList $ttl, $true
            $end = $null; $fim = $false
            for ($t = 0; $t -lt 2 -and -not $end; $t++) {
                try {
                    $x = $p.Send($ip, 1000, $buf, $op)
                    if ($x.Status -eq 'TtlExpired' -or $x.Status -eq 'Success') { $end = $x.Address.ToString(); $fim = ($x.Status -eq 'Success') }
                } catch {}
            }
            [void]$saltos.Add(@{ N = $ttl; Ip = $end; Enviados = 0; Perdidos = 0; Soma = 0.0; Ok = 0 })
            if ($fim) { $r.Chegou = $true; break }
        }
        $rodadas = 20
        for ($k = 0; $k -lt $rodadas; $k++) {
            $s.Pct = 35 + [int](63 * ($k + 1) / $rodadas); $s.Fase = 'Testando todos os saltos: rodada ' + ($k + 1) + ' de ' + $rodadas
            $tarefas = @{}
            foreach ($h in $saltos) {
                if (-not $h.Ip) { continue }
                $pp = New-Object System.Net.NetworkInformation.Ping
                $tarefas[$h.N] = $pp.SendPingAsync($h.Ip, 1000, $buf)
            }
            try { [void][Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($tarefas.Values), 1500) } catch {}
            foreach ($h in $saltos) {
                if (-not $tarefas.ContainsKey($h.N)) { continue }
                $t = $tarefas[$h.N]; $h.Enviados++
                $ok = $false
                try { if ($t.Status -eq 'RanToCompletion' -and $t.Result.Status -eq 'Success') { $ok = $true; $h.Soma += [double]$t.Result.RoundtripTime; $h.Ok++ } } catch {}
                if (-not $ok) { $h.Perdidos++ }
            }
            Start-Sleep -Milliseconds 120
        }
        $r.Saltos = $saltos.ToArray()
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:TimerPerda = New-Object Windows.Threading.DispatcherTimer
$script:TimerPerda.Interval = [TimeSpan]::FromMilliseconds(250)
$script:TimerPerda.Add_Tick({
    $o = $script:UI
    $b = $o.PerdaBarra; $f = $o.PerdaFase
    if ($script:PerdaModo -eq 'rota') { $b = $o.RotaBarra; $f = $o.RotaFase }
    $b.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $b.Value ([double]$script:PerdaSync.Pct) 240))
    $f.Text = [string]$script:PerdaSync.Fase
})

function New-CartaoPerda([string]$Titulo, [string]$Valor, [string]$Unid, [string]$Estado) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $c = New-Card; $c.Margin = '0,0,10,10'; $c.Padding = '16,14'
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
    $t1 = New-Tb $Titulo 12 'SemiBold' $cores[$Estado]; $t1.HorizontalAlignment = 'Center'
    $linha = New-Object Windows.Controls.TextBlock; $linha.HorizontalAlignment = 'Center'; $linha.Margin = '0,6,0,0'
    $r1 = New-Object Windows.Documents.Run $Valor; $r1.FontSize = 24; $r1.FontWeight = 'Bold'; $r1.Foreground = Brush '#ECEEF2'
    $r2 = New-Object Windows.Documents.Run (' ' + $Unid); $r2.FontSize = 13; $r2.Foreground = Brush '#8B93A1'
    [void]$linha.Inlines.Add($r1); [void]$linha.Inlines.Add($r2)
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($linha)
    $c.Child = $sp
    return $c
}

function Start-PerdaPacotes {
    $o = $script:UI
    if ($script:PerdaRodando) { return }
    $alvo = $o.TxtPingHost.Text.Trim(); if (-not $alvo) { $alvo = '1.1.1.1'; $o.TxtPingHost.Text = $alvo }
    $script:PerdaRodando = $true; $script:PerdaModo = 'perda'
    $o.BtnPing.IsEnabled = $false; $o.BtnRota.IsEnabled = $false
    foreach ($e in @($o.PerdaGrade, $o.PerdaGrafBorda, $o.PerdaLegenda, $o.PerdaVeredito)) { $e.Visibility = 'Collapsed' }
    $o.PerdaBarra.Value = 0; $o.PerdaBarraLinha.Visibility = 'Visible'
    $script:PerdaSync.Pct = 0; $script:PerdaSync.Fase = 'Começando...'
    $script:TimerPerda.Start()
    Start-Async -Work $script:WorkPerda -Arg @{ Sync = $script:PerdaSync; Host = $alvo; N = 150; Ritmo = 15 } -Done {
        param($r)
        $script:PerdaRodando = $false; $script:TimerPerda.Stop()
        $o = $script:UI
        $o.BtnPing.IsEnabled = $true; $o.BtnRota.IsEnabled = $true; $o.BtnPing.Content = 'Testar de novo'
        $o.PerdaBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtPerdaVeredito.Text = 'O teste não terminou: ' + $e + '.'; $o.TxtPerdaVeredito.Foreground = Brush '#F0616D'
            $o.PerdaVeredito.Visibility = 'Visible'
            Write-Log 'AVISO' ('Perda de pacotes: ' + $e)
            return
        }
        Show-PerdaPacotes $r
    }
}

function Show-PerdaPacotes($r) {
    $o = $script:UI
    $rtt = @($r.Rtt); $n = $rtt.Count
    $ok = @($rtt | Where-Object { $_ -ge 0 })
    $perdidos = $n - $ok.Count
    $perda = 0.0; if ($n) { $perda = 100.0 * $perdidos / $n }
    $media = $null; $jitter = 0.0; $mediana = 0.0
    if ($ok.Count) {
        $media = ($ok | Measure-Object -Average).Average
        $ord = @($ok | Sort-Object); $mediana = [double]$ord[[int][math]::Floor($ord.Count / 2)]
        $soma = 0.0; for ($k = 1; $k -lt $ok.Count; $k++) { $soma += [math]::Abs([double]$ok[$k] - [double]$ok[$k - 1]) }
        if ($ok.Count -gt 1) { $jitter = $soma / ($ok.Count - 1) }
    }
    # Atrasado: chegou, mas muito depois do normal desta conexão (jogo sente como travada)
    $limite = [math]::Max(100.0, 2.5 * $mediana)
    $atrasados = @($ok | Where-Object { $_ -gt $limite }).Count
    $pctAtraso = 0.0; if ($n) { $pctAtraso = 100.0 * $atrasados / $n }

    $g = $o.PerdaGrade; $g.Children.Clear()
    $e1 = 'ok'; if ($perda -gt 2) { $e1 = 'ruim' } elseif ($perda -gt 0) { $e1 = 'atencao' }
    $e2 = 'ok'; if ($pctAtraso -gt 3) { $e2 = 'ruim' } elseif ($pctAtraso -gt 0) { $e2 = 'atencao' }
    $e3 = 'info'; $vMedia = '—'
    if ($null -ne $media) { $vMedia = '{0:N0}' -f $media; $e3 = 'ok'; if ($media -gt 120) { $e3 = 'ruim' } elseif ($media -gt 60) { $e3 = 'atencao' } }
    $e4 = 'ok'; if ($jitter -gt 30) { $e4 = 'ruim' } elseif ($jitter -gt 10) { $e4 = 'atencao' }
    [void]$g.Children.Add((New-CartaoPerda 'Perda' ('{0:N1}' -f $perda) '%' $e1))
    [void]$g.Children.Add((New-CartaoPerda 'Atrasados' ('{0:N1}' -f $pctAtraso) '%' $e2))
    [void]$g.Children.Add((New-CartaoPerda 'Ping médio' $vMedia 'ms' $e3))
    [void]$g.Children.Add((New-CartaoPerda 'Variação (jitter)' ('{0:N1}' -f $jitter) 'ms' $e4))
    $g.Visibility = 'Visible'

    # Gráfico: uma barra por pacote, na ordem em que saiu
    $graf = $o.PerdaGraf; $graf.Children.Clear(); $graf.Columns = [math]::Max(1, $n)
    $teto = [math]::Max(40.0, [math]::Min(400.0, 2.0 * $limite))
    foreach ($v in $rtt) {
        $b = New-Object Windows.Controls.Border
        $b.Margin = '0.6,0'; $b.CornerRadius = 1.5; $b.VerticalAlignment = 'Bottom'
        if ($v -lt 0) { $b.Height = 56; $b.Background = Brush '#F0616D' }
        else {
            $b.Height = [math]::Max(4.0, [math]::Min(56.0, 56.0 * $v / $teto))
            if ($v -gt $limite) { $b.Background = Brush '#F0B429' } else { $b.Background = Brush '#5AA9F0' }
        }
        [void]$graf.Children.Add($b)
    }
    $o.PerdaGrafBorda.Visibility = 'Visible'; $o.PerdaLegenda.Visibility = 'Visible'

    $txt = 'Conexão estável: nenhum pacote perdido e ping regular.'; $cor = '#3DD68C'
    if ($null -eq $media) { $txt = 'Nenhum pacote voltou. Confira o destino ou se a internet está ligada.'; $cor = '#F0616D' }
    elseif ($perda -gt 1) { $txt = ('{0} de {1} pacotes se perderam. Isso causa travadas e "teleporte" no jogo. Use "Analisar o caminho" abaixo para ver onde a perda começa.' -f $perdidos, $n); $cor = '#F0616D' }
    elseif ($perda -gt 0 -or $pctAtraso -gt 3 -or $jitter -gt 15) { $txt = 'Funciona, mas com oscilações. No Wi-Fi, chegue mais perto do roteador ou teste no cabo e compare.'; $cor = '#F0B429' }
    $o.TxtPerdaVeredito.Text = $txt; $o.TxtPerdaVeredito.Foreground = Brush $cor
    $o.PerdaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Perda de pacotes ({0}): perda {1:N1}% | atrasados {2:N1}% | média {3} ms | jitter {4:N1} ms' -f $r.Host, $perda, $pctAtraso, $vMedia, $jitter)
}

function Test-IpPrivado([string]$Ip) {
    return ($Ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.)')
}

function Start-RotaPerda {
    $o = $script:UI
    if ($script:PerdaRodando) { return }
    $alvo = $o.TxtPingHost.Text.Trim(); if (-not $alvo) { $alvo = '1.1.1.1'; $o.TxtPingHost.Text = $alvo }
    $script:PerdaRodando = $true; $script:PerdaModo = 'rota'
    $o.BtnPing.IsEnabled = $false; $o.BtnRota.IsEnabled = $false
    $o.RotaLista.Children.Clear(); $o.RotaVeredito.Visibility = 'Collapsed'
    $o.RotaBarra.Value = 0; $o.RotaBarraLinha.Visibility = 'Visible'
    $script:PerdaSync.Pct = 0; $script:PerdaSync.Fase = 'Começando...'
    $script:TimerPerda.Start()
    Start-Async -Work $script:WorkRota -Arg @{ Sync = $script:PerdaSync; Host = $alvo } -Done {
        param($r)
        $script:PerdaRodando = $false; $script:TimerPerda.Stop()
        $o = $script:UI
        $o.BtnPing.IsEnabled = $true; $o.BtnRota.IsEnabled = $true; $o.BtnRota.Content = 'Analisar de novo'
        $o.RotaBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'a análise parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.TxtRotaVeredito.Text = 'A análise não terminou: ' + $e + '.'; $o.TxtRotaVeredito.Foreground = Brush '#F0616D'
            $o.RotaVeredito.Visibility = 'Visible'
            return
        }
        Show-RotaPerda $r
    }
}

function Show-RotaPerda($r) {
    $o = $script:UI
    $lista = $o.RotaLista; $lista.Children.Clear()
    $saltos = @($r.Saltos)
    $resp = @($saltos | Where-Object { $_.Ip })
    $ultimo = $null; if ($resp.Count) { $ultimo = $resp[$resp.Count - 1] }
    # Cabeçalho
    $cab = New-Object Windows.Controls.Grid; $cab.Margin = '0,0,0,4'
    foreach ($w in @(40, 150, 0, 90, 80)) { $cd = New-Object Windows.Controls.ColumnDefinition; if ($w) { $cd.Width = $w } else { $cd.Width = '*' }; [void]$cab.ColumnDefinitions.Add($cd) }
    $col = 0
    foreach ($t in @('Salto', 'Endereço', 'Onde fica', 'Ping', 'Perda')) {
        $tb = New-Tb $t 11.5 'SemiBold' '#7D8594'; [Windows.Controls.Grid]::SetColumn($tb, $col)
        if ($col -ge 3) { $tb.HorizontalAlignment = 'Right' }
        [void]$cab.Children.Add($tb); $col++
    }
    [void]$lista.Children.Add($cab)
    $primeiroRuim = $null
    foreach ($h in $saltos) {
        $perda = $null; $ping = $null
        if ($h.Ip -and $h.Enviados) { $perda = 100.0 * $h.Perdidos / $h.Enviados; if ($h.Ok) { $ping = $h.Soma / $h.Ok } }
        $onde = 'Internet'
        if (-not $h.Ip) { $onde = 'Não responde a testes (normal)' }
        elseif ($h.N -eq 1) { $onde = 'Seu roteador' }
        elseif ($ultimo -and $h.N -eq $ultimo.N -and $r.Chegou) { $onde = 'Destino' }
        elseif (Test-IpPrivado $h.Ip) { $onde = 'Rede do provedor' }
        elseif ($h.N -le 3) { $onde = 'Provedor' }
        $linha = New-Object Windows.Controls.Grid; $linha.Margin = '0,3,0,3'
        foreach ($w in @(40, 150, 0, 90, 80)) { $cd = New-Object Windows.Controls.ColumnDefinition; if ($w) { $cd.Width = $w } else { $cd.Width = '*' }; [void]$linha.ColumnDefinitions.Add($cd) }
        $corPerda = '#3DD68C'
        if ($null -eq $perda) { $corPerda = '#7D8594' } elseif ($perda -ge 10) { $corPerda = '#F0616D' } elseif ($perda -gt 0) { $corPerda = '#F0B429' }
        $vals = @([string]$h.N, $(if ($h.Ip) { $h.Ip } else { '*' }), $onde, $(if ($null -ne $ping) { '{0:N0} ms' -f $ping } else { '—' }), $(if ($null -ne $perda) { '{0:N0}%' -f $perda } else { '—' }))
        for ($c = 0; $c -lt 5; $c++) {
            $cor = '#ECEEF2'; if ($c -eq 0 -or $c -eq 2) { $cor = '#8B93A1' }; if ($c -eq 4) { $cor = $corPerda }
            $tb = New-Tb $vals[$c] 13 $(if ($c -eq 4) { 'SemiBold' } else { 'Normal' }) $cor
            [Windows.Controls.Grid]::SetColumn($tb, $c); if ($c -ge 3) { $tb.HorizontalAlignment = 'Right' }
            [void]$linha.Children.Add($tb)
        }
        [void]$lista.Children.Add($linha)
        # Perda real: começa num salto e continua nos seguintes até o destino
        if ($null -eq $primeiroRuim -and $null -ne $perda -and $perda -ge 5) {
            $seguintes = @($resp | Where-Object { $_.N -gt $h.N })
            $continua = $true
            foreach ($x in $seguintes) { if ($x.Enviados -and (100.0 * $x.Perdidos / $x.Enviados) -lt 5) { $continua = $false } }
            if ($continua) { $primeiroRuim = $h }
        }
    }
    $txt = ''; $cor = '#3DD68C'
    if (-not $resp.Count) { $txt = 'Nenhum roteador do caminho respondeu. Confira a conexão e tente de novo.'; $cor = '#F0616D' }
    elseif (-not $primeiroRuim) {
        $txt = 'Sem perda real no caminho até o destino.'
        if (-not $r.Chegou) { $txt += ' O destino não respondeu ao teste de caminho, então a última parte não pôde ser medida.'; $cor = '#F0B429' }
        elseif (@($resp | Where-Object { $_.Enviados -and $_.Perdidos }).Count) { $txt += ' A perda que aparece em algum salto do meio é aquele roteador ignorando o teste: não afeta você.' }
    } else {
        $cor = '#F0616D'
        $onde = 'longe, já na internet: fora da sua casa e da rede do seu provedor. Costuma passar sozinho; se for sempre, o servidor do jogo pode estar longe ou congestionado.'
        if ($primeiroRuim.N -eq 1) { $onde = 'no seu roteador ou no Wi-Fi. Teste no cabo, chegue mais perto do roteador ou reinicie ele.' }
        elseif ($primeiroRuim.N -le 3 -or (Test-IpPrivado $primeiroRuim.Ip)) { $onde = 'na rede do seu provedor de internet. Vale ligar para a operadora e mostrar este resultado.' }
        $txt = ('A perda começa no salto {0} ({1}) e vai até o fim. O problema está {2}' -f $primeiroRuim.N, $primeiroRuim.Ip, $onde)
    }
    $o.TxtRotaVeredito.Text = $txt; $o.TxtRotaVeredito.Foreground = Brush $cor
    $o.RotaVeredito.Visibility = 'Visible'
    Write-Log 'INFO' ('Caminho até ' + $r.Host + ': ' + $resp.Count + ' saltos respondendo | chegou=' + $r.Chegou + $(if ($primeiroRuim) { ' | perda começa no salto ' + $primeiroRuim.N } else { ' | sem perda real' }))
}

$script:UI.BtnPing.Add_Click({ Start-PerdaPacotes })
$script:UI.BtnRota.Add_Click({ Start-RotaPerda })
