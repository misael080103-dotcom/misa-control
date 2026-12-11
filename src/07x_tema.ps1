# ================================================================
#  BOTÃO DE TEMA CLARO / ESCURO
#  Sol e lua que giram ao trocar, e o tema novo se espalha numa onda
#  circular a partir do botão. Atalho: T. O app lembra a escolha.
# ================================================================
function Set-IconesTema([bool]$Animar) {
    $o = $script:UI
    $claro = ($script:Tema -eq 'claro')
    $o.BtnTema.ToolTip = $(if ($claro) { 'Tema claro ligado. Clique para o escuro (atalho: T)' } else { 'Tema escuro ligado. Clique para o claro (atalho: T)' })
    # No escuro aparece a lua; no claro, o sol
    $mostrar = $o.IcoLua; $esconder = $o.IcoSol
    if ($claro) { $mostrar = $o.IcoSol; $esconder = $o.IcoLua }
    $dur = 450; if (-not $Animar) { $dur = 1 }
    foreach ($par in @(@($mostrar, 1.0, 0.0, -90.0), @($esconder, 0.0, 1.0, 90.0))) {
        $el = $par[0]; $paraOpac = $par[1]
        $tg = $el.RenderTransform
        if ($tg.IsFrozen) { $tg = $tg.Clone(); $el.RenderTransform = $tg }
        $esc = $tg.Children[0]; $rot = $tg.Children[1]
        $vis = ($paraOpac -gt 0.5)
        $ease = New-Object Windows.Media.Animation.BackEase; $ease.EasingMode = 'EaseOut'; $ease.Amplitude = 0.45
        $aOp = New-Anim $el.Opacity $paraOpac $dur
        $el.BeginAnimation([Windows.UIElement]::OpacityProperty, $aOp)
        $alvoEsc = $(if ($vis) { 1.0 } else { 0.5 })
        $alvoRot = $(if ($vis) { 0.0 } else { $par[3] })
        $deRot = $(if ($vis) { -$par[3] } else { 0.0 }); if (-not $Animar) { $deRot = $alvoRot }
        $aE = New-Anim $(if ($vis) { 0.5 } else { 1.0 }) $alvoEsc $dur; $aE.EasingFunction = $ease
        $aR = New-Anim $deRot $alvoRot $dur; $aR.EasingFunction = $ease
        $esc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $aE)
        $esc.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $aE)
        $rot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $aR)
    }
}

function Switch-TemaClaroEscuro {
    $o = $script:UI
    if ($script:TrocandoTema) { return }
    $novo = $(if ($script:Tema -eq 'claro') { 'escuro' } else { 'claro' })
    if ((Get-ModoAtual) -eq 'gamer') { Set-Aparencia 'tema' $novo; Set-IconesTema $true; return }
    $animar = ((Get-Config 'efeitos' '1') -eq '1') -and $script:W.IsVisible
    if (-not $animar) { Set-Aparencia 'tema' $novo; Set-IconesTema $false; return }
    $script:TrocandoTema = $true
    try {
        # 1) Foto da tela atual (com o fundo da janela), do tamanho real em pixels
        $raiz = $o.Raiz
        $w = $raiz.ActualWidth; $h = $raiz.ActualHeight
        $dpi = [Windows.Media.VisualTreeHelper]::GetDpi($script:W)
        $dv = New-Object Windows.Media.DrawingVisual
        $dc = $dv.RenderOpen()
        $dc.DrawRectangle($script:W.Background, $null, (New-Object Windows.Rect 0, 0, $w, $h))
        $vb = New-Object Windows.Media.VisualBrush $raiz
        $dc.DrawRectangle($vb, $null, (New-Object Windows.Rect 0, 0, $w, $h))
        $dc.Close()
        $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($w * $dpi.DpiScaleX)), ([int]($h * $dpi.DpiScaleY)), (96 * $dpi.DpiScaleX), (96 * $dpi.DpiScaleY), ([Windows.Media.PixelFormats]::Pbgra32)
        $bmp.Render($dv); $bmp.Freeze()
        $fx = $o.FxTema
        $fx.Source = $bmp
        # 2) Buraco circular na foto, no centro do botão, que cresce até cobrir a tela
        $c = $o.BtnTema.TranslatePoint((New-Object Windows.Point ($o.BtnTema.ActualWidth / 2), ($o.BtnTema.ActualHeight / 2)), $raiz)
        $raio = [math]::Sqrt([math]::Pow([math]::Max($c.X, $w - $c.X), 2) + [math]::Pow([math]::Max($c.Y, $h - $c.Y), 2)) + 4
        $circ = New-Object Windows.Media.EllipseGeometry $c, 0, 0
        $clip = New-Object Windows.Media.CombinedGeometry ([Windows.Media.GeometryCombineMode]::Exclude), (New-Object Windows.Media.RectangleGeometry (New-Object Windows.Rect 0, 0, $w, $h)), $circ
        $fx.Clip = $clip
        $fx.Visibility = 'Visible'
        # 3) Troca o tema por baixo da foto, de uma vez (a onda é a animação; duas juntas engasgam)
        $script:TemaSemAnim = $true
        try { Set-Aparencia 'tema' $novo } finally { $script:TemaSemAnim = $false }
        Set-IconesTema $true
        $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseInOut'
        $an = New-Anim 0 $raio 950; $an.EasingFunction = $ease
        $an.Add_Completed({
            $script:UI.FxTema.Visibility = 'Collapsed'; $script:UI.FxTema.Source = $null; $script:UI.FxTema.Clip = $null
            $script:TrocandoTema = $false
        })
        $circ.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusXProperty, $an)
        $circ.BeginAnimation([Windows.Media.EllipseGeometry]::RadiusYProperty, $an)
    } catch {
        Write-ErroLog ('Troca de tema: ' + $_.Exception.Message)
        $o.FxTema.Visibility = 'Collapsed'; $o.FxTema.Source = $null
        $script:TrocandoTema = $false
        if ($script:Tema -ne $novo) { Set-Aparencia 'tema' $novo }
        Set-IconesTema $false
    }
    # Os botões de tema em Meu perfil acompanham
    $o.TemaEscuro.IsChecked = ($script:Tema -eq 'escuro'); $o.TemaClaro.IsChecked = ($script:Tema -eq 'claro')
}
$script:UI.BtnTema.Add_Click({ Switch-TemaClaroEscuro })
$script:UI.TemaPill.Add_MouseEnter({ $this.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_3A404C') })
$script:UI.TemaPill.Add_MouseLeave({ $this.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'C_2E333D') })

# ---------- Menu que recolhe (fica só com os ícones) ----------
function Set-MenuRecolhido([bool]$Recolher, [bool]$Animar = $true) {
    $o = $script:UI
    $script:MenuRecolhido = $Recolher
    Set-Config 'menu_recolhido' $(if ($Recolher) { '1' } else { '0' })
    $alvo = $(if ($Recolher) { 78.0 } else { 256.0 })
    $o.IcoMenu.Text = $(if ($Recolher) { [string][char]0xE76C } else { [string][char]0xE76B })
    $o.BtnMenu.ToolTip = $(if ($Recolher) { 'Abrir o menu' } else { 'Recolher o menu' })
    if ($Recolher) {
        # Some o texto antes de fechar: nada fica cortado no meio do caminho
        $script:W.Resources['MenuTextoVis'] = [Windows.Visibility]::Collapsed
        $o.LogoTextos.Visibility = 'Collapsed'; $o.ModoAtualCard.Visibility = 'Collapsed'
    }
    # Fluidez: durante a animação a área das páginas não se remonta a cada quadro (só desliza)
    $cont = $o.Conteudo
    if ($Animar -and $cont.ActualWidth -gt 0) { $cont.Width = $cont.ActualWidth; $cont.HorizontalAlignment = 'Left' }
    $ms = $(if ($Animar) { 220 } else { 1 })
    $de = $o.Menu.ActualWidth; if ($de -le 0) { $de = $alvo }
    $an = New-Anim $de $alvo $ms
    $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseInOut'; $an.EasingFunction = $ease
    $an.Add_Completed({
        $o2 = $script:UI
        $o2.Conteudo.Width = [double]::NaN; $o2.Conteudo.HorizontalAlignment = 'Stretch'
        if (-not $script:MenuRecolhido) {
            $script:W.Resources['MenuTextoVis'] = [Windows.Visibility]::Visible
            $o2.LogoTextos.Visibility = 'Visible'; $o2.ModoAtualCard.Visibility = 'Visible'
        }
    })
    $o.Menu.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $an)
    # Recolhido: o nome de cada item aparece ao passar o mouse
    foreach ($k in @($o.Keys)) {
        $c = $o[$k]
        if ($k -like 'Nav*' -and $c -is [Windows.Controls.RadioButton]) {
            $c.ToolTip = $(if ($Recolher) { [string]$c.Content } else { $null })
            [Windows.Controls.ToolTipService]::SetInitialShowDelay($c, 250)
        }
    }
}
$script:UI.BtnMenu.Add_Click({ Set-MenuRecolhido (-not $script:MenuRecolhido) })
$script:UI.MenuPill.Add_MouseEnter({ $this.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'C_1A1D23') })
$script:UI.MenuPill.Add_MouseLeave({ $this.Background = [Windows.Media.Brushes]::Transparent })
if ((Get-Config 'menu_recolhido' '0') -eq '1') { Set-MenuRecolhido $true $false }
# Atalho T (fora de campos de texto)
$script:W.Add_PreviewKeyDown({
    if (-not $script:TemaClaroLigado) { return }
    if ($_.Key -ne 'T' -or [Windows.Input.Keyboard]::Modifiers -ne 'None') { return }
    $f = [Windows.Input.Keyboard]::FocusedElement
    if ($f -is [Windows.Controls.Primitives.TextBoxBase] -or $f -is [Windows.Controls.PasswordBox] -or $f -is [Windows.Controls.ComboBox]) { return }
    $_.Handled = $true
    Switch-TemaClaroEscuro
})
# Os botões de Meu perfil também atualizam o botão do menu
foreach ($n in @('TemaEscuro', 'TemaClaro')) { $script:UI[$n].Add_Click({ Set-IconesTema $true }) }
Set-IconesTema $false
