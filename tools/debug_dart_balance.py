from pathlib import Path
import sys
for name in sys.argv[1:]:
    p = Path(name); text = p.read_text(encoding='utf-8'); stack=[]; quote=None; escaped=False
    pairs={')':'(',']':'[','}':'{'}
    for i,ch in enumerate(text):
        if quote:
            if escaped: escaped=False
            elif ch=='\\': escaped=True
            elif ch==quote: quote=None
            continue
        if ch in ('"', "'"): quote=ch; continue
        if ch in '([{': stack.append((ch,i))
        elif ch in ')]}':
            if not stack or stack[-1][0] != pairs[ch]: print(p, 'unexpected', ch, i); break
            stack.pop()
    print(p, 'remaining', [(x, i, text[max(0,i-35):i+35].replace('\n',' ')) for x,i in stack], 'quote', quote)
