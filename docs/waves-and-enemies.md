# Waves, themes and enemies

Every wave of the standard run, its tagline, the art theme it's played in,
the Campaign chapter that borrows it, and how many of each enemy type it
sends. Generated from `data/waves/wave_NN.tres` on 2026-12-08; if the wave
files change, this goes stale.

## How to read it

- **Tagline** is the wave's `display_name`, shown under "WAVE n" when it
  starts. Waves with no tagline show nothing there.
- **⚑ objective wave** (standard arena only): every 4th wave that isn't a boss
  wave (4, 8, 12, 16). On these the start banner shows the objective's
  name and summary instead of the tagline, so "Heavyweights", "Fire in the
  Hole", "Crossfire" and "Juggernauts" are never seen in a standard run
  (the Campaign does show them). Custom games pick their own interval
  (default 4); Objective mode makes every wave one.
- **Theme**: the arena switches art every 5 waves (`game.gd`
  WAVES_PER_THEME): Meadow, Ocean, Junkyard, Robot. The Campaign's acts use
  the same order (`ActTheme.ACT_THEMES`), so a wave looks the same in both.
  A custom game can lock one theme for the whole run.
- **Campaign**: act *a*, chapter *c* borrows wave 5(*a*−1)+*c*
  (`BraidTuning.SEGMENT_WAVES`); each act's boss fight borrows its 5th wave
  (`BraidTuning.BOSS_WAVES`).
- **Enemy counts** are the arena's, for one player. A **bold** count is that
  type's first appearance. Splitters also split into runners that aren't
  counted here. Swarmlings always come in clusters of 10.
- Counts change in play: more players scale them (`PlayerScaling`), the
  Campaign stretches each wave's counts to its chapter's length × 1.7
  (`ENEMY_DENSITY`), and boss waves' enemies are a trickle of adds alongside
  the boss. Health per enemy is set by the difficulty curve
  (`scripts/waves/difficulty_curve.gd`), not by these files.
- **Grunt** is `scenenodethings/enemy.tscn`; the rest are in
  `scenenodethings/enemies/`. Each theme draws them with its own art.

## The run (waves 1–20)

| Wave | Tagline | Theme | Campaign | Length | Grunt | Runner | Swarmling | Brute | Charger | Bomber | Splitter | Shooter | Sprayer | Grenadier |
|---:|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | First Contact | Meadow | A1C1 | 30 s | **12** | – | – | – | – | – | – | – | – | – |
| 2 | Quick Feet | Meadow | A1C2 | 35 s | 16 | **6** | – | – | – | – | – | – | – | – |
| 3 | Swarm | Meadow | A1C3 | 40 s | 24 | 8 | **20** | – | – | – | – | – | – | – |
| 4 | Heavyweights ⚑ | Meadow | A1C4 | 45 s | 26 | 8 | – | **2** | **2** | – | – | – | – | – |
| 5 | The Great Mole — **boss** (squirrels from its holes) | Meadow | A1 boss | 40 s | 8 | 4 | – | – | – | – | – | – | – | – |
| 6 | Stampede | Ocean | A2C1 | 61.5 s | 40 | 10 | 30 | 2 | 3 | – | – | – | – | – |
| 7 | Short Fuse | Ocean | A2C2 | 63 s | 38 | 12 | 30 | 2 | 4 | **4** | – | – | – | – |
| 8 | Fire in the Hole ⚑ | Ocean | A2C3 | 64.5 s | 38 | 12 | – | 3 | 3 | 6 | – | – | – | **3** |
| 9 | Divide and Conquer | Ocean | A2C4 | 66 s | 36 | 14 | 30 | 3 | 4 | 6 | **3** | – | – | 3 |
| 10 | The Lighthouse — **boss** | Ocean | A2 boss | 45 s | 8 | 5 | – | – | 1 | 2 | – | – | – | – |
| 11 | *(none)* | Junkyard | A3C1 | 69 s | 40 | 14 | – | 3 | 4 | 6 | 5 | – | – | 3 |
| 12 | Crossfire ⚑ | Junkyard | A3C2 | 70.5 s | 40 | 16 | 40 | 3 | 4 | 6 | 5 | **4** | – | 3 |
| 13 | *(none)* | Junkyard | A3C3 | 72 s | 40 | 16 | – | 4 | 4 | 6 | 4 | 6 | – | 3 |
| 14 | *(none)* | Junkyard | A3C4 | 73.5 s | 32 | 18 | 40 | 4 | 5 | 7 | 5 | 5 | **4** | 4 |
| 15 | The Crusher — **boss** | Junkyard | A3 boss | 45 s | 9 | 6 | 10 | – | 2 | 2 | 1 | – | – | – |
| 16 | Juggernauts ⚑ | Robot | A4C1 | 76.5 s | 40 | 16 | – | 8 | 5 | 6 | 5 | 5 | 4 | 4 |
| 17 | Powder Keg | Robot | A4C2 | 78 s | 31 | 20 | 100 | 4 | 5 | 10 | 5 | 5 | 5 | 4 |
| 18 | Thundering Herd | Robot | A4C3 | 79.5 s | 41 | 20 | – | 5 | 12 | 6 | 6 | 6 | 5 | 4 |
| 19 | *(none)* | Robot | A4C4 | 81 s | 31 | 22 | 60 | 5 | 7 | 8 | 8 | 8 | 6 | 5 |
| 20 | The Vault — **boss** | Robot | A4 boss | 45 s | 10 | 6 | – | 1 | 2 | 2 | – | 2 | – | – |

## When each enemy type first shows up

| Enemy | First wave | Theme | Campaign | Waves it's in (1–20) |
|---|---|---|---|---|
| Grunt | 1 — First Contact | Meadow | A1C1 | 1–20 |
| Runner | 2 — Quick Feet | Meadow | A1C2 | 2–20 |
| Swarmling | 3 — Swarm | Meadow | A1C3 | 3, 6–7, 9, 12, 14–15, 17, 19 |
| Brute | 4 — Heavyweights | Meadow | A1C4 | 4, 6–9, 11–14, 16–20 |
| Charger | 4 — Heavyweights | Meadow | A1C4 | 4, 6–20 |
| Bomber | 7 — Short Fuse | Ocean | A2C2 | 7–20 |
| Splitter | 9 — Divide and Conquer | Ocean | A2C4 | 9, 11–19 |
| Shooter | 12 — Crossfire | Junkyard | A3C2 | 12–14, 16–20 |
| Sprayer | 14 — *(none)* | Junkyard | A3C4 | 14, 16–19 |
| Grenadier | 8 — Fire in the Hole | Ocean | A2C3 | 8–9, 11–14, 16–19 |

## Waves 21–25 (not used)

`wave_21.tres` to `wave_25.tres` exist but aren't in `standard_run.tres`, so
no mode plays them right now. They predate the Grenadier and don't have it.

| Wave | Tagline | Theme | Campaign | Length | Grunt | Runner | Swarmling | Brute | Charger | Bomber | Splitter | Shooter | Sprayer | Grenadier |
|---:|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 21 | *(none)* | — | — | 84 s | 29 | 24 | 60 | 6 | 8 | 10 | 8 | 10 | 6 | – |
| 22 | *(none)* | — | — | 85.5 s | 28 | 26 | 80 | 7 | 8 | 10 | 8 | 8 | 7 | – |
| 23 | *(none)* | — | — | 87 s | 25 | 26 | 80 | 7 | 9 | 12 | 9 | 9 | 7 | – |
| 24 | *(none)* | — | — | 88.5 s | 20 | 28 | 100 | 8 | 9 | 12 | 9 | 9 | 8 | – |
| 25 | Last Stand | — | — | 90 s | 33 | 32 | 120 | 10 | 12 | 14 | 10 | 10 | 8 | – |
