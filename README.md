# Triantis

A co-op arena shooter made with Godot 4.8. Open `project.godot` in the editor
and press F5.

## Where things are

| Folder | What's in it |
|---|---|
| `game/` | The game itself: every script and scene, one folder per feature. A scene sits beside its script. |
| `balance/` | Numbers to tune without touching code: the waves, Siege's defenses, player scaling. |
| `levels/` | Hand-built pieces of map (Campaign and Siege strips, junctions), edited in Godot. |
| `assets/` | Finished art, sound and fonts, as the game loads them. |
| `tests/` | Automated tests (how to run them is at the top of `run_tests.gd`). |
| `addons/braid_tools/` | Our own editor dock for making Campaign maps, and the export's version stamp. |
| `pixel-art/`, `sound-design/` | The scripts and originals that `assets/` is made from. Not in the game. |
| `docs/` | Design notes and reference tables. |
| `githooks/` | Keep the version number up to date. Turn on once: `git config core.hooksPath githooks`. |

### Inside `game/`

- **Modes:** `arena/`, `braid/` (called "Campaign" on screen), `siege/`, `tutorial/`
- **Who's in it:** `player/`, `enemies/`, `bosses/`
- **What players use:** `weapons/`, `equipment/`, `items/` (the shop's stock and the resources that buy it), `class_mods/`, `kits/` (alternate starting kits and what unlocks them)
- **What a run is made of:** `waves/` (how waves work; the waves themselves are in `balance/waves/`), `objectives/`
- **Around the game:** `ui/`, `profiles/`, `challenges/`, `net/` (Squads multiplayer)
- **Shared:** `core/` (globals, the base every mode extends, saving, version), `visuals/` (act themes, shadows, explosions, target markers)

A new file goes in the folder of the feature it belongs to. Use `core/` only
for what several features need.
