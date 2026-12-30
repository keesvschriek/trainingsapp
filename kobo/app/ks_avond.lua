-- Avond op de Kobo: dag afsluiten, verder lezen, kort leren.
-- Dag afsluiten: wat ging goed, wat moet morgen (wordt een opvolgpunt) en je energie.

local UI = require("ks_ui")
local Store = require("ks_store")

local A = {}

function A.isEvening()
    local h = tonumber(os.date("%H"))
    return h >= 20 or h < 4
end

-- Na middernacht hoort de avond nog bij gisteren
local function dayKey()
    local tm = os.time()
    if tonumber(os.date("%H", tm)) < 4 then tm = tm - 86400 end
    return os.date("%Y-%m-%d", tm)
end

function A.log() return Store.get("avond.log", {}) end
function A.entry() return A.log()[dayKey()] end

local function saveEntry(e)
    local l = A.log()
    l[dayKey()] = e
    -- hooguit 120 dagen bewaren
    local keys = {}
    for k in pairs(l) do table.insert(keys, k) end
    table.sort(keys)
    for i = 1, #keys - 120 do l[keys[i]] = nil end
    Store.set("avond.log", l)
end

function A.summary()
    local e = A.entry()
    if e and e.done then return "Afgesloten" .. (e.energy and (" · energie " .. e.energy) or "") end
    return "Drie korte vragen, dan klaar"
end

--- Laatst gelezen stuk onthouden, voor Verder lezen.
function A.setLastRead(v) Store.set("last.read", v) end
function A.lastRead() local v = Store.get("last.read"); return type(v) == "table" and v.kind ~= "frag" and v or nil end

function A.finished(id)
    local v = A.lastRead()
    if v and v.id == id then Store.set("last.read", nil) end
end

--- Wat nu te lezen: waar je gebleven was, anders iets nieuws. Geeft { label, title, sub, open }.
function A.suggest()
    local v = A.lastRead()
    if v and v.kind == "doc" and v.name then
        return { label = "Verder lezen", title = v.title or "Te lezen", sub = "Waar je gebleven was", open = function(app) require("ks_reading").open(app, { name = v.name, title = v.title }) end }
    end
    local H = require("ks_rhf")
    if v and v.kind == "rhf" then
        local it = H.bySlug(v.slug)
        if it then return { label = "Verder lezen", title = it.title, sub = "The Red Hand Files #" .. it.n, open = function(app) H.open(app, it) end } end
    end
    for _, it in ipairs(require("ks_reading").list()) do
        if it.new then
            return { label = "Nieuw om te lezen", title = it.title, sub = it.sub ~= "" and it.sub or "Te lezen", open = function(app) require("ks_reading").open(app, it) end }
        end
    end
    local it = H.nextUnread()
    if it then return { label = "Nieuw om te lezen", title = it.title, sub = "The Red Hand Files #" .. it.n, open = function(app) H.open(app, it) end } end
    return { label = "Lezen", title = "Iets om te lezen", sub = "Stukken, brieven en Op deze dag", open = function(app) app:go(require("ks_main").readFolder) end }
end

-- Avondstand: vanaf een ingesteld uur alleen lezen, dagtekst en dag afsluiten. 0 = uit.
A.NIGHT = { 20, 21, 22, 0 }
function A.nightFrom() return Store.get("set.night", 21) end
function A.isNight()
    local from, h = A.nightFrom(), tonumber(os.date("%H"))
    return from > 0 and (h >= from or h < 5)
end
function A.nextNight()
    for i, v in ipairs(A.NIGHT) do if v == A.nightFrom() then Store.set("set.night", A.NIGHT[i % #A.NIGHT + 1]); return end end
    Store.set("set.night", 21)
end

function A.page(app)
    local O = require("ks_opvolg")
    local W = UI.INNER()
    local e = A.entry() or {}
    app.avond = e
    local items = { UI.header("Dag afsluiten", function() app:back() end, require("ks_main").dateText()) }

    local function block(title, value, empty, onTap)
        table.insert(items, UI.vspace(14))
        table.insert(items, UI.section(title, W))
        table.insert(items, UI.Tap:new{ label = title, callback = onTap,
            UI.card(UI.text(value or empty, { size = 19, width = W - UI.px(40), color = value and UI.BLACK or UI.INK2 }), { pad = UI.px(16) }) })
    end

    block("Wat ging goed vandaag?", e.goed, "Tik om te typen", function()
        O.ask("Wat ging goed vandaag?", "Eén zin is genoeg", function(txt)
            if txt and txt ~= "" then e.goed = txt; saveEntry(e) end
            app:refresh()
        end)
    end)

    -- morgen in één blik: lessen, thuis, training en punten
    local after = tonumber(os.date("%H")) < 4 and 0 or 1
    local d = O.addDays(O.today(), after)
    local ok, lines = pcall(function() return require("ks_week").lines(d) end)
    if ok and #lines > 0 then
        table.insert(items, UI.vspace(14))
        table.insert(items, UI.section("Morgen", W))
        table.insert(items, UI.Tap:new{ label = "Morgen", callback = function() app.weekDay = d; app.weekMsg = nil; app:go(require("ks_week").day) end,
            UI.text(table.concat(lines, "\n"), { size = 18, width = W }) })
    end

    local morgen = e.morgen or {}
    block("Wat moet morgen?", #morgen > 0 and ("• " .. table.concat(morgen, "\n• ")) or nil, "Tik om een punt te typen. Het komt bij Opvolgen, ook op je telefoon.", function()
        local tomorrow = O.addDays(O.today(), 1)
        O.ask("Wat moet morgen?", "Bijv. kopieën ophalen voor 3H", function(txt)
            local title, due = O.parseLine(txt, O.today(), tomorrow)
            if title ~= "" then
                O.add(title, due)
                table.insert(morgen, title)
                e.morgen = morgen
                saveEntry(e)
            end
            app:refresh()
        end, { ok = "Toevoegen" })
    end)

    table.insert(items, UI.vspace(14))
    table.insert(items, UI.section("Energie vandaag", W))
    table.insert(items, UI.segmented({ "1", "2", "3", "4", "5" }, e.energy or 0, function(i) e.energy = i; saveEntry(e); app:refresh() end))
    table.insert(items, UI.vspace(6))
    table.insert(items, UI.text("1 is op, 5 is vol energie.", { size = 15, color = UI.INK2 }))

    -- laatste 7 avonden, als je wilt terugkijken
    local l, row = A.log(), {}
    for i = 6, 0, -1 do
        local d = os.date("%Y-%m-%d", os.time() - i * 86400)
        local x = l[d]
        table.insert(row, UI.vgroup({
            UI.text(({ "zo", "ma", "di", "wo", "do", "vr", "za" })[tonumber(os.date("%w", os.time() - i * 86400)) + 1], { size = 14, color = UI.INK2 }),
            UI.text(x and x.energy and tostring(x.energy) or "·", { size = 19, font = "medium" }),
        }, "center"))
        table.insert(row, UI.hspace(22))
    end
    table.insert(items, UI.vspace(18))
    table.insert(items, UI.section("Energie, laatste 7 dagen", W))
    table.insert(items, UI.hgroup(row))

    return UI.page(UI.vgroup(items), UI.button(e.done and "Afgesloten" or "Dag afsluiten", function()
        e.done = true
        saveEntry(e)
        app:home()
    end, { width = W, primary = not e.done }))
end

return A
