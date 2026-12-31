@tool
extends EditorPlugin
## Adds the Models dock and the Characters tab (beside 2D, 3D and Script). Whenever the editor opens with the plugin on, it also makes
## res://user_models (meshes, scenes, materials) if it's missing and makes sure it is in the
## project's .gitignore, so your own models never go to GitHub. When the game is exported, it
## adds res://model_placeholders.cfg to the export (export_files.gd).

const SCR_DOCK := preload("res://addons/model_override/dock/model_override_dock.gd")
const SCR_CHARACTERS := preload("res://addons/model_override/characters/characters_tab.gd")
const SCR_EXPORT := preload("res://addons/model_override/export_files.gd")

var _dckModels: EditorDock = null
var _tabCharacters: CharactersTab = null
var _expFiles: EditorExportPlugin = null


func _enter_tree() -> void:
	_set_up_folder()
	_dckModels = SCR_DOCK.new()
	add_dock(_dckModels)
	_tabCharacters = SCR_CHARACTERS.new()
	_tabCharacters.hide()
	EditorInterface.get_editor_main_screen().add_child(_tabCharacters)
	_expFiles = SCR_EXPORT.new()
	add_export_plugin(_expFiles)


func _exit_tree() -> void:
	if _dckModels != null:
		remove_dock(_dckModels)
		_dckModels.queue_free()
		_dckModels = null
	if _tabCharacters != null:
		_tabCharacters.queue_free()
		_tabCharacters = null
	if _expFiles != null:
		remove_export_plugin(_expFiles)
		_expFiles = null


# ------------------------------------------------------------------ the Characters tab

func _has_main_screen() -> bool:
	return true


func _get_plugin_name() -> String:
	return "Characters"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"Skeleton3D", &"EditorIcons")


func _make_visible(bolVisible: bool) -> void:
	if _tabCharacters != null:
		_tabCharacters.visible = bolVisible


func _get_unsaved_status(strForScene: String) -> String:
	if strForScene != "" or _tabCharacters == null or _tabCharacters.dicChanged.is_empty():
		return ""
	return "Some characters in the Characters tab are not saved. Save them?"


func _save_external_data() -> void:
	if _tabCharacters != null:
		_tabCharacters.save_all()


func _set_up_folder() -> void:
	if not SCR_DOCK.is_gitignored():
		SCR_DOCK.add_to_gitignore()
		print("ModelOverride: added /user_models/ to .gitignore.")
	if ModelOverride.is_using_other_folder():
		return
	var strFolder := ModelOverride.STR_DEFAULT_FOLDER
	if DirAccess.dir_exists_absolute(strFolder):
		return
	for strSub: String in ModelOverride.ARR_SUBFOLDERS:
		DirAccess.make_dir_recursive_absolute(strFolder.path_join(strSub))
	print("ModelOverride: made %s (meshes, scenes, materials) for your own models." % strFolder)
	EditorInterface.get_resource_filesystem().scan.call_deferred()
