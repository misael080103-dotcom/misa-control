# ================================================================
#  DRIVERS: lista os principais, procura atualizações OFICIAIS no
#  Windows Update (canal da Microsoft e dos fabricantes) e instala
#  com ponto de restauração antes. Também roda na revisão semanal.
# ================================================================
$script:ArqDrvAuto = Join-Path $env:ProgramData 'MisaControl\drivers_auto.txt'
$script:ArqDrvUltima = Join-Path $env:ProgramData 'MisaControl\ultima_drivers.txt'
$script:DrvSync = [hashtable]::Synchronized(@{ Fase = '' })
$script:DrvBuscando = $false
$script:DrvAchados = @()

$script:WorkDrvLista = {
    param($a)
    $r = @{ Lista = @(); Gpu = $null; Problemas = @(); VideoBasico = $false; AudioGenerico = @() }
    # Dispositivos com erro no Gerenciador de Dispositivos (o mesmo código do ponto de exclamação amarelo)
    foreach ($e in @(Get-CimInstance Win32_PnPEntity -ErrorAction SilentlyContinue | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 45 })) {
        $r.Problemas += @{ Nome = [string]$(if ($e.Name) { $e.Name } else { $e.DeviceID }); Codigo = [int]$e.ConfigManagerErrorCode; Classe = [string]$e.PNPClass }
    }
    $classes = @{ DISPLAY = 'Vídeo'; NET = 'Rede'; MEDIA = 'Som'; BLUETOOTH = 'Bluetooth'; SCSIADAPTER = 'Armazenamento'; HDC = 'Armazenamento'; CAMERA = 'Câmera'; IMAGE = 'Câmera'; BIOMETRIC = 'Biometria'; FIRMWARE = 'BIOS' }
    $vistos = @{}
    foreach ($d in @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)) {
        $c = ([string]$d.DeviceClass).ToUpper()
        if (-not $classes.ContainsKey($c)) { continue }
        $n = [string]$d.DeviceName
        if (-not $n -or $vistos.ContainsKey($n)) { continue }
        if ($c -eq 'DISPLAY' -and $n -match 'Microsoft Basic Display') { $r.VideoBasico = $true }
        if ($n -match 'WAN Miniport|Kernel Debug|Teredo|Virtual|Hyper-V|Personal Area|RAS Async|Wi-Fi Direct|Remote|Microsoft Basic|IP-HTTPS|6to4') { continue }
        if ($c -eq 'MEDIA' -and [string]$d.DriverProviderName -match '^Microsoft' -and $n -match 'USB Audio') { $r.AudioGenerico += $n }
        $vistos[$n] = 1
        $data = $null; try { $data = [datetime]$d.DriverDate } catch {}
        $r.Lista += @{ Nome = $n; Classe = $classes[$c]; Fab = [string]$d.Manufacturer; Prov = [string]$d.DriverProviderName; Versao = [string]$d.DriverVersion; Data = $data }
        if ($c -eq 'DISPLAY') { if (-not $r.Gpu -or $n -match 'NVIDIA|GeForce|Radeon|Arc') { $r.Gpu = $n } }
    }
    return $r
}
$script:WorkDrvBuscar = {
    param($a)
    $r = @{ Lista = @(); Erro = $null }
    try {
        $sess = New-Object -ComObject Microsoft.Update.Session
        $sess.ClientApplicationID = 'Misa Control'
        $se = $sess.CreateUpdateSearcher()
        $res = $se.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        for ($i = 0; $i -lt $res.Updates.Count; $i++) {
            $u = $res.Updates.Item($i)
            $r.Lista += @{ Id = [string]$u.Identity.UpdateID; Titulo = [string]$u.Title; Classe = [string]$u.DriverClass; Fab = [string]$u.DriverManufacturer; Data = $u.DriverVerDate; Tam = [double]$u.MaxDownloadSize }
        }
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}
$script:WorkDrvInstalar = {
    param($a)
    $r = @{ N = 0; Falhas = 0; Reiniciar = $false; Erro = $null }
    try {
        $sess = New-Object -ComObject Microsoft.Update.Session
        $sess.ClientApplicationID = 'Misa Control'
        $a.Sync.Fase = 'conferindo'
        $res = $sess.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        $coll = New-Object -ComObject Microsoft.Update.UpdateColl
        for ($i = 0; $i -lt $res.Updates.Count; $i++) {
            $u = $res.Updates.Item($i)
            if ($a.Ids -contains [string]$u.Identity.UpdateID) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$coll.Add($u) }
        }
        if ($coll.Count -eq 0) { return $r }
        $a.Sync.Fase = 'baixando'
        $dl = $sess.CreateUpdateDownloader(); $dl.Updates = $coll; [void]$dl.Download()
        $a.Sync.Fase = 'instalando'
        $in = $sess.CreateUpdateInstaller(); $in.Updates = $coll
        $rr = $in.Install()
        for ($i = 0; $i -lt $coll.Count; $i++) { $rc = $rr.GetUpdateResult($i).ResultCode; if ($rc -eq 2 -or $rc -eq 3) { $r.N++ } else { $r.Falhas++ } }
        $r.Reiniciar = [bool]$rr.RebootRequired
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

# Ícone girando enquanto trabalha
function Set-DrvGirando([bool]$Ligar) {
    $rt = $script:UI.DrvIaIcone.RenderTransform
    if ($rt.IsFrozen) { $rt = New-Object Windows.Media.RotateTransform 0; $script:UI.DrvIaIcone.RenderTransform = $rt }
    if ($Ligar) {
        $a = New-Anim 0 360 1100; $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    } else { $rt.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null) }
}

$script:IconesClasse = @{ 'Vídeo' = 0xE7F4; 'Rede' = 0xE701; 'Som' = 0xE767; 'Bluetooth' = 0xE702; 'Armazenamento' = 0xEDA2; 'Câmera' = 0xE722; 'Biometria' = 0xE928; 'BIOS' = 0xE950 }
$script:OrdemClasse = @{ 'Vídeo' = 1; 'Som' = 2; 'Rede' = 3; 'Bluetooth' = 4; 'Armazenamento' = 5; 'Câmera' = 6; 'Biometria' = 7; 'BIOS' = 8 }
function Get-SeloDriver($d) {
    if (-not $d.Data) { return @('Sem data', '#22262E', '#9AA2AF') }
    if ($d.Prov -match '^Microsoft' -and $d.Data.Year -le 2006) { return @('Padrão do Windows', '#22262E', '#9AA2AF') }
    $anos = ((Get-Date) - $d.Data).TotalDays / 365
    if ($anos -lt 2) { return @('Em dia', '#16291F', '#3DD68C') }
    if ($anos -lt 4) { return @('Pode ter mais novo', '#1B2836', '#5AA9F0') }
    return @('Antigo', '#2B2410', '#F0B429')
}
function Render-DrvLista($r) {
    $p = $script:UI.DrvLista
    $p.Children.Clear()
    $script:DrvLidos = $r
    if (-not $r -or $r.Lista.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Não consegui ler a lista de drivers.' 13 'Normal' '#8B93A1')); return }
    $lista = @($r.Lista | Sort-Object { $script:OrdemClasse[$_.Classe] }, { $_.Nome })
    $i = 0
    foreach ($d in $lista) {
        if ($i -gt 0) { [void]$p.Children.Add((New-Separador)) }
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,6,0,6'
        foreach ($w in @('Auto', '*', 'Auto')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
        $cod = $script:IconesClasse[$d.Classe]; if (-not $cod) { $cod = 0xE964 }
        $ic = New-Object Windows.Controls.Border; $ic.Width = 36; $ic.Height = 36; $ic.CornerRadius = '10'; $ic.Background = Brush '#20242B'; $ic.Margin = '0,0,14,0'
        $t = New-Icone $cod 16 '#E5B256'; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; $ic.Child = $t
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $topo = New-Object Windows.Controls.WrapPanel
        $nm = New-Tb $d.Nome 13.5 'SemiBold'; $nm.Margin = '0,0,8,0'
        [void]$topo.Children.Add($nm); [void]$topo.Children.Add((New-Selo $d.Classe '#22262E' '#9AA2AF'))
        [void]$sp.Children.Add($topo)
        $dt = '-'; if ($d.Data) { $dt = $d.Data.ToString('dd/MM/yyyy') }
        $fab = $d.Prov; if (-not $fab) { $fab = $d.Fab }
        $l2 = New-Tb ("{0}  ·  versão {1}  ·  {2}" -f $fab, $d.Versao, $dt) 12 'Normal' '#8B93A1'; $l2.Margin = '0,3,0,0'
        [void]$sp.Children.Add($l2)
        $sl = Get-SeloDriver $d
        $selo = New-Selo $sl[0] $sl[1] $sl[2]; $selo.Margin = '12,0,0,0'
        [Windows.Controls.Grid]::SetColumn($sp, 1); [Windows.Controls.Grid]::SetColumn($selo, 2)
        [void]$g.Children.Add($ic); [void]$g.Children.Add($sp); [void]$g.Children.Add($selo)
        [void]$p.Children.Add($g)
        $i++
    }
    # Vídeo: os fabricantes publicam versões mais novas no site antes de chegar ao Windows Update
    $b = $script:UI.BtnDrvSite
    $b.Visibility = 'Collapsed'
    if ($r.Gpu -match 'NVIDIA|GeForce') { $b.Content = 'NVIDIA App (vídeo)'; $b.Tag = 'https://www.nvidia.com/pt-br/software/nvidia-app/'; $b.Visibility = 'Visible' }
    elseif ($r.Gpu -match 'Radeon|AMD') { $b.Content = 'AMD Adrenalin (vídeo)'; $b.Tag = 'https://www.amd.com/pt/support/download/drivers.html'; $b.Visibility = 'Visible' }
    elseif ($r.Gpu -match 'Intel') { $b.Content = 'Assistente da Intel (vídeo)'; $b.Tag = 'https://www.intel.com.br/content/www/br/pt/support/detect.html'; $b.Visibility = 'Visible' }
}
# Códigos do Gerenciador de Dispositivos, em português simples
$script:CodigosDispositivo = @{
    1 = 'não está configurado direito'; 3 = 'driver corrompido ou faltou memória'; 10 = 'não consegue iniciar'
    12 = 'conflito de recursos com outro dispositivo'; 14 = 'precisa reiniciar o PC'; 18 = 'precisa reinstalar o driver'
    19 = 'configuração com problema no registro'; 21 = 'está sendo removido'; 22 = 'desativado (alguém desligou)'
    24 = 'sem driver ou não está presente'; 28 = 'sem driver instalado'; 31 = 'o driver não carregou'
    32 = 'o serviço do driver está desativado'; 37 = 'o driver falhou ao iniciar'; 39 = 'driver corrompido ou faltando'
    43 = 'o Windows parou o dispositivo porque ele relatou um problema'; 48 = 'driver bloqueado por incompatibilidade'
    52 = 'o Windows não conseguiu verificar a assinatura do driver'
}
function Add-LinhaSaude($Painel, [string]$Titulo, [string]$Texto, [string]$Cor, [int]$Icone) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
    foreach ($w in @('Auto', '*')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = $w; $g.ColumnDefinitions.Add($c) }
    $ic = New-Icone $Icone 16 $Cor; $ic.Margin = '0,2,12,0'; $ic.VerticalAlignment = 'Top'
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Tb $Titulo 13.5 'SemiBold'; $t1.TextWrapping = 'Wrap'
    [void]$sp.Children.Add($t1)
    if ($Texto) { $t2 = New-Tb $Texto 12 'Normal' '#8B93A1'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'; [void]$sp.Children.Add($t2) }
    [Windows.Controls.Grid]::SetColumn($sp, 1)
    [void]$g.Children.Add($ic); [void]$g.Children.Add($sp)
    [void]$Painel.Children.Add($g)
}
function Render-DrvSaude($r) {
    $p = $script:UI.DrvSaude; $p.Children.Clear()
    if (-not $r) { [void]$p.Children.Add((New-Tb 'Não consegui ler os dispositivos.' 13 'Normal' '#8B93A1')); return }
    $n = 0
    # Mesmo nome e mesmo código viram uma linha só ("2 dispositivos")
    foreach ($grp in @($r.Problemas | Group-Object { $_.Nome + '|' + $_.Codigo } | Sort-Object { $_.Group[0].Codigo -eq 22 }, { $_.Group[0].Nome })) {
        $e = $grp.Group[0]
        $txt = $script:CodigosDispositivo[$e.Codigo]; if (-not $txt) { $txt = 'o Windows marcou um problema' }
        $cor = '#F0B429'; if ($e.Codigo -eq 22) { $cor = '#8B93A1' }
        $nome = $e.Nome; if ($grp.Count -gt 1) { $nome += ' (' + $grp.Count + ' dispositivos)' }
        $fazer = ''
        if ($e.Codigo -in @(10, 18, 24, 28, 31, 37, 39)) {
            $fazer = ' O que fazer: reinstale o driver ou o programa que trouxe esse dispositivo (a versão mais nova, do site oficial). Se não usa mais, desinstale.'
            if ($e.Nome -match 'Virtual|VB-Audio|Voicemeeter|VB-Cable') { $fazer += ' Drivers de áudio virtual antigos costumam ser barrados pela Integridade de memória do Windows: a versão nova resolve.' }
        } elseif ($e.Codigo -in @(48, 52)) {
            $fazer = ' O que fazer: o Windows bloqueou esse driver por segurança. Procure a versão nova no site do fabricante; não desligue a proteção para forçar.'
        } elseif ($e.Codigo -eq 14) { $fazer = ' O que fazer: reinicie o PC.' }
        Add-LinhaSaude $p $nome ('Código ' + $e.Codigo + ': ' + $txt + '.' + $fazer) $cor 0xE7BA
        $n++
    }
    if ($r.VideoBasico) {
        Add-LinhaSaude $p 'Vídeo usando o driver básico da Microsoft' 'A placa de vídeo está sem o driver do fabricante: a tela fica lenta e jogos e vídeos sofrem. Use "Procurar atualizações" ou o site do fabricante.' '#F0616D' 0xE7F4
        $n++
    }
    foreach ($a in @($r.AudioGenerico)) {
        Add-LinhaSaude $p ($a + ': driver genérico do Windows') 'Funciona, mas para tocar e gravar com pouca latência na DAW o certo é o driver ASIO do fabricante da interface de áudio.' '#5AA9F0' 0xE767
        $n++
    }
    if ($n -eq 0) { Add-LinhaSaude $p 'Todos os dispositivos funcionando' 'Nenhum aviso no Gerenciador de Dispositivos, e vídeo e som com drivers de fabricante.' '#3DD68C' 0xE73E }
    $script:DrvProblemas = @($r.Problemas | Where-Object { $_.Codigo -ne 22 }).Count + [int]$r.VideoBasico
}
$script:UI.BtnDrvGerenciador.Add_Click({ try { Start-Process 'devmgmt.msc' } catch {} })
$script:UI.BtnDrvSite.Add_Click({ try { Start-Process ([string]$this.Tag) } catch {} })

function Get-ResumoDrivers {
    $r = $script:DrvLidos
    if (-not $r) { return '' }
    $antigos = @($r.Lista | Where-Object { (Get-SeloDriver $_)[0] -eq 'Antigo' })
    $txt = "Seu PC tem $($r.Lista.Count) drivers principais"
    if ($script:DrvProblemas -gt 0) { $txt += "; $($script:DrvProblemas) dispositivo(s) com aviso no Gerenciador de Dispositivos" }
    if ($antigos.Count -gt 0) { $txt += "; $($antigos.Count) com mais de 4 anos (" + (($antigos | Select-Object -First 2 | ForEach-Object { $_.Nome }) -join ', ') + ')' }
    return $txt + '.'
}
function Load-Drivers {
    $script:UI.TxtDrvIa.Text = 'Lendo os drivers do seu PC...'
    Update-DrvSemanal
    Start-Async -Work $script:WorkDrvLista -Done {
        param($r)
        Render-DrvLista $r
        Render-DrvSaude $r
        Start-DrvBusca
    }
}
function Start-DrvBusca {
    if ($script:DrvBuscando) { return }
    $script:DrvBuscando = $true
    $o = $script:UI
    $o.BtnDrvBuscar.IsEnabled = $false; $o.BtnDrvInstalar.Visibility = 'Collapsed'
    $o.TxtDrvIa.Text = (Get-ResumoDrivers) + ' Agora estou procurando atualizações oficiais no Windows Update (pode levar 1 ou 2 minutos)...'
    Set-DrvGirando $true
    Start-Async -Work $script:WorkDrvBuscar -Done {
        param($r)
        $script:DrvBuscando = $false
        $o = $script:UI
        Set-DrvGirando $false
        $o.BtnDrvBuscar.IsEnabled = $true
        $res = Get-ResumoDrivers
        if (-not $r -or $r.Erro) {
            $o.TxtDrvIa.Text = "$res Não consegui falar com o Windows Update agora (sem internet ou o serviço está ocupado). Tente de novo daqui a pouco."
            $o.DrvAtualCard.Visibility = 'Collapsed'
            return
        }
        $script:DrvAchados = @($r.Lista)
        Set-Config 'drv_verificado' (Get-Date).ToString('dd/MM/yyyy HH:mm')
        if ($script:DrvAchados.Count -eq 0) {
            $extra = ''; if ($res -match 'mais de 4 anos') { $extra = ' Os mais antigos são os mais novos que o fabricante publicou para o seu modelo: estão certos assim.' }
            $o.TxtDrvIa.Text = "$res Tudo em dia: não há nenhuma atualização oficial de driver para o seu PC agora.$extra"
            $o.DrvAtualCard.Visibility = 'Collapsed'
        } else {
            $o.TxtDrvIa.Text = "$res Encontrei $($script:DrvAchados.Count) atualização(ões) oficial(is) de driver. Marque o que quer instalar e clique em Atualizar."
            Render-DrvAchados
            $o.DrvAtualCard.Visibility = 'Visible'
            $o.BtnDrvInstalar.Visibility = 'Visible'
        }
    }
}
$script:DrvChecks = @{}
function Render-DrvAchados {
    $p = $script:UI.DrvAtualizacoes
    $p.Children.Clear(); $script:DrvChecks = @{}
    foreach ($u in $script:DrvAchados) {
        $ck = New-Object Windows.Controls.CheckBox
        $ck.Style = $script:W.FindResource('Marca'); $ck.IsChecked = $true; $ck.Margin = '0,4,0,8'
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Tb $u.Titulo 13.5 'SemiBold'))
        $det = @()
        if ($u.Classe) { $det += $u.Classe }
        if ($u.Fab) { $det += $u.Fab }
        if ($u.Data) { try { $det += ([datetime]$u.Data).ToString('dd/MM/yyyy') } catch {} }
        if ($u.Tam -gt 0) { $det += (Format-Bytes $u.Tam) }
        $d = New-Tb ($det -join '  ·  ') 12 'Normal' '#8B93A1'; $d.Margin = '0,2,0,0'
        [void]$sp.Children.Add($d)
        $ck.Content = $sp
        $script:DrvChecks[$u.Id] = $ck
        [void]$p.Children.Add($ck)
    }
}
$script:UI.BtnDrvBuscar.Add_Click({ Start-DrvBusca })
$script:UI.BtnDrvInstalar.Add_Click({
    $ids = @($script:DrvChecks.Keys | Where-Object { $script:DrvChecks[$_].IsChecked })
    if ($ids.Count -eq 0) { Avisar 'Marque pelo menos uma atualização.' 'Nada selecionado' 'aviso'; return }
    $nomes = @($script:DrvAchados | Where-Object { $ids -contains $_.Id } | ForEach-Object { '•  ' + $_.Titulo })
    if (-not (Confirmar (($nomes -join "`n") + "`n`nAntes eu crio um ponto de restauração. Se algum driver der problema, dá para voltar.") ("Instalar {0} driver(s)?" -f $ids.Count) 'Instalar')) { return }
    $script:DrvIds = $ids
    $o = $script:UI
    $o.BtnDrvInstalar.IsEnabled = $false; $o.BtnDrvBuscar.IsEnabled = $false
    $o.TxtDrvIa.Text = 'Criando o ponto de restauração...'
    Set-DrvGirando $true
    Start-PontoRestauracao 'Misa Control - antes de atualizar drivers' {
        param($ok)
        $script:DrvSync.Fase = 'conferindo'
        $script:TimerDrv.Start()
        Start-Async -Work $script:WorkDrvInstalar -Arg @{ Ids = $script:DrvIds; Sync = $script:DrvSync } -Done {
            param($r)
            $script:TimerDrv.Stop()
            $o = $script:UI
            Set-DrvGirando $false
            $o.BtnDrvInstalar.IsEnabled = $true; $o.BtnDrvBuscar.IsEnabled = $true
            if (-not $r -or $r.Erro) {
                $msg = 'O Windows Update não conseguiu instalar agora.'; if ($r -and $r.Erro) { $msg += ' (' + $r.Erro + ')' }
                $o.TxtDrvIa.Text = $msg
                Write-ErroLog ('Drivers: ' + $msg)
                return
            }
            Write-Historico 'Drivers atualizados' ("{0} instalados" -f $r.N)
            $txt = "Pronto: $($r.N) driver(s) atualizado(s)."
            if ($r.Falhas -gt 0) { $txt += " $($r.Falhas) não instalaram (o Windows tenta de novo sozinho depois)." }
            $o.TxtDrvIa.Text = $txt
            Show-Toast $txt
            $o.DrvAtualCard.Visibility = 'Collapsed'; $o.BtnDrvInstalar.Visibility = 'Collapsed'
            Start-Async -Work $script:WorkDrvLista -Done { param($x); Render-DrvLista $x }
            if ($r.Reiniciar) {
                if (Confirmar 'Alguns drivers só passam a valer depois de reiniciar o PC. Salve o que estiver aberto antes.' 'Reiniciar agora?' 'Reiniciar' 'Depois') { Restart-Computer -Force }
            }
        }
    }
})
$script:TimerDrv = New-Object Windows.Threading.DispatcherTimer
$script:TimerDrv.Interval = [TimeSpan]::FromMilliseconds(500)
$script:TimerDrv.Add_Tick({
    $f = @{ conferindo = 'Conferindo as atualizações...'; baixando = 'Baixando os drivers do Windows Update...'; instalando = 'Instalando os drivers... (a tela pode piscar um instante, é normal)' }[[string]$script:DrvSync.Fase]
    if ($f) { $script:UI.TxtDrvIa.Text = $f }
})

# Atualização semanal automática (junto com a revisão semanal)
function Update-DrvSemanal {
    $o = $script:UI
    $ligado = $false
    try { $ligado = ((Test-Path -LiteralPath $script:ArqDrvAuto) -and ([string](Get-Content -LiteralPath $script:ArqDrvAuto -TotalCount 1)).Trim() -eq '1') } catch {}
    $o.ChkDrvSemanal.IsChecked = ($ligado -and (Test-Semanal))
    $txt = ''
    try {
        if (Test-Path -LiteralPath $script:ArqDrvUltima) {
            $l = ([string](Get-Content -LiteralPath $script:ArqDrvUltima -TotalCount 1)).Split('|')
            $txt = "Última verificação automática: $($l[0]) · $($l[1]) driver(s) instalado(s)."
        }
    } catch {}
    $v = Get-Config 'drv_verificado' ''
    if (-not $txt -and $v) { $txt = "Última verificação: $v." }
    $o.TxtDrvUltima.Text = $txt
}
$script:UI.ChkDrvSemanal.Add_Click({
    $pasta = Split-Path -Parent $script:ArqDrvAuto
    if (-not (Test-Path $pasta)) { New-Item -ItemType Directory -Path $pasta -Force | Out-Null }
    if ($this.IsChecked) {
        Set-Content -LiteralPath $script:ArqDrvAuto -Value '1'
        try { Register-Semanal $true; [void](Test-Semanal $true) } catch { Set-Status ('Erro: ' + $_.Exception.Message) }
        if ($script:Visitado['PagManut']) { $script:UI.ChkSemanal.IsChecked = (Test-Semanal $true) }
        Show-Toast 'Toda semana, com o PC parado, eu procuro e instalo as atualizações oficiais de drivers.'
    } else {
        Set-Content -LiteralPath $script:ArqDrvAuto -Value '0'
        Show-Toast 'Drivers não são mais atualizados sozinhos. A revisão semanal continua.' 'info'
    }
    Update-DrvSemanal
})
