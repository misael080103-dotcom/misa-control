# ================================================================
#  MARCA CLOUD BOOST
#  O ícone vem do misa.ico instalado pelo instalador do Cloud Boost. Pastas, tarefas e arquivos internos
#  continuam com o nome antigo (MisaControl) para não quebrar nada.
# ================================================================
# Cada versão do ícone tem o próprio arquivo (o antigo pode estar em uso pela bandeja ou pelo Explorer)
$script:IcoMarca = $null
# Ícone novo (o misa.ico que o instalador do Cloud Boost coloca na pasta do app)
$script:IcoMarcaSha = '1511C07FA76CB8F8A7D9FD7752EED73AF1E7F0BB55E85EE8DCE21FA87DD7636D'
function Install-IconeMarca {
    try {
        # O ícone vem do arquivo instalado (sem ícone embutido no script: antivírus desconfiam disso)
        $id = $script:IcoMarcaSha.Substring(0, 8).ToLower()
        $script:IcoMarca = Join-Path $script:DataDir ('cloudboost_' + $id + '.ico')
        if (-not (Test-Path -LiteralPath $script:IcoMarca)) {
            $src = Join-Path $script:AppDir 'misa.ico'
            $ok = $false
            try { $ok = ((Test-Path -LiteralPath $src) -and (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq $script:IcoMarcaSha) } catch {}
            if ($ok) { Copy-Item -LiteralPath $src -Destination $script:IcoMarca -Force }
            else {
                # Instalação antiga sem o ícone novo: usa o que já existir
                $velho = [string](Get-Config 'marca_ico' '')
                if ($velho -and (Test-Path -LiteralPath $velho)) { $script:IcoMarca = $velho } else { $script:IcoMarca = $src }
                return
            }
        }
        # Ícone mudou: atalhos e "Aplicativos instalados" passam a usar o novo
        if ((Get-Config 'marca_ico' '') -ne $script:IcoMarca) {
            $sh = New-Object -ComObject WScript.Shell
            foreach ($p in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
                $lnk = Join-Path $p 'Cloud Boost.lnk'
                if (Test-Path -LiteralPath $lnk) { $l = $sh.CreateShortcut($lnk); $l.IconLocation = $script:IcoMarca + ',0'; $l.Save() }
            }
            $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl'
            if (Test-Path $k) { Set-ItemProperty -Path $k -Name 'DisplayIcon' -Value $script:IcoMarca -ErrorAction SilentlyContinue }
            # Apaga os ícones antigos que não estiverem em uso
            foreach ($f in @(Get-ChildItem -LiteralPath $script:DataDir -Filter 'cloudboost*.ico' -ErrorAction SilentlyContinue)) {
                if ($f.FullName -ne $script:IcoMarca) { try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop } catch {} }
            }
            Set-Config 'marca_ico' $script:IcoMarca
        }
    } catch {
        Write-ErroLog ('Ícone da marca: ' + $_.Exception.Message)
        if (-not $script:IcoMarca -or -not (Test-Path -LiteralPath $script:IcoMarca)) { $script:IcoMarca = Join-Path $script:AppDir 'misa.ico' }
    }
}
# Uma vez: atalhos, "Aplicativos instalados" e desinstalador passam a se chamar Cloud Boost
function Update-MarcaInstalada {
    if ((Get-Config 'marca_atalhos' '') -eq '1') { return }
    try {
        $sh = New-Object -ComObject WScript.Shell
        foreach ($p in @([Environment]::GetFolderPath('Desktop'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))) {
            $velho = Join-Path $p 'Misa Control.lnk'; $novo = Join-Path $p 'Cloud Boost.lnk'
            if (-not (Test-Path -LiteralPath $velho)) { continue }
            $l = $sh.CreateShortcut($velho)
            $n = $sh.CreateShortcut($novo)
            $n.TargetPath = $l.TargetPath; $n.Arguments = $l.Arguments; $n.WorkingDirectory = $l.WorkingDirectory
            $n.IconLocation = $script:IcoMarca + ',0'; $n.Description = 'Cloud Boost - otimizador do Windows'
            $n.Save()
            if (Test-Path -LiteralPath $novo) { Remove-Item -LiteralPath $velho -Force -ErrorAction SilentlyContinue }
        }
        $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\MisaControl'
        if (Test-Path $k) {
            Set-ItemProperty -Path $k -Name 'DisplayName' -Value 'Cloud Boost' -ErrorAction SilentlyContinue
            Set-ItemProperty -Path $k -Name 'DisplayIcon' -Value $script:IcoMarca -ErrorAction SilentlyContinue
        }
        # O desinstalador instalado passa a apagar também o atalho novo
        $des = Join-Path $script:AppDir 'Desinstalar.ps1'
        if (Test-Path $des) {
            $t = [IO.File]::ReadAllText($des)
            $velhaLinha = "Remove-Item -LiteralPath (Join-Path `$p 'Misa Control.lnk') -Force"
            if ($t.Contains($velhaLinha) -and -not $t.Contains('Cloud Boost.lnk')) {
                $t = $t.Replace($velhaLinha, $velhaLinha + "`r`n    Remove-Item -LiteralPath (Join-Path `$p 'Cloud Boost.lnk') -Force")
                [IO.File]::WriteAllText($des, $t, (New-Object Text.UTF8Encoding $true))
            }
        }
        Set-Config 'marca_atalhos' '1'
        Write-Log 'INFO' 'Marca Cloud Boost: atalhos, ícone e desinstalador atualizados'
    } catch { Write-ErroLog ('Marca nos atalhos: ' + $_.Exception.Message) }
}

# ---------- Abrir sem piscar janela do PowerShell ----------
# As tarefas que abrem o app como administrador chamavam o powershell.exe direto,
# e o Windows mostra a janela preta por um instante. Um iniciador .vbs abre já escondido.
$script:VbsIniciar = Join-Path $script:AppDir 'iniciar.vbs'
$script:VbsTexto = @'
' Abre o Cloud Boost sem mostrar nenhuma janela do PowerShell
Set sh = CreateObject("WScript.Shell")
pasta = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
extra = ""
If WScript.Arguments.Count > 0 Then extra = " " & WScript.Arguments(0)
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & pasta & "\MisaControl.ps1""" & extra, 0, False
'@
function Update-TarefasSemJanela {
    if ((Get-Config 'tarefas_vbs' '') -eq '1') { return }
    if (-not (Test-Admin)) { return }
    try {
        if (-not (Test-Path -LiteralPath $script:VbsIniciar)) { [IO.File]::WriteAllText($script:VbsIniciar, $script:VbsTexto, [Text.Encoding]::ASCII) }
        $mudou = 0
        foreach ($t in @(@('Misa Control', ''), @('Misa Control - Iniciar com o Windows', ' -Bandeja'))) {
            $tf = Get-ScheduledTask -TaskPath '\Misa\' -TaskName $t[0] -ErrorAction SilentlyContinue
            if (-not $tf) { continue }
            $a = @($tf.Actions)[0]
            if ($a -and [string]$a.Execute -match 'wscript') { continue }
            $arg = '"' + $script:VbsIniciar + '"' + $t[1]
            $nova = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument $arg -WorkingDirectory $script:AppDir
            Set-ScheduledTask -TaskPath '\Misa\' -TaskName $t[0] -Action $nova -ErrorAction Stop | Out-Null
            $mudou++
        }
        Set-Config 'tarefas_vbs' '1'
        if ($mudou) { Write-Log 'INFO' ('Abertura sem janela do PowerShell: ' + $mudou + ' tarefa(s) atualizada(s)') }
    } catch { Write-ErroLog ('Tarefas sem janela: ' + $_.Exception.Message) }
}
Install-IconeMarca
