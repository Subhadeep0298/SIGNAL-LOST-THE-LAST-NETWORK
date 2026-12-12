## A contract template for the engineering contract board. Each template has
## one to three difficulty levels; the board picks a level the player is
## ready for and only offers contracts whose objectives can actually be met.
class_name ContractData
extends Resource

@export var id := ""
@export var title := ""
## Character id of whoever asks (trust and trade credit go to them).
@export var client := ""
## repair, power, radio, build, salvage or manufacturing (board grouping).
@export var kind := "repair"
@export_multiline var description := ""
## Each level: {"objectives": [...], "rewards": {...}, "challenge": {...},
## "note": String}. Objective types:
##   lab {project}, deliver {item, n}, build {blueprint, n}, visit {district},
##   research {tech}, link {location}, equip {equipment}
## Rewards: {"items": {id: n}, "xp": {skill: n}, "trust": n, "credit": n}
## Challenges: deadline {days}, first_try, no_burn, probes {max}, clean_fix,
## each with "bonus" rewards.
@export var levels: Array = []
## Cond dictionary: when the board may offer it.
@export var offer_if: Dictionary = {}
## Needs the Production contracts equipment.
@export var manufacturing := false
