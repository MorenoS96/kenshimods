# Lua Script Mods with RE_Kenshi + KenshiLua

This is the modern way to make behavioural mods (automatic gates, job management, UI tweaks, etc.) — no C++ required.

## Stack

1. **RE_Kenshi** (installed, v0.3.5) — a code-injection mod loader for Kenshi 1.0.65+. It ships **KenshiLib 0.5.0** and loads plugin DLLs. Install: run the RE_Kenshi installer, or manually add to `Plugins_x64.cfg` in the Kenshi directory:
   ```
   Plugin=RE_Kenshi
   ```
   placed **first**, before `Plugin=RenderSystem_Direct3D11_x64`.
2. **KenshiLua** ([Genpretz/KenshiLua](https://github.com/Genpretz/KenshiLua)) — a DLL extension for RE_Kenshi that embeds a **Lua (LuaJIT) runtime** and exposes most of KenshiLib 0.5.0 to Lua. Install: extract the release into the `mods/` directory and activate it in the launcher.

## How scripts are loaded

- On game start, KenshiLua scans every **active** mod for `.lua` files in `./scripts/init/` and runs them automatically.
- Other `.lua` files under `scripts/` are not auto-loaded unless required or run from the GUI.

Mod layout:

```
mods/MyMod/
├── MyMod.mod                 # (optional; needed only for data/asset changes)
└── scripts/
    ├── init/
    │   └── my_script.lua     # auto-run on game start
    └── utils.lua             # required from init scripts
```

## In-game GUI

- `Ctrl + Shift + L` opens the KenshiLua main GUI: **Script Editor** (load/edit/save/run), **Script Manager**, **Console**, **Logger**.
- Scripts can also be triggered from dialogue (Dialogue Scripting Bridge) or run from the console.

## API surface (docs in the repo's `docs/`)

| Document | Content |
|---|---|
| `BindingsReference.md` | Full KenshiLib→Lua bindings (characters, items, buildings, factions…) |
| `CallbacksReference.md` | Gameplay event callbacks |
| `WorldStateScriptingBridge.md` | Reading/altering world state |
| `DialogueScriptingBridge.md` | Running Lua from dialogue trees |
| `ContainersReference.md` / `ContainerRegistrationExplained.md` | Custom containers |
| `MyGUIReference.md`, `OgreReference.md` | GUI and rendering access |
| `EnumsReference.md` | Game enums available in Lua |
| `LuaLS.md` | Type definitions for Lua Language Server (IDE autocomplete) |

## Pattern used by installed mods

`mods/automatic-gates/` shows the friendly-mod pattern: a plain-text `automatic-gates_settings.txt` with `SETTING=value` lines (out-of-range numbers clamp to the nearest allowed value) and an `automatic-gates_log.txt`. Settings are read at startup, so changes require a game restart (or the Script Editor's Stop button).

## Older scripting route

Pre-2026 script mods used the classic **Script Mod Loader (SML)**; most of it is superseded by KenshiLua. RE_Kenshi-based C++ mods ("MeitouClient / code mods") exist too — see the wiki's [Meitou modding category](https://kenshi.wiki/category/modding).
