extends Node2D

## Point d'entrée. C'est le SEUL endroit qui connaît à la fois le temps réel
## (delta) et la simulation. La sim, elle, ne compte qu'en ticks.

const SPEEDS := [0.0, 1.0, 3.0, 10.0]
const SPEED_LABELS := ["PAUSE", "x1", "x3", "x10"]

## Plafond de rattrapage : si une frame a duré très longtemps (fenêtre
## déplacée, breakpoint...), on jette le retard au lieu de simuler
## 4000 ticks d'un coup et de figer le jeu. Sans ça, une frame lente en
## provoque une plus lente encore.
const MAX_TICKS_PER_FRAME := 300

const SAVE_PATH := "user://slot0.save"
const MAP_W := 96
const MAP_H := 64

var sim: Sim
var renderer: SimRenderer
var hud: Label

var speed_index := 1
var _last_running_speed := 1
var _accumulator := 0.0
var _status := ""

enum Brush { HARVEST = 0, BED = 1, CAMPFIRE = 2 }
const BRUSH_LABELS := ["harvest", "bed", "campfire"]

var _brush := Brush.HARVEST
var _dragging := false
var _drag_designate := true  # true = on peint, false = on efface


func _tile_at_mouse() -> Vector2i:
	var local := renderer.get_local_mouse_position()
	var tx := int(local.x) / SimRenderer.TILE_PX
	var ty := int(local.y) / SimRenderer.TILE_PX
	return Vector2i(tx, ty)

func _ready() -> void:
	renderer = SimRenderer.new()
	add_child(renderer)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_font_size_override("font_size", 14)
	layer.add_child(hud)

	_new_sim(randi())


func _new_sim(p_seed: int) -> void:
	sim = Sim.new()
	sim.setup(p_seed, MAP_W, MAP_H)
	_attach(sim)
	_status = "New map (seed %d)" % p_seed


func _attach(s: Sim) -> void:
	sim = s
	renderer.sim = s
	renderer.queue_redraw()
	_accumulator = 0.0
	_center_camera()
	renderer.designations = s.map.designations


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_designate = true
				_apply_brush()
			else:
				_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_drag_designate = false
				_apply_brush()
			else:
				_dragging = false
		return

	var mm := event as InputEventMouseMotion
	if mm != null and _dragging:
		_apply_brush()


func _apply_brush() -> void:
	var t := _tile_at_mouse()
	if not sim.map.in_bounds(t.x, t.y):
		return
	match _brush:
		Brush.HARVEST:
			if _drag_designate:
				sim.designate(t.x, t.y)
			else:
				sim.undesignate(t.x, t.y)
		Brush.BED:
			if _drag_designate:
				sim.place_blueprint(Building.Kind.BED, t.x, t.y)
			else:
				sim.remove_blueprint(t.x, t.y)
		Brush.CAMPFIRE:
			if _drag_designate:
				sim.place_blueprint(Building.Kind.CAMPFIRE, t.x, t.y)
			else:
				sim.remove_blueprint(t.x, t.y)
	renderer.queue_redraw()


func _center_camera() -> void:
	var cam := get_node_or_null("Cam") as Camera2D
	if cam == null:
		cam = Camera2D.new()
		cam.name = "Cam"
		add_child(cam)
	cam.position = renderer.world_size() * 0.5
	cam.make_current()


# --- Boucle ------------------------------------------------------------

func _process(delta: float) -> void:
	var speed: float = SPEEDS[speed_index]
	if speed > 0.0:
		var step := 1.0 / float(Clock.TICKS_PER_SECOND)
		_accumulator += delta * speed

		var n := 0
		while _accumulator >= step and n < MAX_TICKS_PER_FRAME:
			sim.tick()
			_accumulator -= step
			n += 1

		if n >= MAX_TICKS_PER_FRAME:
			_accumulator = 0.0  # retard abandonné

		renderer.queue_redraw()

	_update_hud()


func _update_hud() -> void:
	var min_food := 1.0
	var min_rest := 1.0
	var eating := 0
	var asleep := 0
	var foraging := 0
	for p in sim.pawns:
		min_food = minf(min_food, p.needs.value(Needs.Kind.FOOD, sim.tick_count))
		min_rest = minf(min_rest, p.needs.value(Needs.Kind.REST, sim.tick_count))
		match p.intent:
			Action.Kind.EAT:
				if p.busy_ticks > 0:
					eating += 1
			Action.Kind.SLEEP:
				asleep += 1
			Action.Kind.FORAGE:
				foraging += 1

	hud.text = "\n".join([
		"Tick %d   Day %d   %s   %s   %d FPS" % [
			sim.tick_count, sim.day(), sim.clock_string(),
			SPEED_LABELS[speed_index], Engine.get_frames_per_second()
		],
		"seed %d   %dx%d   %d pawns" % [
			sim.world_seed, sim.map.width, sim.map.height, sim.pawns.size()
		],
		"stock: %d raw   %d meals   %d wood" % [
			int(sim.stock.get(Sim.R_FOOD, 0)),
			int(sim.stock.get(Sim.R_MEAL, 0)),
			int(sim.stock.get(Sim.R_WOOD, 0)),
		],
		"jobs: %d free / %d taken   %d beds   %d fires" % [
			_free_jobs(), sim.board.jobs.size() - _free_jobs(),
			sim.buildings.count_built(Building.Kind.BED),
			sim.buildings.count_built(Building.Kind.CAMPFIRE),
		],
		"lowest food %d%%   lowest rest %d%%   %d eating   %d foraging   %d asleep" % [
			int(min_food * 100.0), int(min_rest * 100.0), eating, foraging, asleep
		],
		"",
		"[Space] pause   [1/2/3] speed   [S] save   [L] load",
		"[N] new map   [T] save/load self-test",
		"[LMB] apply   [RMB] cancel   [B] brush: %s" % BRUSH_LABELS[_brush],
		_status,
	])


# --- Entrées -----------------------------------------------------------

## Raccourcis : on évite F5-F12, réservées par l'éditeur Godot
## (F5 lancer, F6 scène courante, F8 arrêter, F9 suspendre/point d'arrêt).
## En vue de jeu embarquée, l'éditeur les intercepte avant le jeu.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			_toggle_pause()
		KEY_1:
			_set_speed(1)
		KEY_2:
			_set_speed(2)
		KEY_3:
			_set_speed(3)
		KEY_S:
			_save()
		KEY_L:
			_load()
		KEY_N:
			_new_sim(randi())
		KEY_T:
			_self_test()
		KEY_B:
			_brush = (_brush + 1) % BRUSH_LABELS.size()

func _set_speed(i: int) -> void:
	speed_index = i
	_last_running_speed = i


func _toggle_pause() -> void:
	if speed_index == 0:
		speed_index = _last_running_speed
	else:
		_last_running_speed = speed_index
		speed_index = 0


# --- Sauvegarde --------------------------------------------------------

func _save() -> void:
	var err := sim.save_to_file(SAVE_PATH)
	if err == OK:
		_status = "Saved at tick %d." % sim.tick_count
	else:
		_status = "Save failed (error %d)." % err


func _load() -> void:
	var s := Sim.load_from_file(SAVE_PATH)
	if s == null:
		_status = "No save file found."
		return
	_attach(s)
	_status = "Loaded at tick %d." % sim.tick_count


## Le critère de succès du Jalon 0, vérifiable en jeu :
## sauvegarder, avancer, recharger, et retrouver un état bit à bit identique.
func _self_test() -> void:
	var before := sim.checksum()
	var tmp := "user://selftest.save"
	sim.save_to_file(tmp)
	sim.advance(500)
	var reloaded := Sim.load_from_file(tmp)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	if reloaded != null and reloaded.checksum() == before:
		_attach(reloaded)
		_status = "Self-test OK: state restored exactly (checksum %d)." % before
	else:
		_status = "SELF-TEST FAILED: reloaded state differs."

func _free_jobs() -> int:
	var n := 0
	for j in sim.board.jobs:
		if j.is_free():
			n += 1
	return n
