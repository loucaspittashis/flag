-- =====================================================================
--  FLAG - UI.lua
--  The main window: header, 4 tabs, lists and buttons.
--
--  How this file is organised (top to bottom):
--    1. Widget helpers   (Text, Panel, Button, Pill, StatCard, List, ...)
--    2. Main frame       (header, tabs)
--    3. Pages            (Post Queue, Vendor Cleanup, Market & Alerts, Settings)
--    4. Wiring           (events from Core -> refresh the visible page)
--
--  Colors, sizes and fonts come from Config.lua.
-- =====================================================================
local ADDON, ns = ...
local C = ns.Config
local T = C.colors
local FS = C.fontSize

local UI = {}
ns.UI = UI

local floor, max, min, format = math.floor, math.max, math.min, string.format
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }

-- Layout (pixels)
local W, H        = C.frame.width, C.frame.height
local HEADER_H    = 58
local TABS_H      = 36
local PAD         = 14
local STATS_H     = 62
local FOOTER_H    = 66
local LIST_HEAD_H = 24
local ROW_H       = C.frame.rowHeight
local PAGE_TOP    = HEADER_H + TABS_H

local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

-- Saved settings load after this file runs; until then use the defaults.
local function DB() return ns.db or C.defaults end

-- =====================================================================
--  1. WIDGET HELPERS
-- =====================================================================
local function Lighten(c, f)
    return { min(1, c[1] * f), min(1, c[2] * f), min(1, c[3] * f), c[4] or 1 }
end

-- Window background opacity (Settings > Window): the main window's own
-- background and the panels inside it get see-through; text, icons and
-- edges stay solid. Panels never go below 35% so they stay readable.
local skinned = setmetatable({}, { __mode = "k" })   -- [frame] = its background color
local function InMainWindow(f)
    local p = f
    for _ = 1, 20 do
        if not p then return false end
        if p == UI.frame then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end
local skinBorder = setmetatable({}, { __mode = "k" }) -- [frame] = its border color
local themedText = setmetatable({}, { __mode = "k" })  -- titles and hints that follow the theme color
-- small solid things (badges) never get see-through or outlined
UI.solid = setmetatable({}, { __mode = "k" })
local function ApplyOpacity(f)
    local c = skinned[f]
    if not c or not InMainWindow(f) or UI.solid[f] then return end
    -- a theme with art (Theme.lua) draws the main window's own background and edge
    if f == UI.frame and UI.themeArt then
        f:SetBackdropColor(0, 0, 0, 0)
        f:SetBackdropBorderColor(0, 0, 0, 0)
        return
    end
    local a = ((ns.db and ns.db.windowOpacity) or 100) / 100
    if c ~= T.background then a = math.max(0.35, a) end
    f:SetBackdropColor(c[1], c[2], c[3], (c[4] or 1) * a)
end
-- See-through window (Background under 70%): the text gets a thin black
-- outline and shadow so it stays crisp over the busy world behind it.
local allText = setmetatable({}, { __mode = "k" })
local crisp = false
function UI.TextFlags() return crisp and "OUTLINE" or "" end
local function Crispen(fs)
    if not InMainWindow(fs) or UI.solid[fs] then return end
    local font, size = fs:GetFont()
    if font and size then fs:SetFont(font, size, crisp and "OUTLINE" or "") end
    fs:SetShadowColor(0, 0, 0, crisp and 1 or 0)
    fs:SetShadowOffset(crisp and 1 or 0, crisp and -1 or 0)
end
function UI.ApplyWindowOpacity()
    for f in pairs(skinned) do ApplyOpacity(f) end
    local want = ((ns.db and ns.db.windowOpacity) or 100) < 70
    if want ~= crisp then
        crisp = want
        for fs in pairs(allText) do Crispen(fs) end
    end
end

-- Theme colors changed (Theme.lua changes the color tables in place):
-- paint every panel, button and box again with its own colors.
function UI.Reskin()
    for fs, c in pairs(themedText) do fs:SetTextColor(unpack(c)) end
    for f, bg in pairs(skinned) do
        f:SetBackdropColor(unpack(bg))
        local b = skinBorder[f]
        if b then f:SetBackdropBorderColor(unpack(b)) end
        ApplyOpacity(f)
    end
end

function UI.Skin(frame, bg, border)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(unpack(bg or T.panel))
    frame:SetBackdropBorderColor(unpack(border or T.border))
    skinned[frame] = bg or T.panel
    skinBorder[frame] = border or T.border
    ApplyOpacity(frame)
end

function UI.Tex(parent, layer, color)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(unpack(color))
    return t
end

function UI.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(C.font, size or FS.normal, "")
    fs:SetTextColor(unpack(color or T.text))
    if color == T.accent or color == T.muted then themedText[fs] = color end
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    allText[fs] = true
    if crisp then Crispen(fs) end
    return fs
end

function UI.Panel(parent, bg, border)
    local f = CreateFrame("Frame", nil, parent, BT)
    UI.Skin(f, bg or T.panel, border or T.border)
    return f
end

-- Buttons: kind = "primary" (green), "danger" (red) or "ghost" (dark)
local BUTTON_COLORS = { primary = T.primaryBtn, danger = T.dangerBtn, ghost = T.panel }

UI.buttons = setmetatable({}, { __mode = "k" })   -- every FLAG button (themes repaint them)
UI.pressed = setmetatable({}, { __mode = "k" })   -- buttons held down right now
function UI.Button(parent, text, w, h, kind, onClick)
    local b = CreateFrame("Button", nil, parent, BT)
    b:SetSize(w, h)
    b.kind, b.enabled = kind or "ghost", true
    b.label = UI.Text(b, h >= 36 and FS.big - 4 or FS.normal, T.text, "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)

    function b:Paint(hover)
        local base = BUTTON_COLORS[self.kind]
        if self.selected then base = Lighten(T.accent, 0.45) end
        if not self.enabled then base = T.disabled end
        local bg = (hover and self.enabled) and Lighten(base, 1.3) or base
        UI.Skin(self, bg, self.selected and T.accent or (hover and self.enabled and T.accent or T.border))
        self.label:SetTextColor(unpack(self.enabled and T.text or T.muted))
        -- a theme with button art (Theme.lua) draws over the flat look
        if ns.Theme and ns.Theme.PaintButton then ns.Theme.PaintButton(self, hover) end
        -- choice buttons: the picked one bright with a tick, the others faded
        -- (in themes with button art all three looked alike)
        if rawget(self, "segment") then
            self:SetAlpha(self.selected and 1 or (hover and 0.85 or 0.5))
            if self.selected then self.label:SetTextColor(unpack(T.accent)) end
        end
    end
    function b:SetLabel(t) self.label:SetText(t) end
    function b:SetActive(on)
        self.enabled = on and true or false
        if on then self:Enable() else self:Disable() end
        self:Paint(self:IsMouseOver())
    end
    function b:SetSelected(on) self.selected = on; self:Paint(self:IsMouseOver()) end

    b:SetScript("OnEnter", function(self)
        self:Paint(true)
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self) self:Paint(false); GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self)
        if self.enabled then self.label:SetPoint("CENTER", 1, -1); UI.pressed[self] = true; self:Paint(true) end
    end)
    b:SetScript("OnMouseUp", function(self)
        self.label:SetPoint("CENTER", 0, 0)
        if UI.pressed[self] then UI.pressed[self] = nil; self:Paint(self:IsMouseOver()) end
    end)
    UI.buttons[b] = true
    if onClick then b:SetScript("OnClick", onClick) end
    b:Paint(false)
    return b
end

-- Small rounded-looking label ("pill")
function UI.Pill(parent)
    local p = UI.Panel(parent)
    p:SetHeight(20)
    p.text = UI.Text(p, FS.small, T.text, "CENTER")
    p.text:SetPoint("CENTER")
    function p:Set(text, color)
        if not text then self:Hide(); return end
        self.text:SetText(text)
        self.text:SetTextColor(unpack(color))
        UI.Skin(self, { color[1] * 0.18, color[2] * 0.18, color[3] * 0.18, 1 }, { color[1] * 0.6, color[2] * 0.6, color[3] * 0.6, 1 })
        self:SetWidth(self.text:GetStringWidth() + 18)
        self:Show()
    end
    p:Hide()
    return p
end

-- Stat tile (the same look as the Battlegrounds board): a coloured strip and
-- a soft glow in the value's colour, the title small on top, the value big
-- in the middle. A new value fades in (Effects: Full / Subtle; Off = instant).
local function EffectsLevel() return (ns.ThemeKit and ns.ThemeKit.Effects and ns.ThemeKit.Effects()) or "subtle" end
function UI.StatCard(parent)
    local card = UI.Panel(parent)
    card.glow = card:CreateTexture(nil, "BORDER")
    card.glow:SetPoint("TOPLEFT", 1, -1); card.glow:SetPoint("TOPRIGHT", -1, -1); card.glow:SetHeight(24)
    card.strip = card:CreateTexture(nil, "ARTWORK")
    card.strip:SetPoint("TOPLEFT", 1, -1); card.strip:SetPoint("TOPRIGHT", -1, -1); card.strip:SetHeight(2)
    card.title = UI.Text(card, FS.small - 1, T.muted, "CENTER")
    card.title:SetPoint("TOPLEFT", 8, -9); card.title:SetPoint("RIGHT", -8, 0)
    card.value = UI.Text(card, FS.big, T.text, "CENTER")
    card.value:SetPoint("BOTTOMLEFT", 8, 9)
    card.value:SetPoint("RIGHT", -8, 0)
    card.fade = card.value:CreateAnimationGroup()
    local a = card.fade:CreateAnimation("Alpha")
    a:SetFromAlpha(0.15); a:SetToAlpha(1); a:SetDuration(0.35); a:SetSmoothing("OUT")
    card.fadeAnim = a
    -- numbers (and gold) count up to their new value, like the Battlegrounds board
    local function CountTo(self, target, fmt)
        local from = rawget(self, "num") or 0
        self.num, self.fmt = target, fmt
        local level = EffectsLevel()
        if from == target or level == "off" or not self:IsVisible() then
            self:SetScript("OnUpdate", nil); self.value:SetText(fmt(target)); return
        end
        local t0, dur = GetTime(), level == "full" and 0.7 or 0.45
        self:SetScript("OnUpdate", function(f)
            local p = math.min(1, (GetTime() - t0) / dur)
            p = 1 - (1 - p) ^ 3
            f.value:SetText(fmt(from + (target - from) * p))
            if p >= 1 then f:SetScript("OnUpdate", nil) end
        end)
    end
    local function Paint(self, title, color, trend)
        local c = color or T.accent
        self.title:SetText(string.upper(title) .. (trend and ("  " .. trend) or ""))
        self.value:SetTextColor(unpack(color or T.text))
        self.strip:SetColorTexture(c[1], c[2], c[3], 0.9)
        self.glow:SetColorTexture(c[1], c[2], c[3], 0.07)
    end
    local function Whole(n) n = math.floor(n + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
    -- card:SetMoney("Gold per hour", copper, color, prefix, trend)
    function card:SetMoney(title, copper, color, prefix, trend)
        self.lastValue = nil
        Paint(self, title, color, trend)
        CountTo(self, copper or 0, function(x) return (prefix or "") .. ns.Money(x, true) end)
    end
    function card:Set(title, value, color, trend)
        if type(value) == "number" then
            self.lastValue = nil
            Paint(self, title, color, trend)
            CountTo(self, value, Whole)
            return
        end
        self:SetScript("OnUpdate", nil); self.num = nil
        local c = color or T.accent
        self.title:SetText(string.upper(title) .. (trend and ("  " .. trend) or ""))
        local text = tostring(value)
        local last = rawget(self, "lastValue")
        if last ~= text and last ~= nil and EffectsLevel() ~= "off" then
            self.fadeAnim:SetDuration(EffectsLevel() == "full" and 0.45 or 0.3)
            self.fade:Stop(); self.fade:Play()
        end
        self.lastValue = text
        self.value:SetText(value)
        self.value:SetTextColor(unpack(color or T.text))
        self.strip:SetColorTexture(c[1], c[2], c[3], 0.9)
        self.glow:SetColorTexture(c[1], c[2], c[3], 0.07)
    end
    return card
end

-- "12% above your usual" as a small green/red arrow for a tile's title.
-- nil when there's nothing to compare with, or it's within 5% (no noise).
function UI.Trend(now, usual, lowerIsBetter)
    if not now or not usual or usual <= 0 or now <= 0 then return nil end   -- zero-ok: unknown, no arrow
    local pct = (now - usual) / usual * 100
    if math.abs(pct) < 5 then return nil end
    local up = pct > 0
    local good = up ~= (lowerIsBetter and true or false)
    -- plain text: the game's arrow art draws as a speck at this size.
    -- Far below (a short or quiet session) says "usual" instead of "-96%".
    local text
    if pct <= -75 then text = "below usual"
    else text = format("%s%d%% vs usual", up and "+" or "-", math.floor(math.abs(pct) + 0.5)) end
    return ns.ColorText(text, good and T.positive or T.negative)
end

-- Row of N stat cards spread across the page
UI.statRows = {}
local function LayoutStatRow(cards, totalW)
    local gap, n = 10, #cards
    local width = (totalW - PAD * 2 - gap * (n - 1)) / n
    for i, card in ipairs(cards) do
        card:SetSize(width, STATS_H)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", PAD + (i - 1) * (width + gap), -(cards.top or PAD))
    end
end
-- top = distance from the top of the page (default: first row)
function UI.StatRow(parent, n, top)
    local cards = { top = top }
    for i = 1, n do cards[i] = UI.StatCard(parent) end
    LayoutStatRow(cards, W)
    UI.statRows[#UI.statRows + 1] = cards   -- re-spread when the window is resized
    return cards
end

-- Name of an item colored by its quality
function UI.ItemName(entry)
    local name, quality = entry.name, entry.quality
    if not name or not quality then
        local n, _, q = ns.GetItemInfo(entry.itemID)
        name, quality = name or n, quality or q
    end
    name = name or ("Item #" .. tostring(entry.itemID))
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
    if color and color.hex then return color.hex .. name .. "|r" end
    return name
end

-- ---------------------------------------------------------------------
--  Scrollable list
--  columns = { { title = "Item" }, { title = "Qty", width = 40 }, ... }
--  The first column stretches; the others have fixed widths.
--  render(row, entry) fills row.cols[i] for each column.
-- ---------------------------------------------------------------------
local function LayoutColumns(frame, columns, strings, leftOffset)
    local right = -22
    for i = #columns, 2, -1 do
        local fs = strings[i]
        fs:SetPoint("RIGHT", frame, "RIGHT", right, 0)
        fs:SetWidth(columns[i].width)
        fs:SetJustifyH(columns[i].justify or "RIGHT")
        right = right - columns[i].width - 12
    end
    strings[1]:SetPoint("LEFT", frame, "LEFT", leftOffset, 0)
    strings[1]:SetPoint("RIGHT", frame, "RIGHT", right, 0)
    strings[1]:SetJustifyH("LEFT")
    strings.firstRight = right   -- section titles stretch past this to the row's end
end

-- Second tooltip with the item itself (stats, level...) next to a row's own
-- info tooltip, like hovering the item in your bags.
local itemTip = CreateFrame("GameTooltip", "ForeverGoldRouterItemTip", UIParent, "GameTooltipTemplate")
local function ShowItemBeside(e)
    if not (e.itemID or e.link) or not GameTooltip:IsShown() then return end
    itemTip:SetOwner(UIParent, "ANCHOR_NONE")
    if e.link then itemTip:SetHyperlink(e.link) else itemTip:SetItemByID(e.itemID) end
    itemTip:ClearAllPoints()
    -- left of the info tooltip, or right of it when there's no room on the left
    if (GameTooltip:GetLeft() or 0) > (itemTip:GetWidth() or 250) + 8 then
        itemTip:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", -4, 0)
    else
        itemTip:SetPoint("TOPLEFT", GameTooltip, "TOPRIGHT", 4, 0)
    end
    itemTip:Show()
end

local function RowTooltip(row)
    local e = row.entry
    if e and e.tooltip then e.tooltip(row); ShowItemBeside(e); return end   -- rows can bring their own tooltip
    if not e or e.isHeader or not e.itemID then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    row.fgrCount, row.fgrBound = e.count, e.bound
    if e.bag and e.slot and not e.inBank then
        GameTooltip:SetBagItem(e.bag, e.slot)
    elseif e.link then
        GameTooltip:SetHyperlink(e.link)
    else
        GameTooltip:SetItemByID(e.itemID)
    end
    GameTooltip:Show()
end

-- Small helper: show a plain-text tooltip on any frame.
-- Type an item's name into the Auction House search box and search.
-- Returns true when the AH is open and the search was started.
function UI.SearchAH(entry)
    if not (ns.atAH and entry and entry.itemID) then return false end
    local name = entry.name or ns.GetItemInfo(entry.itemID)
    if not name then return false end
    -- Only TYPE the name into the search box (you press Enter). Driving
    -- Blizzard's AH code ourselves would "taint" it and get buying blocked.
    local box = (AuctionHouseFrame and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar.SearchBox)
        or BrowseName
    if not box then return false end
    local ok = pcall(function()
        box:SetText(name)
        box:SetFocus()
        box:HighlightText(0, 0)
    end)
    if ok then ns.Print("Press Enter to search the AH for " .. name .. ".") end
    return ok
end

function UI.AddHelp(frame, title, text)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, 1, 0.78, 0.25)
        if text then GameTooltip:AddLine(text, 0.9, 0.9, 0.9, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- columns = { { title = "Item", tip = "explanation shown on hover" }, ... }
-- onClick(entry, mouseButton) is optional: called when a row is clicked.
function UI.List(parent, columns, render, emptyText, onClick)
    local list = CreateFrame("Frame", nil, parent)
    list.data, list.offset, list.rows = {}, 0, {}
    list.onClick = onClick

    -- column titles (hover a title with a "?" to see what it means)
    local head = CreateFrame("Frame", nil, list)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
    head:SetHeight(LIST_HEAD_H)
    local headStrings = {}
    -- Column titles. A column with sortKey can be clicked to sort the list
    -- (the page decides how; it gets list.sortKey / list.sortDesc).
    local function HeadText(col)
        local text = string.upper(col.title)
        if col.sortKey and list.sortKey == col.sortKey then
            text = ns.ColorText(text .. (list.sortDesc and " v" or " ^"), T.accent)
        end
        return text .. (col.tip and ns.ColorText(" (?)", T.info) or "")
    end
    for i, col in ipairs(columns) do
        headStrings[i] = UI.Text(head, FS.small, T.muted)
    end
    function list:UpdateHeaders()
        for i, col in ipairs(columns) do headStrings[i]:SetText(HeadText(col)) end
    end
    list:UpdateHeaders()
    LayoutColumns(head, columns, headStrings, 44)
    local hits = {}
    -- change a column's title (and its help) - e.g. "Profit" becomes "Sold / day"
    function list:SetColumnTitle(i, title, tip)
        local col = columns[i]
        if not col or (col.title == title and col.tip == tip) then return end
        col.title, col.tip = title, tip
        if hits[i] then UI.AddHelp(hits[i], title, tip or "") end
        self:UpdateHeaders()
    end
    for i, col in ipairs(columns) do
        if col.tip or col.sortKey then
            local hit = CreateFrame("Button", nil, head)
            hits[i] = hit
            hit:SetPoint("TOPLEFT", headStrings[i], "TOPLEFT", 0, 6)
            hit:SetPoint("BOTTOMRIGHT", headStrings[i], "BOTTOMRIGHT", 0, -6)
            local help = col.tip or ""
            if col.sortKey then help = (help ~= "" and (help .. "\n\n") or "") .. "Click to sort by this column." end
            UI.AddHelp(hit, col.title, help)
            if col.sortKey then
                hit:SetScript("OnClick", function()
                    if list.sortKey == col.sortKey then
                        list.sortDesc = not list.sortDesc
                    else
                        list.sortKey, list.sortDesc = col.sortKey, col.sortDesc ~= false
                    end
                    list.offset = 0
                    list:UpdateHeaders()
                    if list.onSort then list.onSort() end
                end)
            end
        end
    end
    local line = UI.Tex(head, "ARTWORK", T.border)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)

    -- rows (a fixed pool, recycled while scrolling)
    list.numRows = 1
    local hasScrollbar = false     -- set once the scrollbar exists
    UI.allLists = UI.allLists or {}
    UI.allLists[#UI.allLists + 1] = list
    -- Build(height): make enough rows for this height. Called again when the
    -- window is resized: new rows are added, extra rows just stay hidden.
    function list:Build(height)
        self.numRows = max(1, floor((height - LIST_HEAD_H - 4) / ROW_H))
        for i = #self.rows + 1, self.numRows do
            local row = CreateFrame("Button", nil, self)
            row:SetHeight(ROW_H - 2)
            row:SetPoint("TOPLEFT", 0, -LIST_HEAD_H - 4 - (i - 1) * ROW_H)
            row:SetPoint("RIGHT", 0, 0)
            row.bg = UI.Tex(row, "BACKGROUND", T.panel)
            row.bg:SetAllPoints()
            row.hover = UI.Tex(row, "BORDER", T.panelHover)
            row.hover:SetAllPoints(); row.hover:Hide()
            row.accent = UI.Tex(row, "ARTWORK", T.accent)
            row.accent:SetPoint("TOPLEFT"); row.accent:SetPoint("BOTTOMLEFT"); row.accent:SetWidth(3)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(ROW_H - 8, ROW_H - 8)
            row.icon:SetPoint("LEFT", 10, 0)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            -- the item's rarity as a thin frame around its icon
            row.iconEdge = row:CreateTexture(nil, "BORDER")
            row.iconEdge:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
            row.iconEdge:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
            row.iconEdge:Hide()
            row.cols = {}
            for c = 1, #columns do row.cols[c] = UI.Text(row, FS.normal, T.text) end
            LayoutColumns(row, columns, row.cols, 44)
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            row:SetScript("OnClick", function(self, button)
                if self.entry and not self.entry.isHeader and list.onClick then list.onClick(self.entry, button) end
            end)
            row:SetScript("OnEnter", function(self) self.hover:Show(); RowTooltip(self) end)
            row:SetScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide(); itemTip:Hide() end)
            self.rows[i] = row
        end
        for i = self.numRows + 1, #self.rows do self.rows[i]:Hide() end
        if hasScrollbar then return end
        hasScrollbar = true
        -- thin scrollbar
        self.track = UI.Tex(self, "BACKGROUND", T.panel)
        self.track:SetPoint("TOPRIGHT", 0, -LIST_HEAD_H - 4)
        self.track:SetPoint("BOTTOMRIGHT", 0, 0)
        self.track:SetWidth(4)
        self.thumb = UI.Tex(self, "ARTWORK", T.muted)
        self.thumb:SetWidth(4)
    end

    -- an empty list: a friendly line (and, where a page sets one, a button)
    list.emptyIcon = list:CreateTexture(nil, "ARTWORK")
    list.emptyIcon:SetSize(36, 36)
    list.emptyIcon:SetPoint("CENTER", 0, 26)
    list.emptyIcon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10_Blue")
    list.emptyIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    list.emptyIcon:SetAlpha(0.6)
    list.empty = UI.Text(list, FS.normal, T.muted, "CENTER")
    list.empty:SetPoint("TOP", list.emptyIcon, "BOTTOM", 0, -10)
    list.empty:SetWordWrap(true)
    list.empty:SetWidth(W - 160)
    list.empty:SetText(emptyText or "Nothing here.")
    -- list:SetEmptyAction("Open Vendor & DE", fn): a button under the empty text
    function list:SetEmptyAction(label, fn, icon)
        if icon then self.emptyIcon:SetTexture(icon) end
        if not label then if rawget(self, "emptyBtn") then self.emptyBtn:Hide() end; self.emptyAction = nil; return end
        if not rawget(self, "emptyBtn") then
            self.emptyBtn = UI.Button(self, label, 170, 26, "ghost", function() if rawget(self, "emptyAction") then self.emptyAction() end end)
            self.emptyBtn:SetPoint("TOP", self.empty, "BOTTOM", 0, -12)
        end
        if self.emptyBtn.SetLabel then self.emptyBtn:SetLabel(label) end
        self.emptyAction = fn
    end

    function list:SetData(data)
        self.data = data or {}
        self:Refresh()
    end

    function list:Refresh()
        local total = #self.data
        self.offset = max(0, min(self.offset, total - self.numRows))
        for i = 1, self.numRows do
            local row = self.rows[i]
            local entry = self.data[self.offset + i]
            row.entry = entry
            if entry then
                local header = entry.isHeader
                -- striped rows: every other one a touch lighter
                local base = header and T.background or T.panel
                local lift = (not header and ((self.offset + i) % 2 == 0)) and 0.025 or 0
                row.bg:SetColorTexture(math.min(1, base[1] + lift), math.min(1, base[2] + lift), math.min(1, base[3] + lift), base[4] or 1)
                row.accent:SetShown(entry.highlight and true or false)
                row.icon:SetShown(not header)
                if header then row.iconEdge:Hide() end
                if header then
                    for c = 2, #row.cols do row.cols[c]:SetText("") end
                    row.cols[1]:SetText(ns.ColorText(entry.text, entry.color or T.accent))
                    row.cols[1]:SetPoint("LEFT", row, "LEFT", 10, 0)
                    row.cols[1]:SetPoint("RIGHT", row, "RIGHT", -22, 0)   -- titles use the full width
                else
                    if row.cols.firstRight then row.cols[1]:SetPoint("RIGHT", row, "RIGHT", row.cols.firstRight, 0) end
                    local hasIcon = entry.icon or entry.itemID
                    row.cols[1]:SetPoint("LEFT", row, "LEFT", hasIcon and 44 or 12, 0)   -- no icon: no gap
                    row.icon:SetShown(hasIcon and true or false)
                    if hasIcon then row.icon:SetTexture(entry.icon or GetIcon(entry.itemID) or 134400) end
                    local q = entry.quality
                    if q == nil and entry.itemID then q = select(3, ns.GetItemInfo(entry.itemID)) end
                    local qc = hasIcon and type(q) == "number" and q >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
                    if qc and qc.r then row.iconEdge:SetColorTexture(qc.r, qc.g, qc.b, 1); row.iconEdge:Show() else row.iconEdge:Hide() end
                    render(row, entry)
                end
                row:Show()
            else
                row:Hide()
            end
        end
        self.empty:SetShown(total == 0)
        self.emptyIcon:SetShown(total == 0)
        if rawget(self, "emptyBtn") then self.emptyBtn:SetShown(total == 0 and rawget(self, "emptyAction") ~= nil) end
        -- scrollbar
        if hasScrollbar then
            local show = total > self.numRows
            self.track:SetShown(show); self.thumb:SetShown(show)
            if show then
                local trackH = self.track:GetHeight()
                if trackH and trackH > 0 then
                    local thumbH = max(20, trackH * self.numRows / total)
                    local pos = (trackH - thumbH) * self.offset / (total - self.numRows)
                    self.thumb:SetHeight(thumbH)
                    self.thumb:SetPoint("TOPRIGHT", self.track, "TOPRIGHT", 0, -pos)
                end
            end
        end
    end

    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta * 2
        self:Refresh()
    end)
    return list
end

-- ---------------------------------------------------------------------
--  Settings widgets: toggle, segmented buttons, slider
-- ---------------------------------------------------------------------
function UI.Toggle(parent, label, hint, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(300, hint and 36 or 22)
    local box = UI.Panel(b, T.background, T.border)
    box:SetSize(18, 18)
    box:SetPoint("TOPLEFT", 0, -2)
    local check = UI.Tex(box, "ARTWORK", T.accent)
    check:SetPoint("TOPLEFT", 4, -4); check:SetPoint("BOTTOMRIGHT", -4, 4)
    local text = UI.Text(b, FS.normal, T.text)
    text:SetPoint("TOPLEFT", box, "TOPRIGHT", 10, -2)
    text:SetText(label)
    if hint then
        local h = UI.Text(b, FS.small, T.muted)
        h:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)
        h:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        h:SetJustifyH("LEFT")
        h:SetWordWrap(false)
        h:SetText(hint)
    end
    function b:Refresh() check:SetShown(get() and true or false) end
    b:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
    b:SetScript("OnEnter", function() UI.Skin(box, T.background, T.accent) end)
    b:SetScript("OnLeave", function() UI.Skin(box, T.background, T.border) end)
    b:Refresh()
    return b
end

function UI.Segmented(parent, options, get, set, width)
    local holder = CreateFrame("Frame", nil, parent)
    holder.buttons = {}
    width = width or 74
    holder:SetSize(#options * (width + 6), 28)
    function holder:Refresh()
        for _, btn in ipairs(self.buttons) do
            local on = get() == btn.value
            btn:SetLabel(on and ("|TInterface\\Buttons\\UI-CheckBox-Check:14:14:0:0|t" .. btn.text) or btn.text)
            btn:SetSelected(on)
        end
    end
    for i, opt in ipairs(options) do
        local btn = UI.Button(holder, opt.label, width, 28, "ghost", function(self)
            set(self.value); holder:Refresh()
        end)
        btn.value, btn.text, btn.segment = opt.value, opt.label, true
        btn:SetPoint("LEFT", (i - 1) * (width + 6), 0)
        holder.buttons[i] = btn
    end
    holder:Refresh()
    -- hide some options (e.g. a feature not released yet) and close the gaps
    function holder:Layout(isVisible)
        local n = 0
        for _, btn in ipairs(self.buttons) do
            local show = not isVisible or isVisible(btn.value)
            btn:SetShown(show)
            if show then
                btn:ClearAllPoints()
                btn:SetPoint("LEFT", n * (width + 6), 0)
                n = n + 1
            end
        end
    end
    return holder
end

-- A thin scrollbar for a mouse-wheel ScrollFrame: shows only when there is
-- more below (a smaller window), so nothing looks cut off. Drag the thumb.
-- contentH() = the height of what scrolls.
function UI.ScrollBar(scroll, contentH)
    local bar = CreateFrame("Frame", nil, scroll:GetParent())
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -2, -4)
    bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -2, 4)
    bar:SetFrameLevel((scroll:GetFrameLevel() or 1) + 10)
    local track = UI.Tex(bar, "BACKGROUND", T.border)
    track:SetAllPoints()
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(6)
    local tt = UI.Tex(thumb, "ARTWORK", T.accent)
    tt:SetAllPoints()
    tt:SetAlpha(0.75)
    local function Room()
        local view, total = scroll:GetHeight() or 0, contentH() or 0
        return view, total, total - view
    end
    local function Update()
        local view, total, maxS = Room()
        if view <= 0 or maxS <= 1 then bar:Hide(); return end
        bar:Show()
        local trackH = bar:GetHeight() or view
        local th = math.max(24, trackH * view / total)
        local at = math.max(0, math.min(1, (scroll:GetVerticalScroll() or 0) / maxS))   -- zero-ok: no offset = top
        thumb:SetHeight(th)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -at * (trackH - th))
    end
    thumb:SetScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        local startY, startS = y, scroll:GetVerticalScroll() or 0   -- zero-ok: no offset = top
        self:SetScript("OnUpdate", function()
            local _, cy = GetCursorPosition()
            local _, _, maxS = Room()
            local free = (bar:GetHeight() or 0) - (self:GetHeight() or 0)
            if free <= 0 or maxS <= 0 then return end
            local dy = (startY - cy) / (self:GetEffectiveScale() or 1)
            scroll:SetVerticalScroll(math.max(0, math.min(maxS, startS + dy * maxS / free)))
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    scroll:HookScript("OnVerticalScroll", Update)
    scroll:HookScript("OnSizeChanged", Update)
    scroll:HookScript("OnShow", Update)
    bar.Update = Update
    Update()
    return bar
end

function UI.Slider(parent, minV, maxV, get, set)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(18)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(1)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture(WHITE)
    local thumb = s:GetThumbTexture()
    thumb:SetSize(10, 18)
    thumb:SetVertexColor(unpack(T.accent))
    local track = UI.Tex(s, "BACKGROUND", T.border)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
    local fill = UI.Tex(s, "BORDER", T.accent)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")
    fill:SetHeight(4)
    s:SetValue(get())
    s:SetScript("OnValueChanged", function(self, v)
        v = floor(v + 0.5)
        if v ~= get() then set(v) end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d) end)
    return s
end

-- =====================================================================
--  2. MAIN FRAME
-- =====================================================================
local frame = CreateFrame("Frame", "ForeverGoldRouterFrame", UIParent, BT)
UI.frame = frame
frame:SetSize(W, H)
frame:SetScale(C.frame.scale)
frame:SetPoint("CENTER")
frame:SetFrameStrata("HIGH")
frame:SetToplevel(true)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
UI.Skin(frame, T.background, T.border)
frame:Hide()
-- saved opacity: applied once settings are loaded, and to every panel made later (UI.Skin)
ns.On("READY", function() UI.ApplyWindowOpacity() end)
tinsert(UISpecialFrames, "ForeverGoldRouterFrame") -- ESC closes it

frame:SetScript("OnDragStart", frame.StartMoving)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    ns.db.position = { point, relPoint, x, y }
end)

-- ---------------------------------------------------------------------
--  Window size: drag the bottom-right grip to scale the whole window
--  (everything grows together, so the layout never breaks).
-- ---------------------------------------------------------------------
local MIN_SCALE, MAX_SCALE = 0.7, 1.6

-- Change the scale but keep the window's top-left corner where it is
function UI.SetWindowScale(scale)
    scale = math.max(MIN_SCALE, math.min(MAX_SCALE, scale))
    local old = frame:GetScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    frame:SetScale(scale)
    if left and top then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / scale, top * old / scale)
        ns.db.position = { "TOPLEFT", "BOTTOMLEFT", left * old / scale, top * old / scale }
    end
    ns.db.windowScale = scale
    if UI.FitToScreen then UI.FitToScreen() end
end

function UI.ResetWindow()
    ns.db.windowScale, ns.db.position, ns.db.windowSize = nil, nil, nil
    frame:SetSize(W, H)
    frame:SetScale(C.frame.scale)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER")
end

-- Real resizing: width and height separately, never smaller than normal
local MAX_W, MAX_H = 1600, 1150
frame:SetResizable(true)

-- Never bigger than the screen (at the window's scale): the resize corner
-- must always stay reachable.
local function ScreenMax()
    local ui, own = UIParent:GetEffectiveScale(), frame:GetEffectiveScale()
    if not ui or not own or own == 0 then return MAX_W, MAX_H end
    local sw = (UIParent:GetWidth() or MAX_W) * ui / own - 20
    local sh = (UIParent:GetHeight() or MAX_H) * ui / own - 20
    return math.max(W * 0.6, math.min(MAX_W, sw)), math.max(H * 0.6, math.min(MAX_H, sh))
end
local function ApplyBounds()
    local mw, mh = ScreenMax()
    local minW, minH = math.min(W, mw), math.min(H, mh)
    if frame.SetResizeBounds then frame:SetResizeBounds(minW, minH, mw, mh)
    elseif frame.SetMinResize then frame:SetMinResize(minW, minH); frame:SetMaxResize(mw, mh) end
    return mw, mh, minW, minH
end
ApplyBounds()

-- Re-flow everything that depends on the window size
local function Relayout()
    local w = frame:GetWidth()
    for _, cards in ipairs(UI.statRows or {}) do LayoutStatRow(cards, w) end
    for _, list in ipairs(UI.allLists or {}) do
        local h = list:GetHeight()
        if h and h > 0 then list:Build(h) end
    end
    if UI.Refresh then UI.Refresh() end
end
UI.Relayout = Relayout
frame:SetScript("OnSizeChanged", function()
    if UI.LayoutTabs then UI.LayoutTabs() end
    if frame.relayoutPending then return end
    frame.relayoutPending = true
    C_Timer.After(0.05, function() frame.relayoutPending = false; Relayout() end)   -- once per drag step
end)

function UI.SetWindowSize(w, h)
    local mw, mh, minW, minH = ApplyBounds()
    w = math.max(minW, math.min(mw, w or W))
    h = math.max(minH, math.min(mh, h or H))
    frame:SetSize(w, h)
    if ns.db then ns.db.windowSize = (w == W and h == H) and nil or { w, h } end
end

-- Shrink the window if it no longer fits (smaller screen, bigger scale...)
function UI.FitToScreen()
    UI.SetWindowSize(frame:GetWidth(), frame:GetHeight())
    -- and pull it back inside the screen
    local top, bottom = frame:GetTop(), frame:GetBottom()
    if top and bottom and bottom < 0 then
        local left = frame:GetLeft() or 0
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, frame:GetHeight() + 10)
    end
end

local sizeGrip = CreateFrame("Button", nil, frame)
sizeGrip:SetSize(16, 16)
sizeGrip:SetPoint("BOTTOMRIGHT", -2, 2)
sizeGrip:SetFrameLevel(frame:GetFrameLevel() + 20)
sizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
sizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
sizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
local startX, startScale, startWidth, scaling
sizeGrip:SetScript("OnMouseDown", function()
    if IsControlKeyDown() then
        -- Ctrl + drag: scale everything (bigger text), like before
        scaling = true
        startX = GetCursorPosition() / UIParent:GetEffectiveScale()
        startScale = frame:GetScale()
        startWidth = frame:GetWidth() * startScale
        sizeGrip:SetScript("OnUpdate", function()
            local x = GetCursorPosition() / UIParent:GetEffectiveScale()
            UI.SetWindowScale(startScale * (startWidth + (x - startX)) / startWidth)
        end)
    else
        -- drag: resize width and height (more rows, wider columns)
        scaling = false
        ApplyBounds()
        frame:StartSizing("BOTTOMRIGHT")
    end
end)
sizeGrip:SetScript("OnMouseUp", function()
    sizeGrip:SetScript("OnUpdate", nil)
    if not scaling then
        frame:StopMovingOrSizing()
        UI.SetWindowSize(frame:GetWidth(), frame:GetHeight())
        local point, _, relPoint, x, y = frame:GetPoint()
        ns.db.position = { point, relPoint, x, y }
    end
end)
sizeGrip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Drag to resize the window", 1, 1, 1)
    GameTooltip:AddLine("Taller = more rows, wider = more room for names.", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Ctrl + drag = scale everything (bigger text).", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("/flag resetwindow puts it back to normal.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
sizeGrip:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- Header ---------------------------------------------------------------
local accentLine = UI.Tex(frame, "ARTWORK", T.accent)
accentLine:SetPoint("TOPLEFT", 1, -1); accentLine:SetPoint("TOPRIGHT", -1, -1); accentLine:SetHeight(2)

local logo = frame:CreateTexture(nil, "ARTWORK")
logo:SetSize(32, 32)
logo:SetPoint("TOPLEFT", PAD, -14)
logo:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local title = UI.Text(frame, FS.title, T.text)
title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -1)
title:SetText(ns.ColorText("FLAG", T.accent))
-- what the letters stand for, small next to the name
local tagline = UI.Text(frame, FS.small, T.muted)
tagline:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 3)
tagline:SetText("Farming  -  Leveling  -  Auctions  -  Gear")
tagline:Hide()   -- a calmer header: the name's meaning is on CurseForge and in the addon list

local subtitle = UI.Text(frame, FS.small, T.muted)
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
-- hover the line for the details (kept out of the header so it stays short)
local subtitleHit = CreateFrame("Frame", nil, frame)
subtitleHit:SetPoint("TOPLEFT", subtitle, "TOPLEFT", 0, 2)
subtitleHit:SetPoint("BOTTOMRIGHT", subtitle, "BOTTOMRIGHT", 0, -2)
-- The tooltip says plainly where THIS player's prices come from, so old
-- prices don't look like a broken addon.
local function PriceHelp()
    local hs = ns.Feature("hourlyStatus") and ns.HourlyStatus and ns.HourlyStatus()
    local live = "At the Auction House FLAG always checks live prices of your items, price gaps, flips and your own auctions."
    if hs == "updated" then
        return "FLAG was just updated", "Updating FLAG replaces its price file with the prices that come with the update. Your hourly helper is still installed - nothing to download again: it puts the hourly prices back at its next run (within the hour). Then click \"Load new prices\" or /reload. " .. live
    end
    if ns.NewerPricesWaiting and ns.NewerPricesWaiting() then
        return "Newer prices may be ready", "These prices are an hour old or more, so the hourly helper has probably downloaded newer ones. WoW only loads an addon's files when you log in or /reload: click the green \"Load new prices\" button (or here). If nothing changes, the helper hasn't fetched new ones yet - try again later. " .. live
    elseif hs == "on" then
        return "Hourly prices are on", "Blizzard publishes the whole Auction House about once an hour; the hourly helper on your PC downloads it. WoW loads it when you log in or /reload. " .. live
    elseif hs == "late" then
        return "FLAG is working - the price file is just old", "The hourly helper is installed but hadn't downloaded new prices when you logged in (PC was off or asleep, or the helper just woke up). Wait a few minutes, then /reload. Still old? Click here for help. " .. live
    end
    return "FLAG is working - prices come with each FLAG update", "Without the hourly helper, FLAG has the prices from the day your FLAG version came out. WoW addons can't download anything themselves. For new prices every hour, install the free hourly helper (one small file, Windows): click here. " .. live
end
subtitleHit:EnableMouse(true)
subtitleHit:SetScript("OnEnter", function(self)
    local t, body = PriceHelp()
    local house = ns.HouseStatusText and ns.HouseStatusText()
    if house then body = body .. "\n\nYour auction house: " .. house end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(t, 1, 0.78, 0.25)
    GameTooltip:AddLine(body, 0.9, 0.9, 0.9, true)
    GameTooltip:Show()
end)
subtitleHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
-- click: load newer prices if they're waiting, else how to get hourly prices
subtitleHit:SetScript("OnMouseUp", function()
    if ns.NewerPricesWaiting and ns.NewerPricesWaiting() then
        if not InCombatLockdown() then ReloadUI() end
        return
    end
    local hs = ns.Feature("hourlyStatus") and ns.HourlyStatus and ns.HourlyStatus()
    if hs ~= "on" and UI.ShowHourlyWindow then UI.ShowHourlyWindow() end
end)

local closeBtn = UI.Button(frame, "x", 26, 26, "ghost", function() frame:Hide() end)
closeBtn:SetPoint("TOPRIGHT", -PAD, -16)
closeBtn.tooltip = "Close (Esc)"

-- "Restore" button like Windows: back to the normal size and position
local sizeBtn = UI.Button(frame, "", 26, 26, "ghost", function()
    UI.ResetWindow()
    if UI.Relayout then UI.Relayout() end
end)
sizeBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
sizeBtn.tooltip = "Normal size and position (undo resizing and scaling)"
do
    -- icon: two overlapping square outlines, drawn with 1px lines
    local function Square(x, y, size)
        local c = T.text
        local function Line(w, h, px, py)
            local t = sizeBtn:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(c[1], c[2], c[3], 0.9)
            t:SetSize(w, h)
            t:SetPoint("TOPLEFT", sizeBtn, "TOPLEFT", px, -py)
        end
        Line(size, 1, x, y); Line(size, 1, x, y + size - 1)       -- top, bottom
        Line(1, size, x, y); Line(1, size, x + size - 1, y)       -- left, right
    end
    Square(10, 7, 9)    -- back square (top right)
    Square(7, 10, 9)    -- front square (bottom left)
end

-- A real button when newer AH prices are waiting on disk (the game only loads
-- them on /reload). Players didn't find the click on the price line.
local reloadBtn = UI.Button(frame, "Load new prices", 124, 22, "primary", function()
    if InCombatLockdown() then ns.Print("Can't reload during a fight - try again after it."); return end
    ReloadUI()
end)
reloadBtn.tooltip = "Loads the newest Auction House prices the hourly helper has downloaded. The game only loads them on a reload (same as typing /reload) - takes a few seconds. If the helper hasn't fetched newer ones yet, the prices stay the same: try again a bit later."
reloadBtn:Hide()
UI.reloadPricesBtn, UI._subtitle = reloadBtn, subtitle   -- (tests)
-- the button should appear while the window stays open (prices age as you play)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(60, function() if frame:IsShown() and UI.UpdateHeader then UI.UpdateHeader() end end)
end

local placePill = UI.Pill(frame)
placePill:SetPoint("RIGHT", sizeBtn, "LEFT", -10, 0)
local neutralPill = UI.Pill(frame)
neutralPill:SetPoint("RIGHT", placePill, "LEFT", -8, 0)

local function DataAgeText()
    local d = ns.MarketData()
    if d.source == "sample" then
        return ns.ColorText("Sample prices - run sync_trends.py for live market data", T.accent)
    end
    if not d.lastSync then return "No market data loaded" end
    -- age of Blizzard's own snapshot (what really matters), else of our sync
    -- one short status line; hover it for the whole story (PriceHelp)
    local hours = (time() - (d.dataTime or d.lastSync)) / 3600
    local age
    if hours < 1 then age = floor(hours * 60) .. " min"
    elseif hours < 48 then age = floor(hours) .. "h"
    else age = floor(hours / 24) .. " days" end
    local house = ns.HouseStatusText and ns.HouseStatusText()
    local where = format("%s %s", string.upper(d.region or "?"), house or (d.faction or ""))
    local hs = ns.Feature("hourlyStatus") and ns.HourlyStatus and ns.HourlyStatus()
    local live = ns.atAH and ns.ColorText("  -  live", T.positive) or ""
    local text = format("Prices %s old  -  %s", age, where)
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    if d.faction and mine and (mine == "Alliance" or mine == "Horde") and mine ~= d.faction then
        return ns.ColorText(format("These prices are for the %s AH - you're %s", d.faction, mine), T.negative)
    end
    if ns.NewerPricesWaiting and ns.NewerPricesWaiting() then
        -- the file only loads on /reload: the green button next to this says so
        return ns.ColorText(text .. "  -  newer ones ready", T.accent) .. live
    end
    if hs == "on" then
        return (hours > 6 and ns.ColorText(text, T.negative) or text) .. ns.ColorText("  -  hourly", T.positive) .. live
    end
    if hs == "late" then
        return ns.ColorText(text .. "  -  helper hasn't updated yet", T.accent) .. live
    end
    -- no helper: prices from the FLAG update - not an error, so muted
    return ns.ColorText(text, hours > 3 and T.accent or T.muted) .. ns.ColorText("  -  hourly prices?", T.info) .. live
end

function UI.UpdateHeader()
    subtitle:SetText(DataAgeText())
    -- one status chip: where you are (and the neutral AH's bigger cut in the same chip)
    if ns.atAH and ns.neutralAH then placePill:Set("NEUTRAL AH  -  15% CUT", T.negative)
    elseif ns.atAH then placePill:Set("AUCTION HOUSE", T.positive)
    elseif ns.atMerchant then placePill:Set("VENDOR", T.accent)
    elseif ns.atBank then placePill:Set("BANK", T.info)
    else placePill:Set(nil) end
    neutralPill:Set(nil)

    -- "Load new prices" goes left of the pills (or of the header buttons)
    local waiting = ns.NewerPricesWaiting and ns.NewerPricesWaiting()
    reloadBtn:ClearAllPoints()
    local before = (neutralPill:IsShown() and neutralPill) or (placePill:IsShown() and placePill)
    if before then reloadBtn:SetPoint("RIGHT", before, "LEFT", -8, 0)
    else reloadBtn:SetPoint("RIGHT", UI.settingsBtn or UI.notesBtn or sizeBtn, "LEFT", -10, 0) end
    reloadBtn:SetShown(waiting and true or false)

    -- the two header lines stop before the buttons and pills ("..." when the window is narrow)
    local stop = (waiting and reloadBtn) or (neutralPill:IsShown() and neutralPill) or (placePill:IsShown() and placePill)
        or UI.settingsBtn or UI.notesBtn or sizeBtn
    subtitle:ClearAllPoints()
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetPoint("RIGHT", stop, "LEFT", -10, 0)
    tagline:ClearAllPoints()
    tagline:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 3)
    tagline:SetPoint("RIGHT", stop, "LEFT", -10, 0)
end

-- Tabs -----------------------------------------------------------------
-- Tab name + what it does (shown when you hover the tab).
local TABS = {
    { "Post to AH", "Items in your bags worth more on the Auction House. Click Post Next Item once per auction. Right-click an item to keep it (never posted)." },
    { "Vendor & DE", "Gray junk and items worth more at a vendor (one button sells them all), plus gear worth more disenchanted." },
    { "Market",     "Market tips: price gaps with Blackwater, flips, crafting, best items to farm, gear deals, trends - and your price Alerts. The number = price alerts that triggered." },
    { "Farming",    "Which mobs drop the most gold per kill, where they are, and your own loot records. Click a row for a map pin." },
    { "Professions", "Cheapest way to level your crafting professions to 300 at your AH prices: step by step, shopping list, and the gold it costs." },
    { "Gear",       "Is it an upgrade? Compare two items stat by stat for your spec, see upgrades in your bags, and what each stat is worth. The number = upgrades in your bags." },
    { "XP",         "Leveling: XP per hour, time to level, XP waiting in completed quests, rested XP and how long each level took." },
    { "My Gold",    "This session's gold per hour, gold waiting in mail, and your auctions (sold, expired, undercut). The number = your auctions that got undercut." },
    { "Settings",   "Every option in one place: selling, prices, display, reminders, gear and the XP bar." },
    { "Patch notes", "What's new in each version of FLAG, with dates." },
    { "Battlegrounds", "Your battleground history from the game's own scoreboard: wins, top healer / top damage, your place on your team, per battleground and per game." },
}
-- a small picture on each tab: quicker to find than the word
local TAB_ICONS = {
    [1] = "Interface\\Icons\\INV_Misc_Coin_17", [2] = "Interface\\Icons\\INV_Enchant_DustArcane",
    [3] = "Interface\\Icons\\INV_Misc_Spyglass_02", [4] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    [5] = "Interface\\Icons\\Trade_BlackSmithing", [6] = "Interface\\Icons\\INV_Chest_Plate06",
    [7] = "Interface\\Icons\\INV_Misc_Book_09", [8] = "Interface\\Icons\\INV_Misc_Coin_02",
    [11] = (UnitFactionGroup and UnitFactionGroup("player") == "Alliance") and "Interface\\Icons\\INV_BannerPVP_02" or "Interface\\Icons\\INV_BannerPVP_01",
}
-- 9 and 10 are the header buttons (Settings, What's new); 11 is a real tab, shown after My Gold
local function IsTab(i) return i <= 8 or i == 11 end
local TAB_ORDER = { 1, 2, 3, 4, 5, 6, 7, 8, 11 }
local tabButtons, pages = {}, {}
UI.activeTab = 1

local tabBar = CreateFrame("Frame", nil, frame)
tabBar:SetPoint("TOPLEFT", 0, -HEADER_H)
tabBar:SetPoint("TOPRIGHT", 0, -HEADER_H)
tabBar:SetHeight(TABS_H)
local tabLine = UI.Tex(tabBar, "ARTWORK", T.border)
tabLine:SetPoint("BOTTOMLEFT"); tabLine:SetPoint("BOTTOMRIGHT"); tabLine:SetHeight(1)

-- Tabs in a theme: plates (the chosen one glows); Clean: text + gold underline
local tabHover = setmetatable({}, { __mode = "k" })
function UI.PaintTabs()
    local K = ns.ThemeKit
    for i, tab in ipairs(tabButtons) do
      if IsTab(i) and rawget(tab, "sep") then   -- 9 and 10 are header buttons, not tabs
        local active = (i == UI.activeTab)
        local art = K and K.Name() and K.PaintTab(tab, active, tabHover[tab])
        if not art and K then K.ClearButton(tab) end   -- flat tabs: no plates
        tab.underline:SetShown(active and not art)
        tab.sep:SetShown(not art and rawget(tab, "sepWanted") and true or false)
      end
    end
end

function UI.SelectTab(index)
    UI.activeTab = index
    for i, tab in ipairs(tabButtons) do
        local active = (i == index)
        tab.label:SetTextColor(unpack(active and T.text or T.muted))
        local ic = rawget(tab, "icon")
        if ic then ic:SetDesaturated(not active); ic:SetAlpha(active and 1 or 0.55) end
        -- header buttons (cog, What's new) show "chosen" through their art in a theme
        tab.underline:SetShown(active and not (not IsTab(i) and ns.ThemeKit and ns.ThemeKit.Name()))
        if tab.SetSelected then tab:SetSelected(active) end
        if pages[i] then pages[i]:SetShown(active) end
    end
    UI.PaintTabs()
    UI.Refresh()
end

for i, def in ipairs(TABS) do
    local name, tip = def[1], def[2]
    local tab = CreateFrame("Button", nil, tabBar)
    tab.label = UI.Text(tab, FS.normal + 1, T.muted, "CENTER")
    tab.label:SetText(name)
    if TAB_ICONS[i] then
        tab.icon = tab:CreateTexture(nil, "ARTWORK")
        tab.icon:SetSize(14, 14)
        tab.icon:SetTexture(TAB_ICONS[i])
        tab.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tab.icon:SetPoint("RIGHT", tab.label, "LEFT", -5, 0)
        tab.icon:SetDesaturated(true); tab.icon:SetAlpha(0.55)
    end
    tab.count = UI.Text(tab, FS.small, T.accent)
    tab.count:SetPoint("LEFT", tab.label, "RIGHT", 5, 0)
    tab:SetHeight(TABS_H)
    -- thin divider on the tab's right edge
    tab.sep = UI.Tex(tab, "ARTWORK", T.border)
    tab.sep:SetSize(1, 14)
    tab.sep:SetPoint("RIGHT", tab, "RIGHT", 0, 1)
    tab.underline = UI.Tex(tab, "OVERLAY", T.accent)
    tab.underline:SetPoint("BOTTOMLEFT"); tab.underline:SetPoint("BOTTOMRIGHT"); tab.underline:SetHeight(2)
    tab:SetScript("OnClick", function() UI.SelectTab(i) end)
    tab:SetScript("OnEnter", function(self)
        tabHover[self] = true; UI.PaintTabs()
        self.label:SetTextColor(unpack(T.text))
        if rawget(self, "icon") then self.icon:SetAlpha(1) end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(name, 1, 0.78, 0.25)
        GameTooltip:AddLine(tip, 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function(self)
        tabHover[self] = nil; UI.PaintTabs()
        GameTooltip:Hide()
        if UI.activeTab ~= i then
            self.label:SetTextColor(unpack(T.muted))
            if rawget(self, "icon") then self.icon:SetAlpha(0.55) end
        end
    end)
    tabButtons[i] = tab
end

if tabBar.SetClipsChildren then tabBar:SetClipsChildren(true) end   -- a tab can never stick out of the window

-- Lay the tabs out across the window. Roomy by default; in a narrow window the
-- padding shrinks first, then the font, so tabs never touch each other.
local function LayoutTabs()
    local shown = {}
    for _, i in ipairs(TAB_ORDER) do if tabButtons[i] and tabButtons[i]:IsShown() ~= false then shown[#shown + 1] = tabButtons[i] end end
    local avail = (frame:GetWidth() or W) - PAD * 2
    local fonts = { FS.normal + 1, FS.normal, FS.small + 1 }
    local pad, size, icons
    for _, withIcons in ipairs({ true, false }) do
        icons = withIcons
        for _, fsz in ipairs(fonts) do
            for _, t in ipairs(shown) do t.label:SetFont(C.font, fsz, UI.TextFlags()) end
            local natural = 0
            for _, t in ipairs(shown) do
                natural = natural + t.label:GetStringWidth() + ((t.count:GetText() or "") ~= "" and t.count:GetStringWidth() + 5 or 0)
                    + ((icons and rawget(t, "icon")) and 19 or 0)
            end
            -- padding on each side of a label: 18 when there's room, never under 7
            pad = math.floor((avail - natural) / (#shown * 2))
            size = fsz
            if pad >= 7 then break end
        end
        if pad >= 7 then break end
    end
    for _, t in ipairs(shown) do if rawget(t, "icon") then t.icon:SetShown(icons) end end
    -- even the smallest font leaves under 7: squeeze the padding (down to 2)
    -- so the last tabs stay inside the window
    pad = math.max(pad < 7 and 2 or 7, math.min(18, pad))
    local x = PAD
    for n, t in ipairs(shown) do
        local extra = (t.count:GetText() or "") ~= "" and t.count:GetStringWidth() + 5 or 0
        local iconW = (icons and rawget(t, "icon")) and 19 or 0
        local w = t.label:GetStringWidth() + extra + iconW + pad * 2
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", tabBar, "BOTTOMLEFT", x, 0)
        t:SetWidth(w)
        t.label:ClearAllPoints()
        t.label:SetPoint("LEFT", t, "LEFT", pad + iconW, 0)
        t.sepWanted = n < #shown
        t.sep:SetShown(t.sepWanted and not (ns.ThemeKit and ns.ThemeKit.Name()))
        x = x + w
    end
end
UI.LayoutTabs = LayoutTabs

-- Patch notes: a "What's new" button in the header, not a 10th tab
do
    tabButtons[10]:Hide()
    local nb = UI.Button(frame, "What's new", 96, 26, "ghost", function()
        if frame:IsShown() and UI.activeTab == 10 then UI.SelectTab(1) else UI.Show(10) end
    end)
    nb:SetPoint("RIGHT", sizeBtn, "LEFT", -6, 0)
    nb.tooltip = TABS[10][2]
    nb.underline = UI.Tex(nb, "OVERLAY", T.accent)
    nb.underline:SetPoint("BOTTOMLEFT", 1, 1); nb.underline:SetPoint("BOTTOMRIGHT", -1, 1); nb.underline:SetHeight(2)
    nb.underline:Hide()
    -- "NEW" badge on the top-right corner after an update
    nb.badge = CreateFrame("Frame", nil, nb, BT)
    nb.badge:SetPoint("CENTER", nb, "TOPRIGHT", -18, -1); nb.badge:SetSize(32, 14)   -- inside the button: never over the next one
    nb.badge:SetFrameLevel(nb:GetFrameLevel() + 3)
    UI.solid[nb.badge] = true   -- dark text on gold: no see-through, no outline
    UI.Skin(nb.badge, T.accent, T.accent)
    nb.count = UI.Text(nb.badge, FS.small - 2, T.background or { 0, 0, 0 }, "CENTER")
    UI.solid[nb.count] = true
    nb.count:SetPoint("CENTER")
    nb.badge:Hide()
    tabButtons[10] = nb
    UI.notesBtn = nb

    -- Settings: a cog next to "What's new", not a tab
    tabButtons[9]:Hide()
    local sb = UI.Button(frame, "", 26, 26, "ghost", function()
        if frame:IsShown() and UI.activeTab == 9 then UI.SelectTab(1) else UI.Show(9) end
    end)
    sb:SetPoint("RIGHT", nb, "LEFT", -6, 0)
    sb.tooltip = "Settings - " .. TABS[9][2]
    local cog = sb:CreateTexture(nil, "OVERLAY")
    cog:SetSize(16, 16)
    cog:SetPoint("CENTER")
    cog:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    sb.underline = UI.Tex(sb, "OVERLAY", T.accent)
    sb.underline:SetPoint("BOTTOMLEFT", 1, 1); sb.underline:SetPoint("BOTTOMRIGHT", -1, 1); sb.underline:SetHeight(2)
    sb.underline:Hide()
    tabButtons[9] = sb
    UI.settingsBtn = sb

    placePill:ClearAllPoints()
    placePill:SetPoint("RIGHT", sb, "LEFT", -10, 0)
    LayoutTabs()
end

-- A small label next to a tab's name (e.g. "NEW"); nil clears it
function UI.SetTabBadge(index, text)
    local tab = tabButtons[index]
    if tab then tab.count:SetText(text or "") end
    if IsTab(index) and UI.LayoutTabs then UI.LayoutTabs() end
    if tab and tab.badge then tab.badge:SetShown(text ~= nil and text ~= "") end
end

-- index = which tab this page belongs to (1 = Post to AH ... 6 = Settings)
local function NewPage(index)
    local page = CreateFrame("Frame", nil, frame)
    page:SetPoint("TOPLEFT", 0, -PAGE_TOP)
    page:SetPoint("BOTTOMRIGHT", 0, 0)
    page:Hide()
    pages[index] = page
    return page
end

-- Standard page body: stat cards on top, list in the middle, footer below.
local function PageList(page, columns, render, emptyText, footerH, onClick, top)
    footerH = footerH or FOOTER_H
    local list = UI.List(page, columns, render, emptyText, onClick)
    top = top or (PAD + STATS_H + 10)
    list:SetPoint("TOPLEFT", PAD, -top)
    list:SetPoint("BOTTOMRIGHT", -PAD, footerH)
    list:Build(H - PAGE_TOP - top - footerH)
    return list
end

local function Footer(page, footerH)
    local footer = CreateFrame("Frame", nil, page)
    footer:SetPoint("BOTTOMLEFT"); footer:SetPoint("BOTTOMRIGHT")
    footer:SetHeight(footerH or FOOTER_H)
    local line = UI.Tex(footer, "ARTWORK", T.border)
    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT"); line:SetHeight(1)
    return footer
end

local function TrendText(pct)
    -- exactly 0 almost always means "no 24h history yet", so show a dash
    if not pct or pct == 0 then return ns.ColorText("-", T.muted) end
    local color = pct >= C.trendHotPct and C.buckets.HOLD_TREND.color or (pct < 0 and T.negative or T.text)
    return ns.ColorText(ns.Pct(pct, true), color)
end

-- Shared with the other tab files (Farming.lua, Alerts.lua).
UI.NewPage, UI.PageList, UI.Footer, UI.TrendText = NewPage, PageList, Footer, TrendText
UI.Layout = { W = W, H = H, PAD = PAD, STATS_H = STATS_H, FOOTER_H = FOOTER_H, PAGE_TOP = PAGE_TOP, ROW_H = ROW_H }
UI.DB = DB

-- =====================================================================
--  3. PAGES
-- =====================================================================

-- ---------------------------------------------------------------------
--  PAGE 1: POST QUEUE
-- ---------------------------------------------------------------------
do
    local page = NewPage(1)
    local stats = UI.StatRow(page, 3)

    local list = PageList(page, {
        { title = "Item" },
        { title = "Qty",       width = 40 },
        { title = "Price each", width = 118, tip = "The price each item is posted at (what buyers see on the AH)." },
        { title = "You get",   width = 108, tip = "Gold you receive for the whole stack, AFTER the AH keeps its 5% cut." },
        { title = "vs Vendor", width = 82, tip = "How much more the AH pays than a vendor. +50% means 1.5x the vendor price." },
        { title = "Sells/day", width = 96, tip = "How many sell per day on your AH, and the chance yours sells before it expires." },
    }, function(row, e)
        local tag = e.bucket == "HOLD_TREND" and ns.ColorText("  HOT", C.buckets.HOLD_TREND.color) or ""
        if e.live then tag = tag .. ns.ColorText("  LIVE", T.positive) end
        row.cols[1]:SetText(UI.ItemName(e) .. tag)
        row.cols[2]:SetText(e.count)
        row.cols[3]:SetText(ns.Money(e.ahUnit or 0, (e.ahUnit or 0) >= 1000000))   -- exact post price (copper under 100g)
        row.cols[4]:SetText(ns.Money(e.netAH, true))
        row.cols[5]:SetText(e.profitPct and ns.ColorText(e.profitPct > 999 and ">999%" or ns.Pct(e.profitPct, true), T.positive)
            or ns.ColorText("no vendor", T.muted))   -- e.g. enchanting dust: vendors don't buy it
        local m = ns.GetMarket(e.itemID)
        if m and m.sold then
            local pct = e.sellChance and floor(e.sellChance * 100 + 0.5)
            local color = not pct and T.text or (pct >= 50 and T.positive or (pct >= 20 and T.accent or T.negative))
            -- 29411 -> "29.4k" so the column always fits
            local sold = m.sold >= 10000 and format("%.1fk", m.sold / 1000):gsub("%.0k", "k") or tostring(math.floor(m.sold + 0.5))
            row.cols[6]:SetText(ns.ColorText(sold .. (pct and format(" (%d%%)", pct) or ""), color))
        else
            row.cols[6]:SetText(ns.ColorText("?", T.muted))
        end
    end, "Nothing worth posting right now.\nItems appear here when the AH pays more than a vendor by your minimum profit.", 100,
    function(e, button)   -- click: search it at the AH; right-click: keep it (never posted)
        if button == "RightButton" and e.itemID then ns.ToggleKeep(e.itemID, e.name, e.link)
        else UI.SearchAH(e) end
    end)
    list:SetEmptyAction("Open Vendor & DE", function() UI.SelectTab(2) end, "Interface\\Icons\\INV_Misc_Coin_02")

    local footer = Footer(page, 100)
    -- The Post button never moves, so you can click it over and over.
    local postBtn = UI.Button(footer, "Post Next Item", 230, 48, "primary", function() ns.PostNext() end)
    postBtn:SetPoint("BOTTOMRIGHT", -PAD, 8)   -- leaves room for the "All items" switch above
    postBtn.tooltip = "Posts the highlighted item. One click = one auction (Blizzard rule).\nTip: bind a key in Options > Keybindings > AddOns > FLAG."
    local skipBtn = UI.Button(footer, "Skip", 80, 48, "ghost", function() ns.SkipNext() end)
    skipBtn:SetPoint("RIGHT", postBtn, "LEFT", -8, 0)
    skipBtn.tooltip = "Hide this item from the queue until you leave the auction house."
    -- Cancel one undercut auction per click (next to the price buttons, left of Skip)
    local cancelBtn = UI.Button(footer, "Cancel undercut", 150, 24, "ghost", function(self)
        ns.CancelNextUndercut()
        if self:IsMouseOver() and ns.CancelNextText then   -- tooltip shows the NEXT one now
            self.tooltip = ns.CancelNextText()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    cancelBtn:SetPoint("TOPRIGHT", skipBtn, "TOPLEFT", -8, -22)   -- same row as the price buttons
    cancelBtn:HookScript("OnEnter", function(self)
        if ns.CancelNextText then
            self.tooltip = ns.CancelNextText()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    cancelBtn:Hide()

    local nextLabel = UI.Text(footer, FS.small, T.muted)
    nextLabel:SetPoint("TOPLEFT", PAD, -12)
    local nextText = UI.Text(footer, FS.normal + 1, T.text)
    nextText:SetPoint("TOPLEFT", nextLabel, "BOTTOMLEFT", 0, -5)
    nextText:SetPoint("RIGHT", skipBtn, "LEFT", -12, 0)

    -- Price row: -5% -1% +1% +5% buttons, then a line explaining the price.
    local priceButtons = {}
    local px = PAD
    for _, step in ipairs(C.priceSteps) do
        local label = (step > 0 and "+" or "") .. step .. "%"
        local b = UI.Button(footer, label, 46, 24, "ghost", function() ns.AdjustNextPrice(step) end)
        b:SetPoint("TOPLEFT", px, -66)
        b.tooltip = "Change the next item's price by " .. label .. " (remembered for this item this session)."
        px = px + 50
        priceButtons[#priceButtons + 1] = b
    end
    local resetPrice = UI.Button(footer, "Reset", 52, 24, "ghost", function() ns.ResetNextPrice() end)
    resetPrice:SetPoint("TOPLEFT", px, -66)
    resetPrice.tooltip = "Back to the \"All items\" setting for this item."
    priceButtons[#priceButtons + 1] = resetPrice
    local matchBtn = UI.Button(footer, "Match", 58, 24, "ghost", function() ns.SetNextPriceMode("match") end)
    matchBtn:SetPoint("LEFT", resetPrice, "RIGHT", 4, 0)
    matchBtn.tooltip = "Post at exactly the cheapest price on the AH right now."
    priceButtons[#priceButtons + 1] = matchBtn
    local undercutBtn = UI.Button(footer, "Undercut", 72, 24, "ghost", function() ns.SetNextPriceMode("undercut") end)
    undercutBtn:SetPoint("LEFT", matchBtn, "RIGHT", 4, 0)
    undercutBtn.tooltip = "Post 1 copper below the cheapest price, so yours sells first."
    priceButtons[#priceButtons + 1] = undercutBtn
    -- "All items" pricing switch (saved): Smart / Match all / Undercut all
    local allLabel = UI.Text(footer, FS.small, T.muted)
    allLabel:SetText("ALL ITEMS:")
    local allMode = UI.Segmented(footer, {
        { label = "Smart", value = "smart" },
        { label = "Match all", value = "match" },
        { label = "Undercut all", value = "undercut" },
        { label = "Sure sell", value = "sure" },
    }, function() return UI.DB().priceMode or "smart" end,
    function(v) ns.SetOption("priceMode", v) end, 86)
    allMode:SetPoint("TOPRIGHT", footer, "TOPRIGHT", -PAD, -4)
    allMode:SetScale(0.85)
    allLabel:SetPoint("RIGHT", allMode, "LEFT", -6, 0)
    for _, b in ipairs(allMode.buttons) do
        b.tooltip = ({
            smart = "Market price + smart pricing (fast sellers +10%, slow sellers -5%).",
            match = "Every item posts at exactly the cheapest price on the AH.",
            undercut = "Every item posts 1 copper below the cheapest price, so yours sell first.",
            sure = "Highest price that should still sell before the auction ends: compares how many are listed cheaper with how many sell per day (counting only half, to be safe). Falls back to 1c under cheapest.",
        })[b.value]
    end

    local priceInfo = UI.Text(footer, FS.small, T.muted)
    priceInfo:SetPoint("TOPLEFT", nextText, "BOTTOMLEFT", 0, -5)
    priceInfo:SetPoint("RIGHT", skipBtn, "LEFT", -12, 0)

    local function AdjText(pct, why)
        if not pct or pct == 0 then return nil end
        local color = pct > 0 and T.positive or T.negative
        return ns.ColorText((pct > 0 and "+" or "") .. pct .. "% " .. why, color)
    end

    function page:Refresh()
        local t, data = ns.totals, ns.lists.post
        stats[1]:Set("Ready to post", t.postCount or 0)
        stats[2]:SetMoney("Est. AH income", t.postNet or 0, T.accent)
        stats[3]:SetMoney("Extra vs vendor", t.postExtra or 0, T.positive, "+")

        for i, e in ipairs(data) do e.highlight = (i == 1) end
        list:SetData(data)

        local top = data[1]
        if top then
            nextLabel:SetText("NEXT UP  -  " .. C.durationLabels[ns.db.duration] .. " auction")
            -- the deposit for this auction (you get it back when it sells)
            local dep = type(top.deposit) == "number" and top.deposit > 0
                and ns.ColorText("   deposit " .. ns.Money(top.deposit), T.muted) or ""
            nextText:SetText(format("%s x%d  @ %s each%s", UI.ItemName(top), top.count, ns.Money(top.ahUnit), dep))
            local parts = { (top.live and ns.ColorText("Live AH ", T.positive) or "Synced ") .. ns.Money(top.marketUnit) }
            parts[#parts + 1] = AdjText(top.smartAdj, "(" .. string.lower(top.velocity or "?") .. " seller)")
            parts[#parts + 1] = AdjText(top.manualAdj, "(you)")
            if top.priceMode == "match" then parts[#parts + 1] = ns.ColorText("matching cheapest", T.accent)
            elseif top.priceMode == "undercut" then parts[#parts + 1] = ns.ColorText("1c under cheapest", T.accent)
            elseif top.priceMode == "sure" then parts[#parts + 1] = ns.ColorText("sure sell: " .. (top.sureNote or ""), T.accent) end
            local cheaper = ns.CheaperText(top.itemID, top.ahUnit)
            if cheaper then parts[#parts + 1] = ns.ColorText(cheaper, T.accent) end
            -- all deposits in the queue (refunded when each auction sells)
            local allDep, unknownDep = 0, false
            for _, e in ipairs(data) do
                if type(e.deposit) == "number" then allDep = allDep + e.deposit else unknownDep = true end
            end
            if allDep > 0 then
                parts[#parts + 1] = ns.ColorText("all deposits " .. ns.Money(allDep) .. (unknownDep and "+" or "") .. " (back when they sell)", T.muted)
            end
            priceInfo:SetText(table.concat(parts, "   "))
        else
            nextLabel:SetText("QUEUE")
            nextText:SetText(ns.ColorText("Empty - you're all done.", T.muted))
            priceInfo:SetText("")
        end
        for _, b in ipairs(priceButtons) do b:SetActive(top ~= nil) end

        if ns.liveStatus then nextLabel:SetText(ns.ColorText((ns.liveStatus:gsub("\n", " ")), T.positive)) end
        if not ns.atAH then
            postBtn:SetLabel("Open the Auction House")
        elseif ns.postBusy then
            postBtn:SetLabel("Posting...")
        else
            postBtn:SetLabel(top and "Post Next Item" or "Queue Empty")
        end
        postBtn:SetActive(ns.CanPost())
        allMode:Refresh()
        skipBtn:SetActive(top ~= nil)
        -- "Cancel undercut (N)": only at the AH, only when the AH can cancel
        local cuts = ns.atAH and ns.CancelCandidates and ns.CancelCandidates()
        cancelBtn:SetShown(cuts and C_AuctionHouse and C_AuctionHouse.CancelAuction and true or false)
        if cuts then
            cancelBtn:SetLabel(#cuts > 0 and format("Cancel undercut (%d)", #cuts) or "No undercuts")
            cancelBtn:SetActive(#cuts > 0)
        end
    end
end

-- ---------------------------------------------------------------------
--  PAGE 2: VENDOR CLEANUP
-- ---------------------------------------------------------------------
-- FLAG's own small dialog (WoW: Forever's StaticPopup errors on addon popups)
--   UI.Confirm(text, onYes)  -> Yes / No        UI.Confirm(text)  -> OK only
do
    local dlg = CreateFrame("Frame", "FLAGConfirmDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dlg:SetSize(440, 150)
    dlg:SetPoint("CENTER", 0, 160)
    dlg:SetFrameStrata("FULLSCREEN_DIALOG")
    dlg:EnableMouse(true)
    UI.Skin(dlg, T.panel, T.accent)
    dlg:Hide()
    tinsert(UISpecialFrames, "FLAGConfirmDialog")   -- Esc closes it
    local text = UI.Text(dlg, FS.normal, T.text, "CENTER")
    text:SetPoint("TOPLEFT", 18, -18)
    text:SetPoint("TOPRIGHT", -18, -18)
    text:SetWordWrap(true)
    local onYes
    local yes = UI.Button(dlg, "Yes", 120, 30, "primary", function() dlg:Hide(); if onYes then onYes() end end)
    local no = UI.Button(dlg, "No", 120, 30, "ghost", function() dlg:Hide() end)
    function UI.Confirm(msg, yesFn)
        onYes = yesFn
        text:SetText(msg)
        yes:ClearAllPoints(); no:ClearAllPoints()
        if yesFn then
            yes:SetLabel("Yes"); no:Show()
            yes:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -6, 14)
            no:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 6, 14)
        else
            yes:SetLabel("OK"); no:Hide()
            yes:SetPoint("BOTTOM", 0, 14)
        end
        dlg:SetHeight(math.max(120, (text:GetStringHeight() or 40) + 80))
        dlg:Show()
    end
end

do
    local page = NewPage(2)
    local stats = UI.StatRow(page, 3)

    local list = PageList(page, {
        { title = "Item" },
        { title = "Qty",    width = 40 },
        { title = "Worth",  width = 120, tip = "Vendor rows: what a vendor pays for the stack.\nDisenchant rows: average value of the materials on the AH." },
        { title = "Why",    width = 230, justify = "LEFT", tip = "Why the item is listed here. Your minimum profit rule is in Settings." },
    }, function(row, e)
        row.cols[1]:SetText(UI.ItemName(e))
        row.cols[2]:SetText(e.count)
        local why
        if e.bucket == "DISENCHANT" then
            row.cols[3]:SetText(ns.ColorText(ns.Money(e.deValue, true), C.buckets.DISENCHANT.color))
            -- "Gives Vision Dust 75%, Lesser Nether Essence 20%" (hover for prices)
            local parts = {}
            for i, m in ipairs(ns.DisenchantBreakdown(e.itemID) or {}) do
                if i > 2 then break end
                parts[#parts + 1] = (ns.GetItemInfo(m.itemID) or ("#" .. m.itemID)) .. format(" %d%%", m.chance)
            end
            why = ns.ColorText("Gives " .. table.concat(parts, ", "), T.muted)
        else
            row.cols[3]:SetText(ns.Money(e.vendorTotal, true))
            local protected = (e.quality or 0) >= C.neverSellQualityAtOrAbove
            why = ns.ColorText(protected and "Protected (quality)" or e.reason or "", protected and T.info or T.muted)
        end
        if e.bound then why = why .. ns.ColorText("  (soulbound)", T.info) end
        row.cols[4]:SetText(why)
    end, "Your bags are clean - nothing to vendor or disenchant.", nil,
    function(e, button)
        if button == "RightButton" and e.itemID then ns.ToggleKeep(e.itemID, e.name, e.link)
        else UI.SearchAH(e) end
    end)
    list:SetEmptyAction("Open Post to AH", function() UI.SelectTab(1) end, "Interface\\Icons\\INV_Misc_Bag_10_Green")

    local footer = Footer(page)
    local sellBtn = UI.Button(footer, "Vendor All Listed Items", 250, 42, "danger", function()
        local t = ns.totals
        local bound = (t.vendorBound or 0) > 0 and format("\n|cffff8040(includes %d soulbound item(s))|r", t.vendorBound) or ""
        UI.Confirm(format("Sell %d item(s) to this vendor for about %s?%s\n\n|cff999999Epic and better items are never sold.|r",
            t.vendorCount or 0, ns.Money(t.vendorTotal or 0), bound), function() ns.VendorAll() end)
    end)
    sellBtn:SetPoint("RIGHT", -PAD, 0)

    -- Tick box: also list soulbound items (vendor or disenchant, never AH)
    local soulbound = UI.Toggle(footer, "Include soulbound items", nil,
        function() return UI.DB().includeSoulbound end,
        function(v) ns.SetOption("includeSoulbound", v) end)
    soulbound:SetPoint("TOPLEFT", PAD, -10)
    UI.AddHelp(soulbound, "Include soulbound items",
        "Also check soulbound items in your bags (quest rewards, bind-on-pickup). They can't go on the AH, so they are listed for the vendor or for disenchanting, whichever pays more. Only tick this if you don't need those items anymore.")
    soulbound:SetScript("OnClick", function(self)
        ns.SetOption("includeSoulbound", not UI.DB().includeSoulbound); self:Refresh()
    end)

    local info = UI.Text(footer, FS.small, T.muted)
    info:SetPoint("BOTTOMLEFT", PAD, 12)
    info:SetPoint("RIGHT", sellBtn, "LEFT", -12, 0)
    info:SetWordWrap(true)

    function page:Refresh()
        soulbound:Refresh()
        local t = ns.totals
        stats[1]:Set("Items to vendor", t.vendorCount or 0)
        stats[2]:SetMoney("Vendor payout", t.vendorTotal or 0, T.accent)
        stats[3]:Set("Disenchant instead", (t.deCount or 0) > 0 and format("%d  (%s)", t.deCount, ns.Money(t.deValue, true)) or "0",
            C.buckets.DISENCHANT.color)

        local rows = {}
        for _, e in ipairs(ns.lists.vendor) do rows[#rows + 1] = e end
        if #ns.lists.disenchant > 0 then
            rows[#rows + 1] = { isHeader = true, color = C.buckets.DISENCHANT.color,
                text = "DISENCHANT INSTEAD  -  the materials are worth more (not sold by the button)" }
            for _, e in ipairs(ns.lists.disenchant) do rows[#rows + 1] = e end
        end
        if (t.tools or 0) > 0 then
            rows[#rows + 1] = { isHeader = true, color = T.positive,
                text = format("%d profession tool(s) always kept: %s", t.tools, table.concat(t.toolNames or {}, ", ")) }
        end
        if (t.upgrades or 0) > 0 then
            rows[#rows + 1] = { isHeader = true, color = { 0.2, 1, 0.45 },
                text = format("%d upgrade(s) for you are kept (green arrow in your bags)", t.upgrades) }
        end
        if (t.kept or 0) > 0 then
            rows[#rows + 1] = { isHeader = true, color = T.muted,
                text = format("%d item(s) you chose to keep are hidden  (FLAG Keep button on your bags to unkeep)", t.kept) }
        end
        if (t.hiddenBound or 0) > 0 then
            local de = (t.hiddenBoundDE or 0) > 0 and format(" (%d worth disenchanting)", t.hiddenBoundDE) or ""
            rows[#rows + 1] = { isHeader = true, color = T.info,
                text = format("%d soulbound item(s) hidden%s - tick \"Include soulbound items\" below to see them", t.hiddenBound, de) }
        end
        list:SetData(rows)

        if ns.selling then
            sellBtn:SetLabel("Selling...")
        elseif not ns.atMerchant then
            sellBtn:SetLabel("Visit a vendor to sell")
        else
            sellBtn:SetLabel("Vendor All Listed Items")
        end
        sellBtn:SetActive(ns.CanVendor())
        info:SetText(format("Gray junk plus items under +%d%% on the AH. Right-click an item to keep it (never sold).", ns.db.minProfitPct))
    end
end

-- ---------------------------------------------------------------------
--  PAGE 3: MARKET & ALERTS
--  One list with sections. The chips on top filter to a single section.
-- ---------------------------------------------------------------------
do
    local page = NewPage(3)
    local filter = "all"

    local list = PageList(page, {
        { title = "Item" },
        { title = "Details", width = 200, justify = "LEFT", tip = "Where to buy, what it costs, or why it is listed." },
        { title = "Price",   width = 130, tip = "Price to sell at, or the price it's listed at now." },
        { title = "Profit",  width = 86, tip = "Gold you can make (green), or the 24h price change (%). A dash means there is no 24h history yet." },
    }, function(row, e)
        -- name + grey note; if it doesn't fit, shorten the NAME so the note stays readable
        local fs, note = row.cols[1], e.note and ns.ColorText("   " .. e.note, T.muted) or ""
        fs:SetText(UI.ItemName(e) .. note)
        if note ~= "" and fs.IsTruncated and fs:IsTruncated() and e.name then
            local name = e.name
            while #name > 6 and fs:IsTruncated() do
                name = name:sub(1, #name - 2)
                fs:SetText(UI.ItemName({ itemID = e.itemID, name = name .. "..", quality = e.quality }) .. note)
            end
        end
        row.cols[2]:SetText(ns.ColorText(e.detail or "", T.muted))
        row.cols[3]:SetText(e.value or "")
        row.cols[4]:SetText(e.trendText or TrendText(e.trendPct))
    end, "No market data yet. It comes with FLAG's prices - turn on hourly prices to keep it fresh.", nil,
    function(e)   -- click: search it on the AH (when open), else map pin (Farm list)
        if UI.SearchAH(e) then return end
        if e.x and e.y and ns.SetWaypoint then ns.SetWaypoint(e.where or e.name, e.uiMapID, e.x, e.y, e.zoneName) end
    end)
    list:SetEmptyAction("Hourly prices", function() UI.ShowSettings("hourly") end, "Interface\\Icons\\INV_Misc_PocketWatch_01")

    local footer = Footer(page)
    local rescan = UI.Button(footer, "Rescan Bags", 130, 34, "ghost", function() ns.Scan() end)
    rescan:SetPoint("RIGHT", -PAD, 0)
    local info = UI.Text(footer, FS.normal, T.muted)
    info:SetPoint("LEFT", PAD, 0)
    info:SetPoint("RIGHT", rescan, "LEFT", -12, 0)
    info:SetWordWrap(true)

    local function Header(text, color) return { isHeader = true, text = text, color = color } end
    local function Note(text) return { isHeader = true, text = "     " .. text, color = T.muted } end
    local function Gain(copper) return ns.ColorText("+" .. ns.Money(copper, true), T.positive) end
    local M = function(c) return ns.Money(c, true) end

    -- Each section: key (chip), title, color, help text, empty note, and a
    -- function that returns its rows.
    local SECTIONS = {
        { key = "bank", chip = "Bank", title = "BANK GOLD ALERTS  -  your bank items spiking in price",
          color = C.buckets.BANK_ALERT.color,
          help = "Bank items whose price rose 30%+ in 24h. Withdraw and sell them.",
          empty = function()
              local hasCache = ns.db.bankCache[(UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")]
              return hasCache and "Nothing in your bank is spiking right now." or "Open your bank once so the addon can see what's inside."
          end,
          rows = function()
              local out = {}
              for _, e in ipairs(ns.lists.bankAlerts) do
                  e.detail = "In bank x" .. e.count
                  e.value = M(e.netAH)
                  out[#out + 1] = e
              end
              return out
          end },
        { key = "gaps", chip = "Gaps", title = "PRICE GAPS  -  buy on Blackwater, sell on your faction's AH",
          color = T.info,
          help = "Buy on one auction house, sell on the other. Includes the 5% / 15% AH cuts. Grey: sold per day on your faction's AH (H = Horde, A = Alliance) and Blackwater (BW). Opening either AH re-checks its side live.",
          empty = "No Blackwater price gaps right now. Gaps only use prices items really sold for on your AH lately (at least 3 sales).",
          rows = function()
              local out = {}
              for _, g in ipairs(ns.MarketData().gaps or {}) do
                if g.buyAt == "Blackwater" then   -- only buy on Blackwater, sell on your AH
                  local home = ns.MarketData().faction or "Horde"      -- whose AH the data is for
                  local buyName = g.buyAt == "Blackwater" and "Blackwater" or home
                  local sellName = g.sellAt == "Blackwater" and "Blackwater" or home
                  -- sold per day on each AH (-1/nil = not measured yet)
                  local function PerDay(n) return (n and n >= 0) and (math.floor(n + 0.5) .. "/day") or "?/day" end
                  local hordeSold = g.sellAt == "Blackwater" and g.buySold or g.sellSold
                  local bwSold    = g.sellAt == "Blackwater" and g.sellSold or g.buySold
                  -- Live re-check (when you opened one of the two AHs in the last 30 min)
                  local L = ns.LiveGap and ns.LiveGap(g)
                  local v = L or g
                  local gone = L and not L.ok
                  local profitText = gone and ns.ColorText("gone", T.muted) or Gain(v.profit)
                  out[#out + 1] = { itemID = g.itemID, name = g.name, sortProfit = gone and -1 or v.profit,
                      -- say WHICH side was checked live: a "live" row with an unchecked side still uses hourly data there
                      note = format("%s %s  BW %s%s", home:sub(1, 1), PerDay(hordeSold), PerDay(bwSold),
                          not L and "" or (L.buyChecked and L.sellChecked) and "  - both live"
                          or "  - " .. ((L.buyChecked and buyName or sellName) == "Blackwater" and "BW" or home) .. " live"),
                      -- a gap that live prices killed says so plainly instead of showing a loss
                      detail = gone and ns.ColorText("No profit at live prices", T.negative)
                          or format("Buy %s  %s  x%d", buyName, M(v.buy), v.qty),
                      value = (gone and (sellName == "Blackwater" and "Blackw. now " or (home .. " now ")) or
                          ("Sell " .. (sellName == "Blackwater" and "Blackw. " or (home .. " ")))) .. M(v.sell),
                      trendText = profitText,
                      tooltip = function(row)
                          GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                          GameTooltip:SetText(UI.ItemName({ itemID = g.itemID, name = g.name }))
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Buy on " .. buyName, 1, 0.78, 0.25)
                          GameTooltip:AddDoubleLine("Average buy price", M(g.buy), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Listed there", tostring(g.buyListed or "?"), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Sold there", (g.buySold or -1) >= 0 and (g.buySold .. " per day")
                              or "not known yet (needs 12h of syncs)", 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Sell on " .. sellName, 1, 0.78, 0.25)
                          GameTooltip:AddDoubleLine("Market price", M(g.sell), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Listed there", tostring(g.sellListed or "?"), 0.8, 0.8, 0.8, 1, 1, 1)
                          local sold = (g.sellSold or -1) >= 0 and (g.sellSold .. " per day")
                              or "not known yet (needs 12h of syncs)"
                          GameTooltip:AddDoubleLine("Sold there", sold, 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine(format("Profit on %d units (hourly data)", g.qty), M(g.profit), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Live check", 1, 0.78, 0.25)
                          local function Side(name, checked)
                              return checked and "checked live" or ("not checked - open the " .. name .. " AH")
                          end
                          GameTooltip:AddDoubleLine("Buy side (" .. buyName .. ")", Side(buyName, L and L.buyChecked), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Sell side (" .. sellName .. ")", Side(sellName, L and L.sellChecked), 0.8, 0.8, 0.8, 1, 1, 1)
                          if L then
                              if L.ok then
                                  GameTooltip:AddDoubleLine(format("Live: buy %d at avg", L.qty), M(L.buy), 0.8, 0.8, 0.8, 1, 1, 1)
                                  GameTooltip:AddDoubleLine("Live: sell at", M(L.sell), 0.8, 0.8, 0.8, 1, 1, 1)
                                  GameTooltip:AddDoubleLine("Live profit", M(L.profit), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
                              else
                                  GameTooltip:AddLine("This gap is gone at live prices: the cheap units were bought or the sell price dropped.", 1, 0.4, 0.4, true)
                              end
                              GameTooltip:AddLine(format("Checked %d min ago.", L.age), 0.6, 0.6, 0.6)
                          end
                          GameTooltip:AddLine(format("Counts only as many as %s sells in a day%s. Includes the %s AH cut.",
                              sellName, (g.sellSold or -1) < 0 and " (max 20 until measured)" or "",
                              sellName == "Blackwater" and "15%" or "5%"), 0.6, 0.6, 0.6, true)
                          GameTooltip:Show()
                      end }
                end
              end
              -- live-checked gaps can change: best first, gone ones last
              table.sort(out, function(a, b) return (a.sortProfit or 0) > (b.sortProfit or 0) end)
              return out
          end },
        { key = "crafts", chip = "Crafting", title = "CRAFTING PROFIT  -  materials vs crafted item",
          color = T.accent,
          help = "Buy the materials on the AH, craft, sell. Profit is after the 5% AH cut.",
          empty = "No profitable crafts found in the last sync.",
          rows = function()
              local out = {}
              -- crafts that need a cooldown (can only be made every few days)
              local COOLDOWN = { [14342] = "Mooncloth: 4 day cooldown", [12360] = "Arcanite Bar: transmute cooldown" }
              for _, c in ipairs(ns.MarketData().crafts or {}) do
                  local soldText = (c.sold or -1) >= 0 and (c.sold .. " sold/day") or "sales: measuring..."
                  out[#out + 1] = { itemID = c.itemID, name = c.name,
                      detail = format("%s  -  %s", c.profession or "?", soldText),
                      value = "Sells " .. M(c.value), trendText = Gain(c.profit),
                      tooltip = function(row)
                          GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                          GameTooltip:SetText(UI.ItemName({ itemID = c.itemID, name = c.name }))
                          GameTooltip:AddLine((c.profession or "?") .. ((c.made or 1) > 1 and format("  (makes %d)", c.made) or ""), 0.7, 0.7, 0.7)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Materials (AH or vendor price)", 1, 0.78, 0.25)
                          for id, qty, unit in (c.mats or ""):gmatch("(%d+):(%d+):(%d+)") do
                              GameTooltip:AddDoubleLine(format("%s  x%s", UI.ItemName({ itemID = tonumber(id) }), qty),
                                  M(tonumber(unit) * tonumber(qty)), 0.9, 0.9, 0.9, 1, 1, 1)
                          end
                          GameTooltip:AddDoubleLine("Total cost", M(c.cost), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine("Sells for (after 5% cut)", M(c.value), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Profit per craft", M(c.profit), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine("Listed on your AH", tostring(c.listed or "?"), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Sold per day", (c.sold or -1) >= 0 and tostring(c.sold)
                              or "not known yet (needs 12h of syncs)", 0.8, 0.8, 0.8, 1, 1, 1)
                          if COOLDOWN[c.itemID] then
                              GameTooltip:AddLine(COOLDOWN[c.itemID], 1, 0.5, 0.3)
                          end
                          GameTooltip:Show()
                      end }
              end
              return out
          end },
        { key = "farm", chip = "Farm", title = "BEST TO FARM  -  sales per day in gold on your whole AH (not your profit)",
          color = T.positive,
          help = "Materials that sell the most gold per day on your AH, and where to get them. Click a row for a map pin.",
          empty = "Needs about a day of hourly syncs to measure sales.",
          rows = function()
              local out = {}
              for _, f in ipairs(ns.MarketData().farm or {}) do
                  out[#out + 1] = { itemID = f.itemID, name = f.name,
                      detail = f.source or "source unknown",          -- where to get it
                      value = M(f.price) .. " each",
                      trendText = ns.ColorText(M(f.gold) .. "/day", T.positive),
                      uiMapID = f.uiMapID, x = f.x, y = f.y, where = f.source,
                      tooltip = function(row)
                          GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                          GameTooltip:SetText(UI.ItemName({ itemID = f.itemID, name = f.name }))
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine("Price", M(f.price) .. " each", 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Sold in 24h", tostring(f.sold), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Gold traded per day (whole AH)", M(f.gold), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
                          GameTooltip:AddLine("How big the market is - what everyone sells together, not what you would earn.", 0.6, 0.6, 0.6, true)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Where to get it", 1, 0.78, 0.25)
                          GameTooltip:AddLine(f.source or "Unknown", 1, 1, 1, true)
                          if f.x then GameTooltip:AddLine("Click: put a pin on the map", 0.3, 0.85, 0.45) end
                          GameTooltip:Show()
                      end }
              end
              return out
          end },
        { key = "snipes", chip = "Snipes", title = "GEAR SNIPES  -  listed far below what it really sells for",
          color = T.negative,
          help = "Gear listed at half (or less) of what the SAME version really sold for on your AH in the last two weeks. Data can be up to an hour old - check fast.",
          empty = "No gear deals right now. FLAG only lists gear whose exact version has sold at least 3 times lately, so it knows the real price. After an update this list starts empty and fills in as the hourly syncs see gear sell (can take a few days).",
          rows = function()
              local out = {}
              for _, s in ipairs(ns.MarketData().snipes or {}) do
                  -- only snipes measured against real sales: older price files compared
                  -- with asking prices (and mixed versions), so those rows are left out
                  local sold = s.sold and s.sold > 0 and s.sold or nil
                  if sold then out[#out + 1] = { itemID = s.itemID, name = s.name,
                      detail = "Sells for " .. M(s.usual),
                      value = "Listed " .. M(s.price),
                      trendText = Gain(s.saving),
                      tooltip = function(row)
                          GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                          GameTooltip:SetText(UI.ItemName({ itemID = s.itemID, name = s.name }))
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine("Cheapest listed", M(s.price), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Really sells for", M(s.usual), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddLine(format("The typical price of %d sales of this exact version on your AH in the last 2 weeks (never above what the others ask now).", sold), 0.6, 0.6, 0.6, true)
                          GameTooltip:AddLine("Gear with a suffix (\"of the Eagle\"...): check it's the same version before you buy.", 1, 0.5, 0.3, true)
                          GameTooltip:Show()
                      end } end
              end
              return out
          end },
        { key = "flips", chip = "Flips", title = "FLIPS  -  buy cheap on the AH, sell again",
          color = T.positive,
          help = "Listed well under the normal price, on items that sell every day. Buy (you click Buy), then repost at the 'Sell at' price. Includes the 5% AH cut. Click a row at the AH to search it.",
          empty = "No flips found in the last sync. Flips only use prices items really sold for lately (at least 3 sales of that version).",
          rows = function()
              local out = {}
              for _, f in ipairs(ns.MarketData().ahFlips or {}) do
                  local L = ns.LiveFlip and ns.LiveFlip(f)
                  local gone = L and not L.ok
                  local qty, buy, profit = (L and L.ok and L.qty) or f.qty, (L and L.ok and L.buy) or f.buy, (L and L.ok and L.profit) or f.profit
                  out[#out + 1] = { itemID = f.itemID, name = f.name, sortProfit = gone and -1 or profit,
                      note = format("%s/day%s", f.sold and format("%d", f.sold) or "?", L and "  - live" or ""),
                      detail = gone and ns.ColorText("Bought already (live)", T.negative)
                          or format("Buy %d under %s", qty, M(f.maxBuy)),
                      value = "Sell at " .. M(f.sell),
                      trendText = gone and ns.ColorText("gone", T.muted) or Gain(profit),
                      tooltip = function(row)
                          GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                          GameTooltip:SetText(UI.ItemName({ itemID = f.itemID, name = f.name }))
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddDoubleLine("Buy", format("%d at avg %s", qty, M(buy)), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Only buy under", M(f.maxBuy), 0.8, 0.8, 0.8, 1, 0.82, 0.25)
                          GameTooltip:AddDoubleLine("Repost at", M(f.sell), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Sells per day", "~" .. (f.sold or "?"), 0.8, 0.8, 0.8, 1, 1, 1)
                          GameTooltip:AddDoubleLine("Profit after 5% cut", M(profit), 0.8, 0.8, 0.8, 0.3, 0.85, 0.45)
                          GameTooltip:AddLine(" ")
                          GameTooltip:AddLine("Never more than half a day's sales, so you can sell them again.", 0.6, 0.6, 0.6, true)
                          if f.gear == 1 then
                              GameTooltip:AddLine("Gear and recipes: compare the exact version (suffix, level) at the AH before buying.", 1, 0.6, 0.3, true)
                          elseif L then
                              GameTooltip:AddLine(format("Checked live %d min ago.", L.age), 0.6, 0.6, 0.6)
                          else
                              GameTooltip:AddLine("Not checked live yet - open the AH.", 0.6, 0.6, 0.6)
                          end
                          GameTooltip:Show()
                      end }
              end
              table.sort(out, function(a, b) return (a.sortProfit or 0) > (b.sortProfit or 0) end)
              -- The synced vendor price comes from Blizzard's web API, which is wrong
              -- for some Forever items (Golem Heart: API 2g50, game 50s). The game's
              -- own sell price wins when it is known; rows it doesn't beat are dropped.
              local header = false
              for _, f in ipairs(ns.MarketData().flips or {}) do
                  local real = ns.GetItemInfo and select(11, ns.GetItemInfo(f.itemID))
                  if real ~= nil and ns.IsSecret and ns.IsSecret(real) then real = nil end
                  local vendor = real or f.vendor
                  -- A live AH check wins over the synced price; "nobody sells it" drops the row
                  local live = ns.GetLivePrice and ns.GetLivePrice(f.itemID)
                  local gone = ns.LiveNobodyElse and ns.LiveNobodyElse(f.itemID)
                  local price = live or f.price
                  -- Same bar as the sync: the vendor must pay at least 10% more
                  if vendor and not gone and vendor >= price * 1.10 then
                      if not header then
                          header = true
                          out[#out + 1] = { isHeader = true, text = "SELL TO A VENDOR  -  listed under what a vendor pays", color = T.positive }
                      end
                      local margin = (vendor - price) / max(1, price) * 100
                      out[#out + 1] = { itemID = f.itemID, name = f.name,
                          note = live and "live" or nil,
                          detail = format("AH %s  -  %s listed", M(price), f.qty and format("%d", f.qty) or "?"),
                          value = "Vendor " .. M(vendor),
                          trendText = ns.ColorText(ns.Pct(margin, true), T.positive) }
                  end
              end
              return out
          end },
        { key = "trending", chip = "Trending", title = "TRENDING UP  -  biggest 24h price rises",
          color = C.buckets.HOLD_TREND.color,
          help = "Biggest price rises in the last 24 hours.",
          empty = "No big movers yet (needs a day of syncs).",
          rows = function()
              local out = {}
              for _, t in ipairs(ns.GetTrendingItems(12)) do
                  local vc = C.velocityColors[t.velocity or ""] or T.text
                  out[#out + 1] = { itemID = t.itemID, name = t.name, trendPct = t.trendPct,
                      detail = format("%s each  -  %s listed", M(t.ahUnit), t.qty and format("%d", t.qty) or "?"),
                      value = ns.ColorText((t.velocity or "?") .. " sales", vc) }
              end
              return out
          end },
        { key = "supply", chip = "Supply", title = "SUPPLY DROPPING  -  listings ending soon",
          color = T.accent,
          help = "Lots of an item's listings expire within ~2 hours, so prices often rise. Good time to post yours.",
          empty = "No big supply drops right now.",
          rows = function() return ns.GetExpiringItems(12) end },
    }

    -- Filter chips (the last one, Alerts, shows your price alerts instead of the list)
    local chips = { { label = "All", value = "all" } }
    for _, s in ipairs(SECTIONS) do chips[#chips + 1] = { label = s.chip, value = s.key } end
    chips[#chips + 1] = { label = "Alerts", value = "alerts" }
    local chipWidth = floor((W - PAD * 2) / #chips) - 6
    local chipBar = UI.Segmented(page, chips,
        function() return filter end,
        function(v) filter = v; list.offset = 0; page:Refresh() end, chipWidth)
    chipBar:SetPoint("TOPLEFT", PAD, -PAD - 16)

    -- Alerts.lua builds its screen in this frame (shown with the Alerts filter)
    local alertsHost = CreateFrame("Frame", nil, page)
    alertsHost:SetAllPoints(page)
    alertsHost:Hide()
    UI.alertsHost, UI.alertsShift = alertsHost, 56
    function UI.SetMarketFilter(v) filter = v; list.offset = 0; page:Refresh() end

    function page:Refresh()
        local showAlerts = filter == "alerts"
        -- the last column means different things per section: say which
        local COLUMN = {
            gaps     = { "Profit", "What you make: buy on Blackwater, sell on your faction's AH (after the 5% cut)." },
            flips    = { "Profit", "What you make reselling on the same AH (after the 5% cut)." },
            crafts   = { "Profit", "Crafted item's price after the AH cut, minus the materials (per craft)." },
            farm     = { "Sales / day", "Gold the WHOLE auction house trades in this item per day (price x sales per day). How big the market is - not your profit." },
            snipes   = { "Saving", "How much cheaper than the usual price it's listed." },
            bank     = { "24h change", "How much the price moved in the last 24 hours." },
            trending = { "24h change", "How much the price moved in the last 24 hours." },
            supply   = { "24h change", "How much the price moved in the last 24 hours." },
        }
        local c = COLUMN[filter] or { "Profit / change", "Gold you can make (green), the 24h price change (%), or for Best to farm the gold the whole AH trades per day. A dash means there is no 24h history yet." }
        list:SetColumnTitle(4, c[1], c[2])
        list:SetShown(not showAlerts)
        footer:SetShown(not showAlerts)
        alertsHost:SetShown(showAlerts)
        if showAlerts then
            if alertsHost.Refresh then alertsHost:Refresh() end
            chipBar:Refresh()
            return
        end
        local rows = {}
        for _, s in ipairs(SECTIONS) do
            if filter == "all" or filter == s.key then
                rows[#rows + 1] = Header(s.title, s.color)
                local sectionRows = s.rows()
                if #sectionRows == 0 then
                    rows[#rows + 1] = Note(type(s.empty) == "function" and s.empty() or s.empty)
                end
                for _, r in ipairs(sectionRows) do rows[#rows + 1] = r end
                if filter ~= "all" then info:SetText(s.help) end
            end
        end
        if filter == "all" then
            info:SetText("Click a filter above to see one list. Hover any item for details.")
        end
        list:SetData(rows)
        chipBar:Refresh()
        -- show the bank alert count on the Bank filter button too
        local alerts = #ns.lists.bankAlerts
        for _, b in ipairs(chipBar.buttons) do
            if b.value == "bank" then
                b:SetLabel(alerts > 0 and ("Bank  " .. ns.ColorText(tostring(alerts), T.accent)) or "Bank")
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  PAGE 4: SETTINGS - a guided page
--  Sections down the left ("Start here" first), each opening with what it's
--  for; every setting says in full what it does and when you'd want it.
--  A search box finds any setting. "Start here" has one-click setups for
--  how you play (Making gold, Leveling, PvP, Everything, Quiet).
-- ---------------------------------------------------------------------
do
    local pageFrame = NewPage(9)
    local NAV_W = 176
    local function Rescan() if ns.Bags and ns.Bags.Refresh then ns.Bags.Refresh() end end

    -- the sections and their settings --------------------------------
    -- row kinds: toggle (key, label, help, extra, getter), choice (label, help, options, get, set),
    -- slider (label, help, min, max, get, set, fmt), action (label, help, button, onClick), presets
    local SECTIONS = {
        { key = "start", label = "Start here", icon = "Interface\\Icons\\INV_Misc_Book_09",
          intro = "New to FLAG? Pick how you play below: FLAG switches on what helps with that. Every setting in the other sections says what it does - change anything, anytime.",
          rows = {
            { kind = "presets" },
            { kind = "action", label = "Hourly prices", help = "FLAG comes with recent prices. For fresh auction house prices every hour, a tiny free helper on your PC fetches them. Two minutes to set up, once.",
              button = "Set up hourly prices", onClick = function() if UI.ShowHourlyWindow then UI.ShowHourlyWindow() end end },
            { kind = "action", label = "Something wrong?", help = "Opens a ready-made report with FLAG's recent errors (no character name or realm). Copy it into a GitHub issue or a CurseForge comment and it gets fixed.",
              button = "Report a bug", onClick = function() if ns.BugReport then ns.BugReport.Toggle() end end },
          } },
        { key = "selling", label = "Selling", icon = "Interface\\Icons\\INV_Misc_Coin_02",
          intro = "How FLAG prices your items and helps you post them at the auction house and sell at vendors.",
          rows = {
            { kind = "slider", label = "Minimum profit over a vendor", help = "FLAG only suggests the auction house when it pays at least this much more than a vendor would, after the AH cut and the deposit. Higher = fewer, surer auctions.",
              min = 5, max = 100, get = function() return DB().minProfitPct end, set = function(v) ns.SetOption("minProfitPct", v) end, fmt = function(v) return v .. "%" end },
            { kind = "choice", label = "Auction duration", help = "How long your auctions run. Longer costs a bigger deposit but gives slow items more time to sell.",
              options = (function() local o = {} for k, l in ipairs(C.durationLabels) do o[k] = { label = l, value = k } end return o end)(),
              get = function() return DB().duration end, set = function(v) ns.SetOption("duration", v) end },
            { kind = "choice", label = "Undercut gear", help = "Post gear 1 copper under the cheapest one, or at the same price. Stackable items (cloth, herbs...) always match the cheapest.",
              options = { { label = "Off", value = 0 }, { label = "1c", value = 1 } }, get = function() return DB().undercutCopper end, set = function(v) ns.SetOption("undercutCopper", v) end },
            { "smartPricing", "Smart pricing", "Items that sell fast are posted 10% higher, slow sellers 5% lower - so you earn more without waiting longer." },
            { "liveCheck", "Live price checks at the auction house", "When you open the auction house, FLAG checks what your items really sell for right now and whether someone undercut your auctions." },
            { "suggestDisenchant", "Suggest disenchanting", "Marks gear whose enchanting materials are worth more than the item itself." },
            { "includeSoulbound", "Sell soulbound gear", "Lists your soulbound gear in Vendor & DE too. Never your upgrades or gear for your second spec." },
            { kind = "choice", label = "At the auction house", help = "Small panel: a little FLAG panel next to the auction house with the next item to post and a Post next button - only when you have something to post. Full window: the whole FLAG window opens. Nothing: FLAG stays closed (open it with /flag).",
              options = { { label = "Small panel", value = "panel" }, { label = "Full window", value = "window" }, { label = "Nothing", value = "off" } }, width = 96,
              get = function() return ns.QuickPanel and ns.QuickPanel.Mode("ah") or "panel" end, set = function(v) ns.SetOption("ahOpen", v) end },
            { kind = "choice", label = "At vendors", help = "Small panel: a little panel with your junk and a Sell all button - only when there's something to sell, so buying never gets in the way. Full window: the whole FLAG window (also only with something to sell). Nothing: FLAG stays closed.",
              options = { { label = "Small panel", value = "panel" }, { label = "Full window", value = "window" }, { label = "Nothing", value = "off" } }, width = 96,
              get = function() return ns.QuickPanel and ns.QuickPanel.Mode("vendor") or "panel" end, set = function(v) ns.SetOption("vendorOpen", v) end },
            { "restockReminder", "Restock reminder", "At a vendor, offers to buy the reagents and ammo your class is low on. Nothing is bought until you click Buy." },
            { "saleBanners", "Sale banners", "A banner when auctions sold while you were away, and a big one with a coin sound for a 100g+ sale. /flag banner shows an example." },
            { kind = "action", label = "Skipped items", help = "Items you skipped or already posted this visit stay off the Post list until you leave the auction house. This brings them back now.",
              button = "Bring them back", onClick = function() ns.ResetSkips() end },
          } },
        { key = "bags", label = "Bags", icon = "Interface\\Icons\\INV_Misc_Bag_08",
          intro = "FLAG Bags is one bag window sorted by what to do with each item. These settings change what it shows and how much it marks.",
          rows = {
            C.features.flagBags and { "flagBags", "FLAG Bags", "Press B for FLAG's bag window, grouped into Upgrades, Quest, Sell, Gear and more. Off = the game's own bags. (Another bag addon? FLAG Bags stays off unless you turn it on here.)",
              function() if ns.Bags then ns.Bags.Apply() end end, function() return ns.Bags and ns.Bags.WantOn() end } or nil,
            { "showBadges", "Marks on bag slots", "Small marks where something needs you: an upgrade, a hot price, a quest to start, a finished quest item, an item you keep. Also hides the game's item-level arrow." },
            { "boldMarkers", "Bold bag markers (old look)", "A coloured frame and a tag (AH, VEND, DE, UP...) on every item. Off = each slot shows its rarity, and the Sell group has sub-headings instead.", Rescan },
            { "bagItemLevel", "Item level on gear", "The item level in the corner of armour and weapons in your bags and bank - FLAG Bags and the game's own bags.", Rescan },
            { "bagsFullHelper", "Bags-full helper", "When your bags are almost full, a skull marks your least valuable item - and while looting, a card says what to toss for the loot." },
            { "showTooltip", "FLAG in item tooltips", "What an item is worth (AH and vendor), the advice, the upgrade verdict - and who has it (bags, bank, alts). Hold Shift for every detail." },
          } },
        { key = "gear", label = "Gear", icon = "Interface\\Icons\\INV_Chest_Chain_05",
          intro = "FLAG scores gear for your spec (from your talents) so it can tell you what's an upgrade.",
          rows = {
            { "checkUpgrades", "Upgrade check", "A green arrow on gear that's at least 5% better for your spec, with the reason in the tooltip. Upgrades are never put on a sell list.",
              function() if ns.ResetUpgradeCache then ns.ResetUpgradeCache() end end },
            { "itemLevelEverywhere", "Item level everywhere", "The item level in every item tooltip (also the compare tooltips), on each slot of your character sheet and when you inspect someone, with the average item level at the top." },
            { "questRewards", "Quest reward pick", "At a quest turn-in, FLAG marks the best reward: the upgrade for you, or the one worth the most gold.", nil,
              function() return DB().questRewards ~= false end },
          } },
        { key = "leveling", label = "Leveling & quests", icon = "Interface\\Icons\\INV_Misc_Map_01",
          intro = "Help while you level: XP, buffs and dungeon quests you'd otherwise miss.",
          rows = {
            { "replaceXPBar", "FLAG XP bar", "Replaces the game's XP bar: quest XP ready to hand in, rested XP and time to level.", function() if ns.ApplyXPBar then ns.ApplyXPBar() end end },
            { "xpBarHideAtMax", "Hide it at max level", "At max level there's no XP left to show: the game's own bar comes back. Off keeps FLAG's bar (level and time played).", function() if ns.ApplyXPBar then ns.ApplyXPBar() end end,
              function() return DB().xpBarHideAtMax ~= false end },
            { "buffReminder", "Missing buff reminder", "Icons for your class's self-buffs you're missing - click one to cast it. Off in battlegrounds (the game hides buffs from addons there)." },
            { "dungeonQuestAlert", "Dungeon quests nearby", "When you arrive in a town or walk past a quest giver, a card shows the dungeon quests (or earlier steps of their chain) you can take now." },
            { kind = "action", label = "Hidden dungeon quests", help = "Quests you hid with \"Hide quest\" on the card never pop up again on this character. This brings them all back.",
              button = "Show them again", onClick = function() if ns.ShowHiddenDungeonQuests then ns.ShowHiddenDungeonQuests() end end },
          } },
        { key = "travel", label = "Travel & PvP", icon = "Interface\\Icons\\INV_BannerPVP_01",
          intro = "Zeppelin and boat timers, and help in fights and battlegrounds.",
          rows = {
            { "transportTimers", "Zeppelin & boat timers", "At a dock, a small window shows when the next zeppelin or boat arrives and leaves. No ride needed: click Arrived or Left when you see it. /flag boats shows every route." },
            { "transportShare", "Share boat times on your realm", "Swaps zeppelin and boat times with FLAG users on your realm, so a timer often works before you get there. Nothing shows in chat." },
            { "meleeRange", "Melee range brackets", "In combat, two brackets with IN or OUT that close in when your target is in melee range. /flag melee to move them." },
            { kind = "action", label = "Your battlegrounds", help = "Every battleground you play is saved from the scoreboard: wins, top damage or healer, your place - per battleground and per game.",
              button = "Open Battlegrounds", onClick = function() UI.SelectTab(11) end },
          } },
        { key = "gather", label = "Herbs & ore map", icon = "Interface\\Icons\\INV_Misc_Flower_02",
          intro = "Every herb and vein you gather is pinned on your world map and minimap (gold glow; blue = found by another FLAG user), on top of the known spawn points of the zone map you open. Ring colour = your skill: orange, yellow, green, grey. /flag gather shows what you gathered.",
          rows = {
            { "gatherMap", "Herb & ore pins", "Shows herb and ore spots as icons on the maps. Hover one for the skill it needs and what its yield is worth; click for a waypoint; right-click hides that herb or ore.", function() if ns.Gather then ns.Gather.Refresh() end end },
            { kind = "choice", label = "Show", help = "Herbs, ore, or both on the maps. (Only for professions you have, unless \"Professions you don't have\" is on.) /flag gather herbs, ore or both does the same.",
              options = { { label = "Herbs", value = "herb" }, { label = "Ore", value = "ore" }, { label = "Both", value = "both" } }, width = 70,
              get = function() return DB().gatherShow or "both" end,
              set = function(v) ns.SetOption("gatherShow", v); if ns.Gather then ns.Gather.Refresh(); pcall(ns.Gather.UpdateMapButton) end end },
            { kind = "choice", label = "Spots", help = "All: every known spawn point (Wowhead) plus gathered ones. Gathered: only spots you or other FLAG users picked. Mine: only where you gathered yourself. The FLAG button on the world map changes this too.",
              options = { { label = "All", value = "all" }, { label = "Gathered", value = "found" }, { label = "Mine", value = "mine" } }, width = 80,
              get = function() return ns.Gather and ns.Gather.Source() or "all" end,
              set = function(v) ns.SetOption("gatherSource", v); if ns.Gather then ns.Gather.Refresh(); pcall(ns.Gather.UpdateMapButton) end end },
            { "gatherWorldMap", "On the world map", "Pins on the zone map (M).", function() if ns.Gather then ns.Gather.Refresh() end end },
            { "gatherMinimap", "On the minimap", "Pins for spots near you on the minimap.", function() if ns.Gather then ns.Gather.Refresh() end end },
            { "gatherMapAll", "Every herb & ore on the map", "The world map only shows herbs and ore that still raise your skill (orange and yellow rings) and merges crowded spots into one pin with a number. On: every herb and ore you can gather. The minimap always shows everything near you.", function() if ns.Gather then ns.Gather.Refresh() end end },
            { "gatherShowTooHigh", "Spawns above your skill", "Also shows known spawn points of herbs and ore your skill is still too low for (red ring). Off keeps the map to what you can gather now.", function() if ns.Gather then ns.Gather.Refresh() end end },
            { "gatherAllKinds", "Professions you don't have", "Also shows herbs or ore when you don't have that profession - handy to plan a new one.", function() if ns.Gather then ns.Gather.Refresh() end end },
            { "gatherNodeIcons", "Icon over nearby herbs & ore", "When you get close, an icon pops up above the herb or vein itself, so you don't have to search the ground. Uses the game's own interact icons (FLAG switches them on, and puts your old settings back when you turn this off). Bind Interact with Target to gather with one key.", function() if ns.Gather then ns.Gather.ApplyNodeIcons() end end },
            { "gatherShare", "Share finds with FLAG users", "Swaps the spots you gather with other FLAG users in your guild, group and on your realm, so your map fills up faster. Nothing shows in chat.", nil },
            { kind = "action", label = "Hidden herbs & ore", help = "Herbs or ore you right-clicked away on the map come back.",
              button = "Show them again", onClick = function() if ns.Gather then ns.Gather.Report("show") end end },
            { kind = "action", label = "What you gathered", help = "Prints how often you gathered each herb and vein, where most, and what each is worth.",
              button = "Show in chat", onClick = function() if ns.Gather then ns.Gather.Report() end end },
          } },
        { key = "look", label = "Look", icon = "Interface\\Icons\\INV_Misc_Gem_Sapphire_02",
          intro = "How FLAG's windows look. FLAG Talent Compass and FLAG Dungeons follow the same theme.",
          rows = {
            { kind = "choice", label = "Theme", help = "Forsaken (dark thorns), Classic (stone and gold), Ironforged (steel and bronze) or Clean (flat, no art).",
              options = ns.ThemeKit and ns.ThemeKit.LIST or { { label = "Clean", value = "clean" } }, width = 92,
              get = function() return (ns.Theme and ns.Theme.Current()) or DB().theme or "clean" end, set = function(v) if ns.Theme then ns.Theme.Set(v) end end },
            { kind = "choice", label = "Effects", help = "How much moves: the frame's glow and a quick fade when a window opens. Information always shows at once.",
              options = ns.ThemeKit and ns.ThemeKit.EFFECTS or { { label = "Subtle", value = "subtle" } }, width = 92,
              get = function() return DB().effects or "subtle" end, set = function(v) if ns.Theme then ns.Theme.SetEffects(v) end end },
            { kind = "slider", label = "Window background", help = "100% = solid, lower = see-through so you can see the game behind FLAG. Text and icons stay solid.",
              min = 15, max = 100, get = function() return DB().windowOpacity or 100 end,
              set = function(v) ns.SetOption("windowOpacity", v); UI.ApplyWindowOpacity(); if ns.Theme then ns.Theme.Dress(frame) end end,
              fmt = function(v) return v .. "%" end },
          } },
        { key = "character", label = "This character", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
          intro = "FLAG's settings are shared by all your characters. Give this character its own: every switch and choice here then applies to this character only (your max-level characters without the XP bar, say). Prices, auctions and bags aren't settings - they stay shared.",
          rows = {
            { "charProfile", "Settings for this character only", "On: this character keeps its own copy of every setting, starting from what you have now. Off: it uses the shared settings again (its own copy is kept for next time).",
              function(v) if ns.SetCharProfile then ns.SetCharProfile(v) end end, function() return ns.CharProfileOn and ns.CharProfileOn() end },
          } },
        { key = "messages", label = "Messages", icon = "Interface\\Icons\\INV_Letter_15",
          intro = "How much FLAG writes in your chat window. Errors and things that need you always show.",
          rows = {
            { kind = "choice", label = "Chat messages", help = "Few: only what needs you (errors, a quest item to start, things the game blocked). Normal: also short news like a saved battleground or a finished task. All: every detail, like each item you post.",
              options = { { label = "Few", value = "few" }, { label = "Normal", value = "normal" }, { label = "All", value = "all" } },
              get = function() return DB().chatLevel or "normal" end, set = function(v) ns.SetOption("chatLevel", v) end },
          } },
        { key = "hourly", label = "Hourly prices", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
          intro = "Which auction house FLAG uses for you, and fresh prices every hour.",
          rows = {
            { kind = "action", label = "Auction house and hourly prices", help = "Shows which auction house FLAG found for you (change it if it's wrong), whether hourly prices are on, and how to set them up.",
              button = "Open", onClick = function() if UI.ShowHourlyWindow then UI.ShowHourlyWindow() end end },
          } },
    }
    -- drop rows that aren't there (a feature not released yet)
    for _, sec in ipairs(SECTIONS) do
        local r = {}
        for k = 1, 30 do local row = sec.rows[k]; if row then r[#r + 1] = row end end
        sec.rows = r
    end

    -- one-click setups ------------------------------------------------
    local PRESETS = {
        { key = "gold", label = "Making gold", tip = "Selling and auction help on: live prices, smart pricing, disenchant tips, FLAG at the AH and vendors, sale banners, bag marks.",
          on = { "smartPricing", "liveCheck", "suggestDisenchant", "saleBanners", "showBadges", "showTooltip", "bagsFullHelper", "checkUpgrades" }, open = "panel" },
        { key = "level", label = "Leveling", tip = "Leveling help on: FLAG XP bar, missing buffs, dungeon quests nearby, quest reward pick, upgrades, bags-full helper, boat timers.",
          on = { "replaceXPBar", "buffReminder", "dungeonQuestAlert", "questRewards", "checkUpgrades", "bagsFullHelper", "transportTimers", "showTooltip" } },
        { key = "pvp", label = "PvP", tip = "Fights and battlegrounds: melee range brackets, upgrade check, missing buffs; FLAG doesn't open by itself at the AH or vendors.",
          on = { "meleeRange", "checkUpgrades", "buffReminder", "showTooltip" } },
        { key = "all", label = "Everything", tip = "Every helper on, FLAG at the AH and vendors, normal chat messages.", all = true, alone = true, chat = "normal", open = "panel" },
        { key = "quiet", alone = true, label = "Quiet", tip = "Only the essentials: no pop-ups, banners or panels opening by themselves, fewer chat messages. Bags, tooltips and upgrades stay.",
          off = { "saleBanners", "dungeonQuestAlert", "restockReminder", "meleeRange", "transportTimers", "buffReminder" }, chat = "few", open = "off" },
    }
    local ALL_TOGGLES = {}
    for _, sec in ipairs(SECTIONS) do for _, row in ipairs(sec.rows) do if not row.kind then ALL_TOGGLES[#ALL_TOGGLES + 1] = row end end end
    local function SetToggle(row, v)
        local key, extra = row[1], row[4]
        if key == "charProfile" then -- not a setting: the switch only runs its action
        elseif key == "flagBags" then ns.SetOption(key, v) elseif key == "questRewards" then ns.db.questRewards = v else ns.SetOption(key, v) end
        if extra then pcall(extra, v) end
    end
    -- which setups you picked (several add up; Everything and Quiet stand alone)
    local function Picked()
        ns.db.presets = ns.db.presets or {}
        return ns.db.presets
    end
    local function ApplyPreset(pr)
        local picked = Picked()
        if picked[pr.key] then
            -- un-pick: the switches stay as they are (change single ones below)
            picked[pr.key] = nil
            if pageFrame.Refresh then pageFrame:Refresh() end
            ns.Print(format("%s un-picked. Your settings stay as they are - change any of them in the sections on the left.", pr.label))
            return
        end
        -- leaving Quiet undoes what only Quiet changed (chat and the AH / vendor panel)
        local wasQuiet = picked.quiet and pr.key ~= "quiet"
        if pr.alone then wipe(picked) else picked.all, picked.quiet = nil, nil end
        if wasQuiet then
            if not pr.chat then ns.SetOption("chatLevel", "normal") end
            if not pr.open and pr.key ~= "pvp" then ns.SetOption("ahOpen", "panel"); ns.SetOption("vendorOpen", "panel") end
        end
        picked[pr.key] = true
        for _, row in ipairs(ALL_TOGGLES) do
            local k = row[1]
            if k ~= "charProfile" and k ~= "xpBarHideAtMax" and k ~= "flagBags" and k ~= "boldMarkers" and k ~= "transportShare" and k ~= "gatherAllKinds" and k ~= "gatherShare" and k ~= "gatherNodeIcons" and k ~= "gatherShowTooHigh" and k ~= "gatherMapAll" then
                if pr.all then SetToggle(row, true) end
                for _, on in ipairs(pr.on or {}) do if on == k then SetToggle(row, true) end end
                for _, off in ipairs(pr.off or {}) do if off == k then SetToggle(row, false) end end
            end
        end
        if pr.chat then ns.SetOption("chatLevel", pr.chat) end
        if pr.open then ns.SetOption("ahOpen", pr.open); ns.SetOption("vendorOpen", pr.open) end
        ns.Fire("SETTINGS_CHANGED")
        local names = {}
        for _, p2 in ipairs(PRESETS) do if picked[p2.key] then names[#names + 1] = p2.label end end
        ns.Print(format("Set up for |cffffc840%s|r. Fine-tune anything in the other sections.", table.concat(names, " + ")))
        if pageFrame.Refresh then pageFrame:Refresh() end
    end

    -- left: the sections ----------------------------------------------
    local nav = UI.Panel(pageFrame)
    nav:SetPoint("TOPLEFT", PAD, -PAD)
    nav:SetPoint("BOTTOMLEFT", PAD, PAD)
    nav:SetWidth(NAV_W)
    local navButtons = {}
    local active = "start"
    local Layout   -- (below)
    for k, sec in ipairs(SECTIONS) do
        local b = CreateFrame("Button", nil, nav)
        b:SetHeight(30)
        b:SetPoint("TOPLEFT", 6, -8 - (k - 1) * 32)
        b:SetPoint("RIGHT", nav, "RIGHT", -6, 0)
        b.bg = UI.Tex(b, "BACKGROUND", T.panelHover or T.panel); b.bg:SetAllPoints(); b.bg:Hide()
        b.bar = UI.Tex(b, "ARTWORK", T.accent); b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(3); b.bar:Hide()
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(18, 18); b.icon:SetPoint("LEFT", 10, 0)
        b.icon:SetTexture(sec.icon); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.text = UI.Text(b, FS.normal, T.muted); b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.text:SetText(sec.label)
        b.key = sec.key
        b:SetScript("OnClick", function(self) active = self.key; pageFrame.searchBox:SetText(""); Layout() end)
        b:SetScript("OnEnter", function(self) if active ~= self.key then self.bg:Show() end end)
        b:SetScript("OnLeave", function(self) if active ~= self.key then self.bg:Hide() end end)
        navButtons[k] = b
    end
    local function PaintNav(searching)
        for _, b in ipairs(navButtons) do
            local on = not searching and b.key == active
            b.bg:SetShown(on); b.bar:SetShown(on)
            b.text:SetTextColor(unpack(on and T.text or T.muted))
        end
    end

    -- right: search + the settings ------------------------------------
    local search = CreateFrame("EditBox", nil, pageFrame, BT)
    UI.Skin(search, T.panel, T.border)
    search:SetHeight(26)
    search:SetPoint("TOPLEFT", nav, "TOPRIGHT", PAD, 0)
    search:SetPoint("RIGHT", pageFrame, "RIGHT", -PAD, 0)
    search:SetAutoFocus(false)
    search:SetFont(C.font, FS.normal, "")
    search:SetTextColor(unpack(T.text))
    search:SetTextInsets(26, 8, 0, 0)
    local glass = search:CreateTexture(nil, "OVERLAY")
    glass:SetSize(13, 13); glass:SetPoint("LEFT", 8, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); glass:SetVertexColor(unpack(T.muted))
    local ph = UI.Text(search, FS.normal, T.muted)
    ph:SetPoint("LEFT", 26, 0); ph:SetText("Find a setting... (e.g. bags, auction, chat, boats)")
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged", function(self) ph:SetShown((self:GetText() or "") == ""); if Layout then Layout() end end)
    pageFrame.searchBox = search

    local scroll = CreateFrame("ScrollFrame", nil, pageFrame)
    scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -10)
    scroll:SetPoint("BOTTOMRIGHT", pageFrame, "BOTTOMRIGHT", -PAD - 8, PAD)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(400, 10)
    scroll:SetScrollChild(body)
    local contentH = 10
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxS = math.max(0, contentH - (self:GetHeight() or 0))
        self:SetVerticalScroll(math.max(0, math.min(maxS, (self:GetVerticalScroll() or 0) - delta * 60)))   -- zero-ok: no offset = top
    end)
    local bar = UI.ScrollBar(scroll, function() return contentH end)

    -- building the rows (once) -----------------------------------------
    local widgets = {}
    local function Help(parent, text)
        local h = UI.Text(parent, FS.small, T.muted)
        h:SetJustifyH("LEFT"); h:SetWordWrap(true)
        h:SetText(text)
        return h
    end
    local function MakeRow(sec, row)
        local f = CreateFrame("Frame", nil, body)
        f.sec, f.row = sec, row
        local kind = row.kind or "toggle"
        local label = row.label or row[2]
        local help = row.help or row[3]
        f.search = ((label or "") .. " " .. (help or "") .. " " .. sec.label):lower()
        if kind == "toggle" then
            local key, extra, getter = row[1], row[4], row[5]
            local get = getter or function() return DB()[key] end
            local tg = UI.Toggle(f, label, nil, get, function(v)
                SetToggle(row, v)
                ns.Fire("SETTINGS_CHANGED")
            end)
            tg:SetPoint("TOPLEFT", 0, 0)
            tg:SetPoint("RIGHT", f, "RIGHT", 0, 0)
            f.help = Help(f, help)
            f.help:SetPoint("TOPLEFT", 28, -22)
            f.controlH = 22
            widgets[#widgets + 1] = tg
        elseif kind == "presets" then
            f.title = UI.Text(f, FS.normal, T.text); f.title:SetPoint("TOPLEFT", 0, 0); f.title:SetText("How do you play?")
            f.help = Help(f, "Pick one or more - they add up (for example Leveling + PvP). Hover a button to see what it switches on. Quiet turns the extras off. It only changes switches: nothing is bought, sold or deleted.")
            f.help:SetPoint("TOPLEFT", 0, -20)
            f.buttons = {}
            for k, pr in ipairs(PRESETS) do
                local b = UI.Button(f, pr.label, 112, 30, "ghost", function() ApplyPreset(pr) end)
                b.tooltip = pr.tip .. (pr.alone and " (Picks only this one.)" or " (Adds to the others you picked.)")
                b.preset = pr
                f.buttons[k] = b
            end
            -- lit with a tick when picked
            widgets[#widgets + 1] = { Refresh = function()
                local picked = Picked()
                for _, b in ipairs(f.buttons) do
                    local on = picked[b.preset.key] and true or false
                    b:SetSelected(on)
                    if b.SetLabel then b:SetLabel((on and "|cff4cd964+|r " or "") .. b.preset.label) end
                end
            end }
            f.controlH = 20
            f.afterHelp = 40
        else
            f.title = UI.Text(f, FS.normal, T.text); f.title:SetPoint("TOPLEFT", 0, 0); f.title:SetText(label)
            f.help = Help(f, help)
            f.help:SetPoint("TOPLEFT", 0, -20)
            f.controlH = 20
            if kind == "choice" then
                f.ctrl = UI.Segmented(f, row.options, row.get, row.set, row.width)
                f.afterHelp = 34
                widgets[#widgets + 1] = f.ctrl
            elseif kind == "slider" then
                f.value = UI.Text(f, FS.big, T.positive, "RIGHT"); f.value:SetPoint("TOPRIGHT", -4, 2)
                local fmt = row.fmt or tostring
                f.value:SetText(fmt(row.get()))
                f.ctrl = UI.Slider(f, row.min, row.max, row.get, function(v) row.set(v); f.value:SetText(fmt(v)) end)
                f.afterHelp = 26
                f.slider = true
                local sref = f.ctrl
                widgets[#widgets + 1] = { Refresh = function() sref:SetValue(row.get()); f.value:SetText(fmt(row.get())) end }
            elseif kind == "action" then
                f.ctrl = UI.Button(f, row.button, 170, 26, "ghost", row.onClick)
                f.afterHelp = 32
            end
        end
        f:Hide()
        return f
    end
    for _, sec in ipairs(SECTIONS) do
        sec.frames = {}
        for _, row in ipairs(sec.rows) do sec.frames[#sec.frames + 1] = MakeRow(sec, row) end
        sec.head = UI.Text(body, FS.big - 4, T.accent); sec.head:SetText(sec.label); sec.head:Hide()
        sec.introFS = Help(body, sec.intro); sec.introFS:SetTextColor(unpack(T.text)); sec.introFS:Hide()
        sec.line = UI.Tex(body, "ARTWORK", T.border); sec.line:SetHeight(1); sec.line:Hide()
    end

    -- laying out the visible rows ---------------------------------------
    Layout = function()
        local q = (search:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local searching = q ~= ""
        PaintNav(searching)
        local w = math.max(300, (scroll:GetWidth() or 500) - 14)
        body:SetWidth(w)
        local y = 0
        local shownAny = false
        for _, sec in ipairs(SECTIONS) do
            local visible = {}
            for _, f in ipairs(sec.frames) do
                local show = (searching and f.search:find(q, 1, true)) or (not searching and sec.key == active)
                f:SetShown(show and true or false)
                if show then visible[#visible + 1] = f end
            end
            local showHead = #visible > 0
            sec.head:SetShown(showHead); sec.introFS:SetShown(showHead and not searching); sec.line:SetShown(showHead)
            if showHead then
                shownAny = true
                sec.head:ClearAllPoints(); sec.head:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
                y = y + 26
                if not searching then
                    sec.introFS:ClearAllPoints(); sec.introFS:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y); sec.introFS:SetWidth(w)
                    y = y + (sec.introFS:GetStringHeight() or 14) + 8
                end
                sec.line:ClearAllPoints(); sec.line:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y); sec.line:SetWidth(w)
                y = y + 14
                for _, f in ipairs(visible) do
                    f:ClearAllPoints()
                    f:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
                    f:SetWidth(w)
                    f.help:SetWidth(w - (f.row.kind and 4 or 32))
                    f.help:SetText(f.help:GetText() or "")   -- re-wrap at the new width
                    local hh = f.help:GetStringHeight() or 14
                    local top = f.controlH + hh + 6
                    local ctrl, buttons = rawget(f, "ctrl"), rawget(f, "buttons")
                    if ctrl then
                        ctrl:ClearAllPoints()
                        ctrl:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
                        if rawget(f, "slider") then ctrl:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
                    end
                    if buttons then
                        for k, b in ipairs(buttons) do
                            b:ClearAllPoints()
                            b:SetPoint("TOPLEFT", f, "TOPLEFT", (k - 1) * 118, -top)
                        end
                    end
                    local h = top + (rawget(f, "afterHelp") or 0) + 4
                    f:SetHeight(h)
                    y = y + h + 12
                end
                y = y + 10
            end
        end
        pageFrame.empty = rawget(pageFrame, "empty") or UI.Text(body, FS.normal, T.muted)
        pageFrame.empty:ClearAllPoints(); pageFrame.empty:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
        pageFrame.empty:SetText(searching and not shownAny and ("No setting matches \"" .. q .. "\". Try fewer letters.") or "")
        contentH = y + 10
        body:SetHeight(contentH)
        scroll:SetVerticalScroll(math.max(0, math.min(math.max(0, contentH - (scroll:GetHeight() or 0)), scroll:GetVerticalScroll() or 0)))   -- zero-ok: no offset = top
        bar.Update()
    end
    scroll:SetScript("OnSizeChanged", function() Layout() end)

    function pageFrame:Refresh()
        for _, wdg in ipairs(widgets) do if wdg.Refresh then wdg:Refresh() end end
        Layout()
    end
    -- open Settings at a section (e.g. from another window)
    function UI.ShowSettings(sectionKey)
        if sectionKey then active = sectionKey; search:SetText("") end
        UI.Show(9)
    end
end

-- =====================================================================
--  Hourly prices window
--  WoW addons can't download anything, so a tiny helper on your PC does it.
-- =====================================================================
do
    local win = CreateFrame("Frame", "FLAGHourlyWindow", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if ns.Theme then ns.Theme.Register(win, { noCenter = true, size = 0.7, open = true }) end
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    UI.Skin(win, T.panel, T.accent)
    win:Hide()
    tinsert(UISpecialFrames, "FLAGHourlyWindow")   -- Esc closes it

    local title = UI.Text(win, FS.big - 4, T.accent)
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("Hourly prices")

    local WIN_W = 680
    win:SetSize(WIN_W, 612)
    local sub = UI.Text(win, FS.small, T.muted)
    sub:SetPoint("LEFT", title, "RIGHT", 12, -2)
    sub:SetText("new auction prices every hour - set up once, 2 minutes")

    -- Status card: your house + hourly on/off
    local statusCard = UI.Panel(win, T.background, T.border)
    statusCard:SetPoint("TOPLEFT", 16, -46)
    statusCard:SetPoint("RIGHT", -16, 0)
    statusCard:SetHeight(58)
    local function StatusRow(y, label)
        local l = UI.Text(statusCard, FS.small, T.muted)
        l:SetPoint("TOPLEFT", 14, y)
        l:SetWidth(120)
        l:SetJustifyH("LEFT")
        l:SetText(label)
        local v = UI.Text(statusCard, FS.normal, T.text)
        v:SetPoint("LEFT", l, "RIGHT", 6, 0)
        v:SetPoint("RIGHT", statusCard, "RIGHT", -14, 0)
        v:SetJustifyH("LEFT")
        v:SetWordWrap(false)
        return v
    end
    local houseValue = StatusRow(-10, "AUCTION HOUSE")
    local hourlyValue = StatusRow(-32, "HOURLY PRICES")

    local intro = UI.Text(win, FS.small, T.muted)
    intro:SetPoint("TOPLEFT", statusCard, "BOTTOMLEFT", 2, -10)
    intro:SetPoint("RIGHT", -16, 0)
    intro:SetJustifyH("LEFT")
    intro:SetWordWrap(true)
    intro:SetText("WoW addons can't download anything, so a tiny helper on your PC gets the new prices.")

    -- Step cards: big number, what to do, small detail
    local W = "|cffffffff"
    local STEPS = {
        { "Copy the download link", "Press " .. W .. "Ctrl+C|r - the link below is already selected." },
        { "Paste it in your web browser", "Click the address bar, press " .. W .. "Ctrl+V|r and " .. W .. "Enter|r. "
            .. W .. "FLAG-HourlyPrices.zip|r downloads straight away - no website opens." },
        { "Unzip it", "Open your " .. W .. "Downloads|r folder, right-click the zip > " .. W .. "Extract All|r." },
        { "Run install.cmd", "Double-click it. If Windows warns you: " .. W .. "More info > Run anyway|r. "
            .. "A black window gets the prices and says " .. W .. "Done!|r - press any key." },
        { "Back in WoW, type /reload", "This window then says " .. W .. "on|r. Done!" },
    }
    local y = -132
    local box
    for i, st in ipairs(STEPS) do
        local card = UI.Panel(win, T.background, T.border)
        local h = ({ 84, 68, 54, 68, 54 })[i]   -- room for two lines in steps 2 and 4
        card:SetPoint("TOPLEFT", 16, y)
        card:SetPoint("RIGHT", -16, 0)
        card:SetHeight(h)
        local badge = UI.Panel(card, T.accent, T.accent)
        badge:SetSize(30, 30)
        badge:SetPoint("TOPLEFT", 12, -12)
        local num = UI.Text(badge, FS.big - 6, { 0.08, 0.08, 0.1 }, "CENTER")
        num:SetPoint("CENTER", 0, 0)
        num:SetText(i)
        local head = UI.Text(card, FS.normal, T.text)
        head:SetPoint("TOPLEFT", badge, "TOPRIGHT", 14, 1)
        head:SetText(st[1])
        local detail = UI.Text(card, FS.small, T.muted)
        detail:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -4)
        detail:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        detail:SetJustifyH("LEFT")
        detail:SetWordWrap(true)
        detail:SetText(st[2])
        if i == 1 then
            -- the link itself, inside step 1
            box = CreateFrame("EditBox", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
            box:SetHeight(26)
            box:SetPoint("BOTTOMLEFT", badge, "BOTTOMRIGHT", 14, -34)
            box:SetPoint("RIGHT", card, "RIGHT", -12, 0)
            box:SetFontObject(ChatFontNormal)
            box:SetAutoFocus(false)
            box:SetTextInsets(8, 8, 0, 0)
            UI.Skin(box, T.panel, T.accent)
        end
        y = y - h - 6
    end

    -- the "that's it" note
    local done = UI.Panel(win, T.background, T.positive)
    done:SetPoint("TOPLEFT", 16, y - 4)
    done:SetPoint("RIGHT", -16, 0)
    done:SetHeight(50)
    local doneHead = UI.Text(done, FS.normal, T.positive)
    doneHead:SetPoint("TOPLEFT", 14, -9)
    doneHead:SetText("That's it - it's automatic from now on")
    local doneText = UI.Text(done, FS.small, T.muted)
    doneText:SetPoint("TOPLEFT", doneHead, "BOTTOMLEFT", 0, -4)
    doneText:SetPoint("RIGHT", done, "RIGHT", -14, 0)
    doneText:SetJustifyH("LEFT")
    doneText:SetText("Every hour while your PC is on. Prices load when you log in or /reload. Only one public price file is downloaded. To remove: double-click uninstall.cmd.")

    local function ResetText() box:SetText(ns.HourlyPricesURL or ""); box:HighlightText() end
    box:SetScript("OnTextChanged", function(self, user) if user then ResetText() end end)   -- read-only
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); win:Hide() end)

    local houseBtn = UI.Button(win, "Change auction house", 200, 28, "ghost", function()
        -- Automatic -> each house of your faction -> Automatic ...
        local list = ns.HouseCandidates and ns.HouseCandidates() or {}
        local h = ns.CurrentHouse and ns.CurrentHouse()
        local nextId
        if not h or h.status ~= "manual" then nextId = list[1]
        else
            for i, id in ipairs(list) do if id == h.id then nextId = list[i + 1] end end
        end
        ns.SetHouseManual(nextId)   -- nil = back to automatic
        win:Refresh()
    end)
    houseBtn:SetPoint("BOTTOMLEFT", 16, 16)
    houseBtn.tooltip = "Normally automatic. Click to pick a house by hand (each click = next one); after the last one it goes back to Automatic."

    local closeBtn = UI.Button(win, "Close", 100, 28, "ghost", function() win:Hide() end)
    closeBtn:SetPoint("BOTTOMRIGHT", -16, 16)

    function win:Refresh()
        local house = ns.HouseStatusText and ns.HouseStatusText() or "unknown"
        local hs, hours = "off", nil
        if ns.HourlyStatus then hs, hours = ns.HourlyStatus() end
        houseValue:SetText("|cffffc840" .. house .. "|r")
        if hs == "on" then
            hourlyValue:SetText(format("|cff4cd964ON - working|r  |cffaaaaaa- newest prices are from %s ago.|r",
                hours < 1 and (floor(hours * 60) .. " min") or (floor(hours) .. "h")))
        elseif hs == "late" then
            hourlyValue:SetText(format("|cffffc840INSTALLED - no new prices for %dh|r  |cffaaaaaa- is your PC on? Type /reload to load the newest.|r", floor(hours)))
        elseif hs == "updated" then
            hourlyValue:SetText("|cffffc840INSTALLED - FLAG was just updated|r  |cffaaaaaa- nothing to reinstall: the helper puts new prices back within the hour, then /reload.|r")
        else
            hourlyValue:SetText("|cffff7755OFF|r  |cffaaaaaa- daily prices from the last FLAG update. Follow the steps below.|r")
        end
        ResetText()
        local h = ns.CurrentHouse and ns.CurrentHouse()
        houseBtn:SetLabel(h and h.status == "manual" and ("House " .. h.id .. " (by hand)") or "Change auction house")
    end
    win:SetScript("OnShow", function(self) self:Refresh(); box:SetFocus() end)
    function UI.ShowHourlyWindow() win:Show() end
    ns.On("HOUSE_CHANGED", function() if win:IsShown() then win:Refresh() end end)
end

-- One-time welcome card: the first time FLAG's window opens (once per account),
-- unless hourly prices are already on. Either button = never shown again.
do
    local card = CreateFrame("Frame", "FLAGWelcomeCard", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    card:SetSize(420, 196)
    card:SetPoint("CENTER", 0, 120)
    card:SetFrameStrata("FULLSCREEN_DIALOG")
    card:EnableMouse(true)
    UI.Skin(card, T.panel, T.accent)
    card:Hide()
    local title = UI.Text(card, FS.title, T.text, "LEFT")
    title:SetPoint("TOPLEFT", 18, -16)
    title:SetText("Welcome to FLAG")
    local body = UI.Text(card, FS.normal, T.text, "LEFT")
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    body:SetPoint("RIGHT", -18, 0)
    body:SetWordWrap(true)
    body:SetText("FLAG works right away with the prices in this download.\n\n"
        .. "|cffffc840Want new prices every hour?|r Optional, takes 2 minutes.\n\n"
        .. "|cff999999You can find this anytime in Settings > Hourly prices.|r")
    local function Done()
        card:Hide()
        if ns.db then ns.db.welcomeSeen = true end
    end
    local show = UI.Button(card, "Show me how", 150, 30, "primary", function()
        Done()
        if UI.ShowHourlyWindow then UI.ShowHourlyWindow() end
    end)
    show:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -6, 16)
    local later = UI.Button(card, "Not now", 150, 30, "ghost", Done)
    later:SetPoint("BOTTOMLEFT", card, "BOTTOM", 6, 16)

    frame:HookScript("OnShow", function()
        if not ns.db or ns.db.welcomeSeen or not ns.Feature("welcomeCard") then return end
        if ns.HourlyPricesOn and ns.HourlyPricesOn() then ns.db.welcomeSeen = true; return end
        card:Show()
    end)
end

-- =====================================================================
--  4. WIRING
-- =====================================================================
function UI.Refresh()
    if not frame:IsShown() or not ns.db then return end
    UI.UpdateHeader()
    local t = ns.totals or {}
    -- Each number = things waiting for you to act on
    local function Count(i, n) tabButtons[i].count:SetText((n or 0) > 0 and n or "") end
    Count(1, t.postCount)                                         -- ready to post
    Count(2, (t.vendorCount or 0) + (t.deCount or 0))             -- to sell / disenchant
    Count(3, ns.CountTriggeredAlerts and ns.CountTriggeredAlerts() or 0)   -- zero-ok: price alerts hit; the count is always a number, 0 when the module is off
    Count(6, t.upgrades)                                          -- upgrades in your bags
    Count(8, ns.Undercuts and #ns.Undercuts() or 0)               -- your auctions undercut
    if UI.LayoutTabs then UI.LayoutTabs() end                     -- counts change tab widths
    local page = pages[UI.activeTab]
    if page and page.Refresh then page:Refresh() end
end

function UI.Show(tab)
    frame:Show()
    UI.SelectTab(tab or UI.activeTab)
end

function UI.ToggleWindow(tab)
    if frame:IsShown() then frame:Hide() else UI.Show(tab) end
end

frame:SetScript("OnShow", function() UI.Refresh() end)

ns.On("READY", function()
    if ns.db.windowScale then frame:SetScale(ns.db.windowScale) end
    if ns.db.windowSize then UI.SetWindowSize(ns.db.windowSize[1], ns.db.windowSize[2]) end
    local p = ns.db.position
    if p then
        frame:ClearAllPoints()
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    C_Timer.After(0.5, function() if UI.FitToScreen then UI.FitToScreen() end end)
end)
frame:HookScript("OnShow", function() if UI.FitToScreen then UI.FitToScreen() end end)

ns.On("SCAN_DONE", UI.Refresh)
ns.On("ITEM_INFO", UI.Refresh)
ns.On("SETTINGS_CHANGED", UI.Refresh)
-- the live check updates its status once per item: redraw at most once a second
local liveRedraw = false
ns.On("LIVE_STATUS", function()
    if liveRedraw then return end
    liveRedraw = true
    C_Timer.After(1, function() liveRedraw = false; UI.Refresh() end)
end)
ns.On("UNDERCUTS_CHANGED", UI.Refresh)
ns.On("TOGGLE_UI", function() UI.ToggleWindow() end)
ns.On("SHOW_TAB", function(i) UI.Show(i) end)

-- At the auction house / a vendor: the small panel (QuickPanel.lua), the full
-- window, or nothing - Settings > Selling. The window, when already open,
-- just switches to the right tab.
local function OpenMode(where) return ns.QuickPanel and ns.QuickPanel.Mode(where) or "window" end
ns.On("AH_SHOW", function()
    if frame:IsShown() then UI.SelectTab(1)
    elseif OpenMode("ah") == "window" then UI.autoOpened = true; UI.Show(1)
    elseif OpenMode("ah") == "panel" then ns.QuickPanel.Show("ah") end
    if ns.neutralAH then
        UI.Confirm("|cffff5544Neutral Auction House|r\n\nThis auction house takes a 15% cut instead of 5% and charges higher deposits. "
            .. "SELL on your faction's auction house - buying here for price gaps is fine.")
    end
end)
ns.On("MERCHANT_SHOW", function()
    if frame:IsShown() then UI.SelectTab(2)
    elseif OpenMode("vendor") == "window" then
        -- the full window only when there's something to sell
        if (ns.totals and (ns.totals.vendorCount or 0) or 0) > 0 then UI.autoOpened = true; UI.Show(2) end   -- zero-ok: count
    elseif OpenMode("vendor") == "panel" then ns.QuickPanel.Show("vendor") end
end)
local function AutoClose()
    if UI.autoOpened then frame:Hide() end
    UI.autoOpened = false
end
ns.On("AH_CLOSED", AutoClose)
ns.On("MERCHANT_CLOSED", AutoClose)
