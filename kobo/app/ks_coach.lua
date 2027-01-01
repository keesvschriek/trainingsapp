-- De schaakcoach: legt zetten uit in gewone woorden. Wat doet een zet, wat kost een fout, wat was beter?
-- Alleen rekenwerk, geen scherm; loopt via Net.compute naast de app.

local AI = require("ks_ai")
local C = require("ks_chess")

local K = {}

local VAL = { p = 100, n = 300, b = 310, r = 500, q = 900, k = 10000 }
local ART = { k = "de", q = "de", r = "de", b = "de", n = "het", p = "de" }

-- Wie er praat: "mine" is het stuk van wie zet, "theirs" dat van de ander.
local function the(kind) return ART[kind] .. " " .. C.NAMES[kind] end
K.JIJ = { mine = function(k) return "je " .. C.NAMES[k] end, theirs = the }      -- jij doet de zet
K.ANDER = { mine = function(k) return "zijn " .. C.NAMES[k] end, theirs = function(k) return "je " .. C.NAMES[k] end } -- de ander zet, tegen jou
K.NEUTRAAL = { mine = function(k) return "zijn " .. C.NAMES[k] end, theirs = the } -- twee spelers

local function other(c) return c == "w" and "b" or "w" end

--- Dezelfde stand, maar nu is de ander aan zet (om te zien wat er dreigt).
local function passed(s)
    return { board = s.board, turn = other(s.turn), castle = "-", ep = nil, half = 0, full = s.full, kw = s.kw, kb = s.kb }
end

--- Wat wint de partij aan zet minstens als hij op dit veld gaat slaan (en er teruggeslagen wordt)?
local function gain(s, sq)
    local victim = s.board[sq]
    if not victim then return 0 end
    local who, least
    for _, m in ipairs(C.legal(s)) do
        if m.to == sq then
            local v = VAL[s.board[m.from]:lower()]
            if not least or v < least then who, least = m, v end
        end
    end
    if not who then return 0 end
    return math.max(0, VAL[victim:lower()] - gain(C.make(s, who), sq))
end
K.gain = gain

--- Stukken van kleur col die de ander (aan zet in s) kan winnen: { [veld] = winst }.
local function loose(s, col)
    local out, targets = {}, {}
    for _, m in ipairs(C.legal(s)) do if s.board[m.to] then targets[m.to] = true end end
    for sq in pairs(targets) do
        local p = s.board[sq]
        if C.color_of(p) == col and p:lower() ~= "k" then
            local g = gain(s, sq)
            if g >= 100 then out[sq] = g end
        end
    end
    return out
end

local function mateMove(s)
    for _, m in ipairs(C.legal(s)) do if C.status(C.make(s, m)) == "mate" then return m end end
end
K.mateMove = mateMove

local function material(s)
    local t = 0
    for sq = 1, 64 do local p = s.board[sq]; if p and p:lower() ~= "p" and p:lower() ~= "k" then t = t + VAL[p:lower()] end end
    return t
end

local function fileOf(sq) return (sq - 1) % 8 end
local function rankOf(sq) return math.floor((sq - 1) / 8) end

local function isPassed(s, sq, white)
    local f, r = fileOf(sq), rankOf(sq)
    for i = 1, 64 do
        local p = s.board[i]
        if p == (white and "p" or "P") and math.abs(fileOf(i) - f) <= 1 then
            if white and rankOf(i) > r or (not white and rankOf(i) < r) then return false end
        end
    end
    return true
end

local function openFile(s, sq)
    for i = 1, 64 do if s.board[i] and s.board[i]:lower() == "p" and fileOf(i) == fileOf(sq) then return false end end
    return true
end

--- Kijkt langs de lijnen van een lang stuk: staat er een stuk van de ander met iets belangrijkers erachter?
local DIRS = { r = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }, b = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } }
DIRS.q = { DIRS.r[1], DIRS.r[2], DIRS.r[3], DIRS.r[4], DIRS.b[1], DIRS.b[2], DIRS.b[3], DIRS.b[4] }
local function line(s, sq, kind, them)
    for _, d in ipairs(DIRS[kind] or {}) do
        local f, r, first = fileOf(sq) + d[1], rankOf(sq) + d[2], nil
        while f >= 0 and f <= 7 and r >= 0 and r <= 7 do
            local i = r * 8 + f + 1
            local p = s.board[i]
            if p then
                if C.color_of(p) ~= them then break end
                if not first then first = { sq = i, k = p:lower() }
                else
                    local second = { sq = i, k = p:lower() }
                    if first.k == "k" and second.k ~= "p" then return "spies", first, second end
                    if first.k ~= "k" and first.k ~= "p" and VAL[second.k] > VAL[first.k] + 150 then return "penning", first, second end
                    break
                end
            end
            f, r = f + d[1], r + d[2]
        end
    end
end

--- Wat doet zet m in stand s? Lijst van { soort, tekst }, het belangrijkste eerst.
function K.reasons(s, m, v)
    local me, them = s.turn, other(s.turn)
    local p = s.board[m.from]
    local kind = p:lower()
    local white = me == "w"
    local n = C.make(s, m)
    local st = C.status(n)
    local out = {}
    local function add(soort, tekst) out[#out + 1] = { soort = soort, tekst = tekst } end
    if st == "mate" then add("mat", "is schaakmat") return out end

    local now = m.promo and m.promo:lower() or kind
    local back = gain(n, m.to)          -- wat de ander terugwint op het veld waar je heen gaat
    local safe = back < 100
    local victim = s.board[m.to] and s.board[m.to]:lower() or (m.flag == "ep" and "p") or nil
    local flip = passed(n)

    if m.promo then add("promotie", "maakt van de pion een " .. C.NAMES[now]) end
    if victim then
        local net = VAL[victim] - back
        if net >= 90 then
            add("winst", "wint " .. v.theirs(victim) .. " op " .. C.name(m.to) .. ((back >= 100 and kind ~= "k") and (" voor " .. v.mine(kind)) or ""))
        elseif net > -60 then
            add("ruil", "ruilt " .. v.mine(kind) .. " tegen " .. v.theirs(victim))
        else
            add("offer", "offert " .. v.mine(kind) .. " om er meer voor terug te krijgen")
        end
    elseif back >= 200 and not m.promo then
        add("offer", "offert " .. v.mine(kind) .. " om er meer voor terug te krijgen")
    end

    -- vanaf het nieuwe veld: wat valt dit stuk aan?
    local hits = {}
    if safe then
        for _, x in ipairs(C.legal(flip, m.to)) do
            local t = flip.board[x.to]
            if t then
                local k = t:lower()
                if k == "k" or VAL[k] > VAL[now] + 50 or gain(flip, x.to) >= 100 then hits[#hits + 1] = { sq = x.to, k = k } end
            end
        end
        table.sort(hits, function(a, b) return VAL[a.k] > VAL[b.k] end)
    end
    local check = st == "check"
    if #hits >= 2 then
        add("vork", "valt " .. v.theirs(hits[1].k) .. " en " .. v.theirs(hits[2].k) .. " tegelijk aan (een vork)")
    end
    local soort, a, b = nil, nil, nil
    if safe then soort, a, b = line(n, m.to, now, them) end
    if soort == "penning" then
        add("penning", "zet " .. v.theirs(a.k) .. " op " .. C.name(a.sq) .. " vast, want erachter staat " .. v.theirs(b.k) .. " (een penning)")
    elseif soort == "spies" then
        add("spies", "valt " .. v.theirs("k") .. " aan, met " .. v.theirs(b.k) .. " erachter (een röntgenaanval)")
    end
    local direct = false
    for _, x in ipairs(C.legal(flip, m.to)) do if flip.board[x.to] and flip.board[x.to]:lower() == "k" then direct = true end end
    if check and not direct and hits[1] then
        add("aftrek", "geeft aftrekschaak en valt tegelijk " .. v.theirs(hits[1].k) .. " aan")
        hits = {}
    elseif check and #hits < 2 and soort ~= "spies" then
        add("schaak", direct and "geeft schaak" or "geeft aftrekschaak")
    end

    -- verdedigen: wat hing er eerst, en nu niet meer? (niet te zien als je schaak staat)
    if C.inCheck(s) then
        if kind == "k" and m.flag ~= "castle" then add("veilig", "haalt " .. v.mine("k") .. " uit het schaak")
        elseif not victim then add("veilig", "zet iets tussen het schaak") end
    else
        local threat = passed(s)
        if mateMove(threat) and not mateMove(n) then add("verdedigt", "voorkomt mat") end
        local before, after = loose(threat, me), loose(n, me)
        if before[m.from] and not after[m.to] and not victim then
            add("veilig", "brengt " .. v.mine(kind) .. " in veiligheid")
        end
        for sq, g in pairs(before) do
            if sq ~= m.from and not after[sq] and g >= 100 and n.board[sq] then
                add("verdedigt", "beschermt " .. v.mine(s.board[sq]:lower()) .. " op " .. C.name(sq))
                break
            end
        end
    end
    if #hits == 1 and hits[1].k ~= "k" and not soort then
        add("aanval", "valt " .. v.theirs(hits[1].k) .. " op " .. C.name(hits[1].sq) .. " aan")
    end

    if m.flag == "castle" then add("rokade", "brengt " .. v.mine("k") .. " in veiligheid en haalt " .. v.mine("r") .. " erbij") end
    local endgame = material(s) <= 2600
    if s.full <= 15 and not endgame then
        local home = white and 0 or 7
        if (kind == "n" or kind == "b") and rankOf(m.from) == home and rankOf(m.to) ~= home then
            add("ontwikkelt", "brengt " .. v.mine(kind) .. " in het spel")
        elseif kind == "p" and ({ c = true, d = true, e = true })[C.name(m.to):sub(1, 1)] and (rankOf(m.to) == 3 or rankOf(m.to) == 4) and not victim then
            add("midden", "pakt ruimte in het midden")
        end
    end
    if kind == "r" and openFile(s, m.to) and fileOf(m.from) ~= fileOf(m.to) then add("lijn", "zet " .. v.mine("r") .. " op een open lijn, waar hij ver kan kijken") end
    if kind == "p" and not m.promo and endgame and isPassed(n, m.to, white) then add("vrijpion", "duwt een vrijpion verder naar de overkant") end
    if kind == "k" and endgame and m.flag ~= "castle" and not C.inCheck(s) then
        local function mid(sq) return math.abs(fileOf(sq) - 3.5) + math.abs(rankOf(sq) - 3.5) end
        if mid(m.to) < mid(m.from) then add("koning", "haalt " .. v.mine("k") .. " naar het midden; in een eindspel is hij een sterk stuk") end
    end
    return out
end

local BIG = { mat = true, winst = true, vork = true, penning = true, spies = true, promotie = true, aftrek = true }

--- Eén zin: "Dat wint de toren op d8 en geeft schaak."
function K.because(s, m, v, start)
    local r = K.reasons(s, m, v)
    if #r == 0 then return nil end
    local zin = (start or "Dat ") .. r[1].tekst
    if r[2] then zin = zin .. " en " .. r[2].tekst end
    return zin .. ".", BIG[r[1].soort] or false
end

--- "loper c4 naar b3", "korte rokade"
function K.moveText(s, m)
    if m.flag == "castle" then return m.to > m.from and "de korte rokade" or "de lange rokade" end
    return C.NAMES[s.board[m.from]:lower()] .. " " .. C.name(m.from) .. " naar " .. C.name(m.to)
end

local function worth(loss)
    if loss >= 800 then return "ongeveer een dame" end
    if loss >= 450 then return "ongeveer een toren" end
    if loss >= 230 then return "ongeveer een stuk" end
    if loss >= 150 then return "een pion of twee" end
    return "ongeveer een pion"
end

--- Een tip voor wie aan zet is: eerst alleen waar je moet kijken, dan de zet met de reden.
function K.tip(s, budget)
    local m = mateMove(s) or AI.compare(s, nil, budget)
    if not m then return nil end
    local why, big = K.because(s, m, K.JIJ)
    local kind = s.board[m.from]:lower()
    local first
    if C.status(C.make(s, m)) == "mate" then first = "Je kunt mat geven. Zoek een schaak waar de koning niet aan ontsnapt."
    elseif big then first = "Er valt iets te halen. Kijk naar " .. K.JIJ.mine(kind) .. " op " .. C.name(m.from) .. "."
    else first = "Niets dringends. Kijk eens naar " .. K.JIJ.mine(kind) .. " op " .. C.name(m.from) .. "." end
    return { from = m.from, to = m.to, first = first,
        text = "Zet " .. (m.flag == "castle" and (m.to > m.from and "de korte rokade" or "de lange rokade") or ("je " .. K.moveText(s, m))) .. ". "
            .. (why or "Er is geen directe dreiging. Dit geeft je stukken het meeste te doen.") }
end

--- Wat vindt de coach van zet m in stand s? v is de stem van wie zette, tegen de stem van de ander.
--- Geeft { loss, soort = "fout" | "matig" | "goed" | nil, text, best = {from,to}, why }.
function K.feedback(s, m, mine, theirs, budget)
    mine, theirs = mine or K.JIJ, theirs or K.ANDER
    local best, top, got = AI.compare(s, m, budget)
    if not best then return nil end
    local same = best.from == m.from and best.to == m.to
    local loss = same and 0 or math.max(0, top - got)
    local out = { loss = loss, best = { from = best.from, to = best.to }, move = { from = m.from, to = m.to } }
    local n = C.make(s, m)
    local function better()
        local why = K.because(s, best, mine)
        out.why = why
        return "Beter was " .. K.moveText(s, best) .. ". " .. (why or "")
    end
    local M2 = AI.MATE / 2
    if C.status(n) == "mate" then return out end
    if top > M2 and got < M2 then
        out.loss = 1000
        out.soort = "fout"
        out.text = C.status(C.make(s, best)) == "mate" and ("Hier lag mat in één: " .. K.moveText(s, best) .. ".") or ("Hier lag een mat. " .. better())
        out.why = out.why or "Dat is schaakmat."
        return out
    end
    -- al ruim gewonnen of al verloren: dan is een klein verschil niet interessant
    if loss >= 100 and not (got > 700) and not (top < -900 and got > -M2) then
        local reply = mateMove(n) or AI.compare(n, nil, (budget or 1) / 2)
        local rw = reply and K.reasons(n, reply, theirs) or {}
        local big = rw[1] and BIG[rw[1].soort]
        out.soort = loss >= 180 and "fout" or "matig"
        if got < -M2 and reply then
            out.loss = 1000
            out.soort = "fout"
            if C.status(C.make(n, reply)) == "mate" then out.text = "Nu kan de ander mat geven: " .. K.moveText(n, reply) .. ". " .. better()
            else out.text = "Nu kan de ander mat afdwingen, te beginnen met " .. K.moveText(n, reply) .. ". " .. better() end
        elseif big then
            out.text = "Let op: " .. K.moveText(n, reply) .. " " .. rw[1].tekst .. ". " .. better()
        elseif out.soort == "fout" then
            out.text = "Dit kost " .. worth(loss) .. ". " .. better()
        else
            -- een klein verschil zonder duidelijke reden is ruis van de rekenaar, daar leer je niets van
            local b = K.reasons(s, best, mine)[1]
            if b and BIG[b.soort] then out.text = better() else out.soort = nil end
        end
        return out
    end
    if loss <= 20 then
        local why, big = K.because(s, m, mine)
        if big then out.soort = "goed"; out.text = "Goed gezien. " .. why end
    end
    return out
end

return K
