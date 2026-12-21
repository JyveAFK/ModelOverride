# Code map

Where things are and how they connect. What it's for and how to use it: [README.md](README.md).
Current state and ideas: [HANDOFF.md](HANDOFF.md).

## How it fits together

- Everything goes through **ModelOverride**, a static class (no autoload). It turns an id
  like `train/engine` into your model, or says there isn't one.
- At run time there are two ways in: a **ModelSlot** node in a scene (its children are the
  placeholder), or `ModelOverride.instantiate(id)` from code (the placeholder comes from
  `model_placeholders.cfg`).
- In the editor, `plugin.gd` adds the **Models** dock, which lists the ids and edits the map
  through ModelOverride. The game doesn't need the plugin or the dock.
- `ModelOverride.notifier().changed` fires when the settings or the map change; the dock
  refreshes on it.

| File | Holds | Committed? |
| --- | --- | --- |
| `res://model_placeholders.cfg` | ids made from code, and their placeholder scenes | yes |
| `<models folder>/model_map.cfg` | which of your models goes with which id, plus extras | no |
| `user://model_override.cfg` | on/off and the other folder, this machine only | no |

The models folder is `res://user_models` (gitignored) unless another is set in the dock.

## Scripts

**`addons/model_override/`: the addon, run-time part**
- `model_override.gd` (`ModelOverride`): settings, placeholder registry, map entries, finding
  a model (map first, then by name), loading and caching (including run-time glTF), extras
  (`apply_extras`), and warn-once fallbacks. Used by every other part.
- `model_slot.gd` (`ModelSlot`): on `_ready` in the game, swaps its placeholder children for
  `ModelOverride.instantiate_override(id)`. Keeps direct `Marker3D` children, has
  `get_marker()`, and places `dicAttach` nodes on markers.
- `model_override_notifier.gd` (`ModelOverrideNotifier`): only carries the `changed` signal,
  because a static class can't have one.

**`addons/model_override/`: editor only**
- `plugin.gd` (set in `plugin.cfg`): adds and removes the dock; makes `user_models/` and its
  `.gitignore` line when missing; adds the export step below.
- `export_files.gd`: puts `model_placeholders.cfg` into every exported game.
- `dock/model_override_dock.gd`: the Models dock. UI built in code; reads and writes through
  ModelOverride. Also holds the `.gitignore` helpers `plugin.gd` uses.
- `dock/slot_scanner.gd` (`ModelSlotScanner`): finds ModelSlots by reading `.tscn` text.
  Depends on the names `model_slot.gd` and `strModelId`.

**`demo/`**
- `demo.tscn` + `demo.gd`: the main scene. An engine ModelSlot (`demo/engine`) and crates made
  from code (`demo/crate`, placeholder `placeholders/crate.tscn`). The tests use it too.

**`tools/`: headless checks** (commands in the README)
- `check_scripts.gd`: loads every script and shader to catch errors.
- `test_model_override.gd`: tests ModelOverride, ModelSlot and the scanner, with the demo
  scene and a throwaway folder. Puts this machine's ModelOverride settings back afterwards.

## Using it in another project

Copy `addons/model_override/` and enable the plugin; see "Drop it in" and "Registering
placeholders" in the README. The game also needs its own `model_placeholders.cfg` if it calls
`instantiate(id)` (the dock writes it). See "Exporting a
game" in the README for the export filter to set. Nothing in `demo/` or `tools/` is needed.

## Where to start for common jobs

- **Wrong model, or a fallback you didn't expect:** `find_override_path`, `_get_template` and
  `describe` in `model_override.gd`.
- **New extra per model:** `DIC_ENTRY_DEFAULTS` and `apply_extras` in `model_override.gd`, then
  a row in `_build`, `_fill_entry` and `_commit` in the dock.
- **Swapping, markers or attached nodes in a scene:** `model_slot.gd`.
- **An id missing from the dock:** `slot_scanner.gd` for scenes, `model_placeholders.cfg` for
  code.
- **New file type:** the `ARR_*_EXTENSIONS` lists and `_get_template` in `model_override.gd`,
  and the file filters at the top of the dock.
- **What happens when the editor opens:** `plugin.gd`.
- **After any change:** add to `tools/test_model_override.gd` and run both tools.
