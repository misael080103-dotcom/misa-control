# Plugins do Cloud Boost

- A aba **Plugins** lê `plugins/catalogo.json` desta branch (cópia local em `%LOCALAPPDATA%\MisaControl\plugins\catalogo.json`).
- Cada plugin é baixado para `%LOCALAPPDATA%\MisaControl\plugins\<id>\<arquivo>` e conferido pelo `sha256` do catálogo antes de ser usado.
- Nada roda sozinho: o plugin só abre quando a pessoa clica.
- `externo`: caminho de uma instalação separada do mesmo programa; se existir, o Cloud Boost usa ela e não baixa de novo.
- `acoes`: botões de atalho. `{desktop}` abre sem pasta (o Organizador usa as categorias da Área de Trabalho), `{downloads}` e `{escolher}` passam a pasta como argumento.

## Publicar uma versão nova do Organizador
1. Compilar no repositório `organizador` (gera `instalador/Instalar-Organizador.exe`).
2. Copiar para `plugins/organizador/Organizador.exe` aqui (o nome sem "Instalar" faz ele abrir direto, sem se instalar).
3. Atualizar `versao` e `sha256` (maiúsculas) em `plugins/catalogo.json`. O app mostra "Atualizar" para quem tem a versão antiga.
