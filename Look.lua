-- The look of the bags and the bank view (user, 2026-12-28): as all of John
-- Dezzer's windows (ns.Look in Options.lua): bronze and gold lines on a deep
-- blue ground, a head with a round icon and a gold name. The bags' windows are the
-- game's own: its metal frame and boxes are only unseen under ours, and back
-- when the addon is turned off in the options (bagDress with on false).
local _, ns = ...
if ns.off then return end -- the old addon is on (Guard.lua)

ns.HEAD_H = 38 -- the head's height
local ICON_X, MID, TEXT_X = 22, 19, 44 -- the icon's middle, the name's left

-- A section's colour, quiet enough for a line or, k less, a strip's ground.
function ns.bagTone(c, k)
	k = k or 0.45
	local g = ns.Look.GROUND
	return g[1] + c[1] * k, g[2] + c[2] * k, g[3] + c[3] * k
end

-- The ground and the double frame, all on f itself: a frame of their own did
-- not always follow f's level. Gives its textures. As little
-- see-through as all our windows (user, 2026-12-28: as Damage's, everywhere).
function ns.bagGround(f)
	local made = {}
	local on = { CreateTexture = function(_, ...)
		local t = f:CreateTexture(...)
		made[#made + 1] = t
		return t
	end }
	local bg = on:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints(f)
	ns.Look.Paint(bg, ns.Look.GROUND, ns.Look.GLASS)
	ns.Look.Edge(on, 3, ns.Look.RIM)
	ns.Look.Edge(on, 0, ns.Look.BRONZE)
	return made
end

-- The bank view's head, where the bags' own is.
function ns.bagHead(f)
	f.icon = ns.Look.Icon(f, nil)
	f.icon:SetPoint("CENTER", f, "TOPLEFT", ICON_X, -MID)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.title:SetPoint("LEFT", f, "TOPLEFT", TEXT_X, -MID)
	f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	f.close:SetSize(24, 24)
	f.close:SetPoint("CENTER", f, "TOPRIGHT", -MID, -MID)
	ns.Look.Close(f.close)
end

-- The game's places and sizes, put back when turned off.
local was = {}
local function Keep(r)
	if was[r] then return end
	local t = { w = r:GetWidth(), h = r:GetHeight() }
	for i = 1, r:GetNumPoints() do t[i] = { r:GetPoint(i) } end
	was[r] = t
end
local function Back(r)
	local t = r and was[r]
	if not t then return end
	was[r] = nil
	r:ClearAllPoints()
	for _, p in ipairs(t) do r:SetPoint(unpack(p)) end
	return t
end

local function Clear(r, on)
	if r then r:SetAlpha(on and 0 or 1) end
end

-- The search: a dark box with a thin frame in place of the game's.
local function Search(on)
	local sb = BagItemSearchBox
	if not sb then return end
	for _, key in ipairs({ "Left", "Middle", "Right" }) do Clear(sb[key], on) end
	if on and not sb.jdBox then
		-- From 5 left of it, as the game's. The frame's colour, the dark over it.
		sb.jdBox = {}
		for i, c in ipairs({ ns.Look.MID, ns.Look.WELL }) do
			local t = sb:CreateTexture(nil, "BACKGROUND", nil, i - 9)
			t:SetPoint("TOPLEFT", i - 6, 1 - i)
			t:SetPoint("BOTTOMRIGHT", 1 - i, i - 1)
			t:SetColorTexture(c[1], c[2], c[3], 1)
			sb.jdBox[i] = t
		end
	end
	for _, t in ipairs(sb.jdBox or {}) do t:SetShown(on) end
end

local function Dress(f)
	local Look = ns.Look
	local d = f.jdDress
	if not d then
		d = { parts = ns.bagGround(f) }
		if f.MoneyFrame then
			local line = f:CreateTexture(nil, "ARTWORK")
			line:SetHeight(1)
			line:SetPoint("BOTTOMLEFT", f.MoneyFrame, "TOPLEFT", 0, 2)
			line:SetPoint("BOTTOMRIGHT", f.MoneyFrame, "TOPRIGHT", 0, 2)
			line:SetColorTexture(unpack(Look.DIM))
			d.parts[#d.parts + 1] = line
		end
		f.jdDress = d
	end
	local pc = f.PortraitContainer
	local pic = pc and pc.portrait
	if pic then
		-- The game's mask is 4 smaller than the picture, 2 from its left and
		-- right and at its top.
		Keep(pic)
		pic:SetSize(26, 26)
		pic:ClearAllPoints()
		pic:SetPoint("TOPLEFT", f, "TOPLEFT", ICON_X - 13, 11 - MID)
		if not d.ring then
			d.ring = pc:CreateTexture(nil, "OVERLAY", nil, 7)
			d.ring:SetSize(52, 52)
			d.ring:SetPoint("TOPLEFT", f, "TOPLEFT", ICON_X - 16, 16 - MID)
			d.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
			d.parts[#d.parts + 1] = d.ring
		end
	end
	if f.PortraitButton then
		Keep(f.PortraitButton)
		f.PortraitButton:SetSize(40, 32)
	end
	if f.CloseButton then
		Keep(f.CloseButton)
		f.CloseButton:SetSize(24, 24)
		f.CloseButton:ClearAllPoints()
		f.CloseButton:SetPoint("CENTER", f, "TOPRIGHT", -MID, -MID)
		if d.Close then d.Close(true) else d.Close = Look.Close(f.CloseButton) end
	end
	local text = f.TitleContainer and f.TitleContainer.TitleText
	if text then
		Keep(text)
		d.font, d.justify, d.color = text:GetFontObject(), text:GetJustifyH(), { text:GetTextColor() }
		d.face = { text:GetFont() }
		-- A single bag is too narrow for the big name.
		if f == ContainerFrameCombinedBags then text:SetFontObject("GameFontNormalLarge") end
		Look.Font(text)
		text:SetTextColor(unpack(Look.GOLD))
		text:SetJustifyH("LEFT")
		text:ClearAllPoints()
		text:SetPoint("LEFT", f, "TOPLEFT", TEXT_X, -MID)
		text:SetPoint("RIGHT", f, "TOPRIGHT", -34, -MID)
	end
	for _, t in ipairs(d.parts) do t:Show() end
end

local function Undress(f)
	local d = f.jdDress
	for _, t in ipairs(d.parts) do t:Hide() end
	if d.Close then d.Close(false) end
	for _, r in ipairs({ f.PortraitContainer and f.PortraitContainer.portrait or false, f.PortraitButton or false,
		f.CloseButton or false }) do
		local t = Back(r)
		if t then r:SetSize(t.w, t.h) end
	end
	local text = f.TitleContainer and f.TitleContainer.TitleText
	if Back(text) then
		if d.font then text:SetFontObject(d.font) end
		-- the letters too, should the same font object change nothing
		if d.face[1] and text:GetFont() ~= d.face[1] then text:SetFont(unpack(d.face)) end
		text:SetTextColor(unpack(d.color))
		text:SetJustifyH(d.justify)
	end
end

-- A bag's window f in our look, or (on false) in the game's again.
function ns.bagDress(f, on)
	on = on and true or false
	local dressed = f.jdDressed or false
	if not on and not dressed then return end
	Clear(f.Bg, on)
	Clear(f.NineSlice, on)
	Clear(f.MoneyFrame and f.MoneyFrame.Border, on)
	Clear(BackpackTokenFrame and BackpackTokenFrame.Border, on)
	Search(on)
	if on == dressed then return end
	f.jdDressed = on
	if on then Dress(f) else Undress(f) end
end
