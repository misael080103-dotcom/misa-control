# ================================================================
#  REPARO DO WINDOWS
#  Arquivo faltando (DLL) -> descobre o pacote oficial da Microsoft e instala pelo winget.
#  Lista os pacotes que jogos e programas precisam (Visual C++, DirectX, .NET) e o que falta.
#  Nada vem de site de DLL: tudo pelo instalador oficial do Windows.
# ================================================================
# Cada pacote: como saber se está instalado (nome no Painel de Controle, arquivo ou chave) e o id no winget
$script:PacotesReparo = @(
    @{ Id = 'Microsoft.VCRedist.2015+.x64'; Nome = 'Visual C++ 2015 a 2022 (64 bits)'; Nomes = 'Visual C\+\+ 20(15|17|19|22).*(x64|Redistributable \(x64\))'; Uso = 'A maioria dos jogos e programas atuais' },
    @{ Id = 'Microsoft.VCRedist.2015+.x86'; Nome = 'Visual C++ 2015 a 2022 (32 bits)'; Nomes = 'Visual C\+\+ 20(15|17|19|22).*(x86|Redistributable \(x86\))'; Uso = 'Jogos e programas de 32 bits' },
    @{ Id = 'Microsoft.VCRedist.2013.x64'; Nome = 'Visual C++ 2013 (64 bits)'; Nomes = 'Visual C\+\+ 2013.*x64'; Uso = 'Jogos de 2013 a 2016' },
    @{ Id = 'Microsoft.VCRedist.2013.x86'; Nome = 'Visual C++ 2013 (32 bits)'; Nomes = 'Visual C\+\+ 2013.*x86'; Uso = 'Jogos de 2013 a 2016' },
    @{ Id = 'Microsoft.VCRedist.2012.x64'; Nome = 'Visual C++ 2012 (64 bits)'; Nomes = 'Visual C\+\+ 2012.*x64'; Uso = 'Programas de 2012 a 2015' },
    @{ Id = 'Microsoft.VCRedist.2012.x86'; Nome = 'Visual C++ 2012 (32 bits)'; Nomes = 'Visual C\+\+ 2012.*x86'; Uso = 'Programas de 2012 a 2015' },
    @{ Id = 'Microsoft.VCRedist.2010.x64'; Nome = 'Visual C++ 2010 (64 bits)'; Nomes = 'Visual C\+\+ 2010.*x64'; Uso = 'Jogos e programas mais antigos' },
    @{ Id = 'Microsoft.VCRedist.2010.x86'; Nome = 'Visual C++ 2010 (32 bits)'; Nomes = 'Visual C\+\+ 2010.*x86'; Uso = 'Jogos e programas mais antigos' },
    @{ Id = 'Microsoft.VCRedist.2008.x64'; Nome = 'Visual C++ 2008 (64 bits)'; Nomes = 'Visual C\+\+ 2008.*x64'; Uso = 'Programas antigos' },
    @{ Id = 'Microsoft.VCRedist.2008.x86'; Nome = 'Visual C++ 2008 (32 bits)'; Nomes = 'Visual C\+\+ 2008.*x86'; Uso = 'Programas antigos' },
    @{ Id = 'Microsoft.VCRedist.2005.x64'; Nome = 'Visual C++ 2005 (64 bits)'; Nomes = 'Visual C\+\+ 2005.*(x64)'; Uso = 'Programas bem antigos' },
    @{ Id = 'Microsoft.VCRedist.2005.x86'; Nome = 'Visual C++ 2005 (32 bits)'; Nomes = 'Visual C\+\+ 2005 Redistributable($| \(x86\))'; Uso = 'Programas bem antigos' },
    @{ Id = 'Microsoft.DirectX'; Nome = 'DirectX (bibliotecas extras de jogos)'; Arquivo = 'd3dx9_43.dll'; Uso = 'Jogos que pedem d3dx9, xinput1_3, d3dcompiler_43' },
    @{ Id = 'Microsoft.DotNet.DesktopRuntime.8'; Nome = '.NET Desktop 8'; Nomes = 'Windows Desktop Runtime - 8\.'; Uso = 'Programas novos feitos em .NET' },
    @{ Id = 'NetFx3'; Nome = '.NET Framework 3.5'; Chave = $true; Uso = 'Programas e jogos antigos (vem do Windows Update)' }
)
# Arquivo que aparece no erro -> pacote que o traz
$script:DllPacote = [ordered]@{
    '^(msvcp140|vcruntime140|vcruntime140_1|msvcp140_1|msvcp140_2|concrt140|vccorlib140|ucrtbase|api-ms-win-crt-.*)\.dll$' = @('Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86')
    '^(msvcp120|msvcr120|vccorlib120)\.dll$' = @('Microsoft.VCRedist.2013.x64', 'Microsoft.VCRedist.2013.x86')
    '^(msvcp110|msvcr110|vccorlib110)\.dll$' = @('Microsoft.VCRedist.2012.x64', 'Microsoft.VCRedist.2012.x86')
    '^(msvcp100|msvcr100)\.dll$' = @('Microsoft.VCRedist.2010.x64', 'Microsoft.VCRedist.2010.x86')
    '^(msvcp90|msvcr90)\.dll$' = @('Microsoft.VCRedist.2008.x64', 'Microsoft.VCRedist.2008.x86')
    '^(msvcp80|msvcr80)\.dll$' = @('Microsoft.VCRedist.2005.x64', 'Microsoft.VCRedist.2005.x86')
    '^(d3dx9_\d+|d3dx10_\d+|d3dx11_\d+|xinput1_[123]|xaudio2_[0-7]|x3daudio1_\d|d3dcompiler_(3\d|4[0-3])|xactengine.*)\.dll$' = @('Microsoft.DirectX')
    '^(mscoree|mscorlib)\.dll$' = @('NetFx3')
}

$script:WorkReparoEstado = {
    param($a)
    $nomes = @()
    foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        try { $nomes += @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.DisplayName } | Where-Object { $_ }) } catch {}
    }
    $r = @{}
    foreach ($p in $a.Pacotes) {
        $ok = $false
        if ($p.Nomes) { $ok = [bool](@($nomes | Where-Object { $_ -match $p.Nomes }).Count) }
        elseif ($p.Arquivo) { $ok = (Test-Path (Join-Path $env:WINDIR ('System32\' + $p.Arquivo))) }
        elseif ($p.Chave) { try { $ok = ([int](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v3.5' -Name Install -ErrorAction Stop).Install -eq 1) } catch {} }
        $r[$p.Id] = $ok
    }
    return $r
}

$script:WorkReparoInstalar = {
    param($a)
    $s = $a.Sync; $res = @{}
    $n = 0
    foreach ($id in $a.Ids) {
        $n++; $s.Pct = [int](100 * ($n - 1) / $a.Ids.Count); $s.Fase = ('Instalando {0} de {1}...' -f $n, $a.Ids.Count)
        try {
            if ($id -eq 'NetFx3') {
                $p = Start-Process -FilePath 'dism.exe' -ArgumentList '/Online', '/Enable-Feature', '/FeatureName:NetFx3', '/All', '/NoRestart', '/Quiet' -WindowStyle Hidden -Wait -PassThru
                $res[$id] = ($p.ExitCode -in @(0, 3010))
            } else {
                $p = Start-Process -FilePath $a.Winget -ArgumentList 'install', '--id', $id, '-e', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity' -WindowStyle Hidden -Wait -PassThru
                # 0 = instalou; -1978335189 = já estava na versão mais nova
                $res[$id] = ($p.ExitCode -in @(0, 3010, -1978335189))
            }
        } catch { $res[$id] = $false }
    }
    $s.Pct = 100
    return $res
}
$script:RepSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })
$script:TimerRep = New-Object Windows.Threading.DispatcherTimer
$script:TimerRep.Interval = [TimeSpan]::FromMilliseconds(400)
$script:TimerRep.Add_Tick({ $script:UI.RepBarra.Value = $script:RepSync.Pct; $script:UI.RepFase.Text = [string]$script:RepSync.Fase })

function Show-Reparo {
    if ($script:RepRodando) { return }
    $script:UI.TxtRepResumo.Text = 'Conferindo o que está instalado...'
    Start-Async -Work $script:WorkReparoEstado -Arg @{ Pacotes = $script:PacotesReparo } -Done {
        param($r)
        $script:RepEstado = $r
        Render-Reparo
    }
}

function Render-Reparo {
    $o = $script:UI; $l = $o.RepLista; $l.Children.Clear()
    if (-not $script:RepEstado) { return }
    $falta = @($script:PacotesReparo | Where-Object { -not $script:RepEstado[$_.Id] })
    $o.TxtRepResumo.Text = $(if ($falta.Count) { ('{0} de {1} instalados. Os que faltam só fazem diferença se algum jogo ou programa pedir, mas instalar não pesa: são bibliotecas pequenas da Microsoft.' -f ($script:PacotesReparo.Count - $falta.Count), $script:PacotesReparo.Count) } else { 'Todos instalados.' })
    $o.BtnRepTudo.Visibility = $(if ($falta.Count -and $script:Winget) { 'Visible' } else { 'Collapsed' })
    if (-not $script:Winget) { $o.TxtRepResumo.Text += ' O instalador oficial do Windows (winget) não foi encontrado: instale o "Instalador de Aplicativo" pela Microsoft Store.' }
    foreach ($p in $script:PacotesReparo) {
        $ok = [bool]$script:RepEstado[$p.Id]
        $g = New-Linha; $g.Margin = '0,6,0,6'
        $esq = New-Object Windows.Controls.StackPanel
        [void]$esq.Children.Add((New-Tb $p.Nome 13.5 'SemiBold'))
        $d = New-Tb $p.Uso 12 'Normal' '#8B93A1'; $d.Margin = '0,2,0,0'; [void]$esq.Children.Add($d)
        [void]$g.Children.Add($esq)
        if ($ok) { $st = New-Tb 'Instalado' 12.5 'SemiBold' '#3DD68C'; $st.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($st, 1); [void]$g.Children.Add($st) }
        elseif ($script:Winget -or $p.Id -eq 'NetFx3') {
            $b = New-Btn 'Instalar' $false $p.Id { Start-InstalarReparo @([string]$this.Tag) }
            $b.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($b)
        }
        [void]$l.Children.Add($g)
    }
}

function Start-InstalarReparo([string[]]$Ids) {
    if ($script:RepRodando -or -not $Ids.Count) { return }
    if (-not $script:Winget -and @($Ids | Where-Object { $_ -ne 'NetFx3' }).Count) { Avisar 'O instalador oficial do Windows (winget) não foi encontrado. Instale o "Instalador de Aplicativo" pela Microsoft Store e tente de novo.' 'Falta o winget' 'aviso'; return }
    $o = $script:UI
    $script:RepRodando = $true; $o.BtnRepTudo.IsEnabled = $false; $o.BtnDll.IsEnabled = $false
    $o.RepBarra.Value = 0; $o.RepBarraLinha.Visibility = 'Visible'; $script:RepSync.Pct = 0; $script:RepSync.Fase = 'Começando...'
    $script:TimerRep.Start()
    Start-Async -Work $script:WorkReparoInstalar -Arg @{ Ids = $Ids; Winget = $script:Winget; Sync = $script:RepSync } -Done {
        param($r)
        $script:RepRodando = $false; $script:TimerRep.Stop()
        $o = $script:UI; $o.BtnRepTudo.IsEnabled = $true; $o.BtnDll.IsEnabled = $true; $o.RepBarraLinha.Visibility = 'Collapsed'
        $ok = @($r.Keys | Where-Object { $r[$_] }); $falhou = @($r.Keys | Where-Object { -not $r[$_] })
        foreach ($id in $r.Keys) {
            $nome = [string](@($script:PacotesReparo | Where-Object { $_.Id -eq $id })[0].Nome)
            [void](Add-Diario 'Reparo' $nome $(if ($r[$id]) { 'Instalado' } else { 'Falhou' }) 'faltando' $(if ($r[$id]) { 'instalado (Microsoft)' } else { 'não instalou' }) $(if ($r[$id]) { 'ok' } else { 'erro' }) $null 'Pacote oficial da Microsoft. Para remover: Configurações > Aplicativos.')
        }
        Write-Log 'INFO' ('Reparo do Windows: instalados ' + ($ok -join ', ') + $(if ($falhou.Count) { ' | falharam ' + ($falhou -join ', ') } else { '' }))
        if ($falhou.Count) { Show-Toast ('Instalei ' + $ok.Count + '; ' + $falhou.Count + ' não instalaram (sem internet?).') 'aviso' } else { Show-Toast 'Pronto: tudo instalado. Abra o jogo ou programa de novo.' 'sucesso' }
        if ($script:DllPendente) { $script:UI.TxtDllRes.Text = 'Pronto. Abra de novo o jogo ou programa que deu o erro.'; $script:UI.TxtDllRes.Foreground = Brush '#3DD68C'; $script:DllPendente = $false }
        Show-Reparo
    }
}

function Resolve-DllFaltando {
    $o = $script:UI
    $nome = ([string]$o.TxtDll.Text).Trim().ToLower() -replace '^.*[\\/]', ''
    if (-not $nome) { return }
    if ($nome -notmatch '\.dll$') { $nome += '.dll' }
    $o.TxtDllRes.Visibility = 'Visible'
    $ids = $null
    foreach ($k in $script:DllPacote.Keys) { if ($nome -match $k) { $ids = $script:DllPacote[$k]; break } }
    if (-not $ids) {
        $o.TxtDllRes.Foreground = Brush '#F0B429'
        $o.TxtDllRes.Text = ('"' + $nome + '" não é de nenhum pacote comum da Microsoft: costuma ser do próprio jogo ou programa. Reinstale ou repare o programa (na Steam: Propriedades > Arquivos instalados > Verificar integridade). Se for um arquivo do Windows, use o reparo da Manutenção abaixo. Não baixe a DLL de sites.')
        return
    }
    $nomes = ($ids | ForEach-Object { $i = $_; [string](@($script:PacotesReparo | Where-Object { $_.Id -eq $i })[0].Nome) }) -join ' e '
    $falta = @($ids | Where-Object { -not ($script:RepEstado -and $script:RepEstado[$_]) })
    $o.TxtDllRes.Foreground = Brush '#ECEEF2'
    if (-not $falta.Count) {
        $o.TxtDllRes.Text = ('"' + $nome + '" vem do ' + $nomes + ', que já está instalado. Vou reinstalar para corrigir arquivos danificados.')
        $falta = $ids
    } else { $o.TxtDllRes.Text = ('"' + $nome + '" vem do ' + $nomes + '. Instalando direto da Microsoft...') }
    $script:DllPendente = $true
    Start-InstalarReparo $falta
}

$script:UI.BtnDll.Add_Click({ Resolve-DllFaltando })
$script:UI.TxtDll.Add_KeyDown({ if ($_.Key -eq 'Return') { Resolve-DllFaltando } })
$script:UI.BtnRepTudo.Add_Click({ Start-InstalarReparo @($script:PacotesReparo | Where-Object { -not $script:RepEstado[$_.Id] } | ForEach-Object { $_.Id }) })
$script:UI.BtnRepManut.Add_Click({ $script:UI.NavManut.IsChecked = $true })
