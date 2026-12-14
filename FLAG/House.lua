-- =====================================================================
--  FLAG - House.lua
--  Which WoW: Forever auction house is yours?
--
--  Blizzard has 5 Alliance and 5 Horde auction houses per region (each with
--  its own Blackwater house) and no list of which realm uses which. FLAG
--  works it out like a detective:
--    1. your faction leaves 5 candidates
--    2. a built-in realm list, when your realm is already known
--    3. at the AH: the exact cheapest listings (price + quantity) of common
--       materials are compared with every candidate's hourly snapshot
--       (Houses.lua). 3+ exact matches with one house = confirmed.
--    4. every later AH visit re-checks quietly
--  The result is saved per realm + faction; the hourly helper reads it to
--  download the right price file.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local format = string.format

-- Realms already known: "region:Realm Name:Faction" = house
local KNOWN_REALMS = {
    ["eu:Shaw:Horde"] = 113,          -- confirmed in game (23 matching listings)
}
local CONFIRM_EXACT = 3      -- exact listing matches needed to confirm
local GITHUB_DATA = "https://raw.githubusercontent.com/loucaspittashis/flag/data/"

local fullData = ForeverGoldRouter_MarketData   -- MarketTrends.lua (one house, full detail)
local bundle = FLAGHouses                     -- Houses.lua (all houses, small)

local function Region()
    local id = GetCurrentRegion and GetCurrentRegion()
    if id == 1 then return "us" elseif id == 3 then return "eu" end
    return (fullData and fullData.region) or "eu"
end
local function Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return (f == "Alliance" or f == "Horde") and f or nil
end
-- Realm name: some moments the game returns "" - try every way to get it
local function Realm()
    local r = GetRealmName and GetRealmName() or ""
    if r == "" and GetNormalizedRealmName then r = GetNormalizedRealmName() or "" end
    if r == "" and UnitFullName then r = select(2, UnitFullName("player")) or "" end
    return r
end
ns.RealmName = Realm

local function Key()
    return format("%s:%s:%s", Region(), Realm(), Faction() or "?")
end

-- Candidate houses for your region + faction (from the bundle)
local function Candidates()
    local out, fac = {}, Faction()
    for id, h in pairs((bundle and bundle[Region()]) or {}) do
        if not fac or h.faction == fac then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

-- The house in use: { id, status = "confirmed" | "likely" | "known" | "manual" | "guess", matches }
function ns.CurrentHouse()
    local db = ns.db
    if not db then return nil end
    db.houses = db.houses or {}
    local key = Key()
    local h = db.houses[key]
    if h then return h end
    -- saved while the realm name was blank: move it to the right key
    local blank = format("%s::%s", Region(), Faction() or "?")
    if Realm() ~= "" and db.houses[blank] then
        db.houses[key], db.houses[blank] = db.houses[blank], nil
        return db.houses[key]
    end
    -- first time on this realm/faction: known list, your own sync file, or a guess
    local known = KNOWN_REALMS[key]
    if known then
        h = { id = known, status = "known" }
    elseif fullData and fullData.house and fullData.faction == Faction() and (fullData.region or "eu") == Region() then
        h = { id = fullData.house, status = "likely" }
    else
        local c = Candidates()
        h = c[1] and { id = c[1], status = "guess" } or nil
    end
    if h then db.houses[key] = h end
    return h
end

-- For the hourly helper (it reads this from the saved data file)
local function RememberForHelper(h)
    if not (ns.db and h) then return end
    ns.db.lastHouse = Region() .. ":" .. h.id
end

-- ---------------------------------------------------------------------
--  Prices: the full file when it is for your house, else the bundle
-- ---------------------------------------------------------------------
local unpacked = {}   -- [region:house] = market data built from the bundle
local function FromBundle(region, id)
    local k = region .. ":" .. id
    if unpacked[k] then return unpacked[k] end
    local h = bundle and bundle[region] and bundle[region][id]
    if not h then return nil end
    local items = {}
    for item, price, sold in (h.prices or ""):gmatch("(%d+):(%d+):(%-?%d+)") do
        sold = tonumber(sold)
        items[tonumber(item)] = { price = tonumber(price), trend = 0, qty = 0,
                                  sold = sold >= 0 and sold or nil, velocity = "UNKNOWN" }
    end
    -- gear versions for the AH upgrade finder: "itemID=price:qty:bonus|...;..."
    local gearMarket = {}
    for item, rows in (h.gear or ""):gmatch("(%d+)=([^;]+)") do gearMarket[tonumber(item)] = rows end
    local d = { source = "bundle", region = region, house = id, faction = h.faction, neutralHouse = h.neutral,
                lastSync = h.time, dataTime = h.time, items = items, flips = {}, gearMarket = gearMarket }
    -- Data that is the same on every house (farming spots, disenchant tables,
    -- recipes...) comes from the full file; per-house market lists don't.
    local perHouse = { items = true, flips = true, gaps = true, ahFlips = true, snipes = true, farm = true, gearMarket = true,
                       crafts = true, house = true, faction = true, neutralHouse = true, region = true,
                       lastSync = true, dataTime = true, source = true, ruleset = true }
    for k, v in pairs(fullData or {}) do
        if not perHouse[k] and d[k] == nil then d[k] = v end
    end
    unpacked[k] = d
    return d
end

local coreMarketData = ns.MarketData
function ns.MarketData()
    local h = ns.CurrentHouse()
    if fullData and (not h or fullData.house == h.id) then return fullData end
    if h then
        local d = FromBundle(Region(), h.id)
        if d then return d end
    end
    return coreMarketData()
end

-- ---------------------------------------------------------------------
--  Detection at the Auction House
-- ---------------------------------------------------------------------
function ns.HouseNeedsCheck()
    local h = ns.CurrentHouse()
    return bundle ~= nil and not ns.neutralAH and (not h or h.status ~= "manual")
end

-- Items to look up live for detection (the live price check adds them)
function ns.FingerprintItems(max)
    local out = {}
    local c = Candidates()
    local first = c[1] and bundle[Region()][c[1]]
    for item in pairs(first and first.fp or {}) do
        out[#out + 1] = item
        if #out >= (max or 8) then break end
    end
    return out
end

-- Is this one of the detection items?
function ns.IsFingerprintItem(itemID)
    local c = Candidates()
    local first = c[1] and bundle and bundle[Region()][c[1]]
    return first and first.fp and first.fp[itemID] ~= nil or false
end

-- Confirmed by listings recently (re-check at most once a day)
function ns.HouseConfirmed()
    local h = ns.CurrentHouse()
    return h and (h.status == "manual" or (h.status == "confirmed" and time() - (h.time or 0) < 86400)) or false
end

local function ParseRows(text)
    local rows = {}
    for p, q in (text or ""):gmatch("(%d+):(%d+)") do rows[tonumber(p)] = tonumber(q) end
    return rows
end

-- Compare live listings with each candidate house. Returns sorted scores.
function ns.ScoreHouses()
    local scores = {}
    for _, id in ipairs(Candidates()) do
        local h = bundle[Region()][id]
        local exact, near = 0, 0
        for item, text in pairs(h.fp or {}) do
            local live = ns.GetGapLive and ns.GetGapLive(item, "home")
            if live and live.ladder then
                local rows = ParseRows(text)
                for i, step in ipairs(live.ladder) do
                    if i > 15 then break end
                    local q = rows[step[1]]
                    if q and q == step[2] then exact = exact + 1
                    elseif q then near = near + 1 end
                end
            end
        end
        scores[#scores + 1] = { id = id, exact = exact, near = near, score = exact + near * 0.3 }
    end
    table.sort(scores, function(a, b) return a.score > b.score end)
    return scores
end

local function Detect()
    if not ns.HouseNeedsCheck() or not ns.atAH then return end
    local s = ns.ScoreHouses()
    local best, second = s[1], s[2]
    if not best or best.score == 0 then return end
    local h = ns.CurrentHouse()
    local key = Key()
    local clear = best.exact >= CONFIRM_EXACT and best.exact >= 2 * (second and second.exact or 0) + 1
    if clear then
        local changed = not h or h.id ~= best.id or h.status ~= "confirmed"
        ns.db.houses[key] = { id = best.id, status = "confirmed", matches = best.exact, time = time() }
        RememberForHelper(ns.db.houses[key])
        if changed then
            local msg = format("Your auction house is |cffffc840%s %d|r - confirmed by %d matching listings.",
                Faction() or "", best.id, best.exact)
            ns.Print(msg)
            -- also in the middle of the screen (chat is easy to miss at the AH)
            if UIErrorsFrame and UIErrorsFrame.AddMessage then
                UIErrorsFrame:AddMessage("FLAG: " .. msg, 1, 0.82, 0.25)
            end
            ns.Scan()
            ns.Fire("HOUSE_CHANGED")
        end
    elseif (not h or h.status == "guess") and best.score >= 2 * (second and second.score or 0) then
        ns.db.houses[key] = { id = best.id, status = "likely", matches = best.exact, time = time() }
        ns.Fire("HOUSE_CHANGED")
    end
end
ns.DetectHouse = Detect
ns.On("LIVE_DONE", function() pcall(Detect) end)

-- Pick by hand (Settings); nil = automatic again
function ns.SetHouseManual(id)
    if not ns.db then return end
    ns.db.houses = ns.db.houses or {}
    if id then
        ns.db.houses[Key()] = { id = id, status = "manual" }
    else
        ns.db.houses[Key()] = nil
    end
    RememberForHelper(ns.CurrentHouse())
    ns.Scan()
    ns.Fire("HOUSE_CHANGED")
end
ns.HouseCandidates = Candidates

-- "Horde AH 113 - confirmed (5 listings)" etc.
function ns.HouseStatusText()
    local h = ns.CurrentHouse()
    if not h then return nil end
    local what = {
        confirmed = format("confirmed (%d matching listings)", h.matches or 0),
        known = "known realm", manual = "chosen by you",
        likely = "likely - open the AH to confirm", guess = "not confirmed - open the AH once",
    }
    return format("%s AH %d - %s", Faction() or "", h.id, what[h.status] or h.status)
end

-- Is the hourly helper keeping prices fresh? (full file for your house, recent)
-- Hourly helper status for your house:
--   "on"   = the helper's file is loaded and recent
--   "late" = the helper's file is loaded but old (PC was off, or the helper stopped)
--   "off"  = no helper file: prices come with each FLAG update
-- second value = hours since Blizzard's snapshot
-- The price file is read only at login / reload (the game never re-reads an
-- addon's files while you play). Its age keeps growing while you play, so
-- "late" is judged by how old it was when it was LOADED, not by play time.
local loadedAt = time()
-- "on" / "late" = the helper's prices are loaded; "updated" = the helper is
-- installed (FLAG saw its prices in the last 2 weeks) but a FLAG update just
-- replaced its price file with the one that comes with FLAG - the helper puts
-- new prices back at its next run, nothing to reinstall; "off" = no helper.
local HELPER_MEMORY = 14 * 86400
function ns.HourlyStatus()
    local h = ns.CurrentHouse()
    if fullData and h and fullData.house == h.id and fullData.source == "sync" then
        if ns.db then ns.db.helperSeen = time() end
        local at = fullData.dataTime or fullData.lastSync or 0
        local hours = (time() - at) / 3600
        local atLoad = (loadedAt - at) / 3600
        return atLoad < 3 and "on" or "late", hours
    end
    local seen = ns.db and ns.db.helperSeen
    if type(seen) == "number" and time() - seen < HELPER_MEMORY then return "updated", (time() - seen) / 3600 end
    return "off"
end

-- With the hourly helper installed, prices an hour old or more may already
-- have a newer file on your PC - but files only load on /reload, and an addon
-- can't look at the disk to check. So the "Load new prices" button shows
-- whenever the loaded prices are 1 hour+ old (a reload may change nothing if
-- the helper hasn't downloaded newer ones yet; the button says so).
function ns.NewerPricesWaiting()
    local hs = ns.HourlyStatus()
    if hs == "off" then return false end
    if hs == "updated" then return true end   -- the helper's next run brings them back: /reload then
    local at = fullData.dataTime or fullData.lastSync or 0
    return time() - at >= 60 * 60
end

-- No reminder at the AH: there FLAG checks live prices of your items anyway.
-- Away from it, the "Load new prices" button in the FLAG window's header says so.
function ns.HourlyPricesOn() return ns.HourlyStatus() ~= "off" end   -- installed (fresh or late)
-- direct download of the newest helper (no page, no choosing between files)
ns.HourlyPricesURL = "https://github.com/loucaspittashis/flag/releases/latest/download/FLAG-HourlyPrices.zip"
ns.HouseDataURL = function()
    local h = ns.CurrentHouse()
    return h and (GITHUB_DATA .. Region() .. "/" .. h.id .. ".lua") or GITHUB_DATA
end

ns.On("READY", function()
    RememberForHelper(ns.CurrentHouse())
    -- one-time confirmation the first time the helper's prices are loaded
    C_Timer.After(6, function()
        if ns.db and not ns.db.hourlyConfirmed and ns.Feature("hourlyStatus") and ns.HourlyStatus() ~= "off" then
            ns.db.hourlyConfirmed = true
            ns.Print("|cff4cd964Hourly prices are working.|r New prices load each time you log in or /reload. "
                .. "Status: Settings > Hourly prices.")
        end
    end)
end)
