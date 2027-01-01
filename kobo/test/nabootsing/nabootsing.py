"""Nagebootste Kobo: draait de echte schermcode (Lua) zonder Kobo of KOReader.
Tekent tekst, vlakken en knoppen, zodat je schermen kunt openen, tikken en plaatjes kunt maken.
Let op: dit is een benadering. Verversen, wifi en slapen van een echte Kobo test je er niet mee."""
import os,sys,json,shutil,time,functools,glob
os.environ['TZ']='Europe/Amsterdam'; time.tzset()
from lupa.luajit21 import LuaRuntime,lua_type
from PIL import Image,ImageDraw,ImageFont
HERE=os.path.dirname(os.path.abspath(__file__))
APP=os.path.abspath(os.path.join(HERE,'..','..','app'))
import tempfile
D=os.path.join(tempfile.gettempdir(),'kobo-nabootsing')
SHOTS=os.environ.get('KOBO_BEELDEN')  # map om plaatjes van de schermen in te bewaren
shutil.rmtree(D,ignore_errors=True); os.makedirs(D)
L=LuaRuntime(unpack_returned_tuples=True); g=L.globals()
SER=(glob.glob('/usr/share/fonts/**/*Serif-Regular.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/DejaVuSerif.ttf',recursive=True)+[None])[0]
@functools.lru_cache(None)
def font(f,s):
    p='/'+f.lstrip('./')
    if not os.path.exists(p): p=(glob.glob('/usr/share/fonts/**/'+os.path.basename(f),recursive=True)+[''])[0]
    if not os.path.exists(p): p=SER or APP+'/fonts/Inter-Regular.ttf'
    return ImageFont.truetype(p,max(1,int(s)))
def lines(t,f,s,w):
    out=[];F=font(f,s)
    for para in t.split('\n'):
        cur=''
        for wd in para.split(' '):
            n=(cur+' '+wd) if cur else wd
            if cur and F.getlength(n)>w: out.append(cur); cur=wd
            else: cur=n
        out.append(cur)
    return out
img=[None]
def new(): img[0]=ImageDraw.Draw(Image.new('L',(1404,1872),255))
def rect(x,y,w,h,bg,b,c,r):
    if w<=0 or h<=0 or (bg==-1 and not b): return
    img[0].rounded_rectangle([x,y,x+w-1,y+h-1],radius=r or 0,fill=None if bg==-1 else int(bg),outline=int(c) if b else None,width=int(b) or 1)
def circle(x,y,r,c,w): img[0].ellipse([x-r,y-r,x+r,y+r],fill=None if w else int(c),outline=int(c),width=int(w) or 1)
def ink(t,f,s,x,y,c): seen.append(t); img[0].text((x,y),t,font=font(f,s),fill=int(c),anchor='ls')
def inkbox(t,f,s): F=font(f,s); b=F.getbbox(t,anchor='ls'); return int(F.getlength(t)),max(0,-b[1]),max(0,b[3])
seen=[]
def text(t,f,s,x,y,c,w,lh,n):
    seen.append(t); ls=lines(t,f,s,w) if n else [t]
    if n: ls=ls[:int(n)]
    for i,l in enumerate(ls): img[0].text((x,y+i*int(s*lh)+int(s*lh/2)),l,font=font(f,s),fill=int(c),anchor='lm')
def lua(v):
    if isinstance(v,dict): return L.table_from({k:lua(x) for k,x in v.items()})
    if isinstance(v,list): return L.table_from([lua(x) for x in v])
    return v
def py(v):
    if lua_type(v)=='table':
        ks=list(v.keys())
        if ks and all(isinstance(k,int) for k in ks): return [py(v[k]) for k in sorted(ks)]
        return {str(k):py(v[k]) for k in ks} if ks else []
    return v
fouten=[]
g.DATADIR=D; g.RECT=rect; g.CIRCLE=circle; g.INK=ink; g.INKBOX=inkbox; g.TEXT=text; g.TEXTW=lambda t,f,s:int(font(f,s).getlength(t)); g.LINES=lambda t,f,s,w:len(lines(t,f,s,w))
g.WARN=lambda m:(fouten.append(m),print('FOUT',m)); g.ENC=lambda v:json.dumps(py(v)); g.DEC=lambda s:lua(json.loads(s))
g.MODE=lambda p:'directory' if os.path.isdir(p) else 'file' if os.path.isfile(p) else None
g.MKDIR=lambda p:os.makedirs(p,exist_ok=True); g.LIST=lambda d:L.table_from(sorted(os.listdir(d)) if os.path.isdir(d) else []); g.CHR=lambda n:chr(int(n))
L.execute('dofile("%s/kobo.lua"); package.path="%s/?.lua;"..package.path'%(HERE,APP))
def app():
    return L.execute('''APPO=nil; local UM=require("ui/uimanager"); local M=require("ks_main"); local ok,e=pcall(M.run,"%s"); if not ok then WARN("run "..tostring(e)) end
    for _,w in ipairs(UM.shown) do if w.stack then APPO=w end end; assert(APPO,"geen app"); return APPO'''%APP)
def shot(name=None):
    new(); seen.clear(); L.execute('APPO:paintTo(BB,0,0)')
    if name and SHOTS: img[0]._image.resize((702,936)).save(os.path.join(SHOTS,name+'.png'))
    return list(seen)
def labels(): return [str(x) for x in L.eval('(function() local t={} for _,p in ipairs(require("ks_ui").painted) do t[#t+1]=tostring(p.label) end return t end)()').values()]
def press(l):
    shot(); ok=L.eval('function(l) for _,p in ipairs(require("ks_ui").painted) do if p.label==l and p.callback then p.callback() return true end end return false end')(l)
    if not ok: fouten.append('knop ontbreekt: '+l); print('ONTBREEKT',l,labels())
    return ok
def pump(n=60): L.execute('''local U=require("ui/uimanager"); for i=1,%d do local f=table.remove(U.scheduled,1); if not f then break end; f() end'''%n)
