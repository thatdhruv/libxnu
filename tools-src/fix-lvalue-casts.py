#!/usr/bin/env python3
"""Rewrite GCC lvalue-cast pointer bumps (removed from modern clang) in place.
  ++((T *)v);   (T *)v += N;   *((T *)v)++ = X;   (T)lv = X;"""
import re, sys
for p in sys.argv[1:]:
    s = open(p, errors='surrogateescape').read(); o = s
    # *((T *)v)++ = X;   (X may span lines)
    s = re.sub(r'\*\(\((?P<t>[^()]*?)\s*\*\)\s*(?P<v>\w+)\)\+\+\s*=(?P<x>[^;]*);',
        lambda m: '{ *(%s *)%s =%s; %s = (__typeof__(%s))((%s *)%s + 1); }' % (m['t'],m['v'],m['x'],m['v'],m['v'],m['t'],m['v']), s)
    # ++((T *)v);
    s = re.sub(r'\+\+\(\((?P<t>[^()]*?)\s*\*\)\s*(?P<v>\w+)\);',
        lambda m: '%s = (__typeof__(%s))((%s *)%s + 1);' % (m['v'],m['v'],m['t'],m['v']), s)
    # (T *)v += N;
    s = re.sub(r'\((?P<t>[^()]*?)\s*\*\)\s*\(?(?P<v>\w+)\)?\s*\+=\s*(?P<n>[^;]*);',
        lambda m: '%s = (__typeof__(%s))((char *)%s + (%s));' % (m['v'],m['v'],m['v'],m['n']) if m['t'].strip() in ('char','u_int8_t','uint8_t','unsigned char') else '%s = (__typeof__(%s))((%s *)%s + (%s));' % (m['v'],m['v'],m['t'],m['v'],m['n']), s)
    if s != o: open(p,'w',errors='surrogateescape').write(s); print('fixed', p)
# second pass: remaining rvalue forms, via GNU statement expressions
for p in sys.argv[1:]:
    s = open(p, errors='surrogateescape').read(); o = s
    se = lambda t,v: '({ %s _t = *(%s *)%s; %s = (__typeof__(%s))((%s *)%s + 1); _t; })' % (t,t,v,v,v,t,v)
    s = re.sub(r'\*\(\(\((?P<t>[^()]*?)\s*\*\)\s*(?P<v>\w+)\)\+\+\)', lambda m: se(m['t'],m['v']), s)
    s = re.sub(r'\*\(\((?P<t>[^()]*?)\s*\*\)\s*(?P<v>\w+)\)\+\+(?!\s*=)', lambda m: se(m['t'],m['v']), s)
    s = re.sub(r'(?<![\w*)])\(\((?P<t>[^()]*?)\s*\*\)\s*(?P<v>\w+)\)\+\+;', lambda m: '%s = (__typeof__(%s))((%s *)%s + 1);' % (m['v'],m['v'],m['t'],m['v']), s)
    if s != o: open(p,'w',errors='surrogateescape').write(s); print('fixed (2)', p)
