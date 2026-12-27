# Forgotten Construction Set (FCS) Guide

The FCS ships with the game (`forgotten construction set.exe`, or pick it in the Steam launcher). It is the official tool for creating and editing `.mod` data files. Almost everything except terrain and VFX can be modified.

## Start screen

- Core game files listed on top, mods from `mods/` at the bottom, each with a checkbox.
- The mod marked **\*ACTIVE\*** is the `.mod` that your edits get saved to.
- Mods at the **bottom** overwrite mods above them — the FCS re-order buttons mirror load order.
- **Create new mod file** → enter a name → the mod appears in the list and a folder is generated in `mods/`.
- **DONE** opens the Game World window.

## Game World window

- Left pane: object categories (buildings, items, characters, factions…).
- Right pane: all objects of the selected category. Right-click → create/edit/delete. Double-click → edit.
- Every object has:
  - **Attributes** (left) — standalone values. Base attributes on every object: *Name* (not required to be unique but avoid duplicates), *Object Type* (fixed), *String ID* (auto-generated, unique — **changing it breaks existing saves**).
  - **References** (right) — links to other objects, can be added/removed and carry extra values. Selecting any attribute or reference shows its description at the bottom of the window.

## Workflow tips

- Do **not** use the experimental FCS build when making shareable mods — stable-version users can't load mods made with experimental FCS.
- Save early and often; each **Save** writes to the active `.mod`.
- When making a new game start: uncheck all other mods so only your mod is active, so your `.mod` is self-contained.
- To add custom art (meshes, textures, animations): don't touch the FCS — just place the files in the mirrored path under your mod folder, e.g. `mods/torus_tutorial/characters/meshes/torus.mesh`. Create the `.mod` with FCS first; the asset files ride alongside it.

## References

- Kenshi Wiki: [Introduction to Modding](https://kenshi.wiki/introduction-to-modding), [Using the FCS](https://kenshi.wiki/using-the-fcs), [Modding index](https://kenshi.wiki/modding)
- [The FCS — A Complete Guide](https://atlasroar.github.io/Kenshi-Modding-Wiki/modding/fcs/complete-guide)
- Lo-Fi Games forum: [Complete Construction Set Tutorial](https://www.lofigames.com/phpBB3/viewtopic.php?f=11&t=966)
- Blender mesh template: [Steam guide "A Mediocre Guide on How to Mod Kenshi using Blender Template"](https://steamcommunity.com/sharedfiles/filedetails/?id=1287177013)
