-- =====================================================================
--  FLAG - Bags.lua
--  FLAG Bags and FLAG Bank: your bags and your bank in one window each,
--  sorted by what to do with each item.
--
--  Groups: Upgrades, Quest, your class's supplies (Soul Shards, Ammo,
--  Poisons, reagents), Sell (AH, disenchant, vendor - with their gold value)
--  Gear (by slot, head to weapons) and Everything else. All empty slots fold into one free slot. Click a
--  group's name to fold it. At the banker, FLAG Bank opens next to your bags.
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
    { key = "UPGRADE", label = "Upgrades",        hint = "Better for your spec - never sold" },
    { key = "QUEST",   label = "Quest",           hint = "Quest items - and items your active quests still need. A skull: no quest needs it any more - its quests are finished, or no quest in your log uses it (left over from a quest you dropped). Safe to destroy; hover it for which quest it was for." },
    { key = "CLASS",   label = "Class reagents",  hint = "What your class's spells use - always kept" },   -- renamed per class below
    { key = "SELL",    label = "Sell",            hint = "Post on the AH, disenchant or vendor - each item's marker says which (AH, HOT, SELL, DE, VEND). Gear to sell is in Gear." },
    { key = "GEAR",    label = "Gear",            hint = "All your armour and weapons (except upgrades), by slot: head first, then down to weapons. Gear to sell keeps its marker (AH, DE, VEND...). Gear kept for your second spec is here too." },
    { key = "OTHER",   label = "Everything else", hint = "Consumables, trade goods, tools, keys and kept items. The last slot is a free slot: drop an item on it." },
}
-- the detailed kind of an item: which group it joins, its order inside the
-- group, and words the search box finds it by
local KINDS = {
    UPGRADE    = { "UPGRADE", 1,  "upgrade" },
    QUEST      = { "QUEST",   2,  "quest" },
    QUEST_DONE = { "QUEST",   3,  "quest done finished toss destroy delete not needed unused junk" },
    CLASS      = { "CLASS",   2,  "class reagents soul shards ammo arrows bullets poisons" },
    POST_AH    = { "SELL",    3,  "post auction ah sell" },
    HOLD_TREND = { "SELL",    4,  "trending hot sell" },
    BANK_ALERT = { "SELL",    5,  "sell soon bank" },
    DISENCHANT = { "SELL",    6,  "disenchant de sell" },
    VENDOR     = { "SELL",    7,  "vendor junk sell" },
    LEARN      = { "OTHER",   7,  "learn recipe plans pattern formula" },
    GEAR       = { "GEAR",    8,  "gear armor armour weapon" },
    GEAR_SELL  = { "GEAR",    8,  "gear armor armour weapon sell vendor junk disenchant de post auction ah" },
    CONSUMABLE = { "OTHER",   9,  "consumables food drink potion" },
    TRADE      = { "OTHER",   10, "trade goods materials" },
    TOOLS      = { "OTHER",   11, "tools reagents" },
    KEYS       = { "OTHER",   12, "keys" },
    KEEP       = { "OTHER",   13, "kept keep" },
    OTHER      = { "OTHER",   14, "misc" },
}
local OTHER_COLOR = { 0.62, 0.66, 0.74 }
local GEAR_COLOR = { 0.55, 0.75, 1.00 }
local EMPTY_COLOR = { 0.40, 0.43, 0.50 }

local function SectionStyle(key)
    if key == "SELL" then return C.buckets.POST_AH.color, nil end
    local b = C.buckets[key] or (C.markers and C.markers[key])
    if b then return b.color, nil end
    if key == "EMPTY" then return EMPTY_COLOR, nil end
    if key == "GEAR" then return GEAR_COLOR, nil end
    return OTHER_COLOR, nil
end

-- ---------------------------------------------------------------------
--  Your settings: look, layout and your own groups (Customize panel,
--  BagsPanel.lua). Saved for your account (ns.db.bagStyle / bagGroups).
-- ---------------------------------------------------------------------
local STYLE_DEFAULT = { opacity = 95, edges = "thin", scale = 100, icon = 37, gap = 4, sort = "value", oneBag = false }
local function St(k)
    local s = ns.db and ns.db.bagStyle
    local v = s and s[k]
    if v == nil then v = STYLE_DEFAULT[k] end
    return v
end
Bags.StyleDefault = STYLE_DEFAULT
function Bags.Style(k) return St(k) end
function Bags.SetStyle(k, v)
    ns.db.bagStyle = ns.db.bagStyle or {}
    ns.db.bagStyle[k] = v
    if Bags.Restyle then Bags.Restyle() end
end

local groupCache            -- your groups read once (see GroupCache below)

-- your groups: { order = { keys }, hidden = { key = true }, custom = { [id] = { name, items = { [itemID] = true }, rule } }, nextId }
local function GroupsDB()
    ns.db.bagGroups = ns.db.bagGroups or {}
    local g = ns.db.bagGroups
    g.custom = g.custom or {}
    g.hidden = g.hidden or {}
    g.nextId = g.nextId or 1
    return g
end
Bags.GroupsDB = GroupsDB
local CUSTOM_COLORS = { { 0.95, 0.55, 0.85 }, { 0.45, 0.85, 0.80 }, { 0.95, 0.75, 0.35 }, { 0.65, 0.60, 1.00 },
                        { 0.55, 0.90, 0.45 }, { 1.00, 0.55, 0.45 }, { 0.80, 0.80, 0.55 }, { 0.50, 0.75, 1.00 } }
-- shown on top only while your bags are almost full (5 or fewer free slots)
local TOSS_SECTION = { key = "TOSS", label = "Toss first", color = { 1.00, 0.38, 0.30 },
    hint = "Your bags are almost full: your 5 least valuable items, cheapest first (never upgrades, kept, quest-needed or soulbound gear). Destroy or sell one to make room. This group goes away once more than 5 slots are free." }
local TOSS_AT = 5
local ALL_SECTION = { key = "ALL", label = "Bags", hint = "All your items in one group (one-bag view). Customize (gear button) to turn groups back on." }

-- The groups shown, in your order: FLAG's own plus yours. Yours start just
-- before Everything else; a group you hide sends its items to Everything else.
local function CurrentSections()
    local g = GroupsDB()
    local byKey, defaults = {}, {}
    for _, d in ipairs(SECTIONS) do byKey[d.key] = d end
    local ids = {}
    for id in pairs(g.custom) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local c = g.custom[id]
        byKey["C" .. id] = { key = "C" .. id, label = c.name or ("Group " .. id), custom = id,
            color = CUSTOM_COLORS[(id - 1) % #CUSTOM_COLORS + 1],
            hint = "Your own group. Drag an item onto this name to add it; drag it onto another group's name to move it out." }
    end
    for _, d in ipairs(SECTIONS) do
        if d.key == "OTHER" then for _, id in ipairs(ids) do defaults[#defaults + 1] = "C" .. id end end
        defaults[#defaults + 1] = d.key
    end
    local list, seen = {}, {}
    for _, k in ipairs(g.order or {}) do
        if byKey[k] and not seen[k] then list[#list + 1] = byKey[k]; seen[k] = true end
    end
    -- groups not in your saved order yet (new ones): at their default place
    for i, k in ipairs(defaults) do
        if not seen[k] then
            seen[k] = true
            local before                                   -- the next default group already placed
            for j = i + 1, #defaults do if seen[defaults[j]] then before = defaults[j]; break end end
            local at = #list + 1
            if before then for n, d in ipairs(list) do if d.key == before then at = n; break end end end
            table.insert(list, at, byKey[k])
        end
    end
    return list
end
Bags.CurrentSections = CurrentSections

-- Your own group for an item: one you dropped it into, else the first whose
-- rule ("potion, elixir": words in the name) matches. nil = FLAG decides.
-- Looked up for every slot on every refresh and search, so the groups are
-- read once into a cache (rebuilt at each refresh and after every change).
local function GroupCache()
    if groupCache then return groupCache end
    local c = { items = {}, rules = {} }
    local g = ns.db and ns.db.bagGroups
    if g and g.custom then
        local ids = {}
        for id in pairs(g.custom) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local cg = g.custom[id]
            for itemID in pairs(cg.items or {}) do if not c.items[itemID] then c.items[itemID] = "C" .. id end end
            local words = {}
            for word in (cg.rule or ""):gmatch("[^,]+") do
                word = word:lower():match("^%s*(.-)%s*$")
                if word ~= "" then words[#words + 1] = word end
            end
            if #words > 0 then c.rules[#c.rules + 1] = { key = "C" .. id, words = words } end
        end
    end
    groupCache = c
    return c
end
function Bags.InvalidateGroups() groupCache = nil end
local function CustomGroupOf(itemID, name)
    if not itemID then return nil end
    local c = GroupCache()
    if c.items[itemID] then return c.items[itemID] end
    local lname = name and name:lower()
    if lname then
        for _, r in ipairs(c.rules) do
            for _, w in ipairs(r.words) do if lname:find(w, 1, true) then return r.key end end
        end
    end
end
Bags.CustomGroupOf = CustomGroupOf

-- Put an item in one of your groups (key "C<id>"), or back to FLAG's choice (nil)
function Bags.AssignItem(itemID, key)
    if not itemID then return end
    groupCache = nil
    local g = GroupsDB()
    for _, c in pairs(g.custom) do if c.items then c.items[itemID] = nil end end
    local id = key and tonumber(tostring(key):match("^C(%d+)$"))
    if id and g.custom[id] then
        g.custom[id].items = g.custom[id].items or {}
        g.custom[id].items[itemID] = true
    end
    if Bags.Refresh then Bags.Refresh() end
end

function Bags.NewGroup(name, itemID)
    groupCache = nil
    local g = GroupsDB()
    local id = g.nextId
    g.nextId = id + 1
    g.custom[id] = { name = (name and name ~= "") and name or ("My group " .. id), items = {}, rule = "" }
    if itemID then g.custom[id].items[itemID] = true end
    if Bags.Refresh then Bags.Refresh() end
    return id
end
function Bags.DeleteGroup(id)
    groupCache = nil
    local g = GroupsDB()
    g.custom[id] = nil
    g.hidden["C" .. id] = nil
    if g.order then for i = #g.order, 1, -1 do if g.order[i] == "C" .. id then table.remove(g.order, i) end end end
    if Bags.Refresh then Bags.Refresh() end
end
-- move a group up (-1) or down (+1) in your order
function Bags.MoveGroup(key, dir)
    local g = GroupsDB()
    local order = {}
    for _, d in ipairs(CurrentSections()) do order[#order + 1] = d.key end
    for i, k in ipairs(order) do
        if k == key then
            local j = i + dir
            if j >= 1 and j <= #order then order[i], order[j] = order[j], order[i] end
            break
        end
    end
    g.order = order
    if Bags.Refresh then Bags.Refresh() end
end
function Bags.SetHidden(key, hidden)
    if key == "OTHER" then return end            -- Everything else is where hidden groups' items go
    GroupsDB().hidden[key] = hidden and true or nil
    if Bags.Refresh then Bags.Refresh() end
end
-- back to the normal look and layout (your groups stay)
function Bags.ResetLook()
    ns.db.bagStyle = nil
    ns.db.bagColumns = nil
    if Bags.Restyle then Bags.Restyle() end
end
-- your groups' order and hidden groups back to normal (your own groups stay)
function Bags.ResetOrder()
    local g = GroupsDB()
    g.order, g.hidden = nil, {}
    if Bags.Refresh then Bags.Refresh() end
end

-- Bags shown: backpack + equipped bags (+ the reagent bag where the game has one)
local function BagList()
    return ns.PlayerBags()     -- 0-4, plus bag 5 only when it's yours (see Core.lua)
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
--  Slots: what each one shows, and which group it joins
-- ---------------------------------------------------------------------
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

-- the game's cooldown countdown ("45m") is drawn big enough to cover half
-- the icon: FLAG Bags uses a small outlined font for it
local cdFont = CreateFont and CreateFont("FLAGBagsCooldownFont")
if cdFont then cdFont:SetFont(STANDARD_TEXT_FONT or C.font, 11, "OUTLINE") end
-- item level in the bottom-left corner of armour and weapons (Settings >
-- Display > Item level on gear); the stack count keeps the bottom right
local function ItemLevelOf(info)
    if not (info and info.hyperlink) then return nil end
    local classID = select(12, ns.GetItemInfo(info.hyperlink))
    if classID ~= 2 and classID ~= 4 then return nil end
    local lvl
    if C_Item and C_Item.GetDetailedItemLevelInfo then
        local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, info.hyperlink)
        if ok and type(l) == "number" then lvl = l end
    end
    lvl = lvl or select(4, ns.GetItemInfo(info.hyperlink))
    if type(lvl) ~= "number" or lvl <= 1 then return nil end
    return lvl
end
Bags.ItemLevelOf = ItemLevelOf
local function UpdateButton(b, bag, slot, freeCount)
    local info = ns.GetSlotInfo(bag, slot)
    -- Only FLAG's own fields on the game's button (fgr...): a field the game's
    -- click code reads, set by an addon, makes the game block using the item.
    b.fgrItemID = info and info.itemID or nil    -- tells FLAG's badges which item this is
    SetItemButtonTexture(b, info and info.iconFileID or EMPTY_ICON)
    SetItemButtonCount(b, info and info.stackCount or freeCount or 0)
    if SetQuality then pcall(SetQuality, b, info and info.quality, info and info.hyperlink) end
    if SetItemButtonDesaturated then SetItemButtonDesaturated(b, info and info.isLocked) end
    local icon = rawget(b, "icon") or _G[b:GetName() .. "IconTexture"]
    if type(icon) == "table" and icon.SetVertexColor then icon:SetVertexColor(1, 1, 1, info and 1 or 0.5) end
    QuietGameArt(b)
    -- item level (gear only)
    local lvl = ns.db and ns.db.bagItemLevel ~= false and ItemLevelOf(info) or nil
    local il = rawget(b, "fgrIlvl")
    if lvl and not il then
        il = b:CreateFontString(nil, "OVERLAY")
        il:SetFont(STANDARD_TEXT_FONT or C.font, 10, "OUTLINE")
        il:SetPoint("BOTTOMLEFT", 3, 3)
        b.fgrIlvl = il
    end
    if il then
        il:SetText(lvl and tostring(lvl) or "")
        local qc = lvl and info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
        if qc and qc.r then il:SetTextColor(qc.r, qc.g, qc.b) else il:SetTextColor(1, 1, 1) end
        il:SetShown(lvl ~= nil)
    end
    local cd = rawget(b, "Cooldown") or _G[b:GetName() .. "Cooldown"]
    if type(cd) ~= "table" then cd = nil end
    if cd and cdFont and not rawget(b, "fgrCdFont") and cd.SetCountdownFont then
        b.fgrCdFont = true
        pcall(cd.SetCountdownFont, cd, "FLAGBagsCooldownFont")
    end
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

-- Your class's own supplies get their own group, named for the class
local MY_CLASS = select(2, UnitClass("player"))
local CLASS_GROUP = {
    WARLOCK = { label = "Soul Shards", hint = "Soul Shards and Warlock reagents. All your shards show as one slot with the total.", low = 3 },
    HUNTER  = { label = "Ammo",        hint = "Arrows, bullets and your class reagents. Red count = under 200 shots left.", low = 200 },
    ROGUE   = { label = "Poisons",     hint = "Poisons and Rogue reagents (Flash Powder, Blinding Powder) - always kept" },
}
local SOUL_SHARD = 6265
local function IsClassItem(e, info, classID)
    if e and e.reagent then return true end
    if MY_CLASS == "WARLOCK" and info.itemID == SOUL_SHARD then return true end
    if MY_CLASS == "HUNTER" and classID == 6 then return true end                  -- projectiles
    if MY_CLASS == "ROGUE" then
        local name = (e and e.name) or (info.hyperlink and info.hyperlink:match("%[(.-)%]")) or ""
        if name:find("Poison", 1, true) then return true end
    end
    return false
end

local SELL_BUCKETS = { POST_AH = true, HOLD_TREND = true, BANK_ALERT = true, DISENCHANT = true, VENDOR = true }
local function SectionOf(e, info)
    if not info then return "EMPTY" end
    if e and e.bucket and C.buckets[e.bucket] then
        -- armour and weapons to sell join the Gear group (their marker still says AH / DE / VEND)
        if SELL_BUCKETS[e.bucket] then
            local classID = GetItemClass(info.itemID)
            if classID == 2 or classID == 4 then return "GEAR_SELL" end
        end
        return e.bucket
    end
    if e and (e.questNeed or e.startsQuest or e.questTool) then return "QUEST" end
    if e and e.questDone then return "QUEST_DONE" end
    if e and e.learn then return "LEARN" end
    local classID = GetItemClass(info.itemID)
    if e and e.kept then return (classID == 2 or classID == 4) and "GEAR" or "KEEP" end
    if IsClassItem(e, info, classID) then return "CLASS" end
    if e and e.tool then return "TOOLS" end
    if classID == 12 then return "QUEST" end                    -- any quest item, even for a finished quest
    if classID == 13 then return "KEYS" end
    if classID == 2 or classID == 4 then return "GEAR" end
    if classID == 0 then return "CONSUMABLE" end
    if classID == 7 or classID == 5 then return "TRADE" end
    return "OTHER"
end

-- Gear group order: the character sheet's slots, head down to weapons
local GEAR_ORDER = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 4, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
    INVTYPE_BODY = 6, INVTYPE_TABARD = 7, INVTYPE_WRIST = 8, INVTYPE_HAND = 9, INVTYPE_WAIST = 10, INVTYPE_LEGS = 11,
    INVTYPE_FEET = 12, INVTYPE_FINGER = 13, INVTYPE_TRINKET = 14, INVTYPE_2HWEAPON = 15, INVTYPE_WEAPON = 16,
    INVTYPE_WEAPONMAINHAND = 17, INVTYPE_WEAPONOFFHAND = 18, INVTYPE_SHIELD = 19, INVTYPE_HOLDABLE = 20,
    INVTYPE_RANGED = 21, INVTYPE_RANGEDRIGHT = 21, INVTYPE_THROWN = 22, INVTYPE_RELIC = 23,
}
local function GearOrder(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    if not f or not itemID then return 99 end
    local ok, _, _, _, equipLoc = pcall(f, itemID)
    return ok and GEAR_ORDER[equipLoc] or 99      -- not wearable (or not known yet): last
end

-- Short money for section headers: 12g / 15s / 34c
local function ShortMoney(c)
    if c >= 10000 then return floor(c / 10000) .. "|cffffd100g|r" end
    if c >= 100 then return floor(c / 100) .. "|cffc7c7cfs|r" end
    return floor(c) .. "|cffeda55fc|r"
end

-- ---------------------------------------------------------------------
--  Currencies: every one you have, in a row above FLAG Bags' footer
-- ---------------------------------------------------------------------
-- The game's currency list only lists what's under an open header, so FLAG
-- remembers each currency it has seen (by ID) and reads those by ID - a
-- header you close later doesn't hide them. FLAG never opens or closes
-- headers itself (that would fight your Currency tab).
local CUR_LINE = 20
local function CurrencyIDs()
    ns.db.currencyIDs = ns.db.currencyIDs or {}
    return ns.db.currencyIDs
end
local function ReadCurrencies()
    local CI = C_CurrencyInfo
    if not (CI and CI.GetCurrencyListSize and CI.GetCurrencyListInfo) then return {} end
    local known = CurrencyIDs()
    local seen = {}
    for _, id in ipairs(known) do seen[id] = true end
    local okN, n = pcall(CI.GetCurrencyListSize)
    for i = 1, (okN and type(n) == "number" and min(n, 400) or 0) do   -- zero-ok: no list from the game = nothing to read
        local ok, info = pcall(CI.GetCurrencyListInfo, i)
        if ok and type(info) == "table" and not info.isHeader then
            local id = info.currencyID
            if not id and CI.GetCurrencyListLink and CI.GetCurrencyIDFromLink then
                local okL, link = pcall(CI.GetCurrencyListLink, i)
                if okL and link then id = CI.GetCurrencyIDFromLink(link) end
            end
            if type(id) == "number" and not seen[id] then seen[id] = true; known[#known + 1] = id end
        end
    end
    local list = {}
    for _, id in ipairs(known) do
        local ok, info = pcall(CI.GetCurrencyInfo, id)
        -- only what you really have (an unknown amount is never shown as 0)
        if ok and type(info) == "table" and info.quantity and info.quantity > 0 and not info.isTypeUnused then
            list[#list + 1] = { id = id, name = info.name, qty = info.quantity, icon = info.iconFileID }
        end
    end
    return list
end
Bags.ReadCurrencies = ReadCurrencies   -- (tests)

local function NewCurrencyCell(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(CUR_LINE - 4)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(14, 14)
    c.icon:SetPoint("LEFT")
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.text = c:CreateFontString(nil, "OVERLAY")
    c.text:SetFont(C.font, FS.small, "")
    c.text:SetTextColor(unpack(T.text))
    c.text:SetPoint("LEFT", c.icon, "RIGHT", 4, 0)
    c:SetScript("OnEnter", function(self)
        local cur = self.cur
        if not cur then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local ok = GameTooltip.SetCurrencyByID and pcall(GameTooltip.SetCurrencyByID, GameTooltip, cur.id)
        if not ok then
            GameTooltip:AddLine(cur.name or "Currency")
            GameTooltip:AddLine(tostring(cur.qty), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return c
end

local HDR_H, BLOCK_GAP, ROW_GAP, MIN_COLS = 20, 14, 8, 3
local SUB_H = 15   -- a Sell sub-heading (Auction house / Disenchant / Vendor)
-- Quiet markers (default): the Sell group is split by what to do with each
-- item, so the slots themselves only need to show their rarity
local SELL_SUBS = {
    { label = "Auction house", kinds = { POST_AH = true, HOLD_TREND = true, BANK_ALERT = true } },
    { label = "Disenchant",    kinds = { DISENCHANT = true } },
    { label = "Vendor",        kinds = { VENDOR = true } },
}
local function QuietMarkers() return not (ns.db and ns.db.boldMarkers) end

-- Items of one section. Sort (Customize): "value" = FLAG's order (kind,
-- then most gold first), "name" = A to Z, "quality" = best quality first.
-- Items that begin a quest always come first, the free slot always last.
local function SortItems(list, mode)
    table.sort(list, function(a, b)
        if (a.isFree or false) ~= (b.isFree or false) then return not a.isFree end
        if ((a.rank or 99) == 0) ~= ((b.rank or 99) == 0) then return (a.rank or 99) == 0 end
        if mode == "name" or mode == "quality" then
            if mode == "quality" then
                local qa, qb = a.info and a.info.quality or -1, b.info and b.info.quality or -1
                if qa ~= qb then return qa > qb end
            end
            local na, nb = a.name or (a.info and a.info.hyperlink and a.info.hyperlink:match("%[(.-)%]")) or "",
                           b.name or (b.info and b.info.hyperlink and b.info.hyperlink:match("%[(.-)%]")) or ""
            if na ~= nb then return na < nb end
            if a.bag ~= b.bag then return a.bag < b.bag end
            return a.slot < b.slot
        end
        if (a.rank or 99) ~= (b.rank or 99) then return (a.rank or 99) < (b.rank or 99) end
        local wa, wb = a.worth or -1, b.worth or -1
        if wa ~= wb then return wa > wb end
        if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
end

-- ---------------------------------------------------------------------
--  Shared look
-- ---------------------------------------------------------------------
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
        Skin(self, on and { T.accent[1] * 0.4, T.accent[2] * 0.4, T.accent[3] * 0.4, 1 } or T.panel, on and T.accent or T.border)
    end
    return b
end

local function Columns() return min(16, max(6, (ns.db and ns.db.bagColumns) or 12)) end

-- ---------------------------------------------------------------------
--  A view: one FLAG window over a list of bags (your bags, or your bank).
--  Both use the same groups, layout, search, keep mode and free slot.
-- ---------------------------------------------------------------------
local View = {}
View.__index = View
local views = {}

local function NewView(cfg)
    local v = setmetatable({ cfg = cfg, sectionFrames = {}, holders = {}, buttons = {}, searchText = "" }, View)
    views[#views + 1] = v
    return v
end

function View:Build()
    if self.frame then return end
    local v, cfg = self, self.cfg
    local frame = CreateFrame("Frame", cfg.frameName, UIParent, BT)
    if ns.Theme then ns.Theme.Register(frame, { noCenter = true, size = 0.8, open = true }) end
    self.frame = frame
    Skin(frame, T.background, T.border)
    -- above FLAG's main window (HIGH): your bags are never hidden behind it,
    -- also while you drag them around
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()
    tinsert(UISpecialFrames, cfg.frameName)   -- Esc closes it

    local pos = ns.db and ns.db[cfg.posKey]
    if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else cfg.defaultPoint(frame) end

    -- gold line along the top
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(T.accent))
    line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)
    frame.topLine = line

    -- header: drag to move
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() frame:StartMoving() end)
    head:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local p, _, rp, x, y = frame:GetPoint()
        ns.db[cfg.posKey] = { p, rp, x, y }
    end)

    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetSize(22, 22)
    logo:SetPoint("TOPLEFT", PAD, -10)
    logo:SetTexture(cfg.icon)
    logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = Text(head, FS.title, T.accent)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(cfg.title)
    frame.worth = Text(head, FS.small, T.muted)
    frame.worth:SetPoint("LEFT", title, "RIGHT", 10, -1)

    -- header buttons, right to left
    local prev
    frame.headButtons = {}
    for _, def in ipairs(cfg.buttons(v)) do
        local b = IconButton(head, def.icon, def.tip, def.click)
        frame.headButtons[#frame.headButtons + 1] = b
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", -PAD + 4, -8) end
        if def.key then frame[def.key] = b end
        prev = b
    end
    -- the worth / keep-mode text stops before the buttons (cut with "..." on narrow bags)
    if prev then
        frame.worth:SetPoint("RIGHT", prev, "LEFT", -6, 0)
        frame.worth:SetJustifyH("LEFT")
        if frame.worth.SetWordWrap then frame.worth:SetWordWrap(false) end
    end

    if frame.move then frame.move:Hide() end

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
    ph:SetText("Search: name, group, ore | cloth, !bound, boe, green, 50-60...")
    search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Search")
        GameTooltip:AddLine("Words must all match (name or group). | = or, ! = not. Numbers = item level: 50-60, >55, <40.", 1, 1, 1, true)
        GameTooltip:AddLine("Also: boe, bound, junk, green, blue, purple, done (finished quest items), upgrade, hot.", 1, 1, 1, true)
        GameTooltip:AddLine("e.g.  ore | cloth     !bound green     boe 50-60", 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    search:SetScript("OnLeave", function() GameTooltip:Hide() end)
    search:SetScript("OnTextChanged", function(self)
        v.searchText = (self:GetText() or ""):lower()
        ph:SetShown(v.searchText == "")
        v:ApplySearch()
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(T.accent)) end)
    search:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(T.border)) end)
    frame.search = search

    -- the item area
    self.content = CreateFrame("Frame", nil, frame)
    self.content:SetPoint("TOPLEFT", PAD, -HEAD_H - 6)

    -- footer: free space bar + money
    local foot = CreateFrame("Frame", nil, frame)
    foot:SetPoint("BOTTOMLEFT"); foot:SetPoint("BOTTOMRIGHT"); foot:SetHeight(FOOT_H)
    local sep = foot:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(unpack(T.border))
    sep:SetPoint("TOPLEFT", PAD, 0); sep:SetPoint("TOPRIGHT", -PAD, 0); sep:SetHeight(1)
    frame.footSep = sep
    local barBg = foot:CreateTexture(nil, "ARTWORK")
    barBg:SetColorTexture(unpack(T.panel))
    barBg:SetSize(120, 6)
    barBg:SetPoint("BOTTOMLEFT", PAD, 15)        -- pinned to the bottom: the currency row sits above it
    frame.bar = foot:CreateTexture(nil, "OVERLAY")
    frame.bar:SetPoint("LEFT", barBg, "LEFT")
    frame.bar:SetHeight(6)
    frame.free = Text(foot, FS.small, T.muted)
    frame.free:SetPoint("LEFT", barBg, "RIGHT", 8, 0)
    frame.money = Text(foot, FS.normal, T.text, "RIGHT")
    frame.money:SetPoint("RIGHT", foot, "BOTTOMRIGHT", -PAD, 18)
    -- currencies you have: under the footer line, above free space and gold
    -- (FLAG Bags only, see LayoutCurrencies - the footer grows to fit them)
    frame.foot = foot
    frame.cur = CreateFrame("Frame", nil, foot)
    frame.cur:SetPoint("TOPLEFT", foot, "TOPLEFT", PAD, -9)
    frame.cur:SetPoint("TOPRIGHT", foot, "TOPRIGHT", -PAD, -9)
    frame.cur:SetHeight(1)
    frame.cur:Hide()
    frame.curCells = {}

    -- "+ Group": drop an item on it for a new group with that item, or click
    -- to open Customize (name groups, order, look)
    local add = CreateFrame("Button", nil, foot)
    add:SetSize(64, 18)
    add:SetPoint("LEFT", frame.free, "RIGHT", 10, 0)
    add.text = Text(add, FS.small, T.accent)
    add.text:SetPoint("LEFT")
    add.text:SetText("+ Group")
    local function AddDrop()
        local kind, itemID = GetCursorInfo()
        if kind ~= "item" or not itemID then return false end
        ClearCursor()
        local name = ns.GetItemInfo and ns.GetItemInfo(itemID)
        local id = Bags.NewGroup(nil, itemID)
        ns.Print(format("New group \"%s\" with %s. Rename it in Customize (gear button).", GroupsDB().custom[id].name, name or "the item"))
        if Bags.OpenCustomize then Bags.OpenCustomize(v, "groups") end
        return true
    end
    add:SetScript("OnReceiveDrag", AddDrop)
    add:SetScript("OnClick", function() if not AddDrop() and Bags.OpenCustomize then Bags.OpenCustomize(v, "groups") end end)
    add:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Your own groups")
        GameTooltip:AddLine("Drop an item here: a new group with that item. Click: Customize - name your groups, order them, hide FLAG's, and change the look.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    add:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(T.accent)); GameTooltip:Hide() end)
    frame.addGroup = add

    frame:SetScript("OnShow", function()
        if cfg.onShow then cfg.onShow(v) end
        v:Refresh()
    end)
    frame:SetScript("OnHide", function()
        if cfg.onHide then cfg.onHide(v) end
        if ns.Overlays and ns.Overlays.SetKeepMode then ns.Overlays.SetKeepMode(false) end
        frame.search:ClearFocus()
    end)
end

-- Opacity, edges and the panels inside the window (Customize > Look)
function View:ApplyLook()
    local frame = self.frame
    if not frame then return end
    local a = (St("opacity") or 95) / 100
    local edges = St("edges")
    local bg = T.background
    frame:SetBackdropColor(bg[1], bg[2], bg[3], a)
    local ec = edges == "gold" and T.accent or T.border
    frame:SetBackdropBorderColor(ec[1], ec[2], ec[3], edges == "none" and 0 or 1)
    if frame.topLine then frame.topLine:SetShown(edges ~= "none") end
    if frame.footSep then frame.footSep:SetAlpha(edges == "none" and 0.3 or 1) end
    -- inner panels (search box, header buttons) follow the window, never fully gone
    local pa = math.max(0.25, a)
    local p = T.panel
    if frame.search then frame.search:SetBackdropColor(p[1], p[2], p[3], pa) end
    for _, b in ipairs(frame.headButtons or {}) do
        if not b.on then b:SetBackdropColor(p[1], p[2], p[3], pa) end
    end
end

-- the game's bag button reads its bag from its parent: one holder frame per bag
function View:Holder(bag)
    if self.holders[bag] then return self.holders[bag] end
    local h = CreateFrame("Frame", nil, self.content)
    h:SetID(bag)
    h:SetAllPoints(self.content)
    self.holders[bag] = h
    return h
end

function View:Button(bag, slot)
    self.buttons[bag] = self.buttons[bag] or {}
    local b = self.buttons[bag][slot]
    if b then return b end
    local name = format(self.cfg.itemName, bag + 10, slot)
    local ok, made = pcall(CreateFrame, "ItemButton", name, self:Holder(bag), "ContainerFrameItemButtonTemplate")
    if not ok or not made then made = CreateFrame("Button", name, self:Holder(bag), "ContainerFrameItemButtonTemplate") end
    b = made
    b:SetID(slot)
    -- the bag comes from the holder's ID (the game reads it there); never
    -- SetBagID / bagID from addon code - that blocks potions and spellstones
    b.fgrBag = bag
    b:SetSize(SLOT, SLOT)
    b.fgrFlagBags = true
    b.fgrMade = format("%s%s", date and date("%H:%M:%S") or "?", InCombatLockdown and InCombatLockdown() and " in combat" or "")   -- (blocked-action report)
    self.buttons[bag][slot] = b
    return b
end

-- A group's small header: name, count, a thin line, value. One per group
-- key (FLAG's groups and yours); drop an item on it to move the item there.
local function DefColor(def)
    if def.color then return def.color end
    return (SectionStyle(def.key))
end
function View:Section(def)
    local s = self.sectionFrames[def.key]
    if s then s.def = def; return s end
    local v = self
    s = CreateFrame("Button", nil, self.content)
    s.def = def
    s:SetHeight(HDR_H)
    s.label = Text(s, FS.small + 1, T.text)
    s.label:SetPoint("LEFT", 0, 1)
    s.count = Text(s, FS.small, T.muted)
    s.count:SetPoint("LEFT", s.label, "RIGHT", 5, 0)
    s.value = Text(s, FS.small, T.text, "RIGHT")
    s.value:SetPoint("RIGHT", 0, 1)
    s.line = s:CreateTexture(nil, "ARTWORK")
    s.line:SetHeight(1)
    s.line:SetPoint("LEFT", s.count, "RIGHT", 8, 0)
    s.line:SetPoint("RIGHT", s.value, "LEFT", -8, 0)
    function s:Paint(hover)
        local c = DefColor(self.def)
        self.label:SetTextColor(c[1], c[2], c[3], 1)
        self.line:SetColorTexture(c[1], c[2], c[3], hover and 0.8 or 0.35)
    end
    -- an item dropped here: into your group, or (FLAG's group) back to FLAG's choice
    local function Drop(self)
        local kind, itemID = GetCursorInfo()
        if kind ~= "item" or not itemID then return false end
        ClearCursor()
        self.lastDrop = GetTime()
        local d = self.def
        if d.custom then Bags.AssignItem(itemID, d.key)
        else
            Bags.AssignItem(itemID, nil)
            if CustomGroupOf(itemID, ns.GetItemInfo and ns.GetItemInfo(itemID)) then
                ns.Print("That item still matches one of your groups' words (Customize), so it stays there.")
            end
        end
        return true
    end
    s:SetScript("OnReceiveDrag", Drop)
    local foldKey = self.cfg.foldKey
    s:SetScript("OnClick", function(self)
        if Drop(self) then return end
        if self.lastDrop and GetTime() - self.lastDrop < 0.3 then return end   -- the same click as the drop
        local key = self.def.key
        ns.db[foldKey] = ns.db[foldKey] or {}
        ns.db[foldKey][key] = not ns.db[foldKey][key] or nil
        v:Refresh()
    end)
    s:SetScript("OnEnter", function(self)
        local d = self.def
        local c = DefColor(d)
        self:Paint(true)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local cg = d.key == "CLASS" and CLASS_GROUP[MY_CLASS]
        GameTooltip:AddLine((cg and cg.label) or d.label, c[1], c[2], c[3])
        GameTooltip:AddLine((cg and cg.hint) or d.hint, 1, 1, 1, true)
        if self.full then GameTooltip:AddLine("Worth " .. self.full, 1, 0.82, 0.25) end
        GameTooltip:AddLine((ns.db[foldKey] or {})[d.key] and "Click to show" or "Click to fold", 0.6, 0.6, 0.6)
        GameTooltip:AddLine(d.custom and "Drop an item here to add it to this group"
            or "Drop an item from one of your groups here to give it back to FLAG", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
    s:Paint(false)
    self.sectionFrames[def.key] = s
    return s
end

-- ---------------------------------------------------------------------
--  Layout + refresh
--  Groups are blocks packed side by side on shelves: a block goes on the
--  first shelf with room for it, else on a new shelf at the bottom. All
--  empty slots fold into one free slot at the end of Everything else.
-- ---------------------------------------------------------------------
-- The group an item shows in: everything in one group (one-bag view), else
-- your own group, else FLAG's - or Everything else when you hid that group.
local function GroupKeyFor(e, info, kind)
    if St("oneBag") then return "ALL" end
    local name = (e and e.name) or (info and info.hyperlink and info.hyperlink:match("%[(.-)%]"))
    local key = CustomGroupOf(info and info.itemID, name) or (KINDS[kind] or KINDS.OTHER)[1]
    local hidden = ns.db and ns.db.bagGroups and ns.db.bagGroups.hidden
    if hidden and hidden[key] then key = "OTHER" end
    return key
end

function View:Refresh()
    local frame, content = self.frame, self.content
    if not (frame and frame:IsShown()) then return end
    groupCache = nil          -- your groups may have changed (names, items, words)
    -- In combat the game's item buttons are never moved, shown or hidden by
    -- FLAG: they only redraw (icon, count, cooldown). The re-sort waits for
    -- the end of combat, so using a potion mid-fight is never blocked.
    if InCombatLockdown and InCombatLockdown() and frame.laidOut then
        self:RedrawInPlace()
        self.afterCombat = true
        return
    end
    -- opened for the very first time mid-fight: building the item buttons
    -- would be blocked by the game, so they're built when the fight ends
    if InCombatLockdown and InCombatLockdown() and not frame.laidOut then
        if frame.worth then frame.worth:SetText("|cffffc840Your items show when the fight ends.|r") end
        self.afterCombat = true
        return
    end
    self.afterCombat = false
    Bags.lastLayout = GetTime()
    local cols = Columns()
    local SLOT, GAP = St("icon"), St("gap")              -- Customize > Layout
    local width = cols * SLOT + (cols - 1) * GAP

    -- every slot, sorted into its group
    local groups, total, unknown, used, slots = {}, 0, 0, 0, 0
    local firstFree, shardSlot, classCount = nil, nil, 0
    for _, bag in ipairs(self.cfg.bags()) do
        local n = ns.ContainerSize(bag)      -- also bank tabs the game reports as 0 slots
        for slot = 1, n do
            slots = slots + 1
            local info = ns.GetSlotInfo(bag, slot)
            local e = info and ns.results[ns.Key(bag, slot)]
            if e and e.itemID ~= info.itemID then e = nil end   -- scan not caught up yet
            local kind = SectionOf(e, info)
            if kind == "EMPTY" then
                firstFree = firstFree or { bag = bag, slot = slot, isFree = true }
            else
                local k = KINDS[kind] or KINDS.OTHER
                local w = Worth(e)
                used = used + 1
                if w then total = total + w elseif C.buckets[kind] then unknown = unknown + 1 end
                local key = GroupKeyFor(e, info, kind)
                groups[key] = groups[key] or {}
                local list = groups[key]
                local stack = info.stackCount or 1
                if key == "CLASS" and ((MY_CLASS == "HUNTER" and GetItemClass(info.itemID) == 6) or (MY_CLASS == "WARLOCK" and info.itemID == SOUL_SHARD)) then
                    classCount = classCount + stack                                -- shots / shards
                end
                if MY_CLASS == "WARLOCK" and info.itemID == SOUL_SHARD then
                    if shardSlot then shardSlot.total = shardSlot.total + stack       -- one slot for all shards
                    else
                        shardSlot = { bag = bag, slot = slot, worth = w, name = e and e.name, info = info, rank = 1, total = stack }
                        list[#list + 1] = shardSlot
                    end
                else
                    -- items that begin a quest come first: they need a right-click from you
                    list[#list + 1] = { bag = bag, slot = slot, worth = w, name = e and e.name, info = info, kind = kind,
                                        rank = (e and e.startsQuest) and 0 or ((kind == "GEAR" or kind == "GEAR_SELL") and GearOrder(info.itemID)) or k[2] }
                end
            end
        end
    end
    local free = slots - used
    -- bags almost full: the cheapest items move to "Toss first" on top.
    -- Only normal bags count: free slots in a herb, mining, enchanting, soul or
    -- other profession bag can't take just any item.
    local normalFree = 0
    local GetFree = (C_Container and C_Container.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
    for _, bag in ipairs(self.cfg.bags()) do
        local okF, n, family = pcall(GetFree, bag)
        if okF and type(n) == "number" and (family or 0) == 0 then normalFree = normalFree + n end
    end
    if not self.cfg.isBank and not St("oneBag") and normalFree <= TOSS_AT and ns.TossCandidates then
        local pick, order = {}, {}
        for i, c in ipairs(ns.TossCandidates(TOSS_AT)) do
            if c.bag and c.slot then pick[c.bag .. ":" .. c.slot] = i end
        end
        local toss = {}
        for key, list in pairs(groups) do
            for i = #list, 1, -1 do
                local it = list[i]
                local n = it.bag and pick[it.bag .. ":" .. it.slot]
                if n and not it.isFree then
                    it.tossRank = n
                    toss[#toss + 1] = it
                    table.remove(list, i)
                end
            end
        end
        if #toss > 0 then
            table.sort(toss, function(a, b) return a.tossRank < b.tossRank end)
            groups.TOSS = toss
        end
    end
    if firstFree then
        local fk = St("oneBag") and "ALL" or "OTHER"
        groups[fk] = groups[fk] or {}
        table.insert(groups[fk], firstFree)
    end

    -- hide every button first; shown ones are placed below
    for _, perBag in pairs(self.buttons) do for _, b in pairs(perBag) do b:Hide() end end

    local folded = ns.db[self.cfg.foldKey] or {}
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
    for _, sf in pairs(self.sectionFrames) do sf:Hide() end
    self.subHeads = self.subHeads or {}
    for _, sh in ipairs(self.subHeads) do sh:Hide() end
    local subUsed = 0
    local function SubHead()
        subUsed = subUsed + 1
        local sh = self.subHeads[subUsed]
        if not sh then
            sh = CreateFrame("Frame", nil, content)
            sh:SetHeight(SUB_H)
            sh.label = Text(sh, FS.small, T.muted)
            sh.label:SetPoint("LEFT", 0, 0)
            sh.value = Text(sh, FS.small, T.muted, "RIGHT")
            sh.value:SetPoint("RIGHT", 0, 0)
            self.subHeads[subUsed] = sh
        end
        return sh
    end
    local hiddenGroups = (ns.db.bagGroups and ns.db.bagGroups.hidden) or {}
    local sortMode = St("sort")
    local defs = St("oneBag") and { ALL_SECTION } or CurrentSections()
    defs = { TOSS_SECTION, unpack(defs) }      -- (empty = hidden: only shows while the bags are almost full)
    for _, def in ipairs(defs) do
        local list = not hiddenGroups[def.key] and groups[def.key] or nil
        local s = self:Section(def)
        s:Paint(false)          -- a renamed / recoloured group
        if list and #list > 0 then
            if def.key ~= "TOSS" then SortItems(list, sortMode) end      -- Toss first stays cheapest first
            local isFolded = folded[def.key]
            local shownItems = #list
            local bc = max(MIN_COLS, min(cols, shownItems))
            local bw = bc * SLOT + (bc - 1) * GAP
            -- Sell (quiet markers): one sub-heading + rows per kind, else plain rows
            local parts
            if def.key == "SELL" and QuietMarkers() and not St("oneBag") then
                parts = {}
                for _, sub in ipairs(SELL_SUBS) do
                    local pl, psum, pmiss = {}, 0, 0
                    for _, it in ipairs(list) do
                        if sub.kinds[it.kind] then
                            pl[#pl + 1] = it
                            if it.worth then psum = psum + it.worth elseif it.info then pmiss = pmiss + 1 end
                        end
                    end
                    if #pl > 0 then parts[#parts + 1] = { label = sub.label, list = pl, sum = psum, missing = pmiss } end
                end
                local placed = 0
                for _, pt in ipairs(parts) do placed = placed + #pt.list end
                if placed ~= #list then parts = nil end     -- something else in Sell (your own items): plain rows
            end
            local rows = 0
            if not isFolded then
                if parts then
                    for _, pt in ipairs(parts) do rows = rows + math.ceil(#pt.list / bc) end
                else
                    rows = math.ceil(shownItems / bc)
                end
            end
            local bh = HDR_H + rows * (SLOT + GAP) + ((parts and not isFolded) and #parts * SUB_H or 0)
            local x, y = Place(bw, bh)

            local sum, missing = 0, 0
            for _, it in ipairs(list) do if it.worth then sum = sum + it.worth elseif it.info then missing = missing + 1 end end
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
            s:SetWidth(bw)
            local cg = def.key == "CLASS" and CLASS_GROUP[MY_CLASS]
            s.label:SetText(cg and cg.label or def.label)
            local items = #list - ((list[#list] and list[#list].isFree) and 1 or 0)
            if def.key == "CLASS" and (MY_CLASS == "WARLOCK" or MY_CLASS == "HUNTER") then items = classCount end
            s.count:SetText(items)
            local low = cg and cg.low and classCount < cg.low and not self.cfg.isBank
            s.count:SetTextColor(unpack(low and T.negative or T.muted))
            if (sum == 0 and missing == 0) then s.value:SetText(""); s.full = nil
            elseif sum == 0 then s.value:SetText("|cff8c94a3?|r"); s.full = "not known yet (no price data)"
            else
                s.value:SetText(ShortMoney(sum) .. (missing > 0 and "+" or ""))
                s.full = ns.Money(sum) .. (missing > 0 and " (+ items with no price yet)" or "")
            end
            s:SetAlpha(isFolded and 0.75 or 1)
            s:Show()

            if not isFolded then
                -- the game's slot art is made for 37 px: the slot keeps that size
                -- and is scaled, so the quality border and frame fit any icon size
                local bs = SLOT / 37
                local function Lay(items, top)
                    for n = 1, #items do
                        local it = items[n]
                        local b = self:Button(it.bag, it.slot)
                        local col, row = (n - 1) % bc, floor((n - 1) / bc)
                        b:ClearAllPoints()
                        b:SetSize(37, 37)
                        b:SetScale(bs)
                        b:SetPoint("TOPLEFT", content, "TOPLEFT", (x + col * (SLOT + GAP)) / bs, -(top + row * (SLOT + GAP)) / bs)
                        b.fgrFree = (it.isFree and free) or (it.total and it.total > 1 and it.total) or nil
                        b.fgrGroup = def.key          -- (quiet markers: what the group already says)
                        UpdateButton(b, it.bag, it.slot, b.fgrFree)
                        b:Show()
                    end
                    return top + math.ceil(#items / bc) * (SLOT + GAP)
                end
                if parts then
                    local top = y + HDR_H
                    for _, pt in ipairs(parts) do
                        local sh = SubHead()
                        sh:ClearAllPoints()
                        sh:SetPoint("TOPLEFT", content, "TOPLEFT", x, -top)
                        sh:SetWidth(bw)
                        sh.label:SetText(pt.label)
                        -- same as the group header: "+" when some have no price, "?" when none do
                        sh.value:SetText(pt.sum > 0 and (ShortMoney(pt.sum) .. (pt.missing > 0 and " +" or ""))
                            or (pt.missing > 0 and "|cff8c94a3?|r" or ""))
                        sh:Show()
                        top = Lay(pt.list, top + SUB_H)
                    end
                else
                    Lay(list, y + HDR_H)
                end
            end
        else
            s:Hide()
        end
    end
    local lastShelf = shelves[#shelves]
    local y = lastShelf and (lastShelf.y + lastShelf.h) or 0

    content:SetSize(width, max(1, y))
    local h = HEAD_H + 6 + y + self:LayoutCurrencies(width) + FOOT_H
    frame:SetSize(width + PAD * 2, h)
    -- your size (Customize > Look), but never taller than the screen
    local sc = (St("scale") or 100) / 100
    local screenH = (UIParent:GetHeight() or 768) * 0.92
    local screenW = (UIParent:GetWidth() or 1024) * 0.95
    local fw = width + PAD * 2
    sc = min(sc, screenH / h, screenW / fw)
    frame:SetScale(sc)
    -- a narrow window has no room for "+ Group" next to the free-space text
    if frame.addGroup then frame.addGroup:SetShown(fw >= 300) end
    frame.laidOut = true

    -- header + footer numbers
    frame.worthText = total > 0 and ("worth " .. ns.Money(total, true) .. (unknown > 0 and " +" or "")) or ""
    local pct = slots > 0 and used / slots or 0
    frame.bar:SetWidth(max(1, 120 * pct))
    local barColor = pct > 0.9 and T.negative or (pct > 0.75 and T.accent or T.positive)
    frame.bar:SetColorTexture(barColor[1], barColor[2], barColor[3], 1)
    frame.free:SetText(format("%d free of %d", free, slots))
    frame.money:SetText(GetCoinTextureString and GetCoinTextureString(GetMoney()) or ns.Money(GetMoney()))
    self:ShowKeepMode(ns.Overlays and ns.Overlays.IsKeepMode and ns.Overlays.IsKeepMode())
    self:ApplyLook()
    self:ApplySearch()
end

-- The currency row: icon + amount for each, wrapping onto more lines when
-- the window is narrow. Returns the height it takes (0 = none to show).
function View:LayoutCurrencies(width)
    local frame = self.frame
    if not (frame and frame.cur) then return 0 end
    local list = self.cfg.isBank and {} or ReadCurrencies()
    local x, line = 0, 0
    for i, cur in ipairs(list) do
        local cell = frame.curCells[i] or NewCurrencyCell(frame.cur)
        frame.curCells[i] = cell
        cell.cur = cur
        cell.icon:SetTexture(cur.icon or 134400)
        cell.text:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(cur.qty) or tostring(cur.qty))
        local w = 18 + (cell.text:GetStringWidth() or 20)
        cell:SetWidth(w)
        if x > 0 and x + w > width then x, line = 0, line + 1 end
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", frame.cur, "TOPLEFT", x, -line * CUR_LINE)
        cell:Show()
        x = x + w + 12
    end
    for i = #list + 1, #frame.curCells do frame.curCells[i]:Hide() end
    local h = #list > 0 and (line + 1) * CUR_LINE + 6 or 0
    frame.cur:SetHeight(max(1, h))
    frame.cur:SetShown(#list > 0)
    if frame.foot then frame.foot:SetHeight(FOOT_H + h) end
    return h
end

-- Keep mode on: the Keep button lights up gold and the header says what to do
function View:ShowKeepMode(on)
    local frame = self.frame
    if not frame then return end
    if frame.keep then frame.keep:SetOn(on) end
    if on then
        frame.worth:SetTextColor(unpack(T.positive))
        frame.worth:SetText("Keep mode: click items to keep or unkeep")
    else
        frame.worth:SetTextColor(unpack(T.muted))
        frame.worth:SetText(frame.worthText or "")
    end
end

-- While the mouse is over the window, slots never move: they redraw in place
-- (a fast second right-click can't hit an item that slid under the cursor).
-- The re-sort happens once the mouse leaves.
function View:RedrawInPlace()
    for bag, perBag in pairs(self.buttons) do
        for slot, b in pairs(perBag) do
            if b:IsShown() then UpdateButton(b, bag, slot, rawget(b, "fgrFree")) end
        end
    end
end
function View:WaitForMouseLeave()
    if self.layoutWaiting then return end
    self.layoutWaiting = true
    local v = self
    local function Check()
        if not (v.frame and v.frame:IsShown()) then v.layoutWaiting = false; return end
        if v.frame:IsMouseOver() then C_Timer.After(0.25, Check); return end
        v.layoutWaiting = false
        v:Refresh()
    end
    C_Timer.After(0.25, Check)
end
function View:RequestRefresh()
    if Bags.tidying then return end   -- the game is moving items: one refresh when it's done
    if self.refreshQueued or not (self.frame and self.frame:IsShown()) then return end
    self.refreshQueued = true
    local v = self
    C_Timer.After(0.05, function()
        v.refreshQueued = false
        if v.frame and v.frame.laidOut and v.frame:IsMouseOver() then
            v:RedrawInPlace()
            v:WaitForMouseLeave()
        else
            v:Refresh()
        end
    end)
end

function View:UpdateCooldowns()
    if not (self.frame and self.frame:IsShown()) or not (C_Container and C_Container.GetContainerItemCooldown and CooldownFrame_Set) then return end
    for bag, perBag in pairs(self.buttons) do
        for slot, b in pairs(perBag) do
            local cd = b:IsShown() and (rawget(b, "Cooldown") or _G[b:GetName() .. "Cooldown"])
            if type(cd) == "table" and ns.GetSlotInfo(bag, slot) then
                local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
                pcall(CooldownFrame_Set, cd, start, duration, enable)
            end
        end
    end
end

-- Search: dim what doesn't match (name, or a kind like "vendor", "gear")
-- Search: words must all match (name, group or kind words); "|" = or,
-- "!" = not, numbers = item level ("50-60", ">55", "<40", "ilvl>55"), and a
-- few keywords: boe, bound / soulbound, junk, common, green / uncommon,
-- blue / rare, purple / epic, orange / legendary, done (finished quest
-- items), upgrade, hot. e.g. "ore | cloth", "!bound green", "boe 50-60"
local QUALITY_WORDS = { junk = 0, grey = 0, gray = 0, poor = 0, common = 1, white = 1, green = 2, uncommon = 2,
    blue = 3, rare = 3, purple = 4, epic = 4, orange = 5, legendary = 5 }
local function TermMatches(t, it)
    local lo, hi = t:match("^i?l?v?l?(%d+)%-(%d+)$")
    if lo then return it.ilvl ~= nil and it.ilvl >= tonumber(lo) and it.ilvl <= tonumber(hi) end
    local op, n = t:match("^i?l?v?l?([<>]=?)(%d+)$")
    if op then
        if not it.ilvl then return false end
        n = tonumber(n)
        if op == ">" then return it.ilvl > n elseif op == ">=" then return it.ilvl >= n
        elseif op == "<" then return it.ilvl < n else return it.ilvl <= n end
    end
    local qw = QUALITY_WORDS[t]
    if qw then return it.quality == qw end
    if t == "boe" then return it.boe == true end
    if t == "bound" or t == "soulbound" then return it.bound == true end
    if t == "done" then return it.done == true end
    if t == "upgrade" or t == "upgrades" then return it.upgrade == true end
    if t == "hot" then return it.hot == true end
    return it.text:find(t, 1, true) ~= nil
end
function Bags.MatchSearch(q, it)
    q = (q or ""):lower()
    if q:match("^%s*$") then return true end
    it.text = it.text or ((it.name or "") .. " " .. (it.section or "")):lower()
    for alt in (q .. "|"):gmatch("([^|]*)|") do
        local ok, any = true, false
        for term in alt:gsub("&", " "):gmatch("%S+") do
            any = true
            local neg = term:sub(1, 1) == "!"
            if neg then term = term:sub(2) end
            if term ~= "" then
                local m = TermMatches(term, it)
                if neg then m = not m end
                if not m then ok = false; break end
            end
        end
        if any and ok then return true end
    end
    return false
end

-- Move what you searched for: bags -> bank (at the banker), bank -> bags,
-- or bags -> the letter you're writing (mailbox, up to its 12 attachments).
-- One item every 0.2 s; it stops at once if you leave the bank / mailbox or
-- a fight starts (moving is a right-click on the item, which elsewhere would
-- USE it - so FLAG checks where you are before every single item).
local USE = (C_Container and C_Container.UseContainerItem) or _G.UseContainerItem
local function MailOpen() return SendMailFrame and SendMailFrame.IsShown and SendMailFrame:IsShown() and true or false end
local function MoveTarget(v)
    if v.cfg.isBank then return ns.atBank and "your bags" or nil end
    if ns.atBank then return "your bank" end
    if MailOpen() then return "the letter" end
    return nil
end
local moving = false
function View:MoveMatches()
    if moving then return end
    local target = MoveTarget(self)
    if not target or (InCombatLockdown and InCombatLockdown()) then return end
    local list = {}
    for bag, perBag in pairs(self.buttons) do
        for slot, b in pairs(perBag) do
            if b:IsShown() and rawget(b, "fgrMatch") then list[#list + 1] = { bag, slot } end
        end
    end
    table.sort(list, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    if target == "the letter" then
        local room = ATTACHMENTS_MAX_SEND or 12
        if GetSendMailItem then
            for i = 1, room do if GetSendMailItem(i) then room = room - 1 end end
        end
        for i = #list, room + 1, -1 do list[i] = nil end
    end
    if #list == 0 then return end
    moving = true
    local i, moved = 0, 0
    local function Step()
        i = i + 1
        local it = list[i]
        if not it or MoveTarget(self) ~= target or (InCombatLockdown and InCombatLockdown()) then
            moving = false
            ns.Print(format("Moved %d item%s to %s.", moved, moved == 1 and "" or "s", target))
            return
        end
        local info = ns.GetSlotInfo(it[1], it[2])
        if info and not info.isLocked then
            if pcall(USE, it[1], it[2]) then moved = moved + 1 end
        end
        C_Timer.After(0.2, Step)
    end
    Step()
end

function View:ApplySearch()
    if not self.frame then return end
    local q = self.searchText
    local labels = {}
    for _, def in ipairs(St("oneBag") and { ALL_SECTION } or CurrentSections()) do
        labels[def.key] = def.label
        local s = self.sectionFrames[def.key]
        if s then s:SetAlpha((q == "" or def.label:lower():find(q, 1, true)) and 1 or 0.55) end
    end
    local anyMatch = false
    for bag, perBag in pairs(self.buttons) do
        for slot, b in pairs(perBag) do
            if b:IsShown() then
                local match = true
                local info
                if q ~= "" then
                    info = ns.GetSlotInfo(bag, slot)
                    local e = info and ns.results[ns.Key(bag, slot)]
                    local name = (e and e.name) or (info and info.hyperlink and info.hyperlink:match("%[(.-)%]")) or ""
                    local kindKey = info and SectionOf(e, info)
                    local kind = kindKey and KINDS[kindKey] or nil
                    local section
                    if kind then
                        local gk = GroupKeyFor(e, info, kindKey)
                        section = (labels[gk] or "") .. " " .. kind[3]
                    end
                    local bindType = info and info.hyperlink and select(14, ns.GetItemInfo(info.hyperlink))
                    match = info ~= nil and Bags.MatchSearch(q, {
                        name = name, section = section, ilvl = ItemLevelOf(info), quality = info.quality,
                        bound = info.isBound and true or false, boe = (bindType == 2 and not info.isBound) or false,
                        done = e and e.questDone and true or false, upgrade = e and e.bucket == "UPGRADE" or false,
                        hot = e and e.bucket == "HOLD_TREND" or false,
                    }) or false
                end
                b.fgrMatch = (q ~= "" and match and info ~= nil) or nil
                if b.fgrMatch then anyMatch = true end
                b:SetAlpha(match and 1 or 0.2)
            end
        end
    end
    if self.frame.move then
        local target = q ~= "" and anyMatch and MoveTarget(self) or nil
        self.frame.move:SetShown(target ~= nil)
        self.frame.move.target = target
    end
end

-- every view at once (both windows show the same items' advice)
function Bags.Refresh() for _, v in ipairs(views) do v:Refresh() end end
function Bags._SubHeads() return views[1] and views[1].subHeads end   -- (tests)
function Bags._Sections() return views[1] and views[1].sectionFrames end   -- (tests)
-- after a Customize change: the new look at once, the layout once per 0.1 s
-- (a slider being dragged changes the setting many times a second)
local restyleQueued = false
function Bags.Restyle()
    for _, v in ipairs(views) do if v.frame then v:ApplyLook() end end
    if restyleQueued then return end
    restyleQueued = true
    C_Timer.After(0.1, function()
        restyleQueued = false
        for _, v in ipairs(views) do if v.frame then v:Refresh() end end
    end)
end
function Bags.RequestRefresh() for _, v in ipairs(views) do v:RequestRefresh() end end
function Bags.ApplySearch() for _, v in ipairs(views) do v:ApplySearch() end end
function Bags.ShowKeepMode(on) for _, v in ipairs(views) do v:ShowKeepMode(on) end end
function Bags.UpdateCooldowns() for _, v in ipairs(views) do v:UpdateCooldowns() end end

-- ---------------------------------------------------------------------
--  The two windows
-- ---------------------------------------------------------------------
-- ---------------------------------------------------------------------
--  Tidy up: the game's own sort moves items one at a time over a few
--  seconds, firing bag and item-lock events for every move. Rebuilding the
--  window (and re-pricing the bags) on each of them froze the game, so while
--  it runs FLAG waits: a "Tidying up..." cover blocks clicks (the slots would
--  show items that already moved), and one refresh follows when the bags
--  have been quiet for a second.
-- ---------------------------------------------------------------------
local TIDY_QUIET, TIDY_MAX = 1.0, 20
local tidyStart, tidyLastEvent = 0, 0
function ns.BagsBusy() return Bags.tidying and true or false end

local function TidyCover(v, on)
    local f = v.frame
    if not f then return end
    if on and not v.tidyCover then
        local c = CreateFrame("Frame", nil, f, BT)
        c:SetPoint("TOPLEFT", 1, -40); c:SetPoint("BOTTOMRIGHT", -1, 1)
        c:SetFrameLevel(f:GetFrameLevel() + 60)
        c:EnableMouse(true)   -- blocks clicks on slots that are being moved
        c.bg = c:CreateTexture(nil, "BACKGROUND"); c.bg:SetAllPoints(); c.bg:SetColorTexture(0, 0, 0, 0.55)
        c.text = c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); c.text:SetPoint("CENTER")
        c.text:SetText("Tidying up...")
        v.tidyCover = c
    end
    if v.tidyCover then v.tidyCover:SetShown(on and true or false) end
end

local function EndTidy()
    Bags.tidying = false
    for _, v in ipairs(views) do
        TidyCover(v, false)
        if v.frame and v.frame:IsShown() then
            if InCombatLockdown and InCombatLockdown() then v:RedrawInPlace(); v.afterCombat = true else v:Refresh() end
        end
    end
    if ns.RequestScan then ns.RequestScan() end
end

local function Tidy(sortFunc)
    if InCombatLockdown and InCombatLockdown() then ns.Print("Tidy up after combat."); return end
    if not sortFunc then return end
    Bags.tidying = true
    tidyStart, tidyLastEvent = GetTime(), GetTime()
    for _, v in ipairs(views) do if v.frame and v.frame:IsShown() then TidyCover(v, true) end end
    local ok = pcall(sortFunc)
    if not ok then EndTidy(); return end
    local function Check()
        if not Bags.tidying then return end
        local now = GetTime()
        if now - tidyLastEvent >= TIDY_QUIET or now - tidyStart >= TIDY_MAX then EndTidy()
        else C_Timer.After(0.25, Check) end
    end
    C_Timer.After(0.5, Check)
end
function Bags.NoteBagEvent() tidyLastEvent = GetTime() end

local function ToggleKeep()
    if ns.Overlays and ns.Overlays.SetKeepMode then ns.Overlays.SetKeepMode(not ns.Overlays.IsKeepMode()) end
end
local MOVE_TIP = { "Move what you searched for",
    "Moves every item that matches your search: from your bags to the bank (at the banker), from the bank to your bags, or onto the letter you're writing at a mailbox. Shows up when you search there." }
local KEEP_TIP = { "Keep / unkeep items",
    "Click, then click items to keep them - they're never posted, sold or disenchanted. Click a kept item again to unkeep it." }

local bagsView = NewView({
    frameName = "FLAGBagsFrame", itemName = "FLAGBagsItem%d_%d", title = "FLAG Bags",
    icon = "Interface\\Icons\\INV_Misc_Coin_02", posKey = "bagsPosition", foldKey = "bagsFolded",
    bags = BagList,
    defaultPoint = function(f) f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 110) end,
    buttons = function(v) return {
        { icon = "Interface\\Buttons\\UI-StopButton", tip = { "Close" }, click = function() v.frame:Hide() end },
        { icon = "Interface\\Icons\\Trade_Engineering", tip = { "Customize", "Your own groups, their order, the look (see-through, edges, size) and the layout. FLAG Bags can be turned off there too." },
          click = function() if Bags.OpenCustomize then Bags.OpenCustomize(v) end end },
        { key = "keep", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4", tip = KEEP_TIP, click = ToggleKeep },
        { icon = "Interface\\Icons\\INV_Pet_Broom", tip = { "Tidy up bags", "Lets the game stack and tidy your bags. FLAG's groups stay sorted either way." },
          click = function() Tidy((C_Container and C_Container.SortBags) or SortBags) end },
        { key = "move", icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue", tip = MOVE_TIP, click = function() v:MoveMatches() end },
    } end,
    onShow = function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then PlaySound(SOUNDKIT.IG_BACKPACK_OPEN) end
    end,
    onHide = function()
        -- Never CloseAllBags() from here: the game's bag state would carry FLAG's
        -- mark, and quest items used from the bags would be blocked. The bag key
        -- toggles FLAG Bags either way (see Want below).
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE) end
    end,
})

-- Your bank: the bank bags / bank tabs that have slots
local function BankList()
    local list = {}
    for _, bag in ipairs(ns.BankBags and ns.BankBags() or {}) do
        if ns.ContainerSize(bag) > 0 then list[#list + 1] = bag end
    end
    return list
end


-- The game's bank window, for what FLAG Bank doesn't do (buying bank tabs or
-- slots, depositing gold): the "Game bank" button shows it, again hides it.
local gameBankShown = false
-- The game's bank window ends the bank visit whenever it's hidden (its OnHide
-- closes the bank). Parking it out of sight would end the visit at once and the
-- bank tabs would read as empty. So its OnHide is switched off while it's parked,
-- and put back as soon as it's shown again or the visit ends.
local parked, parkedScale = false, 1
local function PlaceGameBank(leaving)
    if not BankFrame or (InCombatLockdown and InCombatLockdown()) then return end
    local hide = active and ns.atBank and not gameBankShown and not leaving
    if hide and not parked then
        parked, parkedScale = true, BankFrame:GetScale() or 1
        BankFrame:SetAlpha(0)
        BankFrame:SetScale(0.0001)      -- still "open" for the game, but nothing to see or click
    elseif not hide and parked then
        parked = false
        BankFrame:SetScale(parkedScale)
        BankFrame:SetAlpha(1)
    end
end

local bankView = NewView({
    frameName = "FLAGBankFrame", itemName = "FLAGBankItem%d_%d", title = "FLAG Bank", isBank = true,
    icon = "Interface\\Icons\\INV_Misc_Bag_10", posKey = "bankPosition", foldKey = "bankFolded",
    bags = BankList,
    defaultPoint = function(f)
        if bagsView.frame then f:SetPoint("TOPRIGHT", bagsView.frame, "TOPLEFT", -10, 0)
        else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 60, -120) end
    end,
    buttons = function(v) return {
        { icon = "Interface\\Buttons\\UI-StopButton", tip = { "Close FLAG Bank", "The bank itself stays open until you walk away or press Esc." }, click = function() v.frame:Hide() end },
        { icon = "Interface\\Icons\\INV_Misc_Note_01", tip = { "Game bank window", "Shows the game's own bank window too - for buying bank tabs or slots and depositing gold. Click again to hide it." },
          click = function() gameBankShown = not gameBankShown; PlaceGameBank() end },
        { key = "keep", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4", tip = KEEP_TIP, click = ToggleKeep },
        { icon = "Interface\\Icons\\INV_Pet_Broom", tip = { "Tidy up bank", "Lets the game stack and tidy your bank." },
          click = function() Tidy((C_Container and C_Container.SortBankBags) or SortBankBags) end },
        { key = "move", icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue", tip = MOVE_TIP, click = function() v:MoveMatches() end },
    } end,
    onHide = function()
        gameBankShown = false
        -- FLAG never ends the bank visit itself: closing the bank from addon code
        -- marks the game's window handling (bank, merchant, bags) as FLAG's until a
        -- reload, and quest items used from the bags get blocked. The visit ends
        -- when you walk away, or with Esc once more (the game closes its window).
        if ns.atBank and active and UIParent:IsShown() and not Bags.bankHintShown then
            Bags.bankHintShown = true
            ns.Print("FLAG Bank closed. The bank stays open until you walk away or press Esc again.")
        end
    end,
})

-- ---------------------------------------------------------------------
--  Taking over from the game's bags
-- ---------------------------------------------------------------------
local function IsPlayerBag(id) return ns.IsPlayerBag(id) end

-- The game's own bag windows stay open (the game shows and hides them), but
-- see-through and click-through while FLAG Bags is on. FLAG never reparents,
-- shows or hides them: their show/hide code would then run as FLAG's, and the
-- game blocks Hearthstone, quest items and the like from FLAG Bags until a
-- reload. Alpha and mouse are plain widget settings the game's code never
-- reads or resets. FLAG only undoes what it changed itself.
local parked, mouseOff = {}, setmetatable({}, { __mode = "k" })
local function MouseDeep(f, on, depth)
    if depth > 4 or type(f) ~= "table" or not f.EnableMouse then return end
    if on then
        if mouseOff[f] then mouseOff[f] = nil; f:EnableMouse(true) end
    elseif f.IsMouseEnabled and f:IsMouseEnabled() then
        mouseOff[f] = true; f:EnableMouse(false)
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do MouseDeep(c, on, depth + 1) end
    end
end
local function Park(f)
    parked[f] = true
    f:SetAlpha(0)
    MouseDeep(f, false, 0)     -- again each time: the game adds slot buttons as bags change
end
local function Unpark(f)
    if not parked[f] then return end
    parked[f] = nil
    f:SetAlpha(1)
    MouseDeep(f, true, 0)
end
-- new slot buttons in a parked window (a bag changed): click-through too
function Bags.ReparkMouse()
    if InCombatLockdown and InCombatLockdown() then return end
    for f in pairs(parked) do MouseDeep(f, false, 0) end
end

-- The game puts each bag it opens into the first free ContainerFrameN. Only
-- frames showing one of YOUR bags are hidden; bank bags still open normally.
local function PlaceNumberedFrame(f)
    if InCombatLockdown and InCombatLockdown() then return end
    if active and IsPlayerBag(f:GetID()) then Park(f) else Unpark(f) end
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
    if ContainerFrameCombinedBags then
        if active then Park(ContainerFrameCombinedBags) else Unpark(ContainerFrameCombinedBags) end
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then
            if active and IsPlayerBag(f:GetID()) and f:IsShown() then Park(f) else Unpark(f) end
        end
    end
    PlaceGameBank()
end

local pendingApply = false
function Bags.Apply()
    if InCombatLockdown and InCombatLockdown() then pendingApply = true; return end
    pendingApply = false
    local want = Bags.WantOn()
    if want == active then return end
    active = want
    if want then bagsView:Build(); bankView:Build(); HookNumberedFrames() end
    PlaceGameFrames()
    if not want then
        if bagsView.frame then bagsView.frame:Hide() end
        if bankView.frame then bankView.frame:Hide() end
    end
end
function Bags.IsActive() return active end

-- Every way the game opens or closes bags. Several fire for one key press
-- (B = ToggleAllBags, which itself opens or closes bags), so they are
-- collected for one moment: a toggle wins over open / close.
local want, wantQueued = nil, false
local function Resolve()
    wantQueued = false
    local w = want; want = nil
    local frame = bagsView.frame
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

-- At the banker: FLAG Bank opens (with your bags), the game's bank window steps aside
function Bags.OnBankOpened()
    if not active then return end
    gameBankShown = false
    PlaceGameBank()
    bankView:Build()
    bankView.frame:Show()
    Want("open")
end
function Bags.OnBankClosed()
    gameBankShown = false
    if bankView.frame then bankView.frame:Hide() end
    PlaceGameBank(true)   -- back to normal size for next time (after combat if needed: see PLAYER_REGEN_ENABLED)
end

-- ---------------------------------------------------------------------
--  Events
-- ---------------------------------------------------------------------
local cooldownDue = false
function Bags.UpdateMoney()
    for _, v in ipairs(views) do
        local f = v.frame
        if f and f:IsShown() and f.money then
            f.money:SetText(GetCoinTextureString and GetCoinTextureString(GetMoney()) or ns.Money(GetMoney()))
        end
    end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "PLAYER_REGEN_ENABLED",
                     "BAG_CONTAINER_UPDATE", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "BANK_TABS_CHANGED",
                     "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "CURRENCY_DISPLAY_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then Bags.Apply() end
        for _, v in ipairs(views) do if v.afterCombat then v:Refresh() end end   -- the re-sort that waited
        PlaceGameBank()
        return
    end
    if event == "BANKFRAME_OPENED" then C_Timer.After(0, Bags.OnBankOpened); return end
    if event == "BANKFRAME_CLOSED" then Bags.OnBankClosed(); return end
    if event == "BAG_UPDATE_COOLDOWN" then
        -- fires on many casts: redraw cooldowns at most every 0.1 s
        if not cooldownDue then
            cooldownDue = true
            C_Timer.After(0.1, function() cooldownDue = false; Bags.UpdateCooldowns() end)
        end
        return
    end
    if event == "PLAYER_MONEY" then Bags.UpdateMoney(); return end   -- only the gold line changes
    if event == "BAG_UPDATE_DELAYED" or event == "BAG_CONTAINER_UPDATE" then Bags.ReparkMouse() end
    if Bags.tidying then
        Bags.NoteBagEvent()
        return
    end
    if event == "BAG_UPDATE_DELAYED" then
        -- redraw the buttons now; the full re-sort comes with FLAG's bag scan
        -- (SCAN_DONE), or after 1 s if that didn't come
        for _, v in ipairs(views) do if v.frame and v.frame:IsShown() and v.frame.laidOut then v:RedrawInPlace() end end
        local asked = GetTime()
        C_Timer.After(1, function() if (Bags.lastLayout or 0) < asked then Bags.RequestRefresh() end end)
        return
    end
    Bags.RequestRefresh()
end)

ns.On("READY", function()
    -- the automatic choice is never saved: install a bag addon later and FLAG Bags steps aside
    if ns.db.bagColumns == 10 then ns.db.bagColumns = 12 end   -- the first test build's default
    Bags.Apply()
end)
ns.On("SCAN_DONE", Bags.RequestRefresh)
ns.On("SETTINGS_CHANGED", function() Bags.Apply(); Bags.RequestRefresh() end)
