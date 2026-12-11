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
$script:UI.ChkEstiloApple.Add_Click({
    $novo = $(if ($this.IsChecked) { 'apple' } else { 'classico' })
    if ($novo -eq $script:Estilo) { return }
    Set-Config 'estilo' $novo
    Write-Log 'INFO' ('Estilo do app trocado para ' + $novo)
    Show-Toast 'Trocando o visual: o Cloud Boost vai reabrir.'
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(900)
    $t.Add_Tick({ $this.Stop(); Restart-App $false })
    $t.Start()
})
