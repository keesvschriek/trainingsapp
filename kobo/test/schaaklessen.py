"""Rekent de schaaklessen na: kloppen de stellingen, en zijn de goedgekeurde zetten ook echt goed?
Nodig: pip install lupa chess, en voor de sterkte Stockfish (apt install stockfish). Zonder Stockfish alleen de regels."""
import os, shutil, sys
import chess, chess.engine
from lupa.luajit21 import LuaRuntime
HERE = os.path.dirname(os.path.abspath(__file__)); APP = os.path.join(HERE, '..', 'app')
L = LuaRuntime(unpack_returned_tuples=True)
les = L.execute('return dofile("%s/ks_lessons.lua")' % APP)
pad = shutil.which('stockfish') or ('/usr/games/stockfish' if os.path.exists('/usr/games/stockfish') else None)
motor = chess.engine.SimpleEngine.popen_uci(pad) if pad else None
fout = 0
def sc(info, kleur): return info['score'].pov(kleur).score(mate_score=100000)
for li in range(1, len(les) + 1):
    for si in range(1, len(les[li].steps) + 1):
        st = les[li].steps[si]; waar = 'les %d stap %d' % (li, si)
        if not st.fen and not st.moves: continue
        try:
            b = chess.Board(st.fen) if st.fen else chess.Board()
            for u in (st.moves or '').split(): b.push(next(m for m in b.legal_moves if m.uci() == u))
        except Exception as e: print('FOUT', waar, 'stand', e); fout += 1; continue
        if st.kind != 'move': continue
        doel = st.goal
        if doel == 'mate':
            n = 0
            for m in b.legal_moves:
                b.push(m); n += b.is_checkmate(); b.pop()
            if not n: print('FOUT', waar, 'geen mat'); fout += 1
            continue
        if isinstance(doel, str): continue
        goed = [doel[i] for i in range(1, len(doel) + 1)]
        mogelijk = {m.uci()[:4] for m in b.legal_moves}
        for u in goed:
            if u not in mogelijk: print('FOUT', waar, u, 'mag niet'); fout += 1
        if not motor or st.told: continue  # told: de opdracht noemt de zet zelf
        alle = motor.analyse(b, chess.engine.Limit(depth=18), multipv=min(12, b.legal_moves.count()))
        lijst = [(i['pv'][0].uci()[:4], sc(i, b.turn)) for i in alle]
        top = lijst[0][1]; best = {u: s for u, s in lijst}
        slecht = [u for u in goed if best.get(u, -99999) < top - 60]
        gemist = [u for u, s in lijst if u not in goed and s >= top - 60]
        if (slecht and not st.prefer) or not any(u in best and best[u] >= top - 60 for u in goed): print('FOUT', waar, 'zwak:', slecht, lijst[:5]); fout += 1
        elif gemist: print('let op', waar, goed, 'ook goed:', [(u, s) for u, s in lijst if u in gemist], 'top', top)
if motor: motor.quit()
print('lessen:', len(les), 'fouten:', fout); sys.exit(1 if fout else 0)
