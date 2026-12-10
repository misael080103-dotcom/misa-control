# Etapa D1: Benchmark e Histórico de desempenho (beta 4.6)

Branch: `feature/cloud-boost-evolution` · canal beta · **não publicado no oficial** (`main` continua na 4.4.4).

## O que entrou

### 1. Centro de Benchmark (`src/07t_benchmark.ps1`, página Ferramentas > Benchmark)
Medições reais, feitas por código C# compilado na primeira vez que o teste roda (`Misa.Bench`).
Se o Windows recusar a compilação, só o benchmark fica indisponível; o resto do app segue normal.

| Teste | Como mede | Unidade |
|---|---|---|
| Processador · 1 núcleo | SHA-256 contínuo sobre 1 MB por 4 s | MB/s |
| Processador · todos | o mesmo, uma thread por núcleo lógico, 5 s, somado | MB/s |
| Memória | `Buffer.BlockCopy` de 256 MB por 3 s | GB/s |
| Disco · gravação / leitura | arquivo de 512 MB em `%TEMP%`, `FILE_FLAG_NO_BUFFERING` + `WRITE_THROUGH`, blocos de 4 MB | MB/s |
| Disco · aleatório 4K | leituras de 4 KB em posições aleatórias do mesmo arquivo por 4 s, fila 1 | IOPS |

- O arquivo de teste é apagado no fim, mesmo se der erro. Pede 2 GB livres.
- Cada resultado vai para `%LOCALAPPDATA%\MisaControl\benchmark.jsonl` com: data, versão, modo, tomada ou bateria, resfriamento, temperatura antes e depois, pontuação das otimizações.
- Comparação contra a **referência** (o primeiro teste, ou o que o usuário escolher). Diferença menor que 5% aparece como "variação normal", sem cor de ganho ou perda.
- Uma linha resumida vai para o `misa.log` (INFO).
- Usa a trava de operação (`Enter-Operacao 'Benchmark'`): não roda junto com Boost, perfis ou limpeza.

**Limitações declaradas:**
- A placa de vídeo não é medida (é dito na própria página). Número sintético de GPU não prevê FPS em jogo.
- Os números do processador são do teste do Misa, não comparáveis com Cinebench, Geekbench etc. Servem para comparar o mesmo PC antes e depois.
- Disco com fila 1 e arquivo de 512 MB: mostra o uso do dia a dia, não o pico de marketing do SSD.
- Notebook na bateria, quente ou com programas abertos dá números menores. As condições ficam gravadas justamente para isso.

### 2. Histórico de desempenho (`src/07u_historico.ps1`, Ferramentas > Histórico de desempenho)
- Reaproveita a leitura que o Monitor já faz (`$script:Sync`): **nenhuma medição nova**.
- Uma amostra a cada 10 s; a cada 5 min grava a média em `historico_desempenho.csv` (`data;cpu;cpu_max;ram;temp;temp_max;gpu;modo`). Também grava ao fechar.
- Apaga o que passar de 30 dias, uma vez a cada abertura.
- Gráfico em Canvas (Polyline) de processador, memória e temperatura, escala 0 a 100; buracos quando o app esteve fechado (a linha é interrompida, não ligada).
- 24 h, 7 dias ou 30 dias (agrupado para no máximo ~240 pontos).
- Resumo: média e pico do processador, média de memória, temperatura média e máxima, tempo medido.

## O que NÃO foi testado
Nada desta etapa foi executado num Windows ainda. O código C# não pôde ser compilado aqui (não há compilador no ambiente de build). O primeiro teste no PC é o que valida.

## Roteiro de teste (no PC)
1. Atualizar para a 4.6 beta (Atualizar > procurar) ou instalar o zip "Misa Control 4.6 beta".
2. Ferramentas > Benchmark > **Testar tudo**, na tomada, modo Equilíbrio, sem mexer. Esperado: ~40 s, barra andando, seis cartões preenchidos e a frase "Este é a referência".
3. Trocar para o modo Desempenho e rodar de novo. Esperado: comparação em % nos cartões (o processador pode subir; memória e disco devem ficar dentro dos 5%).
4. Rodar "Só disco" e conferir se não sobra nenhum `misa_bench_*.tmp` em `%TEMP%`.
5. Nos "Testes anteriores", clicar em "Usar como referência" num teste antigo e ver os cartões recalcularem.
6. Deixar o app aberto (pode ser na bandeja) por pelo menos 30 min e abrir Histórico de desempenho: devem aparecer as três linhas e os quatro cartões de resumo.
7. Mandar: o registro (Central de Restauração > Exportar), o `misa.log`, o `benchmark.jsonl` e um print das duas páginas.

**Se o benchmark mostrar "Benchmark indisponível":** mandar a mensagem completa; ela vem do compilador do Windows e diz a linha exata.

## Ponto de retorno
- Oficial intacto: `main` (4.4.4).
- Beta anterior: commit da 4.5.1 nesta branch.
- `estavel-4.3.1`.
