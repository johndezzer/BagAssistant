-- Esc > Options > AddOns > Bag Assistant: the addon on or off beside its
-- name, the addon it needs across from it at the right, then a card
-- as wide as the page for each setting: a short name and what it does, and
-- beside them a picture as high as the card (user, 2026-12-24).
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)

local function DB()
	if type(BagAssistantDB) ~= "table" then BagAssistantDB = {} end
	return BagAssistantDB
end

-- A card: a checkbox, a short name, under them what it does; right of them a
-- picture cut from the game, without the setting and with it (Media/Options:
-- 916 x 512 at the left of a 1024 x 512 file). Off: the picture greys out.
local CW, GAP = 624, 10
local PW, PH = 424, 237
local CH = PH + 8
local TW = CW - PW - 16   -- the words' room
local cards = {}
local function Card(parent, pic, name, text, get, set)
	local card = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	card:SetSize(CW, CH)
	if card.SetBackdrop then
		card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		card:SetBackdropColor(0.05, 0.04, 0.03, 0.9)
	end
	local function Border(r, g, b, a)
		if card.SetBackdropBorderColor then card:SetBackdropBorderColor(r, g, b, a) end
	end
	Border(0.6, 0.5, 0.3, 0.8)
	local t = card:CreateTexture(nil, "ARTWORK")
	t:SetPoint("TOPRIGHT", -4, -4)
	t:SetSize(PW, PH)
	t:SetTexture("Interface\\AddOns\\BagAssistant\\Media\\Options\\" .. pic)
	t:SetTexCoord(0, 916 / 1024, 0, 1)
	local c = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
	c:SetSize(26, 26)
	c:SetPoint("TOPLEFT", 4, -6)
	local l = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	l:SetPoint("TOPLEFT", c, "TOPRIGHT", 2, -7)
	l:SetWidth(TW - 26)
	l:SetJustifyH("LEFT")
	l:SetText(name)
	local d = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	d:SetPoint("TOPLEFT", l, "BOTTOMLEFT", -20, -10)
	d:SetWidth(TW - 10)
	d:SetJustifyH("LEFT")
	d:SetSpacing(2)
	d:SetText(text)
	-- usable: the addon is on.
	function card.Refresh(usable)
		local on = get() and true or false
		c:SetChecked(on)
		c:SetEnabled(usable)
		t:SetDesaturated(not (on and usable))
		t:SetAlpha((on and usable) and 1 or 0.35)
		l:SetFontObject(usable and "GameFontHighlight" or "GameFontDisable")
		d:SetFontObject(usable and "GameFontHighlightSmall" or "GameFontDisableSmall")
	end
	c:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		card.Refresh(true)
	end)
	-- The whole card is the switch.
	card:EnableMouse(true)
	card:SetScript("OnMouseUp", function() if c:IsEnabled() then c:Click() end end)
	for _, w in ipairs({ card, c }) do
		w:SetScript("OnEnter", function() Border(1, 0.82, 0, 1) end)
		w:SetScript("OnLeave", function() Border(0.6, 0.5, 0.3, 0.8) end)
	end
	cards[#cards + 1] = card
	return card
end

-- The addons this one needs, at the top right across from its name: a heading,
-- then a line for each, "* name  status". The same words, look and code in all
-- of John Dezzer's addons (user, 2026-12-24). right: where the longest line
-- ends. Returns what looks at the states anew, true if all are on; an entry's
-- ready() can say that a loaded addon is still turned off.
local function NeededList(f, right, addons)
	local box = CreateFrame("Frame", nil, f)
	box:SetPoint("TOPRIGHT", f, "TOPLEFT", right, -18)
	box:SetSize(200, 12 + #addons * 18)
	local head = box:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	head:SetPoint("TOPLEFT")
	head:SetText("Requires next addons:")
	local rows = {}
	for i in ipairs(addons) do
		rows[i] = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		rows[i]:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6 - (i - 1) * 18)
	end
	return function()
		local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
		local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
		local width, all = head:GetStringWidth(), true
		for i, a in ipairs(addons) do
			local state = "|cff4dff4dinstalled and on|r"
			if not (loaded and loaded(a.addon) and (not a.ready or a.ready())) then
				all = false
				local reason = info and select(6, pcall(info, a.addon))   -- pcall's own, then the 5th
				state = reason == "MISSING" and "|cffff4d4dnot installed|r" or "|cffff4d4dinstalled, but turned off|r"
			end
			rows[i]:SetText("\226\128\162 " .. (a.title or a.addon) .. "  " .. state)
			width = math.max(width, rows[i]:GetStringWidth())
		end
		box:SetWidth(width)
		return all
	end
end

local function Make()
	local f = CreateFrame("Frame")
	f:Hide()
	local head = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	head:SetPoint("TOPLEFT", 16, -16)
	head:SetText("Bag Assistant")

	-- The auction prices are from it; turned off in its own options, it has none.
	local ShowNeeded = NeededList(f, 16 + CW, {
		{ addon = "AuctionHouseAssistant", title = "Auction House Assistant",
			ready = function() return AuctionHouseAssistant_Price end },
	})

	-- The whole addon off and on again, right away, no reload (user,
	-- 2026-12-12: "other addons just turn off when unticked"; turned off in
	-- the AddOns list it vanished from here too): every part of it stops and
	-- the bags are the game's own (Guard.lua ns.SetOff).
	local power = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	-- Smaller than the name, tick and words (user, 2026-12-24); the same head
	-- in all of John Dezzer's addons.
	power:SetSize(20, 20)
	power:SetPoint("LEFT", head, "RIGHT", 10, 0)
	local plabel = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	plabel:SetPoint("LEFT", power, "RIGHT", 1, 0)
	local function Refresh()
		local on = not (ns.Off and ns.Off())
		power:SetChecked(on)
		plabel:SetText(on and "The addon is |cff66ff66on|r" or "The addon is |cffff6060off|r")
		for _, card in ipairs(cards) do card.Refresh(on) end
	end
	power:SetScript("OnClick", function(self)
		if ns.SetOff then ns.SetOff(not self:GetChecked()) end
		Refresh()
	end)

	local sort = Card(f, "sort", "Sort bags by price",
		"Puts items of one kind together in a section. In each section the most expensive stack is first: "
			.. "by the auction price, or by the vendor's if there is none.",
		function() return not DB().noBagSort end,
		function(v)
			DB().noBagSort = not v or nil
			-- Open bags laid out again right away.
			if ns.bagRelayout then ns.bagRelayout() end
		end)
	sort:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -30)
	-- Over other addons' frames (user, 2026-12-14: VuhDo and ForeverAuras
	-- lay over the bags); then the game's windows open with them lie under
	-- them too.
	local top = Card(f, "top", "Bags over other windows",
		"Keeps the bag window on top of other windows: the auction house, vendors, raid frames.",
		function() return DB().bagsOnTop end,
		function(v)
			DB().bagsOnTop = v or nil
			if ns.bagSink then pcall(ns.bagSink) end
			if ns.bagKeepReagent then pcall(ns.bagKeepReagent) end
		end)
	top:SetPoint("TOPLEFT", sort, "BOTTOMLEFT", 0, -GAP)

	f:SetScript("OnShow", function()
		ShowNeeded()
		Refresh()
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
