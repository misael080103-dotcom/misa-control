# ================================================================
#  SEGUNDO PLANO (bandeja do Windows)
#  Fechar a janela não encerra: o Cloud Boost continua perto do
#  relógio cuidando do PC (memória automática, jogos, revisão,
#  medição dos ganhos), com a interface descarregada e quase sem
#  uso de processador. "Sair" no menu do ícone encerra de verdade.
# ================================================================
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$script:Saindo = $false

function Show-JanelaPrincipal {
    $w = $script:W
    if (-not $w.IsVisible) { $w.Show() }
    if ($w.WindowState -eq 'Minimized') { $w.WindowState = 'Normal' }
    # Traz para a frente mesmo quando outro programa está em foco
    $w.Topmost = $true; $w.Topmost = $false
    [void]$w.Activate()
    $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(1000)
    Set-PausaVisual $false
}
function Hide-ParaBandeja([bool]$Silencioso = $false) {
    $script:W.Hide()
    Set-PausaVisual $true
    $script:TimerUI.Interval = [TimeSpan]::FromMilliseconds(5000)
    if (-not $Silencioso -and (Get-Config 'bandeja_avisou' '0') -ne '1') {
        Set-Config 'bandeja_avisou' '1'
        try { $script:IconeBandeja.ShowBalloonTip(5000, 'O Cloud Boost continua aqui', 'Ele segue cuidando do PC em segundo plano (memória, jogos e ganhos). Para abrir: clique no ícone. Para sair: botão direito > Sair.', [System.Windows.Forms.ToolTipIcon]::Info) } catch {}
    }
    $script:TimerAlivio.Interval = [TimeSpan]::FromSeconds(8)
    $script:TimerAlivio.Stop(); $script:TimerAlivio.Start()
}
function Stop-MisaControl {
    $script:Saindo = $true
    try { $script:IconeBandeja.Visible = $false; $script:IconeBandeja.Dispose() } catch {}
    $script:W.Close()
}

# ---------------- Ícone e menu ----------------
$script:IconeBandeja = New-Object System.Windows.Forms.NotifyIcon
try {
    $ico = $script:IcoMarca; if (-not (Test-Path $ico)) { $ico = Join-Path $script:AppDir 'misa.ico' }
    if (Test-Path $ico) { $script:IconeBandeja.Icon = New-Object System.Drawing.Icon($ico, [System.Windows.Forms.SystemInformation]::SmallIconSize) } else { $script:IconeBandeja.Icon = [System.Drawing.SystemIcons]::Application }
} catch { $script:IconeBandeja.Icon = [System.Drawing.SystemIcons]::Application }
$script:IconeBandeja.Text = 'Cloud Boost'

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$menu.ShowImageMargin = $false
$itAbrir = $menu.Items.Add('Abrir o Cloud Boost')
$itAbrir.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$itAbrir.Add_Click({ Show-JanelaPrincipal })
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itModo = New-Object System.Windows.Forms.ToolStripMenuItem('Modo de desempenho')
$script:ItensModo = @{}
foreach ($k in $script:Modos.Keys) {
    $it = New-Object System.Windows.Forms.ToolStripMenuItem($script:Modos[$k].Nome)
    $it.Tag = $k
    $it.Add_Click({ Set-Modo ([string]$this.Tag) })
    [void]$itModo.DropDownItems.Add($it)
    $script:ItensModo[$k] = $it
}
[void]$menu.Items.Add($itModo)
$script:ItResfriar = New-Object System.Windows.Forms.ToolStripMenuItem 'Resfriar o PC'
$script:ItResfriar.Add_Click({ Set-Resfriamento (-not (Test-Resfriando)) })
[void]$menu.Items.Add($script:ItResfriar)
$itRam = $menu.Items.Add('Liberar memória agora')
$itRam.Add_Click({ Start-LimparRam $true $false })
$itLimpa = $menu.Items.Add('Limpeza rápida')
$itLimpa.Add_Click({ $script:UI.BtnRapLimpar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$itSair = $menu.Items.Add('Sair do Cloud Boost')
$itSair.Add_Click({ Stop-MisaControl })
# Marca o modo atual quando o menu abre
$menu.Add_Opening({
    $m = Get-ModoAtual
    foreach ($k in $script:ItensModo.Keys) { $script:ItensModo[$k].Checked = ($k -eq $m) }
})
$script:IconeBandeja.ContextMenuStrip = $menu
$script:IconeBandeja.Add_MouseClick({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Show-JanelaPrincipal } })
$script:IconeBandeja.Add_BalloonTipClicked({ Show-JanelaPrincipal })
if (-not $script:ModoTeste) { $script:IconeBandeja.Visible = $true }

# ---------------- Outro clique no atalho com o app já aberto ----------------
# A segunda cópia avisa por um sinal e sai; aqui a janela aparece.
$script:TimerSinal = New-Object Windows.Threading.DispatcherTimer
$script:TimerSinal.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerSinal.Add_Tick({
    if ($script:EvMostrar -and $script:EvMostrar.WaitOne(0)) { Show-JanelaPrincipal }
})
if ($script:EvMostrar) { $script:TimerSinal.Start() }
