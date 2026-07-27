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


## Conversion jours -> ticks. Sert à exprimer les durées de gameplay en
## unités lisibles ("un sommeil complet dure 0,35 jour").
static func days(n: float) -> int:
	return maxi(1, int(n * float(TICKS_PER_DAY)))


static func day_of(tick: int) -> int:
	@warning_ignore("integer_division")
	return tick / TICKS_PER_DAY


static func fraction_of(tick: int) -> float:
	return float(tick % TICKS_PER_DAY) / float(TICKS_PER_DAY)


static func string_of(tick: int) -> String:
	var minutes := int(fraction_of(tick) * 1440.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]
