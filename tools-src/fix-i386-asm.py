#!/usr/bin/env python3
"""Make gas-style i386 assembly acceptable to clang's integrated assembler: operand-size mismatches that gas inferred
from the register (movb ..,%eax -> %al, movl ..,%cx -> movw, ...) and `/ comment` tails."""
import re, sys
R8={'ax':'al','bx':'bl','cx':'cl','dx':'dl'}
for p in sys.argv[1:]:
    s=open(p,errors='surrogateescape').read(); o=s
    # movb/addb/... with a 32-bit register operand (not a base/index inside parentheses) -> 8-bit register
    def sz(suffix,conv):
        pat=re.compile(r'(?m)^(?P<pre>[ \t]*(?:\w+:)?[ \t]*(?:mov|add|sub|and|or|xor|cmp|test)'+suffix+r')(?P<ops>[ \t]+[^;/\n]*)')
        def f(m):
            ops=m['ops']
            ops=re.sub(r'(?<=[\s,])%e([abcd]x)\b(?=\s*(?:,|$|[;/]))',lambda r:'%'+conv(r[1]),ops)
            ops=re.sub(r'(?<=[\s])%e([abcd]x)\b(?=\s*,)',lambda r:'%'+conv(r[1]),ops)
            return m['pre']+ops
        return pat,f
    for suffix,conv in (('b',lambda r:R8[r]),('w',lambda r:r)):
        pat,f=sz(suffix,conv); s=pat.sub(f,s)
    # movl with a 16-bit register operand
    s=re.sub(r'(\bmov)l(\s+[^;/\n]*?%(?:[abcd]x|si|di|bp)\b)',lambda m:m[1]+'w'+m[2],s)
    s=re.sub(r'(\bmov)l(\s+%(?:ss|ds|es|fs|gs)\s*,\s*%(?:[abcd]x)\b)',lambda m:m[1]+'w'+m[2],s)
    if s!=o: open(p,'w',errors='surrogateescape').write(s); print('fixed',p)
