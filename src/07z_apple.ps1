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
    # Modos: bandeja segmentada
    $o.ModosBandeja.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'C_0B0C0F')
    $o.ModosBandeja.CornerRadius = 18; $o.ModosBandeja.Padding = '4'
    $o.ModosGrade.Margin = '0'
    $st = $script:W.FindResource('ModoApple')
    foreach ($n in @('ModoEconomia', 'ModoEquilibrio', 'ModoDesempenho', 'ModoTurbo', 'ModoGamer')) { $o[$n].Style = $st }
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
if ($script:Estilo -eq 'pixel') { Set-DesenhosPixel }
$script:W.Add_SourceInitialized({ Set-VidroJanela })

# Volta a barra lateral e a janela para o visual clássico (sem reabrir o app)
function Set-VisualClassico {
    $o = $script:UI
    $o.Menu.Margin = '0'; $o.Menu.CornerRadius = 0; $o.MenuFundo.CornerRadius = 0
    $o.Menu.BorderThickness = '0,0,1,0'; $o.Menu.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_1D2026')
    $o.Menu.Effect = $null
    $o.BordaRolagem.Visibility = 'Collapsed'
    $o.ModosBandeja.Background = $null; $o.ModosBandeja.Padding = '0'; $o.ModosGrade.Margin = '0'
    $st = $script:W.FindResource('Modo')
    foreach ($n in @('ModoEconomia', 'ModoEquilibrio', 'ModoDesempenho', 'ModoTurbo', 'ModoGamer')) { $o[$n].Style = $st }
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
    # O pixel art troca fontes e cantos da tela inteira: precisa reabrir o app (entrando ou saindo dele)
    if ($Novo -eq 'pixel' -or $script:Estilo -eq 'pixel') {
        if ($Novo -eq 'pixel' -and -not (Test-FontesPixel)) {
            $script:UI.TxtEstiloInfo.Text = 'Baixando as fontes do pixel art (uns 110 KB)...'
            Start-Async -Work $script:WorkFontes -Arg @{ Dir = $script:DirFontes; Fontes = $script:FontesPixel; Base = $script:BaseFontes } -Done {
                param($r)
                if ($r -and $r.Ok) { Set-EstiloReabrir 'pixel' }
                else {
                    $e = 'sem internet?'; if ($r -and $r.Erro) { $e = $r.Erro }
                    $script:UI.TxtEstiloInfo.Text = 'Não consegui baixar as fontes (' + $e + '). Tente de novo mais tarde.'
                    Write-Log 'AVISO' ('Fontes do pixel art: ' + $e)
                    Set-PilulaEstilo
                }
            }
            return
        }
        Set-EstiloReabrir $Novo
        return
    }
    $script:Estilo = $Novo
    Set-Config 'estilo' $Novo
    $script:Destaques['cloud'] = $(if ($Novo -eq 'apple') { @('0A84FF', '409CFF', '0A84FF', '0A84FF', 'FFFFFF') } else { @('2F8CFF', '58A9FF', '5BD8FF', '1F6FE6', '04121F') })
    if ($Novo -eq 'apple') { Set-VisualApple; Set-VidroJanela } else { Set-VisualClassico }
    # As cores mudam com a mesma animação da troca de modo
    Switch-Tema $script:TemaAtivo $script:DestaqueAtivo
    Write-Log 'INFO' ('Estilo do app trocado para ' + $Novo + ' (sem reabrir)')
}
function Set-EstiloReabrir([string]$Novo) {
    Set-Config 'estilo' $Novo
    Set-Config 'voltar_pagina' 'NavPerfis'   # reabre já em Meu perfil, onde a pessoa estava
    Write-Log 'INFO' ('Estilo do app trocado para ' + $Novo + ' (reabrindo)')
    $script:UI.TxtEstiloInfo.Text = 'Trocando o estilo: o Cloud Boost vai reabrir em um segundo.'
    $t = New-Object Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(900)
    $t.Add_Tick({ $this.Stop(); Restart-App $false })
    $t.Start()
}
function Set-PilulaEstilo {
    $o = $script:UI
    $o.EstApple.IsChecked = ($script:Estilo -eq 'apple'); $o.EstClassico.IsChecked = ($script:Estilo -eq 'classico'); $o.EstPixel.IsChecked = ($script:Estilo -eq 'pixel')
}

Set-PilulaEstilo
foreach ($n in @('EstApple', 'EstClassico', 'EstPixel')) { $script:UI[$n].Add_Click({ Switch-Estilo ([string]$this.Tag) }) }

# Paleta do pixel art: troca na hora (só cores)
function Set-PaletaPixel([string]$Nova) {
    if ($Nova -eq $script:PaletaPixel) { return }
    $script:PaletaPixel = $Nova; Set-Config 'pixel_paleta' $Nova
    $script:Destaques['cloud'] = $(if ($Nova -eq 'pico8') { @('29ADFF', '83DDFF', '29ADFF', '1D7FD0', '000000') } else { @('41A6F6', '73EFF7', '41A6F6', '3B5DC9', '1A1C2C') })
    Switch-Tema $script:TemaAtivo $script:DestaqueAtivo
    Write-Log 'INFO' ('Paleta do pixel art: ' + $Nova)
}
if ($script:Estilo -eq 'pixel') {
    $script:UI.PaletaPixelLinha.Visibility = 'Visible'
    $script:UI.PalSweetie.IsChecked = ($script:PaletaPixel -ne 'pico8'); $script:UI.PalPico.IsChecked = ($script:PaletaPixel -eq 'pico8')
}
foreach ($n in @('PalSweetie', 'PalPico')) { $script:UI[$n].Add_Click({ Set-PaletaPixel ([string]$this.Tag) }) }
