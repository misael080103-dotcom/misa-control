# ================================================================
#  BOTÃO DE TEMA CLARO / ESCURO
#  Sol e lua que giram ao trocar, e o tema novo se espalha numa onda
#  circular a partir do botão. Atalho: T. O app lembra a escolha.
# ================================================================
function Set-IconesTema([bool]$Animar) {
    $o = $script:UI
    $claro = ($script:Tema -eq 'claro')
    $o.TxtTemaBtn.Text = $(if ($claro) { 'Tema claro' } else { 'Tema escuro' })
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
        # 3) Troca o tema por baixo da foto
        Set-Aparencia 'tema' $novo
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
$script:UI.TemaPill.Add_MouseEnter({ $this.BorderBrush = Brush '#3A404C' })
$script:UI.TemaPill.Add_MouseLeave({ $this.BorderBrush = Brush '#23272F' })
# Atalho T (fora de campos de texto)
$script:W.Add_PreviewKeyDown({
    if ($_.Key -ne 'T' -or [Windows.Input.Keyboard]::Modifiers -ne 'None') { return }
    $f = [Windows.Input.Keyboard]::FocusedElement
    if ($f -is [Windows.Controls.Primitives.TextBoxBase] -or $f -is [Windows.Controls.PasswordBox] -or $f -is [Windows.Controls.ComboBox]) { return }
    $_.Handled = $true
    Switch-TemaClaroEscuro
})
# Os botões de Meu perfil também atualizam o botão do menu
foreach ($n in @('TemaEscuro', 'TemaClaro')) { $script:UI[$n].Add_Click({ Set-IconesTema $true }) }
Set-IconesTema $false
