-- =====================================================================
--  Podium Probe - test addon (not for release)
--  After every fight (and on /pp) it records what the game lets addons
--  read: the built-in damage meter API, encounter info, group deaths,
--  and whether values are hidden ("secret"). Results go to
--  PodiumProbeDB (WTF/.../SavedVariables/PodiumProbe.lua) after /reload.
--  Uses no combat log and no chat events.
-- =====================================================================
local ADDON = ...
local function Print(m) DEFAULT_CHAT_FRAME:AddMessage("|cffffc840Podium Probe:|r " .. tostring(m)) end

local function IsSecret(v)
    if issecretvalue then
        local ok, s = pcall(issecretvalue, v)
        if ok and s then return true end
    end
    return false
end

-- safe copy of any value for saving (secret values marked, tables capped)
local function Dump(v, depth, seen)
    depth, seen = depth or 0, seen or {}
    if IsSecret(v) then return "<SECRET>" end
    local t = type(v)
    if t == "table" then
        if seen[v] then return "<cycle>" end
        if depth > 5 then return "<deep>" end
        seen[v] = true
        local out, n = {}, 0
        for k, val in pairs(v) do
            n = n + 1
            if n > 40 then out["..."] = "more"; break end
            local key = IsSecret(k) and "<SECRETKEY>" or tostring(k)
            out[key] = Dump(val, depth + 1, seen)
        end
        return out
    elseif t == "function" or t == "userdata" or t == "thread" then
        return "<" .. t .. ">"
    end
    return v
end

-- every global API table that looks related, with its function names
local function ApiList()
    local out = {}
    for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "table"
            and (k:find("^C_Damage") or k:find("Meter") or k:find("^C_Encounter") or k:find("^C_CombatLog")
                 or k:find("^C_DeathRecap") or k:find("^C_PartyInfo") or k:find("^C_Scenario") or k:find("^C_Loot")) then
            local fns = {}
            for fn, f in pairs(v) do if type(f) == "function" then fns[#fns + 1] = fn end end
            table.sort(fns)
            out[k] = fns
        end
    end
    local enums = {}
    for k, v in pairs(Enum or {}) do
        if type(k) == "string" and (k:find("Damage") or k:find("Meter")) then enums[k] = Dump(v) end
    end
    return out, enums
end

-- call every getter of the damage-meter API: no args, then each enum value, then (enum, 1)
local function TryMeter()
    local results = {}
    for apiName, api in pairs(_G) do
        if type(apiName) == "string" and apiName:find("Meter") and type(api) == "table" then
            for fn, f in pairs(api) do
                if type(f) == "function" and (fn:find("^Get") or fn:find("^Is") or fn:find("^Has") or fn:find("^Can")) then
                    local key = apiName .. "." .. fn
                    local ok, a, b, c = pcall(f)
                    results[key .. "()"] = ok and Dump({ a, b, c }) or ("ERR " .. tostring(a))
                    for ename, evals in pairs(Enum or {}) do
                        if type(ename) == "string" and (ename:find("Damage") or ename:find("Meter")) and type(evals) == "table" then
                            for vn, vv in pairs(evals) do
                                local ok2, r1, r2 = pcall(f, vv)
                                if ok2 and (r1 ~= nil or r2 ~= nil) then
                                    results[key .. "(" .. ename .. "." .. vn .. ")"] = Dump({ r1, r2 })
                                end
                                local ok3, s1 = pcall(f, vv, 1)
                                if ok3 and s1 ~= nil then
                                    results[key .. "(" .. ename .. "." .. vn .. ",1)"] = Dump({ s1 })
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return results
end

local function GroupState()
    local units = { "player" }
    if IsInRaid() then for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end end
    local out = {}
    for _, u in ipairs(units) do
        if UnitExists(u) then
            out[#out + 1] = Dump({ unit = u, name = UnitName(u), dead = UnitIsDeadOrGhost(u),
                health = UnitHealth(u), healthMax = UnitHealthMax(u),
                role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(u) })
        end
    end
    return out
end

-- light: only the direct meter calls we now know (fast, safe any time)
local function DirectMeter()
    local out = {}
    local DM, ST, MT = C_DamageMeter, Enum and Enum.DamageMeterSessionType, Enum and Enum.DamageMeterType
    if not (DM and ST and MT and DM.GetCombatSessionFromType) then return { error = "no C_DamageMeter" } end
    for _, session in ipairs({ "Current", "Overall" }) do
        for meter, id in pairs(MT) do
            local ok, r = pcall(DM.GetCombatSessionFromType, ST[session], id)
            out[session .. "." .. meter] = ok and Dump(r) or ("ERR " .. tostring(r))
        end
    end
    return out
end

local function Snapshot(reason, full)
    PodiumProbeDB = PodiumProbeDB or {}
    PodiumProbeDB.snaps = PodiumProbeDB.snaps or {}
    local apis, enums = {}, {}
    if full then apis, enums = ApiList() end
    local name, instanceType, difficultyID = GetInstanceInfo()
    local snap = {
        reason = reason, time = time(), zone = GetRealZoneText(), instance = name, instanceType = instanceType,
        difficulty = difficultyID, inCombat = InCombatLockdown(), apis = apis, enums = enums,
        meter = full and TryMeter() or DirectMeter(), group = GroupState(), encounter = PodiumProbeDB.lastEncounter,
    }
    table.insert(PodiumProbeDB.snaps, snap)
    while #PodiumProbeDB.snaps > 6 do table.remove(PodiumProbeDB.snaps, 1) end
    local n, secrets = 0, 0
    for _, v in pairs(snap.meter) do
        n = n + 1
        if type(v) == "string" and v:find("SECRET") then secrets = secrets + 1 end
    end
    local apiCount = 0
    for _ in pairs(apis) do apiCount = apiCount + 1 end
    Print(format("snapshot (%s): %d API tables found, %d meter calls answered. /reload to save it.", reason, apiCount, n))
end

-- LIVE TEST (during combat): are meter values hidden, and can our own text
-- label / bar still DISPLAY them without doing math?
local testText = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
testText:Hide()
local testBar = CreateFrame("StatusBar", nil, UIParent)
testBar:SetMinMaxValues(0, 1); testBar:Hide()

local function FirstValues(v, out, depth)
    out, depth = out or {}, depth or 0
    if #out >= 6 or depth > 4 then return out end
    if type(v) == "table" and not IsSecret(v) then
        for _, val in pairs(v) do FirstValues(val, out, depth + 1) end
    elseif type(v) == "number" or IsSecret(v) then
        out[#out + 1] = v
    end
    return out
end

-- one value: is it hidden, can a label / bar show it, can we do math with it?
local function CheckValue(res, label, x)
    local okText = pcall(testText.SetText, testText, x)
    local okBar = pcall(testBar.SetValue, testBar, x)
    local okMath = pcall(function() return x + 1 end)
    local okCompare = pcall(function() return x > 0 end)
    res.calls[#res.calls + 1] = format("%s: type=%s secret=%s showText=%s showBar=%s math=%s compare=%s",
        label, type(x), tostring(IsSecret(x)), tostring(okText), tostring(okBar), tostring(okMath), tostring(okCompare))
end

-- direct calls only (the first snapshot told us the names): fast enough for combat
local function LiveTest()
    local res = { time = time(), inCombat = InCombatLockdown(), calls = {} }
    local DM = C_DamageMeter
    local ST, MT = Enum and Enum.DamageMeterSessionType, Enum and Enum.DamageMeterType
    if not (DM and ST and MT and DM.GetCombatSessionFromType) then
        res.calls[1] = "no C_DamageMeter"
    else
        for _, meter in ipairs({ "DamageDone", "Dps", "HealingDone", "DamageTaken", "Interrupts", "Deaths" }) do
            local ok, session = pcall(DM.GetCombatSessionFromType, ST.Current, MT[meter])
            if not ok then
                res.calls[#res.calls + 1] = meter .. ": ERR " .. tostring(session)
            elseif session == nil then
                res.calls[#res.calls + 1] = meter .. ": nil"
            elseif IsSecret(session) then
                res.calls[#res.calls + 1] = meter .. ": whole session SECRET"
            else
                local sources = session.combatSources
                local n = 0
                if type(sources) == "table" and not IsSecret(sources) then
                    for _, src in pairs(sources) do
                        n = n + 1
                        if n > 2 then break end
                        CheckValue(res, meter .. ".totalAmount", src.totalAmount)
                        CheckValue(res, meter .. ".amountPerSecond", src.amountPerSecond)
                        CheckValue(res, meter .. ".name", src.name)
                    end
                else
                    res.calls[#res.calls + 1] = meter .. ": combatSources " .. (IsSecret(sources) and "SECRET" or type(sources))
                end
                CheckValue(res, meter .. ".durationSeconds", session.durationSeconds)
            end
        end
    end
    PodiumProbeDB = PodiumProbeDB or {}
    PodiumProbeDB.live = PodiumProbeDB.live or {}
    table.insert(PodiumProbeDB.live, res)
    while #PodiumProbeDB.live > 6 do table.remove(PodiumProbeDB.live, 1) end
    Print(format("live test (%s): %d values checked.", res.inCombat and "IN combat" or "out of combat", #res.calls))
end

local ev = CreateFrame("Frame")
-- one live test ~4 seconds into each fight
pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
        PodiumProbeDB = PodiumProbeDB or {}
        PodiumProbeDB.lastEncounter = Dump({ event = event, args = { ... }, time = time() })
        if event == "ENCOUNTER_END" then C_Timer.After(2, function() Snapshot("boss end") end) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        C_Timer.After(4, function() if InCombatLockdown() then LiveTest() end end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        C_Timer.After(1.5, function() Snapshot("combat end") end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- one-time clean-up of the old heavy snapshots (already read)
        if not (PodiumProbeDB and PodiumProbeDB.v2) then PodiumProbeDB = { v2 = true } end
        C_Timer.After(5, function() Print("loaded - fight something, then /reload. /pp takes a snapshot now.") end)
    end
end)

SLASH_PODIUMPROBE1 = "/pp"
SlashCmdList.PODIUMPROBE = function(msg)
    if msg == "full" then Snapshot("manual full", true) else Snapshot("manual") end
end
