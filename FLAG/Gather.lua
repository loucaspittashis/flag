-- =====================================================================
--  FLAG - Gather.lua
--  Herb & ore map: every herb and vein you gather is pinned on the world
--  map and the minimap, on top of the known spawn points (GatherData.lua,
--  from Wowhead's WoW: Forever database). Finds are shared with other FLAG
--  users (guild, group and the realm channel FLAG already uses for boats).
--
--  Pins: the item's icon in a round frame, ringed in the game's skill
--  colours (red = skill too low, orange, yellow, green, grey = trivial).
--  Bright = you or another FLAG user picked it there; dimmer = known spawn.
--  Hover for details and AH value; click for a waypoint; right-click hides
--  that herb/ore everywhere (/flag gather show brings them back).
-- =====================================================================
local ADDON, ns = ...
local floor, max, min, abs, sqrt, format = math.floor, math.max, math.min, math.abs, math.sqrt, string.format
local sin, cos = math.sin, math.cos
local tinsert, tsort, wipe = table.insert, table.sort, wipe

local Gather = {}
ns.Gather = Gather

local NODES  = ns.GatherNodes  or {}   -- name -> { kind "h"/"o", skill, itemID }
local SPAWNS = ns.GatherSpawns or {}   -- uiMapID -> { name -> packed coords }

local HERB_ICON = "Interface\\Icons\\INV_Misc_Herb_01"
local ORE_ICON  = "Interface\\Icons\\INV_Ore_Copper_01"
local MASK      = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHITE     = "Interface\\Buttons\\WHITE8X8"
local RING      = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Gather\\"

local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

-- ---------------------------------------------------------------------
--  Settings & saved data
-- ---------------------------------------------------------------------
local function DB() return ns.db or {} end
local function On(key) return DB()[key] ~= false end

local function Store()
    local db = ns.db
    if not db then return nil end
    local g = db.gather
    if type(g) ~= "table" then g = {}; db.gather = g end
    g.maps   = g.maps   or {}   -- uiMapID -> list of { n, x, y, c (times), t (last), by (sender, shared finds) }
    g.items  = g.items  or {}   -- node name -> itemID learned from the loot window
    g.counts = g.counts or {}   -- node name -> times you gathered it
    g.zones  = g.zones  or {}   -- node name -> { zone name -> times }
    g.hidden = g.hidden or {}   -- node name -> true (right-clicked away)
    g.since  = g.since  or time()
    g.lotus  = g.lotus  or {}   -- Black Lotus picks: { m = uiMapID, x, y, t = server time, by = picker or nil (you) }
    return g
end

-- Spots shared by other players: forget ones not seen again for 60 days, and
-- keep at most SHARED_MAX in all (oldest go first). Your own spots are kept.
local SHARED_KEEP, SHARED_MAX = 60 * 86400, 6000
local sharedTotal          -- counted once per session by PruneShared
local function PruneShared()
    local g = Store()
    if not g then return end
    local cutoff, all = time() - SHARED_KEEP, {}
    for mapID, list in pairs(g.maps) do
        for i = #list, 1, -1 do
            local p = list[i]
            if p.by and (p.t or 0) < cutoff then table.remove(list, i)   -- zero-ok: no time = very old
            elseif p.by then all[#all + 1] = { list, p } end
        end
        if #list == 0 then g.maps[mapID] = nil end
    end
    if #all > SHARED_MAX then
        tsort(all, function(a, b) return (a[2].t or 0) < (b[2].t or 0) end)   -- zero-ok: no time = oldest
        local drop = {}
        for i = 1, #all - SHARED_MAX do drop[all[i][2]] = true end
        for mapID, list in pairs(g.maps) do
            for i = #list, 1, -1 do if drop[list[i]] then table.remove(list, i) end end
            if #list == 0 then g.maps[mapID] = nil end
        end
        sharedTotal = SHARED_MAX
    else
        sharedTotal = #all
    end
end

-- ---------------------------------------------------------------------
--  Node info
-- ---------------------------------------------------------------------
local function NodeInfo(name)
    local n = NODES[name]
    local g = Store()
    local item = (g and g.items[name]) or (n and n[3])
    local kind = n and n[1]
    if not kind then
        local low = name and name:lower() or ""
        kind = (low:find("vein") or low:find("deposit") or low:find("ore") or low:find("chunk") or low:find("formation")) and "o" or "h"
    end
    return kind, n and n[2] or nil, item
end

local function NodeIcon(name)
    local kind, _, item = NodeInfo(name)
    local icon = item and GetItemIcon(item)
    return icon or (kind == "o" and ORE_ICON or HERB_ICON), kind
end

local GivesSkill
local SKILL_LINE = { h = { 182, "Herbalism" }, o = { 186, "Mining" } }
local skillCache, skillCacheAt = {}, 0
local function MySkill(kind)
    local now = GetTime()
    if now - skillCacheAt > 5 then wipe(skillCache); skillCacheAt = now end
    if skillCache[kind] == nil then
        local s = SKILL_LINE[kind]
        skillCache[kind] = (s and ns.GetProfessionSkill and ns.GetProfessionSkill(s[1], s[2])) or 0
    end
    return skillCache[kind]
end

-- the game's difficulty colours for a gathering node
local function SkillColor(kind, need)
    if not need then return 0.85, 0.75, 0.45 end           -- unknown requirement: soft gold
    local have = MySkill(kind)
    if have < need then return 0.95, 0.20, 0.15 end         -- red: can't gather yet
    if have < need + 25 then return 1.00, 0.50, 0.10 end    -- orange
    if have < need + 50 then return 1.00, 0.85, 0.10 end    -- yellow
    if have < need + 100 then return 0.25, 0.80, 0.25 end   -- green
    return 0.80, 0.80, 0.80                                 -- grey (trivial), kept light so the pin stays visible
end

-- which kinds to draw: herbs if you have Herbalism, ore if you have Mining
-- (both if you have neither but turned "show all" on, or always with it on)
-- known spawn points of herbs/ore above your skill are hidden unless asked
local function TooHigh(name)
    if DB().gatherShowTooHigh then return false end
    local kind, need = NodeInfo(name)
    return need ~= nil and MySkill(kind) > 0 and MySkill(kind) < need
end

local function KindShown(kind)
    local show = DB().gatherShow or "both"          -- "herb", "ore" or "both"
    if show == "herb" and kind ~= "h" then return false end
    if show == "ore" and kind ~= "o" then return false end
    if DB().gatherAllKinds then return true end
    return MySkill(kind) > 0
end

-- ---------------------------------------------------------------------
--  Per-map node lists (database spawns + your finds + shared finds)
-- ---------------------------------------------------------------------
local B36 = {}
for i = 0, 35 do B36[("0123456789abcdefghijklmnopqrstuvwxyz"):sub(i + 1, i + 1)] = i end
local decoded = {}       -- uiMapID -> list of { name, x, y } (0..1)
-- capital cities: Wowhead files a few Peacebloom / Silverleaf spawns from
-- the fields around them under the city, which then showed inside the walls
local CITY = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
local function Decode(mapID)
    local list = decoded[mapID]
    if list then return list end
    list = {}
    local z = not CITY[mapID] and SPAWNS[mapID]
    if z then
        for name, s in pairs(z) do
            for i = 1, #s - 3, 4 do
                local x = B36[s:sub(i, i)] * 36 + B36[s:sub(i + 1, i + 1)]
                local y = B36[s:sub(i + 2, i + 2)] * 36 + B36[s:sub(i + 3, i + 3)]
                list[#list + 1] = { name, x / 1000, y / 1000 }
            end
        end
    end
    decoded[mapID] = list
    return list
end

local NEAR = 0.006       -- 0.6% of the map: the same spot
local function FindNear(list, name, x, y, dist)
    dist = dist or NEAR
    for i = 1, #list do
        local p = list[i]
        if p.n == name and abs(p.x - x) < dist and abs(p.y - y) < dist then return p, i end
    end
end

-- everything to draw on one map: { name, x, y, own (table or nil) }
local mapCache, mapCacheVersion = {}, 0
local version = 1
local function Bump() version = version + 1 end
-- shared spots arrive in bursts (a zone answer is ~25 messages): redraw once
local bumpDue = false
local function BumpSoon()
    if bumpDue then return end
    bumpDue = true
    C_Timer.After(2, function() bumpDue = false; Bump() end)
end

-- which spots: "all" (known spawns too), "found" (gathered by you or other
-- FLAG users) or "mine" (only where you gathered yourself)
local function Source()
    local v = DB().gatherSource
    if v == "all" or v == "found" or v == "mine" then return v end
    return DB().gatherDatabase == false and "found" or "all"
end
Gather.Source = Source

local function PointsFor(mapID)
    local c = mapCache[mapID]
    if c and c.v == version then return c.list end
    local list = {}
    local g = Store()
    local own = g and g.maps[mapID] or {}
    local hidden = g and g.hidden or {}
    for i = 1, #own do
        local p = own[i]
        if not hidden[p.n] and not (p.by and Source() == "mine") then list[#list + 1] = { p.n, p.x, p.y, p } end
    end
    if Source() == "all" then
        for _, s in ipairs(Decode(mapID)) do
            if not hidden[s[1]] and not TooHigh(s[1]) and not FindNear(own, s[1], s[2], s[3], 0.012) then
                list[#list + 1] = { s[1], s[2], s[3] }
            end
        end
    end
    mapCache[mapID] = { v = version, list = list }
    return list
end

-- ---------------------------------------------------------------------
--  Pin look (shared by world map and minimap)
-- ---------------------------------------------------------------------
local function MakePin(parent, size)
    local pin = CreateFrame("Button", nil, parent)
    pin:SetSize(size, size)
    -- all round shapes are drawn textures (FLAG\Media\Gather), so pins stay
    -- round even where the game can't mask a texture
    pin.halo = pin:CreateTexture(nil, "BACKGROUND", nil, -1)   -- gold / blue glow: gathered here
    pin.halo:SetTexture(RING .. "ring")
    pin.halo:SetPoint("CENTER")
    pin.halo:SetBlendMode("ADD")
    pin.back = pin:CreateTexture(nil, "BACKGROUND", nil, 0)    -- dark disc behind the icon
    pin.back:SetTexture(RING .. "disc")
    pin.back:SetPoint("CENTER")
    pin.back:SetVertexColor(0, 0, 0, 0.85)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetPoint("CENTER")
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- (no texture masks: the icon is small enough that the ring hides its corners)
    pin.edge = pin:CreateTexture(nil, "OVERLAY", nil, 0)      -- black outline
    pin.edge:SetTexture(RING .. "ring_edge")
    pin.edge:SetPoint("CENTER")
    pin.edge:SetVertexColor(0, 0, 0, 0.9)
    pin.ring = pin:CreateTexture(nil, "OVERLAY", nil, 1)      -- skill colour
    pin.ring:SetTexture(RING .. "ring")
    pin.ring:SetPoint("CENTER")
    pin.shine = pin:CreateTexture(nil, "OVERLAY", nil, 2)
    pin.shine:SetTexture(RING .. "ring")
    pin.shine:SetPoint("CENTER")
    pin.shine:SetBlendMode("ADD")
    pin.shine:SetAlpha(0)
    pin.count = pin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    pin.count:SetPoint("BOTTOMRIGHT", 5, -4)
    local function Lay(self, w)
        self.halo:SetSize(w * 1.6, w * 1.6)
        self.back:SetSize(w * 0.9, w * 0.9)
        self.icon:SetSize(w * 0.64, w * 0.64)
        self.edge:SetSize(w * 1.22, w * 1.22)
        self.ring:SetSize(w * 1.22, w * 1.22)
        self.shine:SetSize(w * 1.22, w * 1.22)
    end
    pin:SetScript("OnSizeChanged", Lay)
    Lay(pin, size)
    return pin
end

-- orange or yellow: gathering it still raises your skill
function GivesSkill(kind, need)
    if not need then return true end
    local have = MySkill(kind)
    return have >= need and have < need + 50
end

local function StylePin(pin, p)
    local name = p[1]
    local icon, kind = NodeIcon(name)
    local _, need = NodeInfo(name)
    pin.name, pin.kind, pin.need, pin.own = name, kind, need, p[4]
    pin.icon:SetTexture(icon)
    local r, g, b = SkillColor(kind, need)
    pin.ring:SetVertexColor(r, g, b, 1)
    local own = p[4]
    if own then
        pin:SetAlpha(1)
        pin.icon:SetDesaturated(false)
        pin.halo:Show()
        if own.by then
            pin.halo:SetVertexColor(0.35, 0.75, 1, 1)
            pin.count:SetText("")
        else
            pin.halo:SetVertexColor(1, 0.82, 0.15, 1)
            pin.count:SetText((own.c or 1) > 1 and own.c or "")
        end
    else
        pin.halo:Hide()
        pin.count:SetText("")
        pin:SetAlpha((DB().gatherDbAlpha or 95) / 100)
        pin.icon:SetDesaturated(false)
    end
end

local function Ago(t)
    if not t then return nil end
    local d = time() - t
    if d < 3600 then return format("%d min ago", max(1, floor(d / 60))) end
    if d < 86400 then return format("%d h ago", floor(d / 3600)) end
    return format("%d days ago", floor(d / 86400))
end

local function PinEnter(self)
    self.shine:SetAlpha(0.8)
    local tip = GameTooltip
    tip:SetOwner(self, "ANCHOR_RIGHT")
    local kind, need, item = NodeInfo(self.name)
    local icon = NodeIcon(self.name)
    tip:AddLine(format("|T%s:18:18:0:0:64:64:5:59:5:59|t %s", icon, self.name), 1, 1, 1)
    local prof = kind == "o" and "Mining" or "Herbalism"
    local r, g, b = SkillColor(kind, need)
    if need then
        local have = MySkill(kind)
        tip:AddLine(format("%s %d%s", prof, need, have > 0 and format("  (you: %d)", have) or ""), r, g, b)
    else
        tip:AddLine(prof, r, g, b)
    end
    local own = self.own
    if (self.cluster or 1) > 1 then
        local kinds = 0
        for _ in pairs(self.mix or {}) do kinds = kinds + 1 end
        if kinds <= 1 then
            tip:AddLine(format("%d spots of %s here - zoom in to see each", self.cluster, self.name), 1, 1, 1)
        else
            tip:AddLine(format("%d spots here - zoom in to see each:", self.cluster), 1, 1, 1)
            local list = {}
            for name, c in pairs(self.mix) do list[#list + 1] = { name, c } end
            table.sort(list, function(a, b) return a[2] > b[2] end)
            for _, it in ipairs(list) do
                local k, need = NodeInfo(it[1])
                local r, g, b = SkillColor(k, need)
                tip:AddDoubleLine(format("|T%s:14:14:0:0:64:64:5:59:5:59|t %s", (NodeIcon(it[1])), it[1]), it[2], r, g, b, 1, 1, 1)
            end
        end
    end
    if own and not own.by then
        tip:AddLine(format("You gathered here %d time%s, last %s", own.c or 1, (own.c or 1) == 1 and "" or "s", Ago(own.t) or "?"), 1, 0.85, 0.2)
    elseif own and own.by then
        tip:AddLine(format("Found by %s, %s", own.by, Ago(own.t) or "?"), 0.35, 0.75, 1)
    else
        tip:AddLine("Known spawn point (Wowhead)", 0.7, 0.7, 0.7)
    end
    if item and ns.ItemValue then
        local v, src = ns.ItemValue(item)
        if v and ns.Money then
            tip:AddLine(format("%s: %s each (%s)", (ns.GetItemInfo and ns.GetItemInfo(item)) or "Yield", ns.Money(v), src == "AH" and "AH" or "vendor"), 0.9, 0.9, 0.9)
        end
    end
    if self.world then
        tip:AddLine(" ")
        tip:AddLine("Click: waypoint   Right-click: hide " .. self.name, 0.5, 0.5, 0.5)
    end
    tip:Show()
end
local function PinLeave(self)
    self.shine:SetAlpha(0)
    GameTooltip:Hide()
end

local function PinClick(self, button)
    if button == "RightButton" then
        local g = Store()
        if g then
            g.hidden[self.name] = true
            Bump()
            ns.Print(format("%s hidden from the maps. |cffffc840/flag gather show|r brings everything back.", self.name))
            Gather.Refresh()
        end
        return
    end
    if self.mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(self.mapID, self.x, self.y))
        if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
        if ok then ns.Print(format("Waypoint set: %s at %.1f, %.1f", self.name, self.x * 100, self.y * 100)) end
    end
end

-- ---------------------------------------------------------------------
--  World map
-- ---------------------------------------------------------------------
local wm = { pins = {}, used = 0 }
local PlayerMapPos    -- defined in the minimap section
local ZoneYards
local WORLD_SIZE = 14

local function WorldCanvas()
    local f = WorldMapFrame
    return f and f.ScrollContainer and f.ScrollContainer.Child, f and f.ScrollContainer
end

local function ZoneMap(mapID)
    if not (mapID and C_Map and C_Map.GetMapInfo) then return false end
    local info = C_Map.GetMapInfo(mapID)
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    return info and info.mapType == zoneType
end

-- what to draw on the shown map: a zone map shows its own points; a
-- continent map shows every zone's own and shared finds, plus the known
-- spawn points of the zone you are in (all zones at once would bury the map)
local NEAR_YARDS = 400
local zoneYards = {}
-- a zone's width and height in yards (from two corners in world coordinates)
function ZoneYards(mapID)
    if not mapID then return nil end
    local z = zoneYards[mapID]
    if z == nil then
        z = false
        if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
            local ok1, _, a = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
            local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
            if ok1 and ok2 and a and b and not ns.IsSecret(a.x) and not ns.IsSecret(b.x) then
                local ax, ay = a.x, a.y
                local bx, by = b.x, b.y
                if a.GetXY then ax, ay = a:GetXY() end
                if b.GetXY then bx, by = b:GetXY() end
                if ax and bx then z = { abs(ay - by), abs(ax - bx) } end   -- width = west-east, height = north-south
            end
        end
        zoneYards[mapID] = z
    end
    if z then return z[1], z[2] end
end

local function WorldPoints(mapID)
    local out = {}
    if ZoneMap(mapID) then
        for _, p in ipairs(PointsFor(mapID)) do out[#out + 1] = { p, mapID, p[2], p[3] } end
        return out, false
    end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local contType = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    if not (info and info.mapType == contType and C_Map.GetMapChildrenInfo and C_Map.GetMapRectOnMap) then return out, false end
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    local g = Store()
    -- around you: the same spots as your minimap (known spawns within about
    -- 400 yards); the rest of the continent only shows gathered spots
    local here, hx, hy = PlayerMapPos()
    local zw, zh = ZoneYards(here)
    local ok, kids = pcall(C_Map.GetMapChildrenInfo, mapID, zoneType)
    for _, z in ipairs(ok and kids or {}) do
        local zid = z.mapID
        local own = g and g.maps[zid]
        if zid == here or (own and #own > 0) then
            local okR, l, r, t, b = pcall(C_Map.GetMapRectOnMap, zid, mapID)
            if okR and l and r and t and b and r > l and b > t then
                for _, p in ipairs(PointsFor(zid)) do
                    local nearYou = zid == here and zw and ((p[2] - hx) * zw) ^ 2 + ((p[3] - hy) * zh) ^ 2 < NEAR_YARDS * NEAR_YARDS
                    if p[4] or nearYou then
                        out[#out + 1] = { p, zid, l + p[2] * (r - l), t + p[3] * (b - t) }
                    end
                end
            end
        end
    end
    return out, true
end

-- ---------------------------------------------------------------------
--  Route: one loop through the pins (all shown, or Black Lotus only).
--  Nearest-neighbour start, then 2-opt to untangle crossings.
-- ---------------------------------------------------------------------
local function RouteOrder(pts)
    local n = #pts
    if n < 2 then return {} end
    local function d(a, b) local dx, dy = pts[a][1] - pts[b][1], pts[a][2] - pts[b][2]; return sqrt(dx * dx + dy * dy) end
    local used, order = { [1] = true }, { 1 }
    for _ = 2, n do
        local last, best, bd = order[#order], nil, math.huge
        for j = 1, n do
            if not used[j] then local dj = d(last, j); if dj < bd then best, bd = j, dj end end
        end
        used[best] = true
        order[#order + 1] = best
    end
    if n <= 160 then
        local improved, rounds = true, 0
        while improved and rounds < 30 do
            improved, rounds = false, rounds + 1
            for i = 1, n - 2 do
                for k = i + 2, (i == 1) and (n - 1) or n do      -- (1 and n share an edge in the loop)
                    local a, b, c = order[i], order[i + 1], order[k]
                    local e = order[k % n + 1]
                    if d(a, b) + d(c, e) > d(a, c) + d(b, e) + 1e-6 then
                        local lo, hi = i + 1, k
                        while lo < hi do order[lo], order[hi] = order[hi], order[lo]; lo, hi = lo + 1, hi - 1 end
                        improved = true
                    end
                end
            end
        end
    end
    return order
end

local function DrawRoute(canvas, pts, scale, key)
    wm.lines = wm.lines or {}
    for _, l in ipairs(wm.lines) do l:Hide() end
    if #pts < 2 or not wm.layer.CreateLine then return end
    -- the order only changes with the pins, not with zoom: worked out once
    local order
    if wm.routeKey == key and wm.routeOrder and #wm.routeOrder == #pts then order = wm.routeOrder
    else order = RouteOrder(pts); wm.routeKey, wm.routeOrder = key, order end
    local thick = 3 / max(scale, 0.05)
    for i = 1, #order do
        local a, b = pts[order[i]], pts[order[i % #order + 1]]
        local l = wm.lines[i]
        if not l then
            l = wm.layer:CreateLine(nil, "BACKGROUND")
            l:SetColorTexture(1, 0.82, 0.2, 0.75)
            wm.lines[i] = l
        end
        l:SetThickness(thick)
        l:SetStartPoint("TOPLEFT", canvas, a[1], -a[2])
        l:SetEndPoint("TOPLEFT", canvas, b[1], -b[2])
        l:Show()
    end
end

function Gather.DrawWorld()
    local canvas, scroll = WorldCanvas()
    if not canvas then return end
    if not wm.layer then
        wm.layer = CreateFrame("Frame", nil, canvas)
        wm.layer:SetAllPoints(canvas)
        wm.layer:SetFrameLevel(canvas:GetFrameLevel() + 1500)
    end
    for i = 1, wm.used do wm.pins[i]:Hide() end
    wm.used = 0
    for _, l in ipairs(wm.lines or {}) do l:Hide() end
    if not (On("gatherMap") and On("gatherWorldMap")) then return end
    -- stay above everything the map draws (its land art and overlays can
    -- sit on high frame levels and would fade our pins)
    local top = canvas:GetFrameLevel()
    for _, child in ipairs({ canvas:GetChildren() }) do
        if child ~= wm.layer and child.GetFrameLevel then top = max(top, child:GetFrameLevel()) end
    end
    -- ...but under your own arrow and your group's dots
    local player
    if WorldMapFrame.EnumeratePinsByTemplate then
        for _, tpl in ipairs({ "GroupMembersPinTemplate", "UnitPositionFrameTemplate" }) do
            local ok, it = pcall(WorldMapFrame.EnumeratePinsByTemplate, WorldMapFrame, tpl)
            if ok and it then
                for pin in it do
                    if pin.GetFrameLevel then player = player and min(player, pin:GetFrameLevel()) or pin:GetFrameLevel() end
                end
            end
        end
    end
    local want = min(top + 5, 9900)
    if player and player > canvas:GetFrameLevel() + 4 then want = player - 4 end   -- our pins sit up to 3 above the layer
    if wm.layer:GetFrameLevel() ~= want then wm.layer:SetFrameLevel(want) end
    local mapID = WorldMapFrame:GetMapID()
    local list, continent = WorldPoints(mapID)
    if #list == 0 then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not w or w <= 1 then return "wait" end
    local scale = (scroll and scroll.GetCanvasScale and scroll:GetCanvasScale()) or 1
    local size = (DB().gatherPinSize or WORLD_SIZE) * (continent and 0.9 or 1) / max(scale, 0.05)
    -- on the map: only what still gives you skill (orange and yellow), unless
    -- "Every herb & ore on the map" is on. The minimap keeps showing everything.
    -- (not when you chose to see only gathered spots: then you see all of them)
    local skillOnly = DB().gatherMapAll ~= true and Source() == "all"
    -- spots close together (any herb or ore) become one pin with a count;
    -- its icon is the one that matters most (your own spot, else the herb
    -- that gives the most skill, else the most common); hover for the list
    local cell = size * 2.4
    local groups, order = {}, {}
    for _, e in ipairs(list) do
        local p = e[1]
        local kind, need = NodeInfo(p[1])
        if KindShown(kind) and (not skillOnly or GivesSkill(kind, need)) then
            local cx, cy = e[3] * w, e[4] * h
            local key = floor(cx / cell) .. ":" .. floor(cy / cell)
            local gr = groups[key]
            if not gr then
                gr = { e = e, n = 0, sx = 0, sy = 0, zx = 0, zy = 0, names = {}, first = {} }
                groups[key] = gr
                order[#order + 1] = gr
            end
            gr.n = gr.n + 1
            gr.sx, gr.sy = gr.sx + cx, gr.sy + cy
            gr.zx, gr.zy = gr.zx + p[2], gr.zy + p[3]
            gr.names[p[1]] = (gr.names[p[1]] or 0) + 1
            gr.first[p[1]] = gr.first[p[1]] or e
            if p[4] then gr.own = gr.own or e end
        end
    end
    local function Rank(name)       -- lower = more important
        local kind, need = NodeInfo(name)
        if not need then return 3 end
        local have = MySkill(kind)
        if have >= need and have < need + 25 then return 1 end      -- orange
        if have >= need and have < need + 50 then return 2 end      -- yellow
        return 3
    end
    for _, gr in ipairs(order) do
        if gr.own then gr.e = gr.own
        else
            local best, bestR, bestN
            for name, c in pairs(gr.names) do
                local r = Rank(name)
                if not best or r < bestR or (r == bestR and c > bestN) then best, bestR, bestN = name, r, c end
            end
            gr.e = gr.first[best] or gr.e
        end
    end
    for _, gr in ipairs(order) do
        local e = gr.e
        local p = e[1]
        wm.used = wm.used + 1
        local pin = wm.pins[wm.used]
        if not pin then
            pin = MakePin(wm.layer, size)
            pin.world = true
            pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            pin:SetScript("OnEnter", PinEnter)
            pin:SetScript("OnLeave", PinLeave)
            pin:SetScript("OnClick", PinClick)
            wm.pins[wm.used] = pin
        end
        local big = (p[4] or gr.n > 1) and size * 1.25 or size
        pin:SetSize(big, big)
        pin:SetFrameLevel(wm.layer:GetFrameLevel() + (p[4] and 3 or gr.n > 1 and 2 or 1))
        StylePin(pin, p)
        pin.cluster = gr.n
        pin.mix = gr.names
        if gr.n > 1 then
            pin.count:SetText(gr.n)
            pin:SetAlpha(1)
        end
        pin.mapID, pin.x, pin.y = e[2], gr.zx / gr.n, gr.zy / gr.n
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", gr.sx / gr.n, -gr.sy / gr.n)
        pin:Show()
    end
    -- the route (Map button > Route)
    -- (zone maps only: on a continent map the loop would join spots of
    -- different zones with long lines across the whole map)
    local route = not continent and DB().gatherRoute
    if route == "lotus" or route == "all" then
        local pts = {}
        for _, gr in ipairs(order) do
            if route == "all" or (gr.names and gr.names["Black Lotus"]) then pts[#pts + 1] = { gr.sx / gr.n, gr.sy / gr.n } end
        end
        -- the saved order is reused only for the very same points: zooming
        -- regroups the pins, and an old order on new points crosses all over
        local sig = {}
        for i, p in ipairs(pts) do sig[i] = floor(p[1] / max(w, 1) * 500) .. "," .. floor(p[2] / max(h, 1) * 500) end
        if #pts <= 400 then pcall(DrawRoute, canvas, pts, scale, format("%s:%s:%d:%s", tostring(mapID), route, version, table.concat(sig, ";"))) end
        wm.routeCount = #pts
    else
        wm.routeCount = nil
    end
end

-- redraw when the shown map or the zoom changes (checked a few times a second)
local function WatchWorldMap()
    local f = CreateFrame("Frame")
    local lastMap, lastScale, lastV, lastW, acc = nil, nil, nil, nil, 0
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.1 then return end
        acc = 0
        if not (WorldMapFrame and WorldMapFrame:IsShown()) then lastMap = nil; return end
        local _, scroll = WorldCanvas()
        local m = WorldMapFrame:GetMapID()
        local s = scroll and scroll.GetCanvasScale and scroll:GetCanvasScale() or 1
        local canvas = WorldCanvas()
        local w = canvas and canvas:GetWidth() or 0   -- zero-ok: no canvas = not laid out, DrawWorld waits
        if m ~= lastMap or s ~= lastScale or lastV ~= version or w ~= lastW then
            local ok, res = pcall(Gather.DrawWorld)
            if not ok and ns.ReportError then ns.ReportError("Gather", res) end
            -- the map can still be laying itself out: try again next time
            if ok and res ~= "wait" then lastMap, lastScale, lastV, lastW = m, s, version, w end
            Gather.lastDraw = { map = m, ok = ok, res = ok and res or tostring(res), pins = wm.used, w = w }
        end
    end)
end

-- ---------------------------------------------------------------------
--  Minimap
-- ---------------------------------------------------------------------
local mm = { pins = {}, used = 0 }
local MINI_SIZE = 18

-- minimap pins are open rings in the skill colour: the game's own tracking
-- dot shows inside the ring when the herb or vein is really there
local function MakeMiniPin(size)
    local pin = CreateFrame("Frame", nil, Minimap)
    pin:SetSize(size, size)
    pin.edge = pin:CreateTexture(nil, "BACKGROUND")
    pin.edge:SetTexture(RING .. "ring_edge")
    pin.edge:SetAllPoints()
    pin.edge:SetVertexColor(0, 0, 0, 0.8)
    pin.ring = pin:CreateTexture(nil, "ARTWORK")
    pin.ring:SetTexture(RING .. "ring")
    pin.ring:SetAllPoints()
    pin:EnableMouse(false)
    return pin
end
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR  = { [0] = 300, 240, 180, 120, 80, 50 }

local worldCache = {}    -- mapID -> { [point] = { wx, wy } } via weak keys
local function WorldXY(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, cont, w = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not w or ns.IsSecret(cont) then return nil end
    local wx, wy = w.x, w.y
    if w.GetXY then wx, wy = w:GetXY() end
    if wx == nil or ns.IsSecret(wx) or ns.IsSecret(wy) then return nil end
    return wx, wy
end

PlayerMapPos = function()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okM, m = pcall(C_Map.GetBestMapForUnit, "player")
    if not okM or not m or ns.IsSecret(m) then return nil end
    local okP, p = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if not okP or not p or ns.IsSecret(p) then return nil end
    local x, y = p.x, p.y
    if p.GetXY then x, y = p:GetXY() end
    if not x or ns.IsSecret(x) or ns.IsSecret(y) or (x == 0 and y == 0) then return nil end
    return m, x, y
end

local function InInstance()
    local ok, inside = pcall(IsInInstance)
    return ok and inside and not ns.IsSecret(inside) and inside or false
end

-- Minimap in two steps, so the rings glide with the map instead of jumping:
--  1) twice a second: which spots are near you (with their world position)
--     and how each ring looks
--  2) every frame: where each of those rings sits on the minimap now
local near = {}          -- { wx, wy, pin }
local nearMap, worldOf = nil, setmetatable({}, { __mode = "k" })

-- Is the minimap in its indoor scale? IsIndoors() doesn't always match what
-- the minimap shows (caves, tunnels, some towns), and then the rings slide
-- along with you. The minimap keeps one zoom level for outdoors and one for
-- indoors: compare its zoom with the outdoor setting (the trick map addons
-- use; the zoom is nudged and put straight back when the two are equal).
local miniIndoors = nil
local function UpdateMiniIndoors()
    if not (Minimap and Minimap.GetZoom and Minimap.SetZoom and GetCVar) then miniIndoors = nil; return end
    local zoom = Minimap:GetZoom()
    local out, inside = GetCVar("minimapZoom"), GetCVar("minimapInsideZoom")
    if zoom == nil or out == nil or inside == nil then miniIndoors = nil; return end
    Gather.zoomNudgeAt = GetTime()          -- our own nudge fires MINIMAP_UPDATE_ZOOM too
    if out == inside then
        Minimap:SetZoom(zoom < 2 and zoom + 1 or zoom - 1)
    end
    miniIndoors = tonumber(GetCVar("minimapZoom")) ~= Minimap:GetZoom()
    Minimap:SetZoom(zoom)
end
Gather.UpdateMiniIndoors = UpdateMiniIndoors

local function MiniView()
    local mapID, px, py = PlayerMapPos()
    if not mapID then return nil end
    local pwx, pwy = WorldXY(mapID, px, py)
    if not pwx then return nil end
    local zoom = Minimap:GetZoom() or 0
    local indoors = miniIndoors
    if indoors == nil then indoors = IsIndoors and IsIndoors() end
    local radius = ((indoors and INDOOR or OUTDOOR)[zoom] or 466) / 2
    return mapID, pwx, pwy, radius
end

function Gather.CollectMinimap()
    for i = 1, mm.used do mm.pins[i]:Hide() end
    mm.used = 0
    wipe(near)
    if not (On("gatherMap") and On("gatherMinimap")) or not Minimap or InInstance() then return end
    local mapID, pwx, pwy, radius = MiniView()
    if not mapID then return end
    nearMap = mapID
    local reach = radius * 1.8            -- a margin: you move before the next look
    local size = DB().gatherMiniSize or MINI_SIZE
    for _, p in ipairs(PointsFor(mapID)) do
        local kind = NodeInfo(p[1])
        if KindShown(kind) then
            local w = worldOf[p]
            if w == nil then
                local wx, wy = WorldXY(mapID, p[2], p[3])
                w = wx and { wx, wy } or false
                worldOf[p] = w
            end
            if w and abs(w[1] - pwx) < reach and abs(w[2] - pwy) < reach and mm.used < 120 then
                mm.used = mm.used + 1
                local pin = mm.pins[mm.used]
                if not pin then
                    pin = MakeMiniPin(size)
                    pin:SetFrameStrata(Minimap:GetFrameStrata())
                    pin:SetFrameLevel(Minimap:GetFrameLevel() + 5)
                    mm.pins[mm.used] = pin
                end
                pin:SetSize(size, size)
                local _, need = NodeInfo(p[1])
                pin.ring:SetVertexColor(SkillColor(kind, need))
                pin:SetAlpha(p[4] and 1 or 0.6)
                pin.baseAlpha = p[4] and 1 or 0.6
                if p[4] and not p[4].by then pin.edge:SetVertexColor(1, 0.82, 0.15, 1)
                elseif p[4] then pin.edge:SetVertexColor(0.35, 0.75, 1, 1)
                else pin.edge:SetVertexColor(0, 0, 0, 0.8) end
                near[#near + 1] = { w[1], w[2], pin }
            end
        end
    end
    Gather.PlaceMinimap()
end

function Gather.PlaceMinimap()
    if #near == 0 then return end
    local mapID, pwx, pwy, radius = MiniView()
    if not mapID or mapID ~= nearMap then
        for i = 1, #near do near[i][3]:Hide() end
        return
    end
    local half = Minimap:GetWidth() / 2
    local k = half / radius
    local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
    local cf, sf = 1, 0
    if rotate and GetPlayerFacing then
        local f = GetPlayerFacing()
        if f and not ns.IsSecret(f) then cf, sf = cos(f), sin(f) end
    end
    local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
    local lim = square and (half - 4) or (half - 5) * (half - 5)
    for i = 1, #near do
        local e = near[i]
        local ex, ny = (pwy - e[2]) * k, (e[1] - pwx) * k
        if rotate then ex, ny = ex * cf + ny * sf, -ex * sf + ny * cf end
        local inside
        if square then inside = abs(ex) <= lim and abs(ny) <= lim else inside = ex * ex + ny * ny <= lim end
        local pin = e[3]
        if inside then
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", Minimap, "CENTER", ex, ny)
            -- the game draws your arrow under addon frames: rings right on top
            -- of it fade out so the arrow stays visible
            local d2 = ex * ex + ny * ny
            pin:SetAlpha(d2 < 100 and 0.1 or d2 < 225 and (pin.baseAlpha or 0.6) * 0.45 or (pin.baseAlpha or 0.6))
            pin:Show()
        else
            pin:Hide()
        end
    end
end

-- kept for /reload-safe callers
function Gather.DrawMinimap() Gather.CollectMinimap() end

local function WatchMinimap()
    local acc, lastV = 0, nil
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        local ok, err
        if acc >= 0.5 or lastV ~= version then
            acc, lastV = 0, version
            ok, err = pcall(Gather.CollectMinimap)
        else
            ok, err = pcall(Gather.PlaceMinimap)
        end
        if not ok and ns.ReportError then ns.ReportError("Gather", err) end
    end)
end

function Gather.Refresh()
    Bump()
    pcall(Gather.DrawWorld)
    pcall(Gather.DrawMinimap)
end

-- ---------------------------------------------------------------------
--  Recording what you gather
-- ---------------------------------------------------------------------
local GATHER_SPELLS = {
    [2366] = "h", [2368] = "h", [3570] = "h", [11993] = "h",
    [2575] = "o", [2576] = "o", [3564] = "o", [10248] = "o",
}
local GATHER_NAMES = { ["Herb Gathering"] = "h", ["Mining"] = "o", ["Herbalism"] = "h" }

local function GatherKind(spellID)
    if not spellID or ns.IsSecret(spellID) then return nil end
    if GATHER_SPELLS[spellID] then return GATHER_SPELLS[spellID] end
    local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID))
    return name and GATHER_NAMES[name]
end

-- item -> node name, for when the cast has no target name
local itemToNode
local function NodeFromItem(itemID)
    if not itemToNode then
        itemToNode = {}
        for name, n in pairs(NODES) do
            if n[3] and not itemToNode[n[3]] and not name:find("^Ooze") and not name:find("^Wilt") and not name:find("^Stunted")
               and not name:find("^Poor") and not name:find("^Small") and not name:find("^Rich") then
                itemToNode[n[3]] = name
            end
        end
    end
    return itemToNode[itemID]
end

local pending          -- { kind, name, guid, at }
local lastGather       -- { name, at } for the loot window that follows

local Share            -- defined below

local function Record(name, kind)
    local g = Store()
    if not g or not name or name == "" then return end
    local mapID, x, y = PlayerMapPos()
    if not mapID then return end
    local list = g.maps[mapID]
    if not list then list = {}; g.maps[mapID] = list end
    local p = FindNear(list, name, x, y)
    local now = time()
    if p then
        p.c = (p.c or 0) + 1
        p.t = now
        if p.by then p.by = nil; p.c = 1 end      -- a shared spot you now gathered yourself
    else
        p = { n = name, x = floor(x * 1000 + 0.5) / 1000, y = floor(y * 1000 + 0.5) / 1000, c = 1, t = now }
        list[#list + 1] = p
        if Share then Share(mapID, p) end
    end
    g.counts[name] = (g.counts[name] or 0) + 1
    if name == "Black Lotus" and Gather.LotusPicked then pcall(Gather.LotusPicked, mapID, x, y) end
    local zone = GetZoneText and GetZoneText() or "?"
    if ns.IsSecret(zone) then zone = "?" end
    g.zones[name] = g.zones[name] or {}
    g.zones[name][zone] = (g.zones[name][zone] or 0) + 1
    lastGather = { name = name, at = GetTime() }
    Bump()
end

local function OnSent(unit, target, castGUID, spellID)
    if unit ~= "player" then return end
    local kind = GatherKind(spellID)
    if not kind then return end
    if ns.IsSecret(target) or ns.IsSecret(castGUID) then target = nil end
    pending = { kind = kind, name = (type(target) == "string" and target ~= "") and target or nil, guid = castGUID, at = GetTime() }
end

local function OnSucceeded(unit, castGUID, spellID)
    if unit ~= "player" or not pending then return end
    if ns.IsSecret(castGUID) then return end
    if pending.guid and castGUID and pending.guid ~= castGUID then return end
    local p = pending
    pending = nil
    if p.name then
        Record(p.name, p.kind)
    else
        lastGather = { kind = p.kind, at = GetTime(), unnamed = true }
    end
end

-- the loot window right after a gather: learn the node's item (its icon),
-- and name the node from the item when the cast gave no name
local function OnLoot()
    local lg = lastGather
    if not lg or GetTime() - lg.at > 4 then return end
    local first
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do   -- zero-ok: no loot API = no slots to read
        local link = GetLootSlotLink(slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then first = first or id end
        if id and lg.unnamed then
            local name = NodeFromItem(id)
            if name then lastGather = nil; Record(name, lg.kind); return end
        end
    end
    if first and lg.name and not lg.unnamed then
        local g = Store()
        local n = NODES[lg.name]
        if g and not (n and n[3]) and not g.items[lg.name] then g.items[lg.name] = first; Bump() end
    end
    lastGather = nil
end

-- ---------------------------------------------------------------------
--  Sharing with other FLAG users
-- ---------------------------------------------------------------------
local PREFIX = "FLAGGA"
local CHANNEL = "FLAGTimers"      -- the hidden realm channel Transport.lua joins
local sendOK = false
local outbox, sending = {}, false

local function ChannelId()
    if not GetChannelName then return nil end
    local ok, id = pcall(GetChannelName, CHANNEL)
    if ok and type(id) == "number" and id > 0 then return id end
end

-- this session's sharing traffic, for /flag gather share
local stats = { sent = 0, got = 0, added = 0, heard = {} }   -- zero-ok: real counters that start at nothing

local function SendNow(msg, where)
    if not (sendOK and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    stats.sent = stats.sent + 1
    if where ~= "CHANNEL" then
        if IsInGuild and IsInGuild() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD") end
        if IsInRaid and IsInRaid() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "RAID")
        elseif IsInGroup and IsInGroup() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "PARTY") end
    end
    if where ~= "CLOSE" then
        local id = ChannelId()
        if id then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id) end
    end
end

-- one message a second at most: the game drops bursts
local function Pump()
    local item = table.remove(outbox, 1)
    if not item then sending = false; return end
    SendNow(item[1], item[2])
    C_Timer.After(1, Pump)
end
local function Queue(msg, where)
    if #outbox > 60 then return end
    outbox[#outbox + 1] = { msg, where }
    if not sending then sending = true; C_Timer.After(0.2, Pump) end
end

local function Encode(mapID, p)
    return format("N1:%d:%d:%d:%s", mapID, floor(p.x * 1000 + 0.5), floor(p.y * 1000 + 0.5), p.n)
end

Share = function(mapID, p)
    if not On("gatherShare") then return end
    Queue(Encode(mapID, p))
end

local senderAdds = {}   -- sender -> { count, since } (one hour windows)
local function AddShared(mapID, x, y, name, sender)
    if not NODES[name] then return false end                 -- only real herb / ore names
    if x < 0 or x > 1000 or y < 0 or y > 1000 then return false end
    if not SPAWNS[mapID] then return false end               -- only zones that have herbs / ore
    local g = Store()
    if not g then return false end
    if not sharedTotal then PruneShared() end
    if (sharedTotal or 0) >= SHARED_MAX then return false end   -- zero-ok: just counted
    -- one player can add at most 300 spots an hour
    local who = sender or "?"
    local s = senderAdds[who]
    if not s or GetTime() - s[2] > 3600 then s = { 0, GetTime() }; senderAdds[who] = s end
    if s[1] >= 300 then return false end
    local list = g.maps[mapID]
    if not list then list = {}; g.maps[mapID] = list end
    x, y = x / 1000, y / 1000
    local near = FindNear(list, name, x, y)
    if near then
        if near.by then near.t = time() end   -- seen again: keep it longer
        return false
    end
    local shared = 0
    for i = 1, #list do if list[i].by then shared = shared + 1 end end
    if shared >= 600 then return false end                    -- keep saved data small
    list[#list + 1] = { n = name, x = x, y = y, c = 1, t = time(), by = sender and sender:match("^([^-]+)") or "?" }
    s[1] = s[1] + 1
    sharedTotal = (sharedTotal or 0) + 1   -- zero-ok: counted above
    return true
end

local answerDue = false
local lastAnswer = 0
local function Answer(where)
    if GetTime() - lastAnswer < 600 then return end
    lastAnswer = GetTime()
    local g = Store()
    if not g then return end
    local mine = {}
    for mapID, list in pairs(g.maps) do
        for _, p in ipairs(list) do
            if not p.by then mine[#mine + 1] = { mapID, p } end
        end
    end
    tsort(mine, function(a, b) return (a[2].t or 0) > (b[2].t or 0) end)
    for i = 1, min(25, #mine) do Queue(Encode(mine[i][1], mine[i][2]), where) end
end

-- Spots of one zone, packed: "N2:map:x:y:name;x:y:name;..." (fits ~8 a message)
local function PackZone(mapID, list)
    local msgs, cur = {}, ""
    local head = "N2:" .. mapID .. ":"
    for _, p in ipairs(list) do
        local part = format("%d:%d:%s", floor(p.x * 1000 + 0.5), floor(p.y * 1000 + 0.5), p.n)
        if #head + #cur + #part + 1 > 240 then msgs[#msgs + 1] = head .. cur; cur = "" end
        cur = cur == "" and part or (cur .. ";" .. part)
    end
    if cur ~= "" then msgs[#msgs + 1] = head .. cur end
    return msgs
end

-- Someone entered a zone and asked what FLAG users found there ("Q2:map").
-- Every FLAG user with own finds there answers once (finds differ per
-- person), after a random wait, at most 3 messages, once per 15 min a zone.
local zoneAnswered = {}
local function AnswerZone(mapID, where)
    if GetTime() - (zoneAnswered[mapID] or -9999) < 900 then return end
    local g = Store()
    local list = g and g.maps[mapID]
    if not list then return end
    local mine = {}
    for _, p in ipairs(list) do if not p.by then mine[#mine + 1] = p end end
    if #mine == 0 then return end
    zoneAnswered[mapID] = GetTime()
    tsort(mine, function(a, b) return (a.c or 0) > (b.c or 0) end)   -- most-picked spots first
    local msgs = PackZone(mapID, mine)
    for i = 1, min(3, #msgs) do Queue(msgs[i], where) end
end

-- Ask for the zone you are in (on arrival), at most once per 30 min a zone.
local zoneAsked = {}
local function AskZone()
    if not On("gatherShare") then return end
    local mapID = PlayerMapPos()
    if not mapID or GetTime() - (zoneAsked[mapID] or -9999) < 1800 then return end
    zoneAsked[mapID] = GetTime()
    Queue("Q2:" .. mapID)
end
Gather.AskZone = AskZone

-- ---------------------------------------------------------------------
--  Black Lotus pick log: every pick with its time (yours and other FLAG
--  users'), so /flag lotus can show where and when Lotus was last seen
--  and how long a zone usually waits between two picks.
--  "L1:map:x:y:serverTime" - sent on each pick, and recent ones when
--  someone asks about a zone.
-- ---------------------------------------------------------------------
local function ServerNow() return (GetServerTime and GetServerTime()) or time() end
local LOTUS_KEEP = 14 * 86400            -- forget picks older than two weeks
local LOTUS_MAX = 400

local function LotusAdd(m, x, y, t, by)
    local g = Store()
    if not g or not (m and x and y and t) then return false end
    local now = ServerNow()
    if t > now + 300 or t < now - LOTUS_KEEP then return false end
    if t > now then t = now end           -- a sender's clock a bit ahead: no "-3m ago"
    local fromSender = 0
    for _, e in ipairs(g.lotus) do        -- the same pick heard twice
        if e.m == m and abs(e.t - t) < 180 and abs(e.x - x) < 0.01 and abs(e.y - y) < 0.01 then return false end
        if by and e.by == by and e.t > now - 86400 then fromSender = fromSender + 1 end
    end
    if by and fromSender >= 20 then return false end   -- one player can't flood the log
    g.lotus[#g.lotus + 1] = { m = m, x = floor(x * 1000 + 0.5) / 1000, y = floor(y * 1000 + 0.5) / 1000, t = t, by = by }
    tsort(g.lotus, function(a, b) return a.t < b.t end)
    while #g.lotus > LOTUS_MAX or (g.lotus[1] and g.lotus[1].t < now - LOTUS_KEEP) do table.remove(g.lotus, 1) end
    return true
end

local function LotusMsg(e)
    return format("L1:%d:%d:%d:%d", e.m, floor(e.x * 1000 + 0.5), floor(e.y * 1000 + 0.5), e.t)
end

function Gather.LotusPicked(mapID, x, y)
    local t = ServerNow()
    if LotusAdd(mapID, x, y, t, nil) and On("gatherShare") then
        Queue(LotusMsg({ m = mapID, x = x, y = y, t = t }))
    end
end

-- picks from the last two days in one zone, newest first, at most 4
local lotusAnswered = {}   -- mapID -> GetTime() of our last answer
local function AnswerLotus(mapID, where)
    local g = Store()
    if not g then return end
    if lotusAnswered[mapID] and GetTime() - lotusAnswered[mapID] < 900 then return end
    lotusAnswered[mapID] = GetTime()
    local now, n = ServerNow(), 0
    for i = #g.lotus, 1, -1 do
        local e = g.lotus[i]
        -- only your own picks: a relayed one would arrive as "found by you"
        if e.m == mapID and not e.by and e.t > now - 2 * 86400 then
            Queue(LotusMsg(e), where)
            n = n + 1
            if n >= 4 then break end
        end
    end
end

-- your own Lotus spots from before the log existed (one pick each, at its time)
local function LotusSeed()
    local g = Store()
    if not g or g.lotusSeeded then return end
    g.lotusSeeded = true
    local offset = ServerNow() - time()
    for mapID, list in pairs(g.maps) do
        for _, p in ipairs(list) do
            if p.n == "Black Lotus" and not p.by and p.t then LotusAdd(mapID, p.x, p.y, p.t + offset, nil) end
        end
    end
end

local function Ago(sec)
    sec = max(0, sec)
    if sec < 3600 then return format("%dm", floor(sec / 60)) end
    if sec < 86400 then return format("%dh %02dm", floor(sec / 3600), floor(sec % 3600 / 60)) end
    return format("%dd %dh", floor(sec / 86400), floor(sec % 86400 / 3600))
end

function Gather.LotusReport()
    LotusSeed()
    local g = Store()
    if not g then return end
    local now = ServerNow()
    local zones, order = {}, {}
    for _, e in ipairs(g.lotus) do
        if e.t >= now - LOTUS_KEEP then   -- older than two weeks: left out
            local z = zones[e.m]
            if not z then z = { m = e.m, picks = {} }; zones[e.m] = z; order[#order + 1] = z end
            z.picks[#z.picks + 1] = e
        end
    end
    if #order == 0 then
        ns.Print("No Black Lotus picks logged yet. Every Lotus you or another FLAG user picks is logged with its time.")
        return
    end
    tsort(order, function(a, b) return a.picks[#a.picks].t > b.picks[#b.picks].t end)
    ns.Print(format("Black Lotus picks in the last 14 days (%d, yours and other FLAG users'):", #g.lotus))
    for _, z in ipairs(order) do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(z.m)
        local zname = info and info.name or ("map " .. z.m)
        local last = z.picks[#z.picks]
        -- gaps between picks in this zone; long gaps are times nobody was watching
        local gaps = {}
        for i = 2, #z.picks do
            local d = z.picks[i].t - z.picks[i - 1].t
            if d >= 120 and d <= 6 * 3600 then gaps[#gaps + 1] = d end
        end
        tsort(gaps)
        local line = format("  |cffffd100%s|r: %d pick%s, last %s ago at %.1f, %.1f%s", zname, #z.picks, #z.picks == 1 and "" or "s",
            Ago(now - last.t), last.x * 100, last.y * 100, last.by and (" by " .. last.by) or " by you")
        if #gaps >= 3 then
            local mid = gaps[floor((#gaps + 1) / 2)]
            local due = last.t + mid - now
            line = line .. format("; usual wait %s (shortest %s) - %s", Ago(mid), Ago(gaps[1]),
                due > 0 and ("next likely in about " .. Ago(due)) or "|cff40ff40may be up now|r")
        else
            line = line .. "; too few picks to estimate the next one"
        end
        ns.Print(line)
        -- the spots seen most in this zone
        local spots = {}
        for _, e in ipairs(z.picks) do
            local hit
            for _, s in ipairs(spots) do if abs(s.x - e.x) < 0.015 and abs(s.y - e.y) < 0.015 then hit = s; break end end
            if hit then hit.n = hit.n + 1 else spots[#spots + 1] = { x = e.x, y = e.y, n = 1 } end
        end
        tsort(spots, function(a, b) return a.n > b.n end)
        local parts = {}
        for i = 1, min(4, #spots) do parts[#parts + 1] = format("%.1f, %.1f (%dx)", spots[i].x * 100, spots[i].y * 100, spots[i].n) end
        ns.Print("     spots: " .. table.concat(parts, "  "))
    end
    ns.Print("|cff999999Estimates come only from picks FLAG users saw; a zone nobody watched can have had a Lotus up unseen.|r")
end

local function OnAddonMessage(prefix, text, channel, sender)
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    if ns.IsSecret(text) or ns.IsSecret(sender) then return end
    local me = UnitName("player")
    if sender and me and (sender == me or sender:match("^([^-]+)") == me) then return end
    stats.got = stats.got + 1
    if sender then stats.heard[sender:match("^([^-]+)") or sender] = GetTime() end
    if not On("gatherShare") then return end
    local qz = text:match("^Q2:(%d+)$")
    if qz then
        qz = tonumber(qz)
        local where = channel == "CHANNEL" and "CHANNEL" or "CLOSE"
        C_Timer.After(2 + math.random() * 15, function() AnswerZone(qz, where); AnswerLotus(qz, where) end)
        return
    end
    local lm, lx, ly, lt = text:match("^L1:(%d+):(%d+):(%d+):(%d+)$")
    if lm then
        lm, lx, ly, lt = tonumber(lm), tonumber(lx), tonumber(ly), tonumber(lt)
        -- only maps where Black Lotus grows
        local z = SPAWNS[lm]
        if lx <= 1000 and ly <= 1000 and z and z["Black Lotus"] then
            LotusAdd(lm, lx / 1000, ly / 1000, lt, sender and sender:match("^([^-]+)") or "?")
        end
        return
    end
    local zm, packed = text:match("^N2:(%d+):(.+)$")
    if zm then
        local mapID, n, added = tonumber(zm), 0, false
        for x, y, name in packed:gmatch("(%d+):(%d+):([^;]+)") do
            n = n + 1
            if n > 20 then break end
            if AddShared(mapID, tonumber(x), tonumber(y), name, sender) then added = true; stats.added = stats.added + 1 end
        end
        if added then BumpSoon() end
        return
    end
    if text == "Q1" then
        if channel == "CHANNEL" then
            if answerDue then return end
            answerDue = true
            C_Timer.After(5 + math.random() * 40, function()
                if answerDue then answerDue = false; Answer("CHANNEL") end
            end)
        else
            C_Timer.After(2 + math.random() * 10, function() Answer("CLOSE") end)
        end
        return
    end
    local m, x, y, name = text:match("^N1:(%d+):(%d+):(%d+):(.+)$")
    if m then
        if channel == "CHANNEL" then answerDue = false end
        if AddShared(tonumber(m), tonumber(x), tonumber(y), name, sender) then stats.added = stats.added + 1; BumpSoon() end
    end
end

-- ---------------------------------------------------------------------
--  /flag gather
-- ---------------------------------------------------------------------
function Gather.Report(arg)
    local g = Store()
    if not g then return end
    arg = (arg or ""):lower()
    if arg == "show" then
        wipe(g.hidden)
        Gather.Refresh()
        ns.Print("All herbs and ore are back on the maps.")
        return
    end
    if arg == "icons" or arg == "icons on" or arg == "icons off" then
        local on = arg ~= "icons off"
        if arg == "icons" then on = not DB().gatherNodeIcons end
        ns.SetOption("gatherNodeIcons", on)
        Gather.ApplyNodeIcons()
        return
    end
    if arg == "debug" then
        local m = WorldMapFrame and WorldMapFrame:GetMapID()
        local here = PlayerMapPos()
        local d = Gather.lastDraw or {}
        ns.Print(format("map shown %s, you are on %s; points there %d (known spawns %d); last draw: map %s, %s, %s pins, canvas %s",
            tostring(m), tostring(here), m and #PointsFor(m) or -1, m and #Decode(m) or -1,
            tostring(d.map), d.ok == false and ("error " .. tostring(d.res)) or tostring(d.res or "ok"), tostring(d.pins), tostring(d.w)))
        return
    end
    if arg == "lotus" then Gather.LotusReport(); return end
    if arg == "share" or arg == "sharing" then
        local id = ChannelId()
        local names, now = {}, GetTime()
        for who, at in pairs(stats.heard) do names[#names + 1] = format("%s (%dm ago)", who, floor((now - at) / 60)) end
        tsort(names)
        local total = 0
        for _, list in pairs(g.maps) do for _, p in ipairs(list) do if p.by then total = total + 1 end end end
        ns.Print(format("Sharing %s. FLAG realm channel: %s. Since login: %d messages sent, %d heard, %d new spots from others (%d saved in all).",
            On("gatherShare") and "|cff40ff40on|r" or "|cffff4040off|r",
            id and ("|cff40ff40joined|r (#" .. id .. ")") or "|cffff4040not joined|r - turn on boat & zeppelin timer sharing",
            stats.sent, stats.got, stats.added, total))
        ns.Print(#names > 0 and ("FLAG users heard: " .. table.concat(names, ", "))
            or "No other FLAG user heard yet this session - spots only arrive while another FLAG user with sharing on is online.")
        return
    end
    if arg == "all" or arg == "found" or arg == "mine" then
        ns.SetOption("gatherSource", arg)
        Gather.Refresh(); Gather.UpdateMapButton()
        ns.Print(arg == "all" and "Maps show all known spots." or arg == "found" and "Maps show spots gathered by you and other FLAG users." or "Maps show only spots where you gathered.")
        return
    end
    if arg == "herbs" or arg == "herb" or arg == "ore" or arg == "both" then
        local v = (arg == "herbs" or arg == "herb") and "herb" or arg
        ns.SetOption("gatherShow", v)
        Gather.Refresh()
        ns.Print(v == "herb" and "Map shows herbs only." or v == "ore" and "Map shows ore only." or "Map shows herbs and ore.")
        return
    end
    if arg == "on" or arg == "off" then
        ns.SetOption("gatherMap", arg == "on")
        Gather.Refresh()
        ns.Print(arg == "on" and "Herb & ore map on." or "Herb & ore map off.")
        return
    end
    local names = {}
    local total = 0
    for name, c in pairs(g.counts) do names[#names + 1] = name; total = total + c end
    local spots, shared = 0, 0
    for _, list in pairs(g.maps) do
        for _, p in ipairs(list) do if p.by then shared = shared + 1 else spots = spots + 1 end end
    end
    if total == 0 then
        ns.Print("Nothing gathered yet since FLAG started counting - every herb and vein you pick from now on is pinned on your maps and counted here.")
    else
        tsort(names, function(a, b) return g.counts[a] > g.counts[b] end)
        ns.Print(format("You gathered |cffffffff%d|r times since %s (%d spots on your maps, %d shared by other FLAG users):",
            total, date("%d %b %Y", g.since), spots, shared))
        for i = 1, min(15, #names) do
            local name = names[i]
            local best, bestN = nil, 0
            for zone, n in pairs(g.zones[name] or {}) do if n > bestN then best, bestN = zone, n end end
            local _, _, item = NodeInfo(name)
            local icon = NodeIcon(name)
            local value = ""
            if item and ns.ItemValue and ns.Money then
                local v = ns.ItemValue(item)
                if v then value = "  |cff999999" .. ns.Money(v) .. " each|r" end
            end
            print(format("   |T%s:14:14:0:0:64:64:5:59:5:59|t %s  |cffffffff%d|r%s%s", icon, name, g.counts[name],
                best and ("  |cff999999mostly " .. best .. "|r") or "", value))
        end
        if #names > 15 then print(format("   ... and %d more.", #names - 15)) end
    end
    local hidden = 0
    for _ in pairs(g.hidden) do hidden = hidden + 1 end
    if hidden > 0 then print(format("   %d hidden from the maps - |cffffc840/flag gather show|r brings them back.", hidden)) end
    print("   Settings > Herbs & ore map to change what shows.")
end

-- ---------------------------------------------------------------------
--  Start
-- ---------------------------------------------------------------------
-- ---------------------------------------------------------------------
--  Filter button on the world map: what to show, and which spots
-- ---------------------------------------------------------------------
local FILTERS = {
    { head = "Show" },
    { key = "gatherShow", value = "herb", label = "Herbs" },
    { key = "gatherShow", value = "ore", label = "Ore" },
    { key = "gatherShow", value = "both", label = "Herbs and ore" },
    { head = "Spots" },
    { key = "gatherSource", value = "all", label = "All known spots" },
    { key = "gatherSource", value = "found", label = "Gathered (you and FLAG users)" },
    { key = "gatherSource", value = "mine", label = "Only where I gathered" },
    { head = "World map" },
    { key = "gatherMapAll", value = false, label = "Only what still gives skill" },
    { key = "gatherMapAll", value = true, label = "Everything I can gather" },
    { head = "Route" },
    { key = "gatherRoute", value = "off", label = "No route" },
    { key = "gatherRoute", value = "lotus", label = "Black Lotus loop" },
    { key = "gatherRoute", value = "all", label = "Loop through every pin shown" },
}
local function FilterValue(key)
    if key == "gatherShow" then return DB().gatherShow or "both" end
    if key == "gatherSource" then return Source() end
    if key == "gatherMapAll" then return DB().gatherMapAll == true end
    if key == "gatherRoute" then return DB().gatherRoute or "off" end
end
local function SourceLabel()
    local src = Source()
    return src == "mine" and "mine" or src == "found" and "gathered" or "all"
end

local mapBtn, mapMenu
local function BuildMapButton()
    if mapBtn or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
    local host = WorldMapFrame.ScrollContainer
    mapBtn = CreateFrame("Button", "FLAGGatherMapButton", WorldMapFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mapBtn:SetSize(118, 24)
    mapBtn:SetPoint("TOPRIGHT", host, "TOPRIGHT", -8, -8)
    mapBtn:SetFrameStrata("HIGH")
    mapBtn:SetFrameLevel((host:GetFrameLevel() or 1) + 50)
    if mapBtn.SetBackdrop then
        mapBtn:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        mapBtn:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
        mapBtn:SetBackdropBorderColor(1, 0.78, 0.25, 0.9)
    end
    mapBtn.icon = mapBtn:CreateTexture(nil, "ARTWORK")
    mapBtn.icon:SetSize(16, 16); mapBtn.icon:SetPoint("LEFT", 5, 0)
    mapBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Flower_02")
    mapBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    mapBtn.text = mapBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mapBtn.text:SetPoint("LEFT", mapBtn.icon, "RIGHT", 5, 0)
    mapBtn.text:SetPoint("RIGHT", -5, 0); mapBtn.text:SetJustifyH("LEFT")

    -- the quick on/off switch left of the button: pins on the world map
    mapBtn.toggle = CreateFrame("Button", nil, mapBtn, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mapBtn.toggle:SetSize(24, 24)
    mapBtn.toggle:SetPoint("RIGHT", mapBtn, "LEFT", -3, 0)
    if mapBtn.toggle.SetBackdrop then
        mapBtn.toggle:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        mapBtn.toggle:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
        mapBtn.toggle:SetBackdropBorderColor(1, 0.78, 0.25, 0.9)
    end
    mapBtn.toggle.ring = mapBtn.toggle:CreateTexture(nil, "ARTWORK")
    mapBtn.toggle.ring:SetSize(16, 16); mapBtn.toggle.ring:SetPoint("CENTER")
    mapBtn.toggle.ring:SetTexture(RING .. "ring")
    mapBtn.toggle.dot = mapBtn.toggle:CreateTexture(nil, "OVERLAY")
    mapBtn.toggle.dot:SetSize(8, 8); mapBtn.toggle.dot:SetPoint("CENTER")
    mapBtn.toggle.dot:SetTexture(RING .. "disc")
    mapBtn.toggle:SetScript("OnClick", function()
        ns.SetOption("gatherWorldMap", not On("gatherWorldMap"))
        Gather.Refresh()
        Gather.UpdateMapButton()
    end)
    mapBtn.toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine(On("gatherWorldMap") and "Hide herb & ore pins" or "Show herb & ore pins")
        GameTooltip:AddLine("On this map only - the minimap keeps its rings.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mapBtn.toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)

    mapMenu = CreateFrame("Frame", nil, mapBtn, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mapMenu:SetPoint("TOPRIGHT", mapBtn, "BOTTOMRIGHT", 0, -2)
    mapMenu:SetFrameStrata("DIALOG")
    if mapMenu.SetBackdrop then
        mapMenu:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        mapMenu:SetBackdropColor(0.04, 0.04, 0.04, 0.95)
        mapMenu:SetBackdropBorderColor(1, 0.78, 0.25, 0.9)
    end
    mapMenu:Hide()
    local y, rows = -8, {}
    for _, f in ipairs(FILTERS) do
        if f.head then
            local h = mapMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            h:SetPoint("TOPLEFT", 10, y); h:SetText(f.head)
            y = y - 16
        else
            local r = CreateFrame("Button", nil, mapMenu)
            r:SetSize(210, 18); r:SetPoint("TOPLEFT", 8, y)
            r.dot = r:CreateTexture(nil, "ARTWORK")
            r.dot:SetSize(10, 10); r.dot:SetPoint("LEFT", 4, 0)
            r.dot:SetTexture(RING .. "disc")
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.text:SetPoint("LEFT", r.dot, "RIGHT", 6, 0); r.text:SetText(f.label)
            r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.08); r.hl:Hide()
            r:SetScript("OnEnter", function(self) self.hl:Show() end)
            r:SetScript("OnLeave", function(self) self.hl:Hide() end)
            r:SetScript("OnClick", function()
                ns.SetOption(f.key, f.value)
                Gather.Refresh()
                Gather.UpdateMapButton()
            end)
            r.f = f
            rows[#rows + 1] = r
            y = y - 18
        end
    end
    mapMenu:SetSize(226, -y + 6)
    mapMenu.rows = rows
    mapBtn:SetScript("OnClick", function() mapMenu:SetShown(not mapMenu:IsShown()); Gather.UpdateMapButton() end)
    mapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("FLAG herb & ore map")
        GameTooltip:AddLine("Click: choose herbs or ore, and which spots to show.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    WorldMapFrame:HookScript("OnHide", function() if mapMenu then mapMenu:Hide() end end)
end

function Gather.UpdateMapButton()
    if not mapBtn then return end
    -- the button stays while the pins are off, so one click brings them back
    mapBtn:SetShown(On("gatherMap"))
    if not On("gatherMap") then return end
    local on = On("gatherWorldMap")
    mapBtn.toggle.dot:SetShown(on)
    mapBtn.toggle.ring:SetVertexColor(on and 0.3 or 0.55, on and 0.85 or 0.55, on and 0.35 or 0.55, 1)
    mapBtn.toggle.dot:SetVertexColor(0.3, 0.85, 0.35, 1)
    local show = DB().gatherShow or "both"
    if on then
        mapBtn.text:SetText(format("%s: %s", show == "herb" and "Herbs" or show == "ore" and "Ore" or "Herbs+ore", SourceLabel()))
        mapBtn.text:SetTextColor(1, 0.82, 0)
    else
        mapBtn.text:SetText("Pins off")
        mapBtn.text:SetTextColor(0.6, 0.6, 0.6)
    end
    if mapMenu and mapMenu:IsShown() then
        for _, r in ipairs(mapMenu.rows) do
            local sel = FilterValue(r.f.key) == r.f.value
            r.dot:SetVertexColor(sel and 1 or 0.35, sel and 0.82 or 0.35, sel and 0.2 or 0.35, 1)
            r.text:SetTextColor(sel and 1 or 0.8, sel and 1 or 0.8, sel and 1 or 0.8)
        end
    end
end

-- zones the data names instead of numbering (new WoW: Forever zones): find
-- their map ID by name once
local function ResolveNamedZones()
    local want, any = {}, false
    for key, z in pairs(SPAWNS) do
        if type(key) == "string" then want[key] = z; any = true end
    end
    if not (any and C_Map and C_Map.GetMapInfo) then return end
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    for id = 1400, 3000 do
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if ok and info and info.mapType == zoneType and want[info.name] and not SPAWNS[id] then
            SPAWNS[id] = want[info.name]
            want[info.name] = nil
        end
    end
end

-- ---------------------------------------------------------------------
--  Icons over nearby herbs & ore: the game's own "soft target" system
--  draws an icon above the gatherable object in front of you, and the
--  Interact key then gathers it. FLAG only switches those game settings
--  on, and puts back what you had when you turn it off.
-- ---------------------------------------------------------------------
local SOFT = {
    { "SoftTargetInteract", "3" },          -- always look for something to interact with
    { "SoftTargetInteractArc", "2" },       -- all around you, not only straight ahead
    { "SoftTargetInteractRange", "30" },    -- as far as the game allows
    { "SoftTargetIconInteract", "1" },
    { "SoftTargetIconGameObject", "1" },    -- the icon over herbs, veins, chests
    { "SoftTargetLowPriorityIcons", "1" },
}
local function GetCV(k)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(k) end
    return GetCVar and GetCVar(k)
end
local function SetCV(k, v)
    if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, k, v) end
    return pcall(SetCVar, k, v)
end

function Gather.ApplyNodeIcons(quiet)
    local db = ns.db
    if not db then return end
    if InCombatLockdown and InCombatLockdown() then
        if not Gather.iconWaiter then
            local w = CreateFrame("Frame")
            w:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); Gather.ApplyNodeIcons(self.quiet) end)
            Gather.iconWaiter = w
        end
        Gather.iconWaiter.quiet = quiet
        Gather.iconWaiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if db.gatherNodeIcons then
        if not db.gatherSoftSaved then
            local saved, any = {}, false
            for _, cv in ipairs(SOFT) do
                local v = GetCV(cv[1])
                if v ~= nil then saved[cv[1]] = v; any = true end
            end
            if not any then
                if not quiet then ns.Print("This game client has no icons over nearby objects - nothing changed.") end
                return
            end
            db.gatherSoftSaved = saved
        end
        -- In towns, inns, dungeons and battlegrounds the "always interact"
        -- setting also grabs nearby friendly NPCs, and with no target your
        -- heals and buffs land on that vendor instead of you. There are no
        -- herbs there anyway, so your own settings are back while you're in one.
        -- Out in the world it is only on while a herb or vein you can gather
        -- is close by (Gather.iconsNear, checked every second below).
        local paused = (IsResting and IsResting()) or InInstance() or not Gather.iconsNear
        for _, cv in ipairs(SOFT) do
            local old = db.gatherSoftSaved[cv[1]]
            if old ~= nil then SetCV(cv[1], paused and old or cv[2]) end
        end
        Gather.iconsActive = not paused
        if not quiet then
            ns.Print("Icons over nearby herbs & ore on (only switched on while a herb or vein you can gather is within 45 yards, so heals never go to an NPC elsewhere): walk close and an icon shows above the herb or vein. Tip: bind |cffffc840Interact with Target|r (Key Bindings > Targeting) to gather it with one key.")
        end
    elseif db.gatherSoftSaved then
        for k, v in pairs(db.gatherSoftSaved) do SetCV(k, v) end
        Gather.iconsActive = false
        db.gatherSoftSaved = nil
        if not quiet then ns.Print("Icons over nearby herbs & ore off - your earlier game settings are back.") end
    end
end

-- Is a herb or vein you can gather close by? On within 45 yards, off past
-- 60 (so it doesn't flicker at the edge).
local ICON_ON, ICON_OFF = 45, 60
local iconWorld = {}       -- mapID -> { {wx, wy, name}, ... } of known spawns and finds
local function IconPoints(mapID)
    local list = iconWorld[mapID]
    if list and list.v == version then return list end
    list = { v = version }
    local g = Store()
    local function add(name, x, y)
        local wx, wy = WorldXY(mapID, x, y)
        if wx then list[#list + 1] = { wx, wy, name } end
    end
    for _, s in ipairs(Decode(mapID)) do add(s[1], s[2], s[3]) end
    for _, p in ipairs(g and g.maps[mapID] or {}) do add(p.n, p.x, p.y) end
    iconWorld[mapID] = list
    return list
end
local function CanGather(name)
    local kind, need = NodeInfo(name)
    local have = kind and MySkill(kind) or 0   -- zero-ok: no known kind = not gatherable
    return have > 0 and (need == nil or have >= need)
end
function Gather.CheckIconsNear()
    local db = ns.db
    if not (db and db.gatherNodeIcons) then Gather.iconsNear = false; return end
    local nearNow = false
    if not InInstance() and not (IsResting and IsResting()) then
        local mapID, px, py = PlayerMapPos()
        local pwx, pwy
        if mapID then pwx, pwy = WorldXY(mapID, px, py) end
        if pwx then
            local lim = Gather.iconsNear and ICON_OFF or ICON_ON
            lim = lim * lim
            for _, w in ipairs(IconPoints(mapID)) do
                local dx, dy = w[1] - pwx, w[2] - pwy
                if dx * dx + dy * dy < lim and CanGather(w[3]) then nearNow = true; break end
            end
        end
    end
    Gather.iconsNear = nearNow
    if nearNow ~= (Gather.iconsActive or false) then Gather.ApplyNodeIcons(true) end
end

ns.On("READY", function()
    Store()
    do
        local t, iconTick = 0, CreateFrame("Frame")
        iconTick:SetScript("OnUpdate", function(_, e)
            t = t + e
            if t < 1 then return end
            t = 0
            if ns.db and ns.db.gatherNodeIcons then
                local ok, err = pcall(Gather.CheckIconsNear)
                if not ok and ns.ReportError then ns.ReportError("Gather", err) end
            end
        end)
    end
    pcall(ResolveNamedZones)
    if ns.db and ns.db.gatherNodeIcons then pcall(Gather.ApplyNodeIcons, true) end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        sendOK = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) and true or false
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("UNIT_SPELLCAST_SENT")
    f:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    f:RegisterEvent("UNIT_SPELLCAST_FAILED")
    f:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
    f:RegisterEvent("LOOT_OPENED")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:RegisterEvent("SKILL_LINES_CHANGED")
    f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    f:RegisterEvent("PLAYER_UPDATE_RESTING")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("MINIMAP_UPDATE_ZOOM")
    f:RegisterEvent("ZONE_CHANGED")
    f:RegisterEvent("ZONE_CHANGED_INDOORS")
    f:SetScript("OnEvent", function(_, event, ...)
        local ok, err = pcall(function(...)
            if event == "UNIT_SPELLCAST_SENT" then OnSent(...)
            elseif event == "UNIT_SPELLCAST_SUCCEEDED" then OnSucceeded(...)
            elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
                local unit = ...
                if unit == "player" then pending = nil end
            elseif event == "LOOT_OPENED" then OnLoot()
            elseif event == "CHAT_MSG_ADDON" then OnAddonMessage(...)
            elseif event == "SKILL_LINES_CHANGED" then
                -- fires on every weapon skill-up too: redraw only if Herbalism/Mining changed
                local h, o = MySkill("h"), MySkill("o")
                skillCacheAt = 0
                if MySkill("h") ~= h or MySkill("o") ~= o then Bump() end
            elseif event == "ZONE_CHANGED_NEW_AREA" then C_Timer.After(8, function() pcall(AskZone) end)
            end
            if event == "MINIMAP_UPDATE_ZOOM" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS"
                or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
                if not (event == "MINIMAP_UPDATE_ZOOM" and GetTime() - (Gather.zoomNudgeAt or -1) < 0.25) then
                    UpdateMiniIndoors()
                end
            end
            if (event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_UPDATE_RESTING" or event == "PLAYER_ENTERING_WORLD")
                and ns.db and ns.db.gatherNodeIcons then
                Gather.ApplyNodeIcons(true)
            end
        end, ...)
        if not ok and ns.ReportError then ns.ReportError("Gather", err) end
    end)
    WatchWorldMap()
    WatchMinimap()
    pcall(BuildMapButton)
    pcall(Gather.UpdateMapButton)
    -- ask once the realm channel is joined (Transport joins it ~10 s in; retry if slow)
    local tries = 0
    local function Hello()
        if not On("gatherShare") then return end
        tries = tries + 1
        if not ChannelId() and tries < 4 then C_Timer.After(15, Hello); return end
        SendNow("Q1")
        C_Timer.After(5, function() pcall(AskZone) end)
    end
    C_Timer.After(20, Hello)
    ns.On("SETTINGS_CHANGED", function() skillCacheAt = 0; Gather.Refresh(); pcall(Gather.UpdateMapButton) end)
end)
