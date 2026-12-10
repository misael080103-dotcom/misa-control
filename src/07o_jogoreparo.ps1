# ================================================================
#  JOGO NÃO ABRE / FALTA ARQUIVO
#  Lê no registro do Windows quais DLLs os jogos e programas não acharam
#  (aviso "arquivo não encontrado", travamentos em módulos do sistema) e
#  confere se as peças mais pedidas existem. Corrige instalando SÓ os
#  pacotes oficiais da Microsoft (e o OpenAL), pelo winget.
#  Arquivo que faltar do PRÓPRIO jogo não se baixa de qualquer lugar:
#  isso é com o "Verificar integridade" da Steam/Epic.
# ================================================================
$script:PacotesJogo = [ordered]@{
    'vc2015x64' = @{ Id = 'Microsoft.VCRedist.2015+.x64'; Nome = 'Visual C++ 2015-2022 (64 bits)' }
    'vc2015x86' = @{ Id = 'Microsoft.VCRedist.2015+.x86'; Nome = 'Visual C++ 2015-2022 (32 bits)' }
    'vc2013x64' = @{ Id = 'Microsoft.VCRedist.2013.x64'; Nome = 'Visual C++ 2013 (64 bits)' }
    'vc2013x86' = @{ Id = 'Microsoft.VCRedist.2013.x86'; Nome = 'Visual C++ 2013 (32 bits)' }
    'vc2012x64' = @{ Id = 'Microsoft.VCRedist.2012.x64'; Nome = 'Visual C++ 2012 (64 bits)' }
    'vc2012x86' = @{ Id = 'Microsoft.VCRedist.2012.x86'; Nome = 'Visual C++ 2012 (32 bits)' }
    'vc2010x64' = @{ Id = 'Microsoft.VCRedist.2010.x64'; Nome = 'Visual C++ 2010 (64 bits)' }
    'vc2010x86' = @{ Id = 'Microsoft.VCRedist.2010.x86'; Nome = 'Visual C++ 2010 (32 bits)' }
    'vc2008x64' = @{ Id = 'Microsoft.VCRedist.2008.x64'; Nome = 'Visual C++ 2008 (64 bits)' }
    'vc2008x86' = @{ Id = 'Microsoft.VCRedist.2008.x86'; Nome = 'Visual C++ 2008 (32 bits)' }
    'vc2005x64' = @{ Id = 'Microsoft.VCRedist.2005.x64'; Nome = 'Visual C++ 2005 (64 bits)' }
    'vc2005x86' = @{ Id = 'Microsoft.VCRedist.2005.x86'; Nome = 'Visual C++ 2005 (32 bits)' }
    'directx'   = @{ Id = 'Microsoft.DirectX'; Nome = 'DirectX (pacote dos jogos antigos)' }
    'xna'       = @{ Id = 'Microsoft.XNARedist'; Nome = 'XNA Framework 4.0' }
    'dotnet'    = @{ Id = 'Microsoft.DotNet.DesktopRuntime.8'; Nome = '.NET 8 (programas e launchers)' }
    'openal'    = @{ Id = 'OpenAL.OpenAL'; Nome = 'OpenAL (som de jogos)' }
}

$script:WorkJogoScan = {
    param($a)
    $r = @{ Faltando = New-Object System.Collections.ArrayList; Pacotes = @{}; Erro = $null }
    function Get-Pacote([string]$dll, [bool]$x86) {
        $d = $dll.ToLower(); $s = $(if ($x86) { 'x86' } else { 'x64' })
        if ($d -match '^(vcruntime140|vcruntime140_1|msvcp140|msvcp140_1|msvcp140_2|concrt140|vccorlib140|vcomp140)\.dll$') { return 'vc2015' + $s }
        if ($d -match '^(msvcr120|msvcp120|vcomp120)\.dll$') { return 'vc2013' + $s }
        if ($d -match '^(msvcr110|msvcp110|vcomp110)\.dll$') { return 'vc2012' + $s }
        if ($d -match '^(msvcr100|msvcp100|vcomp100)\.dll$') { return 'vc2010' + $s }
        if ($d -match '^(msvcr90|msvcp90)\.dll$') { return 'vc2008' + $s }
        if ($d -match '^(msvcr80|msvcp80)\.dll$') { return 'vc2005' + $s }
        if ($d -match '^(d3dx9_\d+|d3dx10(_\d+)?|d3dx11_\d+|xinput1_[123]|xinput9_1_0|xaudio2_[0-7]|x3daudio1_\d|xactengine\d_\d|d3dcompiler_(3\d|4[0-3])|xapofx1_\d)\.dll$') { return 'directx' }
        if ($d -match '^openal32\.dll$') { return 'openal' }
        if ($d -match '^(mscoree|hostfxr|hostpolicy|coreclr)\.dll$') { return 'dotnet' }
        if ($d -match '^microsoft\.xna') { return 'xna' }
        return $null
    }
    function Add-Falta([string]$dll, [string]$quem, [bool]$x86, [bool]$Conferido = $false) {
        $p = Get-Pacote $dll $x86
        foreach ($f in $r.Faltando) { if ($f.Dll -eq $dll.ToLower() -and $f.Quem -eq $quem) { return } }
        [void]$r.Faltando.Add(@{ Dll = $dll.ToLower(); Quem = $quem; Pacote = $p; Conferido = $Conferido })
        if ($p) { $r.Pacotes[$p] = $true; if ($p -like 'vc*x64') { $r.Pacotes[($p -replace 'x64$', 'x86')] = $true } }
    }
    try {
        $desde = (Get-Date).AddDays(-60)
        # 1. Aviso do Windows "O arquivo X.dll não foi encontrado" (Application Popup)
        try {
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Application Popup'; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)) {
                $m = [string]$e.Message
                $exe = ''; $me = [regex]::Match($m, '([\w\-\. ]+\.exe)'); if ($me.Success) { $exe = $me.Groups[1].Value.Trim() }
                foreach ($mm in [regex]::Matches($m, '([\w\-\.]+\.dll)')) { Add-Falta $mm.Groups[1].Value $exe $false }
            }
        } catch {}
        # 2. Programas que travaram dentro de uma peça do sistema (Application Error 1000)
        try {
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $desde } -MaxEvents 400 -ErrorAction Stop)) {
                $exe = [string]$e.Properties[0].Value; $mod = [string]$e.Properties[3].Value
                if ($mod -and (Get-Pacote $mod $false)) { Add-Falta $mod $exe $false }
            }
        } catch {}
        # 3. Visual C++ antigo faltando (SideBySide) e .NET
        try {
            $sxs = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'SideBySide'; StartTime = $desde } -MaxEvents 100 -ErrorAction Stop)
            foreach ($e in $sxs) { if ([string]$e.Message -match 'VC90') { Add-Falta 'msvcr90.dll' 'SideBySide' $false } elseif ([string]$e.Message -match 'VC80') { Add-Falta 'msvcr80.dll' 'SideBySide' $false } }
        } catch {}
        try {
            $net = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime'; Id = 1026; StartTime = $desde } -MaxEvents 50 -ErrorAction Stop)
            if ($net.Count -ge 2) { $r.Pacotes['dotnet'] = $true }
        } catch {}
        # 4. As peças mais pedidas existem no Windows?
        $s64 = Join-Path $env:WINDIR 'System32'; $s32 = Join-Path $env:WINDIR 'SysWOW64'
        foreach ($d in @('vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp140.dll', 'msvcr120.dll', 'msvcr110.dll', 'msvcr100.dll', 'd3dx9_43.dll', 'xinput1_3.dll', 'd3dcompiler_43.dll', 'xactengine3_7.dll')) {
            if (-not (Test-Path (Join-Path $s64 $d))) { Add-Falta $d '64 bits' $false $true }
            if ($d -ne 'vcruntime140_1.dll' -and (Test-Path $s32) -and -not (Test-Path (Join-Path $s32 $d))) { Add-Falta $d '32 bits' $true $true }
        }
    } catch { $r.Erro = $_.Exception.Message }
    $r.Lista = @($r.Pacotes.Keys)
    return $r
}

function Start-JogoScan {
    $o = $script:UI
    $o.BtnJogoReparo.IsEnabled = $false; $o.BtnJogoReparo.Content = 'Procurando...'
    $o.JogoReparoLista.Children.Clear()
    Start-Async -Work $script:WorkJogoScan -Done {
        param($r)
        $o = $script:UI
        $o.BtnJogoReparo.IsEnabled = $true
        $p = $o.JogoReparoLista
        $p.Children.Clear()
        if (-not $r) { $o.BtnJogoReparo.Content = 'Procurar e corrigir'; return }
        if ($r.Erro) { Write-ErroLog ('Reparo de jogos: ' + $r.Erro) }
        $script:JogoPacotes = @($r.Lista | Where-Object { $script:PacotesJogo.Contains($_) })
        $faltas = @($r.Faltando)
        if ($faltas.Count -eq 0) {
            [void]$p.Children.Add((New-Tb 'Não achei nenhum arquivo do Windows faltando nem jogo travando por causa disso nos últimos 60 dias.' 13 'SemiBold' '#3DD68C'))
            $t = New-Tb 'Se um jogo continua sem abrir, dá para instalar o pacote completo (Visual C++ de todas as versões + DirectX) mesmo assim: é oficial e não atrapalha nada. Se o erro for de um arquivo do próprio jogo, use "Verificar integridade dos arquivos" na Steam ou "Verificar" na Epic.' 12.5 'Normal' '#8B93A1'
            $t.Margin = '0,4,0,0'; [void]$p.Children.Add($t)
            $script:JogoPacotes = @('vc2015x64', 'vc2015x86', 'vc2013x64', 'vc2013x86', 'vc2012x64', 'vc2012x86', 'vc2010x64', 'vc2010x86', 'directx')
            $o.BtnJogoReparo.Content = 'Instalar o pacote completo'
            $script:JogoModo = 'instalar'
            return
        }
        $pedidos = @($faltas | Where-Object { -not $_.Conferido })
        if ($pedidos.Count) { $tit = ('Achei {0} arquivo(s) que programas pediram e o Windows não tinha:' -f $pedidos.Count); $cor = '#F0B429' }
        else { $tit = 'Nenhum jogo reclamou de arquivo faltando, mas faltam peças que muitos jogos pedem:'; $cor = '#5AA9F0' }
        $t = New-Tb $tit 13 'SemiBold' $cor; [void]$p.Children.Add($t)
        foreach ($f in (@($pedidos) + @($faltas | Where-Object { $_.Conferido }) | Select-Object -First 8)) {
            $txt = '•  ' + $f.Dll
            if ($f.Conferido) { $txt += ' (' + $f.Quem + ') não está instalado' } elseif ($f.Quem) { $txt += '  —  pedido por ' + $f.Quem }
            if ($f.Pacote) { $txt += '  →  ' + $script:PacotesJogo[$f.Pacote].Nome } else { $txt += '  →  arquivo do próprio jogo (use "Verificar integridade" na Steam/Epic)' }
            $l = New-Tb $txt 12.5 'Normal' '#ECEEF2'; $l.Margin = '0,3,0,0'; [void]$p.Children.Add($l)
        }
        if ($faltas.Count -gt 8) { [void]$p.Children.Add((New-Tb ('e mais {0}.' -f ($faltas.Count - 8)) 12 'Normal' '#8B93A1')) }
        if ($script:JogoPacotes.Count) { $o.BtnJogoReparo.Content = ('Instalar {0} pacote(s) oficial(is)' -f $script:JogoPacotes.Count); $script:JogoModo = 'instalar' }
        else { $o.BtnJogoReparo.Content = 'Procurar de novo' }
    }
}

function Start-JogoReparo {
    if (-not $script:Winget) { Avisar 'O winget não foi encontrado. Instale o "Instalador de Aplicativo" pela Microsoft Store e tente de novo.' 'Falta o winget' 'aviso'; return }
    $lista = @($script:JogoPacotes)
    if (-not $lista.Count) { return }
    $n = $lista.Count; $i = 0
    $cmd = New-Object System.Text.StringBuilder
    foreach ($k in $lista) {
        $i++
        $pk = $script:PacotesJogo[$k]
        [void]$cmd.AppendLine(("Write-Output '[{0}/{1}] Instalando {2}'" -f $i, $n, ($pk.Nome -replace "'", "''")))
        [void]$cmd.AppendLine(("& '{0}' install --id '{1}' -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1" -f $script:Winget, $pk.Id))
    }
    $ok = Start-Tarefa 'Corrigindo arquivos dos jogos' $cmd.ToString() {
        $script:JogoModo = ''
        $script:UI.BtnJogoReparo.IsEnabled = $true
        $script:UI.BtnJogoReparo.Content = 'Procurar de novo'
        $script:UI.JogoReparoLista.Children.Clear()
        [void]$script:UI.JogoReparoLista.Children.Add((New-Tb 'Pronto! Pacotes oficiais instalados. Abra o jogo de novo; se pedir, reinicie o PC antes.' 13 'SemiBold' '#3DD68C'))
    }
    if ($ok -ne $false) { $script:UI.BtnJogoReparo.IsEnabled = $false; $script:UI.BtnJogoReparo.Content = 'Instalando...' }
}

$script:UI.BtnJogoReparo.Add_Click({
    if ($script:JogoModo -eq 'instalar') { Start-JogoReparo } else { Start-JogoScan }
})
