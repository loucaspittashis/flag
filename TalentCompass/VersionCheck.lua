-- =====================================================================
--  VersionCheck.lua - "a newer version is out" (same file in FLAG,
--  FLAG Talent Compass and FLAG Dungeons & Attunements)
--
--  Addons can't go online, so each copy tells the others in your guild,
--  party or raid which version it is (silent addon messages, one shared
--  prefix for all three addons). Seeing a newer one = one chat line per
--  session. FLAG's hourly price file also carries the newest versions, so
--  hourly-helper users hear about updates even with nobody else online.
-- =====================================================================
local ADDON, ns = ...
local format, floor = string.format, math.floor

local PREFIX = "FLAGVER"
local NAMES = { FLAG = "FLAG", TalentCompass = "FLAG Talent Compass", FLAGDungeons = "FLAG Dungeons & Attunements" }
local NAME = NAMES[ADDON] or ADDON

local VC = {}
ns.VersionCheck = VC

-- "1.9.8" -> { 1, 9, 8 }; anything else (dev builds, "?") -> nil
local function Parse(v)
    if type(v) ~= "string" then return nil end
    local a, b, c = v:match("^(%d+)%.(%d+)%.?(%d*)$")
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c) or 0 }
end
-- true when version a is newer than b
local function Newer(a, b)
    local x, y = Parse(a), Parse(b)
    if not (x and y) then return false end
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end
VC.Newer = Newer   -- (tests)

-- This copy's version: the toc's (stamped by the release). A copy straight
-- from the source folder says 1.0.0 there; FLAG then uses its newest patch note.
local function MyVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = get and get(ADDON, "Version")
    if ADDON == "FLAG" and (not Parse(v) or v == "1.0.0") and ns.PatchNotes and ns.PatchNotes[1] then
        v = ns.PatchNotes[1].version
    end
    return Parse(v) and v or nil
end
VC.MyVersion = MyVersion

local mine
local told = false              -- one notice per session
local newest                    -- the newest version seen this session

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc840FLAG|r |cff4cd964update:|r " .. msg)
end

-- someone (or the price file) has version v
function VC.Seen(v)
    if not (mine and Newer(v, mine)) then return end
    if newest and not Newer(v, newest) then return end
    newest = v
    if told then return end
    told = true
    Print(format("%s |cffffffff%s|r is available (you have %s). Update it in the CurseForge app.", NAME, v, mine))
    -- and as a banner (ThemeKit.lua), a moment after login so it isn't lost in the loading screen
    if ns.ThemeKit and ns.ThemeKit.Banner and C_Timer and C_Timer.After then
        C_Timer.After(4, function()
            ns.ThemeKit.Banner({ title = NAME .. " " .. v .. " is out",
                text = format("You have %s. Update it in the CurseForge app.", mine),
                icon = "Interface\\Icons\\INV_Misc_Note_01", sound = "alert", duration = 8 })
        end)
    end
end

local sendOK = false
local lastSent = {}             -- [channel] = time: at most one message a minute per channel
local function Send(channel)
    if not (sendOK and mine and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local now = GetTime and GetTime()
    if now and lastSent[channel] and now - lastSent[channel] < 60 then return end
    lastSent[channel] = now
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, format("V1:%s:%s", ADDON, mine), channel)
end
local function SendAll()
    if IsInGuild and IsInGuild() then Send("GUILD") end
    if IsInRaid and IsInRaid() then Send("RAID")
    elseif IsInGroup and IsInGroup() then Send("PARTY") end
end

-- In instances and combat the game can hand addons "secret" values that may
-- not be compared: checked first, before anything looks at them
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
local function OnMessage(prefix, text, channel, sender)
    if Secret(prefix) or Secret(text) or Secret(channel) or Secret(sender) then return end
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    local addon, v = text:match("^V1:([%w]+):([%d%.]+)$")
    if addon ~= ADDON or not v then return end
    if Newer(v, mine) then
        VC.Seen(v)
    elseif mine and Newer(mine, v) and (channel == "GUILD" or channel == "PARTY" or channel == "RAID") then
        Send(channel)   -- they're behind: answer, so they hear about it too
    end
end
VC._OnMessage = OnMessage   -- (tests)

local function Login()
    mine = MyVersion()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        sendOK = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) and true or false
    end
    -- FLAG's price file says which versions are out (hourly helper);
    -- the other two read it through FLAG when it's installed
    local md = ns.MarketData or (_G.ForeverGoldRouter and _G.ForeverGoldRouter.MarketData)
    if md then
        local ok, d = pcall(md)
        if ok and type(d) == "table" and type(d.latest) == "table" then VC.Seen(d.latest[ADDON]) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(20, SendAll) end
end
VC._Login = Login   -- (tests)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        Login()
    elseif event == "GROUP_ROSTER_UPDATE" then
        if C_Timer and C_Timer.After then C_Timer.After(5, SendAll) end
    elseif event == "CHAT_MSG_ADDON" then
        OnMessage(...)
    end
end)
