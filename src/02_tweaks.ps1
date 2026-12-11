# ================================================================
#  CATÁLOGO DE AJUSTES
#  Ganho: Alto / Médio / Baixo / Duvidoso (honestidade acima de tudo)
#  Rec = entra no Boost (recomendado)
# ================================================================

$P_MM   = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$P_ADV  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$P_CDM  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'

$script:Tweaks = @(
    # ---------------- DESEMPENHO ----------------
    @{ Id = 'power_throttling'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $true
       Nome = 'Desligar o Power Throttling'
       Desc = 'Impede o Windows de "frear" programas que ele acha que estão em segundo plano. Evita travadinhas em apps que rodam minimizados. Gasta um pouco mais de bateria.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; N = 'PowerThrottlingOff'; T = 'DWord'; V = 1 }) }

    @{ Id = 'responsividade'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Prioridade para o que você está usando'
       Desc = 'Reserva menos processador para tarefas de fundo (padrão do Windows: 20%) e tira o limite de rede durante mídia e jogos.'
       Reg = @(
           @{ P = $P_MM; N = 'SystemResponsiveness'; T = 'DWord'; V = 10 },
           @{ P = $P_MM; N = 'NetworkThrottlingIndex'; T = 'DWord'; V = -1 }) }

    @{ Id = 'prioridade_jogos'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Agendador de multimídia priorizando jogos'
       Desc = 'Dá prioridade alta de CPU e GPU para a categoria "Games" do agendador de multimídia do Windows.'
       Reg = @(
           @{ P = "$P_MM\Tasks\Games"; N = 'GPU Priority'; T = 'DWord'; V = 8 },
           @{ P = "$P_MM\Tasks\Games"; N = 'Priority'; T = 'DWord'; V = 6 },
           @{ P = "$P_MM\Tasks\Games"; N = 'Scheduling Category'; T = 'String'; V = 'High' },
           @{ P = "$P_MM\Tasks\Games"; N = 'SFIO Priority'; T = 'String'; V = 'High' }) }

    @{ Id = 'win32prio'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Janela da frente com mais processador'
       Desc = 'Ajusta como o Windows divide o processador: o programa em primeiro plano recebe fatias de tempo maiores.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; N = 'Win32PrioritySeparation'; T = 'DWord'; V = 38 }) }

    @{ Id = 'menus_rapidos'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Menus instantâneos'
       Desc = 'Tira o atraso de 400 ms que o Windows coloca antes de abrir submenus. A sensação de rapidez é imediata.'
       Reg = @(@{ P = 'HKCU:\Control Panel\Desktop'; N = 'MenuShowDelay'; T = 'String'; V = '0' }) }

    @{ Id = 'visual_leve'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $false
       Nome = 'Visual leve (melhor desempenho)'
       Desc = 'Tira a transparência, as sombras das janelas e do cursor e as animações do Windows. Dá para ver a diferença na hora; ajuda bastante em PC com vídeo integrado ou pouca RAM.'
       Reg = @(
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N = 'EnableTransparency'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N = 'VisualFXSetting'; T = 'DWord'; V = 3 })
       Backup = { @{ Anim = [Misa.Anim]::Ler(); Sombras = [Misa.Anim]::LerSombras() } }
       Apply  = { try { [Misa.Anim]::Desligar(); [Misa.Anim]::GravarSombras('0,0') } catch {} }
       Revert = { param($c) try {
           if ($c -and $c.Anim) { [Misa.Anim]::Gravar([string]$c.Anim); [Misa.Anim]::GravarSombras([string]$c.Sombras) }
           else { [Misa.Anim]::Gravar('1,1,1,1,1,1,1'); [Misa.Anim]::GravarSombras('1,1') }
       } catch {} } }

    @{ Id = 'animacoes'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Menos animações'
       Desc = 'Desliga os efeitos de animação do Windows: abrir e minimizar janelas, menus, dicas e rolagem suave. Vale na hora; a barra de tarefas muda depois de reiniciar.'
       Reg = @(
           @{ P = $P_ADV; N = 'TaskbarAnimations'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Control Panel\Desktop\WindowMetrics'; N = 'MinAnimate'; T = 'String'; V = '0' })
       Backup = { [Misa.Anim]::Ler() }
       Apply  = { try { [Misa.Anim]::Desligar() } catch {} }
       Revert = { param($c) try { if ($c) { [Misa.Anim]::Gravar([string]$c) } else { [Misa.Anim]::Gravar('1,1,1,1,1,1,1') } } catch {} } }

    @{ Id = 'transparencia'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar transparência'
       Desc = 'Tira o efeito de vidro do Iniciar e da barra de tarefas. Alivia um pouco o vídeo integrado, mas muda o visual.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N = 'EnableTransparency'; T = 'DWord'; V = 0 }) }

    @{ Id = 'apps_fundo'; Cat = 'Desempenho'; Ganho = 'Médio'; Rec = $false
       Nome = 'Bloquear apps da Loja em segundo plano'
       Desc = 'Apps da Microsoft Store param de rodar escondidos. Atenção: WhatsApp e outros apps da Loja deixam de notificar com a janela fechada.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; N = 'LetAppsRunInBackground'; T = 'DWord'; V = 2 }) }

    @{ Id = 'inicio_rapido'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a Inicialização Rápida'
       Desc = 'Com ela ligada, "Desligar" não zera o Windows de verdade (é meia hibernação). Desligando, cada boot começa limpo, mas leva alguns segundos a mais.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; N = 'HiberbootEnabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'sysmain'; Cat = 'Desempenho'; Ganho = 'Duvidoso'; Rec = $false
       Nome = 'Desligar o SysMain (Superfetch)'
       Desc = 'Em SSD o ganho é quase nulo e em alguns PCs os programas abrem mais devagar. Só use se o disco vive em 100%.'
       Svc = @(@{ N = 'SysMain'; Start = 'Disabled' }) }

    @{ Id = 'indexacao'; Cat = 'Desempenho'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a indexação de pesquisa'
       Desc = 'Para o serviço que vasculha seus arquivos para a busca. Alivia o disco, mas a pesquisa do Iniciar fica bem mais lenta.'
       Svc = @(@{ N = 'WSearch'; Start = 'Disabled' }) }

    @{ Id = 'compressao_mem'; Cat = 'Memória'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a compressão de memória'
       Desc = 'Com bastante RAM (16 GB ou mais), o Windows não precisa gastar processador comprimindo memória. Com pouca RAM, deixe ligada.'
       Lento = $true
       Check = { try { -not (Get-MMAgent).MemoryCompression } catch { $false } }
       Apply = { Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
       Revert = { param($x) Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue }
       Detalhe = 'Disable-MMAgent -MemoryCompression. Desfazer: Enable-MMAgent -MemoryCompression. Vale depois de reiniciar.'
       Reiniciar = $true }

    @{ Id = 'paginacao_kernel'; Cat = 'Memória'; Ganho = 'Baixo'; Rec = $false; Reiniciar = $true
       Nome = 'Núcleo do Windows sempre na RAM'
       Desc = 'Impede que partes do próprio Windows sejam jogadas para o disco. Só faz sentido com 16 GB ou mais.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; N = 'DisablePagingExecutive'; T = 'DWord'; V = 1 }) }

    @{ Id = 'vbs'; Cat = 'Memória'; Ganho = 'Médio'; Rec = $false; Reiniciar = $true
       Nome = 'Desligar a Integridade de Memória (VBS/HVCI)'
       Desc = 'A própria Microsoft recomenda desligar para quem quer desempenho em jogos: ganha de 5 a 10% em alguns. Em troca, o PC fica menos protegido contra drivers maliciosos.'
       Risco = 'Isso desliga uma proteção de segurança do Windows (Integridade de Memória). O PC fica mais exposto a drivers maliciosos. Só ligue se você joga e sabe de onde vêm os seus programas. Dá para desfazer a qualquer momento.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; N = 'Enabled'; T = 'DWord'; V = 0 }) }

    # ---------------- JOGOS E VÍDEO ----------------
    @{ Id = 'gamedvr'; Cat = 'Jogos e vídeo'; Ganho = 'Médio'; Rec = $true
       Nome = 'Desligar a gravação em segundo plano (Game DVR)'
       Desc = 'O Xbox Game Bar fica gravando os últimos minutos de jogo o tempo todo. Desligar libera vídeo e disco.'
       Reg = @(
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_Enabled'; T = 'DWord'; V = 0 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; N = 'AllowGameDVR'; T = 'DWord'; V = 0 }) }

    @{ Id = 'modo_jogo'; Cat = 'Jogos e vídeo'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Modo de Jogo ligado'
       Desc = 'O Windows segura atualizações e tarefas de fundo enquanto um jogo está aberto.'
       Reg = @(
           @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AutoGameModeEnabled'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AllowAutoGameMode'; T = 'DWord'; V = 1 }) }

    @{ Id = 'janela_otimizada'; Cat = 'Jogos e vídeo'; Ganho = 'Médio'; Rec = $true
       Nome = 'Otimização para jogos em janela'
       Desc = 'Jogos em janela/sem borda passam a usar o modo de apresentação moderno: menos atraso e opção de VRR.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; N = 'DirectXUserGlobalSettings'; T = 'String'; V = 'SwapEffectUpgradeEnable=1;' }) }

    @{ Id = 'hags'; Cat = 'Jogos e vídeo'; Ganho = 'Duvidoso'; Rec = $false; Reiniciar = $true
       Nome = 'Agendamento de GPU acelerado por hardware'
       Desc = 'Ajuda em alguns PCs e piora em outros. Precisa de driver compatível e de reiniciar. Teste e compare.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N = 'HwSchMode'; T = 'DWord'; V = 2 }) }

    @{ Id = 'fse'; Cat = 'Jogos e vídeo'; Ganho = 'Duvidoso'; Rec = $false
       Nome = 'Tela cheia exclusiva (desligar otimizações de tela cheia)'
       Desc = 'Alguns jogos antigos ficam mais leves; nos modernos costuma não mudar nada e o Alt+Tab fica mais lento.'
       Reg = @(
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_FSEBehaviorMode'; T = 'DWord'; V = 2 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_HonorUserFSEBehaviorMode'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_FSEBehavior'; T = 'DWord'; V = 2 },
           @{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_DXGIHonorFSEWindowsCompatible'; T = 'DWord'; V = 1 }) }

    # ---------------- MOUSE E TECLADO ----------------
    @{ Id = 'mouse_accel'; Cat = 'Mouse e teclado'; Ganho = 'Alto'; Rec = $true
       Nome = 'Mouse sem aceleração'
       Desc = 'Desliga o "Aumentar precisão do ponteiro": a mesma distância na mesa sempre move a mesma distância na tela. Faz diferença real na mira. O touchpad não é afetado.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseSpeed'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold1'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold2'; T = 'String'; V = '0' }) }

    @{ Id = 'mouse_fila'; Cat = 'Mouse e teclado'; Ganho = 'Duvidoso'; Rec = $false; Reiniciar = $true
       Nome = 'Fila de dados do mouse menor'
       Desc = 'Muito vendido como "menos input lag", mas não há medição séria que comprove. Está aqui só para você saber que é placebo.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters'; N = 'MouseDataQueueSize'; T = 'DWord'; V = 20 }) }

    @{ Id = 'teclado_rapido'; Cat = 'Mouse e teclado'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Repetição de tecla mais rápida'
       Desc = 'Menor atraso antes de repetir e repetição na velocidade máxima ao segurar uma tecla.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Keyboard'; N = 'KeyboardDelay'; T = 'String'; V = '0' },
           @{ P = 'HKCU:\Control Panel\Keyboard'; N = 'KeyboardSpeed'; T = 'String'; V = '31' }) }

    @{ Id = 'teclas_aderencia'; Cat = 'Mouse e teclado'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Sem pop-up de Teclas de Aderência'
       Desc = 'Apertar Shift 5 vezes (ou segurar) não abre mais a janela de acessibilidade no meio do jogo ou da música.'
       Reg = @(
           @{ P = 'HKCU:\Control Panel\Accessibility\StickyKeys'; N = 'Flags'; T = 'String'; V = '506' },
           @{ P = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; N = 'Flags'; T = 'String'; V = '58' },
           @{ P = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; N = 'Flags'; T = 'String'; V = '122' }) }

    # ---------------- PRIVACIDADE, IA E PROPAGANDA ----------------
    @{ Id = 'telemetria'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Telemetria no mínimo'
       Desc = 'Reduz o envio de dados de uso para a Microsoft e desliga o serviço de rastreamento (DiagTrack).'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N = 'AllowTelemetry'; T = 'DWord'; V = 0 })
       Svc = @(@{ N = 'DiagTrack'; Start = 'Disabled' }, @{ N = 'dmwappushservice'; Start = 'Disabled' }) }

    @{ Id = 'copilot'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar o Copilot do Windows'
       Desc = 'Tira o Copilot da barra de tarefas e bloqueia o atalho dele.'
       Reg = @(
           @{ P = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; N = 'TurnOffWindowsCopilot'; T = 'DWord'; V = 1 },
           @{ P = $P_ADV; N = 'ShowCopilotButton'; T = 'DWord'; V = 0 }) }

    @{ Id = 'recall'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar o Recall'
       Desc = 'Impede o Windows de tirar "fotos" da sua tela para a linha do tempo de IA.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; T = 'DWord'; V = 1 },
           @{ P = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableAIDataAnalysis'; T = 'DWord'; V = 1 }) }

    @{ Id = 'ia_apps'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $false
       Nome = 'Desligar a IA dentro dos apps do Windows'
       Desc = 'Tira os recursos de IA do Paint e do Bloco de Notas, o "Clique para Fazer" e a barra lateral de IA do Edge.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableCocreator'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableGenerativeFill'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; N = 'DisableImageCreator'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\WindowsNotepad'; N = 'DisableAIFeatures'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N = 'DisableClickToDo'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; N = 'HubsSidebarEnabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'propagandas'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Sem propagandas e sugestões do Windows'
       Desc = 'Para de instalar apps patrocinados sozinho e de mostrar "dicas" e anúncios no Iniciar, na tela de bloqueio e nas Configurações.'
       Reg = @(
           @{ P = $P_CDM; N = 'SilentInstalledAppsEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SystemPaneSuggestionsEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SoftLandingEnabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-338388Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-338389Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-353694Enabled'; T = 'DWord'; V = 0 },
           @{ P = $P_CDM; N = 'SubscribedContent-353696Enabled'; T = 'DWord'; V = 0 },
           @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; N = 'Enabled'; T = 'DWord'; V = 0 }) }

    @{ Id = 'bing_iniciar'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Pesquisa do Iniciar sem Bing'
       Desc = 'A busca do Iniciar procura só no seu PC: fica mais rápida e não manda o que você digita para a internet.'
       Reg = @(@{ P = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; T = 'DWord'; V = 1 }) }

    @{ Id = 'widgets'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Desligar Widgets (notícias e clima)'
       Desc = 'Remove o painel de notícias que fica carregando em segundo plano.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; N = 'AllowNewsAndInterests'; T = 'DWord'; V = 0 }) }

    @{ Id = 'atividades'; Cat = 'Privacidade e IA'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Não registrar histórico de atividades'
       Desc = 'O Windows para de guardar e enviar a lista do que você abriu.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; N = 'PublishUserActivities'; T = 'DWord'; V = 0 }) }

    # ---------------- SISTEMA E ATUALIZAÇÕES ----------------
    @{ Id = 'sem_reinicio'; Cat = 'Sistema e atualizações'; Ganho = 'Alto'; Rec = $true
       Nome = 'Windows Update não reinicia sozinho'
       Desc = 'Com você logado, o Windows nunca reinicia por conta própria para instalar atualização. Nada de reinício no meio de uma apresentação, gravação ou partida.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'NoAutoRebootWithLoggedOnUsers'; T = 'DWord'; V = 1 }) }

    @{ Id = 'p2p_update'; Cat = 'Sistema e atualizações'; Ganho = 'Médio'; Rec = $true
       Nome = 'Atualizações sem compartilhar sua internet'
       Desc = 'Desliga a Otimização de Entrega, que usa seu upload para enviar atualizações a outros PCs.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; N = 'DODownloadMode'; T = 'DWord'; V = 0 }) }

    @{ Id = 'wu_drivers'; Cat = 'Sistema e atualizações'; Ganho = 'Médio'; Rec = $false
       Nome = 'Windows Update não troca drivers'
       Desc = 'O Windows Update continua trazendo as correções, mas para de instalar drivers por conta própria. Bom para quem usa interface de áudio, mesa ou driver de vídeo escolhido a dedo.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; N = 'ExcludeWUDriversInQualityUpdate'; T = 'DWord'; V = 1 }) }

    @{ Id = 'wu_desligado'; Cat = 'Sistema e atualizações'; Ganho = 'Alto'; Rec = $false
       Nome = 'Desligar as atualizações automáticas do Windows'
       Desc = 'O Windows para de baixar e instalar atualizações sozinho. Elas só entram quando você abrir Configurações > Windows Update e clicar em Verificar. Desligue esta opção de vez em quando para pôr o PC em dia.'
       Reg = @(
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'NoAutoUpdate'; T = 'DWord'; V = 1 },
           @{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; N = 'AUOptions'; T = 'DWord'; V = 2 }) }

    @{ Id = 'servicos_extras'; Cat = 'Sistema e atualizações'; Ganho = 'Baixo'; Rec = $true
       Nome = 'Serviços pouco usados em modo manual'
       Desc = 'Mapas offline, Fax, Demonstração de loja e Relatório de erros só iniciam se algum programa pedir. Nada é removido.'
       Svc = @(
           @{ N = 'MapsBroker'; Start = 'Manual' },
           @{ N = 'Fax'; Start = 'Manual' },
           @{ N = 'RetailDemo'; Start = 'Manual' },
           @{ N = 'WerSvc'; Start = 'Manual' }) }
)

# ---------------- MOTOR ----------------
$script:ArqSvcIgnorar = Join-Path $script:DataDir 'svc_ignorar.txt'
$script:SvcIgnorar = @()
if (Test-Path $script:ArqSvcIgnorar) { $script:SvcIgnorar = @(Get-Content -LiteralPath $script:ArqSvcIgnorar | Where-Object { $_ }) }
$script:Estado = @{}
# Otimizações que o Windows não deixa gravar neste PC (chave protegida). Saem da pontuação e do Boost
# até alguma gravação dar certo, para o painel não ficar eternamente em "21 de 22".
$script:ArqTwBloqueados = Join-Path $script:DataDir 'tw_bloqueados.txt'
$script:TwBloqueados = @()
if (Test-Path $script:ArqTwBloqueados) { $script:TwBloqueados = @(Get-Content -LiteralPath $script:ArqTwBloqueados | Where-Object { $_ }) }
function Test-TweakBloqueado($t) { return ($script:TwBloqueados -contains $t.Id) }
function Get-TweaksRec { return @($script:Tweaks | Where-Object { $_.Rec -and -not (Test-TweakBloqueado $_) -and -not (Test-TweakIncompativel $_) }) }
function Set-TweakBloqueado($t, [bool]$Bloq) {
    $tem = ($script:TwBloqueados -contains $t.Id)
    if ($Bloq -and -not $tem) { $script:TwBloqueados += $t.Id }
    elseif (-not $Bloq -and $tem) { $script:TwBloqueados = @($script:TwBloqueados | Where-Object { $_ -ne $t.Id }) }
    else { return }
    try { Set-Content -LiteralPath $script:ArqTwBloqueados -Value $script:TwBloqueados } catch {}
}

function Get-Tweak([string]$Id) { return ($script:Tweaks | Where-Object { $_.Id -eq $Id } | Select-Object -First 1) }

function Test-TweakReal($t) {
    try {
        if ($t.Check) { return [bool](& $t.Check) }
        # Só conta como ligada se pelo menos uma parte foi conferida de verdade
        # (serviço protegido ou inexistente não pode fazer a otimização parecer ativa)
        $conferidos = 0
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            if ([string](Get-RegValue $r.P $r.N) -ne [string]$r.V) { return $false }
            $conferidos++
        }
        foreach ($s in @($t.Svc)) {
            if (-not $s) { continue }
            if ($script:SvcIgnorar -contains $s.N) { continue }
            # Lido direto do registro: muito mais rápido que Get-Service, que consulta o gerenciador de serviços
            $ini = Get-RegValue ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $s.N) 'Start'
            if ($null -eq $ini) { continue }
            $tipo = switch ([int]$ini) { 2 { 'Automatic' } 3 { 'Manual' } 4 { 'Disabled' } default { 'Outro' } }
            if ($tipo -ne $s.Start) { return $false }
            $conferidos++
        }
        return ($conferidos -gt 0)
    } catch { return $false }
}
function Test-Tweak($t) {
    if (-not $script:Estado.ContainsKey($t.Id)) { $script:Estado[$t.Id] = Test-TweakReal $t }
    return [bool]$script:Estado[$t.Id]
}
function Update-EstadoTweaks {
    $script:Estado = @{}
    foreach ($t in $script:Tweaks) {
        # Conferências lentas (CIM): na abertura usa o último valor conhecido e confere de verdade em segundo plano
        if ($t.Lento -and -not $script:LentosConferidos) {
            $c = [string](Get-Config ('estado_' + $t.Id) '')
            if ($c -ne '') { $script:Estado[$t.Id] = ($c -eq '1'); continue }
        }
        $script:Estado[$t.Id] = Test-TweakReal $t
        if ($t.Lento) { Set-Config ('estado_' + $t.Id) $(if ($script:Estado[$t.Id]) { '1' } else { '0' }) }
    }
    if (-not $script:LentosConferidos) {
        $script:LentosConferidos = $true
        Start-Async -Work { try { return @{ Ok = $true; Comp = [bool](Get-MMAgent).MemoryCompression } } catch { return @{ Ok = $false } } } -Done {
            param($r)
            if (-not ($r -and $r.Ok)) { return }
            $v = -not $r.Comp
            Set-Config 'estado_compressao_mem' $(if ($v) { '1' } else { '0' })
            if ($script:Estado['compressao_mem'] -ne $v) { $script:Estado['compressao_mem'] = $v; try { Update-Score | Out-Null } catch {} }
        }
    }
}

# Fotografia do que a otimização mexe (para o diário: antes e depois)
function Get-EstadoTweak($t) {
    $l = @()
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $v = '(não existe)'; if (Test-RegValue $r.P $r.N) { $x = Get-RegValue $r.P $r.N; if ($x -is [array]) { $v = ($x -join ',') } else { $v = [string]$x } }
        $l += ('{0}\{1} = {2}' -f $r.P, $r.N, $v)
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
        $l += ('Serviço {0} = {1}' -f $s.N, $(if ($svc) { $svc.StartType.ToString() } else { 'não existe' }))
    }
    if ($t.Check) { $l += ('Conferência própria = ' + $(try { [bool](& $t.Check) } catch { 'erro' })) }
    return , $l
}

function Invoke-Tweak($t) {
    # O motor nunca aplica o que não serve para este PC (vale para Boost, perfis, IA e botão)
    $cp = Get-Compat $t
    if ($cp[0] -eq 'nao') {
        [void](Add-Diario 'Otimização' $t.Nome 'Não aplicada' '' '' 'falhou' $null ('Não serve para este PC: ' + $cp[1]))
        throw ('Não serve para este PC: ' + $cp[1])
    }
    $antesDiario = Get-EstadoTweak $t
    $arq = Join-Path $script:BackupDir ($t.Id + '.xml')
    if (-not (Test-Path $arq)) {
        $b = @{ Reg = @(); Svc = @(); Custom = $null }
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            $existe = Test-RegValue $r.P $r.N
            $tipo = $r.T; $valor = $null
            if ($existe) { $valor = Get-RegValue $r.P $r.N; $tipo = Get-RegKind $r.P $r.N }
            $b.Reg += @{ P = $r.P; N = $r.N; Existia = $existe; T = $tipo; V = $valor }
        }
        foreach ($s in @($t.Svc)) {
            if (-not $s) { continue }
            $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
            if ($svc) { $b.Svc += @{ N = $s.N; Start = $svc.StartType.ToString() } }
        }
        if ($t.Backup) { try { $b.Custom = & $t.Backup } catch {} }
        $b | Export-Clixml -LiteralPath $arq
    }
    $falhasReg = @(); $partesReg = 0
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $partesReg++
        try { Set-RegValue $r.P $r.N $r.T $r.V } catch {
            Write-ErroLog ("Registro bloqueado: {0}\{1} - {2}" -f $r.P, $r.N, $_.Exception.Message)
            $falhasReg += ('{0}\{1}: {2}' -f $r.P, $r.N, $_.Exception.Message)
        }
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        if (Get-Service -Name $s.N -ErrorAction SilentlyContinue) {
            Set-Service -Name $s.N -StartupType $s.Start -ErrorAction SilentlyContinue
            if ($s.Start -eq 'Disabled') { Stop-Service -Name $s.N -Force -ErrorAction SilentlyContinue }
            $agora = (Get-Service -Name $s.N -ErrorAction SilentlyContinue).StartType.ToString()
            if ($agora -ne $s.Start -and $script:SvcIgnorar -notcontains $s.N) {
                # Serviço protegido pelo Windows: não conta na pontuação
                $script:SvcIgnorar += $s.N
                Set-Content -LiteralPath $script:ArqSvcIgnorar -Value $script:SvcIgnorar
            }
        }
    }
    $erroApply = $null
    if ($t.Apply) { try { & $t.Apply } catch { $erroApply = $_.Exception.Message } }
    $script:Estado[$t.Id] = Test-TweakReal $t
    Write-Historico 'Aplicado' $t.Nome
    $res = 'ok'; if (-not $script:Estado[$t.Id]) { $res = 'parcial' }; if ($erroApply) { $res = 'falhou' }
    $obs = ''; if ($erroApply) { $obs = $erroApply } elseif ($res -eq 'parcial') { $obs = 'O Windows não aceitou todas as partes (veja "O que muda exatamente?").' }
    if ($falhasReg.Count) { $obs = ($obs + ' Motivo: ' + ($falhasReg -join ' ; ')).Trim() }
    # Todas as gravações de registro recusadas e nada mais a fazer: o Windows protege essa chave aqui
    if ($script:Estado[$t.Id]) { Set-TweakBloqueado $t $false }
    $naoPegou = @(@($t.Reg) | Where-Object { $_ -and [string](Get-RegValue $_.P $_.N) -ne [string]$_.V }).Count
    if ($naoPegou -and -not $falhasReg.Count) { $obs += ' A gravação foi aceita, mas o valor sumiu logo depois (o Windows ou outro programa desfez).' }
    if ($partesReg -gt 0 -and $naoPegou -eq $partesReg -and -not $t.Svc -and -not $t.Apply) {
        Set-TweakBloqueado $t $true
        $obs += ' O Windows protege essa configuração neste PC; ela saiu da pontuação e do Boost.'
    }
    [void](Add-Diario 'Otimização' $t.Nome 'Aplicada' $antesDiario (Get-EstadoTweak $t) $res @{ Tipo = 'tweak'; Id = $t.Id } $obs)
    if ($erroApply) { throw $erroApply }
}

function Undo-Tweak($t) {
    $antesDiario = Get-EstadoTweak $t
    $arq = Join-Path $script:BackupDir ($t.Id + '.xml')
    $b = $null; $voltouIgual = $false
    if (Test-Path $arq) {
        $b = Import-Clixml -LiteralPath $arq
        $origReg = @(@($b.Reg) | Where-Object { $_ })
        $voltouIgual = ($origReg.Count -gt 0 -and -not $b.Svc -and -not $t.Revert -and @($origReg | Where-Object { -not $_.Existia }).Count -eq 0 -and
            @(@($t.Reg) | Where-Object { $_ } | Where-Object { $x = $_; $o2 = $origReg | Where-Object { $_.P -eq $x.P -and $_.N -eq $x.N } | Select-Object -First 1; -not $o2 -or [string]$o2.V -ne [string]$x.V }).Count -eq 0)
        foreach ($r in @($b.Reg)) {
            if (-not $r) { continue }
            try { if ($r.Existia) { Set-RegValue $r.P $r.N $r.T $r.V } else { Remove-RegValue $r.P $r.N } } catch {}
        }
        foreach ($s in @($b.Svc)) {
            if (-not $s) { continue }
            $tipo = $s.Start
            if ($tipo -notin @('Automatic', 'Manual', 'Disabled')) { $tipo = 'Manual' }
            Set-Service -Name $s.N -StartupType $tipo -ErrorAction SilentlyContinue
            if ($tipo -eq 'Automatic') { Start-Service -Name $s.N -ErrorAction SilentlyContinue }
        }
        if ($t.Revert) { & $t.Revert $b.Custom }
        Remove-Item -LiteralPath $arq -Force -ErrorAction SilentlyContinue
    } else {
        foreach ($r in @($t.Reg)) { if ($r) { Remove-RegValue $r.P $r.N } }
        if ($t.Revert) { & $t.Revert $null }
    }
    $script:Estado[$t.Id] = Test-TweakReal $t
    Write-Historico 'Desfeito' $t.Nome
    $res = 'ok'; $obs = ''
    if ($script:Estado[$t.Id]) {
        if ($b -and $voltouIgual) {
            # O "antes do Cloud Boost" já era igual à otimização (outro programa tinha aplicado):
            # voltou certinho para como estava; um novo clique volta ao padrão do Windows.
            $obs = 'Voltou para como estava antes do Cloud Boost, e esses valores já eram os da otimização (outro programa tinha aplicado). Desligue de novo para voltar ao padrão do Windows.'
        } else { $res = 'parcial' }
    }
    [void](Add-Diario 'Otimização' $t.Nome 'Desfeita' $antesDiario (Get-EstadoTweak $t) $res @{ Tipo = 'reaplicar'; Id = $t.Id } $obs)
}

# Autoteste: confere se cada otimização está bem escrita (registra no misa.log; não aplica nada)
function Test-DefinicoesTweaks {
    $prob = @(); $ids = @{}
    foreach ($t in $script:Tweaks) {
        if (-not $t.Id) { $prob += 'otimização sem Id'; continue }
        if ($ids[$t.Id]) { $prob += ('Id repetido: ' + $t.Id) }; $ids[$t.Id] = $true
        if (-not $t.Nome -or -not $t.Desc) { $prob += ($t.Id + ': sem nome ou descrição') }
        if (-not $t.Reg -and -not $t.Svc -and -not $t.Apply) { $prob += ($t.Id + ': não mexe em nada') }
        foreach ($r in @($t.Reg)) {
            if (-not $r) { continue }
            if ($r.P -notmatch '^(HKLM|HKCU):\\') { $prob += ($t.Id + ': caminho de registro inválido ' + $r.P) }
            if ($r.T -notin @('DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString')) { $prob += ($t.Id + ': tipo inválido ' + $r.T) }
            if (-not $r.N) { $prob += ($t.Id + ': valor sem nome') }
        }
        foreach ($s in @($t.Svc)) { if ($s -and $s.Start -notin @('Automatic', 'Manual', 'Disabled')) { $prob += ($t.Id + ': início de serviço inválido ' + $s.Start) } }
    }
    if ($prob.Count) { foreach ($p in $prob) { Write-Log 'ERRO' ('Autoteste: ' + $p) } } else { Write-Log 'INFO' ('Autoteste: ' + $script:Tweaks.Count + ' otimizações válidas') }
    return $prob
}

function Get-Pontuacao {
    $rec = Get-TweaksRec
    if ($rec.Count -eq 0) { return 100 }
    $ok = @($rec | Where-Object { Test-Tweak $_ }).Count
    return [int][math]::Round(100 * $ok / $rec.Count)
}

function Get-DetalheTweak($t) {
    $linhas = @()
    if ($t.Detalhe) { $linhas += $t.Detalhe; $linhas += '' }
    foreach ($r in @($t.Reg)) {
        if (-not $r) { continue }
        $atual = '(não existe)'
        if (Test-RegValue $r.P $r.N) { $atual = [string](Get-RegValue $r.P $r.N) }
        $ok = ''; if ([string](Get-RegValue $r.P $r.N) -eq [string]$r.V) { $ok = '  ✓' }
        $linhas += ('{0}\{1}' -f $r.P, $r.N)
        $linhas += ('    desejado: {0}   ·   agora: {1}{2}' -f $r.V, $atual, $ok)
    }
    foreach ($s in @($t.Svc)) {
        if (-not $s) { continue }
        $svc = Get-Service -Name $s.N -ErrorAction SilentlyContinue
        $agora = 'não existe neste PC'; if ($svc) { $agora = $svc.StartType.ToString() }
        $extra = ''; if ($script:SvcIgnorar -contains $s.N) { $extra = '  (protegido pelo Windows, não conta na pontuação)' }
        $linhas += ('Serviço {0}: desejado {1}   ·   agora: {2}{3}' -f $s.N, $s.Start, $agora, $extra)
    }
    if ($t.Reiniciar) { $linhas += ''; $linhas += 'Precisa reiniciar o PC para valer.' }
    $linhas += ''; $linhas += 'Antes de aplicar, o Cloud Boost guarda o valor original para poder desfazer.'
    return ($linhas -join "`n")
}
