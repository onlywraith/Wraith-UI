--[[
    matcha-ui  v1.0.0
    A Drawing-based UI library for Matcha's LuaVM.
    Icon-rail sidebar, player head, colorways, settings tab, configs,
    drag-to-move and a corner resize grip. Icons are Lucide (ISC license).

    Load:
        local src = game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/matcha-ui/refs/heads/main/main.lua")
        loadstring(src)()
        local Library = _G.matchaui
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

if _G.matchaui and _G.matchaui.Unload then
    pcall(_G.matchaui.Unload, _G.matchaui)
end

local Library = {
    Version = "1.0.0",
    -- change YOUR_USER to your GitHub username after uploading the repo
    IconBase = "https://raw.githubusercontent.com/YOUR_USER/matcha-ui/refs/heads/main/icons/",
    CursorOffset = { 0, 0 }, -- nudge if the menu cursor feels off
    Windows = {},
}
Library.__index = Library

local Window, Group, Tab = {}, {}, {}
Window.__index, Group.__index, Tab.__index = Window, Group, Tab

local MIN_W, MIN_H = 640, 480

-- ---------------------------------------------------------------- themes
local Themes = {
    ["Matcha"]      = { accent = {141,181,128}, background = {20,24,26},  group = {28,34,36}, topbar = {22,27,29}, border = {42,50,53}, text = {230,236,232} },
    ["Sakura"]      = { accent = {242,155,184}, background = {26,20,23},  group = {35,27,31}, topbar = {30,23,27}, border = {58,44,50}, text = {240,230,234} },
    ["Deep Sea"]    = { accent = {79,163,209},  background = {15,22,28},  group = {22,33,42}, topbar = {18,27,34}, border = {36,52,64}, text = {226,236,242} },
    ["Ultraviolet"] = { accent = {155,107,255}, background = {20,17,28},  group = {29,24,40}, topbar = {24,20,33}, border = {50,42,70}, text = {236,232,246} },
    ["Amber"]       = { accent = {242,163,60},  background = {24,20,16},  group = {34,28,21}, topbar = {29,24,18}, border = {58,48,36}, text = {242,236,226} },
    ["Monochrome"]  = { accent = {230,230,230}, background = {18,18,18},  group = {27,27,27}, topbar = {22,22,22}, border = {48,48,48}, text = {235,235,235} },
}
local ThemeOrder = { "Matcha", "Sakura", "Deep Sea", "Ultraviolet", "Amber", "Monochrome" }
local ThemeKeys = { "accent", "background", "group", "topbar", "border", "text" }

local KEYS = { RSHIFT = 0xA1, INSERT = 0x2D, DELETE = 0x2E, HOME = 0x24, END = 0x23, RCTRL = 0xA3, F1 = 0x70, F2 = 0x71, F4 = 0x73 }
local KEY_LIST = { "RSHIFT", "INSERT", "DELETE", "HOME", "END", "RCTRL", "F1", "F2", "F4" }
local FONT_LIST = { "UI", "System", "SystemBold", "Monospace", "Minecraft", "Pixel" }

-- z layers
local Z = { edge = 1, bg = 2, panel = 3, panelhi = 4, panelmid = 5, group = 10, group2 = 11, ctrl = 20, ctrl2 = 21, txt = 30, txt2 = 31, pop = 60, poptxt = 61, tip = 70, tiptxt = 71 }

-- ---------------------------------------------------------------- helpers
local function v2(x, y) return Vector2.new(x, y) end
local function clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
local function c3(t)
    return Color3.fromRGB(clamp(math.floor(t[1]), 0, 255), clamp(math.floor(t[2]), 0, 255), clamp(math.floor(t[3]), 0, 255))
end
local function mix(a, b, f)
    return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end
local function inside(m, x, y, w, h) return m.X >= x and m.X <= x + w and m.Y >= y and m.Y <= y + h end
local function copyTheme(t)
    local out = {}
    for _, k in ipairs(ThemeKeys) do out[k] = { t[k][1], t[k][2], t[k][3] } end
    return out
end
local function fontOf(name) return (Drawing.Fonts and (Drawing.Fonts[name] or Drawing.Fonts.UI)) or nil end
local function setvis(w, v)
    w.vis = v
    for i = 1, #w.objs do w.objs[i].Visible = v end
end
local function fire(w)
    if w.callback then pcall(w.callback, w.value) end
end

local iconCache = {}
local function getIcon(name)
    if not name then return nil end
    if iconCache[name] == nil then
        local ok, data = pcall(function() return game:HttpGet(Library.IconBase .. name .. ".png") end)
        iconCache[name] = (ok and type(data) == "string" and #data > 100) and data or false
    end
    return iconCache[name] or nil
end

-- ---------------------------------------------------------------- window object creation
function Window:_mk(owner, class, z, props)
    local d = Drawing.new(class)
    d.Visible = false
    d.ZIndex = z
    for k, v in pairs(props or {}) do d[k] = v end
    self._all[#self._all + 1] = d
    if class == "Text" then self._texts[#self._texts + 1] = d end
    if owner then owner.objs[#owner.objs + 1] = d end
    return d
end

function Window:ApplyTheme(name)
    local base = Themes[name]
    if not base then return end
    self.themeName = name
    self.theme = copyTheme(base)
    local acc = self.theme.accent
    for i, f in ipairs({ "ui_acc_r", "ui_acc_g", "ui_acc_b" }) do
        local w = self.flags and self.flags[f]
        if w then w.value = acc[i] end
    end
end

-- ---------------------------------------------------------------- widgets
local function newWidget(group, o, h)
    local w = { objs = {}, h = h, vis = false, hit = { 0, 0, 0, 0 }, callback = o.callback, flag = o.flag, saveable = o.save ~= false }
    function w:hide() setvis(self, false) end
    function w:OnChanged(fn) self.callback = fn end
    group.widgets[#group.widgets + 1] = w
    if o.flag then group.win.flags[o.flag] = w end
    return w
end

function Group:AddToggle(o)
    local win = self.win
    local w = newWidget(self, o, 24)
    w.value = o.default == true
    w.default = w.value
    w.label = win:_mk(w, "Text", Z.txt)
    w.track = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 9 })
    w.knob = win:_mk(w, "Circle", Z.txt, { Filled = true, Radius = 6, NumSides = 20 })
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, 24 }
        self.label.Text = o.text or "Toggle"
        self.label.Position = v2(x, y + 4)
        self.label.Color = c3(t.text)
        self.track.Position = v2(x + wd - 34, y + 3)
        self.track.Size = v2(34, 18)
        self.track.Color = c3(self.value and t.accent or t.border)
        self.knob.Position = v2(x + wd - 34 + (self.value and 25 or 9), y + 12)
        self.knob.Color = c3(self.value and t.background or t.text)
        setvis(self, vis)
    end
    function w:Set(v, silent) self.value = v and true or false; if not silent then fire(self) end end
    function w:Get() return self.value end
    function w:Reset() self:Set(self.default) end
    function w:click() self:Set(not self.value) end
    function w:save() return self.value end
    function w:load(v) self:Set(v == true) end
    return w
end

function Group:AddSlider(o)
    local win = self.win
    local w = newWidget(self, o, 38)
    local mn, mx, step = o.min or 0, o.max or 100, o.step or 1
    w.value = clamp(o.default or mn, mn, mx)
    w.default = w.value
    w.label = win:_mk(w, "Text", Z.txt)
    w.val = win:_mk(w, "Text", Z.txt)
    w.bar = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 3 })
    w.fill = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 3 })
    w.knob = win:_mk(w, "Circle", Z.txt, { Filled = true, Radius = 6, NumSides = 20 })
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, 38 }
        local frac = (self.value - mn) / math.max(mx - mn, 1e-9)
        local str = tostring(self.value) .. (o.suffix or "")
        self.label.Text = o.text or "Slider"
        self.label.Position = v2(x, y + 2)
        self.label.Color = c3(t.text)
        self.val.Text = str
        self.val.Position = v2(x + wd - #str * win.fontSize * 0.55, y + 2)
        self.val.Color = c3(mix(t.text, t.background, 0.4))
        self.bar.Position = v2(x, y + 26)
        self.bar.Size = v2(wd, 6)
        self.bar.Color = c3(t.border)
        self.fill.Position = v2(x, y + 26)
        self.fill.Size = v2(math.max(wd * frac, 1), 6)
        self.fill.Color = c3(t.accent)
        self.knob.Position = v2(x + wd * frac, y + 29)
        self.knob.Color = c3(t.text)
        setvis(self, vis)
    end
    function w:Set(v, silent)
        v = clamp(v, mn, mx)
        self.value = v
        if not silent then fire(self) end
    end
    function w:Get() return self.value end
    function w:Reset() self:Set(self.default) end
    function w:drag(m)
        local f = clamp((m.X - self.hit[1]) / self.hit[3], 0, 1)
        local v = mn + f * (mx - mn)
        v = math.floor(v / step + 0.5) * step
        if v ~= self.value then self:Set(v) end
    end
    function w:click(m) win.activeWidget = self; self:drag(m) end
    function w:save() return self.value end
    function w:load(v) if type(v) == "number" then self:Set(v) end end
    return w
end

function Group:AddButton(o)
    local win = self.win
    local w = newWidget(self, o, 34)
    w.bg = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 7 })
    w.txt = win:_mk(w, "Text", Z.txt, { Center = true })
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, 26 }
        local hover = win.mouse and inside(win.mouse, x, y, wd, 26)
        self.bg.Position = v2(x, y)
        self.bg.Size = v2(wd, 26)
        self.bg.Color = c3(mix(t.border, t.accent, hover and 0.35 or 0.12))
        local armed = self.armedUntil and os.clock() < self.armedUntil
        self.txt.Text = armed and "Click again to confirm" or (self.text or o.text or "Button")
        self.txt.Position = v2(x + wd / 2, y + 6)
        self.txt.Color = c3(t.accent)
        setvis(self, vis)
    end
    function w:SetText(s) self.text = s end
    function w:click()
        if o.confirm and not (self.armedUntil and os.clock() < self.armedUntil) then
            self.armedUntil = os.clock() + 2
            return
        end
        self.armedUntil = nil
        if o.callback then pcall(o.callback) end
    end
    return w
end

function Group:AddLabel(o)
    local win = self.win
    local w = newWidget(self, o, 20)
    w.text = o.text or ""
    w.txt = win:_mk(w, "Text", Z.txt)
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { 0, 0, 0, 0 }
        self.txt.Text = self.text
        self.txt.Position = v2(x, y + 3)
        self.txt.Color = c3(o.dim == false and t.text or mix(t.text, t.background, 0.4))
        setvis(self, vis)
    end
    function w:SetText(s) self.text = s end
    function w:click() end
    return w
end

function Group:AddDropdown(o)
    local win = self.win
    local w = newWidget(self, o, 34)
    w.values = o.values or {}
    w.value = o.default or w.values[1] or ""
    w.default = w.value
    w.label = win:_mk(w, "Text", Z.txt)
    w.edge = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 7 })
    w.box = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 6 })
    w.txt = win:_mk(w, "Text", Z.txt)
    w.arrow = win:_mk(w, "Text", Z.txt)
    w.rows, w.rowHits = {}, {}

    local function clearRows()
        for _, r in ipairs(w.rows) do pcall(function() r.bg:Remove() end); pcall(function() r.tx:Remove() end) end
        w.rows = {}
    end
    local function buildRows()
        clearRows()
        for i, v in ipairs(w.values) do
            w.rows[i] = {
                bg = win:_mk(nil, "Square", Z.pop, { Filled = true, Corner = 5 }),
                tx = win:_mk(nil, "Text", Z.poptxt),
            }
        end
    end
    buildRows()

    function w:hide()
        setvis(self, false)
        for _, r in ipairs(self.rows) do r.bg.Visible = false; r.tx.Visible = false end
    end
    function w:layout(x, y, wd, vis)
        local t = win.theme
        local bw, bx = math.min(150, wd * 0.55), x + wd - math.min(150, wd * 0.55)
        self.hit = { x, y, wd, 26 }
        self.label.Text = o.text or "Dropdown"
        self.label.Position = v2(x, y + 6)
        self.label.Color = c3(t.text)
        self.edge.Position = v2(bx - 1, y - 1); self.edge.Size = v2(bw + 2, 24)
        self.edge.Color = c3(win.openDrop == self and t.accent or t.border)
        self.box.Position = v2(bx, y); self.box.Size = v2(bw, 22)
        self.box.Color = c3(t.background)
        self.txt.Text = tostring(self.value)
        self.txt.Position = v2(bx + 8, y + 4)
        self.txt.Color = c3(t.text)
        self.arrow.Text = "v"
        self.arrow.Position = v2(bx + bw - 16, y + 4)
        self.arrow.Color = c3(mix(t.text, t.background, 0.4))
        setvis(self, vis)
        local open = vis and win.openDrop == self
        self.rowHits = {}
        for i, r in ipairs(self.rows) do
            local ry = y + 26 + (i - 1) * 22
            self.rowHits[i] = { bx, ry, bw, 22 }
            local hover = open and win.mouse and inside(win.mouse, bx, ry, bw, 22)
            r.bg.Position = v2(bx, ry); r.bg.Size = v2(bw, 22)
            r.bg.Color = c3(hover and mix(t.group, t.accent, 0.3) or mix(t.group, t.text, 0.08))
            r.tx.Text = tostring(self.values[i])
            r.tx.Position = v2(bx + 8, ry + 4)
            r.tx.Color = c3(self.values[i] == self.value and t.accent or t.text)
            r.bg.Visible = open; r.tx.Visible = open
        end
    end
    function w:Set(v, silent) self.value = v; if not silent then fire(self) end end
    function w:Get() return self.value end
    function w:Reset() self:Set(self.default) end
    function w:SetValues(vals)
        self.values = vals
        local found = false
        for _, v in ipairs(vals) do if v == self.value then found = true end end
        if not found then self.value = vals[1] or "" end
        buildRows()
    end
    function w:click() win.openDrop = (win.openDrop == self) and nil or self end
    function w:save() return self.value end
    function w:load(v) self:Set(v) end
    return w
end

function Group:AddColorways()
    local win = self.win
    local w = newWidget(self, {}, 100)
    w.chips = {}
    for i, name in ipairs(ThemeOrder) do
        w.chips[i] = {
            name = name,
            edge = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 9 }),
            bg = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 8 }),
            bar = win:_mk(w, "Square", Z.txt, { Filled = true, Corner = 3 }),
            tx = win:_mk(w, "Text", Z.txt),
        }
    end
    w.rects = {}
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, 100 }
        local cw, gap = (wd - 16) / 3, 8
        for i, c in ipairs(self.chips) do
            local th = Themes[c.name]
            local cx = x + ((i - 1) % 3) * (cw + gap)
            local cy = y + math.floor((i - 1) / 3) * 48
            self.rects[i] = { cx, cy, cw, 40 }
            local sel = win.themeName == c.name
            c.edge.Position = v2(cx, cy); c.edge.Size = v2(cw, 40)
            c.edge.Color = c3(sel and t.accent or t.border)
            c.bg.Position = v2(cx + 1, cy + 1); c.bg.Size = v2(cw - 2, 38)
            c.bg.Color = c3(th.group)
            c.bar.Position = v2(cx + 8, cy + 28); c.bar.Size = v2(math.min(26, cw - 16), 5)
            c.bar.Color = c3(th.accent)
            c.tx.Text = c.name
            c.tx.Position = v2(cx + 8, cy + 8)
            c.tx.Color = c3(th.text)
        end
        setvis(self, vis)
    end
    function w:click(m)
        for i, r in ipairs(self.rects) do
            if inside(m, r[1], r[2], r[3], r[4]) then win:ApplyTheme(self.chips[i].name); return end
        end
    end
    return w
end

-- ---------------------------------------------------------------- groups
function Tab:AddGroup(title, col)
    local win = self.win
    local g = setmetatable({ win = win, tab = self, title = title or "Group", col = col or 1, widgets = {}, objs = {}, collapsed = false }, Group)
    g.edge = win:_mk(g, "Square", Z.group, { Filled = true, Corner = 12 })
    g.frame = win:_mk(g, "Square", Z.group2, { Filled = true, Corner = 11 })
    g.head = win:_mk(g, "Text", Z.txt)
    self.groups[#self.groups + 1] = g
    return g
end
function Tab:AddLeftGroup(title) return self:AddGroup(title, 1) end
function Tab:AddRightGroup(title) return self:AddGroup(title, 2) end

function Group:SetCollapsed(v) self.collapsed = v and true or false end
function Group:SetTitle(s) self.title = s end

function Group:_hide()
    for _, d in ipairs(self.objs) do d.Visible = false end
    for _, w in ipairs(self.widgets) do w:hide() end
    self.shown = false
end

function Group:layout(x, y, wd, limit)
    local win, t = self.win, self.win.theme
    local rowsH = 0
    for _, w in ipairs(self.widgets) do rowsH = rowsH + w.h + 8 end
    local h = self.collapsed and 40 or (12 + 22 + rowsH + 4)
    local vh = math.min(h, limit - y)
    self.fx, self.fy, self.fw = x, y, wd
    self.shown = vh >= 30
    for _, d in ipairs(self.objs) do d.Visible = self.shown end
    if self.shown then
        self.edge.Position = v2(x, y); self.edge.Size = v2(wd, vh); self.edge.Color = c3(t.border)
        self.frame.Position = v2(x + 1, y + 1); self.frame.Size = v2(wd - 2, vh - 2); self.frame.Color = c3(t.group)
        self.head.Text = string.upper(self.title) .. (self.collapsed and "  +" or "")
        self.head.Position = v2(x + 12, y + 11)
        self.head.Color = c3(t.accent)
    end
    local yy = y + 12 + 22
    for _, w in ipairs(self.widgets) do
        local vis = self.shown and not self.collapsed and (yy + w.h <= limit - 4)
        if vis then w:layout(x + 12, yy, wd - 24, true) else w:hide() end
        yy = yy + w.h + 8
    end
    return h
end

function Group:_click(m)
    if not self.shown then return false end
    if inside(m, self.fx, self.fy, self.fw, 32) then self.collapsed = not self.collapsed; return true end
    if self.collapsed then return false end
    for _, w in ipairs(self.widgets) do
        if w.vis and inside(m, w.hit[1], w.hit[2], w.hit[3], w.hit[4]) then w:click(m); return true end
    end
    return false
end

-- ---------------------------------------------------------------- tabs
function Window:AddTab(name, icon)
    local tab = setmetatable({ win = self, name = name, groups = {}, cols = self.cols, objs = {} }, Tab)
    tab.hi = self:_mk(self.chrome, "Square", Z.panelhi, { Filled = true, Corner = 10 })
    local data = getIcon(icon)
    if data then
        tab.img = self:_mk(self.chrome, "Image", Z.txt, { Data = data, Size = v2(20, 20) })
    else
        tab.fall = self:_mk(self.chrome, "Text", Z.txt, { Center = true, Text = string.upper(string.sub(name, 1, 1)) })
    end
    self.tabs[#self.tabs + 1] = tab
    if not self.selected then self.selected = tab end
    return tab
end

function Window:SelectTab(tab)
    if type(tab) == "string" then
        for _, t in ipairs(self.tabs) do if t.name == tab then tab = t break end end
    end
    if type(tab) == "table" then self.selected = tab; self.openDrop = nil end
end

function Tab:_hide()
    for _, g in ipairs(self.groups) do g:_hide() end
end

function Tab:layout()
    local win = self.win
    local cx, cy = win.x + 80, win.y + 62
    local cw, limit = win.w - 80 - 16, win.y + win.h - 16
    local cols, gap = self.cols, 14
    local colw = (cw - gap * (cols - 1)) / cols
    local ys = {}
    for i = 1, cols do ys[i] = cy end
    for _, g in ipairs(self.groups) do
        local c = math.min(g.col, cols)
        local h = g:layout(cx + (c - 1) * (colw + gap), ys[c], colw, limit)
        ys[c] = ys[c] + h + gap
    end
end

function Tab:_click(m)
    for _, g in ipairs(self.groups) do
        if g:_click(m) then return true end
    end
    return false
end

-- ---------------------------------------------------------------- window
function Library:CreateWindow(o)
    o = o or {}
    local win = setmetatable({}, Window)
    win.title, win.subtitle = o.title or "matcha ui", o.subtitle or ""
    win.w = (o.size and o.size[1]) or 822
    win.h = (o.size and o.size[2]) or 640
    win.defaultSize = { win.w, win.h }
    local vp = Workspace.CurrentCamera.ViewportSize
    win.x = o.x or math.floor((vp.X - win.w) / 2)
    win.y = o.y or math.floor((vp.Y - win.h) / 2)
    win.visible = o.visible ~= false
    win.toggleKey = o.toggleKey or "RSHIFT"
    win.cols = clamp(o.columns or 2, 1, 3)
    win.folder = o.folder or "matcha-ui"
    win.onUnload = o.onUnload
    win.tabs, win.flags, win._all, win._texts = {}, {}, {}, {}
    win.chrome = { objs = {} }
    win.fontName, win.fontSize, win.outline = "UI", 13, false
    win:ApplyTheme(o.theme or "Matcha")

    win.edge = win:_mk(win.chrome, "Square", Z.edge, { Filled = true, Corner = 15 })
    win.bg = win:_mk(win.chrome, "Square", Z.bg, { Filled = true, Corner = 14 })
    win.rail = win:_mk(win.chrome, "Square", Z.panel, { Filled = true, Corner = 12 })
    win.topline = win:_mk(win.chrome, "Square", Z.panel, { Filled = true })
    win.titleTx = win:_mk(win.chrome, "Text", Z.txt)
    win.subTx = win:_mk(win.chrome, "Text", Z.txt)
    win.gripA = win:_mk(win.chrome, "Line", Z.txt, { Thickness = 1.5 })
    win.gripB = win:_mk(win.chrome, "Line", Z.txt, { Thickness = 1.5 })
    win.sizeTx = win:_mk(nil, "Text", Z.txt)
    win.tipBg = win:_mk(nil, "Square", Z.tip, { Filled = true, Corner = 6 })
    win.tipTx = win:_mk(nil, "Text", Z.tiptxt)
    win.avRing = win:_mk(win.chrome, "Circle", Z.txt, { Filled = false, Thickness = 2, Radius = 19, NumSides = 32 })
    win.avBack = win:_mk(win.chrome, "Circle", Z.panelmid, { Filled = true, Radius = 18, NumSides = 32 })
    win.avLetter = win:_mk(win.chrome, "Text", Z.txt, { Center = true })

    if o.avatar ~= false and LocalPlayer then
        task.spawn(function()
            local ok, bytes = pcall(function()
                local url = "https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=" .. LocalPlayer.UserId .. "&size=150x150&format=Png&isCircular=false"
                local meta = HttpService:JSONDecode(game:HttpGet(url))
                return game:HttpGet(meta.data[1].imageUrl)
            end)
            if ok and type(bytes) == "string" and #bytes > 100 and not win.destroyed then
                win.avImg = win:_mk(win.chrome, "Image", Z.txt2, { Data = bytes, Size = v2(36, 36), Rounding = 18 })
            end
        end)
    end

    win._conn = RunService.RenderStepped:Connect(function() win:_update() end)
    self.Windows[#self.Windows + 1] = win
    return win
end

function Window:Show() self.visible = true end
function Window:Hide()
    self.visible = false
    self.openDrop, self.drag, self.activeWidget = nil, nil, nil
    for _, d in ipairs(self._all) do pcall(function() d.Visible = false end) end
    for _, tab in ipairs(self.tabs) do tab._shown = false end
end
function Window:Toggle() if self.visible then self:Hide() else self:Show() end end
function Window:IsVisible() return self.visible end

function Window:Destroy()
    if self.destroyed then return end
    self.destroyed = true
    if self._conn then pcall(function() self._conn:Disconnect() end) end
    for _, d in ipairs(self._all) do pcall(function() d:Remove() end) end
    self._all = {}
    if self.onUnload then pcall(self.onUnload) end
end

function Window:GetValue(flag) local w = self.flags[flag]; return w and w:Get() end
function Window:SetValue(flag, v, silent) local w = self.flags[flag]; if w then w:Set(v, silent) end end

function Window:_setSize(w, h)
    local vp = Workspace.CurrentCamera.ViewportSize
    self.w = clamp(math.floor(w), MIN_W, math.max(MIN_W, vp.X - 20))
    self.h = clamp(math.floor(h), MIN_H, math.max(MIN_H, vp.Y - 20))
end

-- input ------------------------------------------------------------
function Window:_input(m, clicked, down)
    local vp = Workspace.CurrentCamera.ViewportSize
    if self.openDrop then
        if clicked then
            local w = self.openDrop
            for i, r in ipairs(w.rowHits) do
                if inside(m, r[1], r[2], r[3], r[4]) then w:Set(w.values[i]) break end
            end
            self.openDrop = nil
        end
        return
    end
    if self.drag then
        if down then
            if self.drag.kind == "move" then
                self.x = clamp(m.X - self.drag.ox, 0, math.max(0, vp.X - self.w))
                self.y = clamp(m.Y - self.drag.oy, 0, math.max(0, vp.Y - self.h))
            else
                self:_setSize(self.drag.w + (m.X - self.drag.mx), self.drag.h + (m.Y - self.drag.my))
            end
        else
            self.drag = nil
        end
        return
    end
    if self.activeWidget then
        if down then self.activeWidget:drag(m) else self.activeWidget = nil end
        return
    end
    if not clicked or not inside(m, self.x, self.y, self.w, self.h) then return end
    if inside(m, self.x + self.w - 24, self.y + self.h - 24, 24, 24) then
        self.drag = { kind = "resize", w = self.w, h = self.h, mx = m.X, my = m.Y }
        return
    end
    for i, tab in ipairs(self.tabs) do
        if inside(m, self.x + 12, self.y + 20 + (i - 1) * 46, 40, 40) then self:SelectTab(tab) return end
    end
    if m.X > self.x + 64 and m.Y < self.y + 48 then
        self.drag = { kind = "move", ox = m.X - self.x, oy = m.Y - self.y }
        return
    end
    if self.selected then self.selected:_click(m) end
end

-- drawing ----------------------------------------------------------
function Window:_draw(m)
    local t = self.theme
    local x, y, w, h = self.x, self.y, self.w, self.h
    local font = fontOf(self.fontName)
    for _, tx in ipairs(self._texts) do
        if font then tx.Font = font end
        tx.FontSize = self.fontSize
        tx.Outline = self.outline
    end
    local dim = mix(t.text, t.background, 0.45)

    for _, d in ipairs(self.chrome.objs) do d.Visible = true end
    self.edge.Position = v2(x - 1, y - 1); self.edge.Size = v2(w + 2, h + 2); self.edge.Color = c3(t.border)
    self.bg.Position = v2(x, y); self.bg.Size = v2(w, h); self.bg.Color = c3(t.background)
    self.rail.Position = v2(x + 8, y + 8); self.rail.Size = v2(48, h - 16); self.rail.Color = c3(t.topbar)
    self.topline.Position = v2(x + 64, y + 47); self.topline.Size = v2(w - 72, 1); self.topline.Color = c3(t.border)
    self.titleTx.Text = self.title
    self.titleTx.FontSize = self.fontSize + 2
    self.titleTx.Position = v2(x + 80, y + 15); self.titleTx.Color = c3(t.text)
    self.subTx.Text = self.subtitle
    self.subTx.Position = v2(x + 80 + #self.title * (self.fontSize + 2) * 0.58 + 10, y + 16)
    self.subTx.Color = c3(dim)

    -- tabs on the rail
    local tipTab, tipY
    for i, tab in ipairs(self.tabs) do
        local ty = y + 20 + (i - 1) * 46
        local sel = self.selected == tab
        local hover = inside(m, x + 12, ty, 40, 40)
        tab.hi.Position = v2(x + 12, ty); tab.hi.Size = v2(40, 40)
        tab.hi.Color = c3(sel and mix(t.topbar, t.accent, 0.18) or mix(t.topbar, t.text, 0.07))
        tab.hi.Visible = sel or hover
        if tab.img then
            tab.img.Position = v2(x + 22, ty + 10)
            tab.img.Transparency = (sel or hover) and 1 or 0.55
        else
            tab.fall.Position = v2(x + 32, ty + 12)
            tab.fall.Color = c3(sel and t.accent or dim)
        end
        if hover then tipTab, tipY = tab, ty end
    end

    -- tooltip
    if tipTab then
        local tw = #tipTab.name * self.fontSize * 0.55 + 16
        self.tipBg.Position = v2(x + 66, tipY + 9); self.tipBg.Size = v2(tw, 22); self.tipBg.Color = c3(t.group)
        self.tipTx.Text = tipTab.name
        self.tipTx.Position = v2(x + 74, tipY + 13); self.tipTx.Color = c3(t.text)
    end
    self.tipBg.Visible, self.tipTx.Visible = tipTab ~= nil, tipTab ~= nil

    -- player head
    local ax, ay = x + 32, y + h - 32
    self.avRing.Position = v2(ax, ay); self.avRing.Color = c3(t.accent)
    self.avBack.Position = v2(ax, ay); self.avBack.Color = c3(t.border)
    local name = LocalPlayer and LocalPlayer.Name or "?"
    self.avLetter.Text = string.upper(string.sub(name, 1, 1))
    self.avLetter.Position = v2(ax, ay - 7); self.avLetter.Color = c3(t.text)
    if self.avImg then
        self.avImg.Position = v2(ax - 18, ay - 18)
        self.avImg.Visible = true
        self.avLetter.Visible = false
    end

    -- resize grip
    self.gripA.From = v2(x + w - 6, y + h - 14); self.gripA.To = v2(x + w - 14, y + h - 6); self.gripA.Color = c3(dim)
    self.gripB.From = v2(x + w - 6, y + h - 9);  self.gripB.To = v2(x + w - 9, y + h - 6);  self.gripB.Color = c3(dim)
    local resizing = self.drag and self.drag.kind == "resize"
    self.sizeTx.Visible = resizing and true or false
    if resizing then
        self.sizeTx.Text = self.w .. " x " .. self.h
        self.sizeTx.Position = v2(x + w - 100, y + h - 22)
        self.sizeTx.Color = c3(dim)
    end

    -- keep the size sliders in sync with the window
    if not self.activeWidget then
        local sw, sh = self.flags.ui_w, self.flags.ui_h
        if sw then sw.value = self.w end
        if sh then sh.value = self.h end
    end

    -- tab content
    for _, tab in ipairs(self.tabs) do
        if tab == self.selected then
            tab:layout()
            tab._shown = true
        elseif tab._shown then
            tab:_hide()
            tab._shown = false
        end
    end
end

function Window:_update()
    if self.destroyed then return end
    local down = ismouse1pressed()
    local clicked = down and not self._down
    self._down = down
    local active = isrbxactive()

    local kd = iskeypressed(KEYS[self.toggleKey] or 0xA1)
    if kd and not self._kd and active then self:Toggle() end
    self._kd = kd

    if not self.visible then return end
    local mouse = LocalPlayer:GetMouse()
    local m = { X = mouse.X + Library.CursorOffset[1], Y = mouse.Y + Library.CursorOffset[2] }
    self.mouse = m
    if active then self:_input(m, clicked, down) end
    self:_draw(m)
end

-- ---------------------------------------------------------------- configs
function Window:_cfgPath(name) return self.folder .. "/configs/" .. name .. ".json" end

function Window:ListConfigs()
    local out, dir = {}, self.folder .. "/configs"
    if isfolder(dir) then
        for _, p in ipairs(listfiles(dir)) do
            local n = tostring(p):match("([^\\/]+)%.json$")
            if n then out[#out + 1] = n end
        end
    end
    table.sort(out)
    return out
end

function Window:SaveConfig(name)
    local data = { flags = {}, theme = self.theme, themeName = self.themeName, size = { self.w, self.h } }
    for flag, w in pairs(self.flags) do
        if w.saveable and w.save then data.flags[flag] = w:save() end
    end
    makefolder(self.folder .. "/configs")
    writefile(self:_cfgPath(name), HttpService:JSONEncode(data))
end

function Window:LoadConfig(name)
    local p = self:_cfgPath(name)
    if not isfile(p) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(p)) end)
    if not ok or type(data) ~= "table" then return false end
    if type(data.theme) == "table" then
        local th = copyTheme(Themes.Matcha)
        for _, k in ipairs(ThemeKeys) do
            local c = data.theme[k]
            if type(c) == "table" and #c >= 3 then th[k] = { c[1], c[2], c[3] } end
        end
        self.theme, self.themeName = th, data.themeName
    end
    for flag, v in pairs(data.flags or {}) do
        local w = self.flags[flag]
        if w and w.load then w:load(v) end
    end
    if type(data.size) == "table" then self:_setSize(data.size[1] or self.w, data.size[2] or self.h) end
    return true
end

function Window:DeleteConfig(name) return delfile(self:_cfgPath(name)) end
function Window:SetAutoload(name) makefolder(self.folder); writefile(self.folder .. "/autoload.txt", name) end
function Window:GetAutoload()
    local p = self.folder .. "/autoload.txt"
    return isfile(p) and readfile(p) or nil
end
function Window:LoadAutoload()
    local n = self:GetAutoload()
    return n and self:LoadConfig(n) or false
end

-- ---------------------------------------------------------------- settings tab
function Window:AddSettingsTab(name, icon)
    local win = self
    local tab = self:AddTab(name or "Settings", icon or "settings")
    tab.isSettings = true

    local look = tab:AddGroup("Colorways", 1)
    look:AddColorways()
    local function accent(i) return function(v) win.theme.accent[i] = v end end
    look:AddSlider({ text = "Accent red",   flag = "ui_acc_r", min = 0, max = 255, default = win.theme.accent[1], callback = accent(1) })
    look:AddSlider({ text = "Accent green", flag = "ui_acc_g", min = 0, max = 255, default = win.theme.accent[2], callback = accent(2) })
    look:AddSlider({ text = "Accent blue",  flag = "ui_acc_b", min = 0, max = 255, default = win.theme.accent[3], callback = accent(3) })

    local size = tab:AddGroup("Window size", 1)
    size:AddSlider({ text = "Width", flag = "ui_w", min = MIN_W, max = 1600, default = win.w, suffix = "px", callback = function(v) win:_setSize(v, win.h) end })
    size:AddSlider({ text = "Height", flag = "ui_h", min = MIN_H, max = 1000, default = win.h, suffix = "px", callback = function(v) win:_setSize(win.w, v) end })
    size:AddButton({ text = "Reset size", callback = function() win:_setSize(win.defaultSize[1], win.defaultSize[2]) end })

    local ui = tab:AddGroup("Interface", 2)
    ui:AddDropdown({ text = "Font", flag = "ui_font", values = FONT_LIST, default = "UI", callback = function(v) win.fontName = v end })
    ui:AddSlider({ text = "Font size", flag = "ui_fsize", min = 11, max = 17, default = 13, callback = function(v) win.fontSize = v end })
    ui:AddToggle({ text = "Text outline", flag = "ui_outline", default = false, callback = function(v) win.outline = v end })

    local menu = tab:AddGroup("Menu", 2)
    menu:AddDropdown({ text = "Menu key", flag = "ui_key", values = KEY_LIST, default = win.toggleKey, callback = function(v) win.toggleKey = v end })
    menu:AddButton({ text = "Unload", confirm = true, callback = function() win:Destroy() end })

    local cfg = tab:AddGroup("Configs", 2)
    local pick = cfg:AddDropdown({ text = "Config", values = {}, save = false })
    local status = cfg:AddLabel({ text = "No config selected" })
    local function refresh()
        pick:SetValues(win:ListConfigs())
        if pick.value == "" then status:SetText("No configs yet") end
    end
    cfg:AddButton({ text = "New config", callback = function()
        local list, n = win:ListConfigs(), 1
        local exists = {}
        for _, c in ipairs(list) do exists[c] = true end
        while exists["config" .. n] do n = n + 1 end
        pcall(function() win:SaveConfig("config" .. n) end)
        refresh(); pick:Set("config" .. n, true)
        status:SetText("Created config" .. n)
    end })
    cfg:AddButton({ text = "Save", callback = function()
        if pick.value ~= "" then pcall(function() win:SaveConfig(pick.value) end); status:SetText("Saved " .. pick.value) end
    end })
    cfg:AddButton({ text = "Load", callback = function()
        if pick.value ~= "" then status:SetText(win:LoadConfig(pick.value) and ("Loaded " .. pick.value) or "Load failed") end
    end })
    cfg:AddButton({ text = "Delete", confirm = true, callback = function()
        if pick.value ~= "" then pcall(function() win:DeleteConfig(pick.value) end); refresh(); status:SetText("Deleted") end
    end })
    cfg:AddButton({ text = "Set as autoload", callback = function()
        if pick.value ~= "" then win:SetAutoload(pick.value); status:SetText("Autoload: " .. pick.value) end
    end })
    pcall(refresh)
    return tab
end

function Library:Unload()
    for _, win in ipairs(self.Windows) do win:Destroy() end
    self.Windows = {}
end

_G.matchaui = Library
return Library
