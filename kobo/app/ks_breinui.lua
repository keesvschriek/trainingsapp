-- Schermen van de denkspellen: sudoku, binaire puzzel, kraak de code en vier op een rij.
-- Elk spel heeft een startscherm met de regels en een aanpak, drie niveaus, en hints die uitleggen waarom.

local Grid = require("ks_grid")
local Json = require("ks_json")
local Store = require("ks_store")
local UI = require("ks_ui")
local B = require("ks_brein")

local G = {}

local function key(name) return "spel." .. name end
local function load(name) return Store.get(key(name)) end
local function save(name, g) Store.set(key(name), g); Store.flush() end

local function won(name, level)
    local st = Store.get("spel.stats", {})
    local t = st[name] or { 0, 0, 0 }
    t[level] = (t[level] or 0) + 1
    st[name] = t
    Store.set("spel.stats", st)
end
local function count(name, level) return ((Store.get("spel.stats", {})[name] or {})[level]) or 0 end

-- Startscherm --------------------------------------------------------------------------------------------

local GAMES = {
    sudoku = {
        name = "Sudoku", levels = B.sudoku.LEVELS, done = "opgelost",
        rules = "Zet in elk leeg vakje een cijfer van 1 tot en met 9. In elke rij, elke kolom en elk blok van drie bij drie staat elk cijfer precies één keer.",
        how = {
            "Begin met een cijfer dat al vaak op het bord staat. Kijk per blok waar het nog kan: de rijen en kolommen waar het al staat, vallen af.",
            "Is een rij, kolom of blok bijna vol? Kijk welk cijfer er nog mist.",
            "Loop je vast, zet dan notities. Past een cijfer in een blok alleen nog op één rij, dan kan het in de rest van die rij weg.",
            "Hebben twee vakjes in een rij dezelfde twee mogelijkheden, dan zijn die cijfers daar vergeven.",
            "Een hint zegt eerst waar je moet kijken. Pas als je nog een keer tikt, komt het cijfer er te staan.",
        },
    },
    binair = {
        name = "Binaire puzzel", levels = B.binair.LEVELS, done = "opgelost",
        rules = "Vul het rooster met nullen en enen. Nooit meer dan twee dezelfde naast of onder elkaar. Elke rij en kolom heeft evenveel nullen als enen. Geen twee rijen zijn gelijk, en ook geen twee kolommen.",
        how = {
            "Zoek twee gelijke naast elkaar. Aan beide kanten hoort het andere cijfer.",
            "Zoek twee gelijke met een gat ertussen. In het gat hoort het andere cijfer.",
            "Zijn in een rij alle nullen al geplaatst, dan zijn de rest enen.",
            "Kom je niet verder, vraag dan bij een leeg vakje: als hier een 1 staat, kan ik de rij dan nog netjes afmaken? Zo niet, dan is het een 0.",
        },
    },
    code = {
        name = "Kraak de code", levels = B.code.LEVELS, done = "gekraakt",
        rules = "De Kobo bedenkt een geheime code van cijfers. Na elke gok zie je rondjes. Dicht: goed cijfer op de goede plek. Open: goed cijfer, maar op een andere plek. De rondjes staan niet op volgorde.",
        how = {
            "Gok niet zomaar. Kies een code die zelf nog de goede kan zijn, dus die past bij alle rondjes tot nu toe.",
            "Achter elke beurt staat hoeveel codes er nog over zijn. Zo zie je welke gok veel opleverde en welke niet.",
            "Nul rondjes is geen pech. Dan weet je zeker welke cijfers er niet in zitten.",
            "De informaticus Donald Knuth liet in 1977 zien dat je het gewone spel altijd in vijf beurten kunt kraken. Hij begon met 1 1 2 2.",
        },
    },
    vier = {
        name = "Vier op een rij", levels = B.vier.LEVELS, done = "gewonnen",
        rules = "Gooi om de beurt een schijf in een kolom. Wie het eerst vier op een rij heeft, recht of schuin, wint. Je kunt tegen de computer spelen of met zijn tweeën.",
        how = {
            "Begin in het midden. De middelste kolom doet mee in de meeste rijtjes.",
            "Vraag je voor elke zet twee dingen af. Kan ik nu winnen? En zo niet, kan de ander dat?",
            "Je wint door twee dreigingen tegelijk te maken. De ander kan er maar één dichtzetten.",
            "Let op het vakje boven je schijf. Soms geef je daarmee de winst weg.",
            "Wie begint en geen fouten maakt, wint altijd. Dat bewees onder anderen Victor Allis in 1988 aan de Vrije Universiteit.",
        },
    },
}
G.GAMES = GAMES

local pages -- per spel het speelscherm, hieronder ingevuld

local function busy(name)
    local g = load(name)
    return g and not g.done and g or nil
end

function G.summary(name)
    local g = busy(name)
    local I = GAMES[name]
    if g then return "Bezig: " .. (g.duo and "met zijn tweeën" or I.levels[g.level].name:lower()) end
    local n = 0
    for l = 1, 3 do n = n + count(name, l) end
    if n > 0 then return n .. " keer " .. I.done end
    return ({ sudoku = "Met hints die uitleggen waarom", binair = "Nullen en enen, puur logica", code = "Zoek de geheime cijfers", vier = "Tegen de computer of met zijn tweeën" })[name]
end

--- Vanuit de map: verder met het spel dat loopt, of naar het startscherm.
function G.open(app, name)
    app.brein = {}
    if busy(name) then app:go(pages[name]) else app:go(G.menu(name)) end
end

local menus = {}
function G.menu(name)
    if menus[name] then return menus[name] end
    menus[name] = function(app)
        local I = GAMES[name]
        local W = UI.INNER()
        local level = Store.get("spel.level." .. name, 1)
        local stats = {}
        for l = 1, 3 do if count(name, l) > 0 then stats[#stats + 1] = I.levels[l].name:lower() .. " " .. count(name, l) end end
        local items = { UI.header(I.name, function() app:back() end, #stats > 0 and (I.done:sub(1, 1):upper() .. I.done:sub(2) .. ": " .. table.concat(stats, ", ")) or nil) }
        table.insert(items, UI.text(I.rules, { font = "serif", size = 22, width = W, line_height = 0.38 }))
        table.insert(items, UI.vspace(18))
        table.insert(items, UI.text("Zo pak je het aan", { font = "medium", size = 18 }))
        table.insert(items, UI.vspace(8))
        for _, t in ipairs(I.how) do
            table.insert(items, UI.hgroup({ UI.box(UI.text("•", { size = 19, color = UI.INK2 }), UI.px(20)), UI.text(t, { size = 19, width = W - UI.px(20), line_height = 0.34 }) }, "top"))
            table.insert(items, UI.vspace(9))
        end
        table.insert(items, UI.vspace(16))
        table.insert(items, UI.text("Niveau", { font = "medium", size = 18 }))
        table.insert(items, UI.vspace(8))
        local names = {}
        for l = 1, 3 do names[l] = I.levels[l].name end
        table.insert(items, UI.segmented(names, level, function(l) Store.set("spel.level." .. name, l); app:refresh() end))
        table.insert(items, UI.vspace(6))
        table.insert(items, UI.text(I.levels[level].sub, { size = 16, color = UI.INK2, width = W }))
        local function start(duo)
            app.brein = {}
            if name == "code" then
                save(name, B.code.new(level))
                return app:replace(pages[name])
            elseif name == "vier" then
                -- om en om beginnen
                local first = Store.get("spel.vier.first", 1)
                Store.set("spel.vier.first", 3 - first)
                save(name, { level = level, duo = duo or nil, b = B.vier.empty(), turn = first, hist = {} })
                return app:replace(pages[name])
            end
            app.brein.making = true
            app:refresh()
            local seed = math.random(1, 2 ^ 30)
            require("ks_net").compute(function()
                math.randomseed(seed)
                return Json.encode(name == "sudoku" and B.sudoku.new(level) or B.binair.new(level))
            end, function(res)
                app.brein.making = nil
                local ok, p = pcall(Json.decode, res or "")
                if not ok or type(p) ~= "table" or not p.given then app.brein.failed = true return app:refresh() end
                p.level = level
                p.cur = {}
                for i, v in ipairs(p.given) do p.cur[i] = v end
                if name == "sudoku" then p.notes = {} for i = 1, 81 do p.notes[i] = "" end end
                save(name, p)
                app:replace(pages[name])
            end, { name = "puzzel maken", onFail = function() app.brein.making = nil end })
        end
        local st = app.brein or {}
        local row = {}
        if busy(name) then row[#row + 1] = { "Verder", function() app.brein = {}; app:replace(pages[name]) end } end
        if name == "vier" then row[#row + 1] = { "Met zijn tweeën", function() start(true) end } end
        row[#row + 1] = { st.making and "Even maken..." or st.failed and "Lukte niet, nog eens" or (name == "vier" and "Tegen de computer" or name == "code" and "Nieuwe code" or "Nieuwe puzzel"), function() if not st.making then start() end end, primary = true }
        return UI.page(UI.vgroup(items), UI.buttonRow(row))
    end
    return menus[name]
end

-- vaste plek voor uitleg, zodat het rooster niet verspringt
local function note(text, h, W) return UI.box(UI.text(text or "", { size = 17, width = W, height = h, line_height = 0.28 }), W, h) end
local function set(list) local t = {} for _, c in ipairs(list or {}) do t[c] = true end return t end
local function keypad(n, W, fn, size)
    local list = {}
    for d = 1, n do list[d] = { tostring(d), function() fn(d) end, size = size or 24 } end
    return UI.buttonRow(list, W)
end

-- Sudoku ---------------------------------------------------------------------------------------------------

local function sudokuPage(app)
    local W = UI.INNER()
    local p = load("sudoku")
    if not p then return G.menu("sudoku")(app) end
    local S = app.brein or {}
    app.brein = S
    local open = 0
    for c = 1, 81 do if p.cur[c] == 0 then open = open + 1 end end
    --- Zet een cijfer neer (0 = leeg) en kijk of de puzzel af is.
    local function place(c, d)
        p.cur[c] = d
        p.notes[c] = ""
        if d > 0 then
            -- dat cijfer verdwijnt uit de notities in dezelfde rij, kolom en blok
            for _, u in ipairs(B.sudoku.OF[c]) do
                for _, o in ipairs(B.sudoku.UNITS[u]) do p.notes[o] = (p.notes[o]:gsub(tostring(d), "")) end
            end
        end
        local ok = true
        for i = 1, 81 do if p.cur[i] ~= p.solution[i] then ok = false break end end
        if ok then p.done = true; won("sudoku", p.level) end
        save("sudoku", p)
    end
    local function enter(d)
        local c = S.sel
        if not c or p.given[c] > 0 or p.done then return end
        S.hint = nil
        if S.note then
            if p.cur[c] > 0 then return end
            local k, t = tostring(d), p.notes[c]
            p.notes[c] = t:find(k, 1, true) and (t:gsub(k, "")) or (t .. k)
            save("sudoku", p)
        else
            place(c, p.cur[c] == d and 0 or d)
        end
        app:refresh()
    end
    local function hint()
        local h = S.hint
        if h and h.cell and not h.filled then
            S.sel = h.cell
            S.hint = { cell = h.cell, filled = true, text = h.text .. " Ingevuld: " .. h.value .. "." }
            place(h.cell, h.value)
        else
            S.hint = B.sudoku.hint(p.cur, p.solution)
        end
        app:refresh()
    end
    local h = S.hint or {}
    local mark, wrong = set(not h.filled and h.mark or nil), set(h.wrong)
    local digit = S.sel and p.cur[S.sel] or 0
    local function cell(k, r)
        local c = (r - 1) * 9 + k
        local v, given = p.cur[c], p.given[c] > 0
        local bg = (mark[c] and UI.LINE) or (digit > 0 and v == digit and UI.LINE) or (given and UI.FILL) or nil
        return { text = v > 0 and tostring(v) or nil, kind = given and "bold" or "sans", frac = 0.52, bg = bg, notes = v == 0 and p.notes[c] or nil,
            edge = S.sel == c or wrong[c] or (h.soort == "over" and h.cell == c) }
    end
    local header = UI.header("Sudoku", function() app:back() end, p.done and "Opgelost" or (B.sudoku.LEVELS[p.level].name .. " · nog " .. open .. (open == 1 and " vakje" or " vakjes")))
    local text = p.done and "Opgelost. Netjes gedaan." or h.text or (S.sel and "" or "Tik op een vakje en kies dan een cijfer.")
    local nh = UI.px(70)
    local pad = keypad(9, W, enter)
    local footer = UI.buttonRow(p.done and { { "Nieuwe puzzel", function() app:replace(G.menu("sudoku")) end, primary = true } } or {
        { S.note and "Notitie: aan" or "Notitie: uit", function() S.note = not S.note or nil; app:refresh() end, small = true, primary = S.note },
        { "Wis", function() if S.sel and p.given[S.sel] == 0 then S.hint = nil; place(S.sel, 0); app:refresh() end end, small = true },
        { h.cell and not h.filled and "Vul in" or "Hint", hint, small = true },
        { "Nieuw", function() app:replace(G.menu("sudoku")) end, small = true },
    })
    local used = header:getSize().h + nh + pad:getSize().h + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 14 + 10 + 8 + 10)
    local grid = Grid:new{ cols = 9, rows = 9, group = 3, width = math.min(W, UI.H() - used), cell = cell, onTap = function(k, r)
        local c = (r - 1) * 9 + k
        S.sel = S.sel ~= c and c or nil
        if h.wrong or h.filled then S.hint = nil end
        app:refresh()
    end }
    return UI.page(UI.vgroup({ header, UI.center(grid, W, grid:getSize().h), UI.vspace(10), note(text, nh, W), UI.vspace(8), pad }), footer)
end

-- Binaire puzzel ----------------------------------------------------------------------------------------------

local function binairPage(app)
    local W = UI.INNER()
    local p = load("binair")
    if not p then return G.menu("binair")(app) end
    local S = app.brein or {}
    app.brein = S
    local n, open = p.n, 0
    for c = 1, n * n do if p.cur[c] == 2 then open = open + 1 end end
    local function check()
        for i = 1, n * n do if p.cur[i] ~= p.solution[i] then return end end
        p.done = true
        won("binair", p.level)
    end
    local function hint()
        local h = S.hint
        if h and h.cell and not h.filled then
            p.cur[h.cell] = h.value
            S.hint = { cell = h.cell, filled = true, text = h.text .. " Ingevuld: " .. h.value .. "." }
            check()
            save("binair", p)
        else
            S.hint = B.binair.hint(p.cur, n, p.solution)
        end
        app:refresh()
    end
    local h = S.hint or {}
    local mark, wrong = set(not h.filled and h.mark or nil), set(h.wrong)
    local function cell(k, r)
        local c = (r - 1) * n + k
        local v, given = p.cur[c], p.given[c] ~= 2
        return { text = v ~= 2 and tostring(v) or nil, kind = given and "bold" or "sans", frac = 0.5,
            bg = (mark[c] and UI.LINE) or (given and UI.FILL) or nil, edge = wrong[c] or h.cell == c }
    end
    local header = UI.header("Binaire puzzel", function() app:back() end, p.done and "Opgelost" or (B.binair.LEVELS[p.level].name .. " · nog " .. open .. (open == 1 and " vakje" or " vakjes")))
    local text = p.done and "Opgelost. Netjes gedaan." or h.text
        or (open == 0 and "Alles is vol, maar er klopt nog iets niet. Tik op Hint om te zien waar." or "Tik op een vakje: eerst 0, dan 1, dan weer leeg.")
    local nh = UI.px(78)
    local footer = UI.buttonRow(p.done and { { "Nieuwe puzzel", function() app:replace(G.menu("binair")) end, primary = true } } or {
        { "Leegmaken", function() for i, v in ipairs(p.given) do p.cur[i] = v end; S.hint = nil; save("binair", p); app:refresh() end, small = true },
        { h.cell and not h.filled and "Vul in" or "Hint", hint, small = true },
        { "Nieuw", function() app:replace(G.menu("binair")) end, small = true },
    })
    local used = header:getSize().h + nh + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 14 + 14 + 10)
    local grid = Grid:new{ cols = n, rows = n, width = math.min(W, UI.H() - used), cell = cell, onTap = function(k, r)
        local c = (r - 1) * n + k
        if p.done or p.given[c] ~= 2 then return end
        p.cur[c] = (p.cur[c] + 1) % 3
        S.hint = nil
        check()
        save("binair", p)
        app:refresh()
    end }
    return UI.page(UI.vgroup({ header, UI.center(grid, W, grid:getSize().h), UI.vspace(14), note(text, nh, W) }), footer)
end

-- Kraak de code --------------------------------------------------------------------------------------------------

local function codePage(app)
    local W = UI.INNER()
    local p = load("code")
    if not p then return G.menu("code")(app) end
    local S = app.brein or {}
    app.brein = S
    local L = B.code.LEVELS[p.level]
    local boxW = UI.px(46)
    local function digits(t, filled)
        local row = {}
        for i = 1, L.len do
            row[#row + 1] = UI.Tap:new{ label = "plek " .. i, callback = function()
                if filled or p.done then return end
                table.remove(p.cur, i)
                save("code", p)
                app:refresh()
            end, UI.card(UI.center(UI.text(t[i] and tostring(t[i]) or " ", { font = "medium", size = 24, bg = filled and UI.FILL or UI.WHITE }), boxW - 2, UI.px(36)), { width = boxW, pad = 0, white = not filled }) }
            row[#row + 1] = UI.hspace(7)
        end
        return UI.hgroup(row)
    end
    local items = { UI.header("Kraak de code", function() app:back() end,
        p.done and (p.won and ("Gekraakt in " .. #p.rows .. (#p.rows == 1 and " beurt" or " beurten")) or "Niet gekraakt") or ("%s · beurt %d van %d"):format(L.name, #p.rows + 1, L.turns)) }
    for i, r in ipairs(p.rows) do
        local dots = {}
        for _ = 1, r.right do dots[#dots + 1] = UI.dot(true, 16); dots[#dots + 1] = UI.hspace(5) end
        for _ = 1, r.near do dots[#dots + 1] = UI.dot(false, 16); dots[#dots + 1] = UI.hspace(5) end
        if #dots == 0 then dots[1] = UI.text("geen", { size = 16, color = UI.INK2 }) end
        local left = i == #p.rows and p.won and "goed" or (r.left == 1 and "nog 1 code" or "nog " .. tostring(r.left) .. " codes")
        table.insert(items, UI.hgroup({ UI.box(UI.text(tostring(i), { size = 16, color = UI.INK2 }), UI.px(24)), digits(r.guess, true), UI.hspace(8),
            UI.box(UI.hgroup(dots), UI.px(118)), UI.text(left, { size = 16, color = UI.INK2 }) }))
        table.insert(items, UI.vspace(7))
    end
    local function try()
        if #p.cur < L.len or p.done then return end
        local guess = {}
        for i = 1, L.len do guess[i] = p.cur[i] end
        local i, x, y = B.code.clash(p.rows, guess)
        S.note = i and ("Deze gok kon niet goed zijn. Was dit de code, dan stond er bij beurt " .. i .. " iets anders: " .. x .. " dicht en " .. y .. " open.") or nil
        local right, near = B.code.score(p.code, guess)
        table.insert(p.rows, { guess = guess, right = right, near = near })
        p.rows[#p.rows].left = #B.code.possible(p.level, p.rows)
        p.cur = {}
        if right == L.len then p.done, p.won = true, true; won("code", p.level); S.note = nil
        elseif #p.rows >= L.turns then p.done = true end
        save("code", p)
        app:refresh()
    end
    local text
    if p.done then
        -- welke beurt streepte het meest weg?
        local before, best, which = #B.code.all(p.level), 0, 1
        for i, r in ipairs(p.rows) do
            local f = before / math.max(1, r.left)
            if f > best and not (i == #p.rows and p.won) then best, which = f, i end
            before = r.left
        end
        text = (p.won and "" or "De code was " .. table.concat(p.code, " ") .. ". ")
            .. (#p.rows > 1 and ("Je beste gok was beurt " .. which .. ": die liet " .. p.rows[which].left .. (p.rows[which].left == 1 and " code" or " codes") .. " over.") or "")
    else
        text = S.note or (#p.rows == 0 and ("Er zijn %d mogelijke codes. Kies %d cijfers. Tik op een gekozen cijfer om het weg te halen."):format(#B.code.all(p.level), L.len) or "")
    end
    if not p.done then
        table.insert(items, UI.vspace(4))
        table.insert(items, UI.hgroup({ UI.box(UI.text(tostring(#p.rows + 1), { size = 16, font = "bold" }), UI.px(24)), digits(p.cur, false) }))
        table.insert(items, UI.vspace(14))
        table.insert(items, keypad(L.max, W, function(d)
            if #p.cur >= L.len then return end
            if not L.double then for _, o in ipairs(p.cur) do if o == d then S.note = "In dit niveau zijn alle cijfers verschillend." return app:refresh() end end end
            table.insert(p.cur, d)
            save("code", p)
            app:refresh()
        end))
    end
    table.insert(items, UI.vspace(14))
    table.insert(items, UI.text(text, { size = 18, width = W, line_height = 0.32 }))
    local footer = UI.buttonRow(p.done and { { "Nieuwe code", function() app:replace(G.menu("code")) end, primary = true } } or {
        { "Nieuw", function() app:replace(G.menu("code")) end, small = true },
        { "Tip", function()
            local c, left = B.code.suggest(p.level, p.rows)
            S.note = c and ("Dit past bij alles wat je weet: " .. table.concat(c, " ") .. "." .. (left > 1 and " Van de " .. left .. " codes die nog kunnen, streept deze waarschijnlijk het meeste weg." or " Het is de enige die nog kan.")) or nil
            app:refresh()
        end, small = true },
        { "Controleer", try, small = true, primary = #p.cur == L.len, disabled = #p.cur < L.len },
    })
    return UI.page(UI.vgroup(items), footer)
end

-- Vier op een rij --------------------------------------------------------------------------------------------------

local thinking
local function vierPage(app)
    local W = UI.INNER()
    local p = load("vier")
    if not p then return G.menu("vier")(app) end
    local S = app.brein or {}
    app.brein = S
    local V = B.vier

    local function put(k)
        local c = V.drop(p.b, k)
        if not c then return false end
        p.b[c] = p.turn
        table.insert(p.hist, c)
        local w = V.won(p.b, c)
        if w then
            p.done, p.win, p.winner = true, { w[1], w[2], w[3], w[4] }, p.turn
            if not p.duo and p.turn == 1 then won("vier", p.level) end
        elseif V.full(p.b) then p.done = true end
        p.turn = 3 - p.turn
        save("vier", p)
        return true
    end
    local function computer()
        thinking = p
        local at, seed = #p.hist, math.random(1, 2 ^ 30)
        local b, lv = {}, p.level
        for i = 1, 42 do b[i] = p.b[i] end
        require("ks_net").compute(function() math.randomseed(seed); return tostring(V.choose(b, 2, lv) or "") end, function(res)
            thinking = nil
            if load("vier") ~= p or #p.hist ~= at or p.done then return end
            local k = tonumber(res)
            if k then put(k) end
            app:refresh()
        end, { name = "vier op een rij", onFail = function() thinking = nil end })
    end
    local mine = p.duo or p.turn == 1
    local function play(k)
        if p.done or not mine or thinking == p then return end
        if not V.drop(p.b, k) then return end
        S.note, S.tip = nil, nil
        if not p.duo then S.note = V.comment(p.b, 1, k) end
        put(k)
        app:refresh()
        if not p.done and not p.duo then computer() end
    end
    if not p.done and not mine and thinking ~= p then
        thinking = p
        require("ui/uimanager"):scheduleIn(0.3, computer)
    end

    local win = set(p.win)
    local last = p.hist[#p.hist]
    local header = UI.header("Vier op een rij", function() app:back() end, p.duo and "Met zijn tweeën · dicht tegen open" or (V.LEVELS[p.level].name .. " · jij bent dicht"))
    local status
    if p.done then
        status = not p.winner and "Het bord is vol: gelijkspel." or p.duo and ((p.winner == 1 and "Dicht" or "Open") .. " wint!") or (p.winner == 1 and "Jij wint!" or "De computer wint.")
    elseif p.duo then status = (p.turn == 1 and "Dicht" or "Open") .. " is aan de beurt."
    else status = mine and "Jij bent aan de beurt." or "De computer denkt na..." end
    local statusW = UI.text(status, { size = 21, width = W, font = p.done and "bold" or "medium" })
    local nh = UI.px(70)
    local footer = UI.buttonRow({
        { "Zet terug", function()
            if thinking == p or #p.hist == 0 then return end
            for _ = 1, (not p.duo and not p.done and 2) or (not p.duo and p.winner == 2 and 2) or 1 do
                local c = table.remove(p.hist)
                if c then p.b[c] = 0; p.turn = 3 - p.turn end
            end
            p.done, p.win, p.winner, S.note, S.tip = nil, nil, nil, nil, nil
            save("vier", p)
            app:refresh()
        end, small = true, disabled = #p.hist == 0 or (p.done and p.winner == 1 and not p.duo) },
        { "Tip", function()
            if p.done or not mine then return end
            local k, t = V.tip(p.b, p.turn)
            S.tip, S.note = k, t
            app:refresh()
        end, small = true, disabled = p.done or not mine },
        { "Nieuw", function() app:replace(G.menu("vier")) end, small = true, primary = p.done },
    })
    local used = header:getSize().h + statusW:getSize().h + nh + footer:getSize().h + UI.px(UI.TOPPAD + 30 + 14 + 14 + 6 + 10)
    local grid = Grid:new{ cols = 7, rows = 7, width = math.min(W, UI.H() - used), onTap = function(k) play(k) end, cell = function(k, r)
        if r == 7 then return { text = tostring(k), frac = 0.28, color = UI.INK2, bg = S.tip == k and UI.LINE or UI.FILL } end
        local c = (6 - r) * 7 + k
        return { disc = p.b[c] > 0 and p.b[c] or nil, ring = c == last and not p.done, bg = win[c] and UI.LINE or nil }
    end }
    return UI.page(UI.vgroup({ header, UI.center(grid, W, grid:getSize().h), UI.vspace(14), statusW, UI.vspace(6), note(S.note, nh, W) }), footer)
end

pages = { sudoku = sudokuPage, binair = binairPage, code = codePage, vier = vierPage }
G.pages = pages

return G
