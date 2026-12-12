-- matcha-ui example: every control, a settings tab, and a config autoload.
local LIB_URL = "https://raw.githubusercontent.com/onlywraith/Wraith-UI/main/main.lua"

local downloaded, source = pcall(function() return game:HttpGet(LIB_URL) end)
if not downloaded or type(source) ~= "string" or source:match("^%s*404") or source:match("^%s*<") or source == "" then
    warn("Could not download matcha-ui. Check that main.lua is published at " .. LIB_URL)
    return
end
local loaded, loadError = pcall(function() loadstring(source)() end)
if not loaded then
    warn("Failed to execute matcha-ui: " .. tostring(loadError))
    return
end
local Library = _G.matchaui
if not Library or type(Library.CreateWindow) ~= "function" then
    warn("Failed to load matcha-ui")
    return
end

-- Optional custom PNG directory (Lucide icons work without this override).
-- Library.IconBase = "https://raw.githubusercontent.com/onlywraith/Wraith-UI/main/icons/"

local win = Library:CreateWindow({
    title = "My Hub",
    subtitle = "v1.0",
    size = { 822, 640 },   -- drag the bottom-right grip to resize (min 640 x 480)
    toggleKey = "RSHIFT",
    folder = "matcha-ui/my_hub",
    columns = 2,
    theme = "Matcha",
    onUnload = function() print("My Hub unloaded") end,
})

-- Tab icons are Lucide names: house, code-xml, map-pin, user, star, bell-ring, settings, ...
local home = win:AddTab("Home", "house")
local main = home:AddGroup("Main", 1)

local enable = main:AddToggle({ text = "Enable feature", flag = "feature", default = true })
local amount = main:AddSlider({ text = "Amount", flag = "amount", min = 0, max = 100, default = 40, suffix = "%" })
main:AddDropdown({ text = "Mode", flag = "mode", values = { "Fast", "Balanced", "Safe" }, default = "Balanced" })
main:AddButton({ text = "Say hello", callback = function() print("hello from matcha-ui") end })

local info = home:AddGroup("Info", 2)
local label = info:AddLabel({ text = "Amount: " .. amount:Get() })
amount:OnChanged(function(v) label:SetText("Amount: " .. v) end)
info:AddButton({ text = "Reset all", confirm = true, callback = function()
    enable:Reset()
    amount:Reset()
end })

win:AddTab("Code", "code-xml"):AddGroup("Scripts", 1):AddLabel({ text = "Your content here" })
win:AddTab("Places", "map-pin"):AddGroup("Waypoints", 1):AddLabel({ text = "Your content here" })
win:AddTab("Players", "user"):AddGroup("List", 1):AddLabel({ text = "Your content here" })
win:AddTab("Favorites", "star"):AddGroup("Saved", 1):AddLabel({ text = "Your content here" })
win:AddTab("Alerts", "bell-ring"):AddGroup("Notifications", 1):AddLabel({ text = "Your content here" })

win:AddSettingsTab() -- colorways, accent, font, size, menu key, configs, unload

win:LoadAutoload()   -- loads the config you marked "Set as autoload"

print(win:GetValue("amount"))
