# ================================================================
#  GAMING SUITE + LATENCY LAB
#  Perfis por jogo: aplicados quando o jogo abre, desfeitos quando fecha
#  (o modo de antes volta; a prioridade morre junto com o jogo).
#  Latency Lab: cada sessão medida pelo PresentMon vira um registro com
#  FPS médio, 1% low, 0,1% low, frame time e engasgos.
# ================================================================
$script:ArqPerfisJogo = Join-Path $script:DataDir 'perfis_jogos.json'
$script:ArqSessoesLab = Join-Path $script:DataDir 'sessoes_jogos.jsonl'
$script:PerfisJogo = [ordered]@{
    padrao       = @{ Nome = 'Padrão';       Modo = '';           Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Prioridade alta e memória limpa, sem trocar o modo. É o que o Cloud Boost sempre fez.' }
    competitivo  = @{ Nome = 'Competitivo';  Modo = 'turbo';      Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Resposta máxima: modo Turbo, prioridade alta e memória limpa. Melhor na tomada; esquenta mais.' }
    desempenho   = @{ Nome = 'Desempenho';   Modo = 'desempenho'; Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Modo Desempenho, prioridade alta e memória limpa. Bom equilíbrio entre FPS e temperatura.' }
    equilibrado  = @{ Nome = 'Equilibrado';  Modo = 'equilibrio'; Prio = 'AboveNormal'; Ram = $false; Medir = $true; Desc = 'Modo Equilíbrio e um pouco mais de prioridade. Para jogos leves ou na bateria.' }
    personalizado = @{ Nome = 'Personalizado'; Modo = '';         Prio = 'High';        Ram = $true;  Medir = $true; Desc = 'Você escolhe cada parte abaixo.' }
}
$script:PerfisJogoCache = $null

function Read-PerfisJogo {
    if ($null -ne $script:PerfisJogoCache) { return $script:PerfisJogoCache }
    $h = @{}
    try {
        if (Test-Path $script:ArqPerfisJogo) {
            $j = Get-Content -LiteralPath $script:ArqPerfisJogo -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) {
                $v = $p.Value
                $h[$p.Name] = @{ perfil = [string]$v.perfil; modo = [string]$v.modo; prio = [string]$v.prio; ram = [bool]$v.ram; medir = [bool]$v.medir }
            }
        }
    } catch {}
    $script:PerfisJogoCache = $h
    return $h
}
function Save-PerfisJogo($h) {
    $script:PerfisJogoCache = $h
    try { ConvertTo-Json -InputObject $h -Depth 4 | Set-Content -LiteralPath $script:ArqPerfisJogo -Encoding UTF8 } catch {}
}
function Test-TemPerfisJogo { return ((Read-PerfisJogo).Count -gt 0) }

# O que vale para o jogo: o perfil escolhido, ou o Padrão
function Get-PerfilJogo([string]$Id) {
    $h = Read-PerfisJogo
    $chave = 'padrao'; $salvo = $null
    if ($h.ContainsKey($Id)) { $salvo = $h[$Id]; if ($script:PerfisJogo.Contains($salvo.perfil)) { $chave = $salvo.perfil } }
    $b = $script:PerfisJogo[$chave]
    $r = @{ Chave = $chave; Nome = $b.Nome; Modo = $b.Modo; Prio = $b.Prio; Ram = $b.Ram; Medir = $b.Medir; Desc = $b.Desc }
    if ($chave -eq 'personalizado' -and $salvo) { $r.Modo = $salvo.modo; $r.Prio = $salvo.prio; $r.Ram = $salvo.ram; $r.Medir = $salvo.medir }
    return $r
}
function Set-PerfilJogo([string]$Id, [string]$Chave, $Extra = $null) {
    $h = Read-PerfisJogo
    if ($Chave -eq 'padrao') { [void]$h.Remove($Id) }
    else {
        $v = @{ perfil = $Chave; modo = ''; prio = 'High'; ram = $true; medir = $true }
        if ($h.ContainsKey($Id) -and $h[$Id].perfil -eq 'personalizado') { $v = $h[$Id].Clone(); $v.perfil = $Chave }
        if ($Extra) { foreach ($k in $Extra.Keys) { $v[$k] = $Extra[$k] } }
        $h[$Id] = $v
    }
    Save-PerfisJogo $h
}

# Jogo abriu: aplica o perfil
function Invoke-PerfilJogo($achado) {
    $pf = Get-PerfilJogo $achado.Jogo.Id
    $achado.Perfil = $pf.Nome
    $achado.ModoAntes = Get-ModoAtual
    if ($script:ModoAntesJogo -and $script:ModoAntesJogo.Id -eq $achado.Jogo.Id) { $achado.ModoAntes = $script:ModoAntesJogo.Modo }
    $script:ModoAntesJogo = $null
    $achado.TrocouModo = $false
    $atual = Get-ModoAtual
    if ($pf.Modo -and $atual -ne 'gamer') {
        if ($atual -ne $pf.Modo) { Set-Modo $pf.Modo $true }
        $achado.ModoAplicado = $pf.Modo
        $achado.TrocouModo = ($achado.ModoAntes -ne $pf.Modo)
    } elseif ($achado.ModoAntes -ne $atual) {
        # "Jogar otimizado" já trocou para o Turbo antes de o jogo abrir
        $achado.ModoAplicado = $atual; $achado.TrocouModo = $true
    }
    try { (Get-Process -Id $achado.Pid).PriorityClass = $pf.Prio } catch {}
    if ($pf.Ram) { Start-LimparRam $false $true }
    $partes = @()
    if ($pf.Modo) { $partes += ('modo ' + $script:Modos[$pf.Modo].Nome) }
    $partes += $(if ($pf.Prio -eq 'High') { 'prioridade alta' } else { 'prioridade acima do normal' })
    if ($pf.Ram) { $partes += 'memória limpa' }
    Show-Toast ('{0}: perfil {1} ({2}).' -f $achado.Jogo.Nome, $pf.Nome, ($partes -join ', '))
    Write-Historico 'Jogo detectado' ($achado.Jogo.Nome + ' · perfil ' + $pf.Nome)
    Write-Log 'INFO' ('Jogo: ' + $achado.Jogo.Nome + ' | perfil ' + $pf.Nome + ' | modo antes ' + $achado.ModoAntes + ' | ' + ($partes -join ', '))
    # Contador na tela e/ou medição da sessão (as duas usam o PresentMon)
    $mostrar = ((Get-Config 'fps' '0') -eq '1')
    if (Test-Path $script:PresentMon) {
        if ($mostrar -or $pf.Medir) {
            $sessao = $null
            if ($pf.Medir) {
                $tom = $null; try { $tom = ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus.ToString() -eq 'Online') } catch {}
                $sessao = @{ Id = $achado.Jogo.Id; Jogo = $achado.Jogo.Nome; Perfil = $pf.Nome; Modo = (Get-ModoAtual); Inicio = (Get-Date).ToString('s'); Tomada = $tom; Temp0 = $script:Sync.Temp }
            }
            Start-Fps $achado.Proc $mostrar $sessao
        }
    } elseif ($pf.Medir -and -not $script:AvisouMedir) {
        $script:AvisouMedir = $true
        Show-Toast 'Para o Latency Lab medir as sessões, ligue uma vez o "Contador de FPS nos jogos": ele baixa o PresentMon.' 'info'
    }
}
# Jogo fechou: devolve o modo de antes (se ninguém trocou no meio)
function Restore-ModoJogo($j) {
    if (-not $j -or -not $j.TrocouModo -or -not $j.ModoAntes) { return }
    if ((Get-ModoAtual) -ne $j.ModoAplicado) { return }
    Set-Modo $j.ModoAntes $true
    Show-Toast ('Jogo fechado: modo {0} de volta.' -f $script:Modos[$j.ModoAntes].Nome) 'info'
    Write-Log 'INFO' ('Jogo fechado: modo ' + $j.ModoAntes + ' restaurado')
}

# ---------------- Latency Lab ----------------
function Save-SessaoLab($Sessao, $St) {
    if (-not $St) { Write-Log 'INFO' ('Latency Lab: sessão de ' + $Sessao.Jogo + ' curta demais para medir (menos de 30 s)'); return }
    $reg = [ordered]@{ data = $Sessao.Inicio; id = $Sessao.Id; jogo = $Sessao.Jogo; perfil = $Sessao.Perfil; modo = $Sessao.Modo; tomada = $Sessao.Tomada
        temp0 = $Sessao.Temp0; temp1 = $script:Sync.Temp; versao = $script:Versao }
    foreach ($k in @('Segundos', 'Frames', 'FpsMedio', 'Low1', 'Low01', 'FrameMed', 'Frame99', 'Engasgos', 'EngMin')) { $reg[$k] = $St[$k] }
    try { Add-Content -LiteralPath $script:ArqSessoesLab -Value ($reg | ConvertTo-Json -Compress) -Encoding UTF8 } catch {}
    Write-Log 'INFO' ('Latency Lab: ' + $Sessao.Jogo + ' | ' + $Sessao.Perfil + ' | FPS ' + $St.FpsMedio + ' | 1% ' + $St.Low1 + ' | 0,1% ' + $St.Low01 + ' | engasgos/min ' + $St.EngMin)
    Show-Toast ('Sessão medida: {0:N0} FPS de média, 1% low {1:N0}.' -f $St.FpsMedio, $St.Low1) 'info'
    if ($script:PaginaAtual -eq 'PagJogos') { Render-Lab }
}
function Get-SessoesLab {
    $l = @()
    if (Test-Path $script:ArqSessoesLab) {
        foreach ($x in @(Get-Content -LiteralPath $script:ArqSessoesLab -Encoding UTF8 -ErrorAction SilentlyContinue)) { if ($x) { try { $l += ($x | ConvertFrom-Json) } catch {} } }
    }
    return $l
}
function New-BlocoLab([string]$Rotulo, [string]$Valor, [string]$Cor = '#ECEEF2') {
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.Margin = '4,0,4,0'
    $a = New-Tb $Valor 17 'Bold' $Cor; $a.HorizontalAlignment = 'Center'
    $b = New-Tb $Rotulo 11 'Normal' '#8B93A1'; $b.HorizontalAlignment = 'Center'
    [void]$sp.Children.Add($a); [void]$sp.Children.Add($b)
    return $sp
}
function Format-DeltaLab([double]$Agora, [double]$Antes, [bool]$MaiorMelhor = $true) {
    if ($Antes -le 0) { return $null }
    $d = 100 * ($Agora - $Antes) / $Antes
    if (-not $MaiorMelhor) { $d = -$d }
    if ([math]::Abs($d) -lt 5) { return @('igual', '#8B93A1') }
    if ($d -gt 0) { return @(('{0:+0}%' -f $d), '#3DD68C') }
    return @(('{0:0}%' -f $d), '#F0B429')
}
function Render-Lab {
    $p = $script:UI.LabLista; $p.Children.Clear()
    $todas = @(Get-SessoesLab)
    if ($todas.Count -eq 0) {
        $t = New-Tb 'Nenhuma sessão medida ainda. Com o contador de FPS ligado uma vez (para baixar o PresentMon), cada jogo da lista é medido sozinho do começo ao fim, mesmo com o contador escondido.' 12.5 'Normal' '#8B93A1'
        $t.TextWrapping = 'Wrap'; $t.TextAlignment = 'Center'
        [void]$p.Children.Add($t); return
    }
    $lista = @($todas); [array]::Reverse($lista)
    $i = 0
    foreach ($s in ($lista | Select-Object -First 15)) {
        if ($i -gt 0) { [void]$p.Children.Add((New-Separador)) }
        $i++
        $box = New-Object Windows.Controls.StackPanel; $box.Margin = '0,8,0,8'
        $quando = ''; try { $quando = ([datetime]$s.data).ToString('dd/MM HH:mm') } catch {}
        $min = [math]::Round([double]$s.Segundos / 60)
        $energia = $(if ($s.tomada) { 'tomada' } elseif ($s.tomada -eq $false) { 'bateria' } else { '' })
        $t1 = New-Tb $s.jogo 14 'SemiBold'; $t1.HorizontalAlignment = 'Center'
        $nomeModo = $script:Modos[[string]$s.modo].Nome; if (-not $nomeModo) { $nomeModo = [string]$s.modo }
        $info = '{0} · perfil {1} · modo {2} · {3} min{4}{5}' -f $quando, $s.perfil, $nomeModo, $min, $(if ($energia) { ' · ' + $energia } else { '' }), $(if ($s.temp1) { ' · ' + $s.temp1 + ' °C no fim' } else { '' })
        $t2 = New-Tb $info 11.5 'Normal' '#8B93A1'; $t2.HorizontalAlignment = 'Center'; $t2.Margin = '0,2,0,8'
        [void]$box.Children.Add($t1); [void]$box.Children.Add($t2)
        $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = 5
        [void]$ug.Children.Add((New-BlocoLab 'FPS médio' ('{0:N0}' -f [double]$s.FpsMedio)))
        [void]$ug.Children.Add((New-BlocoLab '1% low' ('{0:N0}' -f [double]$s.Low1)))
        [void]$ug.Children.Add((New-BlocoLab '0,1% low' ('{0:N0}' -f [double]$s.Low01)))
        [void]$ug.Children.Add((New-BlocoLab 'frame time' ('{0:N1} ms' -f [double]$s.FrameMed)))
        $corEng = '#3DD68C'; if ([double]$s.EngMin -ge 10) { $corEng = '#F0616D' } elseif ([double]$s.EngMin -ge 2) { $corEng = '#F0B429' }
        [void]$ug.Children.Add((New-BlocoLab 'engasgos/min' ('{0:N1}' -f [double]$s.EngMin) $corEng))
        [void]$box.Children.Add($ug)
        # Comparação com a sessão anterior do mesmo jogo
        $ant = @($todas | Where-Object { $_.id -eq $s.id -and $_.data -lt $s.data } | Sort-Object data) | Select-Object -Last 1
        if ($ant) {
            $partes = @()
            foreach ($c in @(@('FPS médio', 'FpsMedio', $true), @('1% low', 'Low1', $true), @('engasgos', 'EngMin', $false))) {
                $dl = Format-DeltaLab ([double]$s.($c[1])) ([double]$ant.($c[1])) $c[2]
                if ($dl) { $partes += ($c[0] + ' ' + $dl[0]) }
            }
            if ($partes.Count) {
                $txt = 'Contra a sessão anterior (perfil ' + $ant.perfil + '): ' + ($partes -join ' · ') + '. Até 5% é variação normal.'
                $t3 = New-Tb $txt 11.5 'Normal' '#AAB1BD'; $t3.HorizontalAlignment = 'Center'; $t3.TextAlignment = 'Center'; $t3.TextWrapping = 'Wrap'; $t3.Margin = '0,8,0,0'
                [void]$box.Children.Add($t3)
            }
        }
        [void]$p.Children.Add($box)
    }
}

# ---------------- Escolha do perfil no cartão do jogo ----------------
function New-PainelPerfil($j) {
    $pf = Get-PerfilJogo $j.Id
    $painel = New-Object Windows.Controls.StackPanel; $painel.Margin = '0,12,0,0'; $painel.Visibility = 'Collapsed'
    $desc = New-Tb $pf.Desc 11.5 'Normal' '#8B93A1'; $desc.TextWrapping = 'Wrap'; $desc.Margin = '0,0,0,8'
    $pilulas = New-Object Windows.Controls.WrapPanel
    $estilo = $script:W.FindResource('Pilula')
    foreach ($k in $script:PerfisJogo.Keys) {
        $rb = New-Object Windows.Controls.RadioButton
        $rb.Style = $estilo; $rb.Content = $script:PerfisJogo[$k].Nome; $rb.FontSize = 12; $rb.Margin = '0,0,6,6'
        $rb.GroupName = 'perfil_' + $j.Id; $rb.Tag = @{ Id = $j.Id; Chave = $k }
        $rb.IsChecked = ($k -eq $pf.Chave)
        $rb.Add_Click({
            $t = $this.Tag
            Set-PerfilJogo $t.Id $t.Chave
            if ($t.Chave -ne 'padrao' -and -not (Test-Path $script:PresentMon) -and $script:PerfisJogo[$t.Chave].Medir) {
                Show-Toast 'Perfil salvo. Para medir as sessões, ligue o contador de FPS uma vez (baixa o PresentMon).' 'info'
            } else { Show-Toast ('Perfil {0} salvo para este jogo.' -f $script:PerfisJogo[$t.Chave].Nome) }
            Render-Jogos; Start-BaixarCapas
        })
        [void]$pilulas.Children.Add($rb)
    }
    [void]$painel.Children.Add($desc); [void]$painel.Children.Add($pilulas)
    if ($pf.Chave -eq 'personalizado') {
        $opcoes = @(
            @{ T = 'Trocar para o modo Turbo'; K = 'modo'; Liga = 'turbo'; Desl = ''; Atual = ($pf.Modo -eq 'turbo') }
            @{ T = 'Prioridade alta (senão, acima do normal)'; K = 'prio'; Liga = 'High'; Desl = 'AboveNormal'; Atual = ($pf.Prio -eq 'High') }
            @{ T = 'Limpar a memória ao abrir'; K = 'ram'; Liga = $true; Desl = $false; Atual = [bool]$pf.Ram }
            @{ T = 'Medir a sessão (Latency Lab)'; K = 'medir'; Liga = $true; Desl = $false; Atual = [bool]$pf.Medir }
        )
        foreach ($op in $opcoes) {
            $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,0'
            $cb = New-Object Windows.Controls.CheckBox; $cb.Style = $script:W.FindResource('Toggle'); $cb.IsChecked = $op.Atual
            $cb.Tag = @{ Id = $j.Id; Op = $op }; $cb.VerticalAlignment = 'Center'
            [Windows.Controls.DockPanel]::SetDock($cb, 'Right')
            $cb.Add_Click({
                $t = $this.Tag; $v = $t.Op.Desl; if ($this.IsChecked) { $v = $t.Op.Liga }
                Set-PerfilJogo $t.Id 'personalizado' @{ ($t.Op.K) = $v }
            })
            $lb = New-Tb $op.T 12 'Normal'; $lb.VerticalAlignment = 'Center'; $lb.TextWrapping = 'Wrap'; $lb.Margin = '0,0,8,0'
            [void]$dp.Children.Add($cb); [void]$dp.Children.Add($lb)
            [void]$painel.Children.Add($dp)
        }
        $painel.Visibility = 'Visible'
    }
    return $painel
}
