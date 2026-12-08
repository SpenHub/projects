class_name Data
## Tuning tables. Add a row to add content.

# accel = push strength, top = max speed, jump = pop, hp = health
const CHARACTERS := [
	{"id": "rookie", "skill": "dash", "name": "Rookie", "desc": "Good at everything", "accel": 18.0, "top": 22.0, "jump": 9.5, "hp": 100.0, "color": Color("d99a4e")},
	{"id": "doctor", "skill": "heal", "name": "The Doctor", "desc": "Slow, huge pop. Banking a combo heals you.", "accel": 16.0, "top": 21.0, "jump": 12.0, "hp": 130.0, "color": Color("8fb8c9")},
	{"id": "bomber", "skill": "bomb", "name": "Bomber", "desc": "Fragile. Up to +40% damage at high speed.", "accel": 25.0, "top": 27.0, "jump": 9.0, "hp": 100.0, "color": Color("c95d5a")},
	{"id": "grom", "skill": "dash", "name": "Grom", "desc": "Small. 60% more time to link tricks.", "accel": 20.0, "top": 21.0, "jump": 9.0, "hp": 80.0, "color": Color("a8b85a"),
		"unlock": {"best": "combo", "n": 5000, "text": "Bank a 5000-point combo"}},
	{"id": "vic", "skill": "rocket", "name": "Vert Vic", "desc": "+60% damage in the air, -15% on the ground", "accel": 17.0, "top": 23.0, "jump": 11.0, "hp": 95.0, "color": Color("7d6fa3"),
		"unlock": {"best": "airs", "n": 10, "text": "Do 10 bowl airs in one run"}},
	{"id": "ghost", "skill": "phase", "name": "Rail Ghost", "desc": "Grinds are easy to balance. Manuals are not.", "accel": 18.0, "top": 23.0, "jump": 10.0, "hp": 90.0, "color": Color("d8d3c4"),
		"unlock": {"best": "grind", "n": 45, "text": "Grind for 45 seconds in one run"}},
	{"id": "gambler", "skill": "gamble", "name": "Gambler", "desc": "+30% luck, chests cost 25% less", "accel": 17.0, "top": 21.0, "jump": 9.5, "hp": 75.0, "color": Color("5f8f6b"),
		"unlock": {"best": "chests", "n": 12, "text": "Open 12 chests in one run"}},
]
const SKILLS := {
	"dash": {"name": "Power Push", "desc": "Burst forward, untouchable", "cooldown": 6.0},
	"heal": {"name": "House Call", "desc": "Heal 20% and freeze nearby enemies", "cooldown": 16.0},
	"bomb": {"name": "Big Bang", "desc": "A huge blast around you", "cooldown": 10.0},
	"rocket": {"name": "Super Pop", "desc": "Launch straight up, from anywhere", "cooldown": 8.0},
	"phase": {"name": "Ghost Out", "desc": "Nothing can touch you for 3 seconds", "cooldown": 14.0},
	"gamble": {"name": "Roll the Dice", "desc": "A random other skill", "cooldown": 8.0},
}
# Multipliers on the character. wobble: higher = harder to balance.
const BOARDS := [
	{"id": "popsicle", "name": "Popsicle", "desc": "Standard street deck", "speed": 1.0, "jump": 1.0, "hp": 1.0, "wobble": 1.0, "turn": 1.0},
	{"id": "penny_board", "name": "Penny", "desc": "Faster, but brittle", "speed": 1.25, "jump": 0.9, "hp": 0.6, "wobble": 1.3, "turn": 1.2},
	{"id": "longboard", "name": "Longboard", "desc": "Easy manuals, wide turns", "speed": 1.1, "jump": 0.8, "hp": 1.25, "wobble": 0.55, "turn": 0.7},
	{"id": "cruiser", "name": "Cruiser", "desc": "Pick things up from 60% further away", "speed": 1.05, "jump": 0.95, "hp": 1.0, "wobble": 0.9, "turn": 1.0, "unlock": {"cost": 60}},
	{"id": "mystery", "name": "Mystery Deck", "desc": "Start with a random uncommon item", "speed": 1.0, "jump": 1.0, "hp": 0.9, "wobble": 1.1, "turn": 1.0, "unlock": {"cost": 150}},
	{"id": "cracked", "name": "Cracked Deck", "desc": "+50% damage, but bails hurt 3x", "speed": 1.0, "jump": 1.05, "hp": 1.0, "wobble": 1.2, "turn": 1.05, "unlock": {"win": "normal", "text": "Win on Normal"}},
]
# Multipliers on the enemies, and on the coins you earn.
## Run mods, like Artifacts in Risk of Rain 2. Harder ones pay more coins.
const MODS := [
	{"id": "swarm", "name": "Swarm", "desc": "Twice the enemies, half the health. +20% coins", "coins": 0.2, "unlock": {"win": "normal", "text": "Win on Normal"}},
	{"id": "fragile", "name": "Fragile", "desc": "You deal and take triple damage. +30% coins", "coins": 0.3, "unlock": {"win": "normal", "text": "Win on Normal"}},
	{"id": "moon", "name": "Moon Gravity", "desc": "Float through the air. No bonus coins", "coins": 0.0, "unlock": {"win": "normal", "text": "Win on Normal"}},
	{"id": "kin", "name": "Kin", "desc": "Only one kind of enemy each stage. +10% coins", "coins": 0.1, "unlock": {"win": "normal", "text": "Win on Normal"}},
]

const DIFFICULTIES := [
	{"id": "normal", "name": "Normal", "desc": "The way it was meant to be", "hp": 1.0, "damage": 1.0, "spawn": 1.0, "coins": 1.0},
	{"id": "chill", "name": "Chill", "desc": "Weaker enemies, fewer coins", "hp": 0.75, "damage": 0.7, "spawn": 0.8, "coins": 0.7},
	{"id": "gnarly", "name": "Gnarly", "desc": "Tougher, meaner, more of them", "hp": 2.0, "damage": 1.9, "spawn": 1.3, "coins": 1.5, "unlock": {"win": "normal", "text": "Win on Normal"}},
	{"id": "pro", "name": "Pro", "desc": "Good luck", "hp": 2.6, "damage": 2.2, "spawn": 1.5, "coins": 2.2, "unlock": {"win": "gnarly", "text": "Win on Gnarly"}},
]
# from = seconds into the run before it can appear
const ENEMIES := [
	{"id": "grunt", "from": 0.0, "weight": 10.0, "hp": 1.0, "speed": [6.0, 11.0], "damage": 8.0, "scale": 1.0, "color": Color("8fae5d")},
	{"id": "rusher", "from": 45.0, "weight": 4.0, "hp": 0.8, "speed": [8.0, 10.0], "damage": 14.0, "scale": 0.9, "color": Color("d98a4b")},
	{"id": "spitter", "from": 90.0, "weight": 3.0, "hp": 0.7, "speed": [6.0, 8.0], "damage": 6.0, "scale": 1.0, "color": Color("9a6fa8")},
	{"id": "flyer", "from": 150.0, "weight": 3.0, "hp": 0.6, "speed": [9.0, 12.0], "damage": 7.0, "scale": 0.8, "color": Color("5f9fb0")},
	{"id": "bouncer", "from": 210.0, "weight": 2.0, "hp": 5.0, "speed": [5.0, 6.5], "damage": 18.0, "scale": 1.6, "color": Color("7a4f4a")},
]
const ELITES := [
	{"id": "fast", "color": Color("4d8fd6")},
	{"id": "regen", "color": Color("e8c547")},
	{"id": "volatile", "color": Color("d9483b")},
]
const BOSSES := ["THE SECURITY GUARD", "THE PARK RANGER", "THE CITY PLANNER"]
const FINAL_BOSS := "THE LANDLORD"
const BOSS_AT := 130.0 # seconds into each stage
# start = [position, heading]
const STAGES := [
	{"id": "marseille", "name": "Marseille", "start": [Vector3(0, 3.1, 90), 0.0], "exit": Vector3(0, 0, -88),
		"sky": Color("6fa3b5"), "haze": Color("f3d3a6"), "sun": Color("ffdcae"), "grass": Color("8b9a5b"), "rock": Color("b08d57")},
	{"id": "hilltown", "name": "Hill Town", "start": [Vector3(0, 8.1, -88), PI], "exit": Vector3(0, 0, 90),
		"sky": Color("c98a6b"), "haze": Color("f0b98d"), "sun": Color("ffc48a"), "grass": Color("a3874f"), "rock": Color("8f5f45")},
	{"id": "quarry", "name": "The Quarry", "start": [Vector3(0, 3.1, 90), 0.0], "exit": Vector3(0, 0, -80),
		"sky": Color("5c6f8c"), "haze": Color("c9b8c4"), "sun": Color("e8d5dc"), "grass": Color("6f7a72"), "rock": Color("8a8494")},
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

# Saved per player. The first option is the default.
const SETTINGS := [
	{"id": "music", "name": "Music", "options": ["70%", "100%", "0%", "35%"], "values": [0.7, 1.0, 0.0, 0.35]},
	{"id": "sfx", "name": "Sounds", "options": ["70%", "100%", "0%", "35%"], "values": [0.7, 1.0, 0.0, 0.35]},
	{"id": "screen", "name": "Window", "options": ["Windowed", "Fullscreen"], "values": [0, 1]},
	{"id": "shake", "name": "Screen shake", "options": ["On", "Half", "Off"], "values": [1.0, 0.5, 0.0]},
	{"id": "flash", "name": "Red flash", "options": ["On", "Off"], "values": [1.0, 0.0]},
	{"id": "rumble", "name": "Rumble", "options": ["On", "Off"], "values": [1.0, 0.0]},
	{"id": "balance", "name": "Balance help", "options": ["Off", "Some", "Lots"], "values": [1.0, 0.65, 0.35]},
]
const ACHIEVEMENTS := [
	{"id": "ACH_COMBO_5K", "name": "Link It Up", "unlock": {"best": "combo", "n": 5000, "text": "Bank a 5000-point combo"}},
	{"id": "ACH_COMBO_100K", "name": "Combo Artist", "unlock": {"best": "combo", "n": 100000, "text": "Bank a 100000-point combo"}},
	{"id": "ACH_KILLS_1000", "name": "Crowd Control", "unlock": {"total": "kills", "n": 1000, "text": "Defeat 1000 enemies"}},
	{"id": "ACH_AIRS_100", "name": "Local Legend", "unlock": {"total": "airs", "n": 100, "text": "Do 100 bowl airs"}},
	{"id": "ACH_GRIND_300", "name": "Wax Addict", "unlock": {"total": "grind", "n": 300, "text": "Grind for 300 seconds"}},
	{"id": "ACH_CHESTS_100", "name": "Finders Keepers", "unlock": {"total": "chests", "n": 100, "text": "Open 100 chests"}},
	{"id": "ACH_STAGES_6", "name": "Road Trip", "unlock": {"best": "stages", "n": 6, "text": "Leave 6 stages in one run"}},
	{"id": "ACH_BOSSES_10", "name": "Eviction Notice", "unlock": {"total": "bosses", "n": 10, "text": "Defeat 10 bosses"}},
	{"id": "ACH_WIN", "name": "The Park Is Yours", "unlock": {"win": "normal", "text": "Win on Normal"}},
	{"id": "ACH_WIN_GNARLY", "name": "Gnarly", "unlock": {"win": "gnarly", "text": "Win on Gnarly"}},
	{"id": "ACH_WIN_PRO", "name": "Gone Pro", "unlock": {"win": "pro", "text": "Win on Pro"}},
]
