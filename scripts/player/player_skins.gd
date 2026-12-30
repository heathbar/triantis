extends RefCounted
## The looks a player can pick on character select (Up / Down), independent of
## their class: the class still sets the colour, which armor_swap.gdshader
## paints over the art's green. Purely cosmetic: hitbox and gameplay are the
## same whichever is picked.
##
## To add one: drop a PNG in assets/player/ and add an entry below. The art
## should face right and draw the armour with the 5-step key ramp of greens
## (21,60,21) (36,105,36) (52,150,52) (68,195,68) (84,240,84), darkest to
## lightest: (68,195,68) shows as exactly the class colour, the others as its
## shadows / highlight (see armor_swap.gdshader). Everything else keeps its own
## colours, but must not be strongly green (green > red and blue by 25+).
## pixel-art/player-hicolor/build.py made the current art from the old
## two-green versions.
## Centring comes from the picture's opaque area, so any canvas size works.
## The art is drawn at its own pixel size in game (1 texture pixel = 1 world
## pixel), so draw it at the size it should appear (~25px tall).
##
## Optional "walk": a strip of WALK_FRAMES frames side by side, each the same
## size as "texture" (player_sprite.gd plays it while the player moves).
## Skins without one bounce instead. pixel-art/player-hicolor/walk.py makes
## the strips (and pads the standing picture to match).
##
## Picks are stored and sent over the network as indexes into SKINS, so add
## new ones at the end.

## Frames in a skin's walk strip.
const WALK_FRAMES := 4

const SKINS := [
	{"name": "Lumberjack", "texture": preload("res://assets/player/lumberjack.png"),
		"walk": preload("res://assets/player/lumberjack_walk.png")},
	{"name": "Warrior", "texture": preload("res://assets/player/warrior.png"),
		"walk": preload("res://assets/player/warrior_walk.png")},
	{"name": "Astronaut", "texture": preload("res://assets/player/astronaut.png"),
		"walk": preload("res://assets/player/astronaut_walk.png")},
	{"name": "Pirate", "texture": preload("res://assets/player/pirate.png"),
		"walk": preload("res://assets/player/pirate_walk.png")},
	{"name": "Chef", "texture": preload("res://assets/player/chef.png"),
		"walk": preload("res://assets/player/chef_walk.png")},
	{"name": "Penguin", "texture": preload("res://assets/player/penguin.png"),
		"walk": preload("res://assets/player/penguin_walk.png")},
	{"name": "Owl", "texture": preload("res://assets/player/owl.png"),
		"walk": preload("res://assets/player/owl_walk.png")},
	{"name": "Mariachi", "texture": preload("res://assets/player/mariachi.png"),
		"walk": preload("res://assets/player/mariachi_walk.png")},
	{"name": "Beekeeper", "texture": preload("res://assets/player/beekeeper.png"),
		"walk": preload("res://assets/player/beekeeper_walk.png")},
	{"name": "Diver", "texture": preload("res://assets/player/diver.png"),
		"walk": preload("res://assets/player/diver_walk.png")},
	{"name": "Bunny", "texture": preload("res://assets/player/bunny.png"),
		"walk": preload("res://assets/player/bunny_walk.png")},
	{"name": "Sensei", "texture": preload("res://assets/player/sensei.png"),
		"walk": preload("res://assets/player/sensei_walk.png")},
	{"name": "Hedgehog", "texture": preload("res://assets/player/hedgehog.png"),
		"walk": preload("res://assets/player/hedgehog_walk.png")},
	{"name": "Girl", "texture": preload("res://assets/player/girl.png"),
		"walk": preload("res://assets/player/girl_walk.png")},
	{"name": "Raccoon", "texture": preload("res://assets/player/raccoon.png"),
		"walk": preload("res://assets/player/raccoon_walk.png")},
	{"name": "Knight", "texture": preload("res://assets/player/knight.png"),
		"walk": preload("res://assets/player/knight_walk.png")},
	{"name": "Trooper", "texture": preload("res://assets/player/trooper.png"),
		"walk": preload("res://assets/player/trooper_walk.png")},
	{"name": "Rogue", "texture": preload("res://assets/player/rogue.png"),
		"walk": preload("res://assets/player/rogue_walk.png")},
	{"name": "Cat", "texture": preload("res://assets/player/cat.png"),
		"walk": preload("res://assets/player/cat_walk.png")},
	{"name": "Adventurer", "texture": preload("res://assets/player/adventurer.png"),
		"walk": preload("res://assets/player/adventurer_walk.png")},
	{"name": "Army", "texture": preload("res://assets/player/army.png"),
		"walk": preload("res://assets/player/army_walk.png")},
	{"name": "Schoolgirl", "texture": preload("res://assets/player/anime_girl.png"),
		"walk": preload("res://assets/player/anime_girl_walk.png")},
	{"name": "Biker", "texture": preload("res://assets/player/biker.png"),
		"walk": preload("res://assets/player/biker_walk.png")},
	{"name": "Hazmat", "texture": preload("res://assets/player/hazmat.png"),
		"walk": preload("res://assets/player/hazmat_walk.png")},
	{"name": "Axolotl", "texture": preload("res://assets/player/axolotl.png"),
		"walk": preload("res://assets/player/axolotl_walk.png")},
	{"name": "Traffic Cone", "texture": preload("res://assets/player/traffic_cone.png"),
		"walk": preload("res://assets/player/traffic_cone_walk.png")},
	{"name": "Cardboard Box", "texture": preload("res://assets/player/cardboard_box.png"),
		"walk": preload("res://assets/player/cardboard_box_walk.png")},
	{"name": "Rubber Duck", "texture": preload("res://assets/player/rubber_duck.png"),
		"walk": preload("res://assets/player/rubber_duck_walk.png")},
	{"name": "Snowman", "texture": preload("res://assets/player/snowman.png"),
		"walk": preload("res://assets/player/snowman_walk.png")},
	{"name": "Tin Robot", "texture": preload("res://assets/player/tin_robot.png"),
		"walk": preload("res://assets/player/tin_robot_walk.png")},
	{"name": "Firefighter", "texture": preload("res://assets/player/firefighter.png"),
		"walk": preload("res://assets/player/firefighter_walk.png")},
	{"name": "Spartan", "texture": preload("res://assets/player/master_chief.png")},
	{"name": "Princess", "texture": preload("res://assets/player/princess.png")},
	{"name": "Chicken", "texture": preload("res://assets/player/chicken.png"),
		"walk": preload("res://assets/player/chicken_walk.png")},
	{"name": "Mario", "texture": preload("res://assets/player/mario.png")},
	{"name": "Pickle", "texture": preload("res://assets/player/pickle.png"),
		"walk": preload("res://assets/player/pickle_walk.png")},
	{"name": "Minion", "texture": preload("res://assets/player/minion.png")},
	{"name": "Darth Vader", "texture": preload("res://assets/player/darth_vader.png")},
	{"name": "Harry Potter", "texture": preload("res://assets/player/harry_potter.png")},
	{"name": "Spider-Man", "texture": preload("res://assets/player/spiderman.png")},
	{"name": "SpongeBob", "texture": preload("res://assets/player/spongebob.png")},
	{"name": "Pac-Man", "texture": preload("res://assets/player/pacman.png")},
	{"name": "Bluey", "texture": preload("res://assets/player/bluey.png")},
	{"name": "Banana", "texture": preload("res://assets/player/bananagreen.png")},
	{"name": "Candy Cane", "texture": preload("res://assets/player/candycane.png")},
	{"name": "Creeper", "texture": preload("res://assets/player/creeper.png")},
	{"name": "Gru", "texture": preload("res://assets/player/gru.png")},
	{"name": "Mona Lisa", "texture": preload("res://assets/player/monalisa!.png")},
	{"name": "Tank", "texture": preload("res://assets/player/tank.png")},
	{"name": "Pepsi", "texture": preload("res://assets/player/pepsi.png")},
	{"name": "Eyeball", "texture": preload("res://assets/player/eyeball.png")},
	
]

## texture -> Rect2 of its opaque pixels (see art_rect()). 
static var _rects := {}
## index -> AtlasTexture (see cropped_texture()).
static var _cropped := {}


static func count() -> int:
	return SKINS.size()


## The skin at `index`, or the first one if it's out of range (e.g. a squad
## player on a build with more skins).
static func get_skin(index: int) -> Dictionary:
	return SKINS[index] if index >= 0 and index < SKINS.size() else SKINS[0]


static func texture(index: int) -> Texture2D:
	return get_skin(index)["texture"]


## The walk strip for `index`, or null if it has none.
static func walk_texture(index: int) -> Texture2D:
	return get_skin(index).get("walk")


## The part of `index`'s picture the figure covers (the PNGs have empty
## margins), worked out once per picture.
static func art_rect(index: int) -> Rect2:
	var tex := texture(index)
	if not _rects.has(tex):
		var rect := Rect2(Vector2.ZERO, tex.get_size())
		var image := tex.get_image()
		if image:
			var used := image.get_used_rect()
			if used.has_area():
				rect = Rect2(used)
		_rects[tex] = rect
	return _rects[tex]


## The figure cropped out of its picture, for UI (character select), so every
## skin fills its preview the same way.
static func cropped_texture(index: int) -> Texture2D:
	if not _cropped.has(index):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture(index)
		atlas.region = art_rect(index)
		_cropped[index] = atlas
	return _cropped[index]
