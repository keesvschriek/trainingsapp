-- Spelen tegen de computer: menu en speelscherm. De partij wordt bewaard.
-- Met de coach aan zegt de app na je zet wat er goed of fout aan was, en waarom.

local UIManager = require("ui/uimanager")
local AI = require("ks_ai")
local Board = require("ks_board")
local C = require("ks_chess")
local Coach = require("ks_coach")
local Json = require("ks_json")
local Store = require("ks_store")
local UI = require("ks_ui")

local M = {}

local START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

local function posKey(fen) return fen:match("^(%S+ %S+ %S+ %S+)") end

--- Einde van een partij zonder dat iemand mat staat? Geeft de tekst, of nil. Ook voor een partij met zijn tweeën.
function M.drawn(history, s)
    if C.status(s) == "stalemate" then return "Pat: remise." end
    if AI.insufficient(s) then return "Te weinig stukken om mat te geven: remise." end
    if s.half >= 100 then return "Vijftig zetten zonder slag of pionzet: remise." end
    local count, key = 0, posKey(C.toFEN(s))
    for _, f in ipairs(history) do if posKey(f) == key then count = count + 1 end end
    if count >= 3 then return "Drie keer dezelfde stelling: remise." end
end

function M.coachOn() return Store.get("play.coach", true) end

local function results() return Store.get("play.results", {}) end

local function addResult(level, outcome)
    local r = results()
    local cur = r[level] or { win = 0, draw = 0, loss = 0 }
    cur[outcome] = cur[outcome] + 1
    r[level] = cur
    Store.set("play.results", r)
end

function M.summary()
    local g = Store.get("play.game")
    if g and not g.over then return "Partij bezig op niveau " .. AI.level(g.level).name end
    local r, w, d, l = results(), 0, 0, 0
    for _, v in pairs(r) do w, d, l = w + v.win, d + v.draw, l + v.loss end
    if w + d + l == 0 then return "Vier niveaus, van beginner tot sterker" end
    return ("Gewonnen %d, remise %d, verloren %d"):format(w, d, l)
end

--- Einde van de partij? Geeft een tekst en de uitslag voor de speler terug.
local function ending(g, s)
    local st = C.status(s)
    local mine = g.color
    if st == "mate" then
        local loserIsMe = s.turn == mine
        return loserIsMe and "Schaakmat. De computer wint." or "Schaakmat. Jij wint.", loserIsMe and "loss" or "win"
    end
    local draw = M.drawn(g.history, s)
    if draw then return draw, "draw" end
    return nil
end

local function save(g) Store.set("play.game", g); Store.flush() end

local function newGame(level, color)
    local g = { level = level, color = color, history = { START }, over = false }
    save(g)
    return g
end

local thinking -- de partij waarin de computer nu nadenkt

--- Het speelscherm.
function M.game(app)
    local g = Store.get("play.game")
    if not g then return M.menu(app) end
    local S = app.playState or {}
    app.playState = S
    local s = C.fromFEN(g.history[#g.history])
    local lv = AI.level(g.level)
    local myTurn = s.turn == g.color and not g.over

    local function finishIfOver(state)
        local text, outcome = ending(g, state)
        if text then
            g.over = true
            g.result = text
            if not g.replay then addResult(g.level, outcome) end -- een overgespeelde stelling telt niet mee
        end
        save(g)
    end

    -- De computer rekent naast het scherm: op niveau Sterker duurt dat een paar tellen, en intussen
    -- kun je gewoon verder tikken of weggaan.
    -- prev en mine: de stand voor jouw zet en die zet zelf. De coach kijkt daar pas naar als de computer
    -- heeft gezet, zodat je niet op hem hoeft te wachten.
    local function coachLook(prev, mine)
        local at = #g.history
        require("ks_net").compute(function()
            local ok, fb = pcall(Coach.feedback, prev, mine, nil, nil, 1.5)
            return ok and fb and Json.encode(fb) or ""
        end, function(res)
            local ok, fb = pcall(Json.decode, res or "")
            if not ok or type(fb) ~= "table" or not fb.soort then return end
            if fb.soort == "fout" then M.remember(prev, fb) end
            if Store.get("play.game") ~= g or #g.history ~= at then return end -- je was al verder
            g.fb = { text = fb.text, soort = fb.soort }
            app:refresh()
        end, { name = "schaakcoach" })
    end
    local function computerMove(prev, mine)
        thinking = g
        app:refresh()
        local at = #g.history
        local cur = C.fromFEN(g.history[at])
        local seed = math.random(1, 2 ^ 30) -- anders maakt elke kopie dezelfde 'toevallige' keuzes
        require("ks_net").compute(function()
            math.randomseed(seed)
            local m = AI.choose(cur, g.level)
            return m and table.concat({ m.from, m.to, m.promo or "" }, ",") or ""
        end, function(res)
            thinking = nil
            if Store.get("play.game") ~= g or #g.history ~= at or g.over then return end
            local from, to, promo = (res or ""):match("^(%d+),(%d+),(%a*)$")
            local m = from and C.find(cur, tonumber(from), tonumber(to), promo ~= "" and promo or nil)
            if m then
                local n = C.make(cur, m)
                table.insert(g.history, C.toFEN(n))
                g.last = { from = m.from, to = m.to }
                finishIfOver(n)
            end
            app:refresh()
            if prev and not g.over and M.coachOn() then coachLook(prev, mine) end
        end, { name = "schaakcomputer", onFail = function() thinking = nil end })
    end

    local function onTap(sq)
        if not myTurn or (thinking == g) then return end
        local b = s.board
        if S.selected then
            local m = C.find(s, S.selected, sq)
            if m then
                local n = C.make(s, m)
                table.insert(g.history, C.toFEN(n))
                g.last = { from = m.from, to = m.to }
                g.fb = nil
                S.selected, S.dots, S.tip, S.tipMove = nil, nil, nil, nil
                finishIfOver(n)
                if not g.over then computerMove(s, m) else app:refresh() end
                return
            end
        end
        if b[sq] and C.color_of(b[sq]) == g.color then
            S.selected = sq
            S.dots = {}
            for _, mv in ipairs(C.legal(s, sq)) do S.dots[mv.to] = true end
        else
            S.selected, S.dots = nil, nil
        end
        app:refresh()
    end

    -- computer begint als jij zwart speelt (of ging net slapen terwijl hij nadacht)
    if not g.over and s.turn ~= g.color and thinking ~= g then
        thinking = g
        UIManager:scheduleIn(0.3, computerMove)
    end

    local coach = M.coachOn()
    local status
    if g.over then status = g.result
    elseif (thinking == g) or s.turn ~= g.color then status = "De computer denkt na..."
    elseif C.inCheck(s) then status = "Schaak! Jij bent aan zet."
    else status = "Jij bent aan zet." end

    local marks = {}
    if C.inCheck(s) then marks[C.kingSquare(s, s.turn)] = true end
    if S.tip and S.tipMove then marks[S.tipMove.from] = true; if S.tip == 2 then marks[S.tipMove.to] = true end end

    local header = UI.header("Tegen de computer", function() app.playState = nil; app:back() end,
        ("Niveau %s · jij speelt %s · zet %d"):format(lv.name, g.color == "w" and "wit" or "zwart", s.full) .. (g.replay and " · vanaf je misser" or ""))
    local statusW = UI.text(status, { size = 21, width = UI.INNER(), font = (g.over or C.inCheck(s)) and "bold" or "sans" })
    -- vaste hoogte voor de coach, anders verspringt het bord bij elke zet
    local noteH = UI.px(92)
    local note = S.wait and "Even kijken..." or (S.tip and S.tipMove and (S.tip == 1 and S.tipMove.first or S.tipMove.text)) or (coach and g.fb and g.fb.text) or ""
    local noteW = UI.box(UI.text(note, { size = 17, width = UI.INNER(), height = noteH, color = UI.BLACK, line_height = 0.28 }), UI.INNER(), noteH)
    local row = {}
    if not g.over then
        table.insert(row, { "Zet terug", function()
            -- terug naar de laatste keer dat jij aan zet was
            if #g.history <= 1 or (thinking == g) then return end
            repeat table.remove(g.history) until #g.history <= 1 or C.fromFEN(g.history[#g.history]).turn == g.color
            g.last, g.fb, S.selected, S.dots, S.tip, S.tipMove = nil, nil, nil, nil, nil, nil
            save(g)
            app:refresh()
        end, small = true, disabled = #g.history <= 2 })
        table.insert(row, { S.tip == 1 and "Toon de zet" or "Tip", function()
            if not myTurn or S.wait then return end
            if S.tip == 1 then S.tip = 2 return app:refresh() end
            if S.tipMove then S.tip = 1 return app:refresh() end
            local at = #g.history
            S.wait = true
            app:refresh()
            require("ks_net").compute(function() return Json.encode(Coach.tip(s, 1.5) or {}) end, function(res)
                S.wait = nil
                local ok, t = pcall(Json.decode, res or "")
                if ok and type(t) == "table" and t.from and #g.history == at and Store.get("play.game") == g then S.tipMove, S.tip = t, 1 end
                app:refresh()
            end, { name = "schaaktip", onFail = function() S.wait = nil end })
        end, small = true, disabled = not myTurn })
    elseif #g.history > 2 then
        table.insert(row, { "Nabespreken", function() require("ks_review").open(app, g, "play.game") end, small = true, primary = true })
    end
    table.insert(row, { "Nieuwe partij", function() app.playState = nil; app:replace(M.menu) end, small = true })
    local footer = UI.buttonRow(row)

    local used = header:getSize().h + statusW:getSize().h + noteH + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 16 + 6 + 30)
    local size = math.max(UI.px(200), math.min(UI.INNER(), UI.H() - used))
    local board = Board:new{
        size = size, state = s, flip = g.color == "b", onTap = onTap,
        selected = S.selected, dots = S.dots, last = g.last, marks = marks,
    }
    return UI.page(UI.vgroup({ header, UI.center(board, UI.INNER(), board:getSize().h), UI.vspace(16), statusW, UI.vspace(6), noteW }), footer)
end

-- Je eigen missers: stellingen waarin je een fout maakte, om later nog eens op te lossen ---------------------

--- Bewaart een misser met de betere zet. Hooguit dertig; de oudste valt eraf.
function M.remember(s, fb)
    local list = Store.get("play.misses", {})
    local fen = C.toFEN(s)
    for _, x in ipairs(list) do if posKey(x.fen) == posKey(fen) then return end end
    local m = C.find(s, fb.best.from, fb.best.to)
    if not m then return end
    table.insert(list, { fen = fen, best = C.uci(m):sub(1, 4), zet = Coach.moveText(s, m), why = fb.why or "", at = os.time() })
    while #list > 30 do table.remove(list, 1) end
    Store.set("play.misses", list)
end

function M.misses() return Store.get("play.misses", {}) end

--- Oefenen: hooguit tien tegelijk, als een gewone les. Wat je in één keer oplost, verdwijnt uit de lijst.
function M.practice(app)
    local steps = {}
    local list = M.misses()
    for i = #list, math.max(1, #list - 9), -1 do
        local x = list[i]
        steps[#steps + 1] = { kind = "move", fen = x.fen, goal = { x.best }, flip = x.fen:find(" b ", 1, true) ~= nil,
            text = "Uit je eigen partij. Hier ging het mis. Wat is de beste zet?",
            hint = "Kijk naar " .. Coach.JIJ.mine(C.fromFEN(x.fen).board[C.sq(x.best:sub(1, 2))]:lower()) .. " op " .. x.best:sub(1, 2) .. ".",
            ok = "Goed: " .. x.zet .. ". " .. x.why,
            onSolved = function(clean)
                if not clean then return end
                local now = M.misses()
                for k, y in ipairs(now) do if y.fen == x.fen then table.remove(now, k) break end end
                Store.set("play.misses", now)
            end }
    end
    app:go(require("ks_chessui").player(nil, { title = "Je eigen missers", steps = steps }))
end

--- Menu: niveau en kleur kiezen, of verder met de bewaarde partij.
function M.menu(app)
    local g = Store.get("play.game")
    local choice = app.playChoice or { level = Store.get("play.level", "makkelijk"), color = "w" }
    app.playChoice = choice
    local items = { UI.header("Tegen de computer", function() app:back() end, M.summary() .. ". Achter een niveau: gewonnen-remise-verloren.") }
    if g and not g.over then
        table.insert(items, UI.row("Verder met je partij", ("Niveau %s, zet %d"):format(AI.level(g.level).name, C.fromFEN(g.history[#g.history]).full), "›", function()
            app.playState = nil
            app:replace(M.game)
        end))
        table.insert(items, UI.vspace(16))
    end
    table.insert(items, UI.text("Niveau", { font = "serif", size = 24 }))
    UI.rowPad = 18
    local r = results()
    local desc = {
        beginner = "Doet vaak zomaar iets. Om de regels te oefenen.",
        makkelijk = "Kijkt één zet vooruit en laat soms iets liggen.",
        normaal = "Rekent slagwisselingen goed door.",
        sterker = "Denkt een paar seconden na per zet.",
        sterk = "Denkt een paar seconden na per zet.",
    }
    for _, lv in ipairs(AI.LEVELS) do
        local res = r[lv.key]
        local right = (res and (res.win .. "-" .. res.draw .. "-" .. res.loss .. "  ") or "") .. (choice.level == lv.key and "gekozen" or "")
        table.insert(items, UI.row(lv.name, desc[lv.key], right, function()
            choice.level = lv.key
            Store.set("play.level", lv.key)
            app:refresh()
        end))
    end
    UI.rowPad = nil
    table.insert(items, UI.vspace(14))
    table.insert(items, UI.text("Jij speelt met", { font = "serif", size = 24 }))
    table.insert(items, UI.vspace(10))
    table.insert(items, UI.buttonRow({
        { "Wit", function() choice.color = "w"; app:refresh() end, primary = choice.color == "w", small = true },
        { "Zwart", function() choice.color = "b"; app:refresh() end, primary = choice.color == "b", small = true },
    }))
    table.insert(items, UI.vspace(14))
    table.insert(items, UI.Tap:new{ label = "Coach", callback = function() Store.set("play.coach", not M.coachOn()); app:refresh() end, UI.hgroup({
        UI.checkbox(M.coachOn()), UI.hspace(16), UI.vgroup({
            UI.text("Coach", { size = 19, font = "medium" }),
            UI.text("Zegt na je zet wat er beter kon, en waarom", { size = 16, color = UI.INK2, width = UI.INNER() - UI.px(60) }) }) }) })
    local footer = UI.vgroup({
        UI.button("Start nieuwe partij", function()
            newGame(choice.level, choice.color)
            app.playState = nil
            app:replace(M.game)
        end, { width = UI.INNER(), primary = true }),
    })
    return UI.page(UI.vgroup(items), footer)
end

return M
