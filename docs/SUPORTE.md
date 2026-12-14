# Cloud Boost: base de suporte

Problemas que já apareceram em PCs reais, para montar o suporte aos clientes.
Cada caso tem: o que o cliente vê, a causa, como resolver e o estado (resolvido no app ou não).
Acrescentar um caso novo sempre que aparecer.

---

## Como coletar informações do cliente

**Registros do app** (sempre pedir primeiro):
1. Windows + R, colar `%LOCALAPPDATA%\MisaControl` e Enter.
2. Mandar os arquivos `misa.log` e `erro.log` (o `erro.log` só existe se houve erro).

**Ver o erro na hora** (quando o app não abre):
1. Windows + R, colar e dar Enter:
   `powershell -NoExit -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\MisaControl\app\MisaControl.ps1"`
2. A mensagem em vermelho diz o motivo. Pedir um print.

**Bloqueio do antivírus:** Segurança do Windows > Proteção contra vírus e ameaças > Histórico de proteção > item mais recente. Pedir print do nome da ameaça e do arquivo.

---

## 1. Não abre depois de atualizar ou instalar (antivírus bloqueia)

- **O cliente vê:** atualizou ou instalou normalmente, mas o app não abre. Rodando pelo PowerShell aparece: "Este script contém conteúdo mal-intencionado e foi bloqueado pelo software antivírus" (`ScriptContainedMaliciousContent`).
- **Causa:** o antivírus (Defender) analisa scripts PowerShell pelo comportamento e confunde partes do app com vírus (baixar a própria atualização, criar tarefas de inicialização, gravar arquivos a partir de código embutido, mexer na política do Windows Update).
- **Primeiro caso:** notebook do Léo, 11/12/2026, atualizando do Misa Control 4.4.4 para o Cloud Boost 1.2.
- **Resolver:** NÃO pedir para desligar o antivírus nem permitir a ameaça. A correção é no app. Pegar o nome da ameaça no Histórico de proteção.
- **Correção 1.2.1 (11/12):** tirados os trechos mais típicos de vírus: `VirtualAlloc` no teste de disco do Benchmark (trocado por memória comum do .NET alinhada à mão), `Invoke-Expression` (trocado por bloco de script) e o ícone embutido em base64 (agora vem do `misa.ico` instalado). Ainda suspeito: o `iniciar.vbs` que abre o app escondido com o Windows.
- **Estado:** em teste no notebook do Léo. Nunca tinha sido testado com o Defender ligado (o PC de desenvolvimento estava com a proteção em tempo real desligada). Testar toda versão num PC com Defender ligado antes de lançar.
- **Longo prazo:** assinatura digital do script e do instalador (certificado de assinatura de código), que reduz muito esse tipo de bloqueio.

## 2. A atualização não aparece

- **O cliente vê:** clica em "Procurar atualização" e diz que já está na mais nova, mas saiu versão nova.
- **Causas:**
  - O GitHub guarda o aviso de versão por uns 5 minutos depois de publicar. Esperar e tentar de novo.
  - Canal errado: o arquivo `%LOCALAPPDATA%\MisaControl\app\canal.txt` diz de onde ele busca (oficial = `main`; teste = branch beta). O **instalador sempre grava o canal oficial**: quem estava no teste e roda o instalador volta para o oficial.
- **Resolver:** esperar 5 minutos; conferir o `canal.txt`. Para atualizar, usar "Procurar atualização" em vez de rodar o instalador de novo.
- **Estado:** pendente uma chave "Receber versões de teste" em Meu perfil.

## 3. Vários ícones do Cloud Boost na bandeja (perto do relógio)

- **Causa:** cópias antigas do app continuavam rodando depois de reiniciar ou atualizar.
- **Estado:** resolvido na 5.4 (encerramento garantido ao reiniciar) e 5.4.1 (encerra sobras ao abrir). Se aparecer, reiniciar o PC uma vez.

## 4. Erro "Coleção tinha tamanho fixo" ao abrir

- **Causa:** nome de variável repetido entre duas partes do app (versão 5.2).
- **Estado:** resolvido na 5.2.1. O build confere nomes repetidos.

## 5. Janela preta, transparente demais ou estranha no Visual Apple

- **Causa possível:** o vidro do Windows 11 (Mica) se comporta diferente conforme a placa de vídeo e a versão do Windows. Só liga no Windows 11 22H2 ou mais novo; se o Windows recusar, o app usa fundo sólido e registra no log.
- **Resolver:** Meu perfil > Estilo do app > Clássico.

## 6. Tema Pixel art não troca

- **Causa:** na primeira vez, o app baixa as fontes (uns 110 KB). Sem internet, não troca e mostra o aviso.
- **Resolver:** conectar à internet e escolher de novo.

## 7. Ping alto, jogo com lag

- **Causas comuns:** VPN ligada (no PC de desenvolvimento a VPN da McAfee levou o ping de 10 ms para 365 ms); Wi-Fi fraco; DNS mais lento.
- **Resolver:** Rede e ping > diagnóstico e teste de perda de pacotes ("Onde está a perda?" mostra se é o roteador, o provedor ou mais longe).

## 8. Otimizações "voltando" sozinhas ou brigando

- **Causa:** outro otimizador instalado junto (ex.: Galdino Control). Um muda, o outro desfaz.
- **Resolver:** desfazer as otimizações do outro programa, desinstalar, reiniciar e usar "Aplicar o que eu recomendo".

## 9. Windows Update trocando drivers (áudio, vídeo)

- **Resolver:** Otimizações > "Windows Update não troca drivers". Para parar as atualizações automáticas: "Desligar as atualizações automáticas do Windows" (o app avisa depois de 30 dias sem atualizar).

## 10. Script bloqueado logo na instalação (arquivo baixado da internet)

- **Causa:** o Windows marca o zip baixado como "vindo da internet".
- **Resolver:** botão direito no zip > Propriedades > marcar Desbloquear > OK, antes de extrair.

## 11. "Desligar Widgets" sai como "parcial" (operação não autorizada)

- **O cliente vê:** no registro, `Desligar Widgets` com resultado parcial e "Tentativa de execução de uma operação não autorizada" na chave `HKLM:\SOFTWARE\Policies\Microsoft\Dsh`.
- **Causa:** em alguns Windows 11 essa política é protegida (o próprio Windows ou o antivírus bloqueia a escrita).
- **Resolver:** nada a fazer; o app já tira o ajuste da pontuação e do Boost nesse PC. Para esconder os Widgets: botão direito na barra de tarefas > Configurações da barra de tarefas > Widgets desligado.
- **Primeiro caso:** notebook do Léo (Lenovo), 11/12/2026.

## 12. Resfriamento em notebook que não é ASUS

- **O cliente vê:** liga o Resfriamento e a ventoinha não muda.
- **Causa:** o controle direto da ventoinha só existe nos notebooks ASUS. Nos outros, o Resfriamento só pausa o Turbo Boost (o processador esquenta menos); a ventoinha segue o controle do fabricante.
- **Estado:** a partir da 1.2.2 o registro diz isso em vez de "ventoinha forte".

## 13. Notebook fica trocando entre tomada e bateria

- **O cliente vê:** o ícone alterna "carregando" e "bateria" sozinho, com o carregador conectado.
- **Diagnóstico no app (1.2.3):** Raio-X > Energia e carregador. Lê as trocas registradas pelo Windows (evento 105 do Kernel-Power, 7 dias), a saúde da bateria (powercfg /batteryreport) e a carga atual.
  - Volta em menos de 15 s, várias vezes: mau contato (cabo, plugue ou entrada de energia do notebook). Teste: mexer no plugue com o PC ligado.
  - Volta em 15 s a 3 min: carregador se protegendo (calor ou carga demais, por exemplo celular carregando pela USB do notebook). Teste: carregador ventilado, sem o celular; depois outro carregador original.
  - Bateria abaixo de 50% da capacidade original: gasta (não causa a troca, mas a carga cai rápido).
  - Descartados cabo, carregador e bateria: circuito de carga da placa (assistência).
- **Primeiro caso:** notebook do Misael (ASUS VivoBook X513EA), 11/12/2026.

## 14. Erro no Explorer (barra de tarefas, menu Iniciar ou pastas travando, fechando ou com janela de erro)

- **O cliente vê:** a barra de tarefas some e volta, as pastas fecham sozinhas, aparece janela de erro ao entrar no Windows, ou a área de trabalho fica preta por um tempo.
- **Causas comuns:**
  - programa escondido na chave antiga `Load`/`Run` do registro (`HKCU` ou `HKLM\Software\Microsoft\Windows NT\CurrentVersion\Windows`), que não aparece na Inicialização;
  - entrada do Windows alterada (`Winlogon` com `Shell` diferente de `explorer.exe` ou `Userinit` com algo a mais);
  - programa ou tarefa agendada rodando de pasta temporária;
  - extensão de outro programa que se encaixa no Explorer (o "módulo que falhou" no evento 1000 aponta qual);
  - serviços quebrados (sobra de programa desinstalado).
- **Diagnóstico no app (1.3):** Raio-X do PC. Os achados novos aparecem com botão: "Desativar" (item escondido) e "Voltar ao normal" (Winlogon), ambos com confirmação e desfazer na Restauração. O Explorer travando mostra a parte que falhou.
- **Para o suporte:** botão **Relatório** no Raio-X gera um arquivo na Área de Trabalho com os travamentos do Explorer, janelas de erro, serviços com falha, tudo o que abre com o Windows e o fim do registro do app. Botão **PowerShell** abre o PowerShell de administrador (com aviso) para comandos que o suporte pedir.
- **Primeiro caso:** PC do Misael, dezembro de 2026. Detalhes do erro original a completar.
