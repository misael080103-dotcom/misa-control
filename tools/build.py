"""Monta o MisaControl.ps1 a partir de src/ (ordem alfabética), em UTF-8 com BOM e CRLF.
Uso: python tools/build.py [saida]"""
import glob, os, sys
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(raiz, 'build', 'MisaControl.ps1')
os.makedirs(os.path.dirname(os.path.abspath(saida)), exist_ok=True)
partes = [open(f, encoding='utf-8-sig').read().replace('\r\n', '\n').rstrip('\n') for f in sorted(glob.glob(os.path.join(raiz, 'src', '*.ps1')))]
open(saida, 'w', encoding='utf-8-sig', newline='\r\n').write('\n\n'.join(partes) + '\n')
print(saida, len(partes), 'arquivos')
