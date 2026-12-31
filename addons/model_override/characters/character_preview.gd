@tool
class_name CharacterPreview
extends SubViewportContainer
## The character in 3D, with its own materials: drag to turn it, the wheel goes nearer. It can draw the bones, and move the body a little, which shows at
## once what doesn't follow the skeleton. Goes by itself in any scene as well as in the Characters tab.

const COL_BACK: Color = Color(0.2, 0.21, 0.25)
const COL_BONES: Color = Color(1.0, 0.75, 0.25)

var nodWho: CharacterModel = null
var bolBones: bool = false:
	set(bolNew):
		bolBones = bolNew
		_draw_bones()
var bolMoves: bool = false:
	set(bolNew):
		bolMoves = bolNew
		if not bolNew and nodWho != null and nodWho.nodSkeleton != null:
			nodWho.nodSkeleton.reset_bone_poses()
			_draw_bones()

var _vewPort: SubViewport
var _nodCamera: Camera3D
var _nodLines: MeshInstance3D
var _vc2Turn: Vector2 = Vector2(0.4, -0.12)
var _fltFar: float = 1.0
var _boxWho: AABB = AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.8, 1.0))
var _fltClock: float = 0.0


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(240, 300)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vewPort = SubViewport.new()
	_vewPort.own_world_3d = true
	_vewPort.msaa_3d = Viewport.MSAA_4X
	_vewPort.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vewPort)
	var envBack: Environment = Environment.new()
	envBack.background_mode = Environment.BG_COLOR
	envBack.background_color = COL_BACK
	envBack.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	envBack.ambient_light_color = Color(0.75, 0.78, 0.85)
	envBack.ambient_light_energy = 0.6
	var nodBack: WorldEnvironment = WorldEnvironment.new()
	nodBack.environment = envBack
	_vewPort.add_child(nodBack)
	for vc3Way: Vector3 in [Vector3(-0.7, 0.5, 0.0), Vector3(-0.3, 3.4, 0.0)]:
		var nodSun: DirectionalLight3D = DirectionalLight3D.new()
		nodSun.rotation = vc3Way
		nodSun.light_energy = 1.0 if vc3Way.y < 1.0 else 0.4
		_vewPort.add_child(nodSun)
	_nodCamera = Camera3D.new()
	_nodCamera.fov = 35.0
	_vewPort.add_child(_nodCamera)
	_nodLines = MeshInstance3D.new()
	_nodLines.mesh = ImmediateMesh.new()
	var matLines: StandardMaterial3D = StandardMaterial3D.new()
	matLines.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matLines.albedo_color = COL_BONES
	matLines.no_depth_test = true
	_nodLines.material_override = matLines
	_vewPort.add_child(_nodLines)
	_look()


## Shows a character made from this, or nothing for null. The view stays unless bolFrame.
func show_recipe(resRecipe: CharacterRecipe, bolFrame: bool) -> void:
	if nodWho != null:
		_vewPort.remove_child(nodWho)
		nodWho.free()
		nodWho = null
	if resRecipe != null and resRecipe.scnSource != null:
		nodWho = CharacterModel.new()
		nodWho.resRecipe = resRecipe
		_vewPort.add_child(nodWho)
		nodWho.build()
		for nodMixer: Node in nodWho.find_children("*", "AnimationMixer", true, false):
			(nodMixer as AnimationMixer).active = false
		if bolFrame:
			_frame()
	_draw_bones()
	_look()


func _frame() -> void:
	var bolFirst: bool = true
	for strPart: String in nodWho.dicParts:
		var nodPart: MeshInstance3D = nodWho.dicParts[strPart]
		var boxPart: AABB = CharacterBones.at_rest(nodPart, nodWho) * nodPart.mesh.get_aabb()
		_boxWho = boxPart if bolFirst else _boxWho.merge(boxPart)
		bolFirst = false
	_fltFar = 1.0
	_vc2Turn = Vector2(0.4, -0.12)
	# From the front, whichever way it stands.
	var nodBones: Skeleton3D = nodWho.nodSkeleton
	var dicBones: Dictionary[String, String] = nodWho.resRecipe.dicBones
	if nodBones != null and dicBones.has("LeftUpperLeg") and dicBones.has("RightUpperLeg"):
		var vc3Left: Vector3 = nodBones.get_bone_global_rest(nodBones.find_bone(dicBones["LeftUpperLeg"])).origin
		var vc3Right: Vector3 = nodBones.get_bone_global_rest(nodBones.find_bone(dicBones["RightUpperLeg"])).origin
		var vc3Across: Vector3 = CharacterBones.within(nodBones, nodWho).basis * (vc3Left - vc3Right)
		var vc3Front: Vector3 = vc3Across.cross(Vector3.UP)
		_vc2Turn.x += atan2(vc3Front.x, vc3Front.z)


func _look() -> void:
	var vc3Middle: Vector3 = _boxWho.get_center()
	var fltSize: float = maxf(_boxWho.size.length() * 0.5, 0.05)
	_nodCamera.near = fltSize * 0.02
	_nodCamera.far = fltSize * 100.0
	_nodCamera.position = vc3Middle + Basis.from_euler(Vector3(_vc2Turn.y, _vc2Turn.x, 0.0)) * Vector3(0.0, 0.0, fltSize * 3.4 * _fltFar)
	_nodCamera.look_at_from_position(_nodCamera.position, vc3Middle)


func _gui_input(evInput: InputEvent) -> void:
	var evMove: InputEventMouseMotion = evInput as InputEventMouseMotion
	var evButton: InputEventMouseButton = evInput as InputEventMouseButton
	if evMove != null and evMove.button_mask != 0:
		_vc2Turn -= evMove.relative * 0.01
		_vc2Turn.y = clampf(_vc2Turn.y, -1.4, 1.4)
		_look()
		accept_event()
	elif evButton != null and evButton.pressed and evButton.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_fltFar = clampf(_fltFar * (0.9 if evButton.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.15, 4.0)
		_look()
		accept_event()


func _process(fltDelta: float) -> void:
	if bolMoves and nodWho != null and nodWho.nodSkeleton != null and is_visible_in_tree():
		_fltClock += fltDelta
		pose(_fltClock)


## Leans and turns the body from the hips, and lifts the arms, as at fltTime seconds.
func pose(fltTime: float) -> void:
	var dicTurns: Dictionary[String, Vector3] = {
		"Hips": Vector3(0.35 * sin(fltTime * 1.3), 0.5 * sin(fltTime * 0.7), 0.0), "Spine": Vector3(0.3 * sin(fltTime * 1.3), 0.0, 0.15 * sin(fltTime)),
		"Head": Vector3(0.0, 0.5 * sin(fltTime * 1.1), 0.0), "LeftUpperArm": Vector3(0.7 * sin(fltTime * 1.7), 0.0, 0.0), "RightUpperArm": Vector3(-0.7 * sin(fltTime * 1.7), 0.0, 0.0),
		"LeftUpperLeg": Vector3(-0.5 * sin(fltTime * 1.7), 0.0, 0.0), "RightUpperLeg": Vector3(0.5 * sin(fltTime * 1.7), 0.0, 0.0),
	}
	var nodBones: Skeleton3D = nodWho.nodSkeleton
	var basIn: Basis = CharacterBones.within(nodBones, nodWho).basis.orthonormalized()
	for strBone: String in dicTurns:
		var intBone: int = nodBones.find_bone(nodWho.resRecipe.dicBones.get(strBone, ""))
		if intBone < 0:
			continue
		# About the room's axes, whichever way the bone lies.
		var trnRest: Transform3D = nodBones.get_bone_global_rest(intBone)
		var basAxes: Basis = (basIn * trnRest.basis.orthonormalized()).inverse()
		var basTurn: Basis = basAxes * Basis.from_euler(dicTurns[strBone]) * basAxes.inverse()
		nodBones.set_bone_pose_rotation(intBone, (nodBones.get_bone_rest(intBone).basis.orthonormalized() * basTurn).get_rotation_quaternion())
	_draw_bones()


func _draw_bones() -> void:
	var mshLines: ImmediateMesh = _nodLines.mesh as ImmediateMesh
	mshLines.clear_surfaces()
	if not bolBones or nodWho == null or nodWho.nodSkeleton == null:
		return
	var nodBones: Skeleton3D = nodWho.nodSkeleton
	var trnBones: Transform3D = CharacterBones.within(nodBones, nodWho)
	var bolBegun: bool = false
	for intBone: int in range(nodBones.get_bone_count()):
		var intUp: int = nodBones.get_bone_parent(intBone)
		if intUp < 0:
			continue
		if not bolBegun:
			mshLines.surface_begin(Mesh.PRIMITIVE_LINES)
			bolBegun = true
		mshLines.surface_add_vertex(trnBones * nodBones.get_bone_global_pose(intUp).origin)
		mshLines.surface_add_vertex(trnBones * nodBones.get_bone_global_pose(intBone).origin)
	if bolBegun:
		mshLines.surface_end()
