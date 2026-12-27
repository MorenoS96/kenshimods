# Installed Mods Inventory (as of research)

Game path: `~/.local/share/Steam/steamapps/common/Kenshi/`

| Component | Where | Notes |
|---|---|---|
| Kenshi 1.0.65+ (Steam, via Proton) | `steamapps/common/Kenshi/` | Windows exe running under Steam/Proton |
| RE_Kenshi v0.3.5 | installer run from Downloads; `RE_Kenshi.exe` present | Mod-loader/code-injection layer, ships KenshiLib 0.5.0 |
| BEEP Kenshi Mod Manager v1.2.10 | `beepModManager/` | Load-order manager (Linux/Steam support, category sorting, conflict detection, AI sort) |
| automatic-gates | `mods/automatic-gates/` | KenshiLua script mod with a user-editable `automatic-gates_settings.txt` + log file |

## Intended load order (from `mods.cfg` / BEEP sort)

`mods/data/mods.cfg` currently lists ~25 mods across UI, animations, QoL and scripting layers, e.g.:
Compressed Textures Project, Nice Map, UITweaks, LiveXpBars, KEO, KenshiQOL, **KenshiLua**, KenshiExtensionPlugin, ModConfigMenu, BetterLooting, …

> Note: only `automatic-gates` physically exists under `mods/` right now — the rest are queued in the load-order list (`~/Downloads/kenshi_sorted_load_order.txt`) but not yet downloaded/installed. When they are added, each gets its own `mods/<name>/` folder.

Full guide parsed from Steam guide 1850250979: `~/Downloads/kenshi_load_order_guide.md`.
