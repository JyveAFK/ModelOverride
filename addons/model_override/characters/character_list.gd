@tool
class_name CharacterList
extends RefCounted
## The characters a game expects, from res://model_characters.cfg, which is part of the game (it names no models, so it can be public). A section for each id:
##
##   [people/team]
##   name="Team mates"                            what the Characters tab calls it
##   without="A mannequin is shown."              what happens when you have none
##   stands_in="people/other"                     another id whose model is used then
##   gear=PackedStringArray("backpack", "head")   the gear slots the game knows
##   skeleton=true                                whether it needs a person's bones
##   members=PackedStringArray("Ann", "Bob")      those it knows by name, who each have a body of their own (CharacterModel.be())
##   classes=PackedStringArray("Heavy", "Scout")  classes to begin with, for limits of their own; more can be added in the tab
##   weapon=true                                  the game puts a weapon in its hands
##   arms_out=true                                the game heeds the "Arms out" slider
##   test_scene="res://test/people.tscn"          what "Save and test" opens

const STR_PATH: String = "res://model_characters.cfg"
const DIC_DEFAULTS: Dictionary = {"name": "", "without": "The placeholder is shown.", "stands_in": "", "gear": [], "members": [], "classes": [], "skeleton": true, "weapon": false, "arms_out": false, "test_scene": ""}


## Id -> all of the above, in the file's order. Empty when the game has no such file.
static func read(strPath: String = STR_PATH) -> Dictionary[String, Dictionary]:
	var dicOut: Dictionary[String, Dictionary] = {}
	var cfgList: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(strPath):
		return dicOut
	if cfgList.load(strPath) != OK:
		push_warning("ModelOverride: %s can't be read." % strPath)
		return dicOut
	for strId: String in cfgList.get_sections():
		var dicOne: Dictionary = DIC_DEFAULTS.duplicate()
		for strKey: String in cfgList.get_section_keys(strId):
			dicOne[strKey] = cfgList.get_value(strId, strKey)
		if str(dicOne["name"]) == "":
			dicOne["name"] = strId.get_file().capitalize()
		dicOut[strId] = dicOne
	return dicOut
