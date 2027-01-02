@tool
class_name CharacterRecipe
extends Resource
## What was set for one character in the Characters tab: which model file it is made from, and all that was changed about it. Kept inside the scene the
## tab saves, on its root (CharacterModel). The model file itself is only pointed at, so a new export of it keeps everything set here, as long as its parts,
## materials and bones keep their names.
##
## A part is a mesh of the model, by its path inside it, such as "Armature/Skeleton3D/Body".

## The .glb (.gltf, .fbx, .tscn) it is made from.
@export var scnSource: PackedScene
## Where that file was copied from, to see when there is a newer one. "" if it was in the models folder already.
@export var strOrigin: String = ""
@export var fltScale: float = 1.0
## Degrees, about the up axis.
@export var fltTurn: float = 0.0
## Godot's name for a humanoid bone (LeftUpperArm) -> the skeleton's own.
@export var dicBones: Dictionary[String, String] = {}
## Material's name -> what to change of it: any of "material" (another one in its place), "albedo", "normal", "orm", "emission" (textures) and "tint".
@export var dicLooks: Dictionary[String, Dictionary] = {}
## Parts that are never shown.
@export var arrHidden: Array[String] = []
## Part -> the skeleton's bone it hangs on, for parts that don't follow the skeleton by themselves.
@export var dicHangs: Dictionary[String, String] = {}
## Part -> the gear slot it is a choice for. One choice of each slot is shown at a time.
@export var dicSlots: Dictionary[String, String] = {}
## Things from other files: gear and effects. Each has "name", "scene" (PackedScene), "slot" ("" for always shown), "bone" (the skeleton's own name;
## "" for the feet), "at" (Vector3, metres from the bone), "turn" (Vector3, degrees) and "size" (float).
@export var arrAdded: Array[Dictionary] = []
## Slot -> the part, or the name of the added thing, that is worn to begin with. "" for nothing.
@export var dicWorn: Dictionary[String, String] = {}
## 0 to 1: how far out the elbows are kept, for a bulky vest. Only for games that ask for it.
@export_range(0.0, 1.0, 0.01) var fltArmsOut: float = 0.0

## Blend shape -> the least (x) and the most (y) of it that anybody gets. Those not in here stay at 0.
@export var dicShapes: Dictionary[String, Vector2] = {}
## Class ("Heavy") -> the same for its people only. What isn't in there is as for everybody.
@export var dicClasses: Dictionary[String, Dictionary] = {}
## Somebody the game knows by name -> {"class": "Heavy", "body": a number, another one for another body within the same limits}.
@export var dicMembers: Dictionary[String, Dictionary] = {}

## Material's name -> the one made for it, shared by everybody of this kind.
var dicMade: Dictionary[String, Material] = {}


## The material to show for one of the model's own, which may be null.
func look_for(strLook: String, matOwn: Material) -> Material:
	if not dicLooks.has(strLook):
		return matOwn
	if dicMade.has(strLook):
		return dicMade[strLook]
	var dicLook: Dictionary = dicLooks[strLook]
	var matOut: Material = dicLook.get("material", null) as Material
	if matOut == null:
		matOut = matOwn
	if ["albedo", "normal", "orm", "emission", "tint"].any(func(strKey: String) -> bool: return dicLook.has(strKey)):
		var matNew: BaseMaterial3D = matOut.duplicate() as BaseMaterial3D if matOut is BaseMaterial3D else StandardMaterial3D.new()
		_change(matNew, dicLook)
		matOut = matNew
	dicMade[strLook] = matOut
	return matOut


## The least and the most of a shape for a class, or for everybody with "".
func limits(strShape: String, strClass: String = "") -> Vector2:
	var dicOwn: Dictionary = dicClasses.get(strClass, {})
	return dicOwn.get(strShape, dicShapes.get(strShape, Vector2.ZERO))


## A body for somebody of a class: every shape that has limits, and how much of it. The same number always gives the same body, and a change of one shape's
## limits leaves the others alone.
func body(strClass: String, intSeed: int) -> Dictionary[String, float]:
	var dicOut: Dictionary[String, float] = {}
	var arrShapes: Array = dicShapes.keys()
	for strShape: String in dicClasses.get(strClass, {}):
		if not strShape in arrShapes:
			arrShapes.append(strShape)
	var rngOne: RandomNumberGenerator = RandomNumberGenerator.new()
	for strShape: String in arrShapes:
		var vc2Limits: Vector2 = limits(strShape, strClass)
		rngOne.seed = hash([intSeed, strShape])
		dicOut[strShape] = lerpf(vc2Limits.x, vc2Limits.y, rngOne.randf())
	return dicOut


func class_of(strMember: String) -> String:
	return str((dicMembers.get(strMember, {}) as Dictionary).get("class", ""))


## The number for body() that somebody with a name always has.
func seed_of(strMember: String) -> int:
	return hash([strMember, int((dicMembers.get(strMember, {}) as Dictionary).get("body", 0))])


static func _change(matNew: BaseMaterial3D, dicLook: Dictionary) -> void:
	if dicLook.has("albedo"):
		matNew.albedo_texture = dicLook["albedo"] as Texture2D
	if dicLook.has("tint"):
		matNew.albedo_color = dicLook["tint"] as Color
	if dicLook.has("normal"):
		matNew.normal_enabled = true
		matNew.normal_texture = dicLook["normal"] as Texture2D
	if dicLook.has("orm"): # Red: shade in the corners, green: roughness, blue: metal, as in a .glb.
		var texOrm: Texture2D = dicLook["orm"] as Texture2D
		if matNew is ORMMaterial3D: # Has one place for it.
			matNew.orm_texture = texOrm
		matNew.ao_enabled = true
		matNew.ao_texture = texOrm
		matNew.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		matNew.roughness = 1.0
		matNew.roughness_texture = texOrm
		matNew.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		matNew.metallic = 1.0
		matNew.metallic_texture = texOrm
		matNew.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	if dicLook.has("emission"):
		matNew.emission_enabled = true
		matNew.emission = Color.BLACK
		matNew.emission_texture = dicLook["emission"] as Texture2D


## The name a surface's material goes by in dicLooks: its own, or where it is if it has none.
static func look_name(nodPart: MeshInstance3D, intSurface: int) -> String:
	var matOwn: Material = nodPart.mesh.surface_get_material(intSurface)
	if matOwn != null and matOwn.resource_name != "":
		return matOwn.resource_name
	return "%s, surface %d" % [nodPart.name, intSurface + 1]


## Something was changed: the materials are made again.
func forget_made() -> void:
	dicMade.clear()
