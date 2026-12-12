# matcha-ui

Version **1.2.0**.

A Drawing-based UI library for Matcha's LuaVM, with an icon-rail sidebar, player head, colorways,
a built-in settings tab, configs and a resize grip. Icons are [Lucide](https://lucide.dev/).

## Install

```lua
local src = game:HttpGet("https://raw.githubusercontent.com/onlywraith/Wraith-UI/main/main.lua")
loadstring(src)()
local Library = _G.matchaui
```

Publish `WraithUI/main.lua` as `main.lua` at the root of `onlywraith/Wraith-UI` on the `main` branch, then run `example.lua` in Matcha. The example downloads the published version, so upload local library changes before testing them. Icons work without a custom repository.

## Features

- Left icon rail with hover tooltips and a player head at the bottom
- Settings toggle for a floating keybind list, with active binds highlighted; stays visible when the menu is hidden
- Drag the top bar to move, drag the bottom-right grip to resize (min 640 x 480)
- Toggles, sliders, dropdowns, buttons, labels, collapsible groups, 1-3 columns
- 9 colorways (Matcha, Sakura, Deep Sea, Ultraviolet, Amber, Monochrome, Crimson, Glacier, Mocha) plus custom accent
- Settings tab: colorways, accent RGB, window size, font, font size, text outline, menu key, configs, unload
- Config save / load / delete / autoload (JSON in your workspace folder)
- Automatically saves and restores flagged controls, theme, window size/position, and keybind list visibility/position

## Window options

| Option | Description | Default |
| --- | --- | --- |
| `title`, `subtitle` | Header text | `"matcha ui"`, `""` |
| `size` | `{width, height}` | `{822, 640}` |
| `x`, `y` | Position | centered |
| `columns` | Group columns (1-3) | `2` |
| `toggleKey` | `RSHIFT`, `INSERT`, `DELETE`, `HOME`, `END`, `RCTRL`, `F1`, `F2`, `F4` | `"RSHIFT"` |
| `folder` | Config folder in the Matcha workspace | `"matcha-ui"` |
| `autoSave` | Save and restore the last session automatically | `true` |
| `theme` | Starting colorway | `"Matcha"` |
| `avatar` | Load the player head | `true` |
| `visible` | Initial visibility | `true` |
| `onUnload` | Callback when unloaded | none |

## API

```lua
local win = Library:CreateWindow({ ... })
local tab = win:AddTab("Name", "lucide-icon-name")
local group = tab:AddGroup("Title", columnNumber)

group:AddToggle({ text, flag, default, callback })
group:AddSlider({ text, flag, min, max, step, default, suffix, callback })
group:AddDropdown({ text, flag, values, default, callback })   -- handle:SetValues({...})
group:AddButton({ text, confirm, callback })
group:AddLabel({ text, dim })

win:AddSettingsTab()
win:SelectTab("Name")  win:Show()  win:Hide()  win:Toggle()
win:GetValue(flag)  win:SetValue(flag, value, silent)
win:SaveConfig(name)  win:LoadConfig(name)  win:DeleteConfig(name)  win:ListConfigs()
win:SetAutoload(name)  win:LoadAutoload()
win:ApplyTheme("Sakura")
win:SetKeybindList(true)
win:SaveSettings() -- optional immediate save; changes also save automatically
win:Destroy()
```

Value controls expose `:Get()`, `:Set(v, silent)`, `:Reset()` and `:OnChanged(fn)`.
Attach a keybind with `toggle:AddKeybind({ flag = "feature_key", default = "F4", mode = "toggle" })`.

Double-click a slider's number to type an exact value. Typing replaces the current value;
Enter or clicking away applies it, and Escape cancels. Values respect the slider's range and step.

Enable **Settings > Interface > Keybind list** to show up to 14 assigned binds.
Drag the list by its header to move it, including while the menu is hidden.
Visibility and placement save automatically and with named configs. Keybinds accept `bindName` to customize the list label
and `list = false` to exclude a bind. Toggle-attached binds use the toggle's label by default.
The example includes an F4 bind for Enable feature.

Your latest settings are saved to `folder/last-session.json` after changes settle and on unload.
They restore on the first frame after your controls are created, including their callbacks.
Give controls stable, unique `flag` names to remember their values; `save = false` excludes a control.
Each hub should use its own `folder`. No config creation or `LoadAutoload()` call is required.
Named configs remain available as manual presets. Set `autoSave = false` in `CreateWindow`
to use only named configs and explicit autoload instead.

## Icons

Pass a Lucide name without an extension (`"house"`, `"code-xml"`, `"map-pin"`,
`"user"`, `"star"`, `"bell-ring"`, `"settings"`, ...). Like Fluent UI, the library
loads Lucide SVGs from jsDelivr through images.weserv.nl as white PNGs and caches them in memory.
The screenshot's tab names have automatic icons, so `win:AddTab("Main")` works too.
Other tab names default to a circle. Hover over an icon to see its tab name.
The rail adjusts spacing to keep the tabs above the avatar as the window resizes.
Set `Library.IconBase` to a custom PNG directory URL ending in `/` to override the service.
If an icon fails to load, the tab shows its first letter instead.

## Notes

- Matcha only reads `.json`, `.txt`, `.lua`, `.luau`, `.cfg`, `.dat`, `.ini` files, so configs are `.json`.
- Drawings are separate from the Roblox instance tree; `win:Destroy()` removes them all.
- The player head needs `HttpGet` access to Roblox thumbnails; if it is blocked, a letter badge is shown.
- Lucide is ISC licensed: https://github.com/lucide-icons/lucide/blob/main/LICENSE
