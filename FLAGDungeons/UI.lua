-- =====================================================================
--  FLAG Dungeons & Attunements - UI.lua
--  One window, three tabs: This dungeon / Dungeons / Attunements.
--  Layout rule: every row is as tall as its wrapped text, every text has a
--  fixed width inside the scroll area, long names are cut with "..." and
--  shown whole in the tooltip - nothing runs past the window's edges.
-- =====================================================================
local ADDON, ns = ...
local format, floor, max, min = string.format, math.floor, math.max, math.min
local unpack = unpack or table.unpack

-- FLAG's colors
local C = {
    bg = { 0.055, 0.062, 0.078, 0.97 }, panel = { 0.090, 0.100, 0.122, 1 }, hover = { 0.130, 0.145, 0.175, 1 },
    border = { 0.180, 0.200, 0.240, 1 }, accent = { 1, 0.78, 0.25, 1 }, text = { 0.92, 0.93, 0.95, 1 },
    muted = { 0.55, 0.58, 0.64, 1 }, positive = { 0.30, 0.85, 0.45, 1 }, info = { 0.35, 0.65, 1, 1 },
    negative = { 0.95, 0.35, 0.33, 1 },
}
ns.colors = C                    -- (Theme.lua changes these for the chosen theme)
local W, H = 440, 580            -- window
local PAD = 14                   -- inner padding
local SCROLLBAR = 18             -- space kept for the scroll bar
local ROW_GAP = 4                -- between rows
local CARD_PAD = 9               -- inside a card row (left / right)
local ICON = 14
local BTN_W = 46                 -- small row buttons ("Mark", "Hide")
-- the scroll area's width, fixed: measuring it on the first show can give 0
local CONTENT_W = W - PAD * 2 - SCROLLBAR

local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local function Font(name, size, flags)
    local f = CreateFont(name)
    f:SetFont(FONT, size, flags or "")
    return f
end
local F = {
    title = Font("FLAGDungeonsFontTitle", 15),
    head = Font("FLAGDungeonsFontHead", 12),
    text = Font("FLAGDungeonsFontText", 13),
    small = Font("FLAGDungeonsFontSmall", 11),
}

local ICONS = {
    done = "Interface\\RAIDFRAME\\ReadyCheck-Ready",
    active = "Interface\\GossipFrame\\ActiveQuestIcon",
    next = "Interface\\GossipFrame\\AvailableQuestIcon",
    box = "Interface\\Buttons\\UI-CheckBox-Up",
    check = "Interface\\Buttons\\UI-CheckBox-Check",
}

local function Tex(parent, layer, c)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    return t
end
local function Backdrop(f, bg, edge)
    if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(unpack(bg))
    f:SetBackdropBorderColor(unpack(edge or C.border))
end
local function Hex(c) return format("|cff%02x%02x%02x", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5)) end

-- A flat button with centered text that never overflows (text is cut)
local function FlatButton(parent, w, h, label, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    Backdrop(b, C.panel)
    b.label = b:CreateFontString(nil, "OVERLAY")
    b.label:SetFontObject(F.small)
    b.label:SetPoint("LEFT", 4, 0); b.label:SetPoint("RIGHT", -4, 0)
    b.label:SetWordWrap(false)
    b.label:SetText(label)
    b.label:SetTextColor(unpack(C.text))
    b:SetScript("OnEnter", function(s) s:SetBackdropColor(unpack(C.hover)) end)
    b:SetScript("OnLeave", function(s) s:SetBackdropColor(unpack(s.selected and C.hover or C.panel)) end)
    b:SetScript("OnClick", onClick)
    -- theme art (ThemeKit.lua); Clean gives the flat look back
    if ns.ThemeKit then
        ns.ThemeKit.AutoButton(b, "ghost", function(s) Backdrop(s, s.selected and C.hover or C.panel, s.selected and C.accent or C.border) end)
    end
    return b
end

-- ---------------------------------------------------------------------
--  Window
-- ---------------------------------------------------------------------
local frame, scroll, content, tabs
local state = { tab = "here", selected = nil, open = {}, showAll = false, moreQuests = {} }

local function SavePos()
    local p, _, rp, x, y = frame:GetPoint()
    ns.db.pos = { p, rp, x, y }
end

local Render  -- forward

local function Build()
    frame = CreateFrame("Frame", "FLAGDungeonsFrame", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    Backdrop(frame, C.bg)
    if ns.ThemeKit then
        ns.ThemeKit.Register(frame, { title = "Dungeons", size = 0.8, open = true, clearBackdrop = true, solid = true })
    end
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(s) s:StopMovingOrSizing(); SavePos() end)
    local pos = ns.db.pos
    if pos then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER", 260, 40) end
    tinsert(UISpecialFrames, "FLAGDungeonsFrame")   -- Escape closes it

    -- title bar
    local bar = Tex(frame, "ARTWORK", C.panel)
    bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(30)
    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(F.title)
    title:SetPoint("LEFT", bar, "LEFT", PAD, 0); title:SetPoint("RIGHT", bar, "RIGHT", -34, 0)
    title:SetJustifyH("LEFT"); title:SetWordWrap(false)
    title:SetText(Hex(C.accent) .. "FLAG|r  Dungeons & Attunements")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("RIGHT", bar, "RIGHT", 2, 0)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- tabs: equal widths across the window
    tabs = {}
    local defs = { { "here", "This dungeon" }, { "list", "Dungeons" }, { "chains", "Attunements" } }
    local tw = floor((W - PAD * 2 - 8) / #defs)
    for i, d in ipairs(defs) do
        local b = FlatButton(frame, tw, 26, d[2], function() state.tab = d[1]; Render() end)
        b.label:SetFontObject(F.head)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * (tw + 4), -40)
        b.key = d[1]
        if ns.ThemeKit then ns.ThemeKit.SetTab(b, true) end
        tabs[#tabs + 1] = b
    end

    -- scroll area
    scroll = CreateFrame("ScrollFrame", "FLAGDungeonsScroll", frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD, -78)
    scroll:SetPoint("BOTTOMRIGHT", -PAD - SCROLLBAR, PAD + 22)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_W, 10)
    scroll:SetScrollChild(content)

    -- footer
    local foot = frame:CreateFontString(nil, "OVERLAY")
    foot:SetFontObject(F.small)
    foot:SetPoint("BOTTOMLEFT", PAD, 8); foot:SetPoint("BOTTOMRIGHT", -PAD, 8)
    foot:SetJustifyH("LEFT"); foot:SetWordWrap(false)
    foot:SetTextColor(unpack(C.muted))
    foot:SetText("Data: Wowhead WoW: Forever guides   -   /fd help")
    frame:Hide()
    -- closing the window inside a dungeon (X, Escape, /fd, minimap): back to the small card
    frame:SetScript("OnHide", function() if ns.BackToCard then ns.BackToCard() end end)
end

-- ---------------------------------------------------------------------
--  Rows (pooled). A row = optional icon, a text that wraps, optional
--  button on the right, optional second line (detail) that wraps.
-- ---------------------------------------------------------------------
local pool, used, y = {}, 0, 0

-- the highest index in a list with holes (table.maxn isn't everywhere)
local function MaxN(t)
    local n = 0
    for k in pairs(t) do if type(k) == "number" and k > n then n = k end end
    return n
end

-- Tooltips go beside the window, on the side with room, at the row's height
local function TipAt(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local sw = UIParent and UIParent:GetRight()
    local fl, fr, ft, ot = frame and frame:GetLeft(), frame and frame:GetRight(), frame and frame:GetTop(), owner:GetTop()
    if not (sw and fl and fr and ft and ot) then GameTooltip:SetOwner(owner, "ANCHOR_RIGHT"); return end
    local dy = ot - ft
    if fr + 320 > sw and fl > 320 then GameTooltip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -4, dy)
    else GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, dy) end
end

local function GetRow()
    used = used + 1
    local r = pool[used]
    if not r then
        r = CreateFrame("Button", nil, content)
        r.bg = Tex(r, "BACKGROUND", C.panel); r.bg:SetAllPoints()
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(ICON, ICON)
        r.text = r:CreateFontString(nil, "OVERLAY"); r.text:SetJustifyH("LEFT"); r.text:SetJustifyV("TOP")
        r.right = r:CreateFontString(nil, "OVERLAY"); r.right:SetJustifyH("RIGHT"); r.right:SetWordWrap(false)
        r.detail = r:CreateFontString(nil, "OVERLAY"); r.detail:SetJustifyH("LEFT"); r.detail:SetJustifyV("TOP")
        r.line = Tex(r, "ARTWORK", C.border); r.line:SetHeight(1)
        r.btn = FlatButton(r, BTN_W, 18, "", nil)
        r:SetScript("OnEnter", function(s)
            if s.hoverable then s.bg:SetColorTexture(unpack(C.hover)); s.bg:Show() end
            if s.tip then
                TipAt(s)
                -- lines may be nil (left out): skip the holes, don't stop at them
                local first = true
                for i = 1, MaxN(s.tip) do
                    local l = s.tip[i]
                    if l then
                        if first then GameTooltip:SetText(l, 1, 1, 1, 1, true) else GameTooltip:AddLine(l, 0.8, 0.82, 0.86, true) end
                        first = false
                    end
                end
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", function(s)
            if s.hoverable then
                if s.keepBg then s.bg:SetColorTexture(unpack(s.keepBg)) else s.bg:Hide() end
            end
            GameTooltip:Hide()
        end)
        pool[used] = r
    end
    r:ClearAllPoints(); r:Show()
    r.icon:Hide(); r.btn:Hide(); r.detail:Hide(); r.line:Hide(); r.right:Hide(); r.bg:Hide()
    r.icon:SetTexCoord(0, 1, 0, 1); r.icon:SetVertexColor(1, 1, 1)
    r.tip, r.hoverable, r.keepBg = nil, false, nil
    r:SetScript("OnClick", nil)
    return r
end

-- opts: text, color, font, indent, icon, iconColor, right (short text on the right),
-- detail (wrapped second line), button {label, onClick}, onClick, tip {lines}, header, gap,
-- bg (a background color that stays), card (a panel box with padding: list entries)
local CARD_BG = { C.panel[1], C.panel[2], C.panel[3], 0.85 }
local function Row(o)
    local r = GetRow()
    local boxed = o.card or o.bg
    local inset = boxed and CARD_PAD or 0
    local width = CONTENT_W - inset          -- room up to the right padding
    local indent = o.indent or 0
    local left = inset + indent + (boxed and 0 or 4)
    if o.icon then
        r.icon:SetTexture(o.icon)
        if o.iconColor then r.icon:SetVertexColor(unpack(o.iconColor)) end
        r.icon:Show()
        left = left + ICON + 7
    end
    local rightW = 0
    if o.button then
        r.btn.label:SetText(o.button.label)
        r.btn:SetScript("OnClick", o.button.onClick)
        local btip = o.button.tip or (o.button.label == "Mark" and "Puts a pin on your map and an arrow on your screen that points there." or nil)
        r.btn:SetScript("OnEnter", function(bs)
            bs:SetBackdropColor(unpack(C.hover))
            if btip then
                TipAt(bs)
                GameTooltip:SetText(o.button.label, 1, 1, 1)
                GameTooltip:AddLine(btip, 0.8, 0.8, 0.8, true)
                GameTooltip:Show()
            end
        end)
        r.btn:SetScript("OnLeave", function(bs)
            bs:SetBackdropColor(unpack(bs.selected and C.hover or C.panel))
            GameTooltip:Hide()
        end)
        r.btn:Show()
        rightW = BTN_W + 8
    end
    if o.right then
        r.right:SetFontObject(F.small)
        r.right:SetText(o.right)
        r.right:SetTextColor(unpack(o.rightColor or C.muted))
        r.right:SetWidth(o.rightWidth or 70)
        r.right:Show()
        rightW = rightW + (o.rightWidth or 70) + 8
    end
    local textW = max(40, width - left - rightW - 4)

    r.text:SetFontObject(o.font or (o.header and F.head) or F.text)
    r.text:SetTextColor(unpack(o.color or (o.header and C.accent) or C.text))
    r.text:SetWidth(textW)
    r.text:SetWordWrap(not o.oneLine)
    r.text:SetText(o.text or "")
    r.text:ClearAllPoints()
    -- headers get air above them (not the first row of the page)
    local top = o.header and (y > 0 and 14 or 4) or (boxed and 8 or 5)
    r.text:SetPoint("TOPLEFT", left, -top)
    local lineH = (o.font == F.small) and 13 or 15
    local h = top + (o.oneLine and lineH or max(r.text:GetStringHeight(), lineH - 2))

    if o.detail and o.detail ~= "" then
        r.detail:SetFontObject(F.small)
        r.detail:SetTextColor(unpack(o.detailColor or C.muted))
        r.detail:SetWidth(textW)
        r.detail:SetWordWrap(true)
        r.detail:SetText(o.detail)
        r.detail:ClearAllPoints()
        r.detail:SetPoint("TOPLEFT", left, -(h + 3))
        r.detail:Show()
        h = h + 3 + r.detail:GetStringHeight()
    end
    h = h + (o.header and 7 or (boxed and 8 or 5))
    -- the button and the right text sit level with the first line
    local mid = top + (lineH - 18) / 2
    if o.icon then r.icon:SetPoint("TOPLEFT", inset + indent + (boxed and 0 or 4), -(top + (lineH - ICON) / 2 - 1)) end
    if o.button then r.btn:SetPoint("TOPRIGHT", -(boxed and CARD_PAD - 3 or 2), -max(1, mid)) end
    if o.right then r.right:SetPoint("TOPRIGHT", -((boxed and CARD_PAD or 2) + (o.button and BTN_W + 8 or 0)), -(top + (lineH - 12) / 2)) end
    if o.header then
        r.line:ClearAllPoints()
        r.line:SetPoint("BOTTOMLEFT", 0, 1); r.line:SetPoint("BOTTOMRIGHT", 0, 1)
        r.line:Show()
    end
    local bg = o.bg or (o.card and CARD_BG)
    if bg then r.bg:SetColorTexture(unpack(bg)); r.bg:Show(); r.keepBg = bg end
    r:SetHeight(h)
    r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    y = y + h + ROW_GAP + (o.gap or 0)
    if o.onClick then r:SetScript("OnClick", o.onClick); r.hoverable = true end
    if o.tip then
        -- drop empty lines (a step with no note etc.)
        local t = {}
        for i = 1, MaxN(o.tip) do local l = o.tip[i]; if l and l ~= "" then t[#t + 1] = l end end
        r.tip = #t > 0 and t or nil
        r.hoverable = true
    end
    return r
end
local function Space(px) y = y + (px or 6) end

-- ---------------------------------------------------------------------
--  Shared bits
-- ---------------------------------------------------------------------
local function MapName(map)
    if C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, map)
        if ok and info and info.name then return info.name end
    end
    return "Map " .. tostring(map)
end
local function LevelColor(d)
    local lvl = UnitLevel("player") or 1
    if lvl < d.min then return C.negative end
    if lvl > d.max then return C.muted end
    return C.positive
end
local function BossTip(d)
    local t = { d.name, "Levels " .. d.levels }
    for i, b in ipairs(d.bosses) do t[#t + 1] = i .. ". " .. b[2] .. (b[3] and ("  (" .. b[3] .. ")") or "") end
    return t
end

-- ---------------------------------------------------------------------
--  Tab: This dungeon
-- ---------------------------------------------------------------------
local function RenderHere()
    local here = ns.CurrentDungeons()
    local d = state.selected
    if here then
        -- in Blackrock Spire, keep the one you picked if it's one of the two
        local keep = false
        for _, h in ipairs(here) do if h == d then keep = true end end
        if not keep then d = ns.PickHere(here) end
    end
    state.selected = d
    if not d then
        Row({ text = "You're not in a dungeon.", color = C.text })
        Row({ text = "Pick one on the Dungeons tab to see its bosses, your quests for it and its attunement steps.",
            color = C.muted, font = F.small })
        return
    end
    local inside = false
    for _, h in ipairs(here or {}) do if h == d then inside = true end end

    Row({ text = d.name, font = F.title, color = C.text, oneLine = true,
        right = "Lvl " .. d.min .. "-" .. d.max, rightColor = LevelColor(d), rightWidth = 90, tip = BossTip(d) })
    if #(here or {}) > 1 then
        for _, h in ipairs(here) do
            if h ~= d then
                Row({ text = "Also here: " .. h.name, color = C.info, font = F.small, indent = 0,
                    onClick = function() state.selected = h; Render() end, tip = { "Show " .. h.name } })
            end
        end
    end
    if d.levels:find("[,/]") then Row({ text = d.levels, color = C.muted, font = F.small }) end
    if inside then
        Row({ text = "You're here.", color = C.positive, font = F.small })
    else
        -- How to get there: numbered steps for your faction, a Mark button on
        -- each step with a place, and "Guide me" that walks you through them
        local route = ns.RouteForMe(d)
        local g = ns.Guiding()
        local guidingThis = g and g.d == d
        local ent = ns.Entrance(d)
        if #route > 0 then
            Row({ header = true, text = "How to get there",
                button = ent and (guidingThis and { label = "Stop", onClick = function() ns.StopGuide() end }
                    or { label = "Guide", onClick = function() ns.StartGuide(d) end }) or nil,
                tip = { "How to get there", "Guide: puts a waypoint on each step in turn - when you reach one, the next is set by itself." } })
            for i, s in ipairs(route) do
                local active = guidingThis and g.steps[g.i] == s
                Row({ text = i .. ".  " .. s.text, font = F.small, color = active and C.accent or C.text,
                    icon = active and ICONS.next or nil,
                    detail = s.where and format("%s  (%.1f, %.1f)", MapName(s.where[1]), s.where[2], s.where[3]) or nil,
                    button = s.where and { label = "Mark", onClick = function()
                        ns.Waypoint(s.where[1], s.where[2], s.where[3], d.name .. " - step " .. i) end } or nil })
            end
        elseif ent then
            Row({ text = format("Entrance: %s (%.1f, %.1f)", MapName(ent[1]), ent[2], ent[3]), color = C.muted, font = F.small,
                button = { label = "Mark", onClick = function() ns.Waypoint(ent[1], ent[2], ent[3], d.name .. " entrance") end } })
        end
    end

    -- bosses
    local kills = ns.Kills(d)
    local k, n = ns.BossCount(d)
    Row({ header = true, text = format("Bosses  %d/%d", k, n),
        button = { label = "Reset", onClick = function() ns.ResetKills(d) end } })
    local lastWing
    for i, b in ipairs(d.bosses) do
        if b[3] and b[3] ~= lastWing then
            lastWing = b[3]
            Row({ text = b[3], color = C.info, font = F.small })
        end
        local dead = kills[i]
        local optional = ns.IsOptionalBoss(d, b)
        Row({ text = b[2], color = dead and C.muted or C.text, indent = b[3] and 8 or 0,
            icon = dead and ICONS.check or ICONS.box,
            onClick = function() ns.ToggleKill(d, i) end,
            tip = { b[2], dead and "Killed - click to untick" or "Click to tick off (kills tick by themselves)",
                optional and "Optional - not needed for a full clear" or nil } })
    end

    -- attunement steps that happen here
    local steps = ns.ChainStepsIn(d)
    if #steps > 0 then
        Row({ header = true, text = "Attunement steps here" })
        for _, e in ipairs(steps) do
            Row({ text = e.step.n, icon = ICONS[e.state], card = true, detail = (e.step.todo or "") .. "\n" .. Hex(C.accent) .. e.chain.name .. "|r",
                tip = { e.chain.name, e.step.n, e.step.todo } })
        end
    end

    -- your quests
    local mine = ns.MyQuestsFor(d)
    Row({ header = true, text = format("Your quests here  %d", #mine) })
    if #mine == 0 then
        Row({ text = "None in your quest log.", color = C.muted, font = F.small })
    end
    for _, qid in ipairs(mine) do
        local ready = ns.ReadyToTurnIn(qid)
        local lines = {}
        for _, o in ipairs(ns.Objectives(qid) or {}) do
            lines[#lines + 1] = (o.done and Hex(C.positive) or Hex(C.muted)) .. "- " .. o.text .. "|r"
        end
        local how = not ready and ns.HowTo(qid)
        if how then lines[#lines + 1] = Hex(C.info) .. "How:|r " .. Hex(C.text) .. how .. "|r" end
        Row({ text = ns.QuestTitle(qid), icon = ready and ICONS.done or ICONS.active, card = true,
            color = ready and C.positive or C.text,
            detail = ready and "Done - hand it in" or table.concat(lines, "\n"),
            detailColor = ready and C.positive or C.muted })
    end

    -- more quests for it
    local open = ns.OpenQuestsFor(d)
    if #open > 0 then
        Row({ header = true, text = format("More quests for %s  %d", d.name, #open) })
        Row({ text = "From Wowhead's guide. Some need an earlier quest first.", color = C.muted, font = F.small })
        local show = state.moreQuests[d.name] and #open or min(#open, 8)
        for i = 1, show do
            local qid = open[i]
            local side = d.quests[qid]
            Row({ text = ns.QuestTitle(qid), color = C.text, font = F.small, indent = 6, oneLine = true,
                right = side == 3 and "" or (side == 1 and "Alliance" or "Horde"), rightWidth = 60,
                tip = { ns.QuestTitle(qid), ns.HowTo(qid) and ("How: " .. ns.HowTo(qid)) or nil, "Quest " .. qid } })
        end
        if #open > show then
            Row({ text = format("Show %d more", #open - show), color = C.info, font = F.small, indent = 6,
                onClick = function() state.moreQuests[d.name] = true; Render() end })
        end
    end
end

-- ---------------------------------------------------------------------
--  Tab: Dungeons
-- ---------------------------------------------------------------------
local function DungeonRow(d)
    local mine = #ns.MyQuestsFor(d)
    local right = d.min .. "-" .. d.max
    Row({ text = d.name .. (d.new and (Hex(C.info) .. "  new|r") or ""), oneLine = true, card = true,
        detail = mine > 0 and format("%d of your quests", mine) or nil, detailColor = C.positive,
        right = right, rightColor = LevelColor(d), rightWidth = 60,
        button = ns.Entrance(d) and { label = "Mark", onClick = function()
            local e = ns.Entrance(d)
            ns.Waypoint(e[1], e[2], e[3], d.name .. " entrance") end } or nil,
        onClick = function() state.selected = d; state.tab = "here"; Render() end,
        tip = BossTip(d) })
end

local function RenderList()
    local level = UnitLevel("player") or 1
    local fit = ns.DungeonsForLevel(level)
    Row({ header = true, text = format("For your level (%d)", level) })
    if #fit == 0 then Row({ text = "None right now.", color = C.muted, font = F.small }) end
    local shown = {}
    for _, d in ipairs(fit) do DungeonRow(d); shown[d] = true end
    Row({ header = true, text = "All dungeons", right = format("%d more", #ns.Dungeons - #fit), rightWidth = 60,
        button = { label = state.showAll and "Hide" or "Show", onClick = function() state.showAll = not state.showAll; Render() end,
                   tip = state.showAll and "Show only the dungeons for your level." or "Show every dungeon, at any level." } })
    if state.showAll then
        for _, d in ipairs(ns.Dungeons) do if not shown[d] then DungeonRow(d) end end
    end
end

-- ---------------------------------------------------------------------
--  Tab: Attunements
-- ---------------------------------------------------------------------
local STATE_TXT = { done = "Done", active = "In your quest log", next = "Next", later = "" }
-- "Drakefire Amulet (Onyxia's Lair key) - Horde" -> without the faction (you only see yours)
local function ChainName(c)
    return (c.name:gsub(" %- Alliance$", ""):gsub(" %- Horde$", ""):gsub(" %- both factions$", ""))
end
local function StepName(s)
    return (s.optional and "(optional) " or "") .. (s.n ~= "?" and s.n or (s.id and ns.QuestTitle(s.id) or "?"))
end
local CURRENT_BG = { 0.16, 0.14, 0.08, 1 }   -- warm, so "do this now" stands out

-- "(Warlord Goretooth, Kargath)" -> "Warlord Goretooth, Kargath"
local function Clean(t) return t and (t:gsub("^%((.*)%)$", "%1")) or nil end
local function DungeonByName(name)
    for _, d in ipairs(ns.Dungeons or {}) do if d.name == name then return d end end
end
-- Where a step sends you now: to the quest giver until you have the quest,
-- then to the dungeon (its entrance) or the place, then to the hand-in.
-- Returns { map, x, y }, label
-- where you pick a step's quest up ({ map, x, y }); some differ by faction
local function Giver(s)
    if s.giverSide then return s.giverSide[ns.MySide()] end
    return s.giver
end
local function StepTarget(e)
    local s = e.step
    if e.state ~= "active" and e.state ~= "done" and Giver(s) then return Giver(s), s.giverName or Clean(s.from) end
    if s.dungeon then
        local d = DungeonByName(s.dungeon)
        local ent = d and ns.Entrance(d)
        if ent then return ent, s.dungeon .. " entrance" end
    end
    if s.where then return s.where, StepName(s) end
    if s.turnin then return s.turnin, s.turninName or s.to end
    if Giver(s) then return Giver(s), s.giverName end
end

-- One chain: a header (name, x/y, click folds), one line on what it's for,
-- the step to do NOW in a box with all its details, then every step as one
-- short line (number, name, zone). Hover a step for its details, click it
-- to mark it on your map.
local function ChainBlock(c, suggested)
    local done, total, steps = ns.ChainProgress(c)
    local complete = done >= total
    local isOpen = state.open[c.key]
    if isOpen == nil then isOpen = not complete and done > 0 or suggested end
    local name = ChainName(c)
    Row({ card = true, font = F.head, text = (isOpen and "-  " or "+  ") .. name, oneLine = true, color = complete and C.positive or C.accent,
        right = complete and "Done" or format("%d/%d", done, total), rightColor = complete and C.positive or C.text,
        rightWidth = 44,
        button = suggested and { label = "Hide", onClick = function() ns.Char().hidden[c.key] = true; Render() end,
                                 tip = "Don't suggest this again on this character." } or nil,
        onClick = function() state.open[c.key] = not isOpen; Render() end,
        tip = { name, c.short, c.note, isOpen and "Click to fold" or "Click to show the steps" } })
    if not isOpen then return end
    if c.short then
        Row({ text = c.short, color = C.muted, font = F.small, tip = c.note and { name, c.note } or nil })
    end

    -- the step to do now
    local cur, curI
    for i, e in ipairs(steps) do
        if e.state == "active" or e.state == "next" then cur, curI = e, i; break end
    end
    -- picked up a quest whose next step is "hand it in over there": show that one
    local handIn = false
    if cur and cur.state == "active" and steps[curI + 1] and not steps[curI + 1].step.id and steps[curI + 1].state == "active" then
        cur, curI, handIn = steps[curI + 1], curI + 1, true
    end
    if complete then
        Row({ text = "All steps done.", color = C.positive, font = F.small })
    elseif cur then
        local s = cur.step
        local lines = {}
        local W = Hex(C.muted)
        if cur.state ~= "active" and (s.giverName or s.from) then
            local who = s.giverName or Clean(s.from)
            lines[#lines + 1] = W .. "Get it from:|r " .. who .. (Giver(s) and (W .. "  -  " .. MapName(Giver(s)[1]) .. "|r") or "")
        end
        if s.todo then lines[#lines + 1] = W .. "Do:|r " .. s.todo end
        if s.dungeon then lines[#lines + 1] = W .. "Where:|r " .. Hex(C.info) .. s.dungeon .. "|r"
        elseif s.where then lines[#lines + 1] = W .. "Where:|r " .. Hex(C.info) .. MapName(s.where[1]) .. "|r" end
        local to = s.turninName or s.to
        if to and to ~= (s.giverName or Clean(s.from)) then
            lines[#lines + 1] = W .. "Hand in to:|r " .. to .. (s.turnin and (W .. "  -  " .. MapName(s.turnin[1]) .. "|r") or "")
        elseif to then
            lines[#lines + 1] = W .. "Hand in to:|r the same NPC"
        end
        local tgt, tgtName = StepTarget(cur)
        Space(2)
        Row({ text = format("%s  %s", cur.state == "active" and "Now:" or (cur.low and format("Next, at level %d:", s.req) or "Next:"), StepName(s)),
            icon = ICONS[cur.state], color = C.accent, bg = CURRENT_BG,
            detail = table.concat(lines, "\n"), detailColor = C.text,
            button = tgt and { label = "Mark", onClick = function() ns.Waypoint(tgt[1], tgt[2], tgt[3], tgtName) end,
                               tip = "Puts a pin on your map and an arrow on your screen: " .. tostring(tgtName) .. "." } or nil })
        if handIn then Row({ text = "You have the quest - take it there and hand it in.", color = C.muted, font = F.small, indent = ICON + 6 })
        elseif cur.state == "active" then Row({ text = "It's in your quest log - do it, then hand it in.", color = C.muted, font = F.small, indent = ICON + 6 })
        elseif cur.low then Row({ text = format("You can pick it up at level %d.", s.req), color = C.muted, font = F.small, indent = ICON + 6 }) end
        Space(2)
    end

    -- every step, one short line each
    for i, e in ipairs(steps) do
        local s = e.step
        local isCur = e == cur
        local tgt, tgtName = StepTarget(e)
        local zone = s.dungeon or (tgt and MapName(tgt[1])) or ""
        Row({ text = format("%d.  %s", i, StepName(s)), oneLine = true, font = F.small, indent = 4,
            icon = e.state == "done" and ICONS.done or nil,
            color = e.state == "done" and C.muted or (isCur and C.accent or C.text),
            right = zone, rightColor = C.muted, rightWidth = 120,
            onClick = tgt and function() ns.Waypoint(tgt[1], tgt[2], tgt[3], tgtName) end or nil,
            tip = { StepName(s), (STATE_TXT[e.state] ~= "" and STATE_TXT[e.state] or nil),
                    (s.giverName or s.from) and ("Get it from: " .. (s.giverName or Clean(s.from)) .. (Giver(s) and ("  -  " .. MapName(Giver(s)[1])) or "")) or nil,
                    s.todo and ("Do: " .. s.todo) or nil, s.dungeon and ("Where: " .. s.dungeon) or nil,
                    (s.turninName or s.to) and ("Hand in to: " .. (s.turninName or s.to)) or nil,
                    s.unchecked and "(not checked on Wowhead yet)" or nil,
                    tgt and ("Click to mark " .. tostring(tgtName) .. " on your map.") or nil } })
    end
    Space(8)
end

local function RenderChains()
    local sug = ns.Suggestions()
    local isSug = {}
    if #sug > 0 then
        Row({ header = true, text = "Suggested for you", color = C.positive })
        for _, c in ipairs(sug) do isSug[c] = true; ChainBlock(c, true) end
    end
    Row({ header = true, text = "Attunements & keys", color = C.text })
    Row({ text = "Click a name to show or fold it. Steps tick off by themselves as you hand the quests in.",
        color = C.muted, font = F.small })
    for _, c in ipairs(ns.ChainsForMe()) do
        if not isSug[c] then ChainBlock(c, false) end
    end
end

-- ---------------------------------------------------------------------
--  Render / refresh
-- ---------------------------------------------------------------------
Render = function()
    if not frame or not frame:IsShown() then return end
    for _, r in ipairs(pool) do r:Hide() end
    used, y = 0, 0
    content:SetWidth(CONTENT_W)
    for _, b in ipairs(tabs) do
        b.selected = b.key == state.tab
        b:SetBackdropColor(unpack(b.selected and C.hover or C.panel))
        b:SetBackdropBorderColor(unpack(b.selected and C.accent or C.border))
        b.label:SetTextColor(unpack(b.selected and C.accent or C.text))
        if ns.ThemeKit then ns.ThemeKit.SetSelected(b, b.selected) end
    end
    if state.tab == "here" then RenderHere()
    elseif state.tab == "list" then RenderList()
    else RenderChains() end
    content:SetHeight(max(y, 10))
    -- keep the scroll position inside the new height
    local maxScroll = max(0, y - scroll:GetHeight())
    if scroll:GetVerticalScroll() > maxScroll then scroll:SetVerticalScroll(maxScroll) end
    local bar = _G[scroll:GetName() .. "ScrollBar"]
    if bar then bar:SetShown(maxScroll > 0) end
end

-- ---------------------------------------------------------------------
--  The small card shown when you enter a dungeon (the big window only
--  opens when you ask for it): name, bosses down, your quests here and
--  attunement steps here. "Details" opens the window.
-- ---------------------------------------------------------------------
local CARD_W = 230
local card
local function BuildCard()
    card = CreateFrame("Frame", "FLAGDungeonsCard", UIParent, "BackdropTemplate")
    if ns.ThemeKit then ns.ThemeKit.Register(card, { size = 0.55, noCenter = true }) end
    card:SetSize(CARD_W, 58)
    Backdrop(card, C.bg)
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:EnableMouse(true)
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", card.StartMoving)
    card:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local p, _, rp, x, yy = s:GetPoint()
        ns.db.cardPos = { p, rp, x, yy }
    end)
    local pos = ns.db.cardPos
    if pos then card:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else card:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -230, -200) end

    card.title = card:CreateFontString(nil, "OVERLAY")
    card.title:SetFontObject(F.head)
    card.title:SetPoint("TOPLEFT", 8, -7); card.title:SetPoint("RIGHT", card, "RIGHT", -24, 0)
    card.title:SetJustifyH("LEFT"); card.title:SetWordWrap(false)
    card.title:SetTextColor(unpack(C.accent))
    local close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function() card:Hide(); card.closedFor = card.d end)

    card.line = card:CreateFontString(nil, "OVERLAY")
    card.line:SetFontObject(F.small)
    card.line:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    card.line:SetWidth(CARD_W - 16 - BTN_W - 6)
    card.line:SetJustifyH("LEFT"); card.line:SetJustifyV("TOP")
    card.line:SetTextColor(unpack(C.text))

    card.btn = FlatButton(card, BTN_W + 8, 18, "Details", function()
        local d = card.d
        card:Hide()
        if d then ns.ShowDungeon(d) end
    end)
    card.btn:SetPoint("BOTTOMRIGHT", -6, 6)
    card:Hide()
end

local function RenderCard()
    if not (card and card:IsShown() and card.d) then return end
    local d = card.d
    card.title:SetText(d.name)
    local k, n = ns.BossCount(d)
    local parts = { format("Bosses %d/%d", k, n) }
    local q = #ns.MyQuestsFor(d)
    if q > 0 then parts[#parts + 1] = Hex(C.positive) .. format("%d of your quest%s", q, q == 1 and "" or "s") .. "|r" end
    local a = #ns.ChainStepsIn(d)
    if a > 0 then parts[#parts + 1] = Hex(C.info) .. format("%d attunement step%s", a, a == 1 and "" or "s") .. "|r" end
    card.line:SetText(table.concat(parts, "  -  "))
    card:SetHeight(max(58, 7 + (card.title:GetStringHeight() or 14) + 4 + (card.line:GetStringHeight() or 12) + 8))
end
ns._RenderCard = RenderCard

-- entering a dungeon: the small card (not again for the same dungeon after you close it)
function ns.ShowDungeonCard(d)
    if not d then return end
    if frame and frame:IsShown() then
        -- a new dungeon: show it; the same one (a zone change inside): stay on your tab
        if state.selected ~= d then state.selected, state.tab = d, "here" end
        Render(); return
    end
    if not card then BuildCard() end
    if card.closedFor == d then return end
    card.d = d
    card:Show()
    RenderCard()
end
-- the big window was closed: inside a dungeon, the small card comes back
function ns.BackToCard()
    local here = ns.CurrentDungeons and ns.CurrentDungeons()
    if not (here and here[1] and ns.db.autoShow) then return end
    if card then card.closedFor = nil end
    ns.ShowDungeonCard(ns.PickHere(here))
end
-- a kill showed which half of Blackrock Spire you're in
function ns.OnPicked(d)
    if card and card:IsShown() and card.d ~= d then card.d = d end
    if frame and frame:IsShown() and state.tab == "here" then
        local here = ns.CurrentDungeons()
        for _, h in ipairs(here or {}) do if h == state.selected and h ~= d then state.selected = d end end
    end
end
-- leaving the dungeon hides the card; one you closed stays closed for the rest
-- of that run (a corpse run doesn't bring it back), until a new run starts
function ns.HideDungeonCard()
    if card then card:Hide() end
end
function ns.OnNewRun()
    if card then card.closedFor = nil end
end

local pending
function ns.Refresh() Render(); RenderCard() end
function ns.RefreshSoon()
    if pending or not ((frame and frame:IsShown()) or (card and card:IsShown())) then return end
    pending = true
    C_Timer.After(0.5, function() pending = false; Render(); RenderCard() end)
end

function ns.Toggle()
    if not frame then Build() end
    if frame:IsShown() then frame:Hide(); return end
    -- outside a dungeon with nothing picked: start on the list, not an empty page
    if state.tab == "here" and not state.selected and not ns.CurrentDungeons() then state.tab = "list" end
    if card then card:Hide() end
    frame:Show(); Render()
end
function ns.Show(tab)
    if not frame then Build() end
    if tab then state.tab = tab end
    frame:Show(); Render()
end
function ns.ShowDungeon(d)
    if card then card:Hide() end
    if not frame then Build() end
    state.selected, state.tab = d, "here"
    frame:Show(); Render()
end
ns._state = state   -- (tests)
ns._rows = function() return pool, used end   -- (tests)

-- a new theme (Theme.lua): draw the open window again in its colors
ns.Rerender = function() if frame and frame:IsShown() and Render then Render() end end
