-- Rooster om op te tikken, voor de denkspellen. cell(kolom, rij) geeft per vakje wat erin staat:
--   { text, kind, frac, color, bg, edge = dikke rand, notes = "137", disc = 1 (dicht) | 2 (open), ring = gemarkeerde schijf }

local Blitbuffer = require("ffi/blitbuffer")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local RenderText = require("ui/rendertext")
local UI = require("ks_ui")

local BLACK, WHITE = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
local LINE = Blitbuffer.COLOR_GRAY_B

local Grid = InputContainer:extend{
    cols = 9, rows = 9,
    width = 600,
    group = nil,   -- om de zoveel vakjes een dikke lijn
    cell = nil,
    onTap = nil,
}

function Grid:init()
    self.px = math.floor(self.width / self.cols)
    self.dimen = Geom:new{ x = 0, y = 0, w = self.px * self.cols, h = self.px * self.rows }
    self.ges_events = { TapGrid = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } } }
end
function Grid:getSize() return Geom:new{ w = self.px * self.cols, h = self.px * self.rows } end

function Grid:onTapGrid(_, ges)
    local c = math.floor((ges.pos.x - self.dimen.x) / self.px) + 1
    local r = math.floor((ges.pos.y - self.dimen.y) / self.px) + 1
    if c >= 1 and c <= self.cols and r >= 1 and r <= self.rows and self.onTap then UI.run(self.onTap, c, r) end
    return true
end

local function center(bb, face, text, x, y, w, h, color)
    local m = RenderText:sizeUtf8Text(0, 2000, face, text, true, false)
    RenderText:renderUtf8Text(bb, x + math.floor((w - m.x) / 2), y + math.floor((h - (m.y_top + m.y_bottom)) / 2) + m.y_top, face, text, true, false, color)
end

function Grid:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    Grid.lastPainted = self
    local s = self.px
    local faces = {}
    local function face(kind, frac)
        local key = kind .. frac
        faces[key] = faces[key] or Font:getFace(UI.FACES[kind] or kind, math.max(6, math.floor(UI.unpx(s) * frac)))
        return faces[key]
    end
    local W, H = self.cols * s, self.rows * s
    for r = 1, self.rows do
        for c = 1, self.cols do
            local d = self.cell(c, r) or {}
            local px, py = x + (c - 1) * s, y + (r - 1) * s
            bb:paintRect(px, py, s, s, d.bg or WHITE)
            if d.notes and d.notes ~= "" then
                local t = math.floor(s / 3)
                for ch in d.notes:gmatch("%d") do
                    local n = tonumber(ch)
                    center(bb, face("medium", 0.2), ch, px + ((n - 1) % 3) * t, py + math.floor((n - 1) / 3) * t, t, t, BLACK)
                end
            end
            if d.disc then
                local rr = math.floor(s * 0.38)
                local mx, my = px + math.floor(s / 2), py + math.floor(s / 2)
                if d.disc == 1 then bb:paintCircle(mx, my, rr, BLACK)
                else bb:paintCircle(mx, my, rr, BLACK, math.max(3, math.floor(s / 16))) end
                if d.ring then bb:paintCircle(mx, my, math.floor(s * 0.16), d.disc == 1 and WHITE or BLACK) end
            end
            if d.text and d.text ~= "" then center(bb, face(d.kind or "medium", d.frac or 0.5), d.text, px, py, s, s, d.color or BLACK) end
        end
    end
    for i = 0, self.cols do
        local thick = i == 0 or i == self.cols or (self.group and i % self.group == 0)
        local t = thick and UI.px(2) or 1
        bb:paintRect(x + math.min(i * s, W - t), y, t, H, thick and BLACK or LINE)
    end
    for i = 0, self.rows do
        local thick = i == 0 or i == self.rows or (self.group and i % self.group == 0)
        local t = thick and UI.px(2) or 1
        bb:paintRect(x, y + math.min(i * s, H - t), W, t, thick and BLACK or LINE)
    end
    for r = 1, self.rows do
        for c = 1, self.cols do
            local d = self.cell(c, r) or {}
            if d.edge then bb:paintBorder(x + (c - 1) * s, y + (r - 1) * s, s, s, math.max(4, math.floor(s / 14)), BLACK) end
        end
    end
end

return Grid
