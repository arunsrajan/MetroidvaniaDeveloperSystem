@tool
class_name MDS25DMcpTools
extends MDSMcpToolsObjects
## MCP tools of MDS 2.5D, added to MDS's MCP server while the add-on is enabled: the world's 2.5D
## settings; the 2.5D view in the game scene (what it shows, its lights, its art style and how rooms
## are built in 3D); 3D models for the player, enemies and bosses (their animations and what they
## hold); 3D looks for gameplay objects; a room's own 3D scene; 3D props and depth paths in a room;
## checking a 3D model; timing an attack to an animation; and a read of all of it. Scenes are
## opened, changed and saved as MDS's own node tools do.

const PROP_KINDS := ["tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch", "gear", "cog", "water_wheel"]
## The files a 3D scene can come from.
const SCENE_3D_EXTENSIONS := ["tscn", "scn", "glb", "gltf", "fbx", "blend", "obj"]
const GAME_HELP := "The game scene (res://....tscn with an MDSWorldGame). Default: the project's play scene."
const SCENE_3D_HELP := "res://... a 3D scene (.glb, .gltf, .fbx, .blend or .tscn)"
const ATTACHMENT_SHAPES := ["sword", "spear", "shield", "lantern", "hat", "orb"]

func _register() -> void:
	var where := _where_schema()
	_add("mds25d_settings", "Reads or sets the world's 2.5D view: on, projection (perspective or orthographic), tilt (degrees, orthographic only: shows the tops of things), angle (perspective's field of view), ppm (pixels in a metre). Leave all out to read them.", AUTHOR,
		{"world": _world_schema(), "on": S.boolean(), "projection": S.choice(["perspective", "orthographic"]), "tilt": S.number("", 0.0, 60.0),
			"angle": S.number("", 5.0, 100.0), "ppm": S.number("", 8.0, 1024.0)}, [], _settings)
	_add("mds25d_add_prop", "Adds a 3D prop (MDS25DProp) to a room: a built-in kind or a 3D scene (scene: res://...glb), standing at pos (its foot), depth m in front (+) or behind (-) the play plane. scatter copies spread over scatter_width px. spin turns it (degrees a second; gear, cog and water_wheel turn their wheel, a scene its part named Spin). turn turns it about its up axis; lean tilts it toward the camera (+) or away, lean_side to the right (+) or left, both degrees about its foot; scatter_lean lets each copy lean up to that much more every way. A scene's own animations (clips baked in Blender) play, looping: animations false keeps it still, animation_speed (1 as made).", AUTHOR,
		where.merged({"pos": S.point(), "kind": S.choice(PROP_KINDS), "scene_3d": S.text("res://... a 3D scene"), "size": S.number("Height, px", 1.0),
			"depth": S.number("", -30.0, 10.0), "color": S.text("#rrggbb"), "scatter": S.integer("", 1, 64), "scatter_width": S.number("", 0.0),
			"glow": S.boolean(), "spin": S.number("", -720.0, 720.0), "turn": S.number("", -180.0, 180.0), "lean": S.number("", -90.0, 90.0),
			"lean_side": S.number("", -90.0, 90.0), "scatter_lean": S.number("", 0.0, 90.0), "seed": S.integer(), "animations": S.boolean(), "animation_speed": S.number("", 0.0, 8.0),
			"parent": S.text(), "name": S.text(), "on_unsaved": _unsaved_schema()}), ["pos"], _add_prop)
	_add("mds25d_add_path", "Adds or replaces a room's depth path (MDS25DPath): its play plane bends in 3D at each bend {x: px from the room's origin, angle: degrees (+ into the screen), radius: px}. bends: [] removes it.", AUTHOR,
		where.merged({"bends": S.array(S.any_object("{x, angle, radius}")), "on_unsaved": _unsaved_schema()}), ["bends"], _add_path)
	_add("mds25d_check_model", "Checks a 3D model for MDS 2.5D: meshes, height, origin at the feet, facing, animations for each state, hit markers on attacks, hand bones for attachments. Says what to fix.", READ,
		{"path": S.text("res://...glb, .gltf or .tscn")}, ["path"], _check_model)
	_add("mds25d_match_attack", "Times an attack (MDSAttackData .tres) to a model's attack animation from its markers (hit, hit_end): the frames it would need. apply: true writes them into the attack.", AUTHOR,
		{"model": S.text("res://...glb"), "animation": S.text("Its name in the model"), "attack": S.text("res://....tres"), "fps": S.number("", 1.0, 240.0), "apply": S.boolean()}, ["model", "animation"], _match_attack)
	var game := {"game": S.text(GAME_HELP), "on_unsaved": _unsaved_schema()}
	_add("mds25d_view", "Reads or sets the 2.5D view (MDS25DView) in the game scene, adding one if it has none: hiding the 2D ground and backgrounds, which bodies get a 3D model by themselves (auto_models: groups), 3D scenes for enemies and objects (enemy_models: class name, group, script or node name -> scene; object_models: kind or class -> scene; \"\" removes one), auto_objects, effects_3d, draw_distance (m), and MDS's water in 3D: water_3d, pools reaching water_depth_back m behind and water_depth_front m in front of the play plane (-1: the room style's), waterfall_depth (m, - behind). Water itself is placed with mds_room_place (effect water, waterfall, hot_waterfall). room_animations plays the animations made in rooms' own 3D scenes as they load, animation_speed scales them and the turning props. Projection, tilt, angle and ppm are the world's: mds25d_settings. Leave all out to read it.", AUTHOR,
		game.merged({"hide_2d_ground": S.boolean(), "hide_2d_backgrounds": S.boolean(), "auto_models": S.array(S.text()), "auto_objects": S.boolean(),
			"enemy_models": S.any_object("{key: res://... 3D scene, or \"\" to remove}"), "object_models": S.any_object("{kind or class: res://... 3D scene, or \"\" to remove}"),
			"effects_3d": S.boolean(), "draw_distance": S.number("m, 0: everything", 0.0, 1000.0), "water_3d": S.boolean(),
			"water_depth_back": S.number("", -1.0, 30.0), "water_depth_front": S.number("", -1.0, 10.0), "waterfall_depth": S.number("", -30.0, 10.0),
			"room_animations": S.boolean("Plays the animations made in rooms' own 3D scenes and props' scenes as rooms load (mds25d_room_animations sets them per room)"),
			"animation_speed": S.number("Every room's animations, turning props and 3D backgrounds: 1 as made", 0.0, 8.0),
			"animations_paused": S.boolean("Holds every room's animations, props and backgrounds still"),
			"background_3d": S.boolean("An animated 3D background behind every room: the room's 2D animated background as a far sky, swaying silhouette layers, light shafts and particles"),
			"background_preset": S.choice(["auto"] + BACKGROUND_PRESETS + ["none"]), "background_sky": S.boolean("The room's 2D animated background as the far sky"),
			"background_depth": S.number("How far behind the play plane the sky is, m", 5.0, 300.0), "background_replaces_wall": S.boolean("Rooms with a 3D background have no plain back wall"),
			"preload_rooms": S.boolean("Readies the 3D of the rooms the current room's gates lead to, so going through shows them at once"),
			"transition_time": S.number("How long a room change takes, s (0: the game's own)", 0.0, 2.0)}), [], _view)
	_add("mds25d_light", "Sets how the 2.5D view lights the 3D world: a sun with shadows (sun, sun_color, sun_energy, sun_down and sun_side in degrees), 3D lights made from MDS's 2D lights (lights_3d, light_depth m in front of the play plane, light_energy_scale), and the world's look (environment: res://... Environment .tres, \"\" for the plain one).", AUTHOR,
		game.merged({"sun": S.boolean(), "sun_color": S.text("#rrggbb"), "sun_energy": S.number("", 0.0, 8.0), "sun_down": S.number("Degrees down from level", -90.0, 90.0),
			"sun_side": S.number("Degrees from behind the camera toward the right", -180.0, 180.0), "lights_3d": S.boolean(), "light_depth": S.number("", 0.0, 10.0),
			"light_energy_scale": S.number("", 0.0, 16.0), "environment": S.text("res://....tres, or \"\"")}), [], _light)
	_add("mds25d_art_style", "Sets one look for all the 3D (MDS25DArtStyle): preset toon (bands of light and an outline), standard (Godot's shading) or off (none), then shading, bands, shade, rim, outline, outline_color, outline_width (m), outline_rooms. use: an art style .tres to share; save_as: save this one as a .tres.", AUTHOR,
		game.merged({"preset": S.choice(["toon", "standard", "off"]), "shading": S.choice(["standard", "toon"]), "bands": S.integer("", 1, 8), "shade": S.number("", 0.0, 1.0),
			"rim": S.number("", 0.0, 1.0), "outline": S.boolean(), "outline_color": S.text("#rrggbb"), "outline_width": S.number("", 0.0, 0.2), "outline_rooms": S.boolean(),
			"use": S.text("res://....tres"), "save_as": S.text("res://....tres")}), [], _art_style)
	_add("mds25d_room_style", "Sets how rooms without a 3D scene are built in 3D from their collision (MDS25DRoomStyle): ground depth behind and in front (m), one-way platforms, the back wall, the plain colors, textures and big-room chunks. reset: start from the defaults. use / save_as: a room style .tres.", AUTHOR,
		game.merged({"reset": S.boolean(), "depth_back": S.number("m", 0.0, 30.0), "depth_front": S.number("m", 0.0, 10.0), "platform_depth": S.number("m", 0.05, 10.0),
			"platform_thickness": S.number("px", 2.0, 128.0), "back_wall": S.boolean(), "back_wall_depth": S.number("m", 0.5, 60.0), "back_wall_color": S.text("#rrggbb"),
			"back_wall_margin": S.number("px", 0.0, 4096.0), "plain_side": S.text("#rrggbb"), "plain_top": S.text("#rrggbb"), "top_lighten": S.number("", 0.0, 1.0),
			"use_textures": S.boolean(), "texture_metres": S.number("", 0.25, 32.0), "roughness": S.number("", 0.0, 1.0), "chunk_size": S.number("px, 0: one mesh", 0.0, 16384.0),
			"draw_distance": S.number("m, 0: always", 0.0, 1000.0), "use": S.text("res://....tres"), "save_as": S.text("res://....tres")}), [], _room_style)
	_add("mds25d_room_kit", "Dresses the rooms built from collision with a kit of 3D stone pieces (MDS25DRoomKit on the room style): preset sandstone, castle or temple (or off: none), sandstone edges with cave rock inside (cave_inside, border_width px, border_out m), deep platforms, ledges, pillars holding up the platforms with room to walk inside and above them, an arcade of arches behind and ruins in the haze. Colors are #rrggbb, widths and heights px, depths m. Your own 3D scenes or textures for each piece (res://..., \"\" for the built-in one). rules: the steps that dress a room, first to last, to leave some out, reorder them or add your own (MDS25DRule); [] for the built-in ones. use / save_as: a room kit .tres.", AUTHOR,
		game.merged({"preset": S.choice(MDS25DRoomKit.PRESETS + ["off"]),
			"stone_color": S.text(), "top_color": S.text(), "texture_metres": S.number("", 0.25, 32.0), "stone_texture": S.text(),
			"cave_inside": S.boolean(), "rock_color": S.text(), "rock_metres": S.number("", 0.25, 32.0), "rock_texture": S.text(),
			"border_width": S.number("", 0.0, 512.0), "border_out": S.number("", 0.0, 2.0),
			"deep_platforms": S.boolean(), "platform_depth": S.number("", 0.05, 20.0), "platform_height": S.number("", 2.0, 256.0),
			"ledges": S.boolean(), "ledge_height": S.number("", 2.0, 128.0), "ledge_out": S.number("", 0.0, 2.0), "ledge_color": S.text(),
			"band_color": S.text("#rrggbbaa, alpha 0: none"), "ledge_scene": S.text(),
			"supports": S.boolean(), "support_width": S.number("", 4.0, 256.0), "support_spacing": S.number("", 32.0, 8192.0), "support_max": S.number("", 16.0, 8192.0),
			"pillars_above": S.boolean(), "above_height": S.number("", 32.0, 4096.0), "inner_walls": S.boolean(), "inner_color": S.text(),
			"walk_room": S.number("", 0.0, 5.0), "support_scene": S.text(),
			"arcade": S.boolean(), "arch_width": S.number("", 32.0, 4096.0), "arch_height": S.number("", 32.0, 4096.0), "pier_width": S.number("", 4.0, 1024.0),
			"arcade_depth": S.number("", 0.0, 60.0), "arcade_thickness": S.number("", 0.05, 10.0), "arcade_color": S.text(), "arch_scene": S.text(),
			"ruins": S.boolean(), "ruin_density": S.number("per 1000 px", 0.0, 64.0), "ruin_depth": S.number("", 0.0, 200.0), "ruin_depth_far": S.number("", 0.0, 200.0),
			"ruin_color": S.text(), "ruin_scenes": S.array(S.text()),
			"haze_color": S.text(), "haze": S.number("", 0.0, 1.0), "back_depth": S.number("", 0.5, 400.0), "seed": S.integer(), "separate_seeds": S.boolean("Each rule picks at random on its own, so changing one leaves the others where they were"),
			"scatter_amount": S.number("How many pieces the scatter rules place, times their own density", 0.0, 5.0), "rough_stone": S.boolean("Built-in rough rock in place of the built-in stone blocks"), "ledge_blocks": S.boolean("Blocks under the built-in ledges"),
			"rules": S.array(S.object({"rule": S.text("%s, scatter, or an MDS25DRule .tres" % ", ".join(MDS25DRoomKit.BUILT_IN_RULES)), "enabled": S.boolean(), "seed_offset": S.integer(),
				"pieces": S.array(S.object({"prop": S.choice(MDS25DShapes.PROPS), "scene": S.text("res://... a 3D scene, in place of prop"), "size": S.number("Height, m", 0.0, 50.0), "color": S.text(), "weight": S.number("", 0.0, 100.0), "variants": S.integer("", 1, 8)})),
				"surface": S.choice(SCATTER_SURFACES), "density": S.number("per 1000 px", 0.0, 500.0), "spacing": S.number("px", 0.0, 2048.0), "edge_distance": S.number("px", 0.0, 1024.0),
				"depth_near": S.number("m behind the play plane", -10.0, 200.0), "depth_far": S.number("", -10.0, 200.0), "in_front": S.boolean(), "scale_min": S.number("", 0.05, 10.0), "scale_max": S.number("", 0.05, 10.0),
				"turn": S.number("degrees", 0.0, 180.0), "lean": S.number("degrees", 0.0, 90.0), "follow_slope": S.boolean(), "sink": S.number("px", 0.0, 512.0), "shadows": S.boolean(),
				"keep_clear": S.number("px, -1: off", -1.0, 1024.0), "keep_place": S.boolean()}, ["rule"], "The settings after seed_offset are the scatter rule's (MDS25DScatterRule): pieces strewn over a surface")),
			"use": S.text("res://....tres"), "save_as": S.text("res://....tres")}), [], _room_kit)
	_add("mds25d_model", "Gives the player, an enemy, a boss or any 2D body a 3D look (MDS25DModel under it), or changes it: model (a 3D scene; \"\" for the built-in figure), animations (a state, attack id or fight move's animation name, as it reports states and fight_moves -> the model's animation, one embedded in its .fbx, .glb, .gltf or .blend, as it reports model_animations; replaces the map), loop_moves (movement states loop even when the file's animation doesn't), animation_fps (frames a second the animation shows at, 0: smooth; 8 to 12 holds poses as hand-drawn animation does), animation_fps_by_state (state -> its own frames a second, Attack for every attack, 0 or left out: animation_fps; replaces the map), animation_speed (1: as made), height px, offset px, depth m, turn_time s, hide_2d_visual, model_faces_right, the built-in figure's color, limb_color and glow, and attachments (things held or worn; replaces the list). Checks the model and says which animation each state plays. Body: node in a room (mds_room_items) or in a scene (default its root).", AUTHOR,
		where.merged({"node": S.text("The body, a node path; default the root"), "model": S.text(SCENE_3D_HELP + ", or \"\""), "animations": S.any_object("{state: animation name}"),
			"loop_moves": S.boolean(), "animation_fps": S.integer("frames a second, 0: smooth", 0, 60), "animation_fps_by_state": S.any_object("{state: frames a second, 0 to 60}"), "animation_speed": S.number("1: as made", 0.05, 4.0),
			"height": S.number("px, 0: the body's size", 0.0), "offset": S.point(), "depth": S.number("m", -30.0, 10.0), "turn_time": S.number("s", 0.0, 1.0),
			"hide_2d_visual": S.boolean(), "model_faces_right": S.boolean(), "color": S.text("#rrggbb"), "limb_color": S.text("#rrggbb"), "glow": S.boolean(),
			"glow_color": S.text("#rrggbb"), "glow_energy": S.number("", 0.0, 16.0),
			"toward_camera": S.number("Degrees it is turned toward the camera, whichever way it faces", 0.0, 90.0), "hurt_flash": S.number("How brightly it flashes when hurt (painted character shader)", 0.0, 1.0),
			"attachments": S.array(S.any_object("{scene or shape (%s), point (a bone, or hand_r, hand_l, head, torso, hips, foot_r, foot_l), offset [x,y,z] m, rotation [x,y,z] degrees, scale, states [..], color, glow, glow_color}" % ", ".join(ATTACHMENT_SHAPES))),
			"on_unsaved": _unsaved_schema()}), [], _model)
	_add("mds25d_object", "Gives a gameplay object (pickup, bench, door, switch, NPC, swing bar...) its own 3D look (MDS25DObject under it), or changes it: kind (a built-in shape, auto: from its class), scene_3d (a 3D scene; \"\" for the built-in shape; its own animations Idle, Open, Shut, Ring, Talk show the object's state), scene_scale (its size, 1: as made), toward_camera (degrees an NPC's scene turns to the camera), depth m, hide_2d.", AUTHOR,
		where.merged({"node": S.text("The object, a node path"), "kind": S.choice(["auto"] + MDS25DObject.KINDS), "scene_3d": S.text(SCENE_3D_HELP + ", or \"\""),
			"scene_scale": S.number("1: as made", 0.05, 20.0), "toward_camera": S.number("degrees", 0.0, 90.0), "depth": S.number("m", -10.0, 10.0), "hide_2d": S.boolean(), "on_unsaved": _unsaved_schema()}), ["node"], _object)
	_add("mds25d_room_scene", "Gives a room its own 3D scene, shown in place of the room built from its collision (scene_3d; \"\" to build it from collision again). The scene's origin is the room's origin; 1 m is the view's ppm px.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "scene_3d": S.text(SCENE_3D_HELP + ", or \"\"")}, ["room", "scene_3d"], _room_scene)
	_add("mds25d_room_collision", "Makes a room's 2D collision from its own 3D scene (scene_3d, a model made in Blender or any 3D scene): what crosses the play plane becomes ground, one StaticBody2D named MeshCollision in the room's scene, in place of the last one made. source: auto (the scene's collision shapes, such as Blender's -col objects, else its meshes), collision or meshes. A shape or mesh named for a platform (platform, oneway) is one-way. depth: where the plane is cut, m.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "source": S.choice(Array(MDS25DMeshCollision.SOURCES)), "depth": S.number("m", -20.0, 20.0), "on_unsaved": _unsaved_schema()}, ["room"], _room_collision)
	_add("mds25d_area", "Reads or sets how an area stands in 3D. ring: the area closes on itself, a walk all the way round a tower seen from outside: walking on past its right edge comes in at its left one (true: from its first room to its last; {x, width} in px; false: no ring); its rooms' own 3D scenes must be bent to it (the middle is width / ppm / 2 pi metres behind the play plane, the answer's radius). backdrop: a 3D scene behind all its rooms, as the far side of the tower's hollow: {scene, at: [x, y] px, its origin (the area's upper left corner), depth m, animations (as mds25d_room_animations), shadows}. look: its own light: %s. null, or {} , removes a backdrop or look. room: sets the look of that room, over its area's." % ", ".join(MDS25DLook.KEYS.keys()), AUTHOR,
		{"world": _world_schema(), "area": S.text(), "room": S.text(), "ring": {"description": "true, false or {x, width}"},
			"backdrop": {"description": "{scene, at, depth, animations, shadows} or null"}, "look": {"description": "{sun_color, sun_energy, sun_down, sun_side, sky, ambient, ambient_energy, fog, fog_density, exposure, glow, time} or null"}}, [], _area)
	_add("mds25d_room_animations", "Reads or sets how the animations made in a room's own 3D scene play (clips baked in Blender in a .glb: a turning wheel, swaying vines, a gate). By default every clip plays as the room loads, all at once, looping. play: false keeps them still until game code plays them (MDS25DView.play_animation). speed: all of them (1 as made). clips: {clip: {play, loop, speed, reverse, offset, flag, sound, hit_sound, hit_times, sound_volume_db, sound_range, sound_at, sound_follows_speed} or null to put one back as it was}; parts: the same for single moving objects by node name (* for any ending), each taken out of its clip into a clip of its own: three clockworks in one clip, each its own speed or direction (a clip's parts list, read here, names what it moves). reverse plays backwards; offset starts it that many seconds in. flag is a story flag (an MDSSwitch's) that plays the clip forward when set and back when cleared (a looping one pauses); level>=2 compares it, !flag is not set, and commas ask for several (\"bell_rung, !arch_mended\"). once: it plays each time the flag is set and never back (a gong that is struck). steps makes it a dial that stands where the flag's number says, the whole clip being that many steps ({flag: hour, steps: 12, loop: true}: a clock hand); start is the number before the flag is first set. sound is a sound file (res://...) or a built-in one (spikes, thorns, saw, laser, flame, crusher, electric), heard from the part the clip moves (sound_at: another part): over and over while a looping clip plays, once as a clip that doesn't loop starts; hit_sound plays at hit_times (seconds into the clip): a hammer landing. sound_range: m it is heard to (30); sound_follows_speed: a faster clip sounds higher (true); \"\" clears a sound. Hazards moved by a clip (MDS25DClipBodies) sound and switch as MDSHazard says. reset: true clears every setting first. Leave all out to read: the clips, their lengths and what each does.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "play": S.boolean(), "speed": S.number("", 0.0, 8.0),
			"clips": S.any_object("{clip: {play: bool, loop: bool, speed: number, reverse: bool, offset: number, flag: text, once: bool, steps: whole number, start: whole number, sound: text, hit_sound: text, hit_times: [number], sound_volume_db: number, sound_range: number, sound_at: text, sound_follows_speed: bool} or null}"),
			"parts": S.any_object("{object: {play, loop, speed, reverse, offset, flag, steps, start, sound...} or null}"), "reset": S.boolean()}, ["room"], _room_animations)
	_add("mds25d_background", "Reads or sets the animated 3D background preset behind a room, an area or the whole world (the value background_3d): auto (picked from the room's 2D animated background: deep water gets kelp and bubbles, a forest canopy trees and falling leaves...; a room without one has none), none, or a preset: hills, forest, water, embers, crystals, snow, storm (rain and lightning), spores, ruins, sky. Give room, area, or neither for the world; preset \"\" clears it. The view's own switches (background_3d, background_sky, background_depth...) are in mds25d_view.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "area": S.text(), "preset": S.choice(["", "auto", "none"] + BACKGROUND_PRESETS)}, [], _background)
	_add("mds25d_add_hazard", "Adds a hazard (MDSHazard) to a room, shown in 3D by MDS 2.5D, with sound: look spikes, thorns, pit, saw, laser, flame (a fire jet), crusher, electric (a fence), or none; size px (centred on pos); mode damage or respawn; damage. control: always, timed (on_time and off_time s, time_offset s so a row fires one by one, warn_time s of warning before it comes on), flag (on while the story flag flag is set, an MDSSwitch's; flag_inverted: on while it is not) or manual (game code: turn_on, turn_off, toggle; start_on). travel [x, y] px moves it there and back while on (travel_time s one way, travel_wait s at the ends, travel_style smooth or crush: slams out fast, rises slowly). sound: false for silence (else the look's built-in sounds), sound_volume_db, sound_range px.", AUTHOR,
		where.merged({"pos": S.point(), "look": S.choice(HAZARD_LOOKS), "size": S.point(), "mode": S.choice(["damage", "respawn"]), "damage": S.integer("", 0, 999),
			"control": S.choice(HAZARD_CONTROLS), "on_time": S.number("", 0.05, 600.0), "off_time": S.number("", 0.0, 600.0), "warn_time": S.number("", 0.0, 10.0),
			"time_offset": S.number(), "flag": S.text(), "flag_inverted": S.boolean(), "start_on": S.boolean(),
			"travel": S.point(), "travel_time": S.number("", 0.05, 600.0), "travel_wait": S.number("", 0.0, 600.0), "travel_style": S.choice(["smooth", "crush"]),
			"color": S.text("#rrggbb"), "sound": S.boolean(), "sound_volume_db": S.number("", -40.0, 12.0), "sound_range": S.number("", 64.0, 8000.0),
			"parent": S.text(), "name": S.text(), "on_unsaved": _unsaved_schema()}), ["pos"], _add_hazard)
	_add("mds25d_atmosphere", "The light and air of a place (MDS25DAtmosphere, a .tres): makes or changes one at path (set: its properties, such as sky_high, sky_mid, sky_low, sun_color, sun_energy, sun_angles [down, side], fill_color, ambient_color, player_light, haze_color, haze_begin, haze_end, haze, exposure, saturation, contrast, glow, drift (%s), drift_amount, shafts, gusts; from: start from another), and gives it to a room, an area or the whole world (use: a path, \"\" for none, or a list [{when: MDS conditions, use: path}, {use: path}] of which the first met counts). The game blends from one to the next." % ", ".join(MDS25DAtmosphere.DRIFTS), AUTHOR,
		{"path": S.text("res://....tres to make or change"), "from": S.text("res://....tres to start from"), "set": S.any_object("{property: value}"),
			"world": _world_schema(), "room": S.text(), "area": S.text(), "use": {"description": "A path, \"\" or a list of {when, use}"}}, [], _atmosphere)
	_add("mds25d_place_style", "The room style and kit of a place, so areas can look different (the value room_style_3d: an MDS25DRoomStyle .tres): makes or changes one at path (set: its properties, such as depth_back, depth_front, platform_depth, back_wall; kit: a preset (%s), an MDS25DRoomKit .tres as mds25d_room_kit's save_as makes, or off; from: start from another), and gives it to a room, an area or the whole world (use: its path, \"\" takes it away). A room's wins over its area's, that over the world's, that over the view's own (mds25d_room_style). Replies with the place's own value, and for a room what is shown." % ", ".join(MDS25DRoomKit.PRESETS), AUTHOR,
		{"path": S.text("res://....tres to make or change"), "from": S.text("res://....tres to start from"), "set": S.any_object("{property: value}"), "kit": S.text("A preset, a .tres or off"),
			"world": _world_schema(), "room": S.text(), "area": S.text(), "use": S.text("A path, or \"\"")}, [], _place_style)
	_add("mds25d_biome", "Gives a room, an area or the whole world a starter biome, a complete look made from built-in shapes, as the 2.5D dock's gallery does: %s; \"\" takes the place's own away. Then the dock's simple controls: density (how much grows and lies about, 1 as made), ruins (broken stone far behind, per 1000 px), haze, main_color (the other shades go with it) and shuffle (picks again where things stand) or seed. Each place gets a file of its own in a biomes folder beside the world; a room style of your own is never written, the change goes to a copy. play_3d: the game shows the world in 3D however it is started (view_25d and view_25d_from_start). A room's biome wins over its area's, that over the world's. With nothing to change it reads. With room it replies with checks: what to know about the room, in plain words (platforms with no pillars, a model too heavy, a 3D scene that hides the biome)." % ", ".join(MDS25DBiome.NAMES), AUTHOR,
		{"world": _world_schema(), "room": S.text(), "area": S.text(), "biome": S.choice([""] + MDS25DBiome.NAMES), "density": S.number("", 0.0, MDS25DBiome.MAX_DENSITY), "ruins": S.number("", 0.0, MDS25DBiome.MAX_RUINS),
			"haze": S.number("", 0.0, 1.0), "main_color": S.text("#rrggbb"), "shuffle": S.boolean(), "seed": S.integer(), "play_3d": S.boolean()}, [], _biome)
	_add("mds25d_room_pieces", "The pieces a room's kit or biome makes (pillars, ledges, arches, ruins, trees, stones), and the changes made to single ones by hand, as in the 2.5D dock. With only room it lists them: id, name, place {x, y} (its foot, px from the room's origin), depth m, size px, and its change if any; of (part of a name or id) and near {x, y} narrow the list, nearest first, limit of them; and lost: changes whose piece isn't made any more, and why (they are kept). With id it changes that piece: move {x (right), y (down)} px, move_depth m (toward the camera), turn and lean (degrees), scale, hidden, locked (stays as it is whatever the biome, its settings or shuffle do), swap (another thing in its place: prop:rock, or a 3D scene's path; \"\" for none). A value not given stays. reset: true puts the piece id back as it was made; with no id, all of them.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "id": S.text(), "of": S.text(), "near": S.point(), "limit": S.integer("", 1, 500), "move": S.point(), "move_depth": S.number("m", -60.0, 60.0), "turn": S.number("", -360.0, 360.0), "lean": S.number("", -180.0, 180.0),
			"scale": S.number("", 0.05, 20.0), "hidden": S.boolean(), "locked": S.boolean(), "swap": S.text(), "reset": S.boolean()}, ["room"], _room_pieces)
	_add("mds25d_room_bake", "Bakes a room's 3D, built from its collision and biome, to a scene the game loads instead (its scene_3d), in a baked folder beside the world. bake: true bakes it, again if it was; false builds it from its 2D again and keeps the file. A 3D scene of your own, or a baked file edited since, is never written. Without bake it tells how the room stands: baked, path, and old (the room, its biome or its pieces changed since).", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "bake": S.boolean()}, ["room"], _room_bake)
	_add("mds25d_wind", "How the wind blows in a room, an area or the whole world (the value wind_25d): strength 0 to 1; with flag (MDS conditions, commas for several) it is still until they are met, then rises over rise_time s, delay s later. Painted grass, leaves, clouds and drifting seeds follow it. clear: takes the value away.", AUTHOR,
		{"world": _world_schema(), "room": S.text(), "area": S.text(), "strength": S.number("", 0.0, 1.0), "still": S.number("", 0.0, 1.0), "flag": S.text(), "rise_time": S.number("", 0.0, 60.0), "delay": S.number("", 0.0, 60.0), "clear": S.boolean()}, [], _wind)
	_add("mds25d_hushed", "Holds an enemy of a room in glass (MDS25DHushed round it): grey in 3D, cracking as it is hit, and free, alive and in colour once beaten. set: its properties: model and height (the freed creature), after (WANDER, RUN_OFF, FLY_OFF, STAND), stays, wander, speed, flag, counter, glass_color, light_color, glass_size, free_depth. The enemy's respawn is set to NEVER (keep_respawn: true leaves it).", AUTHOR,
		where.merged({"node": S.text("The enemy, a node path"), "set": S.any_object("{property: value}"), "keep_respawn": S.boolean(), "on_unsaved": _unsaved_schema()}), ["node"], _hushed)
	_add("mds25d_wind_run", "Adds or changes a run ahead of a wall of wind in a room (MDS25DWindRun): points along the way from pos (px, the first the start), starts_when (MDS conditions such as boss:Old Pike), flag set at its end. set: more of its properties: speed, catch_up, head_start, warning, start_reach, damage, color, crest_color, wall_size, shake.", AUTHOR,
		where.merged({"pos": S.point(), "points": S.array(S.point()), "starts_when": S.array(S.text()), "flag": S.text(), "set": S.any_object("{property: value}"), "name": S.text(), "on_unsaved": _unsaved_schema()}), ["name"], _wind_run)
	_add("mds25d_get", "Reads a game's 2.5D setup: the world's settings, the game scene's view (lights, art style, room style, models), and for a room its 3D scene, the 3D models, object looks, props and depth path in it.", READ,
		{"world": _world_schema(), "game": S.text(GAME_HELP), "room": S.text("A room, for what is 3D in it"), "scene": S.text("Or a scene file")}, [], _get_all)

const BACKGROUND_PRESETS := ["hills", "forest", "water", "embers", "crystals", "snow", "storm", "spores", "ruins", "sky"]
const HAZARD_LOOKS := ["spikes", "thorns", "pit", "none", "saw", "laser", "flame", "crusher", "electric"]
const HAZARD_CONTROLS := ["always", "timed", "flag", "manual"]

const SETTINGS := {"on": "view_25d", "projection": "view_25d_projection", "tilt": "view_25d_tilt", "angle": "view_25d_angle", "ppm": "view_25d_ppm"}

func _settings(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := false
	for k in SETTINGS:
		if args.has(k):
			changing = true
	var world := ctx.edit_world(args) if changing else ctx.read_world(args)
	if not world:
		return ctx.error
	if changing:
		for k: String in SETTINGS:
			if args.has(k):
				world.set_setting(SETTINGS[k], args[k])
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	var out := {"world": world.path}
	for k: String in SETTINGS:
		out[k] = world.get_setting(SETTINGS[k], null)
	return out

func _add_prop(args: Dictionary, _report: Callable) -> Dictionary:
	var scene3d: PackedScene = null
	if args.has("scene_3d"):
		scene3d = _scene_3d(str(args.scene_3d))
		if not scene3d:
			return ctx.error
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var parent := root.get_node_or_null(NodePath(str(args.get("parent", "."))))
	if not parent:
		return _drop_scene(opened, ctx.fail("node_not_found", "The scene has no node %s." % args.get("parent"), "mds_scene_tree lists them."))
	var prop := MDS25DProp.new()
	prop.name = str(args.get("name", "Prop3D"))
	prop.position = _vec2(args.pos)
	if args.has("kind"):
		prop.kind = str(args.kind)
	if scene3d:
		prop.scene = scene3d
	if args.has("animations"):
		prop.animations = bool(args.animations)
	for k in ["size", "depth", "scatter_width", "spin", "turn", "lean", "lean_side", "scatter_lean", "animation_speed"]:
		if args.has(k):
			prop.set(k, float(args[k]))
	for k in ["scatter", "seed"]:
		if args.has(k):
			prop.set(k, int(args[k]))
	if args.has("color"):
		prop.color = S.color(args.color, prop.color)
	if args.has("glow"):
		prop.glow = bool(args.glow)
	parent.add_child(prop, true)
	prop.owner = root
	var at := str(root.get_path_to(prop))
	var copies := prop.placements().size()
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else {"scene": opened.path, "node": at, "copies": copies}

func _add_path(args: Dictionary, _report: Callable) -> Dictionary:
	var bends := PackedVector3Array()
	for b in args.bends:
		if not b is Dictionary or not b.has("x") or not b.has("angle"):
			return ctx.fail("bad_arguments", "Each bend needs x and angle.")
		var angle := float(b.angle)
		if absf(angle) > 180.0:
			return ctx.fail("bad_arguments", "A bend turns 180 degrees at most.")
		bends.append(Vector3(float(b.x), angle, float(b.get("radius", 256.0))))
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var path := MDS25DPath.find_in(root)
	if bends.is_empty():
		if path:
			path.get_parent().remove_child(path)
			path.free()
		var bad0 := _save_scene(opened)
		return bad0 if not bad0.is_empty() else {"scene": opened.path, "removed": true}
	if not path:
		path = MDS25DPath.new()
		path.name = "DepthPath"
		root.add_child(path, true)
		path.owner = root
	path.bends = bends
	var at := str(root.get_path_to(path))
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else {"scene": opened.path, "node": at, "bends": bends.size()}

func _check_model(args: Dictionary, _report: Callable) -> Dictionary:
	var p := MDSMcpGuard.normalize(str(args.path))
	if p.is_empty():
		return ctx.fail("bad_arguments", "%s is not a path inside res://." % args.path)
	var r := MDS25DModelCheck.check(p)
	r.erase("bones")
	return r

func _match_attack(args: Dictionary, _report: Callable) -> Dictionary:
	var scene := MDSGuardedLoad.scene(str(args.model))
	if not scene:
		return ctx.fail("not_found", "%s isn't a scene in the project." % args.model)
	var inst := scene.instantiate()
	var ap := inst.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer if inst else null
	var anim := ap.get_animation(str(args.animation)) if ap and ap.has_animation(str(args.animation)) else null
	var names := ap.get_animation_list() if ap else PackedStringArray()
	if inst:
		inst.free()
	if not anim:
		return ctx.fail("not_found", "%s has no animation %s." % [args.model, args.animation], "Its animations: %s" % ", ".join(names))
	var fps := float(args.get("fps", 60.0))
	var frames := MDS25DAttackTiming.frames_from(anim, fps)
	if frames.is_empty():
		return ctx.fail("no_marker", "%s has no hit marker." % args.animation, "Add a marker named hit (and hit_end) in the animation where the blow lands.")
	var out := {"frames": frames, "hit": MDS25DAttackTiming.hit_time(anim), "length": anim.length}
	if args.has("attack"):
		var ap_path := MDSMcpGuard.normalize(str(args.attack))
		var attack := load(ap_path) as MDSAttackData if not ap_path.is_empty() and ResourceLoader.exists(ap_path) else null
		if not attack:
			return ctx.fail("not_found", "%s isn't an MDSAttackData." % args.attack)
		out["speed_now"] = MDS25DAttackTiming.speed_for(anim, attack)
		if args.get("apply", false):
			if not ctx.touch(ap_path):
				return ctx.error
			MDS25DAttackTiming.match_attack(attack, anim)
			var err := ResourceSaver.save(attack, ap_path)
			if err != OK:
				return ctx.fail("save_failed", "Could not save %s: %s." % [ap_path, error_string(err)])
			out["applied"] = true
	return out

# --- Helpers ---------------------------------------------------------------------------------------

## The 3D scene at [param path]. Null: see [member MDSMcpContext.error].
func _scene_3d(path: String) -> PackedScene:
	var p := MDSMcpGuard.normalize(path)
	if p.is_empty() or not p.get_extension().to_lower() in SCENE_3D_EXTENSIONS or not ResourceLoader.exists(p):
		ctx.error = ctx.fail("not_found", "%s isn't a 3D scene in the project." % path, "Import .glb, .gltf, .fbx or .blend files as scenes (Godot's default), or give a .tscn with a Node3D root.")
		return null
	var scene := load(p) as PackedScene
	var inst: Node = scene.instantiate() if scene else null
	var is_3d := inst is Node3D
	if inst:
		inst.free()
	if not is_3d:
		ctx.error = ctx.fail("not_3d", "%s isn't a 3D scene." % path, "Its root must be a Node3D; import a model as a scene.")
		return null
	return scene

## A resource of [param type] at [param path] the arguments name. Null: see [member MDSMcpContext.error].
func _resource(path: String, type: String) -> Resource:
	var p := MDSMcpGuard.normalize(path)
	var r: Resource = load(p) if not p.is_empty() and ResourceLoader.exists(p) else null
	if not r or not (r.is_class(type) or (r.get_script() and r.get_script().get_global_name() == type)):
		ctx.error = ctx.fail("not_found", "%s isn't a %s in the project." % [path, type])
		return null
	return r

## The game scene's path. Empty: see [member MDSMcpContext.error].
func _game_path(args: Dictionary) -> String:
	var given := str(args.get("game", ProjectSettings.get_setting(MDSPlayHere.SETTING_PLAY_SCENE, "")))
	if given.is_empty():
		ctx.error = ctx.fail("bad_arguments", "Give game: the game scene.", "mds_game_scene_create makes one.")
		return ""
	var p := MDSMcpGuard.normalize(given)
	if p.is_empty() or not p.get_extension() in ["tscn", "scn"] or not FileAccess.file_exists(p):
		ctx.error = ctx.fail("not_found", "%s isn't a scene in the project." % given)
		return ""
	return p

## The game scene, its MDSWorldGame and its view: {packed, root, path, game, view, added}. [param edit]:
## to change it (adds a view if it has none). Empty: see [member MDSMcpContext.error].
func _open_game(args: Dictionary, edit: bool) -> Dictionary:
	var p := _game_path(args)
	if p.is_empty():
		return {}
	var opened := _edit_scene({"scene": p, "on_unsaved": args.get("on_unsaved", "refuse")}) if edit else _open_scene(p)
	if opened.is_empty():
		return {}
	var root: Node = opened.root
	var games := [root] if root is MDSWorldGame else root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MDSWorldGame)
	if games.is_empty():
		root.free()
		ctx.error = ctx.fail("no_game", "%s has no MDSWorldGame." % p, "Give the game scene: mds_game_scene_create makes one.")
		return {}
	opened.game = games[0]
	var views := root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MDS25DView)
	opened.view = views[0] if not views.is_empty() else null
	opened.added = false
	if not opened.view and edit:
		var v := MDS25DView.new()
		v.name = "View25D"
		opened.game.add_child(v, true)
		v.owner = root
		opened.view = v
		opened.added = true
	return opened

## Frees a game scene opened only to read.
static func _close(opened: Dictionary) -> void:
	if not opened.is_empty() and is_instance_valid(opened.root):
		opened.root.free()

## Whether [param args] has any of [param keys].
static func _has_any(args: Dictionary, keys: Array) -> bool:
	return keys.any(func(k: String) -> bool: return args.has(k))

## Sets [param keys] ({argument: [property, kind]}, kind bool, float, int or color) of [param obj]
## from [param args]. Returns a failure, or {}.
func _set_all(obj: Object, args: Dictionary, keys: Dictionary) -> Dictionary:
	for k: String in keys:
		if not args.has(k):
			continue
		var prop: String = keys[k][0]
		match keys[k][1]:
			"bool":
				obj.set(prop, bool(args[k]))
			"float":
				obj.set(prop, float(args[k]))
			"int":
				obj.set(prop, int(args[k]))
			"text":
				obj.set(prop, str(args[k]))
			"color":
				if not Color.html_is_valid(str(args[k])):
					return ctx.fail("bad_arguments", "%s: %s is not a color." % [k, args[k]])
				obj.set(prop, Color(str(args[k])))
	return {}

## Saves a resource that lives in its own file (not inside a scene) after it changed. Returns a failure, or {}.
func _save_shared(r: Resource) -> Dictionary:
	if not r or r.resource_path.is_empty() or r.resource_path.contains("::"):
		return {}
	if not ctx.touch(r.resource_path):
		return ctx.error
	var err := ResourceSaver.save(r, r.resource_path)
	return {} if err == OK else ctx.fail("save_failed", "Could not save %s: %s." % [r.resource_path, error_string(err)])

## Saves [param r] as [param path] and returns the saved one (null: see [member MDSMcpContext.error]).
func _save_as(r: Resource, path: String) -> Resource:
	var p := MDSMcpGuard.normalize(path)
	if p.is_empty() or p.get_extension() != "tres":
		ctx.error = ctx.fail("bad_arguments", "%s must be a .tres path inside res://." % path)
		return null
	if not ctx.touch(p):
		return null
	var copy := r.duplicate(true)
	var err := ResourceSaver.save(copy, p)
	if err != OK:
		ctx.error = ctx.fail("save_failed", "Could not save %s: %s." % [p, error_string(err)])
		return null
	return ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE)

static func _file_of(r: Resource) -> String:
	return r.resource_path if r and not r.resource_path.is_empty() and not r.resource_path.contains("::") else ""

static func _hex(c: Color) -> String:
	return "#" + c.to_html(c.a < 1.0)

static func _paths(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var v: Variant = d[k]
		out[str(k)] = v.resource_path if v is Resource else str(v)
	return out

# --- The view --------------------------------------------------------------------------------------

const VIEW_KEYS := {"hide_2d_ground": ["hide_2d_ground", "bool"], "hide_2d_backgrounds": ["hide_2d_backgrounds", "bool"],
	"auto_objects": ["auto_objects", "bool"], "effects_3d": ["effects_3d", "bool"], "draw_distance": ["draw_distance", "float"],
	"water_3d": ["water_3d", "bool"], "water_depth_back": ["water_depth_back", "float"], "water_depth_front": ["water_depth_front", "float"],
	"waterfall_depth": ["waterfall_depth", "float"], "room_animations": ["room_animations", "bool"], "animation_speed": ["animation_speed", "float"],
	"animations_paused": ["animations_paused", "bool"], "background_3d": ["background_3d", "bool"], "background_preset": ["background_preset", "text"],
	"background_sky": ["background_sky", "bool"], "background_depth": ["background_depth", "float"], "background_replaces_wall": ["background_replaces_wall", "bool"],
	"preload_rooms": ["preload_rooms", "bool"], "transition_time": ["transition_time", "float"]}
const LIGHT_KEYS := {"sun": ["sun", "bool"], "sun_color": ["sun_color", "color"], "sun_energy": ["sun_energy", "float"],
	"lights_3d": ["lights_3d", "bool"], "light_depth": ["light_depth", "float"], "light_energy_scale": ["light_energy_scale", "float"]}
const ART_KEYS := {"bands": ["bands", "int"], "shade": ["shade", "float"], "rim": ["rim", "float"], "outline": ["outline", "bool"],
	"outline_color": ["outline_color", "color"], "outline_width": ["outline_width", "float"], "outline_rooms": ["outline_rooms", "bool"]}
const ROOM_KEYS := {"depth_back": ["depth_back", "float"], "depth_front": ["depth_front", "float"], "platform_depth": ["platform_depth", "float"],
	"platform_thickness": ["platform_thickness", "float"], "back_wall": ["back_wall", "bool"], "back_wall_depth": ["back_wall_depth", "float"],
	"back_wall_color": ["back_wall_color", "color"], "back_wall_margin": ["back_wall_margin", "float"], "plain_side": ["plain_side", "color"],
	"plain_top": ["plain_top", "color"], "top_lighten": ["top_lighten", "float"], "use_textures": ["use_textures", "bool"],
	"texture_metres": ["texture_metres", "float"], "roughness": ["roughness", "float"], "chunk_size": ["chunk_size", "float"],
	"draw_distance": ["draw_distance", "float"]}
const KIT_KEYS := {"stone_color": ["stone_color", "color"], "top_color": ["top_color", "color"], "texture_metres": ["texture_metres", "float"],
	"cave_inside": ["cave_inside", "bool"], "rock_color": ["rock_color", "color"], "rock_metres": ["rock_metres", "float"],
	"border_width": ["border_width", "float"], "border_out": ["border_out", "float"], "deep_platforms": ["deep_platforms", "bool"],
	"platform_depth": ["platform_depth", "float"], "platform_height": ["platform_height", "float"], "ledges": ["ledges", "bool"],
	"ledge_height": ["ledge_height", "float"], "ledge_out": ["ledge_out", "float"], "ledge_color": ["ledge_color", "color"],
	"band_color": ["band_color", "color"], "supports": ["supports", "bool"], "support_width": ["support_width", "float"],
	"support_spacing": ["support_spacing", "float"], "support_max": ["support_max", "float"], "pillars_above": ["pillars_above", "bool"],
	"above_height": ["above_height", "float"], "inner_walls": ["inner_walls", "bool"], "inner_color": ["inner_color", "color"],
	"walk_room": ["walk_room", "float"], "arcade": ["arcade", "bool"], "arch_width": ["arch_width", "float"], "arch_height": ["arch_height", "float"],
	"pier_width": ["pier_width", "float"], "arcade_depth": ["arcade_depth", "float"], "arcade_thickness": ["arcade_thickness", "float"],
	"arcade_color": ["arcade_color", "color"], "ruins": ["ruins", "bool"], "ruin_density": ["ruin_density", "float"],
	"ruin_depth": ["ruin_depth", "float"], "ruin_depth_far": ["ruin_depth_far", "float"], "ruin_color": ["ruin_color", "color"],
	"haze_color": ["haze_color", "color"], "haze": ["haze", "float"], "back_depth": ["back_depth", "float"], "seed": ["seed", "int"], "separate_seeds": ["separate_seeds", "bool"],
	"scatter_amount": ["scatter_amount", "float"], "rough_stone": ["rough_stone", "bool"], "ledge_blocks": ["ledge_blocks", "bool"]}
const RULE_KEYS := {"enabled": ["enabled", "bool"], "seed_offset": ["seed_offset", "int"]}
const SCATTER_SURFACES := ["floor", "wall", "ceiling", "background"]
## The settings of an [MDS25DScatterRule], next to its pieces and surface.
const SCATTER_KEYS := {"density": ["density", "float"], "spacing": ["spacing", "float"], "edge_distance": ["edge_distance", "float"],
	"depth_near": ["depth_near", "float"], "depth_far": ["depth_far", "float"], "in_front": ["in_front", "bool"],
	"scale_min": ["scale_min", "float"], "scale_max": ["scale_max", "float"], "turn": ["turn", "float"], "lean": ["lean", "float"],
	"follow_slope": ["follow_slope", "bool"], "sink": ["sink", "float"], "shadows": ["shadows", "bool"], "keep_clear": ["keep_clear", "float"], "keep_place": ["keep_place", "bool"]}
const PIECE_KEYS := {"prop": ["prop", "text"], "size": ["size", "float"], "color": ["color", "color"], "weight": ["weight", "float"], "variants": ["variants", "int"]}
## The kit's own 3D scenes and textures: {argument: is a texture}.
const KIT_FILES := {"ledge_scene": false, "support_scene": false, "arch_scene": false, "stone_texture": true, "rock_texture": true}

## What a view shows and how, for a reply.
static func _view_info(opened: Dictionary) -> Dictionary:
	var v: MDS25DView = opened.view
	if not v:
		return {"game": opened.path, "view": "none", "note": "The game scene has no MDS25DView: with the world's 2.5D view on (mds25d_settings), MDS 2.5D adds one with the defaults when the game starts."}
	var out := {"game": opened.path, "view": str(opened.root.get_path_to(v))}
	for k: String in VIEW_KEYS:
		out[k] = v.get(VIEW_KEYS[k][0])
	out.auto_models = Array(v.auto_models)
	out.enemy_models = _paths(v.enemy_models)
	out.object_models = _paths(v.object_models)
	var light := {"sun_color": _hex(v.sun_color), "sun_down": v.sun_angles.x, "sun_side": v.sun_angles.y,
		"environment": v.environment.resource_path if v.environment else ""}
	for k: String in LIGHT_KEYS:
		if k != "sun_color":
			light[k] = v.get(LIGHT_KEYS[k][0])
	out.light = light
	out.art_style = _art_info(v.art_style)
	out.room_style = _room_info(v.room_style)
	return out

static func _art_info(a: MDS25DArtStyle) -> Dictionary:
	if not a:
		return {"preset": "off"}
	var out := {"shading": "toon" if a.shading == MDS25DArtStyle.Shading.TOON else "standard", "file": _file_of(a)}
	for k: String in ART_KEYS:
		out[k] = _hex(a.get(k)) if a.get(k) is Color else a.get(k)
	return out

static func _room_info(r: MDS25DRoomStyle) -> Dictionary:
	var style := r if r else MDS25DRoomStyle.new()
	var out := {"default": r == null, "file": _file_of(r)}
	for k: String in ROOM_KEYS:
		out[k] = _hex(style.get(k)) if style.get(k) is Color else style.get(k)
	out.kit = _kit_info(style.kit)
	return out

static func _kit_info(k: MDS25DRoomKit) -> Dictionary:
	if not k:
		return {"preset": "off"}
	var out := {"file": _file_of(k), "ruin_scenes": k.ruin_scenes.filter(func(r: PackedScene) -> bool: return r != null).map(func(r: PackedScene) -> String: return r.resource_path)}
	for key: String in KIT_KEYS:
		var val: Variant = k.get(key)
		out[key] = (val.to_html(true) if key == "band_color" else _hex(val)) if val is Color else val
	for key: String in KIT_FILES:
		var r: Resource = k.get(key)
		out[key] = r.resource_path if r else ""
	out.rules = k.rules.filter(func(r: MDS25DRule) -> bool: return r != null).map(func(r: MDS25DRule) -> Dictionary:
		var one := {"rule": _rule_name(r), "enabled": r.enabled, "seed_offset": r.seed_offset}
		if r is MDS25DScatterRule:
			one.merge(_scatter_info(r as MDS25DScatterRule))
		return one)
	return out

static func _scatter_info(r: MDS25DScatterRule) -> Dictionary:
	var out := {"surface": SCATTER_SURFACES[r.surface]}
	for k: String in SCATTER_KEYS:
		out[k] = r.get(k)
	out.pieces = r.pieces.filter(func(p: MDS25DScatterPiece) -> bool: return p != null).map(func(p: MDS25DScatterPiece) -> Dictionary:
		var one := {"scene": p.scene.resource_path} if p.scene else {"prop": p.prop, "color": p.color.to_html(true), "variants": p.variants}
		one.merge({"size": p.size, "weight": p.weight})
		return one)
	return out

## Sets [param r]'s settings from [param args]. Returns a failure, or {}.
func _set_scatter(r: MDS25DScatterRule, args: Dictionary) -> Dictionary:
	var bad := _set_all(r, args, SCATTER_KEYS)
	if not bad.is_empty():
		return bad
	if args.has("surface"):
		r.surface = SCATTER_SURFACES.find(str(args.surface)) as MDS25DScatterRule.Surface
	if args.has("pieces"):
		var list: Array[MDS25DScatterPiece] = []
		for given: Dictionary in args.pieces:
			var p := MDS25DScatterPiece.new()
			bad = _set_all(p, given, PIECE_KEYS)
			if not bad.is_empty():
				return bad
			if not str(given.get("scene", "")).is_empty():
				p.scene = _scene_3d(str(given.scene))
				if not p.scene:
					return ctx.error
			list.append(p)
		r.pieces = list
	return {}

## What the tool calls [param r]: its file, else a built-in rule's name, else its script.
static func _rule_name(r: MDS25DRule) -> String:
	if not _file_of(r).is_empty():
		return _file_of(r)
	for name: String in MDS25DRoomKit.BUILT_IN_RULES + ["scatter"]:
		if MDS25DRoomKit.built_in_rule(name).get_script() == r.get_script():
			return name
	return (r.get_script() as Script).resource_path

## Opens the game scene, calls [param change] (view, opened) -> failure or {} when the arguments
## change something, saves, and replies with the view.
func _with_view(args: Dictionary, changing: bool, change: Callable) -> Dictionary:
	var opened := _open_game(args, changing)
	if opened.is_empty():
		return ctx.error
	if not changing:
		var info := _view_info(opened)
		_close(opened)
		return info
	var bad: Dictionary = change.call(opened.view, opened)
	if not bad.is_empty():
		return _drop_scene(opened, bad)
	var out := _view_info(opened)
	out.added_view = opened.added
	var bad2 := _save_scene(opened)
	return bad2 if not bad2.is_empty() else out

func _view(args: Dictionary, _report: Callable) -> Dictionary:
	var maps := {}
	for k in ["enemy_models", "object_models"]:
		if not args.has(k):
			continue
		if not args[k] is Dictionary:
			return ctx.fail("bad_arguments", "%s is {key: scene}." % k)
		var m := {}
		for key in args[k]:
			var given := str(args[k][key])
			if given.is_empty():
				m[str(key)] = ""
				continue
			if not _scene_3d(given):
				return ctx.error
			m[str(key)] = MDSMcpGuard.normalize(given)
		maps[k] = m
	var changing := _has_any(args, VIEW_KEYS.keys() + ["auto_models", "enemy_models", "object_models"])
	return _with_view(args, changing, func(v: MDS25DView, _o: Dictionary) -> Dictionary:
		var bad := _set_all(v, args, VIEW_KEYS)
		if not bad.is_empty():
			return bad
		if args.has("auto_models"):
			v.auto_models = PackedStringArray(args.auto_models.map(func(g: Variant) -> String: return str(g)))
		for k: String in maps:
			var d: Dictionary = (v.get(k) as Dictionary).duplicate()
			for key: String in maps[k]:
				if str(maps[k][key]).is_empty():
					d.erase(key)
				else:
					d[key] = maps[k][key]
			v.set(k, d)
		return {})

func _light(args: Dictionary, _report: Callable) -> Dictionary:
	var env: Environment = null
	if args.has("environment") and not str(args.environment).is_empty():
		env = _resource(str(args.environment), "Environment") as Environment
		if not env:
			return ctx.error
	var changing := _has_any(args, LIGHT_KEYS.keys() + ["sun_down", "sun_side", "environment"])
	return _with_view(args, changing, func(v: MDS25DView, _o: Dictionary) -> Dictionary:
		var bad := _set_all(v, args, LIGHT_KEYS)
		if not bad.is_empty():
			return bad
		v.sun_angles = Vector2(float(args.get("sun_down", v.sun_angles.x)), float(args.get("sun_side", v.sun_angles.y)))
		if args.has("environment"):
			v.environment = env
		return {})

func _art_style(args: Dictionary, _report: Callable) -> Dictionary:
	var used: MDS25DArtStyle = null
	if args.has("use"):
		used = _resource(str(args.use), "MDS25DArtStyle") as MDS25DArtStyle
		if not used:
			return ctx.error
	if args.get("preset", "") == "off" and _has_any(args, ART_KEYS.keys() + ["shading", "use", "save_as"]):
		return ctx.fail("bad_arguments", "preset off takes the art style away: give nothing else with it.")
	var changing := _has_any(args, ART_KEYS.keys() + ["preset", "shading", "use", "save_as"])
	return _with_view(args, changing, func(v: MDS25DView, _o: Dictionary) -> Dictionary:
		if args.get("preset", "") == "off":
			v.art_style = null
			return {}
		var style: MDS25DArtStyle = used
		if not style and args.has("preset"):
			style = MDS25DArtStyle.toon_outline()
			if args.preset == "standard":
				style.shading = MDS25DArtStyle.Shading.STANDARD
				style.outline = false
		if not style:
			style = v.art_style if v.art_style else MDS25DArtStyle.toon_outline()
		if args.has("shading"):
			style.shading = MDS25DArtStyle.Shading.TOON if args.shading == "toon" else MDS25DArtStyle.Shading.STANDARD
		var bad := _set_all(style, args, ART_KEYS)
		if not bad.is_empty():
			return bad
		if args.has("save_as"):
			style = _save_as(style, str(args.save_as)) as MDS25DArtStyle
			if not style:
				return ctx.error
		elif _has_any(args, ART_KEYS.keys() + ["shading"]):
			bad = _save_shared(style)
			if not bad.is_empty():
				return bad
		v.art_style = style
		return {})

func _room_style(args: Dictionary, _report: Callable) -> Dictionary:
	var used: MDS25DRoomStyle = null
	if args.has("use"):
		used = _resource(str(args.use), "MDS25DRoomStyle") as MDS25DRoomStyle
		if not used:
			return ctx.error
	var changing := _has_any(args, ROOM_KEYS.keys() + ["reset", "use", "save_as"])
	return _with_view(args, changing, func(v: MDS25DView, _o: Dictionary) -> Dictionary:
		var style: MDS25DRoomStyle = used
		if not style:
			style = MDS25DRoomStyle.new() if args.get("reset", false) or not v.room_style else v.room_style
		var bad := _set_all(style, args, ROOM_KEYS)
		if not bad.is_empty():
			return bad
		if args.has("save_as"):
			style = _save_as(style, str(args.save_as)) as MDS25DRoomStyle
			if not style:
				return ctx.error
		elif _has_any(args, ROOM_KEYS.keys()):
			bad = _save_shared(style)
			if not bad.is_empty():
				return bad
		v.room_style = style
		return {})

func _room_kit(args: Dictionary, _report: Callable) -> Dictionary:
	var used: MDS25DRoomKit = null
	if args.has("use"):
		used = _resource(str(args.use), "MDS25DRoomKit") as MDS25DRoomKit
		if not used:
			return ctx.error
	if args.get("preset", "") == "off" and _has_any(args, KIT_KEYS.keys() + KIT_FILES.keys() + ["ruin_scenes", "rules", "use", "save_as"]):
		return ctx.fail("bad_arguments", "preset off takes the room kit away: give nothing else with it.")
	var files := {}
	for k: String in KIT_FILES:
		if not args.has(k):
			continue
		if str(args[k]).is_empty():
			files[k] = null
			continue
		if KIT_FILES[k]:
			var tex := _resource(str(args[k]), "Texture2D")
			if not tex:
				return ctx.error
			files[k] = tex
		else:
			var scene := _scene_3d(str(args[k]))
			if not scene:
				return ctx.error
			files[k] = scene
	var ruins: Array[PackedScene] = []
	if args.has("ruin_scenes"):
		if not args.ruin_scenes is Array:
			return ctx.fail("bad_arguments", "ruin_scenes is a list of 3D scenes.")
		for given in args.ruin_scenes:
			var scene := _scene_3d(str(given))
			if not scene:
				return ctx.error
			ruins.append(scene)
	var rules: Array[MDS25DRule] = []
	for given: Dictionary in args.get("rules", []):
		var rule := MDS25DRoomKit.built_in_rule(str(given.rule))
		if not rule:
			# Any script that extends MDS25DRule will do, so not _resource(), which wants the class itself.
			var file := MDSMcpGuard.normalize(str(given.rule))
			rule = load(file) as MDS25DRule if not file.is_empty() and ResourceLoader.exists(file) else null
			if not rule:
				return ctx.fail("not_found", "%s isn't a built-in rule (%s, scatter) or an MDS25DRule .tres in the project." % [given.rule, ", ".join(MDS25DRoomKit.BUILT_IN_RULES)])
		var wrong := _set_scatter(rule as MDS25DScatterRule, given) if rule is MDS25DScatterRule else {}
		if not wrong.is_empty():
			return wrong
		if not rule is MDS25DScatterRule and _has_any(given, SCATTER_KEYS.keys() + ["pieces", "surface"]):
			return ctx.fail("bad_arguments", "Only a scatter rule has pieces and the settings with them, not %s." % given.rule)
		rules.append(rule)
	var changes := KIT_KEYS.keys() + KIT_FILES.keys() + ["ruin_scenes", "rules"]
	var changing := _has_any(args, changes + ["preset", "use", "save_as"])
	return _with_view(args, changing, func(v: MDS25DView, _o: Dictionary) -> Dictionary:
		var room: MDS25DRoomStyle = v.room_style if v.room_style else MDS25DRoomStyle.new()
		if args.get("preset", "") == "off":
			room.kit = null
		else:
			var kit: MDS25DRoomKit = used
			if not kit and args.has("preset"):
				kit = MDS25DRoomKit.preset(str(args.preset))
			if not kit:
				kit = room.kit if room.kit else MDS25DRoomKit.preset("sandstone")
			var bad := _set_all(kit, args, KIT_KEYS)
			if not bad.is_empty():
				return bad
			for k: String in files:
				kit.set(k, files[k])
			if args.has("ruin_scenes"):
				kit.ruin_scenes = ruins
			if args.has("rules"):
				for i in rules.size():
					bad = _set_all(rules[i], args.rules[i], RULE_KEYS)
					if bad.is_empty() and _has_any(args.rules[i], RULE_KEYS.keys() + SCATTER_KEYS.keys() + ["pieces", "surface"]):
						bad = _save_shared(rules[i])
					if not bad.is_empty():
						return bad
				kit.rules = rules
			if args.has("save_as"):
				kit = _save_as(kit, str(args.save_as)) as MDS25DRoomKit
				if not kit:
					return ctx.error
			elif _has_any(args, changes):
				bad = _save_shared(kit)
				if not bad.is_empty():
					return bad
			room.kit = kit
		var bad2 := _save_shared(room)
		if not bad2.is_empty():
			return bad2
		v.room_style = room
		return {})

# --- Models and objects ----------------------------------------------------------------------------

const MODEL_KEYS := {"height": ["height", "float"], "depth": ["depth", "float"], "turn_time": ["turn_time", "float"],
	"hide_2d_visual": ["hide_2d_visual", "bool"], "model_faces_right": ["model_faces_right", "bool"], "color": ["color", "color"],
	"limb_color": ["limb_color", "color"], "glow": ["glow", "bool"], "glow_color": ["glow_color", "color"], "glow_energy": ["glow_energy", "float"],
	"loop_moves": ["loop_moves", "bool"], "animation_fps": ["animation_fps", "int"], "animation_speed": ["animation_speed", "float"],
	"toward_camera": ["toward_camera", "float"], "hurt_flash": ["hurt_flash", "float"]}

## The attachment [param d] describes. Null: see [member MDSMcpContext.error].
func _attachment(d: Variant) -> MDS25DAttachment:
	if not d is Dictionary:
		ctx.error = ctx.fail("bad_arguments", "Each attachment is an object: {shape or scene, point, ...}.")
		return null
	var a := MDS25DAttachment.new()
	if d.has("scene"):
		a.scene = _scene_3d(str(d.scene))
		if not a.scene:
			return null
	if d.has("shape"):
		if not d.shape in ATTACHMENT_SHAPES:
			ctx.error = ctx.fail("bad_arguments", "%s is not a shape: %s." % [d.shape, ", ".join(ATTACHMENT_SHAPES)])
			return null
		a.shape = str(d.shape)
	a.point = str(d.get("point", a.point))
	for k in ["offset", "rotation"]:
		if d.has(k):
			var v: Variant = d[k]
			if not v is Array or v.size() != 3:
				ctx.error = ctx.fail("bad_arguments", "%s is [x, y, z]." % k)
				return null
			a.set("offset" if k == "offset" else "rotation_degrees", Vector3(float(v[0]), float(v[1]), float(v[2])))
	if d.has("scale"):
		a.scale = maxf(float(d.scale), 0.05)
	if d.has("states"):
		a.states = PackedStringArray(Array(d.states).map(func(s: Variant) -> String: return str(s)))
	var bad := _set_all(a, d, {"color": ["color", "color"], "glow": ["glow", "bool"], "glow_color": ["glow_color", "color"]})
	if not bad.is_empty():
		ctx.error = bad
		return null
	return a

static func _attachment_info(a: MDS25DAttachment) -> Dictionary:
	var out := {"point": a.point, "scale": a.scale}
	if a.scene:
		out.scene = a.scene.resource_path
	else:
		out.shape = a.shape
	if not a.states.is_empty():
		out.states = Array(a.states)
	if a.offset != Vector3.ZERO:
		out.offset = [a.offset.x, a.offset.y, a.offset.z]
	if a.rotation_degrees != Vector3.ZERO:
		out.rotation = [a.rotation_degrees.x, a.rotation_degrees.y, a.rotation_degrees.z]
	if a.glow:
		out.glow = _hex(a.glow_color)
	return out

static func _model_info(root: Node, m: MDS25DModel) -> Dictionary:
	var out := {"body": str(root.get_path_to(m.get_parent())), "node": str(root.get_path_to(m)),
		"model": m.model.resource_path if m.model else "", "animations": m.animations.duplicate(),
		"model_animations": Array(m.model_animations()), "loop_moves": m.loop_moves, "animation_fps": m.animation_fps,
		"animation_fps_by_state": m.animation_fps_by_state.duplicate(), "animation_speed": m.animation_speed,
		"states": Array(m.movement_states()), "fight_moves": Array(m.fight_moves()),
		"attachments": m.attachments.map(func(a: MDS25DAttachment) -> Dictionary: return _attachment_info(a))}
	if not m.model:
		out.figure = {"color": _hex(m.color), "limb_color": _hex(m.limb_color), "glow": m.glow}
	return out

## The first child of [param body] that passes [param test], or null.
static func _child_of(body: Node, test: Callable) -> Node:
	for c in body.get_children():
		if test.call(c):
			return c
	return null

func _model(args: Dictionary, _report: Callable) -> Dictionary:
	var scene: PackedScene = null
	if args.has("model") and not str(args.model).is_empty():
		scene = _scene_3d(str(args.model))
		if not scene:
			return ctx.error
	if args.has("animations") and not args.animations is Dictionary:
		return ctx.fail("bad_arguments", "animations is {state: animation name}.")
	var fps_by := {}
	if args.has("animation_fps_by_state"):
		if not args.animation_fps_by_state is Dictionary:
			return ctx.fail("bad_arguments", "animation_fps_by_state is {state: frames a second}.")
		for k in args.animation_fps_by_state:
			var v: Variant = args.animation_fps_by_state[k]
			if not (v is int or v is float) or float(v) < 0.0 or float(v) > 60.0 or float(v) != floorf(float(v)):
				return ctx.fail("bad_arguments", "animation_fps_by_state.%s is a whole number from 0 to 60." % k)
			if int(v) > 0:
				fps_by[str(k)] = int(v)
	var attachments: Array[MDS25DAttachment] = []
	for d in args.get("attachments", []):
		var a := _attachment(d)
		if not a:
			return ctx.error
		attachments.append(a)
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var body := root.get_node_or_null(NodePath(str(args.get("node", "."))))
	if not body is Node2D:
		return _drop_scene(opened, ctx.fail("node_not_found", "%s isn't a 2D body in %s." % [args.get("node", "."), opened.path], "mds_room_items or mds_scene_tree lists them."))
	var m := _child_of(body, func(c: Node) -> bool: return c is MDS25DModel) as MDS25DModel
	var added := m == null
	if added:
		m = MDS25DModel.new()
		m.name = "Model3D"
		body.add_child(m, true)
		m.owner = root
	if args.has("model"):
		m.model = scene
	if args.has("animations"):
		var map := {}
		for k in args.animations:
			map[str(k)] = str(args.animations[k])
		m.animations = map
	if args.has("animation_fps_by_state"):
		m.animation_fps_by_state = fps_by
	if args.has("offset"):
		m.offset = _vec2(args.offset)
	var bad := _set_all(m, args, MODEL_KEYS)
	if not bad.is_empty():
		return _drop_scene(opened, bad)
	if args.has("attachments"):
		m.attachments = attachments
	var out := _model_info(root, m)
	out.scene = opened.path
	out.added = added
	if m.model:
		var r := MDS25DModelCheck.check_scene(m.model, m.animations)
		out.check = {"ok": r.ok, "problems": r.problems, "warnings": r.warnings, "states": r.states, "animations": r.animations}
		var missing := m.attachments.filter(func(a: MDS25DAttachment) -> bool:
			return not a.point in MDS25DFigure.POINTS and not a.point in r.get("bones", []))
		if not missing.is_empty():
			out.check.warnings = r.warnings + ["The model has no bone %s for an attachment." % ", ".join(missing.map(func(a: MDS25DAttachment) -> String: return a.point))]
	else:
		var off := m.attachments.filter(func(a: MDS25DAttachment) -> bool: return not a.point in MDS25DFigure.POINTS)
		if not off.is_empty():
			out.warnings = ["The built-in figure has no point %s: its points are %s." % [", ".join(off.map(func(a: MDS25DAttachment) -> String: return a.point)), ", ".join(MDS25DFigure.POINTS)]]
	var bad2 := _save_scene(opened)
	return bad2 if not bad2.is_empty() else out

func _object(args: Dictionary, _report: Callable) -> Dictionary:
	var scene: PackedScene = null
	if args.has("scene_3d") and not str(args.scene_3d).is_empty():
		scene = _scene_3d(str(args.scene_3d))
		if not scene:
			return ctx.error
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var obj := root.get_node_or_null(NodePath(str(args.node)))
	if not obj is Node2D or obj == root:
		return _drop_scene(opened, ctx.fail("node_not_found", "%s isn't an object in %s." % [args.node, opened.path], "mds_room_items lists them."))
	var look := _child_of(obj, func(c: Node) -> bool: return c is MDS25DObject) as MDS25DObject
	var kind := str(args.get("kind", look.kind if look else "auto"))
	if kind == "auto" and MDS25DObject.kind_of(obj).is_empty() and not scene and not (look and look.scene):
		return _drop_scene(opened, ctx.fail("unknown_object", "MDS 2.5D has no built-in look for %s (%s)." % [args.node, obj.get_class()], "Give kind (%s) or scene." % ", ".join(MDS25DObject.KINDS)))
	var added := look == null
	if added:
		look = MDS25DObject.new()
		look.name = "Look3D"
		obj.add_child(look, true)
		look.owner = root
	look.kind = kind
	if args.has("scene_3d"):
		look.scene = scene
	var bad := _set_all(look, args, {"depth": ["depth", "float"], "hide_2d": ["hide_2d", "bool"], "scene_scale": ["scene_scale", "float"], "toward_camera": ["toward_camera", "float"]})
	if not bad.is_empty():
		return _drop_scene(opened, bad)
	var out := {"scene": opened.path, "node": str(root.get_path_to(look)), "added": added, "kind": look.kind,
		"shows": look.scene.resource_path if look.scene else (look.kind if look.kind != "auto" else MDS25DObject.kind_of(obj)), "depth": look.depth}
	var bad2 := _save_scene(opened)
	return bad2 if not bad2.is_empty() else out

func _room_scene(args: Dictionary, _report: Callable) -> Dictionary:
	var path := ""
	if not str(args.scene_3d).is_empty():
		if not _scene_3d(str(args.scene_3d)):
			return ctx.error
		path = MDSMcpGuard.normalize(str(args.scene_3d))
	var world := ctx.edit_world(args)
	if not world or not ctx.has_room(world, str(args.room)):
		return ctx.error
	world.set_room_value(str(args.room), MDS25DView.ROOM_SCENE_KEY, path)
	var bad := ctx.save_world(world)
	return bad if not bad.is_empty() else {"world": world.path, "room": args.room, "scene_3d": path, "built_from_collision": path.is_empty()}

func _area(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := args.has("ring") or args.has("backdrop") or args.has("look")
	var world := ctx.edit_world(args) if changing else ctx.read_world(args)
	if not world:
		return ctx.error
	var room := str(args.get("room", ""))
	var area := str(args.get("area", ""))
	if not room.is_empty():
		if not ctx.has_room(world, room):
			return ctx.error
		if args.has("ring") or args.has("backdrop"):
			return ctx.fail("bad_arguments", "A room has only a look of its own: ring and backdrop are an area's.")
	elif not world.has_area(area):
		return ctx.fail("area_not_found", "The world has no area %s." % area, "mds_world_get lists the areas.")
	if args.has("ring"):
		var ring: Variant = args.ring
		if ring is Dictionary and not (ring.has("x") and float(ring.get("width", 0.0)) > 0.0):
			return ctx.fail("bad_arguments", "A ring is true, false or {x, width}.")
		world.set_area_value(area, "ring", ring if ring is Dictionary or (ring is bool and ring) else null)
	if args.has("backdrop"):
		var b: Dictionary = (args.backdrop as Dictionary).duplicate(true) if args.backdrop is Dictionary else {}
		if not b.is_empty():
			if not _scene_3d(str(b.get("scene", ""))):
				return ctx.error
			b.scene = MDSMcpGuard.normalize(str(b.scene))
		world.set_area_value(area, MDS25DView.BACKDROP_KEY, b if not b.is_empty() else null)
	if args.has("look"):
		var look: Dictionary = args.look if args.look is Dictionary else {}
		var wrong := MDS25DLook.wrong_keys(look)
		if not wrong.is_empty():
			return ctx.fail("bad_arguments", "%s: not a look's, or not a value it can have. A look has: %s." % [", ".join(wrong), ", ".join(MDS25DLook.KEYS.keys())])
		if room.is_empty():
			world.set_area_value(area, MDS25DView.LOOK_KEY, look if not look.is_empty() else null)
		else:
			world.set_room_value(room, MDS25DView.LOOK_KEY, look if not look.is_empty() else null)
	if changing:
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	if not room.is_empty():
		var own: Variant = world.get_room_value(room, MDS25DView.LOOK_KEY, {})
		return {"world": world.path, "room": room, "look": own if own is Dictionary else {}}
	var values: Dictionary = world.get_areas()[area]
	var out := {"world": world.path, "area": area, "look": values.get(MDS25DView.LOOK_KEY, {}), "backdrop": values.get(MDS25DView.BACKDROP_KEY, {}), "ring": {}}
	var r := world.get_area_ring(area)
	if r.y > 0.0:
		out.ring = {"x": r.x, "width": r.y, "radius": snappedf(MDS25DMapping.new(float(world.get_setting(MDS25DView.SETTING_PPM, MDS25DSpace.DEFAULT_PPM))).ring_radius(r.y), 0.001)}
	return out

func _background(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := args.has("preset")
	var world := ctx.edit_world(args) if changing else ctx.read_world(args)
	if not world:
		return ctx.error
	var room := str(args.get("room", ""))
	var area := str(args.get("area", ""))
	if not room.is_empty() and not ctx.has_room(world, room):
		return ctx.error
	if not area.is_empty() and not world.get_areas().has(area):
		return ctx.fail("area_not_found", "The world has no area %s." % area, "mds_world_get lists the areas.")
	var key := MDS25DView.ROOM_BACKGROUND_KEY
	if changing:
		var v := str(args.preset)
		if not room.is_empty():
			world.set_room_value(room, key, v)
		elif not area.is_empty():
			world.set_area_value(area, key, v)
		else:
			world.set_setting(key, v)
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	var out := {"world": world.path, "world_preset": str(world.get_setting(key, ""))}
	if not area.is_empty():
		out.area = area
		out.area_preset = str((world.get_areas().get(area, {}) as Dictionary).get(key, ""))
	if not room.is_empty():
		out.room = room
		out.room_preset = str(world.get_room_value(room, key, ""))
		var bg := MDSEnvironment.background_for_room(world, room)
		out.background_2d = bg
		var v2 := out.room_preset as String
		if v2.is_empty():
			var a2 := world.get_room_area(room)
			v2 = str((world.get_areas().get(a2, {}) as Dictionary).get(key, "")) if not a2.is_empty() else ""
		if v2.is_empty():
			v2 = out.world_preset
		if v2.is_empty() or v2 == "auto":
			v2 = "none" if bg.is_empty() or MDSEnvironment.is_none(bg) else MDS25DBackground.preset_for_style(bg)
		out.shown = v2
	return out

## Gives value [param v] under [param key] to the room, area or world [param args] name (null: takes it
## away). Returns {} or a failure.
func _set_place_value(args: Dictionary, key: String, v: Variant) -> Dictionary:
	var world := ctx.edit_world(args)
	if not world:
		return ctx.error
	var room := str(args.get("room", ""))
	var area := str(args.get("area", ""))
	if not room.is_empty():
		if not ctx.has_room(world, room):
			return ctx.error
		world.set_room_value(room, key, v)
	elif not area.is_empty():
		if not world.get_areas().has(area):
			return ctx.fail("area_not_found", "The world has no area %s." % area, "mds_world_get lists the areas.")
		world.set_area_value(area, key, v)
	else:
		world.set_setting(key, v)
	return ctx.save_world(world)

func _place_info(args: Dictionary, key: String) -> Dictionary:
	var world := ctx.read_world(args)
	if not world:
		return ctx.error
	var room := str(args.get("room", ""))
	var area := str(args.get("area", ""))
	if not room.is_empty():
		return {"room": room, "value": world.get_room_value(room, key, null)}
	if not area.is_empty():
		return {"area": area, "value": (world.get_areas().get(area, {}) as Dictionary).get(key)}
	return {"world": world.path, "value": world.get_setting(key, null)}

func _atmosphere(args: Dictionary, _report: Callable) -> Dictionary:
	var out := {}
	if args.has("path"):
		var path := MDSMcpGuard.normalize(str(args.path))
		if path.is_empty() or path.get_extension() != "tres":
			return ctx.fail("bad_arguments", "path must be a .tres path inside res://.")
		var from := str(args.get("from", path))
		var a := _resource(from, "MDS25DAtmosphere") as MDS25DAtmosphere if ResourceLoader.exists(from) else null
		if not a and args.has("from"):
			return ctx.error if ctx.error else ctx.fail("not_found", "%s isn't an MDS25DAtmosphere." % from)
		a = a.duplicate() as MDS25DAtmosphere if a else MDS25DAtmosphere.new()
		var values := MDSMcpValues.new()
		if not values.set_all(a, args.get("set", {})):
			return ctx.fail("bad_value", values.error)
		if a.drift not in MDS25DAtmosphere.DRIFTS:
			return ctx.fail("bad_value", "drift is one of %s." % ", ".join(MDS25DAtmosphere.DRIFTS))
		var saved := _save_as(a, path)
		if not saved:
			return ctx.error
		out.path = path
	if args.has("use"):
		var use: Variant = args.use
		for one: Variant in (use if use is Array else [{"use": use}]):
			var p := str((one as Dictionary).get("use", "")) if one is Dictionary else ""
			if not p.is_empty() and not (ResourceLoader.exists(p) and load(p) is MDS25DAtmosphere):
				return ctx.fail("not_found", "%s isn't an MDS25DAtmosphere." % p, "Make it first with path and set.")
		var bad := _set_place_value(args, MDS25DAtmosphere.ROOM_KEY, null if use is String and use == "" else use)
		if not bad.is_empty():
			return bad
	if out.is_empty() or args.has("use"):
		out.merge(_place_info(args, MDS25DAtmosphere.ROOM_KEY))
	return out

func _place_style(args: Dictionary, _report: Callable) -> Dictionary:
	var out := {}
	if _has_any(args, ["set", "kit", "from"]) and not args.has("path"):
		return ctx.fail("bad_arguments", "set, kit and from change a style: give its path.")
	if args.has("path"):
		var path := MDSMcpGuard.normalize(str(args.path))
		if path.is_empty() or path.get_extension() != "tres":
			return ctx.fail("bad_arguments", "path must be a .tres path inside res://.")
		var from := str(args.get("from", path))
		var style: MDS25DRoomStyle
		if args.has("from") or ResourceLoader.exists(path):
			style = _resource(from, "MDS25DRoomStyle") as MDS25DRoomStyle
			if not style:
				return ctx.error
		style = style.duplicate() as MDS25DRoomStyle if style else MDS25DRoomStyle.new()
		var values := MDSMcpValues.new()
		if not values.set_all(style, args.get("set", {})):
			return ctx.fail("bad_value", values.error)
		if args.has("kit"):
			var name := str(args.kit)
			if name == "off":
				style.kit = null
			elif MDS25DRoomKit.PRESETS.has(name):
				style.kit = MDS25DRoomKit.preset(name)
			else:
				style.kit = _resource(name, "MDS25DRoomKit") as MDS25DRoomKit
				if not style.kit:
					return ctx.error
		style = _save_as(style, path) as MDS25DRoomStyle
		if not style:
			return ctx.error
		out.path = path
		out.style = _room_info(style)
	if args.has("use"):
		var use := str(args.use)
		if not use.is_empty():
			if not _resource(use, "MDS25DRoomStyle"):
				return ctx.error
			use = MDSMcpGuard.normalize(use)
		var bad := _set_place_value(args, MDS25DView.ROOM_STYLE_KEY, use if not use.is_empty() else null)
		if not bad.is_empty():
			return bad
	if out.is_empty() or args.has("use"):
		var world := ctx.read_world(args)
		if not world:
			return ctx.error
		var room := str(args.get("room", ""))
		if not room.is_empty() and not ctx.has_room(world, room):
			return ctx.error
		if room.is_empty() and args.has("area") and not world.get_areas().has(str(args.area)):
			return ctx.fail("area_not_found", "The world has no area %s." % args.area, "mds_world_get lists the areas.")
		out.merge(_place_info(args, MDS25DView.ROOM_STYLE_KEY))
		if not room.is_empty():
			var shown := MDS25DView.place_style(world, room)
			out.shown = _file_of(shown) if shown else "the view's own"
	return out

const BIOME_CONTROLS := ["density", "ruins", "haze", "main_color", "shuffle", "seed"]

func _biome(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := _has_any(args, BIOME_CONTROLS + ["biome", "play_3d"])
	if args.get("biome") is String and str(args.biome).is_empty() and _has_any(args, BIOME_CONTROLS):
		return ctx.fail("bad_arguments", "biome \"\" takes the biome away: give no controls with it.")
	var color := Color.WHITE
	if args.has("main_color"):
		if not Color.html_is_valid(str(args.main_color)):
			return ctx.fail("bad_arguments", "main_color is #rrggbb.")
		color = Color.html(str(args.main_color))
	var world := ctx.read_world(args)
	if not world:
		return ctx.error
	var room := str(args.get("room", ""))
	var area := str(args.get("area", ""))
	var place := MDS25DBiomePlaces.whole_world()
	if not room.is_empty():
		if not ctx.has_room(world, room):
			return ctx.error
		place = MDS25DBiomePlaces.room(room)
	elif not area.is_empty():
		if not world.get_areas().has(area):
			return ctx.fail("area_not_found", "The world has no area %s." % area, "mds_world_get lists the areas.")
		place = MDS25DBiomePlaces.area(area)
	if changing:
		var style: MDS25DRoomStyle = null
		if args.has("biome"):
			style = MDS25DBiome.make(str(args.biome))
		elif _has_any(args, BIOME_CONTROLS):
			style = MDS25DBiomePlaces.style_at(world, place)
			if not style or not style.kit:
				return ctx.fail("bad_arguments", "This place shows no biome: give biome too.")
			style = MDS25DBiome.copy(style)
		if style:
			if args.has("density"):
				MDS25DBiome.set_density(style, float(args.density))
			if args.has("ruins"):
				MDS25DBiome.set_ruins(style, float(args.ruins))
			if args.has("haze"):
				MDS25DBiome.set_haze(style, float(args.haze))
			if args.has("main_color"):
				MDS25DBiome.set_main_color(style, color)
			if args.get("shuffle", false):
				MDS25DBiome.shuffle(style)
			if args.has("seed"):
				style.kit.seed = int(args.seed)
		world = ctx.edit_world(args)
		if not world:
			return ctx.error
		if style:
			if not ctx.touch(MDS25DBiomePlaces.file_for(world, place)):
				return ctx.error
			if MDS25DBiomePlaces.give(world, place, style).is_empty():
				return ctx.fail("save_failed", "Could not save the biome's file.")
		elif args.has("biome"):
			MDS25DBiomePlaces.put(world, place, null)
		if args.has("play_3d"):
			MDS25DBiomePlaces.put_play_3d(world, bool(args.play_3d))
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	var own := MDS25DBiomePlaces.own_style(world, place)
	var shown := MDS25DBiomePlaces.style_at(world, place)
	var out := {"place": place, "own": own != null, "file": _file_of(own), "play_3d": MDS25DBiomePlaces.is_play_3d(world), "biome": MDS25DBiome.name_of(shown)}
	if shown and shown.kit:
		out.merge({"density": MDS25DBiome.density(shown), "ruins": MDS25DBiome.ruins(shown), "haze": MDS25DBiome.haze(shown), "main_color": _hex(MDS25DBiome.main_color(shown)), "seed": shown.kit.seed})
	if not room.is_empty():
		var scene := world.get_scene_path(room)
		var packed := load(scene) as PackedScene if ResourceLoader.exists(scene) else null
		if packed:
			var root := packed.instantiate()
			out.checks = Array(MDS25DRoomChecks.check(root, shown, world, room))
			root.free()
		else:
			out.checks = ["This room has no scene yet."]
	return out

const PIECE_VALUES := ["move", "move_depth", "turn", "lean", "scale", "hidden", "locked", "swap"]

## Room [param id]'s 2D scene, to be freed; null, with the error set, when it has none.
func _room_root(world: MDSWorld, id: String) -> Node2D:
	var scene := world.get_scene_path(id)
	var packed := load(scene) as PackedScene if ResourceLoader.exists(scene) else null
	var root := packed.instantiate() if packed else null
	if not root is Node2D:
		if root:
			root.free()
		ctx.error = ctx.fail("no_scene", "Room %s has no 2D scene yet." % id)
		return null
	return root

func _room_pieces(args: Dictionary, _report: Callable) -> Dictionary:
	var id := str(args.room)
	var piece := str(args.get("id", ""))
	var setting := _has_any(args, PIECE_VALUES)
	var changing: bool = setting or args.get("reset", false)
	if setting and (piece.is_empty() or args.get("reset", false)):
		return ctx.fail("bad_arguments", "Give id, a piece to change, and no reset with it.")
	var world := ctx.read_world(args)
	if not world or not ctx.has_room(world, id):
		return ctx.error
	if not MDS25DView.place_style(world, id):
		return ctx.fail("no_biome", "Room %s has no biome or room style of its own, its area's or the world's, so no pieces are known." % id, "mds25d_biome gives it one.")
	var swap := str(args.get("swap", ""))
	if swap.begins_with("prop:"):
		if not MDS25DShapes.PROPS.has(swap.trim_prefix("prop:")):
			return ctx.fail("bad_arguments", "swap: prop: and one of %s, or a 3D scene's path." % ", ".join(MDS25DShapes.PROPS))
	elif not swap.is_empty():
		if not _scene_3d(swap):
			return ctx.error
		swap = MDSMcpGuard.normalize(swap)
	var root := _room_root(world, id)
	if not root:
		return ctx.error
	var out := _change_pieces(args, world, id, piece, swap, root) if changing else {}
	if out.is_empty():
		out = _list_pieces(args, MDS25DRoomFiles.book_of(ctx.read_world(args), id, root))
		out.room = id
	root.free()
	return out

## Does what [param args] ask; the error, or {}.
func _change_pieces(args: Dictionary, world: MDSWorld, id: String, piece: String, swap: String, root: Node2D) -> Dictionary:
	var had := MDS25DView.edits_in(world, id)
	var edits := had.copy() if had else MDS25DRoomEdits.new()
	var e := edits.find(piece)
	if args.get("reset", false):
		if piece.is_empty():
			edits.edits.clear()
		elif e:
			edits.edits.erase(e)
		else:
			return ctx.fail("piece_not_found", "No change to a piece %s." % piece, "mds25d_room_pieces lists them.")
	else:
		if not e:
			for p: Dictionary in MDS25DRoomFiles.book_of(world, id, root).pieces:
				if p.id == piece or (p.edit and (p.edit as MDS25DPieceEdit).id == piece):
					e = edits.edit_for(p)
		if not e:
			return ctx.fail("piece_not_found", "Room %s has no piece %s." % [id, piece], "mds25d_room_pieces lists them.")
		for k: String in ["move_depth", "turn", "lean", "scale"]:
			if args.has(k):
				e.set(k, float(args[k]))
		if args.has("move"):
			e.move = _vec2(args.move)
		if args.has("hidden"):
			e.hidden = bool(args.hidden)
		if args.has("swap"):
			e.swap = swap
		if args.has("locked"):
			if not args.locked:
				e.locked = false
				e.kept = null
				e.kept_key = ""
			elif not e.locked and not MDS25DRoomFiles.lock(world, id, root, e, edits):
				return ctx.fail("piece_not_found", "The piece isn't made any more, so it can't be locked.")
		if e.is_plain():
			edits.edits.erase(e)
	world = ctx.edit_world(args)
	if not world:
		return ctx.error
	if not ctx.touch(MDS25DRoomFiles.edits_file(world, id)):
		return ctx.error
	if MDS25DRoomFiles.give_edits(world, id, edits).is_empty():
		return ctx.fail("save_failed", "Could not save the changes.")
	return ctx.save_world(world)

static func _list_pieces(args: Dictionary, book: MDS25DPieceBook) -> Dictionary:
	var list := book.pieces
	var of := str(args.get("of", args.get("id", ""))).to_lower()
	if not of.is_empty():
		list = list.filter(func(p: Dictionary) -> bool: return str(p.id).to_lower().contains(of) or str(p.label).contains(of) or (p.edit and (p.edit as MDS25DPieceEdit).id.to_lower().contains(of)))
	if args.has("near"):
		var at := _vec2(args.near)
		list = list.duplicate()
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(a.place) < at.distance_squared_to(b.place))
	var shown := list.slice(0, int(args.get("limit", 60))).map(func(p: Dictionary) -> Dictionary:
		var e: MDS25DPieceEdit = p.edit
		var one := {"id": e.id if e else p.id, "name": p.label, "place": {"x": snappedf(p.place.x, 0.1), "y": snappedf(p.place.y, 0.1)}, "depth": snappedf(p.depth, 0.01), "size": [roundi(p.size.x), roundi(p.size.y)]}
		if e:
			one.change = _change_info(e)
		return one)
	return {"pieces": shown, "count": list.size(), "lost": book.orphans.map(func(o: Dictionary) -> Dictionary:
		var e: MDS25DPieceEdit = o.edit
		return {"id": e.id, "name": e.label, "why": o.why, "change": _change_info(e)})}

static func _change_info(e: MDS25DPieceEdit) -> Dictionary:
	return {"move": {"x": e.move.x, "y": e.move.y}, "move_depth": e.move_depth, "turn": e.turn, "lean": e.lean, "scale": e.scale, "hidden": e.hidden, "locked": e.locked, "swap": e.swap}

func _room_bake(args: Dictionary, _report: Callable) -> Dictionary:
	var id := str(args.room)
	var world := ctx.read_world(args)
	if not world or not ctx.has_room(world, id):
		return ctx.error
	var root := _room_root(world, id)
	if not root:
		return ctx.error
	var out := {}
	if args.has("bake"):
		out = _bake_room(args, id, root)
	if out.is_empty():
		out = MDS25DRoomBake.status(ctx.read_world(args), id, root)
		out.room = id
	root.free()
	return out

func _bake_room(args: Dictionary, id: String, root: Node2D) -> Dictionary:
	var world := ctx.read_world(args)
	if args.bake:
		var why := MDS25DRoomBake.refusal(world, id, root)
		if not why.is_empty():
			return ctx.fail("cant_bake", why)
	elif not MDS25DRoomBake.status(world, id, root).baked:
		return {}
	world = ctx.edit_world(args)
	if not world:
		return ctx.error
	if args.bake:
		if not ctx.touch(MDS25DRoomFiles.bake_file(world, id)):
			return ctx.error
		if MDS25DRoomFiles.bake(world, id, root).is_empty():
			return ctx.fail("save_failed", "Could not save the bake.")
	else:
		MDS25DRoomFiles.unbake(world, id)
	return ctx.save_world(world)

func _wind(args: Dictionary, _report: Callable) -> Dictionary:
	if bool(args.get("clear", false)):
		var gone := _set_place_value(args, MDS25DWind.ROOM_KEY, null)
		if not gone.is_empty():
			return gone
	elif _has_any(args, ["strength", "still", "flag", "rise_time", "delay"]):
		var v := {}
		for k in ["strength", "still", "rise_time", "delay"]:
			if args.has(k):
				v[k] = float(args[k])
		if args.has("flag"):
			v["flag"] = str(args.flag)
		var bad := _set_place_value(args, MDS25DWind.ROOM_KEY, v)
		if not bad.is_empty():
			return bad
	return _place_info(args, MDS25DWind.ROOM_KEY)

func _hushed(args: Dictionary, _report: Callable) -> Dictionary:
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var e := root.get_node_or_null(NodePath(str(args.node))) as MDSEnemy
	if not e:
		return _drop_scene(opened, ctx.fail("node_not_found", "%s isn't an enemy in %s." % [args.node, opened.path], "mds_room_items lists them."))
	var h := e.get_parent() as MDS25DHushed
	var added := h == null
	if added:
		h = MDS25DHushed.new()
		h.name = "Hushed_%s" % e.name
		h.position = e.position
		var parent := e.get_parent()
		parent.remove_child(e)
		parent.add_child(h, true)
		h.owner = root
		h.add_child(e)
		e.position = Vector2.ZERO
		_own_again(e, root)
	if not bool(args.get("keep_respawn", false)):
		e.respawn = MDSEnemy.Respawn.NEVER
	if not h.model:
		for c in e.get_children():
			if c is MDS25DModel:
				h.model = (c as MDS25DModel).model
				h.height = (c as MDS25DModel).get_height()
	var values := MDSMcpValues.new()
	values.scene_root = root
	if not values.set_all(h, args.get("set", {})):
		return _drop_scene(opened, ctx.fail("bad_value", values.error))
	var out := {"scene": opened.path, "node": str(root.get_path_to(h)), "enemy": str(root.get_path_to(e)), "added": added,
		"model": h.model.resource_path if h.model else ""}
	if not h.model:
		out.warnings = ["It has no 3D model of its own, so nothing is left when it is freed: give the enemy one (mds25d_model), or set model."]
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

func _wind_run(args: Dictionary, _report: Callable) -> Dictionary:
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var w := root.get_node_or_null(NodePath(str(args.name))) as MDS25DWindRun
	var added := w == null
	if added:
		w = MDS25DWindRun.new()
		w.name = str(args.name)
		root.add_child(w, true)
		w.owner = root
	if args.has("pos"):
		w.position = _vec2(args.pos)
	if args.has("points"):
		var p := PackedVector2Array()
		for q: Variant in args.points:
			p.append(_vec2(q))
		if p.size() < 2:
			return _drop_scene(opened, ctx.fail("bad_arguments", "The way needs two points or more."))
		w.points = p
	if args.has("starts_when"):
		w.starts_when = PackedStringArray(args.starts_when)
	if args.has("flag"):
		w.flag = str(args.flag)
	var values := MDSMcpValues.new()
	values.scene_root = root
	if not values.set_all(w, args.get("set", {})):
		return _drop_scene(opened, ctx.fail("bad_value", values.error))
	var out := {"scene": opened.path, "node": str(root.get_path_to(w)), "added": added, "length": w.get_length(), "seconds": w.get_length() / w.speed}
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

func _add_hazard(args: Dictionary, _report: Callable) -> Dictionary:
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var parent := root.get_node_or_null(NodePath(str(args.get("parent", "."))))
	if not parent:
		return _drop_scene(opened, ctx.fail("node_not_found", "The scene has no node %s." % args.get("parent"), "mds_scene_tree lists them."))
	var h := MDSHazard.new()
	h.name = str(args.get("name", "Hazard"))
	h.position = _vec2(args.pos)
	if args.has("look"):
		h.look = HAZARD_LOOKS.find(str(args.look)) as MDSHazard.Look
	if args.has("size"):
		h.size = _vec2(args.size)
	if args.has("mode"):
		h.mode = MDSHazard.Mode.DAMAGE if str(args.mode) == "damage" else MDSHazard.Mode.RESPAWN
	if args.has("control"):
		h.control = HAZARD_CONTROLS.find(str(args.control)) as MDSHazard.Switching
	if args.has("travel"):
		h.travel = _vec2(args.travel)
	if args.has("travel_style"):
		h.travel_style = MDSHazard.Travel.CRUSH if str(args.travel_style) == "crush" else MDSHazard.Travel.SMOOTH
	for k in ["on_time", "off_time", "warn_time", "time_offset", "travel_time", "travel_wait", "sound_volume_db", "sound_range"]:
		if args.has(k):
			h.set(k, float(args[k]))
	for k in ["flag_inverted", "start_on", "sound"]:
		if args.has(k):
			h.set(k, bool(args[k]))
	if args.has("damage"):
		h.damage = int(args.damage)
	if args.has("flag"):
		h.flag = str(args.flag)
	if args.has("color"):
		h.color = S.color(args.color, h.color)
	parent.add_child(h, true)
	h.owner = root
	var out := {"scene": opened.path, "node": str(root.get_path_to(h)), "look": HAZARD_LOOKS[h.look], "control": HAZARD_CONTROLS[h.control]}
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

func _room_collision(args: Dictionary, _report: Callable) -> Dictionary:
	var world := ctx.read_world(args)
	if not world or not ctx.has_room(world, str(args.room)):
		return ctx.error
	var path := str(world.get_room_value(str(args.room), MDS25DView.ROOM_SCENE_KEY, ""))
	if path.is_empty():
		return ctx.fail("no_scene_3d", "Room %s has no 3D scene of its own." % args.room, "mds25d_room_scene gives it one.")
	var scene := _scene_3d(path)
	if not scene:
		return ctx.error
	var ppm := float(world.get_setting(MDS25DView.SETTING_PPM, MDS25DSpace.DEFAULT_PPM))
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	if not opened.root is Node2D:
		return _drop_scene(opened, ctx.fail("not_2d", "%s is not a 2D room scene." % opened.path))
	var got := MDS25DMeshCollision.bake(opened.root, scene, ppm if ppm > 0.0 else MDS25DSpace.DEFAULT_PPM, float(args.get("depth", 0.0)), str(args.get("source", "auto")))
	var out := {"scene": opened.path, "scene_3d": path, "source": got.source, "solids": got.solids, "platforms": got.platforms, "open": got.open, "made": got.body != null}
	if got.body == null:
		out.warnings = ["Nothing in %s crosses the play plane at depth %s m: no collision was made." % [path.get_file(), args.get("depth", 0.0)]]
	elif got.open > 0:
		out.warnings = ["%d pieces aren't closed meshes (a single face, a floor with no thickness) and were left out." % got.open]
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

## Puts the settings [param given] has for a clip or an object ([param where]) into [param one];
## a failure, else {}.
func _clip_settings_into(one: Dictionary, given: Dictionary, where: String) -> Dictionary:
	for key: String in ["play", "loop"]:
		if given.has(key):
			one[key] = bool(given[key])
	if given.has("speed"):
		one.speed = maxf(float(given.speed), 0.0)
	if given.has("reverse"):
		if bool(given.reverse):
			one.reverse = true
		else:
			one.erase("reverse")
	if given.has("once"):
		if bool(given.once):
			one.once = true
		else:
			one.erase("once")
	if given.has("offset"):
		if is_zero_approx(float(given.offset)):
			one.erase("offset")
		else:
			one.offset = maxf(float(given.offset), 0.0)
	if given.has("flag"):
		if str(given.flag).strip_edges().is_empty():
			one.erase("flag")
		else:
			one.flag = str(given.flag).strip_edges()
	for key: String in ["steps", "start"]:
		if given.has(key):
			if int(given[key]) == 0:
				one.erase(key)
			else:
				one[key] = maxi(int(given[key]), 0)
	for key: String in ["sound", "hit_sound", "sound_at"]:
		if not given.has(key):
			continue
		var sv := str(given[key]).strip_edges()
		if sv.is_empty():
			one.erase(key)
		elif key != "sound_at" and not MDS25DSceneAnimations.sound_stream(sv):
			return ctx.fail("bad_arguments", "%s.%s \"%s\" is no sound file or built-in sound." % [where, key, sv], "A res:// path to a sound, or one of %s." % ", ".join(MDS25DSceneAnimations.BUILT_IN_SOUNDS.keys()))
		else:
			one[key] = sv
	if given.has("hit_times"):
		if not given.hit_times is Array:
			return ctx.fail("bad_arguments", "%s.hit_times is a list of seconds into the clip." % where)
		var times: Array = (given.hit_times as Array).map(func(t: Variant) -> float: return maxf(float(t), 0.0))
		if times.is_empty():
			one.erase("hit_times")
		else:
			one.hit_times = times
	if given.has("sound_volume_db"):
		one.sound_volume_db = clampf(float(given.sound_volume_db), -60.0, 12.0)
	if given.has("sound_range"):
		one.sound_range = maxf(float(given.sound_range), 1.0)
	if given.has("sound_follows_speed"):
		if bool(given.sound_follows_speed):
			one.erase("sound_follows_speed")
		else:
			one.sound_follows_speed = false
	return {}

func _room_animations(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := _has_any(args, ["play", "speed", "clips", "parts", "reset"])
	var world := ctx.edit_world(args) if changing else ctx.read_world(args)
	if not world or not ctx.has_room(world, str(args.room)):
		return ctx.error
	var id := str(args.room)
	var path := str(world.get_room_value(id, MDS25DView.ROOM_SCENE_KEY, ""))
	if path.is_empty():
		return ctx.fail("no_scene_3d", "Room %s has no 3D scene of its own." % id, "mds25d_room_scene gives it one.")
	var scene := _scene_3d(path)
	if not scene:
		return ctx.error
	var v: Variant = world.get_room_value(id, MDS25DView.ROOM_ANIM_KEY, {})
	var cfg: Dictionary = {} if bool(args.get("reset", false)) or not v is Dictionary else (v as Dictionary).duplicate(true)
	var warnings: Array = []
	var inst := scene.instantiate()
	var names := MDS25DSceneAnimations.clip_names(inst)
	if args.has("play"):
		if bool(args.play):
			cfg.erase("play")
		else:
			cfg["play"] = false
	if args.has("speed"):
		if is_equal_approx(float(args.speed), 1.0):
			cfg.erase("speed")
		else:
			cfg["speed"] = maxf(float(args.speed), 0.0)
	var parts_known := PackedStringArray()
	for e: Dictionary in MDS25DSceneAnimations._sources(inst):
		for part in MDS25DSceneAnimations.parts_in(e.animation):
			if not part in parts_known:
				parts_known.append(part)
	for group: String in ["clips", "parts"]:
		if not args.has(group):
			continue
		if not args[group] is Dictionary:
			inst.free()
			return ctx.fail("bad_arguments", "%s is {name: {play, loop, speed, reverse, offset, flag, sound...} or null}." % group)
		var known := names if group == "clips" else parts_known
		var all: Dictionary = cfg.get(group, {}) if cfg.get(group) is Dictionary else {}
		for k: Variant in args[group]:
			var key_name := str(k)
			var matched := key_name in known
			if group == "parts" and not matched:
				for part in known:
					if part.match(key_name):
						matched = true
			if not matched:
				warnings.append("%s has no %s %s (it has %s); kept for a later version of the scene." % [path.get_file(), "clip" if group == "clips" else "moving object", key_name, ", ".join(known)])
			var given: Variant = args[group][k]
			if given == null:
				all.erase(key_name)
				continue
			if not given is Dictionary:
				inst.free()
				return ctx.fail("bad_arguments", "%s.%s is {play, loop, speed, reverse, offset, flag, sound...} or null." % [group, key_name])
			var one: Dictionary = all.get(key_name, {}) if all.get(key_name) is Dictionary else {}
			var bad := _clip_settings_into(one, given, "%s.%s" % [group, key_name])
			if not bad.is_empty():
				inst.free()
				return bad
			if one.is_empty():
				all.erase(key_name)
			else:
				all[key_name] = one
		if all.is_empty():
			cfg.erase(group)
		else:
			cfg[group] = all
	var out := {"world": world.path, "room": id, "scene_3d": path, "settings": cfg, "clips": MDS25DSceneAnimations.describe(inst, cfg)}
	inst.free()
	if names.is_empty():
		warnings.append("%s has no animations (export them from Blender with the .glb's Animation option on)." % path.get_file())
	if not warnings.is_empty():
		out.warnings = warnings
	if changing:
		world.set_room_value(id, MDS25DView.ROOM_ANIM_KEY, cfg if not cfg.is_empty() else null)
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	return out

# --- Reading it all --------------------------------------------------------------------------------

func _get_all(args: Dictionary, _report: Callable) -> Dictionary:
	var out := {}
	var world := ctx.read_world(args)
	if not world and (args.has("world") or args.has("room")):
		return ctx.error
	if world:
		var settings := {"world": world.path}
		for k: String in SETTINGS:
			settings[k] = world.get_setting(SETTINGS[k], null)
		out.settings = settings
	if args.has("game") or not str(ProjectSettings.get_setting(MDSPlayHere.SETTING_PLAY_SCENE, "")).is_empty():
		var opened := _open_game(args, false)
		if opened.is_empty():
			if args.has("game"):
				return ctx.error
		else:
			var info := _view_info(opened)
			_close(opened)
			out.view = info
	if args.has("room") or args.has("scene"):
		var room := {}
		var p := ""
		if args.has("room") and not args.has("scene"):
			if not ctx.has_room(world, str(args.room)):
				return ctx.error
			room.scene_3d = str(world.get_room_value(str(args.room), MDS25DView.ROOM_SCENE_KEY, ""))
			if not room.scene_3d.is_empty() and ResourceLoader.exists(room.scene_3d):
				var packed := load(room.scene_3d) as PackedScene
				var inst := packed.instantiate() if packed else null
				if inst:
					var av: Variant = world.get_room_value(str(args.room), MDS25DView.ROOM_ANIM_KEY, {})
					room.animations = MDS25DSceneAnimations.describe(inst, av if av is Dictionary else {})
					inst.free()
			room.room_style_3d = str(world.get_room_value(str(args.room), MDS25DView.ROOM_STYLE_KEY, ""))
			room.background_3d = str(world.get_room_value(str(args.room), MDS25DView.ROOM_BACKGROUND_KEY, ""))
			p = world.get_scene_path(str(args.room))
		else:
			p = _scene_path(args)
			if p.is_empty():
				return ctx.error
		room.scene = p
		if p.is_empty():
			out.room = room
			return out
		var opened := _open_scene(p)
		if opened.is_empty():
			return ctx.error
		var root: Node = opened.root
		var all := root.find_children("*", "", true, false)
		room.models = all.filter(func(n: Node) -> bool: return n is MDS25DModel).map(func(m: MDS25DModel) -> Dictionary: return _model_info(root, m))
		room.objects = all.filter(func(n: Node) -> bool: return n is MDS25DObject).map(func(o: MDS25DObject) -> Dictionary:
			return {"object": str(root.get_path_to(o.get_parent())), "kind": o.kind, "scene": o.scene.resource_path if o.scene else "", "depth": o.depth})
		room.objects_by_themselves = all.filter(func(n: Node) -> bool:
			return not MDS25DObject.kind_of(n).is_empty() and not n.get_children().any(func(c: Node) -> bool: return c is MDS25DObject)).map(func(n: Node) -> Dictionary:
				return {"object": str(root.get_path_to(n)), "kind": MDS25DObject.kind_of(n)})
		room.hazards = all.filter(func(n: Node) -> bool: return n is MDSHazard).map(func(h: MDSHazard) -> Dictionary:
			return {"node": str(root.get_path_to(h)), "look": HAZARD_LOOKS[h.look], "control": HAZARD_CONTROLS[h.control], "size": [h.size.x, h.size.y],
				"travel": [h.travel.x, h.travel.y], "flag": h.flag, "on_time": h.on_time, "off_time": h.off_time, "sound": h.sound})
		room.props = all.filter(func(n: Node) -> bool: return n is MDS25DProp).map(func(pr: MDS25DProp) -> Dictionary:
			return {"node": str(root.get_path_to(pr)), "kind": pr.kind, "scene": pr.scene.resource_path if pr.scene else "", "depth": pr.depth, "spin": pr.spin, "animations": pr.animations, "animation_speed": pr.animation_speed, "turn": pr.turn, "lean": pr.lean, "lean_side": pr.lean_side, "copies": pr.placements().size()})
		var path := MDS25DPath.find_in(root)
		room.depth_path = Array(path.bends).map(func(b: Vector3) -> Dictionary: return {"x": b.x, "angle": b.y, "radius": b.z}) if path else []
		root.free()
		out.room = room
	if out.is_empty():
		return ctx.fail("bad_arguments", "Give world, game, room or scene.")
	return out
