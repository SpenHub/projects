class_name Data
## Tuning tables. Add a row to add content.

# accel = push strength, top = max speed, jump = pop, hp = health
const CHARACTERS := [
	{"name": "Rookie", "desc": "Good at everything", "accel": 18.0, "top": 22.0, "jump": 9.5, "hp": 100.0, "color": Color("ffb347")},
	{"name": "The Doctor", "desc": "Slow push, huge pop, for your health", "accel": 14.0, "top": 19.0, "jump": 12.0, "hp": 130.0, "color": Color("8fd3ff")},
	{"name": "Bomber", "desc": "Fast and fragile", "accel": 25.0, "top": 27.0, "jump": 8.5, "hp": 70.0, "color": Color("ff5d7a")},
]
# Multipliers on the character. wobble: higher = harder to balance.
const BOARDS := [
	{"name": "Popsicle", "desc": "Standard street deck", "speed": 1.0, "jump": 1.0, "hp": 1.0, "wobble": 1.0, "turn": 1.0},
	{"name": "Penny", "desc": "Faster, but brittle", "speed": 1.25, "jump": 0.9, "hp": 0.6, "wobble": 1.3, "turn": 1.2},
	{"name": "Longboard", "desc": "Easy manuals, wide turns", "speed": 1.1, "jump": 0.8, "hp": 1.25, "wobble": 0.55, "turn": 0.7},
]
# Upgrade quality. Luck makes the later rows likelier.
const RARITY := [
	{"name": "Common", "power": 1.0, "weight": 60.0, "color": Color("f2f2f2")},
	{"name": "Uncommon", "power": 1.5, "weight": 28.0, "color": Color("58d68d")},
	{"name": "Rare", "power": 2.0, "weight": 10.0, "color": Color("6bb5ff")},
	{"name": "Legendary", "power": 3.0, "weight": 2.0, "color": Color("ff5d5d")},
]
const UPGRADES := [
	{"id": "damage", "name": "Hard Wheels", "desc": "+%d%% damage", "amt": 20},
	{"id": "rate", "name": "Fresh Bearings", "desc": "+%d%% fire rate", "amt": 15},
	{"id": "multi", "name": "Double Set", "desc": "+%d projectile", "amt": 1},
	{"id": "top", "name": "Wax", "desc": "+%d%% top speed", "amt": 5},
	{"id": "jump", "name": "Stiff Tail", "desc": "+%d%% jump height", "amt": 15},
	{"id": "balance", "name": "Core Strength", "desc": "-%d%% wobble", "amt": 15},
	{"id": "combo", "name": "Show-off", "desc": "+%d%% combo damage bonus", "amt": 20},
	{"id": "tough", "name": "Rubber Bones", "desc": "Bails hurt less, crooked landings are safer (+%d)", "amt": 1},
	{"id": "legs", "name": "Strong Legs", "desc": "+%d%% flip speed", "amt": 20},
	{"id": "spin", "name": "Loose Hips", "desc": "+%d%% air spin speed", "amt": 15},
	{"id": "hp", "name": "Knee Pads", "desc": "+%d max HP, and heal that much", "amt": 25},
	{"id": "luck", "name": "Lucky Socks", "desc": "+%d%% luck", "amt": 10},
	{"id": "crit", "name": "Sharp Edges", "desc": "+%d%% crit chance", "amt": 6},
	{"id": "critdmg", "name": "Heavy Trucks", "desc": "+%d%% crit damage", "amt": 25},
	{"id": "armor", "name": "Helmet", "desc": "+%d armor (less damage taken)", "amt": 8},
	{"id": "regen", "name": "Orange Slices", "desc": "Heal %d HP every 10 seconds", "amt": 5},
	{"id": "pickup", "name": "Long Arms", "desc": "+%d%% pickup reach", "amt": 25},
	{"id": "cash", "name": "Sponsorship", "desc": "+%d%% cash", "amt": 20},
	{"id": "xp", "name": "Skate Camp", "desc": "+%d%% XP", "amt": 12},
	{"id": "range", "name": "Far Sight", "desc": "+%d%% shooting range", "amt": 15},
	{"id": "knock", "name": "Shoulder Check", "desc": "+%d%% knockback", "amt": 30},
	{"id": "hype", "name": "Crowd Noise", "desc": "Hype lasts %d%% longer", "amt": 30},
	{"id": "points", "name": "Style", "desc": "+%d%% trick points", "amt": 12},
	{"id": "blast", "name": "Big Finish", "desc": "+%d%% combo blast damage and size", "amt": 15},
	{"id": "airdmg", "name": "Air Assault", "desc": "+%d%% damage in the air", "amt": 25},
	{"id": "grinddmg", "name": "Sparks", "desc": "+%d%% damage while grinding", "amt": 30},
	{"id": "manualdmg", "name": "Nose Job", "desc": "+%d%% damage in a manual", "amt": 25},
	{"id": "grace", "name": "Smooth Link", "desc": "+%d%% time to continue a combo", "amt": 20},
	{"id": "discount", "name": "Smooth Talker", "desc": "Floating items need a %d%% smaller combo", "amt": 7},
	{"id": "turn", "name": "Loose Trucks", "desc": "+%d%% turning", "amt": 10},
	{"id": "boss", "name": "Giant Slayer", "desc": "+%d%% boss damage", "amt": 25},
	{"id": "float", "name": "Hang Time", "desc": "Fall %d%% slower", "amt": 6},
]
