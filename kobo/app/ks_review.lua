-- Nabespreken: loopt een gespeelde partij na en laat de belangrijkste momenten zien.
-- Per moment: wat je speelde, wat er misging, wat beter was en waarom. En je kunt het vanaf daar overdoen.

local AI = require("ks_ai")
local Board = require("ks_board")
local C = require("ks_chess")
local Coach = require("ks_coach")
local Json = require("ks_json")
local Store = require("ks_store")
local UI = require("ks_ui")

local R = {}

R.MAX = 6      -- zoveel momenten laten we hooguit zien
R.CHUNK = 4    -- zetten per keer rekenen, dan even melden hoe ver we zijn

--- Zet voor zet nakijken, naast het scherm. Het resultaat blijft bij de partij bewaard.
local function analyse(app, g, key)
    local run = { at = 1, total = #g.history - 1, found = {} }
    app.rvRun = run
    local function save() if Store.get(key) == g then Store.set(key, g); Store.flush() end end
    local function step()
        if app.rvRun ~= run then return end
        if run.at > run.total then
            table.sort(run.found, function(a, b) return a.loss > b.loss end)
            while #run.found > R.MAX do table.remove(run.found) end
            table.sort(run.found, function(a, b) return a.at < b.at end)
            g.review = { n = #g.history, list = run.found }
            save()
            app.rvRun = nil
            return app:refresh()
        end
        local from, to = run.at, math.min(run.total, run.at + R.CHUNK - 1)
        require("ks_net").compute(function()
            local out = {}
            for i = from, to do
                local s = C.fromFEN(g.history[i])
                if not g.color or s.turn == g.color then
                    local m = C.between(s, g.history[i + 1])
                    local ok, fb = pcall(function()
                        return m and Coach.feedback(s, m, g.color and Coach.JIJ or Coach.NEUTRAAL, g.color and Coach.ANDER or Coach.NEUTRAAL, 1)
                    end)
                    if ok and fb and (fb.soort == "fout" or fb.soort == "matig") and fb.text then
                        out[#out + 1] = { at = i, loss = fb.loss, text = fb.text, best = fb.best, move = fb.move, san = C.san(s, m) }
                    end
                end
            end
            return Json.encode({ list = out })
        end, function(res)
            local ok, t = pcall(Json.decode, res or "")
            for _, x in ipairs(ok and type(t) == "table" and t.list or {}) do run.found[#run.found + 1] = x end
            run.at = to + 1
            app:refresh()
            step()
        end, { name = "nabespreken", onFail = function() app.rvRun = nil end })
    end
    step()
end

--- g = de partij ({ history, color = jouw kleur of nil bij twee spelers }), key = waar hij bewaard wordt.
function R.open(app, g, key)
    app.rv = { g = g, key = key, i = 1 }
    app:go(R.page)
    if not (g.review and g.review.n == #g.history) then analyse(app, g, key) end
end

function R.page(app)
    local W = UI.INNER()
    local v = app.rv
    local g = v.g
    local function leave() app.rvRun = nil; app:back() end
    if not (g.review and g.review.n == #g.history) then
        local run = app.rvRun
        return UI.page(UI.vgroup({
            UI.header("Nabespreken", leave, "De coach loopt je partij na"),
            UI.vspace(10),
            UI.text(run and ("Zet %d van %d..."):format(math.min(run.total, run.at), run.total) or "Het nakijken is gestopt.", { size = 24, font = "medium", width = W }),
            UI.vspace(8),
            UI.text("Dat duurt ongeveer een seconde per zet. Je krijgt alleen de momenten waar je echt iets van leert.", { size = 18, color = UI.INK2, width = W }),
        }), not run and UI.button("Opnieuw proberen", function() analyse(app, g, v.key); app:refresh() end, { width = W, primary = true }) or nil)
    end
    local list = g.review.list
    if #list == 0 then
        return UI.page(UI.vgroup({
            UI.header("Nabespreken", leave),
            UI.text("Geen grote fouten gevonden.", { size = 24, font = "medium", width = W }),
            UI.vspace(8),
            UI.text(g.color and "Netjes gespeeld. Probeer eens een niveau hoger." or "Netjes gespeeld, allebei.", { size = 18, color = UI.INK2, width = W }),
        }), UI.button("Terug", leave, { width = W, primary = true }))
    end
    local x = list[v.i]
    local s = C.fromFEN(g.history[x.at])
    local who = g.color and "Je" or (s.turn == "w" and "Wit" or "Zwart")
    local header = UI.header("Nabespreken", leave, ("Moment %d van %d · zet %d"):format(v.i, #list, s.full))
    local noteH = UI.px(170)
    local note = UI.box(UI.vgroup({
        UI.text(who .. " speelde " .. x.san .. " (dunne rand). Beter: dikke rand.", { size = 16, color = UI.INK2, width = W }),
        UI.vspace(6),
        UI.text(x.text, { font = "serif", size = 20, width = W, height = UI.px(130), line_height = 0.35 }),
    }), W, noteH)
    local function to(i) v.i = i; app:render("page") end
    local footer = UI.buttonRow({
        { "Vorige", function() to(v.i - 1) end, small = true, disabled = v.i <= 1 },
        { "Doe over vanaf hier", function()
            -- verder spelen vanaf deze stelling; de rest van de partij vervalt
            local h = {}
            for i = 1, x.at do h[i] = g.history[i] end
            local n = {}
            for k, val in pairs(g) do n[k] = val end
            n.history, n.over, n.result, n.review, n.fb, n.last, n.replay = h, false, nil, nil, nil, nil, true
            Store.set(v.key, n)
            Store.flush()
            app.rvRun, app.playState, app.duoState = nil, nil, nil
            app:back()
        end, small = true, primary = true },
        { "Volgende", function() to(v.i + 1) end, small = true, disabled = v.i >= #list },
    })
    local used = header:getSize().h + noteH + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 14 + 14 + 10)
    local size = math.max(UI.px(200), math.min(W, UI.H() - used))
    local board = Board:new{ size = size, state = s, flip = (g.color or s.turn) == "b",
        last = x.move, marks = { [x.best.from] = true, [x.best.to] = true }, onTap = function() end }
    return UI.page(UI.vgroup({ header, UI.center(board, W, board:getSize().h), UI.vspace(14), note }), footer)
end

return R
