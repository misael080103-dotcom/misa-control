# ================================================================
#  HISTÓRICO DE DESEMPENHO
#  Aproveita a leitura que o Monitor já faz (nada de medição extra):
#  guarda uma amostra a cada 10 s e grava a média a cada 5 minutos
#  em historico_desempenho.csv. Mantém 30 dias.
# ================================================================
$script:ArqHistDes = Join-Path $script:DataDir 'historico_desempenho.csv'
$script:HistAcc = @{ N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0; TempMax = $null; GpuS = 0.0; GpuN = 0; CpuMax = 0.0 }
$script:HistUltAmostra = [datetime]::MinValue
$script:HistUltGravacao = Get-Date
$script:HistPeriodo = 24

function Add-AmostraHist($s) {
    if ($null -eq $s.Cpu) { return }
    $agora = Get-Date
    if (($agora - $script:HistUltAmostra).TotalSeconds -lt 10) { return }
    $script:HistUltAmostra = $agora
    $a = $script:HistAcc
    $a.N++; $a.Cpu += [double]$s.Cpu
    if ([double]$s.Cpu -gt $a.CpuMax) { $a.CpuMax = [double]$s.Cpu }
    if ($s.RamTotal -gt 0) { $a.Ram += 100 * [double]$s.RamUso / [double]$s.RamTotal }
    if ($s.Temp -and [double]$s.Temp -gt 15 -and [double]$s.Temp -lt 110) {
        $a.TempS += [double]$s.Temp; $a.TempN++
        if ($null -eq $a.TempMax -or [double]$s.Temp -gt $a.TempMax) { $a.TempMax = [double]$s.Temp }
    }
    if ($null -ne $s.Gpu) { $a.GpuS += [double]$s.Gpu; $a.GpuN++ }
    if (($agora - $script:HistUltGravacao).TotalMinutes -ge 5 -and $a.N -ge 3) { Save-AmostraHist }
}
function Save-AmostraHist {
    $a = $script:HistAcc
    if ($a.N -lt 1) { return }
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $t = ''; $tm = ''; $g = ''
    if ($a.TempN -gt 0) { $t = ($a.TempS / $a.TempN).ToString('0.0', $ci); $tm = ([double]$a.TempMax).ToString('0', $ci) }
    if ($a.GpuN -gt 0) { $g = ($a.GpuS / $a.GpuN).ToString('0.0', $ci) }
    $linha = '{0};{1};{2};{3};{4};{5};{6};{7}' -f (Get-Date).ToString('s'), ($a.Cpu / $a.N).ToString('0.0', $ci), $a.CpuMax.ToString('0', $ci), ($a.Ram / $a.N).ToString('0.0', $ci), $t, $tm, $g, (Get-ModoAtual)
    try {
        if (-not (Test-Path $script:ArqHistDes)) { Set-Content -LiteralPath $script:ArqHistDes -Value 'data;cpu;cpu_max;ram;temp;temp_max;gpu;modo' -Encoding UTF8 }
        Add-Content -LiteralPath $script:ArqHistDes -Value $linha -Encoding UTF8
    } catch {}
    $script:HistAcc = @{ N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0; TempMax = $null; GpuS = 0.0; GpuN = 0; CpuMax = 0.0 }
    $script:HistUltGravacao = Get-Date
    if ($script:PaginaAtual -eq 'PagHistDes') { Render-HistDes }
}
# Uma vez por abertura: tira o que passou de 30 dias
function Optimize-HistDes {
    try {
        if (-not (Test-Path $script:ArqHistDes)) { return }
        $l = @(Get-Content -LiteralPath $script:ArqHistDes -Encoding UTF8)
        if ($l.Count -lt 2) { return }
        $corte = (Get-Date).AddDays(-30).ToString('s')
        $novas = @($l[0]) + @($l | Select-Object -Skip 1 | Where-Object { $_ -and $_.Substring(0, [math]::Min(19, $_.Length)) -ge $corte })
        if ($novas.Count -lt $l.Count) { Set-Content -LiteralPath $script:ArqHistDes -Value $novas -Encoding UTF8 }
    } catch {}
}
function Get-HistDes([int]$Horas) {
    $r = New-Object System.Collections.Generic.List[object]
    if (-not (Test-Path $script:ArqHistDes)) { return , $r }
    $ci = [Globalization.CultureInfo]::InvariantCulture
    $desde = (Get-Date).AddHours(-$Horas)
    foreach ($x in (Get-Content -LiteralPath $script:ArqHistDes -Encoding UTF8 | Select-Object -Skip 1)) {
        $c = $x.Split(';'); if ($c.Count -lt 8) { continue }
        $d = [datetime]::MinValue; if (-not [datetime]::TryParse($c[0], $ci, 'None', [ref]$d)) { continue }
        if ($d -lt $desde) { continue }
        $n = { param($v) if ($v -eq '') { $null } else { [double]::Parse($v, $ci) } }
        $r.Add(@{ D = $d; Cpu = (& $n $c[1]); CpuMax = (& $n $c[2]); Ram = (& $n $c[3]); Temp = (& $n $c[4]); TempMax = (& $n $c[5]); Gpu = (& $n $c[6]); Modo = $c[7] })
    }
    return , $r
}
# Junta pontos em blocos para o gráfico não passar de ~240 pontos
function Group-HistDes($Pts, [int]$Horas) {
    $min = [math]::Max(5, [math]::Ceiling($Horas * 60 / 240))
    if ($min -le 5) { return , $Pts }
    $out = New-Object System.Collections.Generic.List[object]
    $grupo = $null; $chave = $null
    foreach ($p in $Pts) {
        $k = [math]::Floor($p.D.Ticks / ([TimeSpan]::FromMinutes($min).Ticks))
        if ($k -ne $chave) {
            if ($grupo) { $out.Add($grupo) }
            $grupo = @{ D = $p.D; N = 0; Cpu = 0.0; Ram = 0.0; TempS = 0.0; TempN = 0 }; $chave = $k
        }
        $grupo.N++; $grupo.Cpu += $p.Cpu; $grupo.Ram += $p.Ram
        if ($null -ne $p.Temp) { $grupo.TempS += $p.Temp; $grupo.TempN++ }
    }
    if ($grupo) { $out.Add($grupo) }
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($g in $out) {
        $t = $null; if ($g.TempN -gt 0) { $t = $g.TempS / $g.TempN }
        $res.Add(@{ D = $g.D; Cpu = $g.Cpu / $g.N; Ram = $g.Ram / $g.N; Temp = $t })
    }
    return , $res
}
function Render-HistDes {
    $o = $script:UI
    $cv = $o.HistGrafico
    $cv.Children.Clear()
    $o.HistResumo.Children.Clear()
    $h = $script:HistPeriodo
    $pts = Get-HistDes $h
    $o.HistIni.Text = $(if ($h -le 24) { 'há 24 horas' } elseif ($h -le 168) { 'há 7 dias' } else { 'há 30 dias' })
    $w = $cv.ActualWidth; $alt = $cv.ActualHeight
    if ($w -lt 20 -or $alt -lt 20) { $script:HistRedesenhar = $true; return }
    if ($pts.Count -lt 2) {
        $t = New-Tb 'Ainda juntando dados. O primeiro ponto aparece 5 minutos depois de abrir o app; com algumas horas o gráfico fica completo.' 13 'Normal' '#8B93A1'
        $t.Width = $w; $t.TextAlignment = 'Center'; $t.TextWrapping = 'Wrap'
        [Windows.Controls.Canvas]::SetTop($t, $alt / 2 - 20); [void]$cv.Children.Add($t)
        return
    }
    $g = Group-HistDes $pts $h
    $ini = (Get-Date).AddHours(-$h); $span = [double]((Get-Date) - $ini).TotalSeconds
    $lacuna = [math]::Max(16, [math]::Ceiling($h * 60 / 240) * 3)
    # linhas de grade (25, 50, 75)
    foreach ($y in @(0.25, 0.5, 0.75)) {
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $alt * $y; $ln.Y2 = $alt * $y
        $ln.Stroke = Brush '#22262D'; $ln.StrokeThickness = 1; $tr = New-Object Windows.Media.DoubleCollection; $tr.Add(4.0); $tr.Add(4.0); $ln.StrokeDashArray = $tr
        [void]$cv.Children.Add($ln)
    }
    foreach ($serie in @(@{ K = 'Ram'; C = '#C08CF0' }, @{ K = 'Temp'; C = '#F0B429' }, @{ K = 'Cpu'; C = '#5AA9F0' })) {
        $pl = $null; $ultD = $null
        foreach ($p in $g) {
            $v = $p[$serie.K]
            if ($null -eq $v -or ($ultD -and ($p.D - $ultD).TotalMinutes -gt $lacuna)) { $pl = $null }
            $ultD = $p.D
            if ($null -eq $v) { continue }
            if (-not $pl) {
                $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $serie.C; $pl.StrokeThickness = 1.8
                $pl.StrokeLineJoin = 'Round'; [void]$cv.Children.Add($pl)
            }
            $x = $w * ($p.D - $ini).TotalSeconds / $span
            $yv = $alt - ($alt * [math]::Min(100, [math]::Max(0, [double]$v)) / 100)
            $pl.Points.Add((New-Object Windows.Point ($x, $yv)))
        }
    }
    # Resumo do período
    $cpu = ($pts | ForEach-Object { $_.Cpu } | Measure-Object -Average).Average
    $cpuMax = ($pts | ForEach-Object { $_.CpuMax } | Measure-Object -Maximum).Maximum
    $ram = ($pts | ForEach-Object { $_.Ram } | Measure-Object -Average).Average
    $tv = @($pts | Where-Object { $null -ne $_.Temp })
    $tMed = $null; $tMax = $null
    if ($tv.Count) { $tMed = ($tv | ForEach-Object { $_.Temp } | Measure-Object -Average).Average; $tMax = ($tv | ForEach-Object { $_.TempMax } | Measure-Object -Maximum).Maximum }
    $horas = $pts.Count * 5 / 60
    $cards = @(
        ,@('PROCESSADOR', ('{0:0}%' -f $cpu), ('pico de {0:0}%' -f $cpuMax), '#5AA9F0')
        ,@('MEMÓRIA', ('{0:0}%' -f $ram), 'média em uso', '#C08CF0')
        ,@('TEMPERATURA', $(if ($null -ne $tMed) { '{0:0} °C' -f $tMed } else { '—' }), $(if ($null -ne $tMax) { 'máxima de {0:0} °C' -f $tMax } else { 'sensor não informa' }), '#F0B429')
        ,@('TEMPO MEDIDO', $(if ($horas -lt 1) { '{0:0} min' -f ($horas * 60) } else { '{0:0.#} h' -f $horas }), 'com o app aberto', '#8B93A1')
    )
    foreach ($c in $cards) {
        $b = New-Card; $b.Margin = '0,0,0,12'
        $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'
        $t1 = New-Tb $c[0] 11 'SemiBold' $c[3]; $t1.HorizontalAlignment = 'Center'
        $t2 = New-Tb $c[1] 24 'Bold'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,6,0,0'
        $t3 = New-Tb $c[2] 11.5 'Normal' '#8B93A1'; $t3.HorizontalAlignment = 'Center'; $t3.Margin = '0,2,0,0'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$sp.Children.Add($t3)
        $b.Child = $sp; [void]$o.HistResumo.Children.Add($b)
    }
    Set-EspacoGrade $o.HistResumo 12
}
$script:UI.HistGrafico.Add_SizeChanged({ if ($script:PaginaAtual -eq 'PagHistDes') { Render-HistDes } })
$script:UI.HistP24.Add_Checked({ $script:HistPeriodo = 24; Render-HistDes })
$script:UI.HistP7.Add_Checked({ $script:HistPeriodo = 168; Render-HistDes })
$script:UI.HistP30.Add_Checked({ $script:HistPeriodo = 720; Render-HistDes })
Optimize-HistDes
