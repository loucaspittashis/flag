-- =====================================================================
--  FLAG - BugReport.lua
--  "Report a bug": FLAG keeps a short log of its own errors (and of
--  actions the game blocked), and /flag bug opens a window with a report
--  ready to copy: what you write about what happened, plus the facts a fix
--  needs - versions, your class / level / spec, the settings that matter,
--  and the last errors with where they came from. Paste it into a GitHub
--  issue or a CurseForge comment.
--
--  Addons can't send anything over the internet, so nothing leaves your
--  computer unless you paste it somewhere yourself. The report never has
--  your character's name, realm, guild or gold.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local format, floor = string.format, math.floor
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FS = C.fontSize or {}
local SMALL = FS.small or 11

local Bug = {}
ns.BugReport = Bug
local ISSUES_URL = "https://github.com/loucaspittashis/flag/issues/new"
local KEEP = 20

-- ---------------------------------------------------------------------
--  The error log (ns.db.errorLog, newest first; the same error counts up)
-- ---------------------------------------------------------------------
local function Log()
    if not ns.db then return nil end
    ns.db.errorLog = ns.db.errorLog or {}
    return ns.db.errorLog
end

-- strip things that say who you are: your name and realm
local function Clean(s)
    s = tostring(s or "")
    local me = UnitName and UnitName("player")
    local realm = GetRealmName and GetRealmName()
    if me and me ~= "" then s = s:gsub(me:gsub("%p", "%%%0"), "<you>") end
    if realm and realm ~= "" then s = s:gsub(realm:gsub("%p", "%%%0"), "<realm>") end
    return s
end

function ns.LogError(where, msg, stack)
    local log = Log()
    if not log then return end
    msg = Clean(msg)
    for i, e in ipairs(log) do
        if e.msg == msg and e.where == where then
            e.count, e.last = (e.count or 1) + 1, time()
            if i > 1 then table.remove(log, i); table.insert(log, 1, e) end
            return
        end
    end
    local v = ns.VersionCheck and ns.VersionCheck.MyVersion and ns.VersionCheck.MyVersion()
    table.insert(log, 1, { where = tostring(where or "?"), msg = msg, stack = Clean(stack or ""), first = time(), last = time(),
                           count = 1, version = v })
    while #log > KEEP do table.remove(log) end
end

-- FLAG errors the game itself catches (not inside FLAG's own checks): the
-- game's error handler is kept and still runs; FLAG only notes its own
if geterrorhandler and seterrorhandler then
    local previous = geterrorhandler()
    local busy = false
    seterrorhandler(function(msg, ...)
        if not busy and type(msg) == "string" and (msg:find("AddOns[/\\]FLAG[/\\]") or msg:find("^FLAG[/\\]")) then
            busy = true
            pcall(ns.LogError, "game", msg, debugstack and debugstack(3, 12, 0))
            busy = false
        end
        if previous then return previous(msg, ...) end
    end)
end

-- ---------------------------------------------------------------------
--  The report
-- ---------------------------------------------------------------------
local function AddOnVersion(name)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)) or (IsAddOnLoaded and IsAddOnLoaded(name))
    if not loaded then return nil end
    local ok, v = pcall(get, name, "Version")
    return ok and v or "?"
end

function Bug.Text()
    local out = {}
    local function L(s) out[#out + 1] = s end
    local v = ns.VersionCheck and ns.VersionCheck.MyVersion and ns.VersionCheck.MyVersion() or "?"
    local build, buildNum, buildDate, toc = GetBuildInfo and GetBuildInfo()
    L("---- FLAG bug report ----")
    L(format("FLAG %s  |  game %s (%s, toc %s)  |  %s", v, tostring(build), tostring(buildNum), tostring(toc), GetLocale and GetLocale() or "?"))
    local others = {}
    for _, a in ipairs({ "TalentCompass", "FLAGDungeons", "ForeverDungeonJournal", "Questie", "Baganator", "Bagnon", "BetterBags", "AdiBags", "ArkInventory", "ElvUI" }) do
        local av = AddOnVersion(a)
        if av then others[#others + 1] = a .. " " .. av end
    end
    if #others > 0 then L("Also running: " .. table.concat(others, ", ")) end
    local _, class = UnitClass("player")
    local race = UnitRace and select(2, UnitRace("player"))
    local spec = ns.UpgradeSpec and select(2, ns.UpgradeSpec())
    L(format("Character: level %s %s %s, %s%s", tostring(UnitLevel("player")), tostring(race), tostring(class),
        tostring(UnitFactionGroup and UnitFactionGroup("player")), spec and (", spec " .. spec) or ""))
    local inside, kind = false, nil
    if IsInInstance then inside, kind = IsInInstance() end
    L(format("Where: %s%s", inside and ("in an instance (" .. tostring(kind) .. ")") or "out in the world",
        ns.atAH and ", at the auction house" or ""))
    local db = ns.db or {}
    L(format("Settings: theme %s, effects %s, FLAG Bags %s, bold markers %s, badges %s, tooltips %s",
        tostring(db.theme or "clean"), tostring(db.effects or "subtle"),
        tostring(ns.Bags and ns.Bags.WantOn and ns.Bags.WantOn() or false), tostring(db.boldMarkers or false),
        tostring(db.showBadges ~= false), tostring(db.showTooltip ~= false)))
    local log = Log() or {}
    L("")
    if #log == 0 then
        L("FLAG errors: none logged.")
    else
        L(format("FLAG errors (newest first, %d):", #log))
        for i, e in ipairs(log) do
            if i > 8 then L(format("... and %d older", #log - 8)); break end
            L(format("%d) [%s] %s x%d (%s%s)", i, e.where or "?", date("%d %b %H:%M", e.last or e.first or 0), e.count or 1,
                e.version and ("FLAG " .. e.version) or "version ?", ""))
            L("   " .. (e.msg or "?"))
            local n = 0
            for line in tostring(e.stack or ""):gmatch("[^\n]+") do
                if line:find("FLAG") then
                    n = n + 1
                    if n > 4 then break end
                    L("     " .. line:gsub("^%s+", ""))
                end
            end
        end
    end
    local blocked = db.blockedLog or {}
    if #blocked > 0 then
        L("")
        L("Blocked by the game (newest first):")
        for i, b in ipairs(blocked) do
            if i > 3 then break end
            L(format("%d) %s  %s", i, date("%d %b %H:%M", b.time or 0), Clean(b.msg)))
            if b.tainted then L("   tainted: " .. Clean(b.tainted):sub(1, 300)) end
        end
    end
    L("---- end of report ----")
    return table.concat(out, "\n")
end

-- ---------------------------------------------------------------------
--  The window
-- ---------------------------------------------------------------------
local win
local PROMPT = "What happened? What did you do just before? (write here, then copy everything below too)"

local function Build()
    if win then return end
    win = CreateFrame("Frame", "FLAGBugReport", UIParent, BT)
    win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    win:SetBackdropColor(T.background[1], T.background[2], T.background[3], 0.97)
    win:SetBackdropBorderColor(unpack(T.border))
    if ns.Theme then ns.Theme.Register(win, { title = "Report a bug", open = true, clearBackdrop = true }) end
    win:SetSize(560, 470)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetPoint("CENTER", 0, 40)
    tinsert(UISpecialFrames, "FLAGBugReport")
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetSize(24, 24); close:SetPoint("TOPRIGHT", -4, -4)

    local intro = win:CreateFontString(nil, "OVERLAY")
    intro:SetFont(C.font, SMALL + 1, "")
    intro:SetTextColor(unpack(T.text))
    intro:SetPoint("TOPLEFT", 18, -22); intro:SetPoint("RIGHT", -18, 0)
    intro:SetJustifyH("LEFT"); intro:SetWordWrap(true)
    intro:SetText("Write what happened at the top, then click |cffffc840Copy all|r, press |cffffc840Ctrl+C|r and paste it into a new issue on GitHub (address below) or a comment on FLAG's CurseForge page. Your character's name and realm are left out.")

    -- the report box (scrolls)
    local box = CreateFrame("Frame", nil, win, BT)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 0.95)
    box:SetBackdropBorderColor(unpack(T.border))
    box:SetPoint("TOPLEFT", 16, -64); box:SetPoint("BOTTOMRIGHT", -16, 96)
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(C.font, SMALL, "")
    edit:SetTextColor(unpack(T.text))
    edit:SetWidth(480)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnTextChanged", function(self) scroll:UpdateScrollChildRect() end)
    scroll:SetScrollChild(edit)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() edit:SetFocus() end)
    win.edit = edit

    -- the GitHub address, ready to copy
    local urlLabel = win:CreateFontString(nil, "OVERLAY")
    urlLabel:SetFont(C.font, SMALL, "")
    urlLabel:SetTextColor(unpack(T.muted))
    urlLabel:SetPoint("BOTTOMLEFT", 18, 72)
    urlLabel:SetText("New issue on GitHub (click, Ctrl+C, paste in your browser):")
    local url = CreateFrame("EditBox", nil, win, BT)
    url:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    url:SetBackdropColor(T.panel[1], T.panel[2], T.panel[3], 0.95)
    url:SetBackdropBorderColor(unpack(T.border))
    url:SetPoint("BOTTOMLEFT", 16, 46); url:SetPoint("BOTTOMRIGHT", -16, 46); url:SetHeight(22)
    url:SetAutoFocus(false)
    url:SetFont(C.font, SMALL, "")
    url:SetTextColor(unpack(T.accent))
    url:SetTextInsets(6, 6, 0, 0)
    url:SetText(ISSUES_URL)
    url:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    url:SetScript("OnTextChanged", function(self, user) if user then self:SetText(ISSUES_URL); self:HighlightText() end end)
    url:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local function Btn(label, x, w, onClick)
        local b = (ns.UI and ns.UI.Button) and ns.UI.Button(win, label, w, 26, "ghost", onClick)
        if not b then
            b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
            b:SetSize(w, 26); b:SetText(label); b:SetScript("OnClick", onClick)
        end
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", x, 12)
        return b
    end
    Btn("Copy all", 16, 110, function() edit:SetFocus(); edit:HighlightText() ; ns.Print("Report selected - press Ctrl+C to copy it.") end)
    Btn("Refresh", 132, 90, function() Bug.Fill(true) end)
    win.clear = Btn("Clear errors", 228, 110, function()
        if ns.db then ns.db.errorLog = {}; ns.db.blockedLog = {} end
        Bug.Fill(true)
        ns.Print("FLAG's error log is cleared.")
    end)
    win:Hide()
end

function Bug.Fill(keepNote)
    if not win then return end
    local note = PROMPT
    if keepNote then
        local cur = win.edit:GetText() or ""
        local mine = cur:match("^(.-)\n*%-%-%-%- FLAG bug report")
        if mine and mine ~= "" then note = mine end
    end
    win.edit:SetText(note .. "\n\n\n" .. Bug.Text())
    win.edit:SetCursorPosition(0)
end

function Bug.Toggle()
    Build()
    if win:IsShown() then win:Hide() else win:Show(); Bug.Fill(false) end
end
