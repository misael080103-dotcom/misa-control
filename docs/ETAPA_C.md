# Etapa C: motor inteligente e motor adaptativo (4.5 beta)

Branch `feature/cloud-boost-evolution`, canal de testes. A `main` continua na 4.4.4.

## O que foi feito

### 1. Perfil do PC (`src/02b_motor.ps1`)
Medido em segundo plano toda vez que o app abre e guardado em `%LOCALAPPDATA%\MisaControl\perfil_pc.json`, para já valer na abertura seguinte. O resumo vai para o `misa.log` ("Perfil do PC: ..."). Itens medidos:
- notebook ou desktop e se tem bateria;
- RAM em GB;
- processador (nome, núcleos, threads, marca);
- placas de vídeo (nome, se é dedicada, versão do WDDM tirada da versão do driver);
- disco do Windows (SSD, NVMe ou HD);
- build, versão e edição do Windows (se é o 11);
- se a Integridade de Memória (HVCI) está rodando;
- se a hibernação existe.

### 2. Ficha técnica de cada uma das 35 otimizações
Cada otimização tem: identificador (já existia), descrição (já existia), **justificativa técnica**, **benefício**, **risco**, **regra de compatibilidade com o PC**, estado atual, forma de aplicar e forma de desfazer (as duas já existiam). A ficha aparece em **"O que muda exatamente?"**, junto com os valores do registro.

### 3. Regras de compatibilidade verificáveis

| Otimização | Regra | Resultado |
|---|---|---|
| Compressão de memória, Núcleo na RAM | RAM < 16 GB | **Não serve** |
| Agendamento de GPU (HAGS) | WDDM < 2.7 | **Não serve** · senão "teste e compare" |
| Inicialização Rápida | hibernação desligada | **Não serve** (já não existe) |
| Integridade de Memória | HVCI já desligada (e não foi o Misa) | **Não serve** (nada a desligar) |
| Janelas otimizadas para jogos | build < 22621 | **Não serve** |
| Copilot, IA nos apps | Windows 10 | **Não serve** |
| Recall | build < 26100 | **Não serve** |
| SysMain, Indexação | Windows em SSD | Com ressalva (não ganha nada) |
| Power Throttling | notebook | Com ressalva (bateria) |
| Visual leve | vídeo integrado ou < 12 GB | Explica que faz diferença |

O que **não serve**:
- **Nunca é aplicado**: `Invoke-Tweak` recusa e registra no diário "Não aplicada: não serve para este PC". Isso vale para o Boost, os perfis, as sugestões da IA e o botão.
- **Sai da pontuação** e do Boost.
- Na tela, aparece o selo cinza **"Não serve para este PC"** e o botão fica travado, com o motivo na dica. Se ela já estava ligada antes, continua dando para desligar.
- A Misa IA sugere desfazer as que estão ligadas e não servem.
- O filtro "Melhor não mexer" mostra as duas listas juntas.

Sem perfil (primeira abertura, ainda medindo), nada é bloqueado por falta de dado.

### 4. Motor adaptativo (`src/07s_adaptativo.ps1`)
A cada 45 s, só com a janela aberta, ele faz uma leitura leve do momento: tomada ou bateria e carga, memória, temperatura (a do Monitor), DAW aberta e jogo da biblioteca aberto. Se fizer sentido, mostra **uma** sugestão no Painel. Regras, em ordem de prioridade:

| Situação | Sugestão |
|---|---|
| Temperatura ≥ 88 °C, sem resfriamento, fora do modo Gamer | Ligar o Resfriamento |
| Bateria ≤ 30%, fora da tomada | Modo Economia |
| Turbo ou Gamer na bateria | Voltar ao Equilíbrio |
| De volta à tomada, ainda em Economia | Voltar ao Equilíbrio |
| Memória ≥ 88% | Liberar memória |
| Ableton, FL, REAPER, Cubase, Studio One ou Bitwig aberto, em Economia ou Equilíbrio | Modo Desempenho |
| Jogo da biblioteca aberto, fora do Turbo ou Gamer | Modo Gamer |

- **Nada muda sozinho**: só com "Fazer isso". As mudanças entram no diário normalmente (é possível desfazer).
- "Agora não" cala a sugestão por 1 hora; "Não sugerir isso" cala para sempre.
- **Meu perfil > Sugestões da Misa IA** liga ou desliga tudo. Ao religar, volta também o que tinha sido calado.

## Testes feitos aqui
- Estáticos: XAML (361 nomes), referências aos controles, alvos de setter, colisão de variáveis, balanceamento dos módulos, existência das funções.
- **Nada rodou no Windows.** As regras de compatibilidade foram escritas contra o perfil conhecido do ASUS do Misael: 20 GB, Iris Xe com driver 31.x (WDDM 3.1), NVMe, Windows 11 build 26300. Lá, o esperado é **nenhuma** otimização "Não serve".

## Roteiro de teste no PC
1. Instalar a 4.5 beta e conferir "versão 4.5 beta".
2. Esperar uns 10 s e abrir `misa.log`: deve ter a linha "Perfil do PC: 20 GB, notebook, vídeo Intel(R) Iris(R) Xe Graphics (WDDM 31), SSD, build 26300, Professional".
3. Em Otimizações, abrir "O que muda exatamente?" do **Agendamento de GPU**: devem aparecer POR QUE, BENEFÍCIO, RISCO e "NESTE PC: compatível, com ressalva".
4. Em Otimizações, nenhuma deve estar "Não serve para este PC" no ASUS. No PC do Léo, pode haver (ex.: se tiver 8 GB, a compressão de memória).
5. Abrir o Ableton com o modo em Equilíbrio, voltar ao Painel e esperar até 45 s: deve aparecer "Ableton Live aberto" com "Modo Desempenho". Testar "Agora não".
6. Tirar da tomada e pôr no Turbo: deve aparecer "Modo de tomada ligado na bateria".
7. Clicar em "Não sugerir isso" numa sugestão e depois, em Meu perfil, desligar e ligar as Sugestões.

## Limitações
- A temperatura vem do sensor ACPI. Em PCs sem ele, a regra de calor nunca dispara.
- O jogo só é reconhecido se estiver na biblioteca de Jogos (Steam, Epic ou adicionado à mão).
- WDDM pela versão do driver é uma convenção da Microsoft que os fabricantes seguem. Um driver fora do padrão pode dar uma leitura errada (nesse caso, a regra só mostra "com ressalva", porque o 0 é ignorado).
