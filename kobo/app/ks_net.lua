-- Ophalen via wifi, zonder dat het scherm ooit vastzit.
--
-- KOReader doet alles in één draad: zolang een verzoek loopt, reageert er niets op een tik. Daarom
-- gebeurt elk verzoek hier in een kopie van het programma (een subproces). Intussen loopt het scherm
-- gewoon door. De code die iets ophaalt merkt daar niets van: Net.get wacht en geeft daarna antwoord.
--
-- Er loopt één taak tegelijk. Waar je zelf op tikt gaat voor; werk voor de achtergrond wacht tot je
-- een paar seconden niets aanraakt. Bij slapen, afsluiten of teruggaan naar de Kobo stopt alles meteen.
--
-- Wifi gaat ook op de achtergrond aan, en gaat weer uit als de app hem zelf heeft aangezet en er een
-- minuut lang niets meer via het netwerk is gedaan.

local UIManager = require("ui/uimanager")
local Log = require("ks_log")

local Net = {}

Net.IDLE = os.getenv("KS_TEST") and 0 or 4 -- seconden zonder tikken voor de volgende stap op de achtergrond
Net.LIMIT_FRONT, Net.LIMIT_BACK = 45, 25   -- langer dan dit duurt een verzoek nooit (seconden)
Net.WIFI_WAIT = 35                         -- zo lang mag verbinden duren
Net.OFF_AFTER = 60                         -- wifi uit na zoveel seconden zonder netwerk

local weTurnedOn = false
local connecting = false
local queue, cur, sides = {}, nil, {}
local paused -- de Kobo slaapt: niets starten (de tekst is de melding)
local byCo = setmetatable({}, { __mode = "k" })
local ctx -- de taak die nu aan de beurt is (ook tijdens onFail)

local function now() local t = require("ui/time"); return t.to_s(t.now()) end
local function NM() return require("ui/network/manager") end

function Net.isOn()
    local ok, on = pcall(function() return NM():isWifiOn() end)
    return ok and on and true or false
end

local function connected()
    local ok, v = pcall(function() local nm = NM(); return nm:isWifiOn() and nm:isConnected() end)
    return ok and v and true or false
end

-- Het verzoek zelf ------------------------------------------------------------------

--- Geeft (http-code, inhoud) of (nil, foutmelding).
local function direct(method, url, headers, body, back)
    local http = require("socket.http")
    local ltn12 = require("ltn12")
    local socket = require("socket")
    local socketutil = require("socketutil")
    local sink = {}
    -- op de achtergrond korter wachten op een trage server (5 sec per blok, 15 in totaal)
    if back then socketutil:set_timeout(5, 15)
    else socketutil:set_timeout(socketutil.LARGE_BLOCK_TIMEOUT, socketutil.LARGE_TOTAL_TIMEOUT) end
    local req = { url = url, method = method, sink = ltn12.sink.table(sink), headers = {} }
    for k, v in pairs(headers or {}) do req.headers[k] = v end
    if body then
        req.source = ltn12.source.string(body)
        req.headers["Content-Length"] = tostring(#body)
    end
    local ok, code = pcall(function() return socket.skip(1, http.request(req)) end)
    socketutil:reset_timeout()
    if not ok then return nil, "Verbinding mislukt." end
    if type(code) ~= "number" then return nil, "Geen verbinding (" .. tostring(code) .. ")." end
    return code, table.concat(sink)
end

local forker
local function fork()
    if forker == nil then
        local ok, u = pcall(require, "ffi/util")
        forker = ok and type(u) == "table" and u.runInSubProcess and u.readAllFromFD and u.writeToFD
            and u.getNonBlockingReadSize and u.isSubProcessDone and u.terminateSubProcess and u or false
    end
    return forker
end

--- Een klaar of afgebroken subproces opruimen, zonder erop te wachten.
local function reap(pid, tries)
    local F = fork()
    tries = tries or 0
    if F.isSubProcessDone(pid) or tries > 20 then return end
    if tries == 4 then F.terminateSubProcess(pid) end
    UIManager:scheduleIn(0.5, function() reap(pid, tries + 1) end)
end

local function killChild(job)
    if not job.pid then return end
    local F, pid = fork(), job.pid
    pcall(F.terminateSubProcess, pid)
    if job.fd then pcall(function() require("ffi").C.close(job.fd) end) end
    job.pid, job.fd = nil, nil
    reap(pid)
end

--- Even niets aangeraakt, en niet aan het lezen in een boek?
local function idle(sec)
    local Sys = package.loaded["ks_system"]
    if type(Sys) ~= "table" then return true end
    if Sys.reading and Sys.reading() then return false end
    return not Sys.idleFor or Sys.idleFor() >= (sec or Net.IDLE)
end

--- Laat work() lopen in een subproces en wacht op de tekst die het teruggeeft. Het scherm blijft werken.
--- Geeft de tekst, of nil als het te lang duurt of misgaat. Geeft false als een subproces hier niet kan.
local function inChild(job, work, limit)
    local F = fork()
    if not F then return false end
    local pid, fd = F.runInSubProcess(function(_, wfd)
        F.writeToFD(wfd, work() or "", true)
    end, true)
    if not pid then return false end
    job.pid, job.fd = pid, fd
    local t0, nap = now(), 0.05
    while true do
        coroutine.yield(nap)
        local size = F.getNonBlockingReadSize(fd)
        if (size and size > 0) or F.isSubProcessDone(pid) then break end
        local waited = now() - t0
        if waited > limit then
            killChild(job)
            return nil, "Duurde te lang."
        end
        nap = waited < 2 and 0.1 or 0.25
    end
    local data = F.readAllFromFD(fd)
    job.pid, job.fd = nil, nil
    reap(pid)
    return data
end

--- Eén verzoek vanuit een taak.
local function forked(job, method, url, headers, body)
    -- alvast laden, dan hoeft niet elk subproces dat opnieuw te doen
    pcall(require, "socket.http"); pcall(require, "ssl.https"); pcall(require, "socketutil")
    local data, err = inChild(job, function()
        local code, text = direct(method, url, headers, body, job.back)
        return tostring(code or 0) .. "\n" .. (text or "")
    end, job.back and Net.LIMIT_BACK or Net.LIMIT_FRONT)
    if data == false then return direct(method, url, headers, body, job.back) end
    if data == nil then return nil, err end
    local nl = data:find("\n", 1, true)
    local code = nl and tonumber(data:sub(1, nl - 1))
    if not code then return nil, "Verbinding mislukt." end
    -- het verwerken kost ook tijd: op de achtergrond pas als je even niets doet
    if job.back and not job.now then while not idle() do coroutine.yield(0.5) end end
    if code == 0 then return nil, data:sub(nl + 1) end
    return code, data:sub(nl + 1)
end

local freshUntil = 0 -- wifi is net aan: het eerste verzoek mag één keer opnieuw
local function transfer(method, url, headers, body)
    local co = coroutine.running()
    local job = co and byCo[co]
    if not job then return direct(method, url, headers, body, false) end
    if job.dead then return nil, "Gestopt." end
    local code, text = forked(job, method, url, headers, body)
    if not code and now() < freshUntil and method == "GET" then
        freshUntil = 0
        coroutine.yield(2)
        return forked(job, method, url, headers, body)
    end
    return code, text
end

--- Haal een url op. headers is optioneel. Geeft (true, inhoud) of (false, foutmelding, code).
function Net.get(url, headers)
    local code, text = transfer("GET", url, headers)
    if not code then return false, text end
    if code ~= 200 then return false, "Ophalen mislukt (" .. code .. ").", code end
    return true, text
end

--- Algemeen verzoek (POST, PATCH...). body is een string. Geeft (true, inhoud, code) bij 2xx.
function Net.request(method, url, headers, body)
    local code, text = transfer(method, url, headers, body)
    if not code then return false, text end
    if code < 200 or code >= 300 then return false, text ~= "" and text or ("Fout " .. code), code end
    return true, text, code
end

-- Wifi --------------------------------------------------------------------------------

local function off()
    connecting = false
    weTurnedOn = false
    pcall(function() NM():disableWifi(nil, false) end)
end

local function turnOffLater()
    if not weTurnedOn then return end
    local Sys = package.loaded["ks_system"]
    local touched = type(Sys) == "table" and Sys.idleFor and Sys.idleFor() < Net.IDLE
    -- uitzetten kost een seconde of twee: niet terwijl je net tikt
    -- (werk dat alleen nog in de rij staat, bijvoorbeeld omdat je een boek leest, zet wifi straks zelf weer aan)
    if cur or touched then return UIManager:scheduleIn(10, turnOffLater) end
    off()
end

--- Er is net iets met het netwerk gedaan: wifi nog even laten staan.
function Net.touch()
    UIManager:unschedule(turnOffLater)
    if weTurnedOn then UIManager:scheduleIn(Net.OFF_AFTER, turnOffLater) end
end

--- Is er al een route naar buiten? Wifi kan 'verbonden' zijn terwijl het adres nog moet komen. Stuurt niets.
local function routed()
    local ok, v = pcall(function()
        local s = require("socket").udp()
        local r = s:setpeername("203.0.113.1", "53")
        s:close()
        return r ~= nil
    end)
    return not ok or v
end

--- Manier 1: op de achtergrond, met de netwerken die de Kobo zelf kent. Het scherm blijft gewoon werken.
local function connectQuietly(nm, t0)
    if not nm.restoreWifiAsync then return false end
    if Net.isOn() then pcall(function() nm:disableWifi(nil, false) end) end -- aan zonder verbinding: opnieuw beginnen
    weTurnedOn, connecting = true, true
    local t1 = now()
    pcall(function() nm:restoreWifiAsync() end)
    repeat
        coroutine.yield(0.5)
        local waited = now() - t1
    until (connected() and (routed() or waited > 20)) or waited > Net.WIFI_WAIT
    connecting = false
    if not connected() then
        pcall(function() nm:disableWifi(nil, false) end)
        return false
    end
    pcall(function() nm:queryNetworkState() end)
    local Store = require("ks_store")
    Store.set("wifi.async", true)
    Store.set("wifi.sync", nil)
    freshUntil = now() + 15
    Log.add(("wifi aan na %d s"):format(now() - t0))
    return true
end

--- Manier 2: de gewone manier van KOReader. Die kent ook netwerken die je daar hebt ingesteld, maar houdt
--- het scherm even bezet.
local function connectViaKOReader(nm, t0)
    weTurnedOn, connecting = true, true
    local t1 = now()
    local ok, res = pcall(function() return nm:turnOnWifiAndWaitForConnection() end)
    while ok and res ~= false and not connected() and now() - t1 < Net.WIFI_WAIT do coroutine.yield(0.5) end
    connecting = false
    if not connected() then return false end
    -- de komende drie dagen meteen zo, dat scheelt wachten
    if nm.restoreWifiAsync then require("ks_store").set("wifi.sync", os.time() + 3 * 86400) end
    Log.add(("wifi aan via KOReader na %d s"):format(now() - t0))
    return true
end

--- Zorgt voor verbinding, binnen een taak. Geeft true, of false met een melding.
local function connect(job)
    if os.getenv("KEES_STUDY_NO_WIFI_CHECK") then return true end -- alleen voor tests op de computer
    if connected() then return true end
    local Store = require("ks_store")
    local nm, t0 = NM(), now()
    if (tonumber(Store.get("wifi.sync")) or 0) > os.time() then
        -- de laatste keer lukte het alleen via manier 2
        if connectViaKOReader(nm, t0) or connectQuietly(nm, t0) then return true end
    else
        if connectQuietly(nm, t0) then return true end
        -- manier 2 alleen als manier 1 op deze Kobo nog nooit heeft gewerkt, of als je er zelf op wacht en
        -- KOReader eigen netwerken heeft
        local own = false
        pcall(function() own = next(nm:getAllSavedNetworks().data or {}) ~= nil end)
        if (not Store.get("wifi.async") or (own and not job.back)) and connectViaKOReader(nm, t0) then return true end
    end
    off()
    Log.add("wifi: geen verbinding")
    return false, "Geen verbinding. Is er een netwerk in de buurt dat je Kobo kent?"
end

-- Taken -------------------------------------------------------------------------------

local kick

--- Melding als er niemand anders naar luistert: in de statusbalk.
local function say(msg)
    local Sys = package.loaded["ks_system"]
    if type(Sys) == "table" and Sys.say then Sys.say(msg) end
end

local function fail(job, msg)
    if job.told then return end
    job.told = true
    local f = job.onFail
    if job.group then
        if job.group.told then return end
        job.group.told = true
        f = job.group.onFail
    end
    local prev = ctx
    ctx = job
    if f then
        local ok, err = pcall(f, msg)
        if not ok then Log.fail("melding", err) end
    elseif not job.back then
        say(msg)
    end
    ctx = prev
end

local function over(job)
    byCo[job.co] = nil
    sides[job] = nil
    if cur == job then cur = nil end
    if not job.dead then
        Net.touch()
        -- even ademen tussen twee taken, zodat een tik er altijd tussen kan
        if #queue > 0 then UIManager:scheduleIn(0.05, kick) end
    end
end

local function resume(job)
    if job.dead then return end
    local prev = ctx
    ctx = job
    local ok, nap = coroutine.resume(job.co)
    ctx = prev
    if not ok then
        Log.fail(job.name or "ophalen", debug.traceback(job.co, tostring(nap)))
        killChild(job)
        over(job)
        return fail(job, "Er ging iets mis bij het ophalen.")
    end
    if coroutine.status(job.co) == "dead" then return over(job) end
    if job.dead then return end -- tijdens deze stap gestopt
    UIManager:scheduleIn(type(nap) == "number" and nap or 0.1, job.wake)
end

local function start(job)
    if not job.side then cur = job end
    job.wake = function() resume(job) end
    job.co = coroutine.create(function()
        if not job.side then
            local ok, msg = connect(job)
            if not ok then
                -- geen verbinding: de rest van dezelfde ronde hoeft het ook niet te proberen
                if job.group then
                    for i = #queue, 1, -1 do if queue[i].group == job.group then table.remove(queue, i) end end
                end
                return fail(job, msg)
            end
        end
        if job.step then
            -- stap van de achtergrond: geeft true terug als hij nog een keer wil
            if job.fn() == true and not job.dead then
                table.insert(queue, 1, { name = job.name, fn = job.fn, step = true, back = job.back, now = job.now, group = job.group, here = job.here })
            end
        else
            job.fn()
        end
    end)
    byCo[job.co] = job
    resume(job)
end

kick = function()
    UIManager:unschedule(kick)
    if paused or cur or #queue == 0 then return end
    -- waar je zelf op wacht gaat voor
    local pick = 1
    for i, j in ipairs(queue) do if not j.back or j.now then pick = i break end end
    local job = queue[pick]
    if job.back and not job.now and not idle() then
        UIManager:scheduleIn(1, kick)
        return
    end
    table.remove(queue, pick)
    start(job)
end

--- De taak die nu bezig is (voor ks_main: een taak mag alleen het scherm veranderen waar hij vandaan komt).
function Net.job() return ctx end
--- Waar staat de gebruiker nu? Gezet door ks_main.
Net.where = nil

--- Bezig met ophalen, of staat er nog iets klaar?
function Net.busy() return cur ~= nil or #queue > 0 end
--- Loopt er op dit moment echt iets?
function Net.active() return cur ~= nil end

--- Zorgt voor wifi en voert daarna callback uit. Daarin kun je gewoon Net.get gebruiken.
--- opts.onFail(msg): als er geen verbinding komt of als het wordt afgebroken.
function Net.online(callback, opts)
    opts = opts or {}
    local co = coroutine.running()
    if co and byCo[co] then return callback() end -- we zitten al in een taak
    local job = { name = opts.name, fn = callback, onFail = opts.onFail, here = Net.where and Net.where() }
    if paused then return fail(job, paused) end
    table.insert(queue, job)
    UIManager:unschedule(turnOffLater)
    kick()
end

--- Taken uitvoeren in kleine stappen. jobs = { { name, fn, now }, ... }.
--- fn() geeft true terug als hij nog een stap wil (bijvoorbeeld het volgende bericht ophalen).
--- now = true: niet wachten tot je niets aanraakt (iets waar je zelf op wacht).
--- opts.front: vooraan in de rij. opts.onFail(msg).
function Net.background(jobs, opts)
    opts = opts or {}
    local group = { onFail = opts.onFail }
    if paused then return fail({ back = true, group = group }, paused) end
    local here = opts.front and Net.where and Net.where() or nil
    for i, j in ipairs(jobs) do
        local job = { name = j.name, fn = j.fn, now = j.now, step = true, back = true, group = group, here = here }
        if opts.front then table.insert(queue, i, job) else queue[#queue + 1] = job end
    end
    kick()
end

--- Los van de rij, voor iets dat blijft kijken terwijl de rest doorgaat (koppelen met je telefoon).
--- Wifi moet al aan staan.
function Net.side(fn, opts)
    local job = { name = opts and opts.name, fn = fn, side = true, onFail = opts and opts.onFail, here = Net.where and Net.where() }
    if paused then return fail(job, paused) end
    sides[job] = true
    start(job)
end

--- Zwaar rekenwerk (de schaakcomputer) naast het scherm laten lopen. work() geeft een tekst terug, cb(tekst)
--- krijgt hem. opts.onFail(msg) als het wordt afgebroken.
function Net.compute(work, cb, opts)
    Net.side(function()
        local job = byCo[coroutine.running()]
        local res = inChild(job, work, 60)
        if res == false then res = work() end
        cb(res)
    end, opts)
end

--- Alles stoppen. Met een reden krijgt wie erop wachtte een melding; zonder reden stopt het stil.
function Net.stop(reason)
    UIManager:unschedule(kick)
    UIManager:unschedule(turnOffLater)
    local all = {}
    if cur then all[1] = cur end
    for j in pairs(sides) do all[#all + 1] = j end
    for _, j in ipairs(queue) do all[#all + 1] = j end
    queue, cur, sides = {}, nil, {}
    for _, j in ipairs(all) do
        j.dead = true
        if j.wake then UIManager:unschedule(j.wake) end
        killChild(j)
    end
    if connecting then
        -- midden in het verbinden: script stoppen, anders gaat wifi alsnog aan (slecht voor slapen en afsluiten)
        off()
    elseif weTurnedOn and not Net.isOn() then
        weTurnedOn = false
    end
    if reason then for _, j in ipairs(all) do fail(j, reason) end end
end

--- Voor het slapen: alles stoppen en niets nieuws beginnen tot Net.resume. Ook niet wat net nog stond te
--- wachten: wifi die tijdens het slapen aangaat kan de Kobo laten hangen.
function Net.pause(reason)
    paused = reason or "De Kobo slaapt."
    Net.stop(paused)
end
function Net.resume() paused = nil end

--- Wifi met de hand aan of uit.
function Net.toggle(cb)
    if Net.isOn() then
        Net.stop("Wifi is uitgezet.")
        off()
        if cb then cb() end
    else
        Net.online(function()
            weTurnedOn = false -- zelf aangezet: laten staan
            if cb then cb() end
        end, { onFail = function(m) say(m); if cb then cb() end end })
    end
end

return Net
