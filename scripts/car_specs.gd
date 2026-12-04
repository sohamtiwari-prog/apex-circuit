class_name CarSpecs
extends RefCounted
## Every car in the game is a spec: physics, gearing, sound, cameras and
## body design. Units are SI (kg, W, N, m). Car forward is +Z.
## Names are fictional; designs are modelled on real car types.
##
## The ladder, bottom to top: a kart, three junior single-seaters (the F4,
## F3 and F2 classes) and the Grand Prix car, each with ten teams'
## liveries. The career climbs it (scripts/career.gd). The safety car
## (scripts/safety_car.gd) is the one other car, a road car.

const CATALOG := ["kart", "f4", "f3", "f2", "gp26", "gt3", "rally", "hornet", "stallion", "vanta"]
## The road cars (the supercar, the muscle car and the hot hatch): raced
## in quick races, time trials and the Road Car Cup.
const ROAD := ["hornet", "stallion", "vanta"]
## The powerboats (their own section of the game, racing on the water).
const BOATS := ["h1"]
const SAFETY_CAR := "vanta_gt"

## Grand Prix teams (fictional) and their liveries: base, accent, stripe, helmet.
const TEAMS := [
	{"id": "apex", "name": "Apex Racing", "base": Color(1.0, 0.45, 0.05), "accent": Color(0.08, 0.1, 0.14), "stripe": Color(0.15, 0.6, 1.0), "helmet": Color(1.0, 0.85, 0.1)},
	{"id": "rosso", "name": "Rosso Corsa GP", "base": Color(0.86, 0.05, 0.05), "accent": Color(0.95, 0.95, 0.95), "stripe": Color(1.0, 0.85, 0.0), "helmet": Color(0.95, 0.1, 0.1)},
	{"id": "argento", "name": "Argento Motorsport", "base": Color(0.75, 0.77, 0.8), "accent": Color(0.05, 0.06, 0.07), "stripe": Color(0.0, 0.8, 0.7), "helmet": Color(0.92, 0.92, 0.95)},
	{"id": "navy", "name": "Navy Storm Racing", "base": Color(0.07, 0.1, 0.3), "accent": Color(0.9, 0.12, 0.15), "stripe": Color(1.0, 0.8, 0.0), "helmet": Color(0.1, 0.25, 0.8)},
	{"id": "emerald", "name": "Emerald Racing", "base": Color(0.0, 0.33, 0.25), "accent": Color(0.75, 1.0, 0.2), "stripe": Color(0.9, 0.9, 0.9), "helmet": Color(0.1, 0.5, 0.3)},
	{"id": "bleu", "name": "Bleu Alpin", "base": Color(0.05, 0.3, 0.75), "accent": Color(1.0, 0.4, 0.75), "stripe": Color(0.95, 0.95, 0.95), "helmet": Color(0.2, 0.45, 0.95)},
	{"id": "eagle", "name": "Steel Eagle Racing", "base": Color(0.93, 0.93, 0.94), "accent": Color(0.08, 0.08, 0.09), "stripe": Color(0.85, 0.05, 0.1), "helmet": Color(0.15, 0.15, 0.17)},
	{"id": "atlas", "name": "Atlas Racing", "base": Color(0.05, 0.2, 0.55), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.2, 0.7, 1.0), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "nero", "name": "Nero Verde", "base": Color(0.06, 0.06, 0.07), "accent": Color(0.25, 0.95, 0.25), "stripe": Color(0.9, 0.9, 0.9), "helmet": Color(0.3, 0.95, 0.35)},
	{"id": "azur", "name": "Azur Racing", "base": Color(0.92, 0.94, 0.98), "accent": Color(0.1, 0.25, 0.75), "stripe": Color(0.9, 0.1, 0.25), "helmet": Color(0.15, 0.3, 0.85)},
]

static func team(index: int, car_id := "gp26") -> Dictionary:
	var list := teams_for(car_id)
	return list[posmod(index, list.size())]


## Every class in the catalog races as teams (the safety car doesn't).
static func has_teams(car_id: String) -> bool:
	return CATALOG.has(car_id) or BOATS.has(car_id)


static func is_boat(car_id: String) -> bool:
	return BOATS.has(car_id)


## A car (or boat) this version has.
static func is_known(car_id: String) -> bool:
	return CATALOG.has(car_id) or BOATS.has(car_id)


## Everything you can drive: the car classes, then the boats.
static func everything() -> Array:
	return Array(CATALOG) + Array(BOATS)


## Whether a car has a drag-reduction flap (F4 and karts don't).
static func has_drs(spec: Dictionary) -> bool:
	return String(spec.get("body", "")) == "gp" and bool(spec.get("drs", true))


## Each class's ten teams (the Grand Prix teams for the GP car).
static func teams_for(car_id: String) -> Array:
	match car_id:
		"f2":
			return F2_TEAMS
		"f3":
			return F3_TEAMS
		"f4":
			return F4_TEAMS
		"kart":
			return KART_TEAMS
		"h1":
			return BOAT_TEAMS
		"gt3":
			return GT_TEAMS
		"rally":
			return RALLY_TEAMS
		"hornet", "stallion", "vanta":
			return ROAD_TEAMS
	return TEAMS


const F2_TEAMS := [
	{"id": "vortex", "name": "Vortex Racing", "base": Color(0.1, 0.25, 0.75), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(1.0, 0.82, 0.0), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "carmine", "name": "Carmine Corse", "base": Color(0.75, 0.05, 0.12), "accent": Color(0.08, 0.08, 0.1), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.95, 0.1, 0.12)},
	{"id": "northline", "name": "Northline Motorsport", "base": Color(0.92, 0.93, 0.95), "accent": Color(0.05, 0.12, 0.3), "stripe": Color(0.0, 0.65, 0.9), "helmet": Color(0.05, 0.12, 0.3)},
	{"id": "halvard", "name": "Halvard GP", "base": Color(0.05, 0.05, 0.06), "accent": Color(0.85, 0.65, 0.2), "stripe": Color(0.85, 0.65, 0.2), "helmet": Color(0.85, 0.65, 0.2)},
	{"id": "sable", "name": "Sable Racing", "base": Color(0.0, 0.5, 0.38), "accent": Color(0.05, 0.06, 0.07), "stripe": Color(0.75, 0.95, 0.2), "helmet": Color(0.0, 0.5, 0.38)},
	{"id": "kingfisher", "name": "Kingfisher Racing", "base": Color(0.0, 0.6, 0.85), "accent": Color(1.0, 0.45, 0.05), "stripe": Color(1.0, 0.45, 0.05), "helmet": Color(1.0, 0.45, 0.05)},
	{"id": "orion", "name": "Orion Motorsport", "base": Color(0.38, 0.12, 0.6), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(1.0, 0.3, 0.7), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "verdant", "name": "Verdant GP", "base": Color(0.55, 0.8, 0.1), "accent": Color(0.06, 0.07, 0.08), "stripe": Color(0.06, 0.07, 0.08), "helmet": Color(0.55, 0.8, 0.1)},
	{"id": "stellar", "name": "Stellar Team", "base": Color(1.0, 0.75, 0.0), "accent": Color(0.05, 0.1, 0.35), "stripe": Color(0.05, 0.1, 0.35), "helmet": Color(1.0, 0.75, 0.0)},
	{"id": "brightwater", "name": "Brightwater Racing", "base": Color(0.6, 0.62, 0.66), "accent": Color(0.9, 0.1, 0.1), "stripe": Color(0.9, 0.1, 0.1), "helmet": Color(0.92, 0.92, 0.95)},
]
const F3_TEAMS := [
	{"id": "copperline", "name": "Copperline", "base": Color(0.72, 0.38, 0.18), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.72, 0.38, 0.18)},
	{"id": "falcon", "name": "Falcon Junior", "base": Color(0.06, 0.15, 0.4), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.2, 0.2), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "aurora", "name": "Aurora Racing", "base": Color(0.95, 0.4, 0.6), "accent": Color(0.08, 0.08, 0.1), "stripe": Color(0.25, 0.85, 0.95), "helmet": Color(0.95, 0.4, 0.6)},
	{"id": "meridian", "name": "Meridian Motorsport", "base": Color(0.95, 0.95, 0.97), "accent": Color(0.0, 0.45, 0.3), "stripe": Color(0.0, 0.45, 0.3), "helmet": Color(0.0, 0.45, 0.3)},
	{"id": "granite", "name": "Granite GP", "base": Color(0.35, 0.37, 0.4), "accent": Color(1.0, 0.82, 0.0), "stripe": Color(1.0, 0.82, 0.0), "helmet": Color(0.35, 0.37, 0.4)},
	{"id": "cobalt", "name": "Cobalt Racing", "base": Color(0.0, 0.32, 0.85), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.0, 0.32, 0.85)},
	{"id": "redline", "name": "Redline Academy", "base": Color(0.9, 0.08, 0.08), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "tidewater", "name": "Tidewater", "base": Color(0.0, 0.55, 0.55), "accent": Color(0.95, 0.85, 0.6), "stripe": Color(0.95, 0.85, 0.6), "helmet": Color(0.0, 0.55, 0.55)},
	{"id": "lumen", "name": "Lumen Racing", "base": Color(1.0, 0.92, 0.2), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(1.0, 0.92, 0.2)},
	{"id": "summit", "name": "Summit Motorsport", "base": Color(0.3, 0.15, 0.08), "accent": Color(1.0, 0.55, 0.1), "stripe": Color(1.0, 0.55, 0.1), "helmet": Color(1.0, 0.55, 0.1)},
]
const F4_TEAMS := [
	{"id": "spark", "name": "Spark Motorsport", "base": Color(1.0, 0.5, 0.0), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(1.0, 0.5, 0.0)},
	{"id": "arrowjr", "name": "Junior Arrow", "base": Color(0.95, 0.95, 0.97), "accent": Color(0.85, 0.05, 0.1), "stripe": Color(0.85, 0.05, 0.1), "helmet": Color(0.85, 0.05, 0.1)},
	{"id": "firefly", "name": "Firefly Racing", "base": Color(0.8, 0.95, 0.15), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.8, 0.95, 0.15)},
	{"id": "bluebird", "name": "Bluebird Racing", "base": Color(0.25, 0.6, 1.0), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.05, 0.15, 0.45), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "kite", "name": "Kite Racing", "base": Color(0.55, 0.2, 0.75), "accent": Color(1.0, 0.82, 0.0), "stripe": Color(1.0, 0.82, 0.0), "helmet": Color(1.0, 0.82, 0.0)},
	{"id": "rookie", "name": "Rookie Works", "base": Color(0.06, 0.06, 0.07), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.0, 0.85, 0.45), "helmet": Color(0.0, 0.85, 0.45)},
	{"id": "ember", "name": "Ember GP", "base": Color(0.8, 0.15, 0.05), "accent": Color(1.0, 0.7, 0.1), "stripe": Color(1.0, 0.7, 0.1), "helmet": Color(1.0, 0.7, 0.1)},
	{"id": "lantern", "name": "Lantern Racing", "base": Color(0.95, 0.8, 0.45), "accent": Color(0.3, 0.12, 0.05), "stripe": Color(0.3, 0.12, 0.05), "helmet": Color(0.95, 0.8, 0.45)},
	{"id": "pinewood", "name": "Pinewood Racing", "base": Color(0.05, 0.35, 0.18), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.05, 0.35, 0.18)},
	{"id": "quicksilver", "name": "Quicksilver Junior", "base": Color(0.78, 0.8, 0.84), "accent": Color(0.1, 0.25, 0.8), "stripe": Color(0.1, 0.25, 0.8), "helmet": Color(0.1, 0.25, 0.8)},
]
## Powerboat teams.
const BOAT_TEAMS := [
	{"id": "tidal", "name": "Tidal Force Racing", "base": Color(0.05, 0.25, 0.7), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(1.0, 0.8, 0.0), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "riptide", "name": "Riptide Powerboats", "base": Color(0.9, 0.08, 0.1), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.9, 0.08, 0.1)},
	{"id": "coral", "name": "Coral Bay Team", "base": Color(1.0, 0.45, 0.35), "accent": Color(0.05, 0.2, 0.35), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(1.0, 0.45, 0.35)},
	{"id": "abyss", "name": "Abyss Racing", "base": Color(0.05, 0.05, 0.06), "accent": Color(0.0, 0.85, 0.75), "stripe": Color(0.0, 0.85, 0.75), "helmet": Color(0.0, 0.85, 0.75)},
	{"id": "sunwake", "name": "Sunwake", "base": Color(1.0, 0.78, 0.0), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(1.0, 0.78, 0.0)},
	{"id": "lagoon", "name": "Lagoon Motorsport", "base": Color(0.0, 0.62, 0.55), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(1.0, 0.5, 0.1), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "frost", "name": "Frostline", "base": Color(0.93, 0.95, 0.98), "accent": Color(0.1, 0.35, 0.85), "stripe": Color(0.1, 0.35, 0.85), "helmet": Color(0.1, 0.35, 0.85)},
	{"id": "marlin", "name": "Marlin Racing", "base": Color(0.35, 0.15, 0.6), "accent": Color(1.0, 0.85, 0.2), "stripe": Color(1.0, 0.85, 0.2), "helmet": Color(1.0, 0.85, 0.2)},
	{"id": "harbourmaster", "name": "Harbourmaster", "base": Color(0.1, 0.12, 0.2), "accent": Color(0.95, 0.3, 0.1), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.95, 0.3, 0.1)},
	{"id": "seaglass", "name": "Seaglass Team", "base": Color(0.55, 0.85, 0.75), "accent": Color(0.05, 0.25, 0.25), "stripe": Color(0.05, 0.25, 0.25), "helmet": Color(0.05, 0.25, 0.25)},
]
## GT teams: closed-wheel racers, side by side with the single-seater ladder.
const GT_TEAMS := [
	{"id": "veloce", "name": "Veloce Corse", "base": Color(0.82, 0.04, 0.06), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.82, 0.04, 0.06)},
	{"id": "silverline", "name": "Silverline GT", "base": Color(0.78, 0.8, 0.83), "accent": Color(0.0, 0.55, 0.55), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.78, 0.8, 0.83)},
	{"id": "ironhorse", "name": "Ironhorse Racing", "base": Color(0.06, 0.06, 0.07), "accent": Color(1.0, 0.82, 0.0), "stripe": Color(1.0, 0.82, 0.0), "helmet": Color(1.0, 0.82, 0.0)},
	{"id": "kobalt", "name": "Kobalt Werks", "base": Color(0.05, 0.25, 0.7), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.9, 0.1, 0.15), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "papaya", "name": "Papaya Sport", "base": Color(1.0, 0.5, 0.05), "accent": Color(0.06, 0.1, 0.2), "stripe": Color(0.2, 0.65, 1.0), "helmet": Color(1.0, 0.5, 0.05)},
	{"id": "britishgreen", "name": "Hartwell GT", "base": Color(0.02, 0.28, 0.18), "accent": Color(0.85, 0.95, 0.2), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.02, 0.28, 0.18)},
	{"id": "solstice", "name": "Solstice Racing", "base": Color(1.0, 0.85, 0.1), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.9, 0.1, 0.1), "helmet": Color(1.0, 0.85, 0.1)},
	{"id": "glacier", "name": "Glacier Motorsport", "base": Color(0.93, 0.95, 0.98), "accent": Color(0.1, 0.3, 0.85), "stripe": Color(0.1, 0.3, 0.85), "helmet": Color(0.1, 0.3, 0.85)},
	{"id": "amethyst", "name": "Amethyst GT", "base": Color(0.4, 0.12, 0.62), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(1.0, 0.4, 0.7), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "rally_red", "name": "Rossa Strada", "base": Color(0.95, 0.95, 0.97), "accent": Color(0.85, 0.05, 0.1), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.85, 0.05, 0.1)},
]
## Road cars: owners' clubs and privateers, each its own colour.
const ROAD_TEAMS := [
	{"id": "rossa", "name": "Club Rossa", "base": Color(0.78, 0.04, 0.05), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.78, 0.04, 0.05)},
	{"id": "giallo", "name": "Giallo Strada", "base": Color(1.0, 0.78, 0.05), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(1.0, 0.78, 0.05)},
	{"id": "midnight", "name": "Midnight Runners", "base": Color(0.05, 0.08, 0.2), "accent": Color(0.85, 0.85, 0.9), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.2, 0.3, 0.75)},
	{"id": "argent", "name": "Argent Owners Club", "base": Color(0.72, 0.74, 0.77), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.72, 0.74, 0.77)},
	{"id": "verde", "name": "Verde Lime", "base": Color(0.45, 0.8, 0.08), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.45, 0.8, 0.08)},
	{"id": "onyx", "name": "Onyx Garage", "base": Color(0.05, 0.05, 0.06), "accent": Color(0.9, 0.45, 0.05), "stripe": Color(0.9, 0.45, 0.05), "helmet": Color(0.9, 0.45, 0.05)},
	{"id": "pearl", "name": "Pearl Coast Motors", "base": Color(0.94, 0.94, 0.92), "accent": Color(0.08, 0.3, 0.7), "stripe": Color(0.08, 0.3, 0.7), "helmet": Color(0.08, 0.3, 0.7)},
	{"id": "copper", "name": "Copperline", "base": Color(0.62, 0.28, 0.12), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.95, 0.85, 0.6), "helmet": Color(0.62, 0.28, 0.12)},
	{"id": "lagoon", "name": "Lagoon Blue", "base": Color(0.05, 0.5, 0.75), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.05, 0.5, 0.75)},
	{"id": "violet", "name": "Violet Hour", "base": Color(0.42, 0.14, 0.62), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(1.0, 0.6, 0.85), "helmet": Color(0.42, 0.14, 0.62)},
]
## Rally teams.
const RALLY_TEAMS := [
	{"id": "nordic", "name": "Nordic Rally Team", "base": Color(0.93, 0.95, 0.98), "accent": Color(0.05, 0.25, 0.75), "stripe": Color(0.9, 0.1, 0.15), "helmet": Color(0.05, 0.25, 0.75)},
	{"id": "gravelworks", "name": "Gravelworks", "base": Color(0.1, 0.1, 0.12), "accent": Color(1.0, 0.45, 0.05), "stripe": Color(1.0, 0.45, 0.05), "helmet": Color(1.0, 0.45, 0.05)},
	{"id": "fjord", "name": "Fjord Motorsport", "base": Color(0.05, 0.3, 0.65), "accent": Color(1.0, 0.85, 0.1), "stripe": Color(1.0, 0.85, 0.1), "helmet": Color(1.0, 0.85, 0.1)},
	{"id": "sierra", "name": "Sierra Rallye", "base": Color(0.85, 0.08, 0.1), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "kodiak", "name": "Kodiak Rally", "base": Color(0.0, 0.45, 0.32), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.75, 0.1), "helmet": Color(0.0, 0.45, 0.32)},
	{"id": "dune", "name": "Dune Raiders", "base": Color(0.95, 0.78, 0.45), "accent": Color(0.35, 0.15, 0.05), "stripe": Color(0.35, 0.15, 0.05), "helmet": Color(0.35, 0.15, 0.05)},
]
const KART_TEAMS := [
	{"id": "bolt", "name": "Bolt Kart", "base": Color(1.0, 0.82, 0.0), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(1.0, 0.82, 0.0)},
	{"id": "torque", "name": "Torque Kart", "base": Color(0.9, 0.08, 0.08), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.95, 0.95, 0.97)},
	{"id": "zippy", "name": "Zippy Racing", "base": Color(0.0, 0.7, 0.4), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.0, 0.7, 0.4)},
	{"id": "raptor", "name": "Raptor Kart", "base": Color(0.06, 0.06, 0.07), "accent": Color(1.0, 0.45, 0.05), "stripe": Color(1.0, 0.45, 0.05), "helmet": Color(1.0, 0.45, 0.05)},
	{"id": "nimbus", "name": "Nimbus Kart", "base": Color(0.3, 0.65, 1.0), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.3, 0.65, 1.0)},
	{"id": "mako", "name": "Mako Kart", "base": Color(0.05, 0.2, 0.55), "accent": Color(0.0, 0.85, 0.85), "stripe": Color(0.0, 0.85, 0.85), "helmet": Color(0.0, 0.85, 0.85)},
	{"id": "viper", "name": "Viper Kart", "base": Color(0.55, 0.85, 0.1), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(0.06, 0.06, 0.07), "helmet": Color(0.55, 0.85, 0.1)},
	{"id": "comet", "name": "Comet Kart", "base": Color(0.95, 0.95, 0.97), "accent": Color(0.55, 0.15, 0.75), "stripe": Color(0.55, 0.15, 0.75), "helmet": Color(0.55, 0.15, 0.75)},
	{"id": "hornet", "name": "Hornet Kart", "base": Color(1.0, 0.55, 0.0), "accent": Color(0.06, 0.06, 0.07), "stripe": Color(1.0, 0.82, 0.0), "helmet": Color(1.0, 0.55, 0.0)},
	{"id": "lynx", "name": "Lynx Kart", "base": Color(0.85, 0.3, 0.55), "accent": Color(0.95, 0.95, 0.97), "stripe": Color(0.95, 0.95, 0.97), "helmet": Color(0.95, 0.95, 0.97)},
]


## Returns a full spec. `team_index` picks the GP car's team livery. Any
## id that isn't a car here (an older save's road car, a friend on an older
## version) is the GP car.
static func get_spec(id: String, team_index := 0) -> Dictionary:
	var s: Dictionary
	match id:
		SAFETY_CAR:
			s = vanta_gt()
		"f2":
			s = f2()
		"f3":
			s = f3()
		"f4":
			s = f4()
		"kart":
			s = kart()
		"h1":
			s = h1()
		"gt3":
			s = gt3()
		"rally":
			s = rally()
		"vanta":
			s = vanta()
		"stallion":
			s = stallion()
		"hornet":
			s = hornet()
		_:
			s = gp26()
	if s["body"] in ["gp", "kart", "boat"] or String(s["id"]) in ["gt3", "rally"] or ROAD.has(String(s["id"])):
		var t := team(team_index, String(s["id"]))
		s["livery"] = t
		s["team_name"] = t["name"]
		s["color"] = t["base"]
		if s["body"] == "road":
			s["accent"] = t["accent"]
	_derive(s)
	return s


## Your own paint (scripts/paint_shop.gd) over a car's spec: colours,
## pattern and race number. p: {"on", "base", "accent", "stripe", "helmet",
## "pattern", "number"} (colours as html strings, so they go through the
## save file and the network as they are).
static func apply_paint(s: Dictionary, p: Dictionary) -> Dictionary:
	if p.is_empty() or not bool(p.get("on", false)):
		return s
	var base := Color.html(String(p.get("base", "#ff7310")))
	var accent := Color.html(String(p.get("accent", "#14181f")))
	var stripe := Color.html(String(p.get("stripe", "#2699ff")))
	var helmet := Color.html(String(p.get("helmet", "#ffd919")))
	var pattern := String(p.get("pattern", "classic"))
	if pattern == "carbon":
		# Bare carbon, your colours as the trim.
		stripe = base
		accent = base.darkened(0.25)
		base = Color(0.05, 0.05, 0.06)
	if s.has("livery"):
		var lv: Dictionary = (s["livery"] as Dictionary).duplicate()
		lv["base"] = base
		lv["accent"] = accent
		lv["stripe"] = stripe
		lv["helmet"] = helmet
		s["livery"] = lv
		s["color"] = base
	else:
		s["color"] = base
		s["accent"] = accent
		var shape: Dictionary = (s["shape"] as Dictionary).duplicate()
		shape["stripes"] = pattern == "stripes" or pattern == "chequer" or pattern == "carbon"
		shape["two_tone"] = pattern == "split"
		s["shape"] = shape
	s["pattern"] = pattern
	s["number"] = clampi(int(p.get("number", 26)), 1, 99)
	s["paint"] = p
	return s


## Car setup (scripts/setup_screen.gd), each a step either side of the
## car's own (0): wing -5..5 (downforce and drag), gearing -3..3 (longer:
## more top speed, less pick-up), brake balance 50..70 % front, handling
## balance -3..3 (anti-roll bars: + steadier, - more rotation), tyre
## pressure -3..3 (lower: more grip, more wear).
const SETUP_RANGE := {"wing": [-5, 5], "gearing": [-3, 3], "bias": [50, 70], "balance": [-3, 3], "pressure": [-3, 3]}

static func apply_setup(s: Dictionary, st: Dictionary) -> Dictionary:
	if st.is_empty():
		return s
	var wing := clampi(int(st.get("wing", 0)), -5, 5)
	var gearing := clampi(int(st.get("gearing", 0)), -3, 3)
	var balance := clampi(int(st.get("balance", 0)), -3, 3)
	var pressure := clampi(int(st.get("pressure", 0)), -3, 3)
	s["downforce"] = float(s["downforce"]) * (1.0 + 0.05 * wing)
	s["drag"] = float(s["drag"]) * (1.0 + 0.04 * wing)
	var g: Array = []
	for r in s["gears"]:
		g.append(float(r) * (1.0 - 0.03 * gearing))
	s["gears"] = g
	if st.has("bias"):
		s["brake_bias"] = clampf(float(st["bias"]) / 100.0, 0.5, 0.7)
	s["arb_front"] = float(s["arb_front"]) * (1.0 + 0.1 * balance)
	s["arb_rear"] = float(s["arb_rear"]) * (1.0 - 0.1 * balance)
	s["mu_front"] = float(s["mu_front"]) * (1.0 - 0.012 * pressure)
	s["mu_rear"] = float(s["mu_rear"]) * (1.0 - 0.012 * pressure)
	s["wear_mul"] = 1.0 - 0.07 * pressure
	if s.has("top_kmh"):
		# (Road cars quote a top speed; with more or less wing and gearing it moves.)
		s["top_kmh"] = float(s["top_kmh"]) * pow(1.0 / (1.0 + 0.04 * wing), 1.0 / 3.0) * (1.0 + 0.02 * gearing)
	s["setup"] = st
	return s


static func display_name(id: String) -> String:
	return get_spec(id)["name"]


## Fills in values computed from the physics: gear ratios from top speed,
## and AI grip/brake limits from tyres and downforce (unless measured ones
## are given, as for the GP car).
static func _derive(s: Dictionary) -> void:
	if not s.has("gears"):
		var r: float = s["radius_rear"]
		var redline: float = s["redline"]
		var top: float = float(s["top_kmh"]) / 3.6
		var first: float = float(s["first_kmh"]) / 3.6
		var n: int = s["gear_count"]
		var r_top := redline / 60.0 * TAU * r / top
		var r_first := redline / 60.0 * TAU * r / first
		var gears: Array = []
		for g in range(n):
			gears.append(r_first * pow(r_top / r_first, float(g) / (n - 1)))
		s["gears"] = gears
	# Tyre/suspension model (car.gd). Peak friction comes from the old grip
	# figures; the rear has a little more, so every car settles into gentle
	# understeer at the limit instead of spinning.
	var gp: bool = s["body"] == "gp"
	if not s.has("mu_front"):
		var k := 0.71 if gp else 0.69
		s["mu_front"] = float(s["grip_front"]) * k
		s["mu_rear"] = maxf(float(s["grip_rear"]) * k, float(s["mu_front"]) * 1.15)
	if not s.has("slip_peak_front"):
		s["slip_peak_front"] = 5.5 if gp else 7.0
		s["slip_peak_rear"] = float(s["slip_peak_front"]) * 0.8
	if not s.has("susp_hz"):
		s["susp_hz"] = 4.0 if gp else 2.2
		s["susp_damping"] = 0.7 if gp else 0.6
		s["arb_front"] = 0.8 if gp else 0.7
		s["arb_rear"] = 0.6 if gp else 0.45
		s["brake_bias"] = 0.57 if gp else 0.62
	# The AI plans with 92% of the front tyres' grip (the limiting axle).
	var mu_f: float = s["mu_front"]
	s["ai_grip"] = 0.92 * mu_f * 9.81
	s["ai_grip_aero"] = 0.92 * mu_f * float(s["downforce"]) / float(s["mass"])
	s["ai_brake"] = 0.85 * minf(float(s["brake_base"]), 9.81 * mu_f)
	if not s.has("downshift_rpm"):
		s["upshift_rpm"] = float(s["redline"]) * 0.965
		s["downshift_rpm"] = float(s["redline"]) * 0.8


static func _road_defaults(s: Dictionary) -> Dictionary:
	var d := {
		"series": "Road", "body": "road", "accent": Color(0.05, 0.05, 0.06),
		"com": Vector3(0, -0.2, 0.0), "downforce_balance": -0.1,
		"brake_aero": 0.0, "steer_low": 0.55, "steer_high": 0.085, "steer_full_speed": 56.0, "steer_rate": 2.4,
		"wheel_y": 0.1, "rest_length": 0.25, "travel": 0.2, "stiffness": 45.0,
		"damp_comp": 2.6, "damp_relax": 3.6, "max_susp_force": 40000.0, "roll_influence": 0.06,
		"radius_front": 0.34, "radius_rear": 0.35, "tyre_width_front": 0.26, "tyre_width_rear": 0.32,
		"gear_count": 7, "shift_time": 0.12, "chase_dist": 5.8, "chase_height": 1.75, "chase_look": 7.0,
		"cams": [
			{"name": "Hood", "pos": Vector3(0, 0.62, 0.9), "pitch": -3.0},
			{"name": "Bumper", "pos": Vector3(0, -0.02, 2.25), "pitch": 0.0},
		],
	}
	for k in s:
		d[k] = s[k]
	return d


# ------------------------------------------------------------ GP car

## Open-wheel Grand Prix car, modelled on a current-era F1 car:
## ~800 kg with driver, ~1000 hp hybrid V6, ~2x its weight in downforce
## at 250 km/h, 8-speed seamless gearbox.
static func gp26() -> Dictionary:
	return {
		"id": "gp26",
		"name": "Apex GP-26",
		"series": "GP1",
		"desc": "Grand Prix car · 1000 hp · 800 kg · 340 km/h",
		"body": "gp",
		"color": Color(0.95, 0.38, 0.05),
		"accent": Color(0.06, 0.07, 0.09),

		"mass": 800.0,
		"com": Vector3(0, 0.12, -0.15),
		"power": 745000.0,
		"max_drive_force": 9600.0,      # traction-limited launch (~1.2 g)
		"drag": 0.9,
		"downforce": 3.4,
		"downforce_balance": -0.25,     # z of the aero centre of pressure
		"brake_base": 15.0,             # m/s^2 at low speed
		"brake_aero": 0.0042,           # extra m/s^2 per (m/s)^2 (carbon brakes + downforce)
		"brake_max": 48.0,
		"steer_low": 0.52,              # enough lock for the tightest street hairpins
		"steer_high": 0.07,
		"steer_full_speed": 70.0,
		"steer_rate": 2.6,

		"wheel_front_z": 1.75,
		"wheel_rear_z": -1.75,
		"track_front": 0.80,
		"track_rear": 0.78,
		"wheel_y": 0.3,
		"radius_front": 0.36,
		"radius_rear": 0.36,
		"tyre_width_front": 0.30,
		"tyre_width_rear": 0.40,
		"rest_length": 0.12,
		"travel": 0.1,
		"stiffness": 140.0,
		"damp_comp": 5.0,
		"damp_relax": 7.0,
		"max_susp_force": 60000.0,
		"grip_front": 2.6,              # grippy, RR3-style; downforce adds more with speed
		"grip_rear": 2.8,
		"roll_influence": 0.03,
		"collision": [
			[Vector3(0.9, 0.4, 4.3), Vector3(0, 0.25, 0.0)],
			[Vector3(1.9, 0.12, 0.5), Vector3(0, 0.0, 2.55)],
			[Vector3(1.0, 0.3, 0.4), Vector3(0, 0.78, -2.3)],
		],

		"gears": [16.0, 13.46, 11.32, 9.52, 8.0, 6.73, 5.66, 4.78],
		"idle_rpm": 4000.0,
		"redline": 12000.0,
		"upshift_rpm": 11700.0,
		"downshift_rpm": 10200.0,
		"peak_rpm": 10800.0,
		"shift_time": 0.04,
		"cylinders": 12,
		"engine_base_hz": 250.0,
		"engine_tone": "v12gp",          # recorded V12 (scripts/car_audio.gd)

		"cams": [
			{"name": "Cockpit", "pos": Vector3(0, 0.6, 0.3), "pitch": -2.0, "cockpit": true},
			{"name": "T-cam", "pos": Vector3(0, 0.98, -0.05), "pitch": -5.0},
			{"name": "Nose", "pos": Vector3(0, 0.3, 2.25), "pitch": -2.0},
		],
		# Low and close behind (the TV / game chase view of a single-seater):
		# the road fills the picture and rushes under you.
		"chase_dist": 5.4,
		"chase_height": 1.5,
		"chase_look": 5.0,

	}


# ------------------------------------------------------------ the junior single-seaters
# The F2, F3 and F4 classes: the Grand Prix car's design, smaller (the body
# is drawn at "body_scale" of the GP car's: wheelbase and track), with less
# power, less downforce, steel or smaller carbon brakes, narrower tyres.

## A junior single-seater from the GP car: `o` overrides (gears come from
## top_kmh / first_kmh / gear_count).
static func _formula(o: Dictionary) -> Dictionary:
	var s := gp26()
	s.erase("gears")
	for k in o:
		s[k] = o[k]
	var wb: float = (float(s["wheel_front_z"]) - float(s["wheel_rear_z"])) / 3.5
	var tr: float = float(s["track_front"]) / 0.8
	s["body_scale"] = Vector3(tr, (wb + tr) * 0.5, wb)
	var k: Vector3 = s["body_scale"]
	var boxes: Array = []
	for b in gp26()["collision"]:
		boxes.append([(b[0] as Vector3) * k, (b[1] as Vector3) * k])
	s["collision"] = boxes
	var cams: Array = []
	for c in gp26()["cams"]:
		var cc: Dictionary = (c as Dictionary).duplicate()
		cc["pos"] = (c["pos"] as Vector3) * k
		cams.append(cc)
	s["cams"] = cams
	s["chase_dist"] = 5.4 * k.z
	s["chase_height"] = 1.5 * k.y
	return s


## The F2 class: 620 hp turbo V6, 795 kg, about 320 km/h.
static func f2() -> Dictionary:
	return _formula({
		"id": "f2", "name": "Apex J2", "series": "F2",
		"desc": "F2-class single-seater · 620 hp · 795 kg · 320 km/h",
		"mass": 795.0, "power": 462000.0, "max_drive_force": 8200.0,
		"drag": 0.68, "downforce": 2.4,
		"brake_base": 14.0, "brake_aero": 0.0034, "brake_max": 42.0,
		"wheel_front_z": 1.57, "wheel_rear_z": -1.57, "track_front": 0.78, "track_rear": 0.76,
		"radius_front": 0.34, "radius_rear": 0.35, "tyre_width_front": 0.28, "tyre_width_rear": 0.36,
		"grip_front": 2.4, "grip_rear": 2.6,
		"top_kmh": 325.0, "first_kmh": 105.0, "gear_count": 6,
		"idle_rpm": 3500.0, "redline": 9500.0, "upshift_rpm": 9300.0, "downshift_rpm": 7800.0, "peak_rpm": 8500.0,
		"cylinders": 6, "engine_base_hz": 300.0, "engine_tone": "gp",
	})


## The F3 class: 380 hp V6, 675 kg, about 275 km/h.
static func f3() -> Dictionary:
	return _formula({
		"id": "f3", "name": "Apex J3", "series": "F3",
		"desc": "F3-class single-seater · 380 hp · 675 kg · 275 km/h",
		"mass": 675.0, "power": 283000.0, "max_drive_force": 6900.0,
		"drag": 0.66, "downforce": 1.7,
		"brake_base": 13.0, "brake_aero": 0.0026, "brake_max": 36.0,
		"wheel_front_z": 1.48, "wheel_rear_z": -1.48, "track_front": 0.76, "track_rear": 0.74,
		"radius_front": 0.32, "radius_rear": 0.33, "tyre_width_front": 0.26, "tyre_width_rear": 0.32,
		"grip_front": 2.25, "grip_rear": 2.45,
		"top_kmh": 280.0, "first_kmh": 95.0, "gear_count": 6,
		"idle_rpm": 3000.0, "redline": 8800.0, "upshift_rpm": 8600.0, "downshift_rpm": 7000.0, "peak_rpm": 8000.0,
		"cylinders": 6, "engine_base_hz": 260.0, "engine_tone": "v8flat",
	})


## The F4 class: 160 hp turbo four, 570 kg, about 225 km/h.
static func f4() -> Dictionary:
	return _formula({
		"id": "f4", "name": "Apex J4", "series": "F4",
		"desc": "F4-class single-seater · 160 hp · 570 kg · 225 km/h",
		"mass": 570.0, "power": 120000.0, "max_drive_force": 5200.0, "drs": false,
		"drag": 0.5, "downforce": 0.7,
		"brake_base": 12.0, "brake_aero": 0.0012, "brake_max": 26.0,
		"wheel_front_z": 1.38, "wheel_rear_z": -1.38, "track_front": 0.72, "track_rear": 0.71,
		"radius_front": 0.3, "radius_rear": 0.31, "tyre_width_front": 0.22, "tyre_width_rear": 0.27,
		"grip_front": 2.0, "grip_rear": 2.2,
		"top_kmh": 228.0, "first_kmh": 80.0, "gear_count": 6,
		"idle_rpm": 2500.0, "redline": 7000.0, "upshift_rpm": 6800.0, "downshift_rpm": 5200.0, "peak_rpm": 6000.0,
		"cylinders": 4, "engine_base_hz": 160.0, "engine_tone": "i4",
	})


# ------------------------------------------------------------ the kart
## A 125 cc two-stroke racing kart: 30 hp, 165 kg with its driver, one gear,
## about 125 km/h, no suspension, no downforce, brakes on the rear axle only.
static func kart() -> Dictionary:
	return {
		"id": "kart",
		"name": "Apex K-125",
		"series": "Karting",
		"desc": "Racing kart · 30 hp · 165 kg · 125 km/h",
		"body": "kart",
		"color": Color(1.0, 0.82, 0.0),
		"accent": Color(0.06, 0.06, 0.07),

		"mass": 165.0,
		"com": Vector3(0, 0.12, -0.12),
		"power": 22500.0,
		"max_drive_force": 1500.0,
		"drag": 0.55,
		"downforce": 0.0,
		"downforce_balance": 0.0,
		"brake_base": 11.0,
		"brake_aero": 0.0,
		"brake_max": 12.0,
		"steer_low": 0.42,
		"steer_high": 0.12,
		"steer_full_speed": 30.0,
		"steer_rate": 3.2,

		"wheel_front_z": 0.53,
		"wheel_rear_z": -0.53,
		"track_front": 0.56,
		"track_rear": 0.64,
		"wheel_y": 0.13,
		"radius_front": 0.135,
		"radius_rear": 0.14,
		"tyre_width_front": 0.13,
		"tyre_width_rear": 0.2,
		"rest_length": 0.05,
		"travel": 0.035,
		"stiffness": 70.0,
		"damp_comp": 2.0,
		"damp_relax": 3.0,
		"max_susp_force": 9000.0,
		"grip_front": 1.85,
		"grip_rear": 1.95,
		"roll_influence": 0.05,
		"mu_front": 1.3,
		"mu_rear": 1.5,
		"slip_peak_front": 6.0,
		"slip_peak_rear": 5.0,
		"susp_hz": 6.0,
		"susp_damping": 0.8,
		"arb_front": 0.6,
		"arb_rear": 0.5,
		"brake_bias": 0.0,
		"collision": [
			[Vector3(1.3, 0.22, 1.8), Vector3(0, 0.12, 0.0)],
			[Vector3(0.5, 0.5, 0.45), Vector3(0, 0.45, -0.25)],
		],

		"gears": [6.4],
		"idle_rpm": 3000.0,
		"redline": 15500.0,
		"upshift_rpm": 99999.0,
		"downshift_rpm": 0.0,
		"peak_rpm": 12500.0,
		"shift_time": 0.04,
		"cylinders": 2,                 # (a two-stroke single fires every turn: as a four-stroke twin)
		"engine_base_hz": 150.0,
		"engine_tone": "kart2t",
		"wear_mul": 0.4,                # (hard kart tyres last the whole meeting: no stops)
		"top_kmh": 125.0,

		"cams": [
			{"name": "Cockpit", "pos": Vector3(0, 0.78, -0.25), "pitch": -6.0, "cockpit": true},
			{"name": "Low", "pos": Vector3(0, 0.34, 1.02), "pitch": -2.0},
		],
		"chase_dist": 3.2,
		"chase_height": 1.15,
		"chase_look": 3.0,
	}


# ------------------------------------------------------------ the powerboat

## Circuit powerboat (scripts/boat_hull.gd): a tunnel-hull catamaran with a
## racing outboard, modelled on the top single-seat class: ~400 hp from a
## two-stroke V6, ~520 kg with driver, past 200 km/h, corners at ~2 g on
## the edges of its sponsons, the driver in an enclosed safety cell.
## Forward is +Z; the transom (back) at z -2.9, the bow +3.1.
static func h1() -> Dictionary:
	var pts: Array = []
	# Along each sponson's bottom: the bow rises out of the water.
	for x in [0.8, -0.8]:
		for st in [[-2.7, 0.0], [-1.5, 0.0], [-0.2, 0.015], [1.1, 0.06], [2.5, 0.24]]:
			pts.append(Vector3(x, st[1], st[0]))
	return {
		"id": "h1",
		"name": "Apex Tunnel H1",
		"series": "Powerboat H1",
		"desc": "Tunnel-hull powerboat · 400 hp · 520 kg · 215 km/h",
		"body": "boat",
		"color": Color(0.05, 0.25, 0.7),
		"accent": Color(0.95, 0.95, 0.97),

		"mass": 520.0,
		"length": 6.0,
		"beam": 2.1,
		"com": Vector3(0, 0.28, -0.9),
		"hull_points": pts,
		"hull_area": 4.8,
		"prop": Vector3(0, -0.28, -3.15),
		"float_height": 0.05,
		"power": 300000.0,
		"max_drive_force": 6200.0,
		"drag": 0.5,
		"aero_lift": 0.45,
		"downforce": 0.0,
		"downforce_balance": 0.0,
		"brake_base": 7.0,
		"brake_aero": 0.0,
		"brake_max": 8.0,
		"steer_low": 0.5,
		"steer_high": 0.08,
		"steer_full_speed": 60.0,
		"steer_rate": 2.6,
		"top_kmh": 215.0,

		# (A virtual wheelbase: the steering means the same as a car's.)
		"wheel_front_z": 1.5,
		"wheel_rear_z": -1.5,
		"track_front": 0.8,
		"track_rear": 0.8,
		"wheel_y": 0.0,
		"radius_front": 0.3,
		"radius_rear": 0.3,
		"rest_length": 0.1,
		"travel": 0.1,
		"mu_front": 2.0,
		"mu_rear": 2.2,
		"slip_peak_front": 6.0,
		"slip_peak_rear": 5.0,
		"susp_hz": 3.0,
		"susp_damping": 0.7,
		"arb_front": 0.5,
		"arb_rear": 0.5,
		"brake_bias": 0.5,
		"wear_mul": 0.0,
		"no_steer_cal": true,
		"collision": [
			[Vector3(2.0, 0.55, 5.6), Vector3(0, 0.3, 0.1)],
			[Vector3(0.55, 1.0, 0.55), Vector3(0, 0.6, -2.85)],
		],

		"gears": [1.0],
		"idle_rpm": 1800.0,
		"redline": 10500.0,
		"upshift_rpm": 99999.0,
		"downshift_rpm": 0.0,
		"peak_rpm": 9800.0,
		"shift_time": 0.04,
		"cylinders": 6,
		"engine_base_hz": 140.0,
		"engine_tone": "outboard",

		"cams": [
			{"name": "Cockpit", "pos": Vector3(0, 0.78, 0.55), "pitch": -3.0, "cockpit": true},
			{"name": "Engine", "pos": Vector3(0, 1.45, -2.6), "pitch": -6.0},
		],
		"chase_dist": 7.5,
		"chase_height": 2.2,
		"chase_look": 6.0,
	}


# ------------------------------------------------------------ the safety car
# A road car. Body "shape": "body" and "cabin" are loft stations [z, y,
# half_width, half_height, superellipse_n]; the cabin is glass with a
# painted roof.

## The safety car: a mid-engined supercar (not one you drive).
static func vanta_gt() -> Dictionary:
	return _road_defaults({
		"id": "vanta_gt", "name": "Apex Vanta GT",
		"desc": "Mid-engined supercar · 720 hp · 1420 kg · 341 km/h",
		"color": Color(1.0, 0.42, 0.1),
		"mass": 1420.0, "power": 530000.0, "max_drive_force": 10500.0,
		"drag": 0.62, "downforce": 1.4,
		"brake_base": 12.5, "brake_max": 13.5,
		"wheel_front_z": 1.33, "wheel_rear_z": -1.32, "track_front": 0.82, "track_rear": 0.84,
		"grip_front": 2.0, "grip_rear": 2.15,
		"collision": [[Vector3(1.9, 0.55, 4.45), Vector3(0, -0.05, 0)], [Vector3(1.25, 0.35, 1.9), Vector3(0, 0.38, -0.25)]],
		"redline": 8500.0, "idle_rpm": 900.0, "peak_rpm": 7300.0, "top_kmh": 341.0, "first_kmh": 95.0,
		"cylinders": 8, "engine_base_hz": 200.0, "engine_tone": "v8flat",
		"shape": {
			"body": [[2.25, -0.2, 0.74, 0.1, 2.5], [2.0, -0.14, 0.88, 0.17, 3.0], [1.6, -0.08, 0.95, 0.23, 3.4],
				[1.2, -0.07, 0.96, 0.25, 3.4], [0.6, -0.09, 0.93, 0.24, 3.4], [0.0, -0.07, 0.95, 0.27, 3.4],
				[-0.7, -0.03, 0.98, 0.3, 3.4], [-1.4, -0.01, 0.97, 0.3, 3.4], [-1.9, -0.03, 0.9, 0.27, 3.2], [-2.22, -0.05, 0.78, 0.21, 3.0]],
			"cabin": [[1.05, 0.17, 0.52, 0.02, 2.4], [0.65, 0.3, 0.6, 0.15, 2.4], [0.1, 0.36, 0.6, 0.19, 2.4],
				[-0.5, 0.34, 0.58, 0.17, 2.4], [-1.1, 0.24, 0.52, 0.09, 2.4], [-1.5, 0.16, 0.48, 0.02, 2.4]],
			"headlights": [Vector3(0.62, -0.03, 2.02)], "light_size": Vector3(0.2, 0.05, 0.1),
			"tail_bar": true, "wing": {"z": -2.0, "y": 0.33, "span": 0.78, "chord": 0.3, "aoa": 10.0},
			"intakes": true,
		},
	})


# ------------------------------------------------------------ GT

## A GT3-class racing car: a supercar's shape, wide and low, with a big rear
## wing and a splitter; ~550 hp, 1300 kg with driver, about 60% of its
## weight in downforce at 250 km/h, ABS and traction control as in the real
## class, a six-speed sequential. Heavier and softer than the single-seaters:
## it moves about under braking and slides more.
static func gt3() -> Dictionary:
	return _road_defaults({
		"id": "gt3", "name": "Apex GT3", "series": "GT",
		"desc": "GT3 racing car · 550 hp · 1300 kg · 290 km/h",
		"color": Color(0.82, 0.04, 0.06),
		"mass": 1300.0, "power": 410000.0, "max_drive_force": 9800.0,
		"drag": 0.74, "downforce": 1.65, "downforce_balance": -0.25,
		"brake_base": 12.0, "brake_aero": 0.0016, "brake_max": 22.0,
		"wheel_front_z": 1.36, "wheel_rear_z": -1.36, "track_front": 0.86, "track_rear": 0.87,
		"radius_front": 0.34, "radius_rear": 0.35, "tyre_width_front": 0.31, "tyre_width_rear": 0.34,
		"grip_front": 2.05, "grip_rear": 2.2,
		"com": Vector3(0, -0.24, -0.1),
		"collision": [[Vector3(2.0, 0.5, 4.6), Vector3(0, -0.07, 0)], [Vector3(1.3, 0.35, 1.9), Vector3(0, 0.36, -0.3)]],
		"redline": 8800.0, "idle_rpm": 1100.0, "peak_rpm": 7600.0, "top_kmh": 292.0, "first_kmh": 105.0,
		"gear_count": 6, "shift_time": 0.07,
		"cylinders": 8, "engine_base_hz": 210.0, "engine_tone": "v8flat",
		"steer_low": 0.5, "susp_hz": 3.0, "susp_damping": 0.65, "arb_front": 0.75, "arb_rear": 0.5, "brake_bias": 0.6,
		"chase_dist": 6.2, "chase_height": 1.8,
		"shape": {
			"body": [[2.32, -0.24, 0.8, 0.08, 2.6], [2.05, -0.17, 0.95, 0.16, 3.0], [1.62, -0.1, 1.0, 0.22, 3.4],
				[1.2, -0.09, 1.0, 0.24, 3.4], [0.6, -0.1, 0.95, 0.23, 3.4], [0.0, -0.08, 0.97, 0.26, 3.4],
				[-0.7, -0.04, 1.02, 0.29, 3.4], [-1.4, -0.02, 1.02, 0.29, 3.4], [-1.95, -0.04, 0.95, 0.26, 3.2], [-2.3, -0.06, 0.84, 0.2, 3.0]],
			"cabin": [[1.0, 0.16, 0.5, 0.02, 2.4], [0.6, 0.29, 0.58, 0.14, 2.4], [0.05, 0.34, 0.58, 0.18, 2.4],
				[-0.55, 0.32, 0.56, 0.16, 2.4], [-1.15, 0.22, 0.5, 0.08, 2.4], [-1.55, 0.15, 0.46, 0.02, 2.4]],
			"headlights": [Vector3(0.64, -0.05, 2.08)], "light_size": Vector3(0.2, 0.05, 0.1),
			"tail_bar": true, "wing": {"z": -2.12, "y": 0.62, "span": 0.98, "chord": 0.34, "aoa": 13.0},
			"intakes": true, "two_tone": true, "race": true,
		},
	})


## A rally car: a small four-wheel-drive hatchback on gravel tyres, ~300 hp,
## 1230 kg, long soft suspension, the drive split 45/55 front to rear, and
## tyres that keep a share of their grip well past the peak (they slide
## progressively on loose surfaces). For the rally stages (scripts/rally.gd).
static func rally() -> Dictionary:
	return _road_defaults({
		"id": "rally", "name": "Apex Rallye", "series": "Rally",
		"desc": "Rally car · 300 hp · 1230 kg · 4WD · 200 km/h",
		"color": Color(0.93, 0.95, 0.98),
		"mass": 1230.0, "power": 220000.0, "max_drive_force": 9500.0,
		"drag": 1.1, "downforce": 0.45, "downforce_balance": -0.15, "drive_front": 0.45,
		"brake_base": 10.5, "brake_max": 11.5,
		"wheel_front_z": 1.25, "wheel_rear_z": -1.25, "track_front": 0.8, "track_rear": 0.8,
		"radius_front": 0.33, "radius_rear": 0.33, "tyre_width_front": 0.22, "tyre_width_rear": 0.22,
		"wheel_y": 0.12, "rest_length": 0.32, "travel": 0.26,
		"grip_front": 1.95, "grip_rear": 2.05, "slip_peak_front": 8.5, "slip_peak_rear": 7.5,
		"susp_hz": 1.9, "susp_damping": 0.55, "arb_front": 0.5, "arb_rear": 0.35, "brake_bias": 0.6,
		"com": Vector3(0, -0.12, 0.15),
		"collision": [[Vector3(1.75, 0.6, 3.9), Vector3(0, 0.0, 0)], [Vector3(1.3, 0.45, 2.4), Vector3(0, 0.5, -0.2)]],
		"redline": 7500.0, "idle_rpm": 1000.0, "peak_rpm": 6000.0, "top_kmh": 200.0, "first_kmh": 70.0,
		"gear_count": 5, "shift_time": 0.08,
		"cylinders": 4, "engine_base_hz": 160.0, "engine_tone": "v8flat",
		"chase_dist": 5.6, "chase_height": 1.9,
		"shape": {
			"body": [[1.98, -0.12, 0.78, 0.14, 2.6], [1.75, -0.05, 0.88, 0.22, 3.0], [1.35, 0.0, 0.92, 0.26, 3.4],
				[0.9, 0.0, 0.93, 0.27, 3.4], [0.3, 0.0, 0.92, 0.27, 3.4], [-0.3, 0.02, 0.92, 0.28, 3.4],
				[-0.9, 0.03, 0.93, 0.28, 3.4], [-1.4, 0.03, 0.92, 0.27, 3.2], [-1.8, 0.02, 0.86, 0.24, 3.0], [-1.95, 0.0, 0.78, 0.2, 2.8]],
			"cabin": [[1.05, 0.32, 0.62, 0.02, 2.4], [0.7, 0.5, 0.66, 0.16, 2.6], [0.2, 0.6, 0.66, 0.2, 2.6],
				[-0.4, 0.6, 0.65, 0.2, 2.6], [-1.0, 0.57, 0.62, 0.18, 2.6], [-1.5, 0.5, 0.58, 0.14, 2.4], [-1.7, 0.32, 0.55, 0.02, 2.4]],
			"headlights": [Vector3(0.6, 0.05, 1.86)], "light_size": Vector3(0.18, 0.07, 0.08),
			"tail_bar": true, "wing": {"z": -1.62, "y": 0.86, "span": 0.66, "chord": 0.24, "aoa": 8.0},
			"two_tone": true, "race": true,
		},
	})



# ------------------------------------------------------------ road cars

## The supercar: mid-engined, a naturally aspirated V12 behind the driver,
## 780 hp, 1450 kg, carbon tub; active aero is just a small lip and a
## ducktail, so it slides more than the GT3 and is quicker on the straights.
static func vanta() -> Dictionary:
	var s := vanta_gt()
	s["id"] = "vanta"
	s["name"] = "Apex Vanta"
	s["series"] = "Supercar"
	s["desc"] = "Mid-engined supercar · V12 · 780 hp · 1450 kg · 345 km/h"
	s["mass"] = 1450.0
	s["power"] = 575000.0
	s["max_drive_force"] = 10800.0
	s["top_kmh"] = 345.0
	s["redline"] = 9200.0
	s["peak_rpm"] = 8200.0
	s["cylinders"] = 12
	s["engine_base_hz"] = 230.0
	s["engine_tone"] = "v12"
	s["chase_dist"] = 6.0
	var shape: Dictionary = (s["shape"] as Dictionary).duplicate(true)
	shape.erase("wing")
	shape["wing"] = {"z": -2.14, "y": 0.3, "span": 0.8, "chord": 0.18, "aoa": 6.0}
	shape["two_tone"] = true
	s["shape"] = shape
	return s


## The muscle car: front-engined, a big cross-plane V8 under a long hood,
## rear-wheel drive, 660 hp and 1680 kg on road tyres. Fast in a straight
## line, heavy on the brakes, and the tail steps out if you're greedy.
static func stallion() -> Dictionary:
	return _road_defaults({
		"id": "stallion", "name": "Apex Stallion", "series": "Muscle car",
		"desc": "Muscle car · V8 · 660 hp · 1680 kg · 300 km/h",
		"color": Color(0.05, 0.2, 0.55),
		"mass": 1680.0, "power": 490000.0, "max_drive_force": 11000.0,
		"drag": 0.88, "downforce": 0.35, "downforce_balance": -0.05,
		"brake_base": 11.0, "brake_max": 12.0,
		"wheel_front_z": 1.48, "wheel_rear_z": -1.32, "track_front": 0.84, "track_rear": 0.85,
		"radius_front": 0.35, "radius_rear": 0.36, "tyre_width_front": 0.27, "tyre_width_rear": 0.31,
		"grip_front": 1.9, "grip_rear": 1.95,
		"com": Vector3(0, -0.16, 0.12),
		"susp_hz": 2.2, "susp_damping": 0.55, "arb_front": 0.7, "arb_rear": 0.4, "brake_bias": 0.62,
		"collision": [[Vector3(1.95, 0.6, 4.75), Vector3(0, 0.0, 0.05)], [Vector3(1.4, 0.4, 1.7), Vector3(0, 0.45, -0.45)]],
		"redline": 7200.0, "idle_rpm": 750.0, "peak_rpm": 6200.0, "top_kmh": 300.0, "first_kmh": 95.0,
		"gear_count": 6, "shift_time": 0.16,
		"cylinders": 8, "engine_base_hz": 140.0, "engine_tone": "v8",
		"chase_dist": 6.3, "chase_height": 1.85,
		"shape": {
			"body": [[2.34, -0.14, 0.8, 0.16, 3.0], [2.15, -0.08, 0.9, 0.24, 3.4], [1.7, -0.05, 0.94, 0.27, 3.6],
				[1.0, -0.05, 0.94, 0.27, 3.6], [0.4, -0.04, 0.93, 0.27, 3.6], [-0.3, -0.03, 0.94, 0.28, 3.6],
				[-0.9, -0.02, 0.95, 0.29, 3.6], [-1.5, -0.01, 0.95, 0.29, 3.6], [-2.0, 0.0, 0.92, 0.28, 3.4], [-2.3, 0.0, 0.86, 0.25, 3.2]],
			"cabin": [[0.45, 0.25, 0.6, 0.02, 2.4], [0.1, 0.42, 0.66, 0.16, 2.6], [-0.4, 0.48, 0.66, 0.19, 2.6],
				[-0.9, 0.44, 0.64, 0.16, 2.6], [-1.4, 0.3, 0.6, 0.08, 2.4], [-1.75, 0.24, 0.56, 0.02, 2.4]],
			"round_lights": [Vector3(0.68, 0.0, 2.22), Vector3(0.46, 0.0, 2.26)],
			"grille": true, "stripes": true,
			"tails": [Vector3(0.62, 0.0, 0.0)],
			"wing": {"z": -2.22, "y": 0.32, "span": 0.72, "chord": 0.12, "aoa": 5.0},
		},
	})


## The hot hatch: a small five-door with a 2.0 turbo four, 320 hp sent to
## the front wheels, 1320 kg. Light, nimble and grippy in the slow stuff;
## the slowest car here on a straight.
static func hornet() -> Dictionary:
	return _road_defaults({
		"id": "hornet", "name": "Apex Hornet", "series": "Hot hatch",
		"desc": "Hot hatch · turbo four · 320 hp · 1320 kg · front-wheel drive · 255 km/h",
		"color": Color(0.95, 0.95, 0.97),
		"mass": 1320.0, "power": 238000.0, "max_drive_force": 8600.0,
		"drag": 0.64, "downforce": 0.32, "downforce_balance": 0.0, "drive_front": 1.0,
		"brake_base": 10.8, "brake_max": 11.8,
		"wheel_front_z": 1.3, "wheel_rear_z": -1.28, "track_front": 0.79, "track_rear": 0.78,
		"radius_front": 0.33, "radius_rear": 0.33, "tyre_width_front": 0.24, "tyre_width_rear": 0.23,
		"grip_front": 2.0, "grip_rear": 1.95,
		"com": Vector3(0, -0.12, 0.25),
		"susp_hz": 2.4, "susp_damping": 0.6, "arb_front": 0.55, "arb_rear": 0.65, "brake_bias": 0.64,
		"collision": [[Vector3(1.8, 0.6, 4.1), Vector3(0, 0.0, 0)], [Vector3(1.35, 0.45, 2.3), Vector3(0, 0.5, -0.25)]],
		"redline": 7000.0, "idle_rpm": 900.0, "peak_rpm": 6000.0, "top_kmh": 255.0, "first_kmh": 70.0,
		"gear_count": 6, "shift_time": 0.1,
		"cylinders": 4, "engine_base_hz": 170.0, "engine_tone": "i4",
		"chase_dist": 5.6, "chase_height": 1.9,
		"shape": {
			"body": [[2.02, -0.12, 0.78, 0.14, 2.6], [1.8, -0.05, 0.87, 0.22, 3.0], [1.4, 0.0, 0.9, 0.26, 3.4],
				[0.9, 0.0, 0.9, 0.27, 3.4], [0.3, 0.0, 0.89, 0.27, 3.4], [-0.3, 0.02, 0.89, 0.28, 3.4],
				[-0.9, 0.03, 0.9, 0.28, 3.4], [-1.45, 0.03, 0.89, 0.27, 3.2], [-1.85, 0.02, 0.84, 0.24, 3.0], [-2.0, 0.01, 0.78, 0.21, 2.8]],
			"cabin": [[1.1, 0.33, 0.62, 0.02, 2.4], [0.75, 0.56, 0.66, 0.2, 2.6], [0.2, 0.7, 0.66, 0.26, 2.6],
				[-0.45, 0.72, 0.65, 0.26, 2.6], [-1.1, 0.7, 0.63, 0.25, 2.6], [-1.62, 0.66, 0.6, 0.22, 2.4], [-1.88, 0.42, 0.56, 0.02, 2.4]],
			"headlights": [Vector3(0.56, 0.06, 1.92)], "light_size": Vector3(0.22, 0.06, 0.08),
			"tails": [Vector3(0.6, 0.0, 0.0)], "tail_bar": true,
		},
	})
