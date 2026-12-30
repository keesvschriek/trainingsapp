-- Logboek voor storingen: een klein tekstbestand met wat de app deed (gestart, slapen, wakker, wifi, fouten).
-- Loopt de Kobo ooit vast, dan staat na het opnieuw starten in Instellingen, Storingen wat het laatste was.
-- Er komen geen links, wachtwoorden of eigen teksten in.

local DataStorage = require("datastorage")

local Log = {}
Log.MAX = 150 -- regels die bewaard blijven

local function file() return DataStorage:getSettingsDir() .. "/keesstudy-logboek.txt" end

local function readLines()
    local out = {}
    local f = io.open(file(), "rb")
    if not f then return out end
    for l in f:lines() do out[#out + 1] = l end
    f:close()
    return out
end

--- Eén regel erbij, meteen echt naar het geheugen geschreven (anders is hij weg na een harde herstart).
function Log.add(text)
    pcall(function()
        local f = io.open(file(), "ab")
        if not f then return end
        text = tostring(text):gsub("https?://%S+", "(link)"):gsub("[\r\n]+", " | "):sub(1, 700)
        f:write(os.date("%d-%m %H:%M:%S ") .. text .. "\n")
        f:flush()
        pcall(function() require("ffi/util").fsyncOpenedFile(f) end)
        f:close()
    end)
end

--- Een fout: ook in het gewone logboek van KOReader.
function Log.fail(where, err)
    pcall(function() require("logger").warn("Kees Personal fout (" .. where .. "):", err) end)
    Log.add("FOUT " .. where .. ": " .. tostring(err))
end

Log.START, Log.STOP = "gestart", "netjes afgesloten"

--- Bij het starten. Geeft de laatste regel van de vorige keer als die niet netjes is afgesloten.
function Log.begin(version)
    local lines = readLines()
    local last = lines[#lines]
    if #lines > Log.MAX then
        pcall(function()
            local f = io.open(file(), "wb")
            if not f then return end
            f:write(table.concat(lines, "\n", #lines - Log.MAX + 1) .. "\n")
            f:close()
        end)
    end
    local crashed = last ~= nil and not last:find(Log.STOP, 1, true)
    if crashed then Log.add("vorige keer niet netjes afgesloten") end
    Log.add(Log.START .. " " .. tostring(version or ""))
    return crashed and last or nil
end

--- De laatste n regels, nieuwste eerst.
function Log.tail(n)
    local lines, out = readLines(), {}
    for i = #lines, math.max(1, #lines - (n or 20) + 1), -1 do out[#out + 1] = lines[i] end
    return out
end

function Log.text(n)
    local t = Log.tail(n or 60)
    return table.concat(t, "\n")
end

return Log
