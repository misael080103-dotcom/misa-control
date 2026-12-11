# Etapa E: marca Cloud Boost (beta 5.0)

Branch `feature/cloud-boost-evolution`, canal beta. O oficial (`main`) continua na 4.4.4.

## O que mudou (visível)
- Nome em toda a interface: Misa Control → **Cloud Boost**; Misa IA → **Cloud IA**.
- Logo vetorial: nuvem branca com raio azul num quadrado com gradiente ciano (#5BD8FF) → azul (#1F6FE6). Feito em XAML (menu, abertura e instalador) e em `.ico` (16 a 256 px).
- Cor de destaque nova **Cloud** (`2F8CFF / 58A9FF / 5BD8FF / 1F6FE6`), padrão do app e cor do modo Equilíbrio. Quem estava no dourado antigo passa para o Cloud uma vez; o Ouro continua disponível em Meu perfil.
- O logo fica sempre com as cores da marca, mesmo quando a interface veste a cor do modo.
- Pacote: `Instalar Cloud Boost.cmd`, instalador com o logo novo, atalhos "Cloud Boost", LEIA-ME 5.0.

## Migração de quem já tem instalado (`src/01c_marca.ps1`)
- O ícone vai dentro do script e é gravado em `%LOCALAPPDATA%\MisaControl\cloudboost.ico`, então a atualização pelo app já traz o ícone novo (janela e bandeja).
- Uma vez: os atalhos "Misa Control.lnk" (Área de Trabalho e Menu Iniciar) viram "Cloud Boost.lnk" com o ícone novo; "Aplicativos instalados" mostra Cloud Boost; o `Desinstalar.ps1` instalado passa a apagar também o atalho novo.

## O que NÃO mudou (de propósito, para não quebrar instalações)
- Pastas `%LOCALAPPDATA%\MisaControl` e `%ProgramData%\MisaControl`, arquivo `MisaControl.ps1` e `MisaControl.exe`.
- Tarefas agendadas `\Misa\Misa Control`, `Misa Control - Iniciar com o Windows`, `Misa Control - Revisao semanal`.
- Mutex, AppUserModelID, plano de energia "Misa Turbo", chave de desinstalação `...\Uninstall\MisaControl`.
- Repositório e canal de atualização.
- Ícone embutido do `MisaControl.exe` antigo (os atalhos usam o ícone novo por cima; uma reinstalação gera o exe com o ícone novo).

## Não testado
Nada rodou num Windows ainda. Pontos de atenção: renomear os atalhos, ícone de atalho fixado na barra de tarefas (o Windows guarda uma cópia; desafixar e fixar de novo resolve).

## Roteiro de teste
1. Atualizar pelo app. Conferir: logo e nome no menu, na abertura e no ícone da bandeja.
2. Conferir os atalhos da Área de Trabalho e do Menu Iniciar (nome e ícone) e "Aplicativos instalados".
3. Trocar de modo: o logo continua azul; a interface muda de cor como antes.
4. Testar o tema claro.
5. Instalar pelo zip "Cloud Boost 5.0 beta" num PC sem nada (opcional).

---

## 5.1: ajustes pedidos depois da 5.0
- **Logo:** nuvem original com um raio azul preenchido (formato clássico de raio), um pouco menor, no lugar onde ficava a seta.
- **Botão de tema** (`src/07x_tema.ps1`): no menu, acima do "Modo atual". Sol e lua giram e trocam; o tema novo se espalha numa onda circular a partir do botão (foto da tela + recorte circular animado em 950 ms). Atalho T fora de campos de texto. Sem animação quando os efeitos estão desligados. A escolha fica salva (`tema`).
- **Atualização automática** (`src/07k_atualizar.ps1`): verifica 40 s depois de abrir e de hora em hora. Achou versão nova: baixa, confere o SHA-256, troca o arquivo e mostra um cartão no Painel com contagem de 15 s ("Reiniciar agora" ou "Depois"). Não reinicia durante jogo ou tarefa em andamento. "Depois" reinicia quando a janela for para a bandeja. Na bandeja, reinicia em silêncio. Depois de reiniciar, o Painel mostra "Agora você está no Cloud Boost X" com o que mudou.
- **Sem janela do PowerShell:** o reinício cria o processo sem console (`CreateNoWindow`); as tarefas `\Misa\Misa Control` e `...Iniciar com o Windows` passam a abrir por um `iniciar.vbs` (wscript, janela oculta desde o início). Instalações existentes são migradas uma vez pelo próprio app; instalações novas já saem assim (`Permissoes.ps1`).
