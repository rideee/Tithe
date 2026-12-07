# Tithe: guide for Claude

Dark 3D hack and slash inspired by Diablo 2, co-op for up to 4, Godot 4.7.2. Also read the [game design](docs/projekt-gry.md) (Polish, full of spoilers). Points marked **(P)** there are Claude's proposals, not the author's decisions.

**After every stage update this file and the status in the game design. Keep this file short.**

## Working rules

- Write to the author in Polish. Code, comments, commits and this file are in English; the game design stays in Polish.
- The author has little Godot experience: Claude writes code and scenes, the author decides and playtests.
- Commit and push finished, tested changes without asking. Branches when useful.
- **Release only with explicit consent.** Offer a build for testing first.
- Ask before downloading anything, naming file, source and size. Assets need a licence that allows a public repository (ideally CC0) and an entry in [ASSETS.md](ASSETS.md).
- **Licences (decided by the author 2026-12-06, applies to Claude and Kimi):** code (scripts, shaders, scenes, tools, Blender generator scripts) is GPL-3.0-or-later ([LICENSE](LICENSE)); own assets made for Tithe (models, their textures and previews) are **CC BY-SA 4.0**, not CC0; versions published earlier as CC0 stay CC0. Third-party assets keep their licences (ideally CC0) in ASSETS.md. Kimi: KIMI.md, MODELS.md and the docstrings of `tools/make_*.py` still call own models CC0; update them to CC BY-SA 4.0 and record new models that way.
- The repository is public: no private data.
- **Fixed locations are editable scenes (author's rule, 2026-12-06, applies to Claude and Kimi):** new parts of villages and every future fixed place (the monastery, towns, camps) are built like `scenes/village.tscn`: `@tool` nodes the author moves and turns in the Godot editor, settings in the inspector, a preview only in the editor (internal children, not saved), and the game reads the layout from the scene. No layouts as constants in code; reuse the `Village*` nodes where they fit. Random parts (the forest) stay generated.
- **Kimi (another model) also works on this project** and keeps its notes in [KIMI.md](KIMI.md). Read it at the start of work to know what it did or is doing; pull before starting and avoid overwriting its changes. Reusable models made by Kimi are catalogued in [MODELS.md](MODELS.md): purpose, exact paths, pivots, scale, rigs and integration keys. Kimi updates that catalogue whenever it adds a model.

## Status (2026-12-05)

Version 0.1 in progress; it is released only after the whole first act (the author's decision 2026-12-06). The plan of the act (areas, quests, build order) is in chapter 7 of the game design.

| Step | Status |
|---|---|
| 1. Movement, dodge, network | Done, author tested 4 players locally |
| 2. Combat, first enemies | Works, adjusted after feedback, balance not judged |
| 3. Loot, inventory, stash, saves | Works, adjusted after feedback |
| Interface rework, portals, potions, key bindings | Approved by the author (2026-12-06) |
| 4. Levels, stats, first skills | Approved by the author (2026-12-06); balance will still change later |
| Fixes after the author's playtest (dev15–dev23) | Approved by the author (2026-12-06) |
| Basic sounds and music (dev24–dev28) | Approved by the author (2026-12-06) |
| **5. Random maps, camp, merchant** | **In progress:** forest from a seed with enemy groups (dev29); village with people, merchant and smith, forest as a path north (dev30); bigger forest with cave, animals, first quest, waypoints, region map, fog of war (dev31); fixes after feedback: characters can be deleted in the menu (moved to `save/deleted`), the monk greets from 16 m, no point reminders above the bar (dev32); animals with smooth normals and fur (dev33); the bear rears up to strike and drops the ring where it falls, dagger hits give focus, waypoints glow once found, draggable quest tracker under the windows, rounded clumps on the map, no white fringe on leaves (dev34); music alternates two tracks (dev35); worn surfaces on own legendary models, test role `legend_look` (dev36); testing tools pick legendary items one at a time from a list (dev37); legendary clothes on a hero without the orange glow, relief in metres, leather patches visible from the game camera, steady camp wake-up test (dev38); photographed leather, steel, wood and cloth (ambientCG) on legendary models, rings and amulets, with a made-up sky for metal to reflect (dev39); forest chests are Kimi's models, mossy near the village and iron-bound from level 3, lid opens with the model's `Open` clip, no plants through them, test role `chests` (dev40); quest log button on the bar, groups wake 50 m away (runners 34 m, ambushes 11–15 m), shouts about a heroine say "her", draggable effect icons with hints (`EffectBar`), the she-bear's cave holds an iron-bound chest that opens when she dies (ring and loot for each hero), she and her cubs keep to their cave (`CAVE_LEASH`), a waypoint by the cave (dev41); dagger grip back as in dev40 (the dev41–42 changes were wrong), Polish texts addressed to a heroine use `key.f` variants (`Lang.t`), WornLook leaves surfaces with their own texture maps alone (dev42); daggers show their edge from above (blade turned round its axis, `DAGGER_EDGE_TURN`), test role `daggers` (dev44); the dev40 grip stays, legendary daggers turn their edge up too, and only while running both daggers tilt outwards round the fingers (`DAGGER_SPREAD`) so the tips stay off the body (dev45); the Plague Sisters turn a further 180° (`UNIQUE_DAGGER_TURN`) so their glowing string faces up (dev46); F12 (`reset_layout`, `Hud.reset_layout`) puts every moved window and interface element back in its default place (dev47); default places of windows, chat, minimap, tracker, effects, session info and FPS keep to a 16:9 strip in the middle of wider screens (`UiStyle.frame`) (dev48); campfire benches lie across the way to the fire, houses are set back and skewed unevenly (`skew` in `Village.HOUSES`, door lamps follow them, maps draw their turned outlines), the huntress warms herself at the campfire, screenshot role `village_look` (dev49); the huntress sits on the campfire bench (`Sitting_Idle_Loop`, a person's own `idle` in `Village.PEOPLE`); `prepare_assets.gd -- <unpacked packs> animations` rebuilds only the animation library, now with the two sitting clips (dev50); the village layout is the scene `scenes/village.tscn` (nodes `VillageHouse`, `VillagePerson`, `VillageThing`, `VillagePen`, `VillageCampfire`, `VillageMarker`, lights; group Camp holds the campfire props and the stash chest) that the author edits in Godot; `Village.houses()/people()/things()/pens()` read it, the fence and gate stay in code (dev51); the campfire is a `VillageCampfire` node in the Camp group (`Village.campfire()`); hero spawns, portals home and the village waypoint are `VillageMarker` nodes in the Navigation group (Kimi); tests no longer judge which way houses face, only that none hides a person from the default camera (dev52); the forest is one wide area as in Diablo 2 (`ForestMap._lay_area`: a 5 × 5 block of 48 m cells with 3–6 edge cells cut off, borders open, a line of trees with a gap or closed, a random tree of `ways` keeps everything reachable, the end in the last row, the cave in a far corner, enemy level up to `MAX_LEVEL` 3) (dev53); the area stretches north as a winding band 3 cells wide and `ROWS` 8 long with side pockets; a trodden trail (`ForestMap.trail`, `trail_distance`) runs from the gate to the end, drawn by `ground.gdshader` from a trail texture, kept free of trees and plants, and drawn faintly on the minimap, Tab map and region map; the maps no longer draw clumps of trees and rocks (dev54); enemies farther than `Enemy.SLEEP_DISTANCE` 70 m from every hero sleep (`asleep`: no AI, movement, state packets or push from others) and wake under 60 m or when hit; each computer also hides and stops the models of enemies that far from its own hero; test role `swarm` (dev55); maps show an enemy only within `Minimap.ENEMY_SIGHT` 24 m of the hero and in sight (1.5 s memory behind a tree); the bar has the quest log before the skills; own weapon models can move the middle of their handle into the fist (third value in `WeaponMesh.UNIQUE_MODELS`, Tithe Taker), test role `grips` (dev56); colour maps of Kimi's refined legendary models are sRGB-encoded (his `save_map` stored linear values, the game showed them nearly black; `tools/refine_*.py` now encode them, the shipped GLB/glTF maps were converted once), the boots' matte black parts get their tint as glTF base colour factor (`tint_exported_materials`), and `WornLook.painted` lowers the metal of textured parts to `MAX_METALLIC` so they do not reflect only the night (dev57); one-handed swords and axes sit in the measured fist like the two-handed ones (`WeaponGrip.hand_on_weapon`, grip through the middle of the fist along the knuckles, both hands), the carried angle bends the wrist (`PoseModifier.blade_tilt`) instead of turning the weapon in the fist, a second weapon closes the left fist; skinned legendary clothes take their photo detail by UV (`use_uv` in `worn.gdshader`; triplanar in model space swam on moving gloves); the Penitent's hood is light grey linen; the developer free camera (End) moves with WASD or arrows, Space/Ctrl or PgUp/PgDn, and the hero stands still while it is on (dev58); falling items make a quiet sound by material (`Loot.drop_sound`: metal for weapons, a small ring for jewellery, glass for potions, leather otherwise) and an unknown legendary one rings a low bell with a rising shimmer; the sounds are synthesised by `tools/make_drop_sounds.py` (own, CC BY-SA 4.0) (dev59); drop sounds come from CC0 recordings: weapons and jewellery from rubberduck's metal pack, the legendary drop is a lowered gong and singing bowl from BigSoundBank over a deep thump, solid like a loot filter alert (`tools/make_drop_sounds.py <decoded recordings>`, originals in `packs/sounds`) (dev60); every legendary item found (enemies, chests, testing tools) strikes the gong, now 1.75 s long; `ground_add` carries "found", "dropped" (from a bag: the plain sound) or "" (silent: items already lying when a hero joins) (dev61); next the first act grows by the plan in chapter 7 of the game design |

Working: menu, solo, host/join by IP, warrior (heavy blow, shield block only with a shield, second weapon, two-handed weapons held in both hands, war cry that gives fury) and rogue (2 attacks each), thug, knifer, crossbowman, a fenced village (houses from modules, monk, merchant, smith, elder, huntress; trade: buy, sell, buy back, potions and scrolls, unknown items as a gamble) with a gate to the forest from the host's seed: a winding main path north to its end with short side branches (walls of trees between parts, enemy groups that wake when a hero comes near and grow stronger deeper in; the corner shows the place and its level; the map shows the ground, passages and the village), saved characters, random loot, visible gear, shared stash, gold, potions and scrolls dropped by enemies, identification by scroll or monk, conversations, two-way player portals, life/resource potions, regeneration and leech (from items only), choosing the content of every slot by clicking it, legendary items with powers, attribute requirements, two views from behind (F9 over the shoulder, F10 hero in the middle; F11 resets), sounds of combat (hero voices: men's and women's hurt and death; real bow and crossbow shots), loot, portals and menu clicks (no window open/close sound, the author did not like it) with a campfire and forest in the background, quiet music with pauses, alternating Medieval: Exploration and Dark Forest Theme (`Sound.PLAYLIST`, author's choice) (Esc → Sound sets five volumes; no footsteps, the author did not want them), aim help near the crosshair, target frame, minimap and Tab map, Alt for item names, chat (Enter, draggable), Esc menu opening the general, camera, screen/graphics, map and key windows (checkboxes, sliders, side-by-side buttons), window/borderless/centred picture modes, solo pause in the Esc menu, camera turned with the middle button, death screen, level banner, options (key bindings with alternatives, hidden helmet, numbers on globes, FPS counter, save and quit), language files.

### For step 5

- Done: the forest (`ForestMap` layout: 48 m cells, wobbly walls, cave in a branch dead end, POIs, pack styles group/wolves/pair/ambush/cave; `Scenery` builds it with clumps; `Combat._update_packs` makes groups near heroes, `raise_alarm` shouts and calls runners), the village (`Village`: houses only by the north and west fence facing the camera, pens with `Grazer` animals; `World.camp_area` is the safe area), trade (`Shop`), talks (`Dialogs`; options with `if` conditions), quests (`Quests`, saved in `Save.character.quests/tracked`; panel `QuestPanel`, key J), waypoints (`ForestMap.waypoints()`, unlocked in `Save.character.waypoints`, request `waypoint`), region map (`RegionMap`, key M, also the travel window), fog of war (`World.revealed`). Animals use `AnimalModel` (same calls as `CharacterModel`): normals are smoothed once per mesh (keeping skins and the bear's blend shapes) and `shaders/fur.gdshader` draws fur projected in model space, with look keys `density`, `patches`, `patch_color`. Level of a place: `Combat.place_level(pos)` for enemies, `area_level(pos)` with NG+ for loot; enemies keep their own `level`.
- The fields (dev67): a second area beyond the end of the forest path, laid by `ForestMap._lay_fields` as further rows of the same cell grid (`FIELD_ROWS` × `FIELD_WIDTH`, edge cuts, its own `ways` tree from `field_entry`; `map.area[cell]` is "forest" or "fields", `area_at(pos)` adds "village"). Inside the fields borders are open or "partial" (a fence with a gap: `fences()`, built by `Village.fence_lines`); fields meet the forest only at `exit_joint` (end ↔ `field_entry`). Kinds "field" (rows of straw-tinted grass, `Scenery._crops`, with burned patches) and "pasture"; POIs "farm" (`Village.ruin`: charred walls without a roof, embers, smoke) and the "barn" (`Village.barn`, 6×8 brick, door south) in the far row; the trail (`road`) leads to the barn. Levels `FIELD_LEVEL` 3 to `FIELD_MAX_LEVEL` 5 by depth; packs `FIELD_PACK_STYLES` (group, dogs, pair); the collector pack before the barn: enemy `collector` (mini-boss, four loot rolls) with thugs and crossbowmen; enemy `dog`. Waypoint "fields" by the entry; region map draws fields with furrows, the barn and labels; HUD says "Fields, level N". No barn cellar yet (dungeons come next).
- Next (plan in chapter 7 of the game design, decided 2026-12-06): a dungeon generator from modules (first the barn cellar), swamps, the mercenary camp, the graveyard and crypts, the monastery, the mine and the finale. Quests take several steps and give fixed, known rewards, plus smaller everyday problems of the villagers. Opening (chapter 7, "Początek gry"), done in dev62: `IntroScreen` shows five painted boards (`assets/intro`, made by `tools/make_intro.gd` renders + `tools/paint_intro.py`) on the first entry of a character (`Save.character.seen["intro"]`, off in tests via `Main.intro`) and from the menu button; while it plays `World.intro_playing` stops the hero and greetings. A new hero finds the elder at his welcome spot by the campfire (`VillagePerson.welcome` node ElderWelcome in `scenes/village.tscn`, `Village.welcome_spot()`); he opens `Dialogs.WELCOME` when the hero is near (`World._elder_by_fire`) and moves to his own place only while the hero is outside the village (no walking: the author found the walk clumsy). Once met, the monk no longer calls at the gate. Polish voices (dev63): `tools/voice_lines.tscn` lists who says which page text, `tools/make_voices.py` (run with the Piper venv in `packs/tts-venv`, voices darkman/gosia in `packs/voices`, both CC0, `PYTHONUTF8=1`) writes `assets/voices/pl/<key>.wav`; the men are darkman at different pitches. `Sound.say(key)` plays a line (with the `.f` variant for heroines), `ItemWindows` says each dialog page once per game session (a greeting is not repeated in later talks), `IntroScreen` reads the boards and waits for the voice. The recorded lines are a fixed base until the end of act one (author, 2026-12-07): new or changed texts stay written only; ask before generating any voice. Still to do: a short in-engine scene. Later the main menu is rebuilt completely (to plan with the author).
- Ideas to judge in play: more kinds of parts (ruins, a stream), groups coming back after a while.

### Testing tools

`dev_tools.gd`: typing `/` + `DevTools.CODE` in the chat unlocks them until the game is closed, Home opens them. World changes work only for the host. "Legendaries…" opens a list (window `legends` in `ItemWindows`): name filter, kind buttons, pages, rows "Name [Kind]" from `DevTools.legendary_label`/`item_type` (weapon, armour, jewelry, tool, consumable, other); a click sends `dev` ["legendary", id] and the host drops that one item. Sliders in `DevTools.tuning` multiply drop chances (`loot.gd`), enemy life (new spawns) and enemy damage (`combat.gd`) so the author can pick values; move the chosen ones into the constants (done in dev28: items 60%, potions 8%, enemy damage ×2; and in dev65: gold 15%, life potions 15%, scrolls 5%, `Data.enemy_life_scale` 4, `enemy_damage_scale` 3, both set to 1 in tests). **Remove them before the finished game.** `Save.character.before_tools` and `build.extra_*` belong to them too.

### Known gaps

- Skill tree: only the first place of each branch exists (6 of 18 skills). Both kinds of points can be reset for free at any time (author's decision).
- Leap and lunge do not pass over trees and rocks.
- Groups do not come back once killed (until a new session). Trade is local like the bag (not cheat-proof); goods change every 5 minutes.
- Only one quest (the monk's ring). Animals are low-poly Quaternius/CC-BY models made softer in code (better ones on Sketchfab need an account the author lacks).
- Leaves only got a photo detail layer; real photo-scanned trees would need new assets.
- No ground name filter or shared gold.
- Later (author's notes): a new fire explosion animation. Own legendary models (Kimi, Blender) have no textures; their surface is drawn by `WornLook`.
- Long hair is rigid. Under a helmet it is pressed inside `ItemModel.CAP_RADII`.
- No sideways/backward run animation: legs turn. `CHEST_LIMIT` limits the twist, attacks ignore it.
- Enemies avoid single obstacles with rays, no real pathfinding.
- An awake enemy costs about 0.13 ms of frame (`swarm`: 80 chasing the hero ≈ 70 fps on the author's computer), mostly AI and movement; sleeping ones cost almost nothing.
- Leaves, grass and wood are still stylised. No EXE export.
- Client gear and supplies are not cheat-proof (accepted); the host only cuts absurd values.
- Not tested between two computers or with high ping.

## Code map

Scenes are mostly built in code; `scenes/main.tscn` only starts `main.gd`, `scenes/village.tscn` is the village layout.

| File | Role |
|---|---|
| `settings.gd`, `lang.gd`, `net.gd`, `save.gd`, `sound.gd` | Autoloads: settings and keys, texts, session, saved characters and stash, sounds and music (by name from `assets/sounds`: `hit` = `hit_1`, `hit_2`... at random; heard from the hero, turned like the camera) |
| `main.gd`, `main_menu.gd`, `hud.gd` | Screens |
| `ui_style.gd` | Fonts, colours, panels and theme of the whole interface |
| `action_bar.gd`, `item_windows.gd`, `loot_overlay.gd`, `health_overlay.gd` | Bottom bar; all windows; ground names; health bars |
| `world.gd`, `forest_map.gd`, `scenery.gd`, `village.gd`, `fire_light.gd` | World and players; forest layout (a wide area of cells north of the village gate, borders, levels, enemy groups); look of the map (walls of trees on layer `WALL_LAYER` hide heroes from enemies; dense forest outside as MultiMesh pieces without shadows); village (reads `scenes/village.tscn`, builds houses from `assets/village` modules, the fence and gate); campfire |
| `village_house.gd`, `village_person.gd`, `village_thing.gd`, `village_pen.gd`, `village_campfire.gd`, `village_marker.gd`, `village_layout.gd` | `@tool` nodes of `scenes/village.tscn`: settings in the inspector, preview in the editor only (internal children, not saved), `data()` for the game |
| `minimap.gd` | Minimap in the corner and the large Tab map (same class) |
| `chat.gd` | Chat for everyone; the host adds the author's name |
| `player.gd`, `enemy.gd`, `combat.gd` | Hero, enemy AI, host combat |
| `data.gd` | Balance and enemy looks |
| `items.gd`, `inventory.gd`, `loot.gd` | Item data and maths; bag and worn gear; ground items and supplies |
| `item_icons.gd`, `item_model.gd`, `weapon_mesh.gd`, `worn_look.gd` | Icons rendered from 3D models; own legendary models (plain colours, no UVs) (and rings, amulets) get `shaders/worn.gdshader` by material name: photo textures laid from three sides (steel, wood, leather, cloth, stone for bone) keeping the part's colour, plus a made-up sky for metal |
| `portals.gd`, `portal_model.gd` | Player portals, kept by the host |
| `progress.gd`, `skill_icons.gd` | Levels, attributes, skill data and maths; drawn skill icons |
| `death_screen.gd`, `dev_tools.gd` | Death screen; testing tools |
| `dialogs.gd`, `shop.gd`, `quests.gd`, `quest_panel.gd`, `quest_tracker.gd`, `effect_bar.gd` | Conversations; trade with the merchant and the smith; quests and their log; the tracked goal (under the windows, dragged like the chat); icons of effects on the hero (aura, war cry) with hints, also draggable |
| `animal_model.gd`, `grazer.gd`, `region_map.gd` | Animals (enemies and village cattle); a grazing animal in a pen; the region map and waypoint travel |
| `character_model.gd`, `pose_modifier.gd`, `weapon_grip.gd` | Modular person, pose corrections (cyclone arms, aiming, block). Prefer animation clips and Godot's IK modifiers over code poses. Two-handed weapons: `WeaponGrip` places the weapon in the fist from the measured shape of the hand (haft along the knuckles, edge where the knuckles face); the left hand reaches its place by `TwoBoneIK3D` + `CopyTransformModifier3D` (`_add_grip`), whose targets `PoseModifier` moves; it lets go where the haft swings out of reach (`LET_GO`). Their arms use `TwoHand_*` clips (ready pose in the `hold` node, two-handed attacks) baked by `tools/make_poses.gd`. One-handed swords and axes are placed the same way (`_grip_one_handed`); their carried angle (`CARRY_TURN`) and stabs bend the wrist (`PoseModifier.blade_tilt`), and with a weapon in each hand the left fist copies the closed right one. Unused clips of the Quaternius packs are listed in `tools/prepare_assets.gd` sources |
| `interpolator.gd`, `step_smoother.gd`, `game_camera.gd` | Smooth movement and camera |
| `tools/prepare_sounds.py`, `tools/ogg_to_wav.gd` | Picks and shrinks sounds from the unpacked sound packs (list inside); ogg recordings to cut are decoded first |
| `tools/prepare_assets.gd`, `tools/make_poses.gd` | Prepares assets from unpacked packs; bakes own poses and clips (run after it). The original pack zips (Quaternius kits, both Universal Animation Libraries, base characters, outfits) lie in `packs/`, ignored by git and Godot |

Rules of the code:

- **Solo is a local host**, so there is one code path.
- **The host decides** hits, enemies and life. Players send `Net.send_request`, the host answers with `Net.send_event`. Always check the types of request arguments (use `is bool`, not `== true`).
- **Movement and dodge** are simulated by the owner, others see them smoothed.
- **Saves** in `user://save` have checksums and `.bak` copies; stash transfers use a journal. Tests use their own folder and must never touch real saves.
- **New item or affix:** entry in `items.gd` plus texts in both language files. **Every text** belongs in `lang/en.txt` and `lang/pl.txt`.
- **Build** (`level, stats, skills`) lives in `Save.character.build`, is sent with the `gear` request and always goes through `Progress.sanitize`. Never drop worn items on load: level requirements are only checked when putting things on.
- **New skill:** entry in `Progress.SKILLS` and `BRANCHES`, an icon, texts; the `kind` is handled in `Combat._use_skill` and `Player._perform`.
- **Legendary powers:** key of `Items.UNIQUES`, text `power_text.*`, effect in `Items.attack` (basic attacks), `Progress.shape` (skills) or `Combat`. Use these two functions instead of the raw tables.
- **Requirements:** `Items.requirement`; worn items that are not met stay on and are skipped in `Items.totals`.
- **Slots:** `Save.character.skill_bar` maps an action to `primary`, `secondary`, a skill id or an empty text.
- **Camera direction** comes from `Settings.view_yaw()`, never from the constant. The crosshair of the views from behind stands at `GameCamera.aim_point()`, not in the middle. With `Settings.mouse_captured` (view from behind) nothing on the screen may react to the mouse. While solo is paused only the interface runs.
- **New action:** entry in `Settings.DEFAULT_KEYS` plus an `action.*` text; it appears in the key window by itself.
- **New option:** a row in `ItemWindows.MENUS` (sub-windows in `SUBMENUS`); numbers go in `SLIDERS`, choices in `CHOICES`, switches in `_change_option`; field saved in `Settings`. `Settings.apply_display` changes the real window only for the real settings file, so tests set `Settings.path` first and put the window back to the base size. Godot cannot list display modes: `Settings.resolutions()` offers common sizes that fit the screen. The centred mode keeps the interface scale (canvas_items) and lowers `scaling_3d_scale`, because integer stretch rounds the interface scale down.
- **Severed limbs** are boxes that freeze after 1.6 s; otherwise they roll away.
- **Protocol change:** raise `config/version` in `project.godot`.
- **3D textures need mipmaps** (default in `project.godot`), the campfire has no specular and hair is matt on purpose: otherwise surfaces glitter.
- The visible model moves independently of the physics body, otherwise the picture shakes.
- Map layout must use the given random generator, otherwise players see different maps.

## Testing

Godot is installed with winget (`GodotEngine.GodotEngine`); the path depends on the computer.

```bash
GODOT=/path/to/godot_console.exe bash tests/run_net_test.sh
godot_console --path . res://tests/net_test.tscn -- <role> <screenshot folder>
```

The first runs all headless tests including a 4-player session (about 10 minutes). Its roles, and the changes that call for each:

| Role | Checks | Run after changes to |
|---|---|---|
| `solo` | Texts load, solo hero stands on the ground and stays on the map | start of a game, world, ground, `lang.gd` |
| `combat` | Damage, dodge, potions, bow focus, death and respawn, enemy AI, female shouts and dialog texts | `combat.gd`, `player.gd`, `enemy.gd`, data balance, gendered texts |
| `items` | Item maths and JSON, loot and drop sounds, inventory, saving, stash pages and transfers, requirements | `items.gd`, `inventory.gd`, `loot.gd`, `save.gd` |
| `skills` | Experience, attributes, every skill against real enemies, block, legendary testing tool | `progress.gd`, skills, `player.gd` attacks, `dev_tools.gd` |
| `quit_write` + `quit_check` | Real clicks in windows, chat, testing tools, stash, quitting through options | `item_windows.gd`, `hud.gd`, `chat.gd`, `action_bar.gd`, input |
| `packs` | Forest and fields layout from a seed (fields reachable, barn in the far row, levels 3–5, fences, waypoint), safe camp, groups waking, deep groups stronger, the tax collector at the barn, chests, fading trees | `forest_map.gd`, `scenery.gd`, `combat.gd` packs |
| `chests` | Forest chest models and opening | chests in `scenery.gd` |
| `grips` | One-handed swords and axes in either hand (plain, legendary, two at once): the handle passes through the middle of the fist, a legendary handle's middle sits in it; with a folder close-ups of each fist from three sides and the whole warrior | `weapon_mesh.gd`, `character_model.gd` weapon holding, own sword models |
| `daggers` | Rogue's daggers: edge up from above, grip as held (no claws, no tilt) standing, tips off the body while running; with a folder close-ups of each fist and the legendary rogue from both sides | `character_model.gd`, `pose_modifier.gd`, dagger models |
| `village` | Village layout (from the scene), people and conversations, trade, monk quest, cave chest, aura, waypoints, quest tracker and effect icons, F12 layout reset, defaults in the 16:9 strip of wide screens | `village.gd`, `scenes/village.tscn`, `dialogs.gd`, `shop.gd`, quests, `effect_bar.gd`, `region_map.gd` |
| `host`, `mover`, `watcher`, `watcher2`, `extra`, `oldversion` | 4-player session: movement, dodge, late join, shared and private loot, portals, revive, leaving, full server, version mismatch | `net.gd`, anything sent between players (events, requests, sync) |

Roles that need a window:

| Role | Checks |
|---|---|
| `windows` | Interface with real clicks, outfits, settings sub-windows, Tab map, Alt |
| `smooth`, `twist`, `feet` | Screen shake, body twist, boots on the ground |
| `crowd` | Performance with 30 enemies |
| `shimmer`, `fireside` | Flickering surfaces |
| `skill_look` | Skill window, sheet, every skill |
| `thrust` | Dagger stabs up close, turned camera, level banner |
| `legend` | Legendary items, requirements, both views from behind, target, trails |
| `chests` | Forest chests (in the suite; with a folder also screenshots closed/open): picks a seed with both kinds, checks each model and that the lid lifts |
| `legend_look` | Own models of the legendary items (~20 s): each up close, all icons on one sheet, both heroes wearing the legendary clothes; fails if a model lost its worn materials or turned white/grey |
| `details` | Helmets and hoods, potions, blood |
| `forest` | Forest parts, a wall opening, the cave, POIs (also burned farm and barn), fields with crops, the field entry and the collector, Tab map, region map, view from behind, averaged frame time among enemies and in the camp (with the enemies it woke, then without) |
| `perf` | Frame time in the village and the forest with shadows, fog, SSAO, plants, trees or enemies switched off, plus draw calls |
| `swarm` | Frame time with 0–80 awake enemies chasing the hero in the forest, physics and rendering apart; fails under 30 fps at 80; then all asleep in the camp. Headless it shows only physics (frames are capped). Close Blender and other heavy programs first |
| `village` | Also headless (in the suite): people, texts, fence, layout vs camera, trade, monk quest, cave ring, aura, waypoints; with a folder screenshots of the village, trade, quest log and the map |
| `village_look` | Screenshots of the village from above, the campfire, the huntress on her bench (front and side), the houses and the trail into the forest |
| `beasts` | Screenshots of the animals standing, walking, running, attacking, dead |
| `look`, `shot`, `zoom`, `models`, `neck`, `trees` | Screenshots |

**Run only what the change touches** (tables above): one role takes seconds, the whole suite about 10 minutes. A new or changed item model → `legend_look` (plus `legend` if it is held or worn). The whole suite only before a release or after changes that reach everything (protocol, `net.gd`, `world.gd`, save format). Always look at screenshots after visual changes. Before changing the save format run role `check_saves` (headless) on a copy of real saves in `user://test_save_copy`. Maps are random: repeat combat tests after AI changes.
