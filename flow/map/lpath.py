"""Longest combinational paths, in cells, between flip-flops of a Yosys-mapped netlist.
usage: lpath.py LIBERTY MAPPED.v [N]. Register names come from the netlist's assign statements, so the
Hardcaml state wires must be named (Of_signal.wires ~named:true)."""
import re, sys, collections, os
lib, net = sys.argv[1], sys.argv[2]
top_n = int(sys.argv[3]) if len(sys.argv) > 3 else 5
L = open(lib).read()
outs, seq = {}, set()
for m in re.finditer(r'\n\s*cell\s*\(\s*"?(\w+)"?\s*\)\s*\{', L):
    name = m.group(1); start = m.end(); depth = 1; i = start
    while depth and i < len(L):
        c = L[i]; depth += (c == '{') - (c == '}'); i += 1
    body = L[start:i]
    if re.search(r'\b(ff|latch|statetable)\s*\(', body): seq.add(name)
    outs[name] = set(re.findall(r'pin\s*\(\s*"?(\w+)"?\s*\)\s*\{[^{}]*?direction\s*:\s*"?output', body))
V = open(net).read()
inst = re.finditer(r'\n\s*(\w+)\s+(\\?\S+)\s*\((.*?)\);', V, re.S)
drv, loads, cells = {}, collections.defaultdict(list), {}
for m in inst:
    typ, nm, pins = m.group(1), m.group(2), m.group(3)
    if typ not in outs: continue
    conns = dict((p, n.strip()) for p, n in re.findall(r'\.(\w+)\(([^()]*)\)', pins))
    cells[nm] = (typ, conns)
    for p, n in conns.items():
        if p in outs[typ]: drv[n] = nm
        else: loads[n].append(nm)
alias = collections.defaultdict(list)
for a, b in re.findall(r'\n\s*assign\s+(\\?[\w\[\]:.$]+)\s*=\s*(\\?[\w$]+)\s*;', V):
    alias[b].append(a)
def nm(n):
    base = n.split('[')[0]; idx = n[len(base):]
    names = [a for a in alias.get(base, []) if not a.startswith('_')]
    return (names[0] + idx) if names else n
sys.setrecursionlimit(1000000)
memo = {}
def arr(c):
    if c in memo: return memo[c]
    typ, conns = cells[c]
    if typ in seq: memo[c] = (0, None); return memo[c]
    memo[c] = (0, None)
    best = (0, None)
    for p, n in conns.items():
        if p in outs[typ]: continue
        d = drv.get(n)
        if d is None: continue
        a = arr(d)[0] if cells[d][0] not in seq else 0
        if a + 1 > best[0]: best = (a + 1, (d, n))
    if best[0] == 0: best = (1, None)
    memo[c] = best; return best
# endpoints: data pins of sequential cells
ends = []
for c, (typ, conns) in cells.items():
    if typ in seq:
        for p, n in conns.items():
            if p in outs[typ] or p.upper() in ('CLK', 'RESET_B', 'SET_B', 'GATE'): continue
            d = drv.get(n)
            if d and cells[d][0] not in seq: ends.append((arr(d)[0], c, p, n, d))
ends.sort(reverse=True)
if os.environ.get('OUTPUTS'):
    # output ports as endpoints (CHIP_CUT builds): driven directly or through an assign
    prefix = os.environ.get('OUTPUTS')
    outnames = [o for o in re.findall(r'\n\s*output\s+(?:\[[^\]]*\]\s*)?(\\?[\w$]+)\s*;', V) if o.startswith(prefix)]
    rhs_of = {}
    for a, b in re.findall(r'\n\s*assign\s+(\\?[\w$]+)\s*=\s*(\\?[\w$]+)\s*;', V):
        rhs_of[a] = b
    bases = collections.defaultdict(list)
    for n in drv:
        bases[n.split('[')[0]].append(n)
    res = []
    for o in outnames:
        for b in {o, rhs_of.get(o, o)}:
            for n in bases.get(b, []):
                dcell = drv[n]
                a = arr(dcell)[0] if cells[dcell][0] not in seq else 0
                res.append((a, o, dcell))
    best = {}
    for a, o, dcell in res:
        if a > best.get(o, (0, None))[0]:
            best[o] = (a, dcell)
    def start_of(x):
        last = None
        while x is not None:
            nxt = arr(x)[1]
            if nxt is None:
                return last
            last = nxt[1]; x = nxt[0]
        return last
    for o, (a, dcell) in sorted(best.items(), key=lambda kv: -kv[1][0])[:top_n]:
        st = start_of(dcell) if cells[dcell][0] not in seq else None
        print(f"{a:4d} cells: to output {o} from {nm(st) if st else '?'}")
    sys.exit(0)
named = lambda n: not n.startswith('_') and not n.startswith('\\_')
seen = set()
for depth, c, p, n, d in ends:
    qe = [nn for pp, nn in cells[c][1].items() if pp in outs[cells[c][0]]]
    key = re.sub(r'\[\d+\]', '', nm(qe[0]) if qe else n)
    if key in seen: continue
    seen.add(key)
    path = [n]; x = d
    while x is not None:
        nxt = arr(x)[1]
        if nxt is None:
            src = [nn for pp, nn in cells[x][1].items() if pp not in outs[cells[x][0]]]
            path.append('<' + ','.join(s for s in src if named(s))[:120] + '>')
            break
        path.append(nxt[1]); x = nxt[0]
    q_end = [nn for pp, nn in cells[c][1].items() if pp in outs[cells[c][0]]]
    start = path[-2] if len(path) >= 2 else '?'
    print(f"{depth:4d} cells: from {nm(start)} to {nm(q_end[0]) if q_end else c}")
    if os.environ.get('DETAIL') and len(seen) == 1:
        # named nets along the worst path, start to end, with the cell count at each
        x = d; trail = []
        while x is not None:
            a, nxt = arr(x)
            outs_x = [nn for pp, nn in cells[x][1].items() if pp in outs[cells[x][0]]]
            trail.append((a, cells[x][0], nm(outs_x[0]) if outs_x else '?'))
            x = nxt[0] if nxt else None
        for a, typ, n_ in reversed(trail):
            if not n_.startswith('_'):
                print(f"      {a:4d} {typ:24s} {n_}")
    if len(seen) >= top_n: break
