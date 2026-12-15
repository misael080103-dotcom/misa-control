# Etapa F: validação final e matriz de testes (5.4)

Branch `feature/cloud-boost-evolution`, canal beta. A 5.4 é a candidata à versão oficial: só vai para a `main` (o canal do Léo) depois de passar na matriz abaixo e com a aprovação do Misael.

## Corrigido nesta etapa
| Problema | Causa | Correção |
|---|---|---|
| Duas ou mais cópias do app abertas (vários ícones perto do relógio) | `Restart-App` fechava a janela; quando o app tinha aberto direto na bandeja, a janela nunca existiu e o processo antigo não terminava | Encerramento garantido: some o ícone da bandeja, desliga o Dispatcher e, por segurança, `Environment.Exit` em 2,5 s. Na 5.4.1, ao abrir, encerra as cópias antigas que já estavam rodando |
| Abertura de 5,7 s | Medido no `misa.log`: preparação 1,3 s, funções 1,2 s, estado do Windows 1,5 s | Autoteste, plano de energia original e histórico de velocidade passam para 1,2 s depois da janela; o log agora mostra só as partes que levaram 60 ms ou mais, arquivo por arquivo |
| Restauração cortada | Selo + título dentro de um `WrapPanel`: o título não quebrava a linha | Grade de duas colunas; o título quebra |
| "Não entendi como ganha os pontos" | Sem explicação na tela | Texto e dica no Painel: pontuação = parte das otimizações recomendadas para este PC que está ligada; não mede velocidade |
| Conflito de nome `$script:Etapas` (5.2) | Mesmo nome da Formatação guiada | Renomeado; conferência automática de nomes repetidos entre arquivos |

## Matriz de testes
Marcar no PC do Misael (Windows 11 Pro, notebook) e, se possível, no do Léo.

| # | Área | Teste | Esperado |
|---|---|---|---|
| 1 | Atualização | Abrir a 5.3, esperar o aviso no Painel ou clicar em Procurar atualização | Cartão "Cloud Boost 5.4 disponível" com "Atualizar agora"; reinicia sozinho; cartão "Agora você está no 5.4" |
| 2 | Atualização | Depois de atualizar, olhar a barra de tarefas | Só um Cloud Boost rodando |
| 3 | Abertura | Fechar pela bandeja (Sair) e abrir pelo atalho | Sem janela preta do PowerShell; abre sem erro |
| 4 | Abertura | Mandar o `misa.log` | Linha "Abertura: janela em … ms" com as partes lentas |
| 5 | Painel | Passar o mouse em "PONTUAÇÃO DO PC" | Explicação da pontuação |
| 6 | Modos | Economia, Equilíbrio, Desempenho, Turbo, Gamer e voltar | Cor e efeito de cada modo; nada fica com cor errada |
| 7 | Otimizações | Ligar e desligar uma; desfazer na Restauração | Registro com antes e depois; desfaz certo |
| 8 | Boost | Boost agora; depois "Desfazer Boost" | Pontuação sobe para 100; tudo desfeito em um clique |
| 9 | Restauração | Ver títulos compridos (Inicialização do Ableton) | Título quebra a linha, sem corte |
| 10 | Menu | Recolher e abrir pela setinha | Animação suave, nada cortado, nomes aparecem ao passar o mouse |
| 11 | Limpeza | Calcular e limpar | Lixeira centralizada; valor liberado bate com o registro |
| 12 | Raio-X | Examinar | Barra e scanner azuis; lista do mais grave ao menos grave |
| 13 | Rede | Diagnosticar com VPN ligada e desligada | Aponta a VPN; DNS não sugere o que você já usa |
| 14 | Drivers | Abrir a página | Saúde dos dispositivos certa |
| 15 | Benchmark | Testar tudo | Seis números e comparação com a referência |
| 16 | Histórico | Abrir 24 h e 7 dias | Gráfico e quatro cartões |
| 17 | Jogos | Abrir um jogo com perfil Desempenho e fechar | Perfil aplicado; modo volta; sessão no Latency Lab |
| 18 | Contador de FPS | No jogo: Ctrl+Shift+F, F7, F8/F9, F10/F11 | Mostra, move, transparência e tamanho; lembra depois |
| 19 | Bandeja | Fechar a janela; abrir de novo pelo ícone | Volta na mesma página; memória do app estável |
| 20 | Relatório | Gerar relatório | Arquivo em Downloads e texto copiado |

## Depois de aprovado
1. `$script:Beta = $false`, versão 5.4.
2. Publicar `MisaControl.ps1` e `versao.json` na `main` (o app do Léo recebe pelo aviso no Painel).
3. Zip "Cloud Boost 5.4" com o instalador para quem ainda não tem.
4. Marcar a tag `v5.4`.

## Fica para depois da versão oficial
- Tema claro refeito por inteiro (pausado na 5.3).
- Tema em pixel art.
- IA nativa do app.
- Teste de velocidade melhorado.
- Abertura ainda mais rápida, com base nas partes lentas do novo log.
- Engasgo ao entrar nas páginas mais pesadas (Restauração e Otimizações montam a lista inteira a cada visita).

## 5.4.2 (beta)

Pedido do usuário: opção para desligar o Windows Update (a regra do roteiro foi revista por ele).

- `wu_desligado`: políticas `NoAutoUpdate = 1` e `AUOptions = 2`. Não desativa serviços (o Windows 11 religa o serviço sozinho pelo WaaSMedic, e o Store e o Defender dependem dele). Fora do recomendado, reversível.
- `wu_drivers`: política `ExcludeWUDriversInQualityUpdate = 1`. Fora do recomendado, reversível.
- Abertura registra no log: automáticas ligadas/desligadas, dias desde a última instalação e reinício pendente. Com as automáticas desligadas há 30 dias ou mais, aparece um aviso.
- Não testado no Windows ainda.

## Lançamento: Cloud Boost 1.0 (interno 5.4.3)

Aprovado pelo usuário em 11/12/2026, depois de testar a 5.4.2.

- Nome mostrado: 1.0 (`$script:VersaoNome`). Número interno: 5.4.3, para as atualizações automáticas compararem certo com quem está na 5.x.
- Pacote de otimização: estado dos serviços lido direto do registro (antes era um Get-Service por serviço); a conferência da compressão de memória (Get-MMAgent, CIM) usa o último valor guardado e confere em segundo plano.
- Raio do modo Desempenho com amarelo próprio (#F8D24E). O dourado antigo era trocado pela cor de destaque e ficava azul.
- Publicado na main (versao.json + MisaControl.ps1), no beta com a mesma versão, tag v1.0 e zip `instalador/Cloud-Boost-1.0.zip`.
- Não testado no Windows: a leitura dos serviços pelo registro e a conferência em segundo plano.

## 1.1 beta (interno 5.5.0): padrão Apple e perda de pacotes

- Visual: mapa de cores `MapaApple` aplicado ao tema escuro na abertura (cinzas neutros do macOS, cores do sistema: azul 0A84FF, verde 30D158, vermelho FF453A, laranja FF9F0A, roxo BF5AF2; texto F5F5F7 / 98989D). Fundo sem tinta da cor do modo. Destaque "cloud" = azul do sistema com texto branco. Fonte Segoe UI Variable (Text e Display). Menu: item ativo cheio na cor de destaque, ícones na cor de destaque. Botões e cartões sem borda; Boost sem brilho.
- A fonte SF Pro da Apple não é usada: a licença dela só permite uso em aparelhos da Apple.
- Rede > Perda de pacotes: 150 pacotes a 15/s sem esperar resposta (ritmo de jogo); perda, atrasados (> máx(100 ms, 2,5× mediana)), ping médio, jitter e uma barra por pacote. "Onde está a perda?": descobre os saltos por TTL e testa todos juntos em 20 rodadas; perda real = começa num salto e continua (≥ 5%) até o fim.
- Otimização: transição de página mais curta (14 px, 280 ms; cascata de 30 ms), conteúdo carrega 300 ms depois (antes 460); Restauração só remonta a lista se o diário mudou.
- Não testado no Windows.

## 1.1 beta (interno 5.5.1): Liquid Glass

Base: o novo visual da Apple de 2025 (Liquid Glass, macOS Tahoe 26): barra lateral de vidro flutuando sobre o conteúdo, controles em cápsula, cantos concêntricos, efeito de borda na rolagem.

- Estilo escolhível (config `estilo`: `apple` padrão, `classico`), chave em Meu perfil > "Visual Apple (Liquid Glass)"; o app reabre para trocar.
- Apple: barra lateral solta (margem 10, cantos 18, filete de luz, sombra); janela com Mica (DWMWA_SYSTEMBACKDROP_TYPE = 2, só build 22621+) e fundo do tema a 84%; barra de título escura (DWMWA_USE_IMMERSIVE_DARK_MODE) nos dois estilos. Se o Windows recusar o Mica, fica o fundo sólido (registrado no log).
- Botões em cápsula (cantos 18, Boost 24), cartões com cantos 20, título 34, rótulos em "Primeira maiúscula" e semibold 12, faixa de borda no topo da rolagem.
- Nome da versão no manifesto (`nome`): o aviso no Painel mostra "1.1 beta", não o número interno.
- Otimização: tirados 6 efeitos de brilho borrado (Boost, pontuação, anéis do Monitor, velocímetro), que redesenhavam a cada quadro.
- Não testado no Windows.

## 1.1 beta 2 (interno 5.5.2): correções do vídeo de 11/12 (manhã)

- Limpeza: a lixeira (desenho maior que o próprio quadro, fora de alinhamento) virou uma vassoura num quadrado de 64 px centralizado; ao limpar, ela varre de um lado para o outro e levanta poeirinha; no fim volta ao descanso e aparece o "pronto".
- Raio-X: o anel que pulsa ganhou espaço (área de 90 px) e não é mais cortado.
- Menu lateral: itens com 32 px de altura e 2 px entre eles.
- Nitidez: UseLayoutRounding na janela (bordas e ícones alinhados aos pixels), texto ClearType, imagens em alta qualidade.
- Visual Apple liga e desliga ao vivo (Switch-Estilo): cores com a animação da troca de modo, barra flutuante e vidro entram e saem sem reabrir o app.
- Não testado no Windows.

## 1.1 beta 3 (interno 5.5.3)

- Otimizações: busca por intenção (sem acento, todas as palavras, com sinônimos do dia a dia: "lag", "travando", "lento", "bateria", "ableton", "update"...) e filtros "Gamer e input lag" (13 ajustes de mouse, teclado, jogos, prioridade e Power Throttling) e "Ligadas".
- Meu perfil: o cabeçalho (que lê o histórico CSV inteiro) só é refeito quando o histórico, a foto, o nome ou o modo mudam.
- Publicação agora para se qualquer conferência falhar (antes uma falha do check.py não impedia o envio).
- Não testado no Windows.

## Lançamento: Cloud Boost 1.1 (interno 5.5.4)

Aprovado pelo usuário em 11/12/2026 depois de testar a 1.1 beta 3. Publicado na main e no beta com o mesmo arquivo; zip `instalador/Cloud-Boost-1.1.zip`.

## 1.2 beta (interno 5.6.0): Apple refinado, Pixel art e Assistente

- Visual Apple: modos num seletor segmentado (bandeja escura, placa clara em relevo no escolhido).
- Estilo do app em Meu perfil: Apple, Clássico, Pixel art. Apple e Clássico trocam ao vivo; o Pixel art reabre o app (troca fontes e cantos da tela inteira).
- Pixel art: paleta Sweetie 16 (MapaPixel), fonte Pixelify Sans nos textos e Silkscreen nos títulos (licença OFL, em assets/fontes, baixadas e conferidas por SHA-256 na primeira escolha), cantos retos, cartões com borda de 2 px e sombra dura. Conversão aplicada ao XAML antes de montar a janela (Convert-XamlPixel); testada em lxml.
- Assistente (07pb_assistente): substitui a conversa pela API paga. Responde por intenção (upgrade, lentidão, jogos/input lag, áudio, temperatura, internet, espaço, bateria, drivers, Windows Update, meu PC) com os dados reais (peças lidas pelo WorkPC, último Raio-X, temperatura, disco) e botões de ação (abrir a página certa, ligar o modo, buscar a memória compatível no Google pelo tipo/formato/frequência).
- Não testado no Windows.

## 1.2 beta 2 (interno 5.6.1)

- Pixel: o recorte redondo do ícone do Raio-X não é mais zerado (só retângulos perdem o arredondado); janela com EdgeMode e texto Aliased (degraus); logo e vassoura redesenhados em pixel (grade de 2 e 4 px, cor de destaque do tema); segunda paleta PICO-8 (config `pixel_paleta`), troca na hora.
- Não testado no Windows.

## Lançamento: Cloud Boost 1.2 (interno 5.6.2)

Aprovado pelo usuário em 11/12/2026. Publicado na main e no beta; zip `instalador/Cloud-Boost-1.2.zip` (com a licença OFL das fontes).

## 1.2.7 beta (interno 5.6.9): pacote de otimização da abertura

Medido no PC do Misael (11/12, 6 aberturas): janela em ~3,8 s; partes lentas 01b_diario ~0,8 s (é o fim do 01_core), estado ~0,3 s, grades ~0,3 s, 05_ui_base ~0,3 s, 04_xaml ~0,3 s.

- Grades: as UniformGrid com margem negativa são marcadas no texto do XAML (regex, nome automático) e ajustadas por nome; antes uma função recursiva em PowerShell varria a árvore lógica inteira da janela.
- Pontos de restauração (Get-ComputerRestorePoint) e cálculo da limpeza saíram de antes da janela para o TimerDepoisAbrir.
- DLL nativa com nome pelo SHA-256 do código C#: só recompila quando o código muda, não a cada versão (a primeira abertura depois de atualizar ficava segundos mais lenta). DLLs antigas apagadas depois de abrir.
- Medição detalhada do 01_core (core_wpf, core_antes_nativo, core_nativo) para o próximo pacote.
- Não testado no Windows.

## 1.3 beta (interno 5.6.12): Raio-X de itens escondidos e quebrados

- 07n_raiox: Load/Run (HKCU e HKLM), Winlogon Shell/Userinit (e Shell na conta), Run/RunOnce e tarefas agendadas apontando para pasta temporária, eventos 1000/1002 do explorer.exe com o módulo que falhou, Application Popup (26), Service Control Manager (7000/7009/7023/7031/7034) e serviços automáticos apontando para executável que não existe.
- 07za_diagnostico (novo): desativar item escondido e corrigir Winlogon com confirmação e desfazer (tipo reg do diário); relatório em texto na Área de Trabalho; PowerShell de administrador depois de aviso.
- tools/parse_check.ps1: sintaxe conferida com o analisador oficial do PowerShell 7.4.6 (baixado do GitHub), recusando recursos só do PS7. 0 problemas.
- Não testado no Windows.

## 1.3.1 beta (5.6.13)
- Nova aba **Reparo do Windows**: digita o nome da DLL que falta e o app instala o pacote oficial da Microsoft (Visual C++ 2005–2022, DirectX, .NET 8, .NET 3.5) pelo winget/DISM. Lista o que está instalado e "Instalar tudo que falta". Nada de DLL hospedada por nós. Atalho para o reparo DISM/SFC da Manutenção. Assistente reconhece perguntas sobre DLL.
- Leveza: o Monitor mostra quanto o próprio Cloud Boost gasta (RAM e CPU). Na bandeja o relógio da tela vai a 5 s e a memória é devolvida ao Windows aos 8 s e depois a cada 10 min. Consumo registrado no log a cada 30 min.
- Não testado no Windows ainda.

## 1.3.2 beta (5.6.14)
- Nova aba **Plugins** (Ferramentas): lista vinda do GitHub (`plugins/catalogo.json`), pasta própria de plugins, instalar/atualizar/abrir/remover com conferência SHA-256. Primeiro plugin: **Organizador 1.0.2**, com atalhos Área de Trabalho, Downloads e Escolher pasta. Se o Organizador já estiver instalado separado, usa esse. Assistente leva para a aba ao falar de organizar.
- Não testado no Windows ainda.

## 1.3.3 beta (5.6.15) — pacote de otimização do app
- Primeira abertura: se a tarefa "Iniciar com o Windows" não existir, o app pede permissão uma vez e cria (admin, na bandeja, 20 s depois do logon). Chave "Abrir junto com o Windows" em Meu perfil.
- Abertura rápida a partir da 2ª vez: entrada animada mais curta (splash 0,3 s em vez de 0,7 s, saída 130 ms, entrada da janela 200 ms em vez de 420 ms).
- Junto com a 1.3.1: app mais leve na bandeja e consumo próprio no Monitor.
- Não testado no Windows ainda.

## 1.3.4 beta (5.6.16) — pacote de alinhamento e refinamento
- Ícone + texto centralizados em todos os botões e rótulos com ícone (22 blocos): os dois centralizados na vertical e o ícone 1,5 px mais baixo para alinhar com o meio das letras (antes o ícone ficava no topo e parecia subir).
- Limpeza rápida e Check-up do mesmo tamanho, em grade simétrica com "Procurar atualização".
- Botão principal no visual Clássico: claro com texto escuro (inspirado no Hydra). Apple, Pixel e Gamer continuam com a cor de destaque.
- Ícones mais nítidos (desenho alinhado aos pixels, sem franja colorida); ícone da bandeja no tamanho certo da tela.
- Pixel art: todo texto em tamanho inteiro, mínimo 13 (antes 11,5 e 12,5 ficavam ilegíveis); depois de trocar o estilo o app reabre em Meu perfil.
- Não testado no Windows ainda.

## 1.3.5 beta (5.6.17)
- Ícone giratório de "Procurar atualização" alinhado com a frase (tirada a altura fixa de 16 px que empurrava o desenho para baixo; agora igual aos outros ícones).
