import sys
def check(path):
    s=open(path,encoding='utf-8').read()
    i=0;n=len(s);stack=[];line=1
    pairs={'(':')','{':'}','[':']'}
    closers={')':'(','}':'{',']':'['}
    errs=[]
    while i<n:
        c=s[i]
        if c=='\n': line+=1;i+=1;continue
        if s.startswith("@'",i) and (i+2<n and s[i+2] in '\r\n'):
            j=s.find("\n'@",i); line+=s[i:j+3].count('\n'); i=j+3; continue
        if s.startswith('@"',i) and (i+2<n and s[i+2] in '\r\n'):
            j=s.find('\n"@',i); line+=s[i:j+3].count('\n'); i=j+3; continue
        if s.startswith('<#',i):
            j=s.find('#>',i); line+=s[i:j].count('\n'); i=j+2; continue
        if c=='#':
            j=s.find('\n',i); i=j if j>=0 else n; continue
        if c=="'":
            j=i+1
            while True:
                if s[j]=="'" :
                    if j+1<n and s[j+1]=="'": j+=2; continue
                    break
                j+=1
            line+=s[i:j].count('\n'); i=j+1; continue
        if c=='"':
            j=i+1; depth=0
            while j<n:
                if s[j]=='`': j+=2; continue
                if s[j]=='"' and depth==0:
                    if j+1<n and s[j+1]=='"': j+=2; continue
                    break
                if s.startswith('$(',j): depth+=1; j+=2; continue
                if s[j]==')' and depth>0: depth-=1
                j+=1
            line+=s[i:j].count('\n'); i=j+1; continue
        if c=='`': i+=2; continue
        if c in pairs: stack.append((c,line))
        elif c in closers:
            if not stack or stack[-1][0]!=closers[c]:
                errs.append(f"linha {line}: '{c}' inesperado (abre: {stack[-1] if stack else None})")
                if stack: stack.pop()
            else: stack.pop()
        i+=1
    for o in stack: errs.append(f"não fechado {o}")
    return errs
for p in sys.argv[1:]:
    e=check(p); print(p, 'OK' if not e else e[:5])
