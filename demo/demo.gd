extends Node3D
## ModelOverride demo. The engine is a ModelSlot in this scene (its placeholder is the red
## box and chimney under it); the three crates are made from code with
## ModelOverride.instantiate("demo/crate"). Put your own models in user_models/ (or map them
## in the Models dock) and run again to see them swapped in.

@export var intCrates: int = 3


func _ready() -> void:
	for intIndex: int in intCrates:
		var nodCrate := ModelOverride.instantiate("demo/crate")
		if nodCrate == null:
			continue
		nodCrate.position += Vector3(-3.0 + intIndex * 3.0, 0.0, 4.0)
		add_child(nodCrate)
	var slotEngine := $Engine as ModelSlot
	print("ModelOverride demo: engine is %s, crates are %s." % [
		"yours" if slotEngine.bolIsOverride else "the placeholder",
		"yours" if ModelOverride.has_override("demo/crate") else "placeholders"])
