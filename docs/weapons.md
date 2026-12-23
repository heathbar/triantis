# Weapons

Every gun and melee weapon and how its numbers change through the five rarity tiers (Scrap → Solid → Legit → Legendary → Mythic), generated from `scripts/guns.gd`, `scripts/melee.gd` and `scripts/rarity.gd`. Numbers are before the player's attributes (Ranged/Melee Dmg, Fire Rate, Range, Knockback), which scale them further.

## How a weapon progresses

Weapons are never sold: each class keeps its starting gun and melee weapon all run. In the shop, the **Upgrade Kit** row improves it four times, then **promotes** it to the next tier, where its kit level starts over.

| Kit level | Gun | Melee |
|---|---|---|
| +1 | +5% fire rate | +5% swing speed |
| +2 | +10% damage (at least +1) | +10% damage (at least +1) |
| +3 | +10% fire rate (+15% total) | +10% swing speed (+15% total) |
| +4 | +10% range | +15% reach |

What each tier multiplies (from the Scrap numbers):

| Tier | Damage | Fire rate | Knockback | Price | Gun range | Gun spread | Melee reach | Melee arc | Kit price |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | ×1 | ×1 | ×1 | ×1 | ×1 | ×1 | ×1 | ×1 | ×1 |
| Solid | ×1.25 | ×1.2 | ×1.1 | ×1.5 | ×1.08 | ×0.85 | ×1.1 | ×1.1 | ×1.4 |
| Legit | ×1.55 | ×1.4 | ×1.2 | ×2 | ×1.15 | ×0.7 | ×1.2 | ×1.2 | ×2 |
| Legendary | ×2 | ×1.6 | ×1.35 | ×3.5 | ×1.25 | ×0.55 | ×1.4 | ×1.4 | ×2.8 |
| Mythic | ×2.7 | ×1.8 | ×1.5 | ×5 | ×1.35 | ×0.4 | ×2 | ×1.6 | ×4 |

Every tier deals at least 1 more damage than the one below it. Shotgun pellet fans keep their full spread at every tier; only single-shot spread tightens.

**Prices** below are first-shop prices; like everything in the shop they rise 50% of the listed price each wave after the first, plus 50% per extra squad player, minus Coupons. *Kit costs* are the four Upgrade Kit levels at that tier; *Promote* is the price to reach that tier from a fully kitted tier below (75% of the tier's price). The *+4* columns are the weapon with all four kits at that tier.

Starting weapons: Soldier: Assault Rifle + Knife, Scavenger: SMG + Machete, Sniper: Sniper Rifle + Knife, Engineer: Rivet Gun + Wrench, Breacher: Shotgun + Spiked Bat, Mage: Arcane Staff + Staff, Medic: Pistol + Knife, Gunner: Minigun + Knife, Tank: Flamethrower + Sledgehammer, Duelist: Revolver + Katana, Custom: Pistol + Knife.

## Guns at a glance

Damage per second on paper (damage × pellets × shots per second), no attributes.

| Gun | Scrap | Solid | Legit | Legendary | Mythic | Mythic +4 |
|---|--:|--:|--:|--:|--:|--:|
| Pistol | 17.8 | 26.7 | 37.4 | 56.9 | 88 | 110.4 |
| SMG | 12 | 19.2 | 27.9 | 38.5 | 57.6 | 74.5 |
| Rivet Gun | 16.7 | 26 | 37.3 | 53.3 | 81.1 | 103.6 |
| Revolver | 31.1 | 48 | 68.5 | 99.6 | 152 | 193.2 |
| Shotgun | 27.8 | 40 | 62.2 | 88.8 | 140 | 172.5 |
| Flamethrower | 16.7 | 30 | 46.5 | 66.7 | 89.6 | 120.1 |
| Arcane Staff | 18 | 27.6 | 39.2 | 57.6 | 88.1 | 111.7 |
| Assault Rifle | 30 | 44 | 65.4 | 96.3 | 143.7 | 179 |
| Sniper Rifle | 37.5 | 56 | 81.7 | 120 | 182.9 | 231 |
| Minigun | 60 | 96.4 | 126.8 | 190.5 | 285.7 | 369.6 |

## Guns by tier

### Pistol

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 8 | 2.22 | 17.8 | 400 | 8 | 9 | 2.56 | 23 | 440 | 8 | — | 3 / 6 / 8 / 10 |
| Solid | 10 | 2.67 | 26.7 | 432 | 8.8 | 11 | 3.07 | 33.7 | 475 | 12 | 9 | 4 / 8 / 11 / 15 |
| Legit | 12 | 3.12 | 37.4 | 460 | 9.6 | 13 | 3.58 | 46.6 | 506 | 16 | 12 | 6 / 11 / 16 / 21 |
| Legendary | 16 | 3.56 | 56.9 | 500 | 10.8 | 18 | 4.09 | 73.7 | 550 | 28 | 21 | 9 / 16 / 22 / 29 |
| Mythic | 22 | 4 | 88 | 540 | 12 | 24 | 4.6 | 110.4 | 594 | 40 | 30 | 13 / 22 / 32 / 42 |

### SMG

| Tier | Damage | Shots/s | DPS | Range | Knockback | Spread | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 3 | 4 | 12 | 300 | 3 | 12° | 4 | 4.6 | 18.4 | 330 | 10 | — | 4 / 7 / 10 / 13 |
| Solid | 4 | 4.81 | 19.2 | 324 | 3.3 | 10.2° | 5 | 5.53 | 27.6 | 356 | 15 | 11 | 6 / 10 / 14 / 18 |
| Legit | 5 | 5.59 | 27.9 | 345 | 3.6 | 8.4° | 6 | 6.42 | 38.5 | 380 | 20 | 15 | 8 / 14 / 20 / 26 |
| Legendary | 6 | 6.41 | 38.5 | 375 | 4 | 6.6° | 7 | 7.37 | 51.6 | 413 | 35 | 26 | 11 / 20 / 28 / 36 |
| Mythic | 8 | 7.19 | 57.6 | 405 | 4.5 | 4.8° | 9 | 8.27 | 74.5 | 446 | 50 | 38 | 16 / 28 / 40 / 52 |

### Rivet Gun

Same at every tier: bullet speed 680 px/s.

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 10 | 1.67 | 16.7 | 480 | 14 | 11 | 1.92 | 21.1 | 528 | 10 | — | 4 / 7 / 10 / 13 |
| Solid | 13 | 2 | 26 | 518 | 15.4 | 14 | 2.3 | 32.2 | 570 | 15 | 11 | 6 / 10 / 14 / 18 |
| Legit | 16 | 2.33 | 37.3 | 552 | 16.8 | 18 | 2.68 | 48.3 | 607 | 20 | 15 | 8 / 14 / 20 / 26 |
| Legendary | 20 | 2.67 | 53.3 | 600 | 18.9 | 22 | 3.07 | 67.5 | 660 | 35 | 26 | 11 / 20 / 28 / 36 |
| Mythic | 27 | 3 | 81.1 | 648 | 21 | 30 | 3.45 | 103.6 | 713 | 50 | 38 | 16 / 28 / 40 / 52 |

### Revolver

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 14 | 2.22 | 31.1 | 280 | 16 | 15 | 2.56 | 38.3 | 308 | 14 | — | 6 / 10 / 14 / 18 |
| Solid | 18 | 2.67 | 48 | 302 | 17.6 | 20 | 3.07 | 61.3 | 332 | 21 | 16 | 8 / 14 / 20 / 25 |
| Legit | 22 | 3.12 | 68.5 | 322 | 19.2 | 24 | 3.58 | 86 | 354 | 28 | 21 | 11 / 20 / 28 / 36 |
| Legendary | 28 | 3.56 | 99.6 | 350 | 21.6 | 31 | 4.09 | 126.9 | 385 | 49 | 37 | 16 / 27 / 39 / 51 |
| Mythic | 38 | 4 | 152 | 378 | 24 | 42 | 4.6 | 193.2 | 416 | 70 | 53 | 22 / 39 / 56 / 73 |

### Shotgun

Same at every tier: 5 pellets per shot over 35°; bullet speed 480 px/s.

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 5 ×5 | 1.11 | 27.8 | 160 | 9 | 6 ×5 | 1.28 | 38.3 | 176 | 14 | — | 6 / 10 / 14 / 18 |
| Solid | 6 ×5 | 1.33 | 40 | 173 | 9.9 | 7 ×5 | 1.53 | 53.7 | 190 | 21 | 16 | 8 / 14 / 20 / 25 |
| Legit | 8 ×5 | 1.56 | 62.2 | 184 | 10.8 | 9 ×5 | 1.79 | 80.5 | 202 | 28 | 21 | 11 / 20 / 28 / 36 |
| Legendary | 10 ×5 | 1.78 | 88.8 | 200 | 12.2 | 11 ×5 | 2.04 | 112.3 | 220 | 49 | 37 | 16 / 27 / 39 / 51 |
| Mythic | 14 ×5 | 2 | 140 | 216 | 13.5 | 15 ×5 | 2.3 | 172.5 | 238 | 70 | 53 | 22 / 39 / 56 / 73 |

### Flamethrower

The Tank's. Same at every tier: flame speed 220 px/s, a 14° cone (it doesn't tighten with tier), 4 s of firing before it overheats (1.5 s lockout), no knockback. Each puff grows as it flies, goes through every enemy it touches, and sets them burning: 30% of its damage per second for 2.5 s per stack, up to 10 stacks (the same burn as the Gunner's Incendiary; bosses don't burn). The DPS columns count only the puff itself on one enemy. The Tank's −15 Range takes the Scrap reach from 150 to about 118 px.

The Tank's Afterburner Class Mod (2026-12-19, replaced Juggernaut) works on it: I fires 50% longer before overheating, II also cuts the lockout by 40%, III also vents a ring of fire when it overheats (everything within 48 px takes 8× the gun's damage and 5 stacks of its burn).

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 2 | 8.33 | 16.7 | 150 | 0 | 3 | 9.58 | 28.8 | 165 | 14 | — | 6 / 10 / 14 / 18 |
| Solid | 3 | 10 | 30 | 162 | 0 | 4 | 11.5 | 46 | 178 | 21 | 16 | 8 / 14 / 20 / 25 |
| Legit | 4 | 11.63 | 46.5 | 173 | 0 | 5 | 13.37 | 66.9 | 190 | 28 | 21 | 11 / 20 / 28 / 36 |
| Legendary | 5 | 13.33 | 66.7 | 188 | 0 | 6 | 15.33 | 92 | 207 | 49 | 37 | 16 / 27 / 39 / 51 |
| Mythic | 6 | 14.93 | 89.6 | 203 | 0 | 7 | 17.16 | 120.1 | 223 | 70 | 53 | 22 / 39 / 56 / 73 |

### Arcane Staff

The Mage's (2026-12-18). Held upright like a staff; orbs leave its crystal and fly the way you aim. Same at every tier: orb speed 170 px/s. Each orb goes through every enemy in its path, hitting each once, and pops where it stops (at the end of its range, on a wall, or against a boss's barrier: the Lighthouse's risen logs, the Vault's wall) for 75% of its damage to everything within 20 px. It also pops on every boss it touches, then flies on, so a clean hit on a boss does 175%. The DPS columns count one hit on one enemy.

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 18 | 1 | 18 | 280 | 4 | 20 | 1.15 | 23 | 308 | 14 | — | 6 / 10 / 14 / 18 |
| Solid | 23 | 1.2 | 27.6 | 302 | 4.4 | 25 | 1.38 | 34.5 | 332 | 21 | 16 | 8 / 14 / 20 / 25 |
| Legit | 28 | 1.4 | 39.2 | 322 | 4.8 | 31 | 1.61 | 49.9 | 354 | 28 | 21 | 11 / 20 / 28 / 36 |
| Legendary | 36 | 1.6 | 57.6 | 350 | 5.4 | 40 | 1.84 | 73.6 | 385 | 49 | 37 | 16 / 27 / 39 / 51 |
| Mythic | 49 | 1.8 | 88.1 | 378 | 6 | 54 | 2.07 | 111.7 | 416 | 70 | 53 | 22 / 39 / 56 / 73 |

### Assault Rifle

| Tier | Damage | Shots/s | DPS | Range | Knockback | Spread | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 9 | 3.33 | 30 | 480 | 6 | 3° | 10 | 3.83 | 38.3 | 528 | 16 | — | 6 / 11 / 16 / 21 |
| Solid | 11 | 4 | 44 | 518 | 6.6 | 2.5° | 12 | 4.6 | 55.2 | 570 | 24 | 18 | 9 / 16 / 22 / 29 |
| Legit | 14 | 4.67 | 65.4 | 552 | 7.2 | 2.1° | 15 | 5.37 | 80.6 | 607 | 32 | 24 | 13 / 22 / 32 / 42 |
| Legendary | 18 | 5.35 | 96.3 | 600 | 8.1 | 1.6° | 20 | 6.15 | 123 | 660 | 56 | 42 | 18 / 31 / 45 / 58 |
| Mythic | 24 | 5.99 | 143.7 | 648 | 9 | 1.2° | 26 | 6.89 | 179 | 713 | 80 | 60 | 26 / 45 / 64 / 83 |

### Sniper Rifle

Same at every tier: bullet speed 1120 px/s; shots that kill fly on with the leftover damage.

| Tier | Damage | Shots/s | DPS | Range | Knockback | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 45 | 0.83 | 37.5 | 800 | 28 | 50 | 0.96 | 47.9 | 880 | 13 | — | 5 / 9 / 13 / 17 |
| Solid | 56 | 1 | 56 | 864 | 30.8 | 62 | 1.15 | 71.3 | 950 | 20 | 15 | 7 / 13 / 18 / 24 |
| Legit | 70 | 1.17 | 81.7 | 920 | 33.6 | 77 | 1.34 | 103.3 | 1012 | 26 | 20 | 10 / 18 / 26 / 34 |
| Legendary | 90 | 1.33 | 120 | 1000 | 37.8 | 99 | 1.53 | 151.8 | 1100 | 46 | 35 | 15 / 25 / 36 / 47 |
| Mythic | 122 | 1.5 | 182.9 | 1080 | 42 | 134 | 1.72 | 231 | 1188 | 65 | 49 | 21 / 36 / 52 / 68 |

### Minigun

Same at every tier: recoil 50 px/s; overheats after 3 s of non-stop fire, 2 s lockout.

| Tier | Damage | Shots/s | DPS | Range | Knockback | Spread | Damage +4 | Shots/s +4 | DPS +4 | Range +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 6 | 10 | 60 | 560 | 2 | 10° | 7 | 11.5 | 80.5 | 616 | 22 | — | 9 / 15 / 22 / 29 |
| Solid | 8 | 12.05 | 96.4 | 605 | 2.2 | 8.5° | 9 | 13.86 | 124.7 | 666 | 33 | 25 | 12 / 22 / 31 / 40 |
| Legit | 9 | 14.08 | 126.8 | 644 | 2.4 | 7° | 10 | 16.2 | 162 | 708 | 44 | 33 | 18 / 31 / 44 / 57 |
| Legendary | 12 | 15.87 | 190.5 | 700 | 2.7 | 5.5° | 13 | 18.25 | 237.3 | 770 | 77 | 58 | 25 / 43 / 62 / 80 |
| Mythic | 16 | 17.86 | 285.7 | 756 | 3 | 4° | 18 | 20.54 | 369.6 | 832 | 110 | 83 | 35 / 62 / 88 / 114 |

## Melee at a glance

Damage per second against one enemy (damage × swings per second), no attributes. Every swing hits every enemy in its arc.

| Weapon | Scrap | Solid | Legit | Legendary | Mythic | Mythic +4 |
|---|--:|--:|--:|--:|--:|--:|
| Knife | 20 | 30 | 42 | 64 | 99.1 | 124.3 |
| Staff | 10.9 | 17.5 | 22.9 | 34.9 | 52.3 | 67.6 |
| Wrench | 18.3 | 28 | 39.6 | 58.7 | 90.1 | 114 |
| Machete | 24 | 36 | 53.2 | 76.7 | 115.1 | 144.8 |
| Spiked Bat | 21.3 | 32 | 46.6 | 68.2 | 103.1 | 129.6 |
| Katana | 30 | 46 | 65.3 | 96 | 147.1 | 186.5 |
| Chainsaw | 50 | 80 | 104.7 | 160 | 238.8 | 309 |
| Sledgehammer | 29.2 | 44.3 | 63.5 | 93.5 | 142.7 | 180 |

## Melee by tier

Reach is in pixels from the edge of the player to the edge of the enemy; arc is how wide the swing is.

### Knife

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 8 | 2.5 | 20 | 14 | 70° | 10 | 9 | 2.87 | 25.9 | 16.1 | 6 | — | 2 / 4 / 6 / 8 |
| Solid | 10 | 3 | 30 | 15.4 | 77° | 11 | 11 | 3.45 | 38 | 17.7 | 9 | 7 | 3 / 6 / 8 / 11 |
| Legit | 12 | 3.5 | 42 | 16.8 | 84° | 12 | 13 | 4.02 | 52.3 | 19.3 | 12 | 9 | 5 / 8 / 12 / 16 |
| Legendary | 16 | 4 | 64 | 19.6 | 98° | 13.5 | 18 | 4.6 | 82.8 | 22.5 | 21 | 16 | 7 / 12 / 17 / 22 |
| Mythic | 22 | 4.5 | 99.1 | 28 | 112° | 15 | 24 | 5.18 | 124.3 | 32.2 | 30 | 23 | 10 / 17 / 24 / 31 |

### Staff

The Mage's (2026-12-18): weak on purpose, with more reach and push than the Knife but less damage. Swinging it hides the held Arcane Staff (the swing is the staff).

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 6 | 1.82 | 10.9 | 22 | 110° | 60 | 7 | 2.09 | 14.6 | 28.6 | 8 | — | 3 / 6 / 8 / 10 |
| Solid | 8 | 2.18 | 17.5 | 24.2 | 121° | 66 | 9 | 2.51 | 22.6 | 31.5 | 12 | 9 | 4 / 8 / 11 / 15 |
| Legit | 9 | 2.54 | 22.9 | 26.4 | 132° | 72 | 10 | 2.93 | 29.3 | 34.3 | 16 | 12 | 6 / 11 / 16 / 21 |
| Legendary | 12 | 2.91 | 34.9 | 30.8 | 154° | 81 | 13 | 3.34 | 43.5 | 40 | 28 | 21 | 9 / 16 / 22 / 29 |
| Mythic | 16 | 3.27 | 52.3 | 44 | 176° | 90 | 18 | 3.76 | 67.6 | 57.2 | 40 | 30 | 13 / 22 / 32 / 42 |

### Wrench

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 11 | 1.67 | 18.3 | 17 | 90° | 28 | 12 | 1.92 | 23 | 19.5 | 8 | — | 3 / 6 / 8 / 10 |
| Solid | 14 | 2 | 28 | 18.7 | 99° | 30.8 | 15 | 2.3 | 34.5 | 21.5 | 12 | 9 | 4 / 8 / 11 / 15 |
| Legit | 17 | 2.33 | 39.6 | 20.4 | 108° | 33.6 | 19 | 2.68 | 50.9 | 23.5 | 16 | 12 | 6 / 11 / 16 / 21 |
| Legendary | 22 | 2.67 | 58.7 | 23.8 | 126° | 37.8 | 24 | 3.07 | 73.6 | 27.4 | 28 | 21 | 9 / 16 / 22 / 29 |
| Mythic | 30 | 3 | 90.1 | 34 | 144° | 42 | 33 | 3.45 | 114 | 39.1 | 40 | 30 | 13 / 22 / 32 / 42 |

### Machete

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 12 | 2 | 24 | 22 | 110° | 20 | 13 | 2.3 | 29.9 | 25.3 | 10 | — | 4 / 7 / 10 / 13 |
| Solid | 15 | 2.4 | 36 | 24.2 | 121° | 22 | 17 | 2.76 | 46.9 | 27.8 | 15 | 11 | 6 / 10 / 14 / 18 |
| Legit | 19 | 2.8 | 53.2 | 26.4 | 132° | 24 | 21 | 3.22 | 67.6 | 30.4 | 20 | 15 | 8 / 14 / 20 / 26 |
| Legendary | 24 | 3.19 | 76.7 | 30.8 | 154° | 27 | 26 | 3.67 | 95.5 | 35.4 | 35 | 26 | 11 / 20 / 28 / 36 |
| Mythic | 32 | 3.6 | 115.1 | 44 | 176° | 30 | 35 | 4.14 | 144.8 | 50.6 | 50 | 38 | 16 / 28 / 40 / 52 |

### Spiked Bat

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 16 | 1.33 | 21.3 | 24 | 130° | 52 | 18 | 1.53 | 27.6 | 27.6 | 12 | — | 5 / 8 / 12 / 16 |
| Solid | 20 | 1.6 | 32 | 26.4 | 143° | 57.2 | 22 | 1.84 | 40.5 | 30.4 | 18 | 14 | 7 / 12 / 17 / 22 |
| Legit | 25 | 1.87 | 46.6 | 28.8 | 156° | 62.4 | 28 | 2.15 | 60.1 | 33.1 | 24 | 18 | 10 / 17 / 24 / 31 |
| Legendary | 32 | 2.13 | 68.2 | 33.6 | 182° | 70.2 | 35 | 2.45 | 85.8 | 38.6 | 42 | 32 | 13 / 24 / 34 / 44 |
| Mythic | 43 | 2.4 | 103.1 | 48 | 208° | 78 | 47 | 2.76 | 129.6 | 55.2 | 60 | 45 | 19 / 34 / 48 / 62 |

### Katana

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 18 | 1.67 | 30 | 28 | 120° | 14 | 20 | 1.92 | 38.3 | 32.2 | 16 | — | 6 / 11 / 16 / 21 |
| Solid | 23 | 2 | 46 | 30.8 | 132° | 15.4 | 25 | 2.3 | 57.5 | 35.4 | 24 | 18 | 9 / 16 / 22 / 29 |
| Legit | 28 | 2.33 | 65.3 | 33.6 | 144° | 16.8 | 31 | 2.68 | 83.1 | 38.6 | 32 | 24 | 13 / 22 / 32 / 42 |
| Legendary | 36 | 2.67 | 96 | 39.2 | 168° | 18.9 | 40 | 3.07 | 122.7 | 45.1 | 56 | 42 | 18 / 31 / 45 / 58 |
| Mythic | 49 | 3 | 147.1 | 56 | 192° | 21 | 54 | 3.45 | 186.5 | 64.4 | 80 | 60 | 26 / 45 / 64 / 83 |

### Chainsaw

No class starts with it since the Mage replaced the Scout (2026-12-18). It's still in the code and art, unused.

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 6 | 8.33 | 50 | 16 | 60° | 6 | 7 | 9.58 | 67.1 | 18.4 | 18 | — | 7 / 13 / 18 / 23 |
| Solid | 8 | 10 | 80 | 17.6 | 66° | 6.6 | 9 | 11.5 | 103.5 | 20.2 | 27 | 20 | 10 / 18 / 25 / 33 |
| Legit | 9 | 11.63 | 104.7 | 19.2 | 72° | 7.2 | 10 | 13.37 | 133.7 | 22.1 | 36 | 27 | 14 / 25 / 36 / 47 |
| Legendary | 12 | 13.33 | 160 | 22.4 | 84° | 8.1 | 13 | 15.33 | 199.3 | 25.8 | 63 | 47 | 20 / 35 / 50 / 66 |
| Mythic | 16 | 14.93 | 238.8 | 32 | 96° | 9 | 18 | 17.16 | 309 | 36.8 | 90 | 68 | 29 / 50 / 72 / 94 |

### Sledgehammer

| Tier | Damage | Swings/s | DPS | Reach | Arc | Knockback | Damage +4 | Swings/s +4 | DPS +4 | Reach +4 | Price | Promote | Kit costs |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Scrap | 38 | 0.77 | 29.2 | 26 | 150° | 80 | 42 | 0.88 | 37.2 | 29.9 | 18 | — | 7 / 13 / 18 / 23 |
| Solid | 48 | 0.92 | 44.3 | 28.6 | 165° | 88 | 53 | 1.06 | 56.3 | 32.9 | 27 | 20 | 10 / 18 / 25 / 33 |
| Legit | 59 | 1.08 | 63.5 | 31.2 | 180° | 96 | 65 | 1.24 | 80.5 | 35.9 | 36 | 27 | 14 / 25 / 36 / 47 |
| Legendary | 76 | 1.23 | 93.5 | 36.4 | 210° | 108 | 84 | 1.41 | 118.8 | 41.9 | 63 | 47 | 20 / 35 / 50 / 66 |
| Mythic | 103 | 1.39 | 142.7 | 52 | 240° | 120 | 113 | 1.59 | 180 | 59.8 | 90 | 68 | 29 / 50 / 72 / 94 |

