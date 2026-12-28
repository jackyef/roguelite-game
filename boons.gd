extends RefCounted

# Description, rank effect, color, optional prerequisite.
const FIRE := Color("ff945f")
const ICE := Color("77ceff")
const BIO := Color("94ec75")
const GOLD := Color("ffda72")
const ARC := Color("c2a2ff")
const RED := Color("ff789a")
const JADE := Color("59efcf")
const SHAPES := ["Crossfire","Moonwake","Chain Lightning","Echo","Backshot","Pinwheel"]
const DATA := {
	"Chain Lightning":["Hits jump between foes","2 jumps per rank · −25% each",JADE],
	"Crossfire":["Add angled attacks","Side attacks deal 70% damage",GOLD],
	"Moonwake":["Launch a piercing crescent","60% damage · 7 extra range",ARC],
	"Echo":["Repeat the entire volley","Every 4th / 3rd / 2nd attack",ARC],
	"Backshot":["Also attack behind you","40% power per rank",GOLD],
	"Pinwheel":["Fire a rotating extra attack","35% power per rank",RED],
	"Burn":["Scorch targets for 2 seconds","10 damage per tick per rank",FIRE],
	"Bleed":["Wounds hurt as foes move","14 damage per unit per rank",RED],
	"Poison":["Stack venom for 4 seconds","5 per tick per rank · 5 stacks",BIO],
	"Freeze":["Stop a foe on first hit","0.5s per rank · 3s cooldown",ICE],
	"Slow":["Chill enemies for 3 seconds","−25% speed per rank",ICE],
	"Wildfire":["Burning kills ignite neighbors","Spread radius +2 per rank",FIRE,"Burn"],
	"Contagion":["Dead hosts pass on venom","Spread radius +2 per rank",BIO,"Poison"],
	"Rupture":["Bleeding foes burst on death","45 wave damage per rank",RED,"Bleed"],
	"Shatter":["Frozen kills release a wave","80 wave damage per rank",ICE,"Freeze"],
	"Thermal Shock":["Burn a frozen foe to explode","90 damage per rank · thaw",FIRE,"Burn"],
	"Aftershock":["Kills release a shockwave","65 damage per rank",FIRE],
	"Discharge":["XP pickups pulse around you","35 damage per rank",JADE],
	"Gravity Well":["Shockwaves pull foes inward","+1 pull range per rank",ARC,"wave"],
	"Conductor":["Waves zap the nearest foe","45 damage per rank",GOLD,"wave"],
	"Backlash":["Pulse when you take damage","120 damage per rank",RED],
	"Resonance":["Waves strike twice","Repeat at 30% per rank",ARC,"wave"],
	"Blast Radius":["Widen all shockwaves","+30% radius per rank",FIRE,"wave"],
	"Overdrive":["XP speeds up your attacks","+30% rate per rank for 3s",RED],
	"Magnet":["Draw XP from farther away","+2 range per rank",ICE],
	"Power":["Strengthen weapon hits","+25% damage per rank",FIRE],
	"Haste":["Attack more frequently","+20% fire rate per rank",GOLD],
	"Fleet":["Move faster","+15% speed per rank",JADE],
	"Reach":["Extend melee and bolts","+25% range per rank",ICE],
	"Velocity":["Accelerate shots and blades","+35% speed per rank",ICE,"flight"],
	"Heavy Metal":["Bigger hits, slower attacks","+65% power · −12% rate",GOLD],
	"Critical":["Chance of double damage","+15% chance per rank",RED],
	"Execute":["Finish wounded targets","Below 12% HP per rank",RED],
	"Momentum":["Moving boosts weapon hits","+30% at full speed per rank",JADE],
	"Point Blank":["Amplify hits within 3 units","+35% damage per rank",FIRE],
	"Sniper":["Amplify hits beyond 5 units","+45% damage per rank",ICE,"flight"],
	"Siphon":["Recover 1 HP on a kill","Every 24 / 16 / 8 kills",BIO],
	"Static Field":["Pulse every few attacks","Every 6th / 5th / 4th · 60",GOLD],
	"Frostbite":["Chilled foes take more damage","+35% per rank while slowed",ICE,"Slow"]
}
const WAVES := {"Aftershock":65,"Discharge":35,"Rupture":45,"Shatter":80,"Thermal Shock":90,"Backlash":120,"Static Field":60}
const ELEMENTS := ["Burn","Bleed","Poison","Freeze","Slow"]

static func available(id: String, ranks: Dictionary, melee: bool) -> bool:
	if ranks.get(id,0) >= 3:
		return false
	var entry: Array = DATA[id]
	if entry.size()==3:
		return true
	match entry[3]:
		"wave": return WAVES.keys().any(func(key): return ranks.has(key))
		"flight": return not melee or ranks.has("Moonwake")
	if id=="Thermal Shock" and not ranks.has("Freeze"):
		return false
	return ranks.has(entry[3])
