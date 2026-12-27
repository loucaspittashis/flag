-- =====================================================================
--  FLAG - Transport.lua
--  Zeppelin and boat timers: "Zeppelin to Undercity - leaves in 1:42".
--
--  The game tells addons nothing about transports (no position, no
--  schedule), so FLAG learns each route's timetable from rides:
--    * riding = your position moves while you aren't moving yourself;
--      a ride that starts after you stood still is a DEPARTURE,
--    * the zone a ride starts in and the zone it ends in say which route it
--      was (elevators and the tram stay in one zone: ignored),
--    * every route leaves on a fixed cycle. Two departures (or one plus a
--      known cycle) are enough to count down to every later one,
--    * FLAG users share departures silently: guild, group and a hidden
--      realm-wide addon channel, so one ride by anyone times it for all,
--    * no ride yet? "Arrived" / "Left" on a row: you saw it, FLAG counts on,
--    * every ship waits 60 s at each dock (the ship paths in the game's own
--      data, TaxiPathNode Delay, WoW: Forever 1.60.1), so it arrives 60 s
--      before it leaves.
--  Near a dock a small window shows the next arrivals; /flag boats opens it.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS = C.fontSize
local format, floor, max, min, abs = string.format, math.floor, math.max, math.min, math.abs
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"

local Transport = {}
ns.Transport = Transport

-- Routes of WoW: Forever, with each direction's own dock (zone uiMapID +
-- zone map %), from Wowhead's "Flight Points, Zeppelins, and Ships - WoW:
-- Forever" guide (guide=35352, checked 6 Dec 2026). a -> b and b -> a, or
-- oneWay (the Menethil loop: Menethil > Southshore > Auberdine > Menethil,
-- one ship, so its three legs share one cycle: group).
-- period = seconds between two departures from the same dock (a full round
-- trip). All are starting guesses (wiki = true): Warcraft Wiki's ship pages
-- (checked 7 Dec 2026), Orgrimmar - Grom'gol from the Classic server data
-- (VMaNGOS). Sources disagree for WoW: Forever, so a guess is used after one
-- ride (shown with "?") and replaced by the measured cycle as soon as your
-- rides disagree with it. Routes new in Forever (Zephras Isle airships,
-- Auberdine - Stormwind, the Menethil loop, Powderfuse Port): estimates
-- published on the Azeroth Tripview addon's CurseForge page (Dec 2026).
-- clock = the ship runs a fixed loop on the server's clock (GetServerTime),
-- through restarts: checked on FLAG rides over 8 days (Dec 2026), every
-- departure within a second of the loop. Loop lengths from NauticusClassic's
-- measured round trips (github.com/psynct/NauticusClassic, MIT, (c) 2020
-- psynct), scaled 0.9999956 to match WoW: Forever's clock; seed = one
-- departure from each end (server time), so the timer works with no ride.
-- Other routes: AUB_RUT, MEN_THER and FEATHER start from NauticusClassic's
-- loop lengths too (not yet checked on Forever).
local function Dock(map, x, y, name) return { map = map, x = x, y = y, name = name } end
local ROUTES = {
    -- zeppelins (Horde)
    { id = "ORG_UC",   kind = "Zeppelin", clock = 356.2867, seed = { a = 1797950067.5, b = 1797950259.3 }, a = Dock(1411, 51.0, 13.9, "Orgrimmar"), b = Dock(1420, 60.6, 58.9, "Undercity") },
    { id = "ORG_GG",   kind = "Zeppelin", clock = 303.4658, seed = { a = 1797950102.9, b = 1797950241.2 }, a = Dock(1411, 50.5, 12.7, "Orgrimmar"), b = Dock(1434, 31.2, 30.4, "Grom'gol") },
    { id = "UC_GG",    kind = "Zeppelin", clock = 335.2969, seed = { a = 1797950166.0, b = 1797950321.9 }, a = Dock(1420, 61.9, 58.9, "Undercity"), b = Dock(1434, 31.5, 29.1, "Grom'gol") },
    -- airships to Zephras Isle (new in Forever)
    { id = "TB_VAL",   kind = "Airship",  period = 347, wiki = true, a = Dock(1412, 34.3, 26.1, "Thunder Bluff"), b = Dock(2521, 57.7, 81.0, "Valanaar") },
    { id = "DAL_VAL",  kind = "Airship",  period = 359, wiki = true, a = Dock(1416, 12.8, 51.2, "Dalaran"), b = Dock(2521, 65.8, 83.8, "Valanaar") },
    -- boats
    { id = "AUB_RUT",  kind = "Boat",     period = 316.25, wiki = true, a = Dock(1439, 33.3, 39.8, "Auberdine"), b = Dock(1438, 54.8, 97.2, "Rut'theran Village") },
    { id = "AUB_SW",   kind = "Boat",     period = 247, wiki = true, a = Dock(1439, 30.5, 40.9, "Auberdine"), b = Dock(1453, 21.8, 56.9, "Stormwind") },
    { id = "MEN_THER", kind = "Boat",     period = 329.31, wiki = true, a = Dock(1437, 4.7, 63.8, "Menethil Harbor"), b = Dock(1445, 71.7, 56.7, "Theramore") },
    { id = "MEN_SS",   kind = "Boat", oneWay = true, group = "MEN_LOOP", period = 486, wiki = true, a = Dock(1437, 4.5, 56.7, "Menethil Harbor"), b = Dock(1424, 50.7, 70.4, "Southshore") },
    { id = "SS_AUB",   kind = "Boat", oneWay = true, group = "MEN_LOOP", period = 486, wiki = true, a = Dock(1424, 50.7, 70.4, "Southshore"), b = Dock(1439, 32.3, 44.1, "Auberdine") },
    { id = "AUB_MEN",  kind = "Boat", oneWay = true, group = "MEN_LOOP", period = 486, wiki = true, a = Dock(1439, 32.3, 44.1, "Auberdine"), b = Dock(1437, 4.5, 56.7, "Menethil Harbor") },
    { id = "BB_RAT",   kind = "Boat",     clock = 350.8221, seed = { a = 1797950244.2, b = 1797950077.4 }, a = Dock(1434, 25.7, 73.1, "Booty Bay"), b = Dock(1413, 63.8, 38.8, "Ratchet") },
    { id = "STEAM_PF", kind = "Boat",     period = 271, wiki = true, a = Dock(1446, 68.6, 23.0, "Steamwheedle Port"), b = Dock(2548, 80.6, 54.6, "Powderfuse Port") },
    { id = "FEATHER",  kind = "Ferry",    period = 317.04, wiki = true, a = Dock(1444, 31.0, 39.5, "Feathermoon Stronghold"), b = Dock(1444, 43.5, 42.6, "the Forgotten Coast") },
}
local BY_ID = {}
for _, r in ipairs(ROUTES) do BY_ID[r.id] = r end
Transport.ROUTES = ROUTES
-- the directions a route runs: { "a" } for one-way legs, else both
local function Sides(r) return r.oneWay and { "a" } or { "a", "b" } end

local MIN_PERIOD, MAX_PERIOD, FIT = 120, 1200, 15   -- seconds; FIT = how far a departure may be off the cycle
local KEEP = 30                                    -- departures kept per route and dock
local DWELL = 60                                   -- seconds every ship stands at a dock (game data, see top)
local NEAR_DOCK = 0.03                             -- zone-map distance (0-1) that counts as "at the dock" (ride detection)
local POPUP_YARDS = 40                             -- the timer window pops up only this close to the boarding spot
local POPUP_MAP = 0.012                            -- the same in zone-map distance, when the zone's size isn't known

local function DB()
    ns.db.transport = ns.db.transport or {}
    return ns.db.transport
end
local function Now() return (GetServerTime and GetServerTime()) or time() end

-- the zone a map belongs to (a city or sub-area climbs to its zone)
local function ZoneOf(mapID)
    local n = 0
    while mapID and n < 6 do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        if not info then return mapID end
        if info.mapType == 3 or (Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Zone) then return mapID end
        if not info.parentMapID or info.parentMapID == 0 then return mapID end
        mapID, n = info.parentMapID, n + 1
    end
    return mapID
end
Transport.ZoneOf = ZoneOf

-- The route of a ride from its start and end (zone + zone map position
-- 0-1, position may be nil), and which end you left from ("a" / "b").
-- Zones decide; when several routes fit (same-zone ferry, two towers side by
-- side) the docks nearest to where the ride started and ended win. A route
-- inside one zone needs both docks close by (elevators are not ferries).
local function DockDist(d, pos)
    if not pos then return 0 end                         -- zero-ok: no position = no tie-break
    return math.sqrt((pos.x - d.x / 100) ^ 2 + (pos.y - d.y / 100) ^ 2)
end
local function RouteFor(fromZone, toZone, fromPos, toPos)
    if not fromZone or not toZone then return nil end
    local best, bestSide, bestD
    for _, r in ipairs(ROUTES) do
        for _, side in ipairs(Sides(r)) do
            local from, to = r[side], r[side == "a" and "b" or "a"]
            if from.map == fromZone and to.map == toZone then
                local d = DockDist(from, fromPos) + DockDist(to, toPos)
                local sameZone = fromZone == toZone
                if (not sameZone or (fromPos and toPos and DockDist(from, fromPos) <= 0.06 and DockDist(to, toPos) <= 0.06))
                    and (not bestD or d < bestD) then
                    best, bestSide, bestD = r, side, d
                end
            end
        end
    end
    return best, bestSide
end
Transport.RouteFor = RouteFor

-- ---------------------------------------------------------------------
--  Timetable: departures per route and dock, the cycle, the next one
-- ---------------------------------------------------------------------
local function Departures(routeId, side)
    local d = DB()
    d.dep = d.dep or {}
    local key = routeId .. ":" .. side
    d.dep[key] = d.dep[key] or {}
    return d.dep[key]
end

local periodCache = {}   -- routeId -> { period, sure }; cleared when a departure is added

-- add one departure (from your ride or another FLAG user's); false if already
-- known. A shared one must land on the route's confirmed cycle, so a broken
-- or prank client can't scramble everyone's timetable.
function Transport.AddDeparture(routeId, side, t, shared)
    local r = BY_ID[routeId]
    if not r or (side ~= "a" and side ~= "b") or (side == "b" and r.oneWay) or type(t) ~= "number" then return false end
    if t > Now() + 60 or t < Now() - 7 * 86400 then return false end   -- the future, or a week old: nonsense
    local list = Departures(routeId, side)
    local ref = list[#list] or (r.seed and r.seed[side])
    if shared and r.clock and ref then
        -- a fixed loop: a shared time must land on it (within FIT*2)
        local k = floor((t - ref) / r.clock + 0.5)
        if abs(t - ref - k * r.clock) > FIT * 2 then return false end
    elseif shared and #list > 0 then
        local p, sure = Transport.Period(routeId)
        if p and sure then
            local ref = list[#list]
            local k = floor((t - ref) / p + 0.5)
            if abs(t - ref - k * p) > max(FIT * 2, abs(k) * 2) then return false end
        end
    end
    wipe(periodCache)
    for _, old in ipairs(list) do if abs(old - t) < 20 then return false end end
    list[#list + 1] = t
    table.sort(list)
    while #list > KEEP do table.remove(list, 1) end
    return true
end

-- The cycle (seconds) of a route, from all its departures (both ends, or
-- every leg of its loop). A gap between two departures is a whole number of
-- cycles. With a known cycle it's checked and fine-tuned; without, the cycle
-- is the largest that every gap fits: the shortest gap, or a half, third...
-- of it (two departures seen 2 cycles apart). Gaps over 10 cycles say too
-- little and are left out. nil = not known yet.
local function Fits(gaps, p)
    local sumG, sumK = 0, 0
    for _, g in ipairs(gaps) do
        local k = floor(g / p + 0.5)
        if k >= 1 and k <= 10 then
            if abs(g - k * p) > min(FIT * k, p / 4) then return nil end
            sumG, sumK = sumG + g, sumK + k
        end
    end
    if sumK == 0 then return nil end
    -- the ships run on the server's clock, so a gap of hours or days is a
    -- whole number of cycles too: each one that lands on the cycle (within
    -- FIT) sharpens it, nearest first. One that doesn't is left out (a
    -- server restart can move the timetable).
    local long = {}
    for _, g in ipairs(gaps) do if floor(g / p + 0.5) > 10 then long[#long + 1] = g end end
    table.sort(long)
    local fit = sumG / sumK
    for _, g in ipairs(long) do
        local k = floor(g / fit + 0.5)
        if abs(g - k * fit) <= FIT then
            sumG, sumK = sumG + g, sumK + k
            fit = sumG / sumK
        end
    end
    return fit
end
local PeriodRaw
function Transport.Period(routeId)
    local c = periodCache[routeId]
    if c then return c[1], c[2] end
    local p, sure = PeriodRaw(routeId)
    periodCache[routeId] = { p, sure }
    return p, sure
end
PeriodRaw = function(routeId)
    local r = BY_ID[routeId]
    if not r then return nil end
    if r.clock then return r.clock, true end      -- fixed loop on the server clock
    local gaps = {}
    for _, other in ipairs(ROUTES) do
        if other == r or (r.group and other.group == r.group) then
            for _, side in ipairs(Sides(other)) do
                local list = Departures(other.id, side)
                for i = 2, #list do
                    local g = list[i] - list[i - 1]
                    if g >= MIN_PERIOD * 0.9 then gaps[#gaps + 1] = g end
                end
            end
        end
    end
    if r.period then
        local fit = Fits(gaps, r.period)
        if fit then return fit, true end              -- rides agree with it: confirmed
        if not (r.wiki and #gaps > 0) then return r.period, not r.wiki end
        -- a wiki time the rides don't match: learn the real one below
    end
    local learned = Transport.LearnPeriod(gaps)
    if learned then return learned, true end
    -- nothing learned (e.g. departures hours apart, or a server restart in
    -- between): count down on the starting cycle, marked "?", never "1 more ride"
    if r.period then return r.period, false end
    return nil
end
function Transport.LearnPeriod(gaps)
    local shortest
    for _, g in ipairs(gaps) do if not shortest or g < shortest then shortest = g end end
    if not shortest then return nil end
    for n = 1, 10 do
        local guess = shortest / n
        if guess < MIN_PERIOD then break end
        if guess <= MAX_PERIOD then
            local p = Fits(gaps, guess)
            if p then return p end
        end
    end
    return nil
end

-- next departure from one end: seconds from now (nil = not known), and how
-- sure: "ok", "guess" (one departure + a learned cycle) or "old" (counted on
-- from a departure long ago: small cycle errors add up)
-- Past TOO_OLD it keeps counting, with a "?" (the ships keep their cycle,
-- but small errors in it add up); past GIVE_UP it's left to a new ride/mark.
local STALE_CYCLES, TOO_OLD, GIVE_UP = 15, 6 * 3600, 48 * 3600

-- "Arrived" / "Left" marks: a departure you saw (or worked out from the
-- arrival), not ridden. Only the latest per dock; it counts down from it,
-- but never teaches FLAG the cycle (a click is a few seconds off).
local function Marks()
    local d = DB()
    d.mark = d.mark or {}
    return d.mark
end
function Transport.Mark(routeId, side, t)
    local r = BY_ID[routeId]
    if not r or (side ~= "a" and side ~= "b") or (side == "b" and r.oneWay) or type(t) ~= "number" then return false end
    if t > Now() + DWELL + 30 or t < Now() - GIVE_UP then return false end
    local key = routeId .. ":" .. side
    local old = Marks()[key]
    if old and abs(old - t) < 10 then return false end
    if old and old > t then return false end                 -- an older mark than the one we have
    Marks()[key] = t
    return true
end

local CLOCK_SURE = 60 * 86400   -- a clock route counted on from longer ago gets a "?" (tiny loop errors add up)
function Transport.Next(routeId, side)
    local list = Departures(routeId, side)
    local last = list[#list]
    local r = BY_ID[routeId]
    if r and r.clock then
        -- a ride's departure, else the shipped one, else your "Left"/"Arrived" mark
        local ref, sure = last, true
        if not ref and r.seed then ref = r.seed[side] end
        if not ref then ref, sure = Marks()[routeId .. ":" .. side], false end
        if not ref then return nil, "never seen" end
        local p, now = r.clock, Now()
        local nextT = ref + math.ceil((now - ref) / p) * p
        if now - ref > CLOCK_SURE then sure = false end
        return nextT - now, sure and "ok" or "guess"
    end
    local mark = Marks()[routeId .. ":" .. side]
    local marked = false
    if mark and (not last or mark > last + 30) then last, marked = mark, true end
    if not last then return nil, "never seen" end
    local p, sure = Transport.Period(routeId)
    if not p then return nil, "one ride seen" end
    local now = Now()
    if now - last > GIVE_UP then return nil, "too old" end
    if marked or now - last > TOO_OLD then sure = false end
    -- a cycle that isn't confirmed by rides, counted on for many cycles, is a
    -- guess off by minutes: better to ask for a fresh sighting than to lie
    if not sure and now - last > STALE_CYCLES * p then return nil, "too old" end
    local n = math.ceil((now - last) / p)
    local nextT = last + max(0, n) * p
    local how = (now - last > STALE_CYCLES * p) and "old" or (sure and "ok" or "guess")
    return nextT - now, how
end

-- ---------------------------------------------------------------------
--  Sharing with other FLAG users (silent addon messages): guild, group,
--  and a hidden realm-wide channel, so anyone's ride or mark counts
-- ---------------------------------------------------------------------
local PREFIX = "FLAGTR"
local CHANNEL = "FLAGTimers"     -- joined quietly; never shown in a chat window
local sendOK = false
local function ChannelId()
    if not GetChannelName then return nil end
    local ok, id = pcall(GetChannelName, CHANNEL)
    if ok and type(id) == "number" and id > 0 then return id end
    return nil
end
-- to = "CHANNEL" (realm only), "CLOSE" (guild/group only), nil = everywhere
local function Send(msg, to)
    if not (sendOK and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if to ~= "CHANNEL" then
        if IsInGuild and IsInGuild() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD") end
        if IsInRaid and IsInRaid() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "RAID")
        elseif IsInGroup and IsInGroup() then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "PARTY") end
    end
    if to ~= "CLOSE" and ns.db and ns.db.transportShare ~= false then
        local id = ChannelId()
        if id then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "CHANNEL", id) end
    end
end
local function ShareDeparture(routeId, side, t) Send(format("D1:%s:%s:%d", routeId, side, t)) end
local function ShareMark(routeId, side, t) Send(format("M1:%s:%s:%d", routeId, side, t)) end

-- Asked what we know (someone logged in): answers are packed into a few
-- messages ("D2:ROUTE:a:time;..." for rides, "M2:..." for marks), one
-- second apart, at most once a minute - the game drops bursts of addon
-- messages. On the realm channel only one FLAG user needs to answer: each
-- waits a random moment and stays quiet if someone else answered first.
local lastAnswer = {}
local function Pack(kind, parts)
    local msgs, cur = {}, ""
    for _, part in ipairs(parts) do
        if #cur + #part + 4 > 240 then msgs[#msgs + 1] = kind .. cur; cur = "" end
        cur = cur == "" and part or (cur .. ";" .. part)
    end
    if cur ~= "" then msgs[#msgs + 1] = kind .. cur end
    return msgs
end
local function Answer(to)
    local key = to or "CLOSE"
    if GetTime() - (lastAnswer[key] or -999) < 60 then return end
    lastAnswer[key] = GetTime()
    local deps, marks = {}, {}
    for _, r in ipairs(ROUTES) do
        for _, side in ipairs(Sides(r)) do
            local list = Departures(r.id, side)
            local t = list[#list]
            if t and Now() - t < GIVE_UP then deps[#deps + 1] = format("%s:%s:%d", r.id, side, t) end
            local m = Marks()[r.id .. ":" .. side]
            if m and Now() - m < GIVE_UP and (not t or m > t + 30) then marks[#marks + 1] = format("%s:%s:%d", r.id, side, m) end
        end
    end
    local msgs = Pack("D2:", deps)
    for _, m in ipairs(Pack("M2:", marks)) do msgs[#msgs + 1] = m end
    for i, m in ipairs(msgs) do C_Timer.After(i - 1, function() Send(m, to) end) end
end
local channelAnswerDue = false
local senderAdds = {}   -- sender -> { count, since }

local function OnAddonMessage(prefix, text, channel, sender)
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    if ns.IsSecret and (ns.IsSecret(text) or ns.IsSecret(sender)) then return end
    local me = UnitName("player")
    if sender and me and (sender == me or sender:match("^([^-]+)") == me) then return end
    local onChannel = channel == "CHANNEL"
    if text == "Q1" then
        if onChannel then
            if channelAnswerDue then return end
            channelAnswerDue = true
            C_Timer.After(3 + math.random() * 27, function()
                if channelAnswerDue then channelAnswerDue = false; Answer("CHANNEL") end
            end)
        else
            C_Timer.After(1 + math.random() * 8, function() Answer("CLOSE") end)
        end
        return
    end
    if onChannel and (text:find("^D2:") or text:find("^M2:")) then channelAnswerDue = false end   -- someone else answered
    -- one player can add at most 60 departures an hour
    local who = sender or "?"
    local s = senderAdds[who]
    if not s or GetTime() - s[2] > 3600 then s = { 0, GetTime() }; senderAdds[who] = s end
    if s[1] >= 60 then return end
    local changed = false
    local function Add(rid, sd, tt)
        if s[1] >= 60 then return false end
        local ok = Transport.AddDeparture(rid, sd, tt, true)
        if ok then s[1] = s[1] + 1 end
        return ok
    end
    local routeId, side, t = text:match("^D1:([%u_]+):([ab]):(%d+)$")
    if routeId then changed = Add(routeId, side, tonumber(t)) end
    local mr, ms, mt = text:match("^M1:([%u_]+):([ab]):(%d+)$")
    if mr then changed = Transport.Mark(mr, ms, tonumber(mt)) or changed end
    local kind, packed = text:match("^([DM])2:(.+)$")
    if packed then
        local n = 0
        for rid, sd, tt in packed:gmatch("([%u_]+):([ab]):(%d+)") do
            n = n + 1
            if n > 40 then break end                       -- one message never fills the timetable
            local ok
            if kind == "D" then ok = Add(rid, sd, tonumber(tt)) else ok = Transport.Mark(rid, sd, tonumber(tt)) end
            if ok then changed = true end
        end
    end
    if changed and Transport.Refresh then Transport.Refresh() end
end

-- the realm channel: joined quietly at login; its join/leave lines are
-- kept out of the chat windows
local function HideChannelNotice(_, _, _, _, _, chanString, _, _, _, _, chanName)   -- (self, event, arg1.. : arg4 "5. Name", arg9 base name)
    for _, v in ipairs({ chanString, chanName }) do
        if type(v) == "string" and not (ns.IsSecret and ns.IsSecret(v)) and v:find(CHANNEL, 1, true) then return true end
    end
    return false
end
local function JoinChannel()
    if not (JoinTemporaryChannel and ns.db and ns.db.transportTimers ~= false and ns.db.transportShare ~= false) then return end
    if ChannelId() then return end
    pcall(JoinTemporaryChannel, CHANNEL)
end
function Transport.LeaveChannel()
    if LeaveChannelByName and ChannelId() then pcall(LeaveChannelByName, CHANNEL) end
end

-- ---------------------------------------------------------------------
--  Spotting your rides
-- ---------------------------------------------------------------------
local TICK = 0.5
local RIDE_SPEED = 4        -- yards per second while you stand still = on a transport
local still, lastPos, lastZone, lastZonePos = 0, nil, nil, nil
local ride                  -- { startT, fromZone } while riding
local riding, idleRide = 0, 0

-- WoW: Forever can hand addons "secret" values (e.g. in combat) that can't be
-- compared or used in sums: any of those = not known this moment (nil)
local function Known(v) return v ~= nil and not ns.IsSecret(v) end
-- Where you are in yards (x, y, and which continent / instance).
-- UnitPosition first; WoW: Forever may hide it from addons, so else from your
-- map position turned into world yards (C_Map.GetWorldPosFromMapPos).
local function MapWorldPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetWorldPosFromMapPos) then return nil end
    local okM, m = pcall(C_Map.GetBestMapForUnit, "player")
    if not okM or not Known(m) then return nil end
    local okP, p = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if not okP or not p or ns.IsSecret(p) then return nil end
    local okW, cont, w = pcall(C_Map.GetWorldPosFromMapPos, m, p)
    if not okW or not w or not Known(cont) then return nil end
    local wx, wy = w.x, w.y
    if w.GetXY then wx, wy = w:GetXY() end
    if not Known(wx) or not Known(wy) then return nil end
    return wy, wx, cont   -- same order as UnitPosition's (x, y swapped below)
end
local function Pos()
    if UnitPosition then
        local ok, y, x, _, inst = pcall(UnitPosition, "player")
        if ok and Known(y) and Known(x) and (inst == nil or not ns.IsSecret(inst)) then return x, y, inst end
    end
    local y, x, cont = MapWorldPos()
    if x then return x, y, "c" .. tostring(cont) end
    return nil
end
Transport._Pos = Pos   -- (tests)
-- your own movement speed; nil = hidden right now (not 0: unknown isn't "standing still")
local function SelfSpeed()
    local ok, s = pcall(GetUnitSpeed, "player")
    if not ok or s == nil then return 0 end              -- zero-ok: no such API answer = not moving yourself
    if ns.IsSecret(s) then return nil end
    return s
end
local function CurrentZone()
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not Known(m) then return nil end
    return ZoneOf(m), m
end
-- where you are on your zone's map (0-1), or nil
local function ZonePos(zone)
    if not (zone and C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, zone, "player")
    if not ok or not p then return nil end
    if ns.IsSecret(p) then return nil end
    local x, y = p.x, p.y
    if p.GetXY then x, y = p:GetXY() end
    if not Known(x) or not Known(y) or (x == 0 and y == 0) then return nil end
    return { x = x, y = y }
end

-- the route and end that leave from the dock a ride just reached: the
-- same route back, or the next leg of a loop
local function LeavesFrom(r, side)
    local dock = side == "a" and r.b or r.a
    if not r.oneWay then return r, side == "a" and "b" or "a" end
    for _, o in ipairs(ROUTES) do
        if o.group == r.group and o.a.map == dock.map and o.a.name == dock.name then return o, "a" end
    end
end
-- docked = the ride ended with the ship standing still (not you walking
-- off), so it docked about 2 s ago and leaves again DWELL seconds after
-- docking: one ride times the trip back too.
local function Arrived(toZone, docked)
    if not ride then return end
    local r, side = RouteFor(ride.fromZone, toZone, ride.fromPos, ZonePos(toZone))
    if r then
        if Transport.AddDeparture(r.id, side, ride.startT) then ShareDeparture(r.id, side, ride.startT) end
        if docked then
            local back, backSide = LeavesFrom(r, side)
            local t = Now() - 2 + DWELL
            if back and Transport.AddDeparture(back.id, backSide, t) then ShareDeparture(back.id, backSide, t) end
        end
        local other = side == "a" and r.b or r.a
        ns.Print(format("%s to %s noted - FLAG now knows more of its timetable.", r.kind, other.name), "detail")
        if Transport.Refresh then Transport.Refresh() end
    end
    ride = nil
end

-- near any dock of this zone other than the one the ride left from
local function AtOtherDock(zone)
    local pos = ZonePos(zone)
    if not (pos and ride) then return false end
    for _, r in ipairs(ROUTES) do
        for _, side in ipairs({ "a", "b" }) do
            local d = r[side]
            if d.map == zone and DockDist(d, pos) <= NEAR_DOCK
                and not (zone == ride.fromZone and ride.fromPos and DockDist(d, ride.fromPos) <= NEAR_DOCK) then
                return true
            end
        end
    end
    return false
end

local function Tick()
    if not (ns.db and ns.db.transportTimers ~= false) then return end
    if UnitOnTaxi and UnitOnTaxi("player") then still, ride, lastPos = 0, nil, nil; return end
    if InCombatLockdown and InCombatLockdown() then lastPos = nil; return end   -- fights: values may be hidden; a ride under way is kept
    local x, y, inst = Pos()
    if not x then lastPos = nil; return end
    local zone = CurrentZone()
    local now = GetTime()
    if lastPos and lastPos.inst == inst then
        local dt = max(0.1, now - (lastPos.t or (now - TICK)))
        local speed = math.sqrt((x - lastPos.x) ^ 2 + (y - lastPos.y) ^ 2) / dt
        local mine = SelfSpeed()
        if mine == nil then
            -- your speed is hidden right now (combat): skip this moment, keep the ride as it is
            lastPos = { x = x, y = y, inst = inst, t = now }
            return
        end
        if speed > RIDE_SPEED and mine == 0 then
            riding = riding + 1
            idleRide = 0
            -- 2 ticks of riding after standing still 5 s = the transport left
            if not ride and riding == 2 and still >= 10 then
                ride = { startT = Now() - floor(TICK * 2), fromZone = lastZone or zone, fromPos = lastZonePos }
            end
        else
            if ride then
                -- the ride ends when the transport has stood still 2 s, or when
                -- you walk off at another dock. Walking around on deck mid-way
                -- doesn't end it.
                if mine == 0 and speed < 0.5 then idleRide = idleRide + 1 end
                if idleRide >= 4 then Arrived(zone, true)
                elseif mine > 0 and AtOtherDock(zone) then Arrived(zone) end
            end
            riding = 0
        end
        if speed < 0.2 and mine == 0 then still = still + 1 elseif mine > 0 then still = 0 end
    end
    lastPos = { x = x, y = y, inst = inst, t = now }
    if not ride and still > 0 then lastZone, lastZonePos = zone, ZonePos(zone) end   -- where you stood before it left
end

-- ---------------------------------------------------------------------
--  The timer window
-- ---------------------------------------------------------------------
local win, winRows = nil, {}
local showAll = false        -- /flag boats: every route, not just this dock's

local function Clock(s)
    s = max(0, floor(s + 0.5))
    return format("%d:%02d", floor(s / 60), s % 60)
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", "FLAGTransport", UIParent, BT)
    if ns.Theme then ns.Theme.Register(win, { noCenter = true, size = 0.55 }) end
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    win:SetBackdropColor(T.background[1], T.background[2], T.background[3], 0.9)
    win:SetBackdropBorderColor(unpack(T.border))
    win:SetSize(400, 60)
    win:SetFrameStrata("MEDIUM")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        DB().pos = { p, rp, x, y }
    end)
    local pos = DB().pos
    if pos then win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else win:SetPoint("TOP", UIParent, "TOP", 0, -140) end
    win.title = win:CreateFontString(nil, "OVERLAY")
    win.title:SetFont(C.font, FS.small + 1, "")
    win.title:SetTextColor(unpack(T.accent))
    win.title:SetPoint("TOPLEFT", 10, -8)
    win.title:SetText("Zeppelins & boats")
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 0, 0)
    -- Turn off: no more timer window (same as the switch in Settings > Helpers)
    local off = CreateFrame("Button", nil, win)
    off:SetSize(54, 16)
    off:SetPoint("RIGHT", close, "LEFT", -2, 0)
    local offText = off:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    offText:SetAllPoints(); offText:SetText("Turn off"); offText:SetJustifyH("RIGHT")
    off:SetScript("OnEnter", function(self)
        offText:SetFontObject("GameFontHighlightSmall")
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Turn off zeppelin & boat timers", 1, 1, 1)
        GameTooltip:AddLine("Turn them back on in FLAG Settings > Helpers > Zeppelin & boat timers.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    off:SetScript("OnLeave", function() offText:SetFontObject("GameFontDisableSmall"); GameTooltip:Hide() end)
    off:SetScript("OnClick", function()
        ns.db.transportTimers = false
        if ns.Fire then ns.Fire("SETTINGS_CHANGED") end
        showAll = false
        win:Hide()
        ns.Print("Zeppelin & boat timers are off. Turn them back on in Settings > Travel & PvP.")
    end)
    win.off = off
    -- under the rows when a time isn't known yet: how FLAG learns it
    win.hint = win:CreateFontString(nil, "OVERLAY")
    win.hint:SetFont(C.font, FS.small, "")
    win.hint:SetTextColor(unpack(T.muted))
    win.hint:SetJustifyH("LEFT"); win.hint:SetWordWrap(true)
    win.hint:SetPoint("LEFT", 10, 0); win.hint:SetPoint("RIGHT", -10, 0)
    win.hint:SetText("No time yet? When you see it arrive or leave, click Arrived or Left: FLAG counts down from there and tells FLAG users on your realm. One ride (yours or any FLAG user's) times it to the second. The game itself doesn't tell addons where ships are.")
    win.hint:Hide()
    close:SetScript("OnClick", function()
        if not showAll then win.closedAt = Transport.dockKey end    -- stays closed at this dock until you leave it
        showAll = false
        win:Hide()
    end)
    local acc = 0
    win:SetScript("OnUpdate", function(_, e)
        acc = acc + e
        if acc >= 1 then acc = 0; Transport.Refresh() end
    end)
    win:Hide()
end

local function Row(i)
    local r = winRows[i]
    if r then return r end
    r = {}
    r.left = win:CreateFontString(nil, "OVERLAY")
    r.left:SetFont(C.font, FS.small + 1, "")
    r.left:SetJustifyH("LEFT")
    r.left:SetWidth(170)
    r.right = win:CreateFontString(nil, "OVERLAY")
    r.right:SetFont(C.font, FS.small + 1, "")
    r.right:SetJustifyH("RIGHT")
    -- "Arrived" / "Left": you saw it, FLAG counts on from there (and shares it)
    local function MarkButton(label, tip, offset)
        local b = CreateFrame("Button", nil, win)
        b:SetSize(48, 16)
        local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t:SetAllPoints(); t:SetText(label); b.text = t
        b:SetScript("OnEnter", function(self)
            t:SetFontObject("GameFontHighlightSmall")
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:AddLine("FLAG counts down from it and tells other FLAG users on your realm. A ride times it more exactly.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() t:SetFontObject("GameFontNormalSmall"); GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            if not self.rid then return end
            local t0 = Now() + offset
            if Transport.Mark(self.rid, self.side, t0) then ShareMark(self.rid, self.side, t0) end
            Transport.Refresh()
        end)
        return b
    end
    r.markA = MarkButton("Arrived", "It just arrived here", DWELL)
    r.markL = MarkButton("Left", "It just left here", -2)
    winRows[i] = r
    return r
end

-- standing at the boarding spot itself (in yards where the zone's size is
-- known): a flight master or a road nearby doesn't count
local function AtBoarding(d, pos)
    local w, h
    if C_Map and C_Map.GetMapWorldSize then
        local ok, a, b = pcall(C_Map.GetMapWorldSize, d.map)
        if ok and Known(a) and Known(b) and a > 0 and b > 0 then w, h = a, b end
    end
    if not w then return DockDist(d, pos) <= POPUP_MAP end
    local dx, dy = (pos.x - d.x / 100) * w, (pos.y - d.y / 100) * h
    return math.sqrt(dx * dx + dy * dy) <= POPUP_YARDS
end

-- the routes leaving from where you stand: { route, side } list, and a key for this dock
local function DockRoutes()
    local zone = CurrentZone()
    if not zone then return {}, nil end
    local pos = ZonePos(zone)
    local out = {}
    if not pos then return out, nil end
    for _, r in ipairs(ROUTES) do
        for _, side in ipairs(Sides(r)) do
            local d = r[side]
            if d.map == zone and AtBoarding(d, pos) then out[#out + 1] = { r = r, side = side } end
        end
    end
    return out, (#out > 0) and (zone .. ":" .. out[1].r[out[1].side].name) or nil
end

-- on a flight path (or flying): no popping up over docks you pass
local function Travelling()
    if UnitOnTaxi and UnitOnTaxi("player") then return true end
    if IsFlying and IsFlying() then return true end
    return false
end

function Transport.Refresh()
    if not win then return end
    local list
    if showAll then
        list = {}
        for _, r in ipairs(ROUTES) do
            for _, side in ipairs(Sides(r)) do list[#list + 1] = { r = r, side = side } end
        end
    else
        list = DockRoutes()
    end
    for _, r in ipairs(winRows) do r.left:Hide(); r.right:Hide(); r.markA:Hide(); r.markL:Hide() end
    for i, it in ipairs(list) do
        local row = Row(i)
        local from, to = it.r[it.side], it.r[it.side == "a" and "b" or "a"]
        row.left:SetText(showAll and format("%s > %s", from.name, to.name) or format("%s to %s", it.r.kind, to.name))
        local secs, how = Transport.Next(it.r.id, it.side)
        local text, color
        local unsure = (how == "guess" or how == "old") and "?" or ""
        if secs then
            -- it stands DWELL seconds at the dock before it leaves
            if secs <= 20 then text, color = "leaving now", T.positive
            elseif showAll then text, color = "leaves in " .. Clock(secs) .. unsure, T.text
            elseif secs <= DWELL then text, color = "here, leaves in " .. Clock(secs) .. unsure, T.positive
            else text, color = "arrives in " .. Clock(secs - DWELL) .. unsure, T.text end
        else text, color = "not timed yet", T.muted end
        row.right:SetText(text)
        row.right:SetTextColor(unpack(color))
        row.left:SetTextColor(unpack(T.text))
        row.left:ClearAllPoints(); row.right:ClearAllPoints()
        local y = -28 - (i - 1) * 18
        row.left:SetPoint("TOPLEFT", 10, y)
        -- marks at the dock while the time isn't sure: you can see the ship
        if not showAll and (not secs or unsure ~= "") then
            row.markA.rid, row.markA.side, row.markL.rid, row.markL.side = it.r.id, it.side, it.r.id, it.side
            row.markL:ClearAllPoints(); row.markL:SetPoint("TOPRIGHT", -8, y + 1)
            row.markA:ClearAllPoints(); row.markA:SetPoint("RIGHT", row.markL, "LEFT", -2, 0)
            row.right:SetPoint("TOPRIGHT", -112, y)
            row.markA:Show(); row.markL:Show()
        else
            row.right:SetPoint("TOPRIGHT", -10, y)
        end
        row.left:Show(); row.right:Show()
    end
    local unknown = false
    for _, it in ipairs(list) do
        local s2, h2 = Transport.Next(it.r.id, it.side)
        if not s2 or h2 == "guess" or h2 == "old" then unknown = true end
    end
    local rowsH = 36 + max(1, #list) * 18
    if unknown and not showAll then
        win.hint:ClearAllPoints()
        win.hint:SetPoint("TOPLEFT", 10, -(rowsH - 6)); win.hint:SetPoint("RIGHT", -10, 0)
        win.hint:Show()
        win:SetHeight(rowsH + (win.hint:GetStringHeight() or 24) + 4)
    else
        win.hint:Hide()
        win:SetHeight(rowsH)
    end
    if #list == 0 and win:IsShown() and not showAll then win:Hide() end
end

-- every few seconds: at a dock, show the window (until you close it there)
local function CheckDock()
    if not (ns.db and ns.db.transportTimers ~= false and ns.db.transportShare ~= false) then
        Transport.LeaveChannel()                                          -- sharing turned off
    end
    if not (ns.db and ns.db.transportTimers ~= false) then
        if win and win:IsShown() and not showAll then win:Hide() end      -- turned off in Settings
        return
    end
    if showAll then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if Travelling() then
        if win and win:IsShown() then win:Hide() end
        return
    end
    local list, key = DockRoutes()
    Transport.dockKey = key
    if #list > 0 then
        Build()
        if not win:IsShown() and win.closedAt ~= key then win:Show(); Transport.Refresh() end
    else
        if win then
            win.closedAt = nil                 -- left the dock: it shows again next time
            if win:IsShown() then win:Hide() end
        end
    end
end

Transport._Tick, Transport._CheckDock, Transport._OnAddonMessage, Transport._rows = Tick, CheckDock, OnAddonMessage, winRows   -- (tests)

-- /flag boats: every route, wherever you are
function Transport.Toggle()
    if ns.db and ns.db.transportTimers == false then
        ns.Print("Zeppelin & boat timers are off - turn them on in Settings > Travel & PvP.")
        return
    end
    Build()
    showAll = not (showAll and win:IsShown())
    if showAll then win:Show(); win.closedAt = nil; Transport.Refresh() else win:Hide() end
end

-- ---------------------------------------------------------------------
--  Start
-- ---------------------------------------------------------------------
ns.On("READY", function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        sendOK = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) and true or false
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent", function(_, _, ...) OnAddonMessage(...) end)
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(TICK, function() local ok, err = pcall(Tick); if not ok and ns.ReportError then ns.ReportError("Transport", err) end end)
        C_Timer.NewTicker(3, function() pcall(CheckDock) end)
    end
    if ChatFrame_AddMessageEventFilter then
        pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_CHANNEL_NOTICE", HideChannelNotice)
        pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_CHANNEL_NOTICE_USER", HideChannelNotice)
    end
    -- after the game's own channels (General, Trade...) so their numbers stay the same
    C_Timer.After(10, JoinChannel)
    C_Timer.After(12, function() Send("Q1") end)
    ns.On("SETTINGS_CHANGED", function() if ns.db.transportTimers ~= false and ns.db.transportShare ~= false then JoinChannel() end end)
end)
