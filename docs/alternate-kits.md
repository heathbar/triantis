# Alternate kits

Three alternate kits for each of the ten classes. **All 30 kits, the cap raises and the unlock steps are built** (2026-12-31, `game/kits/`). The names and numbers are all Claude's first guesses, and none have been playtested.

A kit is picked on character select, right after the class. It changes how the class plays without making it stronger, so a new player on a standard kit is on level ground with a veteran on an unlocked one.

## At a glance

In unlock order (see Unlocks, below).

| Class | Kit 1 | Kit 2 | Kit 3 |
|---|---|---|---|
| Soldier | **Booby Trap**: the Decoy explodes | **One-Two**: gun and knife charge each other | **Standard Bearer**: a flag that boosts the squad |
| Scavenger | **Tightwad**: shoots faster the more you carry | **Smash and Grab**: a dash that vacuums up loot | **Prospector**: a pickaxe that mines elites |
| Sniper | **Marksman**: lighter, faster rifle | **Crossbow**: pins survivors to walls | **Ghillie Suit**: hide, then one huge shot |
| Engineer | **Two for One**: several small turrets | **Percussive Maintenance**: hit the turret to speed it up | **Live Wire**: an electric line between two posts |
| Breacher | **Both Barrels**: ten pellets, long reload | **Door Kicker**: a shield charge | **Flash and Clear**: a thrown stun |
| Mage | **Fireball**: orbs explode on the first hit | **Round Trip**: orbs come back | **Smoke and Mirrors**: blink, leaving a double |
| Medic | **Plague Doctor**: the bubble poisons enemies | **Bonesaw**: melee medic | **House Call**: throw the Healing Bubble |
| Gunner | **Redline**: hotter gun, harder hits | **Daisy Chain**: three linked mines | **Coolant Flush**: dump the heat |
| Tank | **Special Delivery**: the hook pulls you in | **Ball and Chain**: long reach, weak up close | **Scorched Earth**: flames leave burning ground |
| Duelist | **Fencer**: a narrow, hard thrust | **Pocketful of Knives**: throwing knives | **Killing Spree**: kills extend the Adrenaline Shot |

## Rules for every kit

1. **One idea, one cost.** A kit changes one thing about the class and pays for it. Anything not listed stays as it is, stats included.
2. **About as strong as the standard kit.** Aim for within 10% for an average player. A kit may reward skill, but then it's worse when played carelessly.
3. **The class keeps its Class Mods.** Where a kit would break one or make it too strong, the fix is listed with the kit.
4. **Useful alone.** No kit depends on having teammates.
5. **Upgrades cost the same.** A new weapon goes up the five tiers as usual, at the price of the weapon it replaces.
6. **Kit equipment is replaced like any other** when you buy equipment. Your kit's version can then turn up in your own shop, so you can buy it back.
7. **Kits are your own, raised caps are shared.** You can only pick kits you've unlocked yourself. If anyone in the lobby has a class's raised stat cap, everyone playing that class gets it for that session, guests included: that's plain strength, so it stays level.

**Reading the numbers:** weapon numbers are Scrap tier and equipment numbers are the basic ones, both before class stats, as in `guns.gd`, `melee.gd` and `equipment.gd`. **Small** means mostly numbers and code that already exists; **Medium** means some new behaviour.

---

## Soldier

Standard: Assault Rifle, Knife, Decoy.

### Booby Trap (Decoy, Small)
When the Decoy breaks or runs out, it explodes: 45 damage within 80 px.

- **Cost:** 3 hits instead of 10, and 8 s instead of 12. (The Decoy can only be hit every 2 s, so the standard one seldom loses more than 6. A smaller cut would cost nothing.)
- **Plays like:** bait. Put it where the crowd will gather, not where you need cover.
- **Class Mods:** none affected.

### One-Two (rifle and knife, Medium)
A melee hit loads your next 5 shots with +35% damage. Landing 10 shots makes your next swing do double.

- **Cost:** the rifle does 8 damage instead of 9, so staying at range is about 11% weaker.
- **Plays like:** stepping in and out of melee range in a rhythm. It suits the all-rounder, who has little reason to use the Knife today.
- **Class Mods:** Bayonet is the natural partner. Drum Mag pulls against it, because swinging resets its spin-up. No fixes needed.
- **On screen:** pips under the Soldier count the charge.

### Standard Bearer (Battle Standard, replaces the Decoy, Small)
Plant a flag. Every player within 100 px, you included, gets +15 fire rate and +15 armor for 12 s. Two flags don't add up. Cooldown 24 s.

- **Cost:** nothing draws enemies away from you any more.
- **Plays like:** choosing where the squad makes its stand. The boost is about +23% fire rate, up a bit under half the time.
- **Class Mods:** none affected. Like any other boost, it counts in full on top of a stat at its cap.
- **Squads:** it boosts other squads' players too, the same as the Healing Bubble.

---

## Scavenger

Standard: SMG, Machete, Dash Pack.

### Tightwad (SMG, Small)
You attack faster the more resources you're carrying, from −20 fire rate with empty pockets to +20 with full ones. "Full" is 45 resources in the first shop, and rises with shop prices.

- **Cost:** spending. You leave every shop slower than a standard Scavenger.
- **Plays like:** a choice at each shop between buying and holding on to it.
- **Class Mods:** Salvage feeds it. No fixes needed.

### Smash and Grab (Grab Pack, replaces the Dash Pack, Medium)
Your dash pulls in every pickup within 90 px of its path. Each one takes 0.2 s off the cooldown, up to half of it.

- **Cost:** the dash goes 80 px instead of 110 and does no damage. It still knocks enemies aside.
- **Plays like:** diving into a fight for the loot and out again before the tide takes it.
- **Class Mods:** Recycler gets better, because pickups arrive in bursts. Watch Recycler III, whose 1 s of immunity could come up often.

### Prospector (replaces the Machete, Medium)
A pickaxe: 24 damage, 0.9 s a swing, reach 20, a narrow 60° arc. Each hit on a Brute, elite or boss knocks loose a resource, up to 5 from one enemy and 10 from a boss.

- **Cost:** the Machete swings nearly twice as fast and almost twice as wide, so the pickaxe is poor against a crowd.
- **Plays like:** a fragile class with a reason to walk up to the most dangerous thing on screen.
- **Class Mods:** **Clear-Cut** widens the pickaxe to a half circle, not a full one, or it would wipe out the cost.

---

## Sniper

Standard: Sniper Rifle, Knife, Drone.

### Marksman (replaces the Sniper Rifle, Small)
A lighter rifle: 18 damage every 0.5 s, range 560. Shots that kill still fly on with the damage left over.

- **Cost:** much less damage per shot (45 before), so fewer one-shot kills and less left over to fly on. Range is 30% shorter.
- **Plays like:** the forgiving Sniper. A miss costs half a second. A good first kit for newer players.
- **Class Mods:** **Spotter** would mark more than twice as many enemies, so its marks last half as long on this rifle.

### Crossbow (replaces the Sniper Rifle, Medium)
40 damage every 1.4 s. An enemy that survives a bolt is thrown back 90 px, and pinned for 1.2 s if it hits a wall. Bosses aren't moved.

- **Cost:** about 23% less damage per second, and range 480 instead of 800.
- **Plays like:** lining enemies up with walls. The Campaign's walled lanes suit it better than the open arena.
- **Class Mods:** Rail's piercing bolts don't pin what they pass through. The rest work as they are.
- **Walls:** the edge of the arena counts as one.

### Ghillie Suit (replaces the Drone, Medium)
Vanish for up to 8 s: enemies lose track of you and can't hurt you by touch. Your first shot ends it and does 2.5x damage. A swing ends it too, without the bonus. Cooldown 24 s.

- **Cost:** no Drone covering you. The shop's Invisibility Cloak also lets you keep shooting; this doesn't.
- **Plays like:** slipping away from a swarm, then deleting a Brute or a whole line of enemies.
- **Class Mods:** if **Bayonet III**'s +50% is ready too, only the larger bonus counts.

---

## Engineer

Standard: Wrench, Rivet Gun, Turret.

### Two for One (Turret, Small)
Smaller turrets: 3 damage each instead of 6, range 130 instead of 150, cooldown 12 s instead of 24. There's no limit on how many are out, but each lasts 20 s, so it's 2 at first and more with high Engineering.

- **Cost:** they can't be packed up and moved. Total damage works out the same as one full turret.
- **Plays like:** covering several doors instead of one.
- **Class Mods:** **Overclock** and **Torque III** take seconds off a cooldown that's now half as long, so they're halved here. Linker III gets more turrets to jump to, which is a good fit.

### Percussive Maintenance (Wrench and Turret, Medium)
Hit your Turret with the Wrench and it fires twice as fast for 4 s. Works on a Tesla Coil too.

- **Cost:** the turret fires 30% slower when you're not hitting it, and so does a Tesla Coil.
- **Plays like:** fighting beside your turret instead of leaving it behind.
- **Class Mods:** it never makes a turret last longer, which is what you removed from Torque III. A swing that hits only the turret counts as neither a hit nor a miss for **Ratchet** and **Overclock**.

### Live Wire (replaces the Turret, Medium)
Your first press sets a post, and your second sets another up to 160 px away. For 12 s, any enemy that touches the wire between them takes 12 damage and stops for 0.4 s, at most once a second. Cooldown 20 s, from the second post. If the second spot is too far away or blocked, the press moves the first post there instead.

- **Cost:** no gun covering you, and it needs a clear line between the posts.
- **Plays like:** closing off a lane and holding the line with the Wrench.
- **Class Mods:** Linker III can jump to the posts. No fixes needed.

---

## Breacher

Standard: Shotgun, Spiked Bat, Riot Shield.

### Both Barrels (Shotgun, Small)
Ten pellets at once over 50°, and a kick that moves you back about 30 px. One shot every 1.8 s.

- **Cost:** damage per second is the same, but a miss leaves you waiting twice as long.
- **Plays like:** one big moment at a time: walk in, clear the doorway, back off.
- **Class Mods:** **Stock Bash II and III** reload instantly, which would save 1.8 s instead of 0.9 and roughly double your damage. Here they save half the wait. **Pump Action III** asks for 8 pellets, not 4.

### Door Kicker (Breaching Shield, replaces the Riot Shield, Medium)
Charge 220 px behind the shield, unhurt, shoving everything ahead of you. Enemies you drive into a wall are stunned for 1.5 s, and you bounce back about 18 px so you don't end up touching them. Cooldown 14 s.

- **Cost:** 0.6 s of protection instead of 6 s.
- **Plays like:** opening every fight yourself, then shooting whatever is stuck to the wall.
- **Class Mods:** none affected.
- **Challenges:** its shoves count for Bouncer.

### Flash and Clear (replaces the Riot Shield, Small)
Throw a flashbang 150 px. Everything within 80 px is stunned for 2 s. No damage, and bosses ignore it. Cooldown 16 s. The Breacher's low Engineering takes the stun to about 1.7 s.

- **Cost:** no shield, so nothing helps once enemies are on top of you.
- **Plays like:** throw, rush in, fire point blank.
- **Class Mods:** Point Blank is the natural partner. No fixes needed.

---

## Mage

Standard: Arcane Staff, Staff, Gravity Well.

### Fireball (Arcane Staff, Small)
The orb explodes on the first enemy it touches: 12 damage to that one, plus 18 to everything within 28 px. Both grow with Ranged Dmg, and so does the blast: 28 px at 0, 40 at +50, 56 at +100 (its area grows as fast as its damage). One every 1.1 s, and it flies faster (240).

- **Cost:** it no longer goes through enemies, so it can't reach the back of a crowd. It's a little weaker on bosses.
- **Plays like:** the wizard people expect: aim at the thickest part. It starts modest and needs Ranged Dmg to become the big one.
- **Class Mods:** this kit needs the most work. **Void II** grows an orb with each kill, but a Fireball ends at its first hit, so here kills grow your next one. **Focus III** adds an explosion the Fireball already has, so here it's a 25% wider blast. Storm I and II rarely get time to zap.

### Round Trip (Echo Staff, replaces the Arcane Staff, Small)
The orb flies 200 px, then comes back to you, able to hit everything again on the way. It pops when it reaches you.

- **Cost:** 11 damage a hit instead of 18, and range 200 instead of 280. An enemy hit both ways takes 22.
- **Plays like:** steering the orb by moving, so it returns through the crowd chasing you.
- **Class Mods:** **Void** only drags on the way out, or it would pull enemies onto you. Storm gains, because the orb is in the air about 40% longer. Focus is the weak pick.
- **Bosses:** an orb pops on a boss once, not once each way.

### Smoke and Mirrors (Mirror Image, replaces the Gravity Well, Medium)
Blink 130 px the way you're moving, through enemies but not walls. A double of you stays behind for 4 s, drawing enemies within 200 px. Cooldown 14 s.

- **Cost:** no more pulling a crowd together for your orbs.
- **Plays like:** getting out of trouble, then hitting the crowd round your double.
- **Class Mods:** none affected.

---

## Medic

Standard: Pistol, Knife, Healing Bubble.

### Plague Doctor (Healing Bubble, Small)
Enemies inside the bubble are poisoned for 4 damage a second, growing with the waves, and for 3 s after they leave. It still revives.

- **Cost:** it heals half as fast, and its radius is 90 instead of 110.
- **Plays like:** putting the bubble in the middle of the fight, not behind it.
- **Class Mods:** it has its own kind of poison. If it shared **Toxin**'s, an enemy the bubble poisoned first would lose Toxin's spreading and healing. Bosses aren't affected.

### Bonesaw (replaces the Knife, Medium)
12 damage every 0.4 s, reach 16, 80° arc, and the Medic's −35 melee damage goes to 0. Every 20 Bonesaw kills heal the nearest hurt player half a heart, you included. If nobody is hurt, the heal waits until someone is.

- **Cost:** −15 ranged damage, and the Pistol's range drops from 400 to 250.
- **Plays like:** a medic on the front line, on 3 hearts.
- **Class Mods:** watch **Anesthesia**. Putting enemies to sleep on every hit is worth far more when melee is your main weapon.

### House Call (Bubble Grenade, replaces the Healing Bubble, Small)
Throw the bubble up to 170 px. It flies to a hurt or fallen player roughly where you're facing, or as far as you aim. If you're not aiming, it lands at your feet. It heals and revives as usual. Cooldown 18 s instead of 24.

- **Cost:** radius 70 instead of 110, and 7 s instead of 12.
- **Plays like:** saving someone across the lane without running through the crowd.
- **Class Mods:** none affected.

---

## Gunner

Standard: Minigun, Knife, Land Mine.

### Redline (Minigun, Small)
The hotter the gun, the harder it hits: 4 damage when cold, rising to 7 just before it overheats.

- **Cost:** overheating locks the gun for 3 s instead of 2.
- **Plays like:** riding the heat bar. In a simulation, holding the trigger down did 24% less damage than the standard Minigun, and keeping the heat near the top did 10% more.
- **Class Mods:** Incendiary fits well, because its fire keeps the strength of the hardest hit. No fixes needed.

### Daisy Chain (Land Mine, Small)
Lay three mines 35 px apart in front of you. When one goes off, the others follow. Each does 20 damage within 60 px.

- **Cost:** half the damage per mine and a smaller blast each. Cooldown 15 s instead of 12.
- **Plays like:** laying a line across a lane and backing up behind it.
- **Class Mods:** none affected.

### Coolant Flush (replaces the Land Mine, Medium)
The gun cools completely and can't overheat for 4 s. The steam pushes back enemies within 60 px and slows them 40% for 2 s. Cooldown 20 s.

- **Cost:** no mine, so no burst damage.
- **Plays like:** saving it for the moment the gun would have quit on you.
- **Class Mods:** Emplacement is the natural partner. No fixes needed.

---

## Tank

Standard: Flamethrower, Sledgehammer, Chain Hook.

### Special Delivery (Chain Hook, Small)
The hook pulls you to the enemy instead of the enemy to you. You can't be hurt on the way, and you land with a slam: 12 damage, a 0.8 s stun and a 24 px shove within 50 px. Cooldown 9 s instead of 8.

- **Cost:** you can't pull an enemy out of a crowd any more; you join the crowd.
- **Plays like:** a Tank that starts the fight and gets around quickly for once. The hook already pulls you to bosses and blocks, so most of this exists.
- **Class Mods:** none affected.

### Ball and Chain (replaces the Sledgehammer, Small)
Reach 44 instead of 26, same speed. Full damage (38) in the outer half of the swing.

- **Cost:** half damage (19) in the inner half, and a 110° arc instead of 150°.
- **Plays like:** keeping enemies at arm's length, unlike today's Tank. The Chain Hook already drops enemies in the outer half.
- **Class Mods:** **Wide Swing** adds 20% reach, not 40%. Its stage III pulls enemies inward, into the weak half, so it's the wrong pick for this kit.

### Scorched Earth (Napalm Thrower, replaces the Flamethrower, Medium)
The ground burns for 2 s where your flames land. Enemies standing in it catch fire, up to 3 stacks from the ground. At Scrap tier that's only about 1.5 damage a second.

- **Cost:** overheats after 3 s instead of 4, and range is 110 instead of 130.
- **Plays like:** painting a line enemies have to cross.
- **Class Mods:** watch **Searing**. Burning ground makes it easy to keep a whole crowd taking +50% from everyone. For speed, there are at most 12 burning patches at a time.

---

## Duelist

Standard: Katana, Revolver, Adrenaline Shot.

### Fencer (replaces the Katana, Small)
A rapier: 25 damage instead of 18, reach 42 instead of 28, same speed.

- **Cost:** a 35° arc instead of 120°, so it covers about half the area and hits what's in front of you, not what's around you.
- **Plays like:** picking one target at a time. Strong on elites and bosses, weak when surrounded.
- **Class Mods:** **Whirlwind** gives the rapier a half circle, not a full one. Riposte and Dash work as they are.

### Pocketful of Knives (replaces the Revolver, Medium)
Throw 3 knives over 20°, 6 damage each, every 0.5 s. They stick for 4 s, and your next Katana hit on that enemy does +15% for each knife in it, up to 10 knives.

- **Cost:** range 180 instead of 280, and you need to be close for all three to hit.
- **Plays like:** throw, then cut. The Revolver rarely leads into the Katana today.
- **Class Mods:** **Dead-Eye III** doubles a Katana hit on a marked enemy. Only the larger bonus counts. Dead-Eye could also mark three enemies per throw, so watch it.

### Killing Spree (Bloodlust Shot, replaces the Adrenaline Shot, Small)
The shot lasts 3 s, but each melee kill adds 1 s, up to 10 s in all. Cooldown 30 s instead of 40, starting when it ends.

- **Cost:** +25 speed, fire rate and armor instead of +40, and it fizzles if you use it with nothing to kill.
- **Plays like:** waiting for the right crowd, then not stopping.
- **Class Mods:** Dash III is the natural partner. No fixes needed.

---

## Paper strength

Damage per second on one enemy at Scrap tier, class stats included. It leaves out reach, crowds and safety, so use it to spot outliers and not as a verdict.

| Kit | Standard | Kit | Note |
|---|--:|--:|---|
| One-Two | 30.0 | 26.7 to 38.4 | shooting only, to perfect alternating |
| Tightwad | 12.0 | 8.7 to 15.8 | empty to full pockets |
| Prospector | 18.0 | 21.1 | about half the Machete's arc |
| Marksman | 48.2 | 46.0 | |
| Crossbow | 48.2 | 37.1 | plus the pin |
| Two for One | 14.5 | 14.5 | turrets only |
| Both Barrels | 27.8 | 27.8 | every pellet hitting |
| Round Trip | 18.0 | 11.0 to 22.0 | hit one way or both |
| Fireball | 18.0 | 27.3 | 16.4 to others in the blast; bosses 27.3, was 31.5 |
| Bonesaw | 17.8 (Pistol) | 30.0 (Bonesaw) | its Pistol drops to 13.3 |
| Redline | 36.2 to 40.2 | 27.7 to 44.3 | trigger held, to heat kept near the top |
| Ball and Chain | 52.2 | 25.6 or 52.2 | inner or outer half |
| Fencer | 48.3 | 68.3 | about half the area |
| Pocketful of Knives | 20.0 | 24.0 | all three knives hitting |

One-Two and Fencer look the most likely to come out too strong.

## Building them

Built in two goes on 2026-12-31: first the cap raises, the ten first kits and their challenges, then the ten second and third kits. A kit is an entry in `game/kits/kits.gd`: a gun, melee weapon, equipment or perk, and any Class Mods it changes. What the second and third kits do beyond their numbers is in `game/class_mods/mod_fx_kits.gd` and one script per item in `game/equipment/`.

- **Weapons:** a new entry in `guns.gd` or `melee.gd` gets all five tiers automatically.
- **Equipment:** `"kit": true` in `equipment.gd` keeps an item in its own kit's shop.
- **Class Mods:** a kit's `"mods"` replace a mod's numbers and text while the player holds the kit's own item.
- **Squads:** new weapons and equipment mean a new protocol version, so every machine at a LAN party needs the same build.
- **Challenges:** Hoover (25 pickups in 1 s) gets much easier with Smash and Grab.
- **Art:** `pixel-art/kits/` (`build.py --install`; all of it on one sheet in `preview.png`).
- **Sounds are placeholders:** some are borrowed from standard guns, and the rest come from `sound-design/kit_sfx.py`: the grapple's landing, the flashbang, the steam, the wrench on a turret, the crossbow and the throwing knives.

### Watch in playtests

- **Too strong?** One-Two, Fencer, Recycler III with Smash and Grab, Anesthesia with Bonesaw, Dead-Eye with Pocketful of Knives, Searing with Scorched Earth.
- **Too weak?** Scorched Earth's ground fire at low tiers, and Crossbow in the open arena, where walls are far away.

## Unlocks

The four steps are the user's plan (2026-12-31). Everything is per class.

| What you do as the class | What you get |
|---|---|
| Beat the Lighthouse (act 2) | A permanently higher cap on one stat |
| Win the Campaign | Kit 1 |
| Complete kit 1's challenge | Kit 2 |
| Win at a modifier score of x1.8 or more, already owning kit 1 | Kit 3 |

Kits 2 and 3 can come in the same run, kits 1 and 3 can't. So a class takes at least 2 runs, and all ten take at least 20: roughly 12 to 13 hours at 35 to 40 minutes a run.

### The details

- **The cap raise starts at once,** in the shop straight after the Lighthouse. That's about when a focused build first reaches +100.
- **Kit 1 has to be owned when the run starts** to earn kit 3.
- **The challenge is done playing kit 1,** in the Campaign. Losing runs count.
- **x1.8 takes 3 modifiers with Glass Heart, 4 without.**
- **Existing players:** a class diploma from before this update counts as beating the Lighthouse and winning the Campaign.
- **Guests** keep what they earn until the game is closed.
- **What doesn't count:** NPC games, test runs and the sandbox class, the same as challenges.
- **Kits and cap raises work in the arena too,** but only the Campaign unlocks them.
- **Character select shows all four kits,** with what each locked one takes: in gold if you could unlock it on your next run, in grey if it needs kit 1 first.

### Which stat each class raises

| Class | Stat | Cap | What the extra points do |
|---|---|--:|---|
| Soldier | Fire Rate | 105 | 7% faster shots and swings |
| Scavenger | Harvesting | 120 | 8% more resources |
| Sniper | Fire Rate | 105 | 7% faster shots and swings |
| Engineer | Engineering | 105 | about 12% more from a Turret over time |
| Breacher | Ranged Damage | 105 | 7% more damage |
| Mage | Fire Rate | 105 | 7% more orbs |
| Medic | Engineering | 105 | bubble back 5% sooner, 3% wider, lasts 3% longer |
| Gunner | Ranged Damage | 105 | 7% more damage |
| Tank | Armor | 105 | about 7% fewer hits taken |
| Duelist | Melee Damage | 105 | 7% more damage |

- **Why 105 and not 110:** 110 would be 15% more damage, half of what a Class Mod is meant to give.
- **Harvesting has a much flatter curve.** 105 adds 2% and 110 adds 4%, so it needs 120 to match the others.
- **Armor has a much steeper one.** As it stands, 105 would mean 22% fewer hits taken and 110 would mean 45% fewer. So 105 has its own point in the block table: 81.5% instead of 84.5%.
- **The Gunner shouldn't get Fire Rate.** Guns fire at most once a frame (60 a second), and a Legendary Minigun at +100 is already there.
- **The Sniper shouldn't get Range.** The rifle already shoots well past the edge of the screen.
- **Boosts ignore caps:** what kits, mods, equipment and Siege defenses add for a while goes on top, so +100 fire rate and a full Tightwad is +120. Armor is the one that runs out: past 105 it flattens, and it never stops more than 90% of hits.

### Challenges for kit 2

Each one is about what makes kit 1 different, can be done alone, and doesn't depend on being offered a certain Class Mod or item.

| Class | With kit 1 | Challenge |
|---|---|---|
| Soldier | Booby Trap | **Crash Test**: kill 8 enemies with one exploding Decoy |
| Scavenger | Tightwad | **Penny Pincher**: beat the Lighthouse having not spent any money at the stores in act 2 (the one straight after the Great Mole doesn't count) |
| Sniper | Marksman | **Steady Hands**: hit with 25 shots in a row (hits on bosses don't count) |
| Engineer | Two for One | **Delegating**: clear a chapter where your turrets kill more than you do, and at least 30 |
| Breacher | Both Barrels | **Full House**: kill 6 enemies with one shot |
| Mage | Fireball | **Critical Mass**: kill 8 enemies with one Fireball |
| Medic | Plague Doctor | **Quarantine**: kill 10 enemies with one bubble's poison |
| Gunner | Redline | **Running Hot**: get 30 kills above three-quarters heat without overheating |
| Tank | Special Delivery | **Signed For**: stun 8 enemies with one landing |
| Duelist | Fencer | **Touché**: kill 3 elites with the rapier without being hit |

### Why this kit order

- **Kit 1** changes how the class plays straight away, is Small to build, and has something clear to challenge.
- **Kit 3** is the team kit where the class has one: Standard Bearer, Prospector (its loot reaches the squad), Live Wire, Flash and Clear, House Call and Scorched Earth. The Sniper, Mage, Gunner and Duelist have none, so theirs is the one that asks most of the player.
- The Medic has two team kits, so Plague Doctor comes first and House Call last.

## Decided

All 2026-12-31:

- The four unlock steps above.
- The cap raises as listed. The Sniper's is Fire Rate, not Ranged Damage.
- No extra heart, permanent or for one run, and acts 3 and 4 keep their difficulty.
- The kit order and the challenges.
- Kits work in Siege too (2027-01-01). It uses these same unlocks, raised caps included, and nothing is unlocked there: that still takes the Campaign.
  - The Prospector's pickaxe keeps about 4 in 10 of what it knocks loose there, like every other drop, because Siege has three times the enemies.
  - Enemies in Siege lose sight of a player in a Ghillie Suit or Invisibility Cloak and go for the Crystal.
