class_name Clock
extends RefCounted

## Les constantes de temps et tout ce qui s'en déduit. Aucun état : on
## passe un numéro de tick, on reçoit une lecture.
##
## Ça vit à part parce que Sim n'est plus le seul à en avoir besoin —
## les besoins, puis les jobs, puis la sim abstraite du 3.5. Une constante
## partagée n'appartient à personne.

const TICKS_PER_SECOND := 10

## Une journée de jeu = 4 minutes réelles à vitesse x1.
const TICKS_PER_DAY := TICKS_PER_SECOND * 60 * 4

## Bornes du cycle, en fraction de journée (0.0 = minuit).
## L'aube s'étale de 05:17 à 07:12, le crépuscule de 18:58 à 21:07.
## Des transitions larges : une bascule nette ferait clignoter la carte.
const DAWN_START := 0.22
const DAWN_END := 0.30
const DUSK_START := 0.79
const DUSK_END := 0.88
## Au-delà de ce voile, les pawns considèrent que la nuit est tombée et
## se couchent pour de bon.
const NIGHT_THRESHOLD := 0.5

## Conversion jours -> ticks. Sert à exprimer les durées de gameplay en
## unités lisibles ("un sommeil complet dure 0,35 jour").
static func days(n: float) -> int:
	return maxi(1, int(n * float(TICKS_PER_DAY)))


static func day_of(tick: int) -> int:
	@warning_ignore("integer_division")
	return tick / TICKS_PER_DAY


static func fraction_of(tick: int) -> float:
	return float(tick % TICKS_PER_DAY) / float(TICKS_PER_DAY)

## 0 = plein jour, 1 = nuit noire. Lue par le rendu ET par l'IA — c'est
## la même information, elle n'a donc qu'un seul propriétaire.
## `smoothstep` adoucit les extrémités : le soleil ne se lève pas en
## ligne droite.
static func darkness(tick: int) -> float:
	var f := fraction_of(tick)
	if f < DAWN_END:
		return 1.0 - smoothstep(DAWN_START, DAWN_END, f)
	if f < DUSK_START:
		return 0.0
	return smoothstep(DUSK_START, DUSK_END, f)

static func is_night(tick: int) -> bool:
	return darkness(tick) > NIGHT_THRESHOLD


## Ticks restants jusqu'à la fin de l'aube. Toujours strictement positif :
## appelé de nuit, il ne peut pas renvoyer 0.
static func ticks_until_morning(tick: int) -> int:
	var delta := DAWN_END - fraction_of(tick)
	if delta <= 0.0:
		delta += 1.0
	return int(delta * TICKS_PER_DAY)

static func string_of(tick: int) -> String:
	var minutes := int(fraction_of(tick) * 1440.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]
