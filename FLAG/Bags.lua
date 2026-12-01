-- =====================================================================
--  FLAG - Bags.lua
--  FLAG Bags: one bag window, sorted by what to do with each item.
--
--  Sections follow FLAG's advice (Upgrades, Quest, Post on AH, Trending,
--  Disenchant, Vendor, Kept, Everything else, Empty slots), each with its
--  colour, item count and gold value. Click a section title to fold it.
--
--  Optional: Settings > Display > "FLAG Bags", or /flag bags. When off, the
--  game's own bags are back at once. If another bag addon (Baganator,
--  Bagnon...) is loaded, FLAG Bags stays off unless you turn it on yourself.
--
--  How it plugs in: the game's bag windows are moved under a hidden frame,
--  and every way the game opens bags (B key, bag buttons, vendor, AH, mail)
--  opens this window instead. Item slots use the game's own bag button
--  template, so clicking, right-click use/sell, dragging and tooltips work
--  exactly like the game's bags.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS = C.fontSize

local Bags = {}
ns.Bags = Bags

local floor, max, min, format = math.floor, math.max, math.min, string.format
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local EMPTY_ICON = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"

local SLOT, GAP, PAD = 37, 4, 12
local HEAD_H, SECTION_H, FOOT_H = 64, 26, 40

-- Section order and look. key = FLAG bucket, or a marker / group of our own.
local SECTIONS = {
    { key = "UPGRADE",    short = "Upgrades", label = "Upgrades",        hint = "Better for your spec - never sold" },
    { key = "QUEST",      short = "Quest", label = "Quest items",     hint = "Quest items - and items your active quests still need" },
    { key = "POST_AH",    short = "Post on AH", label = "Post on AH",      hint = "Worth more on the auction house" },
    { key = "HOLD_TREND", short = "Trending", label = "Trending",        hint = "Prices moving - see the tooltip" },
    { key = "BANK_ALERT", short = "Sell soon", label = "Sell soon",       hint = "Worth selling from the bank" },
    { key = "DISENCHANT", short = "Disenchant", label = "Disenchant",      hint = "Materials are worth more" },
    { key = "VENDOR",     short = "Vendor", label = "Vendor",          hint = "Sell to any merchant" },
    { key = "KEEP",       short = "Kept", label = "Kept",            hint = "You chose to keep these" },
    { key = "GEAR",       short = "Gear", label = "Gear", hint = "Weapons and armour with no sale advice (bound, or worn sets)" },
    { key = "CONSUMABLE", short = "Consumables", label = "Consumables", hint = "Food, drink, potions, scrolls, bandages" },
    { key = "TRADE",      short = "Trade goods", label = "Trade goods", hint = "Crafting materials" },
    { key = "TOOLS",      short = "Tools & reagents", label = "Tools & reagents", hint = "Profession tools and your class reagents - always kept" },
    { key = "KEYS",       short = "Keys", label = "Keys", hint = "Keys and key-like items" },
    { key = "OTHER",      short = "Misc", label = "Misc", hint = "Everything else with no sale advice" },
    { key = "EMPTY",      short = "Free", label = "Empty slots",     hint = "Drop items here" },
}
local OTHER_COLOR = { 0.62, 0.66, 0.74 }
local EMPTY_COLOR = { 0.40, 0.43, 0.50 }

local function SectionStyle(key)
    local b = C.buckets[key] or (C.markers and C.markers[key])
    if b then return b.color, b.icon end
    if key == "EMPTY" then return EMPTY_COLOR, nil end
    return OTHER_COLOR, nil
end

-- Bags shown: backpack + equipped bags (+ the reagent bag where the game has one)
local function BagList()
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local list = {}
    for bag = 0, last do list[#list + 1] = bag end
    return list
end
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots

-- Other bag addons: FLAG Bags stays off next to them unless turned on by hand
local OTHER_BAG_ADDONS = { "Baganator", "Bagnon", "BetterBags", "ArkInventory", "AdiBags", "BagSmith", "Combuctor",
    "Inventorian", "OneBag3", "Sorted", "LiteBag", "cargBags_Nivaya", "DJBags" }
local function OtherBagAddon()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    if not loaded then return nil end
    for _, name in ipairs(OTHER_BAG_ADDONS) do
        local ok, on = pcall(loaded, name)
        if ok and on then return name end
    end
end
Bags.OtherBagAddon = OtherBagAddon

function Bags.WantOn()
    if not ns.db then return false end
    if ns.db.flagBags == true then return true end       -- turned on by hand (/flag bags on, Settings)
    if ns.db.flagBags == false or not ns.Feature("flagBags") then return false end
    return OtherBagAddon() == nil            -- not chosen yet: on, unless another bag addon is here
end

-- ---------------------------------------------------------------------
--  The window
-- ---------------------------------------------------------------------
local frame, content, sectionFrames, holders, buttons = nil, nil, {}, {}, {}
local searchText = ""
local active = false

local function Skin(f, bg, border)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(unpack(bg))
    f:SetBackdropBorderColor(unpack(border))
end

local function Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(C.font, size, "")
    fs:SetTextColor(unpack(color))
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- small square icon button for the header (sort, keep, settings, close)
local function IconButton(parent, icon, tip, onClick)
    local b = CreateFrame("Button", nil, parent, BT)
    b:SetSize(26, 26)
    Skin(b, T.panel, T.border)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 4, -4); b.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    b.icon:SetTexture(icon)
    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpack(T.accent))
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(tip[1])
        if tip[2] then GameTooltip:AddLine(tip[2], 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpack(self.on and T.accent or T.border)); GameTooltip:Hide()
    end)
    b:SetScript("OnClick", onClick)
    function b:SetOn(on)
        self.on = on
        Skin(self, on and { T.accent[1] * 0.25, T.accent[2] * 0.25, T.accent[3] * 0.25, 1 } or T.panel, on and T.accent or T.border)
    end
    return b
end

local function Columns() return min(16, max(6, (ns.db and ns.db.bagColumns) or 12)) end

local function BuildFrame()
    if frame then return end
    frame = CreateFrame("Frame", "FLAGBagsFrame", UIParent, BT)
    Skin(frame, T.background, T.border)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()
    tinsert(UISpecialFrames, "FLAGBagsFrame")   -- Esc closes it

    local pos = ns.db and ns.db.bagsPosition
    if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 110) end

    -- gold line along the top
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(T.accent))
    line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)

    -- header: drag to move
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() frame:StartMoving() end)
    head:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local p, _, rp, x, y = frame:GetPoint()
        ns.db.bagsPosition = { p, rp, x, y }
    end)

    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetSize(22, 22)
    logo:SetPoint("TOPLEFT", PAD, -10)
    logo:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = Text(head, FS.title, T.accent)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText("FLAG Bags")
    frame.worth = Text(head, FS.small, T.muted)
    frame.worth:SetPoint("LEFT", title, "RIGHT", 10, -1)

    -- header buttons (right to left)
    local close = IconButton(head, "Interface\\Buttons\\UI-StopButton", { "Close" }, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -PAD + 4, -8)
    local cog = IconButton(head, "Interface\\Icons\\Trade_Engineering", { "FLAG Bags settings",
        "Columns, and turn FLAG Bags off to get the game's own bags back." }, function()
        if ns.UI and ns.UI.Show then ns.UI.Show(9) end
    end)
    cog:SetPoint("RIGHT", close, "LEFT", -4, 0)
    frame.keep = IconButton(head, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4", { "Keep / unkeep items",
        "Click, then click items to keep them - they're never posted, sold or disenchanted. Click a kept item again to unkeep it." },
        function() if ns.Overlays and ns.Overlays.SetKeepMode then ns.Overlays.SetKeepMode(not ns.Overlays.IsKeepMode()) end end)
    frame.keep:SetPoint("RIGHT", cog, "LEFT", -4, 0)
    local sort = IconButton(head, "Interface\\Icons\\INV_Pet_Broom", { "Tidy up bags",
        "Lets the game stack and tidy your bags. FLAG's sections stay sorted either way." }, function()
        if C_Container and C_Container.SortBags then C_Container.SortBags() elseif SortBags then SortBags() end
    end)
    sort:SetPoint("RIGHT", frame.keep, "LEFT", -4, 0)

    -- search
    local search = CreateFrame("EditBox", nil, head, BT)
    Skin(search, T.panel, T.border)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", PAD, -36)
    search:SetPoint("TOPRIGHT", -PAD, -36)
    search:SetAutoFocus(false)
    search:SetFont(C.font, FS.normal, "")
    search:SetTextColor(unpack(T.text))
    search:SetTextInsets(24, 8, 0, 0)
    local glass = search:CreateTexture(nil, "OVERLAY")
    glass:SetSize(12, 12); glass:SetPoint("LEFT", 7, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    glass:SetVertexColor(unpack(T.muted))
    local ph = Text(search, FS.normal, T.muted)
    ph:SetPoint("LEFT", 24, 0)
    ph:SetText("Search items or sections...")
    search:SetScript("OnTextChanged", function(self)
        searchText = (self:GetText() or ""):lower()
        ph:SetShown(searchText == "")
        Bags.ApplySearch()
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(T.accent)) end)
    search:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(T.border)) end)
    frame.search = search

    -- the item area
    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", PAD, -HEAD_H - 6)

    -- footer: free space bar + money
    local foot = CreateFrame("Frame", nil, frame)
    foot:SetPoint("BOTTOMLEFT"); foot:SetPoint("BOTTOMRIGHT"); foot:SetHeight(FOOT_H)
    local sep = foot:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(unpack(T.border))
    sep:SetPoint("TOPLEFT", PAD, 0); sep:SetPoint("TOPRIGHT", -PAD, 0); sep:SetHeight(1)
    local barBg = foot:CreateTexture(nil, "ARTWORK")
    barBg:SetColorTexture(unpack(T.panel))
    barBg:SetSize(120, 6)
    barBg:SetPoint("LEFT", PAD, -2)
    frame.bar = foot:CreateTexture(nil, "OVERLAY")
    frame.bar:SetPoint("LEFT", barBg, "LEFT")
    frame.bar:SetHeight(6)
    frame.barBg = barBg
    frame.free = Text(foot, FS.small, T.muted)
    frame.free:SetPoint("LEFT", barBg, "RIGHT", 8, 0)
    frame.money = Text(foot, FS.normal, T.text, "RIGHT")
    frame.money:SetPoint("RIGHT", -PAD, -2)

    frame:SetScript("OnShow", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then PlaySound(SOUNDKIT.IG_BACKPACK_OPEN) end
        Bags.Refresh()
    end)
    frame:SetScript("OnHide", function()
        -- the game's own (hidden) bag windows close too, so Esc and the bag buttons stay in step
        if CloseAllBags then C_Timer.After(0, function() pcall(CloseAllBags) end) end
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE) end
        if ns.Overlays and ns.Overlays.SetKeepMode then ns.Overlays.SetKeepMode(false) end
        frame.search:ClearFocus()
    end)
end

-- ---------------------------------------------------------------------
--  Item buttons: the game's own bag button, one per bag slot
-- ---------------------------------------------------------------------
local function Holder(bag)
    if holders[bag] then return holders[bag] end
    local h = CreateFrame("Frame", nil, content)
    h:SetID(bag)              -- the game's bag button reads its bag from its parent
    h:SetAllPoints(content)
    holders[bag] = h
    return h
end

local function GetButton(bag, slot)
    buttons[bag] = buttons[bag] or {}
    local b = buttons[bag][slot]
    if b then return b end
    local name = format("FLAGBagsItem%d_%d", bag + 10, slot)
    local ok, made = pcall(CreateFrame, "ItemButton", name, Holder(bag), "ContainerFrameItemButtonTemplate")
    if not ok or not made then made = CreateFrame("Button", name, Holder(bag), "ContainerFrameItemButtonTemplate") end
    b = made
    b:SetID(slot)
    if b.SetBagID then pcall(b.SetBagID, b, bag) end
    b.bagID = bag
    b:SetSize(SLOT, SLOT)
    b.fgrFlagBags = true
    buttons[bag][slot] = b
    return b
end

local SetQuality = _G.SetItemButtonQuality

-- Parts of the game's slot art FLAG doesn't use (new-item glow, shop glow,
-- search and context overlays...): switched off, so no stray blue glows.
local GAME_OVERLAYS = { "NewItemTexture", "BattlepayItemTexture", "ExtendedSlot", "ItemContextOverlay",
    "SearchOverlay", "IconOverlay2", "JunkIcon", "IconQuestTexture", "ExtendedOverlay", "ExtendedOverlay2",
    "BagIndicator", "UpgradeIcon", "flash", "ItemSlotBackground" }
local GAME_ANIMS = { "newitemglowAnim", "flashAnim" }
local function QuietGameArt(b)
    for _, k in ipairs(GAME_OVERLAYS) do
        local t = rawget(b, k)
        if type(t) == "table" and t.Hide then t:Hide() end
    end
    for _, k in ipairs(GAME_ANIMS) do
        local a = rawget(b, k)
        if type(a) == "table" and a.Stop then a:Stop() end
    end
end

local function UpdateButton(b, bag, slot, freeCount)
    local info = ns.GetSlotInfo(bag, slot)
    b.info = info and { itemID = info.itemID } or nil    -- tells FLAG's badges which item this is
    b.hasItem = info ~= nil
    SetItemButtonTexture(b, info and info.iconFileID or EMPTY_ICON)
    SetItemButtonCount(b, info and info.stackCount or freeCount or 0)
    if SetQuality then pcall(SetQuality, b, info and info.quality, info and info.hyperlink) end
    if SetItemButtonDesaturated then SetItemButtonDesaturated(b, info and info.isLocked) end
    local icon = rawget(b, "icon") or _G[b:GetName() .. "IconTexture"]
    if type(icon) == "table" and icon.SetVertexColor then icon:SetVertexColor(1, 1, 1, info and 1 or 0.5) end
    QuietGameArt(b)
    local cd = rawget(b, "Cooldown") or _G[b:GetName() .. "Cooldown"]
    if type(cd) ~= "table" then cd = nil end
    if cd and info and C_Container and C_Container.GetContainerItemCooldown and CooldownFrame_Set then
        local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
        pcall(CooldownFrame_Set, cd, start, duration, enable)
    elseif cd then cd:Hide() end
end

-- ---------------------------------------------------------------------
--  Sorting into sections
-- ---------------------------------------------------------------------
-- What one slot is worth (AH after cut, or vendor), nil = not known yet
local function Worth(e)
    if not e then return nil end
    local best
    if e.netAH then best = e.netAH end
    if e.vendorTotal and e.vendorTotal > 0 and (not best or e.vendorTotal > best) then best = e.vendorTotal end
    if not best and e.bound and e.vendorTotal == 0 then best = 0 end   -- bound, vendor won't buy: really worth nothing
    if e.bucket == "DISENCHANT" and e.deValue and (not best or e.deValue > best) then best = e.deValue end
    return best
end

-- item class: 0 consumable, 2 weapon, 4 armour, 5 reagent, 7 trade goods
local function GetItemClass(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    if not f or not itemID then return nil end
    local ok, _, _, _, _, _, classID = pcall(f, itemID)
    return ok and classID or nil
end

local function SectionOf(e, info)
    if not info then return "EMPTY" end
    if e and e.bucket and C.buckets[e.bucket] then return e.bucket end
    if e and e.questNeed then return "QUEST" end
    if e and e.kept then return "KEEP" end
    if e and (e.tool or e.reagent) then return "TOOLS" end
    local classID = GetItemClass(info.itemID)
    if classID == 12 then return "QUEST" end                    -- any quest item, even for a finished quest
    if classID == 13 then return "KEYS" end
    if classID == 2 or classID == 4 then return "GEAR" end
    if classID == 0 then return "CONSUMABLE" end
    if classID == 7 or classID == 5 then return "TRADE" end
    return "OTHER"
end

-- Short money for section headers: 12g / 15s / 34c
local function ShortMoney(c)
    if c >= 10000 then return floor(c / 10000) .. "|cffffd100g|r" end
    if c >= 100 then return floor(c / 100) .. "|cffc7c7cfs|r" end
    return floor(c) .. "|cffeda55fc|r"
end

local HDR_H, BLOCK_GAP, ROW_GAP, MIN_COLS = 20, 14, 8, 3

-- A section's small header: icon, name, count, value - underlined in its colour
local function SectionFrame(i)
    local s = sectionFrames[i]
    if s then return s end
    local def = SECTIONS[i]
    local color, icon = SectionStyle(def.key)
    s = CreateFrame("Button", nil, content)
    s:SetHeight(HDR_H)
    s.line = s:CreateTexture(nil, "ARTWORK")
    s.line:SetColorTexture(color[1], color[2], color[3], 0.55)
    s.line:SetPoint("BOTTOMLEFT", 0, 3); s.line:SetPoint("BOTTOMRIGHT", 0, 3); s.line:SetHeight(1)
    s.hl = s:CreateTexture(nil, "BACKGROUND")
    s.hl:SetAllPoints()
    s.hl:SetColorTexture(color[1], color[2], color[3], 0.12)
    s.hl:Hide()
    local x = 0
    if icon then
        s.icon = s:CreateTexture(nil, "OVERLAY")
        s.icon:SetSize(11, 11)
        s.icon:SetPoint("LEFT", 0, 2)
        s.icon:SetTexture(icon)
        x = 14
    end
    s.label = Text(s, FS.small + 1, { color[1], color[2], color[3], 1 })
    s.label:SetPoint("LEFT", x, 2)
    s.count = Text(s, FS.small, T.muted)
    s.count:SetPoint("LEFT", s.label, "RIGHT", 4, 0)
    s.value = Text(s, FS.small, T.text, "RIGHT")
    s.value:SetPoint("RIGHT", 0, 2)
    s:SetScript("OnClick", function()
        ns.db.bagsFolded = ns.db.bagsFolded or {}
        ns.db.bagsFolded[def.key] = not ns.db.bagsFolded[def.key] or nil
        Bags.Refresh()
    end)
    s:SetScript("OnEnter", function(self)
        self.hl:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(def.label, color[1], color[2], color[3])
        GameTooltip:AddLine(def.hint, 1, 1, 1, true)
        if self.full then GameTooltip:AddLine("Worth " .. self.full, 1, 0.82, 0.25) end
        GameTooltip:AddLine((ns.db.bagsFolded or {})[def.key] and "Click to show" or "Click to fold", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    sectionFrames[i] = s
    return s
end

-- Items of one section, best first
local function SortItems(list)
    table.sort(list, function(a, b)
        local wa, wb = a.worth or -1, b.worth or -1
        if wa ~= wb then return wa > wb end
        if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
end

-- ---------------------------------------------------------------------
--  Layout + refresh
--  Sections are blocks packed side by side, left to right, like words in a
--  line: small sections share a row, big ones take the full width. All empty
--  slots fold into one "Free" slot (drop an item on it to put it in a free slot).
-- ---------------------------------------------------------------------
local refreshQueued = false
function Bags.Refresh()
    if not (frame and frame:IsShown()) then return end
    local cols = Columns()
    local width = cols * SLOT + (cols - 1) * GAP

    -- every slot, sorted into its section
    local groups, total, unknown, used, slots = {}, 0, 0, 0, 0
    for _, bag in ipairs(BagList()) do
        local n = GetNumSlots(bag) or 0      -- zero-ok: no bag in that bag slot
        for slot = 1, n do
            slots = slots + 1
            local info = ns.GetSlotInfo(bag, slot)
            local e = info and ns.results[ns.Key(bag, slot)]
            if e and e.itemID ~= info.itemID then e = nil end   -- scan not caught up yet
            local key = SectionOf(e, info)
            local w = (key ~= "EMPTY") and Worth(e) or nil
            if info then
                used = used + 1
                if w then total = total + w elseif C.buckets[key] then unknown = unknown + 1 end
            end
            groups[key] = groups[key] or {}
            local list = groups[key]
            list[#list + 1] = { bag = bag, slot = slot, worth = w, name = e and e.name, info = info }
        end
    end
    local free = slots - used

    -- hide every button first; shown ones are placed below
    for _, perBag in pairs(buttons) do for _, b in pairs(perBag) do b:Hide() end end

    local folded = ns.db.bagsFolded or {}
    -- shelves: rows of blocks. A block goes on the first shelf with room for it
    -- (and not taller than that shelf), else on a new shelf at the bottom.
    local shelves = {}
    local function Place(bw, bh)
        for n, sh in ipairs(shelves) do
            local last = (n == #shelves)
            if sh.x + bw <= width and (bh <= sh.h or last) then
                local px = sh.x
                sh.x = sh.x + bw + BLOCK_GAP
                if last then sh.h = max(sh.h, bh) end
                return px, sh.y
            end
        end
        local prev = shelves[#shelves]
        local sy = prev and (prev.y + prev.h + ROW_GAP) or 0
        shelves[#shelves + 1] = { y = sy, h = bh, x = bw + BLOCK_GAP }
        return 0, sy
    end
    for i, def in ipairs(SECTIONS) do
        local list = groups[def.key]
        local s = SectionFrame(i)
        if list and #list > 0 then
            if def.key ~= "EMPTY" then SortItems(list) end
            local isFolded = folded[def.key]
            local shownItems = (def.key == "EMPTY") and 1 or #list     -- empty slots: one "Free" slot
            local bc = max(MIN_COLS, min(cols, shownItems))
            local bw = bc * SLOT + (bc - 1) * GAP
            local rows = isFolded and 0 or math.ceil(shownItems / bc)
            local bh = HDR_H + rows * (SLOT + GAP)

            local x, y = Place(bw, bh)

            local sum, missing = 0, 0
            for _, it in ipairs(list) do if it.worth then sum = sum + it.worth elseif it.info then missing = missing + 1 end end
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
            s:SetWidth(bw)
            s.label:SetText(def.short or def.label)
            s.count:SetText(def.key == "EMPTY" and free or #list)
            if def.key == "EMPTY" or (sum == 0 and missing == 0) then s.value:SetText(""); s.full = nil
            elseif sum == 0 then s.value:SetText("|cff8c94a3?|r"); s.full = "not known yet (no price data)"
            else
                s.value:SetText(ShortMoney(sum) .. (missing > 0 and "+" or ""))
                s.full = ns.Money(sum) .. (missing > 0 and " (+ items with no price yet)" or "")
            end
            s:SetAlpha(isFolded and 0.75 or 1)
            s:Show()

            if not isFolded then
                for n = 1, shownItems do
                    local it = list[n]
                    local b = GetButton(it.bag, it.slot)
                    local col, row = (n - 1) % bc, floor((n - 1) / bc)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", content, "TOPLEFT", x + col * (SLOT + GAP), -(y + HDR_H + row * (SLOT + GAP)))
                    b.fgrFree = def.key == "EMPTY" and free or nil
                    UpdateButton(b, it.bag, it.slot, b.fgrFree)
                    b:Show()
                end
            end

        else
            s:Hide()
        end
    end
    local lastShelf = shelves[#shelves]
    local y = lastShelf and (lastShelf.y + lastShelf.h) or 0

    content:SetSize(width, max(1, y))
    local h = HEAD_H + 6 + y + FOOT_H
    frame:SetSize(width + PAD * 2, h)
    -- (10) never taller than the screen: shrink the whole window to fit
    local screenH = (UIParent:GetHeight() or 768) * 0.92
    frame:SetScale(h > screenH and screenH / h or 1)
    frame.laidOut = true

    -- header + footer numbers
    frame.worth:SetText(total > 0 and ("worth " .. ns.Money(total, true) .. (unknown > 0 and " +" or "")) or "")
    local pct = slots > 0 and used / slots or 0
    frame.bar:SetWidth(max(1, 120 * pct))
    local barColor = pct > 0.9 and T.negative or (pct > 0.75 and T.accent or T.positive)
    frame.bar:SetColorTexture(barColor[1], barColor[2], barColor[3], 1)
    frame.free:SetText(format("%d free of %d", free, slots))
    frame.money:SetText(GetCoinTextureString and GetCoinTextureString(GetMoney()) or ns.Money(GetMoney()))
    frame.keep:SetOn(ns.Overlays and ns.Overlays.IsKeepMode and ns.Overlays.IsKeepMode())
    Bags.ApplySearch()
end

-- Many events at once (looting a stack): one refresh a moment later.
-- While the mouse is over the window, slots never move: they only redraw in
-- place (a fast second right-click at a vendor can't hit an item that slid
-- under the cursor). The re-sort happens once the mouse leaves.
local layoutWaiting = false
local function RedrawInPlace()
    for bag, perBag in pairs(buttons) do
        for slot, b in pairs(perBag) do
            if b:IsShown() then UpdateButton(b, bag, slot, rawget(b, "fgrFree")) end
        end
    end
end
local function WaitForMouseLeave()
    if layoutWaiting then return end
    layoutWaiting = true
    local function Check()
        if not (frame and frame:IsShown()) then layoutWaiting = false; return end
        if frame:IsMouseOver() then C_Timer.After(0.25, Check); return end
        layoutWaiting = false
        Bags.Refresh()
    end
    C_Timer.After(0.25, Check)
end
function Bags.RequestRefresh()
    if refreshQueued or not (frame and frame:IsShown()) then return end
    refreshQueued = true
    C_Timer.After(0.05, function()
        refreshQueued = false
        if frame and frame.laidOut and frame:IsMouseOver() then
            RedrawInPlace()
            WaitForMouseLeave()
        else
            Bags.Refresh()
        end
    end)
end

function Bags.UpdateCooldowns()
    if not (frame and frame:IsShown()) or not (C_Container and C_Container.GetContainerItemCooldown and CooldownFrame_Set) then return end
    for bag, perBag in pairs(buttons) do
        for slot, b in pairs(perBag) do
            local cd = b:IsShown() and (rawget(b, "Cooldown") or _G[b:GetName() .. "Cooldown"])
            if type(cd) == "table" and ns.GetSlotInfo(bag, slot) then
                local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
                pcall(CooldownFrame_Set, cd, start, duration, enable)
            end
        end
    end
end

-- Search: dim what doesn't match (name, or a section name like "vendor")
function Bags.ApplySearch()
    if not frame then return end
    local q = searchText
    for i, def in ipairs(SECTIONS) do
        local s = sectionFrames[i]
        if s then s:SetAlpha((q == "" or def.label:lower():find(q, 1, true)) and 1 or 0.55) end
    end
    for bag, perBag in pairs(buttons) do
        for slot, b in pairs(perBag) do
            if b:IsShown() then
                local match = true
                if q ~= "" then
                    local info = ns.GetSlotInfo(bag, slot)
                    local e = info and ns.results[ns.Key(bag, slot)]
                    local name = (e and e.name) or (info and info.hyperlink and info.hyperlink:match("%[(.-)%]")) or ""
                    local section
                    for _, def in ipairs(SECTIONS) do if def.key == SectionOf(e, info) then section = def.label end end
                    match = name:lower():find(q, 1, true) ~= nil or (section and section:lower():find(q, 1, true) ~= nil) or false
                end
                b:SetAlpha(match and 1 or 0.2)
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  Taking over from the game's bags
-- ---------------------------------------------------------------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
local LAST_BAG = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
local function IsPlayerBag(id) return type(id) == "number" and id >= 0 and id <= LAST_BAG end

-- The game puts each bag it opens into the first free ContainerFrameN. Only
-- frames showing one of YOUR bags are hidden; bank bags still open normally.
local function PlaceNumberedFrame(f)
    if InCombatLockdown and InCombatLockdown() then return end
    local mine = active and IsPlayerBag(f:GetID())
    local want = mine and hiddenParent or UIParent
    if f:GetParent() ~= want then f:SetParent(want) end
end
local numberedHooked = false
local function HookNumberedFrames()
    if numberedHooked then return end
    numberedHooked = true
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then f:HookScript("OnShow", PlaceNumberedFrame) end
    end
end
local function PlaceGameFrames()
    if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(active and hiddenParent or UIParent) end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then
            if active and IsPlayerBag(f:GetID()) and f:IsShown() then f:SetParent(hiddenParent)
            elseif f:GetParent() == hiddenParent then f:SetParent(UIParent) end
        end
    end
end

local pendingApply = false
function Bags.Apply()
    if InCombatLockdown and InCombatLockdown() then pendingApply = true; return end
    pendingApply = false
    local want = Bags.WantOn()
    if want == active then return end
    active = want
    if want then BuildFrame(); HookNumberedFrames() end
    PlaceGameFrames()
    if not want and frame then frame:Hide() end
end
function Bags.IsActive() return active end

-- Every way the game opens or closes bags. Several fire for one key press
-- (B = ToggleAllBags, which itself opens or closes bags), so they are
-- collected for one moment: a toggle wins over open / close.
local want, wantQueued = nil, false
local function Resolve()
    wantQueued = false
    local w = want; want = nil
    if not active or not frame then return end
    if w == "toggle" then frame:SetShown(not frame:IsShown())
    elseif w == "open" then frame:Show()
    elseif w == "close" then frame:Hide() end
end
local function Want(action)
    if not active then return end
    if action == "toggle" or want == nil then want = action end
    if not wantQueued then wantQueued = true; C_Timer.After(0, Resolve) end
end
local function Hook(name, action, onlyMyBags)
    if type(_G[name]) ~= "function" then return end
    hooksecurefunc(name, function(id)
        if onlyMyBags and not IsPlayerBag(id) then return end   -- a bank bag: the game handles it
        Want(action)
    end)
end
Hook("ToggleAllBags", "toggle")
Hook("ToggleBackpack", "toggle")
Hook("ToggleBag", "toggle", true)
Hook("OpenAllBags", "open")
Hook("OpenBackpack", "open")
Hook("CloseAllBags", "close")
Hook("CloseBackpack", "close")

function Bags.Toggle()
    if not active then return false end
    Want("toggle")
    return true
end

-- /flag bags: on / off (remembered; "auto" = on unless another bag addon is loaded)
function Bags.SetEnabled(on)
    ns.db.flagBags = on
    Bags.Apply()
    if pendingApply then ns.Print("FLAG Bags will switch " .. (on and "on" or "off") .. " when combat ends."); return end
    if on == true and OtherBagAddon() then
        ns.Print("FLAG Bags is on. " .. OtherBagAddon() .. " is also loaded - turn one of them off so you don't get two bag windows.")
    end
    ns.Print(active and "FLAG Bags on - press B to open them." or "FLAG Bags off - the game's own bags are back.")
end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "BAG_CONTAINER_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then Bags.Apply() end
        return
    end
    if event == "BAG_UPDATE_COOLDOWN" then Bags.UpdateCooldowns(); return end
    Bags.RequestRefresh()
end)

ns.On("READY", function()
    -- the automatic choice is never saved: install a bag addon later and FLAG Bags steps aside
    if ns.db.bagColumns == 10 then ns.db.bagColumns = 12 end   -- the first test build's default
    Bags.Apply()
end)
ns.On("SCAN_DONE", Bags.RequestRefresh)
ns.On("SETTINGS_CHANGED", function() Bags.Apply(); Bags.RequestRefresh() end)
