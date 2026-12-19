-- =====================================================================
--  Talent Compass - Core.lua
--  * reads your real talent tree (WoW: Forever: one tree, 3 classic columns)
--  * light overlay on the game's talent buttons: NEXT frame + "+N" badges
--  * Compass tips inside each talent's tooltip
--  * a Compass tab docked beside the talent window: next point, coming up,
--    optional talents, stats, notes, options, share codes
--  * a small card when you level up with a talent point to spend
--  /tc        open the Compass tab        /tc check   check the plan
--  /tc dump   save the whole tree to TalentCompassDB (for verifying guides)
-- =====================================================================
local ADDON, ns = ...
local format, floor = string.format, math.floor
local GREEN = { 0.30, 0.85, 0.45 }
local BLUE = { 0.40, 0.70, 1.00 }   -- optional talents
local C_muted = { 0.58, 0.61, 0.68 }
local RESPEC_HEX = "|cff7f99bf"       -- grey-blue: points you'd spend after a respec

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffc840FLAG|r |cff4cd964Talent Compass:|r " .. tostring(msg)) end

-- ---------------------------------------------------------------------
--  The real tree
-- ---------------------------------------------------------------------
local function SpellName(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n then return n end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, spellID)
        if ok and n then return n end
    end
end

local function SpellText(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellDescription then
        local ok, d = pcall(C_Spell.GetSpellDescription, spellID)
        if ok and d and d ~= "" then return d end
    end
    if GetSpellDescription then
        local ok, d = pcall(GetSpellDescription, spellID)
        if ok and d and d ~= "" then return d end
    end
end

-- talents whose name the game hasn't loaded yet: [spellID] = true
-- (asked for once; SPELL_DATA_LOAD_RESULT then refreshes the Compass)
local pendingNames = {}
local function RequestName(spellID)
    if not spellID or pendingNames[spellID] then return end
    pendingNames[spellID] = true
    if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spellID) end
end

-- { byName = { [lower name] = node }, list = { node... }, unnamed = count }
-- node = { nodeID, name, spellID, rank, max, x, y, col (1-3), row }
-- name is nil while the game hasn't loaded it: the node still counts (ranks,
-- position, share codes), it just can't be matched to a build by name yet.
local function ReadTreeNow()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return nil, "no talent API" end
    local okID, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not okID or not configID then return nil, "no active talent config" end
    local okCfg, cfg = pcall(C_Traits.GetConfigInfo, configID)
    if not okCfg or not cfg or not cfg.treeIDs then return nil, "no talent tree" end
    local list, unnamed = {}, 0
    for _, treeID in ipairs(cfg.treeIDs) do
        local okN, nodeIDs = pcall(C_Traits.GetTreeNodes, treeID)
        for _, nodeID in ipairs(okN and nodeIDs or {}) do
            local okI, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            if okI and ni and ni.entryIDs and ni.entryIDs[1] then
                local okE, entry = pcall(C_Traits.GetEntryInfo, configID, ni.entryIDs[1])
                local defID = okE and entry and entry.definitionID
                local okD, def = pcall(C_Traits.GetDefinitionInfo, defID)
                local spellID = okD and def and (def.spellID or def.overriddenSpellID)
                local name = (okD and def and def.overrideName) or SpellName(spellID)
                if not name then unnamed = unnamed + 1; RequestName(spellID) end
                list[#list + 1] = { nodeID = nodeID, name = name, spellID = spellID,
                    rank = ni.ranksPurchased or ni.currentRank or ni.activeRank or 0,   -- zero-ok: no rank bought yet
                    max = ni.maxRanks or 1, x = ni.posX or 0, y = ni.posY or 0 }
            end
        end
    end
    if #list == 0 then return nil, "tree has no talents" end
    -- the points you can spend right now, as the game itself counts them
    -- (nil = the game didn't say: then they're worked out from your level)
    local free
    if C_Traits.GetTreeCurrencyInfo then
        for _, treeID in ipairs(cfg.treeIDs) do
            local okC, cur = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
            local q = okC and type(cur) == "table" and cur[1] and cur[1].quantity
            if type(q) == "number" and not (issecretvalue and issecretvalue(q)) then free = (free or 0) + q end
        end
    end
    -- 3 classic columns by position; rows by position inside each column
    local minX, maxX = math.huge, -math.huge
    for _, n in ipairs(list) do minX, maxX = math.min(minX, n.x), math.max(maxX, n.x) end
    local rowsOf = { {}, {}, {} }
    for _, n in ipairs(list) do
        n.col = (maxX > minX) and math.min(3, floor((n.x - minX) / (maxX - minX + 1) * 3) + 1) or 1
        rowsOf[n.col][n.y] = true
    end
    for c = 1, 3 do
        local ys = {}
        for y in pairs(rowsOf[c]) do ys[#ys + 1] = y end
        table.sort(ys)
        local rank = {}
        for i, y in ipairs(ys) do rank[y] = i end
        rowsOf[c] = rank
    end
    local byName = {}
    for _, n in ipairs(list) do
        n.row = rowsOf[n.col][n.y] or 1
        if n.name then byName[n.name:lower()] = n end
    end
    return { list = list, byName = byName, configID = configID, free = free, unnamed = unnamed }
end

-- One read of the tree, kept until the talents, the points or your level
-- change (the events below). FLAG asks for your build per item it scores and
-- the respec planner refreshes every second: they all share this read.
-- A failed read isn't kept, and a kept one is re-read after 10 s anyway in
-- case the game skipped an event.
local cachedTree, cachedAt
local function ReadTree()
    local now = GetTime and GetTime()
    if cachedTree and not (now and cachedAt and now - cachedAt > 10) then return cachedTree end
    local tree, err = ReadTreeNow()
    cachedTree, cachedAt = tree, now
    return tree, err
end
local function InvalidateTree() cachedTree = nil end
ns.ReadTree, ns.InvalidateTree = ReadTree, InvalidateTree
-- a talent name the game just loaded: was it one we were waiting for?
-- (a failed load stays "asked", so it isn't asked again and again)
function ns.NameLoaded(spellID, success)
    if success == false then return false end
    if spellID == nil or pendingNames[spellID] then
        if spellID then pendingNames[spellID] = nil end
        return true
    end
    return false
end

-- ---------------------------------------------------------------------
--  The plan vs. your tree
-- ---------------------------------------------------------------------
-- classic tree order per class (1/2/3 = left/middle/right)
local TREES = {
    WARRIOR = { "Arms", "Fury", "Protection" },     PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER  = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST  = { "Discipline", "Holy", "Shadow" },   SHAMAN  = { "Elemental", "Enhancement", "Restoration" },
    MAGE    = { "Arcane", "Fire", "Frost" },        WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID   = { "Balance", "Feral", "Restoration" },
}
local function MyClass() return select(2, UnitClass("player")) end
local function TreeNames() return TREES[MyClass()] or { "Left", "Middle", "Right" } end
ns.TreeNames = TreeNames

-- every build for your class: the built-in plans + a shared build you loaded
local function AllPlans()
    local class = MyClass()
    local list = {}
    for _, p in ipairs(ns.Plans[class] or {}) do list[#list + 1] = p end
    -- the shared build is per character (it used to be one per class for the
    -- whole account, so loading a code on one character changed it on alts):
    -- a character already following the old one keeps a copy of it
    local c = ns.Char()
    local custom = c.custom
    if not custom and c.plan == "custom_shared" and TalentCompassDB and TalentCompassDB.custom and TalentCompassDB.custom[class] then
        custom = TalentCompassDB.custom[class]
        c.custom = custom
    end
    if custom and custom.points and #custom.points > 0 then list[#list + 1] = custom end
    return list
end
ns.AllPlans = AllPlans

-- Build choices are per character (they used to be one account-wide key, so
-- picking a build on one character changed every other one). The old
-- account-wide pick is adopted once by an existing character (level 10+, so
-- it had talents back then) whose class has that build - a new character
-- starts with no pick of its own.
function ns.Char()
    TalentCompassDB = TalentCompassDB or {}
    TalentCompassDB.chars = TalentCompassDB.chars or {}
    -- before login the name and level aren't known yet: a throwaway entry
    if IsLoggedIn and not IsLoggedIn() then return {} end
    local key = (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")
    local c = TalentCompassDB.chars[key]
    if not c then
        c = {}
        local class = MyClass()
        local function Mine(k)
            if not k then return nil end
            for _, p in ipairs(ns.Plans[class] or {}) do if p.key == k then return k end end
            if k == "custom_shared" and TalentCompassDB.custom and TalentCompassDB.custom[class] then return k end
        end
        local level = UnitLevel and UnitLevel("player")
        if type(level) == "number" and level >= 10 then
            c.plan, c.secondPlan = Mine(TalentCompassDB.plan), Mine(TalentCompassDB.secondPlan)
        end
        TalentCompassDB.chars[key] = c
    end
    return c
end

local function CurrentPlan()
    local plans = AllPlans()
    if #plans == 0 then return nil end
    local want = ns.Char().plan
    for _, p in ipairs(plans) do if p.key == want then return p end end
    -- no choice yet: a leveling build below 60, an endgame build at 60,
    -- in the tree you've put the most points in
    local atCap = (UnitLevel("player") or 1) >= 60
    local tree = ns.ReadTree and ns.ReadTree()
    local mine = { 0, 0, 0 }
    for _, n in ipairs(tree and tree.list or {}) do mine[n.col] = mine[n.col] + n.rank end
    local myMain = (mine[1] + mine[2] + mine[3] > 0) and ((mine[2] >= mine[1] and mine[2] >= mine[3]) and 2 or (mine[1] >= mine[3] and 1 or 3))
    local best, bestScore = plans[1], -1
    for i, p in ipairs(plans) do
      if not p.alt then   -- "More builds" (Wowhead alternatives) are only picked by you
        local leveling = p.key:find("leveling") ~= nil
        local score = 0
        if leveling ~= atCap then score = score + 2 end
        if p.mode == "PvE" then score = score + 1 end
        if myMain and ns.MainTree(p) == myMain then score = score + 4 end
        if score > bestScore then best, bestScore = p, score end
      end
    end
    return best
end

-- How well your spent talents fit a build: points you have that it also wants
local function FitScore(p, tree)
    local want = {}
    for _, pt in ipairs(p.points or {}) do
        local k = tostring(pt[1]):lower()
        want[k] = (want[k] or 0) + pt[2]
    end
    local fit = 0
    for _, n in ipairs(tree and tree.list or {}) do
        if n.rank > 0 and n.name then fit = fit + math.min(n.rank, want[n.name:lower()] or 0) end   -- zero-ok: a talent the build doesn't want
    end
    return fit
end

-- A build (main or "More builds") your talents fit clearly better than the one
-- picked - e.g. you follow Soul Link but the Compass shows another Affliction
-- build. nil when the pick fits well, or you said "Keep this build".
local function BetterMatch(plan, tree)
    if not (plan and tree and tree.list) then return nil end
    local spent = 0
    for _, n in ipairs(tree.list) do spent = spent + n.rank end
    if spent < 10 then return nil end
    local mine = FitScore(plan, tree)
    local best, bestFit = nil, mine
    for _, p in ipairs(AllPlans()) do
        if p ~= plan then
            local f = FitScore(p, tree)
            if f > bestFit then best, bestFit = p, f end
        end
    end
    -- clearly better: at least 5 more of your points fit, and most of your points fit it
    if best and bestFit - mine >= 5 and bestFit >= spent * 0.8 then
        local c = ns.Char()
        if c.keepBuild == plan.key .. ">" .. best.key then return nil end
        return best, bestFit, mine, spent
    end
end
ns.BetterMatch = BetterMatch

-- the tree a plan puts the most points in (1/2/3)
function ns.MainTree(p)
    local per = { 0, 0, 0 }
    for _, pt in ipairs(p.points or {}) do
        if per[pt[3]] then per[pt[3]] = per[pt[3]] + pt[2] end
    end
    local t = 1
    for i = 2, 3 do if per[i] > per[t] then t = i end end
    return t
end
ns.CurrentPlan = CurrentPlan

-- expand the plan into single points: { talent, wantRank, level, entry }
-- The plan's points, with any optional talent you took swapped in for the
-- talent it replaces (so the Compass follows your choice instead of nagging)
local function PointsFor(plan, tree)
    local points = plan.points
    if not (plan.optional and tree) then return points end
    local swaps, opts = {}, {}   -- opts: replaced talent -> the optionals you took instead, in order
    for _, o in ipairs(plan.optional) do
        local node = tree.byName[o[1]:lower()]
        -- a talent can be in the build AND be an optional extra ("Anticipation 2,
        -- optionally 5"): only ranks beyond the build's own count as "you chose the swap"
        local base = 0
        for _, pt in ipairs(points) do if pt[1] == o[1] then base = base + pt[2] end end
        local extra = node and (node.rank - base) or 0   -- zero-ok: talent not in the tree = not taken
        -- one rank taken = you chose it: all its ranks replace the other talent
        -- (rank 1 of 3 must not send you back to the talent it replaces)
        if extra > 0 and o.instead then
            swaps[o.instead] = (swaps[o.instead] or 0) + o[2]
            -- two optionals can replace the same talent (Scatter Shot AND
            -- Efficiency): keep both, each with its own ranks
            local l = opts[o.instead] or {}
            opts[o.instead] = l
            l[#l + 1] = { o = o, left = o[2] }
        end
    end
    if not next(swaps) then return points end
    local out = {}
    -- take the swapped ranks off the END of the replaced talent's entries
    local left = {}
    for k, v in pairs(swaps) do left[k] = v end
    for i = #points, 1, -1 do
        local p = points[i]
        local cut = left[p[1]] and math.min(left[p[1]], p[2]) or 0   -- zero-ok: no optional replaces this talent
        if cut > 0 then
            left[p[1]] = left[p[1]] - cut
            local ins, rem = {}, cut
            for _, e in ipairs(opts[p[1]] or {}) do
                if rem <= 0 then break end
                local take = math.min(e.left, rem)
                if take > 0 then
                    e.left, rem = e.left - take, rem - take
                    ins[#ins + 1] = { e.o[1], take, e.o[3], e.o[4], optional = true }
                end
            end
            for j = #ins, 1, -1 do table.insert(out, 1, ins[j]) end
            if p[2] - cut > 0 then table.insert(out, 1, { p[1], p[2] - cut, p[3], p[4] }) end
        else
            table.insert(out, 1, p)
        end
    end
    return out
end

local function Steps(plan, tree)
    local steps, have = {}, {}
    for _, p in ipairs(PointsFor(plan, tree)) do
        for _ = 1, p[2] do
            have[p[1]] = (have[p[1]] or 0) + 1
            steps[#steps + 1] = { name = p[1], want = have[p[1]], level = 9 + #steps + 1, entry = p }
        end
    end
    return steps
end

-- next point, first level each talent is planned at, off-plan talents
local function Analyse(tree, plan)
    local steps = Steps(plan, tree)
    local nextStep, firstLevel, planned, dueNow, entryEnd = nil, {}, {}, {}, {}
    local myLevel = UnitLevel("player") or 60
    -- Planned talents the game's tree doesn't have (removed or renamed by a game
    -- update, or a non-English client) or has fewer ranks of: skipped, so the
    -- guide never freezes on a point you can't take. Listed in "outdated".
    -- While some talent names are still loading, a talent we can't find may
    -- just be one of those: skipped for now, never called out of date.
    local outdated, outSeen, usable = {}, {}, {}
    local loading = tree and (tree.unnamed or 0) > 0   -- zero-ok: no count = every name read
    local waiting = false
    local waitPos, blocked
    for i, s in ipairs(steps) do
        s.pos = i
        local node = tree and tree.byName[s.name:lower()]
        if tree and not node and loading then
            waiting = true
            waitPos = waitPos or i
        elseif tree and (not node or s.want > node.max) then
            if not outSeen[s.name] then outSeen[s.name] = true; outdated[#outdated + 1] = s.name end
        else
            usable[#usable + 1] = s
            s.level = 9 + #usable   -- skipped points don't push the later ones back
        end
    end
    for _, s in ipairs(usable) do
        local key = s.name:lower()
        planned[key] = math.max(planned[key] or 0, s.want)
        entryEnd[s.entry] = s.want
        if s.level <= myLevel then dueNow[key] = math.max(dueNow[key] or 0, s.want) end
        local node = tree and tree.byName[key]
        local rank = node and node.rank or 0
        if not nextStep and not blocked and rank < s.want then
            -- a planned talent before it isn't loaded yet: it may be the real
            -- next point, so suggest nothing until the names are in
            if waitPos and waitPos < s.pos then blocked = true else nextStep = s end
        end
        if rank < s.want and not firstLevel[key] then firstLevel[key] = s.level end
    end
    local offPlan = {}
    for _, n in ipairs(tree and tree.list or {}) do
        if n.rank > 0 and n.name and not planned[n.name:lower()] then offPlan[#offPlan + 1] = n end
    end
    -- What the tree markers may show: only points you really have. "now" =
    -- points free right now, "all" = every point you still get up to level 60.
    -- Points spent off-plan are gone, so a plan's later talents that no longer
    -- fit get no marker (they'd need a respec) - the numbers always add up.
    local spent = 0
    for _, n in ipairs(tree and tree.list or {}) do spent = spent + n.rank end
    -- the game's own count of free points wins: counting from your level
    -- goes wrong when a talent's name isn't loaded yet (its points go uncounted)
    local freeNow = math.max(0, myLevel - 9 - spent)
    local freeAll = math.max(0, 60 - 9 - spent)
    if tree and tree.free then
        freeNow = math.max(0, tree.free)
        freeAll = freeNow + math.max(0, 60 - myLevel)
    end
    local markNow, markAll, markRespec, missing = {}, {}, {}, 0
    for _, s in ipairs(usable) do
        local key = s.name:lower()
        local node = tree and tree.byName[key]
        if node and node.rank < s.want then
            missing = missing + 1
            if missing <= freeAll then markAll[key] = (markAll[key] or 0) + 1
            else markRespec[key] = (markRespec[key] or 0) + 1 end   -- only after a respec
            if missing <= freeNow then markNow[key] = (markNow[key] or 0) + 1 end
        end
    end
    -- Respec preview (picking another spec's build to plan a respec): when
    -- your talents mostly follow something else, the tree shows the WHOLE
    -- build - every talent with all its points - in the "after a respec"
    -- colour instead of the few points that still fit. When you follow the
    -- build but some points no longer fit, only those get that colour.
    local spentAll, fits = 0, 0
    for _, n in ipairs(tree and tree.list or {}) do
        spentAll = spentAll + n.rank
        if n.name then fits = fits + math.min(n.rank, planned[n.name:lower()] or 0) end   -- zero-ok: not in the build
    end
    local respec = nil
    if tree and spentAll - fits >= 5 and fits < spentAll * 0.7 then
        respec = "full"
        markNow, markAll, markRespec = {}, {}, {}
        for key, want in pairs(planned) do markRespec[key] = want end
    elseif missing > freeAll then
        respec = "rest"
    end
    -- final split from the plan itself (not from the guide's claim)
    local split = { 0, 0, 0 }
    for _, p in ipairs(plan.points) do
        local node = tree and tree.byName[p[1]:lower()]
        local col = node and node.col or p[3]
        split[col] = split[col] + p[2]
    end
    local optional = {}
    for _, o in ipairs(plan.optional or {}) do
        local key = o[1]:lower()
        local node = tree and tree.byName[key]
        if not planned[key] then
            optional[key] = { name = o[1], ranks = o[2], why = o[4], instead = o.instead,
                              taken = node and node.rank or 0 }
        end
    end
    return { steps = usable, nextStep = nextStep, firstLevel = firstLevel, offPlan = offPlan, split = split,
             planned = planned, dueNow = dueNow, entryEnd = entryEnd, optional = optional, outdated = outdated,
             markNow = markNow, markAll = markAll, freeNow = freeNow, freeAll = freeAll, missing = missing,
             markRespec = markRespec, respec = respec, spent = spentAll, fits = fits, waiting = waiting }
end

ns.PointsFor, ns.Analyse = PointsFor, Analyse   -- (tests)

-- Does a plan fit the real tree? names, ranks, columns, row unlocks.
-- Returns every problem as a line, and the row-unlock ones also as
-- { name, need, tree, have } (share codes are checked with these).
local function PlanProblems(plan, tree)
    local problems, rowProblems, seen, spentIn = {}, {}, {}, { 0, 0, 0 }
    local TREE_SHORT = TreeNames()
    local TREE = { "left (" .. TREE_SHORT[1] .. ")", "middle (" .. TREE_SHORT[2] .. ")", "right (" .. TREE_SHORT[3] .. ")" }
    local loading = (tree.unnamed or 0) > 0   -- zero-ok: no count = every name read
    for _, s in ipairs(Steps(plan, tree)) do
        local node = tree.byName[s.name:lower()]
        if not node then
            if not seen[s.name] then
                problems[#problems + 1] = loading and format("'%s' not found yet - some talent names are still loading, try again in a moment.", s.name)
                    or format("'%s' isn't in your talent tree.", s.name)
            end
            seen[s.name] = true
        else
            if s.want > node.max and not seen[s.name .. "rank"] then
                problems[#problems + 1] = format("'%s' has %d ranks, the plan wants %d.", s.name, node.max, s.want)
                seen[s.name .. "rank"] = true
            end
            if node.col ~= s.entry[3] and not seen[s.name .. "col"] then
                problems[#problems + 1] = format("'%s' is in the %s tree, the guide says %s.", s.name, TREE[node.col], TREE[s.entry[3]])
                seen[s.name .. "col"] = true
            end
            -- classic rule: row N needs 5 x (N-1) points in that tree
            local need = 5 * ((node.row or 1) - 1)
            if spentIn[node.col] < need and not seen[s.name .. "row"] then
                problems[#problems + 1] = format("Level %d: %s needs %d points in %s first - the plan has %d there by then.",
                    s.level, s.name, need, TREE_SHORT[node.col], spentIn[node.col])
                rowProblems[#rowProblems + 1] = { name = s.name, need = need, tree = TREE_SHORT[node.col], have = spentIn[node.col] }
                seen[s.name .. "row"] = true
            end
            spentIn[node.col] = spentIn[node.col] + 1
        end
    end
    return problems, rowProblems
end

function ns.CheckPlan(silent)
    local tree, err = ReadTree()
    local plan = CurrentPlan()
    if not plan then if not silent then Print("No builds for your class yet.") end return {} end
    if not tree then if not silent then Print("Can't read your talents: " .. tostring(err)) end return {} end
    local problems = PlanProblems(plan, tree)
    if not silent then
        if #problems == 0 then
            Print(format("Plan '%s' fits your real talent tree: every talent found, ranks and tree positions OK.", plan.name))
        else
            Print(format("Plan '%s': %d problem(s) found:", plan.name, #problems))
            for _, p in ipairs(problems) do DEFAULT_CHAT_FRAME:AddMessage("   - " .. p) end
        end
    end
    return problems
end

-- /tc dump: the whole tree for checking guides against the real game
function ns.DumpTree()
    local tree, err = ReadTree()
    if not tree then Print("Can't read your talents: " .. tostring(err)); return end
    TalentCompassDB = TalentCompassDB or {}
    local class = select(2, UnitClass("player"))
    local out = {}
    for _, n in ipairs(tree.list) do
        out[#out + 1] = { name = n.name, nodeID = n.nodeID, spellID = n.spellID, col = n.col, row = n.row,
                          max = n.max, rank = n.rank, x = n.x, y = n.y, text = SpellText(n.spellID) }
    end
    table.sort(out, function(a, b) if a.col ~= b.col then return a.col < b.col end return a.row < b.row end)
    TalentCompassDB.dump = TalentCompassDB.dump or {}
    TalentCompassDB.dump[class] = { time = time(), level = UnitLevel("player"), talents = out }
    Print(format("Saved %d talents of the %s tree. Type /reload so the game writes the file.", #out, class))
end

-- ---------------------------------------------------------------------
--  Share builds: a short code of your talents (node.rank list)
--  TC1-DRUID-12345.5-12346.2-...  (node IDs are the same for everyone)
-- ---------------------------------------------------------------------
function ns.ExportCode()
    local tree, err = ReadTree()
    if not tree then return nil, "Can't read your talents: " .. tostring(err) end
    local parts = { "TC1", MyClass() }
    for _, n in ipairs(tree.list) do
        if n.rank > 0 then parts[#parts + 1] = n.nodeID .. "." .. n.rank end
    end
    if #parts == 2 then return nil, "You have no talent points spent yet." end
    return table.concat(parts, "-")
end

-- a code becomes a build: biggest tree first, top row down (always a legal order)
function ns.ImportCode(code)
    code = (code or ""):gsub("%s+", "")
    -- any case works ("tc1-druid-..." from a chat that lowered it)
    local ver, class, rest = code:match("^([Tt][Cc]1)%-(%a+)%-(.+)$")
    if not ver then return nil, "That isn't a Talent Compass code." end
    class = class:upper()
    if class ~= MyClass() then return nil, "That code is for a " .. class:lower() .. ", you are a " .. MyClass():lower() .. "." end
    local tree, err = ReadTree()
    if not tree then return nil, "Can't read your talents: " .. tostring(err) end
    local byID = {}
    for _, n in ipairs(tree.list) do byID[n.nodeID] = n end
    -- the same talent twice in a code counts once (its highest rank)
    local picks, pickOf, perTree, total = {}, {}, { 0, 0, 0 }, 0
    for id, r in rest:gmatch("(%d+)%.(%d+)") do
        local n = byID[tonumber(id)]
        r = tonumber(r)
        if n and r > 0 then
            r = math.min(r, n.max)
            local p = pickOf[n]
            if not p then
                p = { n = n, r = 0 }
                pickOf[n] = p
                picks[#picks + 1] = p
            end
            if r > p.r then
                perTree[n.col] = perTree[n.col] + (r - p.r)
                total = total + (r - p.r)
                p.r = r
            end
        end
    end
    if #picks == 0 then return nil, "No talents in that code match your tree." end
    for _, p in ipairs(picks) do
        if not p.n.name then return nil, "Some talent names are still loading - try again in a moment." end
    end
    if total > 51 then return nil, "That code has more than 51 points." end
    local order = { 1, 2, 3 }
    table.sort(order, function(a, b) return perTree[a] > perTree[b] end)
    local treeRank = {}
    for i, c in ipairs(order) do treeRank[c] = i end
    table.sort(picks, function(a, b)
        if a.n.col ~= b.n.col then return treeRank[a.n.col] < treeRank[b.n.col] end
        if a.n.row ~= b.n.row then return a.n.row < b.n.row end
        return a.n.x < b.n.x
    end)
    local points = {}
    for _, p in ipairs(picks) do points[#points + 1] = { p.n.name, p.r, p.n.col, "Part of the shared build." } end
    local names = TreeNames()
    local plan = {
        key = "custom_shared", name = "Shared build", mode = "Code",
        source = format("Shared code · %d/%d/%d", perTree[1], perTree[2], perTree[3]),
        points = points,
        notes = { format("Loaded from a code: %d points (%s %d, %s %d, %s %d).", total,
            names[1], perTree[1], names[2], perTree[2], names[3], perTree[3]) },
    }
    -- the classic row rule (row N needs 5 x (N-1) points in that tree): a
    -- code that breaks it can't be taken in any order, so it isn't loaded
    local _, rowProblems = PlanProblems(plan, tree)
    if #rowProblems > 0 then
        local r = rowProblems[1]
        return nil, format("That build breaks the talent rules: %s needs %d points in %s first, the code has only %d there.",
            r.name, r.need, r.tree, r.have)
    end
    ns.Char().custom = plan
    ns.Char().plan = plan.key
    return plan
end

-- free talent points right now (level 10 = first point)
local function FreePoints(tree)
    if not tree then return 0 end
    if tree.free then return math.max(0, tree.free) end
    local spent = 0
    for _, n in ipairs(tree.list) do spent = spent + n.rank end
    return math.max(0, (UnitLevel("player") or 1) - 9 - spent)
end

-- ---------------------------------------------------------------------
--  Finding the game's talent window and its buttons
-- ---------------------------------------------------------------------
local TALENT_FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
local function TalentWindow()
    for _, name in ipairs(TALENT_FRAMES) do
        local f = _G[name]
        if f and f.IsShown then return f end
    end
end

-- The game's spells window holds the spellbook AND the talents (tabs): the
-- talents page is its own frame (TalentsFrame). The Compass follows that page,
-- so it doesn't pop up when you open the spellbook.
local function TalentsPage(f)
    local t = f and f.TalentsFrame
    if type(t) == "table" and t.HookScript and t.IsVisible then return t end
    return f
end
local function TalentsShown()
    local w = TalentWindow()
    local page = TalentsPage(w)
    return page and page:IsVisible() and true or false
end

-- talent buttons know their node: collect { [nodeID] = button }
local function FindButtons(root)
    local found, depth = {}, 0
    local function Walk(f, d)
        if d > 8 or not f or not f.GetChildren then return end
        local nodeID = f.nodeID or (f.GetNodeID and select(2, pcall(f.GetNodeID, f)))
        if type(nodeID) == "number" then found[nodeID] = f end
        for _, child in ipairs({ f:GetChildren() }) do Walk(child, d + 1) end
    end
    Walk(root, depth)
    return found
end

-- ---------------------------------------------------------------------
--  Light overlay on the talent buttons
-- ---------------------------------------------------------------------
local marks = {}

-- Hints on the talent tree: "off", "next" (only the talent to click now) or
-- "build" (the whole plan: +N points still to add on every talent)
local function OverlayMode()
    local m = TalentCompassDB and TalentCompassDB.overlayMode
    if m == "off" or m == "next" or m == "build" then return m end
    if TalentCompassDB and TalentCompassDB.overlay == false then return "off" end   -- older setting
    return "build"
end

local function Mark(button)
    local m = marks[button]
    if m then return m end
    m = CreateFrame("Frame", nil, button)
    m:SetAllPoints()
    m:SetFrameLevel(button:GetFrameLevel() + 10)
    -- green frame for the NEXT talent only: 4 solid edges around the icon
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetPoint("TOPLEFT", -3, 3); m.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    local function Edge(p1, p2, w, h)
        local t = m.glow:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(GREEN[1], GREEN[2], GREEN[3], 1)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 3); Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 3)
    Edge("TOPLEFT", "BOTTOMLEFT", 3, nil); Edge("TOPRIGHT", "BOTTOMRIGHT", 3, nil)
    m.tag = m.glow:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.tag:SetPoint("BOTTOM", m.glow, "TOP", 0, 1)
    -- "+N" badge in the top-right corner (green = due at your level, grey = later)
    m.badgeBg = m:CreateTexture(nil, "OVERLAY", nil, 6)
    m.badgeBg:SetColorTexture(0, 0, 0, 0.8)
    m.badge = m:CreateFontString(nil, "OVERLAY")
    m.badge:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    m.badge:SetPoint("TOPRIGHT", m, "TOPRIGHT", 5, 6)
    m.badgeBg:SetPoint("TOPLEFT", m.badge, "TOPLEFT", -3, 2)
    m.badgeBg:SetPoint("BOTTOMRIGHT", m.badge, "BOTTOMRIGHT", 3, -2)
    marks[button] = m
    return m
end

local function ClearMarks() for _, m in pairs(marks) do m:Hide() end end

local function DrawOverlay(tree, a, window)
    ClearMarks()
    local mode = OverlayMode()
    if mode == "off" or not (window and window:IsShown()) then return end
    local buttons = FindButtons(window)
    for _, n in ipairs(tree.list) do
        local b = buttons[n.nodeID]
        local key = n.name and n.name:lower()
        if b and key then
            -- NEXT only when you have a point to spend now; the green/grey counts
            -- never add up to more points than you have (now) or will get by 60.
            -- Points that only fit after a respec get their own grey-blue colour.
            local isNext = a.nextStep and a.respec ~= "full" and a.nextStep.name:lower() == key and (a.freeNow or 0) > 0   -- zero-ok: no count = no free point
            local needNow = a.markNow and a.markNow[key] or 0     -- zero-ok: not marked
            local needAll = a.markAll and a.markAll[key] or 0     -- zero-ok: not marked
            local needRespec = a.markRespec and a.markRespec[key] or 0   -- zero-ok: not marked
            local showBadge = mode == "build" and (needAll > 0 or needRespec > 0)
            local opt = mode == "build" and a.optional[key] and ((a.freeAll or 0) > 0 or a.respec == "full")   -- zero-ok: no count = no point left
            -- the badge's colour and count: due now (green), later (grey),
            -- after a respec (grey-blue)
            local color, count
            if needNow > 0 then color, count = "|cff4cd964", needNow
            elseif needAll > 0 then color, count = "|cffaaaaaa", needAll
            else color, count = RESPEC_HEX, needRespec end
            if opt and n.rank == 0 then
                local m = Mark(b)
                m.glow:Hide(); m.tag:SetText("")
                m.badge:SetText((a.respec == "full" and RESPEC_HEX or "|cff66b3ff") .. "opt|r")
                m.badge:Show(); m.badgeBg:Show()
                m:Show()
            elseif isNext or showBadge then
                local m = Mark(b)
                m.glow:SetShown(isNext)
                m.tag:SetText(isNext and "|cff4cd964NEXT|r" or "")
                if isNext and showBadge then
                    -- one label above the frame ("NEXT +2"): the corner badge would
                    -- sit on the green frame and the NEXT text
                    m.tag:SetText("|cff4cd964NEXT|r " .. color .. "+" .. count .. "|r")
                    m.badge:Hide(); m.badgeBg:Hide()
                elseif showBadge then
                    m.badge:SetText(color .. "+" .. count .. "|r")
                    m.badge:Show(); m.badgeBg:Show()
                else
                    m.badge:Hide(); m.badgeBg:Hide()
                end
                m:Show()
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  Hover tips: a "Compass" line in each talent's tooltip
-- ---------------------------------------------------------------------
local tips, tipHooked = {}, {}
local function TipsOn() return not (TalentCompassDB and TalentCompassDB.tooltips == false) end

local function BuildTips(tree, a, plan)
    wipe(tips)
    if not (tree and plan) then return end
    local levels = {}   -- [key] = { level of each rank still to take }
    for _, s in ipairs(a.steps) do
        local key = s.name:lower()
        local node = tree.byName[key]
        if (node and node.rank or 0) < s.want then
            levels[key] = levels[key] or {}
            table.insert(levels[key], s.level)
        end
    end
    for _, n in ipairs(tree.list) do
      if n.name then   -- a name still loading: no tip yet
        local key = n.name:lower()
        local want = a.planned[key]
        local t = {}
        local opt = a.optional[key]
        if opt then
            t[1] = { "Optional: " .. opt.why, BLUE }
            if opt.instead then t[2] = { format("Take it instead of %s (%d point%s).", opt.instead, opt.ranks, opt.ranks > 1 and "s" or ""), C_muted } end
        elseif not want then
            t[1] = { "Not part of " .. plan.name .. ".", C_muted }
        elseif n.rank >= want then
            t[1] = { format("Done: %d/%d for %s.", want, n.max, plan.name), GREEN }
        else
            local lv = levels[key] or {}
            local isNext = a.nextStep and a.respec ~= "full" and a.nextStep.name:lower() == key
            local head = isNext and "Next point: take this now." or
                format("Take rank %d at level %d.", n.rank + 1, lv[1] or 60)
            t[1] = { head, isNext and GREEN or { 1, 0.82, 0.2 } }
            if want > n.rank + 1 then
                t[#t + 1] = { format("Plan: %d/%d by level %d.", want, n.max, lv[#lv] or 60), C_muted }
            end
            for _, s in ipairs(a.steps) do
                if s.name:lower() == key then t[#t + 1] = { s.entry[4], { 0.9, 0.9, 0.9 } }; break end
            end
        end
        tips[n.nodeID] = t
      end
    end
end

local function TipLines(self)
    if not TipsOn() then return end
    local id = self.nodeID or (self.GetNodeID and select(2, pcall(self.GetNodeID, self)))
    local t = id and tips[id]
    if not (t and GameTooltip:IsOwned(self)) then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cffffc840FLAG|r |cff4cd964Talent Compass|r")
    for _, l in ipairs(t) do GameTooltip:AddLine(l[1], l[2][1], l[2][2], l[2][3], true) end
    GameTooltip:Show()
end

local function HookTips(window)
    if not (window and window:IsShown()) then return end
    for _, b in pairs(FindButtons(window)) do
        if not tipHooked[b] and b.HookScript then
            tipHooked[b] = true
            b:HookScript("OnEnter", TipLines)
        end
    end
end

-- Off / Next / Build switch at the top right of the talent window
local switch
local function UpdateSwitch()
    if not switch then return end
    local mode = OverlayMode()
    for _, btn in ipairs(switch.buttons) do
        local on = btn.mode == mode
        btn:SetBackdropColor(on and 0.18 or 0.08, on and 0.42 or 0.09, on and 0.24 or 0.11, 0.95)
        btn:SetBackdropBorderColor(on and GREEN[1] or 0.3, on and GREEN[2] or 0.32, on and GREEN[3] or 0.38, 1)
        btn.text:SetTextColor(on and 1 or 0.7, on and 1 or 0.72, on and 1 or 0.78)
    end
end
local function BuildSwitch(parent, top)
    if switch then return end
    switch = CreateFrame("Frame", nil, parent)
    switch:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, top)
    switch:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, top)
    switch:SetHeight(24)
    local label = switch:CreateFontString(nil, "OVERLAY")
    label:SetFont(STANDARD_TEXT_FONT, 11, "")
    label:SetTextColor(0.7, 0.72, 0.78)
    label:SetPoint("LEFT", switch, "LEFT", 0, 0)
    label:SetText("Tree hints")
    switch.buttons = {}
    local MODES = { { "off", "Off" }, { "next", "Next" }, { "build", "Build" } }
    for i, m in ipairs(MODES) do
        local btn = CreateFrame("Button", nil, switch, BackdropTemplateMixin and "BackdropTemplate" or nil)
        btn:SetSize(56, 24)
        btn:SetPoint("RIGHT", switch, "RIGHT", -(3 - i) * 60, 0)
        btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        btn.text = btn:CreateFontString(nil, "OVERLAY")
        btn.text:SetFont(STANDARD_TEXT_FONT, 11, "")
        btn.text:SetPoint("CENTER")
        btn.text:SetText(m[2])
        btn.mode = m[1]
        btn:SetScript("OnClick", function()
            TalentCompassDB = TalentCompassDB or {}
            TalentCompassDB.overlayMode = m[1]
            UpdateSwitch(); ns.Refresh()
        end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(m[2], 1, 1, 1)
            GameTooltip:AddLine(({ off = "No hints on the talent tree.",
                next = "Only the talent to pick now.",
                build = "The whole build: +points still to add on each talent (green = due at your level, grey = later, grey-blue = after a respec)." })[m[1]], 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        switch.buttons[i] = btn
    end
    UpdateSwitch()
end
ns.BuildSwitch, ns.UpdateSwitch = BuildSwitch, UpdateSwitch

-- ---------------------------------------------------------------------
--  Compass tab - clean, sectioned panel
--  [title bar] [build picker] [tree hints] NEXT POINT / COMING UP / NOTES
--  [footer: plan at 60, sources, overlay toggle]  - scrolls if needed
-- ---------------------------------------------------------------------
local C = {
    bg = { 0.067, 0.075, 0.098 }, panel = { 0.105, 0.115, 0.145 }, border = { 0.24, 0.26, 0.31 },
    text = { 0.92, 0.92, 0.94 }, muted = { 0.58, 0.61, 0.68 }, green = GREEN,
    amber = { 1.00, 0.78, 0.25 }, red = { 1.00, 0.42, 0.36 }, accent = { 1.00, 0.78, 0.25 },
}
local W, PAD = 280, 12
local BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

local function Skin(f, bg, border, alpha)
    f:SetBackdrop(BACKDROP)
    f:SetBackdropColor(bg[1], bg[2], bg[3], alpha or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], 1)
end
local function Text(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end
local function Hex(c) return format("|cff%02x%02x%02x", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255)) end
local function SpellIcon(spellID)
    if not spellID then return 134400 end   -- question mark
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spellID)
        if ok and t then return t end
    end
    if GetSpellTexture then
        local ok, t = pcall(GetSpellTexture, spellID)
        if ok and t then return t end
    end
    return 134400
end

local tab = CreateFrame("Frame", "TalentCompassTab", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
tab:SetSize(W, 520)
Skin(tab, C.bg, C.border, 0.97)
tab:SetFrameStrata("HIGH")
tab:EnableMouse(true)
tab:Hide()

-- title bar
local bar = CreateFrame("Frame", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(38)
Skin(bar, C.panel, C.panel)
local barIcon = bar:CreateTexture(nil, "ARTWORK")
barIcon:SetSize(22, 22); barIcon:SetPoint("LEFT", PAD, 0)
barIcon:SetTexture("Interface\\Icons\\Ability_Druid_CatForm")
local barTitle = Text(bar, 15, C.text); barTitle:SetPoint("LEFT", barIcon, "RIGHT", 8, 0); barTitle:SetText("FLAG Talent Compass")
local barTag = Text(bar, 10, C.muted); barTag:SetPoint("LEFT", barTitle, "RIGHT", 6, 0)
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local version = GetMeta and GetMeta(ADDON, "Version")
barTag:SetText(version and ("v" .. version) or "")
local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton"); close:SetPoint("RIGHT", 0, 0)
close:SetScript("OnClick", function() tab:Hide(); bar:Show() end)   -- close the whole panel, not just its title bar

-- Respec planner button, right beside the X: always in sight
local respec = CreateFrame("Button", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
respec:SetSize(24, 24); respec:SetPoint("RIGHT", close, "LEFT", -2, 0)
Skin(respec, C.bg, C.border)
respec.icon = respec:CreateTexture(nil, "ARTWORK")
respec.icon:SetPoint("TOPLEFT", 4, -4); respec.icon:SetPoint("BOTTOMRIGHT", -4, 4)
respec.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
respec:SetScript("OnClick", function() if ns.OpenKit then ns.OpenKit() end end)
respec:SetScript("OnEnter", function(self)
    self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Respec planner")
    GameTooltip:AddLine("Your other spec: its talents, the gear you own for it and what to buy on your auction house (with FLAG). Also /tc kit.", 1, 1, 1, true)
    GameTooltip:Show()
end)
respec:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1); GameTooltip:Hide() end)

-- "i": what Talent Compass does together with FLAG (and whether FLAG is installed)
local FLAG_FEATURES = {
    { "Gear scores for your build", "FLAG scores every item for the build you play here - upgrades are marked in your bags and tooltips. The \"Stats to look for\" list is the same order FLAG uses." },
    { "Respec planner gear", "For your other spec: the best gear you already own and where it is (worn, bags, bank or an alt), what's missing, and the best upgrade on your auction house with its price." },
    { "Keep your other spec's gear", "Tick \"Keep gear for this spec\" in the respec planner and FLAG never sells or disenchants the gear you collect for it." },
    { "Your real spec", "FLAG reads your talents, so a build you only look at here never changes how your gear is scored." },
}
local info = CreateFrame("Button", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
info:SetSize(24, 24); info:SetPoint("RIGHT", respec, "LEFT", -2, 0)
Skin(info, C.bg, C.border)
info.text = Text(info, 13, C.accent); info.text:SetPoint("CENTER", 0, 0); info.text:SetText("i")
local infoPanel = CreateFrame("Frame", "TalentCompassFlagInfo", tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
infoPanel:SetPoint("TOPLEFT", tab, "TOPLEFT", PAD, -40); infoPanel:SetPoint("TOPRIGHT", tab, "TOPRIGHT", -PAD, -40)
infoPanel:SetFrameStrata("DIALOG"); infoPanel:EnableMouse(true)
Skin(infoPanel, C.bg, C.accent); infoPanel:Hide()
local infoTitle = Text(infoPanel, 13, C.accent); infoTitle:SetPoint("TOPLEFT", 12, -10); infoTitle:SetText("Works with FLAG")
local infoStatus = Text(infoPanel, 11, C.muted); infoStatus:SetPoint("TOPLEFT", infoTitle, "BOTTOMLEFT", 0, -4)
infoStatus:SetPoint("RIGHT", -12, 0); infoStatus:SetWordWrap(true)
local infoLines, last = {}, infoStatus
for i, f in ipairs(FLAG_FEATURES) do
    local h = Text(infoPanel, 12, C.text); h:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -10 or -8); h:SetText(f[1])
    local d = Text(infoPanel, 11, C.muted); d:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2); d:SetPoint("RIGHT", infoPanel, "RIGHT", -12, 0)
    d:SetWordWrap(true); d:SetText(f[2])
    infoLines[i] = { h, d }
    last = d
end
local infoClose = Text(infoPanel, 10, C.muted); infoClose:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10); infoClose:SetText("Click the i again to close.")
local function ShowInfo()
    local have = FLAG_SecondSpecKit ~= nil
    infoStatus:SetText(have and "|cff4cd964FLAG is installed|r - all of this is on."
        or "FLAG isn't installed. It's a free addon (search FLAG on CurseForge) - with it, Talent Compass also does:")
    for _, l in ipairs(infoLines) do l[1]:SetTextColor(unpack(have and C.text or C.muted)) end
    infoPanel:Show()
    -- fit the height to the text
    local h = 10 + infoTitle:GetStringHeight() + 4 + infoStatus:GetStringHeight() + 10
    for _, l in ipairs(infoLines) do h = h + l[1]:GetStringHeight() + 2 + l[2]:GetStringHeight() + 8 end
    infoPanel:SetHeight(h + 10 + infoClose:GetStringHeight() + 12)
end
ns.ShowFlagInfo = ShowInfo   -- (tests)
-- the header is narrow: the version tag stops before the buttons
barTag:SetPoint("RIGHT", info, "LEFT", -4, 0); barTag:SetWordWrap(false)
info:SetScript("OnClick", function() if infoPanel:IsShown() then infoPanel:Hide() else ShowInfo() end end)
info:SetScript("OnEnter", function(self)
    self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("What Talent Compass does with FLAG")
    GameTooltip:Show()
end)
info:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1); GameTooltip:Hide() end)
-- closing the Compass also takes its hints off the talent tree; opening it puts them back
tab:HookScript("OnHide", function() infoPanel:Hide(); ClearMarks() end)
tab:HookScript("OnShow", function() if ns.Refresh and C_Timer then C_Timer.After(0, ns.Refresh) end end)

-- build picker (button + menu)
local picker = CreateFrame("Button", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
picker:SetPoint("TOPLEFT", PAD, -48); picker:SetPoint("TOPRIGHT", -PAD, -48); picker:SetHeight(30)
Skin(picker, C.panel, C.border)
local pickerLabel = Text(picker, 12, C.text); pickerLabel:SetPoint("LEFT", 10, 0)
local pickerArrow = Text(picker, 12, C.muted); pickerArrow:SetPoint("RIGHT", -10, 0); pickerArrow:SetText("v")
picker:SetScript("OnEnter", function(self)
    self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    local plan = ns.CurrentPlan and ns.CurrentPlan()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Choose a build", 1, 1, 1)
    if plan and plan.source then GameTooltip:AddLine("Current build from: " .. plan.source, 0.7, 0.72, 0.78, true) end
    GameTooltip:AddLine("Talent data: talentsforever.com (CC BY 4.0). Builds checked every week against the game's talent data.", 0.5, 0.52, 0.58, true)
    GameTooltip:Show()
end)
picker:SetScript("OnLeave", function(self)
    self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
    GameTooltip:Hide()
end)

local menu = CreateFrame("Frame", nil, tab, BackdropTemplateMixin and "BackdropTemplate" or nil)
menu:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -2); menu:SetPoint("TOPRIGHT", picker, "BOTTOMRIGHT", 0, -2)
menu:SetFrameStrata("DIALOG"); Skin(menu, C.panel, C.accent); menu:Hide()
-- one row per build for your class (built-in plans + a loaded shared build)
local menuRows = {}
local function MenuRow(i)
    local r = menuRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, menu)
    r:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 24); r:SetPoint("TOPRIGHT", -1, -1 - (i - 1) * 24); r:SetHeight(24)
    r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.06); r.hl:Hide()
    r.label = Text(r, 12, C.text); r.label:SetPoint("LEFT", 10, 0)
    r.mode = Text(r, 10, C.muted); r.mode:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    r:SetScript("OnClick", function(self)
        if self.toggle then
            menu.showMore = not menu.showMore
            menu:Hide(); menu.reopen = true; picker:Click()
            return
        end
        TalentCompassDB = TalentCompassDB or {}
        ns.Char().plan = self.key
        menu:Hide(); ns.Refresh()
    end)
    menuRows[i] = r
    return r
end
picker:SetScript("OnClick", function()
    if menu:IsShown() then menu:Hide(); return end
    local plans, current = AllPlans(), CurrentPlan()
    for _, r in ipairs(menuRows) do r:Hide() end
    if #plans == 0 then return end
    -- main builds first; Wowhead's other builds behind a "More builds" row
    local main, more = {}, {}
    for _, p in ipairs(plans) do
        if p.alt then more[#more + 1] = p else main[#main + 1] = p end
    end
    if current and current.alt and not menu.reopen then menu.showMore = true end
    menu.reopen = nil
    local i = 0
    local function Row(p)
        i = i + 1
        local r = MenuRow(i)
        r.key, r.toggle = p.key, nil
        r.label:SetText((p.alt and "   " or "") .. p.name)
        r.label:SetTextColor(unpack(p == current and C.green or C.text))
        r.mode:SetText(p.mode or "")
        r:Show()
    end
    for _, p in ipairs(main) do Row(p) end
    if #more > 0 then
        i = i + 1
        local r = MenuRow(i)
        r.key, r.toggle = nil, true
        r.label:SetText(format("%s More builds (%d from Wowhead)", menu.showMore and "-" or "+", #more))
        r.label:SetTextColor(unpack(C.accent))
        r.mode:SetText("")
        r:Show()
        if menu.showMore then for _, p in ipairs(more) do Row(p) end end
    end
    menu:SetHeight(2 + i * 24)
    menu:Show()
end)

-- scrolling content area
local scroll = CreateFrame("ScrollFrame", nil, tab)
scroll:SetPoint("TOPLEFT", 0, -120); scroll:SetPoint("BOTTOMRIGHT", 0, 6)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(W, 10)
scroll:SetScrollChild(content)
scroll:EnableMouseWheel(true)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
end)

-- footer: overlay toggle
local footer = CreateFrame("Frame", nil, tab)
footer:Hide()   -- the build's source is in the build picker's tooltip instead
footer:SetPoint("BOTTOMLEFT", 1, 1); footer:SetPoint("BOTTOMRIGHT", -1, 1); footer:SetHeight(28)
local footLine = footer:CreateTexture(nil, "ARTWORK"); footLine:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
footLine:SetPoint("TOPLEFT"); footLine:SetPoint("TOPRIGHT"); footLine:SetHeight(1)
local sourceLabel = Text(footer, 10, C.muted); sourceLabel:SetPoint("LEFT", PAD, 0); sourceLabel:SetPoint("RIGHT", -PAD, 0)
sourceLabel:SetWordWrap(false)
BuildSwitch(tab, -86)

-- building blocks inside the scroll area (re-laid out on refresh): one pool
-- per kind, so a block is always reused for the same kind and never remade
local pools = {}   -- [kind] = { used = n, blocks... }
local function ResetBlocks()
    for _, p in pairs(pools) do
        for i = 1, #p do p[i]:Hide() end
        p.used = 0
    end
end
local function Block(kind)
    local pool = pools[kind]
    if not pool then pool = { used = 0 }; pools[kind] = pool end
    pool.used = pool.used + 1
    local used = pool.used
    local b = pool[used]
    if not b then
        b = CreateFrame("Frame", nil, content, BackdropTemplateMixin and "BackdropTemplate" or nil)
        b.kind = kind
        if kind == "heading" then
            b.text = Text(b, 10, C.muted); b.text:SetPoint("LEFT", PAD, 0)
            b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
            b.line:SetPoint("LEFT", b.text, "RIGHT", 8, 0); b.line:SetPoint("RIGHT", -PAD, 0); b.line:SetHeight(1)
        elseif kind == "card" then
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(36, 36); b.icon:SetPoint("TOPLEFT", 10, -10)
            b.name = Text(b, 14, C.text); b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, 0); b.name:SetPoint("RIGHT", -10, 0)
            b.rank = Text(b, 11, C.muted); b.rank:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
            b.why = Text(b, 12, C.text); b.why:SetPoint("TOPLEFT", b.icon, "BOTTOMLEFT", 0, -8); b.why:SetPoint("RIGHT", -10, 0)
            b.pill = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
            b.pill.text = Text(b.pill, 10, C.green); b.pill.text:SetPoint("CENTER")
            b.pill:SetPoint("TOPLEFT", b.why, "BOTTOMLEFT", 0, -8); b.pill:SetHeight(18)
        elseif kind == "row" then
            b.badge = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
            b.badge:SetSize(30, 18); b.badge:SetPoint("LEFT", PAD, 0); Skin(b.badge, C.panel, C.border)
            b.badge.text = Text(b.badge, 10, C.muted); b.badge.text:SetPoint("CENTER")
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", b.badge, "RIGHT", 8, 0)
            b.name = Text(b, 12, C.text); b.name:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.name:SetWordWrap(false)
            b.rank = Text(b, 11, C.muted); b.rank:SetPoint("RIGHT", -PAD, 0)
        elseif kind == "note" then
            b.dot = b:CreateTexture(nil, "ARTWORK"); b.dot:SetSize(4, 4); b.dot:SetPoint("TOPLEFT", PAD + 2, -7)
            b.text = Text(b, 11, C.text); b.text:SetPoint("TOPLEFT", PAD + 12, 0); b.text:SetPoint("RIGHT", -PAD, 0)
        elseif kind == "step" then
            b.num = Text(b, 11, C.accent); b.num:SetPoint("TOPLEFT", PAD, 0); b.num:SetWidth(16)
            b.text = Text(b, 11, C.text); b.text:SetPoint("TOPLEFT", PAD + 18, 0); b.text:SetPoint("RIGHT", -PAD, 0)
        elseif kind == "toggle" then
            b.check = CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate")
            b.check:SetSize(22, 22); b.check:SetPoint("LEFT", PAD - 4, 0)
            b.label = Text(b, 12, C.text); b.label:SetPoint("LEFT", b.check, "RIGHT", 2, 0); b.label:SetPoint("RIGHT", -PAD, 0)
            b.label:SetWordWrap(false)
        elseif kind == "buttons" then
            b.btns = {}
            for i = 1, 2 do
                local btn = CreateFrame("Button", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
                Skin(btn, C.panel, C.border)
                btn:SetHeight(24)
                btn.text = Text(btn, 11, C.text); btn.text:SetPoint("CENTER"); btn.text:SetJustifyH("CENTER")
                btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
                btn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1) end)
                -- theme art (ThemeKit.lua); Clean gives the flat look back
                if ns.ThemeKit then ns.ThemeKit.AutoButton(btn, "ghost", function(self) Skin(self, C.panel, C.border) end) end
                b.btns[i] = btn
            end
            b.btns[1]:SetPoint("LEFT", PAD, 0); b.btns[1]:SetPoint("RIGHT", b, "CENTER", -3, 0)
            b.btns[2]:SetPoint("LEFT", b, "CENTER", 3, 0); b.btns[2]:SetPoint("RIGHT", -PAD, 0)
        end
        pool[used] = b
    end
    b:ClearAllPoints()
    b:Show()
    return b
end

-- vertical stacking helper
local y
local function Place(b, h, gap)
    b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    b:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    b:SetHeight(h)
    y = y + h + (gap or 0)
end
local function Heading(label)
    local b = Block("heading")
    b.text:SetText(string.upper(label))
    Place(b, 20, 6)
end
local function Note(text, color)
    local b = Block("note")
    b.text:SetWidth(W - PAD * 2 - 12)
    b.text:SetText(text)
    b.text:SetTextColor(unpack(color or C.text))
    b.dot:SetColorTexture((color or C.muted)[1], (color or C.muted)[2], (color or C.muted)[3], 1)
    Place(b, math.max(14, (b.text:GetStringHeight() or 14)) + 2, 6)
end
local function Step(i, text)
    local b = Block("step")
    b.num:SetText(i .. ".")
    b.text:SetWidth(W - PAD * 2 - 18)
    b.text:SetText(text)
    Place(b, math.max(14, (b.text:GetStringHeight() or 14)) + 2, 5)
end
local function Toggle(label, on, onClick)
    local b = Block("toggle")
    b.label:SetText(label)
    b.check:SetChecked(on)
    b.check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    Place(b, 24, 2)
end
local function Buttons(l1, f1, l2, f2)
    local b = Block("buttons")
    b.btns[1].text:SetText(l1); b.btns[1]:SetScript("OnClick", f1)
    b.btns[2].text:SetText(l2); b.btns[2]:SetScript("OnClick", f2)
    Place(b, 26, 6)
end

-- share dialog: copy your code, or paste a friend's
local share = CreateFrame("Frame", "TalentCompassShare", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
share:SetSize(380, 150); share:SetPoint("CENTER", 0, 120)
Skin(share, C.bg, C.accent, 0.98); share:SetFrameStrata("DIALOG"); share:EnableMouse(true); share:Hide()
table.insert(UISpecialFrames, "TalentCompassShare")   -- Esc closes it
share.title = Text(share, 14, C.text); share.title:SetPoint("TOPLEFT", 14, -12)
share.hint = Text(share, 11, C.muted); share.hint:SetPoint("TOPLEFT", share.title, "BOTTOMLEFT", 0, -4); share.hint:SetPoint("RIGHT", -14, 0)
local shareClose = CreateFrame("Button", nil, share, "UIPanelCloseButton"); shareClose:SetPoint("TOPRIGHT", 0, 0)
local boxBg = CreateFrame("Frame", nil, share, BackdropTemplateMixin and "BackdropTemplate" or nil)
boxBg:SetPoint("TOPLEFT", 14, -56); boxBg:SetPoint("TOPRIGHT", -14, -56); boxBg:SetHeight(28)
Skin(boxBg, C.panel, C.border)
share.box = CreateFrame("EditBox", nil, boxBg)
share.box:SetPoint("TOPLEFT", 8, 0); share.box:SetPoint("BOTTOMRIGHT", -8, 0)
share.box:SetFont(STANDARD_TEXT_FONT, 12, ""); share.box:SetAutoFocus(false)
share.box:SetScript("OnEscapePressed", function() share:Hide() end)
share.msg = Text(share, 11, C.muted); share.msg:SetPoint("TOPLEFT", boxBg, "BOTTOMLEFT", 0, -8); share.msg:SetPoint("RIGHT", -14, 0)
share.go = CreateFrame("Button", nil, share, BackdropTemplateMixin and "BackdropTemplate" or nil)
share.go:SetSize(110, 24); share.go:SetPoint("BOTTOMRIGHT", -14, 12); Skin(share.go, C.panel, C.green)
share.go.text = Text(share.go, 12, C.text); share.go.text:SetPoint("CENTER")

local function OpenShare(mode)
    share.msg:SetText("")
    share.box:SetText("")
    if mode == "copy" then
        local code, err = ns.ExportCode()
        share.title:SetText("Copy my talents")
        share.hint:SetText("Press Ctrl+C to copy, then send it to a friend.")
        share.go.text:SetText("Done")
        share.go:SetScript("OnClick", function() share:Hide() end)
        share.box:SetScript("OnEnterPressed", function() share:Hide() end)
        if code then share.box:SetText(code) else share.msg:SetText(err) end
        share:Show(); share.box:SetFocus(); share.box:HighlightText()
    else
        share.title:SetText("Load a build code")
        share.hint:SetText("Paste a friend's code (Ctrl+V). It shows as \"Shared build\" in your build list.")
        share.go.text:SetText("Load build")
        share.go:SetScript("OnClick", function()
            local plan, err = ns.ImportCode(share.box:GetText())
            if plan then share:Hide(); ns.Refresh(); Print("Loaded a shared build.")
            else share.msg:SetText("|cffff6b5b" .. err .. "|r") end
        end)
        share.box:SetScript("OnEnterPressed", function() share.go:Click() end)
        share:Show(); share.box:SetFocus()
    end
end
ns.OpenShare = OpenShare

function ns.Refresh()
    if menu:IsShown() then menu:Hide() end
    local plan = CurrentPlan()
    local tree, err = ReadTree()
    local window = TalentWindow()
    ResetBlocks()
    y = 10
    content:SetWidth(W)
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[MyClass()]
    if coords then
        barIcon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        barIcon:SetTexCoord(unpack(coords))
    end
    if not plan then
        pickerLabel:SetText("No builds for your class yet")
        Note("Builds for your class are coming in an update.", C.muted)
        content:SetHeight(y); ClearMarks(); return
    end
    pickerLabel:SetText(format("%s  %s· %s|r", plan.name, Hex(C.muted), plan.mode))
    local a = Analyse(tree, plan)

    if not tree then
        Heading("Problem")
        Note("Can't read your talents: " .. tostring(err), C.red)
    end

    -- the build names talents your tree doesn't have: say so instead of guiding wrongly
    if a.outdated and #a.outdated > 0 then
        Heading("Build out of date")
        local all = #a.outdated >= 10
        Note(all and "Most of this build's talents aren't in your talent tree. Talent Compass matches talents by their English names: on a non-English game client it can't guide you yet."
            or format("%d talent%s of this build %s changed in the game: %s. Those points are skipped - update Talent Compass for the fixed build.",
                #a.outdated, #a.outdated == 1 and "" or "s", #a.outdated == 1 and "has" or "have", table.concat(a.outdated, ", ")), C.red)
        y = y + 4
    end

    -- your talents follow another build: offer to switch
    local better, fit, mineFit, spent = BetterMatch(plan, tree)
    if better then
        Heading("Another build fits you better")
        Note(format("%d of your %d points match %s%s|r - only %d match %s.", fit, spent, Hex(C.green), better.name, mineFit, plan.name), C.text)
        Buttons("Switch build", function()
            ns.Char().plan = better.key
            ns.Refresh()
        end, "Keep this build", function()
            ns.Char().keepBuild = plan.key .. ">" .. better.key
            ns.Refresh()
        end)
        y = y + 4
    end

    -- NEXT POINT
    Heading("Next point")
    if a.nextStep and a.respec ~= "full" then
        local node = tree and tree.byName[a.nextStep.name:lower()]
        local b = Block("card")
        Skin(b, C.panel, C.green)
        b.icon:SetTexture(SpellIcon(node and node.spellID))
        b.name:SetText(a.nextStep.name)
        local myLevel = UnitLevel("player") or 60
        local lvl = a.nextStep.level > myLevel and format("  ·  planned for level %d", a.nextStep.level) or ""
        -- no point to spend right now: say when the next one comes
        if (a.freeNow or 0) == 0 and (a.freeAll or 0) > 0 then lvl = format("  ·  at level %d", myLevel + 1) end
        b.rank:SetText(format("Rank %d of %d%s", a.nextStep.want, node and node.max or a.nextStep.entry[2], lvl))
        b.why:SetWidth(W - PAD * 2 - 20)
        b.why:SetText(a.nextStep.entry[4])
        b.pill:Hide()   -- just guidance: talent, rank, why
        local h = 10 + 36 + 8 + (b.why:GetStringHeight() or 14) + 12
        b:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -y)
        b:SetPoint("RIGHT", content, "RIGHT", -PAD, 0)
        b:SetHeight(h)
        y = y + h + 14
        -- points spent outside the build are gone: say how much of it no longer fits
        -- (a respec preview says so under "Switching to this build")
        local short = (a.missing or 0) - (a.freeAll or 0)   -- zero-ok: Analyse always sets both
        if short > 0 and a.respec == "rest" then
            Note(format("%d planned point%s no longer fit%s: some of your points went to talents outside this build. Those show in grey-blue on the tree - respec at your class trainer to follow the build fully.",
                short, short == 1 and "" or "s", short == 1 and "s" or ""), C.muted)
            y = y + 6
        end
    elseif a.respec == "full" then
        -- a respec preview: a green "spend this now" would put a real point
        -- into a build you're only looking at
        Note("Respec first - your talents follow another build. See \"Switching to this build\" below.", C.muted)
    elseif a.waiting then
        Note("Loading talent names... the next point shows in a moment.", C.muted)
    else
        Note((a.outdated and #a.outdated > 0) and "No further point to suggest from this build."
            or "Build complete - every point is spent.", (a.outdated and #a.outdated > 0) and C.muted or C.green)
        y = y + 6
    end

    -- COMING UP
    local rows, after = {}, false
    for _, s in ipairs(a.steps) do
        if s == a.nextStep then after = true
        elseif after and #rows < 5 then
            -- one row per plan entry (its last rank), and only if you don't have it yet
            local node = tree and tree.byName[s.name:lower()]
            local last = (s.want == (a.entryEnd[s.entry] or s.want))
            if last and (node and node.rank or 0) < s.want then rows[#rows + 1] = s end
        end
    end
    if #rows > 0 then
        Heading("Coming up")
        for _, s in ipairs(rows) do
            local node = tree and tree.byName[s.name:lower()]
            local b = Block("row")
            b.badge.text:SetText(tostring(s.level))
            b.badge.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            b.badge:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
            b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
            b.icon:SetTexture(SpellIcon(node and node.spellID))
            b.name:SetText(s.name)
            b.name:SetWidth(W - PAD * 2 - 30 - 8 - 20 - 8 - 40)
            local max = node and node.max or s.want
            b.rank:SetText(max > 1 and (s.want .. "/" .. max) or "")   -- real ranks from your game
            Place(b, 26, 2)
        end
        y = y + 10
    end

    -- OPTIONAL: good alternatives you can swap in (blue on the tree)
    local opts = {}
    for _, o in ipairs(plan.optional or {}) do
        local info = a.optional[o[1]:lower()]
        if info then opts[#opts + 1] = info end
    end
    if #opts > 0 then
        Heading("Optional")
        for _, o in ipairs(opts) do
            local node = tree and tree.byName[o.name:lower()]
            local b = Block("row")
            b.badge.text:SetText("opt")
            b.badge.text:SetTextColor(BLUE[1], BLUE[2], BLUE[3])
            b.badge:SetBackdropBorderColor(BLUE[1], BLUE[2], BLUE[3], 1)
            b.icon:SetTexture(SpellIcon(node and node.spellID))
            b.name:SetText(o.name)
            b.name:SetWidth(W - PAD * 2 - 30 - 8 - 20 - 8 - 92)
            b.rank:SetText(o.taken > 0 and "|cff66b3fftaken|r" or ("instead of " .. (o.instead or "?")))
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText(o.name, BLUE[1], BLUE[2], BLUE[3])
                GameTooltip:AddLine(o.why, 0.9, 0.9, 0.9, true)
                if o.instead then GameTooltip:AddLine(format("Take it instead of %s. The Compass adapts when you do.", o.instead), 0.6, 0.6, 0.6, true) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:EnableMouse(true)
            Place(b, 26, 2)
        end
        y = y + 10
    end

    -- SWITCHING BUILDS: how much of what you have already fits this build
    -- (worked out in Analyse: only when it's really a different build)
    if tree and a.respec == "full" then
        Heading("Switching to this build")
        Note(format("%d of your %d points already fit. To switch, reset your talents at your class trainer " ..
            "(costs a little gold, more each time), then follow the green hints.", a.fits, a.spent))
        Note("Until then the tree shows the whole build in grey-blue: every talent with its points after the respec.", C.muted)
        y = y + 4
    end

    -- STATS: best first
    if plan.stats and #plan.stats > 0 then
        Heading("Stats to look for")
        -- FLAG installed: its stat values for this build (hit drops once you have enough)
        local stats, fromFlag = plan.stats, false
        if FLAG_StatOrder then
            local cls = MyClass()
            local key = (cls == "DRUID" and plan.key:find("_tank_")) and "DRUID_2_BEAR" or (cls .. "_" .. ns.MainTree(plan))
            local ok, list = pcall(FLAG_StatOrder, key, plan.key:find("leveling") ~= nil, 6)
            if ok and type(list) == "table" and #list > 0 then stats, fromFlag = list, true end
        end
        Note(table.concat(stats, "  >  "), C.text)
        if fromFlag then Note("Same order as FLAG's gear scores.", C.muted) end
        y = y + 4
    end

    -- NOTES (tips only - plan checks stay behind /tc check)
    if plan.notes and #plan.notes > 0 then
        Heading("Notes")
        for _, n in ipairs(plan.notes) do Note(n) end
        y = y + 4
    end

    -- OPTIONS + SHARING
    Heading("Options")
    Toggle("Remind me when I get a talent point", not (TalentCompassDB and TalentCompassDB.nudge == false), function(on)
        TalentCompassDB = TalentCompassDB or {}; TalentCompassDB.nudge = on
    end)
    Toggle("Compass tips in talent tooltips", TipsOn(), function(on)
        TalentCompassDB = TalentCompassDB or {}; TalentCompassDB.tooltips = on
    end)
    -- window look (shared with FLAG and FLAG Dungeons): click to switch
    if ns.ThemeCycle then
        Buttons("Theme: " .. ns.ThemeCycle("label", "theme"), function() ns.ThemeCycle("next", "theme") end,
                "Effects: " .. ns.ThemeCycle("label", "effects"), function() ns.ThemeCycle("next", "effects") end)
    end
    y = y + 8
    Heading("Respec planner")
    Note(FLAG_SecondSpecKit and "Your other build: its talents, the gear you own for it, what's missing and the cost on your AH."
        or "Your other build's talents. With FLAG: your gear for it, what's missing and the cost on your AH.", C.muted)
    Buttons("Respec planner", function() if ns.OpenKit then ns.OpenKit() end end,
        "Next build", function() if ns.KitStep then ns.KitStep(1); if ns.OpenKit and not TalentCompassKit:IsShown() then ns.OpenKit() end end end)
    y = y + 8
    Heading("Share")
    Buttons("Copy my talents", function() OpenShare("copy") end, "Load a code", function() OpenShare("load") end)

    content:SetHeight(y + 10)
    sourceLabel:SetText("Source: " .. (plan.source or "?"))
    if ns.UpdateSwitch then ns.UpdateSwitch() end
    BuildTips(tree, a, plan)
    if tree and tab:IsShown() then DrawOverlay(tree, a, window); HookTips(window) else ClearMarks() end
end



-- dock beside the talent window, or float in the middle with /tc
local function Dock()
    local w = TalentWindow()
    tab:ClearAllPoints()
    if w and w:IsShown() and TalentsShown() then
        tab:SetPoint("TOPLEFT", w, "TOPRIGHT", 2, 0)
        tab:SetHeight(math.max(360, w:GetHeight() or 480))
    else
        tab:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
        tab:SetHeight(480)
    end
end

local hooked = {}
local function HookWindow()
    for _, name in ipairs(TALENT_FRAMES) do
        local f = _G[name]
        local page = TalentsPage(f)
        if page and not hooked[page] and page.HookScript then
            hooked[page] = true
            page:HookScript("OnShow", function() Dock(); tab:Show(); ns.HideNudge(); C_Timer.After(0.2, ns.Refresh) end)
            page:HookScript("OnHide", function() tab:Hide(); ClearMarks() end)
        end
    end
end

-- ---------------------------------------------------------------------
--  Level-up nudge: a small card when you have a talent point to spend
-- ---------------------------------------------------------------------
local function OpenTalents()
    if InCombatLockdown and InCombatLockdown() then Print("Open your talents after combat (N).") return end
    if PlayerSpellsUtil and PlayerSpellsUtil.ToggleClassTalentFrame then pcall(PlayerSpellsUtil.ToggleClassTalentFrame)
    elseif ToggleTalentFrame then pcall(ToggleTalentFrame) end
    local w = TalentWindow()
    if not (w and w:IsShown()) then Print("Press N to open your talents.") end
end

local toast = CreateFrame("Button", "TalentCompassNudge", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
toast:SetSize(300, 58); toast:SetPoint("TOP", 0, -140)
Skin(toast, C.bg, C.green, 0.96); toast:SetFrameStrata("HIGH"); toast:Hide()
toast:SetMovable(true); toast:RegisterForDrag("LeftButton"); toast:SetClampedToScreen(true)
toast:SetScript("OnDragStart", toast.StartMoving)
toast:SetScript("OnDragStop", toast.StopMovingOrSizing)
toast.icon = toast:CreateTexture(nil, "ARTWORK"); toast.icon:SetSize(38, 38); toast.icon:SetPoint("LEFT", 10, 0)
toast.title = Text(toast, 13, C.green); toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, 0); toast.title:SetPoint("RIGHT", -28, 0)
toast.title:SetWordWrap(false)
toast.line = Text(toast, 12, C.text); toast.line:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -3); toast.line:SetPoint("RIGHT", -28, 0)
toast.line:SetWordWrap(false)
toast.hint = Text(toast, 10, C.muted); toast.hint:SetPoint("TOPLEFT", toast.line, "BOTTOMLEFT", 0, -3)
toast.hint:SetText("Click to open your talents")
local toastClose = CreateFrame("Button", nil, toast, "UIPanelCloseButton"); toastClose:SetSize(22, 22); toastClose:SetPoint("TOPRIGHT", 0, 0)
-- closed with the X: stays away until your next level
toastClose:SetScript("OnClick", function()
    toast:Hide()
    ns.Char().nudgeClosedAt = UnitLevel("player")
end)
toast:SetScript("OnClick", function(self) self:Hide(); OpenTalents() end)
toast:SetScript("OnEnter", function(self) self:SetBackdropColor(C.panel[1], C.panel[2], C.panel[3], 0.98) end)
toast:SetScript("OnLeave", function(self) self:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.96) end)

function ns.Nudge()
    local w = TalentWindow()
    if (TalentCompassDB and TalentCompassDB.nudge == false) or (w and w:IsShown() and TalentsShown()) then toast:Hide(); return end
    local closedAt = ns.Char().nudgeClosedAt
    if closedAt and closedAt == UnitLevel("player") then toast:Hide(); return end
    local plan, tree = CurrentPlan(), ReadTree()
    local free = FreePoints(tree)
    if not plan or free <= 0 then toast:Hide(); return end
    local a = Analyse(tree, plan)
    toast.title:SetText(free == 1 and "1 talent point to spend" or format("%d talent points to spend", free))
    if a.respec == "full" then
        toast.icon:SetTexture(134400)
        toast.line:SetText("Respec first - your talents follow another build.")
    elseif a.nextStep then
        local node = tree.byName[a.nextStep.name:lower()]
        toast.icon:SetTexture(SpellIcon(node and node.spellID))
        toast.line:SetText(format("Next: %s  %s(rank %d)|r", a.nextStep.name, Hex(C.muted), a.nextStep.want))
    else
        toast.icon:SetTexture(134400)
        toast.line:SetText(a.waiting and "Loading talent names..."
            or (a.outdated and #a.outdated > 0) and "This build is out of date - open your talents."
            or "Your build is complete.")
    end
    toast:Show()
end

function ns.HideNudge() toast:Hide() end

-- for other addons (FLAG reads the stat order of your chosen build)
-- FLAG calls this for every item it scores, and only uses a build you picked
-- yourself: no pick = a quick answer, without reading the talent tree.
function TalentCompass_GetBuild()
    local want = ns.Char().plan
    if not want then return { picked = false } end
    local p
    for _, plan in ipairs(AllPlans()) do if plan.key == want then p = plan; break end end
    if not p then return { picked = false } end
    -- picked = you chose it in the Compass tab (not just our default guess)
    return { key = p.key, name = p.name, mode = p.mode, stats = p.stats, tree = ns.MainTree(p),
             tank = p.key:find("_tank_") ~= nil, picked = true }
end
TalentCoach_GetBuild = TalentCompass_GetBuild   -- older FLAG versions look for this name

-- ---------------------------------------------------------------------
--  Events and slash commands
-- ---------------------------------------------------------------------
local ev = CreateFrame("Frame")
-- only events this game client has (some talent events differ between versions)
local function Listen(event)
    if C_EventUtils and C_EventUtils.IsEventValid then
        local ok, valid = pcall(C_EventUtils.IsEventValid, event)
        if ok and not valid then return false end
    end
    return pcall(ev.RegisterEvent, ev, event)
end
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
-- anything that changes your talents, your points or a talent's name:
-- forget the kept tree read, and refresh once a moment later
for _, e in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED",
                     "PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE", "SPELL_DATA_LOAD_RESULT" }) do
    Listen(e)
end

-- several of these events come in a burst: one refresh (and one level-up
-- card check) for the whole burst
local refreshQueued, nudgeQueued = false, false
local function QueueRefresh(nudge)
    InvalidateTree()
    if nudge then nudgeQueued = true end
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.3, function()
        refreshQueued = false
        InvalidateTree()
        if tab:IsShown() then ns.Refresh() end
        if nudgeQueued then nudgeQueued = false; ns.Nudge() end
    end)
end
ns.QueueRefresh = QueueRefresh   -- (tests)

ev:SetScript("OnEvent", function(_, event, arg, arg2)
    if event == "ADDON_LOADED" then
        if arg == ADDON then TalentCompassDB = TalentCompassDB or {} end
        HookWindow()       -- the talent UI loads the first time you open it
    elseif event == "PLAYER_LOGIN" then
        HookWindow()
        C_Timer.After(5, function()
            if CurrentPlan() then
                -- the "Ready" line once per character, not every login
                local c = ns.Char()
                if not c.readyShown then
                    c.readyShown = true
                    Print("Ready - open your talents (N) to see the Compass tab.")
                end
                ns.Nudge()
            end
        end)
    elseif event == "SPELL_DATA_LOAD_RESULT" then
        -- fires for every spell any addon asks about: only the talent names we wait for
        if ns.NameLoaded(arg, arg2) then QueueRefresh(false) end
    elseif event == "PLAYER_LEVEL_UP" then
        -- the level-up event fires before the new level is readable: wait a moment
        InvalidateTree()
        C_Timer.After(1, function() QueueRefresh(true) end)
    else
        QueueRefresh(event == "TRAIT_CONFIG_UPDATED")
    end
end)

SLASH_TALENTCOMPASS1 = "/tc"
SLASH_TALENTCOMPASS2 = "/talentcompass"
SLASH_TALENTCOMPASS3 = "/compass"
SlashCmdList.TALENTCOMPASS = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "check" then ns.CheckPlan()
    elseif msg == "kit" or msg == "second" then if ns.OpenKit then ns.OpenKit() end
    elseif msg == "dump" then ns.DumpTree()
    else
        HookWindow(); Dock()
        if tab:IsShown() then tab:Hide() else tab:Show(); ns.Refresh() end
    end
end
