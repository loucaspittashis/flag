-- =====================================================================
--  FLAG - Config.lua
--  EVERYTHING you might want to tweak lives in this one file:
--  rules, colors, sizes, fonts and texts. Change a value, /reload, done.
-- =====================================================================
local ADDON, ns = ...

ns.Config = {

    -- -----------------------------------------------------------------
    --  RULES
    -- -----------------------------------------------------------------
    -- Default settings for new installs (players can change these in the
    -- in-game Settings tab; their choices are saved in ForeverGoldRouterDB).
    -- Features that ship switched off and are turned on one per release
    -- (see PatchNotes.lua). "/flag preview on" shows them early on your PC.
    features = {
        bestDungeon    = true,    -- 1.3.0  Farming > Best dungeon
        rollAdvisor    = true,    -- 1.4.0  Need / Greed advice on loot rolls
        marketWarnings = true,    -- 1.4.0  crash & spike warnings for items you own
        welcomeCard    = true,    -- 1.3.0  one-time welcome card (hourly prices)
        hourlyStatus   = true,    -- 1.4.0  "hourly prices on" in the header + one-time message
        lootCard       = true,    -- 1.4.0  bags-full loot card (what to toss)
        flagBags       = true,    -- 1.4.0  FLAG Bags: bag window sorted by advice (Bags.lua)
    },

    defaults = {
        minProfitPct     = 20,    -- AH must beat vendor by this % (after fees)
        undercutCopper   = 0,     -- undercut for gear (commodities match price)
        duration         = 2,     -- 1 = 12h, 2 = 24h, 3 = 48h
        autoOpenAtAH     = true,
        autoOpenAtVendor = true,
        showBadges       = true,  -- colored markers on bag / bank slots
        itemLevelEverywhere = true, -- item level in tooltips, on the character sheet and inspect (+ average)
        bagItemLevel     = true,  -- item level in the corner of armour and weapons in FLAG Bags
        boldMarkers      = false,
        chatLevel        = "normal", -- Settings > Messages: few / normal / all (how much FLAG writes in chat) -- old look: coloured frame + tag (AH, VEND, DE...) on every slot; off = rarity + small marks
        bagColumns       = 12,    -- FLAG Bags: slots per row
        restockReminder  = true,  -- at a vendor: offer to buy the class reagents / ammo you're low on
        showTooltip      = true,  -- extra lines on item tooltips
        tooltipFull      = false, -- false = short tooltip, full details while Shift is held
        smartPricing     = true,  -- adjust price by sales speed (see below)
        suggestDisenchant = true, -- mark gear whose materials are worth more than AH/vendor
        includeSoulbound = false, -- list soulbound items in Vendor & DE (tick box in that tab)
        bagsFullHelper   = true,  -- skull on your least valuable item when bags are almost full
        addSkinning      = true,  -- Farming: add skinning value to gold per kill (if you have Skinning)
        useSellChance    = true,  -- vendor items that rarely sell (expected loss from deposits)
        buffReminder     = true,
        dungeonQuestAlert = true, -- tell me when I walk past a dungeon quest (or chain step) I can take
        transportTimers  = true,  -- zeppelin & boat timers near docks (Transport.lua)
        transportShare   = true,  -- share boat times with FLAG users on the realm (hidden addon channel)
        gatherMap        = true,  -- herb & ore pins (Gather.lua)
        gatherWorldMap   = true,  --   on the world map
        gatherMinimap    = true,  --   on the minimap
        gatherDatabase   = true,  --   known spawn points too, not only your own finds
        gatherShare      = true,  --   swap finds with other FLAG users (guild, group, realm channel)
        gatherShow       = "both", --   "herb", "ore" or "both"
        gatherAllKinds   = false, --   also herbs/ore of a profession you don't have
        gatherMapAll     = false, --   world map: every herb/ore, not only those that still give skill
        gatherShowTooHigh = false, --  known spawns of herbs/ore above your skill too
        gatherNodeIcons  = false, --   the game's icon over nearby herbs/veins (soft-target settings; restored when off)
        checkUpgrades    = true,  -- green arrow on gear that's better than what you wear (never sold)  -- icons for your class's missing self-buffs (click to cast)
        replaceXPBar     = true,  -- show the FLAG XP bar instead of Blizzard's
        xpBarHideAtMax   = true,  --   but not at max level (nothing left to show): the game's own bar comes back
        windowOpacity    = 100,   -- main window background, 15-100 (Settings > Window)
        theme            = "clean", -- window look: clean / forsaken / classic / alliance (Theme.lua)
        effects          = "subtle", -- glow and window fade: full / subtle / off
        saleBanners      = true,   -- a banner (and coin sound) when something sells (Effects.lua)
        meleeRange       = false,  -- melee range brackets around your character (MeleeRange.lua), off by default
        priceMode        = "smart", -- all items: "smart", "match" (cheapest) or "undercut" (1c below)
        minPostValue     = 200,     -- don't suggest posting a stack worth less than this (copper; 200 = 2s)
        liveCheck        = true,    -- search the AH for live prices of your Post queue (/fgr live off)
    },

    -- Smart pricing: % added to the market price depending on how fast an
    -- item sells (velocity comes from sync_trends.py).
    --   HIGH   sells fast -> ask a bit more, it will still sell
    --   SLOW   sells slow -> undercut so yours is bought first
    --   UNKNOWN not enough sync history yet -> plain market price
    smartPricing = { HIGH = 10, NORMAL = 0, SLOW = -5, UNKNOWN = 0 },

    -- "Bags full" helper: mark the least valuable item when you have this
    -- many free bag slots or fewer.
    bagsFullSlots = 2,
    bagsFullIcon  = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",   -- skull

    -- XP bar (XP.lua)
    xpBarHeight = 20,
    xpBarWidth  = 1024,   -- used only when Blizzard's bar can't be found
    xpColors = {
        current = { 0.05, 0.27, 0.49 },   -- deep blue: your XP
        quests  = { 0.94, 0.62, 0.15 },   -- gold: completed quests not turned in
        rested  = { 0.55, 0.89, 0.95 },   -- light cyan: rested bonus
        text    = { 0.42, 0.66, 0.91 },   -- XP numbers in tooltips
    },

    -- Farming tab
    minOwnKills    = 20,   -- after this many of YOUR kills, use your own drop rates
    farmLevelRange = 4,    -- "Near my level" = mobs within this many levels of you

    -- "Sure sell" pricing: only trust this share of the estimated sales
    -- (Blizzard's data can't tell sales from cancelled auctions).
    sureSellSafety = 0.5,
    sureSellListedCap = 0.5,                      -- ...and never more than half of what's listed now
    -- New competitors: of the units others post during your auction at or below
    -- market, this share is expected to land ahead of you (they arrive spread
    -- over the auction, so on average about half of them beat you to buyers).
    sureSellNewcomerShare = 0.5,
    sureSellSteps  = { 1.00, 1.05, 1.10, 1.20 },  -- same order as the sync's price ladder (max +20%)

    -- Steps of the manual price buttons in the Post Queue (in %).
    priceSteps = { -5, -1, 1, 5 },
    maxManualAdjust = 50,  -- manual adjust is limited to +/- this %

    trendHotPct   = 25,    -- 24h price rise that marks an item as "Trending"
    bankAlertPct  = 30,    -- 24h price rise that triggers a Bank Alert

    ahCut         = 0.05,  -- Alliance / Horde auction house cut (5%)
    neutralAHCut  = 0.15,  -- Neutral (Blackwater) auction house cut (15%)

    -- Deposit estimate = vendor price * depositRate * durationMultiplier.
    -- While the AH is open the addon asks the game for the exact deposit.
    -- The deposit is REFUNDED when an item sells, so by default it is only
    -- shown in tooltips, not subtracted from profit. Set to true to treat it
    -- as a cost (more cautious for slow-selling items).
    includeDeposit     = false,
    depositRate        = 0.15,
    durationMultiplier = { 1, 2, 4 },        -- 12h, 24h, 48h
    durationLabels     = { "12h", "24h", "48h" },

    -- Round posting prices down to whole silver? Retail's AH needs that, but
    -- the WoW: Forever AH accepts copper prices, so leave this off.
    roundToSilver = false,

    -- Safety: the Vendor button never sells items of this quality or higher
    -- (0 gray, 1 white, 2 green, 3 blue, 4 epic, 5 legendary).
    neverSellQualityAtOrAbove = 4,

    -- Your class's spell reagents: never suggested for the AH, vendor or DE
    -- (only for the class that uses them - a warrior can still sell Ankhs).
    classReagents = {
        DRUID   = { [17034] = "Rebirth", [17035] = "Rebirth", [17036] = "Rebirth", [17037] = "Rebirth",
                    [17038] = "Rebirth", [17021] = "Gift of the Wild", [17026] = "Gift of the Wild" },
        SHAMAN  = { [17030] = "Reincarnation", [17058] = "Water Walking", [17057] = "Water Breathing" },
        PALADIN = { [17033] = "Divine Intervention", [21177] = "Greater Blessings" },
        PRIEST  = { [17028] = "Prayer of Fortitude", [17029] = "Prayer of Spirit", [17056] = "Levitate" },
        MAGE    = { [17020] = "Arcane Brilliance", [17031] = "Teleport", [17032] = "Portal", [17056] = "Slow Fall" },
        ROGUE   = { [5140] = "Vanish", [5530] = "Blind" },
        WARLOCK = { [6265] = "Soul Shard spells", [5565] = "Inferno", [16583] = "Ritual of Doom" },
    },

    -- Restock reminder: how many of each class reagent to keep (players change it with -/+).
    -- Ammo: 1000 shots of the type you have equipped.
    restockDefaults = {
        [17030] = 5,  -- Ankh
        [17058] = 10, -- Fish Oil
        [17057] = 10, -- Shiny Fish Scales
        [17033] = 5,  -- Symbol of Divinity
        [21177] = 40, -- Symbol of Kings
        [17028] = 20, -- Holy Candle
        [17029] = 20, -- Sacred Candle
        [17056] = 10, -- Light Feather
        [17020] = 20, -- Arcane Powder
        [17031] = 10, -- Rune of Teleportation
        [17032] = 5,  -- Rune of Portals
        [5140]  = 20, -- Flash Powder
        [5530]  = 10, -- Blinding Powder
        [5565]  = 5,  -- Infernal Stone
        [16583] = 5,  -- Demonic Figurine
        [17021] = 20, -- Wild Berries
        [17026] = 20, -- Wild Thornroot
        [17034] = 5, [17035] = 5, [17036] = 5, [17037] = 5, [17038] = 5,   -- Rebirth seeds
    },

    -- Profession tools: never vendored, disenchanted or listed (soulbound or not).
    -- All fishing poles are protected automatically. Add item IDs here if needed.
    protectedItems = {
        [6218] = true,  -- Runed Copper Rod
        [6339] = true,  -- Runed Silver Rod
        [11130] = true, -- Runed Golden Rod
        [11145] = true, -- Runed Truesilver Rod
        [16207] = true, -- Runed Arcanite Rod
        [2901] = true,  -- Mining Pick
        [7005] = true,  -- Skinning Knife
        [5956] = true,  -- Blacksmith Hammer
        [6219] = true,  -- Arclight Spanner
        [10498] = true, -- Gyromatic Micro-Adjustor
        [9149] = true,  -- Philosopher's Stone
    },

    -- Seconds between each item sold by "Vendor All" (gentle on the server).
    vendorSellDelay = 0.2,

    -- -----------------------------------------------------------------
    --  LOOK & FEEL
    -- -----------------------------------------------------------------
    frame = {
        width     = 930,
        height    = 645,
        scale     = 1.0,
        rowHeight = 30,
    },

    font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
    fontSize = { title = 16, normal = 12, small = 10, big = 18 },

    -- Colors are { red, green, blue, alpha } from 0 to 1.
    colors = {
        background = { 0.055, 0.062, 0.078, 0.97 },
        panel      = { 0.090, 0.100, 0.122, 1.00 },
        panelHover = { 0.130, 0.145, 0.175, 1.00 },
        border     = { 0.180, 0.200, 0.240, 1.00 },
        accent     = { 1.000, 0.780, 0.250, 1.00 },  -- gold
        text       = { 0.920, 0.930, 0.950, 1.00 },
        muted      = { 0.550, 0.580, 0.640, 1.00 },
        positive   = { 0.300, 0.850, 0.450, 1.00 },
        negative   = { 0.950, 0.350, 0.330, 1.00 },
        info       = { 0.350, 0.650, 1.000, 1.00 },
        warning    = { 0.700, 0.180, 0.150, 1.00 },
        primaryBtn = { 0.180, 0.520, 0.300, 1.00 },
        dangerBtn  = { 0.600, 0.200, 0.180, 1.00 },
        disabled   = { 0.140, 0.150, 0.170, 1.00 },
    },

    -- The four item categories ("buckets"). Each gets a color, a label and
    -- a raid-marker icon drawn on bag slots (shapes help color-blind users).
    -- Upgrade check: how much each stat is worth per spec in WoW: FOREVER.
    -- GENERATED from "Pawn Forever" (GearQuest Forever data) - level 60 set.
    -- The spec's main stat = 1. CLASS_1/2/3 = talent tree (most points = your spec).
    -- Units: CRIT/HIT/HASTE/EXPERTISE/DODGE/PARRY/BLOCK = per 1%; DEF = per 1 defense;
    -- DPS = melee weapon DPS, RDPS = ranged weapon DPS, WAND = wand DPS, FERALAP = feral attack power.
    -- In Forever spell and melee crit/hit are ONE stat each.
    statWeights = {
        WARRIOR_1 = { STR = 1, AGI = 0.35, STA = 0.25, AP = 0.5, CRIT = 8.4, HIT = 13.5, HASTE = 4, EXPERTISE = 13.5, DPS = 7 },   -- Arms
        WARRIOR_2 = { STR = 1, AGI = 0.4, STA = 0.25, AP = 0.55, CRIT = 9.1, HIT = 14.5, HASTE = 4.5, EXPERTISE = 14.5, DPS = 3.41 },   -- Fury
        WARRIOR_3 = { STR = 0.25, AGI = 0.3, STA = 1, AP = 0.12, CRIT = 3.78, HIT = 5.2, HASTE = 1.7, EXPERTISE = 7.8, DEF = 0.85, DODGE = 7.8, PARRY = 9, BLOCK = 3, BLOCKVALUE = 0.7, DPS = 1.75 },   -- Protection
        PALADIN_1 = { STA = 0.22, INT = 0.63, SPI = 0.22, SP = 1, HEAL = 0.96, CRIT = 8.3, HIT = 0.37, HASTE = 3.7, MP5 = 0.81 },   -- Holy
        PALADIN_2 = { STR = 0.3, AGI = 0.4, STA = 1, INT = 0.2, AP = 0.15, SP = 0.9, CRIT = 4.9, HIT = 6.5, HASTE = 2.5, EXPERTISE = 9.75, MP5 = 0.2, ARMOR = 0.2, DEF = 0.85, DODGE = 7.8, PARRY = 9, BLOCK = 4, BLOCKVALUE = 0.45, DPS = 0.5 },   -- Protection
        PALADIN_3 = { STR = 1, AGI = 0.35, STA = 0.25, INT = 0.35, AP = 0.5, SP = 0.25, CRIT = 7.98, HIT = 13.7, HASTE = 4.7, EXPERTISE = 13.7, MP5 = 0.35, DPS = 4.31 },   -- Retribution
        HUNTER_1 = { AGI = 1, STA = 0.1, INT = 0.15, AP = 0.1, RAP = 0.5, CRIT = 10.92, HIT = 22, HASTE = 6.5, EXPERTISE = 1.1, RDPS = 14 },   -- Beast Mastery
        HUNTER_2 = { AGI = 1, STA = 0.1, INT = 0.4, AP = 0.1, RAP = 0.45, CRIT = 11.9, HIT = 23.5, HASTE = 6.5, EXPERTISE = 1.18, RDPS = 14 },   -- Marksmanship
        HUNTER_3 = { STR = 0.7, AGI = 1, STA = 0.1, INT = 0.15, AP = 0.45, RAP = 0.42, CRIT = 11.2, HIT = 22, HASTE = 6.5, EXPERTISE = 1.1, DPS = 10, RDPS = 6 },   -- Survival
        ROGUE_1 = { STR = 0.35, AGI = 1, STA = 0.1, AP = 0.4, CRIT = 12.6, HIT = 18.5, HASTE = 6, EXPERTISE = 18.5, DPS = 15 },   -- Assassination
        ROGUE_2 = { STR = 0.35, AGI = 1, STA = 0.1, AP = 0.35, CRIT = 11.9, HIT = 20, HASTE = 6.5, EXPERTISE = 20, DPS = 15 },   -- Combat
        ROGUE_3 = { STR = 0.35, AGI = 1, STA = 0.1, AP = 0.35, CRIT = 14, HIT = 18.5, HASTE = 6, EXPERTISE = 18.5, DPS = 15 },   -- Subtlety
        PRIEST_1 = { INT = 0.58, SPI = 0.55, SP = 0.3, HEAL = 1, CRIT = 4.9, HASTE = 4, MP5 = 2.35, WAND = 7 },   -- Discipline
        PRIEST_2 = { INT = 0.55, SPI = 0.65, SP = 0.3, HEAL = 1, CRIT = 5.6, HASTE = 4, MP5 = 2.2, WAND = 7 },   -- Holy
        PRIEST_3 = { STA = 0.1, INT = 0.4, SPI = 0.2, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 6, MP5 = 0.3, WAND = 7 },   -- Shadow
        SHAMAN_1 = { STA = 0.1, INT = 0.45, SPI = 0.1, SP = 1, CRIT = 10.5, HIT = 12.5, HASTE = 6, MP5 = 0.35 },   -- Elemental
        SHAMAN_2 = { STR = 1, AGI = 0.55, STA = 0.14, INT = 0.68, AP = 0.5, SP = 0.18, CRIT = 10.82, HIT = 12.73, HASTE = 5, EXPERTISE = 12.73, DPS = 16.36 },   -- Enhancement
        SHAMAN_3 = { STA = 0.1, INT = 0.55, SPI = 0.35, SP = 0.3, HEAL = 1, CRIT = 4.9, HASTE = 4, MP5 = 2.1 },   -- Resto
        MAGE_1 = { STA = 0.1, INT = 0.5, SPI = 0.1, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 5.5, MP5 = 0.3, WAND = 7 },   -- Arcane
        MAGE_2 = { STA = 0.1, INT = 0.45, SPI = 0.1, SP = 1, CRIT = 11.9, HIT = 12.5, HASTE = 5.5, MP5 = 0.3, WAND = 7 },   -- Fire
        MAGE_3 = { STA = 0.1, INT = 0.45, SPI = 0.1, SP = 1, CRIT = 9.1, HIT = 12.5, HASTE = 5.5, MP5 = 0.3, WAND = 7 },   -- Frost
        WARLOCK_1 = { STA = 0.18, INT = 0.4, SPI = 0.28, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 5, MP5 = 0.3, WAND = 7 },   -- Affliction
        WARLOCK_2 = { STA = 0.2, INT = 0.4, SPI = 0.15, SP = 1, CRIT = 9.1, HIT = 12.5, HASTE = 5, MP5 = 0.3, WAND = 7 },   -- Demonology
        WARLOCK_3 = { STA = 0.18, INT = 0.4, SPI = 0.15, SP = 1, CRIT = 13.3, HIT = 12.5, HASTE = 5, MP5 = 0.3, WAND = 7 },   -- Destruction
        DRUID_1 = { STA = 0.1, INT = 0.4, SPI = 0.1, SP = 1, CRIT = 9.8, HIT = 12, HASTE = 6, MP5 = 0.3 },   -- Balance
        DRUID_2 = { STR = 0.7, AGI = 1, STA = 0.12, AP = 0.35, FERALAP = 0.35, CRIT = 11.9, HIT = 13, HASTE = 6, EXPERTISE = 13, DPS = 4.9 },   -- Feral Cat
        DRUID_2_BEAR = { STR = 0.49, AGI = 0.76, STA = 1, AP = 0.25, FERALAP = 0.25, CRIT = 11.28, HIT = 12.22, HASTE = 1.39, EXPERTISE = 18.33, ARMOR = 0.14, DEF = 1.18, DODGE = 11.67, DPS = 6.81 },   -- Bear
        DRUID_3 = { INT = 0.55, SPI = 0.4, SP = 0.3, HEAL = 1, CRIT = 4.9, HASTE = 4, MP5 = 2.2 },   -- Resto
    },
    -- Same source, leveling set (used under the level cap: more Stamina, armor and mana)
    statWeightsLeveling = {
        WARRIOR_1 = { STR = 1, AGI = 0.35, STA = 0.75, AP = 0.5, CRIT = 8.4, HIT = 13.5, HASTE = 4, EXPERTISE = 13.5, DPS = 7 },   -- Arms
        WARRIOR_2 = { STR = 1, AGI = 0.4, STA = 0.75, AP = 0.55, CRIT = 9.1, HIT = 14.5, HASTE = 4.5, EXPERTISE = 14.5, DPS = 3.41 },   -- Fury
        WARRIOR_3 = { STR = 0.08, AGI = 0.1, STA = 1, AP = 0.04, CRIT = 1.26, HIT = 1.73, HASTE = 0.57, EXPERTISE = 2.6, ARMOR = 0.04, DEF = 0.28, DODGE = 2.6, PARRY = 3, BLOCK = 1, BLOCKVALUE = 0.23, DPS = 0.58 },   -- Protection
        PALADIN_1 = { STA = 0.53, INT = 1, SPI = 0.35, SP = 0.79, HEAL = 0.76, CRIT = 6.59, HIT = 0.29, HASTE = 2.94, MP5 = 1.29 },   -- Holy
        PALADIN_2 = { STR = 0.1, AGI = 0.13, STA = 1, INT = 0.13, SPI = 0.03, AP = 0.05, SP = 0.3, CRIT = 1.63, HIT = 2.17, HASTE = 0.83, EXPERTISE = 3.25, MP5 = 0.13, ARMOR = 0.13, DEF = 0.28, DODGE = 2.6, PARRY = 3, BLOCK = 1.33, BLOCKVALUE = 0.15, DPS = 0.17 },   -- Protection
        PALADIN_3 = { STR = 1, AGI = 0.35, STA = 0.75, INT = 0.7, SPI = 0.1, AP = 0.5, SP = 0.25, CRIT = 7.98, HIT = 13.7, HASTE = 4.7, EXPERTISE = 13.7, MP5 = 0.7, DPS = 4.31 },   -- Retribution
        HUNTER_1 = { AGI = 1, STA = 0.3, INT = 0.3, AP = 0.1, RAP = 0.5, CRIT = 10.92, HIT = 22, HASTE = 6.5, EXPERTISE = 1.1, MP5 = 0.1, RDPS = 14 },   -- Beast Mastery
        HUNTER_2 = { AGI = 1, STA = 0.3, INT = 0.8, AP = 0.1, RAP = 0.45, CRIT = 11.9, HIT = 23.5, HASTE = 6.5, EXPERTISE = 1.18, MP5 = 0.1, RDPS = 14 },   -- Marksmanship
        HUNTER_3 = { STR = 0.7, AGI = 1, STA = 0.3, INT = 0.3, AP = 0.45, RAP = 0.42, CRIT = 11.2, HIT = 22, HASTE = 6.5, EXPERTISE = 1.1, MP5 = 0.1, DPS = 10, RDPS = 6 },   -- Survival
        ROGUE_1 = { STR = 0.35, AGI = 1, STA = 0.3, AP = 0.4, CRIT = 12.6, HIT = 18.5, HASTE = 6, EXPERTISE = 18.5, DPS = 15 },   -- Assassination
        ROGUE_2 = { STR = 0.35, AGI = 1, STA = 0.3, AP = 0.35, CRIT = 11.9, HIT = 20, HASTE = 6.5, EXPERTISE = 20, DPS = 15 },   -- Combat
        ROGUE_3 = { STR = 0.35, AGI = 1, STA = 0.3, AP = 0.35, CRIT = 14, HIT = 18.5, HASTE = 6, EXPERTISE = 18.5, DPS = 15 },   -- Subtlety
        PRIEST_1 = { STA = 0.21, INT = 1, SPI = 0.95, SP = 0.26, HEAL = 0.86, CRIT = 4.22, HASTE = 3.45, MP5 = 4.05, WAND = 6.03 },   -- Discipline
        PRIEST_2 = { STA = 0.22, INT = 1, SPI = 1.18, SP = 0.27, HEAL = 0.91, CRIT = 5.09, HASTE = 3.64, MP5 = 4, WAND = 6.36 },   -- Holy
        PRIEST_3 = { STA = 0.3, INT = 0.8, SPI = 0.4, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 6, MP5 = 0.6, WAND = 7 },   -- Shadow
        SHAMAN_1 = { STA = 0.3, INT = 0.9, SPI = 0.2, SP = 1, CRIT = 10.5, HIT = 12.5, HASTE = 6, MP5 = 0.7 },   -- Elemental
        -- Enhancement: Strength stays first (1 Str = 2 attack power; Intellect only becomes
        -- attack power through Mental Dexterity) - Intellect gets a smaller leveling bonus
        SHAMAN_2 = { STR = 1, AGI = 0.55, STA = 0.42, INT = 0.8, AP = 0.5, SP = 0.18, CRIT = 10.82, HIT = 12.73, HASTE = 5, EXPERTISE = 12.73, MP5 = 0.1, DPS = 16.36 },   -- Enhancement
        SHAMAN_3 = { STA = 0.27, INT = 1, SPI = 0.64, SP = 0.27, HEAL = 0.91, CRIT = 4.45, HASTE = 3.64, MP5 = 3.82 },   -- Resto
        MAGE_1 = { STA = 0.3, INT = 1, SPI = 0.2, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 5.5, MP5 = 0.6, WAND = 7 },   -- Arcane
        MAGE_2 = { STA = 0.3, INT = 0.9, SPI = 0.2, SP = 1, CRIT = 11.9, HIT = 12.5, HASTE = 5.5, MP5 = 0.6, WAND = 7 },   -- Fire
        MAGE_3 = { STA = 0.3, INT = 0.9, SPI = 0.2, SP = 1, CRIT = 9.1, HIT = 12.5, HASTE = 5.5, MP5 = 0.6, WAND = 7 },   -- Frost
        WARLOCK_1 = { STA = 0.54, INT = 0.8, SPI = 0.56, SP = 1, CRIT = 9.8, HIT = 12.5, HASTE = 5, MP5 = 0.6, WAND = 7 },   -- Affliction
        WARLOCK_2 = { STA = 0.6, INT = 0.8, SPI = 0.3, SP = 1, CRIT = 9.1, HIT = 12.5, HASTE = 5, MP5 = 0.6, WAND = 7 },   -- Demonology
        WARLOCK_3 = { STA = 0.54, INT = 0.8, SPI = 0.3, SP = 1, CRIT = 13.3, HIT = 12.5, HASTE = 5, MP5 = 0.6, WAND = 7 },   -- Destruction
        DRUID_1 = { STA = 0.3, INT = 0.8, SPI = 0.2, SP = 1, CRIT = 9.8, HIT = 12, HASTE = 6, MP5 = 0.6 },   -- Balance
        DRUID_2 = { STR = 0.7, AGI = 1, STA = 0.36, AP = 0.35, FERALAP = 0.35, CRIT = 11.9, HIT = 13, HASTE = 6, EXPERTISE = 13, DPS = 4.9 },   -- Feral Cat
        DRUID_2_BEAR = { STR = 0.16, AGI = 0.25, STA = 1, INT = 0.05, AP = 0.08, FERALAP = 0.08, CRIT = 3.76, HIT = 4.07, HASTE = 0.46, EXPERTISE = 6.11, MP5 = 0.05, ARMOR = 0.09, DEF = 0.39, DODGE = 3.89, DPS = 2.27 },   -- Bear
        DRUID_3 = { STA = 0.22, INT = 1, SPI = 0.73, SP = 0.27, HEAL = 0.91, CRIT = 4.45, HASTE = 3.64, MP5 = 4 },   -- Resto
    },
    -- No talents yet (under level 10): use this tree per class
    defaultSpec = { WARRIOR = 1, PALADIN = 3, HUNTER = 1, ROGUE = 2, PRIEST = 3, SHAMAN = 2, MAGE = 3, WARLOCK = 1, DRUID = 2 },
    levelCap = 60,   -- under this level the leveling values are used
    -- Forever tooltips can show ratings instead of %: this many rating = 1%
    ratingPerPercent = { CRIT = 14, HIT = 10, DODGE = 12, PARRY = 15, BLOCK = 5, HASTE = 10 },
    -- Stat values that depend on a talent (names and numbers from WoW: Forever's
    -- talent data). The spec values above assume the talent is taken; FLAG reads
    -- your ranks and scales down what you don't have yet:
    --   without = crit-damage talents: the stat is worth "without" x its value at
    --             0 ranks, full value at max ranks (+100% crit bonus -> ~0.6;
    --             +20-30% melee crit bonus -> ~0.85)
    --   convert = a stat that feeds another: e.g. Intellect -> spell damage (60%);
    --             the missing ranks' share of that is taken off
    --   pct     = "+10% Intellect" talents: the stat is worth (1 + pct x ranks/max) / (1 + pct)
    -- Do weapon "chance on hit" effects fire in Cat / Bear form on this client?
    -- Classic Era: no. WoW: Forever: yes - its class page and guides say weapon
    -- enchants and chance-on-hit effects work while shapeshifted (and Windfury
    -- procs in form). Set false if that changes.
    feralWeaponProcs = true,

    talentStatAdjust = {
        WARRIOR_1 = { { talent = "Impale", stat = "CRIT", without = 0.85 } },
        PALADIN_1 = { { talent = "Divine Strength", stat = "STR", pct = 0.10 } },
        PALADIN_2 = { { talent = "Divine Intellect", stat = "INT", pct = 0.10 } },
        PALADIN_3 = { { talent = "Champion of the Light", convert = "INT", to = { SP = 0.6 } } },
        HUNTER_2  = { { talent = "Mortal Shots", stat = "CRIT", without = 0.8 },
                      { talent = "Careful Aim", convert = "INT", to = { AP = 1.0 } } },
        HUNTER_3  = { { talent = "Lightning Reflexes", stat = "AGI", pct = 0.15 } },
        ROGUE_1   = { { talent = "Lethality", stat = "CRIT", without = 0.85 } },
        PRIEST_1  = { { talent = "Mental Strength", stat = "INT", pct = 0.10 } },
        PRIEST_2  = { { talent = "Spiritual Guidance", convert = "SPI", to = { HEAL = 0.25, SP = 0.08 } } },
        PRIEST_3  = { { talent = "Shadowform", stat = "CRIT", without = 0.6 } },
        SHAMAN_1  = { { talent = "Elemental Fury", stat = "CRIT", without = 0.6 } },
        SHAMAN_2  = { { talent = "Mental Dexterity", convert = "INT", to = { AP = 1.0 } },
                      { talent = "Mental Quickness", convert = "INT", to = { SP = 0.3 } },
                      { talent = "Ancestral Knowledge", stat = "INT", pct = 0.10 } },
        MAGE_1    = { { talent = "Arcane Mind", stat = "CRIT", without = 0.6 },
                      { talent = "Arcane Mind", stat = "INT", pct = 0.10 } },
        MAGE_2    = { { talent = "Ignite", stat = "CRIT", without = 0.75 } },
        MAGE_3    = { { talent = "Ice Shards", stat = "CRIT", without = 0.6 } },
        WARLOCK_1 = { { talent = "Pandemic", stat = "CRIT", without = 0.6 } },
        WARLOCK_3 = { { talent = "Ruin", stat = "CRIT", without = 0.6 } },
        DRUID_1   = { { talent = "Vengeance", stat = "CRIT", without = 0.6 } },
        DRUID_2   = { { talent = "Natural Instinct", stat = "CRIT", without = 0.85 } },
        DRUID_3   = { { talent = "Heart of the Wild", stat = "INT", pct = 0.10 },
                      { talent = "Living Spirit", stat = "SPI", pct = 0.15 } },
    },

    -- Force a spec instead of reading your talents, e.g. "WARRIOR_3" or "DRUID_2_BEAR" (nil = automatic)
    upgradeSpec = nil,
    upgradeMinPct      = 5,   -- under this % better counts as "about the same" (a few points either way is a tie: e.g. +5 spell damage for -6 mana per 5)
    finderLevelsAhead = 0,    -- AH finder / Respec planner: only gear you can wear now
    upgradeLevelsAhead = 3,   -- also keep upgrades you can wear within this many levels

    -- Bag badges: each kind has its own colour, its own corner icon (same colour)
    -- AND a short text tag, so they never look alike. Gold is FLAG's accent
    -- colour, so no badge uses it.
    buckets = {
        UPGRADE    = { label = "Upgrade",    tag = "UP",   color = { 0.20, 1.00, 0.45 },
                       icon = "Interface\\Buttons\\UI-MicroStream-Green" },               -- green arrow
        POST_AH    = { label = "Post on AH", tag = "AH",   color = { 0.30, 0.65, 1.00 },
                       icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6" }, -- blue square
        HOLD_TREND = { label = "Trending",   tag = "HOT",  color = { 1.00, 0.55, 0.15 },
                       icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_2" }, -- orange circle
        VENDOR     = { label = "Vendor",     tag = "VEND", color = { 0.95, 0.30, 0.28 },
                       icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7" }, -- red cross
        BANK_ALERT = { label = "Bank Alert", tag = "SELL", color = { 0.85, 0.88, 0.95 },
                       icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_5" }, -- silver moon
        DISENCHANT = { label = "Disenchant", tag = "DE",   color = { 0.72, 0.45, 1.00 },
                       icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3" }, -- purple diamond
    },
    -- markers only (these items are on no list): needed for a quest / you chose to keep it
    markers = {
        QUEST = { tag = "QUEST", color = { 1.00, 0.82, 0.10 }, icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" }, -- yellow star
        START = { tag = "START", color = { 0.20, 0.90, 1.00 }, icon = "Interface\\GossipFrame\\AvailableQuestIcon" },    -- cyan, with the quest "!": begins a quest
        KEEP  = { tag = "KEEP",  color = { 0.55, 0.85, 0.55 }, icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4" }, -- green triangle
        DONE  = { tag = "DONE",  color = { 0.75, 0.40, 0.35 }, icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" }, -- skull: its quests are done, safe to destroy
        TOSS  = { tag = "TOSS",  color = { 0.75, 0.40, 0.35 }, icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" }, -- skull: no quest in your log uses it (left over), safe to destroy
        LEARN = { tag = "LEARN", color = { 1.00, 0.45, 0.78 }, icon = "Interface\\GossipFrame\\TrainerGossipIcon" },          -- book: a recipe for you
    },

    -- Bag slot badge: "icon", "border" or "both".
    badgeStyle = "both",
    badgeSize  = 12,
    borderSize = 2,

    -- Velocity labels written by sync_trends.py and their colors.
    velocityColors = {
        HIGH   = { 0.30, 0.85, 0.45 },
        NORMAL = { 0.92, 0.93, 0.95 },
        SLOW   = { 0.95, 0.55, 0.30 },
        UNKNOWN = { 0.55, 0.58, 0.64 },
    },

    -- Zones whose auctioneer counts as Neutral even if faction detection
    -- fails. Add zone names here if your client uses different ones.
    neutralZones = {
        ["Booty Bay"] = true, ["Gadgetzan"] = true, ["Everlook"] = true,
        ["Blackwater"] = true,
    },
}
