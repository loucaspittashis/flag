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

-- "Trainer", "Vendor 50s", "AH 1g 20s" or "known"
-- Where the RECIPE comes from (not the materials: those are in the tooltip)
local function SourceText(st)
    if st.src == "trainer" or not st.src then return "recipe: trainer" end
    if KnowsRecipe(st.spell) then return "recipe known" end
    local cost = ns.Money(st.recipeCost or 0, true)
    return (st.src == "vendor" and "recipe: vendor " or "recipe: AH ") .. cost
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
        info:SetText("Highlighted = your current step. Uses trainer, vendor and AH recipes (drops only if someone sells them). WoW: Forever-only recipes aren't included." .. ref)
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
