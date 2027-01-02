extends RefCounted
## A stand-in: is_available() stays false until the XBOX Godot Sample's GDK addon
## (github.com/microsoft/XBOX-Godot-Sample, MIT, Xbox on PC only) is installed
## and the game has its Partner Center ids. What profile_service.gd needs from it
## then: add_user(device) is awaited and returns {"id": "xbox-<xuid>", "name":
## <gamertag>}, {"error": <message for the player>} or {} if they cancelled;
## signed_out(id) is emitted when an account signs out of Windows mid-game.

signal signed_out(id: String)

const SIGN_IN_TEXT := "Sign in with Xbox"


func is_available() -> bool:
	return false


func add_user(_device: int) -> Dictionary:
	return {"error": "Xbox sign-in isn't set up in this build."}


func remove_user(_id: String) -> void:
	pass
