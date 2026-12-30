-- Systeemzaken: klok, batterij, schermtijd, automatisch slapen en de instellingen.
--
-- Schermtijd = de tijd dat Kees Study open is en het scherm aan staat.
-- Na de laatste tik telt hooguit IDLE seconden mee, zodat een vergeten app niet blijft tellen.
-- Lezen in de gewone Kobo-bibliotheek kan deze app niet zien en telt dus niet mee.

local Device = require("device")
local Geom = require("ui/geometry")
local UIManager = require("ui/uimanager")
local UI = require("ks_ui")
local Store = require("ks_store")
local Log = require("ks_log")

local Sys = {}

Sys.FONTS = { { 0.9, "Klein" }, { 1.0, "Normaal" }, { 1.12, "Groot" }, { 1.25, "Groter" } }
Sys.SLEEP = { 5, 10, 15, 30 } -- minuten
Sys.IDLE = 300 -- seconden die na de laatste tik nog als schermtijd tellen

local state = { lastTick = os.time(), lastAction = os.time(), lastInput = os.time(), suspended = false }

--- Seconden sinds de laatste aanraking, ook op het toetsenbord of in een boek.
function Sys.idleFor() return os.time() - state.lastInput end

function Sys.fontIndex() return Store.get("set.font", 2) end
function Sys.applyFont()
    local f = Sys.FONTS[Sys.fontIndex()] or Sys.FONTS[2]
    UI.scale = f[1]
end
function Sys.sleepMinutes() return Store.get("set.sleep", 10) end

-- Schermtijd -----------------------------------------------------------------

local function addSeconds(n)
    if n <= 0 then return end
    local t = Store.get("screen", {})
    local d = Store.today()
    t[d] = (t[d] or 0) + n
    Store.set("screen", t)
end

--- Telt de tijd sinds de vorige keer, voor zover er recent getikt is.
function Sys.account()
    local now = os.time()
    if not state.suspended then
        local untilT = math.min(now, state.lastAction + Sys.IDLE)
        local dt = untilT - state.lastTick
        if dt > 0 and dt < 3600 then addSeconds(dt) end
    end
    state.lastTick = now
end

function Sys.secondsOn(date)
    return (Store.get("screen", {})[date or Store.today()] or 0)
end

function Sys.fmt(sec)
    sec = math.floor(sec or 0)
    return ("%d:%02d"):format(math.floor(sec / 3600), math.floor(sec / 60) % 60)
end

--- Oude dagen weggooien (alles ouder dan 35 dagen).
local function prune()
    local t = Store.get("screen", {})
    local limit = os.date("%Y-%m-%d", os.time() - 35 * 86400)
    local changed = false
    for d in pairs(t) do
        if d < limit then t[d] = nil; changed = true end
    end
    if changed then Store.set("screen", t) end
end

-- Batterij -------------------------------------------------------------------

function Sys.battery()
    local ok, cap, charging = pcall(function()
        local p = Device:getPowerDevice()
        return p:getCapacity(), p:isCharging()
    end)
    if not ok then return nil end
    return cap, charging
end

-- Statusbalk -----------------------------------------------------------------

function Sys.statusText()
    local st = { time = os.date("%H:%M") }
    local okW, wifi = pcall(function() return require("ui/network/manager"):isWifiOn() end)
    st.wifi = okW and wifi or false
    local cap, charging = Sys.battery()
    if cap then st.battery = cap; st.charging = charging end
    local ok, err = pcall(Sys.account)
    if not ok then require("logger").warn("Kees Personal schermtijd:", err) end
    st.screen = Sys.fmt(Sys.secondsOn())
    local okL, L = pcall(require, "ks_light")
    if okL and L.hasLight() then st.light = L.intensity() end
    st.busy = Sys.busy
    st.synced = require("ks_sync").connected()
    if not st.busy and Sys.note and os.time() < (Sys.noteUntil or 0) then st.note = Sys.note end
    return st
end

-- Klok, slapen en tikken ----------------------------------------------------

function Sys.touch()
    local now = os.time()
    -- eerst de rustige periode afsluiten, dan opnieuw beginnen met tellen
    if now - state.lastAction > Sys.IDLE then
        Sys.account()
        state.lastTick = now
    end
    state.lastAction = now
end

--- Staat de lezer van KOReader open (een boek uit Te lezen)? Dan niet tekenen en niet in slaap vallen.
function Sys.reading()
    local R = package.loaded["apps/reader/readerui"]
    return R and R.instance ~= nil
end

--- Een ophaaltaak mag de slaapstand hooguit vijf minuten uitstellen.
local function timeToSleep()
    local mins = Sys.sleepMinutes()
    if mins <= 0 or state.suspended then return false end
    local quiet = os.time() - state.lastAction
    if require("ks_net").active() and quiet < mins * 60 + 300 then return false end
    return quiet >= mins * 60
end

local function tickInner()
    -- in slaap maar toch aan het draaien (de Elipsa slaapt niet echt zolang hij aan de lader zit): niets doen
    if state.suspended then return end
    if Sys.reading() then
        -- in de lezer telt elke tik (zie inputHook); wel in slaap na de ingestelde tijd
        if timeToSleep() then
            Store.flush()
            UIManager:suspend()
        end
        state.lastTick = os.time()
        return
    end
    Sys.account()
    pcall(function() require("ks_light").applyPhase() end)
    local app = Sys.app
    if timeToSleep() then
        Store.flush()
        UIManager:suspend()
    elseif app then
        -- alleen de statusbalk verversen: geen knipperen, de rest van het scherm blijft staan
        Sys.refreshBar()
    end
end

-- Elke minuut, net na de minuutwissel. Een fout hierin mag de klok (en het slapen) nooit stilzetten.
local function tick()
    local ok, err = pcall(tickInner)
    if not ok then Log.fail("klok", err) end
    UIManager:scheduleIn(61 - os.date("*t").sec, tick)
end

function Sys.onSuspend()
    Sys.account()
    if state.suspended then return end -- tweede melding van dezelfde slaap
    state.suspended = true
    -- het slaapscherm staat er al en alles wat nog liep is gestopt (zie ks_sleep)
    Sys.busy = nil
    Store.flush()
    local cap, charging = Sys.battery()
    Log.add("slaapt, batterij " .. tostring(cap or "?") .. "%" .. (charging and " aan de lader" or ""))
end

--- Korte melding in de statusbalk.
function Sys.say(msg, sec)
    Sys.note, Sys.noteUntil = msg, os.time() + (sec or 8)
    Sys.refreshBar()
    UIManager:scheduleIn((sec or 8) + 1, function() Sys.refreshBar() end)
end

--- Tik op het pijltje rechtsboven: telefoon, rooster en agenda bijwerken (en het scherm schoon).
function Sys.quickSync(app)
    local Sync, Ro, Ag = require("ks_sync"), require("ks_rooster"), require("ks_agenda")
    if Sys.busy then return app:cleanScreen() end -- er loopt al iets; dan alleen het scherm schoon
    if not Sync.connected() and not Ro.connected() and not Ag.connected() then
        Sys.note, Sys.noteUntil = "Nog niets gekoppeld: zie Instellingen", os.time() + 6
        app:cleanScreen()
        return
    end
    Sys.busy = "bijwerken"
    app:render("ui")
    app:cleanScreen() -- de flits meteen, niet pas als alles binnen is
    local function finish(note)
        Sys.busy = nil
        app:refresh() -- doet niets als je intussen ergens anders bent
        Sys.say(note)
    end
    require("ks_net").online(function()
        local bad = {}
        local function run(name, fn)
            local called, ok, err = pcall(fn)
            if not called or not ok then
                bad[#bad + 1] = name
                Log.add("bijwerken " .. name .. " mislukt: " .. tostring(called and err or ok))
            end
        end
        local n = 0
        if Sync.connected() then run("telefoon", function() return Sync.syncNow() end); n = Sync.lastInbox or 0 end
        if Ro.connected() then run("rooster", Ro.fetchNow) end
        if Ag.connected() then run("agenda", Ag.fetchNow) end
        if #bad > 0 then return finish("Lukte niet: " .. table.concat(bad, ", ")) end
        finish(n > 0 and ("Bij, " .. n .. " nieuw van je telefoon") or "Alles is bij")
    end, { onFail = function(m) finish(tostring(m)) end })
end

--- Ochtend- en avondronde: krant (en training) ophalen als die editie er nog niet is.
--- Alleen de statusbalk opnieuw tekenen (geen knipperen, de rest blijft staan).
function Sys.refreshBar()
    local app = Sys.app
    if not app or state.suspended or Sys.reading() then return end
    local rect = Geom:new{ x = 0, y = 0, w = UI.W(), h = UI.px(UI.TOPPAD - 8) }
    UIManager:setDirty(app, function() return "partial", rect end)
end

--- Na nieuwe gegevens: op het beginscherm alles opnieuw, elders alleen de statusbalk.
function Sys.afterFetch()
    local app = Sys.app
    if not app or state.suspended or Sys.reading() then return end
    if #app.stack <= 1 then app:render("ui") else Sys.refreshBar() end
end

local function autoRound()
    local ok, due = pcall(function() return require("ks_news").due() end)
    if not ok or not due or state.suspended or os.time() < (state.retryAt or 0) then return end
    if Sys.busy or require("ks_net").busy() then
        UIManager:scheduleIn(20, Sys.autoRound)
        return
    end
    -- niet midden in iets: wacht tot je even niets aanraakt (en niet in een boek leest)
    if not os.getenv("KS_TEST") and (Sys.idleFor() < 8 or Sys.reading()) then
        UIManager:scheduleIn(5, Sys.autoRound)
        return
    end
    Sys.busy = "nieuws ophalen"
    Sys.refreshBar()
    require("ks_news").refresh(function(okN)
        Sys.busy = nil
        -- geen wifi in de buurt? Dan niet bij elke keer wakker worden opnieuw proberen, dat kost batterij
        if not okN and not require("ks_sleep").asleep then state.retryAt = os.time() + 1800 end
        Sys.afterFetch()
    end, true)
end

function Sys.autoRound()
    UIManager:unschedule(Sys.autoRound)
    local ok, err = pcall(autoRound)
    if not ok then
        Sys.busy = nil
        Log.fail("ronde", err)
    end
end

function Sys.onResume()
    local now = os.time()
    state.suspended = false
    state.lastTick, state.lastAction, state.lastInput = now, now, now
    Log.add("wakker")
    pcall(function() require("ks_light").applyPhase() end)
    if Sys.app and not Sys.reading() then Sys.app:render("ui") end
    UIManager:scheduleIn(3, Sys.autoRound)
end

-- Ook tikken in de lezer van KOReader tellen als bezig zijn.
local inputHook = { onInputEvent = function()
    state.lastInput = os.time()
    if Sys.reading() then state.lastAction = state.lastInput end
end }

function Sys.start(app)
    Sys.app = app
    pcall(function() UIManager.event_hook:registerWidget("InputEvent", inputHook) end)
    Sys.applyFont()
    prune()
    local now = os.time()
    state.lastTick, state.lastAction = now, now
    UI.status = Sys.statusText
    UIManager:unschedule(tick)
    UIManager:scheduleIn(61 - os.date("*t").sec, tick)
    if not os.getenv("KS_NO_AUTO") then UIManager:scheduleIn(3, Sys.autoRound) end
    pcall(function() require("ks_light").applyPhase() end)
end

--- Alles stil: klok, ophalen en wifi-script. Voor teruggaan naar de Kobo, herstarten en afsluiten.
function Sys.stop()
    UIManager:unschedule(tick)
    UIManager:unschedule(Sys.autoRound)
    pcall(function() require("ks_net").stop() end)
    Sys.account()
end

-- Instellingen ---------------------------------------------------------------

local DAYS = { "zo", "ma", "di", "wo", "do", "vr", "za" }

--- Klein staafdiagram van de laatste 7 dagen, vandaag rechts.
local function weekBlock()
    local Blitbuffer = require("ffi/blitbuffer")
    local LineWidget = require("ui/widget/linewidget")
    local VerticalSpan = require("ui/widget/verticalspan")
    local days, max, total = {}, 60, 0
    for i = 6, 0, -1 do
        local ts = os.time() - i * 86400
        local s = Sys.secondsOn(os.date("%Y-%m-%d", ts))
        max = math.max(max, s)
        total = total + s
        table.insert(days, { ts = ts, s = s })
    end
    local colW = math.floor(UI.INNER() / 7)
    local barH = UI.px(56)
    local row = UI.hgroup({}, "bottom")
    for _, d in ipairs(days) do
        local h = d.s >= 60 and math.max(UI.px(2), math.floor(barH * d.s / max)) or 0
        local col = UI.vgroup({
            UI.text(Sys.fmt(d.s), { size = 14, color = UI.INK2 }),
            UI.vspace(4),
            VerticalSpan:new{ width = barH - h },
            h > 0 and LineWidget:new{ dimen = Geom:new{ w = math.floor(colW * 0.5), h = h }, background = Blitbuffer.COLOR_GRAY_7 } or UI.vspace(0),
            UI.line(math.floor(colW * 0.8), UI.BLACK, UI.px(1)),
            UI.vspace(4),
            UI.text(DAYS[tonumber(os.date("%w", d.ts)) + 1], { size = 15 }),
        }, "center")
        table.insert(row, UI.center(col, colW, col:getSize().h))
    end
    return row, total
end

function Sys.settingsPage(app)
    local W = UI.INNER()
    local items = { UI.header("Instellingen", function() app:back() end) }
    local big = UI.scale > 1.1

    table.insert(items, UI.section("Lettergrootte"))
    local fl = {}
    for i, f in ipairs(Sys.FONTS) do fl[i] = f[2] end
    table.insert(items, UI.segmented(fl, Sys.fontIndex(), function(i)
        Store.set("set.font", i)
        Sys.applyFont()
        app:render("ui")
    end))
    table.insert(items, UI.vspace(big and 8 or 12))

    table.insert(items, UI.section("Automatisch slapen na"))
    local sl, cur = {}, 2
    for i, m in ipairs(Sys.SLEEP) do
        sl[i] = m .. " min"
        if m == Sys.sleepMinutes() then cur = i end
    end
    table.insert(items, UI.segmented(sl, cur, function(i)
        Store.set("set.sleep", Sys.SLEEP[i])
        app:refresh()
    end))
    table.insert(items, UI.vspace(big and 8 or 12))

    table.insert(items, UI.vspace(big and 4 or 8))

    UI.rowPad = big and 12 or 16
    local _, total = weekBlock()
    table.insert(items, UI.row("Scherm", "Schermtijd vandaag " .. Sys.fmt(Sys.secondsOn()) .. " · deze week " .. Sys.fmt(total) .. " · verversen", "›", function() app:go(Sys.screenPage) end, W, "clock"))
    local Sport = require("ks_sport")
    table.insert(items, UI.row("Telefoon-app", require("ks_sync").connected() and "Gekoppeld" or "Nog niet gekoppeld", "›", function() app:go(require("ks_sync").settings) end, W, "sync"))
    table.insert(items, UI.row("Sport", Sport.connected() and "Gekoppeld met intervals.icu" or "Nog niet gekoppeld", "›", function() app:go(Sys.sportPage) end, W, "run"))
    local Av = require("ks_avond")
    table.insert(items, UI.row("Avondstand", "Alleen lezen, dagtekst en dag afsluiten", Av.nightFrom() == 0 and "Uit" or ("Vanaf " .. Av.nightFrom() .. ":00"), function() Av.nextNight(); app:refresh() end, W, "moon"))
    table.insert(items, UI.row("Agenda van thuis", require("ks_agenda").connected() and "Gekoppeld met FamilyWall" or "Nog niet gekoppeld", "›", function() app.agMsg = nil; app:go(require("ks_agenda").settings) end, W, "home_outline"))
    table.insert(items, UI.row("Rooster", require("ks_rooster").connected() and "Gekoppeld met Zermelo" or "Nog niet gekoppeld", "›", function() app:go(require("ks_rooster").settings) end, W, "calendar"))
    table.insert(items, UI.row("Nieuws", "Rubrieken en automatisch ophalen", "›", function() app:go(require("ks_news").settings) end, W, "news"))
    do
        local l = require("ks_backup").last()
        table.insert(items, UI.row("Bijwerken en back-ups", "Versie " .. require("ks_update").localVersion() .. (l and (" · cloud " .. os.date("%d-%m", l.at)) or ""), "›", function() app:go(require("ks_main").updatePage) end, W, "download"))
    end
    table.insert(items, UI.row("Storingen", "Wat de app deed als hij vastliep", "›", function() app.logMsg = nil; app:go(Sys.logPage) end, W, "flag"))
    UI.rowPad = nil
    return UI.page(UI.vgroup(items))
end

--- Storingen: de laatste regels uit het logboek. Naar je telefoon via Notities, om door te sturen.
function Sys.logPage(app)
    local W = UI.INNER()
    local items = { UI.header("Storingen", function() app:back() end, "Wat de app deed, het laatste bovenaan") }
    local lines = Log.tail(22)
    local text = {}
    for _, l in ipairs(lines) do text[#text + 1] = #l > 150 and (l:sub(1, 147):gsub("[\128-\255]*$", "") .. "...") or l end
    table.insert(items, UI.text(#text > 0 and table.concat(text, "\n") or "Nog niets.", { size = 15, width = W, line_height = 0.5, height = math.floor(UI.H() * 0.62) }))
    table.insert(items, UI.vspace(14))
    table.insert(items, UI.text(app.logMsg or "Loopt hij vast? Zet dit bij Notities. Dan staat het ook in de app K en kun je het doorsturen.", { size = 17, color = UI.INK2, width = W }))
    return UI.page(UI.vgroup(items), UI.button("Naar Notities", function()
        require("ks_notes").add("Logboek Kobo " .. os.date("%d-%m %H:%M") .. "\n" .. Log.text(60), "Overig")
        app.logMsg = "Staat bij Notities, map Overig."
        app:refresh()
    end, { width = W, primary = true }))
end

function Sys.sportPage(app)
    local Sport = require("ks_sport")
    local W = UI.INNER()
    local items = { UI.header("Sport", function() app.forgetKey = nil; app:back() end, "Koppeling met intervals.icu") }
    if Sport.connected() then
        table.insert(items, UI.text("Gekoppeld. De sleutel staat alleen op deze Kobo.", { size = 19, width = W }))
        table.insert(items, UI.vspace(18))
        table.insert(items, UI.button(app.forgetKey and "Zeker? Tik nog een keer" or "Koppeling verwijderen", function()
            if not app.forgetKey then app.forgetKey = true; return app:refresh() end
            app.forgetKey = nil
            Store.set("sport.key", nil)
            Store.set("sport.cache", nil)
            Store.flush()
            app:refresh()
        end, { width = W }))
    else
        table.insert(items, UI.text("Nog niet gekoppeld.", { size = 19 }))
        table.insert(items, UI.vspace(18))
        table.insert(items, UI.button("Koppelen", function() app:go(Sport.page) end, { width = W, primary = true }))
    end
    return UI.page(UI.vgroup(items))
end

function Sys.screenPage(app)
    local chart, total = weekBlock()
    local items = {
        UI.header("Schermtijd", function() app:back() end, "Vandaag " .. Sys.fmt(Sys.secondsOn()) .. " · deze week " .. Sys.fmt(total)),
        UI.vspace(10),
        chart,
        UI.vspace(26),
        UI.text("Wat telt mee", { font = "serif", size = 22 }),
        UI.vspace(6),
        UI.text("De tijd dat deze app open is en het scherm aan staat. Na je laatste tik tellen nog hooguit vijf minuten mee, zodat lezen gewoon telt maar een vergeten scherm niet. Lezen in je Kobo-bibliotheek kan deze app niet zien.", { size = 18, width = UI.INNER() }),
        UI.vspace(26),
        UI.text("Volledig verversen", { font = "serif", size = 22 }),
        UI.vspace(6),
        UI.text("Een zwarte flits haalt vage restjes van eerdere schermen weg. Tik ook op het pijltje rechtsboven voor één keer.", { size = 18, width = UI.INNER() }),
        UI.vspace(10),
    }
    local fe = Store.get("set.fullevery2", 0)
    local feList, feCur = { 0, 4, 8, 15 }, 1
    for i, v in ipairs(feList) do if v == fe then feCur = i end end
    table.insert(items, UI.segmented({ "Nooit", "Na 4", "Na 8", "Na 15" }, feCur, function(i)
        Store.set("set.fullevery2", feList[i])
        app:refresh()
    end))
    return UI.page(UI.vgroup(items))
end

function Sys.backupPage(app)
    local items = { UI.header("Back-ups", function() app.restorePick = nil; app:back() end, "Elke dag als je de app opent wordt een kopie van je voortgang gemaakt: quiz, schaken, gewoontes en instellingen.") }
    local list = Store.backups()
    if #list == 0 then
        table.insert(items, UI.text("Er is nog geen back-up. Die wordt gemaakt de volgende keer dat je de app opent.", { size = 19, width = UI.INNER() }))
    end
    UI.rowPad = 26
    for _, d in ipairs(list) do
        local picked = app.restorePick == d
        table.insert(items, UI.row(d, picked and "Tik nog een keer om deze terug te zetten. De app herstart daarna." or nil, picked and "Zeker?" or "Terugzetten", function()
            if app.restorePick == d then
                Store.restore(d)
                app:restart()
            else
                app.restorePick = d
                app:refresh()
            end
        end))
    end
    UI.rowPad = nil
    table.insert(items, UI.vspace(16))
    table.insert(items, UI.text("Voor het terugzetten wordt je huidige voortgang apart bewaard als voor-herstel.lua.", { size = 15, color = UI.INK2, width = UI.INNER() }))
    return UI.page(UI.vgroup(items))
end

return Sys
