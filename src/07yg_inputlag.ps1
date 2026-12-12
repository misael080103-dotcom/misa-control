# ================================================================
#  INPUT LAG (página própria)
#  Os ajustes de atraso de entrada à vista, separados em Mouse, Teclado e
#  Tela e sistema. As chaves usam os mesmos ajustes das Otimizações (ligar
#  aqui aparece ligado lá). Mais a taxa de atualização da tela no máximo.
# ================================================================
$script:GruposInputLag = @(
    @{ T = 'Mouse'; Ids = @('mouse_accel', 'mouse_fila') },
    @{ T = 'Teclado'; Ids = @('teclado_rapido', 'teclas_aderencia') },
    @{ T = 'Tela e sistema'; Ids = @('fse', 'hags', 'gamedvr', 'modo_jogo', 'janela_otimizada', 'win32prio', 'prioridade_jogos', 'responsividade', 'power_throttling') }
)

function Show-InputLag {
    $o = $script:UI
    Update-TaxaTela
    $p = $o.InputLagPainel; $p.Children.Clear()
    foreach ($gr in $script:GruposInputLag) {
        $tws = @($gr.Ids | ForEach-Object { Get-Tweak $_ } | Where-Object { $_ })
        if (-not $tws.Count) { continue }
        $card = New-Card
        $lista = New-Object Windows.Controls.StackPanel
        $ligados = @($tws | Where-Object { Test-Tweak $_ }).Count
        $cab = New-Object Windows.Controls.DockPanel
        $cont = New-Tb ('{0} de {1} ligados' -f $ligados, $tws.Count) 12 'SemiBold' $(if ($ligados -eq $tws.Count) { '#3DD68C' } else { '#8B93A1' })
        [Windows.Controls.DockPanel]::SetDock($cont, 'Right'); $cont.VerticalAlignment = 'Center'
        $tit = New-Object Windows.Controls.TextBlock; $tit.Text = $gr.T; $tit.Style = $script:W.FindResource('Secao')
        [void]$cab.Children.Add($cont); [void]$cab.Children.Add($tit)
        [void]$lista.Children.Add($cab)
        foreach ($t in $tws) {
            [void]$lista.Children.Add((New-Separador))
            $g = New-Linha
            $esq = New-Object Windows.Controls.StackPanel; $esq.Margin = '0,0,24,0'
            [void]$esq.Children.Add((New-Tb $t.Nome 14.5 'SemiBold'))
            $d = New-Tb $t.Desc 12.5 'Normal' '#8B93A1'; $d.Margin = '0,4,0,0'; $d.TextWrapping = 'Wrap'
            [void]$esq.Children.Add($d)
            $tg = New-Object Windows.Controls.CheckBox
            $tg.Style = $script:W.FindResource('Toggle'); $tg.VerticalAlignment = 'Center'; $tg.Tag = $t.Id
            $tg.IsChecked = (Test-Tweak $t)
            $tg.Add_Click({
                $tw = Get-Tweak $this.Tag
                if ($this.IsChecked -and $tw.Risco -and -not (Confirmar $tw.Risco ('Ligar "' + $tw.Nome + '"?') 'Ligar mesmo assim')) { $this.IsChecked = $false; return }
                try {
                    if ($this.IsChecked) { Invoke-Tweak $tw; Set-Status ('Aplicado: ' + $tw.Nome) } else { Undo-Tweak $tw; Set-Status ('Desfeito: ' + $tw.Nome) }
                } catch { Set-Status ('Erro: ' + $_.Exception.Message) }
                $this.IsChecked = (Test-Tweak $tw)
                # Mantém a página Otimizações em dia
                if ($script:ToggleTweak -and $script:ToggleTweak[$tw.Id]) { $script:ToggleTweak[$tw.Id].IsChecked = $this.IsChecked }
                Update-Score | Out-Null
                if ($tw.Reiniciar) { Set-Status ($script:UI.TxtStatus.Text + '  (reinicie para valer)') }
            })
            [Windows.Controls.Grid]::SetColumn($tg, 1)
            [void]$g.Children.Add($esq); [void]$g.Children.Add($tg)
            [void]$lista.Children.Add($g)
        }
        $card.Child = $lista
        [void]$p.Children.Add($card)
    }
}

# Taxa de atualização: a tela pode estar abaixo do que aceita (muita gente joga a 60 Hz sem saber)
function Update-TaxaTela {
    $o = $script:UI
    $i = $null; try { $i = [Misa.Tela]::Info() } catch {}
    if (-not $i -or $i[0] -le 0) { $o.TxtHz.Text = 'Não consegui ler a taxa de atualização desta tela.'; $o.BtnHzMax.Visibility = 'Collapsed'; return }
    $o.TxtHzTitulo.Text = ('Taxa de atualização: {0} Hz' -f $i[0])
    if ($i[1] -gt $i[0]) {
        $o.TxtHz.Text = ('A sua tela aceita até {0} Hz nesta resolução ({1}×{2}), mas está em {3} Hz. Usar o máximo é o ajuste de input lag que mais se sente: a imagem atualiza mais vezes por segundo e cada movimento aparece antes.' -f $i[1], $i[2], $i[3], $i[0])
        $o.TxtHz.Foreground = Brush '#F0B429'
        $o.BtnHzMax.Content = ('Usar {0} Hz' -f $i[1]); $o.BtnHzMax.Tag = $i[1]; $o.BtnHzMax.Visibility = 'Visible'
    } else {
        $o.TxtHz.Text = ('A tela já está na taxa máxima que aceita nesta resolução ({0}×{1}).' -f $i[2], $i[3])
        $o.TxtHz.Foreground = Brush '#3DD68C'
        $o.BtnHzMax.Visibility = 'Collapsed'
    }
}

$script:UI.BtnHzMax.Add_Click({
    $novo = [int]$this.Tag
    $antes = 0; try { $antes = ([Misa.Tela]::Info())[0] } catch {}
    $r = -1; try { $r = [Misa.Tela]::Definir($novo) } catch {}
    if ($r -eq 0) {
        [void](Add-Diario 'Tela' 'Taxa de atualização' 'Trocada' ([string]$antes + ' Hz') ([string]$novo + ' Hz') 'ok' $null 'Para voltar: Configurações > Sistema > Tela > Tela avançada.')
        Show-Toast ('Tela em ' + $novo + ' Hz.') 'sucesso'
        Write-Log 'INFO' ('Taxa de atualização: ' + $antes + ' -> ' + $novo + ' Hz')
    } else { Show-Toast 'O Windows não aceitou essa taxa nesta tela.' 'erro'; Write-Log 'AVISO' ('Taxa de atualização: ChangeDisplaySettings devolveu ' + $r) }
    Update-TaxaTela
})
