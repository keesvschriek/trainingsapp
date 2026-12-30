-- The Red Hand Files: de brieven van Nick Cave, van theredhandfiles.com.
-- De site heeft geen feed, dus we lezen de gewone pagina's. Per ronde maar een paar verzoeken:
-- de lijst groeit vanzelf aan en de nieuwste brieven staan klaar om zonder wifi te lezen.
-- Teksten blijven alleen op dit apparaat.

local DataStorage = require("datastorage")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")
local UI = require("ks_ui")

local H = {}

H.BASE = os.getenv("KEES_STUDY_RHF_URL") or "https://www.theredhandfiles.com/"
local AGENT = { ["User-Agent"] = "KeesStudy/1.0 (Kobo e-reader, persoonlijk gebruik)" }

-- thema's op basis van de labels die de site zelf aan een brief geeft
local THEMES = {
    { key = "m", name = "Muziek", tags = "music songwriting song songs lyrics lyric-writing songwriter bad-seeds the-bad-seeds warren warren-ellis performance live-shows live-music concerts tour touring recording ghosteen" },
    { key = "g", name = "Geloof", tags = "faith religion spirituality god belief christianity jesus church prayer bible" },
    { key = "f", name = "Filosofie", tags = "philosophy meaning morality ethics existence truth purpose freedom" },
}
local TABS = { "Alles", "Muziek", "Geloof", "Filosofie" }

local function themesOf(tags)
    local have = {}
    for t in tags:gmatch("tag%-([%w%-]+)") do have[t] = true end
    local out = ""
    for _, th in ipairs(THEMES) do
        for t in th.tags:gmatch("%S+") do
            if have[t] then out = out .. th.key; break end
        end
    end
    return out
end

local function themeNames(s)
    local out = {}
    for _, th in ipairs(THEMES) do if (s or ""):find(th.key, 1, true) then out[#out + 1] = th.name end end
    return table.concat(out, ", ")
end

-- Opslag -----------------------------------------------------------------------------------

function H.dir()
    local d = os.getenv("KEES_STUDY_RHF_DIR") or (DataStorage:getSettingsDir() .. "/keesstudy-rhf")
    if lfs.attributes(d, "mode") ~= "directory" then lfs.mkdir(d) end
    return d
end

local function readJSON(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local ok, d = pcall(require("ks_json").decode, f:read("*a"))
    f:close()
    return ok and type(d) == "table" and d or nil
end

local function writeJSON(path, d)
    local f = io.open(path .. ".tmp", "wb")
    if not f then return false end
    f:write(require("ks_json").encode(d))
    f:close()
    return os.rename(path .. ".tmp", path)
end

local cache
function H.data()
    if not cache then cache = readJSON(H.dir() .. "/index.json") or {} end
    cache.items = cache.items or {}
    cache.pages = cache.pages or {}
    return cache
end
local function save() writeJSON(H.dir() .. "/index.json", H.data()) end

local function docPath(slug) return H.dir() .. "/brief-" .. slug .. ".json" end
function H.has(slug) return lfs.attributes(docPath(slug), "mode") == "file" end

-- Pagina's lezen ----------------------------------------------------------------------------

local function plain(s) return (require("ks_news").toText(s)) end

--- Een overzichtspagina: geeft de brieven en het aantal overzichtspagina's.
function H.parseList(html)
    local out = {}
    for art in html:gmatch('<article class="grid%-item.-</article>') do
        local slug = art:match('href="https?://[^/"]+/([%w%-_%%]+)/"')
        local n = art:match("Issue%s*#%s*(%d+)")
        local title = art:match('<h2 class="posts__article%-title">(.-)</h2>')
        if slug and n and title then
            title = plain(title):gsub("%s+", " ")
            out[#out + 1] = { n = tonumber(n), slug = slug, title = title, th = themesOf(art) }
        end
    end
    local last = 1
    for p in html:gmatch("/page/(%d+)/") do last = math.max(last, tonumber(p)) end
    return out, last
end

--- Een brief: geeft de blokken voor het leesscherm en de maand.
function H.parseLetter(html)
    local art = html:match("<article.-</article>")
    if not art then return nil end
    local month = art:match("Issue%s*#%s*%d+%s*/%s*([%a]+%s+%d%d%d%d)")
    local from = art:find('<div class="article">', 1, true)
    if not from then return nil end
    local body = art:sub(from)
    body = body:gsub("<script.-</script>", ""):gsub("<style.-</style>", ""):gsub("<svg.-</svg>", ""):gsub("<!%-%-.-%-%->", "")
    -- alles vanaf de deelknoppen weg
    local share = body:find(">SHARE<", 1, true)
    if share then
        local cut, at = share, body:find("<p[%s>]")
        while at and at < share do cut = at; at = body:find("<p[%s>]", at + 1) end
        body = body:sub(1, cut - 1)
    end
    local blocks = {}
    local KIND = { h1 = "h3", h2 = "h3", h3 = "sub", h4 = "sub", p = "p", li = "li" }
    local pos = 1
    while true do
        local s, e, tag = body:find("<(%w+)[^>]*>", pos)
        if not s then break end
        local kind = KIND[tag]
        local cs, ce = nil, nil
        if kind then cs, ce = body:find("</" .. tag .. ">", e + 1, true) end
        if cs then
            local t = plain(body:sub(e + 1, cs - 1))
            -- harde regeleinden (songteksten, gedichten) blijven aparte regels
            if t ~= "" and t ~= "\194\160" then blocks[#blocks + 1] = { k = kind, t = t } end
            pos = ce + 1
        else
            pos = e + 1
        end
    end
    return blocks, month
end

-- Ophalen ------------------------------------------------------------------------------------

local function get(url) return require("ks_net").get(url, AGENT) end

--- Eén overzichtspagina ophalen en in de lijst verwerken.
function H.fetchList(p)
    local ok, body = get(p == 1 and H.BASE or (H.BASE .. "page/" .. p .. "/"))
    if not ok then return false, body end
    local items, last = H.parseList(body)
    if #items == 0 then return false, "De site ziet er anders uit dan verwacht." end
    local d = H.data()
    local bySlug = {}
    for _, it in ipairs(d.items) do bySlug[it.slug] = it end
    local fresh = 0
    for _, it in ipairs(items) do
        local old = bySlug[it.slug]
        if old then old.n, old.title, old.th = it.n, it.title, it.th
        else d.items[#d.items + 1] = it; bySlug[it.slug] = it; fresh = fresh + 1 end
    end
    table.sort(d.items, function(a, b) return a.n > b.n end)
    d.last = math.max(last, d.last or 1)
    d.pages[tostring(p)] = true
    -- alleen nieuwe brieven op pagina 1: dan schuiven de oudere door, ook pagina 2 nakijken
    if p == 1 then
        d.at = os.time()
        if fresh >= #items then d.pages["2"] = nil end
    end
    save()
    return true, fresh
end

--- De eerstvolgende overzichtspagina die nog niet binnen is.
function H.missingPage()
    local d = H.data()
    for p = 2, d.last or 1 do if not d.pages[tostring(p)] then return p end end
end

function H.fetchLetter(it)
    local ok, body = get(H.BASE .. it.slug .. "/")
    if not ok then return false, body end
    local blocks, month = H.parseLetter(body)
    if not blocks or #blocks == 0 then return false, "Kon deze brief niet lezen." end
    local sub = "Issue #" .. it.n .. (month and (" · " .. month) or "")
    table.insert(blocks, 1, { k = "sub", t = sub })
    blocks[#blocks + 1] = { k = "small", t = "Nick Cave, The Red Hand Files · theredhandfiles.com" }
    if not writeJSON(docPath(it.slug), { id = "rhf-" .. it.slug, title = it.title, kind = "The Red Hand Files", nocards = true, blocks = blocks }) then
        return false, "Kon niet opslaan."
    end
    return true
end

function H.due() local at = H.data().at; return not at or os.time() - at > 6 * 3600 or H.missingPage() ~= nil end

--- Voor de ophaalronde: per stap één verzoek. Nieuwste lijst, één oudere pagina, hooguit twee brieven.
function H.stepper()
    local step, letters = 0, 0
    return function()
        step = step + 1
        local d = H.data()
        if step == 1 then
            if not d.at or os.time() - d.at > 6 * 3600 then return (H.fetchList(1)) end
            return true
        end
        if step == 2 then
            local p = H.missingPage()
            if p then H.fetchList(p) end
            return true
        end
        -- de nieuwste drie alvast klaarzetten
        for i = 1, math.min(3, #d.items) do
            if not H.has(d.items[i].slug) then
                letters = letters + 1
                local ok = H.fetchLetter(d.items[i])
                return ok and letters < 2
            end
        end
        return false
    end
end

-- Schermen -----------------------------------------------------------------------------------

local function readSet() return H.data().read or {} end

--- Eerste ongelezen brief die al op de Kobo staat.
function H.nextUnread()
    local read = readSet()
    for _, it in ipairs(H.data().items) do if not read[it.slug] and H.has(it.slug) then return it end end
end
function H.bySlug(slug) for _, it in ipairs(H.data().items) do if it.slug == slug then return it end end end

function H.summary()
    local d = H.data()
    local first = d.items[1]
    if not first then return "Brieven van Nick Cave" end
    return (readSet()[first.slug] and "" or "Nieuw · ") .. "#" .. first.n .. " " .. first.title
end

local function openDoc(app, it)
    local doc = readJSON(docPath(it.slug))
    if not doc then return false end
    local d = H.data()
    d.read = d.read or {}
    d.read[it.slug] = true
    save()
    app.rhfMsg = nil
    pcall(function() require("ks_avond").setLastRead({ kind = "rhf", slug = it.slug, id = doc.id, title = it.title }) end)
    app.rdDoc = doc
    app.rdPages = nil
    app:go(require("ks_reader").page)
    return true
end

function H.open(app, it)
    if H.has(it.slug) and openDoc(app, it) then return end
    app.rhfMsg = "Brief wordt opgehaald..."
    app:refresh()
    local function fail(msg) app.rhfMsg = "Dat lukte niet: " .. tostring(msg); app:refresh() end
    require("ks_net").online(function()
        local ok, err = H.fetchLetter(it)
        if not ok then return fail(err) end
        app.rhfMsg = nil
        if app:mayMove() then openDoc(app, it) end -- intussen ergens anders? Dan staat hij gewoon klaar
    end, { onFail = fail })
end

--- Knop Ophalen: nieuwste lijst plus de volgende oudere pagina.
local function refresh(app)
    app.rhfMsg = "Bezig met ophalen..."
    app:refresh()
    local function fail(msg) app.rhfMsg = "Ophalen mislukt: " .. tostring(msg); app:refresh() end
    UIManager:scheduleIn(0.2, function()
        require("ks_net").online(function()
            local ok, err = H.fetchList(1)
            if not ok then return fail(err) end
            local p = H.missingPage()
            if p then H.fetchList(p) end
            app.rhfMsg = nil
            app:refresh()
        end, { onFail = fail })
    end)
end

function H.page(app)
    local W = UI.INNER()
    local d = H.data()
    local tab = app.rhfTab or 1
    local key = tab > 1 and THEMES[tab - 1].key
    local read = readSet()
    local list = {}
    for _, it in ipairs(d.items) do
        if not key or (it.th or ""):find(key, 1, true) then list[#list + 1] = it end
    end
    local sub = "Nick Cave · " .. #list .. " brieven" .. (H.missingPage() and " · oudere komen er nog bij" or "")
    local items = { UI.header("The Red Hand Files", function() app.rhfTab = nil; app.rhfPg = nil; app.rhfMsg = nil; app:back() end, sub) }
    items[#items + 1] = UI.segmented(TABS, tab, function(i) app.rhfTab = i; app.rhfPg = 1; app:refresh() end)
    items[#items + 1] = UI.vspace(6)
    if app.rhfMsg then items[#items + 1] = UI.text(app.rhfMsg, { size = 17, font = "bold", width = W }) end
    local head = UI.vgroup(items)
    local avail = UI.H() - UI.px(UI.TOPPAD) - head:getSize().h - UI.px(60 + 50)
    local function row(it)
        local info = { "#" .. it.n }
        local names = themeNames(it.th)
        if names ~= "" then info[#info + 1] = names end
        if read[it.slug] then info[#info + 1] = "gelezen" elseif H.has(it.slug) then info[#info + 1] = "offline" end
        return UI.row(it.title, table.concat(info, " · "), "›", function() H.open(app, it) end)
    end
    -- bladzijden opbouwen tot en met de gevraagde; niet alle honderden regels tegelijk maken
    local want = math.max(1, app.rhfPg or 1)
    local i, pg, rows, more = 1, 0, {}, false
    while i <= #list and pg < want do
        pg, rows = pg + 1, {}
        local used = 0
        while i <= #list do
            local r = row(list[i])
            local h = r:getSize().h
            if used + h > avail and #rows > 0 then break end
            rows[#rows + 1] = r
            used, i = used + h, i + 1
        end
        more = i <= #list
    end
    for _, r in ipairs(rows) do items[#items + 1] = r end
    if #list == 0 then
        items[#items + 1] = UI.vspace(20)
        items[#items + 1] = UI.text("Nog niets hier. Tik op Ophalen.", { size = 19, color = UI.INK2, width = W })
    end
    pg = math.max(1, pg)
    local footer = UI.buttonRow({
        { "Ophalen", function() app.rhfPg = 1; refresh(app) end, small = true },
        { "Vorige", function() app.rhfPg = pg - 1; app:refresh() end, small = true, disabled = pg <= 1 },
        { "Verder", function() app.rhfPg = pg + 1; app:refresh() end, small = true, primary = more, disabled = not more },
    })
    return UI.page(UI.vgroup(items), footer)
end

return H
