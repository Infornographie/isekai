extends SceneTree

## Vérification des Jalons 0 et 1a, sans ouvrir de fenêtre :
##   godot --headless --path . --script tests/verify.gd
##
## Ces tests tournent sans rendu — c'est précisément ce que C1 achète.
## Code de sortie 0 = tout passe.

var _failures := 0


func _initialize() -> void:
	print("=== Vérification Jalon 0 ===")

	_test_determinisme_generation()
	_test_seeds_differents()
	_test_tick_avance()
	_test_save_load()
	_test_avance_groupee()
	_test_map_coherente()
	_test_pawns_places()
	_test_pawns_bougent()
	_test_pawns_restent_marchables()

	print("=== %s ===" % ("TOUT PASSE" if _failures == 0 else "%d ÉCHEC(S)" % _failures))
	quit(_failures)


func check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("  [ok]   ", label)
	else:
		_failures += 1
		print("  [ÉCHEC] ", label, "  ", detail)


func _make(p_seed: int = 42, w: int = 64, h: int = 48) -> Sim:
	var s := Sim.new()
	s.setup(p_seed, w, h)
	return s


# --- Tests -------------------------------------------------------------

func _test_determinisme_generation() -> void:
	var a := _make(42)
	var b := _make(42)
	check("même graine -> monde identique", a.checksum() == b.checksum())


func _test_seeds_differents() -> void:
	var a := _make(42)
	var b := _make(43)
	check("graines différentes -> mondes différents", a.checksum() != b.checksum())


func _test_tick_avance() -> void:
	var s := _make()
	var t0 := s.tick_count
	s.tick()
	check("tick() avance l'horloge", s.tick_count == t0 + 1)
	s.advance(Sim.TICKS_PER_DAY)
	check("une journée = %d ticks" % Sim.TICKS_PER_DAY, s.day() == 1,
		"jour=%d tick=%d" % [s.day(), s.tick_count])


func _test_save_load() -> void:
	var s := _make(7)
	s.advance(1234)
	var before := s.checksum()

	var path := "user://verify.save"
	var err := s.save_to_file(path)
	check("sauvegarde écrite", err == OK, "erreur %d" % err)

	# On continue de faire tourner l'original : le rechargé ne doit
	# rien lui devoir.
	s.advance(999)

	var r := Sim.load_from_file(path)
	check("sauvegarde relue", r != null)
	if r == null:
		return
	check("état restauré à l'identique", r.checksum() == before,
		"%d != %d" % [r.checksum(), before])
	check("tick restauré", r.tick_count == 1234)
	check("carte restaurée", r.map.tiles == s.map.tiles)

	# L'état du RNG doit suivre : la suite d'aléas doit repartir pareil.
	var s2 := Sim.load_from_file(path)
	check("suite d'aléas reproductible", r.rng.randi() == s2.rng.randi())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_avance_groupee() -> void:
	# Le fondement de l'accéléré ET de la sim hors-écran (3.5) :
	# N ticks d'un coup == N ticks un par un.
	var a := _make(11)
	var b := _make(11)
	a.advance(500)
	for _i in 500:
		b.tick()
	check("500 ticks groupés == 500 ticks séparés", a.checksum() == b.checksum())


func _test_map_coherente() -> void:
	var s := _make(3, 80, 60)
	check("taille de grille", s.map.tiles.size() == 80 * 60)

	var seen := {}
	for t in s.map.tiles:
		seen[t] = true
	check("les 3 types de tuiles sont présents", seen.size() == 3,
		"types trouvés : %s" % str(seen.keys()))

	check("des arbres existent", s.map.count_res(Tiles.Res.TREE) > 0)
	check("des baies existent", s.map.count_res(Tiles.Res.BERRY) > 0)

func _test_pawns_places() -> void:
	var s := _make()
	check("les pawns sont spawnés", s.pawns.size() == Sim.INITIAL_PAWNS,
		"%d pawns" % s.pawns.size())
	var ok := true
	var ids := {}
	for p in s.pawns:
		if not s.map.is_walkable(p.x, p.y):
			ok = false
		ids[p.id] = true
	check("les pawns naissent sur une tuile marchable", ok)
	check("les identifiants sont uniques", ids.size() == s.pawns.size())


func _test_pawns_bougent() -> void:
	var s := _make(5)
	var start := []
	for p in s.pawns:
		start.append(Vector2i(p.x, p.y))
	s.advance(300)
	var moved := 0
	for i in s.pawns.size():
		if Vector2i(s.pawns[i].x, s.pawns[i].y) != start[i]:
			moved += 1
	check("les pawns se déplacent réellement", moved > 0, "%d/%d ont bougé" % [moved, s.pawns.size()])


## L'invariant qui compte : quoi qu'il arrive, personne ne marche sur l'eau.
## (Le protagoniste non plus. Pas encore.)
func _test_pawns_restent_marchables() -> void:
	var s := _make(21)
	var faults := 0
	for _i in 600:
		s.tick()
		for p in s.pawns:
			if not s.map.is_walkable(p.x, p.y):
				faults += 1
	check("aucun pawn ne quitte les tuiles marchables", faults == 0, "%d fautes" % faults)
