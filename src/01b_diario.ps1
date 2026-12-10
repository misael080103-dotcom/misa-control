# ================================================================
#  CENTRAL DE RESTAURAÇÃO: DIÁRIO DE ALTERAÇÕES, LOG E TRAVA DE OPERAÇÃO
#  Toda mudança no sistema vira uma linha no diário (JSON por linha):
#  o que era antes, o que ficou, quando, se deu certo e como desfazer.
#  Mudanças feitas juntas (um Boost, um perfil) recebem o mesmo "lote",
#  para desfazer o conjunto de uma vez. Não depende dos pontos de
#  restauração do Windows (eles continuam sendo criados como reforço).
# ================================================================
$script:DirRestauro = Join-Path $script:DataDir 'Restauracao'
if (-not (Test-Path $script:DirRestauro)) { [void](New-Item -ItemType Directory -Path $script:DirRestauro -Force) }
$script:ArqDiario = Join-Path $script:DirRestauro 'diario.jsonl'
$script:ArqDesfeitos = Join-Path $script:DirRestauro 'desfeitos.txt'
$script:ArqLog = Join-Path $script:DataDir 'misa.log'
$script:LoteAtual = $null

# ---------- Log com níveis (INFO, AVISO, ERRO), até ~1 MB com um arquivo anterior guardado ----------
function Write-Log([string]$Nivel, [string]$Msg) {
    try {
        if ((Test-Path $script:ArqLog) -and (Get-Item $script:ArqLog).Length -gt 1MB) {
            Move-Item -LiteralPath $script:ArqLog -Destination ($script:ArqLog + '.anterior') -Force
        }
        $l = '{0}  {1,-5}  {2}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Nivel, ($Msg -replace "`r?`n", ' | ')
        Add-Content -LiteralPath $script:ArqLog -Value $l -Encoding UTF8
    } catch {}
}

# ---------- Lotes ----------
function Start-Lote([string]$Nome) {
    $script:LoteAtual = @{ Id = (Get-Date).ToString('yyyyMMdd-HHmmss') + '-' + (Get-Random -Maximum 9999).ToString('0000'); Nome = $Nome }
    Write-Log 'INFO' ('Início: ' + $Nome)
}
function Stop-Lote {
    if ($script:LoteAtual) { Write-Log 'INFO' ('Fim: ' + $script:LoteAtual.Nome) }
    $script:LoteAtual = $null
}

# ---------- Diário ----------
# Desfazer: hashtable com Tipo e os dados para voltar. Tipos: tweak, reaplicar, reg, startup, dns, modo, resfriar.
# Sem Desfazer = não reversível pelo app (ex.: app removido, arquivo limpo).
function Add-Diario {
    param([string]$Cat, [string]$Item, [string]$Acao, $Antes = $null, $Depois = $null, [string]$Resultado = 'ok', $Desfazer = $null, [string]$Obs = '')
    $e = [ordered]@{
        id = ([guid]::NewGuid().ToString('N')).Substring(0, 10)
        data = (Get-Date).ToString('s')
        cat = $Cat; item = $Item; acao = $Acao
        antes = $Antes; depois = $Depois
        resultado = $Resultado
        lote = $(if ($script:LoteAtual) { $script:LoteAtual.Id } else { '' })
        loteNome = $(if ($script:LoteAtual) { $script:LoteAtual.Nome } else { '' })
        desfazer = $Desfazer
        obs = $Obs
        versao = $script:Versao
    }
    try { Add-Content -LiteralPath $script:ArqDiario -Value ($e | ConvertTo-Json -Compress -Depth 8) -Encoding UTF8 } catch { Write-Log 'ERRO' ('Diário: ' + $_.Exception.Message) }
    $nivel = 'INFO'; if ($Resultado -eq 'falhou') { $nivel = 'ERRO' } elseif ($Resultado -eq 'parcial') { $nivel = 'AVISO' }
    Write-Log $nivel ('{0} | {1} | {2} | {3}' -f $Cat, $Acao, $Item, $Resultado)
    return $e.id
}
function Get-Desfeitos {
    if (-not (Test-Path $script:ArqDesfeitos)) { return @{} }
    $h = @{}; foreach ($l in @(Get-Content -LiteralPath $script:ArqDesfeitos -ErrorAction SilentlyContinue)) { if ($l) { $h[$l.Trim()] = $true } }
    return $h
}
function Get-Diario([int]$Max = 400) {
    if (-not (Test-Path $script:ArqDiario)) { return @() }
    $des = Get-Desfeitos
    $l = @()
    foreach ($x in @(Get-Content -LiteralPath $script:ArqDiario -Encoding UTF8 -Tail $Max -ErrorAction SilentlyContinue)) {
        if (-not $x) { continue }
        try { $e = $x | ConvertFrom-Json; $e | Add-Member -NotePropertyName desfeito -NotePropertyValue ([bool]$des[$e.id]) -Force; $l += $e } catch {}
    }
    return $l
}

# Converte o que veio do JSON (PSCustomObject) em hashtable para os tipos de desfazer
function ConvertTo-Hash($Obj) {
    if ($null -eq $Obj) { return $null }
    if ($Obj -is [hashtable]) { return $Obj }
    $h = @{}; foreach ($pr in $Obj.PSObject.Properties) { $h[$pr.Name] = $pr.Value }
    return $h
}

# Desfaz uma linha do diário. Devolve $true se conseguiu.
function Undo-Diario($e) {
    $d = ConvertTo-Hash $e.desfazer
    if (-not $d) { return $false }
    $ok = $true
    try {
        switch ([string]$d.Tipo) {
            'tweak' {
                $t = Get-Tweak $d.Id
                if ($t -and (Test-Path (Join-Path $script:BackupDir ($t.Id + '.xml')))) { Undo-Tweak $t } else { $ok = $false }
            }
            'reaplicar' { $t = Get-Tweak $d.Id; if ($t) { Invoke-Tweak $t } else { $ok = $false } }
            'reg' {
                if ($d.Existia) {
                    $v = $d.V
                    if ($d.T -eq 'Binary' -and $v -is [string]) { $v = [Convert]::FromBase64String($v) }
                    Set-RegValue $d.P $d.N $d.T $v
                } else { Remove-RegValue $d.P $d.N }
            }
            'startup' {
                if ($d.Existia -and $d.Bytes) { Set-RegValue $d.Apr $d.Nome 'Binary' ([Convert]::FromBase64String($d.Bytes)) }
                elseif (-not $d.Existia) { Remove-RegValue $d.Apr $d.Nome }
            }
            'dns' {
                foreach ($a in @($d.Adaptadores)) {
                    $a = ConvertTo-Hash $a
                    if ($a.Auto -or -not $a.Servidores) { Set-DnsClientServerAddress -InterfaceIndex ([int]$a.Idx) -ResetServerAddresses -ErrorAction SilentlyContinue }
                    else { Set-DnsClientServerAddress -InterfaceIndex ([int]$a.Idx) -ServerAddresses @($a.Servidores) -ErrorAction SilentlyContinue }
                }
                Clear-DnsClientCache -ErrorAction SilentlyContinue
            }
            'modo' { Set-Modo ([string]$d.Modo) $true }
            'resfriar' { Set-Resfriamento ([bool]$d.Ligar) $true }
            default { $ok = $false }
        }
    } catch { $ok = $false; Write-Log 'ERRO' ('Desfazer ' + $e.item + ': ' + $_.Exception.Message) }
    if ($ok) {
        try { Add-Content -LiteralPath $script:ArqDesfeitos -Value $e.id -Encoding UTF8 } catch {}
        # Otimização, modo e resfriamento já se registram sozinhos ao mudar; os outros ganham uma linha aqui
        if ([string]$d.Tipo -notin @('tweak', 'reaplicar', 'modo', 'resfriar')) {
        [void](Add-Diario 'Restauração' $e.item ('Desfeito: ' + $e.acao) $e.depois $e.antes 'ok' $null ('Desfez a alteração de ' + ([datetime]$e.data).ToString('dd/MM HH:mm')))
        }
    }
    return $ok
}

# ---------- Trava: uma operação grande por vez (Boost, perfil, desfazer tudo, desfazer conjunto) ----------
$script:OperacaoAtual = $null
$script:OperacaoDesde = [datetime]::MinValue
function Enter-Operacao([string]$Nome) {
    # Trava esquecida por um erro no meio não pode bloquear o app para sempre
    if ($script:OperacaoAtual -and ((Get-Date) - $script:OperacaoDesde).TotalMinutes -gt 4) {
        Write-Log 'AVISO' ('Trava de "' + $script:OperacaoAtual + '" liberada por tempo')
        $script:OperacaoAtual = $null
    }
    if ($script:OperacaoAtual) {
        try { Show-Toast ('Espere terminar: ' + $script:OperacaoAtual + '.') 'aviso' } catch {}
        Write-Log 'AVISO' ('Bloqueado "' + $Nome + '" porque "' + $script:OperacaoAtual + '" está rodando')
        return $false
    }
    $script:OperacaoAtual = $Nome
    $script:OperacaoDesde = Get-Date
    Start-Lote $Nome
    return $true
}
function Exit-Operacao { $script:OperacaoAtual = $null; Stop-Lote }

# ---------- Estado original guardado antes da primeira mudança ----------
function Save-PlanoOriginal {
    if (Get-Config 'plano_original' '') { return }
    try {
        $m = [regex]::Match((powercfg /getactivescheme | Out-String), '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
        if ($m.Success) { Set-Config 'plano_original' $m.Value.ToLower(); Write-Log 'INFO' ('Plano de energia original guardado: ' + $m.Value) }
    } catch {}
}
