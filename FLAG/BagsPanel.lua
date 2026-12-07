-- =====================================================================
--  FLAG - BagsPanel.lua
--  Customize FLAG Bags (gear button in the bags window):
--    Groups - your own groups (name, words to match), the order of all
--             groups, hide FLAG's groups (their items go to Everything else)
--    Look   - see-through background, edges, size
--    Layout - columns, icon size, spacing, sort order, one bag (no groups)
--  Everything is saved for your account and applies to FLAG Bank too.
--  Add items to a group by dropping them on its name in your bags.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS = C.fontSize
local format, floor = string.format, math.floor
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"

local Bags = ns.Bags
if not Bags then return end

local W, LIST_H = 360, 236
local panel, tab, rows = nil, "groups", {}

local function Skin(f, bg, border)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(unpack(bg))
    f:SetBackdropBorderColor(unpack(border))
end
local function Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(C.font, size, "")
    fs:SetTextColor(unpack(color))
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end
-- a one-line text box: Enter or leaving it saves
local function Input(parent, w, onCommit)
    local e = CreateFrame("EditBox", nil, parent, BT)
    Skin(e, T.panel, T.border)
    e:SetSize(w, 20)
    e:SetAutoFocus(false)
    e:SetFont(C.font, FS.small + 1, "")
    e:SetTextColor(unpack(T.text))
    e:SetTextInsets(6, 6, 0, 0)
    e:SetMaxLetters(40)
    local function Commit(self)
        if self.committing then return end
        self.committing = true
        onCommit(self, (self:GetText() or ""):match("^%s*(.-)%s*$"))
        self.committing = false
    end
    e:SetScript("OnEnterPressed", function(self) Commit(self); self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(T.border)); Commit(self) end)
    e:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(T.accent)) end)
    return e
end
-- a small text button ("Up", "Hide", "X")
local function Small(parent, label, w, onClick, tip)
    local b = CreateFrame("Button", nil, parent, BT)
    Skin(b, T.panel, T.border)
    b:SetSize(w, 20)
    b.text = Text(b, FS.small, T.text, "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpack(T.accent))
        if tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(T.border)); GameTooltip:Hide() end)
    return b
end

-- ---------------------------------------------------------------------
--  Groups tab: one row per group, in your order
-- ---------------------------------------------------------------------
local function GroupRow(i, list)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, list)
    r:SetWidth(W - 36)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("TOPLEFT", 2, -7)
    r.label = Text(r, FS.normal, T.text)
    r.label:SetPoint("TOPLEFT", 16, -4)
    r.label:SetWidth(150)
    r.name = Input(r, 150, function(self, txt)
        local g = Bags.GroupsDB()
        local c = r.customId and g.custom[r.customId]
        if c and txt ~= "" and txt ~= c.name then c.name = txt; Bags.InvalidateGroups(); Bags.Refresh() end
    end)
    r.name:SetPoint("TOPLEFT", 14, 0)
    r.rule = Input(r, W - 36 - 64, function(self, txt)
        local g = Bags.GroupsDB()
        local c = r.customId and g.custom[r.customId]
        if c and txt ~= (c.rule or "") then c.rule = txt; Bags.InvalidateGroups(); Bags.Refresh() end
    end)
    r.rule:SetPoint("TOPLEFT", 60, -24)
    r.rule:SetMaxLetters(80)
    r.ruleLabel = Text(r, FS.small, T.muted)
    r.ruleLabel:SetPoint("RIGHT", r.rule, "LEFT", -4, 0)
    r.ruleLabel:SetText("Words:")
    r.ruleTip = CreateFrame("Frame", nil, r)
    r.ruleTip:SetAllPoints(r.ruleLabel)
    r.ruleTip:EnableMouse(true)
    r.ruleTip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Words to match")
        GameTooltip:AddLine("Items whose name has one of these words join this group by themselves. Separate words with commas, e.g. \"potion, elixir, flask\".", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r.ruleTip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- a name or words being typed are saved first (the rows are reused after a move)
    local function Commit() r.name:ClearFocus(); r.rule:ClearFocus() end
    r.up = Small(r, "Up", 30, function() Commit(); Bags.MoveGroup(r.key, -1); ns.BagsPanelRefresh() end, "Move this group up")
    r.down = Small(r, "Dn", 30, function() Commit(); Bags.MoveGroup(r.key, 1); ns.BagsPanelRefresh() end, "Move this group down")
    r.hide = Small(r, "Hide", 44, function()
        Commit()
        local hidden = Bags.GroupsDB().hidden
        Bags.SetHidden(r.key, not hidden[r.key]); ns.BagsPanelRefresh()
    end, "Hide this group: its items show in Everything else")
    r.del = Small(r, "X", 22, function()
        Commit()
        if r.confirm then
            Bags.DeleteGroup(r.customId); ns.BagsPanelRefresh()
        else
            r.confirm = true
            r.del.text:SetText("?")
            r.del.text:SetTextColor(unpack(T.negative))
            C_Timer.After(3, function() if r.confirm then r.confirm = nil; r.del.text:SetText("X"); r.del.text:SetTextColor(unpack(T.text)) end end)
        end
    end, "Delete this group (click twice). Its items go back to FLAG's groups.")
    r.del:SetPoint("TOPRIGHT", 0, 0)
    r.hide:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
    r.down:SetPoint("RIGHT", r.hide, "LEFT", -4, 0)
    r.up:SetPoint("RIGHT", r.down, "LEFT", -4, 0)
    rows[i] = r
    return r
end

local function RefreshGroups()
    local list = panel.list
    for _, r in ipairs(rows) do r:Hide() end
    local secs = Bags.CurrentSections()
    local g = Bags.GroupsDB()
    local y = 0
    for i, def in ipairs(secs) do
        local r = GroupRow(i, list)
        r.key, r.customId, r.confirm = def.key, def.custom, nil
        local c = def.color or (C.buckets[def.key] and C.buckets[def.key].color) or (C.markers and C.markers[def.key] and C.markers[def.key].color)
            or (def.key == "SELL" and C.buckets.POST_AH.color) or (def.key == "GEAR" and { 0.55, 0.75, 1.00 }) or { 0.62, 0.66, 0.74 }
        r.dot:SetColorTexture(c[1], c[2], c[3], 1)
        local hidden = g.hidden[def.key]
        if def.custom then
            r.label:Hide()
            r.name:Show(); r.name:SetText(def.label)
            r.rule:Show(); r.ruleLabel:Show(); r.ruleTip:Show()
            r.rule:SetText(g.custom[def.custom].rule or "")
            r.del:Show(); r.del.text:SetText("X"); r.del.text:SetTextColor(unpack(T.text))
            r:SetHeight(46)
        else
            r.name:Hide(); r.rule:Hide(); r.ruleLabel:Hide(); r.ruleTip:Hide(); r.del:Hide()
            r.label:Show()
            r.label:SetText(def.label)
            r:SetHeight(24)
        end
        r.label:SetTextColor(unpack(hidden and T.muted or T.text))
        r.name:SetAlpha(hidden and 0.6 or 1)
        r.hide:SetShown(def.key ~= "OTHER")
        r.hide.text:SetText(hidden and "Show" or "Hide")
        r.up:SetEnabled(i > 1); r.up:SetAlpha(i > 1 and 1 or 0.35)
        r.down:SetEnabled(i < #secs); r.down:SetAlpha(i < #secs and 1 or 0.35)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
        r:Show()
        y = y + r:GetHeight() + 6
    end
    list:SetHeight(math.max(1, y))
    panel.scroll:SetVerticalScroll(math.min(panel.scroll:GetVerticalScroll() or 0, math.max(0, y - LIST_H)))   -- zero-ok: no offset yet = top
    panel.oneBagNote:SetShown(Bags.Style("oneBag") and true or false)
end

-- ---------------------------------------------------------------------
--  Look + Layout tabs: sliders and switches
-- ---------------------------------------------------------------------
-- key: a Customize setting (Bags.Style), or get/set functions for other settings
local function LabeledSlider(parent, y, label, minV, maxV, key, fmt, get, set)
    get = get or function() return Bags.Style(key) end
    set = set or function(n) Bags.SetStyle(key, n) end
    local t = Text(parent, FS.normal, T.text)
    t:SetPoint("TOPLEFT", 14, -y)
    t:SetText(label)
    local v = Text(parent, FS.normal, T.accent, "RIGHT")
    v:SetPoint("TOPRIGHT", -14, -y)
    local function Show(n) v:SetText(format(fmt or "%d", n or 0)) end   -- zero-ok: only the label of a missing setting
    local s = ns.UI.Slider(parent, minV, maxV, get, function(n) Show(n); set(n) end)
    s:SetPoint("TOPLEFT", 14, -(y + 20))
    s:SetPoint("TOPRIGHT", -14, -(y + 20))
    Show(get())
    s.Sync = function() s:SetValue(get()); Show(get()) end
    return s
end

local function Build()
    if panel then return end
    local UI = ns.UI
    panel = CreateFrame("Frame", "FLAGBagsCustomize", UIParent, BT)
    if ns.Theme then ns.Theme.Register(panel, { noCenter = true, size = 0.7, open = true }) end
    Skin(panel, T.background, T.accent)
    panel:SetSize(W, 470)
    panel:SetFrameStrata("DIALOG")      -- with the bags, above FLAG's main window
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:Hide()
    tinsert(UISpecialFrames, "FLAGBagsCustomize")
    local title = Text(panel, FS.title, T.accent)
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Customize FLAG Bags")
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)

    -- tabs
    panel.pages = {}
    local tabs = UI.Segmented(panel, { { label = "Groups", value = "groups" }, { label = "Look", value = "look" },
                                       { label = "Layout", value = "layout" } },
        function() return tab end,
        function(t) tab = t; ns.BagsPanelRefresh() end, 100)
    tabs:SetPoint("TOPLEFT", 14, -40)
    panel.tabs = tabs
    for _, k in ipairs({ "groups", "look", "layout" }) do
        local p = CreateFrame("Frame", nil, panel)
        p:SetPoint("TOPLEFT", 0, -78); p:SetPoint("BOTTOMRIGHT", 0, 40)
        panel.pages[k] = p
    end

    -- Groups
    local gp = panel.pages.groups
    local hint = Text(gp, FS.small, T.muted)
    hint:SetPoint("TOPLEFT", 14, -2); hint:SetPoint("RIGHT", -14, 0)
    hint:SetWordWrap(true); hint:SetJustifyH("LEFT")
    hint:SetText("Drag an item from your bags onto a group's name to put it there. Drop it on one of FLAG's groups to give it back.")
    local newName = Input(gp, W - 28 - 96, function() end)
    newName:SetPoint("TOPLEFT", 14, -34)
    newName:SetScript("OnEnterPressed", function(self) panel.create:Click(); self:ClearFocus() end)
    local ph = Text(newName, FS.small, T.muted)
    ph:SetPoint("LEFT", 6, 0); ph:SetText("New group name, e.g. Raid consumables")
    newName:HookScript("OnTextChanged", function(self) ph:SetShown((self:GetText() or "") == "") end)
    panel.create = UI.Button(gp, "Create", 90, 22, "primary", function()
        local name = (newName:GetText() or ""):match("^%s*(.-)%s*$")
        Bags.NewGroup(name ~= "" and name or nil)
        newName:SetText(""); newName:ClearFocus()
        ns.BagsPanelRefresh()
    end)
    panel.create:SetPoint("LEFT", newName, "RIGHT", 6, 0)
    local scroll = CreateFrame("ScrollFrame", nil, gp)
    scroll:SetPoint("TOPLEFT", 14, -64); scroll:SetPoint("TOPRIGHT", -14, -64); scroll:SetHeight(LIST_H)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(W - 28, 10)
    scroll:SetScrollChild(list)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local maxS = math.max(0, list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxS, (self:GetVerticalScroll() or 0) - d * 40)))   -- zero-ok: no offset yet = top
    end)
    panel.scroll, panel.list = scroll, list
    -- under the list: "Normal order" and (one bag on) a note - a row of their own
    local resetOrder = Small(gp, "Normal order", 96, function() Bags.ResetOrder(); ns.BagsPanelRefresh() end,
        "FLAG's groups back in their normal order and all shown. Your own groups stay.")
    resetOrder:SetPoint("TOPRIGHT", scroll, "BOTTOMRIGHT", 0, -8)
    panel.oneBagNote = Text(gp, FS.small, T.negative)
    panel.oneBagNote:SetPoint("LEFT", scroll, "LEFT", 0, 0)
    panel.oneBagNote:SetPoint("TOP", resetOrder, "TOP", 0, -4)
    panel.oneBagNote:SetPoint("RIGHT", resetOrder, "LEFT", -8, 0)
    panel.oneBagNote:SetText("One bag is on (Layout): groups are off.")

    -- Look
    local lp = panel.pages.look
    panel.sliders = {}
    panel.sliders[#panel.sliders + 1] = LabeledSlider(lp, 4, "Background (100 = solid, lower = see-through)", 15, 100, "opacity", "%d%%")
    local et = Text(lp, FS.normal, T.text)
    et:SetPoint("TOPLEFT", 14, -60); et:SetText("Edges")
    panel.edges = UI.Segmented(lp, { { label = "Gold", value = "gold" }, { label = "Thin", value = "thin" }, { label = "None", value = "none" } },
        function() return Bags.Style("edges") end, function(v) Bags.SetStyle("edges", v) end, 90)
    panel.edges:SetPoint("TOPLEFT", 14, -80)
    panel.sliders[#panel.sliders + 1] = LabeledSlider(lp, 120, "Size", 60, 140, "scale", "%d%%")

    -- Layout
    local yp = panel.pages.layout
    -- columns live in ns.db.bagColumns (the older FLAG Bags setting)
    panel.sliders[#panel.sliders + 1] = LabeledSlider(yp, 4, "Columns (slots per row)", 6, 16, nil, nil,
        function() return ns.db.bagColumns or 12 end,
        function(n) ns.db.bagColumns = n; Bags.Restyle() end)
    panel.sliders[#panel.sliders + 1] = LabeledSlider(yp, 60, "Icon size", 28, 46, "icon")
    panel.sliders[#panel.sliders + 1] = LabeledSlider(yp, 116, "Spacing", 0, 10, "gap")
    local st = Text(yp, FS.normal, T.text)
    st:SetPoint("TOPLEFT", 14, -172); st:SetText("Sort inside a group")
    panel.sort = UI.Segmented(yp, { { label = "FLAG", value = "value" }, { label = "Name", value = "name" }, { label = "Quality", value = "quality" } },
        function() return Bags.Style("sort") end, function(v) Bags.SetStyle("sort", v) end, 90)
    panel.sort:SetPoint("TOPLEFT", 14, -192)
    panel.oneBag = UI.Toggle(yp, "One bag (no groups)", "All items in one group. Markers and gold values stay.",
        function() return Bags.Style("oneBag") end, function(v) Bags.SetStyle("oneBag", v and true or false) end)
    panel.oneBag:SetPoint("TOPLEFT", 14, -236)

    -- footer: reset look, all FLAG settings
    local reset = Small(panel, "Normal look", 96, function()
        Bags.ResetLook(); ns.BagsPanelRefresh()
    end, "Background, edges, size, columns, icon size, spacing, sort and one bag back to normal. Your groups stay.")
    reset:SetPoint("BOTTOMLEFT", 14, 12)
    local all = Small(panel, "All FLAG settings", 130, function()
        if ns.UI and ns.UI.Show then ns.UI.Show(9) end
    end, "FLAG's settings - including turning FLAG Bags off (the game's own bags come back).")
    all:SetPoint("BOTTOMRIGHT", -14, 12)
end

function ns.BagsPanelRefresh()
    if not (panel and panel:IsShown()) then return end
    panel.tabs:Refresh()
    for k, p in pairs(panel.pages) do p:SetShown(k == tab) end
    if tab == "groups" then RefreshGroups() end
    for _, s in ipairs(panel.sliders) do s.Sync() end
    panel.edges:Refresh(); panel.sort:Refresh(); panel.oneBag:Refresh()
end

-- open next to a bags window (on whichever side has room). The panel is
-- placed on the screen, not attached to the window: a size or column change
-- moves the window, and a slider being dragged must not move with it.
local hooked = {}
function Bags.OpenCustomize(view, which)
    Build()
    if which then tab = which end
    local f = view and view.frame
    if panel:IsShown() and not which and panel.view == view then panel:Hide(); return end
    panel.view = view
    panel:ClearAllPoints()
    if f and f:IsShown() and f:GetLeft() and f:GetRight() and f:GetTop() then
        local fs, ps = f:GetEffectiveScale() or 1, panel:GetEffectiveScale() or 1
        local left, right, top = f:GetLeft() * fs / ps, f:GetRight() * fs / ps, f:GetTop() * fs / ps
        local screenW = (UIParent:GetWidth() or 1024) * (UIParent:GetEffectiveScale() or 1) / ps
        local x = (left > W + 20) and (left - W - 8) or math.min(right + 8, screenW - W)
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
        if not hooked[f] then
            hooked[f] = true
            f:HookScript("OnHide", function() if panel.view and panel.view.frame == f then panel:Hide() end end)
        end
    else
        panel:SetPoint("CENTER")
    end
    panel:Show()
    panel:Raise()
    ns.BagsPanelRefresh()
end
