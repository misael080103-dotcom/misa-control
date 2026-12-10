import re, sys, glob, os
from lxml import etree

base = sys.argv[1]
src = open(os.path.join(base, '04_xaml.ps1'), encoding='utf-8-sig').read()
m = re.search(r"Convert-XamlDinamico @'\r?\n(.*?)\r?\n'@", src, re.S)
xaml = m.group(1)
xaml = xaml.replace('{StaticResource Ouro}', '{DynamicResource Ouro}')
xaml = re.sub(r'(\s(?:Background|Foreground|BorderBrush|Fill|Stroke|CaretBrush|Value))="#([0-9A-Fa-f]{6})"', lambda mt: mt.group(1) + '="{DynamicResource C_' + mt.group(2).upper() + '}"', xaml)
root = etree.fromstring(xaml.encode('utf-8'))
X = '{http://schemas.microsoft.com/winfx/2006/xaml}'
names = {}
def walk(el, in_tpl):
    if not isinstance(el.tag, str):
        return
    tag = etree.QName(el).localname
    tpl = in_tpl or tag in ('ControlTemplate', 'DataTemplate')
    n = el.get(X + 'Name')
    if n and not tpl:
        if n in names:
            print('NOME DUPLICADO', n)
        names[n] = tag
    for c in el:
        walk(c, tpl)
walk(root, False)
print('xaml ok,', len(names), 'nomes')

# referências a $script:UI.X, $script:UI['X'], $o.X (quando $o = $script:UI)
code = ''
for f in sorted(glob.glob(os.path.join(base, '*.ps1'))):
    code += open(f, encoding='utf-8-sig').read() + '\n'
refs = set(re.findall(r"\$script:UI\.([A-Za-z_][A-Za-z0-9_]*)", code))
refs |= set(re.findall(r"\$script:UI\['([A-Za-z0-9_]+)'\]", code))
refs |= set(re.findall(r"\$o\.([A-Z][A-Za-z0-9_]*)\b", code))
ign = {'Visibility', 'Opacity', 'Children', 'Text', 'Left', 'Top', 'ActualWidth', 'ActualHeight', 'Cursor', 'FindName', 'Show', 'Hide', 'Close', 'RenderTransform', 'Count', 'Keys', 'Values'}
faltam = sorted(r for r in refs if r not in names and r not in ign)
print('referências sem controle:', faltam)

# nomes usados em strings de $script:UI[$n] listas
lst = re.findall(r"@\(((?:'[A-Za-z0-9]+',?\s*)+)\)", code)
miss = set()
for l in lst:
    for n in re.findall(r"'([A-Za-z0-9]+)'", l):
        if re.match(r'^(Btn|Tw|Cmp|Tema|Cor|Prio|Anel|Chk|Nav|Pag|Mon|Txt|Ov)', n) and n not in names:
            miss.add(n)
print('nomes em listas sem controle:', sorted(miss))

# funções chamadas mas não definidas (heurística: Verbo-Substantivo)
defs = set(re.findall(r'function\s+([A-Za-z]+-[A-Za-z0-9]+)', code))
calls = set(re.findall(r'(?<![\w$.-])([A-Z][a-z]+-[A-Z][A-Za-z0-9]+)', code))
builtin_verbs = ('Get', 'Set', 'New', 'Remove', 'Add', 'Start', 'Stop', 'Test', 'Write', 'Out', 'Select', 'Where', 'Sort', 'Measure', 'ForEach', 'Import', 'Export', 'Invoke', 'Register', 'Unregister', 'Split', 'Join', 'Copy', 'Rename', 'Clear', 'Restart', 'Resume', 'Suspend', 'Update', 'Show', 'Format', 'Convert', 'ConvertTo', 'ConvertFrom', 'Wait', 'Optimize', 'Enable', 'Disable', 'Expand', 'Compare', 'Read', 'Push', 'Pop', 'Delete')
nd = sorted(c for c in calls if c not in defs)
print('chamadas não definidas (confira se são do Windows):', nd)

# Setter TargetName precisa apontar para um elemento (não Transform/Brush)
import itertools
nao_elementos = ('Transform', 'Brush', 'GradientStop', 'Geometry', 'Effect', 'Storyboard', 'Animation')
problemas = []
def checa_tpl(tpl):
    nomes = {}
    for el in tpl.iter():
        if isinstance(el.tag, str) and el.get(X + 'Name'):
            nomes[el.get(X + 'Name')] = etree.QName(el).localname
    for el in tpl.iter():
        if isinstance(el.tag, str) and etree.QName(el).localname == 'Setter' and el.get('TargetName'):
            t = nomes.get(el.get('TargetName'))
            if t is None or any(t.endswith(n) for n in nao_elementos):
                problemas.append((el.get('TargetName'), t))
for el in root.iter():
    if isinstance(el.tag, str) and etree.QName(el).localname in ('ControlTemplate', 'DataTemplate'):
        checa_tpl(el)
print('setters com alvo inválido:', problemas)

# Variáveis do script com o mesmo nome (ignorando maiúsculas) de um parâmetro do script
params = set(p.lower() for p in re.findall(r"\[switch\]\$([A-Za-z]+)", code))
col = sorted(set(v for v in re.findall(r'\$script:([A-Za-z_]+)', code) if v.lower() in params))
print('variáveis que colidem com parâmetros:', col)
