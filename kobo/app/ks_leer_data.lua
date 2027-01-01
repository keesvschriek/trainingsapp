-- Inhoud van de leerlijnen: Geschiedenis, je eigen stof en wat je hebt gelezen.
-- Bouwt op de vragenbank (data/quiz.json) en de jaartallen die er al zijn.

local D = {}

local function norm(s) return require("ks_norm").norm(s) end

local function short(a) return #a <= 24 and not a:find("[,;:]") and select(2, a:gsub("%S+", "")) <= 3 end

local function others(list, self, n)
    local out = {}
    for _, x in ipairs(list) do if x ~= self then out[#out + 1] = x end end
    return out
end

-- Vragenbank: feiten met hetzelfde antwoord samenvoegen ----------------------------------------------

local bank
--- Van welke kaart is deze quizvraag? (zelfde antwoord = zelfde kaart)
D.factOf = {}
function D.reset() bank = nil end
local function questions()
    if bank then return bank end
    local Q = require("ks_quiz")
    Q.load(require("ks_main").dir)
    bank = Q.visible()
    return bank
end

--- Stap uit vragen (filter), met samengevoegde feiten. skip(q) laat vragen weg.
local COMMON = { twee = true, drie = true, vier = true, links = true, rechts = true, ja = true, nee = true }
local function bankStep(name, filter, byAnswer)
    local facts = {}
    byAnswer = byAnswer or {}
    for _, q in ipairs(questions()) do
        if type(q.a) == "table" and type(q.a[1]) == "string" and filter(q) then
            local key = norm(q.a[1])
            local opts = { q.a[2], q.a[3], q.a[4] }
            local mergeable = #key >= 5 and not key:match("^%d") and not COMMON[key]
            local f = mergeable and byAnswer[key]
            if f then
                f.variants = f.variants or { { q = f.q, opts = f.opts } }
                table.insert(f.variants, { q = q.q, opts = opts })
                D.factOf[q.id] = f.id
            else
                f = { id = "b:" .. q.id, q = q.q, a = q.a[1], opts = opts, why = q.why, typeable = short(q.a[1]) }
                if mergeable then byAnswer[key] = f end
                D.factOf[q.id] = f.id
                facts[#facts + 1] = f
            end
        end
    end
    return { name = name, facts = facts }
end

local function cat(c) return function(q) return q.cat == c end end

-- Geschiedenis --------------------------------------------------------------------------------------

local ERAS = {
    { "Oudheid", -3000, 499 }, { "Middeleeuwen", 500, 1499 }, { "Vroegmoderne tijd", 1500, 1799 },
    { "19e eeuw", 1800, 1899 }, { "1900 tot 1945", 1900, 1945 }, { "1946 tot 2000", 1946, 1999 }, { "21e eeuw", 2000, 2100 },
}
local function yearText(y) return y < 0 and (-y .. " v.Chr.") or tostring(y) end

local function historyLine()
    local events = require("ks_history_data").events
    local steps = {}
    for _, era in ipairs(ERAS) do
        local inEra = {}
        for _, e in ipairs(events) do if e[1] >= era[2] and e[1] <= era[3] then inEra[#inEra + 1] = e end end
        table.sort(inEra, function(a, b) return a[1] < b[1] end)
        local names = {}
        for _, e in ipairs(inEra) do names[#names + 1] = e[2] end
        local facts = {}
        for _, e in ipairs(inEra) do
            local y = e[1]
            local span = math.max(4, math.floor((era[3] - era[2]) / 25))
            local opts = {}
            for k = 1, 6 do
                local d = ((k % 2 == 0) and 1 or -1) * (span * math.ceil(k / 2) + (k * 3) % 7)
                local o = y + d
                if o ~= 0 and o ~= y then opts[#opts + 1] = yearText(o) end
            end
            facts[#facts + 1] = { id = "ev:" .. e[2], q = "Wanneer: " .. e[2] .. "?", a = yearText(y), typeable = true, opts = opts, why = e[3],
                rq = "Wat gebeurde er in " .. yearText(y) .. "?", ra = e[2], ropts = others(names, e[2]) }
        end
        if #facts > 0 then steps[#steps + 1] = { name = era[1] .. " (" .. #facts .. " jaartallen)", facts = facts } end
    end
    local seen = {}
    steps[#steps + 1] = bankStep("Vragen: vaderlandse geschiedenis", cat("geschiedenis"), seen)
    steps[#steps + 1] = bankStep("Vragen: wereldgeschiedenis", cat("wereldgeschiedenis"), seen)
    steps[#steps + 1] = bankStep("Vragen: wereldleiders", cat("wereldleiders"), seen)
    return { key = "geschiedenis", name = "Geschiedenis", icon = "history", sub = "Jaartallen per tijdvak, daarna vragen", steps = steps }
end

-- Eigen stof (van je telefoon) en uit je leeswerk ---------------------------------------------------

local function yearOpts(a)
    local y = tonumber(a:match("%d+"))
    local bc = a:find("v%.Chr%.") ~= nil
    local out = {}
    if not y then return out end
    for _, d in ipairs({ -1, 1, -3, 4, -10, 12, -25, 30 }) do
        local o = y + d
        if o > 0 then out[#out + 1] = bc and (o .. " v.Chr.") or tostring(o) end
    end
    return out
end

local function ownLine()
    local decks = require("ks_store").get("leer.own", {})
    if #decks == 0 then return nil end
    local steps = {}
    for _, dk in ipairs(decks) do
        local answers = {}
        for _, f in ipairs(dk.facts or {}) do answers[#answers + 1] = f[2] end
        local facts = {}
        for i, f in ipairs(dk.facts or {}) do
            facts[#facts + 1] = { id = "own:" .. dk.id .. ":" .. i, q = f[1], a = f[2], typeable = short(f[2]), opts = others(answers, f[2]) }
        end
        steps[#steps + 1] = { name = dk.name, facts = facts, deck = dk.id }
    end
    return { key = "eigen", name = "Eigen stof", icon = "pencil", sub = "Wat je vanaf je telefoon stuurt als vraag :: antwoord", steps = steps, allOpen = true }
end

local function readLine()
    local read = require("ks_store").get("leer.read", {})
    local list = {}
    for id, r in pairs(read) do if type(r) == "table" and type(r.facts) == "table" and #r.facts > 0 then list[#list + 1] = { id = id, r = r } end end
    if #list == 0 then return nil end
    table.sort(list, function(a, b) return (a.r.at or 0) < (b.r.at or 0) end)
    local steps = {}
    for _, e in ipairs(list) do
        local facts = {}
        for i, f in ipairs(e.r.facts) do
            facts[#facts + 1] = { id = "read:" .. e.id .. ":" .. i, q = f[1], a = f[2], typeable = true, opts = yearOpts(f[2]), why = "Uit: " .. (e.r.title or "je leeswerk") }
        end
        steps[#steps + 1] = { name = e.r.title or "Stuk", facts = facts }
    end
    return { key = "gelezen", name = "Uit je leeswerk", icon = "book", sub = "Jaartallen uit stukken die je hebt uitgelezen", steps = steps, allOpen = true }
end

--- Wat je bij Op deze dag hebt bewaard.
local function savedLine()
    local facts = {}
    for _, c in ipairs(require("ks_otd").saved()) do
        facts[#facts + 1] = { id = "otd:" .. c.id, q = c.front, a = c.back, typeable = true, opts = yearOpts(c.back), why = c.why }
    end
    if #facts == 0 then return nil end
    return { key = "otd", name = "Op deze dag (bewaard)", icon = "star", sub = "Gebeurtenissen die je zelf hebt bewaard", steps = { { name = "Bewaard", facts = facts } }, allOpen = true }
end

--- Filosofie en denkvragen: een eigen bestand met uitleg per stuk en vragen daarbij.
local function bookLine(file, key, name, icon, sub)
    local steps = {}
    for _, ch in ipairs(require(file)) do
        local facts = {}
        for _, q in ipairs(ch.qs or {}) do
            facts[#facts + 1] = { id = key .. ":" .. q[1], sec = q[2], q = q[3], a = q[4], opts = q[5], why = q[6], typeable = short(q[4]), step = ch.key, line = key }
        end
        for _, q in ipairs(ch.open or {}) do
            facts[#facts + 1] = { id = key .. ":" .. q[1], q = q[2], a = q[3], open = true }
        end
        steps[#steps + 1] = { name = ch.name, sub = ch.sub, key = ch.key, facts = facts, secs = ch.secs and #ch.secs > 0 and ch.secs or nil }
    end
    return { key = key, name = name, icon = icon, sub = sub, steps = steps, allOpen = true, optional = true }
end

local IN_HISTORY = { geschiedenis = true, wereldgeschiedenis = true, wereldleiders = true }

--- Alle onderwerpen. Je eigen dingen eerst, dan de vragenbank.
function D.lines()
    D.factOf = {}
    local out = { historyLine(),
        bookLine("ks_filosofie_data", "filosofie", "Filosofie: het zelf", "brain", "Je examenstof. Eerst de uitleg per stuk, dan de vragen"),
        bookLine("ks_denk_data", "denken", "Denkvragen", "target", "Logica en denkfouten, met uitleg waarom je hersenen zich vergissen") }
    for _, l in ipairs({ ownLine() or false, readLine() or false, savedLine() or false }) do if l then out[#out + 1] = l end end
    local data = require("ks_quiz").load(require("ks_main").dir)
    for _, c in ipairs(data.cats or {}) do
        if not IN_HISTORY[c.key] then
            local st = bankStep("Vragen", cat(c.key))
            if #st.facts > 0 then out[#out + 1] = { key = "cat:" .. c.key, name = c.name, icon = "school", sub = c.group, steps = { st }, allOpen = true, bank = true } end
        end
    end
    return out
end

--- Invulkaarten uit een uitgelezen stuk: zinnen met één jaartal, het jaartal wordt het antwoord.
function D.clozeFromDoc(doc, max)
    max = max or 8
    local found, years = {}, {}
    for _, b in ipairs(doc.blocks or {}) do
        if b.k == "p" and type(b.t) == "string" then
            for sent in (b.t .. " "):gmatch("[^%.!?]+[%.!?]%s") do
                sent = sent:gsub("^%s+", ""):gsub("%s+$", "")
                if #sent >= 40 and #sent <= 230 then
                    local ys = {}
                    for y in sent:gmatch("%f[%d](%d%d%d%d?)%f[%D]") do ys[#ys + 1] = y end
                    local y = ys[1]
                    local n = tonumber(y or "")
                    local bc = y and sent:find(y .. " v%.Chr%.") ~= nil
                    -- vier cijfers (1000 tot 2030), of drie cijfers alleen met v.Chr. erachter
                    local isYear = n and ((#y == 4 and n >= 1000 and n <= 2030) or (#y == 3 and bc))
                    if #ys == 1 and isYear and not years[y] then
                        local q = sent:gsub("%f[%d]" .. y .. "%f[%D]", "____", 1)
                        if bc then q = q:gsub("____ v%.Chr%.", "____", 1) end
                        years[y] = true
                        found[#found + 1] = { q, bc and (y .. " v.Chr.") or y }
                    end
                end
            end
        end
    end
    -- verspreid over het stuk kiezen
    if #found <= max then return found end
    local out = {}
    for i = 1, max do out[i] = found[math.floor((i - 1) * #found / max) + 1] end
    return out
end

return D
