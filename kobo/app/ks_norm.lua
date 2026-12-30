-- Antwoorden vergelijken: hoofdletters, accenten, lidwoorden en kleine tikfouten maken niet uit.
-- Jaartallen moeten wel precies kloppen.

local N = {}

local MAP = { ["á"] = "a", ["à"] = "a", ["ä"] = "a", ["â"] = "a", ["é"] = "e", ["è"] = "e", ["ë"] = "e", ["ê"] = "e", ["í"] = "i", ["ï"] = "i",
    ["ó"] = "o", ["ö"] = "o", ["ô"] = "o", ["ú"] = "u", ["ü"] = "u", ["ç"] = "c", ["ñ"] = "n" }

function N.norm(s)
    s = (s or ""):lower()
    for k, v in pairs(MAP) do s = s:gsub(k, v) end
    s = s:gsub("%b()", ""):gsub("[^%w ]", " "):gsub("^%s*de ", ""):gsub("^%s*het ", ""):gsub("^%s*een ", "")
    s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    return s
end

local function lev(a, b)
    if #a > 40 or #b > 40 then return a == b and 0 or 99 end
    local prev = {}
    for j = 0, #b do prev[j] = j end
    for i = 1, #a do
        local cur = { [0] = i }
        for j = 1, #b do cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a:byte(i) == b:byte(j) and 0 or 1)) end
        prev = cur
    end
    return prev[#b]
end

--- Klopt wat er getypt is met een van de antwoorden?
function N.check(answers, typed)
    local t = N.norm(typed)
    if t == "" then return false end
    for _, o in ipairs(answers) do
        local n = N.norm(o)
        if n == t then return true end
        local y1, y2 = n:match("^(%d+)"), t:match("^(%d+)")
        if y1 then
            -- "44 v.Chr." tegen "44 vc"; 1945 is nooit 1944
            if y1 == y2 and (n:find("v chr") ~= nil) == (t:find("v") ~= nil) then return true end
        elseif lev(n, t) <= (#n >= 10 and 2 or (#n >= 5 and 1 or 0)) then
            return true
        end
    end
    return false
end

return N
