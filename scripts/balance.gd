class_name Balance
extends RefCounted
## Every number that decides how the game plays. Tweak these to change the feel.

enum Kind { HOUSE, SOLAR, CANNON }
## The shield card sits next to the buildings, but goes up at once and anywhere you like.
const SHIELD := 3

## cost = energy needed, time = seconds of work for a single builder.
const BUILDINGS := {
	Kind.HOUSE: {"name": "House", "noun": "house", "cost": 2, "time": 7.0, "info": "2 more builders"},
	Kind.SOLAR: {"name": "Solar", "noun": "solar panel", "cost": 4, "time": 8.0, "info": "energy fills up faster"},
	Kind.CANNON: {"name": "Cannon", "noun": "cannon", "cost": 5, "time": 12.0, "info": "one more shot each time you fire"},
}
const SHIELD_CARD := {"name": "Shield", "cost": 2, "info": "stops the next 2 shots that land on it"}

const PLANET_RADIUS := 3.0
const PLANET_HP := 100.0

## The clock. If both planets are equally healthy at the end, the next hit decides.
const MATCH_TIME := 180.0
const OVERTIME := 60.0
## With this much time left, energy, building, repairs and reloading speed up. Overtime stays fast.
## Shots keep their normal speed, so there is always time to raise a shield.
const RUSH_AT := 60.0
const RUSH_SPEED := 2.0

## The rift opens with this much time left. Its crystal breaks after this many hits from both sides together.
const RIFT_AT := 90.0
const CRYSTAL_HP := 8
## The super shot hits everything around it. A shield stops half the damage and saves the buildings.
const SUPER_DAMAGE := 16.0
const SUPER_SIZE := 0.5

const MAX_ENERGY := 10.0
const START_ENERGY := 6.0
const BASE_ENERGY_RATE := 0.5
const SOLAR_ENERGY_RATE := 0.07

const BASE_PEOPLE := 2
const PEOPLE_PER_HOUSE := 2
const BUILDERS_PER_SITE := 3
const WALK_SPEED := 0.55
## Seconds of work to get a knocked out building going again.
const REPAIR_TIME := 24.0

const SHOT_ENERGY := 1.0
const SHOT_DAMAGE := 2.5
const SHOT_FLIGHT_TIME := 3.2
## Time between two shots of the same volley, and how far they stray from where you aimed.
const SHOT_GAP := 0.14
const SHOT_SPREAD := 0.1
const RELOAD_TIME := 8.0
## How close a shot must land to knock out a building, in radians.
const HIT_SIZE := 0.24

const SHIELD_SIZE := 0.42
const SHIELD_TIME := 4.5
## A shield bursts after stopping this many shots, so a big volley still breaks through.
const SHIELD_SHOTS := 2

## The opponent. think = pause between two buildings, fire = how long it waits with loaded cannons,
## react = how fast a shield goes up, shield and smart = chance to defend and to aim at a building,
## rift = chance to go for the crystal.
const BOT := {
	"think": Vector2(2.0, 5.5), "fire": Vector2(1.0, 4.0), "react": Vector2(1.0, 2.6),
	"shield": 0.3, "smart": 0.45, "rift": 0.5,
}
const BOT_INCOME := 1.0


static func card(kind: int) -> Dictionary:
	return SHIELD_CARD if kind == SHIELD else BUILDINGS[kind]
