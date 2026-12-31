@tool
class_name CharacterChecks
extends RefCounted
## Looks a character over as the game will get it, and says in plain words what is right and what isn't. The Characters tab shows the list and has a button
## for each fix. Changes nothing.

enum Level { GOOD, NOTE, PROBLEM }
enum Fix { NONE, BONES, HANG, HIDE, LOOK, SIZE, CLEAR_MAP, NEWER }

## Words in the names of parts that look like a weapon, and in those that only have to do with one.
const ARR_WEAPONS: Array[String] = ["rifle", "gun", "pistol", "weapon", "sword", "smg"]
const ARR_NO_WEAPONS: Array[String] = ["holster", "sling", "belt", "gunner"]
const VC2_USUAL_TALL: Vector2 = Vector2(1.4, 2.3)


class Finding:
	var enmLevel: Level = Level.GOOD
	var strText: String = ""
	var enmFix: Fix = Fix.NONE
	## What the fix is about: a part or a material.
	var strAbout: String = ""


	func _init(enmNewLevel: Level, strNewText: String, enmNewFix: Fix = Fix.NONE, strNewAbout: String = "") -> void:
		enmLevel = enmNewLevel
		strText = strNewText
		enmFix = enmNewFix
		strAbout = strNewAbout


## nodWho: built. dicWants: its entry in CharacterList.
static func look_over(nodWho: CharacterModel, strId: String, dicWants: Dictionary) -> Array[Finding]:
	var arrOut: Array[Finding] = []
	var resRecipe: CharacterRecipe = nodWho.resRecipe
	if nodWho.nodModel == null:
		arrOut.append(Finding.new(Level.PROBLEM, "The model can't be opened."))
		return arrOut
	if resRecipe.strOrigin != "" and FileAccess.file_exists(resRecipe.strOrigin) \
			and FileAccess.get_modified_time(resRecipe.strOrigin) > FileAccess.get_modified_time(resRecipe.scnSource.resource_path):
		arrOut.append(Finding.new(Level.NOTE, "There is a newer export of it: %s" % resRecipe.strOrigin.get_file(), Fix.NEWER))
	if nodWho.dicParts.is_empty():
		arrOut.append(Finding.new(Level.PROBLEM, "There are no meshes in it, so nothing would be seen."))
	if dicWants.get("skeleton", true):
		_bones(arrOut, nodWho)
	_size(arrOut, nodWho)
	_looks(arrOut, nodWho)
	if dicWants.get("weapon", false):
		for strPart: String in nodWho.dicParts:
			if _is_weapon(strPart.get_file()) and not strPart in resRecipe.arrHidden:
				arrOut.append(Finding.new(Level.PROBLEM, "\"%s\" looks like a weapon, and the game puts its own in the hands." % strPart.get_file(), Fix.HIDE, strPart))
	_map(arrOut, strId)
	return arrOut


static func count_problems(arrFindings: Array[Finding]) -> int:
	return arrFindings.filter(func(objOne: Finding) -> bool: return objOne.enmLevel == Level.PROBLEM).size()


static func _bones(arrOut: Array[Finding], nodWho: CharacterModel) -> void:
	if nodWho.nodSkeleton == null:
		arrOut.append(Finding.new(Level.PROBLEM, "It has no skeleton. In Blender, export the armature together with the meshes."))
		return
	var dicBones: Dictionary[String, String] = nodWho.resRecipe.dicBones
	var arrMissing: Array[String] = CharacterBones.missing(nodWho.nodSkeleton, dicBones)
	if arrMissing.is_empty():
		arrOut.append(Finding.new(Level.GOOD, "Skeleton: all the bones it needs are found."))
	else:
		var strNames: String = ", ".join(arrMissing.map(CharacterBones.in_words))
		arrOut.append(Finding.new(Level.PROBLEM, "Bones not found: %s. Pick them from its %d bones." % [strNames, nodWho.nodSkeleton.get_bone_count()], Fix.BONES))
	var intHips: int = nodWho.nodSkeleton.find_bone(dicBones.get("Hips", ""))
	if intHips < 0:
		return
	var bolLoose: bool = false
	for strPart: String in nodWho.dicParts:
		var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
		if not strPart in nodWho.resRecipe.arrHidden and not CharacterBones.follows(nodPart, nodWho.nodSkeleton, intHips):
			bolLoose = true
			arrOut.append(Finding.new(Level.PROBLEM, "\"%s\" doesn't follow the skeleton, so it would stay behind when the body moves." % strPart.get_file(), Fix.HANG, strPart))
	if not bolLoose:
		arrOut.append(Finding.new(Level.GOOD, "Every part follows the skeleton."))
	for strPart: String in nodWho.dicParts:
		var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
		var mshPart: ArrayMesh = nodPart.mesh as ArrayMesh
		if mshPart != null and range(mshPart.get_surface_count()).any(func(intI: int) -> bool: return mshPart.surface_get_format(intI) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS != 0):
			arrOut.append(Finding.new(Level.NOTE, "\"%s\" has more than 4 bones for some vertices, which is slower to draw. Blender can limit it: Weights, Limit Total." % strPart.get_file()))


## Metres from the lowest to the highest point of what is shown, standing at rest.
static func tall(nodWho: CharacterModel) -> float:
	var vc2Ends: Vector2 = Vector2(INF, -INF)
	for strPart: String in nodWho.dicParts:
		var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
		if strPart in nodWho.resRecipe.arrHidden or nodWho.resRecipe.dicHangs.has(strPart):
			continue
		var boxPart: AABB = CharacterBones.at_rest(nodPart, nodWho) * nodPart.mesh.get_aabb()
		vc2Ends = Vector2(minf(vc2Ends.x, boxPart.position.y), maxf(vc2Ends.y, boxPart.end.y))
	return maxf(vc2Ends.y - vc2Ends.x, 0.0) if vc2Ends.x < INF else 0.0


static func _size(arrOut: Array[Finding], nodWho: CharacterModel) -> void:
	var fltTall: float = tall(nodWho)
	if fltTall <= 0.0:
		return
	if fltTall < VC2_USUAL_TALL.x or fltTall > VC2_USUAL_TALL.y:
		arrOut.append(Finding.new(Level.PROBLEM, "It is %.2f m tall. A person is about 1.8 m." % fltTall, Fix.SIZE))
	else:
		arrOut.append(Finding.new(Level.GOOD, "Size: %.2f m tall." % fltTall))


## Every material's name -> how it looks now, for the parts that are not hidden.
static func looks(nodWho: CharacterModel) -> Dictionary[String, Material]:
	var dicOut: Dictionary[String, Material] = {}
	for strPart: String in nodWho.dicParts:
		var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
		if not strPart in nodWho.resRecipe.arrHidden:
			for intI: int in range(nodPart.mesh.get_surface_count()):
				dicOut[CharacterRecipe.look_name(nodPart, intI)] = nodPart.get_active_material(intI)
	return dicOut


## No picture on it, and as good as white: something got lost on the way.
static func is_blank(matLook: Material) -> bool:
	if matLook == null:
		return true
	var matBase: BaseMaterial3D = matLook as BaseMaterial3D
	return matBase != null and matBase.albedo_texture == null and not matBase.vertex_color_use_as_albedo and matBase.albedo_color.get_luminance() > 0.75 \
			and matBase.albedo_color.s < 0.1 and not matBase.emission_enabled


static func _looks(arrOut: Array[Finding], nodWho: CharacterModel) -> void:
	var dicLooks: Dictionary[String, Material] = looks(nodWho)
	var bolBlank: bool = false
	for strLook: String in dicLooks:
		if is_blank(dicLooks[strLook]) and not nodWho.resRecipe.dicLooks.has(strLook):
			bolBlank = true
			arrOut.append(Finding.new(Level.PROBLEM, "Material \"%s\" has no texture and shows plain white." % strLook, Fix.LOOK, strLook))
	if not bolBlank and not dicLooks.is_empty():
		arrOut.append(Finding.new(Level.GOOD, "Materials: %d, all with a texture or a colour." % dicLooks.size()))


static func _is_weapon(strPart: String) -> bool:
	var strPlain: String = strPart.to_lower()
	return ARR_WEAPONS.any(func(strWord: String) -> bool: return strPlain.contains(strWord)) and not ARR_NO_WEAPONS.any(func(strWord: String) -> bool: return strPlain.contains(strWord))


## What the Models dock has for the same id goes on top of all this.
static func _map(arrOut: Array[Finding], strId: String) -> void:
	var dicEntry: Dictionary = ModelOverride.get_entry(strId)
	if not bool(dicEntry["enabled"]) or not ModelOverride.is_enabled():
		arrOut.append(Finding.new(Level.PROBLEM, "Your models are switched off in the Models dock, so the game shows the placeholder."))
	for strKey: String in ["material", "particles", "scale", "offset", "rotation"]:
		if dicEntry[strKey] != ModelOverride.DIC_ENTRY_DEFAULTS[strKey]:
			arrOut.append(Finding.new(Level.PROBLEM, "The Models dock also changes its %s, on top of what is set here." % strKey, Fix.CLEAR_MAP))
			return
