-- Unit tests for GrimoireBuyer (Lua 5.1, stubbed WoW: Forever 1.60.1 APIs)

local function assertEq(actual, expected, msg)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", msg or "assertEq", tostring(expected), tostring(actual)), 2)
	end
end

local function assertTrue(val, msg)
	if not val then
		error((msg or "assertTrue") .. ": expected truthy value", 2)
	end
end

-- Stub WoW globals
function strsplit(delim, str)
	local parts = {}
	for part in string.gmatch(str, "([^" .. delim .. "]+)") do
		table.insert(parts, part)
	end
	return unpack(parts)
end

local state = {
	playerLevel = 38,
	money = 500000,
	petExists = false,
	petGuid = nil,
	petSpells = {},
	playerSpells = { [688] = true, [697] = true, [712] = true, [713] = true, [691] = true },
	bagCounts = {},
	freeBags = { [0] = { 10, 0 }, [1] = { 8, 0 }, [2] = { 12, 8 }, [3] = { 0, 0 }, [4] = { 0, 0 } }, -- bag 2 is a Soul Bag (family 8)
	merchantItems = {},
	purchased = {},
	merchantShown = true,
}

Enum = { SpellBookSpellBank = { Pet = 1 } }

C_SpellBook = {
	IsSpellInSpellBook = function(spellId, bank)
		return bank == 1 and state.petSpells[spellId] == true
	end,
	IsSpellKnown = function(spellId)
		return state.playerSpells[spellId] == true
	end,
}

C_Item = {
	GetItemCount = function(itemId)
		return state.bagCounts[itemId] or 0
	end,
	GetItemIconByID = function()
		return "Interface\\Icons\\INV_Misc_Book_06"
	end,
	RequestLoadItemDataByID = function() end,
}

C_Spell = {
	GetSpellName = function() return nil end,
	GetSpellSubtext = function() return nil end,
	RequestLoadSpellData = function() end,
}

C_Container = {
	GetContainerNumFreeSlots = function(bag)
		local info = state.freeBags[bag]
		if info then return info[1], info[2] end
		return 0, 0
	end,
}

C_MerchantFrame = {
	GetItemInfo = function(slot)
		local item = state.merchantItems[slot]
		if not item then return nil end
		return { price = item.price }
	end,
}

C_CurrencyInfo = {
	GetCoinTextureString = function(copper)
		return tostring(copper) .. "c"
	end,
}

C_Timer = {
	After = function(_, fn)
		fn()
	end,
}

function UnitLevel() return state.playerLevel end
function UnitExists(unit) return unit == "pet" and state.petExists end
function UnitGUID(unit) return unit == "pet" and state.petGuid or nil end
function GetMoney() return state.money end
function GetMerchantNumItems() return #state.merchantItems end
function GetMerchantItemID(slot) return state.merchantItems[slot] and state.merchantItems[slot].itemId or nil end
function BuyMerchantItem(slot, qty)
	local item = state.merchantItems[slot]
	table.insert(state.purchased, { slot = slot, itemId = item.itemId, qty = qty, price = item.price })
	state.money = state.money - item.price
	state.bagCounts[item.itemId] = (state.bagCounts[item.itemId] or 0) + qty
	state.freeBags[0][1] = state.freeBags[0][1] - qty
end

MerchantFrame = {
	IsShown = function() return state.merchantShown end,
}

-- Load Data.lua and Core.lua into shared addon namespace
local ns = {}
local function loadAddonFile(path)
	local chunk, err = loadfile(path)
	if not chunk then error(err) end
	chunk("GrimoireBuyer", ns)
end

loadAddonFile("Data.lua")
loadAddonFile("Core.lua")

-- Also verify UI.lua parses cleanly under Lua 5.1 (CreateFrame is nil so it exits cleanly)
loadAddonFile("UI.lua")

local function resetAll(opts)
	GrimoireBuyerDB = {}
	ns:InitDB()
	state.playerLevel = (opts and opts.level) or 38
	state.money = (opts and opts.money) or 500000
	state.petExists = false
	state.petGuid = nil
	state.petSpells = {}
	state.playerSpells = (opts and opts.playerSpells) or { [688] = true, [697] = true, [712] = true, [713] = true, [691] = true }
	state.bagCounts = {}
	state.freeBags = { [0] = { 10, 0 }, [1] = { 8, 0 }, [2] = { 12, 8 }, [3] = { 0, 0 }, [4] = { 0, 0 } }
	state.merchantItems = {}
	state.purchased = {}
	state.merchantShown = true
	ns.merchantOpen = true
end

local function loadFullCapitalTrainer(discountMultiplier)
	discountMultiplier = discountMultiplier or 1.0
	state.merchantItems = {}
	local seen = {}
	for _, entry in ipairs(ns.grimoires) do
		if not seen[entry.itemId] then
			seen[entry.itemId] = true
			table.insert(state.merchantItems, {
				itemId = entry.itemId,
				price = math.floor(entry.cost * discountMultiplier),
			})
		end
	end
end

local tests = {}

function tests.test_non_demon_trainer_rejected()
	resetAll()
	state.merchantItems = {
		{ itemId = 159, price = 5 }, -- Refreshing Spring Water
		{ itemId = 117, price = 5 }, -- Tough Jerky
	}
	assertEq(ns:ScanMerchant(), false, "Regular vendor must not trigger Demon Trainer UI")
end

function tests.test_highest_rank_only_for_imp_at_level_38()
	resetAll({ level = 38, playerSpells = { [688] = true } }) -- Only Imp unlocked
	loadFullCapitalTrainer(0.9) -- Honored 10% discount
	assertEq(ns:ScanMerchant(), true, "Capital trainer should be detected")

	-- Summon Imp that knows only Firebolt Rank 2 (7799)
	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-416-00000001"
	state.petSpells = { [7799] = true }
	ns:ScanCurrentPet()

	local items, unscanned, capitalOnly = ns:GetShoppingList(false)
	assertEq(#unscanned, 0, "Imp is scanned")
	assertEq(capitalOnly, 0, "Capital trainer sells all grimoires")

	-- At level 38, Imp needs ONLY highest rank of each of its 4 abilities:
	-- Blood Pact Rank 4 (16324, lv 38), Firebolt Rank 5 (16318, lv 38),
	-- Fire Shield Rank 3 (16328, lv 34), Phase Shift (16331, lv 12).
	assertEq(#items, 4, "Should select exactly 4 highest-rank Imp grimoires")
	local byId = {}
	for _, it in ipairs(items) do byId[it.itemId] = it end
	assertTrue(byId[16324] ~= nil, "Blood Pact Rank 4 selected")
	assertTrue(byId[16318] ~= nil, "Firebolt Rank 5 selected")
	assertTrue(byId[16328] ~= nil, "Fire Shield Rank 3 selected")
	assertTrue(byId[16331] ~= nil, "Phase Shift selected")
	-- Verify 10% reputation discount applied from live merchant price
	assertEq(byId[16318].price, 9000, "Discounted price for Firebolt Rank 5 should be 9000c")
end

function tests.test_already_learned_highest_rank_excluded()
	resetAll({ level = 38, playerSpells = { [688] = true } })
	loadFullCapitalTrainer()
	ns:ScanMerchant()

	-- Imp already knows Firebolt Rank 5 (7802) and Phase Shift (4511)
	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-416-00000001"
	state.petSpells = { [7802] = true, [4511] = true }
	ns:ScanCurrentPet()

	local items = ns:GetShoppingList(false)
	assertEq(#items, 2, "Only Blood Pact Rank 4 and Fire Shield Rank 3 remain")
end

function tests.test_starter_trainer_does_not_buy_obsolete_lower_ranks()
	resetAll({ level = 30, playerSpells = { [688] = true } })
	-- Starter trainer only sells grimoires up to level 14
	state.merchantItems = {}
	local seen = {}
	for _, entry in ipairs(ns.grimoires) do
		if entry.level <= 14 and not seen[entry.itemId] then
			seen[entry.itemId] = true
			table.insert(state.merchantItems, { itemId = entry.itemId, price = entry.cost })
		end
	end
	ns:ScanMerchant()

	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-416-00000001"
	state.petSpells = {}
	ns:ScanCurrentPet()

	local items, _, capitalOnly = ns:GetShoppingList(false)
	-- Only Phase Shift (lv 12, max rank) is sold here; Blood Pact R3 (26), Firebolt R4 (28), Fire Shield R2 (24) are capital-only!
	assertEq(#items, 1, "Only Phase Shift should be bought at starter trainer at lv 30")
	assertEq(items[1].itemId, 16331, "Phase Shift itemId")
	assertEq(capitalOnly, 3, "3 higher-rank Imp grimoires are capital-only")
end

function tests.test_sayaad_bag_counting()
	resetAll({ level = 26, playerSpells = { [712] = true, [713] = true } }) -- Succubus + Incubus
	loadFullCapitalTrainer()
	ns:ScanMerchant()

	-- Scan both Succubus and Incubus with no learned grimoires
	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-1863-00000001"
	ns:ScanCurrentPet()
	state.petGuid = "Pet-0-0-0-0-185317-00000001"
	ns:ScanCurrentPet()

	-- Put 1 copy of Grimoire of Seduction (16379) in bags: should cover Succubus, still need 1 for Incubus!
	state.bagCounts[16379] = 1
	local items = ns:GetShoppingList(false)
	local seductionCount = 0
	for _, it in ipairs(items) do
		if it.itemId == 16379 then seductionCount = seductionCount + 1 end
	end
	assertEq(seductionCount, 1, "1 copy of Seduction in bags should leave 1 still needed for the other Sayaad")
end

function tests.test_free_bag_slots_ignores_soul_bags()
	resetAll()
	-- bag 0 has 10 (family 0), bag 1 has 8 (family 0), bag 2 has 12 (family 8 = Soul Bag)
	assertEq(ns.GetFreeBagSlots(), 18, "Soul Bag slots must not count toward free general bag space")
end

function tests.test_unscanned_demons_excluded_by_default()
	resetAll({ level = 20, playerSpells = { [688] = true, [697] = true } }) -- Imp + Voidwalker
	loadFullCapitalTrainer()
	ns:ScanMerchant()

	-- Only Imp has been summoned/scanned
	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-416-00000001"
	ns:ScanCurrentPet()

	local itemsDefault, unscanned = ns:GetShoppingList(false)
	assertEq(#unscanned, 1, "Voidwalker should be listed as unscanned")
	assertEq(unscanned[1], "Voidwalker", "Unscanned demon is Voidwalker")
	for _, it in ipairs(itemsDefault) do
		assertEq(it.entry.family, "Imp", "Only Imp items included when includeUnscanned is false")
	end

	local itemsAll = ns:GetShoppingList(true)
	assertTrue(#itemsAll > #itemsDefault, "Including unscanned demons adds Voidwalker grimoires")
end

function tests.test_purchase_list_buys_all_selected_items()
	resetAll({ level = 14, playerSpells = { [688] = true }, money = 50000 })
	loadFullCapitalTrainer()
	ns:ScanMerchant()

	state.petExists = true
	state.petGuid = "Pet-0-0-0-0-416-00000001"
	ns:ScanCurrentPet()

	local items = ns:GetShoppingList(false)
	assertEq(#items, 4, "4 Imp grimoires at level 14")

	local bought, spent
	ns:PurchaseList(items, function(b, s)
		bought, spent = b, s
	end)
	assertEq(bought, 4, "All 4 grimoires purchased")
	assertEq(spent, 100 + 600 + 900 + 900, "Exact total copper spent")
	assertEq(#state.purchased, 4, "BuyMerchantItem called 4 times")

	-- After purchase, grimoires are now in bags so shopping list should be empty!
	local afterItems = ns:GetShoppingList(false)
	assertEq(#afterItems, 0, "Shopping list is empty after buying all grimoires")
end

-- Run all tests
local passed = 0
for name, fn in pairs(tests) do
	fn()
	passed = passed + 1
	print("PASS: " .. name)
end
print(string.format("\nAll %d tests passed!", passed))
