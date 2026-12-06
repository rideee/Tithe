# Models made by Kimi

Reusable model catalogue for Tithe. **Whenever Kimi creates or changes a model, add/update its entry here immediately:** what it represents, where the files are, its pivot/scale/rig conventions, and how the game uses it. Licences belong in [ASSETS.md](ASSETS.md); session history belongs in [KIMI.md](KIMI.md).

All models below are original assets generated locally in Blender. Current releases use CC BY-SA 4.0 as specified in [ASSETS.md](ASSETS.md); versions previously published under CC0 1.0 remain CC0. Paths are repository-relative; in GDScript prefix them with `res://`. Preview PNGs sit next to the models unless noted otherwise.

## Legendary weapons and shield

Convention: grip at the origin, blade/main axis along **+Y in Godot** (+Z in Blender). Models are selected by the item's `unique` key through `WeaponMesh.UNIQUE_MODELS`; `Items.look` passes that key through the worn weapon model array. `WeaponMesh.create` scales the model and applies `WornLook`; do not overwrite the custom materials with the ordinary item tint. Inventory/equipment/action-bar icons come from `ItemIcons.icon_for(item)`.

| Unique key / item | What the model is | Model and preview | Generator |
|---|---|---|---|
| `tithe_taker` — Tithe Taker | Refined broad blued-steel sword with a dense tapered blade, honed edges, recessed ember inlay and five minted gold coins with raised rims/crosses. Rounded layered claw guard, oxblood leather grip with a dark spiral seam and embossed coin pommel. Separate glTF-safe PBR maps; six batched material groups. | `assets/props/TitheTaker.glb`, `TitheTaker_preview.png`, `TitheTaker_detail.png` | `tools/refine_tithe_taker.py` |
| `widowmaker` — Widowmaker | Reference-traced crescent executioner's axe with reinforced solid blade roots, three smaller constrained-Delaunay apertures per side and continuous double-sided honed bevels. Layered socket, tapered ash haft and mourning-cloth grip. PBR maps embedded. | `assets/props/Widowmaker.glb`, `Widowmaker_preview.png`, `Widowmaker_detail.png` | `tools/refine_widowmaker.py` |
| `dead_bell` — Dead Bell | Refined great sword with a dense fullered blade, continuous honed facets and incised toll marks. Swept forged guard suspends two genuinely hollow cast-bronze bells with inner walls, raised bands, crown loops and iron clappers; a third bell forms the pommel. Aged bronze/verdigris, funerary steel and black leather use embedded PBR maps. | `assets/props/DeadBell.glb`, `DeadBell_preview.png`, `DeadBell_detail.png` | `tools/refine_dead_bell.py` |
| `last_confession` — Last Confession | Refined trihedral, hollow-ground needle stiletto with polished edges. One-piece bevelled silver cross guard with recessed inlay and an ebony relic centre; tapered black-leather grip with fine bronze wire. Connected seven-bead ebony/bone rosary with metal links and a bronze cross pendant. Embedded PBR maps. | `assets/props/LastConfession.glb`, `LastConfession_preview.png`, `LastConfession_detail.png` | `tools/refine_last_confession.py` |
| `plague_sisters` — Plague Sisters | Refined asymmetric sickle-dagger with a smooth curved profile, honed inner edge, multiscale steel patina and fine branching poison veins on both faces. Curved thorn guard, faceted green gem with bezel/retaining claws, fitted leather grip and drop pommel. Embedded PBR maps. The game holds one in each hand. | `assets/props/PlagueSisters.glb`, `PlagueSisters_preview.png`, `PlagueSisters_detail.png` | `tools/refine_plague_sisters.py` |
| `poachers_pride` — Poacher's Pride | Refined antler bow with continuous tapered limbs, organic curved tines and separate dark horn tips. Taut string with central serving and nocking markers; fitted leather grip and three curved ivory fangs on a draped, lashed trophy cord. Embedded PBR maps; original grip pivot and limb orientation preserved. | `assets/props/PoachersPride.glb`, `PoachersPride_preview.png`, `PoachersPride_detail.png` | `tools/refine_poachers_pride.py` |
| `martyrs_shield` — Martyr's Shield | Refined convex oak heater shield with plank seams, a continuous forged rim and peened rivets around the full outline. One-piece bevelled iron cross, warm halo and luminous heart relic; rear leather enarmes, buckles and handhold complete the model. Embedded PBR maps; original pivot and `lowerarm_l` mounting preserved. | `assets/props/MartyrsShield.glb`, `MartyrsShield_preview.png`, `MartyrsShield_detail.png` | `tools/refine_martyrs_shield.py` |

## Legendary wearable parts

These are modified, fully skinned Quaternius character parts, not static props. Both gender variants are required. Rigid decorative details are bound to the appropriate existing bones (`Head`, hands, lower arms or feet), so they follow normal animations. `Items.UNIQUE_PARTS` maps the unique key to the base filename; `Items.look` appends `_Male`/`_Female` and marks the part to keep its own materials instead of entering the regular clothing tint shader.

| Unique key / item | What the model is | Files (`assets/characters/`) | Preview (`assets/props/`) |
|---|---|---|---|
| `penitent_hood` — Penitent Hood | Refined, subdivided charcoal-cloth hood with woven PBR texture, sewn opening/hem and running stitches. Michał explicitly rejected all neck ropes, knots and dangling cords; the final model contains only the hood and its sewn details. Both gender rigs and original skinning preserved; batched into two material meshes per gender. | `PenitentHood_Male.gltf/.bin`, `PenitentHood_Female.gltf/.bin`; sources `tools/model_sources/PenitentHood_*.blend` | `PenitentHood_Male_preview.png`, `PenitentHood_Male_detail.png`, `PenitentHood_Female_preview.png` |
| `thiefs_hands` — Thief's Hands | Dark gloves with brass studs and buckles. | `ThiefsHands_Male.gltf/.bin`, `ThiefsHands_Female.gltf/.bin` | `ThiefsHands_Male_preview.png`, `ThiefsHands_Female_preview.png` |
| `gravediggers_boots` — Gravedigger's Boots | Refined, subdivided dark-brown leather boots with matte-black original cuffs, ankle bands, toe trims and fittings; added fitted straps, blackened buckles, restrained stitching and small black tokens. No spherical toe caps. Separate leather/black-leather/blackened-iron materials with PBR maps. | `GravediggersBoots_Male.gltf/.bin`, `GravediggersBoots_Female.gltf/.bin` | `GravediggersBoots_Male_preview.png`, `GravediggersBoots_Female_preview.png` |

Original generator for all three: `tools/make_wearables.py`. Refined Gravedigger's Boots generator: `tools/refine_gravediggers_boots.py`; editable sources are in `tools/model_sources/GravediggersBoots_<Male|Female>.blend`, and generated PBR maps are in `assets/characters/textures/Gravediggers_*`. The original Quaternius base assets are CC0; current modified variants use CC BY-SA 4.0 according to ASSETS.md.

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
