# Auditoria do Misa Control 4.3.1 (base do Cloud Boost)

Data: 10/12/2026 · Branch: `feature/cloud-boost-evolution` · Ponto de retorno: branch `estavel-4.3.1` (igual à `main` publicada).

## 1. Proteção (Etapa A)

| Item | Situação |
|---|---|
| Git | Repositório `misael080103-dotcom/misa-control`. A `main` é o canal de atualização automática dos usuários. |
| Estado inicial | Sem alterações pendentes. `main` = 4.3.1 (commit `2513f15`). |
| Ponto de retorno | Branch `estavel-4.3.1` no GitHub (a tag `v4.3.1` existe só localmente: o envio de tags foi recusado pela conexão). |
| Código-fonte | Antes só o arquivo montado ia para o GitHub. Agora `src/` (27 módulos), `pacote/` (instalador) e `tools/` (montagem e checagens) estão versionados. |
| Montagem reproduzível | `python tools/build.py` gera um `MisaControl.ps1` idêntico ao publicado (conferido byte a byte, ignorando fim de linha). |
| Dados sensíveis | Nenhuma credencial no repositório. A chave da Misa IA fica só no PC do usuário, cifrada com DPAPI. |
| Trabalho novo | Só na branch. A `main` (e as atualizações automáticas) não muda até a validação. |

## 2. Estrutura

- **Tecnologia:** PowerShell 5.1 + WPF/XAML, num único script montado a partir de `src/` em ordem alfabética. Um lançador em C# (`Launcher.cs`) é compilado na instalação e chama uma tarefa agendada com privilégio máximo, para abrir sem o aviso do UAC.
- **Tamanho:** 10.666 linhas em 27 módulos. Os maiores: `04_xaml.ps1` (interface, 1.858), `05_ui_base.ps1` (motor da interface e modos, 1.199), `07e_jogos.ps1` (574), `07g_ia2.ps1` (606).
- **Execução assíncrona:** `Start-Async` (runspace separado + DispatcherTimer) para tudo que é pesado; `Start-Tarefa` para comandos longos com log e barra de progresso.
- **Instância única:** mutex `Local\MisaControl_Instancia` + evento para mostrar a janela já aberta.
- **Dados do usuário:** `%LOCALAPPDATA%\MisaControl` (configuração, backups por otimização, histórico CSV, erro.log, ganhos.txt, ventoinha.log).
- **Dependências externas:** winget (instalar programas e reparo de jogos), Windows Update API (drivers), Cloudflare (teste de velocidade), GitHub (atualização), API da Anthropic (Misa IA, opcional). Nenhuma biblioteca de terceiros embutida.

## 3. Classificação das funcionalidades

Legenda: ✅ funcionando · 🔧 funciona, precisa melhorar · ◐ parcial · ⚠️ funciona, com risco · ✖ não implementado · ⛔ não recomendado.

"Funcionando" aqui quer dizer: testado no Windows real (ASUS VivoBook X513EAN, Windows 11 Pro), pelo uso do Misael ou pelos testes feitos no modo de teste. O que só passou nas checagens automáticas aparece como ◐.

| Área | Funcionalidade | Estado | Observação |
|---|---|---|---|
| Painel | Pontuação, RAM, atalhos, saudação | ✅ | |
| Modos | Economia, Equilíbrio, Desempenho, Turbo e Gamer | 🔧 | Funcionam. O plano de energia original do usuário não é guardado: "Desfazer tudo" volta para o Equilibrado do Windows, mesmo que a pessoa usasse outro plano. Turbo/Gamer **param** SysMain e WSearch (não desativam) e religam ao sair. |
| Modos | Ventoinha por modo (ASUS ATKACPI) | 🔧 | Funciona no VivoBook (perfil forte). Outras marcas: só a política de resfriamento do Windows. Não dá para escolher a % da ventoinha. |
| Modos | Resfriamento (Turbo Boost pausado) | ✅ | Temperatura caiu de 62 para 53 °C no teste. Guarda e devolve o valor original de cada plano. |
| Otimizações | 35 ajustes com backup individual e reversão | 🔧 | O backup existe, mas fica guardado só até desfazer, sem horário nem resultado. Não há registro do que mudou de fato. |
| Otimizações | Integridade de Memória (VBS/HVCI) | ⚠️ | Opcional e explicada, mas reduz uma proteção do Windows. Faltava pedir confirmação com o risco. |
| Otimizações | HAGS, tela cheia otimizada, fila do mouse | ⚠️ | Marcadas como "Duvidoso"/placebo, corretamente. Ficam como opcionais. |
| Otimizações | Telemetria, Copilot, Recall, IA nos apps | ✅ | Por política de registro, reversíveis. |
| Otimizações | Windows Update sem reinício automático | ✅ | Não desliga o Windows Update. |
| IA | Recomendações por otimização, inicialização e prioridade | ✅ | Por regras, sem internet. |
| IA | Pergunte à Misa IA (conversa) | ◐ | Precisa da chave do usuário. Para vender, precisa de um servidor intermediário. |
| Diagnóstico | Raio-X do PC | 🔧 | Testado: achou o problema real de antivírus. O alarme de disco foi corrigido na 4.1 (contava pendrive e leitor de cartão). |
| Diagnóstico | Meu PC, check-up, upgrade, comparação | ✅ | |
| Diagnóstico | Monitor em tempo real | ✅ | A temperatura depende do sensor ACPI (nem todo PC informa). |
| Diagnóstico | Relatório do PC | 🔧 | Corrigido na 4.3.1 (OneDrive). Ainda não confirmado no PC do Léo. |
| Inicialização | Ligar e desligar programas | ✅ | O byte original de "aprovado" não é guardado; ao religar, grava "ligado" (efeito equivalente). |
| Limpeza | Temporários, caches, lixeira, navegadores | ✅ | Análise prévia, seleção individual e confirmação. Arquivos em uso são pulados. Não toca em pastas pessoais. |
| Apps | Remover apps de fábrica | ⚠️ | **Não tem reversão automática**: avisa para reinstalar pela Store. A remoção "provisionada" vale para novos usuários. |
| Prioridade | Prioridade fixa por programa (IFEO) | ✅ | Bloqueia processos do Windows. Reversível. |
| Jogos | Biblioteca Steam/Epic, Jogar otimizado, FPS na tela | 🔧 | O FPS vem do PresentMon (quando existe). Não restaura o modo anterior sozinho ao fechar o jogo em todos os casos (a conferir). |
| Jogos | Reparo de jogos (DLLs/pacotes oficiais) | ◐ | Só instala pacotes oficiais da Microsoft pelo winget. Não testado no Windows. |
| Drivers | Lista e Windows Update de drivers | ✅ | Ponto de restauração antes. Instala só com o clique ou com a opção semanal ligada pelo usuário. |
| Manutenção | Revisão completa (CHKDSK/DISM/SFC), rede, Explorer | ✅ | Testado. Acentos do log corrigidos na 4.1. |
| Rede | Teste de velocidade, ping, perda de pacotes, DNS | 🔧 | Testado. A troca de DNS não guarda o DNS anterior de cada adaptador: "Voltar ao automático" pode não ser o que a pessoa tinha. |
| Restauração | Ponto de restauração, histórico, desfazer tudo | ◐ | O histórico é só texto (data, ação, item). Não dá para desfazer um item ou um conjunto específico a partir dele. |
| Sistema | Bandeja, iniciar com o Windows, atualização automática | ✅ | Atualização confere o SHA-256 antes de trocar o arquivo. |
| Sistema | Logs | ◐ | `erro.log` sem nível, sem tamanho máximo e sem registro das ações que deram certo. |
| Sistema | Proteção contra execução duplicada | 🔧 | Instância única ok. Dentro do app, dava para clicar em "Boost" e "Desfazer tudo" ao mesmo tempo. |
| Sistema | Validação das otimizações | ✖ | Nada conferia se a lista de otimizações estava bem formada (caminho de registro válido, tipo, serviço). |
| Benchmark | Teste de CPU/GPU/RAM/SSD, antes e depois | ✖ | Só existem os ganhos medidos (boot, RAM, limpeza) e o teste de internet. |
| Histórico | Gráficos de desempenho ao longo do tempo | ✖ | O Monitor só mostra o último minuto. |
| Latência | PresentMon (1% low, frame time, GPU busy) | ◐ | Só FPS. |
| Marca | Cloud Boost (logo vetorial, ícones, cores) | ✖ | Etapa E. |

## 4. Riscos encontrados

1. **Remoção de apps sem volta automática.** O usuário é avisado, mas o registro precisa deixar claro o que foi removido e como reinstalar.
2. **Plano de energia original perdido.** Quem usava um plano próprio volta para o Equilibrado ao "Desfazer tudo".
3. **DNS anterior perdido.** Quem tinha DNS fixo (empresa, VPN) perde a configuração ao trocar.
4. **Otimização que reduz segurança (VBS) sem confirmação específica.**
5. **Operações simultâneas.** Boost, desfazer tudo e perfis podiam rodar ao mesmo tempo e brigar pelo mesmo ajuste.
6. **Sem trilha de auditoria.** Não havia como saber o valor exato antes e depois de cada mudança, nem se ela funcionou.
7. **Sem testes automatizados que rodem no Windows.** Hoje as checagens são estáticas (XAML, nomes, chaves). O PowerShell não roda no ambiente de desenvolvimento.

Sem riscos encontrados nestes pontos: nada desliga Defender, Firewall ou Windows Update. Não há BCD, HPET, timer resolution nem `bcdedit`. Os serviços só vão para "Manual" ou "Desativado" quando são não essenciais e reversíveis.

## 5. Plano da Etapa B (implementado nesta branch)

- **Central de Restauração:** um diário de todas as mudanças, com valor original, valor novo, horário, resultado e forma de desfazer. Dá para desfazer item a item ou o conjunto inteiro (um Boost, um perfil).
- **Plano de energia original e DNS anterior** guardados antes da primeira mudança e devolvidos ao desfazer.
- **Log com níveis** (`misa.log`, com limite de tamanho), registrando também o que deu certo.
- **Trava de operação:** uma operação grande por vez.
- **Confirmação com o risco** nas otimizações que reduzem proteção.
- **Autoteste das otimizações** ao abrir: confere se cada definição é válida e registra os problemas.
