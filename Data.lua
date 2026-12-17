local _, ns = ...

ns.FAMILIES = { "Imp", "Voidwalker", "Succubus", "Incubus", "Felhunter" }

ns.FAMILY_LABELS = {
	Imp = "Imp",
	Voidwalker = "Voidwalker",
	Succubus = "Succubus",
	Incubus = "Incubus",
	Felhunter = "Felhunter",
}

ns.SUMMON_SPELLS = {
	Imp = 688,
	Voidwalker = 697,
	Succubus = 712,
	Incubus = 713,
	Felhunter = 691,
}

ns.SUMMON_TO_FAMILY = {}
for family, spellId in pairs(ns.SUMMON_SPELLS) do
	ns.SUMMON_TO_FAMILY[spellId] = family
end

ns.PET_NPC_IDS = {
	[416] = "Imp",
	[1860] = "Voidwalker",
	[1863] = "Succubus",
	[185317] = "Incubus",
	[417] = "Felhunter",
}

-- Grimoires sold by Demon Trainers in WoW: Forever (1.60.1):
-- { level, itemId, spellId, baseCostCopper, family, ability, fallbackName, fallbackRank }
-- "Sayaad" grimoires teach both Succubus and Incubus (one copy needed per demon).
local RAW_GRIMOIRES = {
	{ 4,  16321, 6307,  100,   "Imp",        "BloodPact",          "Blood Pact",          "Rank 1" },
	{ 8,  16302, 7799,  100,   "Imp",        "Firebolt",           "Firebolt",            "Rank 2" },
	{ 12, 16331, 4511,  600,   "Imp",        "PhaseShift",         "Phase Shift",         nil },
	{ 14, 16322, 7804,  900,   "Imp",        "BloodPact",          "Blood Pact",          "Rank 2" },
	{ 14, 16326, 2947,  900,   "Imp",        "FireShield",         "Fire Shield",         "Rank 1" },
	{ 16, 16351, 7812,  1200,  "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 1" },
	{ 18, 16316, 7800,  1500,  "Imp",        "Firebolt",           "Firebolt",            "Rank 3" },
	{ 18, 16357, 17767, 1500,  "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 1" },
	{ 20, 16346, 7809,  2000,  "Voidwalker", "Torment",            "Torment",             "Rank 2" },
	{ 22, 16375, 6360,  2500,  "Sayaad",     "SoothingKiss",       "Soothing Kiss",       "Rank 1" },
	{ 24, 16327, 8316,  3000,  "Imp",        "FireShield",         "Fire Shield",         "Rank 2" },
	{ 24, 16352, 19438, 3000,  "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 2" },
	{ 24, 16363, 17735, 3000,  "Voidwalker", "Suffering",          "Suffering",           "Rank 1" },
	{ 26, 16323, 7805,  4000,  "Imp",        "BloodPact",          "Blood Pact",          "Rank 3" },
	{ 26, 16358, 17850, 4000,  "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 2" },
	{ 26, 16379, 6358,  4000,  "Sayaad",     "Seduction",          "Seduction",           nil },
	{ 28, 16317, 7801,  5000,  "Imp",        "Firebolt",           "Firebolt",            "Rank 4" },
	{ 28, 16368, 7815,  5000,  "Sayaad",     "LashOfPain",         "Lash of Pain",        "Rank 2" },
	{ 30, 16347, 7810,  6000,  "Voidwalker", "Torment",            "Torment",             "Rank 3" },
	{ 32, 16353, 19440, 7000,  "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 3" },
	{ 32, 16380, 7870,  7000,  "Sayaad",     "LesserInvisibility", "Lesser Invisibility", nil },
	{ 32, 16384, 19478, 7000,  "Felhunter",  "TaintedBlood",       "Tainted Blood",       "Rank 1" },
	{ 34, 16328, 8317,  8000,  "Imp",        "FireShield",         "Fire Shield",         "Rank 3" },
	{ 34, 16359, 17851, 8000,  "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 3" },
	{ 34, 16376, 7813,  8000,  "Sayaad",     "SoothingKiss",       "Soothing Kiss",       "Rank 2" },
	{ 36, 16364, 17750, 9000,  "Voidwalker", "Suffering",          "Suffering",           "Rank 2" },
	{ 36, 16371, 7816,  9000,  "Sayaad",     "LashOfPain",         "Lash of Pain",        "Rank 3" },
	{ 36, 16388, 19244, 9000,  "Felhunter",  "SpellLock",          "Spell Lock",          "Rank 1" },
	{ 38, 16318, 7802,  10000, "Imp",        "Firebolt",           "Firebolt",            "Rank 5" },
	{ 38, 16324, 11766, 10000, "Imp",        "BloodPact",          "Blood Pact",          "Rank 4" },
	{ 38, 16381, 19731, 10000, "Felhunter",  "DevourMagic",        "Devour Magic",        "Rank 2" },
	{ 40, 16348, 7811,  11000, "Voidwalker", "Torment",            "Torment",             "Rank 4" },
	{ 40, 16354, 19441, 11000, "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 4" },
	{ 40, 16385, 19655, 11000, "Felhunter",  "TaintedBlood",       "Tainted Blood",       "Rank 2" },
	{ 42, 16360, 17852, 11000, "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 4" },
	{ 42, 16390, 19480, 11000, "Felhunter",  "Paranoia",           "Paranoia",            nil },
	{ 44, 16329, 11770, 12000, "Imp",        "FireShield",         "Fire Shield",         "Rank 4" },
	{ 44, 16372, 11778, 12000, "Sayaad",     "LashOfPain",         "Lash of Pain",        "Rank 4" },
	{ 46, 16377, 11784, 13000, "Sayaad",     "SoothingKiss",       "Soothing Kiss",       "Rank 3" },
	{ 46, 16382, 19734, 13000, "Felhunter",  "DevourMagic",        "Devour Magic",        "Rank 3" },
	{ 48, 16319, 11762, 14000, "Imp",        "Firebolt",           "Firebolt",            "Rank 6" },
	{ 48, 16355, 19442, 14000, "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 5" },
	{ 48, 16365, 17751, 14000, "Voidwalker", "Suffering",          "Suffering",           "Rank 3" },
	{ 48, 16386, 19656, 14000, "Felhunter",  "TaintedBlood",       "Tainted Blood",       "Rank 3" },
	{ 50, 16325, 11767, 15000, "Imp",        "BloodPact",          "Blood Pact",          "Rank 5" },
	{ 50, 16349, 11774, 15000, "Voidwalker", "Torment",            "Torment",             "Rank 5" },
	{ 50, 16361, 17853, 15000, "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 5" },
	{ 52, 16373, 11779, 18000, "Sayaad",     "LashOfPain",         "Lash of Pain",        "Rank 5" },
	{ 52, 16389, 19647, 18000, "Felhunter",  "SpellLock",          "Spell Lock",          "Rank 2" },
	{ 54, 16330, 11771, 20000, "Imp",        "FireShield",         "Fire Shield",         "Rank 5" },
	{ 54, 16383, 19736, 20000, "Felhunter",  "DevourMagic",        "Devour Magic",        "Rank 4" },
	{ 56, 16356, 19443, 22000, "Voidwalker", "Sacrifice",          "Sacrifice",           "Rank 6" },
	{ 56, 16387, 19660, 22000, "Felhunter",  "TaintedBlood",       "Tainted Blood",       "Rank 4" },
	{ 58, 16320, 11763, 24000, "Imp",        "Firebolt",           "Firebolt",            "Rank 7" },
	{ 58, 16362, 17854, 24000, "Voidwalker", "ConsumeShadows",     "Consume Shadows",     "Rank 6" },
	{ 58, 16378, 11785, 24000, "Sayaad",     "SoothingKiss",       "Soothing Kiss",       "Rank 4" },
	{ 60, 16350, 11775, 26000, "Voidwalker", "Torment",            "Torment",             "Rank 6" },
	{ 60, 16366, 17752, 26000, "Voidwalker", "Suffering",          "Suffering",           "Rank 4" },
	{ 60, 16374, 11780, 26000, "Sayaad",     "LashOfPain",         "Lash of Pain",        "Rank 6" },
}

ns.grimoires = {}
ns.chains = {}
ns.byItem = {}

local familyOrder = {}
for i, family in ipairs(ns.FAMILIES) do
	familyOrder[family] = i
	ns.chains[family] = {}
end

for _, row in ipairs(RAW_GRIMOIRES) do
	local level, itemId, spellId, cost, family, ability, fallbackName, fallbackRank = unpack(row)
	local families = family == "Sayaad" and { "Succubus", "Incubus" } or { family }
	for _, f in ipairs(families) do
		local entry = {
			key = f .. ":" .. itemId,
			level = level,
			itemId = itemId,
			spellId = spellId,
			cost = cost,
			family = f,
			ability = ability,
			fallbackName = fallbackName,
			fallbackRank = fallbackRank,
		}
		table.insert(ns.grimoires, entry)

		local chain = ns.chains[f][ability]
		if not chain then
			chain = {}
			ns.chains[f][ability] = chain
		end
		table.insert(chain, entry)

		local itemEntries = ns.byItem[itemId]
		if not itemEntries then
			itemEntries = {}
			ns.byItem[itemId] = itemEntries
		end
		table.insert(itemEntries, entry)
	end
end

table.sort(ns.grimoires, function(a, b)
	if familyOrder[a.family] ~= familyOrder[b.family] then
		return familyOrder[a.family] < familyOrder[b.family]
	end
	if a.level ~= b.level then
		return a.level < b.level
	end
	return a.itemId < b.itemId
end)

for _, abilities in pairs(ns.chains) do
	for _, chain in pairs(abilities) do
		table.sort(chain, function(a, b)
			return a.level < b.level
		end)
	end
end
