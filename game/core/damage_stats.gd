class_name DamageStats
extends RefCounted
## What each player's damage counts as on the end-of-run DAMAGE page
## (game/ui/wave_summary.gd): their gun, their melee weapon, their
## equipment or their Class Mods. Enemies and bosses credit every hit
## through credit() (overkill left out), and the player keeps the totals
## (Player.record_damage).
##
## Damage dealers push() what they are before they hurt anything and pop()
## after. It nests like HitContext: the innermost push wins, so a Class Mod
## that goes off inside a gun hit (a grenade's burst, Incendiary's fire)
## pushes CLASS_MOD over the shot's GUN. Anything a hit sets off that
## pushes nothing itself counts as that hit: a bomber's blast (and bombers
## it sets off) is the weapon that killed the first one.
## Things that hurt later (poison and fire, spike traps, burning lines,
## bomblets) keep what they were made as and push it when they tick.
## Nothing pushed at all counts as EQUIPMENT: deployables, Siege defenses.
##
## Class Mods, by the rule the user gave:
##   - a mod that makes the weapon itself stronger (more damage, more or
##     piercing or bouncing shots, flak, slugs, full or second spins, double
##     swings, Dead-Eye's double katana hit) is the weapon's damage,
##   - what a mod makes that isn't the weapon's own shot or swing (grenades,
##     bomblets, toxin / Incendiary fire / bleeding, burning lines, spike
##     traps, Storm zaps, shatters, rings and quakes, wind blades, Riposte
##     counters, Linker jumps, vents, thorns) is CLASS_MOD,
##   - the extra an enemy takes for being marked or shredded ("+25% damage
##     from everyone") is CLASS_MOD for whoever's mod marked or shredded it
##     (credit_bonus), whoever's hit it was.

const GUN := &"gun"
const MELEE := &"melee"
const EQUIPMENT := &"equipment"
const CLASS_MOD := &"class_mod"
## In the order the DAMAGE page shows them.
const KINDS: Array[StringName] = [GUN, MELEE, EQUIPMENT, CLASS_MOD]
const NAMES := {GUN: "Gun", MELEE: "Melee", EQUIPMENT: "Equipment", CLASS_MOD: "Class Mods"}

static var _stack: Array[StringName] = []
static var _defenses: Array = []


## Damage dealt from now until the matching pop() counts as `kind`, and as
## `by`'s if a Siege defense deals it (it keeps its own total).
static func push(kind: StringName, by: Node = null) -> void:
	_stack.append(kind)
	_defenses.append(by)


static func pop() -> void:
	if not _stack.is_empty():
		_stack.pop_back()
		_defenses.pop_back()


## What damage dealt now counts as (EQUIPMENT if nothing said).
static func current() -> StringName:
	return _stack.back() if not _stack.is_empty() else EQUIPMENT


## The Siege defense dealing damage now, else null.
static func defense() -> Node:
	return _defenses.back() if not _defenses.is_empty() and is_instance_valid(_defenses.back()) else null


## Forgets everything (a push left without its pop by an error).
static func clear() -> void:
	_stack.clear()
	_defenses.clear()


## `source` dealt `amount` as whatever's being dealt now, if it's a player.
static func credit(source: Node, amount: float) -> void:
	var by := defense()
	if by and amount > 0.0:
		by.damage_done += amount
	if amount > 0.0 and is_instance_valid(source) and source is Player:
		source.record_damage(amount, current())


## `amount` extra damage an enemy took for being marked or shredded, shared
## out between the players whose Class Mods did it: `by` is {player: weight}
## (Enemy.damage_taken_by).
static func credit_bonus(by: Dictionary, amount: float) -> void:
	var shares := split_bonus(by, amount)
	for player: Node in shares:
		player.record_damage(shares[player], CLASS_MOD)


static func split_bonus(by: Dictionary, amount: float) -> Dictionary:
	var shares := {}
	var total := 0.0
	for player: Variant in by:
		if is_instance_valid(player):
			total += float(by[player])
	if amount <= 0.0 or total <= 0.0:
		return shares
	for player: Variant in by:
		if is_instance_valid(player) and player is Player and float(by[player]) > 0.0:
			shares[player] = amount * float(by[player]) / total
	return shares


## `player`'s damage as plain data (it goes to the other squads with the
## rest of the end-of-run results): {"label", "slot", "color", and "gun",
## "melee", "equipment", "class_mod" (whole numbers)}.
static func snapshot(player: Node) -> Dictionary:
	var row := {
		"label": player.display_name(),
		"slot": player.player_index,
		"color": player.color,
	}
	var dealt: Dictionary = player.damage_by_kind
	for kind in KINDS:
		row[String(kind)] = roundi(float(dealt.get(kind, 0.0)))
	return row


## A snapshot's total (the four kinds added up).
static func total(row: Dictionary) -> int:
	var sum := 0
	for kind in KINDS:
		sum += int(row.get(String(kind), 0))
	return sum
