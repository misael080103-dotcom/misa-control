# ================================================================
#  GANHOS REAIS: tudo medido no próprio PC (nada estimado)
#  - tempo para ligar o Windows (registro de desempenho do Windows)
#  - memória liberada e espaço limpo (somados a cada uso)
#  - programas fora da inicialização
#  - processador e temperatura em cada modo, comparados ao Equilíbrio
# ================================================================
$script:ArqGanhos = Join-Path $script:DataDir 'ganhos.txt'
$script:Inv = [Globalization.CultureInfo]::InvariantCulture
$script:Ganhos = @{}

function Read-Ganhos {
    $g = @{}
    if (Test-Path -LiteralPath $script:ArqGanhos) {
        foreach ($l in [IO.File]::ReadAllLines($script:ArqGanhos)) {
            $i = $l.IndexOf('=')
            if ($i -gt 0) { $g[$l.Substring(0, $i)] = $l.Substring($i + 1) }
        }
    }
    if (-not $g.ContainsKey('Desde')) {
        # Para quem já usava: começa a contar do primeiro registro do histórico
        $d = Get-Date
        try {
            $h = @(Get-Historico)
            if ($h.Count -gt 0) { $d = [datetime]::ParseExact($h[0].Data, 'dd/MM/yyyy HH:mm', $script:Inv) }
        } catch {}
        $g['Desde'] = $d.ToString('yyyy-MM-dd HH:mm', $script:Inv)
        $script:Ganhos = $g
        Save-Ganhos
    }
    $script:Ganhos = $g
}
function Save-Ganhos {
    try {
        $linhas = foreach ($k in ($script:Ganhos.Keys | Sort-Object)) { $k + '=' + [string]$script:Ganhos[$k] }
        [IO.File]::WriteAllLines($script:ArqGanhos, [string[]]$linhas)
    } catch {}
}
function Get-GanhoNum([string]$K) {
    $v = 0.0
    if ($script:Ganhos.ContainsKey($K)) { [void][double]::TryParse([string]$script:Ganhos[$K], [Globalization.NumberStyles]::Float, $script:Inv, [ref]$v) }
    return $v
}
function Set-GanhoNum([string]$K, [double]$V) { $script:Ganhos[$K] = $V.ToString('R', $script:Inv) }
function Get-GanhosDesde { return [datetime]::ParseExact([string]$script:Ganhos['Desde'], 'yyyy-MM-dd HH:mm', $script:Inv) }

# Soma um ganho (memória liberada, espaço limpo)
function Add-Ganho([string]$Tipo, [double]$Bytes) {
    if ($Bytes -le 0) { return }
    Set-GanhoNum ($Tipo + '_total') ((Get-GanhoNum ($Tipo + '_total')) + $Bytes)
    Set-GanhoNum ($Tipo + '_vezes') ((Get-GanhoNum ($Tipo + '_vezes')) + 1)
    Save-Ganhos
    if ($script:PaginaAtual -eq 'PagPainel') { Update-Ganhos }
}

# Amostra do modo atual: processador sob uso (acima de 20%) e temperatura.
# Chamada pelo relógio da interface a cada ~20 s, mesmo com o app minimizado.
$script:UltAmostra = [datetime]::MinValue
$script:AmostrasSemSalvar = 0
function Add-AmostraModo($s) {
    if (((Get-Date) - $script:UltAmostra).TotalSeconds -lt 20) { return }
    if ($null -eq $s.Cpu) { return }
    $script:UltAmostra = Get-Date
    $m = Get-ModoAtual
    if ($s.Clock -and [double]$s.Cpu -ge 20) {
        Set-GanhoNum ("clk_$m" + '_s') ((Get-GanhoNum ("clk_$m" + '_s')) + [double]$s.Clock)
        Set-GanhoNum ("clk_$m" + '_n') ((Get-GanhoNum ("clk_$m" + '_n')) + 1)
    }
    if ($s.Temp -and [double]$s.Temp -gt 15 -and [double]$s.Temp -lt 110) {
        Set-GanhoNum ("tmp_$m" + '_s') ((Get-GanhoNum ("tmp_$m" + '_s')) + [double]$s.Temp)
        Set-GanhoNum ("tmp_$m" + '_n') ((Get-GanhoNum ("tmp_$m" + '_n')) + 1)
    }
    $script:AmostrasSemSalvar++
    if ($script:AmostrasSemSalvar -ge 6) { $script:AmostrasSemSalvar = 0; Save-Ganhos }
}
function Get-MediaModo([string]$Tipo, [string]$Modo, [int]$Min) {
    $n = Get-GanhoNum ("$Tipo" + "_$Modo" + '_n')
    if ($n -lt $Min) { return $null }
    return (Get-GanhoNum ("$Tipo" + "_$Modo" + '_s')) / $n
}

# Tempo para ligar: evento 100 do Windows (Diagnostics-Performance), em milissegundos
$script:WorkBoot = {
    param($desde)
    $r = @{ Antes = $null; Depois = $null; NDepois = 0; Erro = $null }
    try {
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 80 -ErrorAction Stop)
        $lista = New-Object System.Collections.ArrayList
        foreach ($e in $ev) {
            try {
                $x = [xml]$e.ToXml()
                $bt = ($x.Event.EventData.Data | Where-Object { $_.Name -eq 'BootTime' } | Select-Object -First 1).'#text'
                if ($bt -and [double]$bt -gt 3000 -and [double]$bt -lt 900000) { [void]$lista.Add(@{ T = $e.TimeCreated; Ms = [double]$bt }) }
            } catch {}
        }
        # Mediana: um boot com atualização do Windows não estraga a conta
        function Get-Mediana($v) { $o = @($v | Sort-Object); if ($o.Count -eq 0) { return $null }; return [double]$o[[int][math]::Floor($o.Count / 2)] }
        $antes = @($lista | Where-Object { $_.T -lt $desde } | Select-Object -First 5 | ForEach-Object { $_.Ms })
        $depois = @($lista | Where-Object { $_.T -ge $desde } | Select-Object -First 3 | ForEach-Object { $_.Ms })
        $r.Antes = Get-Mediana $antes
        $r.Depois = Get-Mediana $depois
        $r.NDepois = $depois.Count
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
function Format-Duracao([double]$Ms) {
    $s = [math]::Round($Ms / 1000)
    if ($s -lt 60) { return "$s s" }
    return ('{0}min {1:00}s' -f [math]::Floor($s / 60), ($s % 60))
}
$script:BootMedido = $null
function Start-MedirBoot {
    Start-Async -Work $script:WorkBoot -Arg (Get-GanhosDesde) -Done {
        param($r)
        $script:BootMedido = $r
        if ($r -and $r.Antes) { Set-GanhoNum 'boot_antes' $r.Antes }
        if ($r -and $r.Depois) { Set-GanhoNum 'boot_agora' $r.Depois }
        Save-Ganhos
        Update-Ganhos
    }
}

function Update-Ganhos {
    $o = $script:UI
    $o.GnDesde.Text = 'desde ' + (Get-GanhosDesde).ToString('dd/MM/yyyy')
    # Ligar o Windows
    $antes = Get-GanhoNum 'boot_antes'; $agora = Get-GanhoNum 'boot_agora'
    if ($antes -gt 0 -and $agora -gt 0) {
        $o.GnBoot.Text = Format-Duracao $agora
        $dif = ($antes - $agora) / $antes * 100
        if ($dif -ge 3) { $o.GnBootInfo.Text = ('era {0}: {1:N0}% mais rápido' -f (Format-Duracao $antes), $dif); $o.GnBootInfo.Foreground = Brush '#3DD68C' }
        elseif ($dif -le -3) { $o.GnBootInfo.Text = ('era {0}: algo novo está pesando na inicialização' -f (Format-Duracao $antes)); $o.GnBootInfo.Foreground = Brush '#E5B256' }
        else { $o.GnBootInfo.Text = ('era {0}: praticamente igual' -f (Format-Duracao $antes)); $o.GnBootInfo.Foreground = Brush '#8B93A1' }
    } elseif ($agora -gt 0) {
        $o.GnBoot.Text = Format-Duracao $agora
        $o.GnBootInfo.Text = 'o Windows não guardou o tempo de antes'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    } elseif ($antes -gt 0) {
        $o.GnBoot.Text = Format-Duracao $antes
        $o.GnBootInfo.Text = 'era assim antes. Reinicie o PC para medir agora'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    } else {
        $o.GnBoot.Text = '-'
        $o.GnBootInfo.Text = 'medindo no próximo reinício'; $o.GnBootInfo.Foreground = Brush '#8B93A1'
    }
    # Memória e limpeza
    $o.GnRam.Text = Format-Bytes (Get-GanhoNum 'ram_total')
    $n = [int](Get-GanhoNum 'ram_vezes'); $o.GnRamInfo.Text = $(if ($n -gt 0) { "em $n liberações" } else { 'ainda nenhuma liberação' })
    $o.GnLimpo.Text = Format-Bytes (Get-GanhoNum 'limpeza_total')
    $n = [int](Get-GanhoNum 'limpeza_vezes'); $o.GnLimpoInfo.Text = $(if ($n -gt 0) { "em $n limpezas" } else { 'ainda nenhuma limpeza' })
    # Inicialização
    if ($script:StartupItens -and $script:StartupItens.Count -gt 0) {
        $fora = @($script:StartupItens.Values | Where-Object { -not $_.Ativo }).Count
        $o.GnStartup.Text = "$fora de $($script:StartupItens.Count)"
        $o.GnStartupInfo.Text = $(if ($fora -gt 0) { 'programas esperam você abrir' } else { 'todos abrem com o Windows' })
    } else { $o.GnStartup.Text = '-'; $o.GnStartupInfo.Text = '' }
    # Modo atual comparado ao Equilíbrio
    $m = Get-ModoAtual
    $nome = $script:Modos[$m].Nome
    $o.GnModoIcone.Foreground = Brush $script:Modos[$m].Cor
    $cAqui = Get-MediaModo 'clk' $m 12; $cBase = Get-MediaModo 'clk' 'equilibrio' 12
    $tAqui = Get-MediaModo 'tmp' $m 8; $tBase = Get-MediaModo 'tmp' 'equilibrio' 8
    $txt = ''
    if ($m -eq 'equilibrio') {
        if ($cAqui) { $txt = ('Equilíbrio é a referência: processador a {0:N2} GHz em média quando você está usando' -f $cAqui) + $(if ($tAqui) { (' e {0:N0} °C.' -f $tAqui) } else { '.' }) + ' Os outros modos são comparados com ele.' }
        else { $txt = 'Equilíbrio é a referência dos outros modos. Ainda estou medindo o processador e a temperatura do seu PC neste modo.' }
    } elseif ($cAqui -and $cBase) {
        $dc = ($cAqui - $cBase) / $cBase * 100
        if ($m -eq 'economia') {
            $txt = ('{0}: processador a {1:N2} GHz em média ({2:N0}% mais contido que no Equilíbrio)' -f $nome, $cAqui, [math]::Abs($dc))
            if ($tAqui -and $tBase) { $txt += (' e {0:N0} °C mais frio' -f ($tBase - $tAqui)) }
            $txt += '. A bateria rende mais.'
        } else {
            $sinal = $(if ($dc -ge 0) { 'mais rápido' } else { 'mais lento' })
            $txt = ('{0}: processador a {1:N2} GHz em média quando você usa, {2:N0}% {3} que no Equilíbrio' -f $nome, $cAqui, [math]::Abs($dc), $sinal)
            if ($tAqui -and $tBase) { $dt = $tAqui - $tBase; if ($dt -ge 1) { $txt += (', esquentando {0:N0} °C a mais' -f $dt) } }
            $txt += '.'
            if ($dc -lt 3) { $txt += ' Neste PC a diferença é pequena: o Equilíbrio já entrega quase tudo.' }
        }
    } else {
        $txt = "Medindo o modo $($nome): use o PC alguns minutos neste modo e no Equilíbrio que eu mostro aqui a diferença real, em GHz e °C."
    }
    $o.GnModo.Text = $txt
}

Read-Ganhos
