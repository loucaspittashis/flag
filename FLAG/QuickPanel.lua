-- =====================================================================
--  FLAG - QuickPanel.lua
--  A small FLAG panel next to the auction house or a vendor, instead of
--  the whole FLAG window:
--    auction house - how many items are ready and what they're worth, the
--                    next item with its price, Post next / Skip, and the
--                    live price check's progress
--    vendor        - junk and vendor items with their total and Sell all,
--                    plus what's worth disenchanting
--  It only shows when there IS something: buying from a vendor with
--  nothing to sell, FLAG stays out of the way. "Open full list" opens the
--  big window. Settings > Selling: Small panel / Full window / Nothing.
--  The panel sits next to the game's window but is never attached to it
--  (FLAG never touches the game's own windows).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local UI = ns.UI
local format, floor = string.format, math.floor
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FS = C.fontSize or {}
local SMALL, NORMAL = FS.small or 11, FS.normal or 13

local QP = {}
ns.QuickPanel = QP
local W = 320

-- how FLAG opens at the auction house / a vendor: "panel" (default), "window" or "off"
function QP.Mode(where)
    local db = ns.db or {}
    if where == "ah" then
        if db.ahOpen then return db.ahOpen end
        return db.autoOpenAtAH == false and "off" or "panel"
    end
    if db.vendorOpen then return db.vendorOpen end
    return db.autoOpenAtVendor == false and "off" or "panel"
end

local panel, mode
local themeOpts = { title = function() return mode == "vendor" and "Vendor" or "Post to AH" end, size = 0.62, open = true, clearBackdrop = true }
local function Text(parent, size, color, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(C.font, size, "")
    f:SetTextColor(unpack(color or T.text))
    f:SetJustifyH(justify or "LEFT")
    f:SetWordWrap(false)
    return f
end
local function Btn(parent, label, w, kind, onClick)
    local b = UI and UI.Button and UI.Button(parent, label, w, 26, kind, onClick)
    if not b then
        b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetSize(w, 26); b:SetText(label); b:SetScript("OnClick", onClick)
    end
    return b
end

local function Build()
    if panel then return end
    panel = CreateFrame("Frame", "FLAGQuickPanel", UIParent, BT)
    panel:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    panel:SetBackdropColor(T.background[1], T.background[2], T.background[3], 0.96)
    panel:SetBackdropBorderColor(unpack(T.border))
    if ns.Theme then ns.Theme.Register(panel, themeOpts) end
    panel:SetSize(W, 172)
    panel:SetFrameStrata("HIGH")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        if ns.db then ns.db.quickPanelPos = ns.db.quickPanelPos or {}; ns.db.quickPanelPos[mode or "ah"] = { p, rp, x, y } end
    end)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetSize(20, 20); close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() panel:Hide(); panel.closedThisVisit = true end)

    panel.head = Text(panel, NORMAL, T.accent)
    panel.head:SetPoint("TOPLEFT", 12, -12)
    panel.sub = Text(panel, SMALL, T.muted)
    panel.sub:SetPoint("TOPLEFT", panel.head, "BOTTOMLEFT", 0, -3)
    panel.sub:SetPoint("RIGHT", -12, 0)

    -- the next item (auction house) / the second line (vendor)
    panel.item = CreateFrame("Frame", nil, panel, BT)
    panel.item:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    panel.item:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 0.9)
    panel.item:SetBackdropBorderColor(unpack(T.border))
    panel.item:SetPoint("TOPLEFT", 10, -50); panel.item:SetPoint("RIGHT", -10, 0); panel.item:SetHeight(46)
    panel.icon = panel.item:CreateTexture(nil, "ARTWORK")
    panel.icon:SetSize(34, 34); panel.icon:SetPoint("LEFT", 6, 0)
    panel.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    panel.name = Text(panel.item, NORMAL, T.text)
    panel.name:SetPoint("TOPLEFT", panel.icon, "TOPRIGHT", 8, -1); panel.name:SetPoint("RIGHT", -8, 0)
    panel.price = Text(panel.item, SMALL, T.positive)
    panel.price:SetPoint("BOTTOMLEFT", panel.icon, "BOTTOMRIGHT", 8, 1); panel.price:SetPoint("RIGHT", -8, 0)
    panel.item:EnableMouse(true)
    panel.item:SetScript("OnEnter", function(self)
        if panel.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, panel.link); GameTooltip:Show() end
    end)
    panel.item:SetScript("OnLeave", function() GameTooltip:Hide() end)

    panel.main = Btn(panel, "Post next", 128, "primary", function()
        if mode == "ah" then ns.PostNext() else ns.VendorAll() end
    end)
    panel.main:SetPoint("TOPLEFT", panel.item, "BOTTOMLEFT", 0, -10)
    panel.second = Btn(panel, "Skip", 70, "ghost", function() if mode == "ah" then ns.SkipNext() end end)
    panel.second:SetPoint("LEFT", panel.main, "RIGHT", 6, 0)
    panel.full = CreateFrame("Button", nil, panel)
    panel.full:SetSize(70, 26)
    panel.full:SetPoint("RIGHT", panel.item, "RIGHT", -4, 0)
    panel.full:SetPoint("TOP", panel.main, "TOP", 0, 0)
    panel.full.text = Text(panel.full, SMALL, T.accent, "RIGHT")
    panel.full.text:SetAllPoints(); panel.full.text:SetText("Full list")
    panel.full:SetScript("OnClick", function()
        panel:Hide()
        QP.openedFull = mode       -- closing the full window brings this panel back
        if UI and UI.Show then UI.Show(mode == "ah" and 1 or 2) end
    end)
    panel.full:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Open the full FLAG window")
        GameTooltip:AddLine("Every item with its price, and every option. Settings > Selling chooses what opens here.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.full:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(T.accent)); GameTooltip:Hide() end)

    -- status line: green, up to two lines, kept clear of the frame's border
    panel.foot = Text(panel, SMALL - 1, T.positive)
    panel.foot:SetPoint("TOPLEFT", panel.main, "BOTTOMLEFT", 4, -10); panel.foot:SetPoint("RIGHT", panel, "RIGHT", -18, 0)
    panel.foot:SetWordWrap(true)
    if panel.foot.SetMaxLines then panel.foot:SetMaxLines(2) end
    panel.foot:SetSpacing(2)
    panel:Hide()
end

-- where it sits: your own spot, else next to the game's window
local function Place()
    panel:ClearAllPoints()
    local saved = ns.db and ns.db.quickPanelPos and ns.db.quickPanelPos[mode]
    if saved then panel:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4]); return end
    local host = mode == "ah" and _G.AuctionHouseFrame or _G.MerchantFrame
    if host and host.IsShown and host:IsShown() then
        -- at a vendor the Restock card sits at the top right: the panel goes to the bottom right
        if mode == "vendor" then panel:SetPoint("BOTTOMLEFT", host, "BOTTOMRIGHT", 14, 0)
        else panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 14, -20) end
    else
        panel:SetPoint("LEFT", UIParent, "LEFT", 420, 80)
    end
end

function QP.Refresh()
    if not panel or not mode then return end
    local t = ns.totals or {}
    if mode == "ah" then
        local e = ns.lists and ns.lists.post and ns.lists.post[1]
        if not ns.atAH or not e then
            if panel:IsShown() and ns.atAH and panel.hadItems then
                panel.head:SetText("All posted"); panel.sub:SetText("Nothing left in your bags worth posting.")
                -- clear the last item and its buttons, and close once (no stacked timers)
                panel.icon:SetTexture(nil); panel.name:SetText(""); panel.price:SetText(""); panel.link = nil
                panel.main:SetShown(false); panel.second:SetShown(false)
                if not panel.closing then
                    panel.closing = true
                    C_Timer.After(2.5, function()
                        panel.closing = nil
                        if panel and not (ns.lists.post and ns.lists.post[1]) then panel:Hide() end
                    end)
                end
            elseif not panel.hadItems then
                panel:Hide()
            end
            return
        end
        panel.hadItems = true
        panel.head:SetText(format("%d item%s ready to post", t.postCount or 0, (t.postCount or 0) == 1 and "" or "s"))
        panel.sub:SetText(format("Worth %s after the AH cut", ns.Money(t.postNet or 0, true)))   -- zero-ok: postNet is a sum over the list, 0 = nothing
        panel.icon:SetTexture(e.icon or 134400)
        panel.link = e.link
        panel.name:SetText(format("%s%s", e.link or e.name or "?", (e.count or 1) > 1 and (" x" .. e.count) or ""))
        local unit = e.ahUnit or e.marketUnit
        panel.price:SetText(unit and format("%s each%s", ns.Money(unit), e.live and "  |cff4cd964live|r" or "") or "")
        panel.main:SetShown(true); panel.second:SetShown(true)
        if panel.main.SetLabel then panel.main:SetLabel("Post next") end
        panel.foot:SetText(ns.liveStatus or (ns.postBusy and "Posting..." or "Click Post next once per auction - or bind a key to it."))
    else
        local n, total = t.vendorCount or 0, t.vendorTotal or 0   -- zero-ok: counts over the vendor list
        if not ns.atMerchant or n == 0 then panel:Hide(); return end
        panel.head:SetText(format("%d item%s to sell", n, n == 1 and "" or "s"))
        panel.sub:SetText(format("Junk and items worth more at a vendor - %s", ns.Money(total, true)))
        local e = ns.lists and ns.lists.vendor and ns.lists.vendor[1]
        panel.icon:SetTexture(e and e.icon or 133784)
        panel.link = e and e.link
        panel.name:SetText(e and (e.link or e.name) or "Junk")
        panel.price:SetText((t.deCount or 0) > 0 and format("|cffb98cffDisenchant: %d item%s, mats ~%s|r", t.deCount, t.deCount == 1 and "" or "s", ns.Money(t.deValue or 0, true)) or "Your upgrades and kept items are never sold.")   -- zero-ok: counts
        panel.main:SetShown(true); panel.second:SetShown(false)
        if panel.main.SetLabel then panel.main:SetLabel(ns.selling and "Selling..." or "Sell all") end
        panel.foot:SetText("Sells one by one; stops when you close the vendor.")
    end
end

function QP.Show(where)
    if QP.Mode(where) ~= "panel" then return end
    Build()
    mode = where
    panel.closedThisVisit, panel.hadItems = false, false
    -- the title plate shows which panel this is
    if ns.ThemeKit and ns.ThemeKit.ready then pcall(ns.ThemeKit.Dress, panel, themeOpts) end
    Place()
    QP.Refresh()
    local hasSomething = (where == "ah" and ns.lists.post and ns.lists.post[1]) or (where == "vendor" and (ns.totals and (ns.totals.vendorCount or 0) > 0))   -- zero-ok: count
    if hasSomething then panel:Show(); QP.Refresh() end
end

function QP.Hide() if panel then panel:Hide() end; mode = nil end

-- the lists change (scan, post, sale): update, and show up once there's something
local function Update()
    if not mode or not panel or panel.closedThisVisit then return end
    if (mode == "ah" and not ns.atAH) or (mode == "vendor" and not ns.atMerchant) then return end
    local has = (mode == "ah" and ns.lists.post and ns.lists.post[1]) or (mode == "vendor" and ns.totals and (ns.totals.vendorCount or 0) > 0)   -- zero-ok: count
    if has and not panel:IsShown() and not (UI and UI.frame and UI.frame:IsShown()) then panel:Show() end
    if panel:IsShown() then QP.Refresh() end
end
ns.On("SCAN_DONE", Update)
ns.On("LIVE_STATUS", Update)
ns.On("AH_CLOSED", function() if mode == "ah" then QP.Hide() end; QP.openedFull = nil end)
ns.On("MERCHANT_CLOSED", function() if mode == "vendor" then QP.Hide() end; QP.openedFull = nil end)
-- the full window closes while you're still at the auction house / vendor:
-- the small panel comes back (if it's the one you use there)
if UI and UI.frame then
    -- the full window opens: the small panel makes way
    UI.frame:HookScript("OnShow", function() if panel and panel:IsShown() then panel:Hide() end end)
    UI.frame:HookScript("OnHide", function()
        local where = (ns.atAH and "ah") or (ns.atMerchant and "vendor") or nil
        if where and QP.Mode(where) == "panel" then
            C_Timer.After(0, function()
                if not (UI.frame and UI.frame:IsShown()) and ((where == "ah" and ns.atAH) or (where == "vendor" and ns.atMerchant)) then
                    QP.Show(where)
                end
            end)
        end
        QP.openedFull = nil
    end)
end
