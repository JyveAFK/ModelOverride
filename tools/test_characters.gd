extends SceneTree
## Headless test of the Characters tab's parts and of the tab itself, with a stick person made here: finding bones, the checks and their fixes, the saved
## scene, gear, and a new export. Uses a throwaway folder in the project and puts this machine's settings back afterwards.
## godot --headless --path . -s tools/test_characters.gd

const STR_FOLDER: String = "res://zz_test_characters"
const STR_ID: String = "people/hero"
## Name -> [the bone above it, where it is]. Names as Mixamo has them.
const DIC_BONES: Dictionary[String, Array] = {
	"Hips": ["", Vector3(0, 1.0, 0)], "Spine": ["Hips", Vector3(0, 1.1, 0)], "Spine2": ["Spine", Vector3(0, 1.3, 0)], "Neck": ["Spine2", Vector3(0, 1.5, 0)], "Head": ["Neck", Vector3(0, 1.6, 0)],
	"LeftArm": ["Spine2", Vector3(0.2, 1.4, 0)], "LeftForeArm": ["LeftArm", Vector3(0.45, 1.4, 0)], "LeftHand": ["LeftForeArm", Vector3(0.7, 1.4, 0)],
	"RightArm": ["Spine2", Vector3(-0.2, 1.4, 0)], "RightForeArm": ["RightArm", Vector3(-0.45, 1.4, 0)], "RightHand": ["RightForeArm", Vector3(-0.7, 1.4, 0)],
	"LeftUpLeg": ["Hips", Vector3(0.1, 0.95, 0)], "LeftLeg": ["LeftUpLeg", Vector3(0.1, 0.5, 0)], "LeftFoot": ["LeftLeg", Vector3(0.1, 0.1, 0)],
	"RightUpLeg": ["Hips", Vector3(-0.1, 0.95, 0)], "RightLeg": ["RightUpLeg", Vector3(-0.1, 0.5, 0)], "RightFoot": ["RightLeg", Vector3(-0.1, 0.1, 0)],
}

var intFailed: int = 0
var intPassed: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var bolHadSettings: bool = FileAccess.file_exists(ModelOverride.STR_SETTINGS_PATH)
	var pckSettings: PackedByteArray = FileAccess.get_file_as_bytes(ModelOverride.STR_SETTINGS_PATH) if bolHadSettings else PackedByteArray()
	_clear(STR_FOLDER)
	ModelOverride.set_enabled(true)
	ModelOverride.set_other_folder(true, STR_FOLDER)
	ModelOverride.make_folders()
	_check_names()
	await _check_whole_way()
	if bolHadSettings:
		var filOut: FileAccess = FileAccess.open(ModelOverride.STR_SETTINGS_PATH, FileAccess.WRITE)
		filOut.store_buffer(pckSettings)
		filOut.close()
	else:
		DirAccess.remove_absolute(ModelOverride.STR_SETTINGS_PATH)
	ModelOverride.read_again()
	_clear(STR_FOLDER)
	print("[test_characters] %d passed, %d failed" % [intPassed, intFailed])
	quit(1 if intFailed > 0 else 0)


func _check(bolOk: bool, strWhat: String) -> void:
	print("[test_characters] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	intPassed += int(bolOk)
	intFailed += int(not bolOk)


func _check_names() -> void:
	var dicRigs: Dictionary[String, Array] = {
		"Mixamo": ["mixamorig:Hips", "mixamorig:Spine", "mixamorig:Head", "mixamorig:LeftShoulder", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand", "mixamorig:LeftUpLeg", "mixamorig:LeftLeg", "mixamorig:LeftFoot",
			"mixamorig:RightShoulder", "mixamorig:RightArm", "mixamorig:RightForeArm", "mixamorig:RightHand", "mixamorig:RightUpLeg", "mixamorig:RightLeg", "mixamorig:RightFoot"],
		"Unreal": ["pelvis", "spine_01", "head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "thigh_l", "calf_l", "foot_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_r", "calf_r", "foot_r"],
		"Blender": ["DEF-hips", "DEF-spine", "DEF-head", "DEF-shoulder.L", "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", "DEF-thigh.L", "DEF-shin.L", "DEF-foot.L",
			"DEF-shoulder.R", "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R", "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"],
		"Godot": ["Hips", "Spine", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
			"RightUpperLeg", "RightLowerLeg", "RightFoot"],
		"3ds Max": ["Bip001 Pelvis", "Bip001 Spine", "Bip001 Head", "Bip001 L Clavicle", "Bip001 L UpperArm", "Bip001 L Forearm", "Bip001 L Hand", "Bip001 L Thigh", "Bip001 L Calf", "Bip001 L Foot",
			"Bip001 R Clavicle", "Bip001 R UpperArm", "Bip001 R Forearm", "Bip001 R Hand", "Bip001 R Thigh", "Bip001 R Calf", "Bip001 R Foot"],
	}
	for strRig: String in dicRigs:
		var nodBones: Skeleton3D = Skeleton3D.new()
		for strBone: String in dicRigs[strRig]:
			nodBones.add_bone(strBone.replace(":", "_") if strRig == "Mixamo" else strBone)
		var dicFound: Dictionary[String, String] = CharacterBones.match_bones(nodBones)
		_check(CharacterBones.missing(nodBones, dicFound).is_empty(), "%s bones are found (missing: %s)" % [strRig, CharacterBones.missing(nodBones, dicFound)])
		_check(nodBones.find_bone(dicFound.get("LeftUpperArm", "")) == 4 and nodBones.find_bone(dicFound.get("LeftShoulder", "")) == 3 and nodBones.find_bone(dicFound.get("LeftLowerLeg", "")) == 8,
				"%s bones are the right ones" % strRig)
		nodBones.free()
	var nodOdd: Skeleton3D = Skeleton3D.new()
	for strBone: String in ["LeftShoulder", "Odd", "LeftLowerArm"]:
		nodOdd.add_bone(strBone)
		nodOdd.set_bone_parent(nodOdd.get_bone_count() - 1, nodOdd.get_bone_count() - 2)
	_check(not CharacterBones.match_bones(nodOdd).has("LeftUpperArm"), "a shoulder isn't taken for an upper arm with an odd name")
	nodOdd.free()


func _check_whole_way() -> void:
	var strModel: String = STR_FOLDER + "/characters/Teams.tscn"
	_save_person(strModel, false)
	var resRecipe: CharacterRecipe = CharacterFiles.start(load(strModel) as PackedScene, "")
	var dicWants: Dictionary = CharacterList.DIC_DEFAULTS.duplicate()
	dicWants["weapon"] = true
	var nodWho: CharacterModel = _built(resRecipe)
	var arrFound: Array[CharacterChecks.Finding] = CharacterChecks.look_over(nodWho, STR_ID, dicWants)
	for objOne: CharacterChecks.Finding in arrFound:
		print("    ", objOne.strText)
	_check(_about(arrFound, CharacterChecks.Fix.HANG).any(func(strPart: String) -> bool: return strPart.ends_with("Backpack")), "a loose backpack is noticed")
	_check(not _about(arrFound, CharacterChecks.Fix.HANG).any(func(strPart: String) -> bool: return strPart.ends_with("Body")), "the body is not called loose")
	_check(_about(arrFound, CharacterChecks.Fix.HIDE).size() == 1, "a rifle of its own is noticed, and the holster isn't one")
	_check(not arrFound.any(func(objOne: CharacterChecks.Finding) -> bool: return objOne.strText.to_lower().contains("material")), "nothing is said about a material that is still to be set")
	_check(absf(CharacterChecks.tall(nodWho) - 1.8) < 0.02, "1.8 m tall (%.2f)" % CharacterChecks.tall(nodWho))

	# The fixes.
	var strPack: String = _part(nodWho, "Backpack")
	var vc3Rest: Vector3 = _middle(nodWho, strPack)
	for strPart: String in _about(arrFound, CharacterChecks.Fix.HANG):
		resRecipe.dicHangs[strPart] = CharacterBones.guess_hook(nodWho.dicParts[strPart], nodWho, nodWho.nodSkeleton, resRecipe.dicBones)
	_check(resRecipe.dicHangs[strPack] == "Spine2", "a backpack belongs on the chest (%s)" % resRecipe.dicHangs[strPack])
	resRecipe.arrHidden.append(_part(nodWho, "Rifle"))
	var matNew: StandardMaterial3D = StandardMaterial3D.new()
	matNew.resource_name = "Mine"
	matNew.albedo_color = Color.RED
	resRecipe.dicLooks["White"] = {"tint": Color.BLUE}
	resRecipe.dicSlots[strPack] = "pack"
	resRecipe.arrAdded.append({"name": "Hat", "scene": _hat(), "slot": "head", "bone": "Head", "at": Vector3(0, 0.2, 0), "turn": Vector3.ZERO, "size": 2.0})
	resRecipe.fltArmsOut = 0.5
	nodWho.free()
	_check(CharacterFiles.save(STR_ID, resRecipe) == "", "saves")
	_check(ModelOverride.describe(STR_ID).begins_with("by name: scenes/people/hero.tscn"), "the game finds it (%s)" % ModelOverride.describe(STR_ID))

	# As the game gets it: before it is in the tree.
	var nodGot: CharacterModel = ModelOverride.instantiate_override(STR_ID) as CharacterModel
	_check(nodGot != null and nodGot.nodSkeleton != null, "it is there as soon as it is instantiated")
	if nodGot == null:
		return
	_check(CharacterChecks.count_problems(CharacterChecks.look_over(nodGot, STR_ID, dicWants)) == 0, "nothing is wrong with it any more")
	_check(_middle(nodGot, strPack).distance_to(vc3Rest) < 0.001, "the backpack is where it was at rest")
	_check((nodGot.nodSkeleton.get_meta(CharacterModel.META_BONES) as Dictionary)["LeftUpperArm"] == "LeftArm", "it says which bone is which")
	_check(is_equal_approx(float(nodGot.get_meta(CharacterModel.META_ARMS_OUT)), 0.5), "and how far out the arms are")
	_check((nodGot.dicParts[_part(nodGot, "Body")].get_active_material(0) as BaseMaterial3D).albedo_color == Color.BLUE, "its material is changed")
	var nodHat: Node3D = nodGot.dicAddedNodes["Hat"][0]
	root.add_child(nodGot)
	await process_frame
	_check(nodHat.global_position.distance_to(Vector3(0, 1.8, 0)) < 0.001 and is_equal_approx(nodHat.global_basis.get_scale().x, 2.0), "the hat is on the head, twice the size (%s)" % nodHat.global_position)
	nodGot.nodSkeleton.set_bone_pose_position(nodGot.nodSkeleton.find_bone("Hips"), Vector3(0, 0.2, 0))
	await process_frame
	await process_frame
	_check(nodHat.global_position.distance_to(Vector3(0, 1.0, 0)) < 0.001, "the hat goes along with the body (%s)" % nodHat.global_position)
	_check(absf(nodGot.dicParts[strPack].global_position.y - 0.5) < 0.001, "and so does the backpack (%s)" % nodGot.dicParts[strPack].global_position)
	_check(",".join(nodGot.get_slots()) == "pack,head", "gear slots: %s" % [nodGot.get_slots()])
	nodGot.wear("pack", "")
	nodGot.wear("head", "")
	_check(not nodGot.dicParts[strPack].visible and not nodHat.visible, "gear comes off")
	nodGot.wear("head", "Hat")
	_check(nodHat.visible, "and on again")
	nodGot.free()

	_check_bodies(resRecipe)

	# Opened again, everything is as it was set; and a change isn't seen by the game before it is saved.
	var resAgain: CharacterRecipe = CharacterFiles.open(STR_ID)
	_check(resAgain != null and resAgain.dicHangs == resRecipe.dicHangs and resAgain.arrAdded.size() == 1 and resAgain.dicLooks.has("White"), "opened again, it is as it was set")
	resAgain.arrAdded[0]["size"] = 9.0
	_check(CharacterFiles.open(STR_ID).arrAdded[0]["size"] == 2.0, "changes stay out of the saved one")

	# A new export with the backpack on the skeleton, and bones of other names.
	_save_person(STR_FOLDER + "/characters/New.tscn", true)
	CharacterFiles.set_source(resAgain, load(STR_FOLDER + "/characters/New.tscn") as PackedScene)
	_check(not resAgain.dicBones.has("LeftUpperArm"), "a bone with an odd name is not guessed")
	nodWho = _built(resAgain)
	arrFound = CharacterChecks.look_over(nodWho, STR_ID, dicWants)
	_check(_about(arrFound, CharacterChecks.Fix.BONES).size() == 1 and arrFound.any(func(objOne: CharacterChecks.Finding) -> bool: return objOne.strText.contains("left upper arm")), "it is named as missing")
	nodWho.free()

	# Somebody's own scene is left alone.
	_save_person(CharacterFiles.scene_path("people/own"), false)
	_check(CharacterFiles.save("people/own", resAgain) != "", "a scene not made here isn't overwritten")
	await _check_tab()


## Blend shapes: limits for everybody and for a class, and bodies that stay the same.
func _check_bodies(resFrom: CharacterRecipe) -> void:
	var resRecipe: CharacterRecipe = CharacterFiles.copy_of(resFrom)
	var nodPlain: CharacterModel = _built(resRecipe)
	_check(CharacterShapes.count(nodPlain) == ({"big": 2, "smile": 1} as Dictionary[String, int]), "blend shapes are found (%s)" % CharacterShapes.count(nodPlain))
	_check(nodPlain.dicBody.is_empty(), "without limits nothing is done with them")
	nodPlain.free()
	_check(CharacterShapes.of_body({"big": 8, "thin": 4, "smile": 1} as Dictionary[String, int]) == (["big", "thin"] as Array[String]), "those of the body are told from those of a face")
	resRecipe.dicShapes = {"big": Vector2(0.2, 0.4)}
	resRecipe.dicClasses = {"Heavy": {"big": Vector2(0.9, 1.0)}, "Scout": {}}
	resRecipe.dicMembers = {"Ann": {"class": "Heavy"}, "Bob": {"class": "Scout"}}
	_check(CharacterFiles.save("people/bodies", resRecipe) == "", "saves with limits")
	var bolWithin: bool = true
	var dicSeen: Dictionary[float, bool] = {}
	for intI: int in range(20):
		var nodOne: CharacterModel = ModelOverride.instantiate_override("people/bodies") as CharacterModel
		var fltBig: float = _shape(nodOne, "Body", "big")
		bolWithin = bolWithin and fltBig >= 0.2 and fltBig <= 0.4 and is_equal_approx(fltBig, _shape(nodOne, "Backpack", "big"))
		dicSeen[fltBig] = true
		nodOne.be_random("Heavy")
		bolWithin = bolWithin and _shape(nodOne, "Body", "big") >= 0.9 and _shape(nodOne, "Body", "smile") == 0.0
		nodOne.free()
	_check(bolWithin, "everybody is within the limits, the same on every part")
	_check(dicSeen.size() > 15, "and they differ (%d of 20)" % dicSeen.size())
	var arrBig: Array[float] = []
	for strMember: String in ["Ann", "Ann", "Bob"]:
		var nodOne: CharacterModel = ModelOverride.instantiate_override("people/bodies") as CharacterModel
		nodOne.be(strMember)
		arrBig.append(_shape(nodOne, "Body", "big"))
		nodOne.free()
	_check(arrBig[0] == arrBig[1] and arrBig[0] >= 0.9, "somebody with a name keeps the body of their class")
	_check(arrBig[2] >= 0.2 and arrBig[2] <= 0.4, "a class without limits of its own has everybody's")
	resRecipe.dicMembers["Ann"]["body"] = 7
	_check(not is_equal_approx(resRecipe.body("Heavy", resRecipe.seed_of("Ann"))["big"], arrBig[0]), "and gets another one when asked")


static func _shape(nodWho: CharacterModel, strEnd: String, strShape: String) -> float:
	var nodPart: MeshInstance3D = nodWho.dicParts[_part(nodWho, strEnd)]
	return nodPart.get_blend_shape_value(nodPart.find_blend_shape_by_name(strShape))


## The tab itself, with the list of the demo.
func _check_tab() -> void:
	var nodTab: CharactersTab = CharactersTab.new()
	root.add_child(nodTab)
	await process_frame
	_check(nodTab.dicList.has("demo/person"), "the tab lists the demo's person (%s)" % [nodTab.dicList.keys()])
	_check(nodTab.state_of("demo/person")[0] == "placeholder", "who has no model yet")
	nodTab.pick("demo/person")
	await nodTab.use_file(STR_FOLDER + "/characters/Teams.tscn")
	await process_frame
	_check(str(nodTab.state_of("demo/person")[0]).ends_with("problems"), "a model of any name goes in: %s" % nodTab.state_of("demo/person")[0])
	for intTry: int in range(12):
		var arrFound: Array[CharacterChecks.Finding] = CharacterChecks.look_over(nodTab.nodPreview.nodWho, "demo/person", nodTab.dicList["demo/person"])
		var arrToFix: Array[CharacterChecks.Finding] = arrFound.filter(func(objOne: CharacterChecks.Finding) -> bool:
			return objOne.enmFix in [CharacterChecks.Fix.HANG, CharacterChecks.Fix.HIDE, CharacterChecks.Fix.SIZE])
		if arrToFix.is_empty():
			break
		_check(nodTab.fix_name(arrToFix[0]) != "", "button: %s" % nodTab.fix_name(arrToFix[0]))
		nodTab.fix(arrToFix[0])
		await process_frame
	await _check_materials(nodTab)
	nodTab.set_look("White", "tint", Color.GREEN)
	await process_frame
	_check(nodTab.state_of("demo/person")[0] == "ready", "the buttons fix them all: %s" % nodTab.state_of("demo/person")[0])
	nodTab.set_limits("big", Vector2(0.1, 0.1))
	nodTab.pick_class("Heavy")
	nodTab.set_limits("big", Vector2(1.0, 1.0))
	nodTab.changed()
	await process_frame
	_check(is_equal_approx(_shape(nodTab.nodPreview.nodWho, "Body", "big"), 1.0), "the class picked is shown with its limits")
	nodTab.set_member("Bob", "class", "Scout")
	await process_frame
	_check(is_equal_approx(_shape(nodTab.nodPreview.nodWho, "Body", "big"), 0.1), "and then whoever was given a class")
	_check(nodTab.save_picked() and nodTab.dicChanged.is_empty(), "and it is saved")
	_check(ModelOverride.has_override("demo/person"), "for the game to find")
	nodTab.queue_free()
	await process_frame


## Ready-made materials: for one look, and for all of them.
func _check_materials(nodTab: CharactersTab) -> void:
	var matReady: StandardMaterial3D = StandardMaterial3D.new()
	matReady.albedo_color = Color.ORANGE
	var strReady: String = STR_FOLDER + "/materials/ready.tres"
	ResourceSaver.save(matReady, strReady)
	nodTab.set_look("White", "tint", Color.BLUE)
	nodTab.put_material(load(strReady) as Material, ["White"] as Array[String])
	await process_frame
	var dicNow: Dictionary[String, Material] = CharacterChecks.looks(nodTab.nodPreview.nodWho)
	_check(dicNow["White"].resource_path == strReady, "a ready-made material is used as it is, without the colour set before")
	_check(dicNow["Grey"].resource_path != strReady, "and only where it was asked for")
	_check(_labels(nodTab).count("ready.tres") == 1 and _labels(nodTab).count("<empty>") == 2, "its box has it, the others are empty (%s)" % [_labels(nodTab).slice(0, 12)])

	# New ones, which have no file yet.
	nodTab.put_material(ORMMaterial3D.new(), ["Grey"] as Array[String])
	await process_frame
	var matOrm: Material = nodTab.recipe().dicLooks["Grey"]["material"]
	_check(matOrm is ORMMaterial3D and matOrm.resource_path == CharacterFiles.materials_folder() + "/Grey.tres" and FileAccess.file_exists(matOrm.resource_path), "a new one gets a file of its own (%s)" % matOrm.resource_path)
	nodTab.set_look("Grey", "orm", PlaceholderTexture2D.new())
	await process_frame
	_check((CharacterChecks.looks(nodTab.nodPreview.nodWho)["Grey"] as ORMMaterial3D).orm_texture != null and matOrm.get("orm_texture") == null, "a picture on top of it leaves the file alone")
	nodTab.put_material(ORMMaterial3D.new(), ["Grey"] as Array[String])
	_check(nodTab.recipe().dicLooks["Grey"]["material"].resource_path.ends_with("/Grey_2.tres"), "and the next one doesn't overwrite it")
	var shdPlain: Shader = Shader.new()
	shdPlain.code = "shader_type spatial;"
	var matShader: ShaderMaterial = ShaderMaterial.new()
	matShader.shader = shdPlain
	nodTab.put_material(matShader, dicNow.keys() as Array[String])
	await process_frame
	var strShader: String = matShader.resource_path
	dicNow = CharacterChecks.looks(nodTab.nodPreview.nodWho)
	_check(dicNow.size() > 1 and dicNow.values().all(func(matOne: Material) -> bool: return matOne == matShader), "one material goes on all %d, a shader too" % dicNow.size())
	_check(nodTab.lblSaid.text.contains("all %d" % dicNow.size()), "and it says so: %s" % nodTab.lblSaid.text)
	_check(_labels(nodTab).count(strShader.get_file()) == dicNow.size() + 1, "the box for all has it as well")

	# Edited in the Inspector.
	_check(nodTab.save_picked() and nodTab.dicChanged.is_empty(), "saves")
	matShader.render_priority = 5
	nodTab.material_edited(matReady)
	_check(nodTab.dicChanged.is_empty(), "a material of somebody else is none of its business")
	nodTab.material_edited(matShader)
	_check(nodTab.dicChanged.has("demo/person"), "one that is used here is to be saved")
	_check(nodTab.save_picked() and FileAccess.get_file_as_string(strShader).contains("render_priority = 5"), "and is saved along with the character")
	_check(nodTab.save_picked(), "saves with materials")
	# Whether the id stays when it is saved again can only be seen in the editor: Godot doesn't read ids from files outside it.
	_check(FileAccess.get_file_as_string(CharacterFiles.scene_path("demo/person")).get_slice("\n", 0).contains("uid=\"uid://"), "and the scene has an id")
	_check(not FileAccess.file_exists(CharacterFiles.STR_HALFWAY), "nothing is left lying about")
	_check(CharacterFiles.open("demo/person").dicLooks["Grey"]["material"].resource_path == strShader, "the saved scene points at the material")
	nodTab.ask_picture("White", "albedo")
	_check(nodTab.fdlProject.visible and nodTab.fdlProject.access == FileDialog.ACCESS_RESOURCES, "pictures are asked for in the project")
	nodTab.fdlProject.hide()
	nodTab.fdlProject.file_selected.emit(strShader)
	_check(nodTab.lblSaid.text.contains("isn't a picture"), "something else is refused")
	nodTab.put_material(null, dicNow.keys() as Array[String])
	await process_frame
	_check(nodTab.recipe().dicLooks.is_empty() and CharacterChecks.looks(nodTab.nodPreview.nodWho)["Grey"].resource_name == "Grey", "cleared, the model's own are back")


static func _labels(nodTab: CharactersTab) -> Array:
	return nodTab.vbxForm.find_children("*", "Label", true, false).map(func(nodOne: Node) -> String: return (nodOne as Label).text)


# ---------------------------------------------------------------- the stick person

func _built(resRecipe: CharacterRecipe) -> CharacterModel:
	var nodOut: CharacterModel = CharacterModel.new()
	nodOut.resRecipe = resRecipe
	nodOut.build()
	return nodOut


static func _about(arrFound: Array[CharacterChecks.Finding], enmFix: CharacterChecks.Fix) -> Array[String]:
	var arrOut: Array[String] = []
	for objOne: CharacterChecks.Finding in arrFound:
		if objOne.enmFix == enmFix:
			arrOut.append(objOne.strAbout)
	return arrOut


static func _part(nodWho: CharacterModel, strEnd: String) -> String:
	for strPart: String in nodWho.dicParts:
		if strPart.ends_with(strEnd):
			return strPart
	return ""


static func _middle(nodWho: CharacterModel, strPart: String) -> Vector3:
	var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
	var trnPart: Transform3D = CharacterBones.at_rest(nodPart, nodWho)
	var nodHook: BoneAttachment3D = nodPart.get_parent() as BoneAttachment3D
	if nodHook != null: # Out of the tree it isn't on its bone yet.
		trnPart = CharacterBones.within(nodWho.nodSkeleton, nodWho) * nodWho.nodSkeleton.get_bone_global_rest(nodWho.nodSkeleton.find_bone(nodHook.bone_name)) * nodPart.transform
	return trnPart * nodPart.mesh.get_aabb().get_center()


func _save_person(strPath: String, bolOdd: bool) -> void:
	var nodRoot: Node3D = Node3D.new()
	nodRoot.name = "Teams"
	var nodBones: Skeleton3D = Skeleton3D.new()
	nodBones.name = "Skeleton3D"
	nodRoot.add_child(nodBones)
	for strBone: String in DIC_BONES:
		var intBone: int = nodBones.add_bone("Arm of the left" if bolOdd and strBone == "LeftArm" else strBone)
		var strUp: String = DIC_BONES[strBone][0]
		var vc3Up: Vector3 = Vector3.ZERO
		if strUp != "":
			nodBones.set_bone_parent(intBone, DIC_BONES.keys().find(strUp))
			vc3Up = DIC_BONES[strUp][1]
		nodBones.set_bone_rest(intBone, Transform3D(Basis.IDENTITY, (DIC_BONES[strBone][1] as Vector3) - vc3Up))
	nodBones.reset_bone_poses()
	var matWhite: StandardMaterial3D = StandardMaterial3D.new()
	matWhite.resource_name = "White"
	var matGrey: StandardMaterial3D = StandardMaterial3D.new()
	matGrey.resource_name = "Grey"
	matGrey.albedo_color = Color(0.3, 0.3, 0.3)
	# The body: a box for every bone, all in one mesh that bends.
	var surBody: SurfaceTool = SurfaceTool.new()
	surBody.begin(Mesh.PRIMITIVE_TRIANGLES)
	for intBone: int in range(nodBones.get_bone_count()):
		var vc3At: Vector3 = nodBones.get_bone_global_rest(intBone).origin
		var mshBox: BoxMesh = BoxMesh.new()
		mshBox.size = Vector3(0.1, 0.2, 0.1)
		if vc3At.y > 1.55:
			vc3At.y = 1.7
		var arrBox: Array = mshBox.get_mesh_arrays()
		for intCorner: int in arrBox[Mesh.ARRAY_INDEX]:
			surBody.set_bones(PackedInt32Array([intBone, 0, 0, 0]))
			surBody.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
			surBody.set_normal(arrBox[Mesh.ARRAY_NORMAL][intCorner])
			surBody.add_vertex((arrBox[Mesh.ARRAY_VERTEX][intCorner] as Vector3) + vc3At)
	surBody.set_material(matWhite)
	var nodBody: MeshInstance3D = MeshInstance3D.new()
	nodBody.name = "Body"
	nodBody.mesh = _with_shapes(surBody.commit_to_arrays(), ["big", "smile"], matWhite)
	nodBones.add_child(nodBody)
	nodBody.skin = nodBones.create_skin_from_rest_transforms()
	nodBody.skeleton = NodePath("..")
	for strPart: String in ["Backpack", "Rifle", "Gun_Holster"]:
		var nodPart: MeshInstance3D = MeshInstance3D.new()
		nodPart.name = strPart
		var mshPart: BoxMesh = BoxMesh.new()
		mshPart.size = Vector3(0.2, 0.2, 0.1)
		mshPart.material = matGrey
		nodPart.mesh = _with_shapes(mshPart.get_mesh_arrays(), ["big"], matGrey) if strPart == "Backpack" else (mshPart as Mesh)
		nodPart.position = {"Backpack": Vector3(0, 1.3, -0.2), "Rifle": Vector3(-0.7, 1.4, 0), "Gun_Holster": Vector3(0.15, 0.8, 0)}[strPart]
		nodRoot.add_child(nodPart)
	for nodOne: Node in nodRoot.find_children("*", "", true, false):
		nodOne.owner = nodRoot
	_save(nodRoot, strPath)


## The same mesh with blend shapes, each of which makes it half as wide again.
static func _with_shapes(arrMesh: Array, arrShapes: Array[String], matLook: Material) -> ArrayMesh:
	var mshOut: ArrayMesh = ArrayMesh.new()
	var arrAll: Array[Array] = []
	for strShape: String in arrShapes:
		mshOut.add_blend_shape(strShape)
		var arrOne: Array = []
		arrOne.resize(Mesh.ARRAY_TANGENT + 1)
		var pckWide: PackedVector3Array = (arrMesh[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		for intI: int in range(pckWide.size()):
			pckWide[intI].x *= 1.5
		arrOne[Mesh.ARRAY_VERTEX] = pckWide
		arrOne[Mesh.ARRAY_NORMAL] = arrMesh[Mesh.ARRAY_NORMAL]
		arrOne[Mesh.ARRAY_TANGENT] = arrMesh[Mesh.ARRAY_TANGENT]
		arrAll.append(arrOne)
	mshOut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh, arrAll)
	mshOut.surface_set_material(0, matLook)
	return mshOut


func _hat() -> PackedScene:
	var nodHat: MeshInstance3D = MeshInstance3D.new()
	nodHat.name = "Hat"
	nodHat.mesh = BoxMesh.new()
	_save(nodHat, STR_FOLDER + "/characters/hat.tscn")
	return load(STR_FOLDER + "/characters/hat.tscn") as PackedScene


static func _save(nodRoot: Node, strPath: String) -> void:
	DirAccess.make_dir_recursive_absolute(strPath.get_base_dir())
	var scnOut: PackedScene = PackedScene.new()
	scnOut.pack(nodRoot)
	ResourceSaver.save(scnOut, strPath)
	nodRoot.free()


static func _clear(strFolder: String) -> void:
	if not DirAccess.dir_exists_absolute(strFolder):
		return
	for strFile: String in DirAccess.get_files_at(strFolder):
		DirAccess.remove_absolute(strFolder.path_join(strFile))
	for strInside: String in DirAccess.get_directories_at(strFolder):
		_clear(strFolder.path_join(strInside))
	DirAccess.remove_absolute(strFolder)
