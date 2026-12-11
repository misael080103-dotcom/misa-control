# ================================================================
#  PERGUNTE À CLOUD IA (conversa de verdade)
#  Usa a API do Claude (Anthropic). Antes de cada conversa, monta um
#  "retrato" técnico do PC (o mesmo do Relatório do PC + o último Raio-X)
#  e manda junto, para a resposta falar do computador da pessoa.
#  A chave fica protegida pelo Windows (DPAPI), só nesta conta.
# ================================================================
$script:IaHist = New-Object System.Collections.ArrayList
$script:IaContexto = ''
$script:IaModelo = 'claude-sonnet-5-5'

function Get-ChaveIA {
    $c = Get-Config 'ia_chave' ''
    if (-not $c) { return '' }
    try {
        $ss = ConvertTo-SecureString $c -ErrorAction Stop
        $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($ss)
        try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
    } catch { return '' }
}
function Set-ChaveIA([string]$Chave) {
    if (-not $Chave) { Set-Config 'ia_chave' ''; return }
    $ss = ConvertTo-SecureString $Chave -AsPlainText -Force
    Set-Config 'ia_chave' (ConvertFrom-SecureString $ss)
}

$script:IaSistema = @'
Você é a Cloud IA, a assistente do Cloud Boost, um otimizador do Windows brasileiro.
Fale português do Brasil, de um jeito simples e direto, como um amigo que entende muito de computador.
Você recebe abaixo um retrato técnico do PC da pessoa (peças, Windows, temperatura, o que está ligado, último Raio-X e erros). Use esses dados de verdade nas respostas: cite o modelo, a quantidade de RAM, a placa de vídeo, o que o Raio-X achou. Nunca invente peças ou números que não estão no retrato; se faltar um dado, diga que não sabe.
Regras:
- Seja honesta. Se uma peça não dá para trocar (processador e vídeo soldados em notebook), diga. Se um jogo não vai rodar bem, diga e explique o motivo.
- Para upgrades, diga o que trocar primeiro, por quê, e uma faixa de preço aproximada no Brasil, avisando que preço muda.
- Quando o Cloud Boost resolver a questão, indique a tela exata: Raio-X do PC, Otimizações, Inicialização, Limpeza, Manutenção, Drivers, Jogos, Monitor em tempo real, Prioridade de programas, Meu PC.
- Nada perigoso: não sugira desligar o antivírus sem colocar outro, nem mexer na BIOS sem explicar o risco, nem baixar programa de site duvidoso.
- Respostas curtas: no máximo uns 8 parágrafos curtos ou uma lista. Sem tabelas. Pode usar listas com hífen.
'@

$script:WorkIaContexto = {
    param($a)
    # Reaproveita o relatório completo, sem enviar para lugar nenhum
    $sb = [scriptblock]::Create($a.WorkRel)
    $r = & $sb $a.Rel
    return $r.Texto
}

$script:WorkIaPergunta = {
    param($a)
    $r = @{ Texto = ''; Erro = $null }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $corpo = @{
            model      = $a.Modelo
            max_tokens = 1200
            system     = $a.Sistema
            messages   = @($a.Msgs)
        } | ConvertTo-Json -Depth 6
        $req = [Net.HttpWebRequest]::Create('https://api.anthropic.com/v1/messages')
        $req.Method = 'POST'; $req.ContentType = 'application/json'; $req.Timeout = 90000
        $req.Headers.Add('x-api-key', $a.Chave)
        $req.Headers.Add('anthropic-version', '2023-06-01')
        $bytes = [Text.Encoding]::UTF8.GetBytes($corpo)
        $st = $req.GetRequestStream(); $st.Write($bytes, 0, $bytes.Length); $st.Close()
        try { $resp = $req.GetResponse() } catch [Net.WebException] {
            $resp = $_.Exception.Response
            if (-not $resp) { throw 'sem conexão com a internet' }
            $sr = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8); $txt = $sr.ReadToEnd(); $sr.Close()
            $cod = [int]$resp.StatusCode
            $msg = ''; try { $msg = ($txt | ConvertFrom-Json).error.message } catch {}
            if ($cod -eq 401) { throw 'a chave não foi aceita. Confira se copiou inteira' }
            if ($cod -eq 429) { throw 'muitas perguntas seguidas. Espere um minutinho' }
            if ($cod -eq 400 -and $msg -match 'credit') { throw 'a conta da Anthropic está sem crédito' }
            if ($cod -ge 500) { throw 'o serviço de IA está fora do ar agora. Tente daqui a pouco' }
            throw ("erro {0}: {1}" -f $cod, $msg)
        }
        $sr = New-Object IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8); $txt = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        $j = $txt | ConvertFrom-Json
        $partes = @($j.content | Where-Object { $_.type -eq 'text' } | ForEach-Object { $_.text })
        $r.Texto = ($partes -join "`n").Trim()
    } catch { $r.Erro = [string]$_.Exception.Message; if (-not $r.Erro) { $r.Erro = [string]$_ } }
    return $r
}

# ---------- Desenho da conversa ----------
function Convert-TextoIA([string]$t) {
    # Tira marcações de markdown que ficariam feias como texto
    $t = $t -replace '\*\*(.+?)\*\*', '$1' -replace '(?m)^#{1,6}\s*', '' -replace '`', ''
    $t = $t -replace '(?m)^\s*[\*\-]\s+', '•  '
    return $t.Trim()
}
function Add-BalaoIA([string]$Quem, [string]$Texto) {
    $o = $script:UI
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = '14'; $b.Padding = '16,12'; $b.Margin = '0,0,0,12'; $b.MaxWidth = 720
    $tb = New-Tb $Texto 13.5 'Normal' '#ECEEF2'
    $tb.LineHeight = 21
    if ($Quem -eq 'eu') {
        $b.HorizontalAlignment = 'Right'; $b.Background = Brush '#20242B'
        $b.Child = $tb
    } else {
        $b.HorizontalAlignment = 'Left'; $b.Background = Brush '#1E1B14'; $b.BorderBrush = Brush '#4A4232'; $b.BorderThickness = '1'
        $sp = New-Object Windows.Controls.StackPanel
        $rot = New-Tb 'CLOUD IA' 10.5 'SemiBold' '#E5B256'; $rot.Margin = '0,0,0,4'
        [void]$sp.Children.Add($rot); [void]$sp.Children.Add($tb)
        $b.Child = $sp
    }
    $b.Opacity = 0
    [void]$o.IaConversa.Children.Add($b)
    $b.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Anim 0 1 260))
    $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
    return $tb
}

$script:IaSugestoesTxt = @(
    'Quais peças eu deveria trocar primeiro?',
    'Por que meu PC está lento?',
    'Que jogos rodam bem no meu PC?',
    'Como deixar o Ableton sem estalos?',
    'Meu PC está esquentando muito?'
)
function Initialize-IA {
    $o = $script:UI
    $tem = [bool](Get-ChaveIA)
    if ($tem) { $o.IaChaveCard.Visibility = 'Collapsed' } else { $o.IaChaveCard.Visibility = 'Visible' }
    if ($o.IaSugestoes.Children.Count -eq 0) {
        foreach ($s in $script:IaSugestoesTxt) {
            $b = New-Btn $s $false $s { Send-PerguntaIA ([string]$this.Tag) }
            $b.Margin = '0,0,8,8'
            [void]$o.IaSugestoes.Children.Add($b)
        }
    }
    if ($o.IaConversa.Children.Count -eq 0) {
        [void](Add-BalaoIA 'ia' 'Oi! Eu conheço o seu PC por dentro. Pergunte o que quiser: o que trocar, por que está lento, se um jogo roda, como deixar o áudio sem estalos...')
    }
    if ($tem -and -not $script:IaContexto -and -not $script:IaLendo) { Start-ContextoIA }
}
function Start-ContextoIA {
    $script:IaLendo = $true
    $script:UI.TxtIaStatus.Text = 'Lendo o seu PC...'
    $rel = @{ Versao = $script:Versao; Id = (Get-IdPc); Admin = (Test-Admin); DataDir = $script:DataDir; Blocos = (Get-BlocosRelatorio); Url = ''; Evento = '' }
    Start-Async -Work $script:WorkIaContexto -Arg @{ WorkRel = $script:WorkRelatorio.ToString(); Rel = $rel } -Done {
        param($t)
        $script:IaLendo = $false
        $script:IaContexto = [string]$t
        $script:UI.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.'
        if ($script:IaPendente -eq '§') { $script:IaPendente = $null; Invoke-EnvioIA }
    }
}
function Get-ContextoRaioX {
    $r = $script:UltimoRaioX
    if (-not $r) { return 'Raio-X: ainda não foi feito nesta sessão.' }
    $l = @('ÚLTIMO RAIO-X:')
    foreach ($it in @($r.Itens)) { $l += ('- [' + $it.Nivel + '] ' + $it.Titulo + ': ' + $it.Texto) }
    if (@($r.Itens).Count -eq 0) { $l += '- nada encontrado' }
    return ($l -join "`n")
}

function Send-PerguntaIA([string]$Texto) {
    $o = $script:UI
    $Texto = ([string]$Texto).Trim()
    if (-not $Texto -or $script:IaPensando) { return }
    $chave = Get-ChaveIA
    if (-not $chave) { $o.IaChaveCard.Visibility = 'Visible'; Show-Toast 'Cole a chave da IA para começar a conversar.' 'aviso'; return }
    $o.TxtIaPergunta.Text = ''
    [void](Add-BalaoIA 'eu' $Texto)
    [void]$script:IaHist.Add(@{ role = 'user'; content = $Texto })
    if (-not $script:IaContexto) {
        $script:IaPendente = '§'  # marcador: já está no histórico, só falta enviar
        if (-not $script:IaLendo) { Start-ContextoIA }
        $script:IaPensando = $false
        $o.TxtIaStatus.Text = 'Lendo o seu PC antes de responder...'
        return
    }
    Invoke-EnvioIA
}
function Invoke-EnvioIA {
    $o = $script:UI
    $chave = Get-ChaveIA
    $script:IaPensando = $true
    $o.BtnIaEnviar.IsEnabled = $false; $o.BtnIaEnviar.Content = 'Pensando...'
    $o.TxtIaStatus.Text = 'A Cloud IA está pensando...'
    $script:IaBalaoPensando = Add-BalaoIA 'ia' '...'
    $sis = $script:IaSistema + "`n`nRETRATO DO PC (gerado agora pelo Cloud Boost):`n" + $script:IaContexto + "`n`n" + (Get-ContextoRaioX)
    $msgs = @($script:IaHist | Select-Object -Last 14)
    while ($msgs.Count -and $msgs[0].role -ne 'user') { $msgs = @($msgs | Select-Object -Skip 1) }
    Start-Async -Work $script:WorkIaPergunta -Arg @{ Chave = $chave; Modelo = $script:IaModelo; Sistema = $sis; Msgs = $msgs } -Done {
        param($r)
        $o = $script:UI
        $script:IaPensando = $false
        $o.BtnIaEnviar.IsEnabled = $true; $o.BtnIaEnviar.Content = 'Perguntar'
        $balao = $script:IaBalaoPensando
        if (-not $r -or $r.Erro) {
            $e = 'não consegui responder'; if ($r -and $r.Erro) { $e = $r.Erro }
            $balao.Text = 'Não consegui responder agora: ' + $e + '.'
            $balao.Foreground = Brush '#F0B429'
            $o.TxtIaStatus.Text = ''
            # Tira a pergunta do histórico para não ficar sem resposta
            if ($script:IaHist.Count -and $script:IaHist[$script:IaHist.Count - 1].role -eq 'user') { $script:IaHist.RemoveAt($script:IaHist.Count - 1) }
            if ($r -and $r.Erro -match 'chave') { $o.IaChaveCard.Visibility = 'Visible' }
            return
        }
        [void]$script:IaHist.Add(@{ role = 'assistant'; content = $r.Texto })
        $balao.Text = Convert-TextoIA $r.Texto
        $o.TxtIaStatus.Text = 'As respostas usam os dados deste PC. A IA pode errar: confira antes de comprar peças.'
        $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
    }
}

$script:IaPendente = $null

$script:UI.BtnIaEnviar.Add_Click({ Send-PerguntaIA $script:UI.TxtIaPergunta.Text })
$script:UI.TxtIaPergunta.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq 'Return' -and -not ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Shift)) { $e.Handled = $true; Send-PerguntaIA $script:UI.TxtIaPergunta.Text }
})
$script:UI.TxtIaPergunta.Add_TextChanged({ if ($this.Text) { $script:UI.IaDica.Visibility = 'Collapsed' } else { $script:UI.IaDica.Visibility = 'Visible' } })
$script:UI.BtnIaLimpar.Add_Click({
    $script:IaHist.Clear(); $script:UI.IaConversa.Children.Clear()
    [void](Add-BalaoIA 'ia' 'Conversa nova. O que você quer saber do seu PC?')
})
$script:UI.BtnIaSite.Add_Click({ try { Start-Process 'https://console.anthropic.com/settings/keys' } catch {} })
$script:UI.BtnIaChave.Add_Click({
    $k = ([string]$script:UI.TxtIaChave.Password).Trim()
    if ($k -notmatch '^sk-ant-') { Avisar 'Essa não parece uma chave da Anthropic. Ela começa com "sk-ant-".' 'Chave inválida' 'aviso'; return }
    Set-ChaveIA $k
    $script:UI.TxtIaChave.Password = ''
    $script:UI.IaChaveCard.Visibility = 'Collapsed'
    Show-Toast 'Cloud IA ligada. Pode perguntar!'
    if (-not $script:IaContexto -and -not $script:IaLendo) { Start-ContextoIA }
})
