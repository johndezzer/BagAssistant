-- Esc > Options > AddOns > Bag Assistant: the bags' sorting on or off, over
-- other addons or not, and whether Auctionator is there for the auction prices.
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)

local function DB()
	if type(BagAssistantDB) ~= "table" then BagAssistantDB = {} end
	return BagAssistantDB
end

local function Make()
	local f = CreateFrame("Frame")
	f:Hide()
	local head = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	head:SetPoint("TOPLEFT", 16, -16)
	head:SetText("Bag Assistant")

	-- The whole addon off and on again, right away, no reload (user,
	-- 2026-12-12: "other addons just turn off when unticked"; turned off in
	-- the AddOns list it vanished from here too): every part of it stops and
	-- the bags are the game's own (Guard.lua ns.SetOff).
	local power = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	power:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, -14)
	local plabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	plabel:SetPoint("LEFT", power, "RIGHT", 4, 1)
	plabel:SetText("Bag Assistant on")
	local pnote = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	pnote:SetPoint("TOPLEFT", plabel, "BOTTOMLEFT", 0, -4)
	pnote:SetText("Off: the bags are the game's own, no prices, no tabs, nothing of this addon.")

	local sort = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	sort:SetPoint("TOPLEFT", power, "BOTTOMLEFT", 0, -30)
	local label = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", sort, "RIGHT", 4, 1)
	label:SetText("Bags by price")
	local note = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	note:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
	note:SetText("On: the bags are shown by section and price. Off: the game's own order, the prices stay.")
	sort:SetScript("OnClick", function(self)
		DB().noBagSort = not self:GetChecked() or nil
		-- Open bags laid out again right away.
		if ns.bagRelayout then ns.bagRelayout() end
	end)
	-- Over other addons' frames (user, 2026-12-14: VuhDo and ForeverAuras
	-- lay over the bags); then the game's windows open with them lie under
	-- them too.
	local top = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	top:SetPoint("TOPLEFT", sort, "BOTTOMLEFT", 0, -30)
	local tlabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	tlabel:SetPoint("LEFT", top, "RIGHT", 4, 1)
	tlabel:SetText("Bags over other addons")
	local tnote = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	tnote:SetPoint("TOPLEFT", tlabel, "BOTTOMLEFT", 0, -4)
	tnote:SetText("On: over raid frames and aura icons, and over the auction house or a vendor open with them.")
	top:SetScript("OnClick", function(self)
		DB().bagsOnTop = self:GetChecked() or nil
		if ns.bagSink then pcall(ns.bagSink) end
		if ns.bagKeepReagent then pcall(ns.bagKeepReagent) end
	end)
	local function SortEnabled(on)
		if on then sort:Enable() top:Enable() else sort:Disable() top:Disable() end
		label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
		tlabel:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
	end
	power:SetScript("OnClick", function(self)
		local on = self:GetChecked() and true or false
		if ns.SetOff then ns.SetOff(not on) end
		SortEnabled(on)
	end)

	local ah = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	ah:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 4, -24)

	f:SetScript("OnShow", function()
		local on = not (ns.Off and ns.Off())
		power:SetChecked(on)
		SortEnabled(on)
		sort:SetChecked(not DB().noBagSort)
		top:SetChecked(DB().bagsOnTop and true or false)
		local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		local ahOn = IsLoaded and IsLoaded("AuctionHouseAssistant")
		ah:SetText("Auction House Assistant: " .. (ahOn and "|cff66ff66on|r, auction prices shown"
			or "|cffff6060off|r, vendor prices only"))
	end)

	if Settings and Settings.RegisterCanvasLayoutCategory then
		local cat = Settings.RegisterCanvasLayoutCategory(f, "Bag Assistant")
		Settings.RegisterAddOnCategory(cat)
	elseif InterfaceOptions_AddCategory then
		f.name = "Bag Assistant"
		InterfaceOptions_AddCategory(f)
	end
end

local ok, err = pcall(Make)
if not ok and BagAssistant_ReportError then BagAssistant_ReportError("Options", err) end
