-- =====================================================================
--  FLAG - Professions.lua
--  "Professions" tab: the cheapest way to level your crafting professions
--  to 300 at YOUR Auction House prices.
--    * reads your professions and skill
--    * step by step: which recipe from which skill, how many crafts
--    * shopping list: every material still needed, what you already have
--      (bags + bank) and what the rest costs
--  The route is calculated by the hourly sync (profession_routes.py) from
--  trainer recipes; WoW: Forever-only recipes are not included.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local UI = ns.UI
local L = UI.Layout
local format, floor = string.format, math.floor

-- crafting professions: skill line id -> English name (same as the sync)
local CRAFTS = {
    { line = 171, name = "Alchemy" }, { line = 164, name = "Blacksmithing" }, { line = 333, name = "Enchanting" },
    { line = 202, name = "Engineering" }, { line = 165, name = "Leatherworking" }, { line = 197, name = "Tailoring" },
    { line = 185, name = "Cooking" }, { line = 129, name = "First Aid" },
}

-- Your professions: { [name] = { rank = 152, max = 225 } }
function ns.GetMyProfessions()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        for _, idx in pairs({ GetProfessions() }) do
            local name, _, rank, maxRank, _, _, line = GetProfessionInfo(idx)
            for _, c in ipairs(CRAFTS) do
                if c.line == line then out[c.name] = { rank = rank or 0, max = maxRank or 0 } end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if not isHeader then
                for _, c in ipairs(CRAFTS) do
                    if c.name == name then out[c.name] = { rank = rank or 0, max = maxRank or 0 } end
                end
            end
        end
    end
    return out
end

local page = UI.NewPage(5)
local selected      -- profession shown
local view = "steps"

local stats = UI.StatRow(page, 3)

-- Profession card: click to pick a profession from a list
local menu = CreateFrame("Frame", nil, page, BackdropTemplateMixin and "BackdropTemplate" or nil)
menu:SetFrameStrata("DIALOG")
UI.Skin(menu, T.panel, T.accent)
menu:SetPoint("TOPLEFT", stats[1], "BOTTOMLEFT", 0, -2)
menu:SetWidth(stats[1]:GetWidth())
menu:Hide()
local menuButtons = {}
local function OpenMenu()
    local mine = ns.GetMyProfessions()
    for i, c in ipairs(CRAFTS) do
        local b = menuButtons[i]
        if not b then
            b = UI.Button(menu, "", stats[1]:GetWidth() - 12, 24, "ghost")
            b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 26)
            menuButtons[i] = b
        end
        local m = mine[c.name]
        b:SetLabel((c.name == selected and "> " or "") .. c.name .. (m and format("  (%d)", m.rank) or ""))
        b:SetScript("OnClick", function() selected = c.name; menu:Hide(); page:Refresh() end)
    end
    menu:SetHeight(12 + #CRAFTS * 26)
    menu:Show()
end
do
    local btn = CreateFrame("Button", nil, stats[1])
    btn:SetAllPoints()
    btn:SetScript("OnClick", function() if menu:IsShown() then menu:Hide() else OpenMenu() end end)
    UI.AddHelp(btn, "Profession", "Click to choose which profession to show. Yours are listed with your skill.")
    page:HookScript("OnHide", function() menu:Hide() end)
end

local list = UI.PageList(page, {
    { title = "Step" },
    { title = "Crafts", width = 80, tip = "How many times to craft it. Yellow/green recipes don't always give a point, so this includes the extra crafts." },
    { title = "Have / Recipe", width = 150, tip = "Steps: where the recipe comes from (trainer, vendor, AH) or 'known'. Shopping list: how many you already have (bags + bank)." },
    { title = "Gold", width = 110, tip = "Cost of the materials at your AH prices (vendor price for things vendors sell)." },
}, function(row, e)
    row.cols[1]:SetText(e.itemID and UI.ItemName(e) or (e.name or ""))
    row.cols[2]:SetText(e.a or "")
    row.cols[3]:SetText(e.b or "")
    row.cols[4]:SetText(e.value or "")
end, "No route for this profession yet. It comes with FLAG's price data.", nil, nil, L.PAD + L.STATS_H + 48)

local chips = UI.Segmented(page, {
    { label = "Steps", value = "steps" },
    { label = "Shopping list", value = "shop" },
}, function() return view end, function(v) view = v; list.offset = 0; page:Refresh() end, 150)
chips:SetPoint("TOPLEFT", L.PAD, -L.PAD - L.STATS_H - 10)

local footer = UI.Footer(page)
local info = UI.Text(footer, C.fontSize.normal, T.muted)
info:SetPoint("LEFT", L.PAD, 0)
info:SetPoint("RIGHT", -L.PAD, 0)
info:SetWordWrap(true)

local function Header(text, color) return { isHeader = true, text = text, color = color or T.accent } end
local function M(c) return ns.Money(c or 0, true) end

-- remaining part of a step from your skill (0..1)
local function Remaining(st, skill)
    if skill >= st.to then return 0 end
    if skill <= st.from then return 1 end
    return (st.to - skill) / (st.to - st.from)
end

-- Do you already know this recipe? (recipes are spells)
local function KnowsRecipe(spell)
    if not spell or spell == 0 then return false end
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, spell)
        if ok and known then return true end
    end
    if IsSpellKnown then
        local ok, known = pcall(IsSpellKnown, spell)
        if ok and known then return true end
    end
    return false
end
ns.KnowsRecipe = KnowsRecipe

-- Vendor recipes that a vendor (at least one of them) sells one at a time
-- ("limited supply"): once someone buys it, it's gone from their list until
-- it restocks. Wowhead's WoW: Forever vendor pages (stock 1 or 2), checked
-- 15 Dec 2026 for every vendor recipe in the routes.
local LIMITED = { [11101] = true, [13287] = true, [13288] = true, [13478] = true, [14627] = true,
    [16221] = true, [16224] = true, [5643] = true, [6272] = true, [6401] = true }
-- the recipe's cheapest price on your AH, or nil (none listed / not known)
local function RecipeOnAH(st)
    local it = st.recipeItem and (ns.MarketData().profItems or {})[st.recipeItem]
    local ah = it and ((it.ah or 0) > 0 and it.ah or ((it.price or 0) > 0 and not it.vendor and it.price)) or nil   -- zero-ok: only tests "listed at all"; unknown stays nil
    return ah or nil
end

-- "Trainer", "Vendor 50s", "AH 1g 20s" or "known"
-- Where the RECIPE comes from (not the materials: those are in the tooltip).
-- A vendor recipe sold one at a time gets a "*"; when the AH has it cheaper,
-- the AH price is shown (the vendor may well be sold out).
local function SourceText(st)
    if st.src == "trainer" or not st.src then return "recipe: trainer" end
    if KnowsRecipe(st.spell) then return "recipe known" end
    local cost = ns.Money(st.recipeCost or 0, true)
    if st.src == "vendor" then
        local ah = RecipeOnAH(st)
        if ah and ah < (st.recipeCost or 0) then return "recipe: AH " .. ns.Money(ah, true) end
        return (LIMITED[st.recipeItem] and "recipe: vendor* " or "recipe: vendor ") .. cost
    end
    return "recipe: AH " .. cost
end

-- Vendors from the sync: "name|zone|uiMapID|x|y;..." -> { {name, zone, map, x, y}, ... }
local function ParseVendors(text)
    local out = {}
    for part in (text or ""):gmatch("[^;]+") do
        local name, zone, map, x, y = part:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
        if name and name ~= "" then
            out[#out + 1] = { name = name, zone = zone, map = tonumber(map), x = tonumber(x), y = tonumber(y) }
        end
    end
    return out
end

-- The vendor to send you to: one in the zone you're in, else one on your
-- continent (same parent map), else the first one listed.
local function NearestVendor(vendors)
    if #vendors == 0 then return nil end
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if here then
        for _, v in ipairs(vendors) do if v.map == here and v.x then return v end end
        local function Continent(id)
            local info = id and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            for _ = 1, 4 do
                if not info then return nil end
                if info.mapType == (Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2) then return info.mapID end
                info = info.parentMapID and C_Map.GetMapInfo(info.parentMapID)
            end
        end
        local mine = Continent(here)
        if mine then
            for _, v in ipairs(vendors) do if v.x and Continent(v.map) == mine then return v end end
        end
    end
    for _, v in ipairs(vendors) do if v.x then return v end end
    return vendors[1]
end
ns.NearestVendor, ns.ParseVendors = NearestVendor, ParseVendors   -- (tests)

-- The routes for YOUR faction: the price file is built for one faction's
-- auction house and also carries the other faction's route (its own vendors).
function ns.ProfRoutes()
    local d = ns.MarketData()
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    if d.professionsOther and d.professionsFaction and d.professionsFaction ~= ""
        and mine and mine ~= d.professionsFaction and next(d.professionsOther) then
        return d.professionsOther
    end
    return d.professions or {}
end

-- A material for YOUR faction: its price and whether a vendor of yours sells it.
-- (One material table serves both factions' routes: "vf" says whose vendors
-- sell it, "ah" / "buy" are the two prices. 0 = not known.)
local function MatFor(it)
    if not it then return nil, false end
    if it.vf == nil or it.vf == "" then return (it.price and it.price > 0) and it.price or nil, it.vendor and true or false end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local letter = mine == "Alliance" and "A" or (mine == "Horde" and "H" or nil)
    local sold = (it.buy or 0) > 0 and (letter == nil or it.vf:find(letter, 1, true) ~= nil)
    local ah = (it.ah or 0) > 0 and it.ah or nil
    if sold and (not ah or it.buy <= ah) then return it.buy, true end
    return ah, false
end

local function ParseMats(text)
    local out = {}
    for id, n in (text or ""):gmatch("(%d+):(%d+)") do out[#out + 1] = { tonumber(id), tonumber(n) } end
    return out
end

function page:Refresh()
    local data = ns.ProfRoutes()
    local items = ns.MarketData().profItems or {}
    local mine = ns.GetMyProfessions()
    -- default: your first crafting profession that has a route
    if not selected then
        for _, c in ipairs(CRAFTS) do if mine[c.name] and data[c.name] then selected = c.name; break end end
        selected = selected or "Tailoring"
    end
    local route = data[selected]
    local my = mine[selected]
    local skill = my and my.rank or 0

    -- remaining cost and materials from your current skill
    local remainCost, remainTrain, remainRecipes = 0, 0, 0
    local need = {}
    for _, st in ipairs(route and route.steps or {}) do
        local part = Remaining(st, skill)
        if part > 0 then
            remainCost = remainCost + st.cost * part
            if skill < st.from then remainTrain = remainTrain + (st.train or 0) end
            if (st.recipeCost or 0) > 0 and not KnowsRecipe(st.spell) then remainRecipes = remainRecipes + st.recipeCost end
            for _, m in ipairs(ParseMats(st.mats)) do
                need[m[1]] = (need[m[1]] or 0) + math.ceil(m[2] * part)
            end
        end
    end

    stats[1]:Set("Profession  (click to change)", selected, T.accent)
    stats[2]:Set("Your skill", my and format("%d / %d", skill, my.max) or "not learned", my and T.text or T.muted)
    stats[3]:Set("Gold to reach 300", route and M(remainCost + remainTrain + remainRecipes) or "-", T.positive)

    local rows = {}
    if not route then
        list:SetData(rows); return
    end
    if view == "steps" then
        rows[#rows + 1] = Header(format("CHEAPEST ROUTE  %d -> 300  -  materials %s + training %s + recipes %s",
            skill, M(remainCost), M(remainTrain), M(remainRecipes)))
        for _, st in ipairs(route.steps) do
            local part = Remaining(st, skill)
            local done = part == 0
            local crafts = math.ceil(st.crafts * part)
            local label = format("%d-%d  %s", st.from, st.to, st.name)
            local vendors = (st.src == "vendor" and not KnowsRecipe(st.spell)) and ParseVendors(st.vendors) or {}
            rows[#rows + 1] = {
                vendors = (#vendors > 0 and not done) and vendors or nil,
                itemID = st.makes ~= 0 and st.makes or nil, name = label,
                note = done and "done" or nil,
                a = done and ns.ColorText("done", T.muted) or ("x" .. crafts),
                b = done and "" or ns.ColorText(SourceText(st), (st.src == "trainer" or KnowsRecipe(st.spell)) and T.muted or T.accent),
                value = done and "" or ns.ColorText(M(st.cost * part), T.accent),
                highlight = (not done) and skill >= st.from and skill < st.to,
                tooltip = function(row)
                    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                    GameTooltip:SetText(label, 1, 0.78, 0.25)
                    GameTooltip:AddLine(format("Craft %d times (%s)", crafts, done and "done" or "from your skill"), 0.9, 0.9, 0.9)
                    GameTooltip:AddLine(" ")
                    for _, m in ipairs(ParseMats(st.mats)) do
                        local it = items[m[1]] or {}
                        local n = math.ceil(m[2] * part)
                        -- where to get it: vendors sell some materials; the rest come from the AH
                        -- or from gathering, fishing and drops (the price is the AH's)
                        local price, fromVendor = MatFor(it)
                        local where = fromVendor and "  |cff8c94a3(vendor)|r" or "  |cff8c94a3(AH, or gather / fish it)|r"
                        GameTooltip:AddDoubleLine(format("%dx %s", n, (it.name and it.name ~= "" and it.name) or ("Item #" .. m[1])) .. where,
                            price and M(price * n) or "price unknown", 0.8, 0.8, 0.8, 1, 1, 1)
                    end
                    if (st.train or 0) > 0 then GameTooltip:AddDoubleLine("Learn at trainer", M(st.train), 0.6, 0.6, 0.6, 1, 1, 1) end
                    if st.src and st.src ~= "trainer" then
                        local rname = (items[st.recipeItem] and items[st.recipeItem].name ~= "" and items[st.recipeItem].name) or "the recipe"
                        if KnowsRecipe(st.spell) then
                            GameTooltip:AddLine("You already know this recipe.", 0.3, 0.9, 0.45)
                        elseif st.src == "vendor" then
                            GameTooltip:AddDoubleLine("Buy " .. rname .. " from a vendor", M(st.recipeCost), 1, 0.82, 0.25, 1, 1, 1)
                            if LIMITED[st.recipeItem] then
                                GameTooltip:AddLine("* Sold one at a time: if it's not on the vendor's list, someone bought it. It comes back after a while (often an hour or more).", 1, 0.55, 0.3, true)
                            end
                            local ah = RecipeOnAH(st)
                            if ah then
                                GameTooltip:AddDoubleLine("   or on your AH" .. (ah < (st.recipeCost or 0) and " (cheaper)" or ""), M(ah), 0.3, 0.9, 0.45, 1, 1, 1)
                            end
                            -- WHO sells it to your faction on WoW: Forever, and where
                            for i, v in ipairs(vendors) do
                                if i > 5 then GameTooltip:AddLine(format("   ... and %d more", #vendors - 5), 0.6, 0.6, 0.6); break end
                                GameTooltip:AddDoubleLine("   " .. v.name, (v.zone ~= "" and v.zone or "?") ..
                                    (v.x and format("  %.0f, %.0f", v.x, v.y) or ""), 0.9, 0.9, 0.9, 0.7, 0.7, 0.7)
                            end
                            if #vendors > 0 then
                                GameTooltip:AddLine("Click: map pin on the nearest one.", 0.3, 0.9, 0.45)
                            end
                        else
                            GameTooltip:AddDoubleLine("Buy " .. rname .. " on the AH", M(st.recipeCost), 1, 0.82, 0.25, 1, 1, 1)
                            GameTooltip:AddLine("(it drops in the world; this is the cheapest one on your AH)", 0.6, 0.6, 0.6, true)
                        end
                    end
                    GameTooltip:Show()
                end,
            }
            if st.makes ~= 0 then rows[#rows].name = label end
        end
        if route.gaps and route.gaps ~= "" then
            rows[#rows + 1] = Header("  Skill " .. route.gaps .. ": no trainer recipe - you need a recipe from a vendor or a drop.", T.negative)
        end
        -- without your own hourly sync the route was planned at another auction house's prices
        local ref = ns.MarketData().source == "bundle"
            and "  Planned at a reference auction house's prices - yours can differ; the hourly prices (Settings) plan it for your AH." or ""
        info:SetText("Highlighted = your current step. Uses trainer, vendor and AH recipes (drops only if someone sells them). * = the vendor sells it one at a time. WoW: Forever-only recipes aren't included." .. ref)
    else
        rows[#rows + 1] = Header(format("SHOPPING LIST  %d -> 300", skill))
        local total = 0
        local sorted = {}
        for id, n in pairs(need) do sorted[#sorted + 1] = { id = id, n = n } end
        -- most expensive first; materials with no known price last
        local function Cost(x)
            local price = items[x.id] and items[x.id].price
            return price and price * x.n or -1
        end
        table.sort(sorted, function(x, y) return Cost(x) > Cost(y) end)
        local unpriced = 0
        for _, m in ipairs(sorted) do
            local have = (GetItemCount and GetItemCount(m.id, true)) or 0
            local it = items[m.id] or {}
            local missing = math.max(0, m.n - have)
            -- no price known: "price unknown" (not "have all", and not added as 0)
            local price, fromVendor = MatFor(it)
            local buy = price and missing * price or nil
            local value
            if missing == 0 then value = ns.ColorText("have all", T.positive)
            elseif buy then value = ns.ColorText(M(buy), T.accent); total = total + buy
            else value = ns.ColorText("price unknown", T.muted); unpriced = unpriced + 1 end
            rows[#rows + 1] = { itemID = m.id, name = it.name ~= "" and it.name or nil,
                note = fromVendor and "vendor" or nil,
                a = "x" .. m.n,
                b = have > 0 and ns.ColorText(tostring(have), have >= m.n and T.positive or T.accent) or "0",
                value = value }
        end
        rows[2] = rows[2]   -- keep order
        rows[1] = Header(format("SHOPPING LIST  %d -> 300  -  still to buy: %s%s", skill, M(total),
            unpriced > 0 and format(" + %d without a price", unpriced) or ""))
        info:SetText("Have = bags + bank. 'vendor' = sold by a trade supplies vendor. Click an item at the AH to search it.")
    end
    list:SetData(rows)
end

-- Steps: hover shows the materials of that step
-- Click a step whose recipe a vendor sells: map pin on the nearest vendor.
-- Otherwise (at the AH): search the item.
list.onClick = function(e)
    if not e then return end
    if e.vendors then
        local v = NearestVendor(e.vendors)
        if v and ns.SetWaypoint then ns.SetWaypoint(v.name, v.map, v.x, v.y, v.zone) return end
    end
    if e.itemID then UI.SearchAH(e) end
end

page:SetScript("OnShow", function() page:Refresh() end)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "SKILL_LINES_CHANGED", "TRADE_SKILL_UPDATE", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function() if page:IsShown() then page:Refresh() end end)

-- ---------------------------------------------------------------------
--  Cost box beside the game's crafting window (every profession; the
--  Enchanting window is the game's CraftFrame, the rest TradeSkillFrame):
--  what one craft of the selected recipe costs in materials at your AH
--  prices (vendor price for what trade vendors sell), what you still need
--  to buy, and - when it makes an item - what that sells for.
-- ---------------------------------------------------------------------
local function IDOf(link)
    if type(link) ~= "string" or ns.IsSecret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end
-- one unit's price: (copper, "vendor" / "AH") or nil = no price known
local function UnitPrice(id)
    local pi = (ns.MarketData().profItems or {})[id]
    if pi then
        local p, vend = MatFor(pi)
        if p and p > 0 then return p, vend and "vendor" or "AH" end
    end
    local live = ns.GetLivePrice and ns.GetLivePrice(id)
    if live and live > 0 then return live, "AH" end
    local m = ns.GetMarket(id)
    if m and m.price and m.price > 0 then return m.price, "AH" end
    return nil
end
ns.CraftUnitPrice = UnitPrice   -- (tests)

-- the selected recipe of a crafting window: { name, mats = {{id, name, n, have}}, makes, made }
local API = {
    TradeSkill = { sel = "GetTradeSkillSelectionIndex", num = "GetTradeSkillNumReagents", info = "GetTradeSkillReagentInfo",
        link = "GetTradeSkillReagentItemLink", item = "GetTradeSkillItemLink", made = "GetTradeSkillNumMade", recipe = "GetTradeSkillInfo" },
    Craft = { sel = "GetCraftSelectionIndex", num = "GetCraftNumReagents", info = "GetCraftReagentInfo",
        link = "GetCraftReagentItemLink", item = "GetCraftItemLink", recipe = "GetCraftInfo" },
}
local function Selected(kind)
    local a = API[kind]
    local function Call(fn, ...)
        local f = _G[a[fn] or ""]
        if not f then return nil end
        local r = { pcall(f, ...) }
        if not r[1] then return nil end
        return unpack(r, 2)
    end
    local idx = Call("sel")
    if type(idx) ~= "number" or ns.IsSecret(idx) or idx < 1 then return nil end
    local out = { name = Call("recipe", idx), mats = {} }
    local n = Call("num", idx) or 0
    for r = 1, n do
        local name, _, count, have = Call("info", idx, r)
        local id = IDOf(Call("link", idx, r))
        if id or name then
            out.mats[#out.mats + 1] = { id = id, name = name, n = tonumber(count) or 1, have = tonumber(have) or 0 }
        end
    end
    local made = IDOf(Call("item", idx))
    if made then
        out.makes = made
        local lo, hi = Call("made", idx)
        out.made = math.max(1, floor(((tonumber(lo) or 1) + (tonumber(hi) or tonumber(lo) or 1)) / 2))
    end
    return out
end

local box
-- The box: a title, then a small table - one row per material (icon,
-- "4x Name", have/need, cost) - then the totals. Gold, silver and copper
-- each have their own right-aligned column, so the coins line up.
local W, ROW_H, COIN_G, COIN_S, COIN_C, HAVE_W = 318, 17, 52, 30, 30, 40
local ICON = { g = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:2:0|t", s = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:2:0|t",
    c = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:2:0|t" }
local function Box()
    if box then return box end
    box = CreateFrame("Frame", "FLAGCraftCost", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(W, 60)
    box:SetFrameStrata("HIGH")
    if box.SetBackdrop then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        box:SetBackdropColor(0.04, 0.04, 0.06, 0.94)
        box:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 0.55)
    end
    box.brand = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    box.brand:SetPoint("TOPLEFT", 10, -8)
    box.brand:SetText("FLAG  |cff8c94a3material cost|r")
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    box.title:SetPoint("TOPLEFT", box.brand, "BOTTOMLEFT", 0, -3); box.title:SetWidth(W - 20)
    box.title:SetJustifyH("LEFT"); box.title:SetWordWrap(true); box.title:SetMaxLines(2)
    box.sayLine = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- profit / loss in words
    box.sayLine:Hide()
    box.rows = {}
    box.lines = {}
    return box
end
-- one table row: icon, label, have, and the three coin columns
local function BoxRow(b, i)
    local r = b.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, b)
    r:SetSize(W - 20, ROW_H)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(14, 14); r.icon:SetPoint("LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(false)
    r.c = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.c:SetWidth(COIN_C); r.c:SetJustifyH("RIGHT")
    r.c:SetPoint("RIGHT", 0, 0)
    r.s = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.s:SetWidth(COIN_S); r.s:SetJustifyH("RIGHT")
    r.s:SetPoint("RIGHT", r.c, "LEFT", 0, 0)
    r.g = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.g:SetWidth(COIN_G); r.g:SetJustifyH("RIGHT")
    r.g:SetPoint("RIGHT", r.s, "LEFT", 0, 0)
    r.have = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.have:SetWidth(HAVE_W); r.have:SetJustifyH("RIGHT")
    r.have:SetPoint("RIGHT", r.g, "LEFT", -6, 0)
    r.note = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.note:SetJustifyH("RIGHT")
    r.note:SetPoint("RIGHT", 0, 0)
    b.rows[i] = r
    return r
end
-- a coin amount into the three columns ("" for a zero part; the gold
-- column alone for 100g+, copper dropped from 1g+ - easier to read)
local function SetCoins(r, copper, color)
    local hex = color and format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255) or ""
    local g, sv, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
    if g >= 100 then sv, c = 0, 0 elseif g >= 1 then c = 0 end
    r.g:SetText(g > 0 and (hex .. g .. ICON.g) or "")
    r.s:SetText(sv > 0 and (hex .. sv .. ICON.s) or "")
    r.c:SetText((c > 0 or copper == 0) and (hex .. c .. ICON.c) or "")
    r.note:SetText("")
end
local function SetNote(r, text)
    r.g:SetText(""); r.s:SetText(""); r.c:SetText("")
    r.note:SetText(text)
end

-- The game's newer Professions window (WoW: Forever uses it): the recipe
-- comes from C_TradeSkillUI by its recipe ID.
local function HaveCount(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    local ok, n = pcall(f, id, true)
    if ok and type(n) == "number" and not ns.IsSecret(n) then return n end
    return 0   -- zero-ok: unknown count = assume you still need to buy it
end
local function SelectedRecipe(recipeID)
    if not (recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
    local ok, sc = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not ok or type(sc) ~= "table" then return nil end
    local out = { name = sc.name, mats = {} }
    for _, slot in ipairs(sc.reagentSlotSchematics or {}) do
        -- basic reagents only (not optional / "item to enchant" slots)
        local E = Enum and Enum.CraftingReagentType
        local basic = slot.required ~= false and (not (E and E.Basic) or slot.reagentType == E.Basic)
        local r = slot.reagents and slot.reagents[1]
        if basic and r and r.itemID and (slot.quantityRequired or 0) > 0 then
            local id = r.itemID
            local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id))
            if not name and ns.RequestItem then ns.RequestItem(id) end
            out.mats[#out.mats + 1] = { id = id, name = name, n = slot.quantityRequired, have = HaveCount(id) }
        end
    end
    if sc.outputItemID and sc.outputItemID > 0 then
        out.makes = sc.outputItemID
        out.made = math.max(1, floor(((sc.quantityMin or 1) + (sc.quantityMax or sc.quantityMin or 1)) / 2))
    end
    return out
end
ns.CraftSelectedRecipe = SelectedRecipe   -- (tests)

-- Where the box goes: right of the profession window, else below it, else
-- left of it - the first spot that is on screen and clear of other open
-- windows (the character window opens right where "right" is). It moves
-- again when one of those windows opens or closes.
local OTHER = { "CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "PlayerTalentFrame", "TalentFrame",
    "MerchantFrame", "BankFrame", "MailFrame", "AuctionHouseFrame", "AuctionFrame", "QuestFrame", "GossipFrame",
    "FriendsFrame", "CommunitiesFrame", "GuildFrame", "PVEFrame", "InspectFrame", "TradeFrame", "DressUpFrame",
    "AchievementFrame", "CollectionsJournal", "EncounterJournal", "QuestLogFrame", "ClassTrainerFrame",
    "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3", "ContainerFrame4",
    "ContainerFrame5", "ContainerFrame6", "TradeSkillFrame", "CraftFrame", "ProfessionsFrame" }
local watched = {}
local function Rect(f)
    if not (f and f.IsVisible and f:IsVisible() and f.GetLeft) then return nil end
    local l, r, t, bt = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (l and r and t and bt) or ns.IsSecret(l) or ns.IsSecret(t) then return nil end
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    return l * k, r * k, t * k, bt * k
end
local function Overlap(a, bx)
    local w = math.min(a[2], bx[2]) - math.max(a[1], bx[1])
    local h = math.min(a[3], bx[3]) - math.max(a[4], bx[4])
    return (w > 0 and h > 0) and w * h or 0
end
local function PlaceBox(b, frame, kind)
    local fl, fr, ft, fb = Rect(frame)
    b:ClearAllPoints()
    -- the Professions window has a column of profession tabs down its right
    -- edge: sit to the right of those, not on them
    local dx = kind == "Professions" and 66 or 4
    if not fl then b:SetPoint("TOPLEFT", frame, "TOPRIGHT", dx, -30) return end
    local bw, bh = b:GetWidth(), b:GetHeight()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local spots = {
        { "TOPLEFT", "TOPRIGHT", dx, -30, fr + dx, ft - 30 },
        { "TOPLEFT", "BOTTOMLEFT", 0, -4, fl, fb - 4 },
        { "TOPRIGHT", "TOPLEFT", -4, -30, fl - 4 - bw, ft - 30 },
    }
    local others = {}
    for _, name in ipairs(OTHER) do
        local f = _G[name]
        if f and f ~= frame then
            if not watched[f] and f.HookScript then
                watched[f] = true
                local again = function() if b:IsShown() and b.kind then local pf = _G[b.kind .. "Frame"]; if pf and pf:IsVisible() then PlaceBox(b, pf, b.kind) end end end
                pcall(f.HookScript, f, "OnShow", again)
                pcall(f.HookScript, f, "OnHide", again)
            end
            local l, r, t, bt = Rect(f)
            if l then others[#others + 1] = { l, r, t, bt } end
        end
    end
    local best, bestCost
    for i, sp in ipairs(spots) do
        local box = { sp[5], sp[5] + bw, sp[6], sp[6] - bh }
        local cost = 0
        if box[1] < 0 or box[2] > sw or box[3] > sh or box[4] < 0 then cost = 1e9 end   -- off screen
        for _, o in ipairs(others) do cost = cost + Overlap(box, o) end
        cost = cost + i      -- same cost: the earlier spot wins
        if not bestCost or cost < bestCost then best, bestCost = sp, cost end
    end
    b:SetPoint(best[1], frame, best[2], best[3], best[4])
end

local lastRecipe
local function Fill(kind, recipeID)
    local frame = _G[kind .. "Frame"]
    if not (ns.db and ns.db.craftCost ~= false) or not (frame and frame:IsVisible()) then if box then box:Hide() end return end
    local s
    if kind == "Professions" then
        recipeID = recipeID or lastRecipe
        if not recipeID then
            local form = frame.CraftingPage and frame.CraftingPage.SchematicForm
            local ok, info = pcall(function() return form and form.GetRecipeInfo and form:GetRecipeInfo() end)
            recipeID = ok and type(info) == "table" and info.recipeID or nil
        end
        lastRecipe = recipeID
        s = SelectedRecipe(recipeID)
    else
        s = Selected(kind)
    end
    local b = Box()
    if not s or #s.mats == 0 then b:Hide() return end
    local n, y = 0, 0
    for _, r in ipairs(b.rows) do r:Hide() end
    for _, l in ipairs(b.lines) do l:Hide() end
    if b.sayLine then b.sayLine:Hide() end
    local title = type(s.name) == "string" and not ns.IsSecret(s.name) and s.name or ""
    b.title:SetText(title)
    local th = b.title:GetStringHeight()
    if not th or ns.IsSecret(th) or th < 10 then th = 14 end
    y = -(8 + 12 + 3 + th + 8)
    local function Row(icon, label, color)
        n = n + 1
        local r = BoxRow(b, n)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y)
        y = y - ROW_H
        r.icon:SetShown(icon ~= nil); if icon then r.icon:SetTexture(icon) end
        r.label:ClearAllPoints()
        r.label:SetPoint("LEFT", icon and 19 or 0, 0); r.label:SetPoint("RIGHT", r.have, "LEFT", -4, 0)
        r.label:SetText(label)
        local c = color or { 0.92, 0.92, 0.92 }
        r.label:SetTextColor(c[1], c[2], c[3])
        r.have:SetText("")
        r:Show()
        return r
    end
    local function Line()
        local i = 0
        for k, l in ipairs(b.lines) do if not l:IsShown() then i = k break end end
        local l = b.lines[i]
        if not l then l = b:CreateTexture(nil, "ARTWORK"); b.lines[#b.lines + 1] = l end
        l:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 0.25)
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", 10, y - 3); l:SetPoint("TOPRIGHT", -10, y - 3); l:SetHeight(1)
        l:Show()
        y = y - 7
    end
    -- column heads
    local head = Row(nil, "MATERIAL", { 0.55, 0.58, 0.64 })
    head.have:SetText("|cff8c94a3HAVE|r"); SetNote(head, "|cff8c94a3COST|r")
    local total, toBuy, missing, shortUnknown = 0, 0, 0, 0
    for _, m in ipairs(s.mats) do
        local p, where = nil, nil
        if m.id then p, where = UnitPrice(m.id) end
        local short = math.max(0, m.n - m.have)
        local icon = m.id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(m.id)) or (GetItemIcon and GetItemIcon(m.id))) or nil
        local r = Row(icon or 134400, format("%dx %s%s", m.n, m.name or ("Item #" .. tostring(m.id)), where == "vendor" and " |cff8c94a3vendor|r" or ""))
        r.have:SetText(format("%s%d/%d|r", short == 0 and "|cff4cd964" or "|cffcfd3da", math.min(m.have, 999), m.n))
        if p then
            total = total + p * m.n
            toBuy = toBuy + p * short
            SetCoins(r, p * m.n)
        else
            missing = missing + 1
            if short > 0 then shortUnknown = shortUnknown + 1 end
            SetNote(r, "|cff8c94a3no price|r")
        end
    end
    Line()
    local tr = Row(nil, missing > 0 and "Total  |cff8c94a3(at least)|r" or "Total, one craft", { 1, 0.82, 0.25 })
    if missing > 0 and total == 0 then SetNote(tr, "|cff8c94a3price unknown|r")
    else SetCoins(tr, total, { 1, 0.82, 0.25 }) end
    if toBuy == 0 and shortUnknown == 0 then
        SetNote(Row(nil, "You have every material", T.positive), "|cff4cd964ready|r")
    elseif toBuy == 0 then
        SetNote(Row(nil, "Still to buy"), "|cff8c94a3price unknown|r")
    elseif toBuy ~= total or shortUnknown > 0 then
        SetCoins(Row(nil, shortUnknown > 0 and "Still to buy  |cff8c94a3(at least)|r" or "Still to buy"), toBuy)
    end
    if s.makes then
        local p = UnitPrice(s.makes)
        if p then
            local worth = floor(p * s.made * (1 - (C.ahCut or 0.05)))
            SetCoins(Row(nil, format("Sells for%s, after AH cut", s.made > 1 and format(" (x%d)", s.made) or "")), worth)
            if missing == 0 then
                local diff = worth - total
                Line()
                local pr = Row(nil, diff >= 0 and "Profit per craft" or "Loss per craft", diff >= 0 and T.positive or T.negative)
                SetCoins(pr, math.abs(diff), diff >= 0 and T.positive or T.negative)
                -- say it in words, on its own wrapping line
                b.sayLine:SetWidth(W - 20); b.sayLine:SetJustifyH("LEFT"); b.sayLine:SetWordWrap(true)
                b.sayLine:ClearAllPoints(); b.sayLine:SetPoint("TOPLEFT", 10, y - 3)
                b.sayLine:SetText(diff >= 0
                    and "|cff8c94a3Crafting it and selling it on the AH makes money.|r"
                    or "|cff8c94a3The materials cost more than the finished item sells for. If you just want the item, buy it on the AH - it's cheaper. Craft it only for skill points.|r")
                b.sayLine:Show()
                local h = b.sayLine:GetStringHeight()
                if not h or ns.IsSecret(h) or h < 10 then h = 26 end
                y = y - 3 - h - 2
            end
        end
    end
    b:SetHeight(math.ceil(-y + 8))
    b.kind = kind
    PlaceBox(b, frame, kind)
    b:Show()
end
ns.FillCraftCost = Fill   -- (tests)

local hooked = {}
local HookProfessions
local function Hook(kind)
    local frame = _G[kind .. "Frame"]
    if hooked[kind] or not frame then return end
    hooked[kind] = true
    local fn = kind .. "Frame_SetSelection"
    if _G[fn] then hooksecurefunc(fn, function() Fill(kind) end) end
    frame:HookScript("OnShow", function() Fill(kind) end)
    frame:HookScript("OnHide", function() if box then box:Hide() end end)
end
-- the newer Professions window: picking a recipe fires an EventRegistry event
HookProfessions = function()
    local frame = _G.ProfessionsFrame
    if hooked.Professions or not frame then return end
    hooked.Professions = true
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback, EventRegistry, "ProfessionsRecipeListMixin.Event.OnRecipeSelected",
            function(_, info) Fill("Professions", type(info) == "table" and info.recipeID or nil) end, box or Box())
    end
    frame:HookScript("OnShow", function() lastRecipe = nil; Fill("Professions") end)
    frame:HookScript("OnHide", function() if box then box:Hide() end end)
end
local cev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "TRADE_SKILL_UPDATE", "CRAFT_UPDATE", "TRADE_SKILL_SHOW", "CRAFT_SHOW", "BAG_UPDATE_DELAYED" }) do pcall(cev.RegisterEvent, cev, e) end
cev:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "Blizzard_TradeSkillUI" then Hook("TradeSkill") elseif name == "Blizzard_CraftUI" then Hook("Craft")
        elseif name == "Blizzard_Professions" then HookProfessions() end
        return
    end
    Hook("TradeSkill"); Hook("Craft"); HookProfessions()
    if ProfessionsFrame and ProfessionsFrame:IsVisible() then Fill("Professions")
    elseif CraftFrame and CraftFrame:IsVisible() then Fill("Craft") elseif TradeSkillFrame and TradeSkillFrame:IsVisible() then Fill("TradeSkill") end
end)
