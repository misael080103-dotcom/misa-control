# ================================================================
#  VISUAL APPLE (LIQUID GLASS)
#  Barra lateral de vidro flutuando sobre o conteúdo, janela com o material translúcido
#  do Windows 11 (Mica) e barra de título escura. Desligado, fica o visual clássico.
# ================================================================
$script:MicaLigada = $false

function Set-VisualApple {
    $o = $script:UI
    if ($script:Estilo -ne 'apple') { return }
    # Barra lateral solta das bordas, com cantos redondos, filete de luz e sombra suave
    $o.Menu.Margin = '10,10,2,10'
    $o.Menu.CornerRadius = 18
    $o.MenuFundo.CornerRadius = 18
    $o.Menu.BorderThickness = 1
    $o.Menu.BorderBrush = $script:BC.ConvertFromString('#24FFFFFF')
    $sombra = New-Object Windows.Media.Effects.DropShadowEffect
    $sombra.BlurRadius = 26; $sombra.ShadowDepth = 4; $sombra.Direction = 270; $sombra.Opacity = 0.32; $sombra.Color = [Windows.Media.Colors]::Black
    $sombra.RenderingBias = 'Performance'
    $o.Menu.Effect = $sombra
    $o.BordaRolagem.Visibility = 'Visible'
}

# Chamado quando a janela ganha o identificador do Windows (antes de aparecer)
function Set-VidroJanela {
    try {
        $h = (New-Object Windows.Interop.WindowInteropHelper $script:W).Handle
        if ($h -eq [IntPtr]::Zero) { return }
        [void][Misa.Vidro]::TituloEscuro($h)
        if ($script:Estilo -ne 'apple' -or (Get-Config 'mica' '1') -ne '1') { return }
        $build = 0; try { $build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).CurrentBuildNumber } catch {}
        if ($build -lt 22621) { return }
        $fonte = [Windows.Interop.HwndSource]::FromHwnd($h)
        $fonte.CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
        if ([Misa.Vidro]::Mica($h, 2)) {
            $script:MicaLigada = $true
            $script:W.Background = [Windows.Media.Brushes]::Transparent
            # O fundo continua com a cor do tema, só um pouco transparente: o vidro aparece por trás
            $script:UI.FundoJanela.Opacity = 0.84
            $script:UI.MenuFundo.Opacity = 0.7
            Write-Log 'INFO' ('Visual Apple: vidro (Mica) ligado, build ' + $build)
        } else {
            $fonte.CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Black
            Write-Log 'AVISO' 'Visual Apple: o Windows não aceitou o vidro (Mica); seguindo com fundo sólido'
        }
    } catch { Write-Log 'AVISO' ('Visual Apple: ' + $_.Exception.Message) }
}

Set-VisualApple
$script:W.Add_SourceInitialized({ Set-VidroJanela })

$script:UI.ChkEstiloApple.IsChecked = ($script:Estilo -eq 'apple')
# Volta a barra lateral e a janela para o visual clássico (sem reabrir o app)
function Set-VisualClassico {
    $o = $script:UI
    $o.Menu.Margin = '0'; $o.Menu.CornerRadius = 0; $o.MenuFundo.CornerRadius = 0
    $o.Menu.BorderThickness = '0,0,1,0'; $o.Menu.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_1D2026')
    $o.Menu.Effect = $null
    $o.BordaRolagem.Visibility = 'Collapsed'
    if ($script:MicaLigada) {
        try {
            $h = (New-Object Windows.Interop.WindowInteropHelper $script:W).Handle
            [void][Misa.Vidro]::Mica($h, 1)
            [Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Black
        } catch {}
        $script:W.SetResourceReference([Windows.Controls.Control]::BackgroundProperty, 'C_0E1013')
        $o.FundoJanela.Opacity = 1; $o.MenuFundo.Opacity = 1
        $script:MicaLigada = $false
    }
}

function Switch-Estilo([string]$Novo) {
    if ($Novo -eq $script:Estilo) { return }
    $script:Estilo = $Novo
    Set-Config 'estilo' $Novo
    $script:Destaques['cloud'] = $(if ($Novo -eq 'apple') { @('0A84FF', '409CFF', '0A84FF', '0A84FF', 'FFFFFF') } else { @('2F8CFF', '58A9FF', '5BD8FF', '1F6FE6', '04121F') })
    if ($Novo -eq 'apple') { Set-VisualApple; Set-VidroJanela } else { Set-VisualClassico }
    # As cores mudam com a mesma animação da troca de modo
    Switch-Tema $script:TemaAtivo $script:DestaqueAtivo
    Write-Log 'INFO' ('Estilo do app trocado para ' + $Novo + ' (sem reabrir)')
}

$script:UI.ChkEstiloApple.Add_Click({ Switch-Estilo $(if ($this.IsChecked) { 'apple' } else { 'classico' }) })
