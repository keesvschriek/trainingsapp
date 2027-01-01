-- Denkspellen zonder scherm: sudoku, binaire puzzel, kraak de code en vier op een rij.
-- Elke puzzel is met redeneren op te lossen (dus met precies één oplossing) en elke hint zegt waarom.
-- Schermen staan in ks_breinui.lua.

local bit = require("bit")
local band, bor, bnot, lshift, rshift = bit.band, bit.bor, bit.bnot, bit.lshift, bit.rshift

local B = {}

local function shuffle(t) for i = #t, 2, -1 do local j = math.random(i); t[i], t[j] = t[j], t[i] end return t end
local function range(n) local t = {} for i = 1, n do t[i] = i end return t end

-- Sudoku ---------------------------------------------------------------------------------------------

local S = {}
B.sudoku = S

local ALL = 511
local BITN, ONES = {}, {}
for m = 0, 511 do
    local n = 0
    for d = 0, 8 do if band(m, lshift(1, d)) ~= 0 then n = n + 1; if m == lshift(1, d) then BITN[m] = d + 1 end end end
    ONES[m] = n
end
-- eenheden: 1-9 rijen, 10-18 kolommen, 19-27 blokken
local UNITS, OF = {}, {}
for i = 1, 27 do UNITS[i] = {} end
for c = 1, 81 do
    local r, k = math.floor((c - 1) / 9), (c - 1) % 9
    local b = math.floor(r / 3) * 3 + math.floor(k / 3)
    OF[c] = { r + 1, k + 10, b + 19 }
    for _, u in ipairs(OF[c]) do table.insert(UNITS[u], c) end
end
S.OF, S.UNITS = OF, UNITS
local PEERS = {}
for c = 1, 81 do
    local seen = {}
    PEERS[c] = {}
    for _, u in ipairs(OF[c]) do for _, o in ipairs(UNITS[u]) do if o ~= c and not seen[o] then seen[o] = true; table.insert(PEERS[c], o) end end end
end

--- Mogelijke cijfers per leeg vakje als bits (vol vakje: 0).
local function candidates(g)
    local used = {}
    for u = 1, 27 do used[u] = 0 end
    for c = 1, 81 do if g[c] > 0 then local b = lshift(1, g[c] - 1); for _, u in ipairs(OF[c]) do used[u] = bor(used[u], b) end end end
    local cand = {}
    for c = 1, 81 do
        cand[c] = g[c] > 0 and 0 or band(ALL, bnot(bor(used[OF[c][1]], used[OF[c][2]], used[OF[c][3]])))
    end
    return cand
end
S.candidates = candidates

--- Telt oplossingen tot max; geeft ook de eerste oplossing. random: cijfers in willekeurige volgorde.
function S.solve(grid, max, random)
    local g, used = {}, {}
    for u = 1, 27 do used[u] = 0 end
    for c = 1, 81 do
        g[c] = grid[c]
        if g[c] > 0 then
            local b = lshift(1, g[c] - 1)
            for _, u in ipairs(OF[c]) do if band(used[u], b) ~= 0 then return 0 end used[u] = bor(used[u], b) end
        end
    end
    local found, first = 0, nil
    local function go()
        local best, bm, bn = nil, nil, 10
        for c = 1, 81 do
            if g[c] == 0 then
                local o = OF[c]
                local m = band(ALL, bnot(bor(used[o[1]], used[o[2]], used[o[3]])))
                local n = ONES[m]
                if n < bn then best, bm, bn = c, m, n; if n <= 1 then break end end
            end
        end
        if not best then
            found = found + 1
            if not first then first = {} for c = 1, 81 do first[c] = g[c] end end
            return found >= max
        end
        if bn == 0 then return false end
        local o = OF[best]
        local ds = range(9)
        if random then shuffle(ds) end
        for _, d in ipairs(ds) do
            local b = lshift(1, d - 1)
            if band(bm, b) ~= 0 then
                g[best] = d
                used[o[1]], used[o[2]], used[o[3]] = bor(used[o[1]], b), bor(used[o[2]], b), bor(used[o[3]], b)
                if go() then return true end
                g[best] = 0
                used[o[1]], used[o[2]], used[o[3]] = used[o[1]] - b, used[o[2]] - b, used[o[3]] - b
            end
        end
        return false
    end
    go()
    return found, first
end

local function unitName(u)
    if u <= 9 then return "rij " .. u elseif u <= 18 then return "kolom " .. (u - 9) end
    return "het blok " .. ({ "linksboven", "middenboven", "rechtsboven", "linksmidden", "in het midden", "rechtsmidden", "linksonder", "middenonder", "rechtsonder" })[u - 18]
end
local function inUnit(u) return (u <= 18 and "In " or "In ") .. unitName(u) end

--- Vakje dat met één stap vaststaat. Geeft { cell, value, text, unit, level }.
local function single(g, cand)
    -- een cijfer dat in een blok, rij of kolom nog maar op één plek past (dat ziet een mens het snelst)
    for _, u in ipairs({ 19, 20, 21, 22, 23, 24, 25, 26, 27, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }) do
        for d = 1, 9 do
            local b, at, n = lshift(1, d - 1), nil, 0
            for _, c in ipairs(UNITS[u]) do if band(cand[c], b) ~= 0 then n = n + 1; at = c end end
            if n == 1 then return { cell = at, value = d, unit = u, soort = "plek", text = inUnit(u) .. " kan de " .. d .. " nog maar op één plek staan." } end
        end
    end
    for c = 1, 81 do
        if g[c] == 0 and ONES[cand[c]] == 1 then
            return { cell = c, value = BITN[cand[c]], soort = "over", text = "Hier past nog maar één cijfer. De andere acht staan al in dezelfde rij, kolom of hetzelfde blok." }
        end
    end
end

--- Eén wegstreepstap die iets oplevert: geeft de uitleg en past cand aan.
local function eliminate(cand)
    local function strike(cells, skip, mask)
        local hit = false
        for _, c in ipairs(cells) do
            if not skip[c] and band(cand[c], mask) ~= 0 then cand[c] = band(cand[c], bnot(mask)); hit = true end
        end
        return hit
    end
    -- een cijfer zit in een blok vast op één rij of kolom (en omgekeerd)
    for u = 1, 27 do
        for d = 1, 9 do
            local b, cells = lshift(1, d - 1), {}
            for _, c in ipairs(UNITS[u]) do if band(cand[c], b) ~= 0 then cells[#cells + 1] = c end end
            if #cells >= 2 and #cells <= 3 then
                for k = 1, 3 do
                    local o = OF[cells[1]][k]
                    local same = o ~= u
                    for _, c in ipairs(cells) do if OF[c][k] ~= o then same = false end end
                    if same then
                        local skip = {}
                        for _, c in ipairs(cells) do skip[c] = true end
                        if strike(UNITS[o], skip, b) then
                            return inUnit(u) .. " moet de " .. d .. " in " .. unitName(o) .. " staan. Dus kan hij in de rest van " .. unitName(o) .. " weg.", cells
                        end
                    end
                end
            end
        end
    end
    -- twee vakjes met dezelfde twee cijfers
    for u = 1, 27 do
        for i = 1, 8 do
            local a = UNITS[u][i]
            if ONES[cand[a]] == 2 then
                for j = i + 1, 9 do
                    local b = UNITS[u][j]
                    if cand[b] == cand[a] then
                        local m = cand[a]
                        if strike(UNITS[u], { [a] = true, [b] = true }, m) then
                            local ds = {}
                            for d = 1, 9 do if band(m, lshift(1, d - 1)) ~= 0 then ds[#ds + 1] = d end end
                            return inUnit(u) .. " passen in twee vakjes alleen de " .. ds[1] .. " en de " .. ds[2] .. ". Die twee zijn dus vergeven en kunnen in de rest van " .. unitName(u) .. " weg.", { a, b }
                        end
                    end
                end
            end
        end
    end
end

--- Lost op zoals een mens. Geeft of het lukt en of er wegstreepwerk nodig was.
function S.logic(grid)
    local g = {}
    for c = 1, 81 do g[c] = grid[c] end
    local cand, hard, left = candidates(g), 0, 0
    for c = 1, 81 do if g[c] == 0 then left = left + 1 end end
    while left > 0 do
        local s = single(g, cand)
        if s then
            g[s.cell] = s.value
            cand[s.cell] = 0
            for _, p in ipairs(PEERS[s.cell]) do cand[p] = band(cand[p], bnot(lshift(1, s.value - 1))) end
            left = left - 1
        elseif eliminate(cand) then hard = hard + 1
        else return false, hard end
    end
    return true, hard
end

S.LEVELS = {
    { name = "Makkelijk", sub = "Veel cijfers gegeven", givens = 40, hard = false },
    { name = "Normaal", sub = "Minder cijfers, maar steeds één stap tegelijk", givens = 31, hard = false },
    { name = "Moeilijk", sub = "Je moet ook mogelijkheden wegstrepen", givens = 27, hard = true },
}

--- Nieuwe sudoku. Geeft { given = {81}, solution = {81}, level }.
function S.new(level)
    local L = S.LEVELS[level] or S.LEVELS[1]
    local empty = {}
    for c = 1, 81 do empty[c] = 0 end
    local fallback
    for _ = 1, 40 do
        local _, sol = S.solve(empty, 1, true)
        local g = {}
        for c = 1, 81 do g[c] = sol[c] end
        local left = 81
        for _, c in ipairs(shuffle(range(81))) do
            if left <= L.givens then break end
            if g[c] > 0 then
                local m = 82 - c -- het vakje ertegenover, voor een rustig beeld
                local a, b = g[c], g[m]
                g[c], g[m] = 0, 0
                local ok, hard = S.logic(g)
                if ok and (L.hard or hard == 0) then left = left - ((c == m or b == 0) and 1 or 2)
                else g[c], g[m] = a, b end
            end
        end
        local _, hard = S.logic(g)
        local puzzle = { given = g, solution = sol, level = level, left = left }
        if L.hard then if hard > 0 then return puzzle end
        elseif left <= L.givens + 3 then return puzzle end
        if not fallback or left < fallback.left then fallback = puzzle end
    end
    return fallback
end

--- Hint bij een stand. Eerst fouten, dan de eenvoudigste stap met uitleg.
--- { wrong = {vakjes} } of { cell, value, text, mark = {vakjes} }
function S.hint(grid, solution)
    local wrong = {}
    for c = 1, 81 do if grid[c] > 0 and grid[c] ~= solution[c] then wrong[#wrong + 1] = c end end
    if #wrong > 0 then return { wrong = wrong, text = #wrong == 1 and "Er klopt één cijfer niet. Kijk naar het vakje met de dikke rand." or ("Er kloppen " .. #wrong .. " cijfers niet. Kijk naar de vakjes met een dikke rand.") } end
    local cand = candidates(grid)
    local why, mark
    for _ = 1, 60 do
        local s = single(grid, cand)
        if s then
            s.mark = s.unit and UNITS[s.unit] or PEERS[s.cell]
            if why then s.text = why .. " Daardoor: " .. s.text:sub(1, 1):lower() .. s.text:sub(2); s.mark = mark end
            return s
        end
        local w, cells = eliminate(cand)
        if not w then break end
        why, mark = w, cells
    end
    for c = 1, 81 do
        if grid[c] == 0 then return { cell = c, value = solution[c], text = "Hier kom je er met wegstrepen niet uit. Zet dit cijfer neer, dan gaat het weer verder.", mark = {} } end
    end
end

-- Binaire puzzel -------------------------------------------------------------------------------------
-- Vakjes: 0 of 1, leeg is 2 (zo blijft de lijst zonder gaten, ook als hij bewaard wordt).

local N = {}
B.binair = N
N.EMPTY = 2

N.LEVELS = {
    { name = "Makkelijk", sub = "8 bij 8", n = 8, deep = false },
    { name = "Normaal", sub = "10 bij 10", n = 10, deep = false },
    { name = "Moeilijk", sub = "10 bij 10, je moet vooruitdenken", n = 10, deep = true },
}

local linesOf = {}
--- Alle geldige rijen van lengte n.
local function validLines(n)
    if linesOf[n] then return linesOf[n] end
    local out = {}
    local cur = {}
    local function go(i, ones)
        if i > n then if ones == n / 2 then local t = {} for k = 1, n do t[k] = cur[k] end out[#out + 1] = t end return end
        for v = 0, 1 do
            if not (i > 2 and cur[i - 1] == v and cur[i - 2] == v) then
                cur[i] = v
                if ones + v <= n / 2 and (i - ones - v) <= n / 2 then go(i + 1, ones + v) end
            end
        end
    end
    go(1, 0)
    linesOf[n] = out
    return out
end
N.validLines = validLines

-- lijn l: 1..n rijen, n+1..2n kolommen; geeft het vakje op plek i
local function at(n, l, i) if l <= n then return (l - 1) * n + i end return (i - 1) * n + (l - n) end
local function lineName(n, l) return l <= n and ("rij " .. l) or ("kolom " .. (l - n)) end

--- Eén stap. Geeft { cell, value, text, line } of nil. deep: ook hele rijen vergelijken.
local function binStep(g, n, deep)
    for l = 1, 2 * n do
        for i = 1, n do
            if g[at(n, l, i)] == 2 then
                local function v(k) if k < 1 or k > n then return 2 end return g[at(n, l, k)] end
                local a, b
                if v(i - 1) ~= 2 and v(i - 1) == v(i - 2) then a, b = v(i - 1), "Ernaast staan al twee keer een " .. v(i - 1) .. ". Een derde mag niet."
                elseif v(i + 1) ~= 2 and v(i + 1) == v(i + 2) then a, b = v(i + 1), "Ernaast staan al twee keer een " .. v(i + 1) .. ". Een derde mag niet."
                elseif v(i - 1) ~= 2 and v(i - 1) == v(i + 1) then a, b = v(i - 1), "Aan beide kanten staat een " .. v(i - 1) .. ". Nog een ertussen geeft er drie op een rij." end
                if a then return { cell = at(n, l, i), value = 1 - a, text = b, line = l } end
            end
        end
    end
    for l = 1, 2 * n do
        local cnt, open = { [0] = 0, [1] = 0, [2] = 0 }, nil
        for i = 1, n do local c = at(n, l, i); cnt[g[c]] = cnt[g[c]] + 1; if g[c] == 2 then open = open or c end end
        if open then
            for v = 0, 1 do
                if cnt[v] == n / 2 then
                    return { cell = open, value = 1 - v, line = l, text = "Tel " .. lineName(n, l) .. ": alle " .. (v == 0 and "nullen" or "enen") .. " zijn op. De rest wordt " .. (1 - v) .. "." }
                end
            end
        end
    end
    if not deep then return nil end
    -- alle manieren om een rij af te maken; staat er ergens steeds hetzelfde, dan ligt het vast
    for pass = 1, 2 do
        for l = 1, 2 * n do
            local open = {}
            for i = 1, n do if g[at(n, l, i)] == 2 then open[#open + 1] = i end end
            if #open > 0 and #open <= 6 then
                local full = {}
                if pass == 2 then -- ook: geen twee rijen gelijk
                    local a, b = 1, n
                    if l > n then a, b = n + 1, 2 * n end
                    for o = a, b do
                        if o ~= l then
                            local t, ok = {}, true
                            for i = 1, n do t[i] = g[at(n, o, i)]; if t[i] == 2 then ok = false end end
                            if ok then full[table.concat(t)] = o end
                        end
                    end
                end
                if pass == 1 or next(full) then
                    local sum, cnt, same = {}, 0, nil
                    for _, t in ipairs(validLines(n)) do
                        local ok = true
                        for i = 1, n do local x = g[at(n, l, i)]; if x ~= 2 and x ~= t[i] then ok = false break end end
                        if ok and pass == 2 and full[table.concat(t)] then same = full[table.concat(t)]; ok = false end
                        if ok then cnt = cnt + 1; for _, i in ipairs(open) do sum[i] = (sum[i] or 0) + t[i] end end
                    end
                    if cnt > 0 and (pass == 1 or same) then
                        for _, i in ipairs(open) do
                            if sum[i] == 0 or sum[i] == cnt then
                                local v = sum[i] == 0 and 0 or 1
                                return { cell = at(n, l, i), value = v, line = l, deep = true,
                                    text = pass == 1 and ("Kijk naar " .. lineName(n, l) .. ". Zou hier een " .. (1 - v) .. " staan, dan krijg je verderop drie gelijke naast elkaar of klopt het aantal niet.")
                                        or ("Zou hier een " .. (1 - v) .. " staan, dan wordt " .. lineName(n, l) .. " gelijk aan " .. lineName(n, same) .. ". Dat mag niet.") }
                            end
                        end
                    end
                end
            end
        end
    end
end

function N.logic(grid, n, deep)
    local g, used = {}, 0
    for c = 1, n * n do g[c] = grid[c] end
    while true do
        local s = binStep(g, n, deep)
        if not s then break end
        g[s.cell] = s.value
        if s.deep then used = used + 1 end
    end
    for c = 1, n * n do if g[c] == 2 then return false, used end end
    return true, used, g
end

--- Klopt een volle stand met alle regels?
function N.valid(g, n)
    local seen = {}
    for l = 1, 2 * n do
        local t, ones = {}, 0
        for i = 1, n do
            local v = g[at(n, l, i)]
            if v == 2 then return false end
            t[i] = v
            ones = ones + v
            if i > 2 and t[i - 1] == v and t[i - 2] == v then return false end
        end
        if ones ~= n / 2 then return false end
        local key = (l <= n and "r" or "k") .. table.concat(t)
        if seen[key] then return false end
        seen[key] = true
    end
    return true
end

local function fullBinary(n)
    local lines = validLines(n)
    for _ = 1, 400 do
        local g, ones, usedRow, ok = {}, {}, {}, true
        for i = 1, n do ones[i] = 0 end
        for r = 1, n do
            local placed = false
            for _ = 1, 60 do
                local k = math.random(#lines)
                local t = lines[k]
                local fits = not usedRow[k]
                if fits then
                    for i = 1, n do
                        local o = ones[i] + t[i]
                        if o > n / 2 or (r - o) > n / 2 or (r > 2 and g[(r - 2) * n + i] == t[i] and g[(r - 3) * n + i] == t[i]) then fits = false break end
                    end
                end
                if fits then
                    for i = 1, n do g[(r - 1) * n + i] = t[i]; ones[i] = ones[i] + t[i] end
                    usedRow[k] = true
                    placed = true
                    break
                end
            end
            if not placed then ok = false break end
        end
        if ok and N.valid(g, n) then return g end
    end
end

function N.new(level)
    local L = N.LEVELS[level] or N.LEVELS[1]
    local n = L.n
    local last
    for _ = 1, 12 do
        local sol = fullBinary(n)
        if sol then
            local g = {}
            for c = 1, n * n do g[c] = sol[c] end
            for _, c in ipairs(shuffle(range(n * n))) do
                local keep = g[c]
                g[c] = 2
                if not N.logic(g, n, L.deep) then g[c] = keep end
            end
            local _, used = N.logic(g, n, L.deep)
            last = { n = n, given = g, solution = sol, level = level }
            if not L.deep or used > 0 then return last end
        end
    end
    return last
end

function N.hint(grid, n, solution)
    local wrong = {}
    for c = 1, n * n do if grid[c] ~= 2 and grid[c] ~= solution[c] then wrong[#wrong + 1] = c end end
    if #wrong > 0 then return { wrong = wrong, text = #wrong == 1 and "Er klopt één vakje niet. Kijk naar de dikke rand." or ("Er kloppen " .. #wrong .. " vakjes niet. Kijk naar de dikke randen.") } end
    local s = binStep(grid, n, true)
    if s then
        s.mark = {}
        for i = 1, n do s.mark[i] = at(n, s.line, i) end
        return s
    end
    for c = 1, n * n do if grid[c] == 2 then return { cell = c, value = solution[c], text = "Hier moet je verder vooruitkijken. Zet deze neer, dan gaat het weer verder.", mark = {} } end end
end

-- Kraak de code ---------------------------------------------------------------------------------------

local M = {}
B.code = M

M.LEVELS = {
    { name = "Makkelijk", sub = "4 cijfers van 1 tot en met 6, alle vier verschillend", len = 4, max = 6, double = false, turns = 8 },
    { name = "Normaal", sub = "4 cijfers van 1 tot en met 6, dubbele mogen", len = 4, max = 6, double = true, turns = 8 },
    { name = "Moeilijk", sub = "5 cijfers van 1 tot en met 7, dubbele mogen", len = 5, max = 7, double = true, turns = 9 },
}

--- Goed op de goede plek, en goed maar op een andere plek.
function M.score(code, guess)
    local right, a, b = 0, {}, {}
    for i = 1, #code do
        if code[i] == guess[i] then right = right + 1
        else a[code[i]] = (a[code[i]] or 0) + 1; b[guess[i]] = (b[guess[i]] or 0) + 1 end
    end
    local near = 0
    for d, n in pairs(a) do near = near + math.min(n, b[d] or 0) end
    return right, near
end

function M.all(level)
    local L = M.LEVELS[level]
    local out, cur = {}, {}
    local function go(i)
        if i > L.len then local t = {} for k = 1, L.len do t[k] = cur[k] end out[#out + 1] = t return end
        for d = 1, L.max do
            local ok = true
            if not L.double then for k = 1, i - 1 do if cur[k] == d then ok = false end end end
            if ok then cur[i] = d; go(i + 1) end
        end
    end
    go(1)
    return out
end

--- Codes die nog bij alle pogingen passen. rows = { { guess, right, near } }
function M.possible(level, rows)
    local list = M.all(level)
    for _, r in ipairs(rows) do
        local keep = {}
        for _, c in ipairs(list) do
            local x, y = M.score(c, r.guess)
            if x == r.right and y == r.near then keep[#keep + 1] = c end
        end
        list = keep
    end
    return list
end

--- Met welke eerdere poging botst deze gok? nil als hij nog de code had kunnen zijn.
function M.clash(rows, guess)
    for i, r in ipairs(rows) do
        local x, y = M.score(guess, r.guess)
        if x ~= r.right or y ~= r.near then return i, x, y end
    end
end

function M.new(level)
    local L = M.LEVELS[level] or M.LEVELS[1]
    local code = {}
    if L.double then for i = 1, L.len do code[i] = math.random(L.max) end
    else local d = shuffle(range(L.max)); for i = 1, L.len do code[i] = d[i] end end
    return { level = level, code = code, rows = {}, cur = {} }
end

--- Een gok die zoveel mogelijk wegstreept: uit een steekproef van wat nog kan, de beste verdeling.
function M.suggest(level, rows)
    local list = M.possible(level, rows)
    if #list <= 2 then return list[1], #list end
    local pool, probe = {}, {}
    for _, i in ipairs(shuffle(range(#list))) do
        if #pool < 30 then pool[#pool + 1] = list[i] end
        if #probe < 200 then probe[#probe + 1] = list[i] end
    end
    local best, low
    for _, g in ipairs(pool) do
        local t, worst = {}, 0
        for _, c in ipairs(probe) do local x, y = M.score(c, g); local k = x * 10 + y; t[k] = (t[k] or 0) + 1; if t[k] > worst then worst = t[k] end end
        if not low or worst < low then best, low = g, worst end
    end
    return best, #list
end

-- Vier op een rij --------------------------------------------------------------------------------------
-- Bord: 42 vakjes, rij 1 onderaan. 0 leeg, 1 en 2 de spelers.

local V = {}
B.vier = V
V.COLS, V.ROWS = 7, 6
V.LEVELS = {
    { name = "Makkelijk", sub = "Ziet alleen de volgende zet", depth = 1, slip = 0.2 },
    { name = "Normaal", sub = "Denkt een paar zetten vooruit", depth = 3, slip = 0 },
    { name = "Moeilijk", sub = "Denkt zeven zetten vooruit", depth = 7, slip = 0 },
}

local WINS, WINAT = {}, {}
for c = 1, 42 do WINAT[c] = {} end
for r = 0, 5 do for k = 0, 6 do
    for _, d in ipairs({ { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }) do
        local r2, k2 = r + 3 * d[2], k + 3 * d[1]
        if k2 <= 6 and r2 <= 5 and r2 >= 0 then
            local w = {}
            for i = 0, 3 do w[i + 1] = (r + i * d[2]) * 7 + k + i * d[1] + 1 end
            WINS[#WINS + 1] = w
            for _, c in ipairs(w) do table.insert(WINAT[c], w) end
        end
    end
end end

function V.empty() local b = {} for i = 1, 42 do b[i] = 0 end return b end
--- Het vakje waar een schijf in kolom k terechtkomt, of nil als hij vol is.
function V.drop(b, k) for r = 0, 5 do local c = r * 7 + k; if b[c] == 0 then return c end end end
--- Vier op een rij door vakje c?
function V.won(b, c)
    local p = b[c]
    for _, w in ipairs(WINAT[c]) do
        if b[w[1]] == p and b[w[2]] == p and b[w[3]] == p and b[w[4]] == p then return w end
    end
end
function V.full(b) for k = 1, 7 do if b[35 + k] == 0 then return false end end return true end
local function winCol(b, p)
    for k = 1, 7 do
        local c = V.drop(b, k)
        if c then b[c] = p; local w = V.won(b, c); b[c] = 0; if w then return k end end
    end
end
V.winCol = winCol

local function value(b, me)
    local s = 0
    for _, w in ipairs(WINS) do
        local a, o = 0, 0
        for i = 1, 4 do local x = b[w[i]]; if x == me then a = a + 1 elseif x ~= 0 then o = o + 1 end end
        if o == 0 and a > 0 then s = s + (a == 3 and 30 or a == 2 and 5 or 1)
        elseif a == 0 and o > 0 then s = s - (o == 3 and 30 or o == 2 and 5 or 1) end
    end
    return s
end

local ORDER = { 4, 3, 5, 2, 6, 1, 7 }
local function search(b, me, depth, alpha, beta)
    if V.full(b) then return 0 end
    if depth == 0 then return value(b, me) end
    for _, k in ipairs(ORDER) do
        local c = V.drop(b, k)
        if c then
            b[c] = me
            local s
            if V.won(b, c) then s = 10000 + depth else s = -search(b, 3 - me, depth - 1, -beta, -alpha) end
            b[c] = 0
            if s > alpha then alpha = s end
            if alpha >= beta then break end
        end
    end
    return alpha
end

--- Scores per kolom (nil = vol), voor speler me.
function V.scores(b, me, depth)
    local out = {}
    for k = 1, 7 do
        local c = V.drop(b, k)
        if c then
            b[c] = me
            out[k] = V.won(b, c) and 20000 or -search(b, 3 - me, depth - 1, -30000, 30000)
            b[c] = 0
        end
    end
    return out
end

function V.choose(b, me, level)
    local L = V.LEVELS[level] or V.LEVELS[1]
    local free = {}
    for k = 1, 7 do if V.drop(b, k) then free[#free + 1] = k end end
    if #free == 0 then return nil end
    if math.random() >= L.slip then
        local w = winCol(b, me) or winCol(b, 3 - me)
        if w then return w end
    end
    if L.depth <= 1 then return free[math.random(#free)] end
    local sc = V.scores(b, me, L.depth)
    local best, top = {}, -math.huge
    for _, k in ipairs(ORDER) do
        if sc[k] then if sc[k] > top then best, top = { k }, sc[k] elseif sc[k] == top then best[#best + 1] = k end end
    end
    return best[math.random(#best)]
end

--- Kort commentaar op de zet van speler me in kolom k (b is de stand ervoor). nil als er niets te zeggen is.
function V.comment(b, me, k)
    local mine = winCol(b, me)
    if mine and mine ~= k then return "Je kon winnen in kolom " .. mine .. "." end
    if mine then return nil end
    local theirs = winCol(b, 3 - me)
    if theirs and theirs ~= k then return "Kolom " .. theirs .. " had je moeten afdekken: daar maakt de ander vier." end
    local c = V.drop(b, k)
    b[c] = me
    local opens = winCol(b, 3 - me)
    local threats = 0
    for j = 1, 7 do local d = V.drop(b, j); if d then b[d] = me; if V.won(b, d) then threats = threats + 1 end b[d] = 0 end end
    b[c] = 0
    if opens and opens == k then return "Let op: door hier te spelen kan de ander er bovenop, en dat is vier op een rij." end
    if threats >= 2 then return "Sterk: je dreigt op twee plekken tegelijk. De ander kan er maar één dichtzetten." end
end

--- Tip met uitleg.
function V.tip(b, me)
    local w = winCol(b, me)
    if w then return w, "Speel kolom " .. w .. ". Dan heb je er vier." end
    local t = winCol(b, 3 - me)
    if t then return t, "Speel kolom " .. t .. ". Anders maakt de ander daar vier." end
    local sc = V.scores(b, me, 6)
    local best, top
    for _, k in ipairs(ORDER) do if sc[k] and (not top or sc[k] > top) then best, top = k, sc[k] end end
    if not best then return nil end
    if top > 5000 then return best, "Speel kolom " .. best .. ". Van hieruit kun je winst afdwingen." end
    if top < -5000 then return best, "Je staat lastig. Kolom " .. best .. " houdt het het langst vol." end
    return best, "Speel kolom " .. best .. ". " .. ((best >= 3 and best <= 5) and "Vanuit het midden maak je de meeste rijtjes." or "Dat komt er het best uit als je zes zetten vooruit denkt.")
end

return B
