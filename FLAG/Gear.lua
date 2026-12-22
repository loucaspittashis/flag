-- =====================================================================
--  FLAG - Gear.lua
--  The "Gear" tab: is it an upgrade, and why?
--    * Compare: put two items in the slots (Shift-click or drag them in),
--      see every stat side by side and which is better for your spec.
--      With one item, it's compared with what you wear.
--    * My upgrades: gear in your bags that beats what you wear.
--    * Stat values: what each stat is worth for your spec.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local UI = ns.UI
local L = UI.Layout
local format, floor = string.format, math.floor

local page = UI.NewPage(6)
ns.GearPage = page
local function ItemInstant(link)
    if not link then return nil end
    local f = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if f then return f(link) end
end
local view = "compare"
local slotLinks = {}          -- [1] = item A link, [2] = item B link

-- Top: your spec (used by all three views). The Item A / Item B slots sit
-- under the view buttons and only show in Compare.
local specCard = UI.StatRow(page, 1)[1]
local SLOTS_TOP = L.PAD + L.STATS_H + 48
local slotCards = UI.StatRow(page, 2, SLOTS_TOP)   -- Item A / Item B (stretch with the window)
local stats = { specCard, slotCards[1], slotCards[2] }

-- ---------------------------------------------------------------------
--  Spec card: click to choose your spec (Automatic reads your talents)
-- ---------------------------------------------------------------------
do
    local btn = CreateFrame("Button", nil, stats[1])
    btn:SetAllPoints()
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- a small list under the card: click one option to choose it
    local menu = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetFrameStrata("DIALOG")
    UI.Skin(menu, T.panel, T.accent)
    menu:SetPoint("TOPLEFT", stats[1], "BOTTOMLEFT", 0, -2)
    menu:SetWidth(stats[1]:GetWidth())
    menu:Hide()
    local menuButtons = {}
    local function OpenMenu()
        local options, current = ns.SpecOptions()
        for i, o in ipairs(options) do
            local b = menuButtons[i]
            if not b then
                b = UI.Button(menu, "", stats[1]:GetWidth() - 12, 26, "ghost")
                b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 28)
                menuButtons[i] = b
            end
            b:SetLabel((o.key == current and "> " or "") .. o.name)
            b:SetScript("OnClick", function()
                ns.SetSpecChoice(o.key)
                ns.Print("Spec for upgrades: " .. o.name .. ".")
                menu:Hide()
                page:Refresh()
            end)
            b:Show()
        end
        for i = #options + 1, #menuButtons do menuButtons[i]:Hide() end
        menu:SetHeight(12 + #options * 28)
        menu:Show()
    end
    page:HookScript("OnHide", function() menu:Hide() end)
    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns.SetSpecChoice(nil); menu:Hide(); page:Refresh(); return end
        if menu:IsShown() then menu:Hide() else OpenMenu() end
    end)
    btn:SetScript("OnEnter", function(self)
        local options, current = ns.SpecOptions()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Your spec", 1, 0.78, 0.25)
        GameTooltip:AddLine("Click to choose the spec used for upgrades. Right-click = back to Automatic (read from your talents).", 0.9, 0.9, 0.9, true)
        GameTooltip:AddLine(" ")
        for _, o in ipairs(options) do
            local on = o.key == current
            GameTooltip:AddLine((on and "> " or "   ") .. o.name, on and 0.3 or 0.7, on and 1 or 0.7, on and 0.45 or 0.7)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ---------------------------------------------------------------------
--  The two item slots (cards 2 and 3)
-- ---------------------------------------------------------------------
local function SetSlot(i, link)
    slotLinks[i] = link
    view = "compare"
    page:Refresh()
end

for i = 1, 2 do
    local card = stats[i + 1]
    local btn = CreateFrame("Button", nil, card)
    btn:SetAllPoints()
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(30, 30)
    card.icon:SetPoint("RIGHT", -12, 0)
    local function TakeCursorItem()
        local kind, _, link = GetCursorInfo()
        if kind == "item" and link then ClearCursor(); SetSlot(i, link); return true end
    end
    btn:SetScript("OnReceiveDrag", TakeCursorItem)
    btn:SetScript("OnClick", function(_, button)
        if TakeCursorItem() then return end
        if button == "RightButton" then SetSlot(i, nil) end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if slotLinks[i] then
            GameTooltip:SetHyperlink(slotLinks[i])
            GameTooltip:AddLine("Right-click to clear.", 0.6, 0.6, 0.6)
        else
            GameTooltip:SetText(i == 1 and "Item A" or "Item B", 1, 0.78, 0.25)
            GameTooltip:AddLine("Shift-click an item (bags, AH, chat link) or drag it here.", 0.9, 0.9, 0.9, true)
            if i == 2 then GameTooltip:AddLine("Leave empty to compare Item A with what you wear.", 0.6, 0.6, 0.6, true) end
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Shift-click any item while the Gear tab is open: fill A, then B
local function OnInsertLink(link)
    if not (link and page:IsVisible() and link:find("|Hitem:")) then return end
    if not slotLinks[1] then SetSlot(1, link)
    elseif not slotLinks[2] then SetSlot(2, link)
    else slotLinks[1] = slotLinks[2]; SetSlot(2, link) end   -- both full: shift the newest in
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink) end

-- ---------------------------------------------------------------------
--  List + view chips
-- ---------------------------------------------------------------------
local function MakeList(top, cols, empty)
    return UI.PageList(page, cols, function(row, e)
        row.cols[1]:SetText(e.itemID and UI.ItemName(e) or (e.name or ""))
        row.cols[2]:SetText(e.a or "")
        row.cols[3]:SetText(e.b or "")
        row.cols[4]:SetText(e.value or "")
    end, empty, nil, nil, top)
end
-- Compare: below the item slots
local compareList = MakeList(SLOTS_TOP + L.STATS_H + 10, {
    { title = "Stat" },
    { title = "Item A", width = 110, tip = "The first item's value for this stat." },
    { title = "Item B", width = 110, tip = "The second item (or what you wear now)." },
    { title = "For you", width = 110, tip = "How much this stat difference is worth for your spec (stat x its value). Green = Item A is better on this stat." },
}, "Put an item in Item A (Shift-click or drag it there).")
-- My upgrades / Stat values: right under the view buttons (no slots there)
local otherList = MakeList(SLOTS_TOP, {
    { title = "Item / stat" },
    { title = "", width = 110 },
    { title = "", width = 110 },
    { title = "Value", width = 110, tip = "Upgrades: how much better than what you wear. Stat values: what 1 point is worth for your spec." },
}, "Nothing here yet.")
local list = compareList

-- ---------------------------------------------------------------------
--  AH finder view: spec picker, budget, mode; results list
-- ---------------------------------------------------------------------
local finder = { spec = nil, mode = "slot", budget = 50 }   -- spec nil = your current spec
local finderBar = CreateFrame("Frame", nil, page)
finderBar:SetPoint("TOPLEFT", L.PAD, -SLOTS_TOP)
finderBar:SetPoint("RIGHT", page, "RIGHT", -L.PAD, 0)
finderBar:SetHeight(L.STATS_H)
finderBar:Hide()

-- spec: a small list to choose from (any spec of your class)
local specBtn = UI.Button(finderBar, "Spec: current", 220, 30, "ghost")
specBtn:SetPoint("TOPLEFT", 0, -4)
specBtn.tooltip = "Which spec to shop for. Pick a spec you don't play yet to gear up for a respec or an off-spec."
local specMenu = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate" or nil)
specMenu:SetFrameStrata("DIALOG")
UI.Skin(specMenu, T.panel, T.accent)
specMenu:SetPoint("TOPLEFT", specBtn, "BOTTOMLEFT", 0, -2)
specMenu:SetWidth(220)
specMenu:Hide()
local specButtons = {}
specBtn:SetScript("OnClick", function()
    if specMenu:IsShown() then specMenu:Hide(); return end
    local options = ns.SpecOptions()
    for i, o in ipairs(options) do
        local b = specButtons[i]
        if not b then
            b = UI.Button(specMenu, "", 208, 24, "ghost")
            b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 26)
            specButtons[i] = b
        end
        local label = o.key and o.name or "My current spec"
        b:SetLabel((o.key == finder.spec and "> " or "") .. label)
        b:SetScript("OnClick", function() finder.spec = o.key; specMenu:Hide(); page:Refresh() end)
        b:Show()
    end
    for i = #options + 1, #specButtons do specButtons[i]:Hide() end
    specMenu:SetHeight(12 + #options * 26)
    specMenu:Show()
end)
page:HookScript("OnHide", function() specMenu:Hide() end)

-- mode
local modeChips = UI.Segmented(finderBar, {
    { label = "Best per slot", value = "slot" },
    { label = "Best value", value = "value" },
    { label = "Build a set", value = "set" },
}, function() return finder.mode end, function(v) finder.mode = v; page:Refresh() end, 120)
modeChips:SetPoint("LEFT", specBtn, "RIGHT", 12, 0)

-- budget (gold) for "Build a set"
local budgetLabel = UI.Text(finderBar, C.fontSize.normal, T.muted)
budgetLabel:SetPoint("LEFT", modeChips, "RIGHT", 12, 0)
budgetLabel:SetText("Budget (g):")
local budgetBox = CreateFrame("EditBox", nil, finderBar, BackdropTemplateMixin and "BackdropTemplate" or nil)
budgetBox:SetSize(70, 28)
budgetBox:SetPoint("LEFT", budgetLabel, "RIGHT", 6, 0)
budgetBox:SetAutoFocus(false)
budgetBox:SetFontObject(ChatFontNormal)
budgetBox:SetTextInsets(8, 8, 0, 0)
budgetBox:SetNumeric(true)
UI.Skin(budgetBox, T.background, T.border)
budgetBox:SetText(tostring(finder.budget))
local function ApplyBudget(self)
    finder.budget = math.max(1, tonumber(self:GetText()) or finder.budget)
    self:SetText(tostring(finder.budget)); self:ClearFocus(); page:Refresh()
end
budgetBox:SetScript("OnEnterPressed", ApplyBudget)
budgetBox:SetScript("OnEditFocusLost", ApplyBudget)
budgetBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

local finderList = MakeList(SLOTS_TOP + L.STATS_H + 10, {
    { title = "Item" },
    { title = "Slot", width = 90, tip = "Where it goes." },
    { title = "Price", width = 110, tip = "Cheapest listing of this exact version on your AH (hourly data; checked live at the AH when you click it)." },
    { title = "Better by", width = 110, tip = "How much better than the best you own for this slot (worn, bags or bank), for the chosen spec." },
}, "Open the AH once or wait for item data to load...")
finderList.onClick = function(e) if e and e.name then UI.SearchAH(e) end end

local chips = UI.Segmented(page, {
    { label = "Compare", value = "compare" },
    { label = "My upgrades", value = "upgrades" },
    { label = "Stat values", value = "weights" },
    { label = "AH finder", value = "finder" },
}, function() return view end, function(v) view = v; compareList.offset = 0; otherList.offset = 0; page:Refresh() end, 150)
chips:SetPoint("TOPLEFT", L.PAD, -L.PAD - L.STATS_H - 10)

local footer = UI.Footer(page)
local clearBtn = UI.Button(footer, "Clear both", 120, 34, "ghost", function() slotLinks = {}; page:Refresh() end)
clearBtn:SetPoint("RIGHT", -L.PAD, 0)
local info = UI.Text(footer, C.fontSize.normal, T.muted)
info:SetPoint("LEFT", L.PAD, 0)
info:SetPoint("RIGHT", clearBtn, "LEFT", -12, 0)
info:SetWordWrap(true)

local function Header(text, color) return { isHeader = true, text = text, color = color or T.accent } end
local function Num(v) return v == floor(v) and tostring(v) or format("%.1f", v) end

-- Sum stats of several items (e.g. main hand + off hand vs a two-hander)
local function SumStats(links)
    local out = {}
    for _, l in ipairs(links) do
        for k, v in pairs(ns.ShortStats(l)) do out[k] = (out[k] or 0) + v end
    end
    return out
end

-- Item data not loaded yet (no name, or no stats and no tooltip to read them
-- from)? Then any comparison would treat it as an empty item: "+100%".
local function NotLoaded(link)
    if not ns.GetItemInfo(link) then return true end
    local stats, complete = ns.ShortStats(link)
    return not complete and next(stats) == nil
end

local function Score(st, weights)
    local s = 0
    for k, v in pairs(st) do s = s + v * (weights[k] or 0) end
    return s
end

-- Which slot an item goes in (items that share a slot compare fine)
local SLOT_GROUP = {
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck",
    INVTYPE_SHOULDER = "Shoulder", INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet",
    INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands", INVTYPE_FINGER = "Ring", INVTYPE_TRINKET = "Trinket",
    INVTYPE_CLOAK = "Back", INVTYPE_WEAPON = "Weapon", INVTYPE_2HWEAPON = "Weapon", INVTYPE_WEAPONMAINHAND = "Weapon",
    INVTYPE_WEAPONOFFHAND = "Off hand", INVTYPE_SHIELD = "Off hand", INVTYPE_HOLDABLE = "Off hand",
    INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Ranged", INVTYPE_RELIC = "Relic",
}
local function SlotOf(link)
    local loc = link and select(9, ns.GetItemInfo(link))
    return loc and SLOT_GROUP[loc], loc
end
-- Why can't you use it? e.g. "mail armor", "bows"
local function CantUseReason(link)
    local _, _, _, _, _, _, subType, _, loc = ns.GetItemInfo(link)
    if not subType or subType == "" then return "this item" end
    return (subType:lower()) .. (loc and loc:find("WEAPON") == nil and loc ~= "INVTYPE_RANGED" and loc ~= "INVTYPE_RANGEDRIGHT" and " armor" or "")
end

local function CompareRows(rows, weights, specName)
    local a = slotLinks[1]
    if not a then
        info:SetText("Shift-click or drag an item into Item A. Item B is optional: empty = compared with what you wear.")
        return
    end
    -- Item A first: what you wear in its slot depends on its slot
    if NotLoaded(a) or (slotLinks[2] and NotLoaded(slotLinks[2])) then
        rows[#rows + 1] = Header("Loading item data...", T.muted)
        info:SetText("The game is still loading these items. This updates by itself in a moment.")
        return
    end
    local bLinks, bLabel
    if slotLinks[2] then
        bLinks, bLabel = { slotLinks[2] }, nil
    else
        bLinks = ns.EquippedFor(a)
        bLabel = "what you wear"
    end
    -- Different slots (e.g. a bow and a helmet): no fair comparison
    if slotLinks[2] then
        local slotA, slotB = SlotOf(a), SlotOf(slotLinks[2])
        if slotA and slotB and slotA ~= slotB then
            rows[#rows + 1] = Header(format("These go in different slots (%s vs %s) - compare two items for the same slot.", slotA, slotB), T.negative)
            info:SetText("Tip: leave Item B empty to compare Item A with what you wear in that slot.")
            return
        end
    end
    for _, l in ipairs(bLinks) do
        if NotLoaded(l) then
            rows[#rows + 1] = Header("Loading item data...", T.muted)
            info:SetText("The game is still loading what you wear. This updates by itself in a moment.")
            return
        end
    end
    local sa, sb = ns.ShortStats(a), SumStats(bLinks)
    local scoreA, scoreB = Score(sa, weights), Score(sb, weights)

    -- Verdict
    local nameA = ns.GetItemInfo(a) or "Item A"
    local nameB = slotLinks[2] and (ns.GetItemInfo(slotLinks[2]) or "Item B")
        or (#bLinks > 0 and (ns.GetItemInfo(bLinks[1]) or "your item") .. (#bLinks > 1 and " + off hand" or "") or "an empty slot")
    local spec = specName or "your class"
    if scoreB == 0 and scoreA == 0 then
        rows[#rows + 1] = Header("Neither item has stats your spec uses.", T.muted)
    elseif scoreA >= scoreB then
        local pct = scoreB > 0 and (scoreA - scoreB) / scoreB * 100 or 100
        rows[#rows + 1] = Header(format("%s is better for %s by %+d%%  (%s vs %s points)", nameA, spec, floor(pct + 0.5),
            Num(floor(scoreA * 10 + 0.5) / 10), Num(floor(scoreB * 10 + 0.5) / 10)), T.positive)
    else
        local pct = scoreA > 0 and (scoreB - scoreA) / scoreA * 100 or 100
        rows[#rows + 1] = Header(format("%s is better for %s by %+d%%  (%s vs %s points)", nameB, spec, floor(pct + 0.5),
            Num(floor(scoreB * 10 + 0.5) / 10), Num(floor(scoreA * 10 + 0.5) / 10)), T.positive)
    end
    -- Can you use them?
    for idx, l in ipairs({ a, slotLinks[2] }) do
        if l then
            local ok = ns.CanUseItem(l)
            if not ok then
                rows[#rows + 1] = Header(format("  Note: %s can't use %s (%s).", (UnitClass("player")) or "your class",
                    ns.GetItemInfo(l) or "this item", CantUseReason(l)), T.negative)
            end
        end
    end
    rows[#rows + 1] = { itemID = (ItemInstant(a)), name = nameA, a = "Item A", b = "",
        value = ns.ColorText(format("%s pts", Num(floor(scoreA * 10 + 0.5) / 10)), T.accent) }
    if slotLinks[2] or #bLinks > 0 then
        rows[#rows + 1] = { itemID = (ItemInstant(bLinks[1])), name = nameB, a = "", b = bLabel and "wearing" or "Item B",
            value = ns.ColorText(format("%s pts", Num(floor(scoreB * 10 + 0.5) / 10)), T.accent) }
    end

    -- Every stat side by side, biggest effect for you first
    rows[#rows + 1] = Header("STAT BY STAT")
    local keys, seen = {}, {}
    for _, t in ipairs({ sa, sb }) do
        for k in pairs(t) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    end
    local function Effect(k) return ((sa[k] or 0) - (sb[k] or 0)) * (weights[k] or 0) end
    table.sort(keys, function(x, y) return math.abs(Effect(x)) > math.abs(Effect(y)) end)
    local unused = {}
    for _, k in ipairs(keys) do
        local w = weights[k] or 0
        local name = ns.StatNames[k] or k
        if w > 0 then
            local eff = Effect(k)
            rows[#rows + 1] = { name = name, a = sa[k] and Num(sa[k]) or "-", b = sb[k] and Num(sb[k]) or "-",
                value = eff == 0 and ns.ColorText("same", T.muted)
                    or ns.ColorText(format("%+.1f", eff), eff > 0 and T.positive or T.negative) }
        else
            unused[#unused + 1] = name
        end
    end
    if #unused > 0 then
        rows[#rows + 1] = Header("  Not useful for " .. spec .. ": " .. table.concat(unused, ", "), T.muted)
    end
    info:SetText("Green = Item A is better on that stat, red = Item B. Points = stat x what it's worth for your spec (see Stat values).")
end

local function UpgradeRows(rows)
    local found, loading = {}, 0
    for _, bag in ipairs(ns.PlayerBags()) do
        for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag) or GetContainerNumSlots(bag) or 0) do
            local info = ns.GetSlotInfo(bag, slot)
            local link = info and info.hyperlink
            if link then
                local up, u, pending = ns.IsUpgrade(link)
                if up then found[#found + 1] = { link = link, u = u, itemID = info.itemID }
                elseif pending then loading = loading + 1 end
            end
        end
    end
    table.sort(found, function(x, y) return x.u.pct > y.u.pct end)
    if loading > 0 then
        rows[#rows + 1] = Header(format("Loading item data for %d item%s...", loading, loading == 1 and "" or "s"), T.muted)
    elseif #found == 0 then
        rows[#rows + 1] = Header("No upgrades in your bags right now.", T.muted)
    end
    for _, f in ipairs(found) do
        local vs = f.u.vs and ns.GetItemInfo(f.u.vs) or "empty slot"
        rows[#rows + 1] = { itemID = f.itemID, link = f.link, a = "replaces", b = vs,
            -- "new slot" only when nothing is worn there (a worn 0-point item is not an empty slot)
            value = ns.ColorText(not f.u.vs and "new slot" or (f.u.eqScore == 0 and "vs 0 points")
                or format("+%d%%", floor(f.u.pct + 0.5)), T.positive),
            onClickLink = f.link }
    end
    info:SetText("Gear in your bags better than what you wear (green arrow in bags). Click a row to compare it in detail.")
end

local WEAPON_KEYS = { DPS = true, RDPS = true, WAND = true }
local function WeightRows(rows, weights, specName)
    -- Forever gear shows ratings (e.g. "+14 critical strike rating" = 1%), so
    -- every stat is compared PER POINT you see on an item: best to worst.
    local rating = C.ratingPerPercent or {}
    local perPoint, weapon, percent = {}, {}, {}
    for k, w in pairs(weights) do
        if WEAPON_KEYS[k] then weapon[#weapon + 1] = { k = k, v = w }
        elseif rating[k] then perPoint[#perPoint + 1] = { k = k, v = w / rating[k], pct = w }
        elseif k == "EXPERTISE" then percent[#percent + 1] = { k = k, v = w }
        else perPoint[#perPoint + 1] = { k = k, v = w } end
    end
    local function Desc(x, y) return x.v > y.v end
    table.sort(perPoint, Desc); table.sort(weapon, Desc); table.sort(percent, Desc)

    rows[#rows + 1] = Header(format("BEST TO WORST FOR %s  -  value of 1 point on gear", string.upper(specName or "your class")))
    for i, e in ipairs(perPoint) do
        local name = (ns.StatNames[e.k] or e.k):gsub("^%% ", "") .. (e.pct and " rating" or "")
        rows[#rows + 1] = { name = format("%d.  %s", i, name), a = "",
            b = e.pct and ns.ColorText(format("%s per 1%%", Num(e.pct)), T.muted) or "",
            value = ns.ColorText(format("%.2f", e.v), i <= 3 and T.positive or T.accent) }
    end
    -- hit already covered by your talents + gear: say why it ranks low
    local hit = weights.HIT and ns.HitInfo and ns.HitInfo(weights)
    if hit and hit.factor < 1 then
        rows[#rows + 1] = Header(format("HIT: YOU HAVE %d%% (TALENTS + GEAR), YOU NEED ABOUT %d%% HERE - MORE IS WORTH LITTLE",
            floor(hit.have + 0.5), hit.cap), T.muted)
    end
    if #percent > 0 then
        rows[#rows + 1] = Header("SHOWN AS % ON GEAR  -  value of 1%", T.muted)
        for _, e in ipairs(percent) do
            rows[#rows + 1] = { name = ns.StatNames[e.k] or e.k, a = "", b = "", value = ns.ColorText(Num(e.v), T.accent) }
        end
    end
    if #weapon > 0 then
        rows[#rows + 1] = Header("WEAPONS  -  value of 1 damage per second", T.muted)
        for _, e in ipairs(weapon) do
            rows[#rows + 1] = { name = ns.StatNames[e.k] or e.k, a = "", b = "", value = ns.ColorText(Num(e.v), T.accent) }
        end
    end
    info:SetText("From Pawn Forever / GearQuest Forever (level 60). While leveling, Stamina x3 and Armor/Int/Spirit/MP5 x2. "
        .. "Check your spec with /flag spec.")
end

-- AH finder results
local function FinderRow(r, specName)
    -- "new slot" only when you own nothing for it; a 0-point item you own is "vs 0 points"
    local better = (not r.vs and (r.vsScore or 0) <= 0) and "new slot"
        or ((r.vsScore or 0) <= 0 and "vs 0 points") or format("+%d%%", floor(r.pct + 0.5))
    return {
        itemID = r.itemID, link = r.link, name = r.name, quality = r.quality,
        a = r.group, b = ns.Money(r.price, true),
        value = ns.ColorText(better, T.positive),
        tooltip = function(row)
            GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
            GameTooltip:SetHyperlink(r.link)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(format("For %s: %s vs your best", specName or "your spec", better), 0.3, 1, 0.45)
            if r.vsTwoHand then
                GameTooltip:AddLine("You use a two-hander (" .. (ns.GetItemInfo(r.vs) or "?") .. "):", 0.8, 0.8, 0.8)
                GameTooltip:AddLine("this beats it together with your other hand.", 0.8, 0.8, 0.8)
            else
                GameTooltip:AddLine("Your best now: " .. (r.vs and (ns.GetItemInfo(r.vs) or "?") or "nothing in this slot"), 0.8, 0.8, 0.8)
            end
            GameTooltip:AddLine(format("Score %d vs %d now", floor(r.score + 0.5), floor((r.vsScore or 0) + 0.5)), 0.6, 0.6, 0.6)
            if r.qty > 1 then GameTooltip:AddLine(format("%d listed at this price", r.qty), 0.6, 0.6, 0.6) end
            if r.req > UnitLevel("player") then GameTooltip:AddLine(format("Needs level %d", r.req), 1, 0.5, 0.3) end
            GameTooltip:AddLine("Click (at the AH) to search for it.", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end,
    }
end

local function FinderRows()
    local scan = ns.FinderScan(finder.spec)
    local _, specName = ns.WeightsForSpec(finder.spec)
    specBtn:SetLabel("Spec: " .. (finder.spec and specName or "current (" .. (specName or "?") .. ")"))
    modeChips:Refresh()
    budgetLabel:SetShown(finder.mode == "set"); budgetBox:SetShown(finder.mode == "set")
    local rows = {}
    if finder.mode == "set" then
        local set, total, gain = ns.FinderBuildSet(scan, finder.budget * 10000)
        rows[#rows + 1] = Header(format("BEST SET FOR %s UNDER %dg  -  %d item(s), total %s",
            string.upper(specName or "?"), finder.budget, #set, ns.Money(total, true)), T.positive)
        local order = {}
        for i, g in ipairs(ns.FinderGroupOrder) do order[g] = i end
        table.sort(set, function(x, y) return (order[x.group] or 99) < (order[y.group] or 99) end)
        for _, r in ipairs(set) do rows[#rows + 1] = FinderRow(r, specName) end
        if #set == 0 then rows[#rows + 1] = Header("  Nothing within budget beats what you own. Try a bigger budget.", T.muted) end
    else
        local list = ns.FinderBestPerSlot(scan, finder.mode == "value", 3)
        rows[#rows + 1] = Header(format("%s FOR %s ON YOUR AH  -  vs the best you own",
            finder.mode == "value" and "BEST VALUE UPGRADES" or "BIGGEST UPGRADES", string.upper(specName or "?")), T.positive)
        -- one section per slot (HEAD, LEGS, FEET...)
        local lastGroup
        for _, r in ipairs(list) do
            if r.group ~= lastGroup then
                rows[#rows + 1] = Header("  " .. string.upper(r.group), T.accent)
                lastGroup = r.group
            end
            rows[#rows + 1] = FinderRow(r, specName)
        end
        if #list == 0 and scan.done and scan.pending == 0 and (scan.waitingOwned or 0) == 0 then
            rows[#rows + 1] = Header("  No upgrades on your AH right now for this spec. Nice gear!", T.muted)
        end
    end
    if not scan.done then
        rows[#rows + 1] = Header(format("  Checking %d / %d gear versions... (runs in the background, the list fills in)", scan.checked, scan.total), T.muted)
    elseif scan.pending > 0 then
        rows[#rows + 1] = Header(format("  Loading item data from the server: %d version(s) left - the list fills in by itself.", scan.pending), T.muted)
    end
    if (scan.waitingOwned or 0) > 0 then
        rows[#rows + 1] = Header(format("  Loading your own items: %d slot(s) shown once they're loaded.", scan.waitingOwned), T.muted)
    end
    info:SetText(format("%d gear versions on your AH for your level (-15 to +%d). Compared with your worn, bag and bank items for the chosen spec.",
        scan.total or 0, C.upgradeLevelsAhead or 3))
    finderList:SetData(rows)
end

function page:Refresh()
    local weights, specName, sinfo = ns.UpgradeSpec()
    weights = weights or {}
    sinfo = sinfo or {}
    -- big text = just the spec; how it was chosen goes in the small title
    local how = sinfo.picked and "your pick" or (sinfo.guessed and "no talents yet" or "automatic")
    stats[1]:Set("Your spec  -  " .. how .. (sinfo.leveling and ", leveling" or ""), sinfo.spec or "?", T.accent)
    for i = 1, 2 do
        local card, link = stats[i + 1], slotLinks[i]
        if link then
            card:Set(i == 1 and "Item A" or "Item B", link)
            card.icon:SetTexture(select(5, ItemInstant(link)))
            card.icon:Show()
        else
            card:Set(i == 1 and "Item A" or "Item B", i == 1 and "Shift-click an item" or "(what you wear)", T.muted)
            card.icon:Hide()
        end
    end
    local compare = view == "compare"
    local isFinder = view == "finder"
    slotCards[1]:SetShown(compare); slotCards[2]:SetShown(compare)
    finderBar:SetShown(isFinder); finderList:SetShown(isFinder)
    compareList:SetShown(compare); otherList:SetShown(not compare and not isFinder)
    if isFinder then FinderRows(); return end
    list = compare and compareList or otherList
    local rows = {}
    if compare then CompareRows(rows, weights, specName)
    elseif view == "upgrades" then UpgradeRows(rows)
    else WeightRows(rows, weights, specName) end
    list:SetData(rows)
end

-- for tests / slash commands
function ns.GearCompare(a, b, v) slotLinks = { a, b }; view = v or "compare"; page:Refresh() end

-- Click a row in "My upgrades": open it in Compare
otherList.onClick = function(e)
    if e and e.onClickLink then slotLinks = { e.onClickLink }; view = "compare"; page:Refresh() end
end

page:SetScript("OnShow", function() page:Refresh() end)
ns.On("SCAN_DONE", function() if page:IsShown() and view == "upgrades" then page:Refresh() end end)

-- The finder scans in the background: show its progress (at most twice a second)
ns.On("FINDER_PROGRESS", function()
    if page:IsShown() and view == "finder" then page:Refresh() end
end)
