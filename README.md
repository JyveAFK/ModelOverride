# ModelOverride

A Godot 4.8 addon for swapping placeholder models for your own, without your models ever
going to GitHub. Games keep shipping their placeholders; on your machine, anything you drop
in `user_models/` (or map in the **Models** dock) is used instead. Updating a game or the
addon only ever touches placeholders, so your models survive every pull.

![The Models dock](docs/dock.png)

## How it works

- Game code never loads a placeholder by path. It asks for a stable **id**, like
  `train/engine`: either a **ModelSlot** node in a scene (its children are the
  placeholder), or `ModelOverride.instantiate("train/engine")` from code.
- **`user_models/`** in the project (gitignored) holds your models. If it has one for an id,
  that's used; otherwise the placeholder. A model you mapped that's missing or won't load
  falls back to the placeholder with a warning in the output.
- **`user_models/model_map.cfg`** says which of your files goes with which id, plus extras
  for later: particles at a marker, an animation to play, a material, scale, offset and
  rotation. Paths in it are relative to the folder, so the folder can move.
- **Use my models** (on/off) and **Look in another folder** are kept in
  `user://model_override.cfg`: this machine only, never in the repo.
- The **Models** dock is editor only. There's nothing in the game for players.

## Drop it in

1. Copy `addons/model_override/` from this repo into the project's `addons/`.
2. Project > Project Settings > Plugins: enable **ModelOverride**. It makes
   `user_models/meshes`, `user_models/scenes` and `user_models/materials`, adds
   `/user_models/` to the project's `.gitignore` and adds the **Models** dock (next to
   the Inspector).
3. Turn the game's placeholders into ids (next section).

Nothing is needed at run time: `ModelOverride` is a static class, no autoload. The game
still runs with the plugin off; you just don't get the dock.

## Registering placeholders

**In a scene (best for models with scripts on them, like a loco with TrainCar):**

1. Add a `Node3D` where the model goes, set its script to
   `addons/model_override/model_slot.gd` (it shows as **ModelSlot**).
2. Move the placeholder meshes under it. Keep any marker nodes (like `Smoke`) as
   `Marker3D` children: they're kept when your model is swapped in.
3. Set **strModelId** to a stable id, e.g. `train/engine`. Use `/` to group them; the id is
   also the path your model is found by (`user_models/scenes/train/engine.glb`).
4. Optional: **dicAttach** moves other nodes onto your model's markers after a swap. For
   example `../Smoke` → `Smoke` puts a smoke emitter where your model's chimney is.

The dock finds every ModelSlot by reading the project's `.tscn` files; there's no list to
keep up.

**From code (for things the game spawns):**

1. In the dock, under **Register an id made from code**, give the id and the placeholder
   scene and press **Register**. That writes `res://model_placeholders.cfg`, which is
   committed with the game:
   ```ini
   [placeholders]
   "train/carriage"="res://game/carriage.tscn"
   ```
2. In code: `var nodCar: Node3D = ModelOverride.instantiate("train/carriage")`.

Other calls: `ModelOverride.has_override(id)`, `instantiate_override(id)` (yours or null),
`describe(id)`, and on a slot `get_marker("Smoke")` (your model's marker first, then the
placeholder's) and the `model_ready(nodModel, bolOverride)` signal.

## Your models folder

```
user_models/              (gitignored)
  model_map.cfg           written by the dock
  scenes/                 .tscn .scn .glb .gltf, in subfolders as you like
    train/engine.glb      found by name for the id train/engine, no map entry needed
  meshes/                 .res .tres .obj meshes (also found by name: meshes/<id>.res)
  materials/              materials your models use
```

Either name a file after its id and it's picked up automatically, or pick any file for an
id in the dock. A running game remembers what it found: after adding a file while it runs, call
`ModelOverride.read_again()` (or start it again). The map file looks like this (anything left at its default isn't written):

```ini
[train/engine]
scene="scenes/train/engine_v2.glb"
particles="scenes/fx/steam.tscn"
particles_marker="Smoke"
animation="wheels"
scale=Vector3(1.1, 1.1, 1.1)
offset=Vector3(0, 0.05, 0)
rotation=Vector3(0, 180, 0)
notes="Blender export, faces +Z so turned round"
```

**Look in another folder** points at any folder instead (e.g. one shared by all your
projects). Inside the project, files are imported as normal. Outside it, `.glb`/`.gltf`
are loaded at run time (no import settings), `.tscn`/`.res` work if they only use files
from that folder, and `.obj` can't be used.

## The contract for your models

So a model drops straight in where the placeholder was:

- **Origin at the base**, where the placeholder's origin is (for a train car: the middle,
  at rail-top height).
- **Faces -Z** (Godot's forward) and is in **metres**. Blender glTF exports usually face +Z:
  set rotation y = 180 in the dock rather than re-exporting.
- **Markers by name**: an empty/`Marker3D` named like the placeholder's markers (`Smoke`,
  `Lamp`, ...) is where effects attach. Missing ones fall back to the placeholder's.
- Anything else (fix-ups for scale or position) goes in the map, not the model.
- Groups and scripts don't come from `.glb`. If the game needs them (e.g. a `wheels`
  group), wrap the `.glb` in a small `.tscn` in `user_models/scenes/` and add them there.

## Exporting a game

With the plugin enabled, `model_placeholders.cfg` goes into every export by itself (Godot
leaves `.cfg` files out by default, and without it everything made with
`ModelOverride.instantiate("id")` is missing in the exported game). With the plugin off, add
`model_placeholders.cfg` to the export preset's **Filters to export non-resource
files/folders** yourself. ModelSlot nodes don't need it.

One setting in the export preset (Project > Export > Resources):

- **Filters to exclude files/folders from project:** add `user_models/*` to keep your own
  models out of the build. Git ignores that folder, but a normal export includes it, and
  models named after their id would be used.

## Updating

Your files are only in `user_models/` and `user://`, so updating is just replacing the
project's `addons/model_override/` with the new one from this repo. (A git submodule of the
whole repo won't work: it has its own `project.godot`, and Godot skips folders with one.)

## This repo

- `addons/model_override/`: the addon.
- `demo/demo.tscn`: an engine ModelSlot (red box placeholder with a `Smoke` marker) and three
  crates made from code. Drop a model at `user_models/scenes/demo/engine.glb` and run.
- `tools/check_scripts.gd`: loads every script to catch errors.
  `godot --headless --path . -s tools/check_scripts.gd`
- `tools/test_model_override.gd`: 33 checks of finding by name, the map, extras,
  fallbacks, run-time glTF, ModelSlot swaps and markers, and the dock's scanner. Your own
  settings are put back afterwards.
  `godot --headless --path . -s tools/test_model_override.gd`
