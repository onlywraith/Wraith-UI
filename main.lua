--[[
    matcha-ui  v1.2.0
    A Drawing-based UI library for Matcha's LuaVM.
    Icon-rail sidebar, player head, colorways, settings tab, configs,
    textboxes, keybinds, searchable / multi-select dropdowns,
    Page Up / Page Down scrolling, drag-to-move and a corner resize grip.
    Icons are Lucide (ISC license).
    Automatic last-session saving includes controls and draggable panel positions.

    Load:
        local src = game:HttpGet("https://raw.githubusercontent.com/onlywraith/Wraith-UI/main/main.lua")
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
-- Keep partially initialized windows reachable for cleanup on the next load.
local previousWindows = rawget(_G, "__wraithui_windows")
if type(previousWindows) == "table" then
    for _, win in ipairs(previousWindows) do
        if type(win.Destroy) == "function" then pcall(win.Destroy, win) end
    end
end

local Library = {
    Version = "1.2.0",
    -- Optional custom PNG directory; nil uses Lucide's SVGs converted to white PNGs.
    IconBase = nil,
    CursorOffset = { 0, 0 }, -- nudge if the menu cursor feels off
    Windows = {},
}
Library.__index = Library
_G.matchaui = Library
_G.__wraithui_windows = Library.Windows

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
    ["Crimson"]     = { accent = {235,88,105},  background = {25,16,20}, group = {36,23,28}, topbar = {30,19,24}, border = {65,38,46}, text = {245,229,233} },
    ["Glacier"]     = { accent = {104,216,222}, background = {15,23,26}, group = {22,34,38}, topbar = {18,28,32}, border = {36,58,64}, text = {225,242,244} },
    ["Mocha"]       = { accent = {200,162,128}, background = {24,21,20}, group = {35,30,27}, topbar = {29,25,23}, border = {60,49,42}, text = {241,232,221} },
}
local ThemeOrder = { "Matcha", "Sakura", "Deep Sea", "Ultraviolet", "Amber", "Monochrome", "Crimson", "Glacier", "Mocha" }
local ThemeKeys = { "accent", "background", "group", "topbar", "border", "text" }
local FONT_LIST = { "UI", "System", "SystemBold", "Monospace", "Minecraft", "Pixel" }

-- ---------------------------------------------------------------- keys
-- name -> Windows virtual-key code (used for keybinds and the menu key)
local KEYS = {
    SPACE = 0x20, TAB = 0x09, ENTER = 0x0D, INSERT = 0x2D, DELETE = 0x2E, HOME = 0x24, END = 0x23,
    PAGEUP = 0x21, PAGEDOWN = 0x22, UP = 0x26, DOWN = 0x28, LEFT = 0x25, RIGHT = 0x27,
    LSHIFT = 0xA0, RSHIFT = 0xA1, LCTRL = 0xA2, RCTRL = 0xA3, LALT = 0xA4, RALT = 0xA5,
    MB3 = 0x04, MB4 = 0x05, MB5 = 0x06,
}
for i = 0, 25 do KEYS[string.char(65 + i)] = 0x41 + i end
for i = 0, 9 do KEYS[tostring(i)] = 0x30 + i; KEYS["NUM" .. i] = 0x60 + i end
for i = 1, 12 do KEYS["F" .. i] = 0x6F + i end

local BINDABLE = {}
for name in pairs(KEYS) do BINDABLE[#BINDABLE + 1] = name end
table.sort(BINDABLE)
BINDABLE[#BINDABLE + 1] = "MB2" -- right mouse button

local function keyDown(name)
    if name == "MB2" then return ismouse2pressed() end
    local vk = KEYS[name]
    if vk == nil then return false end
    return iskeypressed(vk) and true or false
end

-- vk -> { normal, shifted } for typing into textboxes / search fields
local TYPE = {}
for i = 0, 25 do TYPE[0x41 + i] = { string.char(97 + i), string.char(65 + i) } end
local SHIFT_DIGITS = ")!@#$%^&*("
for i = 0, 9 do
    TYPE[0x30 + i] = { tostring(i), string.sub(SHIFT_DIGITS, i + 1, i + 1) }
    TYPE[0x60 + i] = { tostring(i), tostring(i) }
end
TYPE[0x20] = { " ", " " }
local PUNCT = {
    [0xBA] = { ";", ":" }, [0xBB] = { "=", "+" }, [0xBC] = { ",", "<" }, [0xBD] = { "-", "_" },
    [0xBE] = { ".", ">" }, [0xBF] = { "/", "?" }, [0xC0] = { "`", "~" }, [0xDB] = { "[", "{" },
    [0xDC] = { "\\", "|" }, [0xDD] = { "]", "}" }, [0xDE] = { "'", '"' },
    [0x6E] = { ".", "." }, [0x6D] = { "-", "-" },
}
for vk, v in pairs(PUNCT) do TYPE[vk] = v end
local TYPE_VKS = {}
for vk in pairs(TYPE) do TYPE_VKS[#TYPE_VKS + 1] = vk end
table.sort(TYPE_VKS)

-- z layers
local Z = {
    edge = 1, bg = 2, panel = 3, panelhi = 4, panelmid = 5,
    group = 10, group2 = 11, ctrl = 20, ctrl2 = 21, txt = 30, txt2 = 31,
    popedge = 60, popbg = 61, poprow = 62, poptxt = 63, tip = 70, tiptxt = 71,
}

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
local function hitIn(m, h) return inside(m, h[1], h[2], h[3], h[4]) end
local function trunc(s, n)
    s = tostring(s)
    if #s <= n then return s end
    if n < 4 then return string.sub(s, 1, math.max(n, 0)) end
    return string.sub(s, 1, n - 3) .. "..."
end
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
local TabIcons = {
    main = "house", home = "house", appraiser = "badge-dollar-sign",
    cast = "fishing-hook", reel = "rotate-cw", minigames = "gamepad-2",
    esp = "eye", automation = "bot", teleport = "map-pin", treasure = "gem",
    accessories = "shirt", hybrid = "blend", webhook = "webhook", settings = "settings",
}
local function getIcon(name)
    if type(name) ~= "string" or name == "" then return nil end
    if iconCache[name] == nil then
        local url
        if Library.IconBase then
            url = Library.IconBase .. name .. ".png"
        else
            -- Drawing.Image needs raster bytes, so convert Lucide SVGs like Fluent UI.
            url = "https://images.weserv.nl/?url=cdn.jsdelivr.net/npm/lucide-static@latest/icons/" .. name .. ".svg&w=48&h=48&output=png&filt=negate"
        end
        local ok, data = pcall(function() return game:HttpGet(url) end)
        iconCache[name] = (ok and type(data) == "string" and data:sub(1, 8) == "\137PNG\r\n\26\n") and data or false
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

-- keybind object, shared by standalone keybinds and toggle attachments ----
local function makeBind(win, owner, o, target)
    local b = {
        win = win, target = target, key = o.default or "None", mode = o.mode or "toggle",
        state = false, prevDown = false, bindOnly = o.bindOnly == true, allowNone = o.allowNone ~= false,
        callback = o.callback, hit = { 0, 0, 0, 0 }, flag = o.flag, saveable = o.save ~= false,
        bindName = o.bindName or o.text or (target and target.bindName) or o.flag or "Keybind",
        list = o.list ~= false,
    }
    if b.key ~= "None" and b.key ~= "MB2" and not KEYS[b.key] then b.key = "None" end
    b.edge = win:_mk(owner, "Square", Z.ctrl, { Filled = true, Corner = 7 })
    b.box = win:_mk(owner, "Square", Z.ctrl2, { Filled = true, Corner = 6 })
    b.txt = win:_mk(owner, "Text", Z.txt)

    function b:label()
        if win.listening == self then return "..." end
        if self.bindOnly then return self.key end
        return self.key .. " (" .. self.mode .. ")"
    end
    function b:layout(rx, y)
        local t = win.theme
        local text = self:label()
        local wd = #text * win.fontSize * 0.55 + 16
        local x = rx - wd
        local listening = win.listening == self
        self.hit = { x, y + 1, wd, 22 }
        self.edge.Position = v2(x - 1, y); self.edge.Size = v2(wd + 2, 24)
        self.edge.Color = c3(listening and t.accent or t.border)
        self.box.Position = v2(x, y + 1); self.box.Size = v2(wd, 22)
        self.box.Color = c3(t.background)
        self.txt.Text = text
        self.txt.Position = v2(x + 8, y + 5)
        self.txt.Color = c3(listening and t.accent or mix(t.text, t.background, 0.2))
        return wd
    end
    function b:setState(v)
        v = v and true or false
        if self.target then
            self.target:Set(v)
        else
            if self.state == v then return end
            self.state = v
            if self.callback then pcall(self.callback, v) end
        end
    end
    function b:flip()
        local cur = self.target and self.target.value or self.state
        self:setState(not cur)
    end
    function b:SetKey(k, silent)
        if k ~= "None" and k ~= "MB2" and not KEYS[k] then return end
        self.key = k
        self.prevDown = (k ~= "None") and keyDown(k) or false
        if self.bindOnly and not silent and self.callback then pcall(self.callback, k) end
    end
    function b:SetMode(m)
        if m ~= "toggle" and m ~= "hold" and m ~= "always" then return end
        local was = self.mode
        self.mode = m
        if m == "always" then self:setState(true) elseif was == "always" then self:setState(false) end
    end
    function b:CycleMode()
        local nextMode = { toggle = "hold", hold = "always", always = "toggle" }
        self:SetMode(nextMode[self.mode])
    end
    function b:GetKey() return self.key end
    function b:GetMode() return self.mode end
    function b:GetState() if self.target then return self.target.value end return self.state end
    function b:Get() return self:GetState() end
    function b:OnChanged(fn) self.callback = fn end
    function b:save() return { key = self.key, mode = self.mode } end
    function b:load(v)
        if type(v) ~= "table" then return end
        if v.mode then self:SetMode(v.mode) end
        if v.key then self:SetKey(v.key) end
    end

    win._binds[#win._binds + 1] = b
    if o.flag then win.flags[o.flag] = b end
    if not b.bindOnly and b.mode == "always" then b:setState(true) end
    return b
end

function Group:AddToggle(o)
    local win = self.win
    local w = newWidget(self, o, 24)
    w.bindName = o.text or o.flag or "Toggle"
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
        if self.bind then self.bind:layout(x + wd - 34 - 8, y) end
        setvis(self, vis)
    end
    function w:Set(v, silent) self.value = v and true or false; if not silent then fire(self) end end
    function w:Get() return self.value end
    function w:Reset() self:Set(self.default) end
    function w:click(m)
        if self.bind and m and hitIn(m, self.bind.hit) then win:_startListen(self.bind) return end
        self:Set(not self.value)
    end
    function w:rclick(m)
        if self.bind and m and not self.bind.bindOnly and hitIn(m, self.bind.hit) then self.bind:CycleMode() end
    end
    -- attach a keybind: toggle:AddKeybind({ flag, default = "F4", mode = "toggle" | "hold" | "always" })
    function w:AddKeybind(bo)
        self.bind = makeBind(win, self, bo or {}, self)
        return self.bind
    end
    function w:save() return self.value end
    function w:load(v) self:Set(v == true) end
    return w
end

function Group:AddKeybind(o)
    local win = self.win
    local w = newWidget(self, o, 30)
    w.label = win:_mk(w, "Text", Z.txt)
    local b = makeBind(win, w, o, nil)
    w.bind = b
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, 26 }
        self.label.Text = o.text or "Keybind"
        self.label.Position = v2(x, y + 5)
        self.label.Color = c3(t.text)
        b:layout(x + wd, y)
        setvis(self, vis)
    end
    function w:click(m) if hitIn(m, b.hit) then win:_startListen(b) end end
    function w:rclick(m) if not b.bindOnly and hitIn(m, b.hit) then b:CycleMode() end end
    return b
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
        local str = self.focus and (self.editText .. ((os.clock() % 1 < 0.5) and "|" or " ")) or (tostring(self.value) .. (o.suffix or ""))
        self.label.Text = o.text or "Slider"
        self.label.Position = v2(x, y + 2)
        self.label.Color = c3(t.text)
        self.val.Text = str
        self.val.Position = v2(x + wd - #str * win.fontSize * 0.55, y + 2)
        self.val.Color = c3(self.focus and t.accent or mix(t.text, t.background, 0.4))
        self.valueHit = { x + wd - math.max(48, #str * win.fontSize * 0.55 + 12), y, math.max(48, #str * win.fontSize * 0.55 + 12), 22 }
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
        self.value = clamp(v, mn, mx)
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
    function w:_char(ch)
        if #self.editText < 24 and ch:match("^[%d%.%-%+]$") then
            if self.replaceEdit then self.editText = ""; self.replaceEdit = false end
            self.editText = self.editText .. ch
        end
    end
    function w:_backspace()
        if self.replaceEdit then self.editText = ""; self.replaceEdit = false
        else self.editText = self.editText:sub(1, -2) end
    end
    function w:_blur()
        local value = tonumber(self.editText)
        self.focus = false
        if win.typing == self then win.typing = nil end
        if value and value == value and value ~= math.huge and value ~= -math.huge then
            value = clamp(value, mn, mx)
            value = clamp(math.floor(value / step + 0.5) * step, mn, mx)
            self:Set(value)
        end
    end
    function w:_enter() self:_blur() end
    function w:_escape()
        self.focus = false
        if win.typing == self then win.typing = nil end
    end
    function w:click(m)
        if self.valueHit and hitIn(m, self.valueHit) then
            if self.focus then return end
            local now = os.clock()
            if self.lastValueClick and now - self.lastValueClick <= 0.35 then
                self.lastValueClick = nil
                win:_focus(self)
                self.editText, self.replaceEdit = tostring(self.value), true
            else
                self.lastValueClick = now
            end
            return
        end
        self.lastValueClick = nil
        if self.focus then self:_blur() end
        win.activeWidget = self; self:drag(m)
    end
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
        -- Matcha centers Drawing.Text on both axes when Center is true.
        self.txt.Position = v2(x + wd / 2, y + self.hit[4] / 2)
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
    w.text = tostring(o.text or "")
    function w:measureHeight()
        local _, breaks = self.text:gsub("\n", "")
        self.h = math.max(20, (breaks + 1) * (win.fontSize + 2) + 6)
        return self.h
    end
    w:measureHeight()
    w.txt = win:_mk(w, "Text", Z.txt)
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { 0, 0, 0, 0 }
        self.txt.Text = self.text
        self.txt.Position = v2(x, y + 3)
        self.txt.Color = c3(o.dim == false and t.text or mix(t.text, t.background, 0.4))
        setvis(self, vis)
    end
    function w:SetText(s) self.text = tostring(s); self:measureHeight() end
    function w:click() end
    return w
end

-- textbox: click to type. Enter / click away commits, Escape reverts.
-- options: text, flag, default, placeholder, maxLength, numeric, live, callback
function Group:AddTextbox(o)
    local win = self.win
    local w = newWidget(self, o, 34)
    w.value = tostring(o.default or "")
    w.default, w.backup, w.focus = w.value, w.value, false
    w.max = o.maxLength or 64
    w.label = win:_mk(w, "Text", Z.txt)
    w.edge = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 7 })
    w.box = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 6 })
    w.txt = win:_mk(w, "Text", Z.txt)
    function w:layout(x, y, wd, vis)
        local t = win.theme
        local bw = math.min(190, wd * 0.6)
        local bx = x + wd - bw
        local maxc = math.max(3, math.floor((bw - 16) / (win.fontSize * 0.55)))
        self.hit = { x, y, wd, 26 }
        self.label.Text = o.text or "Textbox"
        self.label.Position = v2(x, y + 6)
        self.label.Color = c3(t.text)
        self.edge.Position = v2(bx - 1, y - 1); self.edge.Size = v2(bw + 2, 24)
        self.edge.Color = c3(self.focus and t.accent or t.border)
        self.box.Position = v2(bx, y); self.box.Size = v2(bw, 22)
        self.box.Color = c3(t.background)
        local s, dimmed = self.value, false
        if self.focus then
            s = s .. ((os.clock() % 1 < 0.5) and "|" or " ")
            if #s > maxc then s = string.sub(s, -maxc) end
        elseif s == "" then
            s, dimmed = trunc(o.placeholder or "", maxc), true
        else
            s = trunc(s, maxc)
        end
        self.txt.Text = s
        self.txt.Position = v2(bx + 8, y + 4)
        self.txt.Color = c3(dimmed and mix(t.text, t.background, 0.55) or t.text)
        setvis(self, vis)
    end
    function w:_char(ch)
        if o.numeric and not string.match(ch, "^[%d%.%-]$") then return end
        if #self.value >= self.max then return end
        self.value = self.value .. ch
        if o.live then fire(self) end
    end
    function w:_backspace()
        if #self.value > 0 then
            self.value = string.sub(self.value, 1, -2)
            if o.live then fire(self) end
        end
    end
    function w:_blur()
        self.focus = false
        if win.typing == self then win.typing = nil end
        if not o.live and self.value ~= self.backup then fire(self) end
    end
    function w:_enter() self:_blur() end
    function w:_escape()
        local changed = self.value ~= self.backup
        self.value = self.backup
        self.focus = false
        if win.typing == self then win.typing = nil end
        if o.live and changed then fire(self) end
    end
    function w:click() win:_focus(self) end
    function w:Set(v, silent) self.value = tostring(v); if not silent then fire(self) end end
    function w:Get() return self.value end
    function w:GetNumber() return tonumber(self.value) end
    function w:Reset() self:Set(self.default) end
    function w:save() return self.value end
    function w:load(v) self:Set(v) end
    return w
end

-- dropdown list: single or multi select, searchable when long, scrollable.
-- options: text, flag, values, default, multi, allowNone, search, maxRows, callback
function Group:AddDropdown(o)
    local win = self.win
    local w = newWidget(self, o, 34)
    w.values = o.values or {}
    w.multi = o.multi == true
    w.allowNone = o.allowNone == true
    w.maxRows = clamp(o.maxRows or 8, 3, 14)
    w.query, w.scroll, w.filtered, w.sel = "", 0, {}, {}
    w.rowHits = {}
    w.label = win:_mk(w, "Text", Z.txt)
    w.edge = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 7 })
    w.box = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 6 })
    w.txt = win:_mk(w, "Text", Z.txt)
    w.arrow = win:_mk(w, "Text", Z.txt)

    -- popup drawings (not part of w.objs; shown only while open)
    local pop = {}
    w.pedge = win:_mk(nil, "Square", Z.popedge, { Filled = true, Corner = 9 })
    w.pbg = win:_mk(nil, "Square", Z.popbg, { Filled = true, Corner = 8 })
    w.sbox = win:_mk(nil, "Square", Z.poprow, { Filled = true, Corner = 5 })
    w.stx = win:_mk(nil, "Text", Z.poptxt)
    w.thumb = win:_mk(nil, "Square", Z.poptxt, { Filled = true, Corner = 2 })
    pop[#pop + 1] = w.pedge; pop[#pop + 1] = w.pbg; pop[#pop + 1] = w.sbox; pop[#pop + 1] = w.stx; pop[#pop + 1] = w.thumb
    w.rows = {}
    for i = 1, w.maxRows do
        local r = {
            bg = win:_mk(nil, "Square", Z.poprow, { Filled = true, Corner = 5 }),
            chk = win:_mk(nil, "Square", Z.poptxt, { Filled = true, Corner = 3 }),
            tx = win:_mk(nil, "Text", Z.poptxt),
        }
        w.rows[i] = r
        pop[#pop + 1] = r.bg; pop[#pop + 1] = r.chk; pop[#pop + 1] = r.tx
    end
    local function hidePop() for _, d in ipairs(pop) do d.Visible = false end end

    local function sync()
        if w.multi then
            local arr = {}
            for _, v in ipairs(w.values) do if w.sel[v] then arr[#arr + 1] = v end end
            w.value = arr
        end
    end
    local function isSel(v)
        if w.multi then return w.sel[v] == true end
        return w.value == v
    end

    if w.multi then
        local d = o.default
        if type(d) == "table" then for _, v in ipairs(d) do w.sel[v] = true end
        elseif d ~= nil and d ~= "" then w.sel[d] = true end
        sync()
        w.default = {}
        for i, v in ipairs(w.value) do w.default[i] = v end
    else
        w.value = o.default
        if w.value == nil then w.value = w.allowNone and "" or (w.values[1] or "") end
        w.default = w.value
    end

    function w:isSearch()
        if o.search ~= nil then return o.search end
        return #self.values > 6
    end
    function w:_filter()
        local q, out = string.lower(self.query), {}
        for _, v in ipairs(self.values) do
            if q == "" or string.find(string.lower(tostring(v)), q, 1, true) then out[#out + 1] = v end
        end
        self.filtered = out
        self.scroll = clamp(self.scroll, 0, math.max(0, #out - self.maxRows))
    end
    function w:scrollBy(n)
        self.scroll = clamp(self.scroll + n, 0, math.max(0, #self.filtered - self.maxRows))
    end
    function w:_pick(v)
        if self.multi then
            self.sel[v] = (not self.sel[v]) or nil
            sync()
            fire(self)
        else
            if self.allowNone and self.value == v then self:Set("") else self:Set(v) end
            win.openDrop = nil
        end
    end
    function w:_char(ch)
        if #self.query < 24 then
            self.query = self.query .. ch
            self.scroll = 0
            self:_filter()
        end
    end
    function w:_backspace()
        if #self.query > 0 then
            self.query = string.sub(self.query, 1, -2)
            self.scroll = 0
            self:_filter()
        end
    end
    function w:_enter()
        if not self.multi and self.query ~= "" and #self.filtered > 0 then
            self:_pick(self.filtered[1])
        else
            win.openDrop = nil
        end
    end
    function w:_escape() win.openDrop = nil end

    function w:hide()
        setvis(self, false)
        hidePop()
    end

    local function display(maxc)
        if w.multi then
            local n = #w.value
            if n == 0 then return "None" end
            local names = {}
            for i, v in ipairs(w.value) do names[i] = tostring(v) end
            local joined = table.concat(names, ", ")
            if #joined <= maxc then return joined end
            return trunc(names[1] .. " +" .. (n - 1), maxc)
        end
        if w.value == "" or w.value == nil then return "None" end
        return trunc(w.value, maxc)
    end

    function w:layout(x, y, wd, vis)
        local t = win.theme
        local fs = win.fontSize
        local bw = math.min(170, wd * 0.6)
        local bx = x + wd - bw
        local open = vis and win.openDrop == self
        self.hit = { x, y, wd, 26 }
        self.label.Text = o.text or "Dropdown"
        self.label.Position = v2(x, y + 6)
        self.label.Color = c3(t.text)
        self.edge.Position = v2(bx - 1, y - 1); self.edge.Size = v2(bw + 2, 24)
        self.edge.Color = c3(open and t.accent or t.border)
        self.box.Position = v2(bx, y); self.box.Size = v2(bw, 22)
        self.box.Color = c3(t.background)
        self.txt.Text = display(math.max(3, math.floor((bw - 30) / (fs * 0.55))))
        self.txt.Position = v2(bx + 8, y + 4)
        self.txt.Color = c3(t.text)
        self.arrow.Text = "v"
        self.arrow.Position = v2(bx + bw - 16, y + 4)
        self.arrow.Color = c3(mix(t.text, t.background, 0.4))
        setvis(self, vis)

        self.rowHits, self.popRect, self.scrollbar = {}, nil, nil
        if not open then self.scrollDrag = nil hidePop() return end

        local search = self:isSearch()
        local nf = #self.filtered
        local nrows = math.max(1, math.min(self.maxRows, nf))
        local sh = search and 28 or 0
        local ph = sh + 8 + nrows * 22
        local py = y + 28
        local vp = Workspace.CurrentCamera.ViewportSize
        if py + ph > vp.Y - 6 then py = y - 4 - ph end
        self.popRect = { bx, py, bw, ph }
        local m = win.mouse

        self.pedge.Position = v2(bx - 1, py - 1); self.pedge.Size = v2(bw + 2, ph + 2); self.pedge.Color = c3(t.accent)
        self.pbg.Position = v2(bx, py); self.pbg.Size = v2(bw, ph); self.pbg.Color = c3(mix(t.group, t.background, 0.35))
        self.pedge.Visible, self.pbg.Visible = true, true

        if search then
            self.sbox.Position = v2(bx + 6, py + 4); self.sbox.Size = v2(bw - 12, 20); self.sbox.Color = c3(t.background)
            local s, dimmed = self.query, false
            if s == "" then s, dimmed = "Search...", true
            else
                s = s .. ((os.clock() % 1 < 0.5) and "|" or " ")
            end
            self.stx.Text = s
            self.stx.Position = v2(bx + 12, py + 8)
            self.stx.Color = c3(dimmed and mix(t.text, t.background, 0.55) or t.text)
            self.sbox.Visible, self.stx.Visible = true, true
        else
            self.sbox.Visible, self.stx.Visible = false, false
        end

        local maxc = math.max(3, math.floor((bw - 44) / (fs * 0.55)))
        for i = 1, self.maxRows do
            local r = self.rows[i]
            local v = self.filtered[self.scroll + i]
            local ry = py + sh + 4 + (i - 1) * 22
            if i <= nrows and v ~= nil then
                local hover = m and inside(m, bx + 4, ry, bw - 8, 22)
                local sel = isSel(v)
                self.rowHits[#self.rowHits + 1] = { bx + 4, ry, bw - 8, 22, v }
                r.bg.Position = v2(bx + 4, ry); r.bg.Size = v2(bw - 8, 22)
                r.bg.Color = c3(hover and mix(t.group, t.accent, 0.28) or mix(t.group, t.accent, 0.12))
                r.bg.Visible = hover or (sel and not self.multi)
                if self.multi then
                    r.chk.Position = v2(bx + 10, ry + 5); r.chk.Size = v2(12, 12)
                    r.chk.Color = c3(sel and t.accent or t.border)
                    r.chk.Visible = true
                    r.tx.Position = v2(bx + 28, ry + 4)
                else
                    r.chk.Visible = false
                    r.tx.Position = v2(bx + 12, ry + 4)
                end
                r.tx.Text = trunc(v, maxc)
                r.tx.Color = c3(sel and t.accent or t.text)
                r.tx.Visible = true
            elseif i == 1 and nf == 0 then
                r.bg.Visible, r.chk.Visible = false, false
                r.tx.Text = "No matches"
                r.tx.Position = v2(bx + 12, ry + 4)
                r.tx.Color = c3(mix(t.text, t.background, 0.55))
                r.tx.Visible = true
            else
                r.bg.Visible, r.chk.Visible, r.tx.Visible = false, false, false
            end
        end

        if nf > self.maxRows then
            local trackY, trackH = py + sh + 4, nrows * 22
            local th = math.max(16, trackH * self.maxRows / nf)
            local ty = trackY + (trackH - th) * self.scroll / (nf - self.maxRows)
            self.thumb.Position = v2(bx + bw - 6, ty); self.thumb.Size = v2(3, th)
            self.thumb.Color = c3(mix(t.text, t.background, 0.5))
            self.thumb.Visible = true
            self.scrollbar = { x = bx + bw - 10, y = trackY, w = 10, h = trackH, thumbY = ty, thumbH = th }
        else
            self.thumb.Visible = false
        end
    end

    function w:Set(v, silent)
        if self.multi then
            self.sel = {}
            if type(v) == "table" then for _, n in ipairs(v) do self.sel[n] = true end
            elseif v ~= nil and v ~= "" then self.sel[v] = true end
            sync()
        else
            self.value = (v == nil) and "" or v
        end
        if not silent then fire(self) end
    end
    function w:Get()
        if self.multi then
            local c = {}
            for i, v in ipairs(self.value) do c[i] = v end
            return c
        end
        return self.value
    end
    function w:IsSelected(name) return isSel(name) end
    function w:Reset() self:Set(self.default) end
    function w:SetValues(vals)
        self.values = vals
        if self.multi then
            local keep = {}
            for _, v in ipairs(vals) do if self.sel[v] then keep[v] = true end end
            self.sel = keep
            sync()
        else
            local found = (self.allowNone and self.value == "")
            for _, v in ipairs(vals) do if v == self.value then found = true end end
            if not found then self.value = self.allowNone and "" or (vals[1] or "") end
        end
        self:_filter()
    end
    function w:click() win:_openDropdown(self) end
    function w:save() return self:Get() end
    function w:load(v) self:Set(v) end
    w:_filter()
    return w
end

function Group:AddColorways()
    local win = self.win
    local height = math.ceil(#ThemeOrder / 3) * 48 + 4
    local w = newWidget(self, {}, height)
    w.chips, w.rects = {}, {}
    for i, name in ipairs(ThemeOrder) do
        w.chips[i] = {
            name = name,
            edge = win:_mk(w, "Square", Z.ctrl, { Filled = true, Corner = 9 }),
            bg = win:_mk(w, "Square", Z.ctrl2, { Filled = true, Corner = 8 }),
            bar = win:_mk(w, "Square", Z.txt, { Filled = true, Corner = 3 }),
            tx = win:_mk(w, "Text", Z.txt),
        }
    end
    function w:layout(x, y, wd, vis)
        local t = win.theme
        self.hit = { x, y, wd, self.h }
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
            if hitIn(m, r) then win:ApplyTheme(self.chips[i].name) return end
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
    self.shown, self.headVis = false, false
end

function Group:layout(x, y, wd, top, bottom)
    local win, t = self.win, self.win.theme
    local rowsH = 0
    for _, w in ipairs(self.widgets) do
        if w.measureHeight then w:measureHeight() end
        rowsH = rowsH + w.h + 8
    end
    local h = self.collapsed and 40 or (12 + 22 + rowsH + 4)
    local vy, vb = math.max(y, top), math.min(y + h, bottom)
    local vh = vb - vy
    self.fx, self.fy, self.fw = x, y, wd
    self.shown = vh >= 24
    self.headVis = self.shown and y + 6 >= top and y + 30 <= bottom
    self.edge.Visible, self.frame.Visible = self.shown, self.shown
    self.head.Visible = self.headVis
    if self.shown then
        self.edge.Position = v2(x, vy); self.edge.Size = v2(wd, vh); self.edge.Color = c3(t.border)
        self.frame.Position = v2(x + 1, vy + 1); self.frame.Size = v2(wd - 2, vh - 2); self.frame.Color = c3(t.group)
    end
    if self.headVis then
        self.head.Text = string.upper(self.title) .. (self.collapsed and "  +" or "")
        self.head.Position = v2(x + 12, y + 11)
        self.head.Color = c3(t.accent)
    end
    local yy = y + 12 + 22
    for _, w in ipairs(self.widgets) do
        local vis = self.shown and not self.collapsed and yy >= top and (yy + w.h <= bottom)
        if vis then w:layout(x + 12, yy, wd - 24, true) else w:hide() end
        yy = yy + w.h + 8
    end
    return h
end

function Group:_click(m)
    if not self.shown then return false end
    if self.headVis and inside(m, self.fx, self.fy, self.fw, 32) then self.collapsed = not self.collapsed; return true end
    if self.collapsed then return false end
    for _, w in ipairs(self.widgets) do
        if w.vis and hitIn(m, w.hit) then w:click(m); return true end
    end
    return false
end

function Group:_rclick(m)
    if not self.shown or self.collapsed then return false end
    for _, w in ipairs(self.widgets) do
        if w.vis and w.rclick and hitIn(m, w.hit) then w:rclick(m); return true end
    end
    return false
end

-- ---------------------------------------------------------------- tabs
function Window:_tabRect(i)
    local step = math.min(46, (self.h - 84) / math.max(1, #self.tabs))
    local size = math.min(40, step - 4)
    return self.x + 32 - size / 2, self.y + 16 + (i - 1) * step, size
end

function Window:AddTab(name, icon)
    local tab = setmetatable({ win = self, name = name, groups = {}, cols = self.cols, objs = {}, scroll = 0, target = 0, maxScroll = 0, viewH = 300 }, Tab)
    tab.hi = self:_mk(self.chrome, "Square", Z.panelhi, { Filled = true, Corner = 10 })
    tab.sbTrack = self:_mk(tab, "Square", Z.group2, { Filled = true, Corner = 2 })
    tab.sbThumb = self:_mk(tab, "Square", Z.ctrl, { Filled = true, Corner = 2 })
    local data = getIcon(icon or TabIcons[string.lower(name)] or "circle")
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
    if type(tab) == "table" then
        if self.typing then self.typing:_blur() end
        self.selected = tab
        self.openDrop = nil
    end
end

function Tab:_hide()
    for _, g in ipairs(self.groups) do g:_hide() end
    for _, d in ipairs(self.objs) do d.Visible = false end
end

-- Page Up / Page Down call these
function Tab:ScrollPage(dir) self.target = clamp(self.target + dir * self.viewH * 0.85, 0, self.maxScroll) end
function Tab:ScrollBy(px) self.target = clamp(self.target + px, 0, self.maxScroll) end
function Tab:ScrollTo(px) self.target = clamp(px, 0, self.maxScroll) end

function Tab:layout()
    local win, t = self.win, self.win.theme
    local top, bottom = win.y + 52, win.y + win.h - 14
    local cx, cw = win.x + 80, win.w - 80 - 28
    local cols, gap = self.cols, 14
    local colw = (cw - gap * (cols - 1)) / cols

    self.target = clamp(self.target, 0, self.maxScroll)
    self.scroll = self.scroll + (self.target - self.scroll) * 0.35
    if math.abs(self.target - self.scroll) < 0.5 then self.scroll = self.target end

    local start = top + 10 - math.floor(self.scroll)
    local ys = {}
    for i = 1, cols do ys[i] = start end
    for _, g in ipairs(self.groups) do
        local c = math.min(g.col, cols)
        local h = g:layout(cx + (c - 1) * (colw + gap), ys[c], colw, top, bottom)
        ys[c] = ys[c] + h + gap
    end
    local maxY = start
    for i = 1, cols do if ys[i] > maxY then maxY = ys[i] end end
    local contentH = (maxY - gap - start) + 20
    self.viewH = bottom - top
    self.maxScroll = math.max(0, contentH - self.viewH)

    -- scrollbar
    local show = self.maxScroll > 0
    self.scrollbar = nil
    self.sbTrack.Visible, self.sbThumb.Visible = show, show
    if show then
        local trackY, trackH = top + 10, self.viewH - 20
        local th = math.max(24, trackH * self.viewH / contentH)
        local ty = trackY + (trackH - th) * (self.scroll / self.maxScroll)
        local sx = win.x + win.w - 14
        self.scrollbar = { x = sx - 5, y = trackY, w = 14, h = trackH, thumbY = ty, thumbH = th }
        self.sbTrack.Position = v2(sx, trackY); self.sbTrack.Size = v2(4, trackH); self.sbTrack.Color = c3(t.border)
        self.sbThumb.Position = v2(sx, ty); self.sbThumb.Size = v2(4, th); self.sbThumb.Color = c3(t.accent)
    end
end

function Tab:_click(m)
    for _, g in ipairs(self.groups) do
        if g:_click(m) then return true end
    end
    return false
end
function Tab:_rclick(m)
    for _, g in ipairs(self.groups) do
        if g:_rclick(m) then return true end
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
    win.toggleKey = (o.toggleKey and KEYS[o.toggleKey]) and o.toggleKey or "RSHIFT"
    win.cols = clamp(o.columns or 2, 1, 3)
    win.folder = o.folder or "matcha-ui"
    win.autoSave = o.autoSave ~= false
    win._pendingSessionLoad = win.autoSave
    win.onUnload = o.onUnload
    win.captureOpt = o.captureInput
    win.tabs, win.flags, win._all, win._texts, win._binds = {}, {}, {}, {}, {}
    self.Windows[#self.Windows + 1] = win
    win._kp, win._nextRep, win._np, win._lp = {}, {}, {}, {}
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
    win.tipTx = win:_mk(nil, "Text", Z.tiptxt, { Center = true })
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

    win._conn = RunService.Heartbeat:Connect(function()
        if win.destroyed then return end
        local ok, err = pcall(function() win:_update() end)
        if not ok then
            -- A failed frame must not leave a frozen, partially drawn menu.
            win:Destroy()
            warn("matcha-ui unloaded after an update error: " .. tostring(err))
        end
    end)
    return win
end

function Window:Show() self.visible = true end
function Window:Hide()
    if self.typing then self.typing:_blur() end
    self.visible = false
    self.openDrop, self.drag, self.activeWidget, self.listening = nil, nil, nil, nil
    for _, d in ipairs(self._all) do pcall(function() d.Visible = false end) end
    for _, tab in ipairs(self.tabs) do tab._shown = false end
    self:_applyCapture(false)
end
function Window:Toggle() if self.visible then self:Hide() else self:Show() end end
function Window:IsVisible() return self.visible end

function Window:SetKeybindList(visible)
    self.keybindListVisible = visible and true or false
    if not self._keyList and self.keybindListVisible then
        local owner = { objs = {}, rows = {} }
        if self._keyListPosition then owner.x, owner.y = self._keyListPosition[1], self._keyListPosition[2] end
        self._keyList = owner
        owner.edge = self:_mk(owner, "Square", Z.tip, { Filled = true, Corner = 8 })
        owner.bg = self:_mk(owner, "Square", Z.tip, { Filled = true, Corner = 7 })
        owner.title = self:_mk(owner, "Text", Z.tiptxt)
        for i = 1, 14 do owner.rows[i] = self:_mk(owner, "Text", Z.tiptxt) end
    end
    if self._keyList and not self.keybindListVisible then
        self._keyList.drag = nil
        setvis(self._keyList, false)
    end
end

function Window:_inputKeybindList(m, clicked, down, active)
    local panel = self._keyList
    if not panel or not self.keybindListVisible or not panel.hit then return false end
    if not active then panel.drag = nil return false end
    if panel.drag then
        if down then
            local vp = Workspace.CurrentCamera.ViewportSize
            panel.x = clamp(m.X - panel.drag.ox, 0, math.max(0, vp.X - panel.hit[3]))
            panel.y = clamp(m.Y - panel.drag.oy, 0, math.max(0, vp.Y - panel.hit[4]))
        else
            panel.drag = nil
        end
        return true
    end
    if hitIn(m, panel.hit) then
        if clicked and m.Y <= panel.hit[2] + 28 and not self.drag and not self.activeWidget then
            panel.drag = { ox = m.X - panel.x, oy = m.Y - panel.y }
        end
        return true
    end
    return false
end

function Window:_drawKeybindList()
    local panel = self._keyList
    if not panel or not self.keybindListVisible then return end
    local entries = {}
    for _, bind in ipairs(self._binds) do
        if bind.list and bind.key ~= "None" and #entries < 14 then entries[#entries + 1] = bind end
    end
    local t, fs = self.theme, self.fontSize
    local rowH, width = fs + 7, 180
    local lines = {}
    for i, bind in ipairs(entries) do
        lines[i] = "[" .. bind.key .. "] " .. bind.bindName
        width = math.max(width, #lines[i] * fs * 0.6 + 20)
    end
    local vp = Workspace.CurrentCamera.ViewportSize
    width = math.min(width, vp.X - 24)
    local x, y = panel.x or 12, panel.y or 120
    local height = 32 + math.max(1, #entries) * rowH
    x = clamp(x, 0, math.max(0, vp.X - width))
    y = clamp(y, 0, math.max(0, vp.Y - height))
    panel.x, panel.y = x, y
    panel.hit = { x, y, width, height }
    panel.edge.Position = v2(x - 1, y - 1); panel.edge.Size = v2(width + 2, height + 2); panel.edge.Color = c3(t.border)
    panel.bg.Position = v2(x, y); panel.bg.Size = v2(width, height); panel.bg.Color = c3(t.group)
    panel.title.Text = "Keybinds"; panel.title.Position = v2(x + 10, y + 8); panel.title.Color = c3(t.text)
    setvis(panel, true)
    for i, row in ipairs(panel.rows) do
        local bind = entries[i]
        row.Visible = bind ~= nil or (i == 1 and #entries == 0)
        if row.Visible then
            row.Text = bind and trunc(lines[i], math.floor((width - 20) / (fs * 0.6))) or "No keybinds assigned"
            row.Position = v2(x + 10, y + 30 + (i - 1) * rowH)
            row.Color = c3(bind and not bind.bindOnly and bind:GetState() and t.accent or mix(t.text, t.background, 0.4))
        end
    end
    for _, obj in ipairs({ panel.title, table.unpack(panel.rows) }) do
        local font = fontOf(self.fontName)
        if font then obj.Font = font end
        obj.Size = fs; obj.Outline = self.outline
    end
end

function Window:Destroy()
    if self.destroyed then return end
    if self.autoSave and not self._pendingSessionLoad then self:SaveSettings() end
    self:_applyCapture(false)
    self.destroyed = true
    if self._conn then pcall(function() self._conn:Disconnect() end) end
    for _, d in ipairs(self._all) do
        pcall(function() d.Visible = false end)
        pcall(function() d:Remove() end)
    end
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

-- input capture (stops the game receiving input while you use the menu)
function Window:_applyCapture(want)
    want = want and true or false
    if want ~= self._captured then
        self._captured = want
        pcall(function() setrobloxinput(not want) end)
    end
end

-- key helpers ---------------------------------------------------------
function Window:_edge(name)
    local d = keyDown(name)
    local was = self._np[name]
    self._np[name] = d
    return d and not was
end

function Window:_pressed(vk, rep)
    local d = iskeypressed(vk) and true or false
    local now = os.clock()
    local was = self._kp[vk]
    local fired = false
    if d then
        if not was then
            fired = true
            self._nextRep[vk] = now + 0.4
        elseif rep and now >= (self._nextRep[vk] or 0) then
            fired = true
            self._nextRep[vk] = now + 0.04
        end
    end
    self._kp[vk] = d
    return fired
end

function Window:_snapshot()
    for _, vk in ipairs(TYPE_VKS) do self._kp[vk] = iskeypressed(vk) and true or false end
    for _, vk in ipairs({ 0x08, 0x0D, 0x1B, 0x21, 0x22, 0x26, 0x28 }) do self._kp[vk] = iskeypressed(vk) and true or false end
    for _, n in ipairs(BINDABLE) do self._lp[n] = keyDown(n) end
end

function Window:_focus(w)
    if self.typing and self.typing ~= w then self.typing:_blur() end
    self.openDrop, self.listening = nil, nil
    self.typing = w
    w.focus, w.backup = true, w.value
    self:_snapshot()
end

function Window:_startListen(b)
    if self.typing then self.typing:_blur() end
    self.openDrop = nil
    self.listening = b
    self:_snapshot()
end

function Window:_openDropdown(w)
    if self.typing then self.typing:_blur() end
    self.listening = nil
    self.openDrop = w
    w.scrollDrag = nil
    w.query, w.scroll = "", 0
    w:_filter()
    if not w.multi then
        for i, v in ipairs(w.filtered) do
            if v == w.value then w.scroll = clamp(i - 1 - math.floor(w.maxRows / 2), 0, math.max(0, #w.filtered - w.maxRows)) break end
        end
    end
    if w:isSearch() then self:_snapshot() end
end

function Window:_listenKeys()
    local b = self.listening
    if self:_pressed(0x1B) then self.listening = nil return end
    if self:_pressed(0x08) then
        if b.allowNone then b:SetKey("None") end
        self.listening = nil
        return
    end
    for _, name in ipairs(BINDABLE) do
        local d = keyDown(name)
        if d and not self._lp[name] then
            b:SetKey(name)
            self.listening = nil
            return
        end
        self._lp[name] = d
    end
end

function Window:_typeKeys(t)
    local shift = iskeypressed(0x10)
    for _, vk in ipairs(TYPE_VKS) do
        if self:_pressed(vk, true) then
            local pair = TYPE[vk]
            t:_char(shift and pair[2] or pair[1])
        end
    end
    if self:_pressed(0x08, true) then t:_backspace() end
    if self:_pressed(0x0D) then t:_enter() end
    if self:_pressed(0x1B) then t:_escape() end
end

function Window:_keys()
    if self.listening then self:_listenKeys() return end
    local dd = self.openDrop
    local target = self.typing or ((dd and dd:isSearch()) and dd or nil)
    if target then self:_typeKeys(target) end
    if self.openDrop then
        local w = self.openDrop
        if self:_pressed(0x28, true) then w:scrollBy(1) end
        if self:_pressed(0x26, true) then w:scrollBy(-1) end
        if self:_pressed(0x22, true) then w:scrollBy(w.maxRows) end
        if self:_pressed(0x21, true) then w:scrollBy(-w.maxRows) end
        return
    end
    if self.typing then return end
    local tab = self.selected
    if tab then
        if self:_pressed(0x22, true) then tab:ScrollPage(1) end   -- Page Down
        if self:_pressed(0x21, true) then tab:ScrollPage(-1) end  -- Page Up
    end
end

function Window:_updateBinds(active, blocked)
    for _, b in ipairs(self._binds) do
        if not b.bindOnly and b.key ~= "None" then
            local d = (active and not blocked and keyDown(b.key)) or false
            if b.mode == "toggle" then
                if d and not b.prevDown then b:flip() end
            elseif b.mode == "hold" then
                if d ~= b.prevDown then b:setState(d) end
            end
            b.prevDown = d
        end
    end
end

-- mouse input ----------------------------------------------------------
function Window:_input(m, clicked, down, clicked2)
    local vp = Workspace.CurrentCamera.ViewportSize
    if self.listening then
        if clicked then self.listening = nil end
        return
    end
    if self.typing and clicked then
        local w = self.typing
        if not (w.vis and hitIn(m, w.hit)) then w:_blur() end
    end
    if self.openDrop then
        local w = self.openDrop
        if not w.vis then self.openDrop = nil return end
        local bar = w.scrollbar
        if w.scrollDrag ~= nil then
            if down and bar then
                local travel = bar.h - bar.thumbH
                local fraction = travel > 0 and clamp((m.Y - w.scrollDrag - bar.y) / travel, 0, 1) or 0
                w.scroll = math.floor(fraction * math.max(0, #w.filtered - w.maxRows) + 0.5)
            else
                w.scrollDrag = nil
            end
            return
        end
        if clicked and bar and inside(m, bar.x, bar.y, bar.w, bar.h) then
            local onThumb = m.Y >= bar.thumbY and m.Y <= bar.thumbY + bar.thumbH
            w.scrollDrag = onThumb and (m.Y - bar.thumbY) or bar.thumbH / 2
            local travel = bar.h - bar.thumbH
            local fraction = travel > 0 and clamp((m.Y - w.scrollDrag - bar.y) / travel, 0, 1) or 0
            w.scroll = math.floor(fraction * math.max(0, #w.filtered - w.maxRows) + 0.5)
            return
        end
        if clicked or clicked2 then
            local r = w.popRect
            if r and inside(m, r[1], r[2], r[3], r[4]) then
                for _, h in ipairs(w.rowHits) do
                    if hitIn(m, h) then w:_pick(h[5]) break end
                end
            else
                self.openDrop = nil
            end
        end
        return
    end
    if self.drag then
        if down then
            if self.drag.kind == "move" then
                self.x = clamp(m.X - self.drag.ox, 0, math.max(0, vp.X - self.w))
                self.y = clamp(m.Y - self.drag.oy, 0, math.max(0, vp.Y - self.h))
            elseif self.drag.kind == "scroll" then
                local tab, bar = self.drag.tab, self.drag.bar
                local travel = bar.h - bar.thumbH
                local fraction = travel > 0 and clamp((m.Y - self.drag.offset - bar.y) / travel, 0, 1) or 0
                tab.target = fraction * tab.maxScroll
                tab.scroll = tab.target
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
    if not (clicked or clicked2) or not inside(m, self.x, self.y, self.w, self.h) then return end
    if clicked2 then
        if self.selected then self.selected:_rclick(m) end
        return
    end
    local tab = self.selected
    local bar = tab and tab.scrollbar
    if bar and inside(m, bar.x, bar.y, bar.w, bar.h) then
        local onThumb = m.Y >= bar.thumbY and m.Y <= bar.thumbY + bar.thumbH
        local offset = onThumb and (m.Y - bar.thumbY) or bar.thumbH / 2
        self.drag = { kind = "scroll", tab = tab, bar = bar, offset = offset }
        if not onThumb then
            local travel = bar.h - bar.thumbH
            tab.target = (travel > 0 and clamp((m.Y - offset - bar.y) / travel, 0, 1) or 0) * tab.maxScroll
            tab.scroll = tab.target
        end
        return
    end
    if inside(m, self.x + self.w - 24, self.y + self.h - 24, 24, 24) then
        self.drag = { kind = "resize", w = self.w, h = self.h, mx = m.X, my = m.Y }
        return
    end
    for i, tab in ipairs(self.tabs) do
        local tx, ty, size = self:_tabRect(i)
        if inside(m, tx, ty, size, size) then self:SelectTab(tab) return end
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
        tx.Size = self.fontSize
        tx.Outline = self.outline
    end
    local dim = mix(t.text, t.background, 0.45)

    for _, d in ipairs(self.chrome.objs) do d.Visible = true end
    self.edge.Position = v2(x - 1, y - 1); self.edge.Size = v2(w + 2, h + 2); self.edge.Color = c3(t.border)
    self.bg.Position = v2(x, y); self.bg.Size = v2(w, h); self.bg.Color = c3(t.background)
    self.rail.Position = v2(x + 8, y + 8); self.rail.Size = v2(48, h - 16); self.rail.Color = c3(t.topbar)
    self.topline.Position = v2(x + 64, y + 47); self.topline.Size = v2(w - 72, 1); self.topline.Color = c3(t.border)
    self.titleTx.Text = self.title
    self.titleTx.Size = self.fontSize + 2
    self.titleTx.Position = v2(x + 80, y + 15); self.titleTx.Color = c3(t.text)
    self.subTx.Text = self.subtitle
    self.subTx.Position = v2(x + 80 + #self.title * (self.fontSize + 2) * 0.58 + 10, y + 16)
    self.subTx.Color = c3(dim)

    local tipTab, tipX, tipY, tipSize
    for i, tab in ipairs(self.tabs) do
        local tx, ty, size = self:_tabRect(i)
        local sel = self.selected == tab
        local hover = inside(m, tx, ty, size, size)
        tab.hi.Position = v2(tx, ty); tab.hi.Size = v2(size, size)
        tab.hi.Color = c3(sel and mix(t.topbar, t.accent, 0.18) or mix(t.topbar, t.text, 0.07))
        tab.hi.Visible = sel or hover
        if tab.img then
            local iconSize = math.min(20, size - 8)
            tab.img.Size = v2(iconSize, iconSize)
            tab.img.Position = v2(x + 32 - iconSize / 2, ty + (size - iconSize) / 2)
            tab.img.Transparency = (sel or hover) and 1 or 0.55
        else
            tab.fall.Position = v2(x + 32, ty + (size - self.fontSize) / 2)
            tab.fall.Color = c3(sel and t.accent or dim)
        end
        if hover then tipTab, tipX, tipY, tipSize = tab, tx, ty, size end
    end

    if tipTab then
        local name = tostring(tipTab.name):match("^%s*(.-)%s*$")
        self.tipTx.Text = name
        local textWidth = 0
        local proportional = self.fontName == "UI" or self.fontName == "System" or self.fontName == "SystemBold"
        for i = 1, #name do
            local ch = name:sub(i, i)
            local em = 0.58
            if proportional then
                if ch == " " then em = 0.28
                elseif ch:find("[ilI%.,:;!'|]") then em = 0.24
                elseif ch:find("[frt%(%)]") then em = 0.34
                elseif ch:find("[mwMW@%%]") then em = 0.80
                elseif ch:find("[A-Z]") then em = 0.64
                else em = 0.51 end
            end
            textWidth = textWidth + self.fontSize * em
        end
        -- Some renderers update bounds one frame after Text changes. Only use
        -- measurements once the same name, font and size have been rendered.
        local measureKey = name .. "\0" .. self.fontName .. "\0" .. tostring(self.fontSize)
        if self._tipMeasureKey == measureKey and self._tipBoundsSupported ~= false then
            local ok, bounds = pcall(function() return self.tipTx.TextBounds end)
            if ok and bounds and type(bounds.X) == "number" and bounds.X > 0 then
                textWidth = bounds.X
                self._tipBoundsSupported = true
            else
                self._tipBoundsSupported = false
            end
        end
        self._tipMeasureKey = measureKey
        local padding, th = 6, self.fontSize + 10
        local tw = math.ceil(textWidth) + padding * 2
        local vp = Workspace.CurrentCamera.ViewportSize
        local tooltipX = tipX + tipSize + 4
        if tooltipX + tw > vp.X then tooltipX = tipX - tw - 4 end
        local tooltipY = tipY + (tipSize - th) / 2
        self.tipBg.Position = v2(tooltipX, tooltipY); self.tipBg.Size = v2(tw, th); self.tipBg.Color = c3(t.group)
        self.tipTx.Position = v2(tooltipX + tw / 2, tooltipY + th / 2); self.tipTx.Color = c3(t.text)
    end
    self.tipBg.Visible, self.tipTx.Visible = tipTab ~= nil, tipTab ~= nil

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

    self.gripA.From = v2(x + w - 6, y + h - 14); self.gripA.To = v2(x + w - 14, y + h - 6); self.gripA.Color = c3(dim)
    self.gripB.From = v2(x + w - 6, y + h - 9);  self.gripB.To = v2(x + w - 9, y + h - 6);  self.gripB.Color = c3(dim)
    local resizing = self.drag and self.drag.kind == "resize"
    self.sizeTx.Visible = resizing and true or false
    if resizing then
        self.sizeTx.Text = self.w .. " x " .. self.h
        self.sizeTx.Position = v2(x + w - 100, y + h - 22)
        self.sizeTx.Color = c3(dim)
    end

    if not self.activeWidget then
        local sw, sh = self.flags.ui_w, self.flags.ui_h
        if sw then sw.value = self.w end
        if sh then sh.value = self.h end
    end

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
    self:_stepSettings()
    local down, down2 = ismouse1pressed(), ismouse2pressed()
    local clicked, clicked2 = down and not self._down, down2 and not self._down2
    self._down, self._down2 = down, down2
    local active = isrbxactive()

    local blocked = self.typing ~= nil or self.listening ~= nil or (self.openDrop ~= nil and self.openDrop:isSearch())
    local pressed = self:_edge(self.toggleKey)
    if pressed and active and not blocked then self:Toggle() end
    self:_updateBinds(active, blocked)

    local mouse = LocalPlayer:GetMouse()
    local m = { X = mouse.X + Library.CursorOffset[1], Y = mouse.Y + Library.CursorOffset[2] }
    self.mouse = m
    local listInput = self:_inputKeybindList(m, clicked, down, active)
    if active and self.visible then
        self:_keys()
        if not listInput or self.drag or self.activeWidget then self:_input(m, clicked, down, clicked2) end
    end
    if self.destroyed then return end
    if self.visible then self:_draw(m) end
    self:_drawKeybindList()

    local enabled, cap = true, self.captureOpt
    if type(cap) == "function" then
        local ok, r = pcall(cap)
        enabled = ok and r ~= false
    elseif cap == false then
        enabled = false
    end
    local want = active and enabled and (listInput or (self.visible and
        (self.typing ~= nil or self.listening ~= nil or self.drag ~= nil or self.activeWidget ~= nil
        or self.openDrop ~= nil or inside(m, self.x, self.y, self.w, self.h))))
    self:_applyCapture(want)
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

function Window:_settingsData()
    local panel = self._keyList
    local data = {
        flags = {}, theme = self.theme, themeName = self.themeName, size = { self.w, self.h },
        position = { self.x, self.y }, keybindListVisible = self.keybindListVisible == true,
        keybindListPosition = panel and { panel.x or 12, panel.y or 120 } or self._keyListPosition,
    }
    for flag, w in pairs(self.flags) do
        if w.saveable and w.save then data.flags[flag] = w:save() end
    end
    return data
end

function Window:SaveConfig(name)
    local data = self:_settingsData()
    makefolder(self.folder .. "/configs")
    writefile(self:_cfgPath(name), HttpService:JSONEncode(data))
end

function Window:LoadConfig(name)
    local p = self:_cfgPath(name)
    if not isfile(p) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(p)) end)
    if not ok or type(data) ~= "table" then return false end
    return self:_applySettingsData(data)
end

function Window:_applySettingsData(data)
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
    local vp = Workspace.CurrentCamera.ViewportSize
    if type(data.position) == "table" then
        if type(data.position[1]) == "number" then self.x = clamp(data.position[1], 0, math.max(0, vp.X - self.w)) end
        if type(data.position[2]) == "number" then self.y = clamp(data.position[2], 0, math.max(0, vp.Y - self.h)) end
    end
    if type(data.keybindListVisible) == "boolean" then
        self:SetKeybindList(data.keybindListVisible)
        if self.flags.ui_keylist then self.flags.ui_keylist:Set(data.keybindListVisible, true) end
    end
    if type(data.keybindListPosition) == "table" and type(data.keybindListPosition[1]) == "number" and type(data.keybindListPosition[2]) == "number" then
        self._keyListPosition = data.keybindListPosition
        if self._keyList then
            self._keyList.x, self._keyList.y = data.keybindListPosition[1], data.keybindListPosition[2]
        end
    end
    return true
end

-- Restore after the caller has built its controls, then debounce changes to disk.
function Window:SaveSettings()
    local ok, err = pcall(function()
        makefolder(self.folder)
        writefile(self.folder .. "/last-session.json", HttpService:JSONEncode(self:_settingsData()))
    end)
    if not ok and not self._settingsWarning then
        self._settingsWarning = true
        warn("matcha-ui could not save settings: " .. tostring(err))
    end
    return ok
end

function Window:_stepSettings()
    if not self.autoSave then return end
    local now = os.clock()
    if self._pendingSessionLoad then
        self._pendingSessionLoad = false
        local ok, data = pcall(function()
            local path = self.folder .. "/last-session.json"
            if isfile(path) then return HttpService:JSONDecode(readfile(path)) end
        end)
        if ok and type(data) == "table" then
            local applied, err = pcall(function() self:_applySettingsData(data) end)
            if not applied then warn("matcha-ui could not restore settings: " .. tostring(err)) end
        end
    end
    if now < (self._settingsCheckAt or 0) then return end
    self._settingsCheckAt = now + 0.25
    local ok, encoded = pcall(function() return HttpService:JSONEncode(self:_settingsData()) end)
    if not ok then return end
    if encoded ~= self._settingsSnapshot then
        self._settingsSnapshot = encoded
        self._settingsSaveAt = now + 0.75
    end
    if self._settingsSaveAt and now >= self._settingsSaveAt and not self.drag and not self.activeWidget
        and not self.typing and not (self._keyList and self._keyList.drag) then
        if self:SaveSettings() then self._settingsSaveAt = nil else self._settingsSaveAt = now + 5 end
    end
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
    ui:AddToggle({ text = "Keybind list", flag = "ui_keylist", default = false, callback = function(v) win:SetKeybindList(v) end })

    local menu = tab:AddGroup("Menu", 2)
    menu:AddKeybind({
        text = "Menu key", flag = "ui_key", default = win.toggleKey, bindOnly = true, allowNone = false,
        callback = function(k) if k ~= "None" then win.toggleKey = k end end,
    })
    menu:AddButton({ text = "Unload", confirm = true, callback = function() win:Destroy() end })

    local cfg = tab:AddGroup("Configs", 2)
    local nameBox = cfg:AddTextbox({ text = "Name", placeholder = "my_config", maxLength = 24, save = false })
    local pick = cfg:AddDropdown({ text = "Config", values = {}, save = false })
    local status = cfg:AddLabel({ text = "No config selected" })
    local function refresh()
        pick:SetValues(win:ListConfigs())
        if pick.value == "" then status:SetText("No configs yet") end
    end
    cfg:AddButton({ text = "Create from name", callback = function()
        local nm = (string.gsub(nameBox:Get(), "[^%w_%-]", "_"))
        if nm == "" then
            local exists = {}
            for _, c in ipairs(win:ListConfigs()) do exists[c] = true end
            local n = 1
            while exists["config" .. n] do n = n + 1 end
            nm = "config" .. n
        end
        pcall(function() win:SaveConfig(nm) end)
        refresh(); pick:Set(nm, true)
        status:SetText("Created " .. nm)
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
    for _, win in ipairs(self.Windows) do pcall(win.Destroy, win) end
    self.Windows = {}
    if _G.matchaui == self then _G.matchaui = nil end
    if _G.__wraithui_windows then _G.__wraithui_windows = self.Windows end
end

_G.matchaui = Library
return Library
