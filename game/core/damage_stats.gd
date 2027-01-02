class_name DamageStats
extends RefCounted
## The innermost push wins, so a Class Mod that goes off inside a gun hit counts
## as CLASS_MOD rather than the shot's GUN. What a hit sets off without a push of
## its own (a bomber's blast) counts as that hit. A mod that makes the weapon
## itself stronger is the weapon's damage; only what isn't the weapon's own shot
## or swing (grenades, burns, traps, and the extra from marks and shred) is
## CLASS_MOD.

const GUN := &"gun"
const MELEE := &"melee"
const EQUIPMENT := &"equipment"
const CLASS_MOD := &"class_mod"
const KINDS: Array[StringName] = [GUN, MELEE, EQUIPMENT, CLASS_MOD]
const NAMES := {GUN: "Gun", MELEE: "Melee", EQUIPMENT: "Equipment", CLASS_MOD: "Class Mods"}

static var _stack: Array[StringName] = []
static var _defenses: Array = []


static func push(kind: StringName, by: Node = null) -> void:
	_stack.append(kind)
	_defenses.append(by)


static func pop() -> void:
	if not _stack.is_empty():
		_stack.pop_back()
		_defenses.pop_back()


static func current() -> StringName:
	return _stack.back() if not _stack.is_empty() else EQUIPMENT


static func defense() -> Node:
	return _defenses.back() if not _defenses.is_empty() and is_instance_valid(_defenses.back()) else null


## For a push left without its pop by an error.
static func clear() -> void:
	_stack.clear()
	_defenses.clear()


static func credit(source: Node, amount: float) -> void:
	var by := defense()
	if by and amount > 0.0:
		by.damage_done += amount
	if amount > 0.0 and is_instance_valid(source) and source is Player:
		source.record_damage(amount, current())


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


static func total(row: Dictionary) -> int:
	var sum := 0
	for kind in KINDS:
		sum += int(row.get(String(kind), 0))
	return sum
