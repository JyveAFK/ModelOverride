@tool
class_name CharacterShapes
extends RefCounted
## Blend shapes (shape keys) of a character: one value for all parts that have a shape of that name, so that a body made of many meshes changes as one.
## Godot leaves the values set in Blender behind and starts them all at 0; here they are picked between the recipe's least and most.

## With more body shapes than this none of them is shown by itself in the tab.
const INT_MOST_BODY: int = 12


## Shape -> how many of the meshes under nodRoot have it.
static func count(nodRoot: Node) -> Dictionary[String, int]:
	var dicOut: Dictionary[String, int] = {}
	for nodPart: MeshInstance3D in _with_shapes(nodRoot):
		for intI: int in range(nodPart.get_blend_shape_count()):
			var strShape: String = (nodPart.mesh as ArrayMesh).get_blend_shape_name(intI)
			dicOut[strShape] = dicOut.get(strShape, 0) + 1
	return dicOut


## Those of the whole body, rather than of a face: the ones that at least half as many parts have as the commonest one.
static func of_body(dicCount: Dictionary[String, int]) -> Array[String]:
	var arrOut: Array[String] = []
	var intMost: int = 0
	for strShape: String in dicCount:
		intMost = maxi(intMost, dicCount[strShape])
	for strShape: String in dicCount:
		if dicCount[strShape] * 2 >= intMost:
			arrOut.append(strShape)
	if arrOut.size() > INT_MOST_BODY:
		arrOut.clear()
	return arrOut


## Sets them on everything under nodRoot that has them, gear from other files included. Others stay as they are.
static func apply(nodRoot: Node, dicValues: Dictionary[String, float]) -> void:
	for nodPart: MeshInstance3D in _with_shapes(nodRoot):
		for intI: int in range(nodPart.get_blend_shape_count()):
			var strShape: String = (nodPart.mesh as ArrayMesh).get_blend_shape_name(intI)
			if dicValues.has(strShape):
				nodPart.set_blend_shape_value(intI, dicValues[strShape])


static func _with_shapes(nodRoot: Node) -> Array[MeshInstance3D]:
	var arrOut: Array[MeshInstance3D] = []
	for nodFound: Node in nodRoot.find_children("*", "MeshInstance3D", true, false):
		var nodPart: MeshInstance3D = nodFound as MeshInstance3D
		if nodPart.mesh is ArrayMesh and nodPart.get_blend_shape_count() > 0:
			arrOut.append(nodPart)
	return arrOut
