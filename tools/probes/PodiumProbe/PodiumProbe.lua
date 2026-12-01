-- =====================================================================
--  Podium Probe - tiny test addon (not for release)
--  Does NOTHING in the background. Type /pp during a fight: it reads the
--  game's built-in damage meter once and saves a few lines saying whether
--  the numbers are hidden during combat and whether a label / bar can
--  still display them. /reload afterwards to save the result.
-- =====================================================================
local function Print(m) DEFAULT_CHAT_FRAME:AddMessage("|cffffc840Podium Probe:|r " .. tostring(m)) end

local function IsSecret(v)
    if not issecretvalue then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s or false
end

local testText = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
testText:Hide()
local testBar = CreateFrame("StatusBar", nil, UIParent)
testBar:SetMinMaxValues(0, 1)
testBar:Hide()

local function Check(lines, label, x)
    local okText = pcall(testText.SetText, testText, x)
    local okBar = pcall(testBar.SetValue, testBar, x)
    local okMath = pcall(function() return x + 1 end)
    local okCompare = pcall(function() return x > 0 end)
    lines[#lines + 1] = string.format("%s: type=%s secret=%s showText=%s showBar=%s math=%s compare=%s",
        label, type(x), tostring(IsSecret(x)), tostring(okText), tostring(okBar), tostring(okMath), tostring(okCompare))
end

local function Test()
    local lines = { "inCombat=" .. tostring(InCombatLockdown()) }
    local DM, ST, MT = C_DamageMeter, Enum and Enum.DamageMeterSessionType, Enum and Enum.DamageMeterType
    if not (DM and DM.GetCombatSessionFromType and ST and MT) then
        lines[#lines + 1] = "no C_DamageMeter"
    else
        for _, meter in ipairs({ "DamageDone", "DamageTaken", "HealingDone", "Interrupts" }) do
            local ok, session = pcall(DM.GetCombatSessionFromType, ST.Current, MT[meter])
            if not ok then
                lines[#lines + 1] = meter .. ": ERR " .. tostring(session)
            elseif type(session) ~= "table" or IsSecret(session) then
                lines[#lines + 1] = meter .. ": session " .. (IsSecret(session) and "SECRET" or type(session))
            else
                local src = type(session.combatSources) == "table" and not IsSecret(session.combatSources)
                    and select(2, next(session.combatSources))
                if src then
                    Check(lines, meter .. ".totalAmount", src.totalAmount)
                    Check(lines, meter .. ".amountPerSecond", src.amountPerSecond)
                    Check(lines, meter .. ".name", src.name)
                else
                    lines[#lines + 1] = meter .. ": no sources yet"
                end
            end
        end
    end
    PodiumProbeDB = { v3 = true, result = lines, time = time() }   -- replaces everything saved before
    Print((InCombatLockdown() and "checked IN combat" or "checked out of combat (do it during a fight)")
        .. " - /reload to save.")
end

SLASH_PODIUMPROBE1 = "/pp"
SlashCmdList.PODIUMPROBE = Test

-- clear the old heavy results once (they were already read)
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, _, name)
    if name == "PodiumProbe" then
        if not (PodiumProbeDB and PodiumProbeDB.v3) then PodiumProbeDB = { v3 = true } end
        self:UnregisterAllEvents()
    end
end)
