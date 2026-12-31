@tool
class_name CharacterBones
extends RefCounted
## Finds out which bone of a skeleton is which, by name: Godot's humanoid, Mixamo, Unreal, Synty, 3ds Max and Blender rigs. Bones go by the names of
## Godot's SkeletonProfileHumanoid (LeftUpperArm). The idea of the name table comes from HumanoidRig in JyveAFK/zombagas (addons/animation_manager).

## Without these it can't be moved as a person.
const ARR_NEEDED: Array[String] = ["Hips", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
## The rest of those that can be picked by hand, and hung things on.
const ARR_MORE: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder", "LeftToes", "RightToes"]
## The names each may have, the likeliest first, without what differs between rigs (_plain).
const DIC_MIDDLE: Dictionary[String, Array] = {
	"Hips": ["hips", "pelvis", "hip"], "Spine": ["spine", "spine01", "spine1", "abdomen"], "Chest": ["chest", "spine02", "spine1", "spine2"],
	"UpperChest": ["upperchest", "spine03", "spine2", "spine3"], "Neck": ["neck", "neck01", "neck1"], "Head": ["head"],
}
const DIC_SIDES: Dictionary[String, Array] = {
	"Shoulder": ["clavicle", "collar", "collarbone", "shoulder"], "UpperArm": ["upperarm", "arm", "shoulder"], "LowerArm": ["lowerarm", "forearm", "elbow"], "Hand": ["hand", "wrist"],
	"UpperLeg": ["upperleg", "upleg", "thigh"], "LowerLeg": ["lowerleg", "leg", "shin", "calf", "knee"], "Foot": ["foot", "ankle"], "Toes": ["toes", "toebase", "toe", "ball"],
}
## Words in the front of all of a rig's bones.
const ARR_FRONTS: Array[String] = ["mixamorig", "armature", "bip001", "bip01", "def"]


## Bone -> the skeleton's own name for it, for all that are found.
static func match_bones(nodBones: Skeleton3D) -> Dictionary[String, String]:
	var dicPlain: Dictionary[String, String] = {}
	for intI: int in range(nodBones.get_bone_count()):
		dicPlain.get_or_add(_plain(nodBones.get_bone_name(intI)), nodBones.get_bone_name(intI))
	var dicOut: Dictionary[String, String] = {}
	for strBone: String in DIC_MIDDLE:
		_match_one(dicOut, dicPlain, strBone, DIC_MIDDLE[strBone])
	for strPart: String in ["UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes", "Shoulder"]: # An only "shoulder" is the upper arm.
		for strSide: String in ["Left", "Right"]:
			var arrNames: Array[String] = []
			for strName: String in DIC_SIDES[strPart]:
				var strLong: String = strSide.to_lower()
				arrNames.append_array([strLong + strName, strName + strLong, strName + strLong[0], strLong[0] + strName])
			_match_one(dicOut, dicPlain, strSide + strPart, arrNames)
			# Where the upper arm goes by an odd name, the shoulder above it is not to be taken for it.
			if strPart == "LowerArm" and dicOut.has(strSide + "LowerArm") and _plain(dicOut.get(strSide + "UpperArm", "")).contains("shoulder") \
					and nodBones.get_bone_parent(nodBones.find_bone(dicOut[strSide + "LowerArm"])) != nodBones.find_bone(dicOut[strSide + "UpperArm"]):
				dicOut.erase(strSide + "UpperArm")
	return dicOut


static func _match_one(dicOut: Dictionary[String, String], dicPlain: Dictionary[String, String], strBone: String, arrNames: Array) -> void:
	for strName: String in arrNames:
		if dicPlain.has(strName) and not dicOut.values().has(dicPlain[strName]):
			dicOut[strBone] = dicPlain[strName]
			return


## "mixamorig:LeftArm", "upper_arm.L" and "LeftUpperArm" without what differs.
static func _plain(strBone: String) -> String:
	var strOut: String = strBone.get_slice(":", strBone.get_slice_count(":") - 1).to_lower()
	for strDrop: String in ["_", ".", " ", "-"]:
		strOut = strOut.replace(strDrop, "")
	for strFront: String in ARR_FRONTS:
		if strOut.length() > strFront.length():
			strOut = strOut.trim_prefix(strFront)
	return strOut


## The needed ones that are not in dicBones, or that the skeleton doesn't have.
static func missing(nodBones: Skeleton3D, dicBones: Dictionary[String, String]) -> Array[String]:
	var arrOut: Array[String] = []
	for strBone: String in ARR_NEEDED:
		if nodBones.find_bone(dicBones.get(strBone, "")) < 0:
			arrOut.append(strBone)
	return arrOut


## The skeleton in it that looks most like a person's, or null if there is none at all.
static func find_skeleton(nodIn: Node) -> Skeleton3D:
	var nodBest: Skeleton3D = null
	var intBest: int = -1
	for nodFound: Node in nodIn.find_children("*", "Skeleton3D", true, false):
		var intHas: int = match_bones(nodFound as Skeleton3D).size()
		if intHas > intBest:
			intBest = intHas
			nodBest = nodFound as Skeleton3D
	return nodBest


## LeftUpperArm as "left upper arm".
static func in_words(strBone: String) -> String:
	return strBone.capitalize().to_lower()


## Where a node is in one above it, also outside the scene tree.
static func within(nodInside: Node3D, nodAbove: Node) -> Transform3D:
	var trnOut: Transform3D = Transform3D.IDENTITY
	var nodUp: Node = nodInside
	while nodUp != null and nodUp != nodAbove:
		if nodUp is Node3D:
			trnOut = (nodUp as Node3D).transform * trnOut
		nodUp = nodUp.get_parent()
	return trnOut


## The skeleton that bends a mesh, or null if it is a stiff one.
static func skeleton_of(nodPart: MeshInstance3D) -> Skeleton3D:
	return nodPart.get_node_or_null(nodPart.skeleton) as Skeleton3D if nodPart.skin != null and not nodPart.skeleton.is_empty() else null


## Where the points of a part's mesh are in nodRoot while the skeleton is at rest: bent parts go by their bones, not by where their node is.
static func at_rest(nodPart: MeshInstance3D, nodRoot: Node) -> Transform3D:
	var nodBends: Skeleton3D = skeleton_of(nodPart)
	if nodBends == null:
		return within(nodPart, nodRoot)
	for intI: int in range(nodPart.skin.get_bind_count()):
		var strBone: String = nodPart.skin.get_bind_name(intI)
		var intBone: int = nodBends.find_bone(strBone) if strBone != "" else nodPart.skin.get_bind_bone(intI)
		if intBone >= 0:
			return within(nodBends, nodRoot) * nodBends.get_bone_global_rest(intBone) * nodPart.skin.get_bind_pose(intI)
	return within(nodBends, nodRoot)


## Whether a bone is the hips, or hangs from them somehow.
static func is_under(nodBones: Skeleton3D, intBone: int, intHips: int) -> bool:
	var intUp: int = intBone
	while intUp >= 0 and intUp != intHips:
		intUp = nodBones.get_bone_parent(intUp)
	return intUp >= 0


## Whether a part goes along when the body moves: mostly bent by bones from the hips on, or hung on one.
static func follows(nodPart: MeshInstance3D, nodBones: Skeleton3D, intHips: int) -> bool:
	var nodBends: Skeleton3D = skeleton_of(nodPart)
	if nodBends != null:
		return nodBends == nodBones and _share_under(nodPart, nodBones, intHips) > 0.5
	var nodUp: Node = nodPart.get_parent()
	while nodUp != null and nodUp != nodBones:
		if nodUp is BoneAttachment3D and nodUp.get_parent() == nodBones:
			return is_under(nodBones, nodBones.find_bone((nodUp as BoneAttachment3D).bone_name), intHips)
		nodUp = nodUp.get_parent()
	return false


static func _share_under(nodPart: MeshInstance3D, nodBones: Skeleton3D, intHips: int) -> float:
	var pckUnder: PackedByteArray = PackedByteArray()
	for intI: int in range(nodPart.skin.get_bind_count()):
		var strBone: String = nodPart.skin.get_bind_name(intI)
		pckUnder.append(int(is_under(nodBones, nodBones.find_bone(strBone) if strBone != "" else nodPart.skin.get_bind_bone(intI), intHips)))
	var fltAll: float = 0.0
	var fltUnder: float = 0.0
	for intSurface: int in range(nodPart.mesh.get_surface_count()):
		var arrAll: Array = nodPart.mesh.surface_get_arrays(intSurface)
		if arrAll[Mesh.ARRAY_BONES] == null:
			continue
		var pckBones: PackedInt32Array = arrAll[Mesh.ARRAY_BONES]
		var pckWeights: PackedFloat32Array = arrAll[Mesh.ARRAY_WEIGHTS]
		for intI: int in range(0, pckBones.size()):
			fltAll += pckWeights[intI]
			if pckBones[intI] < pckUnder.size() and pckUnder[pckBones[intI]] == 1:
				fltUnder += pckWeights[intI]
	return fltUnder / fltAll if fltAll > 0.0 else 0.0


## The bone a loose part most likely belongs on, by its name or else by where it is. The skeleton's own name; "" if nothing fits.
static func guess_hook(nodPart: MeshInstance3D, nodRoot: Node3D, nodBones: Skeleton3D, dicBones: Dictionary[String, String]) -> String:
	var strPart: String = str(nodPart.name).to_lower()
	var dicWords: Dictionary[String, Array] = {"UpperChest": ["pack", "bag", "vest", "cape", "quiver"], "Head": ["hair", "hat", "helmet", "ear", "mask", "goggle", "glasses", "eye", "hood"]}
	for strBone: String in dicWords:
		for strWord: String in dicWords[strBone]:
			if strPart.contains(strWord):
				for strTry: String in [strBone, "Chest", "Spine"] if strBone == "UpperChest" else [strBone]:
					if dicBones.has(strTry):
						return dicBones[strTry]
	var trnPart: Transform3D = at_rest(nodPart, nodRoot)
	var vc3Middle: Vector3 = trnPart * nodPart.mesh.get_aabb().get_center()
	var trnBones: Transform3D = within(nodBones, nodRoot)
	var strBest: String = ""
	var fltBest: float = INF
	for strBone: String in dicBones:
		var intBone: int = nodBones.find_bone(dicBones[strBone])
		if intBone >= 0 and (trnBones * nodBones.get_bone_global_rest(intBone).origin).distance_to(vc3Middle) < fltBest:
			fltBest = (trnBones * nodBones.get_bone_global_rest(intBone).origin).distance_to(vc3Middle)
			strBest = dicBones[strBone]
	return strBest
