-- Mail: quick attachments on the Send Mail tab.
--  * Ctrl + left-click an item in your bags while the mailbox is open: it goes
--    into the first free attachment slot (the Inbox tab switches to Send Mail).
--  * "Max" button on the letter: every stack of the items already attached
--    goes in too, until the slots run out. Bound and locked items are skipped.
-- Only PickupContainerItem + ClickSendMailItemButton: nothing protected.
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)
local Container = C_Container or {}

local function Info(bag, slot)
	if Container.GetContainerItemInfo then
		local t = Container.GetContainerItemInfo(bag, slot)
		if t then return t.itemID, t.isLocked, t.isBound, t.hyperlink end
	end
end

local function Pickup(bag, slot)
	if Container.PickupContainerItem then
		Container.PickupContainerItem(bag, slot)
	elseif PickupContainerItem then
		PickupContainerItem(bag, slot)
	end
end

local function LastBag()
	return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function NumSlots(bag)
	return (Container.GetContainerNumSlots and Container.GetContainerNumSlots(bag)) or 0
end

local function MaxAttach()
	return ATTACHMENTS_MAX_SEND or 12
end

local function FreeAttach()
	for i = 1, MaxAttach() do
		if not GetSendMailItem(i) then return i end
	end
end

local function AttachedID(i)
	local link = GetSendMailItemLink and GetSendMailItemLink(i)
	local id = link and tonumber(link:match("item:(%d+)"))
	if id then return id end
	local _, itemID = GetSendMailItem(i)
	return type(itemID) == "number" and itemID or nil
end

local function Say(text, r, g, b)
	if UIErrorsFrame then UIErrorsFrame:AddMessage(text, r or 1, g or 0.82, b or 0) end
end

local function SendTabOpen()
	return SendMailFrame and SendMailFrame:IsShown()
end

-- Puts one bag slot into a free attachment slot. True when it went in.
local function Attach(bag, slot)
	if CursorHasItem() then return false end
	local free = FreeAttach()
	if not free then return false end
	local id, locked, bound = Info(bag, slot)
	if not id or locked or bound then return false end
	Pickup(bag, slot)
	if not CursorHasItem() then return false end
	ClickSendMailItemButton(free)
	if CursorHasItem() then
		ClearCursor()
		return false
	end
	return true
end

-- ------------------------------------------------------------ Max button
local running

local function NextMatch(wanted)
	for bag = 0, LastBag() do
		for slot = 1, NumSlots(bag) do
			local id, locked, bound = Info(bag, slot)
			if id and wanted[id] and not locked and not bound then return bag, slot end
		end
	end
end

local function FillMax()
	if running or not SendTabOpen() then return end
	local wanted, any = {}, false
	for i = 1, MaxAttach() do
		local id = AttachedID(i)
		if id then wanted[id], any = true, true end
	end
	if not any then
		Say("Attach an item first")
		return
	end
	running = true
	local added = 0
	-- One stack per tick: the attachment and the bag lock settle in between.
	local function Step()
		if not SendTabOpen() then running = nil return end
		local bag, slot = NextMatch(wanted)
		if bag and FreeAttach() and Attach(bag, slot) then
			added = added + 1
			C_Timer.After(0.05, Step)
			return
		end
		running = nil
		if added == 0 then
			Say(FreeAttach() and "Nothing more" or "No free slots")
		else
			Say("+" .. added .. (FreeAttach() and "" or ", slots full"), 0.3, 1, 0.3)
		end
	end
	Step()
end

local maxButton
local function MakeMaxButton()
	if maxButton or not SendMailFrame then return end
	-- Right above the "Send Money" radio, under the last attachments, with a
	-- gap so it does not cover the item slots (user: not on the letter, not
	-- over the money boxes).
	local b = CreateFrame("Button", nil, SendMailFrame, "UIPanelButtonTemplate")
	b:SetSize(52, 18)
	b:SetText("Max")
	local radio = SendMailSendMoneyButton
	if radio then
		b:SetPoint("BOTTOMLEFT", radio, "TOPLEFT", 0, 3)
		-- Too little room between the slots and the radio: a lower button, 4 px clear of the slots.
		SendMailFrame:HookScript("OnShow", function()
			C_Timer.After(0, function()
				local slotsBottom
				for i = 1, MaxAttach() do
					local att = _G["SendMailAttachment" .. i]
					local bottom = att and att:IsShown() and att:GetBottom()
					if bottom and (not slotsBottom or bottom < slotsBottom) then slotsBottom = bottom end
				end
				local radioTop = radio:GetTop()
				if not (slotsBottom and radioTop) then return end
				local room = slotsBottom - radioTop - 3 - 4
				b:SetHeight(math.max(14, math.min(18, room)))
			end)
		end)
	elseif SendMailAttachment1 then
		b:SetPoint("TOPLEFT", SendMailAttachment1, "BOTTOMLEFT", 0, -4)
	else
		b:SetPoint("BOTTOMRIGHT", SendMailFrame, "BOTTOMRIGHT", -90, 40)
	end
	b:SetFrameLevel(SendMailFrame:GetFrameLevel() + 5)
	b:SetScript("OnClick", FillMax)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("All of these")
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	maxButton = b
	b:SetShown(not ns.Off())
end

-- ------------------------------------------------------------ Ctrl + click in bags
local hooked = setmetatable({}, { __mode = "k" })
local dressUpWasShown

local function BagOf(btn)
	if btn.GetBagID then
		local ok, bag = pcall(btn.GetBagID, btn)
		if ok and bag then return bag end
	end
	local p = btn:GetParent()
	return p and p:GetID()
end

local function MailOpen()
	return MailFrame and MailFrame:IsShown()
end

local function PreClick(btn, button)
	dressUpWasShown = DressUpFrame and DressUpFrame:IsShown()
end

local function PostClick(btn, button)
	if ns.Off() then return end -- turned off (Options)
	if button ~= "LeftButton" or not IsControlKeyDown() or not MailOpen() then return end
	-- The game's own Ctrl-click opens the dressing room for gear: undo that here.
	if DressUpFrame and DressUpFrame:IsShown() and not dressUpWasShown then
		HideUIPanel(DressUpFrame)
	end
	if not SendTabOpen() and MailFrameTab_OnClick then
		pcall(MailFrameTab_OnClick, nil, 2)
	end
	if not SendTabOpen() then return end
	local bag, slot = BagOf(btn), btn:GetID()
	if not (bag and slot) then return end
	if not FreeAttach() then
		Say("No free slots")
	elseif not Attach(bag, slot) then
		local id, _, bound = Info(bag, slot)
		if id and bound then Say("Bound item", 1, 0.3, 0.3) end
	end
end

local function HookButton(btn)
	if not btn or hooked[btn] or not btn.HookScript then return end
	hooked[btn] = true
	btn:HookScript("PreClick", PreClick)
	btn:HookScript("OnClick", PostClick)
end

local function HookFrame(frame)
	if not frame then return end
	if frame.EnumerateValidItems then
		local ok, iter, state, start = pcall(frame.EnumerateValidItems, frame)
		if ok and iter then
			for _, btn in iter, state, start do HookButton(btn) end
		end
	end
	if type(frame.Items) == "table" then
		for _, btn in pairs(frame.Items) do
			if type(btn) == "table" then HookButton(btn) end
		end
	end
	local name = frame:GetName()
	if name then
		for i = 1, 40 do HookButton(_G[name .. "Item" .. i]) end
	end
end

local function HookBags()
	HookFrame(ContainerFrameCombinedBags)
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do HookFrame(_G["ContainerFrame" .. i]) end
end

local function WatchBagFrames()
	local function OnShow()
		HookBags()
		C_Timer.After(0, HookBags)
	end
	if ContainerFrameCombinedBags then ContainerFrameCombinedBags:HookScript("OnShow", OnShow) end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f then f:HookScript("OnShow", OnShow) end
	end
end

-- Turned off (Options): no Max button; Ctrl + click is the game's again.
ns.OnToggle(function(off)
	if maxButton then maxButton:SetShown(not off) end
end)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MAIL_SHOW")
f:SetScript("OnEvent", function(_, event)
	local ok, err = pcall(function()
		if event == "PLAYER_LOGIN" then
			MakeMaxButton()
			WatchBagFrames()
		else
			MakeMaxButton()
			HookBags()
			C_Timer.After(0.2, HookBags)
		end
	end)
	if not ok and BagAssistant_ReportError then BagAssistant_ReportError("Mail", err) end
end)
