# ================================================================
#  ATUALIZAÇÃO AUTOMÁTICA
#  O app lê um arquivo pequeno na internet (o "canal") que diz a versão
#  mais nova, o link do MisaControl.ps1 e o código de conferência (SHA-256):
#    { "versao": "3.7", "url": "https://.../MisaControl.ps1",
#      "sha256": "ABC...", "notas": "O que mudou" }
#  O endereço do canal fica no arquivo canal.txt, na pasta do app.
#  Baixa sozinho, confere, troca o arquivo e reinicia (na bandeja, sem perguntar).
# ================================================================
$script:ArqCanal = Join-Path $script:AppDir 'canal.txt'
function Get-CanalAtualizacao {
    try {
        if (Test-Path -LiteralPath $script:ArqCanal) {
            $u = ([string](Get-Content -LiteralPath $script:ArqCanal -TotalCount 1)).Trim()
            if ($u -match '^https://') { return $u }
        }
    } catch {}
    return $null
}

$script:WorkAtualizar = {
    param($a)
    $r = @{ Nova = $null; Notas = ''; Aplicada = $false; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = [Text.Encoding]::UTF8
        $wc.Headers.Add('User-Agent', 'MisaControl/' + $a.Versao)
        $m = $wc.DownloadString($a.Canal + '?t=' + [DateTime]::UtcNow.Ticks) | ConvertFrom-Json
        $r.Relatorio = [string]$m.relatorio
        # O canal pode mandar o app mudar de canal (ex.: fim dos testes, volta para o oficial).
        # Só aceita endereços do repositório do Misa.
        if ($m.canal -and [string]$m.canal -match '^https://raw\.githubusercontent\.com/misael080103-dotcom/misa-control/' -and [string]$m.canal -ne $a.Canal) { $r.NovoCanal = [string]$m.canal }
        $nova = [string]$m.versao
        if (-not $nova -or ([version]$nova -le [version]$a.Versao)) { return $r }
        $r.Nova = $nova; $r.Notas = [string]$m.notas
        # Baixa para um arquivo temporário e confere antes de trocar
        $tmp = Join-Path $env:TEMP ('MisaControl_' + $nova + '.ps1')
        $wc.DownloadFile([string]$m.url, $tmp)
        $hash = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
        if ($m.sha256 -and $hash -ne ([string]$m.sha256).ToUpper()) { throw 'o arquivo baixado não confere (SHA-256 diferente)' }
        $txt = [IO.File]::ReadAllText($tmp)
        if ($txt -notmatch ("\`$script:Versao = '" + [regex]::Escape($nova) + "'")) { throw 'o arquivo baixado não é o Cloud Boost ' + $nova }
        # Guarda a versão atual (dá para voltar) e troca
        Copy-Item -LiteralPath $a.Alvo -Destination ($a.Alvo + '.anterior') -Force
        Copy-Item -LiteralPath $tmp -Destination $a.Alvo -Force
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        $r.Aplicada = $true
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

function Update-TextoAtualizacao([string]$Extra = '') {
    $o = $script:UI
    $o.TxtAtuTitulo.Text = "Cloud Boost $($script:Versao)"
    $canal = Get-CanalAtualizacao
    if (-not $canal) {
        $o.TxtAtuInfo.Text = 'A atualização automática chega na próxima versão. Até lá, as versões novas vêm pelo instalador.'
        $o.BtnAtualizar.IsEnabled = $false
        return
    }
    $o.BtnAtualizar.IsEnabled = $true
    $ult = Get-Config 'atu_verificado' ''
    $t = 'Atualização automática ligada: confere de hora em hora, instala sozinha e avisa no Painel.'
    if ($ult) { $t += " Última verificação: $ult." }
    if ($Extra) { $t = $Extra }
    $o.TxtAtuInfo.Text = $t
}

function Start-VerificarAtualizacao([bool]$Manual = $false) {
    $canal = Get-CanalAtualizacao
    if (-not $canal -or $script:AtuRodando) { return }
    $script:AtuRodando = $true; $script:AtuManual = $Manual
    if ($Manual) { $script:UI.BtnAtualizar.IsEnabled = $false; Update-TextoAtualizacao 'Procurando atualização...' }
    Start-Async -Work $script:WorkAtualizar -Arg @{ Canal = $canal; Versao = $script:Versao; Alvo = (Join-Path $script:AppDir 'MisaControl.ps1') } -Done {
        param($r)
        $script:AtuRodando = $false
        if ($r -and $r.Relatorio -match '^https://script\.google\.com/') { Set-Config 'url_relatorio' $r.Relatorio; Update-RelAuto }
        if ($r -and $r.NovoCanal) {
            try { Set-Content -LiteralPath $script:ArqCanal -Value $r.NovoCanal -Encoding ASCII; Write-Log 'INFO' ('Canal de atualização trocado para ' + $r.NovoCanal) } catch { Write-ErroLog ('Trocar canal: ' + $_.Exception.Message) }
        }
        Set-Config 'atu_verificado' (Get-Date).ToString('dd/MM/yyyy HH:mm')
        $script:UI.BtnAtualizar.IsEnabled = $true
        if (-not $r -or $r.Erro) {
            $msg = 'Não consegui verificar agora (sem internet?).'
            if ($r -and $r.Erro) { Write-ErroLog ('Atualização: ' + $r.Erro); if ($r.Nova) { $msg = "Achei a versão $($r.Nova), mas $($r.Erro). Nada foi trocado." } }
            Update-TextoAtualizacao $msg
            if ($script:AtuManual) { Show-Toast $msg 'aviso' }
            return
        }
        if (-not $r.Nova) {
            Update-TextoAtualizacao
            if ($script:AtuManual) { Show-Toast "Você já está na versão mais nova ($($script:Versao))." }
            return
        }
        Write-Historico 'Atualização instalada' ("{0} -> {1}" -f $script:Versao, $r.Nova)
        Write-Log 'INFO' ('Atualização baixada e conferida: ' + $script:Versao + ' -> ' + $r.Nova)
        Update-TextoAtualizacao "Versão $($r.Nova) instalada. Ela começa a valer quando o Cloud Boost reiniciar."
        # Depois de reiniciar, o Painel mostra o que mudou
        Set-Config 'atu_feita' ($r.Nova + '|' + ([string]$r.Notas -replace '[\r\n|]+', ' '))
        $script:AtuPendente = $r.Nova
        # Escondido na bandeja: reinicia sozinho. Em uso: aviso no Painel com contagem
        if (-not $script:W.IsVisible) { Restart-App $true; return }
        Show-AtuPronta $r.Nova $r.Notas
    }
}
$script:UI.BtnAtualizar.Add_Click({ Start-VerificarAtualizacao $true })

# Confere 40 segundos depois de abrir e depois de hora em hora (o arquivo do canal é minúsculo)
$script:TimerAtualizar = New-Object Windows.Threading.DispatcherTimer
$script:TimerAtualizar.Interval = [TimeSpan]::FromSeconds(40)
$script:TimerAtualizar.Add_Tick({
    $this.Interval = [TimeSpan]::FromHours(1)
    if (-not $script:AtuPendente) { Start-VerificarAtualizacao $false }
})

# ---------- Aviso no Painel ----------
function Show-CartaoAtu([string]$Rotulo, [string]$Titulo, [string]$Texto, [bool]$Botoes) {
    $o = $script:UI
    $o.AtuRotulo.Text = $Rotulo; $o.AtuTitulo.Text = $Titulo; $o.AtuTexto.Text = $Texto
    $v = $(if ($Botoes) { 'Visible' } else { 'Collapsed' })
    $o.BtnAtuAgora.Visibility = $v; $o.BtnAtuDepois.Content = $(if ($Botoes) { 'Depois' } else { 'Ok' }); $o.BtnAtuDepois.Visibility = 'Visible'
    if ($o.AtuCard.Visibility -ne 'Visible') {
        $o.AtuCard.Opacity = 0; $o.AtuCard.Visibility = 'Visible'
        $o.AtuCard.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 350))
    }
}
function Show-AtuPronta([string]$Nova, [string]$Notas) {
    $script:AtuContagem = 15
    $txt = 'Baixada e conferida. O Cloud Boost reinicia sozinho em 15 segundos para usar a versão nova.'
    if ($Notas) { $txt += ' O que mudou: ' + $Notas }
    Show-CartaoAtu 'ATUALIZAÇÃO PRONTA' ("Cloud Boost $Nova") $txt $true
    Show-Toast ("Atualização $Nova pronta. Reiniciando em 15 segundos.") 'info'
    $script:TimerAtuContagem.Start()
}
$script:TimerAtuContagem = New-Object Windows.Threading.DispatcherTimer
$script:TimerAtuContagem.Interval = [TimeSpan]::FromSeconds(1)
$script:TimerAtuContagem.Add_Tick({
    # Não reinicia no meio de um jogo nem de uma tarefa (Boost, limpeza, benchmark...)
    if ($script:JogoAtivo -or $script:OperacaoAtual) {
        $script:UI.AtuTexto.Text = 'Pronta. Espera você terminar o que está fazendo para reiniciar.'
        return
    }
    $script:AtuContagem--
    if ($script:AtuContagem -le 0) { $this.Stop(); Restart-App (-not $script:W.IsVisible); return }
    $t = $script:UI.AtuTexto.Text -replace 'em \d+ segundos', ('em ' + $script:AtuContagem + ' segundos')
    $script:UI.AtuTexto.Text = $t
})
$script:UI.BtnAtuAgora.Add_Click({ $script:TimerAtuContagem.Stop(); Restart-App $false })
$script:UI.BtnAtuDepois.Add_Click({
    $script:TimerAtuContagem.Stop()
    $script:UI.AtuCard.Visibility = 'Collapsed'
    if ($script:AtuPendente) { Show-Toast 'Tudo bem. A versão nova entra quando você fechar a janela ou abrir o Cloud Boost de novo.' 'info' }
})
# "Depois": reinicia escondido assim que a janela for para a bandeja
$script:W.Add_IsVisibleChanged({
    if (-not $this.IsVisible -and $script:AtuPendente -and -not $script:Reiniciando -and -not $script:JogoAtivo) { $script:TimerAtuContagem.Stop(); Restart-App $true }
})
# Logo depois de atualizar: mostra o que mudou
$feita = Get-Config 'atu_feita' ''
if ($feita) {
    Set-Config 'atu_feita' ''
    $pp = $feita.Split('|', 2)
    if ($pp[0] -eq $script:Versao) {
        $nt = ''; if ($pp.Count -gt 1) { $nt = $pp[1].Trim() }
        Show-CartaoAtu 'ATUALIZADO' ("Agora você está no Cloud Boost $($script:Versao)") $(if ($nt) { 'O que mudou: ' + $nt } else { 'Tudo pronto.' }) $false
        Write-Log 'INFO' ('Atualizado para ' + $script:Versao)
    }
}
if (Get-CanalAtualizacao) { $script:TimerAtualizar.Start() }
