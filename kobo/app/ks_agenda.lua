-- Agenda van thuis: afspraken uit FamilyWall, via de iCal-link uit de FamilyWall-app (alleen lezen).
--
-- Privacy: de link staat alleen op deze Kobo en gaat niet mee in de cloud-back-up. Van elke
-- afspraak bewaren we begin, eind, titel en plaats, voor de komende twee weken. De rest vervalt.
-- Herhaalde afspraken (elke week, maand of jaar) rekenen we zelf uit.

local DataStorage = require("datastorage")
local UIManager = require("ui/uimanager")
local Store = require("ks_store")
local UI = require("ks_ui")

local A = {}

A.DAYS = 14

local function file() return DataStorage:getSettingsDir() .. "/keesstudy-agenda.json" end
local cache
function A.data()
    if cache then return cache end
    local f = io.open(file(), "rb")
    if f then
        local ok, d = pcall(require("ks_json").decode, f:read("*a"))
        f:close()
        if ok and type(d) == "table" then cache = d end
    end
    cache = cache or {}
    if type(cache.events) ~= "table" then cache.events = {} end
    return cache
end
local function save(d)
    cache = d
    local f = io.open(file() .. ".tmp", "wb")
    if not f then return end
    f:write(require("ks_json").encode(d))
    f:close()
    os.rename(file() .. ".tmp", file())
end

function A.url() local u = Store.get("agenda.url"); return type(u) == "string" and u ~= "" and u or nil end
function A.connected() return A.url() ~= nil end

-- Datums rekenen met dagnummers, zodat zomer- en wintertijd niets verschuiven ---------------

local function dayNo(y, m, d)
    local a = math.floor((14 - m) / 12)
    local yy, mm = y + 4800 - a, m + 12 * a - 3
    return d + math.floor((153 * mm + 2) / 5) + 365 * yy + math.floor(yy / 4) - math.floor(yy / 100) + math.floor(yy / 400) - 32045
end
local function fromDayNo(n)
    local a = n + 32044
    local b = math.floor((4 * a + 3) / 146097)
    local c = a - math.floor(146097 * b / 4)
    local d = math.floor((4 * c + 3) / 1461)
    local e = c - math.floor(1461 * d / 4)
    local m = math.floor((5 * e + 2) / 153)
    return 100 * b + d - 4800 + math.floor(m / 10), m + 3 - 12 * math.floor(m / 10), e - math.floor((153 * m + 2) / 5) + 1
end
local function dayOf(ts) local t = os.date("*t", ts); return dayNo(t.year, t.month, t.day) end
local function at(n, h, mi) local y, m, d = fromDayNo(n); return os.time{ year = y, month = m, day = d, hour = h or 0, min = mi or 0, sec = 0 } end
local function monthLen(y, m) return dayNo(m == 12 and y + 1 or y, m == 12 and 1 or m + 1, 1) - dayNo(y, m, 1) end

local WD = { MO = 0, TU = 1, WE = 2, TH = 3, FR = 4, SA = 5, SU = 6 } -- dagnummer % 7: maandag = 0

local function set(s) local o, n = {}, 0; for v in (s or ""):gmatch("[^,]+") do o[v] = true; n = n + 1 end; return n > 0 and o or nil end

--- Valt dag n op de herhaling? s0 = dagnummer van de eerste keer.
local function matches(r, s0, n)
    local y0, m0, d0 = fromDayNo(s0)
    local y, m, d = fromDayNo(n)
    local int = r.int
    local function byday(inYear)
        for code in pairs(r.byday) do
            local ord, name = code:match("^([%+%-]?%d*)(%u%u)$")
            if name and WD[name] == n % 7 then
                ord = tonumber((ord:gsub("%+", "")))
                if not ord then return true end
                local first, len = dayNo(y, m, 1), monthLen(y, m)
                if inYear and not r.bymonth then first = dayNo(y, 1, 1); len = dayNo(y + 1, 1, 1) - first end
                local k = n - first
                if ord > 0 and math.floor(k / 7) + 1 == ord then return true end
                if ord < 0 and math.floor((len - 1 - k) / 7) + 1 == -ord then return true end
            end
        end
        return false
    end
    local function bymd()
        return r.bymd[tostring(d)] or r.bymd[tostring(d - monthLen(y, m) - 1)] or false
    end
    if r.bymonth and not r.bymonth[tostring(m)] then return false end
    if r.freq == "DAILY" then
        return (n - s0) % int == 0 and (not r.byday or byday()) and (not r.bymd or bymd())
    elseif r.freq == "WEEKLY" then
        local w = (math.floor(n / 7) - math.floor(s0 / 7))
        return w % int == 0 and (r.byday and byday() or (not r.byday and n % 7 == s0 % 7))
    elseif r.freq == "MONTHLY" then
        if ((y - y0) * 12 + m - m0) % int ~= 0 then return false end
        if r.byday and r.bymd then return byday() and bymd() end
        if r.byday then return byday() end
        if r.bymd then return bymd() end
        return d == d0
    elseif r.freq == "YEARLY" then
        if (y - y0) % int ~= 0 then return false end
        if r.byday then return byday(true) end
        if not r.bymonth and m ~= m0 then return false end
        if r.bymd then return bymd() end
        return d == d0
    end
    return false
end

local function parseRule(v)
    local p = {}
    for k, x in v:gmatch("([%u%-]+)=([^;]+)") do p[k] = x end
    return { freq = p.FREQ, int = math.max(1, tonumber(p.INTERVAL) or 1), count = tonumber(p.COUNT), till = p.UNTIL,
        byday = set(p.BYDAY), bymd = set(p.BYMONTHDAY), bymonth = set(p.BYMONTH), setpos = tonumber(p.BYSETPOS) }
end

-- "de eerste maandag" staat soms als BYDAY=MO met BYSETPOS=1: omschrijven naar 1MO
local function fixSetpos(r)
    if not r.setpos or not r.byday then return end
    local n, only = 0, nil
    for code in pairs(r.byday) do n = n + 1; only = code end
    if n == 1 and only:match("^%u%u$") then r.byday = { [r.setpos .. only] = true } end
end

local function unescape(s)
    return (s:gsub("\\[nN]", " "):gsub("\\,", ","):gsub("\\;", ";"):gsub("\\\\", "\\"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local function duration(v)
    local w, d = v:match("(%d+)W"), v:match("(%d+)D")
    local tm = v:match("T(.*)$") or ""
    return (tonumber(w) or 0) * 604800 + (tonumber(d) or 0) * 86400 + (tonumber(tm:match("(%d+)H")) or 0) * 3600
        + (tonumber(tm:match("(%d+)M")) or 0) * 60 + (tonumber(tm:match("(%d+)S")) or 0)
end

-- Niet midden in een letter met accent of een emoji afkappen
local function cut(s, n)
    if #s <= n then return s end
    s = s:sub(1, n)
    while #s > 0 and s:byte(-1) >= 128 and s:byte(-1) < 192 do s = s:sub(1, -2) end
    if #s > 0 and s:byte(-1) >= 192 then s = s:sub(1, -2) end
    return s .. "..."
end

--- iCal lezen. first = dagnummer van de eerste dag, days = aantal dagen.
function A.parse(text, first, days)
    local parseTime = require("ks_rooster").parseTime
    local last = first + days - 1
    local from, to = at(first), at(last + 1)
    text = text:gsub("\r\n", "\n"):gsub("\n[ \t]", "")
    local evs, moved = {}, {}
    for block in text:gmatch("BEGIN:VEVENT\n(.-)END:VEVENT") do
        block = block:gsub("BEGIN:VALARM.-END:VALARM\n?", "")
        local ev = { ex = {} }
        for line in block:gmatch("[^\n]+") do
            local key, _, val = line:match("^([A-Z%-]+)([^:]*):(.*)$")
            if key == "DTSTART" then ev.s, ev.d = parseTime(val)
            elseif key == "DTEND" then ev.e = parseTime(val)
            elseif key == "DURATION" then ev.len = duration(val)
            elseif key == "SUMMARY" then ev.what = unescape(val)
            elseif key == "LOCATION" then ev.where = unescape(val)
            elseif key == "UID" then ev.uid = val
            elseif key == "RRULE" then ev.rule = parseRule(val)
            elseif key == "RECURRENCE-ID" then ev.rid = parseTime(val)
            elseif key == "EXDATE" then for v in val:gmatch("[^,]+") do local x = parseTime(v); if x then ev.ex[dayOf(x)] = true end end
            elseif key == "STATUS" and val:upper():find("CANCEL") then ev.x = true end
        end
        if ev.s then
            if ev.rid and ev.uid then moved[ev.uid] = moved[ev.uid] or {}; moved[ev.uid][dayOf(ev.rid)] = true end
            evs[#evs + 1] = ev
        end
    end
    local out = {}
    for _, ev in ipairs(evs) do
        if not ev.x then
            local s0 = dayOf(ev.s)
            local t0 = os.date("*t", ev.s)
            -- hele dagen tellen we in dagen, andere afspraken in seconden
            local endAt = ev.e or (ev.len and ev.s + ev.len) or ev.s
            local nd = ev.d and math.max(1, dayOf(endAt) - s0) or nil
            local secs = math.max(0, endAt - ev.s)
            local function put(n)
                local s = ev.d and at(n) or at(n, t0.hour, t0.min)
                local e = ev.d and at(n + nd) or s + secs
                if s < to and (e > from or s >= from) then
                    out[#out + 1] = { s = s, e = e, d = ev.d or nil, what = cut(ev.what and ev.what ~= "" and ev.what or "Afspraak", 100),
                        where = ev.where and ev.where ~= "" and cut(ev.where, 60) or nil }
                end
            end
            if not ev.rule then put(s0)
            else
                local r = ev.rule
                fixSetpos(r)
                local till
                if r.till then local x = parseTime(r.till); till = x and dayOf(x) end
                local span = nd or math.ceil(secs / 86400) + 1
                local n = r.count and s0 or math.max(s0, first - span)
                local stop = math.min(last, till or last)
                local cnt = 0
                while n <= stop do
                    -- de eerste keer telt altijd mee
                    if n == s0 or matches(r, s0, n) then
                        cnt = cnt + 1
                        if r.count and cnt > r.count then break end
                        if not ev.ex[n] and not (ev.uid and moved[ev.uid] and moved[ev.uid][n]) then put(n) end
                    end
                    n = n + 1
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.s ~= b.s then return a.s < b.s end
        if (a.d or false) ~= (b.d or false) then return a.d or false end
        return a.what < b.what
    end)
    return out
end

-- Ophalen ------------------------------------------------------------------------------------

function A.fetchNow()
    local url = A.url()
    if not url then return false, "Nog niet gekoppeld." end
    local ok, body = require("ks_net").get((url:gsub("^webcal://", "https://")))
    if not ok then return false, body end
    if not body:find("BEGIN:VCALENDAR", 1, true) then return false, "Dit lijkt geen agenda-link." end
    save({ at = os.time(), events = A.parse(body, dayOf(os.time()), A.DAYS) })
    return true
end

function A.refresh(done)
    require("ks_net").online(function() done(A.fetchNow()) end, { onFail = function(msg) done(false, msg) end })
end

--- Eens per 3 uur mee met de ophaalronde.
function A.due()
    if not A.connected() then return false end
    local t = A.data().at
    return not t or os.time() - t > 3 * 3600 or os.date("%Y%m%d", t) ~= os.date("%Y%m%d")
end

--- Afspraken op een dag; iets van meerdere dagen staat op elke dag.
function A.forDay(n)
    local a, b = at(n), at(n + 1)
    local out = {}
    for _, ev in ipairs(A.data().events) do
        if type(ev.s) == "number" and type(ev.e) == "number" and ev.s < b and (ev.e > a or ev.s >= a) then out[#out + 1] = ev end
    end
    return out
end

local function hm(ts) return os.date("%H:%M", ts) end
local function dayName(n)
    local today = dayOf(os.time())
    local txt = require("ks_main").dateText(at(n, 12))
    if n == today then return "Vandaag, " .. txt end
    if n == today + 1 then return "Morgen, " .. txt end
    return txt
end

--- Korte regel voor het beginscherm: het eerstvolgende van vandaag of morgen.
function A.homeLine()
    if not A.connected() then return nil end
    local now, today = os.time(), dayOf(os.time())
    for off = 0, 1 do
        for _, ev in ipairs(A.forDay(today + off)) do
            if ev.d or ev.e > now or ev.s >= now then
                local when = off == 0 and "vandaag" or "morgen"
                if not ev.d and ev.s >= at(today + off) then when = (off == 0 and "" or "morgen ") .. hm(ev.s) end
                return "Thuis: " .. when .. " " .. ev.what
            end
        end
    end
    return nil
end

function A.summary()
    if not A.connected() then return "FamilyWall koppelen" end
    return A.homeLine() or (A.data().at and "Niets vandaag en morgen" or "Nog niet opgehaald")
end

-- Schermen -----------------------------------------------------------------------------------

local function fetchButton(app)
    app.agMsg = "Bezig met ophalen..."
    app:refresh()
    UIManager:scheduleIn(0.2, function()
        A.refresh(function(ok, err)
            app.agMsg = (not ok) and ("Ophalen mislukt: " .. tostring(err)) or nil
            app.agPg = 1
            app:refresh()
        end)
    end)
end

function A.page(app)
    if not A.connected() then return A.settings(app) end
    local W = UI.INNER()
    local d = A.data()
    local items = { UI.header("Agenda", function() app.agPg = nil; app.agMsg = nil; app:back() end,
        "FamilyWall, komende twee weken" .. (d.at and (" · bijgewerkt " .. hm(d.at)) or "")) }
    if app.agMsg then items[#items + 1] = UI.text(app.agMsg, { size = 17, font = "bold", width = W }) end
    local now, today = os.time(), dayOf(os.time())
    local timeW = UI.px(130)
    local blocks = {}
    for n = today, today + A.DAYS - 1 do
        for i, ev in ipairs(A.forDay(n)) do
            local a, b = at(n), at(n + 1)
            local time
            if ev.d or (ev.s < a and ev.e >= b) then time = "Hele dag"
            elseif ev.s < a then time = "tot " .. hm(ev.e)
            elseif ev.e > ev.s and ev.e <= b then time = hm(ev.s) .. "\n" .. hm(ev.e)
            else time = hm(ev.s) end
            local past = not ev.d and ev.e < now
            local row = UI.vgroup({
                UI.vspace(8),
                UI.hgroup({
                    UI.text(time, { size = 17, font = "medium", color = past and UI.INK3 or UI.BLACK, width = timeW }),
                    UI.vgroup({
                        UI.text(ev.what, { size = 20, font = "medium", color = past and UI.INK3 or UI.BLACK, width = W - timeW }),
                        ev.where and UI.text(ev.where, { size = 16, color = UI.INK2, width = W - timeW }) or UI.vspace(0),
                    }),
                }, "top"),
                UI.vspace(8),
                UI.line(W),
            })
            blocks[#blocks + 1] = i == 1 and UI.vgroup({ UI.vspace(8), UI.section(dayName(n)), row }) or row
        end
    end
    if #blocks == 0 then
        items[#items + 1] = UI.vspace(20)
        items[#items + 1] = UI.text(d.at and "Geen afspraken de komende twee weken." or "Nog niet opgehaald. Tik op Ophalen.", { size = 19, color = UI.INK2, width = W })
    end
    local avail = UI.H() - UI.px(UI.TOPPAD) - UI.vgroup(items):getSize().h - UI.px(60 + 50)
    local pages, cur, used = {}, {}, 0
    for _, bl in ipairs(blocks) do
        local h = bl:getSize().h
        if used + h > avail and #cur > 0 then pages[#pages + 1] = cur; cur, used = {}, 0 end
        cur[#cur + 1] = bl
        used = used + h
    end
    if #cur > 0 then pages[#pages + 1] = cur end
    local np = math.max(1, #pages)
    local pg = math.max(1, math.min(app.agPg or 1, np))
    for _, bl in ipairs(pages[pg] or {}) do items[#items + 1] = bl end
    return UI.page(UI.vgroup(items), UI.buttonRow({
        { "Ophalen", function() fetchButton(app) end, small = true },
        { "Koppeling", function() app.agMsg = nil; app:go(A.settings) end, small = true },
        { "Vorige", function() app.agPg = pg - 1; app:refresh() end, small = true, disabled = pg <= 1 },
        { "Verder", function() app.agPg = pg + 1; app:refresh() end, small = true, primary = pg < np, disabled = pg >= np },
    }))
end

local function setLink(t)
    t = (t or ""):gsub("%s", "")
    if not (t:match("^https://") or t:match("^webcal://")) then
        return false, "Dit is geen geldige link. Hij moet beginnen met https:// of webcal://."
    end
    Store.set("agenda.url", t)
    save({ events = {} })
    return true
end
A.setLink = setLink

-- Veiligste weg: de link in een tekstbestand via USB. Na het inlezen wordt het bestand gewist.
A.LINKFILE = os.getenv("KEES_STUDY_AGENDAFILE") or "/mnt/onboard/agenda-link.txt"
function A.importFile()
    local f = io.open(A.LINKFILE, "rb")
    if not f then return false, "Geen bestand agenda-link.txt gevonden in de hoofdmap van de Kobo." end
    local t = (f:read("*a") or ""):gsub("^\239\187\191", "")
    f:close()
    os.remove(A.LINKFILE)
    return setLink(t)
end

function A.settings(app)
    local W = UI.INNER()
    local on = A.connected()
    local items = { UI.header("Agenda koppelen", function() app.agMsg = nil; app:back() end, "Je agenda uit FamilyWall, alleen lezen") }
    local function add(w, gap) items[#items + 1] = w; items[#items + 1] = UI.vspace(gap or 12) end
    add(UI.text(on and "Gekoppeld. De link staat alleen op deze Kobo." or "Nog niet gekoppeld.", { size = 20, font = "medium", width = W }))
    add(UI.text("1. Open FamilyWall op je telefoon en ga naar Agenda.\n2. Tik rechtsboven op de instellingen en kies de bovenste agenda (de naam van jullie groep).\n3. Kies Genereer iCal en kopieer de link.\n4. Tik hieronder op Vanaf je telefoon en plak de link. Of zet hem met de kabel in agenda-link.txt in de hoofdmap van de Kobo en tik op Uit bestand.", { size = 18, color = UI.INK2, width = W, line_height = 0.45 }))
    add(UI.card(UI.text("Wie de link heeft, kan jullie agenda lezen. Deel hem dus niet. De Kobo bewaart tijd, titel en plaats voor twee weken en kan niets wijzigen.",
        { size = 16, width = W - UI.px(44), bg = UI.FILL }), { fill = true, border = 0 }), 16)
    if app.agMsg then add(UI.text(app.agMsg, { size = 17, font = "bold", width = W })) end
    add(UI.button("Vanaf je telefoon", function()
        app.agMsg = "Even wifi aanzetten..."
        app:refresh()
        require("ks_relay").open(app, {
            title = "Agendalink voor de Kobo",
            hint = "Plak hier de iCal-link uit de FamilyWall-app.",
            label = "iCal-link",
            onSubmit = function(t)
                local ok, err = setLink(t)
                if not ok then return false, err end
                app.agMsg = nil
                return true, "De agendalink is bewaard. Tik op de Kobo op Klaar en daarna op Ophalen."
            end,
        }, function(err) app.agMsg = err; app:refresh() end)
    end, { width = W, primary = not on, icon = "wifi" }))
    add(UI.buttonRow({
        { "Uit bestand", function()
            local ok, err = A.importFile()
            app.agMsg = ok and "Link bewaard en bestand gewist. Tik op Ophalen." or err
            app:refresh()
        end },
        { "Ophalen", function() fetchButton(app) end, disabled = not on, primary = on },
        { "Link wissen", function()
            Store.set("agenda.url", nil)
            save({ events = {} })
            app.agMsg = "Gewist."
            app:refresh()
        end, disabled = not on },
    }))
    if on and A.data().at then add(UI.text(#A.data().events .. " afspraken opgehaald om " .. hm(A.data().at) .. ".", { size = 17, color = UI.INK2, width = W })) end
    return UI.page(UI.vgroup(items))
end

return A
