# ================================================================
#  MEU PERFIL (foto, nível, conquistas e aparência)
# ================================================================
$script:ArqAvatar = Join-Path $script:DataDir 'avatar.png'

# Sem nome de fábrica: cada pessoa coloca o seu em "Meu perfil > Editar nome"
function Get-NomeUsuario { return ([string](Get-Config 'nome' '')).Trim() }
function Get-Cumprimento {
    $h = (Get-Date).Hour
    if ($h -ge 5 -and $h -lt 12) { return 'Bom dia' }
    if ($h -ge 12 -and $h -lt 18) { return 'Boa tarde' }
    return 'Boa noite'
}
function Update-Saudacao {
    $nome = Get-NomeUsuario
    $c = Get-Cumprimento
    $script:SaudacaoAtual = $c
    $script:UI.TxtOla.Inlines.Clear()
    if ($nome) {
        $script:UI.TxtOla.Inlines.Add((New-Object Windows.Documents.Run ($c + ', ')))
        $run = New-Object Windows.Documents.Run ($nome + '!')
    } else {
        $p = $c.Split(' ')
        $script:UI.TxtOla.Inlines.Add((New-Object Windows.Documents.Run ($p[0] + ' ')))
        $run = New-Object Windows.Documents.Run ($p[1] + '!')
    }
    if ($script:RGB) { $run.Foreground = $script:RGB } else { $run.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'Ouro') }
    $script:UI.TxtOla.Inlines.Add($run)
}
# Troca "Bom dia" por "Boa tarde" sozinho quando o app fica aberto (ou na bandeja) por horas
$script:TimerSaudacao = New-Object Windows.Threading.DispatcherTimer
$script:TimerSaudacao.Interval = [TimeSpan]::FromMinutes(1)
$script:TimerSaudacao.Add_Tick({ if ((Get-Cumprimento) -ne $script:SaudacaoAtual) { Update-Saudacao } })
$script:TimerSaudacao.Start()

function Show-Entrada([string]$Titulo, [string]$Texto, [string]$Valor) {
    $dlg = [Windows.Markup.XamlReader]::Parse((Convert-Cores $script:XamlDialogo))
    foreach ($k in @($script:W.Resources.Keys)) { try { $dlg.Resources[$k] = $script:W.Resources[$k] } catch {} }
    try { $dlg.Owner = $script:W } catch {}
    if ($script:W.WindowState -eq 'Maximized') {
        $area = [System.Windows.SystemParameters]::WorkArea
        $dlg.Left = $area.Left; $dlg.Top = $area.Top; $dlg.Width = $area.Width; $dlg.Height = $area.Height
    } else { $dlg.Left = $script:W.Left; $dlg.Top = $script:W.Top; $dlg.Width = $script:W.ActualWidth; $dlg.Height = $script:W.ActualHeight }
    $t = $script:TiposDialogo['info']
    $dlg.FindName('Icone').Text = [string][char]0xE70F
    $dlg.FindName('Icone').Foreground = Brush $t[1]
    $dlg.FindName('IconeFundo').Background = Brush $t[2]
    $dlg.FindName('Titulo').Text = $Titulo
    $dlg.FindName('Texto').Text = $Texto
    $caixa = New-Object Windows.Controls.TextBox
    $caixa.Text = $Valor; $caixa.Margin = '0,16,0,0'; $caixa.FontSize = 15
    $botoes = $dlg.FindName('Botoes')
    $pai = $botoes.Parent
    $pai.Children.Insert($pai.Children.IndexOf($botoes), $caixa)
    $bn = New-Btn 'Cancelar' $false $false { $w = [Windows.Window]::GetWindow($this); $w.Tag = $false; $w.Close() }
    $bn.Margin = '0,0,10,0'
    $bs = New-Btn 'Salvar' $true $true { $w = [Windows.Window]::GetWindow($this); $w.Tag = $true; $w.Close() }
    $bs.Margin = '0'; $bs.Padding = '24,10'; $bs.IsDefault = $true
    [void]$botoes.Children.Add($bn); [void]$botoes.Children.Add($bs)
    $dlg.Tag = $false
    $dlg.Add_KeyDown({ if ($_.Key -eq 'Escape') { $this.Tag = $false; $this.Close() } })
    $dlg.Add_Loaded({ $this.BeginAnimation([Windows.Window]::OpacityProperty, (New-Anim 0 1 140)) })
    $dlg.Add_ContentRendered({ $this.Tag = $false })
    $caixa.Add_Loaded({ $this.Focus(); $this.SelectAll() })
    [void]$dlg.ShowDialog()
    if ($dlg.Tag) { return $caixa.Text.Trim() }
    return $null
}

function Get-Xp {
    $xp = 0
    $pesos = @{ 'Aplicado' = 10; 'Boost' = 40; 'Limpeza' = 15; 'Limpeza rápida' = 15; 'Tarefa' = 20; 'Manutenção' = 20; 'Teste de velocidade' = 5; 'Instalação' = 15; 'Perfil aplicado' = 10; 'Windows preparado' = 50; 'App removido' = 5; 'Modo de desempenho' = 2 }
    $h = Get-Historico
    foreach ($l in $h) { if ($pesos.ContainsKey($l.Acao)) { $xp += $pesos[$l.Acao] } else { $xp += 1 } }
    return @{ Xp = $xp; Hist = $h }
}
function New-Insignia([int]$Icone, [string]$Texto, [string]$Cor) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = '10'; $b.Padding = '10,6'; $b.Margin = '0,0,8,8'
    $b.Background = Brush '#20242B'; $b.BorderBrush = Brush $Cor; $b.BorderThickness = '1'
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    $ic = New-Icone $Icone 13 $Cor; $ic.Margin = '0,1,7,0'
    [void]$sp.Children.Add($ic)
    [void]$sp.Children.Add((New-Tb $Texto 12.5 'SemiBold'))
    $b.Child = $sp
    return $b
}
function Load-PerfilCabecalho {
    $o = $script:UI
    # O cabeçalho lê o histórico inteiro (CSV): só refaz quando algo mudou, e a página abre sem engasgo
    $ass = ''
    foreach ($f in @($script:Historico, $script:ArqAvatar)) { try { $i = [IO.FileInfo]$f; if ($i.Exists) { $ass += [string]$i.Length + ':' + [string]$i.LastWriteTimeUtc.Ticks } } catch {}; $ass += '|' }
    $ass += [string](Get-NomeUsuario) + '|' + [string](Get-ModoAtual)
    if ($o.PerfBadges.Children.Count -and $ass -eq $script:AssinaturaPerfil) { return }
    $nome = Get-NomeUsuario
    if ($nome) {
        $o.PerfNome.Text = $nome; $o.PerfNome.Opacity = 1
        $o.PerfIniciais.FontFamily = $o.PerfNome.FontFamily
        $o.PerfIniciais.Text = $nome.Substring(0, 1).ToUpper()
    } else {
        $o.PerfNome.Text = 'Sem nome'; $o.PerfNome.Opacity = 0.55
        $o.PerfIniciais.FontFamily = $script:W.FindResource('Icones')
        $o.PerfIniciais.Text = [string][char]0xE77B
    }
    if (Test-Path $script:ArqAvatar) {
        try {
            $bmp = New-Object Windows.Media.Imaging.BitmapImage
            $bmp.BeginInit(); $bmp.CacheOption = 'OnLoad'; $bmp.CreateOptions = 'IgnoreImageCache'
            $bmp.UriSource = New-Object Uri $script:ArqAvatar; $bmp.DecodePixelWidth = 240; $bmp.EndInit()
            $ib = New-Object Windows.Media.ImageBrush $bmp
            $ib.Stretch = 'UniformToFill'
            $o.PerfAvatar.Fill = $ib
            $o.PerfIniciais.Visibility = 'Collapsed'
        } catch {}
    }
    $x = Get-Xp
    $xp = $x.Xp
    $nivel = [int][math]::Floor([math]::Sqrt($xp / 50)) + 1
    $ini = 50 * [math]::Pow($nivel - 1, 2); $fim = 50 * [math]::Pow($nivel, 2)
    $o.PerfNivel.Text = "Nível $nivel"
    $o.PerfXp.Value = 100 * ($xp - $ini) / [math]::Max(1, ($fim - $ini))
    $o.PerfXpTexto.Text = ("{0} XP  ·  faltam {1} para o nível {2}" -f $xp, ($fim - $xp), ($nivel + 1))
    if ($x.Hist.Count -gt 0) { $o.PerfDesde.Text = 'Usando desde ' + ($x.Hist[0].Data -split ' ')[0] } else { $o.PerfDesde.Text = 'Novo por aqui' }
    # Conquistas
    $o.PerfBadges.Children.Clear()
    $acoes = @($x.Hist | ForEach-Object { $_.Acao })
    if ((Get-Pontuacao) -ge 85) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE945 'PC otimizado' '#E5B256')) }
    if ((Get-ModoAtual) -eq 'gamer' -or ($script:Jogos -and $script:Jogos.Count -gt 0)) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE7FC 'Gamer' '#FF3EDB')) }
    if ($script:IaResultado -and $script:IaResultado.Pontos.audio -gt 0) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEC4F 'Músico' '#9B6BFF')) }
    if (@($acoes | Where-Object { $_ -like 'Limpeza*' }).Count -ge 3) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEA99 'Faxineiro' '#3DD68C')) }
    if (@($acoes | Where-Object { $_ -eq 'Tarefa' -or $_ -eq 'Manutenção' }).Count -ge 2) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE90F 'Mecânico' '#5AA9F0')) }
    if (@($acoes | Where-Object { $_ -eq 'Boost' }).Count -ge 1) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xEC4A 'Primeiro Boost' '#F0616D')) }
    if ($x.Hist.Count -ge 100) { [void]$o.PerfBadges.Children.Add((New-Insignia 0xE734 'Veterano' '#E5B256')) }
    if ($o.PerfBadges.Children.Count -eq 0) { [void]$o.PerfBadges.Children.Add((New-Tb 'Use o app para ganhar conquistas.' 12.5 'Normal' '#6E7684')) }
    # Aparência atual
    $o.TemaEscuro.IsChecked = ($script:Tema -eq 'escuro'); $o.TemaClaro.IsChecked = ($script:Tema -eq 'claro')
    $mapa = @{ cloud = 'CorCloud'; ouro = 'CorOuro'; ciano = 'CorCiano'; esmeralda = 'CorEsmeralda'; rubi = 'CorRubi'; roxo = 'CorRoxo' }
    if ($mapa.ContainsKey($script:Destaque)) { $o[$mapa[$script:Destaque]].IsChecked = $true }
    $o.ChkCorModo.IsChecked = ((Get-Config 'corpormodo' '1') -eq '1')
    $o.ChkEfeitos.IsChecked = ((Get-Config 'efeitos' '1') -eq '1')
    $o.ChkBandeja.IsChecked = ((Get-Config 'bandeja' '1') -eq '1')
    $o.ChkSugestoes.IsChecked = ((Get-Config 'sugestoes' '1') -eq '1')
    $script:AssinaturaPerfil = $ass
}

$script:UI.BtnPerfFoto.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Imagens (*.png;*.jpg;*.jpeg;*.bmp)|*.png;*.jpg;*.jpeg;*.bmp'
    $dlg.Title = 'Escolha sua foto de perfil'
    if ($dlg.ShowDialog() -ne $true) { return }
    try {
        Copy-Item -LiteralPath $dlg.FileName -Destination $script:ArqAvatar -Force
        Load-PerfilCabecalho
        Show-Toast 'Foto de perfil atualizada.'
    } catch { Avisar 'Não consegui usar essa imagem.' 'Ops' 'erro' }
})
$script:UI.BtnPerfNome.Add_Click({
    $novo = Show-Entrada 'Como quer ser chamado?' 'Esse nome aparece na saudação do Painel e no seu perfil.' (Get-NomeUsuario)
    if ($novo) {
        Set-Config 'nome' $novo
        Load-PerfilCabecalho
        Update-Saudacao
        Show-Toast "Prazer, $novo!"
    }
})

function Set-Aparencia([string]$Chave, [string]$Valor) {
    $atual = $script:Tema; if ($Chave -eq 'destaque') { $atual = $script:Destaque }
    if ($Valor -eq $atual) { return }
    Set-Config $Chave $Valor
    if ($Chave -eq 'tema') { $script:Tema = $Valor } else { $script:Destaque = $Valor }
    if ($Chave -eq 'destaque' -and (Get-Config 'corpormodo' '1') -eq '1') {
        Set-Config 'corpormodo' '0'; $script:UI.ChkCorModo.IsChecked = $false
    }
    if ((Get-ModoAtual) -eq 'gamer') { Show-Toast 'Salvo. A nova aparência aparece quando você sair do Modo Gamer.' 'info'; return }
    $vis = Get-VisualDoModo (Get-ModoAtual)
    Switch-Tema $vis[0] $vis[1]
    Load-PerfilCabecalho
}
foreach ($n in @('TemaEscuro', 'TemaClaro')) { $script:UI[$n].Add_Click({ Set-Aparencia 'tema' ([string]$this.Tag) }) }
$script:CoresBotoes = @{ CorCloud = 'cloud'; CorOuro = 'ouro'; CorCiano = 'ciano'; CorEsmeralda = 'esmeralda'; CorRubi = 'rubi'; CorRoxo = 'roxo' }
foreach ($n in $script:CoresBotoes.Keys) { $script:UI[$n].Add_Click({ Set-Aparencia 'destaque' $script:CoresBotoes[$this.Name] }) }

$script:UI.ChkCorModo.Add_Click({
    if ($this.IsChecked) { Set-Config 'corpormodo' '1' } else { Set-Config 'corpormodo' '0' }
    $vis = Get-VisualDoModo (Get-ModoAtual)
    if ($vis[0] -ne $script:TemaAtivo -or $vis[1] -ne $script:DestaqueAtivo) { Switch-Tema $vis[0] $vis[1] }
})
$script:UI.ChkBandeja.Add_Click({
    if ($this.IsChecked) { Set-Config 'bandeja' '1'; Show-Toast 'Ao fechar, o Cloud Boost fica na bandeja cuidando do PC.' 'info' }
    else { Set-Config 'bandeja' '0'; Show-Toast 'Ao fechar, o Cloud Boost sai de vez.' 'info' }
})
$script:UI.ChkEfeitos.Add_Click({
    if ($this.IsChecked) { Set-Config 'efeitos' '1' } else { Set-Config 'efeitos' '0' }
    Update-FxCard
})

$script:UI.ChkSugestoes.Add_Click({
    if ($this.IsChecked) { Set-Config 'sugestoes' '1'; Set-Config 'sug_off' ''; Show-Toast 'Sugestões ligadas (inclusive as que você tinha calado).' 'info' }
    else { Set-Config 'sugestoes' '0'; try { Hide-Sugestao } catch {} }
})
