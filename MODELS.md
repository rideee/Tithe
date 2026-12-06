# Models made by Kimi

Reusable model catalogue for Tithe. **Whenever Kimi creates or changes a model, add/update its entry here immediately:** what it represents, where the files are, its pivot/scale/rig conventions, and how the game uses it. Licences belong in [ASSETS.md](ASSETS.md); session history belongs in [KIMI.md](KIMI.md).

All models below are original CC0 1.0 assets generated locally in Blender. Paths are repository-relative; in GDScript prefix them with `res://`. Preview PNGs sit next to the models unless noted otherwise.

## Legendary weapons and shield

Convention: grip at the origin, blade/main axis along **+Y in Godot** (+Z in Blender). Models are selected by the item's `unique` key through `WeaponMesh.UNIQUE_MODELS`; `Items.look` passes that key through the worn weapon model array. `WeaponMesh.create` scales the model and applies `WornLook`; do not overwrite the custom materials with the ordinary item tint. Inventory/equipment/action-bar icons come from `ItemIcons.icon_for(item)`.

| Unique key / item | What the model is | Model and preview | Generator |
|---|---|---|---|
| `tithe_taker` — Tithe Taker | Broad blued-steel sword with a coin-slot fuller, five riveted gold coins, claw guard, oxblood grip and tithe-coin pommel. | `assets/props/TitheTaker.glb`, `TitheTaker_preview.png` | `tools/make_tithe_taker.py` |
| `widowmaker` — Widowmaker | Crescent executioner's axe with a widow's gold ring. | `assets/props/Widowmaker.glb`, `Widowmaker_preview.png` | `tools/make_legendaries.py` |
| `dead_bell` — Dead Bell | Great sword with bell-shaped guard and pommel. | `assets/props/DeadBell.glb`, `DeadBell_preview.png` | `tools/make_legendaries.py` |
| `last_confession` — Last Confession | Needle stiletto with a cross guard and rosary. | `assets/props/LastConfession.glb`, `LastConfession_preview.png` | `tools/make_legendaries.py` |
| `plague_sisters` — Plague Sisters | Curved sickle-daggers with patina, a green vein and gem. The game holds one in each hand. | `assets/props/PlagueSisters.glb`, `PlagueSisters_preview.png` | `tools/make_legendaries.py` |
| `poachers_pride` — Poacher's Pride | Antler bow decorated with trophy teeth. | `assets/props/PoachersPride.glb`, `PoachersPride_preview.png` | `tools/make_legendaries.py` |
| `martyrs_shield` — Martyr's Shield | Heater shield with an iron cross and glowing halo; mounted on `lowerarm_l`. | `assets/props/MartyrsShield.glb`, `MartyrsShield_preview.png` | `tools/make_legendaries.py` |

## Legendary wearable parts

These are modified, fully skinned Quaternius character parts, not static props. Both gender variants are required. Rigid decorative details are bound to the appropriate existing bones (`Head`, hands, lower arms or feet), so they follow normal animations. `Items.UNIQUE_PARTS` maps the unique key to the base filename; `Items.look` appends `_Male`/`_Female` and marks the part to keep its own materials instead of entering the regular clothing tint shader.

| Unique key / item | What the model is | Files (`assets/characters/`) | Preview (`assets/props/`) |
|---|---|---|---|
| `penitent_hood` — Penitent Hood | Black penitent hood with a hemp cord. | `PenitentHood_Male.gltf/.bin`, `PenitentHood_Female.gltf/.bin` | `PenitentHood_Male_preview.png`, `PenitentHood_Female_preview.png` |
| `thiefs_hands` — Thief's Hands | Dark gloves with brass studs and buckles. | `ThiefsHands_Male.gltf/.bin`, `ThiefsHands_Female.gltf/.bin` | `ThiefsHands_Male_preview.png`, `ThiefsHands_Female_preview.png` |
| `gravediggers_boots` — Gravedigger's Boots | Heavy boots with iron toes and shin straps. | `GravediggersBoots_Male.gltf/.bin`, `GravediggersBoots_Female.gltf/.bin` | `GravediggersBoots_Male_preview.png`, `GravediggersBoots_Female_preview.png` |

Generator for all three: `tools/make_wearables.py`. The original Quaternius base assets are CC0; the modified variants are also CC0.

## Legendary jewellery

| Unique key / item | What the model is | Model and preview | Generator |
|---|---|---|---|
| `broken_vow` — Broken Vow | Split silver ring with a fractured ruby. Used for its own ground/icon model; worn rings have no character attachment. | `assets/props/BrokenVow.glb`, `BrokenVow_preview.png` | `tools/make_wearables.py` |

`ItemModel.create(base_name, unique)` handles this model directly.

## Ordinary equipment

| Game item | What the model is | Model and preview | Integration |
|---|---|---|---|
| `iron_cap` — iron helmet | Forged, ribbed steel helmet with eight plates, a brass riveted rim, side washers and a tapered nasal guard. | `assets/props/IronCap.glb`, `IronCap_preview.png` | Automatically returned by `ItemModel.cap(tint)`. Centre of the head is the origin; preserve `ItemModel.CAP_RADII` for hair fitting. Only the `Steel` mesh receives the item tint; dark ribs and brass trim retain their colours. |

Generator: `tools/make_iron_cap.py`.

## Animated forest chests

Three interchangeable chest props with the same scale and interface. **Not yet connected to gameplay/loot logic.**

- Location: `assets/props/chests/ForestChest_<Variant>.glb`.
- Common dimensions: **1.10 × 0.68 × 0.74 m**; root at floor centre; Godot front is +Z.
- Separate nodes: `Body` and `Lid_Pivot`; lid meshes are children of `Lid_Pivot`.
- Rear hinge pivot in glTF/Godot local coordinates: approximately **(0, 0.66, -0.358)**.
- Included animation: **`Open`**, frames 1–36 at 24 fps, from closed to 105° open. Prefer playing this action instead of reconstructing the rotation manually.
- PBR: separate Albedo/Normal/Roughness PNGs in `assets/props/chests/textures/`; textures are also embedded in each GLB.
- Packed editable sources: `tools/chest_sources/ForestChest_<Variant>.blend` (excluded from Godot import with `.gdignore`).
- Closed/open renders and `ForestChests_Overview.png` are in `assets/props/chests/`.
- Actual counts and export read-back: `assets/props/chests/manifest.json`.
- Static preview/download page: `tools/chest_preview/index.html` (serve the repository root so its relative asset links work).

| Variant | Appearance and intended use | Triangles | Mesh nodes |
|---|---|---:|---:|
| `Clean` | Clean, simple chest made from pale raw boards, visible wood grain and nails, no dirt. | 6132 | 5 |
| `Mossy` | Weathered forest chest with dark wood, dried mud, moss in seams and at the base, rusty fittings. | 7092 | 7 |
| `Heavy` | Thick dark hewn boards, metal corner protectors, riveted straps, iron lock/hasp, scratches and forest dust. | 8316 | 7 |

Generator: `tools/make_forest_chests.py`.

## Checklist for a new model

1. Add the model, textures and a preview in the appropriate asset directory.
2. Add or update its entry in this file, including purpose, exact path, dimensions, origin/pivot, rig/animation and integration key.
3. Record the generator and licence in [ASSETS.md](ASSETS.md).
4. Keep editable sources outside Godot's asset import path when practical.
5. Update [KIMI.md](KIMI.md) with what was changed and what was verified. Ask Michał before running tests.
