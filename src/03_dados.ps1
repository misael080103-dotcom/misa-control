# ================================================================
#  DADOS: Debloat, Limpeza, Catálogo de programas
# ================================================================

# Nivel: Essencial = lixo seguro de remover | Opcional = depende do uso
$script:Bloat = @(
    @{ Pkg = 'Microsoft.BingNews';                    Nome = 'Notícias (Microsoft Start)'; Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.BingWeather';                 Nome = 'Clima';                      Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.BingSearch';                  Nome = 'Pesquisa Bing';              Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.GetHelp';                     Nome = 'Obter Ajuda';                Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Getstarted';                  Nome = 'Dicas';                      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.MicrosoftSolitaireCollection';Nome = 'Paciência (Solitaire)';      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.People';                      Nome = 'Pessoas';                    Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.WindowsFeedbackHub';          Nome = 'Hub de Comentários';         Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.WindowsMaps';                 Nome = 'Mapas';                      Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.ZuneVideo';                   Nome = 'Filmes e TV';                Nivel = 'Essencial' },
    @{ Pkg = 'Clipchamp.Clipchamp';                   Nome = 'Clipchamp (editor de vídeo)';Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.MicrosoftOfficeHub';          Nome = 'Microsoft 365 (atalho do Office)'; Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.PowerAutomateDesktop';        Nome = 'Power Automate';             Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.549981C3F5F10';               Nome = 'Cortana';                    Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Windows.DevHome';             Nome = 'Dev Home';                   Nivel = 'Essencial' },
    @{ Pkg = 'MicrosoftCorporationII.MicrosoftFamily';Nome = 'Família Microsoft';          Nivel = 'Essencial' },
    @{ Pkg = 'Microsoft.Todos';                       Nome = 'Microsoft To Do';            Nivel = 'Opcional' },
    @{ Pkg = 'MicrosoftTeams';                        Nome = 'Teams (pessoal, antigo)';    Nivel = 'Opcional' },
    @{ Pkg = 'MSTeams';                               Nome = 'Teams (pessoal)';            Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.OutlookForWindows';           Nome = 'Novo Outlook';               Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.Copilot';                     Nome = 'Copilot (app)';              Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.MicrosoftStickyNotes';        Nome = 'Notas Autoadesivas';         Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.ZuneMusic';                   Nome = 'Media Player';               Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.YourPhone';                   Nome = 'Vincular ao Celular';        Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.GamingApp';                   Nome = 'Xbox (app)';                 Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.XboxGamingOverlay';           Nome = 'Xbox Game Bar';              Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.WindowsSoundRecorder';        Nome = 'Gravador de Som';            Nivel = 'Opcional' },
    @{ Pkg = 'Microsoft.WindowsAlarms';               Nome = 'Relógio e Alarmes';          Nivel = 'Opcional' },
    @{ Pkg = 'MicrosoftCorporationII.QuickAssist';    Nome = 'Assistência Rápida';         Nivel = 'Opcional' }
)

# Categorias de limpeza. Padrao = já vem marcada
$script:Limpeza = @(
    @{ Id = 'tmp_user'; Nome = 'Temporários do usuário'; Desc = 'Arquivos que os programas deixam para trás.'; Padrao = $true
       Paths = @($env:TEMP) },
    @{ Id = 'tmp_win'; Nome = 'Temporários do Windows'; Desc = 'Pasta Temp do sistema.'; Padrao = $true
       Paths = @("$env:SystemRoot\Temp") },
    @{ Id = 'wu'; Nome = 'Cache do Windows Update'; Desc = 'Instaladores de atualizações que já foram aplicadas.'; Padrao = $true
       Paths = @("$env:SystemRoot\SoftwareDistribution\Download") },
    @{ Id = 'do'; Nome = 'Cache da Otimização de Entrega'; Desc = 'Pedaços de atualizações guardados para compartilhar.'; Padrao = $true
       Paths = @("$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache") },
    @{ Id = 'wer'; Nome = 'Relatórios de erro e despejos de memória'; Desc = 'Registros de programas que travaram.'; Padrao = $true
       Paths = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:LOCALAPPDATA\CrashDumps", "$env:SystemRoot\Minidump") },
    @{ Id = 'thumbs'; Nome = 'Cache de miniaturas'; Desc = 'O Windows recria sozinho conforme você abre as pastas.'; Padrao = $false
       Paths = @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer"); Filtro = 'thumbcache_*.db' },
    @{ Id = 'lixeira'; Nome = 'Lixeira'; Desc = 'Esvazia a lixeira de todas as unidades.'; Padrao = $true
       Paths = @("$env:SystemDrive\`$Recycle.Bin") },
    @{ Id = 'navegadores'; Nome = 'Cache dos navegadores'; Desc = 'Chrome, Edge e Brave. Feche os navegadores antes. Logins e senhas não são apagados.'; Padrao = $false
       Paths = @(
           "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache\Cache_Data",
           "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache\Cache_Data",
           "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Cache\Cache_Data") }
)

# Catálogo do instalador (winget). Src = 'msstore' para apps da Loja
$script:Catalogo = @(
    @{ Cat = 'Navegadores';    Nome = 'Google Chrome';       Id = 'Google.Chrome'; Dom = 'chrome.com' },
    @{ Cat = 'Navegadores';    Nome = 'Brave';               Id = 'Brave.Brave'; Dom = 'brave.com' },
    @{ Cat = 'Navegadores';    Nome = 'Firefox';             Id = 'Mozilla.Firefox'; Dom = 'firefox.com' },
    @{ Cat = 'Navegadores';    Nome = 'Opera GX';            Id = 'Opera.OperaGX'; Dom = 'opera.com' },
    @{ Cat = 'Comunicação';    Nome = 'WhatsApp';            Id = '9NKSQGP7F2NH'; Src = 'msstore'; Dom = 'whatsapp.com' },
    @{ Cat = 'Comunicação';    Nome = 'Telegram';            Id = 'Telegram.TelegramDesktop'; Dom = 'telegram.org' },
    @{ Cat = 'Comunicação';    Nome = 'Discord';             Id = 'Discord.Discord'; Dom = 'discord.com' },
    @{ Cat = 'Comunicação';    Nome = 'Zoom';                Id = 'Zoom.Zoom'; Dom = 'zoom.us' },
    @{ Cat = 'Essenciais';     Nome = '7-Zip';               Id = '7zip.7zip'; Dom = '7-zip.org' },
    @{ Cat = 'Essenciais';     Nome = 'WinRAR';              Id = 'RARLab.WinRAR'; Dom = 'win-rar.com' },
    @{ Cat = 'Essenciais';     Nome = 'VLC';                 Id = 'VideoLAN.VLC'; Dom = 'videolan.org' },
    @{ Cat = 'Essenciais';     Nome = 'Adobe Acrobat Reader';Id = 'Adobe.Acrobat.Reader.64-bit'; Dom = 'adobe.com' },
    @{ Cat = 'Essenciais';     Nome = 'Visual C++ 2015-2022';Id = 'Microsoft.VCRedist.2015+.x64'; Dom = 'visualstudio.microsoft.com' },
    @{ Cat = 'Essenciais';     Nome = '.NET Desktop 8';      Id = 'Microsoft.DotNet.DesktopRuntime.8'; Dom = 'dotnet.microsoft.com' },
    @{ Cat = 'Essenciais';     Nome = 'Google Drive';        Id = 'Google.GoogleDrive'; Dom = 'drive.google.com' },
    @{ Cat = 'Utilitários';    Nome = 'Notepad++';           Id = 'Notepad++.Notepad++'; Dom = 'notepad-plus-plus.org' },
    @{ Cat = 'Utilitários';    Nome = 'Everything (busca)';  Id = 'voidtools.Everything'; Dom = 'voidtools.com' },
    @{ Cat = 'Personalização'; Nome = 'TranslucentTB';       Id = 'CharlesMilette.TranslucentTB'; Dom = 'github.com' },
    @{ Cat = 'Personalização'; Nome = 'Lively Wallpaper';    Id = 'rocksdanister.LivelyWallpaper'; Dom = 'rocksdanister.com' },
    @{ Cat = 'Personalização'; Nome = 'Rainmeter';           Id = 'Rainmeter.Rainmeter'; Dom = 'rainmeter.net' },
    @{ Cat = 'Utilitários';    Nome = 'PowerToys';           Id = 'Microsoft.PowerToys'; Dom = 'learn.microsoft.com' },
    @{ Cat = 'Utilitários';    Nome = 'ShareX (prints)';     Id = 'ShareX.ShareX'; Dom = 'getsharex.com' },
    @{ Cat = 'Utilitários';    Nome = 'AnyDesk';             Id = 'AnyDesk.AnyDesk'; Dom = 'anydesk.com' },
    @{ Cat = 'Utilitários';    Nome = 'CPU-Z';               Id = 'CPUID.CPU-Z'; Dom = 'cpuid.com' },
    @{ Cat = 'Utilitários';    Nome = 'CrystalDiskInfo';     Id = 'CrystalDewWorld.CrystalDiskInfo'; Dom = 'crystalmark.info' },
    @{ Cat = 'Utilitários';    Nome = 'HWiNFO';              Id = 'REALiX.HWiNFO'; Dom = 'hwinfo.com' },
    @{ Cat = 'Utilitários';    Nome = 'Malwarebytes';        Id = 'Malwarebytes.Malwarebytes'; Dom = 'malwarebytes.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'Spotify';             Id = 'Spotify.Spotify'; Dom = 'spotify.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'OBS Studio';          Id = 'OBSProject.OBSStudio'; Dom = 'obsproject.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'Audacity';            Id = 'Audacity.Audacity'; Dom = 'audacityteam.org' },
    @{ Cat = 'Música e vídeo'; Nome = 'REAPER';              Id = 'Cockos.REAPER'; Dom = 'reaper.fm' },
    @{ Cat = 'Música e vídeo'; Nome = 'Native Access';       Id = 'NativeInstruments.NativeAccess'; Dom = 'native-instruments.com' },
    @{ Cat = 'Música e vídeo'; Nome = 'ASIO4ALL';            Id = 'MichaelTippach.ASIO4ALL'; Dom = 'asio4all.org' },
    @{ Cat = 'Jogos';          Nome = 'Steam';               Id = 'Valve.Steam'; Dom = 'steampowered.com' },
    @{ Cat = 'Jogos';          Nome = 'Epic Games';          Id = 'EpicGames.EpicGamesLauncher'; Dom = 'epicgames.com' },
    @{ Cat = 'Jogos';          Nome = 'EA App';              Id = 'ElectronicArts.EADesktop'; Dom = 'ea.com' },
    @{ Cat = 'Jogos';          Nome = 'Ubisoft Connect';     Id = 'Ubisoft.Connect'; Dom = 'ubisoft.com' },
    @{ Cat = 'Jogos';          Nome = 'GOG Galaxy';          Id = 'GOG.Galaxy'; Dom = 'gog.com' },
    @{ Cat = 'Escritório';     Nome = 'LibreOffice';         Id = 'TheDocumentFoundation.LibreOffice'; Dom = 'libreoffice.org' },
    @{ Cat = 'Escritório';     Nome = 'SumatraPDF';          Id = 'SumatraPDF.SumatraPDF'; Dom = 'sumatrapdfreader.org' },
    @{ Cat = 'Escritório';     Nome = 'VS Code';             Id = 'Microsoft.VisualStudioCode'; Dom = 'code.visualstudio.com' },
    @{ Cat = 'Escritório';     Nome = 'Git';                 Id = 'Git.Git'; Dom = 'git-scm.com' },
    @{ Cat = 'Escritório';     Nome = 'Python 3';            Id = 'Python.Python.3.12'; Dom = 'python.org' }
)
$script:CatalogoEssenciais = @('Google.Chrome', '7zip.7zip', 'VideoLAN.VLC', 'Microsoft.VCRedist.2015+.x64', '9NKSQGP7F2NH')

# ================================================================
#  BASE DE CONHECIMENTO DA CLOUD IA (offline)
# ================================================================
$script:CategoriasUso = [ordered]@{
    audio    = @{ Nome = 'Música e áudio'; Icone = 0xEC4F; Cor = '#9B6BFF'
                  Rx = 'Ableton|Kontakt|Native Instruments|Native Access|FL Studio|REAPER|Cubase|Studio One|Pro Tools|Audacity|ASIO|Focusrite|Behringer|Steinberg|iZotope|Waves|Omnisphere|Spectrasonics|Arturia|Komplete|Mixcraft|Bitwig|Soundcraft|Nord |MainStage|Cakewalk|Voicemeeter|Superior Drummer|EZdrummer|Addictive' }
    jogos    = @{ Nome = 'Jogos'; Icone = 0xE7FC; Cor = '#F0616D'
                  Rx = 'Steam|Epic Games|Riot|VALORANT|League of Legends|Battle\.net|EA app|EA Desktop|Ubisoft|GOG Galaxy|Xbox|Minecraft|Roblox|Rockstar|Fortnite|Counter-Strike|Free Fire|BlueStacks|Overwolf|GeForce Experience|Razer|Logitech G HUB|SteelSeries' }
    criacao  = @{ Nome = 'Vídeo e criação'; Icone = 0xE714; Cor = '#3DD68C'
                  Rx = 'OBS Studio|Premiere|After Effects|DaVinci|CapCut|Photoshop|Illustrator|Lightroom|Canva|Blender|VEGAS|Filmora|ShareX|Streamlabs|HandBrake|Kdenlive|Shotcut' }
    trabalho = @{ Nome = 'Trabalho e dia a dia'; Icone = 0xE821; Cor = '#5AA9F0'
                  Rx = 'Microsoft Office|Microsoft 365|LibreOffice|Teams|Zoom|Slack|AnyDesk|TeamViewer|Acrobat|WhatsApp|Outlook|Google Drive|Dropbox|OneDrive|Notion|Trello|Power BI' }
}
$script:ExesPorCategoria = @{
    audio    = 'ABLETON|KONTAKT|NATIVE ACCESS|FL64|FL\.EXE|REAPER|CUBASE|STUDIO ONE|AUDACITY|VOICEMEETER|MAINSTAGE|BITWIG'
    jogos    = 'STEAM|EPICGAMES|RIOTCLIENT|VALORANT|LEAGUE|BATTLE\.NET|EADESKTOP|UBISOFT|MINECRAFT|ROBLOX|FORTNITE|CS2|GTA5|HD-PLAYER|OVERWOLF'
    criacao  = 'OBS64|OBS32|PREMIERE|AFTERFX|RESOLVE|CAPCUT|PHOTOSHOP|BLENDER|VEGAS|FILMORA|STREAMLABS'
    trabalho = 'WINWORD|EXCEL|POWERPNT|SOFFICE|TEAMS|ZOOM|SLACK|ANYDESK|ACROBAT|ACRORD32|WHATSAPP|OUTLOOK|OLK'
}
# Programas que costumam abrir com o Windows sem precisar
$script:InicioDispensavel = 'Spotify|Steam|Discord|EpicGames|Epic Games|Teams|Skype|Adobe|CCleaner|uTorrent|qBittorrent|BitTorrent|Opera|Brave|Chrome|Google Update|MicrosoftEdge|Zoom|Telegram|WhatsApp|Battle\.net|EADesktop|EA app|Ubisoft|GOG|Riot|iTunes|Overwolf|AnyDesk|TeamViewer|Dropbox|Google Drive|GoogleDrive|Cortana|Lghub|Razer|Spotify Web Helper|Messenger|Wallpaper Engine|Medal|Parsec'
# Nunca sugerir desligar
$script:InicioEssencial = 'SecurityHealth|Windows Security|Realtek|Synaptics|ASUS|Intel|NVIDIA|AMD|Radeon|Dolby|MaxxAudio|Focusrite|Bluetooth|Elan|Touchpad|IgfxTray|HotKey|Armoury|MyASUS|Lenovo|Dell|HP |OneDrive|Defender'

# Fabricantes: teclas de boot e site de suporte (guia de formatação)
$script:Fabricantes = @(
    @{ Rx = 'ASUS';            Nome = 'ASUS';     Boot = 'Esc';      Bios = 'F2';       Site = 'https://www.asus.com/br/support/' },
    @{ Rx = 'Dell';            Nome = 'Dell';     Boot = 'F12';      Bios = 'F2';       Site = 'https://www.dell.com/support/home/pt-br' },
    @{ Rx = 'Lenovo';          Nome = 'Lenovo';   Boot = 'F12 (ou o botão Novo)'; Bios = 'F2 ou F1'; Site = 'https://pcsupport.lenovo.com/br/pt' },
    @{ Rx = 'HP|Hewlett';      Nome = 'HP';       Boot = 'F9';       Bios = 'F10';      Site = 'https://support.hp.com/br-pt/drivers' },
    @{ Rx = 'Acer';            Nome = 'Acer';     Boot = 'F12';      Bios = 'F2';       Site = 'https://www.acer.com/br-pt/support' },
    @{ Rx = 'Samsung';         Nome = 'Samsung';  Boot = 'F10';      Bios = 'F2';       Site = 'https://www.samsung.com/br/support/' },
    @{ Rx = 'Positivo';        Nome = 'Positivo'; Boot = 'F7';       Bios = 'Del';      Site = 'https://www.meupositivo.com.br/suporte/' },
    @{ Rx = 'Avell';           Nome = 'Avell';    Boot = 'F7';       Bios = 'F2';       Site = 'https://avell.com.br/suporte' },
    @{ Rx = 'MSI|Micro-Star';  Nome = 'MSI';      Boot = 'F11';      Bios = 'Del';      Site = 'https://br.msi.com/support' },
    @{ Rx = 'Gigabyte';        Nome = 'Gigabyte'; Boot = 'F12';      Bios = 'Del';      Site = 'https://www.gigabyte.com/br/Support' }
)
# Programas que pedem login, serial ou backup de dados antes de formatar
$script:PedemAtencao = @(
    @{ Rx = 'Ableton';             Dica = 'Ableton Live: anote o login da conta Ableton e salve a pasta User Library (Documentos\Ableton).' },
    @{ Rx = 'Native Access|Kontakt|Native Instruments'; Dica = 'Native Instruments: anote o login do Native Access e o local das bibliotecas do Kontakt (são grandes, dá para copiar para um HD externo e só reapontar depois).' },
    @{ Rx = 'Omnisphere|Spectrasonics'; Dica = 'Omnisphere: guarde o código de autorização e a pasta STEAM da Spectrasonics.' },
    @{ Rx = 'Microsoft Office|Microsoft 365'; Dica = 'Office: confira em qual conta Microsoft ele está, para reinstalar pela conta.' },
    @{ Rx = 'Adobe';               Dica = 'Adobe: os programas voltam pela conta Adobe; salve presets e projetos locais.' },
    @{ Rx = 'Steam';               Dica = 'Steam: os jogos podem ser copiados da pasta steamapps para não baixar tudo de novo.' },
    @{ Rx = 'Epic Games';          Dica = 'Epic Games: dá para reaproveitar a pasta dos jogos e usar "Localizar" no launcher.' },
    @{ Rx = 'WhatsApp';            Dica = 'WhatsApp: as conversas ficam no celular; no PC é só escanear o QR de novo.' },
    @{ Rx = 'AnyDesk|TeamViewer';  Dica = 'Acesso remoto: anote o ID e a senha de acesso não supervisionado, se usar.' }
)
