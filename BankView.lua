-- Bank and Guild bank tabs on the Combined Backpack (user, 2026-12-07):
--  * Icons down its left side: Bag (the backpack as it is), Bank,
--    Guild bank and All.
--  * The bank and the guild bank are kept from the last visit to each: every
--    item in the game's own order (nothing sorted), with its vendor price.
--  * The bank is one grid, its parts one after another, no tabs of its own
--    (user: "why split it?"); the guild bank keeps its tabs, as in the game.
--  * All: bag, bank and guild bank together,
--    the same item in one cell, in the bag's sections, priciest first.
-- The bank's order is read off the game's own bank window while it is open
-- (where each slot's button sits); until then a plain grid.
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)
local Container = C_Container or {}

-- Cells as big as the bag's and as far apart (user, 2026-12-07: "the same
-- size"); taken from the backpack's own layout (BagValue) each time.
-- VGAP -1: rows with no margin, as in the bags (user, 2026-12-08): the
-- price strip right under its item, the next row right under the strip.
local CELL, GAP, VGAP = 37, 5, -1
local PAD, TOP, SUBTABS, FOOT, HEAD = 10, ns.HEAD_H, 34, 22, 14
-- How much bigger than the game's a slot is (BagValue: SLOT_SCALE); CELL and
-- GAP are with it.
local BIG = 1

local function Sizes()
	local c = ns.bagCell
	if c and c.w and c.w > 10 then
		CELL = c.w
		GAP = math.max(1, (c.dx or c.w + 5) - c.w)
		BIG = c.scale or 1
		-- No prices under the items: the rows as far apart as the columns.
		if not ns.bagPrices then VGAP = GAP end
	end
end

local function Strip() return ns.bagStrip or 12 end
-- A row and the price strip under it.
local function RowH()
	if not ns.bagPrices then return CELL + VGAP end
	return CELL + (Strip() + VGAP) * BIG
end

local function DB()
	if type(BagAssistantDB) ~= "table" then BagAssistantDB = {} end
	return BagAssistantDB
end

local function Global()
	if type(BagAssistantGlobal) ~= "table" then BagAssistantGlobal = {} end
	return BagAssistantGlobal
end

local function NumSlots(bag)
	if not Container.GetContainerNumSlots then return 0 end
	local ok, n = pcall(Container.GetContainerNumSlots, bag)
	return ok and type(n) == "number" and n or 0
end

local function Item(bag, slot)
	if not Container.GetContainerItemInfo then return end
	local ok, t = pcall(Container.GetContainerItemInfo, bag, slot)
	if ok and type(t) == "table" and t.itemID then return t end
end

local function Report(step, err)
	if BagAssistant_ReportError then BagAssistant_ReportError(step, err) end
end

local function AllOn()
	return DB().bagAllInOne and true or false
end
-- "Bags in one" (user, 2026-12-27): All in one's look, the bags alone, no
-- bank or guild bank. bagAllInOne = "bags" for it (true: All in one).
local function BagsOnly()
	return DB().bagAllInOne == "bags"
end

-- ------------------------------------------------------------ the bank
local BANK = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1

-- Every container the bank may have, in the game's order: the bank itself,
-- then its bags or tabs.
local function BankIDs()
	local ids, seen = {}, {}
	local function Add(id)
		if type(id) == "number" and not seen[id] then
			seen[id] = true
			ids[#ids + 1] = id
		end
	end
	Add(BANK)
	local E = Enum and Enum.BagIndex
	local more = {}
	if E then
		for k, v in pairs(E) do
			if type(k) == "string" and type(v) == "number" and k:find("Bank")
				and not k:find("Account") and not k:find("Warband") then
				more[#more + 1] = v
			end
		end
	end
	if #more == 0 then
		local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + (NUM_REAGENTBAG_SLOTS or 0))
		for i = 1, (NUM_BANKBAGSLOTS or 7) do more[#more + 1] = last + i end
	end
	table.sort(more, function(a, b)
		if (a < 0) ~= (b < 0) then return a > 0 end
		return math.abs(a) < math.abs(b)
	end)
	for _, v in ipairs(more) do Add(v) end
	if E and E.Reagentbank then Add(E.Reagentbank) end
	return ids
end

local bankOpen, guildOpen = false, false

-- Tab names and icons of the new-style bank, if the game has it.
local function BankTabInfo()
	local out = {}
	if C_Bank and C_Bank.FetchPurchasedBankTabData and Enum and Enum.BankType then
		local ok, list = pcall(C_Bank.FetchPurchasedBankTabData, Enum.BankType.Character)
		if ok and type(list) == "table" then
			for _, d in ipairs(list) do
				if type(d) == "table" and d.ID then out[d.ID] = { name = d.name, icon = d.icon } end
			end
		end
	end
	return out
end

-- Where the game's bank window puts each slot: the buttons of the open bank,
-- their places turned into columns and rows. Kept per container and per
-- container size (the other tabs of the new bank look the same).
local function ButtonBagSlot(btn)
	local bag, slot
	local name = btn.GetName and btn:GetName()
	local num = name and tonumber(name:match("^BankFrameItem(%d+)$"))
	if num then return BANK, num end
	if btn.GetBankTabID then
		local ok, v = pcall(btn.GetBankTabID, btn)
		if ok then bag = v end
	end
	if bag == nil and btn.GetBagID then
		local ok, v = pcall(btn.GetBagID, btn)
		if ok then bag = v end
	end
	if bag == nil then
		local p = btn:GetParent()
		bag = p and p.GetID and p:GetID()
	end
	if btn.GetContainerSlotID then
		local ok, v = pcall(btn.GetContainerSlotID, btn)
		if ok then slot = v end
	end
	if slot == nil then slot = btn:GetID() end
	return bag, slot
end

local function Walk(frame, depth, out)
	if depth > 6 or not (frame and frame.GetChildren) then return end
	for _, ch in ipairs({ frame:GetChildren() }) do
		if ch.IsVisible and ch:IsVisible() then
			out[#out + 1] = ch
			Walk(ch, depth + 1, out)
		end
	end
end

local function Cluster(list, v)
	for i, u in ipairs(list) do
		if math.abs(u - v) <= 3 then return i end
	end
	list[#list + 1] = v
	return #list
end

local lastScan, lastSeen = {}, {}

-- Returns the containers whose buttons the bank window shows.
local function LearnLayout(sizes)
	local roots = { BankFrame, BankPanel }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f:IsShown() and sizes[f:GetID()] then roots[#roots + 1] = f end
	end
	local all, seen = {}, {}
	for _, r in pairs(roots) do
		if r and r.IsVisible and r:IsVisible() then Walk(r, 0, all) end
	end
	local byBag = {}
	lastSeen = {}
	for _, b in ipairs(all) do
		if not seen[b] and b.GetID and b.GetLeft and not b.isBag and (b.icon or b.Icon or b.IconBorder) then
			seen[b] = true
			local ok, bag, slot = pcall(ButtonBagSlot, b)
			if #lastSeen < 12 then
				lastSeen[#lastSeen + 1] = tostring(b:GetName()) .. " bag=" .. tostring(ok and bag) .. " slot=" .. tostring(ok and slot)
			end
			local n = ok and bag and sizes[bag]
			local l, t = b:GetLeft(), b:GetTop()
			if n and type(slot) == "number" and slot >= 1 and slot <= n and l and t then
				byBag[bag] = byBag[bag] or {}
				byBag[bag][slot] = { l = l, t = t }
			end
		end
	end
	local G = Global()
	G.bankLayouts = G.bankLayouts or {}
	lastScan = {}
	for bag, slots in pairs(byBag) do
		local n, count = sizes[bag], 0
		local xs, ys = {}, {}
		for _, p in pairs(slots) do
			count = count + 1
			Cluster(xs, p.l)
			Cluster(ys, p.t)
		end
		lastScan[#lastScan + 1] = "bag " .. bag .. ": " .. count .. " of " .. n .. " buttons, "
			.. #xs .. " columns, " .. #ys .. " rows"
		if count == n and n > 1 then
			table.sort(xs)
			table.sort(ys, function(a, b) return a > b end)
			local pos = {}
			for slot, p in pairs(slots) do
				pos[slot] = { c = Cluster(xs, p.l) - 1, r = Cluster(ys, p.t) - 1 }
			end
			G.bankLayouts["b" .. bag .. ":" .. n] = pos
			G.bankLayouts["n" .. n] = pos
		end
	end
	return byBag
end

local function GuildLayout()
	-- The guild bank: 7 columns of 14, each two narrow columns of 7 slots,
	-- top to bottom.
	local pos = {}
	for s = 1, 98 do pos[s] = { c = math.floor((s - 1) / 7), r = (s - 1) % 7 } end
	return pos
end

local function LayoutFor(bag, n)
	local L = Global().bankLayouts
	local pos = L and (L["b" .. bag .. ":" .. n] or L["n" .. n])
	if pos then return pos end
	if n == 98 then return GuildLayout() end
	pos = {}
	for s = 1, n do pos[s] = { c = (s - 1) % 8, r = math.floor((s - 1) / 8) } end
	return pos
end

local Redraw -- below

local function SaveBank()
	if not bankOpen then return end
	local tabs, list, sizes = BankTabInfo(), {}, {}
	for _, bag in ipairs(BankIDs()) do
		local n = NumSlots(bag)
		if n > 0 then
			sizes[bag] = n
			local info = tabs[bag]
			local c = { bag = bag, n = n, items = {}, name = info and info.name }
			for slot = 1, n do
				local t = Item(bag, slot)
				if t then
					c.items[slot] = { id = t.itemID, n = t.stackCount or 1, link = t.hyperlink, icon = t.iconFileID, q = t.quality }
				end
			end
			list[#list + 1] = c
		end
	end
	if #list == 0 then return end
	local ok, shown = pcall(LearnLayout, sizes)
	if not ok then
		Report("BankView layout", shown)
		shown = {}
	end
	for _, c in ipairs(list) do c.inWindow = shown[c.bag] and true or nil end
	DB().bankSaved = { at = time(), containers = list }
	local ids = {}
	for _, bag in ipairs(BankIDs()) do ids[#ids + 1] = bag .. "=" .. (sizes[bag] or 0) end
	DB().bankDebug = { at = date("%Y-%m-%d %H:%M:%S"), ids = table.concat(ids, " "), scan = lastScan, buttons = lastSeen }
	if Redraw then Redraw() end
end

local bankPending
local function SoonSaveBank(delay)
	if bankPending then return end
	bankPending = true
	C_Timer.After(delay or 0.3, function()
		bankPending = false
		local ok, err = pcall(SaveBank)
		if not ok then Report("BankView save", err) end
	end)
end

-- ------------------------------------------------------------ the guild bank
local function GuildKey()
	if not (IsInGuild and IsInGuild() and GetGuildInfo) then return end
	local g = GetGuildInfo("player")
	if not g then return end
	local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
	return g .. "-" .. realm, g
end

local function GuildBank()
	local key, name = GuildKey()
	if not key then return end
	local G = Global()
	G.guildBanks = G.guildBanks or {}
	local gb = G.guildBanks[key]
	if not gb then
		gb = { name = name, tabs = {} }
		G.guildBanks[key] = gb
	end
	return gb
end

local function SavedGuild()
	local key = GuildKey()
	local gb = key and Global().guildBanks and Global().guildBanks[key]
	if gb and gb.tabs and next(gb.tabs) then return gb end
end

local function SaveGuildMoney(gb)
	if GetGuildBankMoney then
		local ok, m = pcall(GetGuildBankMoney)
		if ok and type(m) == "number" then gb.money = m end
	end
end

-- careful: a tab we asked for; an event for another tab may come first, so
-- it never replaces a kept tab that had items with an empty one.
local function ReadGuildTab(tab, careful)
	local gb = GuildBank()
	if not (gb and GetGuildBankTabInfo and GetGuildBankItemInfo and GetGuildBankItemLink) then return end
	local name, icon, viewable = GetGuildBankTabInfo(tab)
	if not viewable then return end
	local t = { name = name, icon = icon, at = time(), items = {} }
	local any = false
	for slot = 1, (MAX_GUILDBANK_SLOTS_PER_TAB or 98) do
		local link = GetGuildBankItemLink(tab, slot)
		if link then
			any = true
			local tex, count, _, _, q = GetGuildBankItemInfo(tab, slot)
			t.items[slot] = { id = tonumber(link:match("item:(%d+)")), n = count or 1, link = link, icon = tex, q = q }
		end
	end
	local old = gb.tabs[tab]
	if careful and not any and old and old.items and next(old.items) then return end
	gb.tabs[tab] = t
	gb.at = time()
	SaveGuildMoney(gb)
end

-- On opening, every tab the character may see is asked for in turn; each is
-- read when its answer comes, never before (an unanswered tab would read as
-- empty and wipe what was kept).
local queue, waiting, waitTimer = {}, nil, nil

local function NextQuery()
	waiting = nil
	if waitTimer then waitTimer:Cancel() waitTimer = nil end
	if not guildOpen or #queue == 0 then return end
	waiting = table.remove(queue, 1)
	if QueryGuildBankTab then pcall(QueryGuildBankTab, waiting) end
	-- No answer: skip it, keep what was kept.
	waitTimer = C_Timer.NewTimer(2, NextQuery)
end

local function OnGuildOpen()
	guildOpen = true
	local gb = GuildBank()
	if not (gb and GetGuildBankTabInfo) then return end
	local num = GetNumGuildBankTabs and GetNumGuildBankTabs() or 0
	gb.numTabs = num
	for tab in pairs(gb.tabs) do
		if tab > num then gb.tabs[tab] = nil end
	end
	SaveGuildMoney(gb)
	queue = {}
	for tab = 1, num do
		local name, icon, viewable = GetGuildBankTabInfo(tab)
		if viewable then
			queue[#queue + 1] = tab
		else
			gb.tabs[tab] = gb.tabs[tab] or {}
			gb.tabs[tab].name, gb.tabs[tab].icon, gb.tabs[tab].locked = name, icon, true
		end
	end
	C_Timer.After(0.5, NextQuery)
end

local function OnGuildSlots()
	if not guildOpen then return end
	-- The tab on screen is always loaded.
	local cur = GetCurrentGuildBankTab and GetCurrentGuildBankTab()
	if cur and cur > 0 then ReadGuildTab(cur) end
	if waiting then
		if waiting ~= cur then ReadGuildTab(waiting, true) end
		C_Timer.After(0.3, NextQuery)
	end
	if Redraw then Redraw() end
end

-- ------------------------------------------------------------ what to show
local view = "bag"
local sel = { bank = 1, guild = 1 }
local scroll = {}
local holder, panel
local tabButtons = {}

-- As in the bag (BagValue Value; user, 2026-12-13): the auction's lowest
-- for one times the stack, the vendor's when the auction has none. Third
-- value: true when it is the auction's.
local function Value(it)
	if not (it and it.id) then return 0, false end
	local a = ns.bagAuctionPrice and ns.bagAuctionPrice(it.id, it.link)
	if a then return a * (it.n or 1), false, true end
	local p = ns.bagSellPrice and ns.bagSellPrice(it.id)
	if not p then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
		return 0, true
	end
	return p * (it.n or 1), false
end

local function Money(c, unknown)
	local f = ns.bagCoins or tostring
	return f(c) .. (unknown and " |cff999999+?|r" or "")
end

local function When(at)
	if not at then return "" end
	return "saved " .. date("%d.%m %H:%M", at)
end

-- A block: cells at columns and rows, optionally under a section label.
local function GridBlock(items, layout, n)
	local b = { cells = {}, cols = 1, rows = 1 }
	for s = 1, n do
		local p = layout[s]
		if p then
			b.cells[#b.cells + 1] = { c = p.c, r = p.r, it = items[s] }
			b.cols, b.rows = math.max(b.cols, p.c + 1), math.max(b.rows, p.r + 1)
		end
	end
	return b
end

-- The slots in their own order, in rows as long as the bag's: every window as
-- wide as the bag, nothing jumps from tab to tab (user, 2026-12-25).
local function Flow(blocks, C)
	local all = { cells = {}, cols = C, rows = 1 }
	for _, b in ipairs(blocks) do
		for _, cell in ipairs(b.cells) do
			local k = #all.cells
			all.cells[k + 1] = { c = k % C, r = math.floor(k / C), it = cell.it }
		end
	end
	all.rows = math.max(1, math.ceil(#all.cells / C))
	return { all, cols = C }
end

local function BankBlocks(C)
	local s = DB().bankSaved
	if not (s and s.containers) then return end
	-- What the bank window shows first, in its order; then the bank's other
	-- parts that hold something (an empty part the window never shows is not
	-- the player's: left out).
	local first, rest = {}, {}
	for _, c in ipairs(s.containers) do
		if c.inWindow then
			first[#first + 1] = c
		elseif c.items and next(c.items) then
			rest[#rest + 1] = c
		end
	end
	for _, c in ipairs(rest) do first[#first + 1] = c end
	if #first == 0 then return end
	local blocks = {}
	for _, c in ipairs(first) do
		local b = GridBlock(c.items or {}, LayoutFor(c.bag, c.n), c.n)
		-- As read in the bank's window: row by row.
		table.sort(b.cells, function(x, y)
			if x.r ~= y.r then return x.r < y.r end
			return x.c < y.c
		end)
		blocks[#blocks + 1] = b
	end
	return Flow(blocks, C), s
end

-- Everything together: the bags as they are now, the kept bank and guild
-- bank; one cell per item (gear: per exact item), its count the sum.
local SOURCES = { "bag", "bank", "guild" }
local SOURCE_NAME = { bag = "Bag", bank = "Bank", guild = "Guild bank" }

local function Gear(id)
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not instant then return false end
	local ok, class = pcall(function() return select(6, instant(id)) end)
	return ok and (class == 2 or class == 4)
end

-- side: the sections side by side in columns of their own, top to bottom,
-- as the bag's "Cols"; else one under another.
local function AllBlocks(C, side, bagsOnly)
	local byKey, list = {}, {}
	local sums = { bag = 0, bank = 0, guild = 0 }
	local unknown = {} -- source -> true when a price there is not known yet
	local function Add(src, it, bag, slot)
		if not (it and it.id) then return end
		local key = Gear(it.id) and (it.link or it.id) or it.id
		local e = byKey[key]
		if not e then
			e = { id = it.id, n = 0, link = it.link, icon = it.icon, q = it.q, src = {}, bag = bag, slot = slot,
				locked = it.locked }
			byKey[key] = e
			list[#list + 1] = e
		end
		e.n = e.n + (it.n or 1)
		e.src[src] = (e.src[src] or 0) + (it.n or 1)
		local v, u = Value(it)
		sums[src] = sums[src] + v
		if u then unknown[src] = true end
	end
	local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + 1)
	for bag = 0, lastBag do
		for slot = 1, NumSlots(bag) do
			local t = Item(bag, slot)
			if t then
				Add("bag", { id = t.itemID, n = t.stackCount or 1, link = t.hyperlink, icon = t.iconFileID, q = t.quality,
					locked = t.isLocked }, bag, slot)
			end
		end
	end
	local s = not bagsOnly and DB().bankSaved
	for _, c in ipairs(s and s.containers or {}) do
		for _, it in pairs(c.items or {}) do Add("bank", it) end
	end
	local gb = not bagsOnly and SavedGuild()
	for _, tab in pairs(gb and gb.tabs or {}) do
		for _, it in pairs(tab.items or {}) do Add("guild", it) end
	end
	for _, e in ipairs(list) do
		local g = 5
		if ns.bagGroup then
			local ok, r = pcall(ns.bagGroup, { itemID = e.id, hyperlink = e.link, stackCount = e.n }, e.bag, e.slot)
			if ok and type(r) == "number" then g = r end
		end
		if g == 0 then g = 2 end -- the hearthstone: with Use
		e.g = g
		e.v = (Value(e) or 0) / math.max(1, e.n or 1)   -- for one, as in the bag (SortItems)
	end
	-- Items put first in their section by hand (BagValue Pinned).
	for _, e in ipairs(list) do
		local _, at = nil, nil
		if ns.bagPinned then _, at = ns.bagPinned(e.link) end
		e.pin = at or 1000
	end
	-- A bolt right before its cloth and so on, the dearest pair first (BagValue bagPair).
	local top = {}
	for _, e in ipairs(list) do
		e.pair, e.place = ns.bagPair(e.id)
		local k = e.g .. ":" .. e.pair
		if not top[k] or e.v > top[k] then top[k] = e.v end
	end
	for _, e in ipairs(list) do e.top = top[e.g .. ":" .. e.pair] end
	table.sort(list, function(a, b)
		if a.g ~= b.g then return a.g < b.g end
		if a.pin ~= b.pin then return a.pin < b.pin end
		if a.top ~= b.top then return a.top > b.top end
		if a.pair ~= b.pair then return a.pair < b.pair end
		if a.id ~= b.id then return a.place < b.place end
		if a.v ~= b.v then return a.v > b.v end
		return (a.link or "") < (b.link or "")
	end)
	local blocks = {}
	local i = 1
	while i <= #list do
		local g = list[i].g
		local look = ns.bagLook and ns.bagLook[g]
		local b = { items = {}, label = ns.bagLabels and ns.bagLabels[g] or "Other",
			color = look and look.color or { 0.6, 0.6, 0.6 } }
		while list[i] and list[i].g == g do
			b.items[#b.items + 1] = list[i]
			i = i + 1
		end
		blocks[#blocks + 1] = b
	end
	-- Side by side: the fewest rows at which every section fits in whole
	-- columns of its own.
	local R
	if side and #blocks > 0 and #blocks <= C then
		R = math.max(1, math.ceil(#list / C))
		while true do
			local need = 0
			for _, b in ipairs(blocks) do need = need + math.ceil(#b.items / R) end
			if need <= C or R >= #list then break end
			R = R + 1
		end
	end
	local col = 0
	for _, b in ipairs(blocks) do
		b.cells = {}
		local n = #b.items
		for k, it in ipairs(b.items) do
			if R then
				b.cells[k] = { c = math.floor((k - 1) / R), r = (k - 1) % R, it = it }
			else
				b.cells[k] = { c = (k - 1) % C, r = math.floor((k - 1) / C), it = it }
			end
		end
		if R then
			b.cols, b.rows, b.col0 = math.ceil(n / R), math.min(n, R), col
			col = col + b.cols
		else
			b.cols, b.rows = C, math.ceil(n / C)
			-- Empty cells to the end of its last row (user, 2026-12-28).
			for k = n, b.rows * C - 1 do
				b.cells[k + 1] = { c = k % C, r = b.rows - 1 }
			end
		end
	end
	blocks.side = R and true or nil
	blocks.cols = C
	return blocks, sums, unknown
end

-- ------------------------------------------------------------ the panel
local TABS = {
	{ key = "bag", icon = "Interface\\Icons\\INV_Misc_Bag_08", label = "Bag" },
	{ key = "bags", icon = "Interface\\Icons\\INV_Misc_Bag_10", label = "Bags in one" },
	{ key = "bank", icon = "Interface\\Icons\\INV_Box_02", label = "Bank" },
	{ key = "guild", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", label = "Guild bank" },
	{ key = "all", icon = "Interface\\Icons\\INV_Misc_Spyglass_03", label = "All in one" },
}
-- One under another outside the window's left edge, from under its round
-- portrait. As big as one slot and as far apart as the slots, the same beside
-- every window: neither stretched nor spread to its height (user, 2026-12-25).
local ICON, ICON_GAP, ICONS_TOP = 48, 6, 40
-- The least height of that window: down to the last one's bottom (user,
-- 2026-12-25: with one row the window was shorter than the icons).
ns.bagIconsHeight = function()
	local w, gap = ICON, ICON_GAP
	local c = ns.bagCell
	if c then w, gap = c.w, math.max(2, c.dx - c.w) end
	return ICONS_TOP + #TABS * (w + gap) - gap
end
local function SizeIcons()
	local c = ns.bagCell
	if not c or (ICON == c.w and holder.sized) then return end
	holder.sized = true
	ICON, ICON_GAP = c.w, math.max(2, c.dx - c.w)
	holder:SetSize(ICON, #TABS * (ICON + ICON_GAP) - ICON_GAP)
	for i, b in ipairs(tabButtons) do
		b:SetSize(ICON, ICON)
		b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * (ICON + ICON_GAP))
		-- The gap under it is its own too.
		if i < #TABS then b:SetHitRectInsets(0, 0, 0, -ICON_GAP) end
	end
end

-- A click on the tabs or the bank view brings the backpack, and them with it
-- (Restack), over the other windows, as a click on the backpack itself does.
local function RaiseBag()
	local cb = ContainerFrameCombinedBags
	if cb and not InCombatLockdown() then pcall(cb.Raise, cb) end
end

local function Edges(f, size, layer)
	local list = {}
	for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
		{ "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
		local e = f:CreateTexture(nil, layer or "OVERLAY")
		e:SetPoint(pts[1])
		e:SetPoint(pts[2])
		if pts[3] then e:SetHeight(size) else e:SetWidth(size) end
		list[i] = e
	end
	return list
end

local function Paint(edges, r, g, b, a)
	for _, e in ipairs(edges) do e:SetColorTexture(r, g, b, a or 1) end
end

-- An icon's frame, bright round the chosen one.
local function Frame(b, on)
	local c = on and ns.Look.GOLD or ns.Look.MID
	Paint(b.edges, c[1], c[2], c[3], 1)
end

local cells, subtabs, heads = {}, {}, {}

local function FitPrice(fs, value)
	local font = fs:GetFont()
	fs.baseSize = fs.baseSize or select(2, fs:GetFont()) or 10
	if font then fs:SetFont(font, math.floor(fs.baseSize + 0.5), "OUTLINE") end
	for drop = 0, 2 do
		fs:SetText(ns.bagShort and ns.bagShort(value, drop) or tostring(value))
		if (fs:GetStringWidth() or 0) <= CELL / BIG - 2 then return end
	end
end

-- One of the backpack's own buttons, to take the looks from.
local function BagButton()
	local cb = ContainerFrameCombinedBags
	for _, b in ipairs(cb and cb.Items or {}) do
		if b.IconBorder then return b end
	end
end

local function CopyTexture(t, from)
	if type(from) ~= "table" then return false end
	local atlas = from.GetAtlas and from:GetAtlas()
	if atlas then return (pcall(t.SetAtlas, t, atlas)) end
	local tex = from.GetTexture and from:GetTexture()
	if not tex then return false end
	t:SetTexture(tex)
	if from.GetTexCoord then t:SetTexCoord(from:GetTexCoord()) end
	return true
end

-- The bag's own empty slot in every window (user, 2026-12-28: one look, no
-- two kinds): the game's slot picture and, in the one combined bag, the
-- picture of the bag the slot is in over it, grey and faint. Here the bag of
-- the first empty slot, the same on every cell. Read once a Redraw.
local empty = {}
local function EmptyLook()
	local like = BagButton()
	local ok, art, atlas
	if like and GetItemButtonBackgroundTexture then ok, art, atlas = pcall(GetItemButtonBackgroundTexture, like) end
	if not (ok and art) then art, atlas = "bags-item-slot64", true end
	if atlas and not (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(art)) then
		art, atlas = nil, nil
	end
	empty.art, empty.atlas, empty.bag = art, atlas, nil
	if not (EMPTY_BAG_SLOT_EFFECT_COLOR and like and like.ShouldUseBagIconForEmptySlot) then return end
	local fine, uses = pcall(like.ShouldUseBagIconForEmptySlot, like)
	if not (fine and uses) then return end
	local bag = ns.bagFreeBag or 0
	if bag > 0 and Container.ContainerIDToInventoryID then
		local got, tex = pcall(function() return GetInventoryItemTexture("player", Container.ContainerIDToInventoryID(bag)) end)
		empty.bag = got and tex or nil
	end
	empty.bag = empty.bag or "Interface\\Icons\\ui-hud-actionbar-bag" -- the backpack's, as the game's
end

local function PaintEmpty(b)
	b.icon:SetTexCoord(0, 1, 0, 1)
	if empty.atlas then
		b.icon:SetAtlas(empty.art, false, nil, true)
	elseif empty.art then
		b.icon:SetTexture(empty.art)
	else
		b.icon:SetTexture("Interface\\Buttons\\UI-Slot-Background")
		b.icon:SetTexCoord(0, 0.640625, 0, 0.640625)
	end
	b.icon:SetDesaturated(false)
	b.icon:SetVertexColor(1, 1, 1)
	b.icon:Show()
	if empty.bag then
		b.bagIcon:SetTexture(empty.bag)
		b.bagIcon:SetVertexColor(EMPTY_BAG_SLOT_EFFECT_COLOR:GetRGBA())
		b.bagIcon:SetDesaturated(true)
	end
	b.bagIcon:SetShown(empty.bag ~= nil)
	b:SetAlpha(ns.bagFreeAlpha or 1)
end

-- The frame in the quality's colour: by the game's own function, as in the bag.
local function QualityFrame(b, it)
	b.IconBorder:Hide()
	if not (it and it.q) then return end
	if SetItemButtonQuality and pcall(SetItemButtonQuality, b, it.q, it.link, true) then return end
	local col = it.q >= 1 and (BAG_ITEM_QUALITY_COLORS and BAG_ITEM_QUALITY_COLORS[it.q]
		or ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.q])
	if col then
		b.IconBorder:SetVertexColor(col.r, col.g, col.b)
		b.IconBorder:Show()
	end
end

local function Cell(i)
	if cells[i] then return cells[i] end
	local b = CreateFrame("Button", nil, panel.content)
	-- The icon (or the empty slot), the slot's grey frame and the quality's as
	-- on the bag's own buttons (user, 2026-12-25: "the same texture"): the
	-- game's ItemButton, its corners rounded by the same mask.
	local like = BagButton()
	b.icon = b:CreateTexture(nil, "BORDER")
	b.icon:SetAllPoints()
	b.rim = b:CreateTexture(nil, "ARTWORK", nil, 0)
	b.rim:SetSize(64, 64)
	b.rim:SetPoint("CENTER", 0, -1)
	if not (like and CopyTexture(b.rim, like.NormalTexture)) then
		b.rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	end
	b.bagIcon = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.bagIcon:SetAllPoints()
	b.bagIcon:Hide()
	if like and like.Mask and b.CreateMaskTexture then
		local mask = b:CreateMaskTexture(nil, "BORDER")
		mask:SetTexture("Interface\\Common\\common-iconmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints()
		b.icon:AddMaskTexture(mask)
		b.rim:AddMaskTexture(mask)
	end
	b.IconBorder = b:CreateTexture(nil, "OVERLAY")
	b.IconBorder:SetAllPoints()
	if not (like and CopyTexture(b.IconBorder, like.IconBorder)) then
		b.IconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
	end
	b.IconBorder:Hide()
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -5, 2)
	-- Where it is, in All: B bank, G guild bank (nothing: the bags).
	b.where = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.where:SetPoint("TOPLEFT", 4, -4)
	b.strip = b:CreateTexture(nil, "BACKGROUND")
	b.strip:SetColorTexture(0, 0, 0, 0.85)
	b.strip:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, 0)
	b.strip:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.strip:SetHeight(Strip() - 1)
	b.price = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.price:SetPoint("CENTER", b.strip, "CENTER", 0, 0)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:EnableMouseWheel(false)
	b:SetScript("OnEnter", function(self)
		if not self.link then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		self.counted = nil   -- the counts are by its name (BagValue.lua)
		-- an item in the bags: its own tooltip (a vendor's price at a vendor)
		if not (self.bag and GameTooltip.SetBagItem and pcall(GameTooltip.SetBagItem, GameTooltip, self.bag, self.slot)) then
			pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
		end
		self.hover = true
		if self.src and not self.counted then
			local parts = {}
			for _, s in ipairs(SOURCES) do
				if self.src[s] then parts[#parts + 1] = SOURCE_NAME[s] .. ": " .. self.src[s] end
			end
			GameTooltip:AddLine(table.concat(parts, "   "), 1, 0.82, 0)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self)
		self.hover = nil
		GameTooltip:Hide()
		if ResetCursor then ResetCursor() end
	end)
	-- At a vendor the sell cursor, as over the bags: set again every frame
	-- while the mouse is on it, since the game puts its own back as it moves
	-- (user, 2026-12-27: no bag cursor to sell).
	local sellCursor = (C_Container and C_Container.ShowContainerSellCursor) or ShowContainerSellCursor
	b:SetScript("OnUpdate", function(self)
		if not (self.hover and self.bag) then return end
		if MerchantFrame and MerchantFrame:IsShown() and not (GetCursorInfo and GetCursorInfo()) then
			if sellCursor then
				pcall(sellCursor, self.bag, self.slot)
			elseif SetCursor then
				SetCursor("BUY_CURSOR")
			end
		end
	end)
	-- Shift-click links it in chat, Ctrl-click tries it on, as in the bags.
	-- An item in the bags (user, 2026-12-27: "the cells can't be clicked" in
	-- Bags in one) as in them: left click or drag picks it up or puts what
	-- the cursor holds there, right click uses it (equips, opens, sells to a
	-- vendor, puts in the bank). The same items in one cell: their first stack.
	local C = C_Container or {}
	b:SetScript("OnClick", function(self, button)
		if IsModifiedClick and IsModifiedClick() then
			if self.link and HandleModifiedItemClick then pcall(HandleModifiedItemClick, self.link) end
			return
		end
		if not self.bag then return end
		if button == "RightButton" then
			if C.UseContainerItem then C.UseContainerItem(self.bag, self.slot) end
		elseif C.PickupContainerItem then
			C.PickupContainerItem(self.bag, self.slot)
		end
	end)
	b:SetScript("OnDragStart", function(self)
		if self.bag and C.PickupContainerItem then C.PickupContainerItem(self.bag, self.slot) end
	end)
	b:SetScript("OnReceiveDrag", function(self)
		if self.bag and C.PickupContainerItem and GetCursorInfo and GetCursorInfo() then
			C.PickupContainerItem(self.bag, self.slot)
		end
	end)
	cells[i] = b
	return b
end

-- Scaled, so its count and price grow with it, as in the bag; x, y: in the
-- content's units.
local function PlaceCell(b, x, y)
	b:SetScale(BIG)
	b:SetSize(CELL / BIG, CELL / BIG)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", panel.content, "TOPLEFT", x / BIG, y / BIG)
end

local function FillCell(b, it)
	b.link, b.src = it and it.link, it and it.src
	-- where it lies in the bags, when it does (AllBlocks: the first stack)
	b.bag, b.slot = nil, nil
	if it and it.src and it.src.bag and it.bag and it.slot then b.bag, b.slot = it.bag, it.slot end
	if not it then
		PaintEmpty(b)
		b.count:Hide()
		b.where:Hide()
		b.strip:Hide()
		b.price:Hide()
		QualityFrame(b)
		return
	end
	local icon = it.icon
	if not icon and it.id then
		icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.id)) or (GetItemIcon and GetItemIcon(it.id))
	end
	b:SetAlpha(1)
	b.bagIcon:Hide()
	b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	b.icon:SetTexCoord(0, 1, 0, 1) -- the empty slot's atlas had its own
	-- locked (in a letter, a trade, on the cursor): grey, as in the bags
	b.icon:SetDesaturated(it.locked and true or false)
	if it.locked then b.icon:SetVertexColor(0.5, 0.5, 0.5) else b.icon:SetVertexColor(1, 1, 1) end
	b.icon:Show()
	if (it.n or 1) > 1 then
		b.count:SetText(it.n)
		b.count:Show()
	else
		b.count:Hide()
	end
	local tag = ""
	if it.src then
		if it.src.bank then tag = tag .. "|cff66aaffB|r" end
		if it.src.guild then tag = tag .. "|cff66ff66G|r" end
	end
	b.where:SetText(tag)
	b.where:SetShown(tag ~= "")
	QualityFrame(b, it)
	b.strip:SetShown(ns.bagPrices)
	local v, unknown, fromAH = Value(it)
	if not ns.bagPrices then
		b.price:Hide() -- on hover only, as in the bag
	elseif v > 0 then
		-- The auction's price light blue, the vendor's white (BagValue).
		if fromAH then b.price:SetTextColor(0.45, 0.8, 1) else b.price:SetTextColor(1, 1, 1) end
		FitPrice(b.price, v)
		b.price:Show()
	elseif not unknown and it.id then
		-- Nobody buys it: a dash (BagValue).
		b.price:SetTextColor(1, 1, 1)
		b.price:SetText(ns.bagNoSale or "-")
		b.price:Show()
	else
		b.price:Hide()
	end
end

-- A section's label strip and the light box round its rows (as in the bag).
local function Head(i)
	if heads[i] then return heads[i] end
	local h = CreateFrame("Frame", nil, panel.content)
	h.bg = h:CreateTexture(nil, "BACKGROUND")
	h.bg:SetAllPoints()
	h.fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h.fs:SetPoint("LEFT", 4, 0)
	h.fs:SetJustifyH("LEFT")
	h.fs:SetWordWrap(false)
	h.box = CreateFrame("Frame", nil, panel.content)
	h.box.bg = h.box:CreateTexture(nil, "BACKGROUND")
	h.box.bg:SetAllPoints()
	h.box.edges = Edges(h.box, 1, "BORDER")
	heads[i] = h
	return h
end

local function SubTab(i)
	if subtabs[i] then return subtabs[i] end
	local b = CreateFrame("Button", nil, panel)
	b:SetSize(28, 28)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(unpack(ns.Look.WELL))
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.text:SetPoint("CENTER")
	b.edges = Edges(b, 1)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnClick", function(self)
		sel.guild = self.index
		scroll.guild = 0
		Redraw()
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.name or "")
		if self.value then GameTooltip:AddLine(self.value, 1, 1, 1) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	subtabs[i] = b
	return b
end

local function Scale()
	local cb = ContainerFrameCombinedBags
	if not cb then return 1 end
	return (cb:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
end

local function ViewKey()
	return AllOn() and (BagsOnly() and "bags" or "all") or view
end

local function MakePanel()
	local cb = ContainerFrameCombinedBags
	-- Named so other addons can tell its slots are bag slots (Recipe
	-- Assistant: its tables without Alt in bags, user 2026-12-14).
	panel = CreateFrame("Frame", "BagAssistantBankView", UIParent)
	ns.bagGround(panel)
	panel:EnableMouse(true)
	panel:Hide()
	-- The view only as tall as its rows (user, 2026-12-07: the totals sat at
	-- the bottom of the backpack's height, off the screen); the rest of the
	-- unseen backpack still takes no click.
	panel.blocker = CreateFrame("Frame", nil, UIParent)
	panel.blocker:SetAllPoints(cb)
	panel.blocker:EnableMouse(true)
	panel.blocker:SetFrameLevel(1)
	panel.blocker:Hide()
	panel:SetScript("OnMouseDown", RaiseBag)
	panel.blocker:SetScript("OnMouseDown", RaiseBag)
	panel:SetScript("OnShow", function() panel.blocker:Show() end)
	panel:SetScript("OnHide", function() panel.blocker:Hide() end)
	ns.bagHead(panel)
	panel.when = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.when:SetPoint("LEFT", panel.title, "RIGHT", 8, 0)
	panel.when:SetTextColor(unpack(ns.Look.GREY))
	panel.close:SetScript("OnClick", function()
		if CloseAllBags then CloseAllBags() end
	end)
	-- Dragged by its title, in combat too (user, 2026-12-25): the backpack
	-- under it moves, by its own drag (BagValue MakeMovable: its place is kept),
	-- and the view and the icons with it.
	local grip = CreateFrame("Frame", nil, panel)
	panel.grip = grip
	grip:SetPoint("TOPLEFT", 4, -4)
	grip:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -34, -TOP + 2)
	grip:EnableMouse(true)
	grip:RegisterForDrag("LeftButton")
	grip:SetScript("OnMouseDown", RaiseBag)
	grip:SetScript("OnDragStart", function(self)
		local h = cb:GetScript("OnDragStart")
		if not h then return end
		self.moving = true
		h(cb)
	end)
	local function Drop(self)
		if not self.moving then return end
		self.moving = nil
		local h = cb:GetScript("OnDragStop")
		if h then h(cb) end
		-- As tall as the screen below its new top has room for.
		if panel:IsShown() then Redraw() end
	end
	grip:SetScript("OnDragStop", Drop)
	grip:SetScript("OnHide", Drop) -- closed while dragged
	panel.msg = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	panel.msg:SetPoint("CENTER")
	panel.total = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	panel.total:SetPoint("BOTTOMLEFT", PAD, 10)
	panel.total:SetJustifyH("LEFT")
	panel.gold = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	panel.gold:SetPoint("BOTTOMRIGHT", -PAD, 10)
	-- All: Bag, Bank, Guild bank, one text each, spread along the bottom line.
	panel.parts = {}
	-- The rows, scrolled with the mouse wheel when taller than the screen.
	panel.clip = CreateFrame("Frame", nil, panel)
	if panel.clip.SetClipsChildren then panel.clip:SetClipsChildren(true) end
	panel.clip:EnableMouseWheel(true)
	panel.content = CreateFrame("Frame", nil, panel.clip)
	panel.content:SetSize(1, 1)
	panel.bar = panel:CreateTexture(nil, "OVERLAY")
	panel.bar:SetColorTexture(unpack(ns.Look.BRONZE))
	panel.bar:SetWidth(3)
	panel.clip:SetScript("OnMouseWheel", function(_, delta)
		local key = ViewKey()
		local most = math.max(0, (panel.contentH or 0) - (panel.clipH or 0))
		scroll[key] = math.max(0, math.min(most, (scroll[key] or 0) - delta * RowH()))
		Redraw()
	end)
end

local function UpdateTabs()
	for _, b in ipairs(tabButtons) do
		local on = b.key == ViewKey()
		Frame(b, on)
		local has = true
		if b.key == "bank" then
			has = DB().bankSaved ~= nil
		elseif b.key == "guild" then
			has = SavedGuild() ~= nil
		end
		if b.icon.SetDesaturated then b.icon:SetDesaturated(not has) end
		b.icon:SetAlpha(on and 1 or has and 0.6 or 0.4)
	end
end

-- The tabs and the bank view in the bags' own strata (BagValue: LOW, or HIGH
-- with the bags over other windows), so what covers the bag covers them too
-- (user, 2026-12-30: one strata over the bags they were in the Dungeon
-- Journal's, DIALOG, and lay among its parts, over its text). The tabs are
-- outside the bag's edge; under the bank view the unseen backpack goes one
-- strata lower (BagValue BagStrata), so the tabs and All take their clicks
-- and its buttons none (user, 2026-12-12: levels within one strata failed).
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local function Above(s)
	for i, v in ipairs(STRATA) do
		if v == s then return STRATA[math.min(i + 1, #STRATA - 1)] end
	end
	return "MEDIUM"
end

local LEVEL = 100 -- over what else is in that strata: chat, unit frames
local stackedAt
local function Stack()
	local cb = ContainerFrameCombinedBags
	if not (holder and cb) then return end
	local strata = ns.bagStrata()
	-- A frame and all of it, each child a level over its parent (as made:
	-- nothing in them sets a level of its own): here a frame's new level
	-- does not always carry its children along.
	local function Tree(fr, level)
		if fr:GetFrameStrata() ~= strata then fr:SetFrameStrata(strata) end
		if fr:GetFrameLevel() ~= level then fr:SetFrameLevel(level) end
		for _, c in ipairs({ fr:GetChildren() }) do Tree(c, level + 1) end
	end
	-- The blocker under the view, the tabs over the blocker (they lie over
	-- the backpack's left edge when the view is narrower than it).
	if panel then
		Tree(panel.blocker, LEVEL)
		Tree(panel, LEVEL + 1)
	end
	Tree(holder, LEVEL + 2)
	stackedAt = strata .. ":" .. (panel and "p" or "")
end

-- The game's split stack window opens at the item, over the bag's left edge:
-- the tabs lay over it and hid its Okay (user, 2026-12-24). While it is
-- open, one strata over the tabs, unless it is there already; its own again
-- when it shuts, as vendors and others use it too.
local function SplitOverTabs(sf)
	local function Tree(fr, fn)
		fn(fr)
		for _, c in ipairs({ fr:GetChildren() }) do Tree(c, fn) end
	end
	sf:HookScript("OnShow", function()
		if ns.Off() or not (holder and holder:IsShown()) then return end
		local at = {}
		for i, v in ipairs(STRATA) do at[v] = i end
		local tabs = holder:GetFrameStrata()
		if (at[sf:GetFrameStrata()] or 0) > (at[tabs] or 0) then return end
		local want = Above(tabs)
		-- All read first: a child may follow its parent's new strata.
		Tree(sf, function(fr) fr.jdGameStrata = fr:GetFrameStrata() end)
		Tree(sf, function(fr) fr:SetFrameStrata(want) end)
	end)
	sf:HookScript("OnHide", function()
		Tree(sf, function(fr)
			if fr.jdGameStrata then
				fr:SetFrameStrata(fr.jdGameStrata)
				fr.jdGameStrata = nil
			end
		end)
	end)
end

-- A frame and its parents, strata:level each, for the debug line below.
local function Describe(fr)
	if not fr then return "nil" end
	local parts = {}
	local p, n = fr, 0
	while p and n < 4 do
		parts[#parts + 1] = (p.GetName and p:GetName() or tostring(p.GetObjectType and p:GetObjectType()))
			.. (p.GetFrameStrata and ("/" .. tostring(p:GetFrameStrata()) .. ":" .. tostring(p:GetFrameLevel())) or "")
		p = p.GetParent and p:GetParent()
		n = n + 1
	end
	return table.concat(parts, " < ")
end
-- A click over the tabs that did not reach them said in chat: which frame
-- took it (user, 2026-12-12: All took no click). Quiet while they work.
-- On the game's mouse-down event, not looked for every frame (user,
-- 2026-12-13).
local function WatchClick()
	if not (holder and holder:IsVisible()) then return end
	if MouseIsOver and MouseIsOver(holder) then
		local focus
		if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
		local p, ours = focus, false
		while p do
			if p == holder then ours = true break end
			p = p.GetParent and p:GetParent()
		end
		if not ours and DEFAULT_CHAT_FRAME then
			DEFAULT_CHAT_FRAME:AddMessage("|cffffd200BA debug:|r the click went to " .. Describe(focus)
				.. "; All is " .. Describe(tabButtons[#tabButtons]))
		end
	end
end

-- The bags' strata changed (sunk, or not yet), or the view made: stacked
-- again. On the backpack's own strata change (hooked in MakeTabs), not
-- looked for every frame (user, 2026-12-13).
local function Restack()
	if ns.Off() then return end -- turned off (Options)
	local cb = ContainerFrameCombinedBags
	if not (holder and cb) then return end
	if stackedAt ~= ns.bagStrata() .. ":" .. (panel and "p" or "") then Stack() end
end

local function Anchor()
	if ns.Off() then return end -- turned off (Options)
	local cb = ContainerFrameCombinedBags
	if not (holder and cb) then return end
	local s = Scale()
	holder:SetScale(s)
	holder:ClearAllPoints()
	-- The left edge of what is seen: the bank view may be narrower than the
	-- backpack. No room between it and the screen's edge: at the right side.
	local host = (panel and panel:IsShown()) and panel or cb
	SizeIcons()
	local edge = host:GetLeft()
	-- With still less room at the right, they stay at the left.
	local far, wide = cb:GetRight(), UIParent:GetWidth()
	holder.right = edge and edge < ICON + 2
		and not (far and wide and wide > 0 and wide / s - far < edge) or false
	if holder.right then
		holder:SetPoint("TOPLEFT", cb, "TOPRIGHT", 0, -ICONS_TOP)
	else
		holder:SetPoint("TOPRIGHT", host, "TOPLEFT", 0, -ICONS_TOP)
	end
	if panel then panel:SetScale(s) end
	Stack()
end

-- The backpack moved, or laid out again (BagValue).
ns.bagIcons = function() pcall(Anchor) end

-- Lays out the blocks in the content frame; returns its width and height.
local function Render(blocks, W)
	local dx, dy = CELL + GAP, RowH()
	if blocks.side then
		local total, deepest = 1, 0
		for _, b in ipairs(blocks) do
			total = math.max(total, b.col0 + b.cols)
			deepest = math.max(deepest, b.rows)
		end
		local gridW = total * dx - GAP
		W = math.max(W, gridW + 2 * PAD)
		local x0 = math.floor((W - gridW) / 2)
		local n = 0
		for h, b in ipairs(blocks) do
			local bx, w, c = x0 + b.col0 * dx, b.cols * dx - GAP, b.color
			local head = Head(h)
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", panel.content, "TOPLEFT", bx, 0)
			head:SetSize(w, HEAD)
			head.bg:SetColorTexture(ns.bagTone(c, 0.2))
			head.fs:SetTextColor(math.min(1, c[1] * 0.5 + 0.6), math.min(1, c[2] * 0.5 + 0.6), math.min(1, c[3] * 0.5 + 0.6))
			head.fs:SetWidth(w - 4)
			head.fs:SetText(b.label)
			head:Show()
			for _, cell in ipairs(b.cells) do
				n = n + 1
				local btn = Cell(n)
				PlaceCell(btn, bx + cell.c * dx, -(HEAD + 3 + cell.r * dy))
				FillCell(btn, cell.it)
				btn:Show()
			end
			local box = head.box
			box:ClearAllPoints()
			box:SetPoint("TOPLEFT", panel.content, "TOPLEFT", bx - 2, 1)
			box:SetSize(w + 4, HEAD + 3 + b.rows * dy - VGAP + 2)
			box.bg:Hide() -- frame only, as in the bags (user, 2026-12-08)
			Paint(box.edges, ns.bagTone(c))
			box:Show()
		end
		return W, HEAD + 3 + deepest * dy - VGAP + 2, x0
	end
	local cols = blocks.cols or 1
	for _, b in ipairs(blocks) do cols = math.max(cols, b.cols) end
	local gridW = cols * dx - GAP
	W = math.max(W, gridW + 2 * PAD)
	local x0 = math.floor((W - gridW) / 2)
	local y, n, h = 0, 0, 0
	for bi, b in ipairs(blocks) do
		local top = y
		if b.label then
			h = h + 1
			local head = Head(h)
			local c = b.color
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", panel.content, "TOPLEFT", x0, -y)
			head:SetSize(gridW, HEAD)
			head.fs:SetWidth(gridW - 8)
			head.bg:SetColorTexture(ns.bagTone(c, 0.2))
			head.fs:SetTextColor(math.min(1, c[1] * 0.5 + 0.6), math.min(1, c[2] * 0.5 + 0.6), math.min(1, c[3] * 0.5 + 0.6))
			head.fs:SetText(b.label)
			head:Show()
			y = y + HEAD + 3
		end
		for _, cell in ipairs(b.cells) do
			n = n + 1
			local btn = Cell(n)
			PlaceCell(btn, x0 + cell.c * dx, -(y + cell.r * dy))
			FillCell(btn, cell.it)
			btn:Show()
		end
		y = y + b.rows * dy
		if b.label then
			local box, c = heads[h].box, b.color
			box:ClearAllPoints()
			box:SetPoint("TOPLEFT", panel.content, "TOPLEFT", x0 - 2, -top + 1)
			box:SetSize(gridW + 4, y - top - VGAP + 3)
			box.bg:Hide() -- frame only, as in the bags (user, 2026-12-08)
			Paint(box.edges, ns.bagTone(c))
			box:Show()
		end
		-- No margin between sections (user, 2026-12-08): the next one's
		-- frame right under this one's.
		if bi < #blocks then y = y + (b.label and (3 - VGAP) or 8) end
	end
	-- The last section's frame reaches 2 below its rows: inside too.
	return W, math.max(y - VGAP + 3, 1), x0
end

Redraw = function()
	UpdateTabs()
	if not (panel and panel:IsShown()) then return end
	local cb = ContainerFrameCombinedBags
	local key = ViewKey()
	for _, b in ipairs(cells) do b:Hide() end
	for _, b in ipairs(subtabs) do b:Hide() end
	for _, h in ipairs(heads) do
		h:Hide()
		h.box:Hide()
	end
	panel.total:SetText("")
	panel.total:ClearAllPoints()
	panel.total:SetPoint("BOTTOMLEFT", PAD, 10)
	panel.gold:SetText("")
	for _, fs in ipairs(panel.parts) do fs:Hide() end
	panel.msg:Hide()
	panel.when:SetText("")
	Sizes()
	EmptyLook()
	-- The sums in the font of the bag's own money line (user, 2026-12-07).
	local font, size, flags
	if ns.bagMoneyFont then font, size, flags = ns.bagMoneyFont() end
	if font and size then
		panel.total:SetFont(font, size, flags)
		panel.gold:SetFont(font, size, flags)
		FOOT = math.max(22, math.ceil(size) + 12)
	end
	-- As wide as the backpack, and its rows as long.
	local W = cb.jdW or cb:GetWidth() or 400
	local C = ns.bagCell and ns.bagCell.cols or math.max(4, math.floor((W - 2 * PAD + GAP) / (CELL + GAP)))
	local blocks, why, title, sub = nil, nil, "", false
	local allParts -- All: "Bag 4g 42s", ... laid out below
	if key == "all" or key == "bags" then
		title = key == "bags" and "Bags: all in one" or "All: bag, bank, guild bank"
		local sums, unknown
		blocks, sums, unknown = AllBlocks(C, false, key == "bags")
		if #blocks == 0 then why = "Nothing here yet." end
		-- No Total here (user, 2026-12-08): each place's sum alone.
		allParts = {}
		for _, s in ipairs(SOURCES) do
			if sums[s] > 0 then
				allParts[#allParts + 1] = "|cffa89c87" .. SOURCE_NAME[s] .. "|r " .. Money(sums[s], unknown[s])
			end
		end
		-- Bags in one: your money on the right, as in the bag (user, 2026-12-28).
		if key == "bags" then
			panel.total:SetText(allParts[1] or "")
			panel.gold:SetText(Money(GetMoney()))
			allParts = nil
		end
	elseif key == "bank" then
		title = "Bank"
		local s
		blocks, s = BankBlocks(C)
		if blocks then
			panel.when:SetText(When(s.at))
		else
			why = "Visit your bank once: it is kept here."
		end
	elseif key == "guild" then
		local gname = select(2, GuildKey())
		local gb = SavedGuild()
		title = "Guild bank" .. (gname and (": " .. gname) or "")
		if not gname then
			why = "Not in a guild."
		elseif not gb then
			why = "Visit the guild bank once: it is kept here."
		else
			panel.when:SetText(When(gb.at))
			local tabs = {}
			for t = 1, (gb.numTabs or 8) do
				if gb.tabs[t] then tabs[#tabs + 1] = gb.tabs[t] end
			end
			local k = math.max(1, math.min(sel.guild or 1, #tabs))
			sel.guild = k
			local all, allUnknown, cur, curUnknown = 0, false, 0, false
			for i, tab in ipairs(tabs) do
				local v, u = 0, false
				for _, it in pairs(tab.items or {}) do
					local iv, iu = Value(it)
					v, u = v + iv, u or iu
				end
				all, allUnknown = all + v, allUnknown or u
				if i == k then cur, curUnknown = v, u end
				local b = SubTab(i)
				b.index, b.name, b.value = i, tab.name or ("Tab " .. i), Money(v, u)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (i - 1) * 32, -TOP)
				if tab.icon then
					b.icon:SetTexture(tab.icon)
					b.icon:Show()
					b.text:Hide()
				else
					b.icon:Hide()
					b.text:SetText(i)
					b.text:Show()
				end
				Frame(b, i == k)
				b:Show()
			end
			sub = true
			local tab = tabs[k]
			blocks = Flow({ GridBlock(tab.items or {}, GuildLayout(), 98) }, C)
			if tab.locked and not (tab.items and next(tab.items)) then why = "This tab is closed to you." end
			-- One tab: no Total (user, 2026-12-25).
			if #tabs > 1 then
				panel.total:SetText("This tab: " .. Money(cur, curUnknown) .. "    All: " .. Money(all, allUnknown))
			end
			if gb.money then panel.gold:SetText("Gold: " .. Money(gb.money)) end
		end
	end
	panel.title:SetFontObject("GameFontNormalLarge")
	ns.Look.Font(panel.title)
	panel.title:SetText(title)
	for _, t in ipairs(TABS) do
		if t.key == key then panel.icon:SetTexture(t.icon) end
	end
	local top = TOP + (sub and SUBTABS or 4)
	local contentW, contentH = W, 60
	if blocks and #blocks > 0 then
		contentW, contentH = Render(blocks, W)
	end
	if why then
		panel.msg:SetText(why)
		panel.msg:Show()
	end
	W = contentW
	-- A guild's long name and the date too wide for the head: a smaller name.
	if panel.title:GetStringWidth() + 8 + panel.when:GetStringWidth() > W - 44 - 34 then
		panel.title:SetFontObject("GameFontNormal")
		ns.Look.Font(panel.title)
	end
	panel.title:SetTextColor(unpack(ns.Look.GOLD))
	-- The bottom: a line under the rows, room above and below the text
	-- (user, 2026-12-08: it all stuck together).
	local lineH = math.max(panel.total:GetStringHeight() or 0, (size or 10) + 2)
	local BOTTOM, SPACE, MIN_GAP = 9, 5, 12
	panel.total:ClearAllPoints()
	panel.total:SetPoint("BOTTOMLEFT", PAD, BOTTOM)
	panel.gold:ClearAllPoints()
	panel.gold:SetPoint("BOTTOMRIGHT", -PAD, BOTTOM)
	local hasFoot = (panel.total:GetText() or "") ~= "" or (panel.gold:GetText() or "") ~= ""
	local extra = 0
	-- All: the places' sums along the bottom, the first at the left edge, the
	-- last at the right, the gaps between them equal (user, 2026-12-08).
	-- Too narrow for that: one under another.
	if allParts and #allParts > 0 then
		hasFoot = true
		local n, widths, sum = #allParts, {}, 0
		for i, text in ipairs(allParts) do
			local fs = panel.parts[i]
			if not fs then
				fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				panel.parts[i] = fs
			end
			if font and size then fs:SetFont(font, size, flags) end
			fs:SetText(text)
			fs:Show()
			widths[i] = fs:GetStringWidth()
			sum = sum + widths[i]
			lineH = math.max(lineH, fs:GetStringHeight() or 0)
		end
		local gap = n > 1 and (W - 2 * PAD - sum) / (n - 1) or 0
		local stacked = n > 1 and gap < MIN_GAP
		local x = PAD
		for i = 1, n do
			local fs = panel.parts[i]
			fs:ClearAllPoints()
			if stacked then
				fs:SetPoint("BOTTOMLEFT", PAD, BOTTOM + (n - i) * (lineH + 2))
			else
				fs:SetPoint("BOTTOMLEFT", x, BOTTOM)
				x = x + widths[i] + gap
			end
		end
		if stacked then extra = (n - 1) * (lineH + 2) end
	end
	-- The guild bank's total and gold too wide for one line: the total over it.
	if (panel.gold:GetText() or "") ~= "" and (panel.total:GetStringWidth() or 0) + (panel.gold:GetStringWidth() or 0)
		+ MIN_GAP > W - 2 * PAD then
		extra = lineH + 2
		panel.total:SetPoint("BOTTOMLEFT", PAD, BOTTOM + extra)
	end
	local foot = hasFoot and BOTTOM + extra + lineH + 2 * SPACE + 4 or BOTTOM
	if not panel.sep then
		panel.sep = panel:CreateTexture(nil, "ARTWORK")
		panel.sep:SetColorTexture(unpack(ns.Look.DIM))
		panel.sep:SetHeight(1)
	end
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PAD, foot - SPACE)
	panel.sep:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -PAD, foot - SPACE)
	panel.sep:SetShown(hasFoot)
	-- No taller than the screen below the backpack's top.
	local most = math.max(120, (cb:GetTop() or 800) - 20 - top - foot)
	local clipH = math.min(contentH, most)
	panel.contentH, panel.clipH = contentH, clipH
	local off = math.max(0, math.min(scroll[key] or 0, contentH - clipH))
	scroll[key] = off
	panel.clip:ClearAllPoints()
	panel.clip:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -top)
	panel.clip:SetSize(W, clipH)
	panel.content:ClearAllPoints()
	panel.content:SetPoint("TOPLEFT", panel.clip, "TOPLEFT", 0, off)
	panel.content:SetSize(W, contentH)
	if contentH > clipH then
		panel.bar:ClearAllPoints()
		panel.bar:SetHeight(math.max(10, clipH * clipH / contentH))
		panel.bar:SetPoint("TOPRIGHT", panel.clip, "TOPRIGHT", -5, -(off / contentH) * clipH)
		panel.bar:Show()
	else
		panel.bar:Hide()
	end
	panel:ClearAllPoints()
	panel:SetPoint("TOPRIGHT", cb, "TOPRIGHT", 0, 0)
	panel:SetSize(W, math.max(top + clipH + foot, ns.bagIconsHeight()))
	Anchor()
end

-- The reagent bag's own window lies off the screen while its buttons sit in
-- the backpack: unseen with it (user, 2026-12-07: they showed through).
-- The unseen backpack's item buttons take no mouse while the bank view or
-- All lies over it (user, 2026-12-12: a click on All picked up the item
-- under it, whatever the levels): unseen is not enough, alpha 0 still
-- clicks. Not in combat (they may not be touched then): the blocker alone.
local mouseOff = {}
local function BagButtons(fr)
	local out, seen = {}, {}
	local function Add(b)
		if type(b) == "table" and b.EnableMouse and not seen[b] then
			seen[b] = true
			out[#out + 1] = b
		end
	end
	if fr.EnumerateValidItems then
		local ok, iter, state, start = pcall(fr.EnumerateValidItems, fr)
		if ok and iter then
			for _, b in iter, state, start do Add(b) end
		end
	end
	if type(fr.Items) == "table" then
		for _, b in pairs(fr.Items) do Add(b) end
	end
	for _, c in ipairs({ fr:GetChildren() }) do
		if c.GetBagID or c.jdPrice then Add(c) end
	end
	return out
end

local function BagMouse(on)
	if InCombatLockdown() then return end
	if on then
		for b in pairs(mouseOff) do pcall(b.EnableMouse, b, true) end
		wipe(mouseOff)
		return
	end
	local frames = { ContainerFrameCombinedBags }
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, fr in pairs(frames) do
		if fr and fr:IsShown() then
			for _, b in ipairs(BagButtons(fr)) do
				if b:IsMouseEnabled() then
					mouseOff[b] = true
					pcall(b.EnableMouse, b, false)
				end
			end
		end
	end
end

local function BagAlpha(a)
	BagMouse(a > 0)
	local cb = ContainerFrameCombinedBags
	-- Just opened, not laid out yet: BagValue shows it when it is (user,
	-- 2026-12-30: all the items were seen for a frame, then the tab's).
	if cb and cb:IsShown() and not (a > 0 and ns.bagHidden(cb)) then cb:SetAlpha(a) end
	local reagent = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or 5
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f:IsShown() and f:GetID() == reagent then f:SetAlpha(a) end
	end
end

local function ShowView()
	if ns.Off() then return end -- turned off (Options)
	local cb = ContainerFrameCombinedBags
	if not (cb and cb:IsShown()) then return end
	if view == "bag" and not AllOn() then
		if panel then panel:Hide() end
		BagAlpha(1)
	else
		if not panel then MakePanel() end
		panel:Show()
		BagAlpha(0)
		Redraw()
	end
	-- The backpack under the view, or back in its own strata.
	if ns.bagSink then ns.bagSink() end
	Anchor()
	UpdateTabs()
end

ns.bagAway = function() return panel and panel:IsShown() and true or false end

local function MakeTabs()
	holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(ICON, #TABS * (ICON + ICON_GAP) - ICON_GAP)
	holder:Hide()
	-- The backpack raised or lowered among the other windows: tabs and bank
	-- view follow it, when its strata is set and when they show.
	holder:SetScript("OnShow", function() pcall(Restack) end)
	local cbf = ContainerFrameCombinedBags
	if cbf and hooksecurefunc then
		hooksecurefunc(cbf, "SetFrameStrata", function() if holder:IsShown() then pcall(Restack) end end)
	end
	pcall(holder.RegisterEvent, holder, "GLOBAL_MOUSE_DOWN")
	holder:SetScript("OnEvent", function(_, event, button)
		if event == "GLOBAL_MOUSE_DOWN" and button == "LeftButton" then pcall(WatchClick) end
	end)
	for i, def in ipairs(TABS) do
		local b = CreateFrame("Button", nil, holder)
		b.key = def.key
		b:SetSize(ICON, ICON)
		b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * (ICON + ICON_GAP))
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.bg:SetColorTexture(unpack(ns.Look.WELL))
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetPoint("TOPLEFT", 1, -1)
		b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		b.icon:SetTexture(def.icon)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.edges = Edges(b, 1)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnClick", function()
			RaiseBag()
			-- All stays on for the next opening, till another is picked.
			DB().bagAllInOne = def.key == "all" or (def.key == "bags" and "bags") or nil
			if def.key ~= "all" and def.key ~= "bags" then view = def.key end
			local ok, err = pcall(ShowView)
			if not ok then Report("BankView tab", err) end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, holder.right and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
			GameTooltip:SetText(def.label)
			if def.key == "bank" then
				local s = DB().bankSaved
				GameTooltip:AddLine(s and When(s.at) or "Visit your bank once.", 0.7, 0.7, 0.7)
			elseif def.key == "guild" then
				local gb = SavedGuild()
				GameTooltip:AddLine(not GuildKey() and "Not in a guild." or gb and When(gb.at) or "Visit the guild bank once.",
					0.7, 0.7, 0.7)
			elseif def.key == "all" then
				GameTooltip:AddLine("Bag, bank and guild bank together, in sections, priciest first.", 1, 1, 1, true)
			elseif def.key == "bags" then
				GameTooltip:AddLine("Everything in your bags, no tabs.", 1, 1, 1, true)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tabButtons[#tabButtons + 1] = b
	end
end

local function Wire()
	local cb = ContainerFrameCombinedBags
	if not cb then return end
	MakeTabs()
	if StackSplitFrame then SplitOverTabs(StackSplitFrame) end
	cb:HookScript("OnShow", function()
		if ns.Off() then return end -- turned off (Options)
		holder:Show()
		local ok, err = pcall(ShowView)
		if not ok then Report("BankView show", err) end
		-- After the game and BagValue set the backpack's scale.
		C_Timer.After(0, function() pcall(Anchor) end)
	end)
	cb:HookScript("OnHide", function()
		view = "bag"
		if panel then panel:Hide() end
		holder:Hide()
		cb:SetAlpha(1)
		BagMouse(true)
	end)
	hooksecurefunc(cb, "SetScale", function() pcall(Anchor) end)
	cb:HookScript("OnSizeChanged", function()
		if not ns.Off() then pcall(Redraw) pcall(Anchor) end
	end)
	if cb:IsShown() and not ns.Off() then
		holder:Show()
		pcall(ShowView)
	end
end

-- Turned off (Options): tabs and bank view gone, the backpack seen again.
-- Turned on: they come back as the bags open again (BagValue reopens them).
ns.OnToggle(function(off)
	if not off then return end
	view = "bag"
	if panel then panel:Hide() end
	if holder then holder:Hide() end
	BagAlpha(1)
end)

-- ------------------------------------------------------------ events
local redrawPending
local function SoonRedraw()
	if ns.Off() then return end -- turned off (Options)
	if redrawPending or not (panel and panel:IsShown()) then return end
	redrawPending = true
	C_Timer.After(0.3, function()
		redrawPending = false
		local ok, err = pcall(Redraw)
		if not ok then Report("BankView redraw", err) end
	end)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
	"PLAYERBANKBAGSLOTS_CHANGED", "BAG_UPDATE_DELAYED", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED",
	"GUILDBANKBAGSLOTS_CHANGED", "GUILDBANK_UPDATE_MONEY", "PLAYER_MONEY", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "GET_ITEM_INFO_RECEIVED", "BANK_TABS_CHANGED", "ITEM_LOCK_CHANGED" }) do
	pcall(f.RegisterEvent, f, e)
end

local PI = Enum and Enum.PlayerInteractionType
f:SetScript("OnEvent", function(_, event, arg)
	-- Turned off (Options): nothing kept, nothing shown; the hooks still go
	-- in at login, for turning on again.
	if ns.Off() and event ~= "PLAYER_LOGIN" then return end
	local ok, err = pcall(function()
		if event == "PLAYER_LOGIN" then
			Wire()
			if BankPanel and BankPanel.SelectTab then
				hooksecurefunc(BankPanel, "SelectTab", function()
					if not ns.Off() then SoonSaveBank(0.3) end
				end)
			end
		elseif event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and PI and arg == PI.Banker) then
			bankOpen = true
			SoonSaveBank(0.5)
		elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and PI and arg == PI.Banker) then
			bankOpen = false
		elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED"
			or event == "BAG_UPDATE_DELAYED" or event == "BANK_TABS_CHANGED" then
			if bankOpen then SoonSaveBank(0.3) end
			-- All shows the bags as they are now.
			if event == "BAG_UPDATE_DELAYED" and AllOn() then SoonRedraw() end
		elseif event == "GUILDBANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and PI and arg == PI.GuildBanker) then
			if not guildOpen then OnGuildOpen() end
		elseif event == "GUILDBANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and PI and arg == PI.GuildBanker) then
			guildOpen = false
			queue = {}
			waiting = nil
			if waitTimer then waitTimer:Cancel() waitTimer = nil end
		elseif event == "GUILDBANKBAGSLOTS_CHANGED" then
			OnGuildSlots()
		elseif event == "GUILDBANK_UPDATE_MONEY" then
			local gb = guildOpen and GuildBank()
			if gb then
				SaveGuildMoney(gb)
				SoonRedraw()
			end
		elseif event == "PLAYER_MONEY" then
			if AllOn() and BagsOnly() then SoonRedraw() end
		elseif event == "GET_ITEM_INFO_RECEIVED" then
			-- Prices of items the client had not loaded yet.
			SoonRedraw()
		elseif event == "ITEM_LOCK_CHANGED" then
			-- An item put in a letter or a trade, or on the cursor: dimmed
			-- in All, as in the bags.
			if AllOn() then SoonRedraw() end
		end
	end)
	if not ok then Report("BankView", err) end
end)
