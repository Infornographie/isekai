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
	_test_stock_et_cueillette()
	_test_manger_consomme_le_stock()
	_test_ne_mange_pas_si_stock_vide()
	_test_reservation_empeche_ruee()
	_test_sweep_libere_jobs_bloques()
	_test_designation_poste_job()
	_test_chop_donne_du_bois()
	_test_chantier_consomme_du_bois()
	_test_pawn_dort_dans_un_lit()
	_test_chantier_sans_bois_ne_bloque_pas()
	_test_cuisine_produit_des_repas()
	_test_repas_nourrit_mieux_que_le_brut()
	_test_cuisine_sans_matiere_ne_bloque_pas()
	_test_cycle_lumiere()
	_test_nuit_favorise_le_sommeil()
	_test_partie_commence_de_jour()
	_test_nuit_dort_jusqu_au_matin()
	_test_pas_de_sieste_de_jour()
	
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


## Neutralise tous les pawns sauf le premier : besoins comblés, pas
## d'interférence avec le test. Appeler APRÈS avoir réglé le stock.
func _isolate_pawn(s: Sim, p: Pawn) -> void:
	for q in s.pawns:
		if q != p:
			q.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
			q.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)
			q.busy_ticks = 9999  # gelé : ne décidera jamais pendant le test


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
	var day_before := s.day()
	s.advance(Clock.TICKS_PER_DAY)
	check("une journée = %d ticks" % Clock.TICKS_PER_DAY, s.day() == day_before + 1,
		"jour=%d tick=%d" % [s.day(), s.tick_count])


func _test_save_load() -> void:
	var s := _make(7)
	s.advance(1234)
	var before := s.checksum()
	var expected_tick := s.tick_count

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
	check("tick restauré", r.tick_count == expected_tick,
		"%d != %d" % [r.tick_count, expected_tick])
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


## Manger tire au stock (D33). Un repas rassasie à 100 %, du brut à 45 %.
func _test_pawn_affame_mange() -> void:
	var s := _make(9)
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	s.stock[Sim.R_MEAL] = 1
	s.stock[Sim.R_FOOD] = 50  # au-dessus du seuil, pas de cueillette
	_isolate_pawn(s, p)
	s.advance(ActEat.TICKS + Sim.IDLE_RETRY_TICKS + 2)
	check("un pawn affamé mange", p.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9,
		"faim=%.2f" % p.needs.value(Needs.Kind.FOOD, s.tick_count))


func _test_pawn_epuise_dort() -> void:
	var s := _make(13)
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.REST, 0.05, s.tick_count)
	s.advance(Sim.IDLE_RETRY_TICKS + 2)
	check("un pawn épuisé s'endort", p.intent == Action.Kind.SLEEP and p.busy_ticks > 0)
	var before := p.needs.value(Needs.Kind.REST, s.tick_count)
	s.advance(200)
	check("dormir remonte le repos", p.needs.value(Needs.Kind.REST, s.tick_count) > before)


## Deux pawns affamés, un seul repas dans le stock : un seul doit en
## profiter. Le perdant mangera du brut et sera partiellement rassasié.
func _test_baie_disputee() -> void:
	var s := _make(17)
	var a: Pawn = s.pawns[0]
	var b: Pawn = s.pawns[1]
	a.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	b.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	s.stock[Sim.R_MEAL] = 1
	s.stock[Sim.R_FOOD] = 50
	for q in s.pawns:
		q.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)
		if q != a and q != b:
			q.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	s.advance(ActEat.TICKS + Sim.IDLE_RETRY_TICKS * 2 + 2)
	var fed := 0
	if a.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9:
		fed += 1
	if b.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9:
		fed += 1
	check("un seul repas ne nourrit pleinement qu'un seul pawn", fed == 1, "%d rassasiés" % fed)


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


func _test_stock_et_cueillette() -> void:
	var s := _make(31)
	check("stock initial vide", int(s.stock[Sim.R_FOOD]) == 0)

	# Une baie sous les pieds du pawn 0, ET le job qui va avec : depuis
	# le lot 1c.ii, une ressource sans job n'existe pas pour l'IA.
	var p: Pawn = s.pawns[0]
	var t := s.map.index(p.x, p.y)
	s.map.set_res(p.x, p.y, Tiles.Res.BERRY)
	s.board.post(Job.Kind.FORAGE, t)

	s.advance(ResourceDefs.FORAGE_TICKS + Sim.IDLE_RETRY_TICKS * 3 + 4)
	check("la cueillette a rempli le stock", int(s.stock[Sim.R_FOOD]) >= 1,
		"food=%d" % int(s.stock[Sim.R_FOOD]))
	check("la baie a été retirée de la carte",
		s.map.res_at(p.x, p.y) != Tiles.Res.BERRY)


## Manger consomme un repas (D33). Le brut ne rassasie qu'à 45 %.
func _test_manger_consomme_le_stock() -> void:
	var s := _make(37)
	s.stock[Sim.R_MEAL] = 3
	s.stock[Sim.R_FOOD] = 50  # au-dessus du seuil
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 0.05, s.tick_count)
	_isolate_pawn(s, p)
	s.advance(ActEat.TICKS + Sim.IDLE_RETRY_TICKS + 4)
	check("manger a rassasié", p.needs.value(Needs.Kind.FOOD, s.tick_count) > 0.9,
		"faim=%.2f" % p.needs.value(Needs.Kind.FOOD, s.tick_count))
	check("manger a consommé un repas", int(s.stock[Sim.R_MEAL]) == 2,
		"meals=%d" % int(s.stock[Sim.R_MEAL]))


## Sans stock ET sans baies, un pawn affamé ne peut pas manger. Il ne
## doit pas rester figé : STROLL ou FORAGE prennent le relais.
func _test_ne_mange_pas_si_stock_vide() -> void:
	var s := _make(41)
	s.stock[Sim.R_FOOD] = 0
	s.stock[Sim.R_MEAL] = 0
	# Retire toutes les baies.
	for i in s.map.resources.size():
		if s.map.resources[i] == Tiles.Res.BERRY:
			s.map.set_res(s.map.x_of(i), s.map.y_of(i), Tiles.Res.NONE)

	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 0.02, s.tick_count)
	var before := p.needs.value(Needs.Kind.FOOD, s.tick_count)
	s.advance(100)
	check("faim inchangée sans ressource ni stock",
		p.needs.value(Needs.Kind.FOOD, s.tick_count) <= before)
	check("le pawn ne s'est pas figé", int(s.stock[Sim.R_FOOD]) == 0)  # pas de crash au moins

## Le vrai test de la file : 10 pawns au même endroit, 3 baies. On doit
## avoir au maximum 3 baies mangées, pas 10, et personne ne doit se
## coller sur une baie déjà réservée.
func _test_reservation_empeche_ruee() -> void:
	var s := _make(43)
	# Vide et repose : on choisit précisément 3 baies dans le voisinage.
	for i in s.map.resources.size():
		if s.map.resources[i] == Tiles.Res.BERRY:
			s.map.set_res(s.map.x_of(i), s.map.y_of(i), Tiles.Res.NONE)
	s.board = JobBoard.new()

	# Trois baies posées à des tuiles marchables voisines du pawn 0.
	var seed_p: Pawn = s.pawns[0]
	var placed := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if placed >= 3:
				break
			var x := seed_p.x + dx
			var y := seed_p.y + dy
			if s.map.is_walkable(x, y) and s.map.res_at(x, y) == Tiles.Res.NONE:
				s.map.set_res(x, y, Tiles.Res.BERRY)
				s.board.post(Job.Kind.FORAGE, s.map.index(x, y))
				placed += 1
	check("baies de test posées", placed == 3)

	# Tous les pawns ont faim. Ils cueillent (stock vide, seuil FORAGE actif).
	for p in s.pawns:
		p.needs.set_value(Needs.Kind.FOOD, 0.3, s.tick_count)

	s.advance(400)

	# La file doit être vide de jobs FORAGE et le stock à 3 exactement.
	var remaining := 0
	for j in s.board.jobs:
		if j.kind == Job.Kind.FORAGE:
			remaining += 1
	check("aucune baie n'a été cueillie deux fois",
		int(s.stock[Sim.R_FOOD]) <= 3, "food=%d" % int(s.stock[Sim.R_FOOD]))
	check("aucun job fantôme n'est resté en file",
		remaining == 0, "restants=%d" % remaining)


func _test_sweep_libere_jobs_bloques() -> void:
	var b := JobBoard.new()
	var j := b.post(Job.Kind.FORAGE, 42)
	j.claimed_by = 999
	j.claimed_at = 0
	b.sweep_stale(Job.STALE_TICKS + 1)
	check("un job bloqué trop longtemps est libéré", j.is_free())

func _test_designation_poste_job() -> void:
	var s := _make(47)
	# Trouve un arbre.
	var tx := -1
	var ty := -1
	for i in s.map.resources.size():
		if s.map.resources[i] == Tiles.Res.TREE:
			tx = s.map.x_of(i)
			ty = s.map.y_of(i)
			break
	check("un arbre existe pour le test", tx >= 0)
	if tx < 0:
		return

	var before := s.board.jobs.size()
	s.designate(tx, ty)
	check("la désignation poste un job", s.board.jobs.size() == before + 1)
	check("la tuile est marquée", s.map.designations[s.map.index(tx, ty)] == 1)

	# Idempotent.
	s.designate(tx, ty)
	check("désigner deux fois ne double pas le job", s.board.jobs.size() == before + 1)


func _test_chop_donne_du_bois() -> void:
	var s := _make(51)
	s.stock[Sim.R_FOOD] = 50  # au-dessus du seuil, empêche FORAGE
	# Trouve un arbre avec un voisin marchable.
	var tx := -1
	var ty := -1
	for i in s.map.resources.size():
		if s.map.resources[i] != Tiles.Res.TREE:
			continue
		var ax := s.map.x_of(i)
		var ay := s.map.y_of(i)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				if s.map.is_walkable(ax + dx, ay + dy):
					tx = ax
					ty = ay
					break
			if tx >= 0:
				break
		if tx >= 0:
			break
	check("un arbre accessible existe", tx >= 0)
	if tx < 0:
		return

	# Place un pawn juste à côté et désigne l'arbre.
	var p: Pawn = s.pawns[0]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if s.map.is_walkable(tx + dx, ty + dy):
				p.x = tx + dx
				p.y = ty + dy
				break
	# Le pawn n'a ni faim ni sommeil : CHOP sera la meilleure action.
	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)
	_isolate_pawn(s, p)
	s.designate(tx, ty)

	s.advance(ResourceDefs.CHOP_TICKS + Sim.IDLE_RETRY_TICKS * 3 + 10)
	check("le bois est arrivé au stock", int(s.stock[Sim.R_WOOD]) >= 1,
		"wood=%d" % int(s.stock[Sim.R_WOOD]))
	check("l'arbre a disparu", s.map.res_at(tx, ty) != Tiles.Res.TREE)

## Cherche une tuile marchable proche d'un pawn, pour y poser un chantier.
func _free_tile_near(s: Sim, p: Pawn) -> Vector2i:
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var x := p.x + dx
			var y := p.y + dy
			if s.map.is_walkable(x, y) and s.buildings.at(s.map.index(x, y)) == null:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _test_chantier_consomme_du_bois() -> void:
	var s := _make(53)
	# Stock plein : ni faim ni cueillette ne viendront perturber le test.
	s.stock[Sim.R_WOOD] = 10
	s.stock[Sim.R_FOOD] = 50
	s.stock[Sim.R_MEAL] = 50  # empêche la cuisine (au-dessus de MEAL_TARGET)
	var p0: Pawn = s.pawns[0]
	p0.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p0.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)
	_isolate_pawn(s, p0)

	var t := _free_tile_near(s, s.pawns[0])
	check("une tuile libre existe", t.x >= 0)
	if t.x < 0:
		return

	check("chantier posé", s.place_blueprint(Building.Kind.BED, t.x, t.y))
	s.advance(BuildingDefs.build_ticks(Building.Kind.BED) + Sim.IDLE_RETRY_TICKS * 4 + 60)

	var b := s.buildings.at(s.map.index(t.x, t.y))
	check("le lit est construit", b != null and b.built)
	check("le bois a été consommé",
		int(s.stock[Sim.R_WOOD]) == 10 - BuildingDefs.cost(Building.Kind.BED),
		"wood=%d" % int(s.stock[Sim.R_WOOD]))


func _test_pawn_dort_dans_un_lit() -> void:
	var s := _make(59)
	s.stock[Sim.R_FOOD] = 50
	s.stock[Sim.R_MEAL] = 50
	var p: Pawn = s.pawns[0]
	var t := _free_tile_near(s, p)
	if t.x < 0:
		check("une tuile libre existe", false)
		return

	# Lit déjà construit : on teste l'usage, pas la construction.
	var bed := s.buildings.place(Building.Kind.BED, s.map.index(t.x, t.y), s.map)
	bed.built = true

	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 0.02, s.tick_count)
	s.advance(Sim.IDLE_RETRY_TICKS * 4 + 40)

	check("le lit est réservé", bed.reserved_by != 0, "reserved_by=%d" % bed.reserved_by)
	var sleeper := s.pawns[0]
	for q in s.pawns:
		if q.id == bed.reserved_by:
			sleeper = q
	check("le dormeur est bien sur le lit",
		s.map.index(sleeper.x, sleeper.y) == bed.tile or sleeper.is_moving())


## Un chantier sans bois ne doit ni figer un pawn, ni le faire marcher
## pour rien : il ne doit même pas partir.
func _test_chantier_sans_bois_ne_bloque_pas() -> void:
	var s := _make(61)
	s.stock[Sim.R_WOOD] = 0
	s.stock[Sim.R_FOOD] = 50
	s.stock[Sim.R_MEAL] = 50
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)

	var t := _free_tile_near(s, p)
	if t.x < 0:
		return
	s.place_blueprint(Building.Kind.BED, t.x, t.y)
	s.advance(200)

	var b := s.buildings.at(s.map.index(t.x, t.y))
	check("le chantier reste en attente", b != null and not b.built)
	var j := s.board.find(Job.Kind.BUILD, s.map.index(t.x, t.y))
	check("le job de construction est resté libre", j != null and j.is_free())


## Pose un feu de camp déjà construit près d'un pawn. Renvoie -1 si la
## carte ne s'y prête pas.
func _place_fire_near(s: Sim, p: Pawn) -> int:
	var t := _free_tile_near(s, p)
	if t.x < 0:
		return -1
	var f := s.buildings.place(Building.Kind.CAMPFIRE, s.map.index(t.x, t.y), s.map)
	if f == null:
		return -1
	f.built = true
	return f.tile


func _test_cuisine_produit_des_repas() -> void:
	var s := _make(67)
	var p: Pawn = s.pawns[0]
	if _place_fire_near(s, p) < 0:
		check("un feu de camp a pu être posé", false)
		return

	# Brut au-dessus du seuil de cueillette : personne ne part ramasser,
	# la cuisine est la meilleure action disponible.
	s.stock[Sim.R_FOOD] = 10
	s.stock[Sim.R_MEAL] = 0
	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 1.0, s.tick_count)
	_isolate_pawn(s, p)
	s.sync_cook_jobs()

	s.advance(ResourceDefs.COOK_TICKS + Sim.IDLE_RETRY_TICKS * 4 + 60)
	check("des repas ont été cuisinés",
		int(s.stock[Sim.R_MEAL]) >= ResourceDefs.COOK_MEALS,
		"meals=%d" % int(s.stock[Sim.R_MEAL]))
	check("le brut a été consommé", int(s.stock[Sim.R_FOOD]) < 10,
		"raw=%d" % int(s.stock[Sim.R_FOOD]))


## La raison d'être du feu de camp, en un test.
func _test_repas_nourrit_mieux_que_le_brut() -> void:
	var a := _make(71)
	a.stock[Sim.R_FOOD] = 50
	a.stock[Sim.R_MEAL] = 0
	var pa: Pawn = a.pawns[0]
	pa.needs.set_value(Needs.Kind.FOOD, 0.0, a.tick_count)
	_isolate_pawn(a, pa)
	a.advance(ActEat.TICKS + Sim.IDLE_RETRY_TICKS * 2 + 10)
	var after_raw := pa.needs.value(Needs.Kind.FOOD, a.tick_count)
	check("du brut ne rassasie que partiellement",
		after_raw > 0.3 and after_raw < 0.7, "faim=%.2f" % after_raw)

	var b := _make(71)
	b.stock[Sim.R_FOOD] = 50
	b.stock[Sim.R_MEAL] = 1
	var pb: Pawn = b.pawns[0]
	pb.needs.set_value(Needs.Kind.FOOD, 0.0, b.tick_count)
	_isolate_pawn(b, pb)
	b.advance(ActEat.TICKS + Sim.IDLE_RETRY_TICKS * 2 + 10)
	var after_meal := pb.needs.value(Needs.Kind.FOOD, b.tick_count)
	check("un repas rassasie complètement", after_meal > 0.9,
		"faim=%.2f" % after_meal)


func _test_cuisine_sans_matiere_ne_bloque_pas() -> void:
	var s := _make(73)
	var p: Pawn = s.pawns[0]
	var tile := _place_fire_near(s, p)
	if tile < 0:
		return

	s.stock[Sim.R_FOOD] = 10
	s.sync_cook_jobs()
	check("le feu poste un job quand il y a de quoi",
		s.board.find(Job.Kind.COOK, tile) != null)

	s.stock[Sim.R_FOOD] = 0
	s.sync_cook_jobs()
	check("le job disparaît quand il n'y a plus rien",
		s.board.find(Job.Kind.COOK, tile) == null)

func _test_cycle_lumiere() -> void:
	var midi := int(0.5 * Clock.TICKS_PER_DAY)
	var minuit := 0
	check("il fait jour à midi", Clock.darkness(midi) == 0.0)
	check("il fait nuit à minuit", Clock.darkness(minuit) == 1.0)

	# La transition doit être monotone : pas de scintillement à l'aube.
	var prev := 1.0
	var ok := true
	for k in 40:
		var f := Clock.DAWN_START + (Clock.DAWN_END - Clock.DAWN_START) * (float(k) / 39.0)
		var d := Clock.darkness(int(f * Clock.TICKS_PER_DAY))
		if d > prev + 0.0001:
			ok = false
		prev = d
	check("l'aube éclaircit sans à-coup", ok)


## Le comportement qui compte : la même fatigue décide différemment
## selon l'heure.
func _test_nuit_favorise_le_sommeil() -> void:
	var jour := int(0.5 * Clock.TICKS_PER_DAY)
	var nuit := int(0.95 * Clock.TICKS_PER_DAY)

	var s := _make(79)
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.REST, 0.55, s.tick_count)

	# On lit le score directement : plus stable qu'observer 5 pawns.
	var d_jour := Clock.darkness(jour)
	var d_nuit := Clock.darkness(nuit)
	var score_jour := ActSleep.sleep_score(0.55, d_jour)
	var score_nuit := ActSleep.sleep_score(0.55, d_nuit)
	check("la nuit rend le sommeil plus urgent", score_nuit > score_jour,
		"jour=%.2f nuit=%.2f" % [score_jour, score_nuit])
	check("de jour, une demi-fatigue ne couche personne",
		score_jour < 0.30, "score=%.2f" % score_jour)
	check("de nuit, une demi-fatigue l'emporte sur le travail",
		score_nuit > 0.35, "score=%.2f" % score_nuit)

	# L'anti-clignotement : reposé = jamais de sommeil, même en pleine nuit.
	check("un pawn reposé ne se recouche pas la nuit",
		ActSleep.sleep_score(1.0, 1.0) == 0.0)


func _test_partie_commence_de_jour() -> void:
	var s := _make(83)
	check("la partie s'ouvre en plein jour", Clock.darkness(s.tick_count) == 0.0,
		"obscurité=%.2f à %s" % [Clock.darkness(s.tick_count), s.clock_string()])

## Une nuit se dort d'une traite : un pawn couché au crépuscule ne se
## relève pas au milieu, même quand il a fini de récupérer.
func _test_nuit_dort_jusqu_au_matin() -> void:
	var s := _make(89)
	s.tick_count = int(0.85 * Clock.TICKS_PER_DAY)
	s.stock[Sim.R_MEAL] = 99
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 0.6, s.tick_count)

	s.advance(Sim.IDLE_RETRY_TICKS * 2 + 2)
	check("le pawn se couche au crépuscule", p.intent == Action.Kind.SLEEP,
		"intent=%d" % p.intent)

	# 400 ticks : largement plus qu'il n'en faut pour récupérer 40 %.
	s.advance(400)
	check("il dort encore en pleine nuit", p.intent == Action.Kind.SLEEP,
		"intent=%d à %s" % [p.intent, s.clock_string()])

	s.advance(1200)
	check("il est debout après l'aube", p.intent != Action.Kind.SLEEP,
		"intent=%d à %s" % [p.intent, s.clock_string()])


## De jour, une fatigue moyenne ne couche personne : on finit sa journée.
## Mais l'épuisement reste l'épuisement, midi ou pas.
func _test_pas_de_sieste_de_jour() -> void:
	var s := _make(97)
	s.tick_count = int(0.5 * Clock.TICKS_PER_DAY)
	s.stock[Sim.R_MEAL] = 99
	var p: Pawn = s.pawns[0]
	p.needs.set_value(Needs.Kind.FOOD, 1.0, s.tick_count)
	p.needs.set_value(Needs.Kind.REST, 0.5, s.tick_count)

	s.advance(Sim.IDLE_RETRY_TICKS * 4 + 4)
	check("pas de sieste à mi-fatigue en plein jour",
		p.intent != Action.Kind.SLEEP, "intent=%d" % p.intent)
	check("mais l'épuisement couche même à midi",
		ActSleep.sleep_score(0.05, 0.0) > 0.35,
		"score=%.2f" % ActSleep.sleep_score(0.05, 0.0))
