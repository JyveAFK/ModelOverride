# Handoff

State (17 Dec 2026): first version. Addon in `addons/model_override/`, demo in `demo/`,
headless checks in `tools/` (check_scripts: all load; test_model_override: 35 pass on
Godot 4.8-stable).

31 Dec 2026: the Characters tab (`characters/`, see README and CODEMAP). Tried in the real 4.8 editor with a .glb exported from Godot, not yet with one from
Blender. Reimporting a model that is in use makes Godot print one `p_element->data != this` error; nothing was seen to go wrong from it.

1 Jan 2027 (1.2): body shapes with limits for everybody and per class. Tried with a .glb from Blender 5.3 and with a 22-part character. Missing materials are no
longer called a problem: they are set in Godot on purpose.

2 Jan 2027 (1.3): ready-made materials first, for one or for all. The red "team.tscn:1 - Parse Error: ." on a first save came from Godot itself: with "safe save"
off in the editor settings it looks for the id of a new scene in the file it has just emptied to write it. Scenes are now written elsewhere and then copied.

Later that day (1.4): the Inspector's own material box (EditorResourcePicker, which only works inside the editor, so the tests see labels in its place).
Materials changed in the Inspector are noticed through its `property_edited`; an undo isn't, but Godot saves that itself with Ctrl+S.

Pieces:
- `model_override.gd` (ModelOverride, static): settings in user://model_override.cfg,
  map in <folder>/model_map.cfg, registry in res://model_placeholders.cfg, finding by name,
  loading (PackedScene, Mesh, run-time glTF outside res://), extras, warn-once fallbacks.
  Cache is id -> PackedScene or Mesh (no Node templates, so nothing leaks at exit).
  While the game runs it also remembers ids with no model of yours and the placeholder scenes
  (26 Dec 2026; each instantiate() used to look on disk again, 1 to 2 ms). The editor doesn't,
  as files come and go there; read_again() forgets it all.
- `model_slot.gd` (ModelSlot): swaps in _ready (not in the editor), keeps Marker3D
  children, dicAttach moves nodes onto markers.
- `dock/model_override_dock.gd`: an EditorDock (4.8 API, add_dock), built in code.
  Edits save straight away (on Enter / leaving a field / spin change).
- `dock/slot_scanner.gd`: finds ModelSlots by reading .tscn text (ext_resource for
  model_slot.gd, then `script = ExtResource(id)` and `strModelId = "..."` in a node block).
  Doesn't see a strModelId overridden on an instanced scene.
- `plugin.gd`: on editor start makes res://user_models/{meshes,scenes,materials} if missing
  and adds /user_models/ to .gitignore if missing.
- `export_files.gd`: an EditorExportPlugin (added by plugin.gd) that puts
  model_placeholders.cfg into every export; SnowTrain's web build had no buildings, people or
  cab levers without it. It has no class_name, because its base class isn't in exported games.

Not done yet / ideas: preview of your model in the editor viewport (the slot only swaps at
run time); groups for .glb models via the map; wiring into SnowTrain (loco, carriages).
