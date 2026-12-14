-- =====================================================================
--  FLAG Dungeons & Attunements - Minimap.lua
--  A round button on the minimap edge with the FLAG Dungeons key:
--    Left-click   open / close the window
--    Drag         move it around the minimap (position is saved)
--    Hover        the dungeon you're in, or the ones that fit your level
--  Hide or show it with /fd minimap
-- =====================================================================
local ADDON, ns = ...
local atan2 = math.atan2 or math.atan   -- Lua 5.1 has atan2, newer Lua uses atan(y, x)

local ICON = "Interface\\AddOns\\FLAGDungeons\\Media\\icon"

local btn = CreateFrame("Button", "FLAGDungeonsMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
btn:Hide()   -- shown once your settings are loaded

-- the usual round minimap-button look
local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(20, 20)
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
bg:SetPoint("TOPLEFT", 7, -5)
local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetTexture(ICON)
icon:SetPoint("TOPLEFT", 7, -6)
if icon.SetMask then pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end   -- round
local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetPoint("TOPLEFT")

local function Settings()
    ns.db.minimap = ns.db.minimap or { angle = 240, hide = false }
    return ns.db.minimap
end

-- Place the button on the minimap edge at the saved angle (degrees)
local function Place()
    local angle = math.rad(Settings().angle or 240)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- Dragging: follow the mouse around the minimap
local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not (mx and cx and scale) then return end
    Settings().angle = math.deg(atan2(cy / scale - my, cx / scale - mx))
    Place()
end
btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

btn:SetScript("OnClick", function()
    GameTooltip:Hide()
    if ns.Toggle then ns.Toggle() end
end)

btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("|cffffc840FLAG|r |cff4cd964Dungeons & Attunements|r")
    local here = ns.CurrentDungeons and ns.CurrentDungeons()
    if here and here[1] then
        GameTooltip:AddLine("You're in " .. ns.PickHere(here).name, 1, 1, 1)
    else
        local list = ns.DungeonsForLevel and ns.DungeonsForLevel() or {}
        if #list > 0 then
            GameTooltip:AddLine("Dungeons for your level:", 0.8, 0.8, 0.8)
            for i = 1, math.min(5, #list) do
                local d = list[i]
                GameTooltip:AddDoubleLine("  " .. d.name, d.levels or (d.min .. "-" .. d.max), 1, 1, 1, 0.6, 0.6, 0.6)
            end
            if #list > 5 then GameTooltip:AddLine(string.format("  and %d more", #list - 5), 0.6, 0.6, 0.6) end
        else
            GameTooltip:AddLine("No dungeon fits your level yet (the first open at 13).", 0.8, 0.8, 0.8, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open / close", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Drag: move around the minimap", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("/fd minimap: hide this button", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.ToggleMinimapButton()
    local s = Settings()
    s.hide = not s.hide
    btn:SetShown(not s.hide)
    ns.Print(s.hide and "Minimap button hidden (/fd minimap to show it again)." or "Minimap button shown.")
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    if not ns.db then return end
    Place()
    btn:SetShown(not Settings().hide)
end)
