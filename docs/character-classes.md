# Character Classes

Each class's starting stats, from `game/player/character_classes.gd`.

Every stat except Hearts is on a −100 to +100 scale, where 0 is average. Hearts is a count of whole hearts; the average is 4.

**Sum** adds up a class's stats on the −100 to +100 scale. For example, +5 Armor, −10 Speed and +15 Melee Dmg sum to +10. Hearts are left out of the sum because they're counted on a different scale; compare them separately.

| Class | Hearts | Armor | Speed | Fire Rate | Range | Ranged Dmg | Melee Dmg | Knockback | Harvesting | Engineering | **Sum** |
|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| Soldier | 4 | +10 | 0 | 0 | 0 | 0 | +10 | 0 | 0 | -10 | **+10** |
| Scavenger | 4 | -20 | +15 | 0 | 0 | 0 | -15 | -10 | +30 | +5 | **+5** |
| Sniper | 3 | -20 | 0 | -10 | +40 | +30 | -60 | +10 | +10 | 0 | **0** |
| Engineer | 4 | +15 | -15 | 0 | 0 | 0 | -20 | -10 | +20 | +40 | **+30** |
| Breacher | 5 | +20 | +15 | 0 | 0 | 0 | -10 | +5 | -15 | -25 | **-10** |
| Mage | 3 | -20 | +5 | 0 | 0 | 0 | -20 | -10 | +10 | +25 | **-10** |
| Medic | 4 | +10 | +10 | 0 | 0 | 0 | -35 | 0 | +10 | +20 | **+15** |
| Gunner | 3 | +10 | -10 | 0 | 0 | 0 | 0 | +10 | -25 | -30 | **-45** |
| Tank | 6 | +40 | -20 | 0 | -15 | 0 | +15 | +20 | -20 | 0 | **+20** |
| Duelist | 3 | +30 | +20 | 0 | +10 | -30 | +35 | 0 | -20 | -20 | **+25** |

The Mage replaced the Scout on 2026-12-18 (Cyan); old saves and profiles that picked the Scout now get the Mage, and old high scores still say Scout.

The sandbox-only Custom class is left out: all its stats start at 0 with 4 hearts, and its screen sets them by hand.

Classes start with Fire Rate, Range and Ranged Dmg mostly at 0 because their starting gun decides how they shoot (see [weapons.md](weapons.md)). Shop items use those three stats to scale whatever gun the player holds. Class perks, such as the Tank's longer recovery after hits, aren't stats and aren't counted here. The Tank's −15 Range shortens its Flamethrower (150 px at Scrap) to about 118 px.
