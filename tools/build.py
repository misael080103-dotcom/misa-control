"""Monta o MisaControl.ps1 a partir de src/ (ordem alfabética), em UTF-8 com BOM e CRLF.
Uso: python tools/build.py [saida]"""
import glob, os, sys
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(raiz, 'build', 'MisaControl.ps1')
os.makedirs(os.path.dirname(os.path.abspath(saida)), exist_ok=True)
arqs = sorted(glob.glob(os.path.join(raiz, 'src', '*.ps1')))
partes = []
for f in arqs:
    t = open(f, encoding='utf-8-sig').read().replace('\r\n', '\n').rstrip('\n')
    nome = os.path.basename(f)[:-4]
    # Marca de tempo depois de cada parte (mostra no misa.log onde a abertura demora)
    if nome not in ('01_core', '08_main'):
        t += "\nAdd-Etapa '" + nome + "'"
    partes.append(t)
open(saida, 'w', encoding='utf-8-sig', newline='\r\n').write('\n\n'.join(partes) + '\n')
print(saida, len(partes), 'arquivos')
