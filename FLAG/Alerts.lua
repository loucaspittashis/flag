-- =====================================================================
--  FLAG - Alerts.lua
--  Price alerts: "tell me when Black Lotus goes below 8g".
--  - In game: checked every time new market data loads (/reload or login).
--    A triggered alert shows a big on-screen message + sound + chat line.
--  - On your PC: sync_trends.py reads your alerts (saved when you log out
--    or /reload) and shows a Windows notification when one triggers.
--  This file also builds the "Alerts" tab (tab 5).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local floor, format = math.floor, string.format

-- ---------------------------------------------------------------------
--  Logic
-- ---------------------------------------------------------------------
local function IsTriggered(alert)
    local m = ns.GetMarket(alert.itemID)
    if not (m and m.price) then return false, nil end
    if alert.dir == "below" then return m.price <= alert.price, m.price end
    return m.price >= alert.price, m.price
end
ns.IsAlertTriggered = IsTriggered

function ns.CountTriggeredAlerts()
    local n = 0
    for _, a in ipairs(ns.db and ns.db.alerts or {}) do
        if IsTriggered(a) then n = n + 1 end
    end
    return n
end

-- Compact text the Python sync script reads: "itemID<copper;itemID>copper"
local function UpdateExport()
    local parts = {}
    for _, a in ipairs(ns.db.alerts) do
        parts[#parts + 1] = a.itemID .. (a.dir == "below" and "<" or ">") .. a.price
    end
    ns.db.alertsExport = table.concat(parts, ";")
end

function ns.AddAlert(itemID, dir, price)
    for _, a in ipairs(ns.db.alerts) do
        if a.itemID == itemID and a.dir == dir then a.price = price; a.lastNotified = nil; UpdateExport(); return end
    end
    table.insert(ns.db.alerts, { itemID = itemID, dir = dir, price = price })
    UpdateExport()
end

function ns.RemoveAlert(index)
    table.remove(ns.db.alerts, index)
    UpdateExport()
end

-- Called when market data is loaded: announce alerts that just triggered.
function ns.CheckAlerts()
    local sync = ns.MarketData().lastSync
    for _, a in ipairs(ns.db.alerts) do
        local hit, price = IsTriggered(a)
        if hit and a.lastNotified ~= sync then
            a.lastNotified = sync
            local name = ns.GetItemInfo(a.itemID) or ("Item #" .. a.itemID)
            local msg = format("Price alert: %s is %s (%s %s)", name, ns.Money(price),
                a.dir == "below" and "below" or "above", ns.Money(a.price))
            ns.Print("|cffffc840" .. msg .. "|r")
            if RaidNotice_AddMessage and RaidWarningFrame then
                RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.8, b = 0.2 })
            end
            if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959) end
        end
    end
end

ns.On("READY", function()
    UpdateExport()
    C_Timer.After(5, ns.CheckAlerts)  -- wait a moment so item names are loaded
end)

-- "1.5" = 1g 50s, also accepts "1g 50s 20c", "75s", "3g"
local function ParseMoney(text)
    text = (text or ""):lower():gsub(",", ".")
    local g, s, c = text:match("([%d%.]+)%s*g"), text:match("(%d+)%s*s"), text:match("(%d+)%s*c")
    if g or s or c then
        -- "1.5g" = 1g 50s (not 5g)
        return floor((tonumber(g) or 0) * 10000 + 0.5) + (tonumber(s) or 0) * 100 + (tonumber(c) or 0)
    end
    local n = tonumber(text)
    return n and floor(n * 10000 + 0.5) or nil
end

local function ItemFromText(text)
    text = text or ""
    local id = tonumber(text:match("item:(%d+)")) or tonumber(text)
    if id then return id end
    local _, link = ns.GetItemInfo(text)   -- works for names of items the game has seen
    return link and tonumber(link:match("item:(%d+)"))
end

-- ---------------------------------------------------------------------
--  The Alerts tab
-- ---------------------------------------------------------------------
local UI = ns.UI
local L = UI.Layout
-- Lives inside the Market tab ("Alerts" filter), below the filter buttons
local page = UI.alertsHost
local SHIFT = UI.alertsShift or 0
local dir = "below"

local function EditBox(parent, width, hint)
    local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(width, 28)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetTextInsets(8, 8, 0, 0)
    UI.Skin(box, T.background, T.border)
    box.hint = UI.Text(box, C.fontSize.normal, T.muted)
    box.hint:SetPoint("LEFT", 8, 0)
    box.hint:SetText(hint)
    box:SetScript("OnEditFocusGained", function(self) UI.Skin(self, T.background, T.accent) end)
    box:SetScript("OnEditFocusLost", function(self) UI.Skin(self, T.background, T.border) end)
    box:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

local itemBox = EditBox(page, 260, "Shift-click an item, or type its name")
itemBox:SetPoint("TOPLEFT", L.PAD, -L.PAD - 4 - SHIFT)

local dirChips = UI.Segmented(page, { { label = "Below", value = "below" }, { label = "Above", value = "above" } },
    function() return dir end, function(v) dir = v end, 70)
dirChips:SetPoint("LEFT", itemBox, "RIGHT", 10, 0)

local priceBox = EditBox(page, 130, "Price, e.g. 1.5")
priceBox:SetPoint("LEFT", dirChips, "RIGHT", 4, 0)

local status = UI.Text(page, C.fontSize.small, T.muted)
status:SetPoint("TOPLEFT", itemBox, "BOTTOMLEFT", 2, -8)
status:SetText("Price is per item, in gold: 1.5 = 1g 50s. You can also write 75s or 2g 10s.")

local function Add()
    local itemID = ItemFromText(itemBox:GetText())
    local price = ParseMoney(priceBox:GetText())
    if not itemID then
        status:SetText(ns.ColorText("Item not found - shift-click it from your bags, the AH or chat.", T.negative)); return
    end
    if not price or price <= 0 then
        status:SetText(ns.ColorText("Enter a price, e.g. 1.5 for 1g 50s.", T.negative)); return
    end
    ns.AddAlert(itemID, dir, price)
    local name = ns.GetItemInfo(itemID) or ("Item #" .. itemID)
    status:SetText(ns.ColorText(format("Watching %s %s %s.", name, dir, ns.Money(price)), T.positive))
    itemBox:SetText(""); priceBox:SetText("")
    itemBox:ClearFocus(); priceBox:ClearFocus()
    page:Refresh()
end
local addBtn = UI.Button(page, "Add alert", 110, 28, "primary", Add)
addBtn:SetPoint("LEFT", priceBox, "RIGHT", 10, 0)
itemBox:SetScript("OnEnterPressed", function() priceBox:SetFocus() end)
priceBox:SetScript("OnEnterPressed", Add)

-- Shift-clicking an item while the item box is focused puts its link there.
local function OnInsertLink(link)
    if itemBox:HasFocus() and link then itemBox:SetText(link); return true end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink) end

local list = UI.PageList(page, {
    { title = "Item" },
    { title = "Alert when",  width = 160, justify = "LEFT", tip = "Your rule: price below or above this amount (per item)." },
    { title = "Price now",   width = 110, tip = "Price from the latest sync (updates hourly with the automatic sync + /reload)." },
    { title = "Status",      width = 110, tip = "TRIGGERED = the rule is true right now." },
}, function(row, e)
    row.cols[1]:SetText(UI.ItemName(e))
    row.cols[2]:SetText(format("%s %s", e.dir == "below" and "Below" or "Above", ns.Money(e.price, true)))
    row.cols[3]:SetText(e.now and ns.Money(e.now, true) or ns.ColorText("no data", T.muted))
    row.cols[4]:SetText(e.hit and ns.ColorText("TRIGGERED", T.positive) or ns.ColorText("waiting", T.muted))
end, "No alerts yet. Add one above: shift-click an item, pick Below/Above, type a price.", nil,
function(e, button)
    if button == "RightButton" then ns.RemoveAlert(e.index); page:Refresh(); UI.Refresh() end
end, L.PAD + L.STATS_H + 10 + SHIFT)

local footer = UI.Footer(page)
local info = UI.Text(footer, C.fontSize.normal, T.muted)
info:SetPoint("LEFT", L.PAD, 0)
info:SetPoint("RIGHT", -L.PAD, 0)
info:SetWordWrap(true)
info:SetText("Right-click an alert to remove it. Alerts are checked when new prices load (/reload). "
    .. "Your PC also shows a Windows notification during the hourly sync (alerts save when you /reload or log out).")

function page:Refresh()
    local rows = {}
    for i, a in ipairs(ns.db.alerts) do
        local hit, now = IsTriggered(a)
        rows[#rows + 1] = { index = i, itemID = a.itemID, dir = a.dir, price = a.price, now = now, hit = hit, highlight = hit }
    end
    list:SetData(rows)
    dirChips:Refresh()
end
