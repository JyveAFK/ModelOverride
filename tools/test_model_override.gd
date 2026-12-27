extends SceneTree
## Headless test of ModelOverride: builds a throwaway models folder in user://, then checks
## finding by name, the map, extras, fallbacks, glTF from outside the project, ModelSlot
## swaps and markers, and the dock's scene scanner. Puts the settings back afterwards.
## godot --headless --path . -s tools/test_model_override.gd

const STR_FOLDER := "user://model_override_test"

var _intFailed: int = 0
var _intPassed: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# This machine's settings, put back at the end (the checks below change them).
	var bolHadSettings := FileAccess.file_exists(ModelOverride.STR_SETTINGS_PATH)
	var arrSettings := FileAccess.get_file_as_bytes(ModelOverride.STR_SETTINGS_PATH) if bolHadSettings else PackedByteArray()
	_clear_folder(STR_FOLDER)
	ModelOverride.set_enabled(true)
	ModelOverride.set_other_folder(true, STR_FOLDER)
	_check(ModelOverride.make_folders() == OK, "makes the folders")
	_check(DirAccess.dir_exists_absolute(STR_FOLDER + "/scenes"), "scenes folder exists")

	# Nothing yours yet: placeholders everywhere.
	_check(ModelOverride.describe("demo/engine") == "placeholder", "no model -> placeholder")
	var nodCrate := ModelOverride.instantiate("demo/crate")
	_check(nodCrate != null and nodCrate.name == "Crate", "crate from code is the placeholder")
	nodCrate.free()

	# What was found (or not) is remembered, so a second one never goes back to the disk.
	var intFirst := Time.get_ticks_usec()
	for intI: int in 200:
		ModelOverride.instantiate("demo/crate").free()
	var fltEach := float(Time.get_ticks_usec() - intFirst) / 200.0
	_check(fltEach < 300.0, "another crate is quick (%.0f us)" % fltEach)
	_save_engine_scene(STR_FOLDER + "/scenes/demo/crate.tscn")
	var arrHeard: Array[bool] = []
	var cbHeard := func() -> void: arrHeard.append(true)
	var objNotifier := ModelOverride.notifier()
	objNotifier.changed.connect(cbHeard)
	ModelOverride.read_again()
	_check(arrHeard.size() == 1, "read_again() sends changed once (%d)" % arrHeard.size())
	_check(ModelOverride.notifier() == objNotifier, "and whoever listened still hears the next change")
	objNotifier.changed.disconnect(cbHeard)
	nodCrate = ModelOverride.instantiate("demo/crate")
	_check(nodCrate != null and nodCrate.name != "Crate", "a model added later is found after read_again()")
	nodCrate.free()
	DirAccess.remove_absolute(STR_FOLDER + "/scenes/demo/crate.tscn")
	ModelOverride.read_again()

	# An engine found by name: scenes/demo/engine.tscn with its own Smoke marker.
	_save_engine_scene(STR_FOLDER + "/scenes/demo/engine.tscn")
	ModelOverride.read_again()
	_check(ModelOverride.describe("demo/engine").begins_with("by name: scenes/demo/engine.tscn"), "engine found by name (%s)" % ModelOverride.describe("demo/engine"))

	var nodDemo: Node3D = (load("res://demo/demo.tscn") as PackedScene).instantiate()
	root.add_child(nodDemo)
	await process_frame
	var slotEngine := nodDemo.get_node("Engine") as ModelSlot
	_check(slotEngine.bolIsOverride, "slot swapped in my engine")
	_check(slotEngine.get_node_or_null("Body") == null, "placeholder body removed")
	_check(slotEngine.get_node_or_null("Smoke") is Marker3D, "placeholder marker kept")
	var nodSmoke := slotEngine.get_marker("Smoke")
	_check(nodSmoke != null and nodSmoke.get_parent() != slotEngine, "get_marker prefers my model's Smoke")
	var nodPoint := nodDemo.get_node("SmokePoint") as Node3D
	_check(nodPoint.global_position.is_equal_approx(Vector3(0, 5, -2)), "dicAttach moved SmokePoint onto my marker (%s)" % nodPoint.global_position)
	nodDemo.queue_free()

	# Crate mapped to a mesh, with extras.
	var mshBox := BoxMesh.new()
	ResourceSaver.save(mshBox, STR_FOLDER + "/meshes/box.tres")
	var matGreen := StandardMaterial3D.new()
	matGreen.albedo_color = Color.GREEN
	ResourceSaver.save(matGreen, STR_FOLDER + "/materials/green.tres")
	_save_particles(STR_FOLDER + "/scenes/fx/puff.tscn")
	ModelOverride.set_entry("demo/crate", {
		"scene": "meshes/box.tres", "material": "materials/green.tres",
		"particles": "scenes/fx/puff.tscn", "scale": Vector3(2, 2, 2),
		"offset": Vector3(0, 1, 0), "rotation": Vector3(0, 90, 0), "notes": "test",
	})
	_check(FileAccess.file_exists(STR_FOLDER + "/model_map.cfg"), "map file written in the models folder")
	_check(ModelOverride.describe("demo/crate") == "mapped: meshes/box.tres", "crate mapped (%s)" % ModelOverride.describe("demo/crate"))
	nodCrate = ModelOverride.instantiate("demo/crate")
	_check(nodCrate is MeshInstance3D and (nodCrate as MeshInstance3D).mesh is BoxMesh, "crate is my mesh")
	_check(nodCrate.scale.is_equal_approx(Vector3(2, 2, 2)), "scale applied")
	_check(nodCrate.position.is_equal_approx(Vector3(0, 1, 0)), "offset applied")
	_check(is_equal_approx(nodCrate.rotation_degrees.y, 90.0), "rotation applied")
	_check((nodCrate as MeshInstance3D).material_override == matGreen or (nodCrate as MeshInstance3D).material_override is StandardMaterial3D, "material applied")
	_check(nodCrate.get_node_or_null("ModelOverrideParticles") is GPUParticles3D, "particles added")
	nodCrate.free()
	var cfgMap := ConfigFile.new()
	cfgMap.load(STR_FOLDER + "/model_map.cfg")
	_check(not cfgMap.has_section_key("demo/crate", "enabled"), "defaults not written to the map")

	# A mapped file that is missing falls back to the placeholder.
	ModelOverride.set_entry("demo/crate", {"scene": "meshes/gone.glb"})
	_check(ModelOverride.describe("demo/crate") == "missing: meshes/gone.glb", "missing is reported")
	nodCrate = ModelOverride.instantiate("demo/crate")
	_check(nodCrate != null and nodCrate.name == "Crate", "missing model -> placeholder")
	nodCrate.free()

	# A glTF from outside the project is loaded at run time.
	_save_gltf(STR_FOLDER + "/scenes/crate.glb")
	ModelOverride.set_entry("demo/crate", {"scene": "scenes/crate.glb"})
	nodCrate = ModelOverride.instantiate("demo/crate")
	_check(nodCrate != null and nodCrate.name != "Crate" and nodCrate.find_children("*", "MeshInstance3D", true, false).size() > 0, "glTF loaded at run time")
	if nodCrate != null:
		nodCrate.free()

	# Animation picked from the map.
	_save_animated(STR_FOLDER + "/scenes/spinner.tscn")
	ModelOverride.set_entry("demo/crate", {"scene": "scenes/spinner.tscn", "animation": "spin"})
	nodCrate = ModelOverride.instantiate("demo/crate")
	root.add_child(nodCrate)
	await process_frame
	var aplSpin := nodCrate.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(aplSpin != null and aplSpin.is_playing() and aplSpin.current_animation == "spin", "animation playing")
	nodCrate.queue_free()
	await process_frame

	# Per-id off, then all off.
	ModelOverride.set_entry("demo/crate", {"scene": "meshes/box.tres", "enabled": false})
	_check(not ModelOverride.has_override("demo/crate"), "per-id off")
	ModelOverride.set_enabled(false)
	_check(not ModelOverride.has_override("demo/engine"), "all off")
	nodCrate = ModelOverride.instantiate("demo/crate")
	_check(nodCrate != null and nodCrate.name == "Crate", "all off -> placeholder")
	nodCrate.free()

	# The dock's scanner finds the slot in the demo scene.
	var dicSlots := ModelSlotScanner.scan()
	_check(dicSlots.has("demo/engine"), "scanner finds demo/engine")
	_check(dicSlots.size() == 1, "scanner finds only real slots (%s)" % [dicSlots.keys()])
	_check(ModelOverride.get_registered_placeholders().get("demo/crate", "") == "res://demo/placeholders/crate.tscn", "registry read")

	# Put things back.
	_restore_settings(bolHadSettings, arrSettings)
	_check(FileAccess.file_exists(ModelOverride.STR_SETTINGS_PATH) == bolHadSettings \
			and (not bolHadSettings or FileAccess.get_file_as_bytes(ModelOverride.STR_SETTINGS_PATH) == arrSettings), "settings put back")
	_clear_folder(STR_FOLDER)
	print("[test_model_override] %d passed, %d failed" % [_intPassed, _intFailed])
	quit(1 if _intFailed > 0 else 0)


func _restore_settings(bolHadSettings: bool, arrSettings: PackedByteArray) -> void:
	if bolHadSettings:
		var filOut := FileAccess.open(ModelOverride.STR_SETTINGS_PATH, FileAccess.WRITE)
		if filOut != null:
			filOut.store_buffer(arrSettings)
			filOut.close()
	else:
		DirAccess.remove_absolute(ModelOverride.STR_SETTINGS_PATH)
	ModelOverride.read_again()


func _check(bolOk: bool, strWhat: String) -> void:
	print("[test_model_override] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if bolOk:
		_intPassed += 1
	else:
		_intFailed += 1


func _save_engine_scene(strPath: String) -> void:
	DirAccess.make_dir_recursive_absolute(strPath.get_base_dir())
	var nodRoot := Node3D.new()
	nodRoot.name = "MyEngine"
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = "Body"
	nodMesh.mesh = CapsuleMesh.new()
	nodRoot.add_child(nodMesh)
	nodMesh.owner = nodRoot
	var nodMarker := Marker3D.new()
	nodMarker.name = "Smoke"
	nodMarker.position = Vector3(0, 5, -2)
	nodRoot.add_child(nodMarker)
	nodMarker.owner = nodRoot
	_pack(nodRoot, strPath)


func _save_particles(strPath: String) -> void:
	DirAccess.make_dir_recursive_absolute(strPath.get_base_dir())
	var nodFx := GPUParticles3D.new()
	nodFx.name = "Puff"
	_pack(nodFx, strPath)


func _save_animated(strPath: String) -> void:
	var nodRoot := Node3D.new()
	nodRoot.name = "Spinner"
	var aplPlayer := AnimationPlayer.new()
	aplPlayer.name = "AnimationPlayer"
	var aniSpin := Animation.new()
	aniSpin.length = 1.0
	var intTrack := aniSpin.add_track(Animation.TYPE_VALUE)
	aniSpin.track_set_path(intTrack, NodePath(".:rotation:y"))
	aniSpin.track_insert_key(intTrack, 0.0, 0.0)
	aniSpin.track_insert_key(intTrack, 1.0, TAU)
	var libAnims := AnimationLibrary.new()
	libAnims.add_animation(&"spin", aniSpin)
	aplPlayer.add_animation_library(&"", libAnims)
	nodRoot.add_child(aplPlayer)
	aplPlayer.owner = nodRoot
	_pack(nodRoot, strPath)


func _save_gltf(strPath: String) -> void:
	var nodRoot := Node3D.new()
	nodRoot.name = "GltfCrate"
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = "Box"
	nodMesh.mesh = BoxMesh.new()
	nodRoot.add_child(nodMesh)
	nodMesh.owner = nodRoot
	var gltfDoc := GLTFDocument.new()
	var gltfState := GLTFState.new()
	gltfDoc.append_from_scene(nodRoot, gltfState)
	var intErr := gltfDoc.write_to_filesystem(gltfState, ProjectSettings.globalize_path(strPath))
	_check(intErr == OK, "wrote test glTF")
	nodRoot.free()


func _pack(nodRoot: Node, strPath: String) -> void:
	var scnPacked := PackedScene.new()
	scnPacked.pack(nodRoot)
	ResourceSaver.save(scnPacked, strPath)
	nodRoot.free()


func _clear_folder(strDir: String) -> void:
	if not DirAccess.dir_exists_absolute(strDir):
		return
	for strName: String in DirAccess.get_directories_at(strDir):
		_clear_folder(strDir.path_join(strName))
	for strName: String in DirAccess.get_files_at(strDir):
		DirAccess.remove_absolute(strDir.path_join(strName))
	DirAccess.remove_absolute(strDir)
