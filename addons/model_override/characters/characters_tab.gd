@tool
class_name CharactersTab
extends HSplitContainer
## The Characters tab, at the top of the editor beside 2D, 3D and Script. On the left everybody the game expects (CharacterList), in the middle the one
## picked, on the right what is wrong with it and all that can be set. Works on a copy of the recipe: the game sees nothing of it until Save.

const STR_MODELS: String = "*.glb,*.gltf,*.fbx,*.tscn,*.scn;Models"
const STR_THINGS: String = "*.glb,*.gltf,*.tscn,*.scn,*.fbx;Models and scenes"
const STR_PICTURES: String = "*.png,*.jpg,*.jpeg,*.webp,*.tga,*.dds,*.exr;Pictures"
## What can be made new in a material box: the same three as on a mesh in the Inspector.
const STR_MATERIALS: String = "BaseMaterial3D,ShaderMaterial"
## How long an edit in the Inspector has to rest before the form follows.
const FLT_EDIT_REST: float = 0.3
const FLT_PERSON: float = 1.8
const COL_GOOD: Color = Color(0.5, 0.9, 0.55)
const COL_NOTE: Color = Color(0.7, 0.8, 1.0)
const COL_PROBLEM: Color = Color(1.0, 0.7, 0.3)
const INT_LABEL_WIDE: int = 130
## How long Godot gets to import a file.
const INT_IMPORT_MS: int = 120000

var treWho: Tree
var nodPreview: CharacterPreview
var vbxForm: VBoxContainer
var lblTitle: Label
var lblSaid: Label
var btnSave: Button
var btnTest: Button
var fdlPick: FileDialog
var dicList: Dictionary[String, Dictionary] = {}
var strPicked: String = ""
## Id -> the recipe worked on; and those that changed since they were saved.
var dicRecipes: Dictionary[String, CharacterRecipe] = {}
var dicChanged: Dictionary[String, bool] = {}
## Slots typed in here that nothing is in yet.
var arrOwnSlots: Array[String] = []
## Whose limits the sliders are for: a class, or "" for everybody.
var strClass: String = ""
## Who stands in the preview: somebody by name, or "" for anybody of strClass, with this number.
var strShown: String = ""
var intShown: int = 0
## Godot's own file window, for what is in the project already.
var fdlProject: FileDialog
var tmrEdited: Timer
## Material files edited in the Inspector since they were last saved.
var arrEdited: Array[Material] = []
var _cbPicked: Callable
var _dicFolded: Dictionary[String, bool] = {"Bones": true}
var _bolBusy: bool = false
var _bolStarted: bool = false
var _bolFormAsked: bool = false


func _init() -> void:
	name = "Characters"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	treWho = Tree.new()
	treWho.columns = 2
	treWho.hide_root = true
	treWho.column_titles_visible = true
	treWho.set_column_title(0, "The game expects")
	treWho.set_column_title(1, "State")
	treWho.set_column_expand(1, false)
	treWho.set_column_custom_minimum_width(1, 110)
	treWho.select_mode = Tree.SELECT_ROW
	treWho.custom_minimum_size = Vector2(290, 0)
	treWho.item_selected.connect(func() -> void: pick(str(treWho.get_selected().get_metadata(0))))
	add_child(treWho)
	var splRight: HSplitContainer = HSplitContainer.new()
	splRight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(splRight)
	splRight.add_child(_make_middle())
	splRight.add_child(_make_side())
	fdlPick = FileDialog.new()
	fdlPick.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fdlPick.access = FileDialog.ACCESS_FILESYSTEM
	fdlPick.use_native_dialog = true
	fdlPick.file_selected.connect(func(strPath: String) -> void: _cbPicked.call(strPath))
	add_child(fdlPick)
	fdlProject = EditorFileDialog.new() if Engine.is_editor_hint() else FileDialog.new()
	fdlProject.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fdlProject.access = FileDialog.ACCESS_RESOURCES
	fdlProject.file_selected.connect(func(strPath: String) -> void: _cbPicked.call(strPath))
	add_child(fdlProject)
	tmrEdited = Timer.new()
	tmrEdited.one_shot = true
	tmrEdited.wait_time = FLT_EDIT_REST
	tmrEdited.timeout.connect(func() -> void:
		if recipe() != null and not _is_asking():
			changed())
	add_child(tmrEdited)
	if Engine.is_editor_hint():
		EditorInterface.get_inspector().property_edited.connect(func(_strProperty: String) -> void: material_edited(EditorInterface.get_inspector().get_edited_object() as Material))


func _make_middle() -> Control:
	var vbxOut: VBoxContainer = VBoxContainer.new()
	vbxOut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbxOut.size_flags_stretch_ratio = 1.2
	lblTitle = Label.new()
	lblTitle.add_theme_font_size_override("font_size", 18)
	vbxOut.add_child(lblTitle)
	nodPreview = CharacterPreview.new()
	vbxOut.add_child(nodPreview)
	var hbxShow: HBoxContainer = HBoxContainer.new()
	vbxOut.add_child(hbxShow)
	var chkMoves: CheckBox = CheckBox.new()
	chkMoves.text = "Move it"
	chkMoves.tooltip_text = "Bends the body a little. What doesn't follow the skeleton stays behind."
	chkMoves.toggled.connect(func(bolOn: bool) -> void: nodPreview.bolMoves = bolOn)
	hbxShow.add_child(chkMoves)
	var chkBones: CheckBox = CheckBox.new()
	chkBones.text = "Show bones"
	chkBones.toggled.connect(func(bolOn: bool) -> void: nodPreview.bolBones = bolOn)
	hbxShow.add_child(chkBones)
	nodPreview.tooltip_text = "Drag to turn it, the wheel goes nearer."
	return vbxOut


func _make_side() -> Control:
	var vbxOut: VBoxContainer = VBoxContainer.new()
	vbxOut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbxOut.custom_minimum_size = Vector2(430, 0)
	var scrForm: ScrollContainer = ScrollContainer.new()
	scrForm.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrForm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbxOut.add_child(scrForm)
	vbxForm = VBoxContainer.new()
	vbxForm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrForm.add_child(vbxForm)
	lblSaid = _text("", COL_NOTE)
	vbxOut.add_child(lblSaid)
	var hbxDone: HBoxContainer = HBoxContainer.new()
	vbxOut.add_child(hbxDone)
	btnSave = _button("Save", "Write the scene the game loads.", save_picked)
	btnTest = _button("Save and test", "Save it, and open the game's own test scene with all the moves.", _test)
	hbxDone.add_child(btnSave)
	hbxDone.add_child(btnTest)
	return vbxOut


# ---------------------------------------------------------------- the list

## Reads the list again, and looks everybody over. Called when the tab is opened.
func refresh() -> void:
	_bolStarted = true
	dicList = CharacterList.read()
	for strId: String in dicList:
		if not dicChanged.has(strId):
			dicRecipes.erase(strId)
			var resOpened: CharacterRecipe = CharacterFiles.open(strId)
			if resOpened != null:
				dicRecipes[strId] = resOpened
	if not dicList.has(strPicked):
		strPicked = dicList.keys()[0] if not dicList.is_empty() else ""
	_fill_list()
	pick(strPicked)


func _fill_list() -> void:
	treWho.clear()
	var tritRoot: TreeItem = treWho.create_item()
	for strId: String in dicList:
		var tritOne: TreeItem = treWho.create_item(tritRoot)
		tritOne.set_metadata(0, strId)
		tritOne.set_text(0, str(dicList[strId]["name"]) + (" *" if dicChanged.has(strId) else ""))
		tritOne.set_tooltip_text(0, strId + ("\nChanged, not saved yet." if dicChanged.has(strId) else ""))
		var arrState: Array = state_of(strId)
		tritOne.set_text(1, arrState[0])
		tritOne.set_custom_color(1, arrState[1])


## How it is with one of them, in a word or two, and the colour for it.
func state_of(strId: String) -> Array:
	if not dicRecipes.has(strId):
		var strOther: String = dicList[strId]["stands_in"]
		return ["uses " + str(dicList[strOther]["name"]).to_lower(), Color(1, 1, 1, 0.6)] if dicRecipes.has(strOther) and dicList.has(strOther) else ["placeholder", Color(1, 1, 1, 0.6)]
	var nodLook: CharacterModel = CharacterModel.new()
	nodLook.resRecipe = dicRecipes[strId]
	nodLook.build()
	var intProblems: int = CharacterChecks.count_problems(CharacterChecks.look_over(nodLook, strId, dicList[strId]))
	nodLook.free()
	if intProblems > 0:
		return ["1 problem" if intProblems == 1 else "%d problems" % intProblems, COL_PROBLEM]
	return ["ready", COL_GOOD]


func pick(strId: String) -> void:
	var bolOther: bool = strId != strPicked or nodPreview.nodWho == null
	strPicked = strId
	if bolOther:
		say("")
		strClass = ""
		strShown = ""
	for tritOne: TreeItem in treWho.get_root().get_children() if treWho.get_root() != null else []:
		if tritOne.get_metadata(0) == strId and not tritOne.is_selected(0):
			tritOne.select(0)
			return # Which comes back here.
	nodPreview.show_recipe(recipe(), bolOther)
	show_body()
	fill_form()


## The one worked on, or null.
func recipe() -> CharacterRecipe:
	return dicRecipes.get(strPicked, null)


## After every change: shows it, checks it again, and remembers that it isn't saved.
func changed() -> void:
	dicChanged[strPicked] = true
	recipe().forget_made()
	nodPreview.show_recipe(recipe(), false)
	show_body()
	if not _bolFormAsked: # Not at once: the button that was pressed is part of the form.
		_bolFormAsked = true
		_after_change.call_deferred()


func _after_change() -> void:
	_bolFormAsked = false
	_fill_list()
	pick(strPicked)


func say(strWhat: String, colWhat: Color = COL_NOTE) -> void:
	lblSaid.text = strWhat
	lblSaid.visible = strWhat != ""
	lblSaid.modulate = colWhat


# ---------------------------------------------------------------- the form

func fill_form() -> void:
	for nodOld: Node in vbxForm.get_children():
		vbxForm.remove_child(nodOld)
		nodOld.queue_free()
	var resNow: CharacterRecipe = recipe()
	btnSave.disabled = resNow == null
	btnTest.disabled = strPicked == "" or str(dicList[strPicked]["test_scene"]) == ""
	if strPicked == "":
		lblTitle.text = "No characters"
		vbxForm.add_child(_text("This game has no list of characters yet. Add res://model_characters.cfg: the ModelOverride README says how.", COL_NOTE))
		return
	lblTitle.text = "%s  (%s)" % [dicList[strPicked]["name"], strPicked]
	if not ModelOverride.is_folder_in_project():
		btnSave.disabled = true
		vbxForm.add_child(_text("The Models dock is set to a folder outside the project. This tab needs the project's own user_models folder.", COL_PROBLEM))
		return
	var vbxFile: VBoxContainer = _section("Model")
	if resNow == null:
		vbxFile.add_child(_text("None yet. " + str(dicList[strPicked]["without"]), COL_NOTE))
	else:
		vbxFile.add_child(_text(resNow.scnSource.resource_path.get_file(), Color.WHITE))
	vbxFile.add_child(_button("Choose a file…", "A .glb from anywhere, whatever its name. It is copied into user_models, which stays off GitHub. All that is set here is kept.",
			func() -> void: ask_file(STR_MODELS, use_file)))
	if resNow == null or nodPreview.nodWho == null or nodPreview.nodWho.nodModel == null:
		return
	_fill_checks()
	_fill_looks()
	_fill_shapes()
	_fill_parts()
	_fill_added()
	_fill_size()
	_fill_bones()


func _fill_checks() -> void:
	var vbxChecks: VBoxContainer = _section("Checks")
	for objOne: CharacterChecks.Finding in CharacterChecks.look_over(nodPreview.nodWho, strPicked, dicList[strPicked]):
		var hbxRow: HBoxContainer = HBoxContainer.new()
		vbxChecks.add_child(hbxRow)
		var strMark: String = ["✓ ", "• ", "✗ "][objOne.enmLevel]
		var lblOne: Label = _text(strMark + objOne.strText, [COL_GOOD, COL_NOTE, COL_PROBLEM][objOne.enmLevel])
		lblOne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbxRow.add_child(lblOne)
		var strFix: String = fix_name(objOne)
		if strFix != "":
			var btnFix: Button = _button(strFix, "", func() -> void: fix(objOne))
			btnFix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hbxRow.add_child(btnFix)


## What the button beside a finding says; "" for no button.
func fix_name(objOne: CharacterChecks.Finding) -> String:
	match objOne.enmFix:
		CharacterChecks.Fix.HANG:
			var strHook: String = _guess_hook(objOne.strAbout)
			return "Hang on " + strHook if strHook != "" else ""
		CharacterChecks.Fix.HIDE:
			return "Hide"
		CharacterChecks.Fix.SIZE:
			return "Make it %.1f m" % FLT_PERSON
		CharacterChecks.Fix.CLEAR_MAP:
			return "Take that off"
		CharacterChecks.Fix.NEWER:
			return "Take the new one"
		CharacterChecks.Fix.BONES:
			return "Pick them"
	return ""


func fix(objOne: CharacterChecks.Finding) -> void:
	match objOne.enmFix:
		CharacterChecks.Fix.HANG:
			recipe().dicHangs[objOne.strAbout] = _guess_hook(objOne.strAbout)
			changed()
		CharacterChecks.Fix.HIDE:
			recipe().arrHidden.append(objOne.strAbout)
			changed()
		CharacterChecks.Fix.SIZE:
			recipe().fltScale *= FLT_PERSON / CharacterChecks.tall(nodPreview.nodWho)
			changed()
		CharacterChecks.Fix.CLEAR_MAP:
			var dicEntry: Dictionary = ModelOverride.get_entry(strPicked)
			for strKey: String in ["material", "particles", "scale", "offset", "rotation"]:
				dicEntry[strKey] = ModelOverride.DIC_ENTRY_DEFAULTS[strKey]
			ModelOverride.set_entry(strPicked, dicEntry)
			changed()
		CharacterChecks.Fix.NEWER:
			use_file(recipe().strOrigin)
		CharacterChecks.Fix.BONES:
			_dicFolded["Bones"] = false
			fill_form.call_deferred()


func _guess_hook(strPart: String) -> String:
	var nodWho: CharacterModel = nodPreview.nodWho
	return CharacterBones.guess_hook(nodWho.dicParts[strPart], nodWho, nodWho.nodSkeleton, recipe().dicBones) if nodWho.nodSkeleton != null else ""


func _fill_looks() -> void:
	var vbxLooks: VBoxContainer = _section("Materials")
	var dicLooks: Dictionary[String, Material] = CharacterChecks.looks(nodPreview.nodWho)
	var arrAll: Array[String] = dicLooks.keys()
	if not arrAll.is_empty():
		var arrPicked: Array = arrAll.map(func(strLook: String) -> Material: return _picked_for(strLook))
		var matAll: Material = arrPicked[0] if arrPicked.count(arrPicked[0]) == arrPicked.size() else null
		_row(vbxLooks, "Material for all").add_child(_material_box(matAll, arrAll))
		vbxLooks.add_child(HSeparator.new())
	for strLook: String in dicLooks:
		var matNow: BaseMaterial3D = dicLooks[strLook] as BaseMaterial3D
		var matPicked: Material = _picked_for(strLook)
		var hbxRow: HBoxContainer = _row(vbxLooks, strLook if matPicked == null else "%s\n%s" % [strLook, matPicked.resource_path.get_file()])
		var texNow: Texture2D = matNow.albedo_texture if matNow != null else null
		hbxRow.add_child(_material_box(matPicked, [strLook] as Array[String]))
		var bolShader: bool = dicLooks[strLook] is ShaderMaterial # Has no colour or pictures that can be changed from here.
		var colNow: Color = matNow.albedo_color if matNow != null else Color.WHITE
		var cpbTint: ColorPickerButton = ColorPickerButton.new()
		cpbTint.color = colNow
		cpbTint.disabled = bolShader
		cpbTint.custom_minimum_size = Vector2(40, 28)
		cpbTint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cpbTint.tooltip_text = "A shader material has its colours in the material itself." if bolShader else "Its colour. With a picture, that is multiplied by it: white leaves it as it is."
		cpbTint.popup_closed.connect(func() -> void:
			if cpbTint.color != colNow: # Only looked at: the material stays as it was made.
				set_look(strLook, "tint", cpbTint.color))
		hbxRow.add_child(cpbTint)
		var mbtMore: MenuButton = _look_menu(strLook, texNow, arrAll, bolShader)
		mbtMore.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbxRow.add_child(mbtMore)


## The material picked for a look, or null if it has the model's own.
func _picked_for(strLook: String) -> Material:
	return recipe().dicLooks.get(strLook, {}).get("material", null) as Material


## The box a mesh has for its material in the Inspector: a new one, Quick Load, Load, one dragged in; and a click opens it in the Inspector.
func _material_box(matNow: Material, arrLooks: Array[String]) -> Control:
	if not Engine.is_editor_hint(): # The tests: that box needs the editor around it.
		var lblNow: Label = Label.new()
		lblNow.text = matNow.resource_path.get_file() if matNow != null else "<empty>"
		return lblNow
	var epkOut: EditorResourcePicker = EditorResourcePicker.new()
	epkOut.base_type = STR_MATERIALS
	epkOut.edited_resource = matNow
	epkOut.custom_minimum_size = Vector2(170, 0)
	epkOut.resource_changed.connect(func(resNew: Resource) -> void: put_material(resNew as Material, arrLooks))
	epkOut.resource_selected.connect(func(resNow: Resource, _bolInspect: bool) -> void: EditorInterface.inspect_object(resNow, "", true))
	return epkOut


func _look_menu(strLook: String, texNow: Texture2D, arrLooks: Array[String], bolShader: bool) -> MenuButton:
	var mbtMore: MenuButton = MenuButton.new()
	mbtMore.text = "More"
	mbtMore.flat = false
	var popMore: PopupMenu = mbtMore.get_popup()
	for strItem: String in ["Picture with its colours…", "Bumps (normal map)…", "Shade, roughness and metal (ORM map)…", "Glow…", "This picture on all of them", "As it came"]:
		popMore.add_item(strItem)
	for intItem: int in range(4):
		popMore.set_item_disabled(intItem, bolShader)
	popMore.set_item_disabled(4, texNow == null)
	popMore.set_item_disabled(5, not recipe().dicLooks.has(strLook))
	popMore.id_pressed.connect(_on_look_menu.bind(strLook, texNow, arrLooks))
	return mbtMore


func _on_look_menu(intItem: int, strLook: String, texNow: Texture2D, arrLooks: Array[String]) -> void:
	match intItem:
		0, 1, 2, 3:
			ask_picture(strLook, ["albedo", "normal", "orm", "emission"][intItem])
		4:
			for strOne: String in arrLooks:
				recipe().dicLooks.get_or_add(strOne, {}).merge({"albedo": texNow, "tint": Color.WHITE}, true)
			changed()
		5:
			recipe().dicLooks.erase(strLook)
			changed()


func set_look(strLook: String, strKey: String, varValue: Variant) -> void:
	var dicLook: Dictionary = recipe().dicLooks.get_or_add(strLook, {})
	dicLook[strKey] = varValue
	if strKey == "albedo" and not dicLook.has("tint"):
		dicLook["tint"] = Color.WHITE # The colour it came with was there instead of a texture, and would darken this one.
	changed()


# ---------------------------------------------------------------- blend shapes

func _fill_shapes() -> void:
	var vbxShapes: VBoxContainer = _section("Body shapes")
	var resNow: CharacterRecipe = recipe()
	var dicCount: Dictionary[String, int] = CharacterShapes.count(nodPreview.nodWho)
	if dicCount.is_empty():
		vbxShapes.add_child(_text("This model has no blend shapes. If it should: Blender leaves them out of a .glb when \"Apply Modifiers\" is on.", COL_NOTE))
		return
	vbxShapes.add_child(_text("Everybody gets a body of their own, somewhere between the two sliders of each shape: left the least, right the most.", COL_NOTE))
	var arrMembers: Array = Array(dicList[strPicked]["members"])
	if not arrMembers.is_empty():
		_fill_classes(vbxShapes)
	var arrBody: Array[String] = CharacterShapes.of_body(dicCount)
	var arrRest: Array[String] = []
	for strShape: String in dicCount:
		if strShape in arrBody or resNow.dicShapes.has(strShape) or resNow.dicClasses.values().any(func(dicOwn: Dictionary) -> bool: return dicOwn.has(strShape)):
			_limits_row(vbxShapes, strShape)
		else:
			arrRest.append(strShape)
	if not arrRest.is_empty():
		arrRest.sort()
		var optMore: OptionButton = OptionButton.new()
		optMore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		optMore.fit_to_longest_item = false
		optMore.add_item("choose…")
		for strShape: String in arrRest:
			optMore.add_item(strShape)
		optMore.item_selected.connect(func(intItem: int) -> void:
			if intItem > 0:
				set_limits(arrRest[intItem - 1], Vector2.ZERO)
				changed())
		_row(vbxShapes, "One more, e.g. a face").add_child(optMore)
	vbxShapes.add_child(_button("Show somebody else" if strClass == "" else "Show another %s" % strClass, "Another body within these limits. Only to look at.", func() -> void:
		strShown = ""
		intShown = randi()
		show_body()))
	for strMember: String in arrMembers:
		_fill_member(_row(vbxShapes, strMember), strMember)


## Which class the sliders are for, and new ones.
func _fill_classes(vbxIn: VBoxContainer) -> void:
	var arrClasses: Array[String] = classes()
	if not strClass in arrClasses:
		strClass = ""
	var optClass: OptionButton = OptionButton.new()
	optClass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for strOne: String in arrClasses:
		optClass.add_item(strOne if strOne != "" else "Everybody")
	optClass.selected = arrClasses.find(strClass)
	optClass.item_selected.connect(func(intItem: int) -> void: pick_class(arrClasses[intItem]))
	_row(vbxIn, "Limits for").add_child(optClass)
	var lneClass: LineEdit = LineEdit.new()
	lneClass.placeholder_text = "e.g. Sniper, then Enter"
	lneClass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lneClass.text_submitted.connect(func(strText: String) -> void:
		if strText.strip_edges() != "":
			recipe().dicClasses.get_or_add(strText.strip_edges(), {})
			strClass = strText.strip_edges()
			changed())
	_row(vbxIn, "New class").add_child(lneClass)


## "" for everybody, those the game begins with, and your own.
func classes() -> Array[String]:
	var arrOut: Array[String] = [""]
	for strOne: String in Array(dicList[strPicked]["classes"]) + recipe().dicClasses.keys():
		if not strOne in arrOut:
			arrOut.append(strOne)
	return arrOut


func pick_class(strNew: String) -> void:
	strClass = strNew
	strShown = ""
	show_body()
	fill_form.call_deferred()


func _limits_row(vbxIn: VBoxContainer, strShape: String) -> void:
	var hbxRow: HBoxContainer = _row(vbxIn, strShape)
	var bolOwn: bool = (recipe().dicClasses.get(strClass, {}) as Dictionary).has(strShape)
	var arrSliders: Array[HSlider] = []
	var arrNumbers: Array[Label] = []
	for intEnd: int in range(2):
		var sldEnd: HSlider = HSlider.new()
		sldEnd.max_value = 1.5
		sldEnd.step = 0.05
		sldEnd.value = recipe().limits(strShape, strClass)[intEnd]
		sldEnd.custom_minimum_size = Vector2(75, 0)
		sldEnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sldEnd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sldEnd.tooltip_text = ["The least of it anybody gets.", "The most of it anybody gets. 1 is as it was modelled."][intEnd]
		sldEnd.scrollable = false # The wheel is for the form.
		var lblNumber: Label = Label.new()
		lblNumber.custom_minimum_size = Vector2(36, 0)
		lblNumber.text = "%.2f" % sldEnd.value
		hbxRow.add_child(sldEnd)
		hbxRow.add_child(lblNumber)
		arrSliders.append(sldEnd)
		arrNumbers.append(lblNumber)
	for intEnd: int in range(2):
		arrSliders[intEnd].value_changed.connect(func(fltNew: float) -> void:
			var vc2New: Vector2 = Vector2(minf(arrSliders[0].value, fltNew), maxf(arrSliders[1].value, fltNew)) # One pushes the other along.
			vc2New[intEnd] = fltNew
			set_limits(strShape, vc2New)
			for intI: int in range(2):
				arrSliders[intI].set_value_no_signal(vc2New[intI])
				arrNumbers[intI].text = "%.2f" % vc2New[intI]
			show_body({strShape: fltNew})) # What this much of it looks like.
		arrSliders[intEnd].drag_ended.connect(func(_bolNew: bool) -> void: _after_change.call_deferred())
	if strClass != "":
		var btnBack: Button = _button("As all", "Take the limits that everybody has.", func() -> void:
			recipe().dicClasses[strClass].erase(strShape)
			changed())
		btnBack.disabled = not bolOwn
		hbxRow.add_child(btnBack)


## For the class picked, or for everybody.
func set_limits(strShape: String, vc2New: Vector2) -> void:
	if strClass == "":
		recipe().dicShapes[strShape] = vc2New
	else:
		recipe().dicClasses.get_or_add(strClass, {})[strShape] = vc2New
	dicChanged[strPicked] = true


func _fill_member(hbxRow: HBoxContainer, strMember: String) -> void:
	var optClass: OptionButton = OptionButton.new()
	var arrClasses: Array[String] = classes()
	for strOne: String in arrClasses:
		optClass.add_item(strOne if strOne != "" else "no class")
	optClass.selected = maxi(arrClasses.find(recipe().class_of(strMember)), 0)
	optClass.item_selected.connect(func(intItem: int) -> void: set_member(strMember, "class", arrClasses[intItem]))
	hbxRow.add_child(optClass)
	hbxRow.add_child(_button("Show", "As the game will show them.", func() -> void:
		strShown = strMember
		show_body()))
	hbxRow.add_child(_button("New body", "Another one within the same limits, which they then keep.", func() -> void: set_member(strMember, "body", randi())))


func set_member(strMember: String, strKey: String, varValue: Variant) -> void:
	recipe().dicMembers.get_or_add(strMember, {})[strKey] = varValue
	strShown = strMember
	changed()


## Gives the one in the preview the body of whoever is to be shown. dicInstead: shapes to show as they are.
func show_body(dicInstead: Dictionary[String, float] = {}) -> void:
	if recipe() == null or nodPreview.nodWho == null:
		return
	var dicBody: Dictionary[String, float] = recipe().body(strClass, intShown)
	if strShown != "":
		dicBody = recipe().body(recipe().class_of(strShown), recipe().seed_of(strShown))
	dicBody.merge(dicInstead, true)
	nodPreview.nodWho.set_body(dicBody)


func _fill_parts() -> void:
	var vbxParts: VBoxContainer = _section("Parts and gear")
	var resNow: CharacterRecipe = recipe()
	var nodWho: CharacterModel = nodPreview.nodWho
	for strPart: String in nodWho.dicParts:
		var hbxRow: HBoxContainer = HBoxContainer.new()
		vbxParts.add_child(hbxRow)
		var chkShown: CheckBox = CheckBox.new()
		chkShown.text = strPart.get_file()
		chkShown.tooltip_text = strPart + "\nOff: never shown."
		chkShown.clip_text = true
		chkShown.button_pressed = not strPart in resNow.arrHidden
		chkShown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chkShown.toggled.connect(func(bolOn: bool) -> void:
			if bolOn:
				resNow.arrHidden.erase(strPart)
			else:
				resNow.arrHidden.append(strPart)
			changed())
		hbxRow.add_child(chkShown)
		if nodWho.nodSkeleton != null:
			hbxRow.add_child(_bone_choice(resNow.dicHangs.get(strPart, ""), "as it came", "Hang it on a bone, for what doesn't follow the skeleton by itself.",
					func(strBone: String) -> void:
						if strBone == "":
							resNow.dicHangs.erase(strPart)
						else:
							resNow.dicHangs[strPart] = strBone
						changed()))
		hbxRow.add_child(_slot_choice(resNow.dicSlots.get(strPart, ""), func(strSlot: String) -> void:
			if strSlot == "":
				resNow.dicSlots.erase(strPart)
			else:
				resNow.dicSlots[strPart] = strSlot
			changed()))
	for strSlot: String in nodWho.get_slots():
		var optWorn: OptionButton = OptionButton.new()
		var arrChoices: Array[String] = nodWho.get_choices(strSlot)
		arrChoices.append("")
		for strOne: String in arrChoices:
			optWorn.add_item(strOne.get_file() if strOne != "" else "nothing")
		optWorn.selected = arrChoices.find(nodWho.dicWearing.get(strSlot, ""))
		optWorn.item_selected.connect(func(intItem: int) -> void:
			resNow.dicWorn[strSlot] = arrChoices[intItem]
			changed())
		_row(vbxParts, "Wears: " + strSlot).add_child(optWorn)
	var lneSlot: LineEdit = LineEdit.new()
	lneSlot.placeholder_text = "e.g. helmet, then Enter"
	lneSlot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lneSlot.text_submitted.connect(func(strText: String) -> void:
		if strText.strip_edges() != "" and not strText.strip_edges() in arrOwnSlots:
			arrOwnSlots.append(strText.strip_edges())
			fill_form.call_deferred())
	_row(vbxParts, "New gear slot").add_child(lneSlot)


## A bone to choose. varChosen is called with the skeleton's own name for it, or "".
func _bone_choice(strNow: String, strNone: String, strTip: String, cbChosen: Callable) -> OptionButton:
	var optOut: OptionButton = OptionButton.new()
	optOut.tooltip_text = strTip
	optOut.custom_minimum_size = Vector2(125, 0)
	optOut.fit_to_longest_item = false
	optOut.clip_text = true
	var arrBones: Array[String] = [""]
	optOut.add_item(strNone)
	for strBone: String in ["Head", "Neck", "UpperChest", "Chest", "Spine", "Hips", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightShoulder", "RightUpperArm",
			"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]:
		if recipe().dicBones.has(strBone):
			arrBones.append(recipe().dicBones[strBone])
			optOut.add_item(CharacterBones.in_words(strBone))
	if not strNow in arrBones:
		arrBones.append(strNow)
		optOut.add_item(strNow)
	optOut.selected = arrBones.find(strNow)
	optOut.item_selected.connect(func(intItem: int) -> void: cbChosen.call(arrBones[intItem]))
	return optOut


func _slot_choice(strNow: String, cbChosen: Callable) -> OptionButton:
	var optOut: OptionButton = OptionButton.new()
	optOut.tooltip_text = "Its gear slot. Of all that share one, one is worn at a time."
	optOut.custom_minimum_size = Vector2(110, 0)
	optOut.fit_to_longest_item = false
	optOut.clip_text = true
	var arrSlots: Array[String] = [""]
	for strSlot: String in Array(dicList[strPicked]["gear"]) + arrOwnSlots + nodPreview.nodWho.get_slots() + [strNow]:
		if not strSlot in arrSlots:
			arrSlots.append(strSlot)
	for strSlot: String in arrSlots:
		optOut.add_item(strSlot if strSlot != "" else "always on")
	optOut.selected = arrSlots.find(strNow)
	optOut.item_selected.connect(func(intItem: int) -> void: cbChosen.call(arrSlots[intItem]))
	return optOut


func _fill_added() -> void:
	var vbxAdded: VBoxContainer = _section("Added gear and effects")
	for dicThing: Dictionary in recipe().arrAdded:
		vbxAdded.add_child(HSeparator.new())
		var hbxName: HBoxContainer = _row(vbxAdded, str(dicThing["name"]))
		hbxName.add_child(_bone_choice(dicThing.get("bone", ""), "at the feet", "The bone it hangs on. Clothes made for the same skeleton bend with it instead.", _set_thing.bind(dicThing, "bone")))
		hbxName.add_child(_slot_choice(dicThing.get("slot", ""), _set_thing.bind(dicThing, "slot")))
		hbxName.add_child(_button("Remove", "Take it off. Its file stays.", func() -> void:
			recipe().arrAdded.erase(dicThing)
			changed()))
		_three(_row(vbxAdded, "From the bone, m"), dicThing.get("at", Vector3.ZERO), 0.01, _set_thing.bind(dicThing, "at"))
		_three(_row(vbxAdded, "Turned, degrees"), dicThing.get("turn", Vector3.ZERO), 1.0, _set_thing.bind(dicThing, "turn"))
		_row(vbxAdded, "Size").add_child(_number(dicThing.get("size", 1.0), 0.001, 1000.0, 0.01, _set_thing.bind(dicThing, "size")))
	vbxAdded.add_child(_button("Add…", "A model or a scene: a backpack, a helmet, or particles saved as a scene.", func() -> void: ask_file(STR_THINGS, add_thing)))


func _set_thing(varValue: Variant, dicThing: Dictionary, strKey: String) -> void:
	dicThing[strKey] = varValue
	changed()


func _fill_size() -> void:
	var vbxSize: VBoxContainer = _section("Size and stance")
	var resNow: CharacterRecipe = recipe()
	_row(vbxSize, "Size, times").add_child(_number(resNow.fltScale, 0.0001, 10000.0, 0.0001, func(fltNew: float) -> void:
		resNow.fltScale = fltNew
		changed()))
	_row(vbxSize, "Turned, degrees").add_child(_number(resNow.fltTurn, -360.0, 360.0, 1.0, func(fltNew: float) -> void:
		resNow.fltTurn = fltNew
		changed()))
	if bool(dicList[strPicked]["arms_out"]):
		var sldArms: HSlider = HSlider.new()
		sldArms.max_value = 1.0
		sldArms.step = 0.05
		sldArms.value = resNow.fltArmsOut
		sldArms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sldArms.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sldArms.tooltip_text = "Keeps the elbows further from the body, for a bulky vest. See it with Save and test."
		sldArms.value_changed.connect(func(fltNew: float) -> void:
			resNow.fltArmsOut = fltNew
			dicChanged[strPicked] = true
			_fill_list.call_deferred())
		_row(vbxSize, "Arms out").add_child(sldArms)


func _fill_bones() -> void:
	var nodWho: CharacterModel = nodPreview.nodWho
	if nodWho.nodSkeleton == null:
		return
	var vbxBones: VBoxContainer = _section("Bones")
	var arrAll: Array[String] = [""]
	for intI: int in range(nodWho.nodSkeleton.get_bone_count()):
		arrAll.append(nodWho.nodSkeleton.get_bone_name(intI))
	for strBone: String in CharacterBones.ARR_NEEDED + CharacterBones.ARR_MORE:
		var optBone: OptionButton = OptionButton.new()
		optBone.clip_text = true
		optBone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for strOne: String in arrAll:
			optBone.add_item(strOne if strOne != "" else ("not found" if strBone in CharacterBones.ARR_NEEDED else "none"))
		optBone.selected = maxi(arrAll.find(recipe().dicBones.get(strBone, "")), 0)
		optBone.item_selected.connect(func(intItem: int) -> void:
			if intItem == 0:
				recipe().dicBones.erase(strBone)
			else:
				recipe().dicBones[strBone] = arrAll[intItem]
			changed())
		_row(vbxBones, CharacterBones.in_words(strBone).capitalize()).add_child(optBone)


# ---------------------------------------------------------------- pieces of the form

func _section(strTitle: String) -> VBoxContainer:
	var fldOut: FoldableContainer = FoldableContainer.new()
	fldOut.title = strTitle
	fldOut.folded = _dicFolded.get(strTitle, false)
	fldOut.folding_changed.connect(func(bolFolded: bool) -> void: _dicFolded[strTitle] = bolFolded)
	vbxForm.add_child(fldOut)
	var vbxIn: VBoxContainer = VBoxContainer.new()
	fldOut.add_child(vbxIn)
	return vbxIn


func _row(vbxIn: VBoxContainer, strLabel: String) -> HBoxContainer:
	var hbxOut: HBoxContainer = HBoxContainer.new()
	vbxIn.add_child(hbxOut)
	var lblRow: Label = Label.new()
	lblRow.text = strLabel
	lblRow.tooltip_text = strLabel
	lblRow.mouse_filter = Control.MOUSE_FILTER_PASS
	lblRow.clip_text = true
	lblRow.custom_minimum_size = Vector2(INT_LABEL_WIDE, 0)
	lblRow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxOut.add_child(lblRow)
	return hbxOut


func _text(strText: String, colText: Color) -> Label:
	var lblOut: Label = Label.new()
	lblOut.text = strText
	lblOut.modulate = colText
	lblOut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lblOut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lblOut


func _button(strText: String, strTip: String, cbPressed: Callable) -> Button:
	var btnOut: Button = Button.new()
	btnOut.text = strText
	btnOut.tooltip_text = strTip
	btnOut.pressed.connect(cbPressed)
	return btnOut


func _number(fltNow: float, fltLeast: float, fltMost: float, fltStep: float, cbSet: Callable) -> SpinBox:
	var spnOut: SpinBox = SpinBox.new()
	spnOut.min_value = fltLeast
	spnOut.max_value = fltMost
	spnOut.step = fltStep
	spnOut.value = fltNow
	spnOut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spnOut.value_changed.connect(cbSet)
	return spnOut


func _three(hbxIn: HBoxContainer, vc3Now: Vector3, fltStep: float, cbSet: Callable) -> void:
	for intAxis: int in range(3):
		hbxIn.add_child(_number(vc3Now[intAxis], -1000.0, 1000.0, fltStep, func(fltNew: float) -> void:
			var vc3New: Vector3 = vc3Now
			vc3New[intAxis] = fltNew
			cbSet.call(vc3New)))


# ---------------------------------------------------------------- files

func ask_file(strFilter: String, cbNew: Callable) -> void:
	_cbPicked = cbNew
	fdlPick.filters = PackedStringArray([strFilter])
	fdlPick.popup_centered_ratio(0.6)


func ask_picture(strLook: String, strKey: String) -> void:
	_cbPicked = _use_picture.bind(strLook, strKey)
	fdlProject.filters = PackedStringArray([STR_PICTURES])
	fdlProject.popup_centered_ratio(0.6)


## A model file for the one picked, from anywhere and whatever it is called.
func use_file(strPath: String) -> void:
	var strId: String = strPicked
	var resLoaded: Resource = await _bring(strPath)
	if resLoaded == null:
		return
	var scnNew: PackedScene = resLoaded as PackedScene
	if scnNew == null:
		say("%s isn't a model." % strPath.get_file(), COL_PROBLEM)
		return
	if scnNew.resource_path == CharacterFiles.scene_path(strId):
		say("That is the finished scene itself. Choose the model it is made from.", COL_PROBLEM)
		return
	var strOrigin: String = strPath if ProjectSettings.globalize_path(scnNew.resource_path) != ProjectSettings.globalize_path(strPath) else ""
	if dicRecipes.has(strId):
		dicRecipes[strId].strOrigin = strOrigin
		CharacterFiles.set_source(dicRecipes[strId], scnNew)
	else:
		dicRecipes[strId] = CharacterFiles.start(scnNew, strOrigin)
	dicChanged[strId] = true
	if strId == strPicked:
		nodPreview.show_recipe(recipe(), true)
	_after_change()
	say("%s is in. Look at the checks, then save it." % strPath.get_file())


func add_thing(strPath: String) -> void:
	var strId: String = strPicked
	var resLoaded: Resource = await _bring(strPath)
	if not resLoaded is PackedScene or strId != strPicked:
		return
	var strName: String = strPath.get_file().get_basename()
	var intSame: int = 1
	while recipe().arrAdded.any(func(dicOne: Dictionary) -> bool: return dicOne["name"] == strName):
		intSame += 1
		strName = "%s %d" % [strPath.get_file().get_basename(), intSame]
	recipe().arrAdded.append({"name": strName, "scene": resLoaded, "slot": "", "bone": recipe().dicBones.get("Chest", recipe().dicBones.get("Spine", "")),
			"at": Vector3.ZERO, "turn": Vector3.ZERO, "size": 1.0})
	changed()


func _use_picture(strPath: String, strLook: String, strKey: String) -> void:
	var texNew: Texture2D = ResourceLoader.load(strPath) as Texture2D
	if texNew != null:
		set_look(strLook, strKey, texNew)
	else:
		say("%s isn't a picture." % strPath.get_file(), COL_PROBLEM)


## Puts a material on these looks just as it was made: a colour or pictures set here before would change it, so they go. Null for the model's own again.
## One without a file of its own (a new one, or a copy) gets one, and opens in the Inspector.
func put_material(matNew: Material, arrLooks: Array[String]) -> void:
	var matUse: Material = matNew
	if matNew == null:
		for strLook: String in arrLooks:
			recipe().dicLooks.erase(strLook)
	else:
		if matNew.resource_path == "" or matNew.resource_path.contains("::"):
			matUse = CharacterFiles.keep_material(matNew, arrLooks[0] if arrLooks.size() == 1 else strPicked.get_file())
			if matUse == null:
				say("The new material can't be saved in %s." % CharacterFiles.materials_folder(), COL_PROBLEM)
				_after_change.call_deferred() # The box shows it already.
				return
			if Engine.is_editor_hint():
				EditorInterface.get_resource_filesystem().update_file(matUse.resource_path)
				EditorInterface.inspect_object.call_deferred(matUse, "", true)
		for strLook: String in arrLooks:
			recipe().dicLooks[strLook] = {"material": matUse}
	changed()
	var strWhere: String = arrLooks[0] if arrLooks.size() == 1 else "all %d materials" % arrLooks.size()
	if matUse == null:
		say("The model's own again on %s." % strWhere)
	else:
		say("%s is on %s. Save it when it looks right." % [matUse.resource_path.get_file(), strWhere])


## Somebody changed a material in the Inspector. Is it one of these, then it is to be saved with them, and the form follows.
func material_edited(matWhich: Material) -> void:
	if matWhich == null or recipe() == null or not recipe().dicLooks.values().any(func(dicLook: Dictionary) -> bool: return dicLook.get("material", null) == matWhich):
		return
	if not matWhich in arrEdited:
		arrEdited.append(matWhich)
	dicChanged[strPicked] = true
	say("%s was changed. Save keeps that too." % matWhich.resource_path.get_file())
	tmrEdited.start()


## Whether a window of the form is open, such as Load or a menu, or Quick Load, which is the editor's own. A new form would leave it with nobody to tell.
func _is_asking() -> bool:
	var arrWindows: Array[Node] = vbxForm.find_children("*", "Window", true, false)
	if Engine.is_editor_hint():
		arrWindows.append_array(EditorInterface.get_base_control().find_children("*", "EditorQuickOpenDialog", true, false))
	return arrWindows.any(func(nodOne: Node) -> bool: return (nodOne as Window).visible)


## Copies a file into the models folder, has Godot import it, and loads it. Null, having said why, if that fails.
func _bring(strPath: String) -> Resource:
	if _bolBusy:
		return null
	_bolBusy = true
	say("Reading %s…" % strPath.get_file())
	nodPreview.show_recipe(null, false) # Nobody uses the old one while Godot reads the new one.
	var strHere: String = CharacterFiles.bring_in(strPath, strPicked)
	var resOut: Resource = null
	if strHere != "":
		await _import(strHere)
		if ResourceLoader.exists(strHere):
			resOut = ResourceLoader.load(strHere, "", ResourceLoader.CACHE_MODE_REPLACE)
	_bolBusy = false
	nodPreview.show_recipe(recipe(), false)
	say("" if resOut != null else "%s can't be read. The Output panel may say why." % strPath.get_file(), COL_PROBLEM)
	return resOut


func _import(strHere: String) -> void:
	if not Engine.is_editor_hint():
		return
	var efsAll: EditorFileSystem = EditorInterface.get_resource_filesystem()
	var intUntil: int = Time.get_ticks_msec() + INT_IMPORT_MS
	var bolKnown: bool = efsAll.get_file_type(strHere) != "" and FileAccess.file_exists(strHere + ".import")
	while efsAll.is_scanning() and Time.get_ticks_msec() < intUntil:
		await get_tree().process_frame
	if bolKnown:
		efsAll.reimport_files(PackedStringArray([strHere]))
		return
	var arrDone: Array[bool] = []
	var cbDone: Callable = func(_pckFiles: PackedStringArray) -> void: arrDone.append(true)
	efsAll.resources_reimported.connect(cbDone, CONNECT_ONE_SHOT)
	efsAll.scan()
	await get_tree().process_frame
	while Time.get_ticks_msec() < intUntil:
		# The file is there before Godot is done with it, so it has to have said so as well.
		if not efsAll.is_scanning() and (not arrDone.is_empty() or not FileAccess.file_exists(strHere + ".import")) and (ResourceLoader.exists(strHere) or _import_failed(strHere)):
			break
		await get_tree().create_timer(0.05).timeout
	if efsAll.resources_reimported.is_connected(cbDone):
		efsAll.resources_reimported.disconnect(cbDone)
	await get_tree().create_timer(0.1).timeout


## Godot writes that down beside the file.
static func _import_failed(strHere: String) -> bool:
	return FileAccess.file_exists(strHere + ".import") and FileAccess.get_file_as_string(strHere + ".import").contains("valid=false")


# ---------------------------------------------------------------- done

## Writes the scene of the one picked. Whether that went well.
func save_picked() -> bool:
	if not _save(strPicked):
		return false
	_fill_list()
	pick(strPicked)
	say("Saved as %s. The game uses it from now on." % CharacterFiles.scene_path(strPicked), COL_GOOD)
	return true


func _save(strId: String) -> bool:
	for matOne: Material in arrEdited:
		if ResourceSaver.save(matOne, matOne.resource_path) != OK:
			say("%s can't be saved." % matOne.resource_path, COL_PROBLEM)
			return false
	arrEdited.clear()
	var strWrong: String = CharacterFiles.save(strId, dicRecipes[strId])
	if strWrong != "":
		say(strWrong, COL_PROBLEM)
		return false
	dicChanged.erase(strId)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(CharacterFiles.scene_path(strId))
	return true


## Everything not saved yet, when Godot is closed.
func save_all() -> void:
	for strId: String in dicChanged.keys():
		_save(strId)


func _test() -> void:
	if recipe() == null or save_picked():
		EditorInterface.play_custom_scene(str(dicList[strPicked]["test_scene"]))


func _notification(intWhat: int) -> void:
	if intWhat == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree() and not _bolStarted:
		refresh()
	elif intWhat == NOTIFICATION_APPLICATION_FOCUS_IN and _bolStarted and is_visible_in_tree() and not _bolBusy and not _is_asking():
		_after_change.call_deferred() # Back from Blender: perhaps there is a newer export.
