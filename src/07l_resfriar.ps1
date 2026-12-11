# ================================================================
#  VENTOINHA POR MODO + MODO RESFRIAMENTO
#  - Ventoinha: perfil da ASUS (silencioso / padrão / desempenho), o mesmo do Fn+F.
#    Outras marcas não deixam o Windows mexer na ventoinha; nelas o app usa a
#    política de resfriamento do Windows (ventoinha primeiro ou processador primeiro).
#  - Resfriamento: desliga o Turbo Boost do processador (o que mais esquenta),
#    põe a ventoinha no máximo que o notebook permite e desfaz tudo ao desligar.
# ================================================================
$script:FnEnergia = @'
function Get-GuidAtivo { $m = [regex]::Match((powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}'); if ($m.Success) { return $m.Value.ToLower() } ; return '' }
function Get-Boost([string]$G) {
    $x = [regex]::Matches((powercfg /q $G SUB_PROCESSOR PERFBOOSTMODE 2>$null | Out-String), '0x([0-9a-fA-F]{8})')
    if ($x.Count -lt 2) { return $null }
    return @([Convert]::ToInt32($x[$x.Count - 2].Groups[1].Value, 16), [Convert]::ToInt32($x[$x.Count - 1].Groups[1].Value, 16))
}
function Set-Boost([string]$G, [int]$Ac, [int]$Dc) {
    powercfg /setacvalueindex $G SUB_PROCESSOR PERFBOOSTMODE $Ac 2>$null | Out-Null
    powercfg /setdcvalueindex $G SUB_PROCESSOR PERFBOOSTMODE $Dc 2>$null | Out-Null
}
# Mapa "guid=ac,dc;..." com o valor original de cada plano, para devolver certinho depois
function Read-Mapa([string]$t) { $h = @{}; foreach ($p in ($t -split ';')) { if ($p -match '^(.+)=(\d+),(\d+)$') { $h[$matches[1]] = @([int]$matches[2], [int]$matches[3]) } }; return $h }
function Write-Mapa($h) { return (($h.Keys | ForEach-Object { '{0}={1},{2}' -f $_, $h[$_][0], $h[$_][1] }) -join ';') }
function Disable-BoostAtivo([string]$Mapa) {
    $h = Read-Mapa $Mapa; $g = Get-GuidAtivo
    if ($g) {
        if (-not $h.ContainsKey($g)) { $b = Get-Boost $g; if ($b) { $h[$g] = $b } }
        Set-Boost $g 0 0
        powercfg /setacvalueindex $g SUB_PROCESSOR SYSCOOLPOL 1 2>$null | Out-Null
        powercfg /setdcvalueindex $g SUB_PROCESSOR SYSCOOLPOL 1 2>$null | Out-Null
        powercfg -setactive $g | Out-Null
    }
    return (Write-Mapa $h)
}
function Restore-Boost([string]$Mapa) {
    $h = Read-Mapa $Mapa
    foreach ($g in $h.Keys) { Set-Boost $g $h[$g][0] $h[$g][1] }
    powercfg -setactive SCHEME_CURRENT | Out-Null
}
# Ventoinha do modo: 2 silenciosa, 0 padrão, 1 forte
function Set-VentoinhaModo([int]$Perfil) {
    $asus = $false
    try { $asus = [Misa.Asus]::Perfil($Perfil) } catch {}
    # Registro para conferir o que o notebook respondeu (LOCALAPPDATA\MisaControl\ventoinha.log)
    try {
        $arq = Join-Path $env:LOCALAPPDATA 'MisaControl\ventoinha.log'
        if ((Test-Path $arq) -and (Get-Item $arq).Length -gt 60KB) { Remove-Item $arq -Force }
        Add-Content -LiteralPath $arq -Value ('{0}  pedido {1}  {2}' -f (Get-Date -Format 'dd/MM HH:mm:ss'), $Perfil, [Misa.Asus]::Ultimo) -Encoding UTF8
    } catch {}
    # Política do Windows: "ativa" liga a ventoinha antes de frear o processador
    $pol = 1; if ($Perfil -eq 2) { $pol = 0 }
    powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL $pol 2>$null | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR SYSCOOLPOL $pol 2>$null | Out-Null
    powercfg -setactive SCHEME_CURRENT | Out-Null
    return $asus
}
'@
$script:VentoinhaDoModo = @{ economia = 2; equilibrio = 0; desempenho = 1; turbo = 1; gamer = 1 }
$script:NomeVentoinha = @{ 2 = 'silenciosa'; 0 = 'padrão'; 1 = 'forte' }

$script:WorkResfriar = {
    param($a)
    $r = @{ Erro = $null; Mapa = $a.Mapa; Asus = $false }
    try {
        . ([scriptblock]::Create($a.Fn))
        if ($a.Ligar) {
            $r.Mapa = Disable-BoostAtivo $a.Mapa
            $r.Asus = Set-VentoinhaModo 1
        } else {
            Restore-Boost $a.Mapa
            $r.Mapa = ''
            $r.Asus = Set-VentoinhaModo $a.PerfilModo
        }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Test-Resfriando { return ((Get-Config 'resfriar' '') -eq '1') }

function Update-BotaoResfriar {
    $o = $script:UI
    if (Test-Resfriando) {
        $o.BtnResfriar.Content = 'Parar resfriamento'
        $o.BtnResfriar.Style = $script:W.FindResource('Btn')
        $o.TxtResfriar.Text = 'Resfriando: Turbo Boost pausado e ventoinha no máximo.'
        $o.TxtResfriar.Visibility = 'Visible'
    } else {
        $o.BtnResfriar.Content = 'Resfriar agora'
        $o.BtnResfriar.Style = $script:W.FindResource('BtnOuro')
        $o.TxtResfriar.Visibility = 'Collapsed'
    }
    try { $script:ItResfriar.Checked = (Test-Resfriando) } catch {}
}

function Set-Resfriamento([bool]$Ligar, [bool]$Silencioso = $false) {
    if ($script:ResfriarTrabalhando) { return }
    if ($Ligar -eq (Test-Resfriando)) { Update-BotaoResfriar; return }
    if (-not (Test-Admin)) { if (-not $Silencioso) { Avisar 'O resfriamento precisa do app aberto como administrador.' 'Sem permissão' 'aviso' }; return }
    $script:ResfriarTrabalhando = $true
    $script:ResfriarSilencioso = $Silencioso
    if ($Ligar) { Set-Config 'resfriar' '1' } else { Set-Config 'resfriar' '' }
    Update-BotaoResfriar
    $perfil = $script:VentoinhaDoModo[(Get-ModoAtual)]; if ($null -eq $perfil) { $perfil = 0 }
    Start-Async -Work $script:WorkResfriar -Arg @{ Ligar = $Ligar; Mapa = (Get-Config 'boost_orig' ''); Fn = $script:FnEnergia; PerfilModo = $perfil } -Done {
        param($r)
        $script:ResfriarTrabalhando = $false
        Set-Config 'boost_orig' ([string]$r.Mapa)
        if ($r.Erro) { Write-ErroLog ('Resfriamento: ' + $r.Erro) }
        Update-TextoVentoinha
        $lig = Test-Resfriando
        [void](Add-Diario 'Energia' 'Resfriamento' $(if ($lig) { 'Ligado' } else { 'Desligado' }) $(if ($lig) { 'Turbo Boost normal' } else { 'Turbo Boost pausado' }) $(if ($lig -and $r.Asus) { 'Turbo Boost pausado, ventoinha forte' } elseif ($lig) { 'Turbo Boost pausado (a ventoinha deste notebook é controlada pelo fabricante)' } else { 'valores originais devolvidos' }) $(if ($r.Erro) { 'falhou' } else { 'ok' }) @{ Tipo = 'resfriar'; Ligar = (-not $lig) } ([string]$r.Erro))
        if ($script:ResfriarSilencioso) { return }
        if (Test-Resfriando) {
            $t = 'Resfriamento ligado: o processador para de acelerar acima do normal'
            if ($r.Asus) { $t += ' e a ventoinha foi para o máximo.' } else { $t += '. A temperatura deve cair em 1 a 2 minutos.' }
            Show-Toast $t
            Write-Historico 'Resfriamento ligado' ''
        } else {
            Show-Toast 'Resfriamento desligado: tudo de volta como era.' 'info'
            Write-Historico 'Resfriamento desligado' ''
        }
    }
}
$script:UI.BtnResfriar.Add_Click({ Set-Resfriamento (-not (Test-Resfriando)) })

# Aviso quando o PC passa de 90 °C por um tempo (uma vez a cada 20 minutos)
$script:TempAlta = 0
$script:TempAvisoEm = [datetime]::MinValue
function Test-TempAlta($Temp) {
    if ($null -eq $Temp) { return }
    if ([double]$Temp -ge 90) { $script:TempAlta++ } else { $script:TempAlta = 0 }
    if ($script:TempAlta -ge 20 -and -not (Test-Resfriando) -and ((Get-Date) - $script:TempAvisoEm).TotalMinutes -ge 20) {
        $script:TempAvisoEm = Get-Date; $script:TempAlta = 0
        $m = Get-ModoAtual
        if ($m -eq 'gamer' -or $m -eq 'turbo') { return }
        Show-Toast ('Seu PC está a {0} °C. Em "Monitor em tempo real" tem o botão Resfriar agora.' -f $Temp) 'aviso'
    }
}

function Update-TextoVentoinha {
    $m = Get-ModoAtual
    $p = $script:VentoinhaDoModo[$m]; if ($null -eq $p) { $p = 0 }
    if (Test-Resfriando) { $p = 1 }
    if ($script:TemAsus) { $script:UI.TxtVentoinha.Text = 'Ventoinha: ' + $script:NomeVentoinha[$p] }
    else { $script:UI.TxtVentoinha.Text = '' }
}
Update-BotaoResfriar
