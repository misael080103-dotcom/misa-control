# ================================================================
#  TESTE DE VELOCIDADE (velocímetro no estilo Speedtest)
# ================================================================
$script:VelEscala = @(0, 5, 10, 25, 50, 100, 250, 500, 1000)
$script:ArqVel = Join-Path $script:DataDir 'velocidade.csv'
$script:Vel = [hashtable]::Synchronized(@{ Fase = ''; Mbps = 0.0; Fim = $true })
$script:VelAtual = 0.0

function Get-FracVel([double]$v) {
    $e = $script:VelEscala
    if ($v -le 0) { return 0 }
    for ($i = 0; $i -lt $e.Count - 1; $i++) {
        if ($v -lt $e[$i + 1]) { return ($i + ($v - $e[$i]) / ($e[$i + 1] - $e[$i])) / ($e.Count - 1) }
    }
    return 1
}
function Initialize-Velocimetro {
    $c = $script:UI.VelCanvas
    $c.Children.Clear()
    $n = $script:VelEscala.Count
    for ($i = 0; $i -lt $n; $i++) {
        $ang = (150 + 240 * $i / ($n - 1)) * [math]::PI / 180
        $x = 190 + 106 * [math]::Cos($ang); $y = 180 + 106 * [math]::Sin($ang)
        $t = New-Tb ([string]$script:VelEscala[$i]) 12 'SemiBold' '#8B93A1'
        $t.Width = 40; $t.TextAlignment = 'Center'
        [Windows.Controls.Canvas]::SetLeft($t, $x - 20); [Windows.Controls.Canvas]::SetTop($t, $y - 9)
        [void]$c.Children.Add($t)
    }
    $script:UI.VelTrilho.Data = Get-ArcoGeo 190 180 140 150 240
    # Arco inteiro desenhado uma vez; o "quanto aparece" é animado pelo tracejado (60 quadros, sem redesenhar)
    $script:VelArcoLen = (140 * 240 * [math]::PI / 180) / 18
    $a = $script:UI.VelArco
    $a.Data = Get-ArcoGeo 190 180 140 150 240
    $a.StrokeDashCap = 'Round'
    $dc = New-Object Windows.Media.DoubleCollection; $dc.Add($script:VelArcoLen); $dc.Add(200); $a.StrokeDashArray = $dc
    $a.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $null); $a.StrokeDashOffset = $script:VelArcoLen
    $a.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $a.Opacity = 0
    $script:UI.VelPonteiro.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
    $script:UI.VelPonteiro.RenderTransform.Angle = 150
}

$script:WorkVelocidade = {
    param($s)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
    $ref = 'https://speed.cloudflare.com/'
    try {
        $s.Fase = 'ping'
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Headers['User-Agent'] = $ua
            $wc.Headers['Referer'] = $ref
            $wc.Encoding = [Text.Encoding]::UTF8
            $m = $wc.DownloadString('https://speed.cloudflare.com/meta') | ConvertFrom-Json
            $s.Isp = [string]$m.asOrganization
            $s.Local = (@($m.city, $m.region, $m.colo) | Where-Object { $_ }) -join ' · '
        } catch {}
        $p = New-Object System.Net.NetworkInformation.Ping
        $t = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt 12; $i++) {
            try { $r = $p.Send('1.1.1.1', 1500); if ($r.Status -eq 'Success') { [void]$t.Add([double]$r.RoundtripTime) } } catch {}
            Start-Sleep -Milliseconds 80
        }
        if ($t.Count -gt 0) {
            $s.Ping = ($t | Measure-Object -Minimum).Minimum
            $j = 0.0; for ($k = 1; $k -lt $t.Count; $k++) { $j += [math]::Abs($t[$k] - $t[$k - 1]) }
            if ($t.Count -gt 1) { $s.Jitter = $j / ($t.Count - 1) } else { $s.Jitter = 0 }
        }

        # Download: 9 segundos, descartando o primeiro (aquecimento da conexão)
        $s.Fase = 'download'; $s.Mbps = 0
        $buf = New-Object byte[] 131072
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $total = 0L; $base = 0L; $tBase = 0.0; $ult = 0
        while ($sw.Elapsed.TotalSeconds -lt 9) {
            $req = [Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__down?bytes=25000000')
            $req.UserAgent = $ua; $req.Referer = $ref; $req.Timeout = 15000; $req.ReadWriteTimeout = 15000
            $resp = $req.GetResponse(); $st = $resp.GetResponseStream()
            while (($n = $st.Read($buf, 0, $buf.Length)) -gt 0) {
                $total += $n
                $seg = $sw.Elapsed.TotalSeconds
                if ($base -eq 0 -and $seg -ge 1) { $base = $total; $tBase = $seg }
                if ($sw.ElapsedMilliseconds - $ult -ge 120) {
                    $ult = $sw.ElapsedMilliseconds
                    if ($base -gt 0 -and $seg - $tBase -gt 0.2) { $s.Mbps = ($total - $base) * 8 / ($seg - $tBase) / 1e6 } else { $s.Mbps = $total * 8 / [math]::Max(0.05, $seg) / 1e6 }
                }
                if ($seg -ge 9) { break }
            }
            $st.Close(); $resp.Close()
        }
        $seg = $sw.Elapsed.TotalSeconds
        if ($base -gt 0) { $s.Down = ($total - $base) * 8 / ($seg - $tBase) / 1e6 } else { $s.Down = $total * 8 / $seg / 1e6 }
        $s.Mbps = $s.Down

        # Upload: blocos de 4 MB durante 8 segundos
        $s.Fase = 'upload'; $s.Mbps = 0
        $bloco = New-Object byte[] 65536
        (New-Object Random).NextBytes($bloco)
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $total = 0L; $ult = 0
        while ($sw.Elapsed.TotalSeconds -lt 8) {
            $req = [Net.HttpWebRequest]::Create('https://speed.cloudflare.com/__up')
            $req.Method = 'POST'; $req.UserAgent = $ua; $req.Referer = $ref; $req.ContentType = 'application/octet-stream'
            $req.ContentLength = 64 * $bloco.Length; $req.AllowWriteStreamBuffering = $false; $req.Timeout = 20000
            $rs = $req.GetRequestStream()
            for ($k = 0; $k -lt 64; $k++) {
                $rs.Write($bloco, 0, $bloco.Length)
                $total += $bloco.Length
                if ($sw.ElapsedMilliseconds - $ult -ge 120) { $ult = $sw.ElapsedMilliseconds; $s.Mbps = $total * 8 / $sw.Elapsed.TotalSeconds / 1e6 }
            }
            $rs.Close()
            try { $req.GetResponse().Close() } catch {}
        }
        $s.Up = $total * 8 / $sw.Elapsed.TotalSeconds / 1e6
        $s.Mbps = $s.Up
        $s.Fase = 'fim'
    } catch { $s.Erro = $_.Exception.Message }
    $s.Fim = $true
    return @{ Ok = $true }
}

# O WPF desliza o ponteiro e o arco até a leitura nova (o PowerShell só dá o alvo)
function Move-Ponteiro([double]$f) {
    $dur = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(180))
    $an = New-Object Windows.Media.Animation.DoubleAnimation; $an.To = 150 + 240 * $f; $an.Duration = $dur
    $script:UI.VelPonteiro.RenderTransform.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $an)
    $ar = $script:UI.VelArco
    $ad = New-Object Windows.Media.Animation.DoubleAnimation; $ad.To = $script:VelArcoLen * (1 - $f); $ad.Duration = $dur
    $ar.BeginAnimation([Windows.Shapes.Shape]::StrokeDashOffsetProperty, $ad)
    # Zerado: o arco some (senão a ponta arredondada fica como uma bolinha parada)
    $ao = New-Object Windows.Media.Animation.DoubleAnimation; $ao.Duration = $dur
    if ($f -le 0.004) { $ao.To = 0 } else { $ao.To = 1 }
    $ar.BeginAnimation([Windows.UIElement]::OpacityProperty, $ao)
}
$script:TimerVel = New-Object Windows.Threading.DispatcherTimer
$script:TimerVel.Interval = [TimeSpan]::FromMilliseconds(160)
$script:TimerVel.Add_Tick({
    $s = $script:Vel
    $alvo = 0.0
    if ($s.Fase -eq 'download' -or $s.Fase -eq 'upload') { $alvo = [double]$s.Mbps }
    $script:VelAtual += ($alvo - $script:VelAtual) * 0.3
    Move-Ponteiro (Get-FracVel $script:VelAtual)
    $v = $script:VelAtual
    if ($v -lt 100) { $script:UI.VelNumero.Text = ('{0:N1}' -f $v) } else { $script:UI.VelNumero.Text = ('{0:N0}' -f $v) }
    switch ($s.Fase) {
        'ping'     { $script:UI.VelFase.Text = 'MEDINDO O PING...' }
        'download' { $script:UI.VelFase.Text = '↓  DOWNLOAD  ·  Mbps'; $script:UI.VelArco.Stroke = Brush '#D9A441' }
        'upload'   { $script:UI.VelFase.Text = '↑  UPLOAD  ·  Mbps'; $script:UI.VelArco.Stroke = Brush '#9B6BFF' }
    }
    if ($null -ne $s.Ping) { $script:UI.VelPing.Text = ('{0:N0}' -f $s.Ping); $script:UI.VelJitter.Text = ('{0:N1}' -f $s.Jitter) }
    if ($null -ne $s.Down) { $script:UI.VelDown.Text = ('{0:N1}' -f $s.Down) }
    if ($null -ne $s.Up) { $script:UI.VelUp.Text = ('{0:N1}' -f $s.Up) }
    if ($s.Isp) { $script:UI.VelIsp.Text = 'Provedor: ' + $s.Isp }
    if ($s.Local) { $script:UI.VelLocal.Text = 'Servidor: Cloudflare · ' + $s.Local }
    if ($s.Fim -and $script:VelAtual -lt 0.3) { $this.Stop(); Move-Ponteiro 0; $script:UI.VelNumero.Text = '0'; Show-VelPronto }
})
# Depois do teste o ponteiro volta a zero e o botão Iniciar reaparece; os resultados ficam ao lado
function Show-VelPronto {
    $o = $script:UI
    $o.BtnVelDeNovo.Visibility = 'Collapsed'
    $o.VelFase.Text = 'PRONTO PARA TESTAR DE NOVO'
    $o.BtnVelIniciar.Opacity = 0
    $o.BtnVelIniciar.Visibility = 'Visible'
    $a = New-Anim 0 1 380
    $a.FillBehavior = 'Stop'
    $a.Add_Completed({ $script:UI.BtnVelIniciar.Opacity = 1 })
    $o.BtnVelIniciar.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
    Set-PulsoVel $true
}

function Start-Velocidade {
    if (-not $script:Vel.Fim) { return }
    if (-not $script:Visitado['PagVelocidade']) { Initialize-Velocimetro; $script:Visitado['PagVelocidade'] = $true }
    foreach ($k in @('Down', 'Up', 'Ping', 'Jitter', 'Isp', 'Local', 'Erro')) { $script:Vel.Remove($k) }
    $script:Vel.Fase = 'ping'; $script:Vel.Mbps = 0.0; $script:Vel.Fim = $false
    $o = $script:UI
    Set-PulsoVel $false; $o.BtnVelIniciar.Visibility = 'Collapsed'; $o.BtnVelDeNovo.Visibility = 'Collapsed'
    foreach ($t in @($o.VelDown, $o.VelUp, $o.VelPing, $o.VelJitter)) { $t.Text = '-' }
    $o.VelVeredito.Text = ''
    $o.VelBomPara.Children.Clear()
    $script:VelAtual = 0.0
    $script:TimerVel.Start()
    Start-Async -Work $script:WorkVelocidade -Arg $script:Vel -Done {
        param($r)
        $s = $script:Vel; $o = $script:UI
        $s.Fase = 'fim'
        if ($s.Erro -and $null -eq $s.Down) {
            $o.VelVeredito.Text = 'Não deu para medir: ' + $s.Erro
            $o.VelVeredito.Foreground = Brush '#F0616D'
            return
        }
        $d = [double]$s.Down; $u = [double]$s.Up; $pg = [double]$s.Ping
        $txt = 'Lenta: vídeos e downloads vão sofrer.'
        if ($d -ge 25) { $txt = 'Boa para o dia a dia e vídeos em HD.' }
        if ($d -ge 100) { $txt = 'Ótima: dá conta de jogos, streaming em 4K e chamadas ao mesmo tempo.' }
        if ($pg -gt 60) { $txt += ' O ping está alto para jogos online.' }
        if ($u -lt 5) { $txt += ' Upload baixo atrapalha lives e chamadas de vídeo.' }
        $o.VelVeredito.Text = $txt
        $o.VelVeredito.Foreground = Brush '#E5B256'
        Show-BomPara $d $u $pg ([double]$s.Jitter)
        $linha = [pscustomobject]@{ Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Down = ('{0:N1}' -f $d); Up = ('{0:N1}' -f $u); Ping = ('{0:N0}' -f $pg); Jitter = ('{0:N1}' -f [double]$s.Jitter); Isp = [string]$s.Isp }
        try { $linha | Export-Csv -LiteralPath $script:ArqVel -Append -NoTypeInformation -Encoding UTF8 } catch {}
        Write-Historico 'Teste de velocidade' ("Download {0} Mbps · Upload {1} Mbps · Ping {2} ms" -f $linha.Down, $linha.Up, $linha.Ping)
        Load-VelHist
        Show-Toast ("Internet: ↓ {0} Mbps  ·  ↑ {1} Mbps  ·  ping {2} ms" -f $linha.Down, $linha.Up, $linha.Ping)
    }
}
function Load-VelHist {
    $p = $script:UI.VelHist
    $p.Children.Clear()
    $h = @(); if (Test-Path $script:ArqVel) { try { $h = @(Import-Csv -LiteralPath $script:ArqVel -Encoding UTF8) } catch {} }
    if ($h.Count -gt 0) { $u = $h[$h.Count - 1]; $script:UI.TxtNet.Text = ("↓ {0}  ·  ↑ {1} Mbps" -f $u.Down, $u.Up) }
    if ($h.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum teste ainda.' 13 'Normal' '#8B93A1')); return }
    $ult = @($h | Select-Object -Last 8); [array]::Reverse($ult)
    foreach ($l in $ult) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,4,0,4'
        foreach ($w in @('150', '140', '140', '100', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $cols = @(
            (New-Tb $l.Data 12.5 'Normal' '#6E7684'),
            (New-Tb ('↓ ' + $l.Down + ' Mbps') 13 'SemiBold'),
            (New-Tb ('↑ ' + $l.Up + ' Mbps') 13 'SemiBold'),
            (New-Tb ($l.Ping + ' ms') 13 'Normal' '#C9CED8'),
            (New-Tb (Repair-Texto $l.Isp) 12.5 'Normal' '#8B93A1'))
        for ($i = 0; $i -lt $cols.Count; $i++) { [Windows.Controls.Grid]::SetColumn($cols[$i], $i); [void]$g.Children.Add($cols[$i]) }
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnVelIniciar.Add_Click({ Start-Velocidade })
$script:UI.BtnVelDeNovo.Add_Click({ Start-Velocidade })

# Texto salvo com acentuação quebrada (ex.: TELEFÃ”NICA) volta ao normal
function Repair-Texto([string]$t) {
    if ($t -and $t -match 'Ã|Â') {
        try { return [Text.Encoding]::UTF8.GetString([Text.Encoding]::GetEncoding(1252).GetBytes($t)) } catch {}
    }
    return $t
}
# O que dá para fazer com essa internet
function Show-BomPara([double]$D, [double]$U, [double]$P, [double]$J) {
    $o = $script:UI.VelBomPara
    $o.Children.Clear()
    $itens = @(
        @('Netflix e YouTube em 4K', ($D -ge 25)),
        @('Chamadas de vídeo', ($U -ge 3 -and $J -lt 30)),
        @('Jogos online', ($P -lt 50 -and $J -lt 20)),
        @('Live em 1080p', ($U -ge 8)),
        @('Baixar jogos grandes rápido', ($D -ge 200))
    )
    foreach ($i in $itens) {
        $b = New-Object Windows.Controls.Border
        $b.CornerRadius = '9'; $b.Padding = '9,4'; $b.Margin = '0,0,6,6'
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        if ($i[1]) { $b.Background = Brush '#16291F'; $ic = New-Icone 0xE73E 11 '#3DD68C'; $tx = New-Tb $i[0] 11.5 'SemiBold' '#3DD68C' }
        else { $b.Background = Brush '#2E1A1D'; $ic = New-Icone 0xE711 11 '#F0616D'; $tx = New-Tb $i[0] 11.5 'SemiBold' '#F0616D' }
        $ic.Margin = '0,1,6,0'
        [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx)
        $b.Child = $sp
        [void]$o.Children.Add($b)
    }
}
