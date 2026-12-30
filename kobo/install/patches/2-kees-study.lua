-- Kees Personal: start de eigen app als KOReader is opgestart met KEES_STUDY=1.
-- Zonder die variabele doet dit bestand niets en start KOReader gewoon.
if os.getenv("KEES_STUDY") ~= "1" then return end

local dir = os.getenv("KEES_STUDY_DIR") or "/mnt/onboard/.adds/keesstudy/app"
package.path = dir .. "/?.lua;" .. package.path

local UIManager = require("ui/uimanager")
local Device = require("device")
local logger = require("logger")

local function note(text) pcall(function() require("ks_log").add(text) end) end

--- Netjes weg, zoals KOReader dat zelf ook doet. Wat hier ook misgaat: het programma stopt altijd, en
--- altijd met een geldige code. Anders denkt het startscript dat KOReader is gecrasht en begint het opnieuw.
local function leave(code)
    code = type(code) == "number" and code or 0
    -- niets mag blijven lopen: een vergeten subproces houdt de Kobo of de usb-verbinding bezet
    pcall(function() require("ks_net").stop() end)
    pcall(function() require("ks_store").flush() end)
    local userpatch = require("userpatch")
    pcall(userpatch.applyPatches, userpatch.before_exit)
    local ok, err = pcall(function() Device:exit() end)
    if not ok then
        logger.err("Kees Personal: afsluiten gaf een fout:", err)
        pcall(function() G_reader_settings:flush() end)
    end
    pcall(userpatch.applyPatches, userpatch.on_exit)
    note((ok and "" or "FOUT afsluiten: " .. tostring(err) .. " | ") .. "netjes afgesloten (" .. code .. ")")
    io.stdout:flush()
    io.stderr:flush()
    -- meteen stoppen, zonder eerst nog alles op te ruimen: dat doet de Kobo zelf, en daar kan het niet op misgaan
    pcall(function()
        local ffi = require("ffi")
        pcall(ffi.cdef, "void _exit(int);")
        ffi.C._exit(code)
    end)
    os.exit(code, false)
end

--- Start de app na een update niet, dan één keer de vorige versie terugzetten (die staat in app/.backup).
local function rollback()
    local base = dir .. "/.backup"
    local function read(p) local f = io.open(p, "rb"); if not f then return nil end local d = f:read("*a"); f:close(); return d end
    local list = read(base .. "/files.txt")
    if not list then return false end
    local data = require("datastorage"):getDataDir()
    for kind, p in list:gmatch("(%a+) ([^\n]+)\n") do
        local to = dir .. "/" .. p
        if p:sub(1, 8) == "patches/" then to = data .. "/" .. p
        elseif p:sub(1, 3) == "nm/" then to = "/mnt/onboard/.adds/" .. p end
        if kind == "old" then
            local d = read(base .. "/files/" .. p)
            local f = d and io.open(to, "wb")
            if f then f:write(d); f:close() end
        elseif kind == "new" then os.remove(to) end
    end
    local v = read(base .. "/version.txt")
    local f = v and io.open(dir .. "/version.txt", "wb")
    if f then f:write(v); f:close() end
    -- maar één keer: daarna is er geen vorige versie meer
    os.rename(base .. "/files.txt", base .. "/files-teruggezet.txt")
    return true
end

math.randomseed(os.time())
local ok, err = xpcall(function() require("ks_main").run(dir) end, debug.traceback)
if not ok then
    logger.err("Kees Personal kon niet starten:", err)
    note("FOUT starten: " .. tostring(err))
    local okR, back = pcall(rollback)
    if okR and back then
        note("vorige versie teruggezet")
        leave(85) -- opnieuw starten, nu met de vorige versie
    end
    local InfoMessage = require("ui/widget/infomessage")
    UIManager:show(InfoMessage:new{ text = "Kees Personal kon niet starten:\n" .. tostring(err) })
    return -- KOReader start daarna op de gewone manier
end

-- Een onverwachte fout ergens in de app sloot KOReader vroeger af, met een bom in beeld. Nu komt hij in
-- het logboek en gaat de app gewoon verder. Alleen als het achter elkaar misgaat, start de app opnieuw.
local fails, last, code = 0, 0, nil
while true do
    local good, res = xpcall(function() return UIManager:run() end, debug.traceback)
    if good then code = res break end
    fails = os.time() - last <= 10 and fails + 1 or 1
    last = os.time()
    logger.err("Kees Personal fout:", res)
    note("FOUT algemeen: " .. tostring(res))
    if fails >= 5 then code = 85 break end
    pcall(function() require("ks_main").recover() end)
end
leave(code)
