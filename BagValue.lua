-- Bag value (user, 2026-12-06):
--  * With the bags open every item shows what its whole stack is worth on a
--    strip at its bottom, and the bag's bottom line the sum of all. (First
--    only while Alt was held; always on since the user asked.) By the
--    auction since 2026-12-13, the vendor's price when it has none (Value).
--  * The items sort themselves, the dearest for one first, the cheapest last,
--    when the bags open or loot arrives. One move at a time, waiting for the game
--    to unlock each slot; stops in combat or if you pick something up.
-- Only PickupContainerItem: nothing protected.
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)
local Container = C_Container or {}

local function LastBag()
	return NUM_BAG_SLOTS or 4
end

local function NumSlots(bag)
	return (Container.GetContainerNumSlots and Container.GetContainerNumSlots(bag)) or 0
end

local REAGENT_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or 5

-- The reagent bag shown inside the Combined Backpack, its items in their
-- sections, its empty slots in Crafting (user, 2026-12-07).
local function Absorbed()
	local cb = ContainerFrameCombinedBags
	return (cb and cb:IsShown() and NumSlots(REAGENT_BAG) > 0) and true or false
end

-- Normal bags only: quivers, ammo pouches and soul bags take only their own items.
local function PlainBag(bag)
	if bag == 0 then return true end
	if not Container.GetContainerNumFreeSlots then return true end
	local ok, _, family = pcall(Container.GetContainerNumFreeSlots, bag)
	return ok and (family == 0 or family == nil)
end

local function Item(bag, slot)
	if not Container.GetContainerItemInfo then return end
	local ok, t = pcall(Container.GetContainerItemInfo, bag, slot)
	if ok and type(t) == "table" and t.itemID then return t end
end

local function SellPrice(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return end
	local ok, p = pcall(function() return select(11, get(id)) end)
	if ok and type(p) == "number" then return p end
end

-- Whole stack at a vendor; 0 when it can't be sold, nil while unknown.
local function StackValue(t)
	local p = SellPrice(t.itemID)
	if not p then return nil end
	return p * (t.stackCount or 1)
end

local function Pickup(bag, slot)
	if Container.PickupContainerItem then
		Container.PickupContainerItem(bag, slot)
	elseif PickupContainerItem then
		PickupContainerItem(bag, slot)
	end
end

-- Price for one slot with coin icons as in the item tooltip (user, 2026-12-06).
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t"
-- Whole price, not rounded (user, 2026-12-06: "1 30" showed as "1"): every
-- coin that is not zero.
-- drop: leave out the smallest coins (1: copper, 2: copper and silver) when
-- a bigger one is there; only for a price too long for its cell (FitPrice).
local function Short(c, drop)
	drop = drop or 0
	local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = ""
	if g > 0 then out = out .. g .. GOLD end
	if s > 0 and not (drop >= 2 and g > 0) then out = out .. s .. SILVER end
	if (k > 0 and not (drop >= 1 and (g > 0 or s > 0))) or out == "" then out = out .. k .. COPPER end
	return out
end

-- The same for the money line: coins as big as the game's own on the right,
-- a space after each, or it stuck to the next number (user, 2026-12-25).
local function Coins(c, drop)
	return (Short(c, drop):gsub(":0:0:1:0|t", ":17:17:2:0|t "):gsub(" $", ""))
end

-- ------------------------------------------------------------ bag buttons
local function BagOf(btn)
	if btn.GetBagID then
		local ok, bag = pcall(btn.GetBagID, btn)
		if ok and bag then return bag end
	end
	local p = btn:GetParent()
	return p and p:GetID()
end

local function BagFrames()
	local list = {}
	if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
		list[#list + 1] = ContainerFrameCombinedBags
	end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f:IsShown() then list[#list + 1] = f end
	end
	return list
end

-- The reagent bag's own window, when open.
local function ReagentFrame()
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f:IsShown() and f:GetID() == REAGENT_BAG then return f end
	end
end

-- Every shown item button of the open bags, once each.
local function Buttons()
	local out, seen = {}, {}
	local function Add(btn)
		if type(btn) == "table" and btn.GetID and not seen[btn] and btn:IsShown() then
			seen[btn] = true
			out[#out + 1] = btn
		end
	end
	for _, frame in ipairs(BagFrames()) do
		if frame.EnumerateValidItems then
			local ok, iter, state, start = pcall(frame.EnumerateValidItems, frame)
			if ok and iter then
				for _, btn in iter, state, start do Add(btn) end
			end
		end
		if type(frame.Items) == "table" then
			for _, btn in pairs(frame.Items) do Add(btn) end
		end
		local name = frame:GetName()
		if name then
			for i = 1, 40 do Add(_G[name .. "Item" .. i]) end
		end
	end
	return out
end

-- ------------------------------------------------------------ sections
-- Sections, in this order, each sorted by price (user, 2026-12-06): gear,
-- consumables, crafting materials, everything else, quest items, and last
-- what the Scrap addon will sell.
-- Recipes: a section of their own after crafting (user, 2026-12-07).
local GROUP_GEAR, GROUP_USE, GROUP_CRAFT, GROUP_RECIPE, GROUP_ITEM, GROUP_QUEST, GROUP_JUNK = 1, 2, 3, 4, 5, 6, 7
-- The hearthstone: a place of its own, not among the other items (user,
-- 2026-12-07); sorted first, laid out apart (Places).
local GROUP_HOME = 0
local HEARTHSTONE = 6948
-- Hunters' arrows and bullets, warlocks' soul shards: sections of their own,
-- between Use and Crafting (user, 2026-12-07: their bags' slots hung in rows
-- under the grid). The quiver's and pouch's empty slots go into Ammo, the
-- soul bag's into Shards, as the reagent bag's go into Crafting.
local GROUP_AMMO, GROUP_SOUL = 2.3, 2.6
-- Use split up (UseRank): potions, scrolls, food and drink, before the rest
-- of Use.
local GROUP_POTION, GROUP_SCROLL, GROUP_FOOD = 1.4, 1.5, 1.6
-- Crafting split up by the game's own trade goods subclass (user,
-- 2026-12-12; the server has them: Herb, Cloth, Cooking...): after Ammo and
-- Shards, before the rest of Crafting.
local GROUP_HERB, GROUP_CLOTH, GROUP_LEATHER, GROUP_METAL = 2.71, 2.72, 2.73, 2.74
local GROUP_COOK, GROUP_ELEMENT, GROUP_ENCHANT, GROUP_PARTS = 2.75, 2.76, 2.77, 2.78
-- Trade goods subclasses: 1 parts, 2 explosives, 3 devices, 5 cloth,
-- 6 leather, 7 metal and stone, 8 cooking, 9 herb, 10 elemental,
-- 12 enchanting; 0 and 11 (other): the rest of Crafting.
local TRADE_GROUP = {
	[1] = GROUP_PARTS, [2] = GROUP_PARTS, [3] = GROUP_PARTS,
	[5] = GROUP_CLOTH, [6] = GROUP_LEATHER, [7] = GROUP_METAL, [8] = GROUP_COOK,
	[9] = GROUP_HERB, [10] = GROUP_ELEMENT, [12] = GROUP_ENCHANT,
}
-- Their bags hold nothing else: no other empty slots drawn among them (user,
-- 2026-12-07: a 14-slot soul bag showed a 15th cell).
local function OwnSlots(g) return g == GROUP_AMMO or g == GROUP_SOUL end
local SOUL_SHARD = 6265

local function IsJunk(t, bag, slot)
	local S = _G.Scrap
	if type(S) ~= "table" or type(S.IsJunk) ~= "function" then return false end
	local ok, junk = pcall(S.IsJunk, S, t.itemID, bag, slot)
	return ok and junk and true or false
end

local function IsQuest(t, bag, slot)
	if Container.GetContainerItemQuestInfo then
		local ok, info = pcall(Container.GetContainerItemQuestInfo, bag, slot)
		if ok and type(info) == "table" and (info.isQuestItem or info.questID) then return true end
	end
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if instant then
		local ok, classID = pcall(function() return select(6, instant(t.itemID)) end)
		if ok and classID == (Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12) then return true end
	end
	return false
end

-- Item classes: 0 consumable, 2 weapon, 4 armor (rings, necks, trinkets,
-- shields too), 5 reagent, 7 trade goods.
local function ClassOf(id)
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not instant then return end
	local ok, classID, subID = pcall(function() return select(6, instant(id)) end)
	if ok then return classID, subID end
end

local function IsCraftingReagent(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return false end
	local ok, r = pcall(function() return select(17, get(id)) end)
	return ok and r == true
end

local hearthSpell
local function IsHearthstone(id)
	if id == HEARTHSTONE then return true end
	-- Other items that cast the same spell (Forever's own hearthstones).
	if not GetItemSpell then return false end
	if not hearthSpell then
		local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
		local ok, name = pcall(get, 8690)
		hearthSpell = ok and name or nil
	end
	if not hearthSpell then return false end
	local ok, name = pcall(GetItemSpell, id)
	return ok and name == hearthSpell
end

local function IsCrate(t)
	local name = t.hyperlink and t.hyperlink:match("%[(.-)%]")
	return (name and name:find("Waylaid Crate", 1, true) == 1) and true or false
end

-- Use split in sections of their own (user, 2026-12-12: "potions, scrolls,
-- food and drink instead of one"): 1 potions, elixirs and flasks, 2 scrolls,
-- 3 food and drink, 4 the rest (Use). By the consumable subclass (1 potion, 2
-- elixir, 3 flask, 4 scroll, 5 food and drink); the old game files most of
-- them under 0, so by name too, and food and drink by the spell they cast.
local useRank = {}
local POTION_WORDS = { "Potion", "Elixir", "Flask", "Draught", "Tonic", "Philter" }
local function UseRank(id, link)
	if not id then return 4 end
	local r = useRank[id]
	if r then return r end
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	local sub
	if instant then
		local ok, v = pcall(function() return select(7, instant(id)) end)
		if ok then sub = v end
	end
	local name = link and link:match("%[(.-)%]")
	local potion = sub == 1 or sub == 2 or sub == 3
	if not potion and name then
		for _, w in ipairs(POTION_WORDS) do
			if name:find(w, 1, true) then potion = true break end
		end
	end
	local spell
	if GetItemSpell then
		local ok, v = pcall(GetItemSpell, id)
		if ok then spell = v end
	end
	if potion then
		r = 1
	elseif sub == 4 or (name and name:find("^Scroll of ")) then
		r = 2
	elseif sub == 5 or spell == "Food" or spell == "Drink" or spell == "Food & Drink" or spell == "Refreshment" then
		r = 3
	else
		r = 4
	end
	-- Kept once sure: not "the rest" while the item's data may still load.
	if r < 4 or (name and spell) then useRank[id] = r end
	return r
end

-- Items put in a section by hand, first in it, in this order (user,
-- 2026-12-12: the campfire kit into Cooking, first; then the flint and the
-- wood a campfire takes). Returns the section and the place.
local PINNED = {
	{ "Basic Campfire Kit", GROUP_COOK },
	{ "Flint and Tinder", GROUP_COOK },
	{ "Simple Wood", GROUP_COOK },
}
local PIN = {}
for i, p in ipairs(PINNED) do PIN[p[1]] = { g = p[2], at = i } end
local function Pinned(link)
	local name = link and link:match("%[(.-)%]")
	local p = name and PIN[name]
	if p then return p.g, p.at end
end
ns.bagPinned = Pinned

local function Group(t, bag, slot)
	if IsHearthstone(t.itemID) then return GROUP_HOME end
	local pin = Pinned(t.hyperlink)
	if pin then return pin end
	if t.itemID == SOUL_SHARD then return GROUP_SOUL end
	-- Incendicite Ore: Other, by hand (user, 2026-12-08); the game calls it
	-- a quest item.
	if t.itemID == 3340 or (t.hyperlink and t.hyperlink:find("[Incendicite Ore]", 1, true)) then return GROUP_ITEM end
	if IsJunk(t, bag, slot) then return GROUP_JUNK end
	if IsQuest(t, bag, slot) then return GROUP_QUEST end
	-- Waylaid Crates are filled with crafting goods: Crafting, not Use
	-- (user, 2026-12-07).
	if IsCrate(t) then return GROUP_CRAFT end
	local class, sub = ClassOf(t.itemID)
	if class == 6 then return GROUP_AMMO end
	if class == 2 or class == 4 then return GROUP_GEAR end
	if class == 0 then
		local r = UseRank(t.itemID, t.hyperlink)
		return r == 1 and GROUP_POTION or r == 2 and GROUP_SCROLL or r == 3 and GROUP_FOOD or GROUP_USE
	end
	if class == 9 then return GROUP_RECIPE end
	if class == 7 and TRADE_GROUP[sub] then return TRADE_GROUP[sub] end
	-- Ore the game files under something else (Incendicite Ore): Crafting
	-- too (user, 2026-12-07), with metal and stone.
	local name = t.hyperlink and t.hyperlink:match("%[(.-)%]")
	if name and name:find(" Ore$") then return GROUP_METAL end
	if class == 5 or class == 7 or IsCraftingReagent(t.itemID) then return GROUP_CRAFT end
	return GROUP_ITEM
end

ns.bagGroup = Group


-- Section colours: one frame per section in the Combined
-- Backpack (ShowSnake); in single bags a frame and tint per item. Scrap's
-- items get a dark veil.
local LOOK = {
	[GROUP_GEAR] = { color = { 1, 0.55, 0.1 }, tint = 0.15 },
	[GROUP_POTION] = { color = { 1, 0.4, 0.5 }, tint = 0.15 },
	[GROUP_SCROLL] = { color = { 0.75, 0.75, 1 }, tint = 0.15 },
	[GROUP_FOOD] = { color = { 0.55, 0.85, 0.3 }, tint = 0.15 },
	[GROUP_USE] = { color = { 0.2, 0.9, 0.85 }, tint = 0.15 },
	[GROUP_AMMO] = { color = { 0.85, 0.7, 0.45 }, tint = 0.15 },
	[GROUP_SOUL] = { color = { 0.95, 0.35, 0.65 }, tint = 0.15 },
	[GROUP_HERB] = { color = { 0.4, 0.85, 0.55 }, tint = 0.15 },
	[GROUP_CLOTH] = { color = { 0.85, 0.85, 0.95 }, tint = 0.12 },
	[GROUP_LEATHER] = { color = { 0.75, 0.55, 0.35 }, tint = 0.15 },
	[GROUP_METAL] = { color = { 0.65, 0.7, 0.75 }, tint = 0.12 },
	[GROUP_COOK] = { color = { 1, 0.65, 0.45 }, tint = 0.15 },
	[GROUP_ELEMENT] = { color = { 0.45, 0.8, 1 }, tint = 0.15 },
	[GROUP_ENCHANT] = { color = { 0.7, 0.5, 1 }, tint = 0.15 },
	[GROUP_PARTS] = { color = { 0.9, 0.75, 0.3 }, tint = 0.15 },
	[GROUP_CRAFT] = { color = { 0.35, 0.6, 1 }, tint = 0.18 },
	[GROUP_RECIPE] = { color = { 0.85, 0.4, 1 }, tint = 0.15 },
	-- Everything without a section of its own: "Other", white (user, 2026-12-07).
	[GROUP_ITEM] = { color = { 0.85, 0.85, 0.85 }, tint = 0.08 },
	[GROUP_QUEST] = { color = { 1, 0.82, 0 }, tint = 0.15 },
	[GROUP_JUNK] = { color = { 0.75, 0.2, 0.2 }, veil = 0.45 },
}
ns.bagLook = LOOK

-- ------------------------------------------------------------ prices
local shownPrices = false
local scrapText

-- Height of the price strip under each cell; the rows of the bag are pushed
-- apart by as much (SpreadRows below).
local STRIP = 12
-- No prices on the slots (user, 2026-12-25): on hover only, in the item's
-- tooltip. Scrap at the bottom stays; no Total (user, 2026-12-25). ROOM: a price strip's height.
local PRICES = false
local ROOM = PRICES and STRIP - 1 or 0

-- What we draw on a slot. Its parts are made when first shown (user,
-- 2026-12-30: 631 textures at the first opening, nearly all never seen).
local function PriceLabel(btn)
	btn.jdPrice = btn.jdPrice or { btn = btn }
	return btn.jdPrice
end

local Strip, Decorate, HideLabel
do -- (the 200-locals limit of the main chunk)
-- On a frame of its own above the button, so the button's own textures
-- never draw over it.
local function Holder(label)
	if not label.holder then
		label.holder = CreateFrame("Frame", nil, label.btn)
		label.holder:SetAllPoints(label.btn)
		label.holder:SetFrameLevel(label.btn:GetFrameLevel() + 5)
	end
	return label.holder
end

-- The icon keeps the whole cell; the price goes on a strip UNDER it, in the
-- room made by pushing the next row down (user, 2026-12-06).
function Strip(label)
	if label.fs then return end
	local btn, holder = label.btn, Holder(label)
	local bg = holder:CreateTexture(nil, "BACKGROUND")
	bg:SetColorTexture(0, 0, 0, 0.85)
	bg:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, 0)
	bg:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, 0)
	bg:SetHeight(STRIP - 1)
	bg:SetDrawLayer("BACKGROUND", 1)
	local fs = holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	fs:SetPoint("CENTER", bg, "CENTER", 0, 0)
	label.fs, label.bg = fs, bg
end

-- Section look: a tint or dark veil over the icon and a 2 px frame round
-- the cell and its strip.
local function Veil(label, r, g, b, a)
	local dim = label.dim
	if not dim then
		dim = Holder(label):CreateTexture(nil, "BACKGROUND", nil, 0)
		dim:SetPoint("TOPLEFT", label.btn, "TOPLEFT", 1, -1)
		dim:SetPoint("BOTTOMRIGHT", label.btn, "BOTTOMRIGHT", -1, 1)
		label.dim = dim
	end
	dim:SetColorTexture(r, g, b, a)
	dim:Show()
end
local function NoVeil(label) if label.dim then label.dim:Hide() end end

local function Edges(label)
	if label.edges then return label.edges end
	local btn, holder, edges = label.btn, Holder(label), {}
	local low = -ROOM
	for i, pts in ipairs({
		{ "TOPLEFT", 0, "TOPRIGHT", 0, true }, { "BOTTOMLEFT", low, "BOTTOMRIGHT", low, true },
		{ "TOPLEFT", 0, "BOTTOMLEFT", low, false }, { "TOPRIGHT", 0, "BOTTOMRIGHT", low, false },
	}) do
		local e = holder:CreateTexture(nil, "BORDER")
		e:SetPoint(pts[1], btn, pts[1], 0, pts[2])
		e:SetPoint(pts[3], btn, pts[3], 0, pts[4])
		if pts[5] then e:SetHeight(2) else e:SetWidth(2) end
		edges[i] = e
	end
	label.edges = edges
	return edges
end

-- boxed: the Combined Backpack in sections, each with one frame of its own
-- (ShowSnake); its items then keep the game's quality border, no frame or
-- tint of ours, only Scrap's veil (user, 2026-12-07).
function Decorate(label, group, faint, boxed)
	local look = group and LOOK[group]
	if boxed then
		if look and look.veil and not faint then Veil(label, 0, 0, 0, look.veil) else NoVeil(label) end
		for _, e in ipairs(label.edges or {}) do e:Hide() end
		return
	end
	if faint then
		NoVeil(label)
	elseif look and look.veil then
		Veil(label, 0, 0, 0, look.veil)
	elseif look and look.tint then
		local c = look.color
		Veil(label, c[1], c[2], c[3], look.tint)
	else
		NoVeil(label)
	end
	for _, e in ipairs(look and Edges(label) or label.edges or {}) do
		if look then
			local c = look.color
			e:SetColorTexture(c[1], c[2], c[3], faint and 0.35 or 0.95)
			e:Show()
		else
			e:Hide()
		end
	end
end

function HideLabel(label)
	if label.fs then
		label.fs:Hide()
		label.bg:Hide()
	end
	if label.trend then label.trend:Hide() end
	Decorate(label, nil)
end
end -- do (what is drawn on a slot)

local function HidePrices()
	for _, btn in ipairs(Buttons()) do
		if btn.jdPrice then HideLabel(btn.jdPrice) end
	end
	-- Buttons of bags closed meanwhile too.
	if ContainerFrameCombinedBags then
		for _, btn in ipairs({ ContainerFrameCombinedBags:GetChildren() }) do
			if btn.jdPrice then HideLabel(btn.jdPrice) end
		end
	end
	if scrapText then scrapText:Hide() end
	shownPrices = false
end

-- The font of the game's money line in a bag window.
local function MoneyFont(host)
	if not host then return end
	local money = host.MoneyFrame or (host:GetName() and _G[host:GetName() .. "MoneyFrame"])
	local copper = money and (money.CopperButton or (money:GetName() and _G[money:GetName() .. "CopperButton"]))
	local mfs = copper and copper.GetFontString and copper:GetFontString()
	if not mfs and copper and copper:GetName() then mfs = _G[copper:GetName() .. "Text"] end
	if mfs and mfs.GetFont then return mfs:GetFont() end
end
-- The bank view's totals in the same font (BankView).
ns.bagMoneyFont = function() return MoneyFont(ContainerFrameCombinedBags) end

-- The Combined Backpack's money line no bigger than the names on the tabs
-- (user, 2026-12-25): the game's own gold, silver and copper on the right get
-- that size, and Scrap takes it from them (MoneyFont). In the tabs' own font
-- too: the game's narrow outlined digits were not readable that small. A font
-- of ours on the buttons, so it stays when the game writes a new sum. on
-- false: the game's.
-- All of it, the tabs' names too, 30% bigger than the game's small text
-- (user, 2026-12-25: not readable).
local TEXT_SCALE = 1.3
local moneyFont
-- The row under the money, the currencies kept in sight there: their numbers
-- the same size. on false: the game's.
local tokenTexts = {}
local function TokenText(on, want)
	if not on then
		for fs, f in pairs(tokenTexts) do pcall(fs.SetFont, fs, f[1], f[2], f[3]) end
		wipe(tokenTexts)
		return
	end
	local function Walk(f, depth)
		if f.GetRegions then
			for _, fs in ipairs({ f:GetRegions() }) do
				if fs.GetObjectType and fs:GetObjectType() == "FontString" then
					local font, size, flags = fs:GetFont()
					if font and size and not tokenTexts[fs] then tokenTexts[fs] = { font, size, flags } end
					local own = tokenTexts[fs]
					if own and want > own[2] and math.abs(size - want) > 0.1 then fs:SetFont(own[1], want, own[3]) end
				end
			end
		end
		if depth < 3 and f.GetChildren then
			for _, c in ipairs({ f:GetChildren() }) do Walk(c, depth + 1) end
		end
	end
	if BackpackTokenFrame and want then Walk(BackpackTokenFrame, 0) end
end
local function SmallMoney(on)
	local host = ContainerFrameCombinedBags
	local money = host and (host.MoneyFrame or (host:GetName() and _G[host:GetName() .. "MoneyFrame"]))
	if not money then return end
	local want = host.jdTabs and host.jdTabs.used
	local face, small
	if GameFontNormalSmall then face, small = GameFontNormalSmall:GetFont() end
	want = want or small and math.floor(small * TEXT_SCALE + 0.5)
	pcall(TokenText, on, want)
	for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
		local b = money[key] or (money:GetName() and _G[money:GetName() .. key])
		local game = b and b.GetNormalFontObject and (b.jdFont or b:GetNormalFontObject())
		local font, size
		if game then font, size = game:GetFont() end
		if font and size and want then
			-- The button is as wide as its number and its coin: the coin's
			-- part read while the font is still the game's.
			if not b.jdFont then b.jdCoin = (b:GetWidth() or 0) - (b:GetTextWidth() or 0) end
			local coin = b.jdCoin or 0
			local new
			if on then
				moneyFont = moneyFont or CreateFont("BagAssistantMoneyFont")
				if b.jdFont ~= game or moneyFont.size ~= want then
					moneyFont:CopyFontObject(game)
					moneyFont:SetFont(face or font, want, "")
					moneyFont:SetShadowColor(0, 0, 0, 1)
					moneyFont:SetShadowOffset(1, -1)
					new = moneyFont
				end
				b.jdFont = game
			elseif b.jdFont then
				new, b.jdFont = game, nil
			end
			if new then
				b:SetNormalFontObject(new)
				if coin > 0 and coin < 40 then b:SetWidth((b:GetTextWidth() or 0) + coin) end
			end
		end
	end
	if moneyFont then moneyFont.size = want end
end

local function ScrapLabel()
	local host = ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() and ContainerFrameCombinedBags
		or BagFrames()[1]
	if not host then return end
	-- On a frame of its own above the bag's money line, which would cover it.
	if not scrapText then
		local holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(1, 1)
		scrapText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		scrapText.holder = holder
	end
	local holder = scrapText.holder
	holder:SetParent(host)
	holder:SetFrameLevel(host:GetFrameLevel() + 50)
	holder:ClearAllPoints()
	-- In the money line's row, on its empty left side (user, 2026-12-08:
	-- not in the row under it).
	local money = host.MoneyFrame or (host:GetName() and _G[host:GetName() .. "MoneyFrame"])
	-- The Combined Backpack only: a single backpack is too narrow for both.
	if host == ContainerFrameCombinedBags and money and money:IsShown() then
		holder:SetPoint("LEFT", money, "LEFT", 8, 0)
	else
		holder:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 16, 13)
	end
	holder:Show()
	scrapText:ClearAllPoints()
	scrapText:SetPoint("LEFT", holder, "LEFT", 0, 0)
	-- The same font as the game's own money on the right (user, 2026-12-06:
	-- ours was smaller).
	SmallMoney(true)
	local font, size, flags = MoneyFont(host)
	if font and size then
		scrapText:SetFont(font, size, flags)
	else
		scrapText:SetFontObject("NumberFontNormal")
	end
	return scrapText
end

-- Scrap's sum written up to the game's own money on the right: with no room
-- for all of it without the copper, then without the silver. Again when the window gets another width (LayoutCombined).
function ns.bagFitScrap()
	local junk, host = scrapText and scrapText.junk, ContainerFrameCombinedBags
	if not junk then return end
	local room
	local money = host and scrapText.holder:GetParent() == host
		and (host.MoneyFrame or (host:GetName() and _G[host:GetName() .. "MoneyFrame"]))
	if money and money:IsShown() and money:GetLeft() then
		for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			local b = money[key] or (money:GetName() and _G[money:GetName() .. key])
			local l = b and b:IsShown() and b:GetLeft()
			if l then room = math.min(room or l, l) end
		end
		room = room and room - money:GetLeft() - 8 - 10
	end
	for drop = 0, 2 do
		scrapText:SetText("|cffffcc63Scrap:|r " .. Coins(junk, drop))
		if not room or (scrapText:GetStringWidth() or 0) <= room then return end
	end
end

-- What the Scrap addon will get for the items it marked to sell (user,
-- 2026-12-06): its own list, through its public Scrap:IterateJunk().
local function JunkValue()
	local S = _G.Scrap
	if type(S) ~= "table" or type(S.IterateJunk) ~= "function" then return end
	local ok, sum = pcall(function()
		local total = 0
		for bag, slot in S:IterateJunk() do
			local t = Item(bag, slot)
			local v = t and StackValue(t)
			if v then total = total + v end
		end
		return total
	end)
	return ok and sum or nil
end

-- ------------------------------------------------------------ bigger slots
-- The bags bigger so the prices fit at full size, the same size in every slot
-- (user, 2026-12-06: "bigger, not smaller"). The game sets the bags' scale
-- itself (to fit the screen); ours multiplies it, from 1.15 up to as much as
-- the longest price needs, at most 1.3 (1.6 was too big, user); past that the
-- prices get smaller, all alike.
local BAG_SCALE = 1.15
-- Then the whole window and all in it 15% smaller (user, 2026-12-07: 33%
-- was too much), the prices with it.
local BAG_SIZE = 0.85

local function ScaleBags()
	if ns.Off() then return end -- turned off (Options)
	local frames = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, fr in pairs(frames) do
		if fr and fr:IsShown() then
			local cur = fr:GetScale() or 1
			-- The game's own scale: what it set since we last did, or what we
			-- multiplied last time.
			if not fr.jdScaled or math.abs(cur - fr.jdScaled) > 0.001 then fr.jdGame = cur end
			local want = (fr.jdGame or cur) * BAG_SCALE * BAG_SIZE
			if math.abs(cur - want) > 0.001 then
				fr:SetScale(want)
				-- A dragged window stays where it was on screen.
				if ns.bagPlaceMoved then pcall(ns.bagPlaceMoved, fr) end
			end
			fr.jdScaled = want
		end
	end
end

local function WantScale(base, fitted)
	if not (base and fitted and fitted > 0) then return end
	-- Scale zooms the slot and the text alike, so the fitted size stays: the
	-- text on screen is fitted * scale; wanted as big as full size at 1.15.
	local want = math.min(1.3, math.max(1.15, 1.15 * base / fitted))
	if math.abs(want - BAG_SCALE) > 0.02 then
		BAG_SCALE = want
		pcall(ScaleBags)
	end
end

-- The whole price in the slot (user, 2026-12-06: "2 25" ran out of it), and
-- one size for every slot (user: some prices were smaller than others): the
-- biggest size at which the longest of them still fits.
-- The price at the font's full size, always the same size (user, 2026-12-07:
-- shrinking every price to fit the longest made them all tiny). A price too
-- long for its cell (gold items) leaves out copper, then silver; the item's
-- tooltip has the exact price.
-- No vendor price: the auction price Auctionator keeps (one item), shown
-- light blue; none either: a grey dash, it does not sell (user, 2026-12-07:
-- "where is the price?").
-- Auction House Assistant's price only (user, 2026-12-21: its median from
-- the last look, less 1 copper; "no Auctionator"): none, the vendor's.
local function AuctionPrice(id, link)
	if not AuctionHouseAssistant_Price then return end
	local ok, a = pcall(AuctionHouseAssistant_Price, id, link)
	if ok and type(a) == "number" and a > 0 then return a end
end
ns.bagAuctionPrice = AuctionPrice

-- What a stack is worth (user, 2026-12-13: "everything by the auction"): the
-- auction price for one (AuctionPrice), times the stack; the
-- vendor's price when the auction has none. The strip and the
-- sort all go by it; Scrap's sum stays the vendor's (JunkValue). Second
-- value: true when it is the auction's. 0 when nobody buys it, nil while
-- the vendor price is still loading.
local function Value(t)
	local a = AuctionPrice(t.itemID, t.hyperlink)
	if a then return a * (t.stackCount or 1), true end
	return StackValue(t), false
end
local NO_SALE = "|cff808080-|r"
ns.bagNoSale = NO_SALE

local function FitPrice(btn, fs, value)
	local font = fs:GetFont()
	fs.baseSize = fs.baseSize or select(2, fs:GetFont()) or 10
	if font then fs:SetFont(font, math.floor(fs.baseSize + 0.5), "OUTLINE") end
	local room = (btn:GetWidth() or 37) - 2
	for drop = 0, 2 do
		fs:SetText(Short(value, drop))
		if (fs:GetStringWidth() or 0) <= room then return end
	end
end

-- For the Bank and Guild bank tabs (BankView.lua).
ns.bagSellPrice, ns.bagShort, ns.bagCoins, ns.bagStrip = SellPrice, Short, Coins, STRIP
ns.bagPrices = PRICES

local Plan -- below, with the sorting
local VisualPlan -- below, before the layout
local LABEL_H -- below, with the layout

local function ShowPrices()
	local shown = {}
	for _, btn in ipairs(Buttons()) do
		local bag, slot = BagOf(btn), btn:GetID()
		local t = bag and slot and Item(bag, slot)
		local label = PriceLabel(btn)
		local v, fromAH
		if t and PRICES then v, fromAH = Value(t) end
		local cb = ContainerFrameCombinedBags
		local boxed = (cb and cb.jdBoxed and btn:GetParent() == cb)
			or (btn.jdInBox and bag == ((Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or 5))
		-- The game's own layout in combat (LayoutCombined): no strips, frames
		-- or prices of ours on it.
		local gameLayout = cb and cb.jdGameLayout and btn:GetParent() == cb
		if gameLayout then
			HideLabel(label)
		else
			if t then
				Decorate(label, Group(t, bag, slot), nil, boxed)
			else
				Decorate(label, nil, true, boxed)
			end
			-- The strip under every item (the icon sits above it), the price on it
			-- when it sells.
			-- None under ammo and shards in the Combined Backpack's rows
			-- (LayoutCombined: their rows have no room for it).
			if PRICES then Strip(label) end
			if PRICES and t and not btn.jdHalf and not btn.jdNoStrip then label.bg:Show() elseif label.bg then label.bg:Hide() end
			-- Dimmed by the bag search: no price on it (user, 2026-12-07).
			local ov = btn.searchOverlay
			local filtered = t and (t.isFiltered or (ov and ov.IsShown and ov:IsShown()))
			-- The auction's price light blue, the vendor's white (Value).
			if PRICES and v and v > 0 and not filtered and not btn.jdHalf and not btn.jdNoStrip then
				if fromAH then label.fs:SetTextColor(0.45, 0.8, 1) else label.fs:SetTextColor(1, 1, 1) end
				FitPrice(btn, label.fs, v)
				shown[#shown + 1] = label.fs
				label.fs:Show()
			elseif PRICES and v == 0 and not filtered and not btn.jdHalf and not btn.jdNoStrip then
				label.fs:SetTextColor(1, 1, 1)
				label.fs:SetText(NO_SALE)
				label.fs:Show()
			elseif label.fs then
				label.fs:Hide()
			end
			-- No arrows of price moves (Auction House Assistant's) on the slots
			-- (user, 2026-12-25).
		end
	end
	local tl = ScrapLabel()
	if tl then
		local junk = JunkValue()
		tl.junk = junk and junk > 0 and junk or nil
		ns.bagFitScrap()
		tl:SetShown(tl.junk ~= nil)
	end
	shownPrices = true
end

-- Always on while the bags are open (user, 2026-12-06: not only with Alt).
local function RefreshPrices()
	if ns.Off() then return end -- turned off (Options)
	if #BagFrames() > 0 then
		ShowPrices()
	elseif shownPrices then
		HidePrices()
	end
end

-- ------------------------------------------------------------ sort by price
-- The bag's layout is ours (LayoutCombined below draws it): the slots of the
-- normal bags bag by bag, row after row in the Combined Backpack's number of
-- columns, every row full from the top, the short one at the bottom (user,
-- 2026-12-07). The hearthstone, if any, is the first slot, drawn as one cell
-- outside, left of the grid. Worked out from the bags alone, so sorting works
-- on any character right away, bags never opened (user: a new character
-- was not sorted).
local function Combined()
	return not (GetCVarBool and GetCVarBool("combinedBags") == false)
end

local function Columns()
	local n = type(BagAssistantDB) == "table" and BagAssistantDB.bagCols
		or type(BagAssistantGlobal) == "table" and BagAssistantGlobal.bagCols
	return (type(n) == "number" and n >= 4 and n <= 30) and n or 10
end

local function SlotOrder()
	local list = {}
	for bag = 0, LastBag() do
		if PlainBag(bag) then
			for slot = 1, NumSlots(bag) do list[#list + 1] = { bag = bag, slot = slot } end
		end
	end
	if not Combined() or #list == 0 then return list end
	local hasHome = false
	for _, s in ipairs(list) do
		local t = Item(s.bag, s.slot)
		if t and IsHearthstone(t.itemID) then hasHome = true break end
	end
	local C, order, start = Columns(), {}, 1
	if hasHome and #list > 1 then
		order[1] = { bag = list[1].bag, slot = list[1].slot, home = true }
		start = 2
	end
	for i = start, #list do
		local k = i - start
		order[#order + 1] = { bag = list[i].bag, slot = list[i].slot, row = math.floor(k / C), col = k % C }
	end
	return order
end

local function Key(t)
	return t and ((t.hyperlink or tostring(t.itemID)) .. "#" .. (t.stackCount or 1)) or ""
end

-- What is made of one material goes right before it: the bolt, then its cloth;
-- bar and ore, cured hide and hide too (user, 2026-12-28). Leathers are not
-- here: each is made of the one before, all would be one heap.
do -- the file is at Lua's 200 locals
	local MADE = {
		[2996] = 2589, [2997] = 2592, [4305] = 4306, [4339] = 4338, [14048] = 14047, -- bolts: linen, wool, silk, mageweave, rune
		[14342] = 14256, -- mooncloth: felcloth
		[2840] = 2770, [3576] = 2771, [2842] = 2775, [3575] = 2772, [3577] = 2776, -- bars: copper, tin, silver, iron, gold
		[3860] = 3858, [6037] = 7911, [12359] = 10620, [11371] = 11370, -- mithril, truesilver, thorium, dark iron
		[4231] = 783, [4233] = 4232, [4236] = 4235, [8172] = 8169, [15407] = 8171, -- cured hides: light to rugged
	}
	-- The pair an item is of (its material's id) and its place there.
	function ns.bagPair(id)
		local raw = MADE[id]
		return raw or id, raw and 1 or 2
	end
end

-- top: the dearest price for one in the item's pair (SortItems). An item's own stacks: the full
-- ones, then what is left over (user, 2026-12-28).
local function ItemOrder(a, b)
	if a.g ~= b.g then return a.g < b.g end
	local _, pa = Pinned(a.t.hyperlink)
	local _, pb = Pinned(b.t.hyperlink)
	pa, pb = pa or 1000, pb or 1000
	if pa ~= pb then return pa < pb end
	if a.top ~= b.top then return a.top > b.top end
	if a.pair ~= b.pair then return a.pair < b.pair end
	if a.t.itemID ~= b.t.itemID then return a.place < b.place end
	if a.one ~= b.one then return a.one > b.one end
	if (a.t.stackCount or 1) ~= (b.t.stackCount or 1) then return (a.t.stackCount or 1) > (b.t.stackCount or 1) end
	return a.key < b.key
end

-- All stacks of one item side by side in its section (user, 2026-12-24: the
-- small stacks of Runecloth went after dearer items, away from the full
-- ones). The items by the price for one (user, 2026-12-28: by the whole stack
-- they changed places with every piece looted).
local function SortItems(items)
	local top = {}
	for _, it in ipairs(items) do
		it.pair, it.place = ns.bagPair(it.t.itemID)
		local k = it.g .. ":" .. it.pair
		-- No price known (-1): last, however many.
		it.one = it.v > 0 and it.v / math.max(1, it.t.stackCount or 1) or it.v
		if not top[k] or it.one > top[k] then top[k] = it.one end
	end
	for _, it in ipairs(items) do it.top = top[it.g .. ":" .. it.pair] end
	table.sort(items, ItemOrder)
end

-- Sections side by side over the given columns, each with as many columns
-- as it needs plus a share of the spare ones by its size (user, 2026-12-06).
-- Adds to places/used/blockOf; false when they don't fit.
local function LayOut(cols, groups, total, places, used, blockOf)
	local col = 1
	for _, gr in ipairs(groups) do
		local room, c = 0, 0
		while room < gr.n and col <= #cols do
			room = room + #cols[col]
			col, c = col + 1, c + 1
		end
		if room < gr.n then return false end
		gr.cols, gr.extra = c, 0
	end
	-- The spare columns: whole parts first, then the biggest remainders.
	local spare = #cols - (col - 1)
	if spare > 0 and total > 0 then
		local given = 0
		for _, gr in ipairs(groups) do
			local share = spare * gr.n / total
			gr.extra = math.floor(share)
			gr.rest = share - gr.extra
			given = given + gr.extra
		end
		local byRest = {}
		for k, gr in ipairs(groups) do byRest[k] = gr end
		table.sort(byRest, function(a, b)
			if a.rest ~= b.rest then return a.rest > b.rest end
			return a.n > b.n
		end)
		for k = 1, spare - given do byRest[k].extra = byRest[k].extra + 1 end
	end
	col = 1
	for _, gr in ipairs(groups) do
		local block = {}
		for _ = 1, gr.cols + gr.extra do
			if cols[col] then
				for _, s in ipairs(cols[col]) do block[#block + 1] = s end
			end
			col = col + 1
		end
		if #block < gr.n then return false end
		for k, s in ipairs(block) do
			local key = s.bag .. ":" .. s.slot
			blockOf[key] = gr.g
			if k <= gr.n then places[#places + 1] = s used[key] = true end
		end
	end
	return true
end

-- Where the sorted items go: the hearthstone into its own cell; each section
-- whole columns of its own, filled top to bottom (user, 2026-12-06). blockOf
-- names the section of every cell. When they don't fit, or the bags are not
-- combined: one after another, as before.
local function Places(order, items)
	local home, byCol = nil, {}
	for _, s in ipairs(order) do
		if s.home then
			home = s
		elseif s.col then
			byCol[s.col + 1] = byCol[s.col + 1] or {}
			table.insert(byCol[s.col + 1], s)
		end
	end
	local cols = {}
	for c = 1, #byCol do
		if byCol[c] then
			table.sort(byCol[c], function(a, b) return a.row < b.row end)
			cols[#cols + 1] = byCol[c]
		end
	end
	if #cols == 0 then return order end
	local groups, i = {}, 1
	while i <= #items do
		local g, n = items[i].g, 0
		while items[i + n] and items[i + n].g == g do n = n + 1 end
		groups[#groups + 1] = { g = g, n = n }
		i = i + n
	end
	local places, used, blockOf = {}, {}, {}
	local first, total = 1, #items
	if home and groups[1] and groups[1].g == GROUP_HOME then
		places[1] = home
		used[home.bag .. ":" .. home.slot] = true
		first, total = 2, total - groups[1].n
	end
	local rest = {}
	for k = first, #groups do rest[#rest + 1] = groups[k] end
	if not LayOut(cols, rest, total, places, used, blockOf) then
		-- Too many sections for whole columns each (user, 2026-12-07: then it
		-- went row by row, all mixed): down each column in turn, one section
		-- right after the other, so they still read as vertical bands.
		for key in pairs(blockOf) do blockOf[key] = nil end
		for key in pairs(used) do used[key] = nil end
		for k = #places, first, -1 do places[k] = nil end
		local cells = {}
		for _, c in ipairs(cols) do
			for _, cell in ipairs(c) do cells[#cells + 1] = cell end
		end
		local n = 0
		for _, gr in ipairs(rest) do
			for _ = 1, gr.n do
				n = n + 1
				local cell = cells[n]
				if not cell then return order end
				local key = cell.bag .. ":" .. cell.slot
				places[#places + 1] = cell
				used[key] = true
				blockOf[key] = gr.g
			end
		end
	end
	for _, s in ipairs(order) do
		if not used[s.bag .. ":" .. s.slot] then places[#places + 1] = s end
	end
	return places, blockOf
end

-- The plan: slots in the order the sorted items fill them, the sorted items,
-- and the sections' columns. nil while the game is moving something, if
-- stopOnLock.
function Plan(stopOnLock)
	local order = SlotOrder()
	local items = {}
	local homeCell = order[1] and order[1].home
	local homeTaken = false
	for _, s in ipairs(order) do
		local t = Item(s.bag, s.slot)
		if t then
			if t.isLocked and stopOnLock then return nil end
			local g = Group(t, s.bag, s.slot)
			-- One hearthstone in its own cell; any other is an ordinary item.
			if g == GROUP_HOME then
				if homeCell and not homeTaken then homeTaken = true else g = GROUP_ITEM end
			end
			items[#items + 1] = { t = t, v = Value(t) or -1, key = Key(t), g = g }
		end
	end
	SortItems(items)
	local places, blockOf = Places(order, items)
	return places, items, blockOf
end

local sorting, sortTicker, sortSteps, sortQuiet
local autoBroken -- a run hit MAX_STEPS: no more automatic runs this session
local MAX_STEPS = 400

-- Every sort run and why it ended, for the debug dump (user, 2026-12-07:
-- "stop guessing"). The last 30 lines.
local sortLog, stepWhy = {}, nil
local function LogSort(text)
	sortLog[#sortLog + 1] = date("%H:%M:%S") .. " " .. text
	while #sortLog > 30 do table.remove(sortLog, 1) end
end

local function StopSort(msg)
	if sorting then
		LogSort("stop: " .. (msg or stepWhy or "done") .. ", moves " .. tostring(sortSteps)
			.. (sortQuiet and " (auto)" or ""))
	end
	sorting = false
	if sortTicker then sortTicker:Cancel() sortTicker = nil end
	if msg and not sortQuiet and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd200Bags:|r " .. msg) end
	C_Timer.After(0.2, RefreshPrices)
end

-- One move; false when nothing is left to do.
local function SortStep()
	-- Wanted: by section, then stack value, high to low; unknown and
	-- unsellable last. order: the slots in the order they get filled.
	local order, items = Plan(true)
	if not order then return true end -- the game is still moving something
	local cur = {}
	for i, s in ipairs(order) do cur[i] = Item(s.bag, s.slot) or false end
	for i = 1, #items do
		local want = items[i]
		if Key(cur[i] or nil) ~= want.key then
			local j
			for k = i + 1, #order do
				if cur[k] and Key(cur[k]) == want.key then j = k break end
			end
			if not j then
				stepWhy = "item " .. i .. " (" .. tostring(want.t.itemID) .. ") not found further on"
				return false
			end
			local a, b = order[i], order[j]
			local here = cur[i]
			if here and here.itemID == want.t.itemID then
				-- Same item, other stack: dropping on it would merge them. Move
				-- the one in the way to an empty slot first.
				local e
				for k = #order, i + 1, -1 do
					if not cur[k] then e = k break end
				end
				if not e then
					stepWhy = "no empty slot to unmerge item " .. i
					return false
				end
				Pickup(a.bag, a.slot)
				Pickup(order[e].bag, order[e].slot)
			else
				Pickup(b.bag, b.slot)
				Pickup(a.bag, a.slot) -- empty: a move; taken: a swap
			end
			if GetCursorInfo() then ClearCursor() end
			return true
		end
	end
	return false
end

-- quiet: the automatic run; no chat lines, leaves the cursor alone.
local function StartSort(quiet)
	if sorting then
		if not quiet then sortQuiet = false StopSort("sorting stopped.") end
		return
	end
	sortQuiet = quiet and true or false
	if InCombatLockdown() then StopSort("not in combat.") return end
	if GetCursorInfo() then
		if quiet then return end
		ClearCursor()
	end
	sorting, sortSteps, stepWhy = true, 0, nil
	LogSort("start" .. (quiet and " (auto)" or ""))
	sortTicker = C_Timer.NewTicker(0.12, function()
		local ok, err = pcall(function()
			if InCombatLockdown() then StopSort("stopped: combat.") return end
			if GetCursorInfo() then StopSort("stopped.") return end
			sortSteps = sortSteps + 1
			if sortSteps > MAX_STEPS then
				if sortQuiet then autoBroken = true end
				StopSort("stopped after " .. MAX_STEPS .. " moves.")
				return
			end
			if not SortStep() then StopSort() end
		end)
		if not ok then
			StopSort()
			if BagAssistant_ReportError then BagAssistant_ReportError("BagValue sort", err) end
		end
	end)
end

-- ------------------------------------------------------------ automatic sort
-- Always on, no button (user, 2026-12-06: "auto-sort, why the icon"). Only
-- while the bags are closed, so the moving is never seen (user): when they
-- close, when loot lands in them, after combat and after a vendor, mailbox,
-- bank, auction house or trade closes (never while one is open).
local function Shown(name)
	local f = _G[name]
	return f and f.IsShown and f:IsShown()
end

local function Busy()
	if InCombatLockdown() or GetCursorInfo() then return true end
	for _, n in ipairs({ "MerchantFrame", "MailFrame", "BankFrame", "AuctionFrame", "AuctionHouseFrame",
		"TradeFrame", "GuildBankFrame", "SendMailFrame" }) do
		if Shown(n) then return true end
	end
	return false
end

-- Off in the options (BagAssistantDB.noBagSort): prices stay, no moving.
local function AutoSortOff()
	return type(BagAssistantDB) == "table" and BagAssistantDB.noBagSort and true or false
end

-- Items are no longer moved (user, 2026-12-07: moving them only while the
-- bags were closed left them mixed every time the layout changed): the
-- Combined Backpack shows every cell where its item belongs (VisualPlan).

-- ------------------------------------------------------------ a split stack
-- Part of a stack split off and held on the cursor (user, 2026-12-24: with
-- the sections there was nowhere near to put it): an empty slot is shown
-- right after that stack for as long as it is held (VisualPlan). split: the
-- stack's slot and item; nil when nothing split is held.
local split
local function SplitHeld()
	if not split then return false end
	local kind, id = GetCursorInfo()
	return kind == "item" and (id == split.id or not split.id)
end

-- The empty slot to show there, taken out of its list: from the stack's own
-- bag when that is a reagent bag, quiver or soul bag with room, else the
-- last empty slot of the normal bags (loot fills the first ones).
local function TakeGap(empties, ...)
	for _, list in ipairs({ ... }) do
		for i = #list, 1, -1 do
			if list[i].bag == split.bag then return table.remove(list, i) end
		end
	end
	return table.remove(empties)
end

-- ------------------------------------------------------------ the bag's tabs
-- A row of tabs under the search (user, 2026-12-24), one for each kind of
-- item: its own items, with no header strips or borders, then the empty slot.
-- No tab for the whole bag (user, 2026-12-25); the whole bag, in its sections,
-- only while something is typed in the search, or it would miss the other tabs.
local TAB_H = 42
-- This room under them, then the items (user, 2026-12-25: the tabs and the
-- items ran together); the line between them is the tabs' own.
local TAB_GAP = 14
local BAG_TABS = {
	{ key = "gear", label = "Gear", icon = "INV_Chest_Chain" },
	{ key = "use", label = "Use", icon = "INV_Potion_54" },
	{ key = "shards", label = "Shards", icon = "INV_Misc_Gem_Amethyst_02" },
	{ key = "mats", label = "Materials", icon = "INV_Fabric_Linen_01" },
	{ key = "recipes", label = "Recipes", icon = "INV_Scroll_03" },
	{ key = "reagents", label = "Reagents", icon = "INV_Misc_Bag_10_Green" },
	{ key = "quest", label = "Quest", icon = "INV_Misc_Note_01" },
	{ key = "scrap", label = "Scrap", icon = "INV_Misc_Bone_HumanSkull_01" },
	{ key = "other", label = "Other", icon = "INV_Misc_Gear_01" },
}
local TAB_OF = {
	[GROUP_GEAR] = "gear", [GROUP_QUEST] = "quest", [GROUP_JUNK] = "scrap",
	[GROUP_USE] = "use", [GROUP_POTION] = "use", [GROUP_SCROLL] = "use", [GROUP_FOOD] = "use",
	[GROUP_HERB] = "mats", [GROUP_CLOTH] = "mats", [GROUP_LEATHER] = "mats", [GROUP_METAL] = "mats",
	[GROUP_COOK] = "mats", [GROUP_ELEMENT] = "mats", [GROUP_ENCHANT] = "mats", [GROUP_PARTS] = "mats",
	[GROUP_CRAFT] = "mats", [GROUP_SOUL] = "shards", [GROUP_RECIPE] = "recipes",
}
-- The open one; the last one again when the bag opens. counts: the items in
-- each, by the last plan (an empty one is greyed). whole: the whole bag was
-- laid out last (Searching). back: the tab to go back to when the bag shuts,
-- after the reagent bag's slot opened it on Reagents (WatchBagFrames).
local bagTab = { open = "gear", counts = {} }
local function Searching()
	local text = BagItemSearchBox and BagItemSearchBox:GetText()
	return text ~= nil and text ~= "" and text ~= SEARCH
end
-- A soul bag worn in the reagent bag's slot: by its family (4), or by the
-- bag itself (containers, 1: soul bag, 1). A field: no locals left here.
function bagTab.SoulWorn()
	if NumSlots(REAGENT_BAG) == 0 then return false end
	if Container.GetContainerNumFreeSlots then
		local ok, _, family = pcall(Container.GetContainerNumFreeSlots, REAGENT_BAG)
		if ok and type(family) == "number" and math.floor(family / 4) % 2 == 1 then return true end
	end
	if not (Container.ContainerIDToInventoryID and GetInventoryItemID) then return false end
	local ok, id = pcall(function() return GetInventoryItemID("player", Container.ContainerIDToInventoryID(REAGENT_BAG)) end)
	if not (ok and id) then return false end
	local class, sub = ClassOf(id)
	return class == 1 and sub == 1
end
-- All in the reagent bag on a tab of its own, whatever it is (user,
-- 2026-12-25); but soul shards on Shards from any bag (user, 2026-12-26: they
-- were on Reagents, their bag worn in that slot). soul: SoulWorn.
local function TabOf(g, bag, soul)
	if g == GROUP_SOUL then return "shards" end
	return bag == REAGENT_BAG and not soul and "reagents" or TAB_OF[g] or "other"
end
-- Shards: on a warlock only (or with something in it), no use to others.
-- Reagents: with a reagent bag on, not a soul bag in its slot.
local function TabShown(key)
	if key == "reagents" then return NumSlots(REAGENT_BAG) > 0 and not bagTab.SoulWorn() end
	if key ~= "shards" or bagTab.open == key or (bagTab.counts[key] or 0) > 0 then return true end
	return UnitClass ~= nil and select(2, UnitClass("player")) == "WARLOCK"
end

-- A button out of sight, or back: seen by nobody, taking no click. All back
-- when the bag shuts, so none stays unseen in another window.
local goneBtns = {}
local function SetGone(b, gone)
	gone = gone or nil
	if gone == b.jdGone then return end
	b:SetAlpha(gone and 0 or 1)
	b:EnableMouse(not gone)
	b.jdGone, goneBtns[b] = gone, gone
end

-- An empty slot after the items: fainter, no number on it (user, 2026-12-25).
ns.bagFreeAlpha = 0.7 -- the bank view's empty cells too
local freeBtns = {}
local function SetFree(b, free)
	free = free or nil
	if free == b.jdFree then return end
	if not b.jdGone then b:SetAlpha(free and ns.bagFreeAlpha or 1) end
	b.jdFree, freeBtns[b] = free, free
end
local function AllBack()
	for b in pairs(goneBtns) do SetGone(b, nil) end
	for b in pairs(freeBtns) do SetFree(b, nil) end
end

-- The row itself: top left corner at x, y of the bag, as wide as the grid.
-- Always one row, every name in it, all the tabs equally wide (user,
-- 2026-12-25).
local function ShowTabs(frame, x, y, width)
	local row = frame.jdTabs
	if not row then
		row = CreateFrame("Frame", nil, frame)
		row.tabs = {}
		for i, def in ipairs(BAG_TABS) do
			local b = CreateFrame("Button", nil, row)
			b.bg = b:CreateTexture(nil, "BACKGROUND")
			b.bg:SetAllPoints()
			b.bg:SetColorTexture(unpack(ns.Look.BUTTON))
			b.line = b:CreateTexture(nil, "BORDER")
			b.line:SetHeight(2)
			b.line:SetPoint("BOTTOMLEFT")
			b.line:SetPoint("BOTTOMRIGHT")
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetSize(22, 22)
			b.icon:SetPoint("TOP", 0, -3)
			b.icon:SetTexture("Interface\\Icons\\" .. def.icon)
			b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			b.fs:SetPoint("BOTTOM", 0, 4)
			b.fs:SetText(def.label)
			b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
			b:GetHighlightTexture():SetVertexColor(0.35, 0.75, 0.85, 0.12)
			b:SetScript("OnClick", function()
				local searching = Searching()
				if bagTab.open == def.key and not searching then return end
				bagTab.open, bagTab.back = def.key, nil
				-- The tab, not the whole bag any more.
				if searching then BagItemSearchBox:SetText("") end
				-- The window's top stays where it is as its height changes:
				-- the tabs do not move from under the mouse.
				local l, t = frame:GetLeft(), frame:GetTop()
				frame.jdKeepTop = l and t and { l, t } or nil
				ns.bagRelayout()
			end)
			row.tabs[i] = b
		end
		frame.jdTabs = row
	end
	row:SetFrameLevel(frame:GetFrameLevel() + 5)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
	local shown = 0
	for i, def in ipairs(BAG_TABS) do
		local is = TabShown(def.key)
		row.tabs[i]:SetShown(is)
		if is then shown = shown + 1 end
	end
	local w = width / shown
	-- One font for all the names, the longest within its tab: the game's, a
	-- point smaller at most (smaller ones were not readable), else the game's
	-- narrow one, as tall; the game's smaller still only with no narrow one.
	if not row.face then
		local face, size, flags = row.tabs[1].fs:GetFont()
		if face and size then row.face, row.size, row.flags = face, math.floor(size * TEXT_SCALE + 0.5), flags end
	end
	local function Fits(face, size)
		local long = 0
		for _, b in ipairs(row.tabs) do
			local ok, set = pcall(b.fs.SetFont, b.fs, face, size, row.flags)
			if not ok or set == false then return false end
			if b:IsShown() then long = math.max(long, b.fs:GetStringWidth() or 0) end
		end
		row.used = size
		return long <= w - 4
	end
	if row.face and not (Fits(row.face, row.size) or Fits(row.face, row.size - 1)) then
		local fits
		for _, face in ipairs({ "Fonts\\ARIALN.TTF", row.face }) do
			for size = row.size, 7, -1 do
				fits = Fits(face, size)
				if fits then break end
			end
			if fits then break end
		end
	end
	row:SetSize(width, TAB_H)
	local at = 0
	for i, def in ipairs(BAG_TABS) do
		local b, on, n = row.tabs[i], bagTab.open == def.key and not bagTab.whole, bagTab.counts[def.key] or 0
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", row, "TOPLEFT", at * w, 0)
		if b:IsShown() then at = at + 1 end
		b:SetSize(w - 2, TAB_H)
		b.line:SetColorTexture(unpack(ns.Look.DIM))
		b.bg:SetColorTexture(unpack(on and ns.Look.PICKED or ns.Look.BUTTON))
		-- Nothing in it: greyed, still there, so the others keep their places.
		b.icon:SetDesaturated(n == 0)
		local c = on and ns.Look.GOLD or n == 0 and { 0.36, 0.42, 0.44 } or ns.Look.WHITE
		b.fs:SetTextColor(c[1], c[2], c[3])
	end
	row:Show()
end

-- ------------------------------------------------------------ the bag's plan
-- Where each slot of the normal bags is drawn, by what is in it (user,
-- 2026-12-07): the hearthstone alone in the corner; each section in whole
-- columns of its own, filled top to bottom, most valuable first, never
-- sharing a column; as few rows as that needs (the bag grows a row rather
-- than mix sections); the spare columns shared out by section size; the
-- empty slots spread over the sections' free cells by their size. Returns
-- pos (slot -> {row, col} or {home}), blockOf (slot -> section, for the
-- faint frames), rows.
VisualPlan = function()
	local C = Columns()
	local items, empties, home = {}, {}, nil
	local ammoEmpty, soulEmpty = {}, {}
	for bag = 0, LastBag() do
		if not PlainBag(bag) then
			-- Quiver, ammo pouch (families 1, 2) or soul bag (4).
			local ok, _, family = pcall(Container.GetContainerNumFreeSlots, bag)
			local soul = ok and type(family) == "number" and math.floor(family / 4) % 2 == 1
			for slot = 1, NumSlots(bag) do
				local cell = { bag = bag, slot = slot, key = bag .. ":" .. slot }
				local t = Item(bag, slot)
				if t then
					local g = Group(t, bag, slot)
					if g == GROUP_HOME then g = GROUP_ITEM end
					items[#items + 1] = { cell = cell, t = t, v = Value(t) or -1, key = Key(t), g = g }
				elseif soul then
					soulEmpty[#soulEmpty + 1] = cell
				else
					ammoEmpty[#ammoEmpty + 1] = cell
				end
			end
		else
			for slot = 1, NumSlots(bag) do
				local cell = { bag = bag, slot = slot, key = bag .. ":" .. slot }
				local t = Item(bag, slot)
				if t then
					local g = Group(t, bag, slot)
					if g == GROUP_HOME and not home and not AutoSortOff() then
						home = cell
					else
						if g == GROUP_HOME then g = GROUP_ITEM end
						items[#items + 1] = { cell = cell, t = t, v = Value(t) or -1, key = Key(t), g = g }
					end
				else
					empties[#empties + 1] = cell
				end
			end
		end
	end
	-- The reagent bag: its items like any other, its empty slots only in
	-- Crafting (nothing else fits in them).
	local reagentEmpty = {}
	local absorbed, soulWorn = Absorbed(), bagTab.SoulWorn()
	if absorbed then
		for slot = 1, NumSlots(REAGENT_BAG) do
			local cell = { bag = REAGENT_BAG, slot = slot, key = REAGENT_BAG .. ":" .. slot }
			local t = Item(REAGENT_BAG, slot)
			if t then
				local g = Group(t, REAGENT_BAG, slot)
				if g == GROUP_HOME then g = GROUP_ITEM end
				items[#items + 1] = { cell = cell, t = t, v = Value(t) or -1, key = Key(t), g = g }
			else
				local list = soulWorn and soulEmpty or reagentEmpty
				list[#list + 1] = cell
			end
		end
	end
	-- The bag whose picture is on the first empty slot shown (BankView EmptyLook).
	if empties[1] then ns.bagFreeBag = empties[1].bag end
	local pos, blockOf = {}, {}
	if home then pos[home.key] = { home = true } end
	local N = #items + #empties + #reagentEmpty + #ammoEmpty + #soulEmpty
	if N == 0 then return pos, blockOf, 0 end
	-- Sorting off: the game's order, row after row.
	if AutoSortOff() then
		local k = 0
		for bag = 0, LastBag() do
			for slot = 1, NumSlots(bag) do
				pos[bag .. ":" .. slot] = { row = math.floor(k / C), col = k % C }
				k = k + 1
			end
		end
		if absorbed then
			for slot = 1, NumSlots(REAGENT_BAG) do
				pos[REAGENT_BAG .. ":" .. slot] = { row = math.floor(k / C), col = k % C }
				k = k + 1
			end
		end
		return pos, blockOf, math.ceil(k / C)
	end
	SortItems(items)
	local gap = split and TakeGap(empties, reagentEmpty, ammoEmpty, soulEmpty)
	local groups = {}
	for _, it in ipairs(items) do
		local last = groups[#groups]
		if not last or last.g ~= it.g then
			last = { g = it.g, list = {} }
			groups[#groups + 1] = last
		end
		last.list[#last.list + 1] = it
	end
	for _, part in ipairs({ { GROUP_AMMO, ammoEmpty }, { GROUP_SOUL, soulEmpty }, { GROUP_CRAFT, reagentEmpty } }) do
		local g, blanks = part[1], part[2]
		if #blanks > 0 then
			local into
			for _, gr in ipairs(groups) do
				if gr.g == g then into = gr end
			end
			if not into then
				into = { g = g, list = {} }
				local at = #groups + 1
				for i, gr in ipairs(groups) do
					if gr.g > g then at = i break end
				end
				table.insert(groups, at, into)
			end
			for _, cell in ipairs(blanks) do into.list[#into.list + 1] = { cell = cell, blank = true } end
		end
	end
	-- Waylaid Crates in Crafting: columns of their own after the other
	-- crafting goods (user, 2026-12-07). The list: goods, crates, then the
	-- reagent bag's empty slots.
	for _, gr in ipairs(groups) do
		local reg, cr, bl = {}, {}, {}
		for _, it in ipairs(gr.list) do
			if it.blank then
				bl[#bl + 1] = it
			elseif IsCrate(it.t) then
				cr[#cr + 1] = it
			else
				reg[#reg + 1] = it
			end
		end
		if #reg > 0 and #cr > 0 then
			gr.reg, gr.cr = #reg, #cr
			local list = {}
			for _, part in ipairs({ reg, cr, bl }) do
				for _, it in ipairs(part) do list[#list + 1] = it end
			end
			gr.list = list
		end
	end
	-- A split stack held: the empty slot right after the stack it is from.
	if gap then
		local put
		for _, gr in ipairs(groups) do
			for i, it in ipairs(gr.list) do
				if it.cell.key == split.key then
					table.insert(gr.list, i + 1, { cell = gap, blank = true, gap = true })
					put = true
					break
				end
			end
			if put then break end
		end
		-- The stack is gone from there: an empty slot like the others.
		if not put then empties[#empties + 1] = gap end
	end
	-- The sections packed (the only layout since 2026-12-24, no tick for it):
	-- one after another, row after row, then one empty slot for all (user,
	-- 2026-12-08: no holes in the snake). Each cell knows its section (g) for the
	-- borders, and whether a header strip is above it (strip). band: the header strips above it: a
	-- strip above every row a section starts in (the first row's in the room
	-- above the grid), over every run of a section in it.
	local seq, tail = {}, {}
	local counts, whole = {}, Searching()
	-- The reagent bag taken off with its tab open.
	if bagTab.open == "reagents" and NumSlots(REAGENT_BAG) == 0 then bagTab.open, bagTab.back = "gear", nil end
	if bagTab.open == "reagents" and soulWorn then bagTab.open = "shards" end
	for _, gr in ipairs(groups) do
		for _, it in ipairs(gr.list) do
			local tab = TabOf(gr.g, it.gap and split.bag or it.cell.bag, soulWorn)
			local shown = whole or bagTab.open == tab
			if not it.blank then
				counts[tab] = (counts[tab] or 0) + 1
			end
			if it.blank and not (it.gap and shown) then
				tail[#tail + 1] = it.cell
			elseif not shown then
				-- On another tab: out of sight.
				pos[it.cell.key] = { row = 0, col = 0, gone = true }
			else
				seq[#seq + 1] = { cell = it.cell, g = gr.g }
			end
		end
	end
	bagTab.counts = counts
	-- The empty slots: to the end of the items' last row, a row of them when
	-- it is full (user, 2026-12-25).
	-- The normal bags' only: the reagent bag's, quiver's and soul
	-- bag's (tail) take just their own things, so not counted, and not shown.
	-- On Reagents the reagent bag's instead, the same way; on Shards the soul
	-- bag's, while it has any (shards go into the other bags after that).
	local own = bagTab.open == "reagents" and reagentEmpty
		or bagTab.open == "shards" and #soulEmpty > 0 and soulEmpty
	if own and not whole then
		for _, cell in ipairs(empties) do tail[#tail + 1] = cell end
		empties = own
	end
	-- All out of sight first, then the ones shown get their places below.
	for _, list in ipairs({ tail, empties }) do
		for _, cell in ipairs(list) do pos[cell.key] = { row = 0, col = 0, gone = true } end
	end
	local room = math.min(#empties, C - #seq % C)
	for i = 1, room do seq[#seq + 1] = { cell = empties[i], free = true } end
	local function Starts(i)
		local it = seq[i]
		return it.g ~= nil and (i == 1 or seq[i - 1].g ~= it.g)
	end
	local rowsN = math.ceil(#seq / C)
	-- On a tab no strips: its name says what is there (user, 2026-12-25).
	local strip = { [0] = whole or nil }
	for i = 1, #seq do
		if whole and Starts(i) then strip[math.floor((i - 1) / C)] = true end
	end
	local cum, bands = {}, 0
	for r = 0, rowsN do
		if r > 0 and strip[r] then bands = bands + 1 end
		cum[r] = bands
	end
	for i, it in ipairs(seq) do
		local k = i - 1
		local r = math.floor(k / C)
		pos[it.cell.key] = { row = r, col = k % C, g = it.g, band = cum[r], strip = strip[r] or nil,
			free = it.free }
	end
	return pos, blockOf, rowsN, true
end

-- ------------------------------------------------------------ rows apart
-- Room for the price strips: every row of a bag moves down by STRIP times its
-- number (the top row stays), the bag grows by as much (user, 2026-12-06).
-- The game lays the buttons out again now and then; each time we read where
-- it put them and redo it. In combat too (user, 2026-12-14, as Diogen8's
-- fix in the old addon): the item buttons are not protected, so moving them
-- is allowed. Sorting still waits for the end of combat.
local function FrameButtons(frame)
	local out, seen = {}, {}
	local function Add(btn)
		if type(btn) == "table" and btn.GetID and btn.GetPoint and not seen[btn] and btn:IsShown() then
			seen[btn] = true
			out[#out + 1] = btn
		end
	end
	if frame.EnumerateValidItems then
		local ok, iter, state, start = pcall(frame.EnumerateValidItems, frame)
		if ok and iter then
			for _, btn in iter, state, start do Add(btn) end
		end
	end
	if type(frame.Items) == "table" then
		for _, btn in pairs(frame.Items) do Add(btn) end
	end
	local name = frame:GetName()
	if name then
		for i = 1, 40 do Add(_G[name .. "Item" .. i]) end
	end
	return out
end

local function Ours(btn, frame)
	local m = btn.jdMine
	if not m or btn:GetNumPoints() ~= 1 then return false end
	local p, rel, rp, x, y = btn:GetPoint(1)
	return p == "TOPLEFT" and rel == frame and rp == "TOPLEFT"
		and math.abs((x or 0) - m.x) < 0.01 and math.abs((y or 0) - m.y) < 0.01
end

local function SpreadFrame(frame)
	if ns.Off() then return end -- turned off (Options)
	if not (frame and frame:IsShown()) then return end
	local btns = FrameButtons(frame)
	if #btns == 0 then return end
	local allOurs = true
	for _, b in ipairs(btns) do
		if not Ours(b, frame) then allOurs = false break end
	end
	local h = frame:GetHeight() or 0
	local heightOurs = frame.jdH and math.abs(h - frame.jdH) < 0.01
	if allOurs and heightOurs then return end
	if not allOurs then
		-- Put ours back where the game had them, then read every button's place.
		for _, b in ipairs(btns) do
			if b.jdBig then b:SetScale(1) b.jdBig = nil end
			if Ours(b, frame) then
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", frame, "TOPLEFT", b.jdBase.x, b.jdBase.y)
			end
		end
		local fl, ft = frame:GetLeft(), frame:GetTop()
		if not (fl and ft) then return end
		for _, b in ipairs(btns) do
			local l, t = b:GetLeft(), b:GetTop()
			if not (l and t) then return end
			b.jdBase = { x = l - fl, y = t - ft }
		end
	end
	-- Rows from the top, by the game's places.
	local tops = {}
	for _, b in ipairs(btns) do
		local y, found = b.jdBase.y, false
		for _, t in ipairs(tops) do
			if math.abs(t - y) <= 2 then found = true break end
		end
		if not found then tops[#tops + 1] = y end
	end
	table.sort(tops, function(a, b) return a > b end)
	local function Row(y)
		for i, t in ipairs(tops) do
			if math.abs(t - y) <= 2 then return i - 1 end
		end
		return 0
	end
	for _, b in ipairs(btns) do
		local x, y = b.jdBase.x, b.jdBase.y - Row(b.jdBase.y) * (PRICES and STRIP or 0)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		b.jdMine = { x = x, y = y }
	end
	local base = heightOurs and frame.jdBaseH or h
	frame.jdBaseH = base
	frame.jdH = base + #tops * (PRICES and STRIP or 0)
	frame:SetHeight(frame.jdH)
	if ns.bagLift then ns.bagLift(frame) end
end

local lastLayout

-- Small labels over each section's columns, on a strip of the section's
-- colour (user, 2026-12-07).
LABEL_H = 12
local LABEL_TEXT = {
	[GROUP_GEAR] = "Gear", [GROUP_POTION] = "Potions", [GROUP_SCROLL] = "Scrolls",
	[GROUP_FOOD] = "Food & Drink", [GROUP_USE] = "Use",
	[GROUP_HERB] = "Herbs", [GROUP_CLOTH] = "Cloth", [GROUP_LEATHER] = "Leather",
	[GROUP_METAL] = "Metal & Stone", [GROUP_COOK] = "Cooking", [GROUP_ELEMENT] = "Elemental",
	[GROUP_ENCHANT] = "Enchanting", [GROUP_PARTS] = "Parts", [GROUP_CRAFT] = "Crafting", [GROUP_RECIPE] = "Recipes",
	[GROUP_AMMO] = "Ammo", [GROUP_SOUL] = "Shards",
	[GROUP_ITEM] = "Other", [GROUP_QUEST] = "Quest", [GROUP_JUNK] = "Scrap",
}
ns.bagLabels = LABEL_TEXT

-- A border of its section's colour round each run of cells of one
-- section (user, 2026-12-08: to tell the snake's parts apart), and a header
-- strip with the section's name where VisualPlan left room (strip), as the
-- sections' labels look. Edges on the sides where the next cell is another
-- section's or none; each cell's box is its item and price strip (and its
-- header strip), a little out into the gap between columns.
-- Y(v): a cell's top; w: a cell's width; step: a row with its price strip;
-- band: a header band's height.
local function ShowSnake(frame, pos, x0, Y, dx, w, step, band, btnLevel, short, cellH)
	local f = frame.jdSnakeF
	if not f then
		f = CreateFrame("Frame", nil, frame)
		f:SetAllPoints()
		f.edges, f.strips = {}, {}
		frame.jdSnakeF = f
	end
	-- Over the price strips (PriceLabel: the button's level + 5), or they cover
	-- the bottom line and leave only bits of it between the cells.
	f:SetFrameLevel((btnLevel or frame:GetFrameLevel()) + 6)
	local grid = {}
	for _, v in pairs(pos) do
		if v.col and v.g then grid[v.row * 1000 + v.col] = v end
	end
	local function At(r, c) return grid[r * 1000 + c] end
	-- Side by side and one section: in Cols the columns' bands may differ.
	local function Beside(v, c)
		local u = At(v.row, c)
		return u and u.g == v.g and (u.band or 0) == (v.band or 0)
	end
	local gap = dx - w
	local pad = math.max(0, math.min(2, math.floor((gap - 1) / 2)))
	local n = 0
	local function Edge(x, y, ew, eh, c)
		n = n + 1
		local t = f.edges[n]
		if not t then
			t = f:CreateTexture(nil, "OVERLAY")
			f.edges[n] = t
		end
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		t:SetSize(math.max(1, ew), math.max(1, eh))
		t:SetColorTexture(ns.bagTone(c))
		t:Show()
	end
	local m = 0
	local function Strip(x, T, sw, g)
		local look, text = LOOK[g], LABEL_TEXT[g]
		if not (look and text) then return end
		m = m + 1
		local l = f.strips[m]
		if not l then
			l = CreateFrame("Frame", nil, f)
			l.bg = l:CreateTexture(nil, "BACKGROUND")
			l.bg:SetAllPoints()
			l.line = l:CreateTexture(nil, "BORDER")
			l.line:SetPoint("BOTTOMLEFT")
			l.line:SetPoint("BOTTOMRIGHT")
			l.line:SetHeight(1)
			l.fs = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			l.fs:SetPoint("LEFT", 4, 0)
			l.fs:SetWordWrap(false)
			f.strips[m] = l
		end
		local c = look.color
		l:ClearAllPoints()
		l:SetPoint("TOPLEFT", frame, "TOPLEFT", x, T + LABEL_H + 3)
		l:SetSize(sw, LABEL_H)
		l.bg:SetColorTexture(ns.bagTone(c, 0.2))
		l.line:SetColorTexture(ns.bagTone(c))
		l.fs:SetTextColor(math.min(1, c[1] * 0.5 + 0.6), math.min(1, c[2] * 0.5 + 0.6), math.min(1, c[3] * 0.5 + 0.6))
		l.fs:SetWidth(math.max(1, sw - 6))
		local font, size = l.fs:GetFont()
		l.baseSize = l.baseSize or size or 10
		l.fit = 7
		for sz = math.floor(l.baseSize + 0.5), 7, -1 do
			if font then l.fs:SetFont(font, sz, "") end
			l.fs:SetText(text)
			if ((l.fs.GetUnboundedStringWidth and l.fs:GetUnboundedStringWidth()) or l.fs:GetStringWidth() or 0) <= sw - 6 then
				l.fit = sz
				break
			end
		end
		-- Narrow runs (one cell at a row's end): not counted for the one size.
		l.narrow = sw < 2 * dx - gap
		l:Show()
	end
	for _, v in pairs(grid) do
		local look = LOOK[v.g]
		if look then
			local c = look.color
			local x, T = x0 + v.col * dx, Y(v)
			local B = T - ((short and short[v.row] and cellH) or step)
			local above, below = v.row > 0 and At(v.row - 1, v.col), At(v.row + 1, v.col)
			local sameUp = above and above.g == v.g
			local sameDown = below and below.g == v.g
			local sameL = v.col > 0 and Beside(v, v.col - 1)
			local sameR = Beside(v, v.col + 1)
			-- The box's top: over the header strip when there is one; joined
			-- to the cell above when that is the same section.
			local top = T
			if v.strip then top = sameUp and (T + band) or (T + LABEL_H + 4) end
			-- Top and bottom edges reach the next cell's side line when it is
			-- the same section's: one line along the run.
			local L = sameL and (x - gap + pad) or (x - pad)
			local Rt = sameR and (x + dx - pad) or (x + w + pad)
			if not sameUp then Edge(L, top, Rt - L, 1, c) end
			if not sameDown then Edge(L, B + 1, Rt - L, 1, c) end
			if not sameL then Edge(x - pad, top, 1, top - B, c) end
			if not sameR then Edge(x + w + pad - 1, top, 1, top - B, c) end
			-- The header strip over the run from here, at its first cell.
			if v.strip and not (sameL and At(v.row, v.col - 1).strip) then
				local last = v.col
				while true do
					local u = At(v.row, last + 1)
					if not (u and u.strip and Beside(v, last + 1)) then break end
					last = last + 1
				end
				Strip(x, T, (last - v.col) * dx + w, v.g)
			end
		end
	end
	for i = n + 1, #f.edges do f.edges[i]:Hide() end
	-- One size for all the names (user, 2026-12-07), the narrow runs aside.
	local size = math.huge
	for i = 1, m do
		if not f.strips[i].narrow then size = math.min(size, f.strips[i].fit) end
	end
	if size == math.huge then
		for i = 1, m do size = math.min(size, f.strips[i].fit) end
	end
	for i = 1, m do
		local l = f.strips[i]
		local font = l.fs:GetFont()
		if font then l.fs:SetFont(font, math.min(size, l.fit), "") end
	end
	for i = m + 1, #f.strips do f.strips[i]:Hide() end
	f:Show()
end

-- The Combined Backpack drawn our way (SlotOrder): cells at the game's own
-- spacing, rows apart by STRIP for the prices, every row full from the top;
-- the hearthstone one cell left of the grid, outside it; quiver and ammo
-- pouch slots in rows of their own under the grid.
-- The slots as big on screen as the game's own (user, 2026-12-25; 30% bigger
-- before), so the window's own scale (ScaleBags) taken off them; 10 in a
-- row, the window as wide as they are (user, 2026-12-25).
local SLOT_SCALE = 1 / (BAG_SCALE * BAG_SIZE)
local function LayoutCombined(frame)
	if ns.Off() then return end -- turned off (Options)
	if not (frame and frame:IsShown()) then return end
	-- In combat too (user, 2026-12-14): laid out as always, not the game's
	-- grid under our labels.
	frame.jdGameLayout = nil
	local btns = FrameButtons(frame)
	if #btns == 0 then return end
	-- The game's own width while its places are read; ours again below.
	if frame.jdW and frame.jdBaseW and math.abs((frame:GetWidth() or 0) - frame.jdW) < 0.01 then
		frame:SetWidth(frame.jdBaseW)
	end
	frame.jdW, frame.jdBaseW = nil, nil
	local reset = false
	for _, b in ipairs(btns) do
		if not Ours(b, frame) then reset = true break end
	end
	if reset then
		-- Our sizes off first: places are read at the game's size.
		for _, b in ipairs(btns) do
			if b.jdHalf or b.jdBig then b:SetScale(1) b.jdHalf, b.jdBig = nil, nil end
		end
		for _, b in ipairs(btns) do
			if Ours(b, frame) then
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", frame, "TOPLEFT", b.jdBase.x, b.jdBase.y)
			end
		end
		local fl, ft = frame:GetLeft(), frame:GetTop()
		if not (fl and ft) then return end
		for _, b in ipairs(btns) do
			local l, t = b:GetLeft(), b:GetTop()
			if not (l and t) then return end
			b.jdBase = { x = l - fl, y = t - ft }
		end
	end
	-- The game's grid: columns, rows, spacing, top-left cell.
	local xs, ys = {}, {}
	local function AddTo(list, v)
		for _, u in ipairs(list) do
			if math.abs(u - v) <= 2 then return end
		end
		list[#list + 1] = v
	end
	for _, b in ipairs(btns) do
		AddTo(xs, b.jdBase.x)
		AddTo(ys, b.jdBase.y)
	end
	table.sort(xs)
	table.sort(ys, function(a, b) return a > b end)
	local C = #xs
	local dx = C > 1 and (xs[2] - xs[1]) or ((btns[1]:GetWidth() or 37) + 5)
	local pitch = #ys > 1 and (ys[1] - ys[2]) or ((btns[1]:GetHeight() or 37) + 5)
	local x0, y0 = xs[1], ys[1]
	-- Ours: cellW: a slot's width; gridW: the row's; wider: by how much the
	-- window grows (less than 0: shrinks); C, dx: ours from here on.
	local gameC, gameW = C, btns[1]:GetWidth() or 37
	local cellW = gameW * SLOT_SCALE
	local gameGrid = (C - 1) * dx + gameW
	C, dx = 10, dx * SLOT_SCALE
	local gridW = (C - 1) * dx + cellW
	local wider = gridW - gameGrid
	-- The bank view's cells the same size (BankView).
	ns.bagCell = { w = cellW, dx = dx, pitch = pitch, scale = SLOT_SCALE, cols = C }
	-- Kept, for sorting while closed.
	if C >= 4 and C ~= Columns() then
		if type(BagAssistantDB) == "table" then BagAssistantDB.bagCols = C end
		if type(BagAssistantGlobal) == "table" then BagAssistantGlobal.bagCols = C end
	end
	-- packed: in sections; nil in the game's order (sorting off).
	local pos, _, _, packed = VisualPlan()
	local sections = packed and Searching()
	bagTab.whole = sections or false
	local labelRoom = sections and (LABEL_H + 3) or 0
	local rows, extra = 0, {}
	-- x, y: the place in the window's units; a scaled button counts in its own.
	local function Put(b, x, y, scale)
		scale = scale or SLOT_SCALE
		b.jdHalf, b.jdBig = nil, true
		b:SetScale(scale)
		x, y = x / scale, y / scale
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		b.jdMine = { x = x, y = y }
	end
	-- The search row (user, 2026-12-07): the search box half as tall again,
	-- the hearthstone as tall as it and level with it, left of it; above and
	-- below the row a margin of half its height, the grid right under that.
	local gameH = btns[1]:GetHeight() or 37
	local cellH = gameH * SLOT_SCALE
	local sb = BagItemSearchBox
	local fl, ft = frame:GetLeft(), frame:GetTop()
	local rowTop, rowH, homeL, homeR
	if sb and sb:IsVisible() and fl and ft and sb:GetLeft() and sb:GetRight() and sb:GetTop() then
		local k = (sb:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1)
		sb.jdOrigH = sb.jdOrigH or sb:GetHeight()
		-- The game's own size and places, put back when turned off (GameBags).
		sb.jdOrigW = sb.jdOrigW or sb:GetWidth()
		if ns.SavePoints then ns.SavePoints(sb) ns.SavePoints(BagItemAutoSortButton) end
		-- Where the game put it, unless the place is our own.
		local p, rel, rp, px, py = sb:GetPoint(1)
		local mine = sb.jdMine and sb:GetNumPoints() == 1 and p == "TOPLEFT" and rel == frame and rp == "TOPLEFT"
			and math.abs((px or 0) - sb.jdMine.x) < 0.01 and math.abs((py or 0) - sb.jdMine.y) < 0.01
		if not mine or not sb.jdGame then
			sb.jdGame = { l = sb:GetLeft() * k - fl, r = sb:GetRight() * k - fl, t = sb:GetTop() * k - ft }
		end
		local g = sb.jdGame
		rowH = sb.jdOrigH * 1.5 * k
		local margin = rowH / 2
		-- The margin above from the title bar's bottom; no title bar: the
		-- box's top stays where the game had it.
		local tc = frame.TitleContainer
		local tb = tc and tc:IsShown() and tc:GetBottom()
		local top = tb and (tb * (tc:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1) - ft) or (g.t + margin)
		-- Under our head: it is lower than the game's title bar (Look.lua).
		rowTop = top - margin - (tb and 6 or 0)
		local x, y = g.l / k, rowTop / k
		-- The sort button's gap from the box where the game put it (frame
		-- units); the reset button goes in that row too, the box narrower
		-- by it (user, 2026-12-08).
		local ab = BagItemAutoSortButton
		local abOn = ab and ab:IsVisible()
		local ka = abOn and (ab:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1)
		local rb = abOn and ns.bagResetButton and ns.bagResetButton(frame)
		-- The gap from where the game puts the sort button (its TOPRIGHT on the
		-- bag's, with no ClearAllPoints: our LEFT point stays beside it), never
		-- from where it is now: read off our own placing, the gap grew on every
		-- layout and pushed the button out (user, 2026-12-08).
		if abOn then
			ab.jdW = ab.jdW or ab:GetWidth()
			for i = 1, ab:GetNumPoints() do
				local p, rel, rp, ox = ab:GetPoint(i)
				if p == "TOPRIGHT" and rel == frame and rp == "TOPRIGHT" then
					local gameLeft = (frame:GetWidth() or 0) + ((ox or 0) - ab.jdW) * ka
					-- Never more than a button's width: a wrong read stays small.
					ab.jdGap = math.max(0, math.min(ab.jdW, gameLeft - g.r))
					break
				end
			end
		end
		local takeW = (rb and ab.jdGap) and (rb:GetWidth() + ab.jdGap) or 0
		sb:ClearAllPoints()
		sb:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
		sb:SetWidth((g.r - g.l - takeW + wider) / k)
		sb:SetHeight(sb.jdOrigH * 1.5)
		sb.jdMine = { x = x, y = y }
		for _, key in ipairs({ "Left", "Middle", "Right" }) do
			if sb[key] and sb[key].SetHeight then sb[key]:SetHeight(sb.jdOrigH * 1.5) end
		end
		-- The reset button, then the sort button, beside it, level with it,
		-- at the game's gap.
		if abOn and ab.jdGap then
			ab:ClearAllPoints()
			if rb then
				rb:ClearAllPoints()
				rb:SetPoint("LEFT", sb, "RIGHT", ab.jdGap, 0)
				rb:Show()
				ab:SetPoint("LEFT", rb, "RIGHT", ab.jdGap / ka, 0)
			else
				ab:SetPoint("LEFT", sb, "RIGHT", ab.jdGap / ka, 0)
			end
		elseif rb then
			rb:Hide()
		end
		homeL, homeR = x0, g.l - 6
	end
	local gy
	if rowTop then
		gy = rowTop - rowH - rowH / 2 - labelRoom
	else
		gy = y0 - labelRoom
	end
	-- The tabs between the search and the grid.
	if packed then
		ShowTabs(frame, x0, gy + labelRoom, gridW)
		gy = gy - TAB_H - TAB_GAP
	elseif frame.jdTabs then
		frame.jdTabs:Hide()
	end
	local shift = y0 - gy
	-- Rows: each label below the first takes a band of height of its own.
	-- Rows with no margin (user, 2026-12-08): a price strip right under
	-- its item and the next row's items right under the strip.
	-- No prices: the rows as far apart as the columns.
	local STEP = cellH + (PRICES and ROOM * SLOT_SCALE or dx - cellW)
	-- No margin between sections either: the band just so tall that the
	-- next section's frame starts right under this one's (its bottom is pad
	-- under the last price strip).
	local BAND = labelRoom + 4
	if labelRoom > 0 then
		local gapX = dx - cellW
		local pad = math.max(0, math.min(2, math.floor((gapX - 1) / 2)))
		BAND = labelRoom + 1 + pad
	end
	-- Ammo, soul shards and quest items show no price (user, 2026-12-08):
	-- their rows without room for a price strip, the next row right under
	-- the items.
	local function NoPrice(g) return OwnSlots(g) or g == GROUP_QUEST end
	local short = {}
	-- A row is short when what is in it shows no price: quest
	-- items (and shards, ammo) with nothing priced beside them.
	if packed and PRICES then
		local priced, quiet = {}, {}
		for _, v in pairs(pos) do
			if v.row and v.g then
				if NoPrice(v.g) then quiet[v.row] = true else priced[v.row] = true end
			end
		end
		for r in pairs(quiet) do
			if not priced[r] then short[r] = true end
		end
	end
	local function Off(row)
		local y = 0
		for k = 0, row - 1 do y = y + (short[k] and cellH or STEP) end
		return y
	end
	local function Y(s) return gy - Off(s.row) - (s.band or 0) * BAND end
	local bands = 0
	for _, v in pairs(pos) do
		if v.band then bands = math.max(bands, v.band) end
	end
	if sections then
		ShowSnake(frame, pos, x0, Y, dx, cellW, STEP, BAND, btns[1]:GetFrameLevel(), short, cellH)
	elseif frame.jdSnakeF then
		frame.jdSnakeF:Hide()
	end
	-- Borders round the sections: no frame per item (Decorate).
	frame.jdBoxed = packed or false
	for _, b in ipairs(btns) do
		local s = pos[(BagOf(b) or -1) .. ":" .. b:GetID()]
		b.jdNoStrip = s and s.row and short[s.row] or nil
		if s and s.home then
			-- As tall as the search box, level with it, no price, in the
			-- middle between the grid's left and the box (user, 2026-12-07).
			local w, h = b:GetWidth() or gameH, b:GetHeight() or gameH
			if rowTop then
				local sc = rowH / h
				local cx, cy = (homeL + homeR) / 2, rowTop - rowH / 2
				Put(b, cx - w * sc / 2, cy + h * sc / 2, sc)
				b.jdHalf = true
			else
				Put(b, x0 - dx - 4, y0)
			end
		elseif s and s.gone then
			Put(b, -5000, 5000)
			b.jdNoStrip = true
		elseif s and s.col then
			Put(b, x0 + s.col * dx, Y(s))
			rows = math.max(rows, s.row + 1)
		else
			extra[#extra + 1] = b
		end
		SetGone(b, s and s.gone)
		SetFree(b, s and s.free)
	end
	-- The reagent bag's buttons, their window kept out of sight (SpreadRows).
	local rf = Absorbed() and ReagentFrame()
	-- For the debug dump: was the reagent bag's window there, its buttons, how
	-- many put in (user, 2026-12-08: its slots stayed holes).
	local reagentNote = "absorbed=" .. tostring(Absorbed()) .. " frame=" .. tostring(rf and rf:GetName())
	if rf then
		local level = btns[1]:GetFrameLevel()
		local rbtns, placed = FrameButtons(rf), 0
		-- Kept level with the backpack's own buttons while it is open
		-- (KeepReagentLevel): the backpack is raised over other windows on
		-- show and click, and these, not its children, stayed under its
		-- background (user, 2026-12-08: holes in Crafting, the buttons there).
		frame.jdReagentBtns, frame.jdBtnOffset = rbtns, level - frame:GetFrameLevel()
		if ns.bagKeepReagent then ns.bagKeepReagent() end
		for _, b in ipairs(rbtns) do
			local s = pos[REAGENT_BAG .. ":" .. b:GetID()]
			b.jdInBox = true
			-- On another tab: out of sight, as the bag's own.
			SetGone(b, s and s.gone)
			SetFree(b, s and s.free)
			if s and s.gone then
				Put(b, -5000, 5000)
				b.jdNoStrip = true
			elseif s and s.col then
				placed = placed + 1
				if b:GetFrameLevel() ~= level then b:SetFrameLevel(level) end
				if b.jdPrice and b.jdPrice.holder then b.jdPrice.holder:SetFrameLevel(level + 5) end
				Put(b, x0 + s.col * dx, Y(s))
				b.jdNoStrip = short[s.row] or nil
				rows = math.max(rows, s.row + 1)
			end
		end
		reagentNote = reagentNote .. (" buttons=%d placed=%d"):format(#rbtns, placed)
	end
	-- Quiver, ammo pouch and the like: rows of their own, in the game's order.
	table.sort(extra, function(a, b)
		if math.abs(a.jdBase.y - b.jdBase.y) > 2 then return a.jdBase.y > b.jdBase.y end
		return a.jdBase.x < b.jdBase.x
	end)
	for k, b in ipairs(extra) do
		local r, c = rows + math.floor((k - 1) / C), (k - 1) % C
		Put(b, x0 + c * dx, Y({ row = r, band = bands }))
	end
	local allRows = rows + math.ceil(#extra / C)
	local h = frame:GetHeight() or 0
	local heightOurs = frame.jdH and math.abs(h - frame.jdH) < 0.01
	local base = heightOurs and frame.jdBaseH or h
	frame.jdBaseH = base
	-- The last row with no price strip (Empty, Quest): the strip's room kept
	-- under it all the same, the money row not right on it (user, 2026-12-08).
	local tail = (allRows > 0 and short[allRows - 1]) and (STEP - cellH) or 0
	-- The game's grid has a gap between its rows but none under the last:
	-- #ys * pitch takes one too many, given back here, and 3 more for the
	-- section's border, so the last prices stay off the money line.
	-- And 4 for the line over the money (Look.lua).
	local under = (PRICES and pitch - gameH or 0) + 7
	frame.jdH = base - #ys * pitch + Off(allRows) + shift + bands * BAND + tail + under
	-- Few rows: still as tall as the icons at its side (user, 2026-12-25).
	if ns.bagIconsHeight then frame.jdH = math.max(frame.jdH, ns.bagIconsHeight()) end
	frame:SetHeight(frame.jdH)
	frame.jdBaseW = frame:GetWidth() or 0
	frame.jdW = frame.jdBaseW + wider
	frame:SetWidth(frame.jdW)
	ns.bagFitScrap()
	-- A tab just clicked: the top left corner where it was (ShowTabs).
	local keep = frame.jdKeepTop
	if keep then
		frame.jdKeepTop = nil
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", keep[1], keep[2])
	end
	if ns.bagLift then ns.bagLift(frame) end
	lastLayout = { at = date("%H:%M:%S"), buttons = #btns, gameCols = gameC, cols = C, gameRows = #ys, dx = dx,
		pitch = pitch, rows = rows, extra = #extra, reset = reset, shift = shift, reagent = reagentNote }
end

-- The reagent bag in a window of its own: one Crafting frame round
-- all its slots, like the Crafting section of the Combined Backpack, no frame
-- per item (user, 2026-12-07).
local function BoxReagentBag(frame)
	if ns.Off() then return end -- turned off (Options)
	local btns = FrameButtons(frame)
	local isReagent = #btns > 0
	for _, b in ipairs(btns) do
		if BagOf(b) ~= REAGENT_BAG then isReagent = false break end
	end
	for _, b in ipairs(btns) do b.jdInBox = isReagent end
	local fl, ft = frame:GetLeft(), frame:GetTop()
	if not (isReagent and fl and ft) then
		if frame.jdReagentBox then frame.jdReagentBox:Hide() end
		return
	end
	local left, right, top, bottom
	for _, b in ipairs(btns) do
		local l, r, t, bt = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
		if not (l and r and t and bt) then return end
		left, right = math.min(left or l, l), math.max(right or r, r)
		top, bottom = math.max(top or t, t), math.min(bottom or bt, bt)
	end
	local box = frame.jdReagentBox
	if not box then
		box = CreateFrame("Frame", nil, frame)
		box.bg = box:CreateTexture(nil, "BACKGROUND")
		box.bg:SetAllPoints()
		box.edges = {}
		for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
			{ "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
			local e = box:CreateTexture(nil, "BORDER")
			e:SetPoint(pts[1])
			e:SetPoint(pts[2])
			if pts[3] then e:SetHeight(1) else e:SetWidth(1) end
			box.edges[i] = e
		end
		frame.jdReagentBox = box
	end
	local c, pad = LOOK[GROUP_CRAFT].color, 2
	-- The last row's price strips inside too.
	bottom = bottom - ROOM
	box:SetFrameLevel(math.max(frame:GetFrameLevel() + 1, btns[1]:GetFrameLevel()))
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", left - fl - pad, top - ft + pad)
	box:SetSize(right - left + 2 * pad, top - bottom + 2 * pad)
	box.bg:Hide() -- frame only, no fill (user, 2026-12-08)
	for _, e in ipairs(box.edges) do e:SetColorTexture(ns.bagTone(c)) end
	box:Show()
end

-- The reagent bag's window, while its slots are in the Combined Backpack: off
-- the screen (its buttons are anchored into the backpack).
local function HideReagentFrame(fr)
	if ns.Off() then return end -- turned off (Options)
	fr:ClearAllPoints()
	fr:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -50, 50)
	if fr.jdReagentBox then fr.jdReagentBox:Hide() end
	local cb = ContainerFrameCombinedBags
	if cb and fr:GetFrameStrata() ~= cb:GetFrameStrata() then fr:SetFrameStrata(cb:GetFrameStrata()) end
	for _, b in ipairs(FrameButtons(fr)) do b.jdInBox = true end
end

-- The reagent bag open whenever the backpack is (user, 2026-12-08: its
-- slots were holes in the Crafting row): the game opens the backpack without
-- it, and shuts it on its own. A few tries per opening of the backpack, so a
-- bag the game won't open is not tried over and over.
local REAGENT_TRIES = 10
local OpenReagent
function OpenReagent()
	if ns.Off() then return end -- turned off (Options)
	local cb = ContainerFrameCombinedBags
	if not (cb and Absorbed()) or not (IsBagOpen and OpenBag) then return end
	if IsBagOpen(REAGENT_BAG) then return end
	cb.jdReagentTries = (cb.jdReagentTries or 0) + 1
	if cb.jdReagentTries > REAGENT_TRIES then return end
	local ok = pcall(OpenBag, REAGENT_BAG)
	local open = IsBagOpen(REAGENT_BAG)
	if ns.bagFrameLog then
		ns.bagFrameLog(("open reagent try %d: %s, open=%s"):format(cb.jdReagentTries, ok and "ok" or "error", tostring(open)))
	end
	-- Not open: once more a little later (the game may be opening or
	-- shutting bags this very frame).
	if not open and C_Timer then C_Timer.After(0.2, OpenReagent) end
end

-- The reagent bag's buttons in the backpack at its buttons' level and
-- strata, whenever the backpack can have moved among the windows (see the
-- hooks where this is called).
local function KeepReagentLevel(cb)
	if ns.Off() then return end -- turned off (Options)
	local list = cb.jdReagentBtns
	if not list or not cb.jdBtnOffset then return end
	-- The backpack raised over the reagent window (opened, clicked): the
	-- window raised over it again, as the game does when the reagent bag is
	-- opened by hand. Every time, not only when its level is not above the
	-- backpack's (user, 2026-12-15: after Clean Up or a looted clam the
	-- reagent cells were empty, the window at level 2 over the backpack's 1):
	-- of two windows in one strata the one raised last is drawn on top,
	-- whatever their levels; the buttons' levels, places and textures were
	-- the same before and after.
	local rf = ReagentFrame()
	-- The reagent window and its parent in the backpack's strata, whichever
	-- it is (Options: bags over other addons), or its buttons lie under it.
	if rf and not InCombatLockdown() then
		for _, f in ipairs({ ContainerFrameContainer, rf }) do
			if f and f:GetFrameStrata() ~= cb:GetFrameStrata() then pcall(f.SetFrameStrata, f, cb:GetFrameStrata()) end
		end
	end
	if rf and rf:GetFrameStrata() == cb:GetFrameStrata() then
		rf:Raise()
	end
	local want, strata = cb:GetFrameLevel() + cb.jdBtnOffset, cb:GetFrameStrata()
	for _, b in ipairs(list) do
		if b.jdInBox and b:IsShown() then
			if b:GetFrameStrata() ~= strata then b:SetFrameStrata(strata) end
			if b:GetFrameLevel() ~= want then
				b:SetFrameLevel(want)
				if b.jdPrice and b.jdPrice.holder then b.jdPrice.holder:SetFrameLevel(want + 5) end
			end
		end
	end
end

local function SpreadRows()
	if ns.Off() then return end -- turned off (Options)
	OpenReagent()
	for _, fr in ipairs(BagFrames()) do
		local ok, err
		if fr ~= ContainerFrameCombinedBags and fr:GetID() == REAGENT_BAG and Absorbed() then
			ok, err = pcall(HideReagentFrame, fr)
		else
			ok, err = pcall(fr == ContainerFrameCombinedBags and LayoutCombined or SpreadFrame, fr)
		end
		if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue rows", err) end
		if fr ~= ContainerFrameCombinedBags and fr:IsShown() and not (fr:GetID() == REAGENT_BAG and Absorbed()) then
			ok, err = pcall(BoxReagentBag, fr)
			if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue reagent", err) end
		end
	end
end

-- The game lays a bag out when it opens; ours comes a frame later. That frame
-- showed the game's order for a moment (user, 2026-12-07: on B the backpack
-- jumped), so a bag that just opened stays unseen until ours is done. (Laying
-- ours out in the same frame left the window too short: the game sets its
-- height after.)
local spreadPending
local hiddenTill = {}
-- Still unseen, waiting for our layout: BankView must not show it before.
ns.bagHidden = function(fr) return hiddenTill[fr] end
local function ShowAgain()
	for fr in pairs(hiddenTill) do
		hiddenTill[fr] = nil
		-- The Bank or Guild bank tab shown in its place (BankView.lua): stays unseen.
		local away = ns.bagAway and ns.bagAway()
		if fr.SetAlpha then fr:SetAlpha(away and 0 or 1) end
	end
end

local function SoonSpread()
	if ns.Off() then return end -- turned off (Options)
	if spreadPending then return end
	spreadPending = true
	C_Timer.After(0, function()
		spreadPending = false
		local ok, err = pcall(SpreadRows)
		-- SinkBags is defined further down: through ns.
		if ok and ns.bagSink then ok, err = pcall(ns.bagSink) end
		if ok then ok, err = pcall(RefreshPrices) end
		ShowAgain()
		if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue spread", err) end
	end)
end
ns.bagRelayout = SoonSpread

-- Something typed in the search, or cleared: the whole bag, or the tab again.
-- The window's top stays where it is.
local function SearchChanged()
	local cb = ContainerFrameCombinedBags
	if not (cb and cb:IsShown()) or AutoSortOff() or Searching() == (bagTab.whole or false) then return end   -- not laid out anew
	local l, t = cb:GetLeft(), cb:GetTop()
	cb.jdKeepTop = l and t and { l, t } or nil
	SoonSpread()
	return true
end

-- An item's data came from the game: laid out again only for one in the bags,
-- once for all that come within a moment (user, 2026-12-30: any item at all,
-- anyone's, laid the open bag out).
local ItemCame
do
local came
function ItemCame(id)
	if not id then return SoonSpread() end
	if came then came[id] = true return end
	came = { [id] = true }
	C_Timer.After(0.1, function()
		local ids = came
		came = nil
		if #BagFrames() == 0 then return end   -- laid out as they open
		for bag = 0, REAGENT_BAG do
			for slot = 1, NumSlots(bag) do
				local t = Item(bag, slot)
				if t and ids[t.itemID] then return SoonSpread() end
			end
		end
	end)
end
end

-- A stack split (the game's own split window, or anyone's call): the slot
-- after it opens now, and closes when what was split is off the cursor. Put
-- down, it stays till the bags have changed (BAG_UPDATE_DELAYED) or half a
-- second, so the layout does not jump twice. The cursor is looked at ten
-- times a second, only while something split is held.
local splitTicker
local function EndSplit()
	if splitTicker then splitTicker:Cancel() splitTicker = nil end
	if not split then return end
	split = nil
	SoonSpread()
end

local function OnSplit(bag, slot)
	if ns.Off() or AutoSortOff() then return end
	local cb = ContainerFrameCombinedBags
	if not (cb and cb:IsShown() and type(bag) == "number" and type(slot) == "number") then return end
	local t = Item(bag, slot)
	if not t then return end
	if splitTicker then splitTicker:Cancel() end
	split = { bag = bag, slot = slot, key = bag .. ":" .. slot, id = t.itemID }
	local away = 0
	splitTicker = C_Timer.NewTicker(0.1, function()
		away = SplitHeld() and 0 or away + 1
		if away >= 5 then EndSplit() end
	end)
	SoonSpread()
end

local function WatchSplit()
	if C_Container and C_Container.SplitContainerItem then
		hooksecurefunc(C_Container, "SplitContainerItem", OnSplit)
	elseif SplitContainerItem then
		hooksecurefunc("SplitContainerItem", OnSplit)
	end
end

-- ------------------------------------------------------------ wiring
local function OnBagShow(fr)
	if ns.Off() then return end -- turned off (Options)
	pcall(ScaleBags)
	if fr and fr.SetAlpha and not hiddenTill[fr] then
		hiddenTill[fr] = true
		fr:SetAlpha(0)
		C_Timer.After(0.3, ShowAgain)   -- never left unseen, whatever happens
	end
	SoonSpread()
	-- Once more a little later: the reagent bag's buttons were found back in
	-- its own window after the first (user, 2026-12-08).
	C_Timer.After(0.5, SoonSpread)
	-- Opened mid-sort: let it finish out of sight next time instead.
	if sorting and sortQuiet then StopSort() end
end

local function OnBagHide()
	if ns.Off() then return end -- turned off (Options)
	C_Timer.After(0, function()
		if #BagFrames() == 0 then
			HidePrices()
		else
			RefreshPrices()
		end
	end)
end

-- Bag windows opening and closing, for the debug dump (user, 2026-12-07:
-- the reagent bag stopped opening).
local frameLog = {}
local function FrameState(fr)
	local l, t = fr:GetLeft(), fr:GetTop()
	return string.format("%s id=%s shown=%s at %s,%s scale=%.2f alpha=%.2f w=%s h=%s",
		fr:GetName() or "?", tostring(fr:GetID()), tostring(fr:IsShown()),
		l and math.floor(l) or "-", t and math.floor(t) or "-", fr:GetScale() or 0, fr:GetAlpha() or 0,
		math.floor(fr:GetWidth() or 0), math.floor(fr:GetHeight() or 0))
end
local function LogFrame(fr, what)
	local ok, st = pcall(FrameState, fr)
	frameLog[#frameLog + 1] = date("%H:%M:%S") .. " " .. what .. " " .. (ok and st or tostring(st))
	if #frameLog > 60 then table.remove(frameLog, 1) end
end
-- Any other line for it (the reagent bag's opening, OpenReagent).
ns.bagFrameLog = function(line)
	frameLog[#frameLog + 1] = date("%H:%M:%S") .. " " .. line
	if #frameLog > 60 then table.remove(frameLog, 1) end
end

-- Bag windows dragged anywhere on screen (user, 2026-12-08), each where it was
-- left: kept per window in screen pixels (our scale changes as prices grow),
-- its top left corner, put back after the game lines the bags up again.
local function BagPos()
	BagAssistantDB = BagAssistantDB or {}
	BagAssistantDB.bagPos = BagAssistantDB.bagPos or {}
	return BagAssistantDB.bagPos
end

-- The bars at the screen's bottom: a bag that reaches under them is lifted
-- to sit on them (user, 2026-12-14: the bags lie a strata below them, so
-- the backpack's end was hidden under the action bar). Not past the top of
-- the screen; not kept (where it was left stays its place).
local BOTTOM_BARS = { "MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
	"StanceBar", "PetActionBar", "PossessActionBar", "MicroMenuContainer", "BagsBar",
	"MicroButtonAndBagsBar", "StatusTrackingBarManager" }
local function Lift(fr)
	if ns.Off() or not (fr and fr:IsShown()) or InCombatLockdown() then return end
	local ui = UIParent:GetEffectiveScale()
	local s = fr:GetEffectiveScale() / ui
	local left, right, top, bottom = fr:GetLeft(), fr:GetRight(), fr:GetTop(), fr:GetBottom()
	if s <= 0 or not (left and right and top and bottom) then return end
	left, right, top, bottom = left * s, right * s, top * s, bottom * s
	local screenH = UIParent:GetHeight() or 0
	local barTop
	for _, name in ipairs(BOTTOM_BARS) do
		local b = _G[name]
		if b and b.IsVisible and b:IsVisible() then
			local bs = b:GetEffectiveScale() / ui
			local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
			if bl and br and bt and bb then
				bl, br, bt, bb = bl * bs, br * bs, bt * bs, bb * bs
				-- at the bottom, and under the bag
				if bb < screenH * 0.35 and br > left and bl < right and (not barTop or bt > barTop) then barTop = bt end
			end
		end
	end
	if not barTop or bottom >= barTop - 0.5 then return end
	local newTop = math.min(top + (barTop - bottom), screenH)
	if newTop <= top + 0.5 then return end
	fr:ClearAllPoints()
	fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / s, newTop / s)
end
ns.bagLift = function(fr)
	pcall(Lift, fr)
	-- The icons beside it: on the side with room (BankView).
	if fr == ContainerFrameCombinedBags and ns.bagIcons then ns.bagIcons() end
end

local function PlaceMoved(fr)
	if ns.Off() then return end -- turned off (Options)
	local name = fr and fr:GetName()
	local p = name and BagPos()[name]
	if not p then return end
	local s = fr:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if s <= 0 then return end
	fr:ClearAllPoints()
	fr:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x / s, p.y / s)
	ns.bagLift(fr)
end
ns.bagPlaceMoved = PlaceMoved

local function PlaceAllMoved()
	if ns.Off() then return end -- turned off (Options)
	local frames = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, fr in pairs(frames) do
		if fr and fr:IsShown() then pcall(PlaceMoved, fr) end
	end
end

-- Every bag window back where the game puts it.
local function ResetBagPlaces()
	wipe(BagPos())
	local frames = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, fr in pairs(frames) do
		if fr and fr.SetUserPlaced then pcall(fr.SetUserPlaced, fr, false) end
	end
	if type(UpdateContainerFrameAnchors) == "function" then pcall(UpdateContainerFrameAnchors) end
end

-- A button for it left of the game's Clean Up Bags, the same make: its
-- frame (the Clean Up button's, its picture covered), a round arrow, the
-- same highlight, a tooltip as the game's (user, 2026-12-08). The search
-- row's layout (LayoutCombined) places it.
local RESET_TITLE = "Reset Bag Position"
local RESET_TEXT = "Moves your bags back to where the game puts them. Drag a bag by its title bar to move it again."
local resetBtn
ns.bagResetButton = function(frame)
	local b = resetBtn
	if not b then
		b = CreateFrame("Button", nil, frame)
		resetBtn = b
		b:SetSize(28, 26)
		local function Atlas(t, name)
			if not pcall(t.SetAtlas, t, name) then t:SetColorTexture(0.1, 0.1, 0.1, 1) end
		end
		local up = b:CreateTexture(nil, "BACKGROUND")
		up:SetAllPoints()
		Atlas(up, "bags-button-autosort-up")
		local down = b:CreateTexture(nil, "BACKGROUND")
		down:SetAllPoints()
		Atlas(down, "bags-button-autosort-down")
		down:Hide()
		local cover = b:CreateTexture(nil, "ARTWORK", nil, 0)
		cover:SetPoint("TOPLEFT", 4, -4)
		cover:SetPoint("BOTTOMRIGHT", -4, 4)
		cover:SetColorTexture(0.05, 0.05, 0.05, 1)
		local icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
		icon:SetSize(16, 16)
		icon:SetPoint("CENTER")
		if not icon:SetTexture("Interface\\Buttons\\UI-RefreshButton") then
			icon:SetTexture("Interface\\Icons\\Spell_Arcane_Blink")
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			icon:SetSize(18, 16)
		end
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local hl = b:GetHighlightTexture()
		if hl then
			hl:ClearAllPoints()
			hl:SetSize(24, 23)
			hl:SetPoint("CENTER")
		end
		b:SetScript("OnMouseDown", function()
			up:Hide() down:Show()
			icon:SetPoint("CENTER", 1, -1)
		end)
		b:SetScript("OnMouseUp", function()
			down:Hide() up:Show()
			icon:SetPoint("CENTER")
		end)
		b:SetScript("OnClick", function()
			if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
				pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			end
			local ok, err = pcall(ResetBagPlaces)
			if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue reset", err) end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self)
			if GameTooltip_SetTitle and GameTooltip_AddNormalLine and HIGHLIGHT_FONT_COLOR then
				GameTooltip_SetTitle(GameTooltip, RESET_TITLE, HIGHLIGHT_FONT_COLOR)
				GameTooltip_AddNormalLine(GameTooltip, RESET_TEXT)
			else
				GameTooltip:AddLine(RESET_TITLE, 1, 1, 1)
				GameTooltip:AddLine(RESET_TEXT, 1, 0.82, 0, true)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	if b:GetParent() ~= frame then b:SetParent(frame) end
	b:SetFrameLevel((BagItemAutoSortButton and BagItemAutoSortButton:GetFrameLevel()) or (frame:GetFrameLevel() + 2))
	return b
end

local function MakeMovable(fr)
	fr:SetMovable(true)
	fr:RegisterForDrag("LeftButton")
	fr:HookScript("OnDragStart", function(self)
		if ns.Off() then return end -- turned off (Options)
		-- Kept on screen while dragged only: the reagent bag is put off
		-- screen to hide it (HideReagentFrame).
		self:SetClampedToScreen(true)
		if self:IsMovable() then pcall(self.StartMoving, self) end
	end)
	fr:HookScript("OnDragStop", function(self)
		if ns.Off() then return end
		self:StopMovingOrSizing()
		self:SetClampedToScreen(false)
		-- Ours to keep, not the game's layout cache.
		if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end
		local name, left, top = self:GetName(), self:GetLeft(), self:GetTop()
		if not (name and left and top) then return end
		local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
		BagPos()[name] = { x = left * s, y = top * s }
		PlaceMoved(self)
	end)
	-- The bag settings menu on a right click (user, 2026-12-08: a left one
	-- on the title opened it and the window would not drag). The game routes
	-- a press anywhere on the title bar to the portrait's dropdown.
	-- Turned off (Options): the game's own handling, kept as it was.
	local function RightOnly(orig)
		return function(self, button, event, ...)
			if ns.Off() then
				if orig then return orig(self, button, event, ...) end
				return false
			end
			return event == "GLOBAL_MOUSE_DOWN" and button == "RightButton"
		end
	end
	local portrait = fr.PortraitButton
	if portrait and portrait.RegisterForMouse then
		portrait:RegisterForMouse("RightButtonDown", "RightButtonUp")
		portrait.HandlesGlobalMouseEvent = RightOnly(portrait.HandlesGlobalMouseEvent)
	end
	for _, child in ipairs({ fr:GetChildren() }) do
		if child.routeToSibling == "PortraitButton" and child.GetRouteSibling then
			local origDown = child:GetScript("OnMouseDown")
			child:SetScript("OnMouseDown", function(self, button, ...)
				if ns.Off() then
					if origDown then return origDown(self, button, ...) end
					return
				end
				if button ~= "RightButton" then return end
				local p = self:GetRouteSibling()
				if p and DropdownButtonMixin and DropdownButtonMixin.OnMouseDown_Intrinsic then
					DropdownButtonMixin.OnMouseDown_Intrinsic(p, button)
				end
			end)
			child.HandlesGlobalMouseEvent = RightOnly(child.HandlesGlobalMouseEvent)
			-- A drag on the title bar moves the window.
			child:RegisterForDrag("LeftButton")
			child:SetScript("OnDragStart", function(self)
				if ns.Off() then return end
				local h = fr:GetScript("OnDragStart")
				if h then h(fr) end
			end)
			child:SetScript("OnDragStop", function(self)
				if ns.Off() then return end
				local h = fr:GetScript("OnDragStop")
				if h then h(fr) end
			end)
		end
	end
end

-- The bags under every window (user, 2026-12-12: the backpack, opened after
-- the auction house, lay over its price history): one strata lower than the
-- game's windows, so any window open with them is drawn over them. Their
-- prices, labels, borders, tabs and bank view are theirs and go with them
-- (children; the reagent buttons and BankView follow the backpack's strata).
-- In combat too, as their layout (user, 2026-12-15: a bag opened in a fight
-- kept the game's strata): the item buttons are not protected.
-- Or, ticked in the options (BagAssistantDB.bagsOnTop; user, 2026-12-14:
-- VuhDo's frames and ForeverAuras' icons lay over the bags), one strata over
-- the game's windows: over other addons' frames, and over the auction house
-- or a vendor open with them too.
-- The bags unseen under the bank view: one strata lower still, so the view
-- lies over all of them in the bags' own strata (BankView Stack).
ns.bagStrata = function()
	return (type(BagAssistantDB) == "table" and BagAssistantDB.bagsOnTop) and "HIGH" or "LOW"
end
local function BagStrata()
	local strata = ns.bagStrata()
	if not (ns.bagAway and ns.bagAway()) then return strata end
	return strata == "HIGH" and "MEDIUM" or "BACKGROUND"
end
local function Sink(f)
	if ns.Off() then return end -- turned off (Options)
	if not f then return end
	local BAG_STRATA = BagStrata()
	if f:GetFrameStrata() ~= BAG_STRATA then pcall(f.SetFrameStrata, f, BAG_STRATA) end
	-- Its item buttons too: they may keep a strata of their own, over the
	-- window's (user, 2026-12-12: the tabs' All, over the bag, took no
	-- click). The game's own put back when turned off (GameBags).
	if f:IsShown() then
		for _, b in ipairs(FrameButtons(f)) do
			local s = b:GetFrameStrata()
			if s ~= BAG_STRATA then
				b.jdGameStrata = b.jdGameStrata or s
				pcall(b.SetFrameStrata, b, BAG_STRATA)
			end
		end
	end
end

local function SinkBags()
	Sink(ContainerFrameCombinedBags)
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do Sink(_G["ContainerFrame" .. i]) end
end
ns.bagSink = SinkBags

local function WatchBagFrames()
	-- The reagent bag opened alone (a click on its slot in the bag bar, its key):
	-- the backpack opens too and takes it in, never a window of its own (user,
	-- 2026-12-25). Only with the game's combined bag on. A frame later: the game
	-- is still laying the reagent window out in its OnShow; unseen till then
	-- (OnBagShow). In here: the main chunk is at Lua's 200-locals limit.
	local function NotAlone()
		if ns.Off() then return end -- turned off (Options)
		local cb, m = ContainerFrameCombinedBags, ContainerFrameSettingsManager
		if not cb or cb:IsShown() or not ReagentFrame() or type(OpenBackpack) ~= "function" then return end
		if not (m and m.IsUsingCombinedBags and m:IsUsingCombinedBags()) then return end
		-- On its own tab; the one before again when the bag shuts.
		local tab = bagTab.SoulWorn() and "shards" or "reagents"
		if bagTab.open ~= tab then bagTab.open, bagTab.back = tab, bagTab.open end
		local ok, err = pcall(OpenBackpack)
		if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue reagent alone", err) end
	end
	local frames = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, f in pairs(frames) do
		if f then
			f.jdGameStrata = f.jdGameStrata or f:GetFrameStrata()
			Sink(f)
			f:HookScript("OnShow", Sink)
			pcall(MakeMovable, f)
			-- Our look, looked at again on every opening: the game makes the
			-- watched currencies' row later.
			if not ns.Off() then ns.bagDress(f, true) end
			f:HookScript("OnShow", function(self) if not ns.Off() then ns.bagDress(self, true) end end)
			f:HookScript("OnShow", OnBagShow)
			f:HookScript("OnHide", OnBagHide)
			f:HookScript("OnShow", function(self)
				if self ~= ContainerFrameCombinedBags and self:GetID() == REAGENT_BAG then C_Timer.After(0, NotAlone) end
			end)
			-- The reagent bag shut while the backpack stays: open again.
			f:HookScript("OnHide", function(self)
				if self ~= ContainerFrameCombinedBags and self:GetID() == REAGENT_BAG then
					C_Timer.After(0, OpenReagent)
				end
			end)
			f:HookScript("OnShow", function(self) LogFrame(self, "show") end)
			f:HookScript("OnHide", function(self) LogFrame(self, "hide") end)
		end
	end
	-- The reagent bag shut with the backpack it is shown in.
	if ContainerFrameCombinedBags then
		-- With the backpack, right away; SpreadRows tries again a frame later.
		-- A frame later, not in OnShow (user, 2026-12-08: holes in Crafting,
		-- a click on the reagent bag showed them): the game raises the
		-- backpack after its OnShow, over a reagent window opened in it, and
		-- that window's buttons stayed under the backpack's background.
		ContainerFrameCombinedBags:HookScript("OnShow", function() C_Timer.After(0, OpenReagent) end)
		-- The reagent buttons kept level with the backpack when it can have
		-- moved: shown (the game raises it after its OnShow), raised, its
		-- strata set, any click (a click raises a window), laid out again.
		-- Not every frame (user, 2026-12-13).
		local cb = ContainerFrameCombinedBags
		local function Keep()
			if cb:IsShown() and Absorbed() then pcall(KeepReagentLevel, cb) end
		end
		local function KeepSoon()
			C_Timer.After(0, Keep)
			C_Timer.After(0.1, Keep)
		end
		ns.bagKeepReagent = KeepSoon
		if BagItemSearchBox then BagItemSearchBox:HookScript("OnTextChanged", SearchChanged) end
		cb:HookScript("OnShow", KeepSoon)
		hooksecurefunc(cb, "Raise", KeepSoon)
		hooksecurefunc(cb, "SetFrameStrata", KeepSoon)
		hooksecurefunc(cb, "SetFrameLevel", KeepSoon)
		local clicks = CreateFrame("Frame")
		pcall(clicks.RegisterEvent, clicks, "GLOBAL_MOUSE_DOWN")
		clicks:SetScript("OnEvent", function() if cb:IsShown() then KeepSoon() end end)
		ContainerFrameCombinedBags:HookScript("OnHide", function(self)
			self.jdReagentTries = nil
			if bagTab.back then bagTab.open, bagTab.back = bagTab.back, nil end
			AllBack()
			if ns.Off() then return end
			if NumSlots(REAGENT_BAG) > 0 and IsBagOpen and CloseBag and IsBagOpen(REAGENT_BAG) then
				pcall(CloseBag, REAGENT_BAG)
			end
		end)
	end
	if type(ToggleBag) == "function" then
		hooksecurefunc("ToggleBag", function(id)
			frameLog[#frameLog + 1] = date("%H:%M:%S") .. " ToggleBag " .. tostring(id)
				.. " open=" .. tostring(IsBagOpen and IsBagOpen(id))
			-- The reagent bag's slot or key pressed again: it shut only its
			-- own window, the backpack it is shown in goes too.
			local cb = ContainerFrameCombinedBags
			if id == REAGENT_BAG and not ns.Off() and cb and cb:IsShown() and not ReagentFrame()
				and NumSlots(REAGENT_BAG) > 0 and type(CloseBackpack) == "function" then
				pcall(CloseBackpack)
			end
		end)
	end
end

-- ------------------------------------------------------------ off and on
-- Turned off in the options (Guard.lua ns.SetOff): every entry point above
-- returns at once; here all of ours comes off the bags, and the game lays
-- them out again as it opens them. Turned on: ours back, bags opened again.
local function SavePoints(fr)
	if not fr or fr.jdGamePts then return end
	local pts = {}
	for i = 1, fr:GetNumPoints() do pts[#pts + 1] = { fr:GetPoint(i) } end
	fr.jdGamePts = pts
end
ns.SavePoints = SavePoints

local function RestorePoints(fr)
	if not (fr and fr.jdGamePts and #fr.jdGamePts > 0) then return end
	fr:ClearAllPoints()
	for _, pt in ipairs(fr.jdGamePts) do pcall(fr.SetPoint, fr, unpack(pt)) end
end

local function AllBagFrames()
	local list = {}
	if ContainerFrameCombinedBags then list[#list + 1] = ContainerFrameCombinedBags end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then list[#list + 1] = f end
	end
	return list
end

local function GameBags()
	if sorting then StopSort() end
	HidePrices()
	SmallMoney(false)
	wipe(hiddenTill)
	for _, f in ipairs(AllBagFrames()) do
		ns.bagDress(f, false)
		if f.jdSnakeF then f.jdSnakeF:Hide() end
		if f.jdTabs then f.jdTabs:Hide() end
		if f.jdReagentBox then f.jdReagentBox:Hide() end
		f.jdBoxed, f.jdGameLayout, f.jdReagentBtns = false, nil, nil
		if f.jdW and f.jdBaseW then
			f:SetWidth(f.jdBaseW)
			f.jdW, f.jdBaseW = nil, nil
		end
		if f.jdScaled then
			f:SetScale(f.jdGame or 1)
			f.jdScaled, f.jdGame = nil, nil
		end
		f:SetAlpha(1)
		if f.jdGameStrata and f:GetFrameStrata() ~= f.jdGameStrata then f:SetFrameStrata(f.jdGameStrata) end
		local btns = FrameButtons(f)
		if type(f.Items) == "table" then
			for _, b in pairs(f.Items) do btns[#btns + 1] = b end
		end
		for _, b in ipairs(btns) do
			if type(b) == "table" and b.SetScale then
				if b.jdHalf or b.jdBig then b:SetScale(1) b.jdHalf, b.jdBig = nil, nil end
				SetGone(b, nil)
				SetFree(b, nil)
				if b.jdGameStrata then
					b:SetFrameStrata(b.jdGameStrata)
					b.jdGameStrata = nil
				end
				b.jdMine, b.jdInBox, b.jdNoStrip = nil, nil, nil
			end
		end
	end
	local sb = BagItemSearchBox
	if sb and sb.jdOrigH then
		RestorePoints(sb)
		if sb.jdOrigW then sb:SetWidth(sb.jdOrigW) end
		sb:SetHeight(sb.jdOrigH)
		for _, key in ipairs({ "Left", "Middle", "Right" }) do
			if sb[key] and sb[key].SetHeight then sb[key]:SetHeight(sb.jdOrigH) end
		end
		sb.jdMine, sb.jdGame = nil, nil
	end
	RestorePoints(BagItemAutoSortButton)
	if resetBtn then resetBtn:Hide() end
end

local function OurBags()
	for _, f in ipairs(AllBagFrames()) do
		ns.bagDress(f, true)
		Sink(f)
	end
end

-- The open bags shut and opened again: the game lays them out afresh, and
-- ours follows if on.
local function Reopen()
	local open = #BagFrames() > 0
	if not (open and CloseAllBags and OpenAllBags) then return end
	CloseAllBags()
	C_Timer.After(0, function() pcall(OpenAllBags) end)
end

local function Toggle(off)
	-- Not in combat: the bags' buttons cannot be touched then.
	if InCombatLockdown() then
		local w = CreateFrame("Frame")
		w:RegisterEvent("PLAYER_REGEN_ENABLED")
		w:SetScript("OnEvent", function(self)
			self:UnregisterAllEvents()
			if ns.Off() == off then pcall(Toggle, off) end
		end)
		return
	end
	if off then GameBags() else OurBags() end
	Reopen()
end
ns.OnToggle(Toggle)
ns.bagGameLook = GameBags

local pendingRefresh
local function SoonRefresh()
	if ns.Off() then return end -- turned off (Options)
	if pendingRefresh then return end
	pendingRefresh = true
	C_Timer.After(0.1, function()
		pendingRefresh = false
		RefreshPrices()
	end)
end
ns.bagRefresh = SoonRefresh
-- For Auction House Assistant: prices again after an Auctionator scan, and
-- its market window's coins as the bags write them.
BagAssistant_Refresh = SoonRefresh
BagAssistant_Short = Short

-- ------------------------------------------------------------ debug dump
-- Written into BagAssistantDB.bagDebug on every /reload and logout, so the
-- bags can be checked from the saved file instead of guessed (user,
-- 2026-12-07): settings, the layout, every item with its section, value and
-- wanted place, which items are not where they should be, the sort log.
local GROUP_NAME = { [0] = "home", "gear", "use", "craft", "recipe", "other", "quest", "junk",
	[GROUP_AMMO] = "ammo", [GROUP_SOUL] = "shards",
	[GROUP_POTION] = "potion", [GROUP_SCROLL] = "scroll", [GROUP_FOOD] = "food",
	[GROUP_HERB] = "herb", [GROUP_CLOTH] = "cloth", [GROUP_LEATHER] = "leather", [GROUP_METAL] = "metal",
	[GROUP_COOK] = "cooking", [GROUP_ELEMENT] = "elemental", [GROUP_ENCHANT] = "enchanting",
	[GROUP_PARTS] = "parts" }

local function ItemName(t)
	local name = t.hyperlink and t.hyperlink:match("%[(.-)%]")
	return name or tostring(t.itemID)
end

local function Dump()
	if type(BagAssistantDB) ~= "table" then return end
	local d = {
		at = date("%Y-%m-%d %H:%M:%S"),
		combinedBags = GetCVar and GetCVar("combinedBags"),
		columns = Columns(),
		autoOff = AutoSortOff(),
		autoBroken = autoBroken or false,
		sortingNow = sorting or false,
		bagScale = BAG_SCALE,
		layout = lastLayout,
		log = sortLog,
	}
	local bags = {}
	for bag = 0, LastBag() do
		local _, family = 0, nil
		if Container.GetContainerNumFreeSlots then _, family = Container.GetContainerNumFreeSlots(bag) end
		bags[#bags + 1] = bag .. ": " .. NumSlots(bag) .. " slots, family " .. tostring(family)
			.. (PlainBag(bag) and "" or " (not sorted)")
	end
	d.bags = bags
	local pos, blockOf, R = VisualPlan()
	d.rows = R
	local list = {}
	local dumpBags = {}
	for bag = 0, LastBag() do
		dumpBags[#dumpBags + 1] = bag
	end
	if Absorbed() then dumpBags[#dumpBags + 1] = REAGENT_BAG end
	for _, bag in ipairs(dumpBags) do
		do
			for slot = 1, NumSlots(bag) do
				local key = bag .. ":" .. slot
				local t = Item(bag, slot)
				local p = pos[key]
				local where = not p and "NOT PLACED" or p.home and "home" or ("r" .. p.row .. " c" .. p.col)
				if t then
					local g = Group(t, bag, slot)
					-- The game's class and subclass of it (user, 2026-12-12: can
					-- Crafting be split further by what the game knows?).
					local cls = ""
					local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
					if instant then
						local ok, _, iType, iSub, _, _, classID, subID = pcall(instant, t.itemID)
						if ok then
							cls = string.format(" [%s/%s %s:%s]", tostring(iType), tostring(iSub), tostring(classID), tostring(subID))
						end
					end
					list[#list + 1] = string.format("%s %s x%d %s %s at %s%s", key, ItemName(t), t.stackCount or 1,
						GROUP_NAME[g] or tostring(g), tostring(StackValue(t)), where, cls)
				else
					list[#list + 1] = string.format("%s empty (%s) at %s", key, tostring(GROUP_NAME[blockOf[key]] or "-"), where)
				end
			end
		end
	end
	d.slots = list
	d.frameLog = frameLog
	local frames = {}
	local all = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do all[#all + 1] = _G["ContainerFrame" .. i] end
	for _, fr in pairs(all) do
		if fr then
			local ok, st = pcall(FrameState, fr)
			frames[#frames + 1] = ok and st or tostring(st)
		end
	end
	d.frames = frames
	d.reagentBag = string.format("id=%s slots=%s soul=%s open=%s", tostring(REAGENT_BAG), tostring(NumSlots(REAGENT_BAG)),
		tostring(bagTab.SoulWorn()),
		tostring(IsBagOpen and IsBagOpen(REAGENT_BAG)))
	local rf = ReagentFrame()
	if rf then
		local list = {}
		for _, b in ipairs(FrameButtons(rf)) do
			local p, rel, _, x, y = b:GetPoint(1)
			list[#list + 1] = string.format("%s id=%s shown=%s alpha=%.2f at %s %s %s,%s level=%s strata=%s", b:GetName() or "?",
				tostring(b:GetID()), tostring(b:IsVisible()), b:GetEffectiveAlpha() or 0, tostring(p),
				tostring(rel and rel.GetName and rel:GetName()), x and math.floor(x) or "-", y and math.floor(y) or "-",
				tostring(b:GetFrameLevel()), tostring(b:GetFrameStrata()))
		end
		local cb = ContainerFrameCombinedBags
		local own = cb and FrameButtons(cb)[1]
		list[#list + 1] = string.format("backpack level=%s strata=%s its buttons level=%s; reagent window level=%s strata=%s",
			tostring(cb and cb:GetFrameLevel()), tostring(cb and cb:GetFrameStrata()), tostring(own and own:GetFrameLevel()),
			tostring(rf:GetFrameLevel()), tostring(rf:GetFrameStrata()))
		d.reagentButtons = list
	end
	BagAssistantDB.bagDebug = d
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "MERCHANT_CLOSED", "MAIL_CLOSED", "BANKFRAME_CLOSED",
	"AUCTION_HOUSE_CLOSED", "TRADE_CLOSED", "PLAYER_ENTERING_WORLD", "INVENTORY_SEARCH_UPDATE" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event, item)
	local ok, err = pcall(function()
		if event == "PLAYER_LOGOUT" then
			Dump()
			return
		end
		if event == "PLAYER_LOGIN" then
			-- Always the Combined Backpack (user, 2026-12-08): the separate
			-- bags piled up over the screen. Turned back on at every login.
			if ns.Off() then
				-- Turned off (Options): the game's own choice.
			elseif C_CVar and C_CVar.GetCVarBool and not C_CVar.GetCVarBool("combinedBags") then
				pcall(C_CVar.SetCVar, "combinedBags", "1")
			elseif not C_CVar and GetCVarBool and not GetCVarBool("combinedBags") then
				pcall(SetCVar, "combinedBags", "1")
			end
			-- "Bags by price" (sections and sorting) on by default; turned
			-- back on once for those who had it off (user, 2026-12-08: a
			-- friend's backpack showed no sections).
			if type(BagAssistantDB) == "table" and not BagAssistantDB.bagSortOn1 then
				BagAssistantDB.noBagSort = nil
				BagAssistantDB.bagSortOn1 = true
			end
			WatchBagFrames()
			WatchSplit()
			-- Turned off before this login: the game's look from the start.
			if ns.Off() then GameBags() end
			if type(UpdateContainerFrameAnchors) == "function" then
				hooksecurefunc("UpdateContainerFrameAnchors", function()
					SinkBags()
					pcall(ScaleBags)
					PlaceAllMoved()
					local rf = Absorbed() and ReagentFrame()
					if rf then pcall(HideReagentFrame, rf) end
					SoonSpread()
				end)
			end
			-- The game laying the buttons out again: rows apart again.
			local frames = { ContainerFrameCombinedBags }
			for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
			for _, fr in pairs(frames) do
				for _, m in ipairs({ "UpdateItemLayout", "UpdateFrameSize", "Update" }) do
					if fr and type(fr[m]) == "function" then hooksecurefunc(fr, m, SoonSpread) end
				end
			end
			-- Marking or unmarking an item in Scrap changes its sum and moves
			-- the item into or out of the Scrap section.
			if type(_G.Scrap) == "table" and type(_G.Scrap.ToggleJunk) == "function" then
				hooksecurefunc(_G.Scrap, "ToggleJunk", SoonRefresh)
			end
		elseif event == "INVENTORY_SEARCH_UPDATE" then
			-- Typing in the bag search: prices off the dimmed items.
			if not SearchChanged() then SoonRefresh() end
		elseif event == "GET_ITEM_INFO_RECEIVED" then
			ItemCame(item)
		elseif event == "BAG_UPDATE_DELAYED" then
			-- What was split has landed: its empty slot is not needed any more.
			if split and not SplitHeld() then EndSplit() end
			SoonSpread()   -- the prices with it
		else
			-- Combat over, a vendor or mailbox closed: catch up, out of sight.
			SinkBags()
			SoonSpread()
		end
	end)
	if not ok and BagAssistant_ReportError then BagAssistant_ReportError("BagValue", err) end
end)

-- ------------------------------------------------------------ Sell Price
-- The game's own "Sell Price" line off the item tooltips where the price is
-- said already: under the item in the bag (user, 2026-12-13), or, with no
-- prices there (user, 2026-12-25), by Auctionator's Vendor line in the same
-- tooltip. Back when the addon is turned off (Options). The money line is the tooltip's own
-- OnTooltipAddMoney script: ours in its place, so nothing of ours runs
-- inside the game's tooltip code; only on a client without that script,
-- the tooltip data's SellPrice line skipped.
do
	local function VendorLine()
		local C = Auctionator and Auctionator.Config
		if not (C and C.Get and C.Options and C.Options.VENDOR_TOOLTIPS) then return false end
		local ok, on = pcall(C.Get, C.Options.VENDOR_TOOLTIPS)
		return ok and on and true or false
	end
	local function Hidden() return not ns.Off() and (PRICES or VendorLine()) end
	local swapped = false
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tip and tip.HasScript and tip:HasScript("OnTooltipAddMoney") then
			local orig = tip:GetScript("OnTooltipAddMoney")
			tip:SetScript("OnTooltipAddMoney", function(self, ...)
				if not Hidden() and orig then return orig(self, ...) end
			end)
			swapped = true
		end
	end
	if not swapped and TooltipDataProcessor and TooltipDataProcessor.AddLinePreCall
		and Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice then
		TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.SellPrice, function()
			if Hidden() then return true end
		end)
	end
end

-- ------------------------------------------------------------ how many
-- In an item's tooltip, how many of it are in the bags, all stacks together
-- (user, 2026-12-25). After it how many are in the bank,
-- as it was on the last visit (BankView keeps it). Columns of the small
-- table that Auction House Assistant's prices stand in too.
-- A small table in an item's tooltip, one for all of our addons: what one costs,
-- a price a row (user, 2026-12-30, by a drawing: side by side they made the
-- tooltip too wide): Vendor, Auction min and median (Auction House Assistant), and
-- how many are on sale at that price. In the look of Professions Assistant's
-- table of mobs (user, 2026-12-27: as lines the prices stood at the far edge of
-- a tooltip made wide by that table). The same code in Auction House Assistant
-- and Bag Assistant, the first one loaded makes it: change it in both.
-- Add(tip, order, name, price, count, per): a row more, or that row anew; its
-- place goes by order; count: a text or nil, the column "#" is there when a row
-- has one; per: the head over the prices. True when it is in.
-- Corner(tip, text, name): how many you have, at the right of the item's name
-- (user, the same day), nil: gone. Least(tip): the width that takes.
-- IsLast(tip): nothing in the tooltip after the table.
-- Width(tip), Needs(tip): what it and each of its columns take, edges too.
-- Fit(tip, width, widths): made as wide as the tables under it (user,
-- 2026-12-28: neat tables), its columns too; without widths the names and
-- the prices share the room in halves. Not called: as wide as the tooltip (user, 2027-01-01: next to
-- a long text it ended halfway).
AssistantTipTable = AssistantTipTable or (function()
	local PAD = 5
	local EDGE = 10   -- of the game's tooltip: from its frame to its words
	local BLANK = "\194\160"   -- a line of spaces at the end the game leaves out of the height
	-- a corner of the round coin's picture, where there is nothing
	local ROOM = " |TInterface\\MoneyFrame\\UI-CopperIcon:1:%d:0:0:64:64:0:1:0:1|t"
	local states = setmetatable({}, { __mode = "k" })
	local thinFont, rowFont, ruler, nameRuler
	-- what the game says of its own tooltip's lines can be a secret value, not to
	-- be compared (user, 2026-12-28: an error at the auction house)
	local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end

	local function Line(tip, n) return _G[tip:GetName() .. "TextLeft" .. n] end

	local function Wipe(s)
		for _, fs in ipairs(s.cells) do fs:Hide() end
		for _, tx in ipairs(s.texs) do tx:Hide() end
		s.cellsUsed, s.texsUsed = 0, 0
	end
	-- the ground and the frame's gold of our windows (user, 2026-12-28: "what
	-- blue is that? compare it with Damage's"), while the table is there
	local function Paint(tip, s)
		if not s.bg then
			s.bg = tip:CreateTexture(nil, "BACKGROUND", nil, 6)
			s.bg:SetPoint("TOPLEFT", tip, "TOPLEFT", 3, -3)
			s.bg:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", -3, 3)
			s.bg:SetColorTexture(0.020, 0.071, 0.098, 1)
		end
		s.bg:Show()
		s.painted = tip.NineSlice
		if s.painted and s.painted.SetBorderColor then s.painted:SetBorderColor(0.76, 0.54, 0.16, 1) end
	end
	local function Clear(s)
		Wipe(s)
		if s.bg then s.bg:Hide() end
		if s.painted and s.painted.SetBorderColor then s.painted:SetBorderColor(1, 1, 1, 1) end
		s.painted = nil
		-- the last first: a line can be in it twice, its own font the earlier
		for i = #s.thin, 1, -1 do s.thin[i][1]:SetFontObject(s.thin[i][2] or GameTooltipText) end
		s.thin, s.rows, s.first, s.last, s.mark, s.wide, s.widths = {}, {}, nil, nil, nil, nil, nil
	end
	-- the room for words in the tooltip as it is now, 0: kept secret
	local function Inner(tip)
		local w = tip:GetWidth()
		return not Secret(w) and math.floor((w or 0) - EDGE * 2 + 0.5) or 0
	end
	local Follow
	-- Professions Assistant's tables hold the width themselves (raWide)
	local function Uncorner(tip, s)
		if s.corner then s.corner:Hide() end
		if s.least and not tip.raWide and tip.SetMinimumWidth then tip:SetMinimumWidth(0) end
		s.least = nil
	end
	local function State(tip)
		local s = states[tip]
		if not s then
			s = { cells = {}, texs = {}, thin = {}, rows = {}, cellsUsed = 0, texsUsed = 0 }
			states[tip] = s
			local function Gone()
				Clear(s)
				Uncorner(tip, s)
			end
			tip:HookScript("OnHide", Gone)
			tip:HookScript("OnSizeChanged", function(self) Follow(self) end)
			if tip:HasScript("OnTooltipCleared") then tip:HookScript("OnTooltipCleared", Gone) end
		end
		return s
	end
	-- its lines are still the ones it was laid on
	local function Live(tip, s)
		if not (s.first and tip:NumLines() >= s.last) then return false end
		local text = Line(tip, s.first + 1):GetText()
		return Secret(text) or s.mark == nil or text == s.mark
	end

	-- a line a few pixels high: the room over and under the table
	local function Thin(tip, s, n)
		if not thinFont then
			thinFont = CreateFont("AssistantTipTableThinFont")
			thinFont:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 3, "")
		end
		local fs = Line(tip, n)
		s.thin[#s.thin + 1] = { fs, fs:GetFontObject() }
		fs:SetFontObject(thinFont)
	end

	-- a row's line: a little higher than its words
	local function Row(tip, s, n)
		if not rowFont then
			rowFont = CreateFont("AssistantTipTableRowFont")
			local file, size = GameTooltipText:GetFont()
			rowFont:SetFont(file or STANDARD_TEXT_FONT, (size or 12) + 4, "")
		end
		local fs = Line(tip, n)
		s.thin[#s.thin + 1] = { fs, fs:GetFontObject() }
		fs:SetFontObject(rowFont)
	end

	local function Cell(tip, s, text, r, g, b)
		s.cellsUsed = s.cellsUsed + 1
		local fs = s.cells[s.cellsUsed]
		if not fs then
			fs = tip:CreateFontString(nil, "ARTWORK", "GameTooltipText")
			fs:SetJustifyH("LEFT")
			fs:SetWordWrap(false)
			s.cells[s.cellsUsed] = fs
		end
		fs:ClearAllPoints()
		fs:SetWidth(0)
		fs:SetText(text)
		fs:SetTextColor(r, g, b)
		fs:Show()
		return fs, math.ceil(fs:GetStringWidth())
	end
	local function Tex(tip, s, layer, r, g, b, a)
		s.texsUsed = s.texsUsed + 1
		local tx = s.texs[s.texsUsed]
		if not tx then
			tx = tip:CreateTexture(nil, "BORDER")
			s.texs[s.texsUsed] = tx
		end
		tx:SetDrawLayer(layer)
		tx:SetColorTexture(r, g, b, a)
		tx:ClearAllPoints()
		tx:Show()
		return tx
	end

	-- A price cut after each of its coins, so that the coins of all the rows
	-- stand under each other: { gold's part, silver's, copper's }, some nil; nil:
	-- not such a text.
	local COINS = { "UI%-GoldIcon", "UI%-SilverIcon", "UI%-CopperIcon" }
	local function Parts(price)
		local parts, found = {}, false
		local rest = price:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(".-|T.-|t", function(part)
			for i, coin in ipairs(COINS) do
				if part:find(coin) and not parts[i] then
					parts[i], found = part, true
					return ""
				end
			end
		end)
		if found and not rest:find("%S") then return parts end
	end

	-- The table drawn, the first two columns sharing the room left over, or all as
	-- Fit said. What each column needs is kept (Needs).
	local function Lay(tip, s)
		Wipe(s)
		s.inner = Inner(tip)
		local cols, per = 2, nil
		for _, row in ipairs(s.rows) do
			if row.count then cols = 3 end
			per = row.per or per
		end
		local lines, needs = {}, { 0, 0, 0 }
		local function Put(li, ci, text, r, g, b)
			local fs, w = Cell(tip, s, text, r, g, b)
			lines[li][ci], needs[ci] = fs, math.max(needs[ci], w)
		end
		lines[1] = {}
		for ci, text in ipairs({ "Price", per or "", "#" }) do
			if ci <= cols then Put(1, ci, text, 1, 0.80, 0.39) end
		end
		local coins, sums = { 0, 0, 0 }, {}
		for i, row in ipairs(s.rows) do
			lines[i + 1] = {}
			Put(i + 1, 1, row.name, 1, 1, 1)
			if row.count then Put(i + 1, 3, row.count, 1, 1, 1) end
			local parts = Parts(row.price)
			if parts then
				sums[i + 1] = {}
				for c = 1, 3 do
					if parts[c] then
						local fs, w = Cell(tip, s, parts[c], 1, 1, 1)
						sums[i + 1][c], coins[c] = fs, math.max(coins[c], w)
					end
				end
			else
				Put(i + 1, 2, row.price, 1, 1, 1)
			end
		end
		needs[2] = math.max(needs[2], coins[1] + coins[2] + coins[3])
		needs[cols + 1] = nil
		local total = 0
		for ci = 1, cols do
			needs[ci] = needs[ci] + PAD * 2
			total = total + needs[ci]
		end
		s.needs, s.width = needs, total

		local widths = s.widths and #s.widths == cols and s.widths
		if not widths then
			-- the names and the prices share the room in halves (user, 2027-01-01: all
			-- of it went to the names), unless one of them needs more; "#" as it is
			local room = math.max(s.wide or s.inner, total) - (needs[3] or 0)
			local first = math.min(math.max(math.floor(room / 2), needs[1]), room - needs[2])
			widths = { first, room - first, needs[3] }
		end
		local edges = { 0 }
		for ci = 1, cols do edges[ci + 1] = edges[ci] + widths[ci] end
		local wide = edges[cols + 1]
		local head = Line(tip, s.first + 1)
		local foot = Line(tip, s.first + #lines)
		local function Across(line, point, y)
			local tx = Tex(tip, s, "ARTWORK", 0.12, 0.22, 0.25, 1)
			tx:SetHeight(1)
			tx:SetWidth(wide)
			tx:SetPoint("LEFT", line, point, 0, y)
		end
		Across(head, "TOPLEFT", 1)
		for li, cells in ipairs(lines) do
			local line = Line(tip, s.first + li)
			Across(line, "BOTTOMLEFT", -1)
			for ci = 1, cols do
				if cells[ci] then cells[ci]:SetPoint("LEFT", line, "LEFT", edges[ci] + PAD, 0) end
			end
			local x = edges[2] + PAD
			for c = 1, 3 do
				x = x + coins[c]
				local fs = sums[li] and sums[li][c]
				if fs then fs:SetPoint("RIGHT", line, "LEFT", x, 0) end
			end
		end
		for ci = 1, cols + 1 do
			local tx = Tex(tip, s, "ARTWORK", 0.12, 0.22, 0.25, 1)
			tx:SetWidth(1)
			tx:SetPoint("TOPLEFT", head, "TOPLEFT", edges[ci], 1)
			tx:SetPoint("BOTTOMLEFT", foot, "BOTTOMLEFT", edges[ci], -1)
		end
		local function Band(line, x, w)
			local band = Tex(tip, s, "BORDER", 0.060, 0.125, 0.160, 1)
			band:SetPoint("TOPLEFT", line, "TOPLEFT", x, 1)
			band:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", x, -1)
			band:SetWidth(w)
		end
		Band(head, 0, wide)
		-- no number: the cell in the head's colour, not a hole (user, 2026-12-30)
		for i, row in ipairs(s.rows) do
			if cols == 3 and not row.count then Band(Line(tip, s.first + 1 + i), edges[3], widths[3]) end
		end
		-- the tooltip no narrower than the table: its line holds that much room
		-- The picture in it grows with the line's font: measured, and set right.
		-- With tables under it they hold the width (Fit). Only what it needs, not
		-- what it was drawn out to: the tooltip could never get narrower again.
		if s.wide then
			head:SetText(ROOM:format(1))
		else
			-- measured in a text of ours, in the same font: not a secret there
			if not ruler then
				ruler = UIParent:CreateFontString(nil, "ARTWORK", "GameTooltipText")
				ruler:SetFontObject(rowFont)
				ruler:Hide()
			end
			ruler:SetText(ROOM:format(total))
			local w = ruler:GetStringWidth()
			head:SetText(ROOM:format(w > total + 1 and math.max(1, math.floor(total * total / w)) or total))
		end
		s.mark = head:GetText()
		if Secret(s.mark) then s.mark = nil end
		Paint(tip, s)
	end

	-- The tooltip has another width, by a line of anyone's: the table goes along.
	function Follow(tip)
		local s = states[tip]
		if s and not s.wide and s.inner and Live(tip, s) and Inner(tip) ~= s.inner then Lay(tip, s) end
	end

	local M = {}
	function M.Add(tip, order, name, price, count, per)
		if not (tip:GetName() and name and price) then return false end
		local s = State(tip)
		if not Live(tip, s) then
			Clear(s)
			s.first = tip:NumLines() + 1
			s.last = s.first + 2
			for _ = 1, 3 do tip:AddLine(" ") end
			Thin(tip, s, s.first)
			Row(tip, s, s.first + 1)
			Thin(tip, s, s.last)
		end
		local at
		for i, row in ipairs(s.rows) do
			if row.order == order then at = i end
		end
		if not at then
			-- the line under the table becomes the row's, a new one under it; not
			-- when something else stands there already
			if tip:NumLines() ~= s.last then return false end
			Line(tip, s.last):SetText(BLANK)
			Row(tip, s, s.last)
			tip:AddLine(" ")
			s.last = s.last + 1
			Thin(tip, s, s.last)
			at = #s.rows + 1
		end
		s.rows[at] = { order = order, name = name, price = price, count = count, per = per }
		table.sort(s.rows, function(a, b) return a.order < b.order end)
		Lay(tip, s)
		-- once more when it is all there: a width that went and came back in
		-- between is no change to the game
		if not s.due then
			s.due = true
			C_Timer.After(0, function()
				s.due = nil
				Follow(tip)
			end)
		end
		return true
	end
	function M.Corner(tip, text, name)
		local s = State(tip)
		Uncorner(tip, s)
		if not (text and tip:GetName()) then return false end
		if not s.corner then
			s.corner = tip:CreateFontString(nil, "ARTWORK", "GameTooltipHeaderText")
			s.corner:SetJustifyH("RIGHT")
			s.corner:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -EDGE, -EDGE)
		end
		s.corner:SetText(text)
		s.corner:Show()
		-- never over the name
		local first = Line(tip, 1)
		local w = first and first:GetStringWidth() or 0
		if Secret(w) then
			if not nameRuler then
				nameRuler = UIParent:CreateFontString(nil, "ARTWORK", "GameTooltipHeaderText")
				nameRuler:Hide()
			end
			nameRuler:SetText(name or "")
			w = nameRuler:GetStringWidth()
		end
		s.least = math.ceil(w + s.corner:GetStringWidth()) + PAD * 3
		if tip.SetMinimumWidth and not tip.raWide then tip:SetMinimumWidth(s.least + EDGE * 2) end
		return true
	end
	function M.Least(tip)
		local s = states[tip]
		return s and s.least or 0
	end
	function M.IsLast(tip)
		local s = states[tip]
		return s and Live(tip, s) and tip:NumLines() == s.last or false
	end
	function M.Width(tip)
		local s = states[tip]
		return s and Live(tip, s) and s.width or 0
	end
	function M.Needs(tip)
		local s = states[tip]
		return s and Live(tip, s) and s.needs or nil
	end
	function M.Fit(tip, width, widths)
		local s = states[tip]
		if not (s and Live(tip, s)) then return end
		s.wide, s.widths = width, widths
		Lay(tip, s)
	end
	return M
end)()
do
	-- By name too: rings "of Fire Protection" and "of the Bear" are one itemID.
	local function Same(link) return link and link:match("%[(.-)%]") end
	local function CountOf(id, link)
		local name, n = Same(link), 0
		local function Add(bag)
			for slot = 1, NumSlots(bag) do
				local t = Item(bag, slot)
				if t and t.itemID == id and (not name or (Same(t.hyperlink) or name) == name) then
					n = n + (t.stackCount or 1)
				end
			end
		end
		for bag = 0, LastBag() do Add(bag) end
		if REAGENT_BAG > LastBag() then Add(REAGENT_BAG) end
		return n
	end
	local function BankCount(id, link)
		local saved = type(BagAssistantDB) == "table" and BagAssistantDB.bankSaved
		local name, n = Same(link), 0
		for _, c in ipairs(type(saved) == "table" and saved.containers or {}) do
			for _, it in pairs(c.items or {}) do
				if it.id == id and (not name or (Same(it.link) or name) == name) then n = n + (it.n or 1) end
			end
		end
		return n
	end
	-- At the right of the item's name, not in the table (user, 2026-12-30): "x5",
	-- what lies elsewhere after it, grey.
	local function Corner(tip, link, bag, bank, guild)
		local parts = {}
		if (bag or 0) > 0 then parts[1] = "|cffffffffx" .. bag .. "|r" end
		if (bank or 0) > 0 then parts[#parts + 1] = "|cffa0a0a0bank x" .. bank .. "|r" end
		if (guild or 0) > 0 then parts[#parts + 1] = "|cffa0a0a0guild x" .. guild .. "|r" end
		return AssistantTipTable.Corner(tip, parts[1] and table.concat(parts, "  "), Same(link))
	end
	local function AddCount(tip, data)
		if tip ~= GameTooltip then return end
		if ns.Off() then AssistantTipTable.Corner(tip) return end
		-- An item of the All view: its own counts, place by place.
		local owner = tip.GetOwner and tip:GetOwner()
		local src = type(owner) == "table" and owner.src
		if type(src) == "table" then
			owner.counted = Corner(tip, owner.link, src.bag, src.bank, src.guild)
			return
		end
		local link = type(data) == "table" and data.hyperlink or nil
		if not link and tip.GetItem then link = select(2, tip:GetItem()) end
		local id = type(data) == "table" and data.id or link and tonumber(link:match("item:(%d+)"))
		if not id then AssistantTipTable.Corner(tip) return end
		Corner(tip, link, CountOf(id, link), BankCount(id, link))
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) pcall(AddCount, tip, data) end)
	elseif GameTooltip and GameTooltip.HookScript then
		-- Once per item: the game calls this twice for a recipe.
		local done
		GameTooltip:HookScript("OnTooltipCleared", function() done = nil end)
		GameTooltip:HookScript("OnTooltipSetItem", function(tip)
			if done then return end
			done = true
			pcall(AddCount, tip)
		end)
	end
end
