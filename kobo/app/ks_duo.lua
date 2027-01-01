-- Schaken met zijn tweeën op één Kobo. Alle regels, het bord draait mee, en na afloop kun je nabespreken.

local Board = require("ks_board")
local C = require("ks_chess")
local Play = require("ks_play")
local Store = require("ks_store")
local UI = require("ks_ui")

local M = {}

M.KEY = "duo.game"
-- Voorgift: de sterkste speler begint met een stuk minder, zo blijft het spannend.
M.GIFT = {
    { key = "geen", name = "Gelijk", drop = nil },
    { key = "paard", name = "Paard", drop = "b" },
    { key = "toren", name = "Toren", drop = "a" },
    { key = "dame", name = "Dame", drop = "d" },
}

local NAME = { w = "Wit", b = "Zwart" }
local VAL = { p = 1, n = 3, b = 3, r = 5, q = 9, k = 0 }

--- De beginstand, met eventueel een stuk minder voor een van beide.
function M.start(gift, who)
    local s = C.fromFEN("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
    for _, g in ipairs(M.GIFT) do
        if g.key == gift and g.drop then
            s.board[C.sq(g.drop .. (who == "b" and "8" or "1"))] = nil
            -- zonder die toren kan er aan die kant niet gerokeerd worden
            if g.drop == "a" then s.castle = who == "b" and "KQk" or "Kkq" end
        end
    end
    return C.toFEN(s)
end

local function score() return Store.get("duo.score", { w = 0, b = 0, d = 0 }) end

function M.summary()
    local g = Store.get(M.KEY)
    if g and not g.over then return "Partij bezig, zet " .. C.fromFEN(g.history[#g.history]).full end
    return "Samen op één Kobo, het bord draait mee"
end

local function save(g) Store.set(M.KEY, g); Store.flush() end

--- Geslagen stukken: per kleur welke er van het bord zijn, en wie er materiaal voor staat.
function M.taken(history)
    local function count(fen)
        local t = {}
        for ch in fen:match("^(%S+)"):gmatch("%a") do t[ch] = (t[ch] or 0) + 1 end
        return t
    end
    local a, b = count(history[1]), count(history[#history])
    local lost, diff = { w = {}, b = {} }, 0
    for _, k in ipairs({ "q", "r", "b", "n", "p" }) do
        for _, side in ipairs({ "w", "b" }) do
            local ch = side == "w" and k:upper() or k
            local gone = (a[ch] or 0) - (b[ch] or 0)
            for _ = 1, gone do table.insert(lost[side], C.GLYPH[ch]) end
            diff = diff + (side == "w" and 1 or -1) * (b[ch] or 0) * VAL[k]
        end
    end
    return lost, diff
end

--- De laatste zetten in korte notatie, bijvoorbeeld "12. Pf3 Lg4 13. h3".
local function notation(g, n)
    local out = {}
    for i = math.max(1, #g.history - n), #g.history - 1 do
        local s = C.fromFEN(g.history[i])
        g.san = g.san or {}
        if not g.san[i] then
            local m = C.between(s, g.history[i + 1])
            g.san[i] = m and C.san(s, m) or "?"
        end
        if s.turn == "w" then out[#out + 1] = s.full .. ". " .. g.san[i]
        elseif #out == 0 then out[#out + 1] = s.full .. "... " .. g.san[i]
        else out[#out + 1] = g.san[i] end
    end
    return table.concat(out, "  ")
end

function M.game(app)
    local g = Store.get(M.KEY)
    if not g then return M.menu(app) end
    local W = UI.INNER()
    local S = app.duoState or {}
    app.duoState = S
    local s = C.fromFEN(g.history[#g.history])
    local turnable = Store.get("duo.flip", true)

    local function finish(text, winner)
        g.over, g.result = true, text
        if not g.replay then
            local sc = score()
            sc[winner or "d"] = sc[winner or "d"] + 1
            Store.set("duo.score", sc)
        end
    end
    local function play(m)
        local n = C.make(s, m)
        table.insert(g.history, C.toFEN(n))
        g.last = { from = m.from, to = m.to }
        S.selected, S.dots, S.promo = nil, nil, nil
        if C.status(n) == "mate" then finish("Schaakmat. " .. NAME[s.turn] .. " wint.", s.turn)
        else
            local draw = Play.drawn(g.history, n)
            if draw then finish(draw) end
        end
        save(g)
        app:refresh()
    end
    local function onTap(sq)
        if g.over then return end
        S.promo = nil
        if S.selected then
            local m = C.find(s, S.selected, sq)
            if m and m.promo then S.promo = { from = S.selected, to = sq } return app:refresh() end
            if m then return play(m) end
        end
        local p = s.board[sq]
        if p and C.color_of(p) == s.turn then
            S.selected, S.dots = sq, {}
            for _, mv in ipairs(C.legal(s, sq)) do S.dots[mv.to] = true end
        else
            S.selected, S.dots = nil, nil
        end
        app:refresh()
    end

    local check = C.inCheck(s)
    local status
    if g.over then status = g.result
    elseif S.promo then status = "Wat wordt de pion?"
    else status = (check and "Schaak! " or "") .. NAME[s.turn] .. " is aan zet." end

    local lost, diff = M.taken(g.history)
    local ahead = diff ~= 0 and (NAME[diff > 0 and "w" or "b"] .. " staat " .. math.abs(diff) .. (math.abs(diff) == 1 and " punt voor" or " punten voor")) or "Materiaal is gelijk"
    local function takenRow(side) -- stukken die deze kleur kwijt is
        if #lost[side] == 0 then return nil end
        return UI.text(table.concat(lost[side], " "), { font = "FreeSerif.ttf", size = 24 })
    end
    local header = UI.header("1 tegen 1", function() app.duoState = nil; app:back() end, ahead .. " · zet " .. s.full)
    local rowH = UI.px(34)
    local noteH = UI.px(50)
    local pieces = UI.hgroup({ UI.text((#lost.w + #lost.b > 0) and "Geslagen " or "Nog niets geslagen", { size = 15, color = UI.INK2 }), takenRow("w") or UI.hspace(1), UI.hspace(18), takenRow("b") or UI.hspace(1) })
    local statusW = UI.text(status, { size = 22, width = W, font = (g.over or check) and "bold" or "medium" })
    local notesW = UI.box(UI.text(notation(g, 6), { size = 16, color = UI.INK2, width = W, height = noteH }), W, noteH)

    local footer
    if S.promo then
        local list = {}
        for _, k in ipairs({ "q", "r", "b", "n" }) do
            local kind = k
            local nm = C.NAMES[k]
            list[#list + 1] = { nm:sub(1, 1):upper() .. nm:sub(2), function() play(C.find(s, S.promo.from, S.promo.to, kind)) end, small = true, primary = k == "q" }
        end
        footer = UI.buttonRow(list)
    elseif g.over then
        footer = UI.buttonRow({
            { "Nabespreken", function() require("ks_review").open(app, g, M.KEY) end, primary = true, small = true, disabled = #g.history <= 2 },
            { "Nieuwe partij", function() app.duoState = nil; app:replace(M.menu) end, small = true },
        })
    else
        footer = UI.buttonRow({
            { "Zet terug", function()
                if #g.history <= 1 then return end
                table.remove(g.history)
                if g.san then g.san[#g.history] = nil end
                g.last, S.selected, S.dots, S.promo = nil, nil, nil, nil
                save(g)
                app:refresh()
            end, small = true, disabled = #g.history <= 1 },
            { turnable and "Bord draait" or "Bord staat vast", function() Store.set("duo.flip", not turnable); app:refresh() end, small = true },
            { "Nieuwe partij", function() app.duoState = nil; app:replace(M.menu) end, small = true },
        })
    end
    local marks = {}
    if check then marks[C.kingSquare(s, s.turn)] = true end
    local used = header:getSize().h + rowH + statusW:getSize().h + noteH + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 14 + 12 + 6 + 20)
    local size = math.max(UI.px(200), math.min(W, UI.H() - used))
    local board = Board:new{ size = size, state = s, flip = turnable and s.turn == "b" and not g.over, onTap = onTap,
        selected = S.selected, dots = S.dots, last = g.last, marks = marks }
    return UI.page(UI.vgroup({ header, UI.center(board, W, board:getSize().h), UI.vspace(12), UI.box(pieces, W, rowH), statusW, UI.vspace(6), notesW }), footer)
end

function M.menu(app)
    local W = UI.INNER()
    local g = Store.get(M.KEY)
    local ch = app.duoChoice or { gift = "geen", who = "w" }
    app.duoChoice = ch
    local sc = score()
    local items = { UI.header("1 tegen 1", function() app:back() end, ("Gewonnen: wit %d, zwart %d, remise %d"):format(sc.w, sc.b, sc.d)) }
    if g and not g.over then
        table.insert(items, UI.row("Verder met jullie partij", "Zet " .. C.fromFEN(g.history[#g.history]).full, "›", function() app.duoState = nil; app:replace(M.game) end))
        table.insert(items, UI.vspace(16))
    end
    table.insert(items, UI.text("Zo werkt het", { font = "serif", size = 24 }))
    table.insert(items, UI.vspace(8))
    table.insert(items, UI.text("Leg de Kobo tussen jullie in of geef hem door. Tik op een stuk en dan op een veld met een stip. Het bord draait na elke zet naar wie aan de beurt is; dat kun je tijdens het spel uitzetten. Na afloop loopt de coach jullie partij na en laat zien waar het omsloeg.", { size = 18, width = W, line_height = 0.35 }))
    table.insert(items, UI.vspace(22))
    table.insert(items, UI.text("Voorgift", { font = "serif", size = 24 }))
    table.insert(items, UI.vspace(4))
    table.insert(items, UI.text("Is een van jullie veel sterker? Dan begint die met een stuk minder.", { size = 16, color = UI.INK2, width = W }))
    table.insert(items, UI.vspace(10))
    local names, cur = {}, 1
    for i, x in ipairs(M.GIFT) do names[i] = x.name; if x.key == ch.gift then cur = i end end
    table.insert(items, UI.segmented(names, cur, function(i) ch.gift = M.GIFT[i].key; app:refresh() end))
    if ch.gift ~= "geen" then
        table.insert(items, UI.vspace(12))
        table.insert(items, UI.segmented({ "Wit geeft voor", "Zwart geeft voor" }, ch.who == "w" and 1 or 2, function(i) ch.who = i == 1 and "w" or "b"; app:refresh() end))
    end
    return UI.page(UI.vgroup(items), UI.button("Start nieuwe partij", function()
        save({ history = { M.start(ch.gift, ch.who) }, over = false })
        app.duoState = nil
        app:replace(M.game)
    end, { width = W, primary = true }))
end

return M
