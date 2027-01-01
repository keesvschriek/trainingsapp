local function class(base) base=base or {}; base.__index=base
  function base:extend(o) o=o or {}; o.__index=o; return setmetatable(o,self) end
  function base:new(o) o=o or {}; setmetatable(o,self); o.__index=o; if o.init then o:init() end return o end
  return base end
local Widget=class{}
function Widget:getSize() return self.dimen or {w=0,h=0} end
function Widget:free() end
function Widget:paintTo() end
function Widget:handleEvent() end
local P=package.preload
local function mod(n,v) P[n]=function() return v end end
mod("ui/widget/widget",Widget)
local Geom={}; Geom.__index=Geom; function Geom:new(o) return setmetatable(o or {},Geom) end; function Geom:copy() local o={} for k,v in pairs(self) do o[k]=v end return Geom:new(o) end
mod("ui/geometry",Geom)
mod("ffi/blitbuffer",{new=function(w,h) return setmetatable({getWidth=function() return w end,getHeight=function() return h end},{__index=function() return function() end end}) end,TYPE_BB8=1,COLOR_WHITE=255,Color8=function(n) return n end,COLOR_BLACK=0,COLOR_GRAY_5=85,COLOR_GRAY_6=102,COLOR_GRAY_9=153,COLOR_GRAY_D=221,COLOR_GRAY_B=187,COLOR_GRAY_E=238})
local function scale(n) return math.floor(n*(1404/600+227/160)/2+0.5) end
local Screen={getWidth=function() return 1404 end,getHeight=function() return 1872 end,scaleBySize=function(_,n) return scale(n) end,refreshPartial=function() end}
local any; any=setmetatable({}, {__index=function() return any end,__call=function() return any end})
local pd={getCapacity=function() return 80 end,isCharging=function() return false end}
mod("device",setmetatable({screen=setmetatable(Screen,{__index=function() return function() end end}),getPowerDevice=function() return setmetatable(pd,{__index=function() return function() return 0 end end}) end},{__index=function() return function() return false end end}))
mod("ui/font",{getFace=function(_,f,s) return {file=f,size=scale(s)} end})
local function cont(kind) local C=Widget:extend{}
  function C:getSize() if kind=="frame" then local s=self[1]:getSize(); local p=self.padding or 5; local b=(self.bordersize or 0)*2
      return {w=self.width or s.w+(self.padding_left or p)+(self.padding_right or p)+b,h=self.height or s.h+(self.padding_top or p)+(self.padding_bottom or p)+b} end
    return self.dimen end
  function C:paintTo(bb,x,y) local c=self[1]; local s=self:getSize(); if not c then return end
    if kind=="frame" then local p=self.padding or 5; local b=self.bordersize or 0
      RECT(x,y,s.w,s.h,self.background or -1,b,self.color or 0,self.radius or 0)
      c:paintTo(bb,x+b+(self.padding_left or p),y+b+(self.padding_top or p)); return end
    local z=c:getSize(); local dx=kind=="center" and (s.w-z.w)/2 or kind=="right" and s.w-z.w or 0
    c:paintTo(bb,x+math.floor(dx),y+math.floor((s.h-z.h)/2)) end
  return C end
mod("ui/widget/container/framecontainer",cont"frame"); mod("ui/widget/container/centercontainer",cont"center")
mod("ui/widget/container/leftcontainer",cont"left"); mod("ui/widget/container/rightcontainer",cont"right")
local IC=Widget:extend{}; function IC:getSize() return self.dimen or self[1]:getSize() end
function IC:paintTo(bb,x,y) if self[1] then self[1]:paintTo(bb,x,y) end end
mod("ui/widget/container/inputcontainer",IC)
local V=Widget:extend{}; function V:getSize() local w,h=0,0 for _,c in ipairs(self) do local s=c:getSize(); w=math.max(w,s.w); h=h+s.h end return {w=w,h=h} end
function V:paintTo(bb,x,y) local W=self:getSize().w for _,c in ipairs(self) do local s=c:getSize(); c:paintTo(bb,x+(self.align=="center" and math.floor((W-s.w)/2) or 0),y); y=y+s.h end end
mod("ui/widget/verticalgroup",V)
local Hg=Widget:extend{}; function Hg:getSize() local w,h=0,0 for _,c in ipairs(self) do local s=c:getSize(); w=w+s.w; h=math.max(h,s.h) end return {w=w,h=h} end
function Hg:paintTo(bb,x,y) local H=self:getSize().h for _,c in ipairs(self) do local s=c:getSize(); c:paintTo(bb,x,y+(self.align=="top" and 0 or math.floor((H-s.h)/2))); x=x+s.w end end
mod("ui/widget/horizontalgroup",Hg)
local VS=Widget:extend{}; function VS:getSize() return {w=0,h=self.width} end; mod("ui/widget/verticalspan",VS)
local HS=Widget:extend{}; function HS:getSize() return {w=self.width,h=0} end; mod("ui/widget/horizontalspan",HS)
local LW=Widget:extend{}; function LW:paintTo(bb,x,y) RECT(x,y,self.dimen.w,self.dimen.h,self.background or 0,0,0,0) end; mod("ui/widget/linewidget",LW)
local OG=Widget:extend{}; function OG:getSize() return self.dimen end
function OG:paintTo(bb,x,y) for _,c in ipairs(self) do local o=c.overlap_offset or {0,0}; c:paintTo(bb,x+o[1],y+o[2]) end end; mod("ui/widget/overlapgroup",OG)
local TW=Widget:extend{}; function TW:getSize() local w=TEXTW(tostring(self.text),self.face.file,self.face.size); if self.max_width then w=math.min(w,self.max_width) end return {w=w,h=math.floor(self.face.size*1.3)} end
function TW:paintTo(bb,x,y) TEXT(tostring(self.text),self.face.file,self.face.size,x,y,self.fgcolor or 0,self.max_width or 0,1.3,0) end; mod("ui/widget/textwidget",TW)
local TB=Widget:extend{}; function TB:init() assert(type(self.text)=="string","tekst is geen string"); local lh=math.floor(self.face.size*(1+(self.line_height or .3))); self.n=LINES(self.text,self.face.file,self.face.size,self.width)
  if self.height then self.n=math.min(self.n,math.max(1,math.floor(self.height/lh))) end; self._h=self.n*lh; self._bb={tb=self,getHeight=function() return self._h end}; self.dimen={x=0,y=0,w=self.width,h=self._h} end
function TB:getSize() return {w=self.width,h=self._h} end
function TB:paintTo(bb,x,y) TEXT(self.text,self.face.file,self.face.size,x,y,self.fgcolor or 0,self.width,1+(self.line_height or .3),self.n) end; mod("ui/widget/textboxwidget",TB)
mod("ui/rendertext",{sizeUtf8Text=function(_,_,_,face,text) local w,t,b=INKBOX(tostring(text),face.file,face.size); return {x=w,y_top=t,y_bottom=b} end,
  renderUtf8Text=function(_,bb,x,y,face,text,_,_,color) INK(tostring(text),face.file,face.size,x,y,color or 0) end})
mod("ui/gesturerange",{new=function(_,o) return o end})
local UM={shown={},scheduled={}}; function UM:show(w) self.shown[#self.shown+1]=w end; function UM:close() end; function UM:setDirty() end; function UM:unschedule() end
function UM:scheduleIn(s,f,...) self.scheduled[#self.scheduled+1]=f end; function UM:nextTick(f) f() end; function UM:quit() end; function UM:broadcastEvent() end; function UM:forceRePaint() end
mod("ui/uimanager",setmetatable(UM,{__index=function() return function() end end}))
mod("datastorage",{getSettingsDir=function() return DATADIR end,getDataDir=function() return DATADIR end})
mod("logger",{warn=function(...) local t={} for i=1,select("#",...) do t[i]=tostring((select(i,...))) end WARN(table.concat(t," ")) end,err=print,info=function() end,dbg=function() end})
local store={}; mod("luasettings",{open=function() return {data=store,readSetting=function(s,k) return store[k] end,saveSetting=function(s,k,v) store[k]=v end,flush=function() end} end})
mod("json",{encode=function(v) return ENC(v) end,decode=function(s) return DEC(s) end,util={}})
mod("libs/libkoreader-lfs",{attributes=function(p,k) local m=MODE(p); if not m then return nil end if k=="mode" then return m end if k then return 0 end return {mode=m,size=1,modification=0} end,mkdir=function(d) MKDIR(d) return true end,dir=function(d) local l=LIST(d); local i=0; return function() i=i+1 return l[i] end end,rmdir=function() end})
mod("util",{unicodeCodepointToUtf8=function(n) return CHR(n) end,splitToChars=function(s) local t={} for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t+1]=c end return t end})
mod("ui/time",{now=function() return os.clock()*1000 end,to_ms=function(x) return x end,to_s=function(x) return x/1000 end,s=function(x) return x*1000 end,ms=function(x) return x end})
mod("bit",bit)
table.insert(package.loaders,function(n) if n:match("^ks_") or n=="rapidjson" then return nil end return function() return any end end)
os.getenv=function(k) return nil end

BB={paintRect=function(_,x,y,w,h,c) RECT(x,y,w,h,c or 0,0,0,0) end,paintBorder=function(_,x,y,w,h,b,c,r) RECT(x,y,w,h,-1,b,c or 0,r or 0) end,
  paintCircle=function(_,x,y,r,c,w) CIRCLE(x,y,r,c or 0,w or 0) end,colorblitFrom=function(_,src,x,y,_,_,_,_,ink) local t=src.tb; if t then TEXT(t.text,t.face.file,t.face.size,x,y,ink,t.width,1+(t.line_height or .3),t.n) end end}
setmetatable(BB,{__index=function() return function() end end})
