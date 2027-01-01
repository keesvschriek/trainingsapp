-- Test van de denkspellen en de schaakcoach, zonder scherm: luajit brein.lua <map van de app>
package.path = (arg and arg[1] or "kobo/app") .. "/?.lua;" .. package.path
local B = require("ks_brein")
local S, N, M, V = B.sudoku, B.binair, B.code, B.vier
math.randomseed(7)
for level = 1, 3 do
    for _ = 1, 8 do
        local p = S.new(level)
        local n, sol = S.solve(p.given, 2)
        assert(n == 1, "sudoku heeft niet precies één oplossing")
        for c = 1, 81 do assert(sol[c] == p.solution[c]) end
        local _, hard = S.logic(p.given)
        assert((hard > 0) == (level == 3), "sudoku past niet bij het niveau")
        -- met alleen hints op te lossen, en elke hint klopt en heeft een reden
        local cur = {}
        for c = 1, 81 do cur[c] = p.given[c] end
        for _ = 1, 81 do
            local h = S.hint(cur, p.solution)
            if not h then break end
            assert(not h.wrong and p.solution[h.cell] == h.value and not h.text:find("niet uit"))
            cur[h.cell] = h.value
        end
        for c = 1, 81 do assert(cur[c] == p.solution[c]) end
        cur[1] = cur[1] % 9 + 1
        assert(S.hint(cur, p.solution).wrong[1] == 1)

        local q = N.new(level)
        local k = q.n
        assert(N.valid(q.solution, k))
        cur = {}
        for c = 1, k * k do cur[c] = q.given[c] end
        for _ = 1, k * k do
            local h = N.hint(cur, k, q.solution)
            if not h then break end
            assert(not h.wrong and q.solution[h.cell] == h.value and not h.text:find("vooruitkijken"))
            cur[h.cell] = h.value
        end
        for c = 1, k * k do assert(cur[c] == q.solution[c]) end

        local g, rows = M.new(level), {}
        for _ = 1, M.LEVELS[level].turns do
            local c = M.suggest(level, rows)
            assert(not M.clash(rows, c))
            local x, y = M.score(g.code, c)
            rows[#rows + 1] = { guess = c, right = x, near = y }
            if x == #g.code then rows.ok = true break end
        end
        assert(rows.ok, "code niet te kraken binnen de beurten")
    end
end
local a, b = M.score({ 1, 1, 2, 3 }, { 1, 2, 1, 1 })
assert(a == 1 and b == 2)
-- vier op een rij: wint als het kan, houdt tegen als het moet, en het zwaarste niveau wint van het lichtste
local bd = V.empty()
for _, c in ipairs({ 1, 2, 3 }) do bd[c] = 1 end
assert(V.choose(bd, 1, 3) == 4 and V.choose(bd, 2, 3) == 4 and V.tip(bd, 2) == 4)
assert(V.comment(bd, 2, 7):find("afdekken") and V.comment(bd, 1, 7):find("winnen"))
for i = 1, 6 do
    bd = V.empty()
    local p = 1 + i % 2
    while true do
        local k = V.choose(bd, p, p == 1 and 3 or 1)
        local c = V.drop(bd, k)
        bd[c] = p
        if V.won(bd, c) then assert(p == 1, "het zwaarste niveau verloor") break end
        assert(not V.full(bd))
        p = 3 - p
    end
end
-- schaakcoach
local C, K = require("ks_chess"), require("ks_coach")
local function fb(fen, u) local s = C.fromFEN(fen); return K.feedback(s, C.find(s, C.sq(u:sub(1, 2)), C.sq(u:sub(3, 4))), nil, nil, 0.2) end
assert(fb("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4", "h5e5").text:find("mat in één"))
assert(fb("r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3", "g8f6").text:find("mat geven: dame h5 naar f7", 1, true))
assert(fb("r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1", "d5c7").text:find("vork"))
assert(fb("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "e2e4").text == nil)
local s = C.fromFEN("r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQK2R w KQkq - 0 1")
assert(C.san(s, C.find(s, 5, 7)) == "O-O" and C.san(s, C.find(s, C.sq("c4"), C.sq("f7"))) == "Lxf7+")
s = C.fromFEN("4k3/8/8/8/8/8/8/R3K2R w - - 0 1")
assert(C.san(s, C.find(s, C.sq("a1"), C.sq("d1"))) == "Td1" and C.san(C.fromFEN("4k3/8/8/8/R6R/8/8/4K3 w - - 0 1"), { from = C.sq("a4"), to = C.sq("d4") }) == "Tad4")
print("spellogica en coach goed")
