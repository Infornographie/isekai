class_name Needs
extends RefCounted

## Les besoins d'un pawn. 1 = comblé, 0 = critique.
##
## CALCUL PARESSEUX (C2). Rien ne décroît à chaque tick. On stocke, par
## besoin : une valeur, le tick auquel elle était vraie, et la pente en
## cours. La valeur courante se déduit à la lecture.
##
## Coût par tick : zéro. À 100 pawns, ça fait 0 opération au lieu de 200.
##
## La pente est une variable, pas une constante — c'est elle qui modélise
## manger et dormir. Un pawn endormi, c'est un pawn dont le besoin de
## repos a une pente positive. Rien d'autre à écrire.

enum Kind {
	FOOD = 0,
	REST = 1,
}

const COUNT := 2

## Durée, en jours de jeu, pour tomber de 1 à 0 sans rien faire.
const DEPLETION_DAYS := [1.0, 1.6]

var values := PackedFloat32Array()
var since := PackedInt32Array()
var rates := PackedFloat32Array()


func _init() -> void:
	values.resize(COUNT)
	since.resize(COUNT)
	rates.resize(COUNT)
	reset(0)


## Pente naturelle d'un besoin qu'on laisse filer.
static func default_rate(kind: int) -> float:
	return -1.0 / float(Clock.days(DEPLETION_DAYS[kind]))


func value(kind: int, tick: int) -> float:
	return clampf(values[kind] + rates[kind] * float(tick - since[kind]), 0.0, 1.0)


## Fixe une valeur et repose la pente naturelle.
func set_value(kind: int, v: float, tick: int) -> void:
	values[kind] = clampf(v, 0.0, 1.0)
	since[kind] = tick
	rates[kind] = default_rate(kind)


## Change la pente sans perdre la valeur courante : on la fige d'abord.
func set_rate(kind: int, r: float, tick: int) -> void:
	values[kind] = value(kind, tick)
	since[kind] = tick
	rates[kind] = r


## Filet de sécurité : remet toutes les pentes au naturel en conservant
## les valeurs. Appelé avant chaque décision, pour qu'une pente positive
## ne puisse jamais survivre à l'action qui l'avait posée.
func normalize(tick: int) -> void:
	for k in COUNT:
		set_value(k, value(k, tick), tick)


func reset(tick: int) -> void:
	for k in COUNT:
		set_value(k, 1.0, tick)


func to_dict() -> Dictionary:
	return {"v": values, "s": since, "r": rates}


static func from_dict(d: Dictionary) -> Needs:
	var n := Needs.new()
	n.values = d["v"]
	n.since = d["s"]
	n.rates = d["r"]
	return n
