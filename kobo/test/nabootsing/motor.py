"""Test van slapen, wakker worden, ophalen op de achtergrond en afsluiten, in namaaktijd (zie motor.lua).
Deze dingen lieten de Kobo in december 2026 vastlopen; daarom staan ze hier."""
import os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'nabootsing.py'), encoding='utf-8').read())
L.execute('dofile("%s/motor.lua")' % HERE)
def klopt(wat, waar):
    print(('goed  ' if waar else 'FOUT  ') + wat)
    if not waar: fouten.append(wat)
E, X = L.eval, L.execute
X('''M=require("ks_main"); M.run("%s"); A=M.app; N=require("ks_net"); Sy=require("ks_system"); Sl=require("ks_sleep")
require("ks_news").due=function() return false end; HOOK.onInputEvent(); APPO=A; LOOP(5)''' % APP)

# ophalen: wifi gaat vanzelf aan, het scherm loopt door, wifi gaat weer uit
X('r={}; DUUR=9; N.online(function() r.ok,r.t=N.get("https://x/a") end); LOOP(6)')
klopt('ophalen loopt naast het scherm', E('r.ok==nil and N.busy() and W.aan'))
X('LOOP(12)'); klopt('antwoord komt aan', E('r.ok==true and r.t=="ok" and LOPEND==0'))
X('LOOP(80)'); klopt('wifi weer uit', E('not W.aan and not N.busy()'))

# slapen en wakker worden, met de knop en vanzelf, en ook midden in het ophalen
X('KNOP(); LOOP(20)'); klopt('slaapt met slaapscherm', E('GEBLOKKEERD and Sl.widget~=nil'))
X('KNOP(true); LOOP(2)'); klopt('wordt wakker', E('not GEBLOKKEERD and Sl.widget==nil and not require("device").screen_saver_mode'))
X('r={}; N.online(function() r.ok=N.get("https://x/b") end,{onFail=function(m) r.m=m end}); LOOP(7); KNOP(); LOOP(1)')
klopt('slapen stopt het ophalen', E('r.m~=nil and not N.busy() and LOPEND==0 and not W.aan'))
X('r={}; N.online(function() r.ok=true end,{onFail=function(m) r.m=m end}); LOOP(20)')
klopt('tijdens slapen begint er niets', E('r.ok==nil and r.m~=nil and not W.aan'))
X('KNOP(true); DUUR=1; r={}; N.online(function() r.ok=N.get("https://x/c") end); LOOP(10)')
klopt('na het slapen werkt ophalen weer', E('r.ok==true'))
X('require("ks_store").set("set.sleep",5); LOOP(420)'); klopt('valt vanzelf in slaap', E('GEBLOKKEERD and Sl.widget~=nil'))
X('KNOP(true); LOOP(1)'); klopt('en wordt weer wakker', E('not GEBLOKKEERD'))

# een resultaat mag je niet naar een ander scherm trekken
X('A:home(); A:go(M.readFolder); DUUR=5; N.online(function() N.get("https://x/d"); A:back(); A:go(M.studyFolder) end); LOOP(1); A:go(M.growFolder); LOOP(20)')
klopt('je blijft op het scherm waar je bent', E('#A.stack==3 and A.stack[3]==M.growFolder'))

new()
# slapen terwijl de schaakcomputer, de coach of een puzzelmaker rekent: daarna gaat het gewoon verder
X('''St=require("ks_store"); St.set("play.misses",nil); DUUR=5; function veld(n) A:paintTo(BB,0,0); require("ks_board").lastPainted.onTap(require("ks_chess").sq(n)) end
St.set("play.game",{level="makkelijk",color="w",history={"r1bqkbnr/1ppp1ppp/p1n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4"}})
A:home(); A:go(require("ks_play").game); veld("e1"); veld("g1"); LOOP(1); g=St.get("play.game"); n1=#g.history; KNOP(); LOOP(20); n2=#g.history; KNOP(true); LOOP(30)''')
klopt('computer zet na het slapen alsnog', E('n1==2 and n2==2 and #g.history==3'))
X('A:go(require("ks_play").game); veld("d2"); veld("d4"); LOOP(7); KNOP(); LOOP(20); KNOP(true); LOOP(40)')
klopt('slapen tijdens de coach houdt niets op', E('not GEBLOKKEERD and LOPEND==0 and #g.history>=5'))
X('''A:home(); A:go(require("ks_breinui").menu("sudoku")); A:paintTo(BB,0,0); for _,p in ipairs(require("ks_ui").painted) do if p.label=="Nieuwe puzzel" then p.callback() break end end; LOOP(1); KNOP(); LOOP(20); KNOP(true); LOOP(5)
A:paintTo(BB,0,0); for _,p in ipairs(require("ks_ui").painted) do if p.label=="Nieuwe puzzel" then p.callback() break end end; LOOP(20)''')
klopt('puzzel maken lukt na het slapen opnieuw', E('St.get("spel.sudoku")~=nil and #St.get("spel.sudoku").given==81'))
X('A:home(); DUUR=1')

# geen netwerk, een trage server en een fout in een taak
X('LOOP(80); W.bekend=false; r={}; N.online(function() r.ok=true end,{onFail=function(m) r.m=m end}); LOOP(60)')
klopt('geen netwerk: melding, wifi uit', E('r.m~=nil and not r.ok and not W.aan'))
X('W.bekend=true; DUUR=500; r={}; N.online(function() r.ok,r.m=N.get("https://x/e") end); LOOP(70)')
klopt('een server die niet antwoordt houdt niets op', E('r.ok==false and not N.busy()'))
X('DUUR=1'); n = len(fouten)
X('r={}; N.online(function() error("expres") end,{onFail=function(m) r.m=m end}); LOOP(10)'); del fouten[n:]
klopt('fout in een taak: melding en verder', E('r.m~=nil and not N.busy()'))
X('A:home(); A:go(function() local w=require("ks_ui").page(require("ks_ui").text("x")); w.paintTo=function() error("expres") end; return w end)')
n = len(fouten); shot(); shot(); del fouten[n:]
klopt('tekenfout geeft een foutscherm', 'Er ging iets mis' in seen)

# logboek en weggaan
X('A:home(); A:go(Sy.settingsPage)'); press('Storingen'); shot('storingen'); klopt('logboek te lezen', any('slaapt' in x for x in seen))
X('A:home(); DUUR=30; N.online(function() N.get("https://x/f") end); LOOP(7)')
X('Q=require("ui/uimanager"); local q=Q.quit; Q.quit=function(s,c) SCHERM=A[1]; q(s,c) end; A:toKobo()')
klopt('terug naar de Kobo stopt alles meteen', E('Q.code==0 and not N.busy() and LOPEND==0'))
new(); seen.clear(); X('SCHERM:paintTo(BB,0,0)')
if SHOTS: img[0]._image.resize((702, 936)).save(os.path.join(SHOTS, 'terug.png'))
klopt('en zegt wat er gebeurt', any('Terug naar je boeken' in x for x in seen))

print('fouten:', len(fouten))
for f in fouten: print(' -', f)
sys.exit(1 if fouten else 0)
