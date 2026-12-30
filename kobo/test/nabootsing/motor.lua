-- Kleine nabootsing van de motor van KOReader: klok, taken, aan/uit-knop, wifi en subprocessen.
-- Hiermee test motor.py het slapen, wakker worden, ophalen en afsluiten. Alles in namaaktijd.
local P = package.preload
local T = 0
KLOK = function() return T end
P["ui/time"] = function() return { now = function() return T end, to_s = function(x) return x end, to_ms = function(x) return x * 1000 end, s = function(x) return x end } end
local t0, rt, rd = os.time(), os.time, os.date
os.time = function(t) if t then return rt(t) end return t0 + math.floor(T) end
os.date = function(f, t) return rd(f, t or os.time()) end

-- taken en vensters
local UM = { q = {}, stack = {}, code = false, event_hook = { registerWidget = function(_, _, w) HOOK = w end } }
function UM:scheduleIn(s, f, ...) local a = { ... }; table.insert(self.q, { t = T + s, f = f, a = a, n = #self.q }) end
function UM:nextTick(f, ...) self:scheduleIn(0, f, ...) end
function UM:unschedule(f) for i = #self.q, 1, -1 do if self.q[i].f == f then table.remove(self.q, i) end end end
function UM:show(w) table.insert(self.stack, w) end
function UM:close(w) for i = #self.stack, 1, -1 do if self.stack[i] == w then table.remove(self.stack, i) end end end
function UM:setDirty() end
function UM:forceRePaint() end
function UM:quit(c) self.code = c; self.q = {}; self.stack = {} end
function UM:event(naam) for i = #self.stack, 1, -1 do local w = self.stack[i]; if w["on" .. naam] then w["on" .. naam](w) end end end
function UM:suspend() self:nextTick(KNOP) end
UM = setmetatable(UM, { __index = function() return function() end end })
P["ui/uimanager"] = function() return UM end
--- Laat de tijd s seconden lopen.
function LOOP(s)
    local eind = T + s
    while true do
        local b
        for i, x in ipairs(UM.q) do if x.t <= eind and (not b or x.t < UM.q[b].t) then b = i end end
        if not b then break end
        local x = table.remove(UM.q, b)
        T = math.max(T, x.t)
        x.f(unpack(x.a))
        if UM.code then break end
    end
    T = math.max(T, eind)
end

-- slapen en wakker worden, met dezelfde afspraken als KOReader (Device:onPowerEvent)
local Dev = package.preload["device"]()
local D = setmetatable({ screen_saver_mode = false }, { __index = Dev }); P["device"] = function() return D end
GEBLOKKEERD = false
local SS = { setup = function() end, show = function() end, close = function() end } -- KOReader zelf doet niets zonder open boek
P["ui/screensaver"] = function() return SS end
function KNOP(alleenWakker)
    if D.screen_saver_mode then
        if SS:close() then end
        GEBLOKKEERD = false
        UM:event("Resume")
    elseif not alleenWakker then
        SS:setup(); SS:show()
        if W.aan then W:uit() end
        GEBLOKKEERD = true
        UM:event("Suspend")
    end
end

-- wifi
W = { aan = false, adres = false, bekend = true, keer = 0 }
function W:uit() self.aan, self.adres, self.t = false, false, nil end
local nm = {}
function nm:isWifiOn() if W.t and W.bekend and T >= W.t then W.adres = true end return W.aan end
function nm:isConnected() self:isWifiOn(); return W.aan and W.adres end
function nm:queryNetworkState() end
function nm:getAllSavedNetworks() return { data = {} } end
function nm:restoreWifiAsync() W.keer = W.keer + 1; W.aan = true; W.t = T + 4 end
function nm:disableWifi() W:uit() end
P["ui/network/manager"] = function() return nm end

-- subprocessen: het antwoord komt na DUUR seconden
DUUR, LOPEND = 2, 0
local proc, id = {}, 0
P["ffi/util"] = function() return {
    runInSubProcess = function(f) id = id + 1; proc[id] = { t = T + DUUR }; LOPEND = LOPEND + 1; f(id, id); return id, id end,
    writeToFD = function(fd, d) proc[fd].d = d end,
    isSubProcessDone = function(p) local x = proc[p]; if not x.weg and (x.dood or T >= x.t) then x.weg = true; LOPEND = LOPEND - 1 end return x.weg == true end,
    getNonBlockingReadSize = function(fd) local x = proc[fd]; return T >= x.t and #x.d or 0 end,
    readAllFromFD = function(fd) return proc[fd].d end,
    terminateSubProcess = function(p) proc[p].dood = true end,
} end
P["socket"] = function() return { skip = function(n, ...) return select(n + 1, ...) end, udp = function() return { setpeername = function() return 1 end, close = function() end } end } end
P["ltn12"] = function() return { sink = { table = function(s) return s end }, source = { string = function(s) return s end } } end
P["socketutil"] = function() return { set_timeout = function() end, reset_timeout = function() end } end
ANTWOORD = function() return 200, "ok" end
P["socket.http"] = function() return { request = function(r) local c, b = ANTWOORD(r.url, r.method); r.sink[1] = b; return 1, c end } end
