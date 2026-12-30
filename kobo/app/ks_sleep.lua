-- Slaapscherm: als de Kobo in slaap valt terwijl de app open is, komt er een rustig scherm
-- met de dagtekst, je training en je gewoontes. E-ink kost geen stroom om stil te staan.

local Device = require("device")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local UIManager = require("ui/uimanager")
local UI = require("ks_ui")
local Store = require("ks_store")

local S = {}

function S.on() return Store.get("sleep.on", true) end

local Screen = InputContainer:extend{}

local function build()
    local W = UI.INNER()
    local D = require("ks_dagtekst")
    local t = D.today()
    local evening = tonumber(os.date("%H")) >= 16
    local items = {
        UI.text(require("ks_main").dateText(), { size = 22, color = UI.INK2, font = "medium" }),
        UI.vspace(4),
        UI.text(os.date("%H:%M"), { font = "displaybold", size = 72 }),
        UI.vspace(24),
        UI.icon("quote", 40),
        UI.vspace(10),
        UI.text(t.tekst, { font = "serif", size = 24, width = W, line_height = 0.4, height = math.floor(UI.H() * 0.33) }),
        UI.vspace(14),
        UI.text(t.wie .. " · " .. t.werk, { size = 18, color = UI.INK2, width = W }),
        UI.vspace(20),
        UI.line(W, UI.BLACK, UI.px(2)),
        UI.vspace(16),
        UI.text(evening and "Terugblik" or "Vraag voor vandaag", { font = "bold", size = 18 }),
        UI.vspace(6),
        UI.text(evening and t.avond or t.ochtend, { font = "serif", size = 21, width = W, line_height = 0.4, height = UI.px(90) }),
    }
    -- onderaan: training en gewoontes
    local foot = {}
    local okS, name, sub = pcall(function()
        local Sport = require("ks_sport")
        if not Sport.connected() or not Sport.cache() then return nil end
        local d = os.date("%Y-%m-%d", os.time() + (evening and 86400 or 0))
        local list = Sport.eventsOn(d)
        if #list == 0 then return (evening and "Morgen: rustdag" or "Vandaag: rustdag"), nil end
        return (evening and "Morgen: " or "Vandaag: ") .. list[1].name, Sport.fmtDur(list[1].dur)
    end)
    if okS and name then
        table.insert(foot, UI.hgroup({ UI.icon("run", 24), UI.hspace(10), UI.text(name .. (sub and (" · " .. sub) or ""), { size = 20, width = W - UI.px(40), height = UI.px(30) }) }))
        table.insert(foot, UI.vspace(10))
    end
    local okH, done, total = pcall(function() return require("ks_habits").summary() end)
    if okH and total and total > 0 then
        table.insert(foot, UI.hgroup({ UI.icon("list_checks", 24), UI.hspace(10), UI.text(("Gewoontes vandaag: %d van %d"):format(done, total), { size = 20 }) }))
    end
    local body = UI.vgroup(items)
    local footer = UI.vgroup(foot)
    local H, M = UI.H(), UI.MARGIN()
    return OverlapGroup:new{
        dimen = Geom:new{ w = UI.W(), h = H },
        FrameContainer:new{ bordersize = 0, background = UI.WHITE, padding = M, padding_top = UI.px(50), margin = 0, width = UI.W(), height = H, body },
        FrameContainer:new{ bordersize = 0, padding = 0, margin = 0, overlap_offset = { M, H - footer:getSize().h - UI.px(60) }, footer },
    }
end

--- Leeg vel met alleen een titel (uitgeschakeld, of als het slaapscherm zelf niet lukt).
local function plain(title, sub)
    local M = UI.MARGIN()
    return FrameContainer:new{ bordersize = 0, background = UI.WHITE, padding = M, padding_top = UI.px(120), margin = 0, width = UI.W(), height = UI.H(),
        UI.vgroup({ UI.text(title, { font = "display", size = 36 }), UI.vspace(10), UI.text(sub or "", { size = 19, color = UI.INK2, width = UI.INNER() }) }) }
end

function Screen:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = UI.W(), h = UI.H() }
    if self.kind == "poweroff" then self[1] = plain("Uitgeschakeld", "Druk op de aan-knop om de Kobo te starten.")
    elseif self.kind == "reboot" then self[1] = plain("Opnieuw starten", "Even geduld.")
    else
        local ok, w = pcall(build)
        self[1] = ok and w or plain("Kees Personal", "De Kobo slaapt.")
    end
end

-- Zelf slapen en wakker worden --------------------------------------------------------------
-- Het slaapscherm van KOReader werkt alleen als er een boek of het bestandsbeheer open is. In deze app is
-- dat niet zo. KOReader onthield dan niet dat hij sliep, en deed bij het wakker worden niets: aanraken bleef
-- geblokkeerd en de aan-knop stuurde hem alleen opnieuw in slaap (in oudere versies crashte hij).
-- Daarom regelt de app dit deel zelf, met precies dezelfde afspraken als KOReader.

--- Slaapt de Kobo nu (of gaat hij net slapen)? Dan tekent de app niets.
S.asleep = false

local function open(event)
    if S.widget and event then -- uitzetten terwijl hij al sliep: ander scherm
        UIManager:close(S.widget)
        S.widget = nil
    end
    if S.widget then return end
    S.asleep = true
    if not event and not S.on() then return end -- slaapscherm uit: het laatste scherm blijft staan
    -- liggend in een boek? Het slaapscherm staat altijd rechtop.
    local Screen_ = Device.screen
    local okR, rot = pcall(function() return Screen_:getRotationMode() end)
    if okR and type(rot) == "number" and rot % 2 == 1 then
        S.rotation = rot
        pcall(function() Screen_:setRotationMode(Screen_.DEVICE_ROTATED_UPRIGHT or 0) end)
    end
    S.widget = Screen:new{ kind = event, modal = true, covers_fullscreen = true }
    UIManager:show(S.widget, "full")
end

local function close()
    S.asleep = false
    if S.rotation then
        pcall(function() Device.screen:setRotationMode(S.rotation) end)
        S.rotation = nil
    end
    if S.widget then
        UIManager:close(S.widget, "full")
        S.widget = nil
    end
end

function S.install()
    local SS = require("ui/screensaver")
    if SS.ks_own then return end
    SS.ks_own = true
    SS.setup = function(self, event) self.ks_event = event end
    SS.show = function(self)
        -- eerst alles wat nog loopt stoppen: slapen met wifi aan kan de Kobo laten hangen
        S.asleep = true
        pcall(function() require("ks_net").pause("Gestopt omdat de Kobo ging slapen.") end)
        Device.screen_saver_mode = true
        Device.screen_saver_lock = false
        local ok, err = pcall(open, self.ks_event)
        if not ok then require("ks_log").fail("slaapscherm", err) end
    end
    SS.close = function()
        local ok, err = pcall(close)
        if not ok then require("ks_log").fail("wakker worden", err) end
        pcall(function() require("ks_net").resume() end)
        Device.screen_saver_mode = false
        Device.screen_saver_lock = false
        return true
    end
end

return S
