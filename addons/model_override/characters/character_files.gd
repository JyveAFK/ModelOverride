@tool
class_name CharacterFiles
extends RefCounted
## The files of the Characters tab, all in your models folder, which git ignores: model files copied in from anywhere, new materials, and the finished scenes.
##
##   scenes/<id>.tscn           what the game loads: a CharacterModel with its recipe
##   characters/<name>/...      the model file it points at, and the things added to it
##   materials/...              new materials made in the tab

const STR_FOLDER: String = "characters"
const STR_HALFWAY: String = "user://model_override_saving"
const ARR_MODELS: Array[String] = ["glb", "gltf", "fbx", "tscn", "scn"]


## Where the finished scene of an id goes.
static func scene_path(strId: String) -> String:
	return ModelOverride.get_folder().path_join("scenes").path_join(strId + ".tscn")


## Where the files of an id are copied to.
static func folder_for(strId: String) -> String:
	return ModelOverride.get_folder().path_join(STR_FOLDER).path_join(strId.replace("/", "_"))


## What is set for an id already: the saved recipe, a new one for a model that was dropped in by hand, or null if there is none.
static func open(strId: String) -> CharacterRecipe:
	var strPath: String = ModelOverride.find_override_path(strId)
	if strPath == "" or not strPath.begins_with("res://"):
		return null
	var scnFound: PackedScene = ResourceLoader.load(strPath) as PackedScene
	if scnFound == null:
		return null
	var resSaved: CharacterRecipe = _recipe_in(scnFound)
	return copy_of(resSaved) if resSaved != null else start(scnFound, "")


## A new recipe for a model. With the bones it has, and nothing else set.
static func start(scnModel: PackedScene, strOrigin: String) -> CharacterRecipe:
	var resNew: CharacterRecipe = CharacterRecipe.new()
	resNew.strOrigin = strOrigin
	set_source(resNew, scnModel)
	return resNew


## Another file for the same character: all that was set stays, and the bones are looked for again where they are not the same.
static func set_source(resRecipe: CharacterRecipe, scnModel: PackedScene) -> void:
	resRecipe.scnSource = scnModel
	resRecipe.forget_made()
	var nodLook: Node = scnModel.instantiate()
	var nodBones: Skeleton3D = CharacterBones.find_skeleton(nodLook)
	if nodBones != null:
		var dicFound: Dictionary[String, String] = CharacterBones.match_bones(nodBones)
		for strBone: String in resRecipe.dicBones:
			if nodBones.find_bone(resRecipe.dicBones[strBone]) >= 0:
				dicFound[strBone] = resRecipe.dicBones[strBone]
		resRecipe.dicBones = dicFound
	nodLook.free()


## A recipe of its own, so that changes don't touch the saved one until they are saved.
static func copy_of(resFrom: CharacterRecipe) -> CharacterRecipe:
	var resOut: CharacterRecipe = CharacterRecipe.new()
	for dicProperty: Dictionary in resFrom.get_property_list():
		if int(dicProperty["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0 and int(dicProperty["usage"]) & PROPERTY_USAGE_STORAGE != 0:
			var varValue: Variant = resFrom.get(str(dicProperty["name"]))
			if varValue is Dictionary:
				varValue = (varValue as Dictionary).duplicate(true)
			elif varValue is Array:
				varValue = (varValue as Array).duplicate(true)
			resOut.set(str(dicProperty["name"]), varValue)
	return resOut


static func _recipe_in(scnFound: PackedScene) -> CharacterRecipe:
	var staFound: SceneState = scnFound.get_state()
	if staFound.get_node_count() == 0:
		return null
	for intI: int in range(staFound.get_node_property_count(0)):
		if staFound.get_node_property_name(0, intI) == &"resRecipe":
			return staFound.get_node_property_value(0, intI) as CharacterRecipe
	return null


## Whether saving would overwrite a scene that wasn't made in the tab.
static func is_somebody_elses(strId: String) -> bool:
	var strPath: String = scene_path(strId)
	if not FileAccess.file_exists(strPath):
		return false
	var scnThere: PackedScene = ResourceLoader.load(strPath) as PackedScene
	return scnThere == null or _recipe_in(scnThere) == null


## Writes the scene the game loads. "" when it went well, or what went wrong.
static func save(strId: String, resRecipe: CharacterRecipe) -> String:
	if is_somebody_elses(strId):
		return "%s is a scene that wasn't made here, so it is left alone. Move or rename it, then save again." % scene_path(strId)
	var nodRoot: CharacterModel = CharacterModel.new()
	nodRoot.name = strId.get_file().to_pascal_case()
	nodRoot.resRecipe = copy_of(resRecipe)
	var scnOut: PackedScene = PackedScene.new()
	var intError: Error = scnOut.pack(nodRoot)
	nodRoot.free()
	if intError == OK:
		DirAccess.make_dir_recursive_absolute(scene_path(strId).get_base_dir())
		intError = _write(scnOut, scene_path(strId))
	if intError != OK:
		return "Saving failed: %s" % error_string(intError)
	# The one in memory too, or the editor would go on with the old one.
	ResourceLoader.load(scene_path(strId), "", ResourceLoader.CACHE_MODE_REPLACE)
	# Another file may have been picked for it in the Models dock.
	var dicEntry: Dictionary = ModelOverride.get_entry(strId)
	if str(dicEntry["scene"]) != "":
		dicEntry["scene"] = ""
		ModelOverride.set_entry(strId, dicEntry)
	ModelOverride.read_again()
	return ""


static func materials_folder() -> String:
	return ModelOverride.get_folder().path_join("materials")


## Gives a new material a file of its own, so that other characters can use it too. One that is inside another file stays there, and a copy is kept.
## Null if that failed.
static func keep_material(matNew: Material, strName: String) -> Material:
	var matOut: Material = matNew.duplicate() as Material if matNew.resource_path != "" else matNew
	var strPlain: String = strName.validate_filename().replace(",", "").replace(" ", "_")
	var strTo: String = materials_folder().path_join(strPlain + ".tres")
	var intSame: int = 1
	while FileAccess.file_exists(strTo) or ResourceLoader.has_cached(strTo):
		intSame += 1
		strTo = materials_folder().path_join("%s_%d.tres" % [strPlain, intSame])
	DirAccess.make_dir_recursive_absolute(materials_folder())
	if _write(matOut, strTo) != OK:
		return null
	matOut.take_over_path(strTo)
	return matOut


## Made somewhere else first, and only then put in its place. Written there directly, Godot reads the file it is still writing when it doesn't know it yet,
## and prints "Parse Error" for a file that is fine.
static func _write(resOut: Resource, strTo: String) -> Error:
	var strHalfway: String = "%s.%s" % [STR_HALFWAY, strTo.get_extension()]
	var intId: int = ResourceLoader.get_resource_uid(strTo) if FileAccess.file_exists(strTo) else ResourceUID.INVALID_ID
	if intId == ResourceUID.INVALID_ID:
		intId = ResourceUID.create_id()
	var intError: Error = ResourceSaver.save(resOut, strHalfway)
	if intError == OK:
		intError = DirAccess.copy_absolute(strHalfway, strTo)
	if intError == OK:
		intError = ResourceSaver.set_uid(strTo, intId) # Godot gives ids only to files in the project.
	if FileAccess.file_exists(strHalfway):
		DirAccess.remove_absolute(strHalfway)
	return intError


## Copies a file in, unless it is in the models folder already. The path it has there, or "" if that failed. A .gltf brings the files it points at.
static func bring_in(strFrom: String, strId: String) -> String:
	var strHome: String = ProjectSettings.globalize_path(ModelOverride.get_folder()).simplify_path() + "/"
	var strReal: String = ProjectSettings.globalize_path(strFrom).simplify_path()
	if strReal.begins_with(strHome):
		return ModelOverride.get_folder().path_join(strReal.trim_prefix(strHome))
	if strReal.get_extension().to_lower() in ["tscn", "scn", "tres", "res", "material"]:
		return strFrom if strFrom.begins_with("res://") else ProjectSettings.localize_path(strReal) # Would lose what it points at; used where it is.
	var strTo: String = folder_for(strId).path_join(strReal.get_file())
	DirAccess.make_dir_recursive_absolute(strTo.get_base_dir())
	if DirAccess.copy_absolute(strReal, strTo) != OK:
		return ""
	if strReal.get_extension().to_lower() == "gltf":
		_bring_its_files(strReal, strTo.get_base_dir())
	return strTo


static func _bring_its_files(strGltf: String, strTo: String) -> void:
	var varAll: Variant = JSON.parse_string(FileAccess.get_file_as_string(strGltf))
	if not varAll is Dictionary:
		return
	for strKind: String in ["buffers", "images"]:
		for varOne: Variant in (varAll as Dictionary).get(strKind, []):
			var strUri: String = str((varOne as Dictionary).get("uri", "")).uri_decode()
			if strUri == "" or strUri.begins_with("data:") or strUri.is_absolute_path() or strUri.contains(".."):
				continue
			DirAccess.make_dir_recursive_absolute(strTo.path_join(strUri).get_base_dir())
			DirAccess.copy_absolute(strGltf.get_base_dir().path_join(strUri), strTo.path_join(strUri))
