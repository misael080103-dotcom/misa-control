# Etapa B: segurança e infraestrutura (4.4 beta)

Branch `feature/cloud-boost-evolution`. Nada disso está na `main`, então os usuários do canal oficial continuam na 4.3.1.

## O que foi feito

| Item | Como funciona | Arquivos |
|---|---|---|
| **Diário de alterações** | Toda mudança grava uma linha em `%LOCALAPPDATA%\MisaControl\Restauracao\diario.jsonl` com: id, data, categoria, item, ação, **valor antes**, **valor depois**, resultado (`ok`, `parcial`, `falhou`), lote, forma de desfazer, observação e versão do app. | `src/01b_diario.ps1` (novo) |
| **Desfazer item a item** | Cada linha reversível tem o botão "Desfazer". Tipos suportados: otimização (volta pelo backup original), reaplicar uma otimização desfeita, valor de registro, item da inicialização (devolve os bytes originais de "aprovado"), DNS por adaptador, modo de desempenho e resfriamento. O que foi desfeito vai para `desfeitos.txt`, e o diário nunca é apagado nem reescrito. | `01b_diario.ps1`, `07_paginas_b.ps1` |
| **Desfazer em conjunto** | Boost, perfis, sugestões da Misa IA e "desfazer tudo" viram um **lote**. A tela agrupa o lote num cartão com "Desfazer o conjunto", que desfaz da alteração mais nova para a mais antiga. | `05_ui_base.ps1`, `07_paginas_b.ps1`, `07g_ia2.ps1`, `06_paginas_a.ps1` |
| **Registrado mas sem volta** | Apps removidos e limpezas aparecem com "Não volta pelo app" e a orientação (reinstalar pela Store; temporários não fazem falta). | `06_paginas_a.ps1`, `07_paginas_b.ps1` |
| **Plano de energia original** | Guardado (GUID) antes da primeira troca de modo. "Desfazer tudo" volta para ele, se ainda existir, e não mais sempre para o Equilibrado. | `01b_diario.ps1`, `05_ui_base.ps1`, `08_main.ps1` |
| **DNS anterior** | Antes de trocar, guarda o DNS de cada adaptador e se era automático ou fixo. Desfazer devolve exatamente o que era. | `07_paginas_b.ps1` |
| **Log com níveis** | `misa.log` com INFO, AVISO e ERRO. Passando de 1 MB, vira `misa.log.anterior`. O `erro.log` antigo continua, e os erros também vão para o `misa.log`. | `01b_diario.ps1`, `01_core.ps1` |
| **Trava de operação** | Boost, perfil, sugestões da IA, desfazer tudo e desfazer conjunto não rodam ao mesmo tempo (aviso "Espere terminar"). Uma trava esquecida por erro se solta sozinha em 4 minutos. | `01b_diario.ps1` |
| **Confirmação de risco** | Otimizações com campo `Risco` pedem confirmação com o texto do risco antes de ligar. Hoje só a Integridade de Memória (VBS) tem esse campo. | `02_tweaks.ps1`, `06_paginas_a.ps1` |
| **Autoteste** | Ao abrir, confere as 35 definições (Id único, nome, descrição, caminho de registro HKLM/HKCU, tipo do valor, início de serviço válido) e registra o resultado no `misa.log`. | `02_tweaks.ps1`, `08_main.ps1` |
| **Falha visível** | Se o `Apply` de uma otimização der erro, o erro fica no diário e volta para quem chamou (o Boost marca "não aplicado" em vez de contar como sucesso). | `02_tweaks.ps1` |
| **Central de Restauração (tela)** | A página Restauração mostra o resumo (quantas alterações, quantas reversíveis, pontos de restauração), filtros "Tudo" e "Dá para desfazer", cartões por lote, antes e depois em fonte monoespaçada, resultado colorido e "Exportar o registro" (txt em Downloads). O histórico antigo continua embaixo. | `04_xaml.ps1`, `07_paginas_b.ps1` |
| **Canal de testes** | A 4.4 beta se atualiza por `beta/versao.json` desta branch, não pela `main`. | `beta/`, `tools/build.py` |

## Testes feitos (e o que eles não cobrem)

**Feitos aqui (automáticos, estáticos):**
- O XAML carrega como XML válido, com 353 nomes de controle.
- Toda referência `$script:UI.X` aponta para um controle que existe.
- Nenhum `Setter TargetName` aponta para alvo inválido.
- Nenhuma variável colide com o nome de um parâmetro (PowerShell não diferencia maiúsculas).
- Chaves, parênteses e colchetes balanceados nos 28 módulos e no script montado.
- Todas as funções novas e as chamadas por elas existem e são definidas uma vez só.
- `tools/build.py` reproduz a 4.3.1 publicada quando roda sobre os fontes originais.

**Não feito: nada desta etapa rodou no Windows ainda.** O ambiente de desenvolvimento não tem PowerShell. Até alguém testar num PC de verdade, tudo da tabela acima está como **◐ implementado, falta testar**.

## Roteiro de teste no PC (para aprovar a etapa)

1. Instalar o "Misa Control 4.4 beta" e conferir "versão 4.4 beta" embaixo do logo.
2. Abrir Restauração: precisa aparecer o resumo e "Nada registrado ainda".
3. Em Otimizações, ligar e desligar uma otimização. Na Restauração, conferir as duas linhas com antes e depois, depois clicar em "Desfazer" na linha "Aplicada" e ver o botão da otimização desligar.
4. Rodar o Boost. Na Restauração, conferir o cartão "Boost" agrupado e testar "Desfazer o conjunto".
5. Trocar Equilíbrio → Turbo → Equilíbrio e desfazer a última troca pela Restauração.
6. Trocar o DNS para Cloudflare e desfazer pela Restauração. Em Rede e ping, o DNS precisa voltar ao que era.
7. Desligar um programa da Inicialização e desfazer pela Restauração.
8. Ligar a Integridade de Memória: precisa aparecer a confirmação com o risco. Cancelar.
9. Clicar em Boost e, durante a aplicação, tentar "Desfazer tudo": precisa aparecer "Espere terminar".
10. Exportar o registro e abrir o txt em Downloads.
11. Abrir `%LOCALAPPDATA%\MisaControl\misa.log` e procurar a linha "Autoteste: 35 otimizações válidas".

## Limitações conhecidas

- O botão "Desfazer" de uma otimização usa o backup original. Se ela já foi desfeita por outro caminho, o diário avisa que não pôde voltar, e não força nada.
- Remoção de apps continua sem volta automática (nenhuma API do Windows reinstala um app da Store de forma confiável sem a Store).
- O registro só começa nesta versão: o que foi feito antes aparece no "Histórico anterior", sem antes e depois.

## Resultado do primeiro teste no PC (10/12/2026, 4.4 beta)

Registro exportado pelo Misael (ASUS VivoBook, Windows 11 Pro build 26300):

| Item testado | Resultado |
|---|---|
| Diário: modos (Equilíbrio, Desempenho, Turbo) | ✅ anotado com antes e depois |
| Desfazer troca de modo | ✅ (as linhas viraram "DESFEITO" e o modo voltou) |
| Diário: Inicialização (atalho do Ableton) | ✅ guardou os bytes originais de aprovação |
| Desfazer Inicialização (ligar e desligar) | ✅ voltou aos bytes originais |
| Exportar o registro | ✅ |
| Otimização "Desligar Widgets" | ❌ o valor `HKLM\SOFTWARE\Policies\Microsoft\Dsh\AllowNewsAndInterests` não grava neste PC (continua "não existe" depois de aplicar). É o "21 de 22" que aparecia desde as versões antigas. |
| Clique duplo na Inicialização | ⚠️ gerou "desligado" e "ligado" no mesmo segundo |

Correções na 4.4.1 beta:
- Quando nenhuma parte de uma otimização (só de registro) grava, ela é marcada **"Bloqueado pelo Windows neste PC"**, sai da pontuação e do Boost, e o diário traz o motivo (o erro do Windows ou "o valor sumiu logo depois"). Se um dia gravar, ela volta a contar sozinha.
- O toggle da Inicialização ignora um segundo clique em menos de 0,45 s.

Ainda falta testar: Boost com "Desfazer o conjunto", DNS, Integridade de Memória, trava de operação e autoteste no `misa.log`.

## Segundo teste no PC (10/12/2026, 4.4.1 beta)

| Item testado | Resultado |
|---|---|
| Widgets bloqueado | ✅ Motivo registrado: "Tentativa de execução de uma operação não autorizada" ao gravar `HKLM\SOFTWARE\Policies\Microsoft\Dsh`, mesmo com o app como administrador (permissão da chave). Marcado como bloqueado e fora da pontuação. |
| DNS trocar e desfazer | ✅ Guardou a VPN do McAfee (fixo) e o Wi-Fi (automático) e devolveu os dois. |
| Boost em conjunto | ❌ A troca de modo do Boost era gravada 0,5 s depois, já fora do lote. Corrigido na 4.4.2: o lote vai junto com a troca adiada. |

## Terceiro teste no PC (10/12/2026, 4.4.2 beta)

| Item testado | Resultado |
|---|---|
| Boost em conjunto | ✅ Power Throttling + Prioridade + modo Desempenho aplicados às 20:26:56–57 e desfeitos juntos às 20:27:34–35 (voltou a Equilíbrio). |
| Clique duplo em Otimizações | ⚠️ "Prioridade para o que você está usando" foi desfeita duas vezes em 1 s: a primeira devolveu os valores guardados (10 / -1, que já estavam assim antes do Misa, provavelmente de outro otimizador), a segunda, sem cópia, apagou os valores. Corrigido na 4.4.3 (segundo clique em menos de 0,45 s é ignorado). |
| Texto do DNS | "DNS: Google: DNS" → "Trocado: DNS Google" (4.4.3). |
