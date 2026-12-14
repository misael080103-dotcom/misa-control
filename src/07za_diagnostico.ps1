# ================================================================
#  DIAGNÓSTICO (Raio-X): corrigir item escondido, relatório e PowerShell
#  - Desativar programa escondido nas chaves Load/Run (com confirmação e desfazer)
#  - Voltar a entrada do Windows (Winlogon) ao normal (com confirmação e desfazer)
#  - Relatório em texto na Área de Trabalho, para mandar ao suporte
#  - PowerShell com os poderes de administrador do app, depois de um aviso
# ================================================================
function Get-DadoReg([string]$Dado) {
    $i = $Dado.LastIndexOf('|')
    if ($i -lt 1) { return $null }
    return @{ P = $Dado.Substring(0, $i); N = $Dado.Substring($i + 1) }
}

function Disable-ItemOculto($Botao) {
    $d = Get-DadoReg ([string]$Botao.Tag.Dado); if (-not $d) { return }
    $v = $null; try { $v = [string](Get-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop).($d.N) } catch {}
    if (-not $v) { Show-Toast 'Esse item já não está mais lá.'; $Botao.IsEnabled = $false; return }
    if (-not (Confirmar ("O Windows vai parar de abrir isto ao ligar:`n`n" + $v + "`n`nO arquivo não é apagado. Se for algo seu, dá para voltar em Restauração.") 'Desativar o item escondido?' 'Desativar')) { return }
    try {
        Remove-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop
        [void](Add-Diario 'Raio-X' ('Item escondido na chave ' + $d.N) 'Desativado' $v '(removido)' 'ok' @{ Tipo = 'reg'; P = $d.P; N = $d.N; T = 'String'; V = $v; Existia = $true } 'Vale depois de reiniciar o PC.')
        Write-Log 'INFO' ('Raio-X: item escondido desativado em ' + $d.P + '\' + $d.N + ' = ' + $v)
        $Botao.IsEnabled = $false; $Botao.Content = 'Desativado'
        Show-Toast 'Desativado. Reinicie o PC para valer.' 'sucesso'
    } catch { Avisar ('Não deu para desativar: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

function Repair-Winlogon($Botao) {
    $d = Get-DadoReg ([string]$Botao.Tag.Dado); if (-not $d) { return }
    $v = $null; try { $v = [string](Get-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop).($d.N) } catch {}
    # O normal: Shell = explorer.exe e Userinit = userinit.exe na máquina; Shell na conta do usuário não deve existir
    $conta = $d.P -like 'HKCU:*'
    $padrao = $(if ($d.N -eq 'Userinit') { 'C:\Windows\system32\userinit.exe,' } else { 'explorer.exe' })
    $msg = "Agora está assim:`n" + $v + "`n`nVai ficar " + $(if ($conta) { 'sem nada extra (o Windows usa o Explorer normal).' } else { 'no padrão do Windows: ' + $padrao }) + "`n`nDá para voltar em Restauração. Vale depois de reiniciar o PC."
    if (-not (Confirmar $msg 'Voltar a entrada do Windows ao normal?' 'Voltar ao normal')) { return }
    try {
        if ($conta) { Remove-ItemProperty -LiteralPath $d.P -Name $d.N -ErrorAction Stop }
        else { Set-ItemProperty -LiteralPath $d.P -Name $d.N -Value $padrao -Type String -ErrorAction Stop }
        [void](Add-Diario 'Raio-X' ('Entrada do Windows (' + $d.N + ')') 'Voltou ao normal' $v $(if ($conta) { '(removido)' } else { $padrao }) 'ok' @{ Tipo = 'reg'; P = $d.P; N = $d.N; T = 'String'; V = $v; Existia = $true } 'Vale depois de reiniciar o PC.')
        Write-Log 'INFO' ('Raio-X: Winlogon ' + $d.N + ' corrigido (era: ' + $v + ')')
        $Botao.IsEnabled = $false; $Botao.Content = 'Corrigido'
        Show-Toast 'Corrigido. Reinicie o PC para valer.' 'sucesso'
    } catch { Avisar ('Não deu para corrigir: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

# ---------- Relatório para o suporte ----------
$script:WorkRelatorio = {
    param($a)
    $L = New-Object System.Collections.ArrayList
    function T([string]$x) { [void]$L.Add($x) }
    $desde = (Get-Date).AddDays(-14)
    T ('RELATÓRIO DO CLOUD BOOST  ·  ' + (Get-Date).ToString('dd/MM/yyyy HH:mm'))
    T ('Versão do app: ' + $a.Versao)
    try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop; T ('Windows: ' + $os.Caption + ' (build ' + $os.BuildNumber + ')  ·  ligado desde ' + $os.LastBootUpTime.ToString('dd/MM HH:mm')) } catch {}
    try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop; T ('PC: ' + $cs.Manufacturer + ' ' + $cs.Model + '  ·  ' + [math]::Round($cs.TotalPhysicalMemory / 1GB) + ' GB de RAM') } catch {}
    T ''
    T '== ACHADOS DO ÚLTIMO RAIO-X =='
    if ($a.Itens.Count) { foreach ($i in $a.Itens) { T ('[' + $i.Nivel + '] ' + $i.Titulo); T ('    ' + $i.Texto) } } else { T '(o Raio-X ainda não rodou nesta abertura)' }
    T ''
    T '== EXPLORER: TRAVAMENTOS (14 dias) =='
    try {
        $ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = $desde } -MaxEvents 400 -ErrorAction Stop | Where-Object { [string]$_.Properties[0].Value -eq 'explorer.exe' } | Select-Object -First 15)
        if ($ev.Count) { foreach ($e in $ev) { T ($e.TimeCreated.ToString('dd/MM HH:mm') + '  evento ' + $e.Id + '  parte: ' + [string]$e.Properties[3].Value + '  código: ' + [string]$e.Properties[6].Value) } } else { T 'Nenhum.' }
    } catch { T 'Nenhum.' }
    T ''
    T '== JANELAS DE ERRO DO WINDOWS (14 dias) =='
    try { foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Application Popup'; Id = 26; StartTime = $desde } -MaxEvents 10 -ErrorAction Stop)) { T ($e.TimeCreated.ToString('dd/MM HH:mm') + '  ' + ([string]$e.Message -replace '\s+', ' ')) } } catch { T 'Nenhuma.' }
    T ''
    T '== SERVIÇOS COM FALHA (14 dias) =='
    try {
        $sc = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7000, 7009, 7023, 7031, 7034; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop)
        foreach ($g in @($sc | ForEach-Object { [string]$_.Properties[0].Value } | Group-Object | Sort-Object Count -Descending | Select-Object -First 10)) { T ($g.Name + ': ' + $g.Count + 'x') }
        if (-not $sc.Count) { T 'Nenhum.' }
    } catch { T 'Nenhum.' }
    T ''
    T '== O QUE ABRE COM O WINDOWS =='
    foreach ($ch in @('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows')) {
        foreach ($n in @('Load', 'Run')) { try { $v = [string](Get-ItemProperty -LiteralPath $ch -Name $n -ErrorAction Stop).$n; if ($v.Trim()) { T ('!! ' + $ch + ' \ ' + $n + ' = ' + $v) } } catch {} }
    }
    try { $w = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -ErrorAction Stop; T ('Winlogon Shell = ' + $w.Shell); T ('Winlogon Userinit = ' + $w.Userinit) } catch {}
    foreach ($rk in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        try { $it = Get-ItemProperty -LiteralPath $rk -ErrorAction Stop; foreach ($pp in $it.PSObject.Properties) { if ($pp.Name -notlike 'PS*') { T ($pp.Name + ' = ' + [string]$pp.Value) } } } catch {}
    }
    T ''
    T '== REGISTRO DO APP (últimas linhas) =='
    foreach ($arq in @('misa.log', 'erro.log')) {
        $c = Join-Path $a.Dir $arq
        if (Test-Path $c) { T ('--- ' + $arq); foreach ($ln in @(Get-Content -LiteralPath $c -Tail 60 -Encoding UTF8 -ErrorAction SilentlyContinue)) { T $ln } }
    }
    $desk = [Environment]::GetFolderPath('Desktop')
    $nome = 'Relatorio Cloud Boost ' + (Get-Date).ToString('dd-MM-yyyy HH-mm') + '.txt'
    $caminho = Join-Path $desk $nome
    try { [IO.File]::WriteAllLines($caminho, [string[]]$L.ToArray(), (New-Object Text.UTF8Encoding $true)); return @{ Ok = $true; Caminho = $caminho } }
    catch { return @{ Ok = $false; Erro = $_.Exception.Message } }
}

function New-RelatorioDiagnostico {
    $o = $script:UI
    if ($script:RelRodando) { return }
    $script:RelRodando = $true; $o.BtnRxRelatorio.IsEnabled = $false
    Set-Status 'Montando o relatório (uns 10 segundos)...'
    $itens = @(); if ($script:UltimoRaioX) { $itens = @($script:UltimoRaioX.Itens | ForEach-Object { @{ Nivel = [string]$_.Nivel; Titulo = [string]$_.Titulo; Texto = [string]$_.Texto } }) }
    Start-Async -Work $script:WorkRelatorio -Arg @{ Versao = ($script:VersaoNome + ' (' + $script:Versao + ')'); Itens = $itens; Dir = $script:DataDir } -Done {
        param($r)
        $script:RelRodando = $false; $script:UI.BtnRxRelatorio.IsEnabled = $true
        if ($r -and $r.Ok) {
            Set-Status ('Relatório salvo na Área de Trabalho: ' + (Split-Path $r.Caminho -Leaf))
            Show-Toast 'Relatório salvo na Área de Trabalho. Mande esse arquivo para o suporte.' 'sucesso'
            try { Start-Process 'explorer.exe' ('/select,"' + $r.Caminho + '"') } catch {}
            Write-Log 'INFO' ('Relatório de diagnóstico gerado: ' + $r.Caminho)
        } else { Avisar ('Não consegui salvar o relatório: ' + $(if ($r) { $r.Erro } else { 'parou no meio' })) 'Não deu certo' 'aviso' }
    }
}

# ---------- PowerShell de administrador ----------
function Open-PowerShellAdmin {
    $msg = "O PowerShell vai abrir com os mesmos poderes de administrador do Cloud Boost.`n`nUse só para comandos que você entende ou que o suporte pediu. Um comando errado pode mexer em qualquer parte do Windows."
    if (-not (Confirmar $msg 'Abrir o PowerShell de administrador?' 'Abrir')) { return }
    try {
        Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList '-NoExit', '-NoLogo' -WorkingDirectory $env:USERPROFILE
        Write-Log 'INFO' 'PowerShell de administrador aberto pelo Raio-X'
    } catch { Avisar ('Não consegui abrir: ' + $_.Exception.Message) 'Não deu certo' 'aviso' }
}

$script:UI.BtnRxRelatorio.Add_Click({ New-RelatorioDiagnostico })
$script:UI.BtnRxPowerShell.Add_Click({ Open-PowerShellAdmin })
