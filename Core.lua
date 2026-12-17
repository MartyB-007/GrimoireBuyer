local addonName, ns = ...

local PET_BANK = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet

local function petKnowsSpell(spellId)
	if PET_BANK and C_SpellBook and C_SpellBook.IsSpellInSpellBook then
		return C_SpellBook.IsSpellInSpellBook(spellId, PET_BANK, false)
	end
	if IsSpellKnown then
		return IsSpellKnown(spellId, true)
	end
	return false
end

local function playerKnowsSpell(spellId)
	if C_SpellBook and C_SpellBook.IsSpellKnown then
		return C_SpellBook.IsSpellKnown(spellId)
	end
	if IsPlayerSpell then
		return IsPlayerSpell(spellId)
	end
	if IsSpellKnown then
		return IsSpellKnown(spellId)
	end
	return true
end

local function getItemCount(itemId)
	if C_Item and C_Item.GetItemCount then
		return C_Item.GetItemCount(itemId) or 0
	end
	if GetItemCount then
		return GetItemCount(itemId) or 0
	end
	return 0
end

local function getMerchantSlotPrice(slot, fallbackCost)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(slot)
		if info and info.price then
			return info.price
		end
	end
	if GetMerchantItemInfo then
		local _, _, price = GetMerchantItemInfo(slot)
		if price then
			return price
		end
	end
	return fallbackCost
end

function ns.FormatMoney(copper)
	copper = copper or 0
	if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
		return C_CurrencyInfo.GetCoinTextureString(copper)
	end
	if GetCoinTextureString then
		return GetCoinTextureString(copper)
	end
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local c = copper % 100
	if gold > 0 then
		return string.format("%dg %ds %dc", gold, silver, c)
	elseif silver > 0 then
		return string.format("%ds %dc", silver, c)
	end
	return string.format("%dc", c)
end

function ns.Print(msg)
	print("|cff9482c9Grimoire Buyer:|r " .. tostring(msg))
end

function ns.GetSpellDisplay(entry)
	local name, subtext
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(entry.spellId)
	elseif GetSpellInfo then
		name = GetSpellInfo(entry.spellId)
	end
	if C_Spell and C_Spell.GetSpellSubtext then
		subtext = C_Spell.GetSpellSubtext(entry.spellId)
	elseif GetSpellSubtext then
		subtext = GetSpellSubtext(entry.spellId)
	end

	name = (name and name ~= "") and name or entry.fallbackName
	local rank = (subtext and subtext ~= "") and subtext or entry.fallbackRank
	return name, rank
end

function ns.GetItemIcon(itemId)
	if C_Item and C_Item.GetItemIconByID then
		return C_Item.GetItemIconByID(itemId)
	end
	if GetItemIcon then
		return GetItemIcon(itemId)
	end
	return "Interface\\Icons\\INV_Misc_Book_06"
end

function ns.GetFreeBagSlots()
	local total = 0
	local getFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not getFree then
		return 16
	end
	for bag = 0, 4 do
		local freeSlots, bagFamily = getFree(bag)
		-- Only count general-purpose bags (bagFamily == 0), excluding Soul Bags.
		if freeSlots and freeSlots > 0 and (not bagFamily or bagFamily == 0) then
			total = total + freeSlots
		end
	end
	return total
end

-- UnitLevel can lag briefly behind PLAYER_LEVEL_UP.
local levelOverride = 0
function ns:GetPlayerLevel()
	local level = UnitLevel and UnitLevel("player") or 1
	return math.max(level, levelOverride)
end

function ns:HasDemon(family)
	if self.db and self.db.scanned[family] then
		return true
	end
	local summonId = ns.SUMMON_SPELLS[family]
	if not summonId then
		return false
	end
	return playerKnowsSpell(summonId)
end

function ns:GetCurrentPetFamily()
	if not UnitExists or not UnitExists("pet") then
		return nil
	end
	local guid = UnitGUID and UnitGUID("pet")
	if not guid then
		return nil
	end
	local unitType, _, _, _, _, npcId = strsplit("-", guid)
	local family = ns.PET_NPC_IDS[tonumber(npcId)]
	if family then
		return family
	end
	-- Enslaved demons have a Creature GUID and do not learn grimoires.
	if unitType ~= "Pet" then
		return nil
	end
	return self.db and self.db.lastSummon or nil
end

-- The pet spellbook only exposes the highest learned rank of an ability,
-- so every lower rank in that chain is marked learned as well.
function ns:ScanCurrentPet()
	if not self.db then
		return false
	end
	local family = self:GetCurrentPetFamily()
	if not family then
		return false
	end

	local changed = not self.db.scanned[family]
	self.db.scanned[family] = true

	for _, chain in pairs(ns.chains[family]) do
		for i = #chain, 1, -1 do
			if petKnowsSpell(chain[i].spellId) then
				for j = 1, i do
					if not self.db.learned[chain[j].key] then
						self.db.learned[chain[j].key] = true
						changed = true
					end
				end
				break
			end
		end
	end

	if changed and ns.UpdateUI then
		ns.UpdateUI()
	end
	return changed
end

-- Scan the currently open merchant to see if it is a Demon Trainer.
-- Populates ns.merchantSlots[itemId] = { slot = i, price = copper }.
ns.merchantSlots = {}
ns.merchantOpen = false
ns.isDemonTrainer = false

function ns:ScanMerchant()
	self.merchantSlots = {}
	local count = GetMerchantNumItems and GetMerchantNumItems() or 0
	for i = 1, count do
		local itemId = GetMerchantItemID and GetMerchantItemID(i)
		if itemId and ns.byItem[itemId] then
			local baseCost = ns.byItem[itemId][1].cost
			self.merchantSlots[itemId] = {
				slot = i,
				price = getMerchantSlotPrice(i, baseCost),
			}
		end
	end
	self.isDemonTrainer = next(self.merchantSlots) ~= nil
	return self.isDemonTrainer
end

-- Determine if a grimoire copy in the player's bags already covers this entry.
-- Sayaad grimoires are needed once for Succubus and once for Incubus.
function ns:IsCoveredByBags(entry, includeUnscanned)
	local count = getItemCount(entry.itemId)
	if count <= 0 then
		return false
	end
	for _, other in ipairs(ns.byItem[entry.itemId]) do
		if count <= 0 then
			return false
		end
		if other == entry then
			return true
		end
		local otherEligible = self:HasDemon(other.family)
			and (self.db.scanned[other.family] or includeUnscanned)
			and not self.db.learned[other.key]
		if otherEligible then
			count = count - 1
		end
	end
	return false
end

-- Build the list of highest-rank unlearned grimoires available at this Demon Trainer.
-- Returns: items (array), unscannedFamilies (array), capitalOnlyCount (number)
function ns:GetShoppingList(includeUnscanned)
	local items = {}
	local unscanned = {}
	local capitalOnlyCount = 0

	if not self.db then
		return items, unscanned, capitalOnlyCount
	end

	local level = self:GetPlayerLevel()
	local bestEntries = {}

	for _, family in ipairs(ns.FAMILIES) do
		if self:HasDemon(family) then
			local isScanned = self.db.scanned[family] == true
			if not isScanned then
				table.insert(unscanned, family)
			end
			if isScanned or includeUnscanned then
				for _, chain in pairs(ns.chains[family]) do
					-- Find the single highest rank usable at the player's current level.
					-- Lower ranks are skipped because demons learn the higher rank directly.
					local highest = nil
					for _, entry in ipairs(chain) do
						if entry.level <= level then
							highest = entry
						end
					end
					if highest then
						bestEntries[highest] = true
					end
				end
			end
		end
	end

	for _, entry in ipairs(ns.grimoires) do
		if bestEntries[entry]
			and not self.db.learned[entry.key]
			and not self:IsCoveredByBags(entry, includeUnscanned)
		then
			local slotInfo = self.merchantSlots[entry.itemId]
			if slotInfo then
				table.insert(items, {
					key = entry.key,
					entry = entry,
					slot = slotInfo.slot,
					price = slotInfo.price,
					itemId = entry.itemId,
				})
			else
				capitalOnlyCount = capitalOnlyCount + 1
			end
		end
	end

	return items, unscanned, capitalOnlyCount
end

-- Safely purchase a list of grimoires one by one using a short timer to avoid throttling.
ns.isPurchasing = false

function ns:PurchaseList(items, onComplete)
	if self.isPurchasing then
		return
	end
	if not items or #items == 0 then
		if onComplete then onComplete(0, 0) end
		return
	end

	self.isPurchasing = true
	if ns.UpdateUI then ns.UpdateUI() end

	local index = 1
	local boughtCount = 0
	local spentCopper = 0

	local function finish(abortedReason)
		self.isPurchasing = false
		if boughtCount > 0 then
			local word = boughtCount == 1 and "grimoire" or "grimoires"
			ns.Print(string.format("Purchased %d %s for %s.", boughtCount, word, ns.FormatMoney(spentCopper)))
		end
		if abortedReason then
			ns.Print(abortedReason)
		end
		if ns.UpdateUI then ns.UpdateUI() end
		if onComplete then onComplete(boughtCount, spentCopper) end
	end

	local function step()
		if not self.merchantOpen or (MerchantFrame and not MerchantFrame:IsShown()) then
			finish("Purchase stopped: Demon Trainer window was closed.")
			return
		end

		local item = items[index]
		if not item then
			finish(nil)
			return
		end

		local money = GetMoney and GetMoney() or 0
		if money < item.price then
			finish("Purchase stopped: not enough money.")
			return
		end

		if ns.GetFreeBagSlots() < 1 then
			finish("Purchase stopped: not enough free bag space.")
			return
		end

		BuyMerchantItem(item.slot, 1)
		boughtCount = boughtCount + 1
		spentCopper = spentCopper + item.price
		index = index + 1

		if index <= #items then
			if C_Timer and C_Timer.After then
				C_Timer.After(0.12, step)
			else
				step()
			end
		else
			if C_Timer and C_Timer.After then
				C_Timer.After(0.25, function() finish(nil) end)
			else
				finish(nil)
			end
		end
	end

	step()
end

-- Debounce helper for noisy WoW events.
local pendingTimers = {}
local function debounce(key, delay, fn)
	if pendingTimers[key] then
		return
	end
	pendingTimers[key] = true
	if C_Timer and C_Timer.After then
		C_Timer.After(delay, function()
			pendingTimers[key] = nil
			fn()
		end)
	else
		pendingTimers[key] = nil
		fn()
	end
end

local function preloadData()
	for _, entry in ipairs(ns.grimoires) do
		if C_Spell and C_Spell.RequestLoadSpellData then
			C_Spell.RequestLoadSpellData(entry.spellId)
		end
		if C_Item and C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(entry.itemId)
		end
	end
end

function ns:InitDB()
	local db = GrimoireBuyerDB or {}
	GrimoireBuyerDB = db
	db.learned = db.learned or {}
	db.scanned = db.scanned or {}
	if db.includeUnscanned == nil then
		db.includeUnscanned = false
	end
	self.db = db
end

-- Event bootstrap (skipped in headless Lua unit tests where CreateFrame is nil).
if CreateFrame then
	local eventFrame = CreateFrame("Frame")
	eventFrame:RegisterEvent("ADDON_LOADED")
	eventFrame:SetScript("OnEvent", function(self, event, ...)
		if event == "ADDON_LOADED" then
			if ... ~= addonName then
				return
			end
			self:UnregisterEvent("ADDON_LOADED")
			if select(2, UnitClass("player")) ~= "WARLOCK" then
				return
			end
			ns:InitDB()
			local events = {
				"PLAYER_ENTERING_WORLD",
				"UNIT_PET",
				"PET_BAR_UPDATE",
				"SPELLS_CHANGED",
				"UNIT_SPELLCAST_SUCCEEDED",
				"PLAYER_LEVEL_UP",
				"BAG_UPDATE_DELAYED",
				"PLAYER_MONEY",
				"MERCHANT_SHOW",
				"MERCHANT_UPDATE",
				"MERCHANT_CLOSED",
			}
			for _, ev in ipairs(events) do
				self:RegisterEvent(ev)
			end
		elseif event == "PLAYER_ENTERING_WORLD" then
			local isLogin = ...
			debounce("scan", 0.3, function() ns:ScanCurrentPet() end)
			if isLogin then
				preloadData()
			end
		elseif event == "UNIT_PET" then
			if ... == "player" then
				debounce("scan", 0.3, function() ns:ScanCurrentPet() end)
			end
		elseif event == "PET_BAR_UPDATE" or event == "SPELLS_CHANGED" then
			debounce("scan", 0.3, function() ns:ScanCurrentPet() end)
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
			local unit, _, spellId = ...
			local family = unit == "player" and ns.SUMMON_TO_FAMILY[spellId]
			if family and ns.db then
				ns.db.lastSummon = family
				debounce("scan", 0.3, function() ns:ScanCurrentPet() end)
			end
		elseif event == "PLAYER_LEVEL_UP" then
			local newLevel = ...
			if newLevel then
				levelOverride = newLevel
			end
			if ns.UpdateUI then ns.UpdateUI() end
		elseif event == "MERCHANT_SHOW" then
			ns.merchantOpen = true
			ns:ScanCurrentPet()
			if ns:ScanMerchant() then
				if ns.ShowUI then ns.ShowUI() end
			else
				if ns.HideUI then ns.HideUI() end
			end
		elseif event == "MERCHANT_CLOSED" then
			ns.merchantOpen = false
			ns.isDemonTrainer = false
			ns.merchantSlots = {}
			if ns.HideUI then ns.HideUI() end
		elseif event == "MERCHANT_UPDATE" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
			if ns.merchantOpen and ns.isDemonTrainer then
				debounce("ui", 0.15, function()
					ns:ScanMerchant()
					if ns.UpdateUI then ns.UpdateUI() end
				end)
			end
		end
	end)
end
