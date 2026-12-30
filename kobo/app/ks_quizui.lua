-- Snelle quiz: vraag en uitslag. Starten gaat vanuit Leren.

local Q = require("ks_quiz")
local UI = require("ks_ui")

local M = {}

local function dir() return require("ks_main").dir end

--- Speler voor een reeks vragen. key = recordnaam.
function M.run(title, key, makeQuestions)
    local S = { i = 1, right = 0, answer = nil, list = nil, hidden = false }
    return function(app)
        if not S.list then
            S.list = makeQuestions()
            S.orders = {}
        end
        local list = S.list
        if #list == 0 then
            return UI.page(UI.vgroup({ UI.header(title, function() app:back() end), UI.text("Geen vragen gevonden.", { size = 20 }) }))
        end
        if S.done then
            local isRecord, prev = S.isRecord, S.prev
            local line = isRecord and ("Nieuw record. Vorige: " .. prev .. ".") or (prev and ("Record: " .. math.max(prev, S.right) .. ".") or "Eerste keer: dit is je record.")
            return UI.page(UI.vgroup({
                UI.header(title, function() app:back() end),
                UI.text(S.right .. " van " .. #list, { font = "serif", size = 56 }),
                UI.vspace(8),
                UI.text("goed", { size = 20, color = UI.INK2 }),
                UI.vspace(24),
                UI.text(line, { size = 20, width = UI.INNER() }),
                UI.vspace(10),
                UI.text(S.right < #list and "Wat fout ging, komt morgen terug bij Leren." or "", { size = 17, color = UI.INK2, width = UI.INNER() }),
            }), UI.buttonRow({
                { "Nog een keer", function() S.i, S.right, S.answer, S.list, S.done = 1, 0, nil, nil, nil; app:render("page") end, primary = true },
                { "Terug", function() app:back() end },
            }))
        end

        local q = list[S.i]
        if not S.orders[S.i] then S.orders[S.i] = Q.shuffle({ 1, 2, 3, 4 }) end
        local order = S.orders[S.i]

        local items = {}
        local extra = ("Vraag %d van %d · %s%s"):format(S.i, #list, Q.catName(q.cat), (q.asOf and q.asOf ~= "") and (" · stand " .. q.asOf) or "")
        table.insert(items, UI.header(title, function() app:back() end, extra))
        table.insert(items, UI.vspace(10))
        table.insert(items, UI.text(q.q, { font = "serif", size = 27, width = UI.INNER(), line_height = 0.35 }))
        table.insert(items, UI.vspace(28))
        for pos, k in ipairs(order) do
            local label = q.a[k]
            local primary = false
            if S.answer then
                if k == 1 then label = "✓ " .. label; primary = true
                elseif pos == S.answer then label = "✗ " .. label end
            end
            table.insert(items, UI.button(label, function()
                if S.answer then return end
                S.answer = pos
                local ok = k == 1
                if ok then S.right = S.right + 1 end
                Q.answered(q, ok)
                app:refresh()
            end, { width = UI.INNER(), primary = primary }))
            table.insert(items, UI.vspace(14))
        end
        if S.answer then
            local ok = order[S.answer] == 1
            local txt = (ok and "Goed." or ("Het was: " .. q.a[1] .. ".")) .. ((q.why and q.why ~= "") and (" " .. q.why) or "")
            table.insert(items, UI.vspace(6))
            table.insert(items, UI.text(txt, { size = 19, width = UI.INNER() }))
        end

        local row = {}
        if S.answer then
            if q.id:sub(1, 4) ~= "gen:" and not S.hidden then
                table.insert(row, { "Klopt niet", function() Q.hide(q); S.hidden = true; app:refresh() end, small = true })
            end
            table.insert(row, { S.i < #list and "Volgende" or "Uitslag", function()
                if S.i < #list then
                    S.i, S.answer, S.hidden = S.i + 1, nil, false
                else
                    S.done = true
                    S.isRecord, S.prev = Q.saveResult(key, S.right)
                end
                app:render("page")
            end, primary = true })
        else
            table.insert(row, { "Stoppen", function() app:back() end, small = true })
        end
        return UI.page(UI.vgroup(items), UI.buttonRow(row))
    end
end

--- Tien losse vragen uit alles. Wat fout gaat, komt morgen terug bij Leren.
function M.quick()
    Q.load(dir())
    return M.run("Snelle quiz", "mix", function() return Q.pick(nil, 10) end)
end

return M
