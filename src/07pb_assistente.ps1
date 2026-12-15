# ================================================================
#  ASSISTENTE CLOUD (nativo, sem internet e sem custo)
#  Responde com os dados reais deste PC: peças, último Raio-X, temperatura,
#  disco, testes de internet e o que está ligado. Cada resposta traz botões
#  que levam para a página certa ou abrem a busca da peça compatível.
#  Substitui a conversa pela API paga (07p_iachat), que fica desligada.
# ================================================================
$script:IaSugestoesTxt = @('O que eu deveria trocar primeiro?', 'Por que meu PC está lento?', 'Como tirar o input lag nos jogos?', 'Como deixar o Ableton sem estalos?', 'Meu PC está esquentando?', 'Minha internet está boa?')

function Open-Pagina([string]$Nav) { try { $script:UI[$Nav].IsChecked = $true } catch {} }
function Open-Busca([string]$Texto) { try { Start-Process ('https://www.google.com/search?q=' + [Uri]::EscapeDataString($Texto)) } catch {} }

function Get-RespostaAssistente([string]$Pergunta) {
    $q = ' ' + (Get-SemAcento $Pergunta) + ' '
    $pc = $null; if ($script:UltimoPC) { $pc = $script:UltimoPC.Assist }
    $r = @{ Texto = ''; Acoes = @() }
    $tem = { param($lista) foreach ($p in $lista) { if ($q -match $p) { return $true } }; return $false }

    if (& $tem @('troc', 'upgrade', 'comprar', 'compra', 'peca', '\bram\b', 'memoria', '\bssd\b', 'melhorar o pc', 'melhorar meu')) {
        if (-not $pc) { $r.Texto = 'Ainda estou lendo as peças do seu PC. Pergunte de novo em alguns segundos.'; return $r }
        $l = @('Pelo que eu li do seu ' + $pc.Modelo + ':')
        foreach ($u in @($script:UltimoPC.Upgrade)) {
            $sinal = switch ($u.S) { 'sim' { 'Dá' } 'talvez' { 'Talvez' } default { 'Não dá' } }
            $l += ('•  ' + $u.T + ' (' + $sinal + '): ' + $u.D)
        }
        $prio = ''
        if ($pc.RamGB -lt 16) { $prio = 'O que mais faz diferença para você é a memória: com ' + $pc.RamGB + ' GB, o Windows já usa boa parte. 16 GB é o mínimo confortável hoje.' }
        elseif ($pc.DiscoInfo -notmatch 'SSD') { $prio = 'O que mais faz diferença é trocar o HD por um SSD: o PC liga e abre programas várias vezes mais rápido.' }
        else { $prio = 'Com ' + $pc.RamGB + ' GB e SSD, o seu PC já está bem servido. Upgrade só vale se faltar espaço ou se você usar projetos muito pesados.' }
        $l += ''; $l += $prio
        $r.Texto = $l -join "`n"
        if ($pc.RamTipo) {
            $busca = 'memória ' + $pc.RamTipo + ' ' + $pc.RamFormato + ' ' + $pc.RamMhz + 'MHz 16GB'
            $r.Acoes += @{ T = 'Buscar memória compatível'; A = [scriptblock]::Create("Open-Busca '$busca'") }
        }
        if ($pc.DiscoInfo -match 'NVMe') { $r.Acoes += @{ T = 'Buscar SSD NVMe compatível'; A = { Open-Busca 'SSD NVMe M.2 2280 1TB' } } }
        $r.Acoes += @{ T = 'Ver as peças do PC'; A = { Open-Pagina 'NavPC' } }
        return $r
    }
    if (& $tem @('organiz', 'bagunc', 'area de trabalho', 'desktop', 'pasta downloads', 'plugin')) {
        $r.Texto = 'Para arrumar a Área de Trabalho, a pasta Downloads ou qualquer pasta, use o plugin Organizador: ele mostra para onde vai cada item antes de mover, não apaga nada e desfaz com um clique.'
        $r.Acoes += @{ T = 'Abrir os Plugins'; A = { Open-Pagina 'NavPlugins' } }
        return $r
    }
    if (& $tem @('.dll', ' dll', 'falta arquivo', 'faltando arquivo', 'arquivo faltando', 'visual c', 'directx', 'vcruntime', 'msvcp')) {
        $r.Texto = 'Quando um jogo ou programa diz que falta um arquivo .dll, quase sempre é um pacote da Microsoft (Visual C++, DirectX ou .NET). No Reparo do Windows você digita o nome do arquivo e o Cloud Boost instala o pacote certo, direto da Microsoft. Não baixe DLL avulsa de site: é um jeito comum de pegar vírus.'
        $r.Acoes += @{ T = 'Abrir o Reparo do Windows'; A = { Open-Pagina 'NavReparo' } }
        return $r
    }
    if (& $tem @('lento', 'lerdo', 'travand', 'trava', 'devagar', 'demora', 'pesado')) {
        $rx = $script:UltimoRaioX
        if ($rx -and @($rx.Itens).Count) {
            $l = @('O último Raio-X achou isto, do mais grave para o menos grave:')
            foreach ($it in @($rx.Itens | Select-Object -First 4)) { $l += ('•  ' + $it.Titulo + ': ' + $it.Texto) }
            $l += ''; $l += 'Os itens com botão no Raio-X dá para corrigir com um clique.'
            $r.Texto = $l -join "`n"
        } elseif ($rx) { $r.Texto = 'O último Raio-X não achou nada deixando o PC lento. Se a lentidão é num programa específico, me diga qual.' }
        else { $r.Texto = 'Para eu saber de verdade, preciso medir: o Raio-X olha o PC por uns 30 segundos, com os seus programas abertos, e mostra o que está pesando.' }
        $r.Acoes += @{ T = 'Abrir o Raio-X'; A = { Open-Pagina 'NavRaioX' } }
        $r.Acoes += @{ T = 'Ver as otimizações'; A = { Open-Pagina 'NavTweaks' } }
        return $r
    }
    if (& $tem @('input', '\blag\b', 'jogo', 'jogar', '\bfps\b', 'game', 'gamer', 'atraso')) {
        $l = @('Para jogar com menos atraso:')
        $l += '•  Use o modo Gamer: deixa o jogo em primeiro plano e segura o que roda por trás.'
        $l += '•  Em Otimizações, o filtro "Gamer e input lag" junta os ajustes de mouse, teclado e prioridade. Ligue os que eu recomendo.'
        $l += '•  Na tela: taxa de atualização no máximo e V-Sync desligado no jogo fazem mais diferença que qualquer ajuste do Windows.'
        $l += '•  Na internet: cabo em vez de Wi-Fi. O teste de perda de pacotes em Rede e ping mostra se a sua conexão aguenta.'
        if ($pc -and $pc.Gpu -match 'Intel|UHD|Iris|Radeon\(TM\) Graphics|Vega') { $l += ''; $l += ('Sobre o seu vídeo: ' + $pc.Gpu + ' é integrado. Jogos leves e competitivos rodam bem em configurações baixas e médias; lançamentos pesados vão sofrer.') }
        $r.Texto = $l -join "`n"
        $r.Acoes += @{ T = 'Ajustes de input lag'; A = { Open-Pagina 'NavTweaks'; $script:UI.TwFiltroGamer.IsChecked = $true; Update-FiltroTweaks } }
        $r.Acoes += @{ T = 'Ir para Jogos'; A = { Open-Pagina 'NavJogos' } }
        return $r
    }
    if (& $tem @('ableton', 'kontakt', 'audio', 'estalo', 'musica', 'daw', 'latencia de audio', 'som')) {
        $l = @('Para áudio sem estalos (Ableton, Kontakt):')
        $l += '•  Use o modo Desempenho na tomada: o processador não fica baixando a velocidade no meio da música.'
        $l += '•  Ligue "Windows Update não troca drivers": ele não troca o driver da sua interface de áudio sozinho.'
        $l += '•  No Ableton, use o driver ASIO da interface e buffer de 128 a 256 amostras para tocar ao vivo.'
        $l += '•  Desligue o Wi-Fi e o Bluetooth durante a gravação, se der: são os que mais causam picos de latência em notebook.'
        $r.Texto = $l -join "`n"
        $r.Acoes += @{ T = 'Ligar o modo Desempenho'; A = { Set-Modo 'desempenho' } }
        $r.Acoes += @{ T = 'Ver as otimizações'; A = { Open-Pagina 'NavTweaks' } }
        return $r
    }
    if (& $tem @('esquent', 'quente', 'temperatura', 'calor', 'ventoinha', 'cooler')) {
        $t = $script:Sync.Temp
        if ($t) {
            $nivel = 'normal'; if ($t -ge 90) { $nivel = 'alta demais: o processador já começa a se segurar para não esquentar' } elseif ($t -ge 75) { $nivel = 'alta, mas dentro do que um notebook aguenta sob carga' }
            $r.Texto = ('Agora o processador está a ' + $t + ' °C, o que é ' + $nivel + '.' + "`n`n" + '•  Use o notebook numa superfície dura (cama e almofada tampam a entrada de ar).' + "`n" + '•  O modo Economia segura o processador e baixa a temperatura.' + "`n" + '•  Se passar de 90 °C com frequência, vale uma limpeza interna e troca da pasta térmica.')
        } else { $r.Texto = 'Este PC não informa a temperatura ao Windows, então não consigo medir daqui. Se a ventoinha vive no máximo, use o modo Economia e evite usar o notebook sobre a cama.' }
        $r.Acoes += @{ T = 'Abrir o Monitor'; A = { Open-Pagina 'NavMonitor' } }
        return $r
    }
    if (& $tem @('internet', '\bping\b', 'wi-fi', 'wifi', '\brede\b', 'conexao', 'velocidade da net', '\bnet\b')) {
        $r.Texto = 'Para saber se a sua internet está boa, dois testes: o Teste de velocidade mede download, upload e ping; o teste de Perda de pacotes, em Rede e ping, mede se a conexão aguenta um jogo online sem travar e mostra onde está o problema (seu roteador, o provedor ou mais longe).'
        $r.Acoes += @{ T = 'Teste de velocidade'; A = { Open-Pagina 'NavVelocidade' } }
        $r.Acoes += @{ T = 'Perda de pacotes'; A = { Open-Pagina 'NavRede' } }
        return $r
    }
    if (& $tem @('espaco', 'disco cheio', 'limpar', 'limpeza', 'armazenamento', 'lixo')) {
        $txt = ''
        try { $c = Get-PSDrive C -ErrorAction Stop; $txt = ('O disco C: tem {0:N0} GB livres de {1:N0} GB. ' -f ($c.Free / 1GB), (($c.Used + $c.Free) / 1GB)) } catch {}
        $r.Texto = $txt + 'A Limpeza mostra quanto cada item ocupa antes de apagar e pula o que está em uso. Para arquivos grandes seus (vídeos, projetos), o melhor é mover para um HD externo ou para a nuvem.'
        $r.Acoes += @{ T = 'Abrir a Limpeza'; A = { Open-Pagina 'NavLimpeza' } }
        return $r
    }
    if (& $tem @('bateria', 'carga', 'tomada')) {
        $r.Texto = 'Para a bateria render mais: modo Economia (segura o processador e baixa um pouco o brilho), menos programas abrindo com o Windows e o Wi-Fi e o Bluetooth desligados quando não estiver usando.'
        $r.Acoes += @{ T = 'Ver a inicialização'; A = { Open-Pagina 'NavStartup' } }
        return $r
    }
    if (& $tem @('driver')) {
        $r.Texto = 'A página Drivers confere os drivers principais, mostra se algum dispositivo está com problema e instala as atualizações oficiais pelo Windows Update, com ponto de restauração antes.'
        $r.Acoes += @{ T = 'Abrir Drivers'; A = { Open-Pagina 'NavDrivers' } }
        return $r
    }
    if (& $tem @('update', 'atualizac', 'atualizar o windows')) {
        $r.Texto = 'Em Otimizações > Sistema e atualizações você escolhe: Windows Update sem reiniciar sozinho, sem trocar drivers, ou com as atualizações automáticas desligadas (aí elas só entram quando você mandar, e eu aviso depois de 30 dias).'
        $r.Acoes += @{ T = 'Abrir as otimizações'; A = { Open-Pagina 'NavTweaks'; $script:UI.TwBusca.Text = 'update' } }
        return $r
    }
    if (& $tem @('meu pc', 'computador', 'configurac', 'especificac', 'pecas', 'hardware', 'processador', 'placa de video')) {
        if (-not $pc) { $r.Texto = 'Ainda estou lendo as peças do seu PC. Pergunte de novo em alguns segundos.'; return $r }
        $r.Texto = ('O seu PC: ' + $pc.Modelo + "`n•  Processador: " + $pc.Cpu + "`n•  Memória: " + $pc.RamGB + ' GB ' + $pc.RamTipo + ' a ' + $pc.RamMhz + ' MHz (' + $pc.Pentes + ' pente(s))' + "`n•  Vídeo: " + $pc.Gpu + "`n•  Disco: " + $pc.Disco + ' (' + $pc.DiscoInfo + ')')
        $r.Acoes += @{ T = 'Ver tudo em Meu PC'; A = { Open-Pagina 'NavPC' } }
        return $r
    }
    $r.Texto = 'Isso eu ainda não sei responder. Eu entendo de: peças e upgrade, lentidão, jogos e input lag, áudio (Ableton e Kontakt), temperatura, internet, espaço em disco, bateria, drivers e Windows Update. Tente perguntar sobre um desses.'
    return $r
}

function Add-AcoesAssistente($Acoes) {
    if (-not @($Acoes).Count) { return }
    $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,14'
    foreach ($a in $Acoes) {
        $b = New-Btn $a.T $false $null $a.A
        $b.Margin = '0,0,8,0'
        [void]$wp.Children.Add($b)
    }
    [void]$script:UI.IaConversa.Children.Add($wp)
}

# Substitui as funções da conversa paga: tudo roda aqui dentro, na hora
function Initialize-IA {
    $o = $script:UI
    $o.IaChaveCard.Visibility = 'Collapsed'
    if ($o.IaSugestoes.Children.Count -eq 0) {
        foreach ($s in $script:IaSugestoesTxt) {
            $b = New-Btn $s $false $s { Send-PerguntaIA ([string]$this.Tag) }
            $b.Margin = '0,0,8,8'
            [void]$o.IaSugestoes.Children.Add($b)
        }
    }
    if ($o.IaConversa.Children.Count -eq 0) {
        [void](Add-BalaoIA 'ia' 'Oi! Sou o assistente do Cloud Boost. Eu leio as peças, os testes e o Raio-X deste PC e respondo com base nisso, sem internet e sem custo. Pergunte o que trocar, por que está lento, como jogar sem lag...')
    }
    if (-not $script:UltimoPC -and -not $script:AssistLendo) {
        $script:AssistLendo = $true
        $o.TxtIaStatus.Text = 'Lendo as peças do seu PC...'
        Start-Async -Work $script:WorkPC -Done { param($r); $script:AssistLendo = $false; if ($r) { $script:UltimoPC = $r }; $script:UI.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.' }
    } elseif ($script:UltimoPC) { $o.TxtIaStatus.Text = 'Conheço o seu PC. Pode perguntar.' }
}
function Send-PerguntaIA([string]$Texto) {
    $o = $script:UI
    $Texto = ([string]$Texto).Trim()
    if (-not $Texto) { return }
    $o.TxtIaPergunta.Text = ''
    [void](Add-BalaoIA 'eu' $Texto)
    $resp = $null
    try { $resp = Get-RespostaAssistente $Texto } catch { $resp = @{ Texto = 'Tive um problema para responder isso: ' + $_.Exception.Message; Acoes = @() }; Write-ErroLog ('Assistente: ' + $_.Exception.Message) }
    [void](Add-BalaoIA 'ia' $resp.Texto)
    Add-AcoesAssistente $resp.Acoes
    $script:W.Dispatcher.BeginInvoke([Action] { $script:UI.Rolagem.ScrollToEnd() }, [Windows.Threading.DispatcherPriority]::Background) | Out-Null
}
