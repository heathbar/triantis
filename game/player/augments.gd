extends RefCounted
## Temporary changes to a player's stats, for the HUD (game/ui/augment_strip.gd).
## A change that grows and shrinks says by how much; one that's only on or off is
## just its stat.

const Kits := preload("res://game/kits/kits.gd")

const ORDER := ["fire_rate", "ranged_damage", "melee_damage", "armor", "speed"]
const HEAT_STEP := 0.1


static func of(player: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Kits.perk(player, "tightwad") > 0.0:
		out.append(points("fire_rate", player.tightwad_bonus))
	if player.gun.has("heat_damage"):
		var by_heat: Vector2 = player.gun["heat_damage"]
		# In steps, or the number would be a blur while firing.
		out.append(percent("ranged_damage",
			lerpf(by_heat.x, by_heat.y, snappedf(player.heat, HEAT_STEP)) - 1.0))
	var on := {}
	var fx: Node = player.game.class_mod_fx if player.game else null
	if fx:
		out.append_array(fx.augment_numbers(player))
		for stat: String in fx.augment_stats(player):
			on[stat] = true
	for effects: Dictionary in player.hud_boosts():
		for stat: String in effects:
			if int(effects[stat]) > 0:
				on[stat] = true
	for stat: String in ORDER:
		if on.has(stat):
			out.append({"stat": stat})
	return out


static func points(stat: String, amount: int) -> Dictionary:
	return {"stat": stat, "amount": amount, "text": "%+d" % amount}


static func percent(stat: String, share: float) -> Dictionary:
	var amount := roundi(share * 100.0)
	return {"stat": stat, "amount": amount, "text": "%+d%%" % amount}


static func uses(stat: String, left: int) -> Dictionary:
	return {"stat": stat, "text": "x%d" % left}
