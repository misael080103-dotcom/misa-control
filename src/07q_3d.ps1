# ================================================================
#  MODELO 3D DO PC (Meu PC)
#  Notebook ou PC de mesa montado com caixas 3D (Viewport3D do WPF, na
#  placa de vídeo). A tela do modelo é uma imagem pronta (desenhada uma
#  vez só). Gira devagar só com a página aberta; arrastar gira à mão.
# ================================================================
$script:Giro3D = $null
$script:Modelo3DTipo = ''

function New-Material3D([string]$Cor, [double]$Brilho = 0) {
    $g = New-Object Windows.Media.Media3D.MaterialGroup
    $g.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial (New-Pincel ([Windows.Media.ColorConverter]::ConvertFromString($Cor)))))
    if ($Brilho -gt 0) {
        $sp = New-Object Windows.Media.Media3D.SpecularMaterial ((New-Pincel ([Windows.Media.Color]::FromArgb([byte](255 * $Brilho), 255, 255, 255)))), 45
        $g.Children.Add($sp)
    }
    $g.Freeze()
    return $g
}
function New-Caixa3D([double]$cx, [double]$cy, [double]$cz, [double]$w, [double]$h, [double]$d, $Mat) {
    $m = New-Object Windows.Media.Media3D.MeshGeometry3D
    $x0 = $cx - $w / 2; $x1 = $cx + $w / 2; $y0 = $cy - $h / 2; $y1 = $cy + $h / 2; $z0 = $cz - $d / 2; $z1 = $cz + $d / 2
    $faces = @(
        @(@($x0, $y0, $z1), @($x1, $y0, $z1), @($x1, $y1, $z1), @($x0, $y1, $z1)),
        @(@($x1, $y0, $z0), @($x0, $y0, $z0), @($x0, $y1, $z0), @($x1, $y1, $z0)),
        @(@($x0, $y0, $z0), @($x0, $y0, $z1), @($x0, $y1, $z1), @($x0, $y1, $z0)),
        @(@($x1, $y0, $z1), @($x1, $y0, $z0), @($x1, $y1, $z0), @($x1, $y1, $z1)),
        @(@($x0, $y1, $z1), @($x1, $y1, $z1), @($x1, $y1, $z0), @($x0, $y1, $z0)),
        @(@($x0, $y0, $z0), @($x1, $y0, $z0), @($x1, $y0, $z1), @($x0, $y0, $z1))
    )
    $uv = @(@(0, 1), @(1, 1), @(1, 0), @(0, 0))
    $i = 0
    foreach ($f in $faces) {
        for ($k = 0; $k -lt 4; $k++) {
            $m.Positions.Add((New-Object Windows.Media.Media3D.Point3D $f[$k][0], $f[$k][1], $f[$k][2]))
            $m.TextureCoordinates.Add((New-Object Windows.Point $uv[$k][0], $uv[$k][1]))
        }
        foreach ($n in @(0, 1, 2, 0, 2, 3)) { $m.TriangleIndices.Add($i + $n) }
        $i += 4
    }
    $m.Freeze()
    $gm = New-Object Windows.Media.Media3D.GeometryModel3D $m, $Mat
    $gm.BackMaterial = $Mat
    return $gm
}

# Tela do modelo: desenhada uma vez numa imagem (barato para a placa de vídeo)
function New-ImagemTela3D {
    $g = New-Object Windows.Controls.Grid
    $g.Width = 640; $g.Height = 400
    $lg = New-Object Windows.Media.LinearGradientBrush
    $lg.StartPoint = '0,0'; $lg.EndPoint = '1,1'
    $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ((Get-CorWpf '#1B2836')), 0))
    $lg.GradientStops.Add((New-Object Windows.Media.GradientStop ((Get-CorWpf '#0B0C0F')), 1))
    $g.Background = $lg
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; $sp.HorizontalAlignment = 'Center'
    $logo = New-Object Windows.Controls.Border; $logo.Width = 150; $logo.Height = 150; $logo.CornerRadius = '34'
    $logo.Background = $script:OuroBrush.Clone()
    $m = New-Object Windows.Controls.TextBlock; $m.Text = 'M'; $m.FontSize = 104; $m.FontWeight = 'Bold'; $m.Foreground = Brush '#17140E'
    $m.HorizontalAlignment = 'Center'; $m.VerticalAlignment = 'Center'
    $logo.Child = $m
    $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Misa Control'; $t.FontSize = 40; $t.FontWeight = 'SemiBold'; $t.Foreground = Brush '#ECEEF2'
    $t.HorizontalAlignment = 'Center'; $t.Margin = '0,22,0,0'
    [void]$sp.Children.Add($logo); [void]$sp.Children.Add($t)
    [void]$g.Children.Add($sp)
    $g.Measure((New-Object Windows.Size 640, 400)); $g.Arrange((New-Object Windows.Rect 0, 0, 640, 400)); $g.UpdateLayout()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 640, 400, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($g); $bmp.Freeze()
    $ib = New-Object Windows.Media.ImageBrush $bmp; $ib.Freeze()
    $mg = New-Object Windows.Media.Media3D.MaterialGroup
    $mg.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial $ib))
    $mg.Children.Add((New-Object Windows.Media.Media3D.EmissiveMaterial $ib))
    $mg.Freeze()
    return $mg
}

function New-Notebook3D {
    $grp = New-Object Windows.Media.Media3D.Model3DGroup
    $corpo = New-Material3D '#4A505B' 0.45
    $escuro = New-Material3D '#14161A' 0.08
    $tecla = New-Material3D '#262A31' 0.2
    $tela = New-ImagemTela3D
    # Base, área do teclado com teclas, touchpad
    $grp.Children.Add((New-Caixa3D 0 0 0 3.4 0.16 2.3 $corpo))
    $grp.Children.Add((New-Caixa3D 0 0.085 -0.38 3.0 0.012 1.05 $escuro))
    for ($l = 0; $l -lt 4; $l++) {
        for ($c = 0; $c -lt 12; $c++) {
            $grp.Children.Add((New-Caixa3D (-1.32 + $c * 0.24) 0.1 (-0.78 + $l * 0.25) 0.2 0.025 0.2 $tecla))
        }
    }
    $grp.Children.Add((New-Caixa3D 0 0.085 0.6 1.15 0.012 0.66 $escuro))
    # Tampa aberta (gira na dobradiça de trás)
    $tampa = New-Object Windows.Media.Media3D.Model3DGroup
    $tampa.Children.Add((New-Caixa3D 0 1.08 0 3.4 2.16 0.08 $corpo))
    $tampa.Children.Add((New-Caixa3D 0 1.1 0.045 3.22 1.98 0.01 $escuro))
    $tampa.Children.Add((New-Caixa3D 0 1.12 0.052 3.06 1.82 0.006 $tela))
    $tg = New-Object Windows.Media.Media3D.Transform3DGroup
    $tg.Children.Add((New-Object Windows.Media.Media3D.RotateTransform3D (New-Object Windows.Media.Media3D.AxisAngleRotation3D (New-Object Windows.Media.Media3D.Vector3D 1, 0, 0), -14)))
    $tg.Children.Add((New-Object Windows.Media.Media3D.TranslateTransform3D 0, 0.08, -1.13))
    $tampa.Transform = $tg
    $grp.Children.Add($tampa)
    $grp.Transform = New-Object Windows.Media.Media3D.TranslateTransform3D 0, -0.7, 0.3
    return $grp
}
function New-Desktop3D {
    $grp = New-Object Windows.Media.Media3D.Model3DGroup
    $corpo = New-Material3D '#2A2E36' 0.35
    $escuro = New-Material3D '#16191E' 0.1
    $luz = New-Object Windows.Media.Media3D.MaterialGroup
    $luz.Children.Add((New-Object Windows.Media.Media3D.DiffuseMaterial (Brush '#5AA9F0')))
    $luz.Children.Add((New-Object Windows.Media.Media3D.EmissiveMaterial (Brush '#5AA9F0')))
    $tela = New-ImagemTela3D
    # Monitor no pé
    $grp.Children.Add((New-Caixa3D -0.55 1.25 0 3.2 1.9 0.1 $corpo))
    $grp.Children.Add((New-Caixa3D -0.55 1.27 0.056 3.0 1.72 0.008 $tela))
    $grp.Children.Add((New-Caixa3D -0.55 0.12 -0.1 0.22 0.42 0.12 $corpo))
    $grp.Children.Add((New-Caixa3D -0.55 -0.12 -0.05 1.1 0.06 0.7 $corpo))
    # Gabinete com faixa de luz
    $grp.Children.Add((New-Caixa3D 1.75 0.62 -0.3 0.95 2.0 2.0 $corpo))
    $grp.Children.Add((New-Caixa3D 1.75 0.62 0.705 0.8 1.8 0.01 $escuro))
    $grp.Children.Add((New-Caixa3D 1.75 1.4 0.712 0.6 0.04 0.01 $luz))
    $grp.Transform = New-Object Windows.Media.Media3D.TranslateTransform3D -0.3, -0.75, 0
    return $grp
}

function New-Cena3D([bool]$Notebook) {
    $vp = New-Object Windows.Controls.Viewport3D
    $vp.ClipToBounds = $true
    $vp.IsHitTestVisible = $false
    $cam = New-Object Windows.Media.Media3D.PerspectiveCamera
    $cam.Position = New-Object Windows.Media.Media3D.Point3D 0, 2.9, 10.2
    $cam.LookDirection = New-Object Windows.Media.Media3D.Vector3D 0, -0.27, -1
    $cam.FieldOfView = 34
    $vp.Camera = $cam
    $luzes = New-Object Windows.Media.Media3D.Model3DGroup
    # Luz de estúdio: ambiente baixa, luz principal quente de cima, preenchimento frio e contraluz
    $luzes.Children.Add((New-Object Windows.Media.Media3D.AmbientLight ([Windows.Media.Color]::FromRgb(52, 56, 64))))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(235, 232, 225)), (New-Object Windows.Media.Media3D.Vector3D -0.45, -1, -0.55)))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(70, 96, 140)), (New-Object Windows.Media.Media3D.Vector3D 0.9, -0.25, 0.4)))
    $luzes.Children.Add((New-Object Windows.Media.Media3D.DirectionalLight ([Windows.Media.Color]::FromRgb(60, 64, 74)), (New-Object Windows.Media.Media3D.Vector3D 0, 0.3, 1)))
    $mvL = New-Object Windows.Media.Media3D.ModelVisual3D; $mvL.Content = $luzes
    $vp.Children.Add($mvL)
    if ($Notebook) { $modelo = New-Notebook3D } else { $modelo = New-Desktop3D }
    $rot = New-Object Windows.Media.Media3D.AxisAngleRotation3D (New-Object Windows.Media.Media3D.Vector3D 0, 1, 0), -28
    $mv = New-Object Windows.Media.Media3D.ModelVisual3D
    $mv.Content = $modelo
    $mv.Transform = New-Object Windows.Media.Media3D.RotateTransform3D $rot
    $vp.Children.Add($mv)
    $script:Giro3D = $rot
    return $vp
}

function Update-Pc3D($r) {
    $o = $script:UI
    $sis = $r.Pecas | Where-Object { $_.Tipo -eq 'sistema' } | Select-Object -First 1
    $cpu = $r.Pecas | Where-Object { $_.Tipo -eq 'cpu' } | Select-Object -First 1
    $ram = $r.Pecas | Where-Object { $_.Tipo -eq 'ram' } | Select-Object -First 1
    $gpu = $r.Pecas | Where-Object { $_.Tipo -eq 'gpu' } | Select-Object -First 1
    if ($sis) { $o.Pc3DNome.Text = $sis.L1 }
    $l = @()
    if ($cpu) { $l += $cpu.L1 }
    if ($ram -and $gpu) { $l += ($ram.L1 + ' de RAM · ' + $gpu.L1) }
    if ($sis) { $l += $sis.L2 }
    $o.Pc3DSub.Text = ($l -join "`n")
    $note = $true; if ($sis -and $sis.L2 -notmatch 'Notebook') { $note = $false }
    $tipo = $(if ($note) { 'note' } else { 'mesa' })
    if ($script:Modelo3DTipo -ne $tipo -or -not $o.Pc3DHost.Child) {
        $script:Modelo3DTipo = $tipo
        $o.Pc3DHost.Child = New-Cena3D $note
    }
    Set-Giro3D ($script:PaginaAtual -eq 'PagPC')
}

# Giro lento contínuo, só com a página aberta
function Set-Giro3D([bool]$Ligar) {
    $rot = $script:Giro3D
    if (-not $rot) { return }
    $p = [Windows.Media.Media3D.AxisAngleRotation3D]::AngleProperty
    $atual = $rot.Angle
    $rot.BeginAnimation($p, $null); $rot.Angle = $atual
    if ($Ligar -and -not $script:Arrastando3D) {
        $a = New-Object Windows.Media.Animation.DoubleAnimation $atual, ($atual + 360), (New-Object Windows.Duration ([TimeSpan]::FromSeconds(28)))
        $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a, 30)
        $rot.BeginAnimation($p, $a)
    }
}

# Arrastar para girar; volta a girar sozinho 2,5 s depois de soltar
$script:TimerVolta3D = New-Object Windows.Threading.DispatcherTimer
$script:TimerVolta3D.Interval = [TimeSpan]::FromMilliseconds(2500)
$script:TimerVolta3D.Add_Tick({ $this.Stop(); Set-Giro3D ($script:PaginaAtual -eq 'PagPC') })
$script:UI.Pc3DHost.Add_MouseLeftButtonDown({
    param($s, $e)
    $script:Arrastando3D = $true
    $script:X3D = $e.GetPosition($s).X
    $script:TimerVolta3D.Stop()
    Set-Giro3D $false
    [void]$s.CaptureMouse()
})
$script:UI.Pc3DHost.Add_MouseMove({
    param($s, $e)
    if (-not $script:Arrastando3D -or -not $script:Giro3D) { return }
    $x = $e.GetPosition($s).X
    $script:Giro3D.Angle += ($x - $script:X3D) * 0.6
    $script:X3D = $x
})
$script:UI.Pc3DHost.Add_MouseLeftButtonUp({
    param($s, $e)
    $script:Arrastando3D = $false
    $s.ReleaseMouseCapture()
    $script:TimerVolta3D.Start()
})
