extends RefCounted
## Xbox account sign-in for Global.profiles (scripts/profiles/profile_service.gd).
##
## Not wired up yet: is_available() stays false until the XBOX Godot Sample's
## GDK addon (github.com/microsoft/XBOX-Godot-Sample, MIT, Xbox on PC only) is
## installed and the game has its Partner Center ids (Title ID, SCID,
## sandbox). Until then the profile pickers just don't offer Xbox, and
## everything else (local profiles, guests) works as normal.
##
## What profile_service.gd needs from this file once it's real:
##   is_available()   - true when Xbox sign-in can be offered right now.
##   add_user(device) - (await it) shows Windows' Xbox account picker for the
##                      player on `device` and returns {"id": "xbox-<xuid>",
##                      "name": <gamertag>}; {"error": <message for the
##                      player>} if it failed; {} if they cancelled. Up to
##                      Global.MAX_PLAYERS different accounts at once.
##   remove_user(id)  - the player signed out in game: let go of their
##                      account handle.
##   signed_out(id)   - emit when an account signs out of Windows / the Xbox
##                      app while the game is running: that player carries on
##                      as a guest (ProfileService.profile_lost).
## The profile's own data (unlocks, last character) is kept in
## ProfileService's file under the "xbox-<xuid>" id, like a local profile's,
## until it moves to Xbox cloud saves (XGameSave).

signal signed_out(id: String)

## What the profile pickers call the Xbox choice.
const SIGN_IN_TEXT := "Sign in with Xbox"


func is_available() -> bool:
	return false


func add_user(_device: int) -> Dictionary:
	return {"error": "Xbox sign-in isn't set up in this build."}


func remove_user(_id: String) -> void:
	pass
