class_name GameData
extends RefCounted
## Every number and every card in the game lives in this file.
##
## This is the file to edit when you want to change how the game plays: how long
## an age is, what a farm costs, what a card does. Nothing in here runs any logic.
## Think of it as the game's config.
##
## All production numbers are PER MINUTE at normal (1x) speed.

# --- Map ---------------------------------------------------------------------

enum Terrain { GRASS, FERTILE, FOREST, HILL, WATER }

const TERRAIN_NAMES := {
	Terrain.GRASS: "Grass",
	Terrain.FERTILE: "Fertile soil",
	Terrain.FOREST: "Forest",
	Terrain.HILL: "Hills",
	Terrain.WATER: "Water",
}

const MAP_WIDTH := 16
const MAP_HEIGHT := 10
const TOWN_CELL := Vector2i(8, 5)

# --- Starting state ----------------------------------------------------------

const RESOURCES: Array[String] = ["food", "wood", "stone"]
const START_RESOURCES := { "food": 60.0, "wood": 100.0, "stone": 15.0 }
const START_PEOPLE := 6
const START_STABILITY := 75.0
const MAX_STABILITY := 100.0

# --- People ------------------------------------------------------------------

const FOOD_PER_PERSON := 3.0        ## eaten per minute (each age multiplies this, see AGES)
const SECONDS_PER_NEW_PERSON := 13.0
const HUNGER_STABILITY_LOSS := 25.0 ## stability lost per minute with no food
const HUNGER_SECONDS_PER_DEATH := 12.0

# --- Building rules ----------------------------------------------------------

const FERTILE_BONUS := 0.5          ## farms on fertile soil make 50% more
const COST_GROWTH := 0.18           ## each copy you own makes the next cost 18% more
const DEMOLISH_REFUND := 0.5

# --- Ages --------------------------------------------------------------------
# To make a run shorter, delete rows or lower "seconds".
#   seconds      how long the age lasts at 1x speed
#   investments  how many small picks you get during it
#   border       how far your land reaches from the town hall, in tiles
#   appetite     multiplies how much each person eats
#   unrest       stability lost every minute, which shrines can make up for
#   severity     stability lost if you are completely unprepared for the crisis
#   crises       the crisis is drawn at random from this list

const AGES: Array[Dictionary] = [
	{ "name": "Age of First Fields", "seconds": 300.0, "investments": 3, "border": 3.7,
		"appetite": 1.0, "unrest": 0.0, "severity": 45.0, "crises": ["famine"] },
	{ "name": "Age of Bronze", "seconds": 360.0, "investments": 4, "border": 4.6,
		"appetite": 1.1, "unrest": 1.5, "severity": 60.0, "crises": ["raid", "quake"] },
	{ "name": "Age of Iron", "seconds": 420.0, "investments": 4, "border": 5.6,
		"appetite": 1.2, "unrest": 3.0, "severity": 80.0, "crises": ["raid", "plague", "famine"] },
	{ "name": "Age of Kingdoms", "seconds": 480.0, "investments": 5, "border": 7.0,
		"appetite": 1.3, "unrest": 5.0, "severity": 100.0, "crises": ["raid", "plague", "quake", "famine"] },
	{ "name": "Age of Crowns", "seconds": 480.0, "investments": 5, "border": 99.0,
		"appetite": 1.4, "unrest": 7.0, "severity": 130.0, "crises": ["reckoning"] },
]

const CULTURE_PICK_AT := 6.0        ## seconds into each age

# --- Crises ------------------------------------------------------------------
# "needs" holds one number per age, in the same order as AGES.
# food, wood and stone are used up. defence and care are not.

const CRISIS_STRENGTH := 1.0        ## the difficulty dial: multiplies everything a crisis asks for
const CRISIS_REWARD := 8.0          ## stability gained for being fully prepared
const CRISIS_DEATHS := 0.35         ## share of people lost if completely unprepared

const CRISES := {
	"famine": { "name": "The Long Winter",
		"text": "Nothing will grow. You need food in store.",
		"needs": { "food": [130, 380, 720, 1200, 1560] } },
	"raid": { "name": "Raiders",
		"text": "Warbands are gathering. You need defence.",
		"needs": { "defence": [15, 80, 200, 380, 550] } },
	"quake": { "name": "Earthquake",
		"text": "The ground is shaking. You need wood and stone to rebuild.",
		"needs": { "wood": [70, 260, 520, 860, 1140], "stone": [35, 170, 370, 650, 900] } },
	"plague": { "name": "Plague",
		"text": "Sickness is spreading. You need care for the sick.",
		"needs": { "care": [10, 50, 120, 200, 280] } },
	"reckoning": { "name": "The Reckoning",
		"text": "War, hunger and sickness all at once. This is what you built for.",
		"needs": { "defence": [15, 60, 160, 300, 540], "food": [100, 300, 600, 960, 1320],
			"care": [10, 40, 70, 130, 220] } },
}

# --- Buildings ---------------------------------------------------------------
#   on         which terrain it can stand on
#   makes      production per minute when fully staffed
#   per_tile   extra production for each matching tile among the 8 around it
#   room       people it houses
#   storage    how much more of EACH resource you can hold
#   defence / care / stability   given when staffed
#   unlocked   false means a turning point card has to unlock it

const LAND := [Terrain.GRASS, Terrain.FERTILE]

const BUILDINGS := {
	"town": { "name": "Town Hall", "text": "The heart of your nation.",
		"cost": {}, "workers": 0, "on": LAND, "unlocked": false,
		"makes": { "food": 12.0, "wood": 8.0 }, "room": 6, "storage": 150 },
	"house": { "name": "House", "text": "Room for 4 more people.",
		"cost": { "wood": 20 }, "workers": 0, "on": LAND, "unlocked": true, "room": 4 },
	"farm": { "name": "Farm", "text": "Makes food. Best on fertile soil.",
		"cost": { "wood": 15 }, "workers": 2, "on": LAND, "unlocked": true,
		"makes": { "food": 20.0 } },
	"woodcutter": { "name": "Woodcutter", "text": "Makes wood for each forest tile around it, up to 4.",
		"cost": { "wood": 15 }, "workers": 2, "on": LAND, "unlocked": true,
		"per_tile": { "terrain": Terrain.FOREST, "resource": "wood", "each": 5.0, "max": 4 } },
	"quarry": { "name": "Quarry", "text": "Makes stone for each hill tile around it, up to 4.",
		"cost": { "wood": 25 }, "workers": 2, "on": LAND, "unlocked": true,
		"per_tile": { "terrain": Terrain.HILL, "resource": "stone", "each": 4.0, "max": 4 } },
	"storehouse": { "name": "Storehouse", "text": "Store 75 more of each resource.",
		"cost": { "wood": 25, "stone": 10 }, "workers": 0, "on": LAND, "unlocked": true, "storage": 75 },
	"tower": { "name": "Watchtower", "text": "Gives 10 defence.",
		"cost": { "wood": 15, "stone": 20 }, "workers": 1, "on": LAND, "unlocked": true, "defence": 10.0 },
	"shrine": { "name": "Shrine", "text": "Gives 10 care and slowly restores stability.",
		"cost": { "wood": 20, "stone": 20 }, "workers": 1, "on": LAND, "unlocked": true,
		"care": 10.0, "stability": 1.0 },
	# Unlocked by turning points
	"dock": { "name": "Fishing Dock", "text": "Makes food. Built on water beside land.",
		"cost": { "wood": 25 }, "workers": 1, "on": [Terrain.WATER], "unlocked": false,
		"makes": { "food": 24.0 } },
	"mine": { "name": "Mine", "text": "Makes stone. Built on hills.",
		"cost": { "wood": 35 }, "workers": 2, "on": [Terrain.HILL], "unlocked": false,
		"makes": { "stone": 24.0 } },
	"lodge": { "name": "Forest Lodge", "text": "Makes food and wood. Built in forest, which keeps growing.",
		"cost": { "wood": 25 }, "workers": 1, "on": [Terrain.FOREST], "unlocked": false,
		"makes": { "food": 12.0, "wood": 10.0 } },
	"market": { "name": "Market", "text": "Trades 20 of what you have most of for 18 of what you have least of, every minute.",
		"cost": { "wood": 40, "stone": 15 }, "workers": 1, "on": LAND, "unlocked": false,
		"trade": 20.0, "storage": 25 },
	"barracks": { "name": "Barracks", "text": "Gives 32 defence.",
		"cost": { "wood": 35, "stone": 35 }, "workers": 2, "on": LAND, "unlocked": false, "defence": 32.0 },
	"monument": { "name": "Monument", "text": "Restores stability, gives 12 care, and buildings around it make 20% more.",
		"cost": { "stone": 90 }, "workers": 0, "on": LAND, "unlocked": false,
		"stability": 2.0, "care": 12.0, "boost_all": 0.2 },
	"tenement": { "name": "Tenement", "text": "Room for 12 people, but it costs 0.5 stability a minute.",
		"cost": { "wood": 35, "stone": 20 }, "workers": 0, "on": LAND, "unlocked": false,
		"room": 12, "stability": -0.5 },
	"mill": { "name": "Windmill", "text": "Farms around it make 40% more.",
		"cost": { "wood": 40, "stone": 15 }, "workers": 1, "on": LAND, "unlocked": false,
		"boost_farm": 0.4 },
	"wall": { "name": "Wall", "text": "Gives 6 defence, and 3 more for each wall or tower around it. No workers.",
		"cost": { "stone": 25 }, "workers": 0, "on": LAND, "unlocked": false, "defence": 6.0 },
}

# --- Card effects ------------------------------------------------------------
# Every key a card's "effects" can use. 0.2 means +20% unless it says otherwise.

const EFFECT_KEYS := {
	"all_output": "everything every building makes",
	"food_output": "all food made", "wood_output": "all wood made", "stone_output": "all stone made",
	"farm_output": "food from farms",
	"eat": "how much people eat",
	"growth": "how fast new people arrive",
	"build_cost": "cost of all buildings",
	"defence": "total defence",
	"crisis_damage": "stability lost to a crisis",
	"stability_per_min": "stability per minute (a plain number)",
	"house_room": "people per house (a plain number)",
	"house_food": "food per minute from each house (a plain number)",
	"storage": "storage for each resource (a plain number)",
	"house_storage": "storage per house (a plain number)",
	"tower_defence": "defence per watchtower (a plain number)",
	"rock_defence": "defence per quarry or mine (a plain number)",
	"militia": "defence for every 5 people (a plain number)",
	"shrine_care": "care per shrine (a plain number)",
	"farm_near_farm": "farm output for each farm around it",
	"farm_near_water": "farm output when water is around it",
	"border": "how many tiles further your land reaches (a plain number)",
	"choices": "extra cards in each investment pick (a plain number)",
	"fewer_workers": "fewer workers per building, never below 1 (a plain number)",
	"loot": "at the end of each age, gain this share of your defence as each resource",
}

# --- Cultures: one per age ---------------------------------------------------
# "effects" last for this age only. "tradition" stays for the rest of the run.

const CULTURES := {
	"agrarian": { "name": "Agrarian", "text": "Farms make 40% more.\nDefence is 20% lower.",
		"effects": { "farm_output": 0.4, "defence": -0.2 },
		"tradition": { "farm_output": 0.1 }, "tradition_text": "Farms make 10% more" },
	"martial": { "name": "Martial", "text": "Defence is 50% higher.\nPeople eat 15% more.",
		"effects": { "defence": 0.5, "eat": 0.15 },
		"tradition": { "defence": 0.12 }, "tradition_text": "Defence is 12% higher" },
	"builders": { "name": "Master Builders", "text": "Buildings cost 30% less.\nNew people arrive 25% slower.",
		"effects": { "build_cost": -0.3, "growth": -0.25 },
		"tradition": { "build_cost": -0.08 }, "tradition_text": "Buildings cost 8% less" },
	"devout": { "name": "Devout", "text": "Gain 4 stability a minute.\nBuildings make 10% less.",
		"effects": { "stability_per_min": 4.0, "all_output": -0.1 },
		"tradition": { "stability_per_min": 0.7 }, "tradition_text": "Gain 0.7 stability a minute" },
	"welcoming": { "name": "Welcoming", "text": "New people arrive twice as fast, and houses hold 1 more.\nPeople eat 15% more.",
		"effects": { "growth": 1.0, "house_room": 1, "eat": 0.15 },
		"tradition": { "growth": 0.25 }, "tradition_text": "New people arrive 25% faster" },
	"frugal": { "name": "Frugal", "text": "People eat 25% less.\nNew people arrive 40% slower.",
		"effects": { "eat": -0.25, "growth": -0.4 },
		"tradition": { "eat": -0.06 }, "tradition_text": "People eat 6% less" },
	"industrious": { "name": "Industrious", "text": "Make 45% more wood and stone.\nLose 2 stability a minute.",
		"effects": { "wood_output": 0.45, "stone_output": 0.45, "stability_per_min": -2.0 },
		"tradition": { "wood_output": 0.1, "stone_output": 0.1 }, "tradition_text": "Make 10% more wood and stone" },
	"curious": { "name": "Curious", "text": "Investments show 2 more cards to choose from.\nBuildings make 10% less.",
		"effects": { "choices": 2, "all_output": -0.1 },
		"tradition": { "all_output": 0.05 }, "tradition_text": "Buildings make 5% more" },
}

# --- Investments: small picks during an age ----------------------------------
#   gain   given straight away. Resource gains grow with each age, and {food} in
#          the text is replaced by the real number.
#   free   free copies of a building
#   max    how many times you can take it in one run (default 1)
#   needs  only offered once this building is available

const GAIN_GROWTH_PER_AGE := 0.6

const INVESTMENTS := {
	"stock_food": { "name": "Full Baskets", "group": "Stockpile", "text": "Gain {food} food now.",
		"gain": { "food": 60 }, "max": 99 },
	"stock_wood": { "name": "Timber Convoy", "group": "Stockpile", "text": "Gain {wood} wood now.",
		"gain": { "wood": 55 }, "max": 99 },
	"stock_stone": { "name": "Cut Stone", "group": "Stockpile", "text": "Gain {stone} stone now.",
		"gain": { "stone": 40 }, "max": 99 },
	"festival": { "name": "Great Festival", "group": "People", "text": "Gain 15 stability now.",
		"gain": { "stability": 15 }, "max": 99 },
	"migrants": { "name": "Travellers Settle", "group": "People", "text": "4 people join you now, even without room.",
		"gain": { "people": 4 }, "max": 3 },
	"ploughs": { "name": "Better Ploughs", "group": "Food", "text": "Farms make 20% more.",
		"effects": { "farm_output": 0.2 }, "max": 3 },
	"rotation": { "name": "Crop Rotation", "group": "Food", "text": "Farms make 8% more for each farm around them.",
		"effects": { "farm_near_farm": 0.08 }, "max": 2 },
	"gardens": { "name": "Kitchen Gardens", "group": "Food", "text": "Each house makes 3 food a minute.",
		"effects": { "house_food": 3.0 }, "max": 2 },
	"rations": { "name": "Careful Rations", "group": "Food", "text": "People eat 10% less.",
		"effects": { "eat": -0.1 }, "max": 3 },
	"axes": { "name": "Sharper Axes", "group": "Wood", "text": "Make 25% more wood.",
		"effects": { "wood_output": 0.25 }, "max": 3 },
	"picks": { "name": "Better Picks", "group": "Stone", "text": "Make 30% more stone.",
		"effects": { "stone_output": 0.3 }, "max": 3 },
	"big_houses": { "name": "Bigger Homes", "group": "People", "text": "Each house holds 1 more person.",
		"effects": { "house_room": 1 }, "max": 2 },
	"midwives": { "name": "Midwives", "group": "People", "text": "New people arrive 40% faster.",
		"effects": { "growth": 0.4 }, "max": 2 },
	"cellars": { "name": "Deep Cellars", "group": "Storage", "text": "Store 80 more of each resource.",
		"effects": { "storage": 80 }, "max": 3 },
	"pantries": { "name": "Pantries", "group": "Storage", "text": "Each house stores 12 more of each resource.",
		"effects": { "house_storage": 12 }, "max": 2 },
	"arrow_slits": { "name": "Arrow Slits", "group": "Defence", "text": "Each watchtower gives 5 more defence.",
		"effects": { "tower_defence": 5 }, "max": 2 },
	"militia": { "name": "Militia", "group": "Defence", "text": "Gain 3 defence for every 5 people.",
		"effects": { "militia": 3 }, "max": 2 },
	"rock_forts": { "name": "Rock Forts", "group": "Defence", "text": "Each quarry or mine gives 7 defence.",
		"effects": { "rock_defence": 7 }, "max": 2 },
	"herbs": { "name": "Herb Gardens", "group": "Care", "text": "Each shrine gives 5 more care.",
		"effects": { "shrine_care": 5 }, "max": 2 },
	"surveyors": { "name": "Surveyors", "group": "Land", "text": "Your land reaches 1 tile further.",
		"effects": { "border": 1 }, "max": 2 },
	"carpenters": { "name": "Carpenters", "group": "Building", "text": "Buildings cost 10% less.",
		"effects": { "build_cost": -0.1 }, "max": 3 },
	"free_farms": { "name": "Farming Charter", "group": "Building", "text": "Your next 2 farms are free.",
		"free": { "farm": 2 }, "max": 3 },
	"free_houses": { "name": "Housing Charter", "group": "Building", "text": "Your next 2 houses are free.",
		"free": { "house": 2 }, "max": 3 },
	"free_towers": { "name": "Border Charter", "group": "Building", "text": "Your next 2 watchtowers are free.",
		"free": { "tower": 2 }, "max": 3 },
	"free_shrine": { "name": "Holy Charter", "group": "Building", "text": "Your next 2 shrines are free.",
		"free": { "shrine": 2 }, "max": 2 },
}

# --- Turning points: the big pick between ages -------------------------------
# These change the rules for the rest of the run.
#   unlocks  a building you can now place
#   closes   turning points you can no longer be offered

const TURNING_POINTS := {
	"river": { "name": "River Kingdom", "unlocks": "dock", "closes": ["mountain", "forest"],
		"text": "Farms with water around them make 40% more.",
		"effects": { "farm_near_water": 0.4 } },
	"mountain": { "name": "Mountain Hold", "unlocks": "mine", "closes": ["river", "forest"],
		"text": "Quarries and mines each give 8 defence. Farms make 10% less.",
		"effects": { "rock_defence": 8, "farm_output": -0.1 } },
	"forest": { "name": "Forest Realm", "unlocks": "lodge", "closes": ["river", "mountain"],
		"text": "Make 25% more wood. Make 15% less stone.",
		"effects": { "wood_output": 0.25, "stone_output": -0.15 } },
	"trade": { "name": "Trade Republic", "unlocks": "market", "closes": ["warriors"],
		"text": "Buildings cost 15% less. Defence is 15% lower.",
		"effects": { "build_cost": -0.15, "defence": -0.15 } },
	"warriors": { "name": "Warrior Kings", "unlocks": "barracks", "closes": ["trade"],
		"text": "At the end of each age, plunder food, wood and stone equal to your defence. Lose 1 stability a minute.",
		"effects": { "loot": 1.0, "stability_per_min": -1.0 } },
	"monuments": { "name": "Eternal Monuments", "unlocks": "monument", "closes": [],
		"text": "Make 20% more stone. New people arrive 20% slower.",
		"effects": { "stone_output": 0.2, "growth": -0.2 } },
	"great_city": { "name": "The Great City", "unlocks": "tenement", "closes": ["skilled"],
		"text": "New people arrive 50% faster.",
		"effects": { "growth": 0.5 } },
	"skilled": { "name": "Few but Skilled", "unlocks": "", "closes": ["great_city"],
		"text": "Every building needs 1 less worker, down to 1. Houses hold 1 less person.",
		"effects": { "fewer_workers": 1, "house_room": -1 } },
	"windmills": { "name": "Age of Windmills", "unlocks": "mill", "closes": [],
		"text": "Store 50 more of each resource.",
		"effects": { "storage": 50 } },
	"walls": { "name": "The Great Wall", "unlocks": "wall", "closes": [],
		"text": "Crises cost 20% less stability. Your land reaches 1 tile less.",
		"effects": { "crisis_damage": -0.2, "border": -1 } },
}
