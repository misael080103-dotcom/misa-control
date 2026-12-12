# ================================================================
#  ACELERAR A INTERNET (página Rede e ping)
#  Mostra o que segura a internet dentro de casa e corrige o que é do Windows:
#  VPN na rota, Wi-Fi fraco ou em 2,4 GHz, downloads escondidos (BITS),
#  Wi-Fi economizando energia na tomada e o ajuste automático do TCP desligado.
#  Compara o último teste de velocidade com o plano contratado.
# ================================================================
$script:WifiSub = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'
$script:WifiSet = '12bbebe6-58d6-4636-95bb-3217ef867c1a'

$script:WorkAcelerar = {
    param($a)
    $r = @{ Vpn = $null; Cabo = $false; Wifi = $null; Bits = 0; TcpAuto = ''; WifiEco = $null; Erro = $null }
    try {
        # VPN: por qual placa a internet sai de verdade
        $padrao = 'VPN|TAP-|WireGuard|Wintun|OpenVPN|Fortinet|AnyConnect|McAfee|Norton|Proton|Kaspersky|Surfshark|Nord'
        try {
            $alias = [string](@(Find-NetRoute -RemoteIPAddress '1.1.1.1' -ErrorAction Stop) | Where-Object { $_.InterfaceAlias } | Select-Object -First 1).InterfaceAlias
            if ($alias) {
                $ad = Get-NetAdapter -Name $alias -ErrorAction SilentlyContinue
                $desc = [string]$ad.InterfaceDescription + ' ' + $alias
                if ($desc -match $padrao) { $r.Vpn = $alias }
                elseif ([string]$ad.PhysicalMediaType -match '802\.3') { $r.Cabo = $true }
            }
        } catch {}
        # Wi-Fi: sinal, canal (acima de 14 é 5 GHz) e velocidade do link
        try {
            $w = (netsh wlan show interfaces) -join "`n"
            if ($w -match '(?m)^\s*(Estado|State)\s*:\s*(conectado|connected)') {
                $wf = @{}
                if ($w -match '(?m)^\s*(Sinal|Signal)\s*:\s*(\d+)%') { $wf.Sinal = [int]$Matches[2] }
                if ($w -match '(?m)^\s*(Canal|Channel)\s*:\s*(\d+)') { $wf.Canal = [int]$Matches[2] }
                if ($w -match '(?m)^\s*(Taxa de recep\S*|Receive rate)\s*\(Mbps\)\s*:\s*([\d.,]+)') { $wf.Link = [double]($Matches[2] -replace ',', '.') }
                $r.Wifi = $wf
            }
        } catch {}
        # Downloads escondidos (Windows Update, lojas e outros usam o BITS)
        try { $r.Bits = @(Get-BitsTransfer -AllUsers -ErrorAction Stop | Where-Object { [string]$_.JobState -match 'Transferring|Connecting' }).Count } catch {}
        # Ajuste automático do TCP (quanto dado vem de uma vez num download)
        try { $r.TcpAuto = [string](Get-NetTCPSetting -SettingName Internet -ErrorAction Stop).AutoTuningLevelLocal } catch {}
        # Wi-Fi economizando energia na tomada (0 = desempenho máximo)
        try {
            $q = (powercfg /q SCHEME_CURRENT $a.Sub $a.Set 2>$null | Out-String)
            $m = [regex]::Matches($q, '0x([0-9a-fA-F]{8})')
            if ($m.Count -ge 2) { $r.WifiEco = [Convert]::ToInt32($m[$m.Count - 2].Groups[1].Value, 16) }
        } catch {}
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Start-Acelerar {
    $o = $script:UI
    if ($script:AcelRodando) { return }
    $plano = 0; [void][int]::TryParse(($o.TxtPlano.Text -replace '[^\d]', ''), [ref]$plano)
    if ($plano -gt 0) { Set-Config 'plano_mbps' ([string]$plano) }
    $script:AcelRodando = $true; $o.BtnAcelerar.IsEnabled = $false
    $o.TxtAcelStatus.Text = 'Verificando a conexão...'; $o.TxtAcelStatus.Visibility = 'Visible'
    $o.AcelLista.Children.Clear()
    Start-Async -Work $script:WorkAcelerar -Arg @{ Sub = $script:WifiSub; Set = $script:WifiSet } -Done {
        param($r)
        $script:AcelRodando = $false
        $o = $script:UI; $o.BtnAcelerar.IsEnabled = $true; $o.BtnAcelerar.Content = 'Verificar de novo'; $o.TxtAcelStatus.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) { [void]$o.AcelLista.Children.Add((New-Tb ('Não consegui verificar: ' + $(if ($r) { $r.Erro } else { 'parou no meio' })) 13 'Normal' '#F0616D')); return }
        try { Show-Acelerar $r } catch { Write-ErroLog ('Acelerar: ' + $_.Exception.Message) }
    }
}

# Uma linha: ícone de estado, título, explicação e, se der para corrigir, um botão
function Add-LinhaAcel([string]$Estado, [string]$Titulo, [string]$Texto, [string]$Botao, [scriptblock]$Acao) {
    $cores = @{ ok = '#3DD68C'; atencao = '#F0B429'; ruim = '#F0616D'; info = '#8B93A1' }
    $icones = @{ ok = [string][char]0xE73E; atencao = [string][char]0xE7BA; ruim = [string][char]0xEA39; info = [string][char]0xE946 }
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,8,0,8'
    foreach ($w in @('Auto', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; [void]$g.ColumnDefinitions.Add($c) }
    $ic = New-Tb $icones[$Estado] 15 'Normal' $cores[$Estado]; $ic.FontFamily = $script:W.FindResource('Icones'); $ic.Margin = '0,2,12,0'; $ic.VerticalAlignment = 'Top'
    $sp = New-Object Windows.Controls.StackPanel; [Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$sp.Children.Add((New-Tb $Titulo 13.5 'SemiBold'))
    $t2 = New-Tb $Texto 12.5 'Normal' '#8B93A1'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'; [void]$sp.Children.Add($t2)
    [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
    if ($Botao -and $Acao) { $b = New-Btn $Botao $false $null $Acao; $b.Margin = '16,0,0,0'; $b.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($b, 2); [void]$g.Children.Add($b) }
    [void]$script:UI.AcelLista.Children.Add($g)
}

function Show-Acelerar($r) {
    $o = $script:UI; $o.AcelLista.Children.Clear()
    $plano = [int](Get-Config 'plano_mbps' '0')
    # Último teste de velocidade comparado com o plano
    $u = $null; if (Test-Path $script:ArqVel) { try { $u = @(Import-Csv -LiteralPath $script:ArqVel -Encoding UTF8 | Select-Object -Last 1)[0] } catch {} }
    if ($u) {
        $down = 0.0; [void][double]::TryParse(([string]$u.Down -replace ',', '.'), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$down)
        if ($plano -gt 0) {
            $pct = [int](100 * $down / $plano)
            $e = 'ok'; if ($pct -lt 50) { $e = 'ruim' } elseif ($pct -lt 80) { $e = 'atencao' }
            Add-LinhaAcel $e ('Último teste: {0:N0} de {1} Mbps ({2}% do plano)' -f $down, $plano, $pct) $(if ($pct -ge 80) { 'Você está recebendo o que paga. Acima de 80% do plano é o normal no Wi-Fi.' } else { 'Abaixo do esperado. Veja os itens abaixo; se estiver tudo certo e continuar baixo no cabo, é com a operadora.' }) 'Testar agora' { Open-Pagina 'NavVelocidade' }
        } else { Add-LinhaAcel 'info' ('Último teste: {0:N0} Mbps de download' -f $down) 'Preencha "Meu plano" acima e verifique de novo para ver quanto do plano você está recebendo.' 'Testar agora' { Open-Pagina 'NavVelocidade' } }
    } else { Add-LinhaAcel 'info' 'Ainda sem teste de velocidade' 'Faça um teste para comparar com o seu plano.' 'Testar agora' { Open-Pagina 'NavVelocidade' } }
    # VPN
    if ($r.Vpn) { Add-LinhaAcel 'ruim' ('A internet está passando pela VPN (' + $r.Vpn + ')') 'A VPN manda tudo por um servidor longe: neste PC ela já derrubou a velocidade de 221 para 50 Mbps e o ping de 6 para 350 ms. Desligue quando não precisar dela.' $null $null }
    else { Add-LinhaAcel 'ok' 'Sem VPN no caminho' 'A internet sai direto, sem desvio.' $null $null }
    # Conexão
    if ($r.Cabo) { Add-LinhaAcel 'ok' 'Conectado no cabo' 'A forma mais rápida e estável de conexão.' $null $null }
    elseif ($r.Wifi) {
        $wf = $r.Wifi; $banda = $(if ($wf.Canal -gt 14) { '5 GHz' } else { '2,4 GHz' })
        $e = 'ok'; $txt = 'Sinal bom em ' + $banda + '.'
        if ($wf.Sinal -lt 50) { $e = 'ruim'; $txt = 'Sinal fraco (' + $wf.Sinal + '%): o Wi-Fi baixa a velocidade para não perder a conexão. Chegue mais perto do roteador ou use um repetidor ou cabo.' }
        elseif ($banda -eq '2,4 GHz') { $e = 'atencao'; $txt = 'Conectado em 2,4 GHz, que é mais lento e disputado. Se o roteador tiver uma rede 5 GHz (às vezes com "5G" no nome), conecte nela.' }
        if ($wf.Link) { $txt += (' Velocidade do link agora: {0:N0} Mbps.' -f $wf.Link) }
        if ($wf.Link -and $plano -gt 0 -and $wf.Link -lt $plano) { $e = 'atencao'; $txt += ' O link do Wi-Fi está abaixo do seu plano: nessa posição o Wi-Fi não consegue entregar tudo.' }
        Add-LinhaAcel $e ('Wi-Fi: sinal ' + $wf.Sinal + '% em ' + $banda) $txt $null $null
    }
    # Downloads escondidos
    if ($r.Bits -gt 0) { Add-LinhaAcel 'atencao' ([string]$r.Bits + ' download(s) acontecendo por trás') 'O Windows Update ou alguma loja está baixando agora e dividindo a internet. Espere terminar antes de testar ou jogar.' 'Ver otimizações de atualização' { Open-Pagina 'NavTweaks'; $script:UI.TwBusca.Text = 'update' } }
    else { Add-LinhaAcel 'ok' 'Nada baixando por trás' 'Nenhum download escondido do Windows dividindo a internet agora.' $null $null }
    # Ajuste automático do TCP
    if ($r.TcpAuto -and $r.TcpAuto -ne 'Normal') {
        Add-LinhaAcel 'ruim' ('Ajuste automático do TCP: ' + $r.TcpAuto) 'Com ele fora do normal, o Windows limita quanto dado vem de uma vez e o download fica preso abaixo do plano. Costuma ser deixado assim por otimizadores antigos.' 'Voltar ao normal' {
            try { & netsh.exe int tcp set global autotuninglevel=normal | Out-Null; [void](Add-Diario 'Rede' 'Ajuste automático do TCP' 'Voltou ao normal' 'diferente do normal' 'normal' 'ok' $null ''); Show-Toast 'Ajuste automático do TCP de volta ao normal.' 'sucesso'; Start-Acelerar } catch { Show-Toast ('Não consegui mudar: ' + $_.Exception.Message) 'erro' }
        }
    } elseif ($r.TcpAuto) { Add-LinhaAcel 'ok' 'Ajuste automático do TCP: normal' 'O Windows ajusta sozinho o tamanho dos pedaços do download, como deve ser.' $null $null }
    # Wi-Fi economizando energia na tomada
    if (-not $r.Cabo -and $null -ne $r.WifiEco) {
        if ($r.WifiEco -ne 0) {
            Add-LinhaAcel 'atencao' 'Wi-Fi economizando energia na tomada' 'O adaptador "cochila" entre um pacote e outro: o ping varia e a conexão oscila. Na tomada não há motivo para economizar (na bateria continua economizando).' 'Desligar a economia' {
                try {
                    $planos = [regex]::Matches((powercfg /list | Out-String), '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})')
                    foreach ($p in $planos) { & powercfg.exe /setacvalueindex $p.Value $script:WifiSub $script:WifiSet 0 2>$null | Out-Null }
                    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
                    [void](Add-Diario 'Rede' 'Wi-Fi sem economia de energia na tomada' 'Ligado' 'economizando' 'desempenho máximo na tomada' 'ok' $null '')
                    Show-Toast 'Wi-Fi em desempenho máximo na tomada.' 'sucesso'; Start-Acelerar
                } catch { Show-Toast ('Não consegui mudar: ' + $_.Exception.Message) 'erro' }
            }
        } else { Add-LinhaAcel 'ok' 'Wi-Fi em desempenho máximo na tomada' 'O adaptador não economiza energia quando o notebook está carregando.' $null $null }
    }
    # DNS: atalho para o diagnóstico que já existe
    Add-LinhaAcel 'info' 'DNS (sites abrindo mais rápido)' 'O DNS não aumenta o download, mas faz os sites começarem a abrir mais rápido. O diagnóstico da conexão, logo abaixo, testa e sugere o melhor para você.' $null $null
    Write-Log 'INFO' ('Acelerar internet: vpn=' + $r.Vpn + ' cabo=' + $r.Cabo + ' wifi=' + $(if ($r.Wifi) { [string]$r.Wifi.Sinal + '%/canal ' + $r.Wifi.Canal } else { '-' }) + ' bits=' + $r.Bits + ' tcp=' + $r.TcpAuto + ' wifi_eco=' + $r.WifiEco + ' plano=' + $plano)
}

$p0 = [string](Get-Config 'plano_mbps' ''); if ($p0 -and $p0 -ne '0') { $script:UI.TxtPlano.Text = $p0 }
$script:UI.BtnAcelerar.Add_Click({ Start-Acelerar })
