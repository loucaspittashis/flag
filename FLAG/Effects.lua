-- =====================================================================
--  FLAG - Effects.lua
--  The good moments - kept few on purpose, so each one means something:
--    - at the AH: new sales     -> "3 auctions sold - 4g 20s on its way"
--    - a sale of 100g or more   -> the big stamped banner with a fanfare
--    - Vendor All done          -> just the coin sound (you watched it happen)
--  Collecting sale mail shows no banner (you're looking at it) unless one
--  of the sales was 100g or more.
--  The numbers are on the banner the moment it appears. Settings >
--  Display > "Sale banners" turns them off; Effects: Off keeps them
--  but without movement or sound.
-- =====================================================================
local ADDON, ns = ...
local format = string.format
local K = ns.ThemeKit
if not K then return end

local BIG = 1000000          -- 100g: a sale worth a fanfare
local COIN = "Interface\\Icons\\INV_Misc_Coin_02"
local BIGCOIN = "Interface\\Icons\\INV_Misc_Coin_17"

local function On() return not (ns.db and ns.db.saleBanners == false) end

local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local function IconFor(name)
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if info and name then
        local ok, _, _, _, _, _, _, _, _, _, tex = pcall(info, name)
        if ok and tex then return tex end
    end
    return COIN
end

-- Vendor All: the coin sound only (the chat line has the total)
ns.On("VENDOR_SOLD", function(count)
    if not On() or not count or count < 1 then return end
    if K.Sound then K.Sound("coin") end
end)

-- Sold auctions collected from the mailbox: one banner per batch
local batch, batchTimer
local function FlushBatch()
    batchTimer = nil
    local b = batch
    batch = nil
    if not (b and On()) then return end
    local big = b.best >= BIG
    if not big then return end   -- ordinary sale mail: no banner
    if #b.names == 1 then
        K.Banner({
            title = big and "Big sale!" or "Auction sold",
            text = format("%s%s - %s", b.names[1], (b.qty > 1) and (" x" .. b.qty) or "", ns.Money(b.total)),
            icon = big and BIGCOIN or IconFor(b.names[1]), sound = "coin", coins = true, big = big,
        })
    else
        K.Banner({
            title = big and "Big sales!" or format("%d auctions sold", #b.names),
            text = format("%s collected%s", ns.Money(b.total),
                big and format(" (best: %s)", ns.Money(b.best)) or ""),
            icon = big and BIGCOIN or COIN, sound = "coin", coins = true, big = big,
        })
    end
end
ns.On("SALE_COLLECTED", function(name, copper, qty)
    if not copper or copper <= 0 then return end
    batch = batch or { names = {}, total = 0, best = 0, qty = 0 }
    batch.names[#batch.names + 1] = name or "?"
    batch.total = batch.total + copper
    batch.best = math.max(batch.best, copper)
    batch.qty = batch.qty + (qty or 1)
    -- "Open all" takes a moment per mail: wait until it pauses
    if batchTimer then batchTimer:Cancel() end
    if C_Timer and C_Timer.NewTimer then batchTimer = C_Timer.NewTimer(1.5, FlushBatch)
    else FlushBatch() end
end)

-- At the AH: sales that happened since you last looked (this session)
local lastSold, lastCopper
ns.On("AH_SOLD_SEEN", function(count, copper)
    if not count then return end
    if lastSold and count > lastSold and On() then
        local n = count - lastSold
        local new = (copper or 0) - (lastCopper or 0)
        K.Banner({
            title = n == 1 and "An auction sold" or format("%d auctions sold", n),
            text = new > 0 and format("%s on its way by mail", ns.Money(new)) or "The gold is on its way by mail",
            icon = COIN, sound = "coin", coins = true, big = new >= BIG,
        })
    end
    lastSold, lastCopper = count, copper
end)

-- /flag banner - see what the banners look like
function ns.TestBanners()
    K.Banner({ title = "3 auctions sold", text = ns.Money(43798) .. " on its way by mail", icon = COIN, sound = "coin", coins = true })
    if C_Timer and C_Timer.After then
        C_Timer.After(1.2, function()
            K.Banner({ title = "Big sale!", text = "Black Lotus - " .. ns.Money(1250000), icon = BIGCOIN, sound = "coin", coins = true, big = true })
        end)
    end
end
