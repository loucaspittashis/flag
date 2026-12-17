-- =====================================================================
--  FLAG - Battlegrounds.lua
--  Your battleground history, from the game's own end-of-game scoreboard:
--  map, win / loss, length, honor, your healing, damage, killing blows and
--  deaths, and where your healing ranked - on your team and in the game.
--  Totals and per-map stats: games, wins, how often you were top healer,
--  your average healing place and healing per minute. /flag bg opens it.
--
--  Nothing is counted by FLAG itself: every number is the scoreboard's.
--  A game you leave before the end is saved as "left early" with the
--  scoreboard as it was then. If the game hides the scoreboard from addons,
--  nothing is saved for that game (unknown is never zero).
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS_SIZES = C.fontSize
local FS_SMALL, FS_TITLE = (FS_SIZES and FS_SIZES.small) or 11, (FS_SIZES and FS_SIZES.title) or 16
local format, floor, max, min = string.format, math.floor, math.max, math.min
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"

local BG = {}
ns.Battlegrounds = BG

local KEEP_GAMES = 300

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end
local function Num(v) if type(v) == "number" and not Secret(v) then return v end end

local function History()
    ns.db.bgHistory = ns.db.bgHistory or {}
    local k = ns.CharKey and ns.CharKey() or "?"
    ns.db.bgHistory[k] = ns.db.bgHistory[k] or {}
    local h = ns.db.bgHistory[k]
    -- One-time repair (1.17.2): a bug saved every LOSS as "unknown" ("false or
    -- nil" is nil). A finished game is only saved once the winner is known, so
    -- a finished game with no result is a loss. Marked lossFixed.
    if not h.winFixed then
        h.winFixed = true
        for _, g in ipairs(h) do
            if g.win == nil and not g.left then g.win, g.lossFixed = false, true end
        end
    end
    return h
end
BG.History = History

local function InBattleground()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return inside and kind == "pvp"
end

-- ---------------------------------------------------------------------
--  Reading the scoreboard
-- ---------------------------------------------------------------------
-- one row: { me, faction (0 Horde / 1 Alliance), heal, dmg, kb, deaths, hk, honor }
local function Row(i)
    if C_PvP and C_PvP.GetScoreInfo then
        local ok, s = pcall(C_PvP.GetScoreInfo, i)
        if not ok or type(s) ~= "table" or Secret(s) then return nil end
        return { guid = not Secret(s.guid) and s.guid or nil, name = not Secret(s.name) and s.name or nil,
                 faction = Num(s.faction), heal = Num(s.healingDone), dmg = Num(s.damageDone),
                 kb = Num(s.killingBlows), deaths = Num(s.deaths), hk = Num(s.honorableKills), honor = Num(s.honorGained),
                 idx = i, raw = s }
    end
    if GetBattlefieldScore then
        local ok, name, kb, hk, deaths, honor, faction, _, _, _, _, dmg, heal = pcall(GetBattlefieldScore, i)
        if not ok then return nil end
        return { name = not Secret(name) and name or nil, faction = Num(faction), heal = Num(heal), dmg = Num(dmg),
                 kb = Num(kb), deaths = Num(deaths), hk = Num(hk), honor = Num(honor), idx = i }
    end
end

-- Your side in this battleground (0 Horde / 1 Alliance), when the scoreboard
-- row doesn't say: the battleground's own answer, else your faction.
local function MySide()
    if GetBattlefieldArenaFaction then
        local ok, f = pcall(GetBattlefieldArenaFaction)
        if ok and Num(f) and (f == 0 or f == 1) then return f end
    end
    local f = UnitFactionGroup and UnitFactionGroup("player")
    if f == "Horde" then return 0 elseif f == "Alliance" then return 1 end
end
BG._MySide = MySide

-- Objectives on the scoreboard (flag captures, bases assaulted...):
-- { { "Flag Captures", 2 }, ... } for your row, or nil when the game has none
local function StatNames()
    local names = {}
    if C_PvP and C_PvP.GetMatchPVPStatColumns then
        local ok, cols = pcall(C_PvP.GetMatchPVPStatColumns)
        if ok and type(cols) == "table" and not Secret(cols) then
            for _, c in ipairs(cols) do
                if type(c) == "table" and Num(c.pvpStatID) and type(c.name) == "string" and not Secret(c.name) and c.name ~= "" then
                    names[c.pvpStatID] = c.name
                end
            end
        end
    end
    return names
end
local function Objectives(idx, raw)
    local out = {}
    if type(raw) == "table" and type(raw.stats) == "table" and not Secret(raw.stats) then
        local names = StatNames()
        for _, st in ipairs(raw.stats) do
            local v = type(st) == "table" and Num(st.pvpStatValue)
            local nm = v and Num(st.pvpStatID) and names[st.pvpStatID]
            if nm then out[#out + 1] = { nm, v } end
        end
    end
    if #out == 0 and idx and GetNumBattlefieldStats and GetBattlefieldStatData and GetBattlefieldStatInfo then
        local okN, n = pcall(GetNumBattlefieldStats)
        for k = 1, (okN and Num(n)) or 0 do
            local okI, nm = pcall(GetBattlefieldStatInfo, k)
            local okV, v = pcall(GetBattlefieldStatData, idx, k)
            if okI and okV and type(nm) == "string" and not Secret(nm) and nm ~= "" and Num(v) then out[#out + 1] = { nm, v } end
        end
    end
    return #out > 0 and out or nil
end
BG._Objectives = Objectives

-- "Flag Captures" -> "FC", "Bases Assaulted" -> "BA"
function BG.Short(name)
    local s = ""
    for w in tostring(name):gmatch("%a+") do s = s .. w:sub(1, 1):upper() end
    return s ~= "" and s or "?"
end

-- Reputation: every faction's standing now, to see what a game gave you
local function RepNow()
    local out = {}
    local function Note(name, value)
        if type(name) == "string" and not Secret(name) and name ~= "" and Num(value) then out[name] = value end
    end
    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        local ok, n = pcall(C_Reputation.GetNumFactions)
        for i = 1, (ok and Num(n)) or 0 do
            local okF, f = pcall(C_Reputation.GetFactionDataByIndex, i)
            if okF and type(f) == "table" and not f.isHeader then Note(f.name, f.currentStanding) end
        end
    elseif GetNumFactions and GetFactionInfo then
        local ok, n = pcall(GetNumFactions)
        for i = 1, (ok and Num(n)) or 0 do
            local okF, name, _, _, _, _, value, _, _, isHeader, _, hasRep = pcall(GetFactionInfo, i)
            if okF and (not isHeader or hasRep) then Note(name, value) end
        end
    end
    -- the battleground factions, even when their header is collapsed
    for _, id in ipairs({ 729, 730, 889, 890, 509, 510 }) do
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local ok, f = pcall(C_Reputation.GetFactionDataByID, id)
            if ok and type(f) == "table" then Note(f.name, f.currentStanding) end
        elseif GetFactionInfoByID then
            local ok, name, _, _, _, _, value = pcall(GetFactionInfoByID, id)
            if ok then Note(name, value) end
        end
    end
    return out
end
BG._RepNow = RepNow
-- what changed since "before": { { name, gain }, ... }, biggest first
local function RepGained(before)
    if not before then return nil end
    local now, out = RepNow(), {}
    for name, v in pairs(now) do
        local was = before[name]
        if was and v > was then out[#out + 1] = { name, v - was } end
    end
    table.sort(out, function(a, b) return a[2] > b[2] end)
    return out
end
BG._RepGained = RepGained

local function IsMe(r)
    local guid = UnitGUID and UnitGUID("player")
    if r.guid and guid and r.guid == guid then return true end
    local me = UnitName("player")
    if r.name and me and (r.name == me or r.name:match("^([^-]+)") == me) then return true end
    return false
end

-- The whole scoreboard as a game record, or nil (no scoreboard, or it's hidden)
local function ReadBoard()
    local n = GetNumBattlefieldScores and GetNumBattlefieldScores() or 0   -- zero-ok: no scoreboard = nothing to read
    if Secret(n) or n == 0 then return nil end
    local rows, mine = {}, nil
    for i = 1, n do
        local r = Row(i)
        if r then
            rows[#rows + 1] = r
            if not mine and IsMe(r) then mine = r end
        end
    end
    -- my row by GUID when names are hidden
    if not mine and C_PvP and C_PvP.GetScoreInfoByPlayerGuid and UnitGUID then
        local ok, s = pcall(C_PvP.GetScoreInfoByPlayerGuid, UnitGUID("player"))
        if ok and type(s) == "table" and not Secret(s) then
            mine = { faction = Num(s.faction), heal = Num(s.healingDone), dmg = Num(s.damageDone), kb = Num(s.killingBlows),
                     deaths = Num(s.deaths), hk = Num(s.honorableKills), honor = Num(s.honorGained), me = true }
        end
    end
    if not mine or not mine.heal then return nil end      -- can't find you / healing hidden: don't guess
    if mine.faction == nil then mine.faction = MySide() end   -- the row didn't say: your own side
    local stats = Objectives(mine.idx, mine.raw)
    -- your place for healing and for damage: on your team and in the whole game (1 = most)
    local function Place(key)
        local mineV = mine[key]
        if not mineV then return nil end
        local team, all, count = 1, 1, 0
        for _, r in ipairs(rows) do
            local v = r[key]
            if v and r ~= mine and not IsMe(r) and v > mineV then
                all = all + 1
                if r.faction == mine.faction then team = team + 1 end
            end
            if v and v > 0 and r.faction == mine.faction then count = count + 1 end
        end
        return team, all, count
    end
    local team, all, teamHealers = Place("heal")
    local dTeam, dAll, teamDamagers = Place("dmg")
    return {
        faction = mine.faction, heal = mine.heal, dmg = mine.dmg, kb = mine.kb, deaths = mine.deaths,
        hk = mine.hk, honor = mine.honor, teamRank = team, allRank = all, teamHealers = teamHealers, players = #rows,
        dmgTeamRank = dTeam, dmgAllRank = dAll, teamDamagers = teamDamagers, stats = stats,
    }
end
BG._ReadBoard = ReadBoard   -- (tests)

-- ---------------------------------------------------------------------
--  Following a game
-- ---------------------------------------------------------------------
local game          -- { map, start, last = latest board, done }
local function MapName()
    local name = GetInstanceInfo and select(1, GetInstanceInfo())
    if type(name) ~= "string" or Secret(name) or name == "" then name = GetRealZoneText and GetRealZoneText() end
    return (type(name) == "string" and not Secret(name) and name ~= "") and name or "Battleground"
end

local function Save(left)
    if not game or game.saved or not game.last then game = nil; return end
    local b = game.last
    local rec = {
        t = time(), map = game.map, dur = max(0, floor(GetTime() - game.start)),
        win = game.win, left = left or nil, faction = b.faction, winner = game.winner, stats = b.stats,
        rep = RepGained(game.repBefore),
        heal = b.heal, dmg = b.dmg, kb = b.kb, deaths = b.deaths, hk = b.hk, honor = b.honor,
        teamRank = b.teamRank, allRank = b.allRank, teamHealers = b.teamHealers, players = b.players,
        dmgTeamRank = b.dmgTeamRank, dmgAllRank = b.dmgAllRank, teamDamagers = b.teamDamagers,
    }
    local h = History()
    h[#h + 1] = rec
    while #h > KEEP_GAMES do table.remove(h, 1) end
    game.saved = true
    game.rec = rec
    local result = left and "left early" or (rec.win == true and "|cff4cd964win|r") or (rec.win == false and "|cffff5544loss|r") or "ended"
    local place = rec.teamRank == 1 and rec.heal > 0 and "|cff4cd964top healer on your team|r" or format("%s healer on your team", BG.Ordinal(rec.teamRank))
    local dmgPart = ""
    if rec.dmg and rec.dmgTeamRank then
        dmgPart = format(", damage %s (%s)", BreakUpLargeNumbers and BreakUpLargeNumbers(rec.dmg) or rec.dmg,
            rec.dmgTeamRank == 1 and rec.dmg > 0 and "|cff4cd964top on your team|r" or format("%s on your team", BG.Ordinal(rec.dmgTeamRank)))
    end
    ns.Print(format("Battleground saved: %s - %s - healing %s (%s, %s of %d in the game)%s. /flag bg for your history.",
        rec.map, result, BreakUpLargeNumbers and BreakUpLargeNumbers(rec.heal) or rec.heal, place, BG.Ordinal(rec.allRank), rec.players or 0, dmgPart), "info")
    if BG.Refresh then BG.Refresh() end
end

function BG.Ordinal(n)
    if not n then return "?" end
    local s = ({ "st", "nd", "rd" })[n % 10]
    if (n % 100 >= 11 and n % 100 <= 13) or not s then s = "th" end
    return n .. s
end

local function OnScore()
    if not InBattleground() then return end
    if not game then game = { map = MapName(), start = GetTime(), repBefore = RepNow() } end
    local b = ReadBoard()
    if b then game.last = b end
    -- after the end: honor and objectives can still grow a moment later
    if game.saved and game.rec and b then
        if b.honor and b.honor > (game.rec.honor or -1) then game.rec.honor = b.honor end
        if b.hk and b.hk > (game.rec.hk or -1) then game.rec.hk = b.hk end
        if b.stats then game.rec.stats = b.stats end
    end
    -- the game is over: winner known (0 = Horde, 1 = Alliance)
    local winner = GetBattlefieldWinner and GetBattlefieldWinner()
    if winner ~= nil and not Secret(winner) and not game.saved and game.last then
        local side = game.last.faction
        if side == nil then side = MySide() end
        game.winner = winner
        -- (not "x and y or nil": a loss is false, and "false or nil" would make it unknown)
        if side ~= nil then game.win = (winner == side) else game.win = nil end
        Save(false)
    end
end
BG._OnScore = OnScore   -- (tests)

local ticker
local function OnZone()
    if InBattleground() then
        if not game then game = { map = MapName(), start = GetTime(), repBefore = RepNow() } end
        if RequestBattlefieldScoreData then pcall(RequestBattlefieldScoreData) end
        if not ticker and C_Timer and C_Timer.NewTicker then
            -- the scoreboard only updates when asked: every 20 s keeps "left early" games close to the truth
            ticker = C_Timer.NewTicker(20, function()
                if InBattleground() and RequestBattlefieldScoreData then pcall(RequestBattlefieldScoreData) end
            end)
        end
    else
        if game and not game.saved then Save(true) end   -- you left before the end
        -- reputation for the win or loss lands at the very end: count it when you leave
        if game and game.rec and game.repBefore then
            local r = RepGained(game.repBefore)
            if r and #r > 0 then game.rec.rep = r end
        end
        game = nil
        if ticker then ticker:Cancel(); ticker = nil end
    end
end
BG._OnZone = OnZone   -- (tests)

-- ---------------------------------------------------------------------
--  Totals
-- ---------------------------------------------------------------------
-- over the given games (all, or one map): { games, finished, wins, top, rankSum, healSum, minutes, best }
-- mode "heal" (default) or "dmg": which number the top / place / sums are about
local MODES = {
    heal = { value = "heal", rank = "teamRank", all = "allRank", count = "teamHealers" },
    dmg  = { value = "dmg", rank = "dmgTeamRank", all = "dmgAllRank", count = "teamDamagers" },
}
BG.MODES = MODES
function BG.Totals(list, mode)
    local M = MODES[mode or "heal"] or MODES.heal
    local t = { games = 0, finished = 0, wins = 0, top = 0, rankSum = 0, rankN = 0, healSum = 0, minutes = 0, honorSum = 0, honorN = 0, best = nil, maps = {}, mode = mode or "heal" }
    for _, g in ipairs(list) do
        t.games = t.games + 1
        local v, rk = g[M.value], g[M.rank]
        if not g.left then
            t.finished = t.finished + 1
            if g.win then t.wins = t.wins + 1 end
            if rk == 1 and (v or 0) > 0 then t.top = t.top + 1 end
            if rk then t.rankSum, t.rankN = t.rankSum + rk, t.rankN + 1 end
        end
        if g.honor then t.honorSum, t.honorN = t.honorSum + g.honor, t.honorN + 1 end
        if v then
            t.healSum = t.healSum + v
            t.minutes = t.minutes + (g.dur or 0) / 60
            if not t.best or v > t.best[M.value] then t.best = g end
        end
        local m = t.maps[g.map or "?"] or {}
        m[#m + 1] = g
        t.maps[g.map or "?"] = m
    end
    return t
end

-- Your PvP rank from the game: { name, number (1-14, 0 = none), progress 0-1,
-- weekHonor, weekHK }, or nil when this client has none of it. Unknown stays nil.
function BG.RankInfo()
    if not (UnitPVPRank and GetPVPRankInfo) then return nil end
    local ok, id = pcall(UnitPVPRank, "player")
    if not ok or not Num(id) then return nil end
    local okI, name, number = pcall(GetPVPRankInfo, id)
    local r = { name = okI and type(name) == "string" and not Secret(name) and name ~= "" and name or nil,
                number = okI and Num(number) or nil }
    if GetPVPRankProgress then
        local okP, p = pcall(GetPVPRankProgress)
        if okP and Num(p) and p >= 0 and p <= 1 then r.progress = p end
    end
    if GetPVPThisWeekStats then
        local okW, hk, honor = pcall(GetPVPThisWeekStats)
        if okW then r.weekHK, r.weekHonor = Num(hk), Num(honor) end
    end
    if not r.name and not r.progress and not r.weekHonor then return nil end
    return r
end

-- Today's games (since midnight): { games, wins, lost, honor, honorKnown }
function BG.Today(list)
    local d = date("*t")
    local midnight = time({ year = d.year, month = d.month, day = d.day, hour = 0 })
    local out = { games = 0, wins = 0, lost = 0, honor = 0, honorKnown = false }
    for _, g in ipairs(list) do
        if (g.t or 0) >= midnight then
            out.games = out.games + 1
            if g.win == true then out.wins = out.wins + 1 elseif g.win == false then out.lost = out.lost + 1 end
            if g.honor then out.honor, out.honorKnown = out.honor + g.honor, true end
        end
    end
    return out
end

-- ---------------------------------------------------------------------
--  The board
--  Dressed in your FLAG theme (frame, title plate, opening fade). A hero
--  line with your record and your last 20 games as a strip, four stat
--  tiles whose numbers count up, your best game, a table per battleground
--  (with its mark icon) and your last games: results as coloured pills, a
--  gold 1st when you out-healed your team, healing bars that grow against
--  your best game. Hover a game for everything the scoreboard said.
--  Effects follow Settings (Full / Subtle / Off): with Off, all instant.
-- ---------------------------------------------------------------------
local W, PAD = 600, 18
local GOLD = { 1.00, 0.82, 0.25, 1 }
local MARKS = {   -- each battleground's mark of honor
    ["Warsong Gulch"] = "Interface\\Icons\\INV_Misc_Rune_07",
    ["Arathi Basin"] = "Interface\\Icons\\INV_Jewelry_Amulet_07",
    ["Alterac Valley"] = "Interface\\Icons\\INV_Jewelry_Necklace_21",
}
local function MarkIcon(map) return MARKS[map] or "Interface\\Icons\\Ability_DualWield" end
local function Effects() return (ns.ThemeKit and ns.ThemeKit.Effects and ns.ThemeKit.Effects()) or "subtle" end
local function Big(n) return n and (BreakUpLargeNumbers and BreakUpLargeNumbers(floor(n + 0.5)) or tostring(floor(n + 0.5))) or "?" end
local function Hex(c) return format("|cff%02x%02x%02x", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255)) end

-- The board can be shown in two places: its own window (/flag bg) and the
-- Battlegrounds tab of FLAG's main window. Each is a "view" with its own
-- pieces; V is the view being drawn.
local views = {}
local V
local function NewView(body, hostFrame)
    local v = { body = body, host = hostFrame, pool = { fs = {}, tex = {}, rows = {}, btn = {} },
                used = { fs = 0, tex = 0, rows = 0, btn = 0 }, anim = { nums = {}, bars = {}, t = 0, dur = 0 } }
    views[#views + 1] = v
    return v
end

local function FS(size, color, justify, flags)
    V.used.fs = V.used.fs + 1
    local f = V.pool.fs[V.used.fs]
    if not f then
        f = V.body:CreateFontString(nil, "OVERLAY")
        f:SetWordWrap(false)
        V.pool.fs[V.used.fs] = f
    end
    f:SetFont(C.font, size, flags or "")
    f:SetTextColor(unpack(color or T.text))
    f:SetJustifyH(justify or "LEFT")
    f:ClearAllPoints()
    f:SetWidth(0)
    f:SetAlpha(1)
    f:Show()
    return f
end
local function Tex(color, layer)
    V.used.tex = V.used.tex + 1
    local t = V.pool.tex[V.used.tex]
    if not t then t = V.body:CreateTexture(nil, "BACKGROUND"); V.pool.tex[V.used.tex] = t end
    t:SetDrawLayer(layer or "BACKGROUND")
    t:SetTexCoord(0, 1, 0, 1)
    t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    t:ClearAllPoints()
    t:SetAlpha(1)
    t:Show()
    return t
end
local function Icon(path, size, layer)
    local t = Tex({ 1, 1, 1, 1 }, layer or "ARTWORK")
    t:SetTexture(path)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetSize(size, size)
    return t
end
local function Box(x, y, w, h, fill, edge)
    local bg = Tex(fill)
    bg:SetPoint("TOPLEFT", x, y); bg:SetSize(w, h)
    if edge then
        for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                             { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
            local t = Tex(edge, "BORDER")
            t:SetPoint(e[1], bg, e[1]); t:SetPoint(e[2], bg, e[2])
            if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
        end
    end
    return bg
end
-- a row you can hover (highlight + tooltip) and click
local function HoverRow(x, y, w, h, tip, onClick)
    V.used.rows = V.used.rows + 1
    local r = V.pool.rows[V.used.rows]
    if not r then
        r = CreateFrame("Button", nil, V.body)
        r.hl = r:CreateTexture(nil, "BACKGROUND")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.07)
        r.hl:Hide()
        r:SetScript("OnEnter", function(self)
            self.hl:Show()
            if self.tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                for k, line in ipairs(self.tip) do
                    if k == 1 then GameTooltip:AddLine(line, T.accent[1], T.accent[2], T.accent[3])
                    elseif type(line) == "table" then GameTooltip:AddDoubleLine(line[1], line[2], 0.7, 0.7, 0.7, 1, 1, 1)
                    else GameTooltip:AddLine(line, 0.6, 0.8, 1, true) end
                end
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        V.pool.rows[V.used.rows] = r
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", x, y)
    r:SetSize(w, h)
    r.tip, r.onClick = tip, onClick
    r:Show()
    return r
end
-- a small switch button (Healing / Damage, All / a battleground)
local function Chip(x, y, w, label, on, onClick, icon)
    V.used.btn = V.used.btn + 1
    local b = V.pool.btn[V.used.btn]
    if not b then
        b = CreateFrame("Button", nil, V.body)
        b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
        b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT", 6, 1)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.text = b:CreateFontString(nil, "OVERLAY"); b.text:SetFont(C.font, FS_SMALL + 1, "")
        b:SetScript("OnEnter", function(self) if not self.on then self.bg:SetColorTexture(1, 1, 1, 0.10) end end)
        b:SetScript("OnLeave", function(self) self:Paint() end)
        b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        function b:Paint()
            self.bg:SetColorTexture(T.panel[1], T.panel[2], T.panel[3], self.on and 1 or 0.55)
            self.line:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], self.on and 1 or 0)
            self.text:SetTextColor(unpack(self.on and T.accent or T.muted))
        end
        V.pool.btn[V.used.btn] = b
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(w, 22)
    b.on, b.onClick = on, onClick
    b.text:SetText(label)
    b.text:ClearAllPoints()
    if icon then
        b.icon:SetTexture(icon); b.icon:Show()
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
    else
        b.icon:Hide()
        b.text:SetPoint("CENTER", 0, 1)
    end
    b:SetFrameLevel(V.body:GetFrameLevel() + 5)
    b:Paint()
    b:Show()
    return b
end

-- numbers that count up and bars that grow when the board opens
local function CountUp(f, target, fmt)
    V.anim.nums[#V.anim.nums + 1] = { f = f, target = target, fmt = fmt }
    f:SetText(fmt(target))
end
local function Grow(tex, width)
    V.anim.bars[#V.anim.bars + 1] = { t = tex, w = width }
    tex:SetWidth(width)
end
local function Ease(p) return 1 - (1 - p) ^ 3 end
local function StartAnim(v)
    local fx = Effects()
    if fx == "off" or not v.animate then return end
    local a = v.anim
    a.t, a.dur = 0, fx == "full" and 0.9 or 0.55
    for _, n in ipairs(a.nums) do n.f:SetText(n.fmt(0)) end
    for _, b in ipairs(a.bars) do b.t:SetWidth(0.01) end
    v.host:SetScript("OnUpdate", function(_, e)
        a.t = a.t + e
        local p = Ease(min(1, a.t / a.dur))
        for _, n in ipairs(a.nums) do n.f:SetText(n.fmt(n.target * p)) end
        for _, b in ipairs(a.bars) do b.t:SetWidth(max(0.01, b.w * p)) end
        if a.t >= a.dur then v.host:SetScript("OnUpdate", nil) end
    end)
end

-- a section title with a thin accent line after it
local function Section(y, text)
    local f = FS(FS_SMALL + 2, T.accent, "LEFT", "")
    f:SetPoint("TOPLEFT", PAD, y)
    f:SetText(text)
    local ln = Tex({ T.accent[1], T.accent[2], T.accent[3], 0.35 }, "ARTWORK")
    ln:SetHeight(1)
    ln:SetPoint("LEFT", f, "RIGHT", 10, 0)
    ln:SetPoint("RIGHT", V.body, "LEFT", W - PAD, 0)
    return y - 24
end

local ROW_H = 22
-- columns are laid out for a 600 px board; wider views stretch them
local BASE_INNER = 600 - 2 * PAD
local function Cols(list)
    local k = (W - 2 * PAD) / BASE_INNER
    local out = {}
    for i, c in ipairs(list) do out[i] = { c[1], floor(c[2] * k + 0.5), floor(c[3] * k + 0.5), c[4] } end
    return out
end
local function Header(y, cols)
    for _, c in ipairs(cols) do
        local f = FS(FS_SMALL, T.muted, c[4])
        f:SetPoint("TOPLEFT", PAD + c[2], y); f:SetWidth(c[3])
        f:SetText(c[1])
    end
    return y - 17
end
local function Cell(y, c, text, color, size)
    local f = FS(size or (FS_SMALL + 1), color or T.text, c[4])
    f:SetPoint("TOPLEFT", PAD + c[2], y - 4); f:SetWidth(c[3])
    f:SetText(text or "")
    return f
end
local function Pill(x, y, text, color)
    local w = 46
    local bg = Tex({ color[1], color[2], color[3], 0.18 }, "BORDER")
    bg:SetPoint("TOPLEFT", x, y - 3); bg:SetSize(w, ROW_H - 6)
    local f = FS(FS_SMALL, color, "CENTER", "")
    f:SetPoint("TOPLEFT", x, y - 6); f:SetWidth(w)
    f:SetText(text)
end
local function Stripe(y)
    local stripe = Tex({ 1, 1, 1, 0.035 })
    stripe:SetPoint("TOPLEFT", PAD - 6, y); stripe:SetSize(W - 2 * PAD + 12, ROW_H)
end

-- ---------------------------------------------------------------------
--  Drawing one view
-- ---------------------------------------------------------------------
local function Draw(v)
    V = v
    W = v.W or 600
    for _, f in ipairs(v.pool.fs) do f:Hide() end
    for _, t in ipairs(v.pool.tex) do t:Hide() end
    for _, r in ipairs(v.pool.rows) do r:Hide() end
    for _, b in ipairs(v.pool.btn) do b:Hide() end
    v.used.fs, v.used.tex, v.used.rows, v.used.btn = 0, 0, 0, 0
    wipe(v.anim.nums); wipe(v.anim.bars)
    local all = History()
    -- healing or damage: your choice, else what you did more of
    local mode = ns.db.bgView
    if mode ~= "heal" and mode ~= "dmg" then
        local hs, ds = 0, 0
        for _, g in ipairs(all) do hs, ds = hs + (g.heal or 0), ds + (g.dmg or 0) end
        mode = ds > hs and "dmg" or "heal"
    end
    BG.view = mode
    local M = BG.MODES[mode]
    local HEAL = mode == "heal"
    local WORD, TOPW = HEAL and "healing" or "damage", HEAL and "top healer" or "top damage"
    -- one battleground or all of them
    local filter = ns.db.bgFilter
    local h = all
    if filter then
        h = {}
        for _, g in ipairs(all) do if g.map == filter then h[#h + 1] = g end end
        if #h == 0 then filter, h, ns.db.bgFilter = nil, all, nil end
    end
    local y = v.top or -6

    -- hero: faction banner, your name, record, and the last 20 games as a strip
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local banner = Icon(filter and MarkIcon(filter) or (faction == "Alliance" and "Interface\\Icons\\INV_BannerPVP_02" or "Interface\\Icons\\INV_BannerPVP_01"), 44)
    banner:SetPoint("TOPLEFT", PAD, y)
    local _, classFile = UnitClass("player")
    local cc = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    local name = FS(20, cc and { cc.r, cc.g, cc.b, 1 } or T.text, "LEFT", "")
    name:SetPoint("TOPLEFT", banner, "TOPRIGHT", 12, -1)
    name:SetText(filter and filter or ((UnitName("player") or "You") .. (v.showTitle and "  -  Battlegrounds" or "")))
    local t = BG.Totals(h, mode)
    local lost = t.finished - t.wins
    local rec = FS(FS_SMALL + 1, T.muted)
    rec:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    rec:SetText(#h == 0 and "No games saved yet" or format("%s%d won|r  -  %s%d lost|r%s  -  %d game%s", Hex(T.positive), t.wins, Hex(T.negative), lost,
        t.games > t.finished and format("  -  %d left early", t.games - t.finished) or "", t.games, t.games == 1 and "" or "s"))
    local n = min(20, #h)
    for k = 1, n do
        local g = h[#h - n + k]
        local c = g.left and T.muted or (g.win and T.positive) or (g.win == false and T.negative) or T.muted
        local sq = Tex({ c[1], c[2], c[3], 0.85 }, "ARTWORK")
        local sx = W - PAD - (n - k + 1) * 14 + 4
        sq:SetPoint("TOPLEFT", sx, y - 10); sq:SetSize(10, 18)
        if g[M.rank] == 1 and (g[M.value] or 0) > 0 and not g.left then
            local dot = Tex(GOLD, "OVERLAY")
            dot:SetPoint("TOPLEFT", sx + 2, y - 31); dot:SetSize(6, 6)
        end
    end
    if n > 0 then
        local cap = FS(FS_SMALL - 1, T.muted, "RIGHT")
        cap:SetPoint("TOPLEFT", PAD, y - 40); cap:SetWidth(W - 2 * PAD)
        cap:SetText(format("last %d games  -  %sgold dot|r = %s", n, Hex(GOLD), TOPW))
    end
    y = y - 58

    -- your PvP rank and this week (left), today's games (right)
    local rk = BG.RankInfo()
    local today = BG.Today(all)
    if rk or today.games > 0 then
        local x = PAD
        if rk then
            if rk.number and rk.number > 0 then
                local badge = Icon(format("Interface\\PvPRankBadges\\PvPRank%02d", rk.number), 16)
                badge:SetTexCoord(0, 1, 0, 1)
                badge:SetPoint("TOPLEFT", x, y - 1)
                x = x + 20
            end
            local f = FS(FS_SMALL + 1, GOLD)
            f:SetPoint("TOPLEFT", x, y - 3)
            f:SetText(rk.name and (rk.number and rk.number > 0 and format("Rank %d %s", rk.number, rk.name) or rk.name) or "No PvP rank yet")
            x = x + f:GetStringWidth() + 10
            if rk.progress then
                local bw = 120
                local back = Tex({ 1, 1, 1, 0.08 }, "BORDER")
                back:SetPoint("TOPLEFT", x, y - 5); back:SetSize(bw, 8)
                local fill = Tex({ GOLD[1], GOLD[2], GOLD[3], 0.8 }, "ARTWORK")
                fill:SetPoint("TOPLEFT", x, y - 5); fill:SetSize(max(1, bw * rk.progress), 8)
                local p = FS(FS_SMALL, T.muted)
                p:SetPoint("TOPLEFT", x + bw + 6, y - 3)
                p:SetText(format("%d%% to rank %d", floor(rk.progress * 100), (rk.number or 0) + 1))
                x = x + bw + 6 + p:GetStringWidth() + 10
            end
            if rk.weekHonor or rk.weekHK then
                local wk = FS(FS_SMALL, T.muted)
                wk:SetPoint("TOPLEFT", x, y - 3)
                wk:SetText(format("this week: %s honor, %s HKs", rk.weekHonor and Big(rk.weekHonor) or "?", rk.weekHK and Big(rk.weekHK) or "?"))
            end
        end
        if today.games > 0 then
            local f = FS(FS_SMALL + 1, T.text, "RIGHT")
            f:SetPoint("TOPLEFT", PAD, y - 3); f:SetWidth(W - 2 * PAD)
            f:SetText(format("Today: %s%d won|r - %s%d lost|r - %s%s honor|r", Hex(T.positive), today.wins, Hex(T.negative), today.lost,
                Hex(GOLD), today.honorKnown and Big(today.honor) or "?"))
        end
        y = y - 26
    end

    -- switches: Damage | Healing, then All | each battleground you've played
    Chip(PAD, y, 80, "Damage", not HEAL, function() ns.db.bgView = "dmg"; BG.Refresh() end)
    Chip(PAD + 84, y, 80, "Healing", HEAL, function() ns.db.bgView = "heal"; BG.Refresh() end)
    local mapsSeen, seen = {}, {}
    for _, g in ipairs(all) do if g.map and not seen[g.map] then seen[g.map] = true; mapsSeen[#mapsSeen + 1] = g.map end end
    table.sort(mapsSeen)
    local cx = W - PAD
    local chips = { { "All", nil } }
    for _, m in ipairs(mapsSeen) do chips[#chips + 1] = { m, m } end
    for k = #chips, 1, -1 do
        local c = chips[k]
        local cw = c[2] and 118 or 44
        cx = cx - cw
        Chip(cx, y, cw, c[2] and c[1]:gsub("^The ", "") or c[1], filter == c[2], function() ns.db.bgFilter = c[2]; BG.Refresh() end,
            c[2] and MarkIcon(c[2]) or nil)
        cx = cx - 4
    end
    y = y - 34

    if #h == 0 then
        local f = FS(FS_SMALL + 1, T.muted)
        f:SetPoint("TOPLEFT", PAD, y)
        f:SetText("Play a battleground: FLAG saves the final scoreboard when it ends.")
        return y - 30
    end

    -- four tiles
    local winPct = t.finished > 0 and (t.wins / t.finished * 100) or nil
    local topPct = t.finished > 0 and (t.top / t.finished * 100) or nil
    local gap = 10
    local tw, th = floor((W - 2 * PAD - 3 * gap) / 4), 72
    local tiles = {
        { "WIN RATE", winPct, function(x) return format("%d%%", floor(x + 0.5)) end,
          format("%d of %d finished", t.wins, t.finished), (winPct or 0) >= 50 and T.positive or T.negative },
        { HEAL and "TOP HEALER" or "TOP DAMAGE", t.top, function(x) return tostring(floor(x + 0.5)) end,
          topPct and format("%d%% of the games", floor(topPct + 0.5)) or "no finished games", GOLD },
        { HEAL and "HEALING PLACE" or "DAMAGE PLACE", t.rankN > 0 and (t.rankSum / t.rankN) or nil, function(x) return format("%.1f", x) end,
          "average, on your team", T.accent },
        { HEAL and "HEALING / MIN" or "DAMAGE / MIN", t.minutes > 0 and (t.healSum / t.minutes) or nil, function(x) return Big(x) end,
          Big(t.healSum / max(1, t.games)) .. " per game", HEAL and T.positive or T.negative },
    }
    for k, tile in ipairs(tiles) do
        local x = PAD + (k - 1) * (tw + gap)
        Box(x, y, tw, th, { T.panel[1], T.panel[2], T.panel[3], 0.92 }, { T.border[1], T.border[2], T.border[3], 1 })
        local glow = Tex({ tile[5][1], tile[5][2], tile[5][3], 0.10 }, "BORDER")
        glow:SetPoint("TOPLEFT", x + 1, y - 1); glow:SetSize(tw - 2, th / 2)
        local strip = Tex(tile[5], "ARTWORK")
        strip:SetPoint("TOPLEFT", x + 1, y - 1); strip:SetSize(tw - 2, 2)
        local label = FS(FS_SMALL - 1, T.muted, "CENTER")
        label:SetPoint("TOPLEFT", x, y - 10); label:SetWidth(tw); label:SetText(tile[1])
        local value = FS(26, tile[5], "CENTER", "OUTLINE")
        value:SetPoint("TOPLEFT", x, y - 26); value:SetWidth(tw)
        if tile[2] then CountUp(value, tile[2], tile[3]) else value:SetText("-") end
        local sub = FS(FS_SMALL - 1, T.muted, "CENTER")
        sub:SetPoint("TOPLEFT", x, y - 56); sub:SetWidth(tw); sub:SetText(tile[4])
    end
    y = y - th - 14

    -- best game
    if t.best then
        local b = t.best
        Box(PAD, y, W - 2 * PAD, 30, { GOLD[1], GOLD[2], GOLD[3], 0.07 }, { GOLD[1], GOLD[2], GOLD[3], 0.45 })
        local ic = Icon(MarkIcon(b.map), 22)
        ic:SetPoint("TOPLEFT", PAD + 5, y - 4)
        local f = FS(FS_SMALL + 1, T.text)
        f:SetPoint("TOPLEFT", PAD + 34, y - 9)
        f:SetText(format("%sBEST GAME|r    %s%s|r %s  -  %s  -  %s%s", Hex(GOLD), Hex(GOLD), Big(b[M.value]), WORD, b.map or "?",
            date("%d %b", b.t), (b[M.rank] == 1 and not b.left) and format("  -  %s%s|r", Hex(GOLD), TOPW) or ""))
        y = y - 44
    end

    -- per battleground (all view): click a row to see just that battleground
    if not filter then
        y = Section(y, "By battleground")
        local maps = {}
        for mname, list in pairs(t.maps) do maps[#maps + 1] = { name = mname, t = BG.Totals(list, mode) } end
        table.sort(maps, function(a, b) return a.t.games > b.t.games end)
        local cols = Cols({ { "", 0, 22, "LEFT" }, { "Battleground", 26, 146, "LEFT" }, { "Games", 176, 44, "RIGHT" }, { "Won", 224, 38, "RIGHT" },
            { "Win %", 266, 44, "RIGHT" }, { HEAL and "Top healer" or "Top damage", 314, 70, "RIGHT" }, { "Avg place", 388, 58, "RIGHT" },
            { "Honor / game", 450, 52, "RIGHT" }, { HEAL and "Heal / game" or "Dmg / game", 506, BASE_INNER - 506, "RIGHT" } })
        y = Header(y, cols)
        for k, m in ipairs(maps) do
            local mt = m.t
            if k % 2 == 1 then Stripe(y) end
            local wp = mt.finished > 0 and floor(mt.wins / mt.finished * 100 + 0.5) or nil
            local ic = Icon(MarkIcon(m.name), 18)
            ic:SetPoint("TOPLEFT", PAD, y - 2)
            Cell(y, cols[2], m.name)
            Cell(y, cols[3], tostring(mt.games))
            Cell(y, cols[4], tostring(mt.wins), T.positive)
            Cell(y, cols[5], wp and (wp .. "%") or "-", wp and (wp >= 50 and T.positive or T.negative) or T.muted)
            Cell(y, cols[6], tostring(mt.top), mt.top > 0 and GOLD or T.muted)
            Cell(y, cols[7], mt.rankN > 0 and format("%.1f", mt.rankSum / mt.rankN) or "-")
            Cell(y, cols[8], mt.honorN > 0 and tostring(floor(mt.honorSum / mt.honorN + 0.5)) or "?", mt.honorN > 0 and GOLD or T.muted)
            Cell(y, cols[9], Big(mt.healSum / max(1, mt.games)))
            HoverRow(PAD - 6, y, W - 2 * PAD + 12, ROW_H, { m.name,
                { "Games", format("%d (%d finished)", mt.games, mt.finished) }, { "Won / lost", format("%d / %d", mt.wins, mt.finished - mt.wins) },
                { HEAL and "Top healer" or "Top damage", tostring(mt.top) }, { (HEAL and "Healing" or "Damage") .. " per minute", mt.minutes > 0 and Big(mt.healSum / mt.minutes) or "?" },
                { "Best " .. WORD, mt.best and Big(mt.best[M.value]) or "?" },
                { "Honor", mt.honorN > 0 and format("%d in all, %d per game", mt.honorSum, floor(mt.honorSum / mt.honorN + 0.5)) or "not saved yet" }, "Click to see only " .. m.name .. "." },
                function() ns.db.bgFilter = m.name; BG.Refresh() end)
            y = y - ROW_H
        end
        y = y - 10
    end

    -- last games, newest first
    y = Section(y, filter and ("Your games in " .. filter) or "Last games")
    -- the wide Battlegrounds tab has room for HKs, objectives and reputation too
    local WIDE = W >= 800
    local spec = WIDE and {
        { "when", "When", 0, 62, "LEFT" }, { "icon", "", 64, 14, "LEFT" }, { "map", "Battleground", 80, 80, "LEFT" }, { "result", "Result", 162, 38, "LEFT" },
        { "value", HEAL and "Healing" or "Damage", 204, 66, "RIGHT" }, { "place", "Place", 272, 48, "RIGHT" }, { "kb", "KB", 322, 18, "RIGHT" },
        { "deaths", "Deaths", 342, 30, "RIGHT" }, { "hk", "HKs", 374, 26, "RIGHT" }, { "honor", "Honor", 402, 32, "RIGHT" },
        { "obj", "Objectives", 438, 48, "RIGHT" }, { "rep", "Rep.", 488, 36, "RIGHT" }, { "len", "Length", 526, BASE_INNER - 526, "RIGHT" },
    } or {
        { "when", "When", 0, 80, "LEFT" }, { "icon", "", 82, 18, "LEFT" }, { "map", "Battleground", 102, 96, "LEFT" }, { "result", "Result", 202, 46, "LEFT" },
        { "value", HEAL and "Healing" or "Damage", 254, 90, "RIGHT" }, { "place", "Place", 348, 62, "RIGHT" }, { "kb", "KB", 414, 22, "RIGHT" },
        { "deaths", "Deaths", 440, 40, "RIGHT" }, { "honor", "Honor", 484, 40, "RIGHT" }, { "len", "Length", 528, BASE_INNER - 528, "RIGHT" },
    }
    local list = {}
    for i, c in ipairs(spec) do list[i] = { c[2], c[3], c[4], c[5] } end
    local cols, CO = Cols(list), {}
    for i, c in ipairs(spec) do CO[c[1]] = cols[i] end
    y = Header(y, cols)
    local best = (t.best and t.best[M.value]) or 1
    local maxRows = v.maxRows or 12
    for k = #h, max(1, #h - maxRows + 1), -1 do
        local g = h[k]
        if (#h - k) % 2 == 0 then Stripe(y) end
        Cell(y, CO.when, date("%d %b %H:%M", g.t), T.muted)
        local ic = Icon(MarkIcon(g.map), 16)
        ic:SetPoint("TOPLEFT", PAD + CO.icon[2], y - 3)
        Cell(y, CO.map, g.map or "?")
        local res, rc = "?", T.muted
        if g.left then res, rc = "LEFT", T.muted elseif g.win == true then res, rc = "WON", T.positive elseif g.win == false then res, rc = "LOST", T.negative end
        Pill(PAD + CO.result[2], y, res, rc)
        local gv = g[M.value]
        if gv then
            local frac = max(0.02, min(1, gv / best))
            local hc = CO.value
            local bc = HEAL and T.positive or T.negative
            local bar = Tex({ bc[1], bc[2], bc[3], 0.25 }, "BORDER")
            bar:SetPoint("TOPRIGHT", V.body, "TOPLEFT", PAD + hc[2] + hc[3], y - 4)
            bar:SetHeight(ROW_H - 8)
            Grow(bar, hc[3] * frac)
        end
        Cell(y, CO.value, Big(gv))
        local rk = g[M.rank]
        local top = rk == 1 and (gv or 0) > 0
        Cell(y, CO.place, rk and format("%s of %s", BG.Ordinal(rk), g[M.count] or "?") or "?", top and GOLD or T.text)
        Cell(y, CO.kb, tostring(g.kb or "?"))
        Cell(y, CO.deaths, tostring(g.deaths or "?"))
        if CO.hk then Cell(y, CO.hk, tostring(g.hk or "?"), g.hk and T.text or T.muted) end
        Cell(y, CO.honor, g.honor and tostring(g.honor) or "?", g.honor and GOLD or T.muted)
        if CO.obj then
            local parts = {}
            for _, st in ipairs(g.stats or {}) do if st[2] > 0 then parts[#parts + 1] = format("%s %d", BG.Short(st[1]), st[2]) end end
            Cell(y, CO.obj, #parts > 0 and table.concat(parts, " ") or (g.stats and "-" or "?"), #parts > 0 and T.accent or T.muted)
        end
        if CO.rep then
            local sum = 0
            for _, r in ipairs(g.rep or {}) do sum = sum + r[2] end
            Cell(y, CO.rep, g.rep and (sum > 0 and ("+" .. Big(sum)) or "-") or "?", sum > 0 and T.positive or T.muted)
        end
        Cell(y, CO.len, g.dur and g.dur > 0 and format("%d:%02d", floor(g.dur / 60), g.dur % 60) or "?", T.muted)
        local objLine, repLine = {}, {}
        for _, st in ipairs(g.stats or {}) do objLine[#objLine + 1] = format("%s %d", st[1], st[2]) end
        for _, r in ipairs(g.rep or {}) do repLine[#repLine + 1] = format("%s +%s", r[1], Big(r[2])) end
        HoverRow(PAD - 6, y, W - 2 * PAD + 12, ROW_H, { format("%s  -  %s", g.map or "?", date("%d %b %Y %H:%M", g.t)),
            { "Result", g.left and "left early" or (g.win and "won") or (g.win == false and "lost") or "?" },
            { "Healing", Big(g.heal) }, { "Damage", Big(g.dmg) },
            { "Healing place", g.teamRank and format("%s of %s healers on your team, %s of %s in the game", BG.Ordinal(g.teamRank), g.teamHealers or "?", BG.Ordinal(g.allRank), g.players or "?") or "?" },
            { "Damage place", g.dmgTeamRank and format("%s of %s on your team, %s of %s in the game", BG.Ordinal(g.dmgTeamRank), g.teamDamagers or "?", BG.Ordinal(g.dmgAllRank), g.players or "?") or "not saved for this game" },
            { "Killing blows / deaths", format("%s / %s", g.kb or "?", g.deaths or "?") },
            { "Honorable kills / honor", format("%s / %s", g.hk or "?", g.honor or "?") },
            { "Objectives", #objLine > 0 and table.concat(objLine, ", ") or "not saved for this game" },
            { "Reputation", #repLine > 0 and table.concat(repLine, ", ") or (g.rep and "none" or "not saved for this game") } })
        y = y - ROW_H
    end
    if #h > maxRows then
        local more = FS(FS_SMALL - 1, T.muted)
        more:SetPoint("TOPLEFT", PAD, y - 2)
        more:SetText(format("+ %d older game%s", #h - maxRows, #h - maxRows == 1 and "" or "s"))
        y = y - 16
    end
    local foot = FS(FS_SMALL - 1, T.muted)
    foot:SetPoint("TOPLEFT", PAD, y - 6)
    foot:SetText(format("From the game's own scoreboard. Place = your %s among your team's %s. Hover a game for all of it.",
        WORD, HEAL and "healers" or "damage dealers"))
    return y - 26
end

-- ---------------------------------------------------------------------
--  The window (/flag bg)
-- ---------------------------------------------------------------------
local win, winView
local function Build()
    if win then return end
    win = CreateFrame("Frame", "FLAGBattlegrounds", UIParent, BT)
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    win:SetBackdropColor(T.background[1], T.background[2], T.background[3], 0.97)
    win:SetBackdropBorderColor(unpack(T.border))
    if ns.Theme then ns.Theme.Register(win, { title = "Battlegrounds", open = true, clearBackdrop = true }) end
    win:SetSize(W, 140)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    tinsert(UISpecialFrames, "FLAGBattlegrounds")
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetFrameLevel(win:GetFrameLevel() + 30)
    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", 0, -14)
    body:SetSize(W, 10)
    winView = NewView(body, win)
    winView.W = W
    win:Hide()
end

local function DrawWindow(animate)
    if not (win and win:IsShown()) then return end
    local themed = ns.ThemeKit and ns.ThemeKit.Current and ns.ThemeKit.Current() ~= "clean"
    winView.top = themed and -18 or -6
    winView.showTitle = not themed
    winView.animate = animate
    local y = Draw(winView)
    winView.body:SetHeight(-y)
    win:SetHeight(14 - y + 8)
    StartAnim(winView)
end

-- ---------------------------------------------------------------------
--  The tab in FLAG's main window (scrolls when the window is short)
-- ---------------------------------------------------------------------
local tabView, tabScroll, tabPage
local function BuildTab()
    if tabView or not (ns.UI and ns.UI.NewPage) then return end
    tabPage = ns.UI.NewPage(11)
    tabScroll = CreateFrame("ScrollFrame", nil, tabPage, "UIPanelScrollFrameTemplate")
    tabScroll:SetPoint("TOPLEFT", 0, -6)
    tabScroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local body = CreateFrame("Frame", nil, tabScroll)
    body:SetSize(W, 10)
    tabScroll:SetScrollChild(body)
    tabView = NewView(body, tabPage)
    tabView.top, tabView.showTitle = -4, true
    -- FLAG refreshes its window often (bags, item info, live prices). The board
    -- only redraws when something on it changed, and counts up only when the
    -- tab is opened - not on every refresh (players saw it replay in battlegrounds).
    local opened, lastSig = true, nil
    tabPage:HookScript("OnShow", function() opened = true end)
    function tabPage:Refresh()
        -- the whole width of the tab (never narrower than the 600 px board)
        local pw = tabScroll:GetWidth()
        local w = max(600, floor((type(pw) == "number" and pw > 0) and pw or 600))
        local h = History()
        local last = h[#h]
        local sig = table.concat({ w, #h, last and last.t or 0, last and (last.honor or -1) or 0, last and (last.win == nil and "?" or tostring(last.win)) or "",
            tostring(ns.db.bgFilter), tostring(ns.db.bgView), Effects() }, "|")
        if sig == lastSig and not opened then return end
        lastSig = sig
        tabView.animate = opened
        opened = false
        tabView.W = w
        body:SetWidth(w)
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", 0, 0)
        local y = Draw(tabView)
        body:SetHeight(-y)
        StartAnim(tabView)
    end
end

function BG.Refresh()
    DrawWindow(false)
    if tabPage and tabPage:IsShown() and tabPage.Refresh then
        tabView.animate = false
        local y = Draw(tabView)
        tabView.body:SetHeight(-y)
    end
end

function BG.Toggle()
    Build()
    if win:IsShown() then win:Hide() else win:Show(); DrawWindow(true) end
end
BuildTab()
-- (tests) draw the tab's board at a given width
function BG._TestDraw(w)
    if not tabView then return nil end
    tabView.W, tabView.animate = w, false
    return Draw(tabView)
end

-- ---------------------------------------------------------------------
--  Start
-- ---------------------------------------------------------------------
ns.On("READY", function()
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "UPDATE_BATTLEFIELD_SCORE", "PVP_MATCH_COMPLETE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(_, event)
        local ok, err
        if event == "UPDATE_BATTLEFIELD_SCORE" or event == "PVP_MATCH_COMPLETE" then
            if event == "PVP_MATCH_COMPLETE" and RequestBattlefieldScoreData then pcall(RequestBattlefieldScoreData) end
            ok, err = pcall(OnScore)
        else
            ok, err = pcall(OnZone)
        end
        if not ok and ns.ReportError then ns.ReportError("Battlegrounds", err) end
    end)
end)

-- =====================================================================
--  Entry timer: how long you have left to click Enter on the "Your
--  Battleground is ready!" window before the queue is lost. A small bar
--  of our own just above the game's window (never touches its buttons).
-- =====================================================================
do
    local bar = CreateFrame("Frame", "FLAG_BGEntryTimer", UIParent, BT)
    bar:SetSize(250, 34)
    bar:SetFrameStrata("DIALOG")
    bar:EnableMouse(false)
    if bar.SetBackdrop then
        bar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        bar:SetBackdropColor(0.05, 0.04, 0.03, 0.9)
        bar:SetBackdropBorderColor(0.85, 0.65, 0.2, 1)
    end
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1); bar.fill:SetHeight(4)
    bar.fill:SetColorTexture(0.3, 0.85, 0.35, 1)
    bar.text = bar:CreateFontString(nil, "OVERLAY")
    bar.text:SetFont(C.font or STANDARD_TEXT_FONT, 15, "OUTLINE")
    bar.text:SetPoint("CENTER", 0, 2)
    bar:Hide()

    local slot, total, warned
    local function Left()
        if not (slot and GetBattlefieldPortExpiration) then return nil end
        local ok, v = pcall(GetBattlefieldPortExpiration, slot)
        if ok and type(v) == "number" and not Secret(v) then return v end
    end
    local function Host()
        local d = _G.PVPReadyDialog
        if d and d.IsShown and d:IsShown() then return d end
        for i = 1, 4 do
            local p = _G["StaticPopup" .. i]
            if p and p:IsShown() and p.which == "CONFIRM_BATTLEFIELD_ENTRY" then return p end
        end
    end
    local function Place()
        bar:ClearAllPoints()
        local h = Host()
        if h then bar:SetPoint("BOTTOM", h, "TOP", 0, 6) else bar:SetPoint("TOP", UIParent, "TOP", 0, -140) end
    end
    local function Check()
        slot = nil
        if not (GetMaxBattlefieldID and GetBattlefieldStatus) then bar:Hide(); return end
        for i = 1, GetMaxBattlefieldID() do
            local ok, status = pcall(GetBattlefieldStatus, i)
            if ok and status == "confirm" then slot = i; break end
        end
        if not slot then bar:Hide(); total, warned = nil, nil; return end
        local left = Left()
        if not left or left <= 0 then bar:Hide(); return end
        if not total or left > total then total = left end
        Place()
        bar:Show()
    end
    bar:SetScript("OnUpdate", function(self)
        local left = Left()
        if not left or left <= 0 then self:Hide(); return end
        local m, sec = floor(left / 60), floor(left % 60)
        local col = left <= 20 and "|cffff4040" or left <= 45 and "|cffffc840" or "|cff4cd964"
        self.text:SetText(format("Enter within %s%d:%02d|r", col, m, sec))
        local frac = total and total > 0 and min(1, left / total) or 1
        self.fill:SetWidth(max(1, (self:GetWidth() - 2) * frac))
        if left <= 20 then self.fill:SetColorTexture(0.95, 0.25, 0.2, 1)
        elseif left <= 45 then self.fill:SetColorTexture(1, 0.78, 0.25, 1)
        else self.fill:SetColorTexture(0.3, 0.85, 0.35, 1) end
        if left <= 15 and not warned then
            warned = true
            pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
        end
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function()
        local ok, err = pcall(Check)
        if not ok and ns.ReportError then ns.ReportError("Battlegrounds", err) end
        -- the game's window can appear a moment later: place the bar again
        C_Timer.After(0.3, function() if bar:IsShown() then pcall(Place) end end)
    end)
end
