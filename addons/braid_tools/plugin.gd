@tool
extends EditorPlugin

const BraidDock := preload("res://addons/braid_tools/braid_dock.gd")
const BuildInfoExport := preload("res://addons/braid_tools/build_info_export.gd")

var _dock: EditorDock
var _build_info_export: EditorExportPlugin


func _enter_tree() -> void:
	_dock = BraidDock.new()
	add_dock(_dock)
	_build_info_export = BuildInfoExport.new()
	add_export_plugin(_build_info_export)


func _exit_tree() -> void:
	if _dock:
		remove_dock(_dock)
		_dock.queue_free()
		_dock = null
	if _build_info_export:
		remove_export_plugin(_build_info_export)
		_build_info_export = null
