local _, ns = ...

if not CreateFrame then
	return
end

local PANEL_WIDTH = 310
local ROW_HEIGHT = 40
local ROW_GAP = 4

local panel
local scrollFrame, scrollChild
local rows = {}
local emptyText, hintText
local warningBox, warningText, includeCheck
local bagWarningText, totalText, buyButton, levelBadge

-- Per-visit selection overrides: key -> false when user explicitly unchecked a row.
local unchecked = {}
local currentItems = {}

StaticPopupDialogs["GRIMOIREBUYER_CONFIRM"] = {
	text = "%s",
	button1 = "Purchase",
	button2 = "Cancel",
	OnAccept = function(_, data)
		if data and data.items then
			ns:PurchaseList(data.items)
		end
	end,
	timeout = 0,
	whileDead = false,
	hideOnEscape = true,
	preferredIndex = 3,
}

local function getSelectedItems()
	local selected = {}
	local totalCost = 0
	for _, item in ipairs(currentItems) do
		if not unchecked[item.key] then
			table.insert(selected, item)
			totalCost = totalCost + item.price
		end
	end
	return selected, totalCost
end

local function updateFooter()
	if not panel then
		return
	end
	local selected, totalCost = getSelectedItems()
	local count = #selected
	local money = GetMoney and GetMoney() or 0
	local freeSlots = ns.GetFreeBagSlots()

	if count == 0 then
		totalText:SetText("Total: " .. ns.FormatMoney(0))
		totalText:SetTextColor(0.65, 0.65, 0.65)
	else
		totalText:SetText(string.format("Total (%d): %s", count, ns.FormatMoney(totalCost)))
		if money < totalCost then
			totalText:SetTextColor(1, 0.25, 0.25)
		else
			totalText:SetTextColor(1, 1, 1)
		end
	end

	if count > 0 and freeSlots < count then
		bagWarningText:SetText(string.format("Need %d free bag slots (%d available)", count, freeSlots))
		bagWarningText:Show()
	else
		bagWarningText:Hide()
	end

	if ns.isPurchasing then
		buyButton:SetText("Purchasing...")
		buyButton:Disable()
	elseif count == 0 then
		buyButton:SetText("Buy All (0)")
		buyButton:Disable()
	elseif money < totalCost then
		buyButton:SetText(string.format("Not Enough Gold (%d)", count))
		buyButton:Disable()
	elseif freeSlots < count then
		buyButton:SetText(string.format("Bags Full (%d)", count))
		buyButton:Disable()
	else
		buyButton:SetText(string.format("Buy All (%d)", count))
		buyButton:Enable()
	end
end

local function acquireRow(index)
	local row = rows[index]
	if row then
		return row
	end

	row = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
	row:SetHeight(ROW_HEIGHT)
	row:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Buttons\\WHITE8x8",
		edgeSize = 1,
	})
	row:SetBackdropColor(0.12, 0.11, 0.16, 0.9)
	row:SetBackdropBorderColor(0.28, 0.24, 0.36, 0.9)

	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(22, 22)
	row.check:SetPoint("LEFT", 4, 0)
	row.check:SetScript("OnClick", function(self)
		if row.item then
			if self:GetChecked() then
				unchecked[row.item.key] = nil
			else
				unchecked[row.item.key] = true
			end
			updateFooter()
		end
	end)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(26, 26)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.price:SetPoint("RIGHT", -8, 0)
	row.price:SetJustifyH("RIGHT")

	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, -1)
	row.name:SetPoint("RIGHT", row.price, "LEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)

	row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	row.meta:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 1)
	row.meta:SetPoint("RIGHT", row.price, "LEFT", -6, 0)
	row.meta:SetJustifyH("LEFT")
	row.meta:SetWordWrap(false)
	row.meta:SetTextColor(0.68, 0.62, 0.80)

	row:EnableMouse(true)
	row:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(0.58, 0.50, 0.78, 1)
		if self.item then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if self.item.slot then
				GameTooltip:SetMerchantItem(self.item.slot)
			else
				GameTooltip:SetItemByID(self.item.itemId)
			end
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(0.28, 0.24, 0.36, 0.9)
		GameTooltip:Hide()
	end)

	rows[index] = row
	return row
end

local function createPanel()
	panel = CreateFrame("Frame", "GrimoireBuyerFrame", MerchantFrame, "BackdropTemplate")
	panel:SetWidth(PANEL_WIDTH)
	panel:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, 0)
	panel:SetPoint("BOTTOMLEFT", MerchantFrame, "BOTTOMRIGHT", 6, 0)
	panel:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	panel:SetBackdropColor(0.07, 0.06, 0.10, 0.95)
	panel:SetBackdropBorderColor(0.45, 0.38, 0.62, 1)
	panel:SetFrameStrata("HIGH")
	panel:Hide()

	-- Header
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 12, -12)
	title:SetText("Grimoire Buyer")
	title:SetTextColor(0.76, 0.64, 0.98)

	local closeBtn = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	closeBtn:SetPoint("TOPRIGHT", -2, -2)
	closeBtn:SetScript("OnClick", function()
		panel:Hide()
	end)

	levelBadge = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	levelBadge:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
	levelBadge:SetTextColor(0.85, 0.85, 0.85)

	local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
	subtitle:SetText("Unlearned highest-rank pet grimoires")
	subtitle:SetTextColor(0.65, 0.65, 0.72)

	-- Unscanned demon notice banner (only shown when needed)
	warningBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
	warningBox:SetPoint("TOPLEFT", 10, -48)
	warningBox:SetPoint("TOPRIGHT", -10, -48)
	warningBox:SetHeight(42)
	warningBox:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Buttons\\WHITE8x8",
		edgeSize = 1,
	})
	warningBox:SetBackdropColor(0.24, 0.18, 0.06, 0.9)
	warningBox:SetBackdropBorderColor(0.75, 0.56, 0.16, 0.9)
	warningBox:Hide()

	warningText = warningBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	warningText:SetPoint("TOPLEFT", 6, -5)
	warningText:SetPoint("TOPRIGHT", -6, -5)
	warningText:SetJustifyH("LEFT")
	warningText:SetTextColor(1, 0.84, 0.4)

	includeCheck = CreateFrame("CheckButton", nil, warningBox, "UICheckButtonTemplate")
	includeCheck:SetSize(20, 20)
	includeCheck:SetPoint("BOTTOMLEFT", 4, 2)
	includeCheck:SetScript("OnClick", function(self)
		if ns.db then
			ns.db.includeUnscanned = self:GetChecked() and true or false
			ns.UpdateUI()
		end
	end)

	local includeLabel = warningBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	includeLabel:SetPoint("LEFT", includeCheck, "RIGHT", 2, 0)
	includeLabel:SetText("Include unscanned demons anyway")
	includeLabel:SetTextColor(0.9, 0.82, 0.65)

	-- Scroll list
	scrollFrame = CreateFrame("ScrollFrame", "GrimoireBuyerScrollFrame", panel, "UIPanelScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", 10, -50)
	scrollFrame:SetPoint("BOTTOMRIGHT", -28, 76)

	scrollChild = CreateFrame("Frame", nil, scrollFrame)
	scrollChild:SetWidth(PANEL_WIDTH - 40)
	scrollChild:SetHeight(1)
	scrollFrame:SetScrollChild(scrollChild)

	emptyText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	emptyText:SetPoint("CENTER", scrollFrame, "CENTER", 0, 12)
	emptyText:SetWidth(PANEL_WIDTH - 48)
	emptyText:SetJustifyH("CENTER")
	emptyText:SetTextColor(0.45, 0.92, 0.55)
	emptyText:Hide()

	hintText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hintText:SetPoint("TOP", emptyText, "BOTTOM", 0, -6)
	hintText:SetWidth(PANEL_WIDTH - 48)
	hintText:SetJustifyH("CENTER")
	hintText:SetTextColor(0.75, 0.72, 0.55)
	hintText:Hide()

	-- Footer
	local footerDivider = panel:CreateTexture(nil, "ARTWORK")
	footerDivider:SetColorTexture(0.35, 0.30, 0.48, 0.8)
	footerDivider:SetHeight(1)
	footerDivider:SetPoint("BOTTOMLEFT", 10, 70)
	footerDivider:SetPoint("BOTTOMRIGHT", -10, 70)

	bagWarningText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bagWarningText:SetPoint("BOTTOMLEFT", 12, 54)
	bagWarningText:SetPoint("BOTTOMRIGHT", -12, 54)
	bagWarningText:SetJustifyH("LEFT")
	bagWarningText:SetTextColor(1, 0.35, 0.35)
	bagWarningText:Hide()

	totalText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	totalText:SetPoint("BOTTOMLEFT", 12, 38)
	totalText:SetPoint("BOTTOMRIGHT", -12, 38)
	totalText:SetJustifyH("LEFT")

	buyButton = CreateFrame("Button", "GrimoireBuyerBuyButton", panel, "UIPanelButtonTemplate")
	buyButton:SetHeight(26)
	buyButton:SetPoint("BOTTOMLEFT", 10, 10)
	buyButton:SetPoint("BOTTOMRIGHT", -10, 10)
	buyButton:SetText("Buy All (0)")
	buyButton:SetScript("OnClick", function()
		local selected, totalCost = getSelectedItems()
		if #selected == 0 then
			return
		end
		local word = #selected == 1 and "grimoire" or "grimoires"
		local prompt = string.format("Purchase %d unlearned %s for %s?", #selected, word, ns.FormatMoney(totalCost))
		StaticPopup_Show("GRIMOIREBUYER_CONFIRM", prompt, nil, { items = selected })
	end)
end

function ns.UpdateUI()
	if not panel or not panel:IsShown() then
		return
	end

	local includeUnscanned = ns.db and ns.db.includeUnscanned or false
	local items, unscanned, capitalOnlyCount = ns:GetShoppingList(includeUnscanned)
	currentItems = items

	levelBadge:SetText("Lv " .. ns:GetPlayerLevel())

	if #unscanned > 0 then
		local names = {}
		for _, family in ipairs(unscanned) do
			table.insert(names, ns.FAMILY_LABELS[family] or family)
		end
		warningText:SetText("Summon once to scan: " .. table.concat(names, ", "))
		includeCheck:SetChecked(includeUnscanned)
		warningBox:Show()
		scrollFrame:ClearAllPoints()
		scrollFrame:SetPoint("TOPLEFT", 10, -96)
		scrollFrame:SetPoint("BOTTOMRIGHT", -28, 76)
	else
		warningBox:Hide()
		scrollFrame:ClearAllPoints()
		scrollFrame:SetPoint("TOPLEFT", 10, -50)
		scrollFrame:SetPoint("BOTTOMRIGHT", -28, 76)
	end

	local contentWidth = math.max(scrollFrame:GetWidth() or (PANEL_WIDTH - 40), 180)
	scrollChild:SetWidth(contentWidth)

	for i, item in ipairs(items) do
		local row = acquireRow(i)
		row.item = item
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((i - 1) * (ROW_HEIGHT + ROW_GAP)))
		row:SetWidth(contentWidth)

		local spellName, spellRank = ns.GetSpellDisplay(item.entry)
		local displayName = spellRank and string.format("%s (%s)", spellName, spellRank) or spellName
		row.name:SetText(displayName)
		row.meta:SetText(string.format("%s  •  Lv %d", ns.FAMILY_LABELS[item.entry.family] or item.entry.family, item.entry.level))
		row.icon:SetTexture(ns.GetItemIcon(item.itemId))
		row.price:SetText(ns.FormatMoney(item.price))
		row.check:SetChecked(not unchecked[item.key])
		row:Show()
	end

	for i = #items + 1, #rows do
		rows[i].item = nil
		rows[i]:Hide()
	end

	local totalHeight = #items > 0 and (#items * (ROW_HEIGHT + ROW_GAP) - ROW_GAP) or 1
	scrollChild:SetHeight(totalHeight)

	if #items == 0 then
		if #unscanned > 0 and not includeUnscanned then
			emptyText:SetText("All scanned demons are up to date!")
		else
			emptyText:SetText("All eligible grimoires learned!")
		end
		emptyText:Show()
		if capitalOnlyCount > 0 then
			local word = capitalOnlyCount == 1 and "grimoire" or "grimoires"
			hintText:SetText(string.format("%d higher-rank %s sold at a capital Demon Trainer.", capitalOnlyCount, word))
			hintText:Show()
		else
			hintText:Hide()
		end
	else
		emptyText:Hide()
		hintText:Hide()
	end

	updateFooter()
end

function ns.ShowUI()
	if not panel then
		createPanel()
	end
	unchecked = {}
	panel:Show()
	ns.UpdateUI()
end

function ns.HideUI()
	if StaticPopup_Hide then
		StaticPopup_Hide("GRIMOIREBUYER_CONFIRM")
	end
	if panel then
		panel:Hide()
	end
end
