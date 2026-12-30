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

print('fouten:', len(fouten))
for f in fouten: print(' -', f)
sys.exit(1 if fouten else 0)
