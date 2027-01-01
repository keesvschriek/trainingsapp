"""Test van de Kobo-app: elk scherm openen, elke knop indrukken en de belangrijkste handelingen doen.
Nodig: pip install lupa pillow, en kobo/app/data/quiz.json (npx tsx scripts/export-kobo.ts kobo/app/data).
Stopt met een fout als er iets misgaat; dan wordt er niets gepubliceerd."""
import collections, datetime as dt, json, os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'nabootsing.py'), encoding='utf-8').read())

def klopt(wat, waar):
    print(('goed  ' if waar else 'FOUT  ') + wat)
    if not waar: fouten.append(wat)

L.execute('''local RT, RD = os.time, os.date
function setHour(h) local x=RD("*t"); local shift=(h-x.hour)*3600
  os.time=function(a) if a then return RT(a) end return RT()+shift end
  os.date=function(f,t) return RD(f,t or os.time()) end end
setHour(15)
local N=require("ks_net"); N.online=function(f,o) if o and o.onFail then o.onFail("Geen wifi (test).") end end; N.get=function() return false,"Geen verbinding" end; N.isOn=function() return false end
N.compute=function(work,cb) cb(work()) end; N.side=function() end''')
app()
SYS = {'Licht', 'Verversen', '‹ Terug', 'Home'}
def lab(): return [x for x in labels() if x not in SYS]
def home(): L.execute('APPO:home()'); shot()

# 1. Alle schermen, tot drie tikken diep
def crawl(hour):
    L.execute('setHour(%d)' % hour); home()
    gezien, todo, n = set(), collections.deque([[]]), 0
    while todo and n < 140:
        path = todo.popleft(); home(); ok = True
        for p in path:
            if not L.eval('function(l) for _,p in ipairs(require("ks_ui").painted) do if p.label==l and p.callback then local ok,e=pcall(p.callback); if not ok then WARN("tik "..l..": "..tostring(e)) end return true end end return false end')(p): ok = False; break
            pump(30)
            try: shot()
            except Exception as e: fouten.append('tekenen %s: %s' % (path, str(e)[:200])); ok = False; break
        if not ok: continue
        key = (int(L.eval('#APPO.stack')), '|'.join(sorted(set(labels())))[:300])
        if key in gezien: continue
        gezien.add(key); n += 1
        if len(path) < 3:
            for l in [x for x in lab() if x not in ('Kobo', 'Naar je boeken', 'Afsluiten', 'Nu herstarten') and x not in path][:16]: todo.append(path + [l])
    return n
for uur in (15, 20, 22): print('schermen om %d uur: %d' % (uur, crawl(uur)))
klopt('alle schermen zonder foutmelding', not fouten)
L.execute('setHour(15)'); home()

# 2. Leren: oude voortgang overnemen, een ronde spelen, quizfout komt terug
r = L.execute('''local St=require("ks_store"); local Q=require("ks_quiz"); local d=Q.load(require("ks_main").dir)
local by={}; for _,q in ipairs(d.questions) do by[q.cat]=by[q.cat] or q end
local x=os.date("*t"); local t=math.floor(os.time{year=x.year,month=x.month,day=x.day,hour=12}/86400)
for _,k in ipairs{"leer.box","leer.merged","leer.picked","leer.new"} do St.set(k,nil) end
St.set("cards.box",{["q:"..by.politiek.id]={b=3,d=t}}); St.set("quiz.wrong",{[by.religie.id]=true}); St.set("cards.picked",{["cat:politiek"]=true})
local Le=require("ks_leer"); local due,new=Le.todayStats(); local F=require("ks_leer_data").factOf
Le.fromQuiz(by.sport,false)
return due,new,Le.box(F[by.politiek.id]).b,Le.box(F[by.religie.id]).b,Le.box(F[by.sport.id]).d-t,Le.picked()["cat:politiek"]''')
klopt('voortgang overgenomen %s' % (r,), tuple(r) == (2, 10, 3, 1, 1, True))
press('Kees Study'); shot(); press('Leren'); shot(); press('Start')
for _ in range(80):
    shot(); l = lab()
    if 'Nog een ronde' in l: break
    for k in ('Volgende', 'Klaar', 'Weet ik niet', 'Draai om', 'Wist ik'):
        if k in l: press(k); break
    else: press(l[0])
klopt('ronde uitgespeeld', 'Nog een ronde' in lab())
c = L.eval('require("ks_norm").check'); T = lambda a, b: bool(c(L.table_from([a]), b))
klopt('antwoorden vergelijken', T('1945', '1945') and not T('1945', '1944') and T('44 v.Chr.', '44 vc') and T('Napoleon', 'napolean') and not T('500 v.Chr.', '501 vchr'))

# 3. Agenda: thuis, met herhaling, in de week en op de dag
vandaag = dt.date.today()
ICS = ('BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:1\r\nDTSTART:%sT190000\r\nDTEND:%sT210000\r\nSUMMARY:Eten bij vrienden\\, wijn mee\r\nEND:VEVENT\r\n'
       'BEGIN:VEVENT\r\nUID:2\r\nDTSTART;VALUE=DATE:20200101\r\nRRULE:FREQ=DAILY\r\nSUMMARY:Elke dag\r\nEND:VEVENT\r\nEND:VCALENDAR') % ((vandaag.strftime('%Y%m%d'),) * 2)
g.GET = lambda u: ICS
L.execute('''local N=require("ks_net"); N.online=function(f) f() end; N.get=function(u) return true,GET(u) end
require("ks_store").set("agenda.url","https://test/a.ics"); require("ks_system").quickSync(APPO)''')
home(); klopt('agenda op het beginscherm', any(x.startswith('Thuis: ') for x in seen))
press('Agenda'); shot(); klopt('agenda op de dag', any('19:00 Eten bij vrienden, wijn mee' in x for x in seen) and any('Elke dag' in x for x in seen))

# 4. Lezen: citaat bewaren, uitgelezen stuk is klaar
home()
L.execute('''local R=require("ks_reading"); R.saveDoc("test.json",{id="test.json",title="Teststuk",kind="Te lezen",blocks={{k="p",t="Eerste zin. Tweede zin."}}},{title="Teststuk",sub="Test",new=true}); R.open(APPO,{name="test.json",title="Teststuk"})''')
shot()
L.execute('''local function find(w) if w.onPick then return w end for _,c in ipairs(w) do local r=type(c)=="table" and find(c); if r then return r end end end
local z=find(APPO[1]); z:onHoldZone(nil,{pos={x=10,y=z.dimen.y+5}})''')
shot(); press('Tweede zin.'); shot(); press('Bewaren'); shot()
klopt('citaat bewaard', L.eval('(require("ks_notes").list("Citaten")[1] or {}).text') == 'Eerste zin.\nTeststuk')
press('Klaar'); klopt('uitgelezen stuk weg bij Verder lezen', L.eval('require("ks_avond").lastRead()') is None)

# 5. Synchroniseren: de nieuwste wijziging wint, ook als de oude van de Kobo komt
server = {'opvolg|a': {'tbl': 'opvolg', 'id': 'a', 'updated_at': 2000, 'deleted': False, 'data': {'id': 'a', 'title': 'nieuw van telefoon', 'due': '2027-01-01'}, 'server_ts': '2027-01-01T00:00:00Z'}}
def req(method, url, body):
    if '/auth/' in url: return json.dumps({'access_token': 'x', 'refresh_token': 'y', 'expires_in': 3600, 'user': {'id': 'u'}})
    if method == 'GET': return json.dumps([] if 'server_ts=gt.2027' in url else list(server.values()))
    for row in json.loads(body): server[row['tbl'] + '|' + row['id']] = row
    return ''
g.REQ = req
L.execute('''local N=require("ks_net"); N.request=function(m,u,h,b) return true,REQ(m,u,b) end
local S=require("ks_sync"); S.link("https://x","k","e","p")
S.data().rows.opvolg={a={id="a",title="oud van Kobo",due="2027-01-01",updatedAt=1000},b={id="b",title="alleen Kobo",due="2027-01-01",updatedAt=1500}}
S.data().dirty={["opvolg|a"]=true,["opvolg|b"]=true}; local ok,msg=S.syncNow(); assert(ok,msg)''')
klopt('nieuwste wijziging wint op de server', server['opvolg|a']['data']['title'] == 'nieuw van telefoon')
klopt('nieuwste wijziging wint op de Kobo', L.eval('require("ks_sync").get("opvolg","a").title') == 'nieuw van telefoon')
klopt('eigen wijziging toch verstuurd', server.get('opvolg|b', {}).get('data', {}).get('title') == 'alleen Kobo')

# 6. Leren: uitleg lezen, vragen over dat stuk, terug naar de uitleg, en een examengeval
L.execute('APPO:home(); APPO.leerLine="filosofie"; APPO:go(require("ks_leer").linePage)'); shot()
press('Persoonlijke identiteit'); press('Volgende'); shot()
klopt('uitleg met plek', any('stuk 2 van 8' in x for x in seen)); press('Vragen hierover'); shot()
klopt('alleen vragen over dit stuk', L.eval('(function() for _,f in ipairs(APPO.lr.list) do if f.sec~=2 then return false end end return #APPO.lr.list end)()') == 4)
L.execute('for _,p in ipairs(require("ks_ui").painted) do if p.label==APPO.lr.list[1].opts[1] then p.callback() break end end'); shot()
press('Lees de uitleg'); shot(); klopt('uitleg bij de vraag', any('Locke: je geheugen' in x for x in seen)); press('Terug naar de vraag'); shot(); press('Volgende')
L.execute('APPO:home(); local Le=require("ks_leer"); Le.start(APPO,Le.line("filosofie"),7)'); shot(); press('Draai om'); shot(); press('Wist ik')
klopt('examengeval telt mee', L.eval('(function() local n=0 for k in pairs(require("ks_store").get("leer.box",{})) do if k:match("^filosofie:x") then n=n+1 end end return n end)()') == 1)
r = L.execute('''local ids,n={},0; for _,f in ipairs{"ks_filosofie_data","ks_denk_data"} do for _,h in ipairs(require(f)) do
  for _,q in ipairs(h.qs or {}) do n=n+1; assert(not ids[f..q[1]],"dubbel "..q[1]); ids[f..q[1]]=true; assert(h.secs[q[2]] and #q[5]==3 and q[6],q[1]); local s={[q[4]]=true}; for _,x in ipairs(q[5]) do assert(not s[x],q[1]); s[x]=true end end
  for i,s in ipairs(h.secs) do local has; for _,q in ipairs(h.qs) do has=has or q[2]==i end; assert(has,"geen vraag bij "..s.t) end end end return n''')
klopt('%d vragen compleet, bij elk stuk uitleg hoort een vraag' % r, r >= 170)

# 7. Schaken: 1 tegen 1 met promotie, mat en nabespreken; tegen de computer met coach, tip en eigen missers
L.execute('''local St=require("ks_store"); function veld(n) APPO:paintTo(BB,0,0); require("ks_board").lastPainted.onTap(require("ks_chess").sq(n)); APPO:paintTo(BB,0,0) end
function zet(a,b) veld(a) veld(b) end
St.set("play.misses",nil); St.set("play.results",nil); St.set("play.level","makkelijk"); APPO:home(); APPO:go(require("ks_duo").menu)'''); shot()
press('Start nieuwe partij'); L.execute('zet("e2","e4") zet("e2","e4") zet("e7","e5") zet("d1","h5") zet("b8","c6")'); press('Zet terug'); press('Bord draait')
L.execute('zet("b8","c6") zet("f1","c4") zet("g8","f6") zet("h5","f7")'); shot()
klopt('1 tegen 1: mat', 'Schaakmat. Wit wint.' in seen and L.eval('require("ks_store").get("duo.score").w') == 1)
press('Nabespreken'); pump(5); shot(); klopt('nabespreken vindt de fout', any('Nu kan de ander mat geven' in x for x in seen)); press('Doe over vanaf hier'); shot()
klopt('overdoen vanaf de fout', L.eval('#require("ks_store").get("duo.game").history') == 6 and 'Zwart is aan zet.' in seen)
L.execute('require("ks_store").set("duo.game",{history={"8/P6k/8/8/8/8/8/K7 w - - 0 1"}}); APPO:refresh(); zet("a7","a8")'); shot(); press('Toren'); shot()
klopt('promotie naar keuze', L.eval('require("ks_store").get("duo.game").history[2]').startswith('R7/'))
L.execute('APPO:home(); APPO:go(require("ks_play").menu)'); shot(); press('Start nieuwe partij')
L.execute('local g=require("ks_store").get("play.game"); g.history={"r1bqkbnr/1ppp1ppp/p1n5/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4"}; APPO:refresh(); zet("e1","g1")'); pump(5); shot()
klopt('coach ziet het stukverlies', any(x.startswith('Let op: pion a6 naar b5') for x in seen))
press('Tip'); shot(); press('Toon de zet'); shot(); klopt('tip met reden', any(x.startswith('Zet je ') for x in seen))
press('Zet terug'); L.execute('zet("e1","g1")'); klopt('misser een keer bewaard', L.eval('#require("ks_play").misses()') == 1)
L.execute('APPO:home(); APPO:go(require("ks_main").chessFolder)'); press('Je eigen missers'); L.execute('zet("b5","c6")'); shot()
klopt('misser opgelost en weg', L.eval('#require("ks_play").misses()') == 0 and any(x.startswith('Goed: loper') for x in seen))
n = L.execute('''local U=require("ks_chessui"); local n=0; for li,les in ipairs(require("ks_lessons")) do APPO:home(); APPO:go(U.player(li)); for i=1,#les.steps do APPO:paintTo(BB,0,0); n=n+1
  for _,k in ipairs{"Volgende","Overslaan"} do local done; for _,p in ipairs(require("ks_ui").painted) do if p.label==k and p.callback and i<#les.steps then p.callback(); done=true break end end if done then break end end end end return n''')
klopt('alle %d lesstappen getekend' % n, n > 100 and not fouten)

# 8. Denkspellen uitspelen via het scherm
L.execute('''math.randomseed(11); local St=require("ks_store"); St.set("spel.stats",nil); function vak(c,r) APPO:paintTo(BB,0,0); require("ks_grid").lastPainted.onTap(c,r); APPO:paintTo(BB,0,0) end''')
for spel, n in (('sudoku', 9), ('binair', 10)):
    for niveau in (1, 3):
        L.execute('require("ks_store").set("spel.level.%s",%d); APPO:home(); APPO:go(require("ks_breinui").menu("%s"))' % (spel, niveau, spel)); shot(); press('Nieuwe puzzel'); shot()
        for _ in range(100):  # half met de hand, half met hints
            if L.eval('require("ks_store").get("spel.%s").done' % spel): break
            press('Hint'); shot(); press('Vul in')
            L.execute('''local p=require("ks_store").get("spel.%s"); if p.done then return end; local n=p.n or 9; local leeg=p.n and 2 or 0
              for i=1,n*n do if p.cur[i]==leeg then local c,r=(i-1)%%n+1,math.floor((i-1)/n)+1
                if p.n then for _=0,p.solution[i] do vak(c,r) end else APPO.brein.sel=nil; vak(c,r); for _,b in ipairs(require("ks_ui").painted) do if b.label==tostring(p.solution[i]) then b.callback() break end end end
                break end end''' % spel); shot()
        shot(); klopt('%s niveau %d opgelost' % (spel, niveau), 'Opgelost' in seen and L.eval('require("ks_store").get("spel.stats").%s[%d]' % (spel, niveau)) == 1)
L.execute('APPO:home(); APPO:go(require("ks_breinui").menu("code"))'); shot(); press('Nieuwe code'); shot()
for _ in range(9):
    if L.eval('require("ks_store").get("spel.code").done'): break
    for c in L.eval('table.concat((require("ks_brein").code.suggest(1,require("ks_store").get("spel.code").rows)))'): press(c)
    press('Controleer')
shot(); klopt('code gekraakt', any(x.startswith('Gekraakt in') for x in seen))
L.execute('''APPO:home(); require("ks_store").set("spel.vier.first",1); APPO:go(require("ks_breinui").menu("vier"))'''); shot(); press('Tegen de computer')
L.execute('''local B=require("ks_brein").vier; for _=1,30 do local p=require("ks_store").get("spel.vier"); if p.done then break end; vak(B.choose(p.b,1,3),2) end'''); shot()
klopt('vier op een rij uitgespeeld', L.eval('require("ks_store").get("spel.vier").done') and any(x in ('Jij wint!', 'De computer wint.', 'Het bord is vol: gelijkspel.') for x in seen))
home()
r = os.system('luajit "%s" "%s" 2>&1' % (os.path.join(HERE, '..', 'brein.lua'), APP)) if os.system('command -v luajit >/dev/null') == 0 else None
if r is not None: klopt('spellogica', r == 0)
else: L.execute('arg={"%s"}; dofile("%s")' % (APP, os.path.join(HERE, '..', 'brein.lua'))); klopt('spellogica', True)

print('fouten:', len(fouten))
for f in fouten: print(' -', f)
sys.exit(1 if fouten else 0)
