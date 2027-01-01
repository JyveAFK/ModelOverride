@tool
class_name CharacterModel
extends Node3D
## The root of a character's scene as the Characters tab saves it (user_models/scenes/<id>.tscn). The moment the scene is instantiated it puts the
## model in and does to it what the recipe says: materials, loose parts hung on bones, gear, effects. Games need nothing for it: it is a Node3D with a
## character inside. For gear swaps while playing: get_slots(), get_choices(), wear().
##
## Where the recipe has limits for blend shapes, everybody gets a body of their own between them at once. be() gives somebody with a name the same body every
## time, be_random() another one of a class.
##
## For games that move the bones themselves it leaves two notes: META_BONES on the Skeleton3D (which bone is which) and META_ARMS_OUT on this node.

const META_BONES: StringName = &"humanoid_bones"
const META_ARMS_OUT: StringName = &"arms_out"

@export var resRecipe: CharacterRecipe

var nodModel: Node3D = null
var nodSkeleton: Skeleton3D = null
## Part -> its node, and the same for added things by their names.
var dicParts: Dictionary[String, MeshInstance3D] = {}
var dicAddedNodes: Dictionary[String, Array] = {}
## Slot -> what is worn there now.
var dicWearing: Dictionary[String, String] = {}
## Blend shape -> how much of it this one has.
var dicBody: Dictionary[String, float] = {}


func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_SCENE_INSTANTIATED:
		build()


## Makes it, or makes it again after a change of the recipe.
func build() -> void:
	_clear()
	if resRecipe == null or resRecipe.scnSource == null:
		return
	var nodNew: Node = resRecipe.scnSource.instantiate()
	nodModel = nodNew as Node3D
	if nodModel == null:
		push_warning("%s is not a 3D model." % resRecipe.scnSource.resource_path)
		nodNew.free()
		return
	nodModel.name = "Model"
	add_child(nodModel)
	nodModel.scale *= resRecipe.fltScale
	nodModel.rotation_degrees.y += resRecipe.fltTurn
	nodSkeleton = CharacterBones.find_skeleton(nodModel)
	for nodFound: Node in _meshes(nodModel):
		dicParts[str(nodModel.get_path_to(nodFound))] = nodFound as MeshInstance3D
	for strPart: String in dicParts:
		_paint(dicParts[strPart])
	if nodSkeleton != null:
		if not resRecipe.dicBones.is_empty():
			nodSkeleton.set_meta(META_BONES, resRecipe.dicBones)
		for strPart: String in resRecipe.dicHangs:
			if dicParts.has(strPart):
				_hang(dicParts[strPart], resRecipe.dicHangs[strPart])
	set_meta(META_ARMS_OUT, resRecipe.fltArmsOut)
	for dicThing: Dictionary in resRecipe.arrAdded:
		_add(dicThing)
	for strPart: String in resRecipe.arrHidden:
		if dicParts.has(strPart):
			dicParts[strPart].visible = false
	for strSlot: String in get_slots():
		var arrChoices: Array[String] = get_choices(strSlot)
		wear(strSlot, resRecipe.dicWorn.get(strSlot, arrChoices[0]))
	if not (resRecipe.dicShapes.is_empty() and resRecipe.dicClasses.is_empty()):
		be_random()


## Somebody the game knows by name: always the same body, by the limits of the class set for them in the Characters tab.
func be(strMember: String) -> void:
	set_body(resRecipe.body(resRecipe.class_of(strMember), resRecipe.seed_of(strMember)))


## Somebody of a class, or just anybody. Leaves the game's own random numbers alone.
func be_random(strClass: String = "") -> void:
	var rngOne: RandomNumberGenerator = RandomNumberGenerator.new()
	rngOne.randomize()
	set_body(resRecipe.body(strClass, rngOne.randi()))


## Blend shapes by name, for games with ideas of their own.
func set_body(dicNew: Dictionary[String, float]) -> void:
	dicBody = dicNew
	CharacterShapes.apply(self, dicBody)


## The gear slots it has something for.
func get_slots() -> Array[String]:
	var arrOut: Array[String] = []
	for strPart: String in resRecipe.dicSlots:
		if dicParts.has(strPart) and not resRecipe.dicSlots[strPart] in arrOut:
			arrOut.append(resRecipe.dicSlots[strPart])
	for dicThing: Dictionary in resRecipe.arrAdded:
		var strSlot: String = dicThing.get("slot", "")
		if strSlot != "" and not strSlot in arrOut:
			arrOut.append(strSlot)
	return arrOut


## What can be worn in a slot: parts, and the names of added things.
func get_choices(strSlot: String) -> Array[String]:
	var arrOut: Array[String] = []
	for strPart: String in resRecipe.dicSlots:
		if resRecipe.dicSlots[strPart] == strSlot and dicParts.has(strPart):
			arrOut.append(strPart)
	for dicThing: Dictionary in resRecipe.arrAdded:
		if dicThing.get("slot", "") == strSlot:
			arrOut.append(str(dicThing["name"]))
	return arrOut


## Puts on one of get_choices(), in place of what was worn there. "" for nothing.
func wear(strSlot: String, strChoice: String) -> void:
	dicWearing[strSlot] = strChoice
	for strOne: String in get_choices(strSlot):
		var bolWorn: bool = strOne == strChoice
		if dicParts.has(strOne):
			dicParts[strOne].visible = bolWorn and not strOne in resRecipe.arrHidden
		for nodPiece: Node3D in dicAddedNodes.get(strOne, []):
			nodPiece.visible = bolWorn


func _clear() -> void:
	dicParts.clear()
	dicAddedNodes.clear()
	dicWearing.clear()
	nodSkeleton = null
	if nodModel != null:
		remove_child(nodModel)
		nodModel.free()
		nodModel = null


static func _meshes(nodIn: Node) -> Array[Node]:
	var arrOut: Array[Node] = nodIn.find_children("*", "MeshInstance3D", true, false)
	if nodIn is MeshInstance3D:
		arrOut.push_front(nodIn)
	return arrOut.filter(func(nodOne: Node) -> bool: return (nodOne as MeshInstance3D).mesh != null)


func _paint(nodPart: MeshInstance3D) -> void:
	for intI: int in range(nodPart.mesh.get_surface_count()):
		var strLook: String = CharacterRecipe.look_name(nodPart, intI)
		if resRecipe.dicLooks.has(strLook):
			nodPart.set_surface_override_material(intI, resRecipe.look_for(strLook, nodPart.mesh.surface_get_material(intI)))


## Hangs a part on a bone, where it is while the skeleton is at rest.
func _hang(nodPart: MeshInstance3D, strBone: String) -> void:
	var nodHook: BoneAttachment3D = _hook(strBone)
	if nodHook == null:
		return
	var trnPart: Transform3D = CharacterBones.at_rest(nodPart, nodModel)
	nodPart.skin = null
	nodPart.skeleton = NodePath()
	var trnBone: Transform3D = CharacterBones.within(nodSkeleton, nodModel) * nodSkeleton.get_bone_global_rest(nodSkeleton.find_bone(strBone))
	nodPart.owner = null
	nodPart.get_parent().remove_child(nodPart)
	nodHook.add_child(nodPart)
	nodPart.transform = trnBone.affine_inverse() * trnPart


func _hook(strBone: String) -> BoneAttachment3D:
	if nodSkeleton.find_bone(strBone) < 0:
		push_warning("%s has no bone \"%s\" to hang things on." % [resRecipe.scnSource.resource_path.get_file(), strBone])
		return null
	var nodHook: BoneAttachment3D = BoneAttachment3D.new()
	nodHook.name = "On " + strBone.validate_node_name()
	nodSkeleton.add_child(nodHook)
	nodHook.bone_name = strBone
	return nodHook


## Gear or an effect from another file. A mesh made for the same skeleton bends with it; anything else hangs on its bone, in metres however the skeleton is scaled.
func _add(dicThing: Dictionary) -> void:
	var scnThing: PackedScene = dicThing.get("scene", null) as PackedScene
	if scnThing == null:
		return
	var nodNew: Node = scnThing.instantiate()
	var nodThing: Node3D = nodNew as Node3D
	if nodThing == null:
		nodNew.free()
		return
	var arrNodes: Array[Node3D] = []
	var arrSkinned: Array[Node] = _meshes(nodThing).filter(func(nodOne: Node) -> bool: return (nodOne as MeshInstance3D).skin != null)
	if nodSkeleton != null and not arrSkinned.is_empty():
		for nodFound: Node in arrSkinned:
			var nodWorn: MeshInstance3D = _fit_skin(nodFound as MeshInstance3D)
			if nodWorn != null:
				arrNodes.append(nodWorn)
		nodThing.free()
	else:
		var nodUnder: Node3D = nodModel
		var trnUnder: Transform3D = nodModel.transform
		var strBone: String = dicThing.get("bone", "")
		if strBone != "" and nodSkeleton != null:
			nodUnder = _hook(strBone)
			if nodUnder == null:
				nodThing.free()
				return
			trnUnder = CharacterBones.within(nodSkeleton, self) * nodSkeleton.get_bone_global_rest(nodSkeleton.find_bone(strBone))
		var vc3Turn: Vector3 = dicThing.get("turn", Vector3.ZERO)
		var basThing: Basis = Basis.from_euler(vc3Turn * PI / 180.0).scaled(Vector3.ONE * float(dicThing.get("size", 1.0)))
		var vc3At: Vector3 = trnUnder.origin + (dicThing.get("at", Vector3.ZERO) as Vector3)
		nodUnder.add_child(nodThing)
		nodThing.transform = trnUnder.affine_inverse() * Transform3D(basThing, vc3At) * nodThing.transform
		arrNodes.append(nodThing)
	dicAddedNodes[str(dicThing["name"])] = arrNodes


## The mesh on this skeleton, its bones found by name. Null if one is missing.
func _fit_skin(nodFrom: MeshInstance3D) -> MeshInstance3D:
	var nodTheirs: Skeleton3D = CharacterBones.skeleton_of(nodFrom)
	var resSkin: Skin = nodFrom.skin.duplicate() as Skin
	for intI: int in range(resSkin.get_bind_count()):
		var strBone: String = resSkin.get_bind_name(intI)
		if strBone == "" and nodTheirs != null and resSkin.get_bind_bone(intI) >= 0:
			strBone = nodTheirs.get_bone_name(resSkin.get_bind_bone(intI))
		if nodSkeleton.find_bone(strBone) < 0:
			push_warning("%s needs a bone \"%s\", which %s doesn't have." % [nodFrom.name, strBone, resRecipe.scnSource.resource_path.get_file()])
			return null
		resSkin.set_bind_name(intI, strBone)
	var nodOut: MeshInstance3D = MeshInstance3D.new()
	nodOut.name = nodFrom.name
	nodOut.mesh = nodFrom.mesh
	nodOut.skin = resSkin
	for intI: int in range(nodFrom.get_surface_override_material_count()):
		nodOut.set_surface_override_material(intI, nodFrom.get_surface_override_material(intI))
	nodSkeleton.add_child(nodOut)
	nodOut.skeleton = NodePath("..")
	return nodOut
