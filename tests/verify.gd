extends SceneTree

## Vérification des Jalons 0, 1a et 1b, sans ouvrir de fenêtre :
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
	_test_besoins_decroissent()
	_test_besoins_paresseux()
	_test_pawn_affame_mange()
	_test_pawn_epuise_dort()
	_test_baie_disputee()
	_test_pawn_sans_nourriture_ne_gele_pas()
	_test_baies_repoussent()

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
	s.advance(Clock.TICKS_PER_DAY)
	check("une journée = %d ticks" % Clock.TICKS_PER_DAY, s.day() == 1,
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

func _test_besoins_decroissent() -> void:
	var n := Needs.new()
	n.reset(0)
	check("un besoin neuf est comblé", is_equal_approx(n.value(Needs.Kind.FOOD, 0), 1.0))
	check("un besoin décroît", n.value(Needs.Kind.FOOD, Clock.TICKS_PER_DAY / 2) < 0.6)
	check("un besoin ne passe jamais sous zéro",
		n.value(Needs.Kind.FOOD, Clock.TICKS_PER_DAY * 10) == 0.0)


## Le cœur de C2 : la valeur ne dépend que du tick de lecture, jamais du
## nombre de fois qu'on l'a lue en chemin.
func _test_besoins_paresseux() -> void:
	var a := Needs.new()
	var b := Needs.new()
	a.reset(0)
	b.reset(0)
	for t in 500:
		b.value(Needs.Kind.REST, t)
	check("lire un besoin ne le modifie pas",
		a.value(Needs.Kind.REST, 500) == b.value(Needs.Kind.REST, 500))


func _test_pawn_affame_mange() -> void:
	var s := _make(9)
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	# Une baie sous ses pieds : on teste la décision, pas le pathfinding.
	s.map.set_res(p.x, p.y, Tiles.Res.BERRY)
	s.advance(Action.EAT_TICKS + Sim.IDLE_RETRY_TICKS + 2)
	check("un pawn affamé mange", p.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9,
		"faim=%.2f" % p.needs.value(Needs.Kind.FOOD, s.tick_count))
	check("la baie mangée disparaît de la carte",
		s.map.res_at(p.x, p.y) != Tiles.Res.BERRY)


func _test_pawn_epuise_dort() -> void:
	var s := _make(13)
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.REST, 0.05, s.tick_count)
	s.advance(Sim.IDLE_RETRY_TICKS + 2)
	check("un pawn épuisé s'endort", p.intent == Action.Kind.SLEEP and p.busy_ticks > 0)
	var before := p.needs.value(Needs.Kind.REST, s.tick_count)
	s.advance(200)
	check("dormir remonte le repos", p.needs.value(Needs.Kind.REST, s.tick_count) > before)


## Deux pawns, une seule baie : le perdant doit renoncer proprement, pas
## manger du vide. C'est ce cas qui justifiera la réservation au lot 1c.
func _test_baie_disputee() -> void:
	var s := _make(17)
	var a: Pawn = s.pawns[0]
	var b: Pawn = s.pawns[1]
	b.x = a.x
	b.y = a.y
	s.map.set_res(a.x, a.y, Tiles.Res.BERRY)
	a.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	b.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	s.advance(Action.EAT_TICKS + Sim.IDLE_RETRY_TICKS * 2 + 2)
	var fed := 0
	if a.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9:
		fed += 1
	if b.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9:
		fed += 1
	check("une baie ne nourrit qu'un seul pawn", fed == 1, "%d rassasiés" % fed)


## Régression du lot 1b : une action impossible ne doit jamais figer un
## pawn. Fenêtre volontairement plus courte que REGROW_INTERVAL, pour que
## la repousse ne vienne pas sauver le test à la place du repli.
func _test_pawn_sans_nourriture_ne_gele_pas() -> void:
	var s := _make(23)
	for i in s.map.resources.size():
		if s.map.resources[i] == Tiles.Res.BERRY:
			s.map.set_res(s.map.x_of(i), s.map.y_of(i), Tiles.Res.NONE)

	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 0.0, s.tick_count)
	var start := Vector2i(p.x, p.y)
	s.advance(150)
	check("un pawn affamé sans nourriture se rabat sur autre chose",
		Vector2i(p.x, p.y) != start)


func _test_baies_repoussent() -> void:
	var s := _make(29)
	for i in s.map.resources.size():
		if s.map.resources[i] == Tiles.Res.BERRY:
			s.map.set_res(s.map.x_of(i), s.map.y_of(i), Tiles.Res.NONE)
	check("carte vidée", s.map.count_res(Tiles.Res.BERRY) == 0)

	s.advance(Sim.REGROW_INTERVAL * 12)
	check("les baies repoussent", s.map.count_res(Tiles.Res.BERRY) > 0,
		"%d baies" % s.map.count_res(Tiles.Res.BERRY))

	s.advance(Sim.REGROW_INTERVAL * 400)
	@warning_ignore("integer_division")
	var cap := s.map.tiles.size() / Sim.BERRY_PER_TILES
	check("la repousse est plafonnée", s.map.count_res(Tiles.Res.BERRY) <= cap,
		"%d baies pour un plafond de %d" % [s.map.count_res(Tiles.Res.BERRY), cap])
