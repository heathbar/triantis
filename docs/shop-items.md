# Shop items

Every item the between-wave shop can offer, generated from `game/items/items.gd` and `game/equipment/equipment.gd`. Prices are first-shop prices. Each later shop adds 50% of the listed price (×1.5 after wave 2, ×5.5 after wave 10), each extra player in your squad adds another 50%, and each Coupon you own takes 10% off. Buying the same item again in a later wave stacks its effects. Attribute changes are points (hearts for Hearts); attributes stay within −100 … +100.

Each shop offers 4 items per player. Equipment turns up 0.35× as often as an ordinary item, and buying it replaces the equipment you hold. Re-rolls cost 8, then double each time in the same wave (also rising with the wave). Guns and melee weapons aren't sold; see [weapons.md](weapons.md) for Upgrade Kits.

| Item | Type | Cost | Hearts | Armor | Speed | Fire Rate | Range | Ranged Dmg | Melee Dmg | Knockback | Harvesting | Engineering | Notes |
|---|---|--:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|---|
| **Extra Heart** | Upgrade | 25 | +1 |  |  |  |  |  |  |  |  |  |  |
| **Heavy Rounds** | Upgrade | 7 |  |  |  |  |  | +10 |  |  |  |  |  |
| **Light Boots** | Upgrade | 6 |  |  | +10 |  |  |  |  |  |  |  |  |
| **Quick Trigger** | Upgrade | 7 |  |  |  | +10 |  |  |  |  |  |  |  |
| **Heavy Slugs** | Upgrade | 6 |  |  |  |  |  |  |  | +15 |  |  |  |
| **Running Shoes** | Pure buff | 8 |  |  | +15 |  |  |  |  |  |  |  |  |
| **Loot Glutes** | Pure buff | 8 |  |  |  |  |  |  |  |  | +15 |  |  |
| **Whetstone** | Pure buff | 7 |  |  |  |  |  |  | +20 |  |  |  |  |
| **Toolkit** | Pure buff | 7 |  |  |  |  |  |  |  |  |  | +20 |  |
| **Weighted Grip** | Pure buff | 9 |  |  |  |  |  |  | +10 | +15 |  |  |  |
| **Padded Vest** | Pure buff | 8 |  | +15 |  |  |  |  |  |  |  |  |  |
| **Long Barrel** | Pure buff | 9 |  |  |  |  | +15 |  |  |  |  |  |  |
| **Hollow Points** | Pure buff | 10 |  |  |  |  |  | +15 |  |  |  |  |  |
| **Vitamins** | Pure buff | 10 | +1 |  | -15 |  |  |  |  |  |  |  |  |
| **Field Manual** | Pure buff | 12 |  | +5 | +5 |  | +5 | +5 |  |  |  |  |  |
| **Scope** | Trade-off | 12 |  | -5 |  |  |  | +20 |  |  |  |  |  |
| **Bipod** | Trade-off | 12 |  |  | -15 |  | +15 | +10 |  |  |  |  |  |
| **Glass Cannon** | Trade-off | 14 | -1 |  |  |  |  | +50 |  |  |  |  |  |
| **Sawed-Off Barrel** | Trade-off | 10 |  |  |  |  | -10 | +15 |  |  |  |  |  |
| **Heavy Armor** | Trade-off | 12 |  | +20 | -10 |  |  |  |  |  |  |  |  |
| **Tower Shield** | Trade-off | 12 |  | +25 |  |  | -5 | -10 |  |  |  |  |  |
| **Iron Skin** | Trade-off | 15 | +1 | +10 | -20 |  |  |  |  |  |  |  |  |
| **Jetpack** | Trade-off | 12 |  | -10 | +20 |  |  |  |  |  |  |  |  |
| **Light Pack** | Trade-off | 10 |  | -15 | +20 |  |  |  |  |  | +15 |  |  |
| **Combat Stims** | Trade-off | 12 |  | -15 | +20 |  |  | +20 |  |  |  |  |  |
| **Bad Fruit Loops** | Trade-off | 10 | -1 |  | +35 |  |  |  | +30 |  |  |  |  |
| **Spiked Gauntlets** | Trade-off | 10 |  |  |  |  |  | -10 | +25 |  |  |  |  |
| **Scavenger's Sack** | Trade-off | 11 |  |  | -5 |  |  |  |  |  | +20 |  |  |
| **Greedy Gloves** | Trade-off | 10 |  |  |  |  |  | -5 |  |  | +20 |  |  |
| **Blueprint Satchel** | Trade-off | 10 |  |  |  |  |  |  | -10 |  |  | +20 |  |
| **Concussion Rounds** | Trade-off | 11 |  |  |  | -10 |  |  |  | +30 |  |  |  |
| **Shoulder Guard** | Trade-off | 12 |  | +15 | -10 |  |  |  |  | +20 |  |  |  |
| **Pneumatic Ram** | Trade-off | 12 |  |  |  |  | -25 |  | +15 | +25 |  |  |  |
| **Overclocked Rig** | Trade-off | 13 | -1 |  |  |  |  | +25 |  |  |  | +35 |  |
| **Duct Tape** | Trade-off | 6 |  | -10 |  |  |  |  |  |  |  | +15 |  |
| **Ear Plugs** | Trade-off | 8 |  |  |  | +10 | -10 |  |  |  |  |  |  |
| **Ankle Weights** | Trade-off | 7 |  |  | -5 |  |  |  | +10 |  |  |  |  |
| **Pawn Ticket** | Trade-off | 10 | -1 |  |  |  |  |  |  |  | +30 |  |  |
| **Sandbags** | Trade-off | 8 |  | +20 | -10 | -5 |  |  |  |  |  |  |  |
| **Triple Espresso** | Trade-off | 6 |  |  |  | +10 |  |  |  |  | -5 |  |  |
| **Opera Glasses** | Trade-off | 8 |  |  | -10 |  | +10 |  |  |  | +5 |  |  |
| **Aerodynamic Pebbles** | Trade-off | 8 |  |  |  |  | +15 |  |  | -10 |  |  |  |
| **Bowling Balls** | Trade-off | 8 |  |  |  | -10 |  | +15 |  |  |  |  |  |
| **Sugar Cookie** | Trade-off | 8 |  | -10 | +5 |  |  | +10 |  |  |  |  |  |
| **Roller Skates** | Trade-off | 6 |  |  | +10 |  |  |  | -5 |  |  |  |  |
| **Greased Pants** | Trade-off | 6 |  |  | +10 |  |  |  |  |  | -5 |  |  |
| **Brass Knuckles** | Trade-off | 6 |  |  |  | -5 |  |  | +10 |  |  |  |  |
| **Cactus Mittens** | Trade-off | 8 |  |  |  |  |  |  | +15 |  |  | -10 |  |
| **Leaf Blower** | Trade-off | 6 |  |  |  |  | -5 |  |  | +10 |  |  |  |
| **Sumo Suit** | Trade-off | 8 |  |  |  |  |  | -10 |  | +15 |  |  |  |
| **Soldering Iron** | Trade-off | 6 |  |  |  |  |  |  | -5 |  |  | +10 |  |
| **Ikea Furniture** | Trade-off | 6 |  |  | -5 |  |  |  |  |  |  | +10 |  |
| **Bubble Wrap Onesie** | Trade-off | 8 |  | +10 |  |  |  |  |  | +5 |  | -10 |  |
| **Medieval Helmet** | Trade-off | 8 |  | +15 |  |  | -10 |  |  |  |  |  |  |
| **Metal Detector** | Trade-off | 8 |  |  |  |  |  |  |  | -10 | +10 | +5 |  |
| **Fanny Pack** | Trade-off | 6 |  | -5 |  |  |  |  |  |  | +10 |  |  |
| **Vampire Fangs** | Special | 14 |  |  |  |  |  |  |  |  |  |  | Every 50 kills heals half a heart (2nd: every 40, 3rd: every 30; max 3) |
| **Coupon** | Special | 30 |  |  |  |  |  |  |  |  |  |  | 10% off everything in the shop from now on (stacks: two = 19% off) |
| **Gift** | Special | 20 |  |  |  |  |  |  |  |  |  |  | Every other player in the game gets 80% of what this costs |
| **Turret** | Equipment | 40 |  |  |  |  |  |  |  |  |  |  | Shoots the nearest enemy in range. Cooldown 24 s, lasts 20 s. |
| **Healing Bubble** | Equipment | 40 |  |  |  |  |  |  |  |  |  |  | Revives fallen players inside it. Staying in it heals hearts. Cooldown 24 s, lasts 12 s. |
| **Land Mine** | Equipment | 25 |  |  |  |  |  |  |  |  |  |  | Blows up when an enemy steps on it, hurting all enemies nearby. Cooldown 12 s, lasts until triggered. |
| **Decoy** | Equipment | 30 |  |  |  |  |  |  |  |  |  |  | Stands still and draws nearby enemies to it. Takes 10 hits. Cooldown 24 s, lasts 12 s. |
| **Spike Trap** | Equipment | 30 |  |  |  |  |  |  |  |  |  |  | A square of spikes that slows and keeps hurting enemies on it. Cooldown 24 s, lasts 12 s. |
| **Freeze Ray** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | A cold beam where you aim. Freezes enemies in place, never players. Cooldown 40 s, lasts 5 s. |
| **Corrosive Goo** | Equipment | 30 |  |  |  |  |  |  |  |  |  |  | Eats away at enemies, more the longer they stay in it. Cooldown 24 s, lasts 12 s. |
| **Drone** | Equipment | 40 |  |  |  |  |  |  |  |  |  |  | Flies alongside you, shooting nearby enemies. Cooldown 24 s, lasts 20 s. |
| **Cluster Grenade** | Equipment | 30 |  |  |  |  |  |  |  |  |  |  | Thrown where you aim. Bursts into smaller blasts. Cooldown 9 s. |
| **Gravity Well** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | Drags nearby enemies into its centre. Cooldown 24 s, lasts 12 s. |
| **Tesla Coil** | Equipment | 40 |  |  |  |  |  |  |  |  |  |  | Lightning that jumps between nearby enemies. Cooldown 24 s, lasts 12 s. |
| **Adrenaline Shot** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | A jab that makes you faster, quicker on the trigger and tougher for a while. Cooldown 40 s, lasts 5 s. |
| **Riot Shield** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | Raise a shield and plough through: enemies are shoved aside and can't hurt you by touch. Cooldown 24 s, lasts 6 s. |
| **Air Strike** | Equipment | 40 |  |  |  |  |  |  |  |  |  |  | Calls in a bombing run along the way you aim. Cooldown 24 s. |
| **Caltrop Trail** | Equipment | 30 |  |  |  |  |  |  |  |  |  |  | Scatters spikes behind you as you run. They hurt and slow whatever follows. Cooldown 12 s, lasts 10 s. |
| **Dash Pack** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | A burst of speed the way you're going. Nothing can hurt you mid-dash, and enemies you pass are knocked aside. Cooldown 7.2 s. |
| **Invisibility Cloak** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | Turns you see-through. Enemies can't hurt you by touch, but shots, sprays and blasts still can. Cooldown 24 s, lasts 6 s. |
| **Chain Hook** | Equipment | 35 |  |  |  |  |  |  |  |  |  |  | Throws a hook at the nearest enemy where you aim. It drags the first enemy it catches in front of you and stuns it. A block or a boss pulls you to it instead. Cooldown 8 s. |

Equipment cooldowns and durations are at 0 Engineering: Engineering shortens the cooldown (24 s default → 4 s at +100, 48 s at −100), lengthens the duration and boosts the stats each piece scales. Some equipment stats also grow with the wave.

