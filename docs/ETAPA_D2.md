# Etapa D2 (parte 1): diagnóstico de rede e saúde dos dispositivos (beta 4.7)

Branch `feature/cloud-boost-evolution`, canal beta. O oficial (`main`) continua na 4.4.4.

## Diagnóstico de rede em camadas (`src/07v_redediag.ps1`, Rede e ping)
Só mede; não muda nada no PC.

| Camada | Como mede | Bom / atenção / ruim |
|---|---|---|
| Wi-Fi | `netsh wlan show interfaces` (sinal, banda, velocidade do link) | ≥65% / 40–64% / <40% |
| Roteador | 25 pings no gateway da placa física (não o da VPN) | ≤8 ms / ≤30 ms / >30 ms ou perda >2% |
| Internet | 25 pings em 1.1.1.1 e 8.8.8.8, vale o melhor | ≤60 ms / ≤120 ms / >120 ms ou perda >2% |
| DNS | `Resolve-DnsName -DnsOnly` de 5 sites conhecidos | ≤70 ms / ≤150 ms / >150 ms |
| VPN | adaptadores ligados com nome de VPN + se a rota padrão passa por eles | aviso quando a VPN carrega a internet e o atraso passa de 80 ms |

O veredito vai da camada mais perto do PC para a mais longe e diz onde está o problema. Uma linha resumida vai para o `misa.log`.

## Saúde dos dispositivos (`src/07j_drivers.ps1`, Drivers)
- Dispositivos com código de erro no Gerenciador de Dispositivos (`Win32_PnPEntity.ConfigManagerErrorCode`), explicado em português. Código 45 (desconectado) fica de fora; 22 (desativado) aparece em cinza.
- Vídeo usando o "Microsoft Basic Display Adapter" (sem driver do fabricante).
- Interface de áudio USB com o driver genérico da Microsoft (sugere o ASIO do fabricante).
- Botão para abrir o Gerenciador de Dispositivos.

## Não testado
Nada desta parte rodou num Windows ainda. Pontos de atenção:
- A leitura do `netsh` depende do idioma (tratado português e inglês).
- A detecção de VPN é por nome do adaptador.

## Roteiro de teste
1. Rede e ping > **Diagnosticar a conexão** com a VPN do McAfee ligada. Esperado: aviso da VPN.
2. Desligar a VPN e diagnosticar de novo. Comparar o atraso da internet.
3. Drivers: conferir o cartão "Saúde dos dispositivos" e abrir o Gerenciador de Dispositivos pelo botão.
4. Mandar prints das duas páginas e o `misa.log`.

## Próximo (parte 2)
Gaming Suite (perfis por jogo com restauração ao fechar) e Latency Lab (frame time e 1% low com o PresentMon que o app já usa).

---

# Etapa D2 (parte 2): Gaming Suite e Latency Lab (beta 4.8)

## Perfis por jogo (`src/07w_gamesuite.ps1`, cartão de cada jogo > "Perfil")
| Perfil | Modo | Prioridade | Memória | Mede a sessão |
|---|---|---|---|---|
| Padrão (sem escolha) | não troca | alta | limpa | sim |
| Competitivo | Turbo | alta | limpa | sim |
| Desempenho | Desempenho | alta | limpa | sim |
| Equilibrado | Equilíbrio | acima do normal | não | sim |
| Personalizado | Turbo ou não troca | alta ou acima do normal | escolha | escolha |

- Aplicado quando o jogo da lista abre (com "Otimizar sozinho" ligado ou com algum perfil escolhido).
- **Restauração ao fechar:** o modo de antes volta, a não ser que você tenha trocado o modo no meio do jogo. A prioridade some junto com o processo do jogo.
- Arquivo: `perfis_jogos.json`. Linhas no `misa.log`: "Jogo: … | perfil …" e "Jogo fechado: modo … restaurado".

## Latency Lab
- Usa o PresentMon que o app já baixa para o contador de FPS. Mede mesmo com o contador escondido.
- Por sessão (mínimo de 30 s): FPS médio, 1% low e 0,1% low (pelo percentil 99 e 99,9 do frame time), frame time mediano, engasgos por minuto (quadros acima de 2× a mediana e de mediana + 10 ms).
- Compara com a sessão anterior do mesmo jogo (5% = variação normal).
- Arquivo: `sessoes_jogos.jsonl`.

## Rede (ajuste vindo do teste do usuário)
O DNS do roteador (~95 ms) foi mais rápido que o Cloudflare (132 ms) e o Google (149–173 ms) no PC dele. Agora o diagnóstico mede os três na hora e só sugere trocar quando um alternativo é pelo menos 20% e 15 ms mais rápido.

## Não testado
Nada da parte 2 rodou num Windows ainda.

## Roteiro de teste
1. Jogos: escolher o perfil **Desempenho** num jogo.
2. Deixar o PC em Equilíbrio, abrir o jogo pela Steam e jogar pelo menos 2 minutos.
3. Fechar o jogo. Esperado: aviso "modo Equilíbrio de volta" e uma sessão nova no Latency Lab.
4. Repetir com o perfil **Competitivo** e comparar as duas sessões.
5. Mandar prints e o `misa.log`.
