-- =====================================================================
--  FLAG - Minimap.lua
--  A round button on the minimap edge:
--    Left-click   open / close the window
--    Right-click  open Settings
--    Drag         move it around the minimap (position is saved)
--    Hover        quick summary
--  Hide or show it with /fgr minimap
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local floor, format = math.floor, string.format
local atan2 = math.atan2 or math.atan   -- Lua 5.1 has atan2, newer Lua uses atan(y, x)

local btn = CreateFrame("Button", "ForeverGoldRouterMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

-- the usual round minimap-button look
local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(20, 20)
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
bg:SetPoint("TOPLEFT", 7, -5)
local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
icon:SetPoint("TOPLEFT", 7, -6)
local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetPoint("TOPLEFT")

-- Place the button on the minimap edge at the saved angle (degrees)
local function Place()
    local angle = math.rad(ns.db.minimap.angle or 200)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Dragging: follow the mouse around the minimap
local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not (mx and cx) then return end
    ns.db.minimap.angle = math.deg(atan2(cy / scale - my, cx / scale - mx))
    Place()
end
btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

btn:SetScript("OnClick", function(_, button)
    GameTooltip:Hide()
    if button == "RightButton" then ns.Fire("SHOW_TAB", 9)   -- Settings
    else ns.Fire("TOGGLE_UI") end
end)

btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cffffc840FLAG|r")
    local t = ns.totals or {}
    -- before the first bag scan these are unknown, not 0
    GameTooltip:AddDoubleLine("Items to post", t.postCount and tostring(t.postCount) or "-", 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Vendor payout", t.vendorTotal and ns.Money(t.vendorTotal, true) or "-", 0.8, 0.8, 0.8, 1, 1, 1)
    if ns.SessionSummary then
        local s = ns.SessionSummary()
        GameTooltip:AddDoubleLine("Gold per hour", s.perHour and ns.Money(s.perHour, true) or format("after %d min", ns.GPH_MIN_MINUTES or 10), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
    end
    if ns.XPInfo then
        local x = ns.XPInfo()
        if not x.maxLevel then
            GameTooltip:AddDoubleLine("XP per hour", (x.perHour or 0) > 0 and tostring(floor(x.perHour)) or "-", 0.8, 0.8, 0.8, 0.42, 0.66, 0.91)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open / close", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Right-click: settings", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.ToggleMinimapButton()
    ns.db.minimap.hide = not ns.db.minimap.hide
    btn:SetShown(not ns.db.minimap.hide)
    ns.Print(ns.db.minimap.hide and "Minimap button hidden (/fgr minimap to show it again)." or "Minimap button shown.")
end

ns.On("READY", function()
    ns.db.minimap = ns.db.minimap or { angle = 200, hide = false }
    Place()
    btn:SetShown(not ns.db.minimap.hide)
end)
