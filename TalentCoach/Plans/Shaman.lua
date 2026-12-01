-- =====================================================================
--  Talent Coach - Plans/Shaman.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Elemental/Enhancement/Restoration), why }
--  Talent names and trees from wowforever.gg's talent data (26 Nov 2026,
--  after the 2 Nov 2026 tree changes). The game's real tree always wins.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.SHAMAN = {
        {
            key = "enhancement_leveling_pve", name = "Enhancement leveling", mode = "PvE",
            -- exact level-by-level order from the site's leveling guide (data-curated-order)
            source = "wowforever.gg · 3 Nov 2026 (leveling guide, exact per-level order; talent data 26 Nov 2026)",
            points = {
                -- level 10-20
                { "Thundering Strikes",            5, 2, "+5% critical strike chance with spells and attacks." },
                { "Improved Lightning Shield",     3, 2, "Lightning Shield orbs deal more damage." },
                { "Mental Dexterity",              3, 2, "WoW: Forever talent: your Intellect also gives attack power." },
                -- level 21-30
                { "Elemental Weapons",             3, 2, "Stronger Rockbiter, Windfury and Flametongue weapons." },
                { "Shamanistic Focus",             1, 2, "WoW: Forever talent: shocks and Lightning Shield cost much less." },
                { "Improved Ghost Wolf",           2, 2, "Ghost Wolf casts faster and works indoors." },
                { "Flurry",                        4, 2, "After a melee crit, your next 3 swings are 30% faster." },
                -- level 31-40
                { "Flurry",                        1, 2, "Flurry to 5/5." },
                { "Stormstrike",                   1, 2, "Instant strike that makes your next shock or bolt hit harder." },
                { "Mental Quickness",              2, 2, "WoW: Forever talent: Intellect raises your spell damage." },
                { "Maelstrom Weapon",              5, 2, "WoW: Forever talent: melee hits make Lightning Bolt fast and cheap." },
                { "Rage of the Farseer",           1, 2, "WoW: Forever capstone: 30% faster attacks for 25 sec." },
                -- level 41-50
                { "Convection",                    5, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                { "Concussion",                    5, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                -- level 51-60
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                { "Elemental Devastation",         3, 1, "Spell crits raise your melee crit chance for 10 sec." },
                { "Elemental Warding",             3, 1, "Take less Fire, Frost and Nature damage." },
                { "Call of Flame",                 3, 1, "Stronger Flame Shock and fire totems; Flame Shock lasts longer." },
            },
            notes = {
                "WoW: Forever: Mental Dexterity turns your Intellect into attack power - Intellect gear is good.",
                "Maelstrom Weapon stacks make Lightning Bolt fast and cheap - use 5 stacks to damage or heal.",
                "Drop totems only when the fight is long enough to be worth the mana.",
            },
            rotation = {
                "Keep Lightning Shield and Rockbiter Weapon active.",
                "Pull with Lightning Bolt, then Flame Shock early.",
                "From level 30: Stormstrike, then Earth Shock.",
                "At 5 Maelstrom stacks, cast an instant Lightning Bolt (or heal).",
                "Rage of the Farseer for tough fights.",
            },
            stats = {
                "Strength",
                "Intellect",
                "Agility",
                "Hit",
                "Stamina",
            },
        },
        {
            key = "elemental_dps_pve", name = "Elemental damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Convection",                    5, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                { "Concussion",                    5, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                -- level 21-30
                { "Elemental Alacrity",            3, 1, "Faster Lightning Bolt and Chain Lightning casts." },
                { "Call of Flame",                 3, 1, "Stronger Flame Shock and fire totems; Flame Shock lasts longer." },
                { "Reverberation",                 3, 1, "Shorter cooldown on your shocks." },
                { "Call of Thunder",               1, 1, "WoW: Forever talent: +5% crit on Lightning Bolt and Chain." },
                -- level 31-40
                { "Lightning Overload",            3, 1, "Lightning spells can cast a free second copy." },
                { "Elemental Reach",               2, 1, "Longer range for Lightning Bolt and Flame Shock." },
                { "Elemental Fury",                5, 1, "Much bigger critical hits with your spells." },
                -- level 41-50
                { "Lightning Mastery",             1, 1, "Capstone: faster Lightning Bolt and no Chain Lightning cooldown." },
                { "Improved Healing Wave",         5, 3, "Faster Healing Wave casts." },
                { "Mindfulness",                   3, 3, "WoW: Forever talent: keep 50% of mana regen while casting." },
                { "Tidal Focus",                   1, 3, "Cheaper heals and fewer missed spells." },
                -- level 51-60
                { "Tidal Focus",                   4, 3, "Tidal Focus to 5/5." },
                { "Water Shield",                  1, 3, "WoW: Forever talent: a shield that gives you mana back." },
                { "Natural Grace",                 3, 3, "Less threat from your spells." },
                { "Totemic Focus",                 1, 3, "Totems cost 25% less mana." },
                { "Mana Tide Totem",               1, 3, "A totem that restores mana to your group." },
            },
            notes = {
                "WoW: Forever: Chain Lightning now has a 2.5 sec cast and costs much more mana - pick its casts.",
                "Plan Lightning Mastery for your main damage window.",
            },
            rotation = {
                "Keep useful totems in range of your group.",
                "Lightning Bolt is your main spell.",
                "Chain Lightning only when its damage is worth the mana.",
                "Lightning Mastery for burst; keep mana for shocks and interrupts.",
            },
            stats = {
                "Spell Damage",
                "Spell Hit",
                "Spell Critical Strike",
                "Intellect",
                "Mana per 5 sec",
            },
        },
        {
            key = "enhancement_dps_pve", name = "Enhancement damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Thundering Strikes",            5, 2, "+5% critical strike chance with spells and attacks." },
                { "Mental Dexterity",              3, 2, "WoW: Forever talent: your Intellect also gives attack power." },
                { "Ancestral Knowledge",           2, 2, "+10% Intellect - more mana (and attack power with Dexterity)." },
                { "Elemental Weapons",             1, 2, "Stronger Rockbiter, Windfury and Flametongue weapons." },
                -- level 21-30
                { "Elemental Weapons",             2, 2, "Elemental Weapons to 3/3." },
                { "Shamanistic Focus",             1, 2, "WoW: Forever talent: shocks and Lightning Shield cost much less." },
                { "Ancestral Knowledge",           1, 2, "Ancestral Knowledge to 3/5." },
                { "Flurry",                        5, 2, "After a melee crit, your next 3 swings are 30% faster." },
                { "Stormstrike",                   1, 2, "Instant strike that makes your next shock or bolt hit harder." },
                -- level 31-40
                { "Mental Quickness",              2, 2, "WoW: Forever talent: Intellect raises your spell damage." },
                { "Ancestral Knowledge",           2, 2, "Ancestral Knowledge to 5/5." },
                { "Maelstrom Weapon",              5, 2, "WoW: Forever talent: melee hits make Lightning Bolt fast and cheap." },
                { "Rage of the Farseer",           1, 2, "WoW: Forever capstone: 30% faster attacks for 25 sec." },
                -- level 41-50
                { "Spirit Weapons",                1, 2, "Parry some attacks and control your threat with Rockbiter." },
                { "Improved Stormstrike",          2, 2, "WoW: Forever talent: Stormstrike also boosts mana regen." },
                { "Convection",                    4, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                { "Concussion",                    3, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                -- level 51-60
                { "Concussion",                    2, 1, "Concussion to 5/5." },
                { "Elemental Devastation",         1, 1, "Spell crits raise your melee crit chance for 10 sec." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                { "Elemental Devastation",         2, 1, "Elemental Devastation to 3/3." },
                { "Call of Flame",                 3, 1, "Stronger Flame Shock and fire totems; Flame Shock lasts longer." },
                { "Reverberation",                 1, 1, "Shorter cooldown on your shocks." },
            },
            notes = {
                "Save Rage of the Farseer for time you can really stay in melee.",
                "Don't waste Maelstrom stacks - spend 5 stacks before you get more.",
            },
            rotation = {
                "Keep weapon imbues and your totems up.",
                "Stormstrike on cooldown, then Earth Shock.",
                "Instant Lightning Bolt at 5 Maelstrom stacks.",
                "Rage of the Farseer when you can stay on the target.",
            },
            stats = {
                "Strength",
                "Intellect",
                "Hit",
                "Agility",
                "Critical Strike",
            },
        },
        {
            key = "restoration_heal_pve", name = "Restoration healing", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Improved Healing Wave",         5, 3, "Faster Healing Wave casts." },
                { "Mindfulness",                   3, 3, "WoW: Forever talent: keep 50% of mana regen while casting." },
                { "Tidal Focus",                   3, 3, "Cheaper heals and fewer missed spells." },
                -- level 21-30
                { "Tidal Focus",                   2, 3, "Tidal Focus to 5/5." },
                { "Water Shield",                  1, 3, "WoW: Forever talent: a shield that gives you mana back." },
                { "Ancestral Healing",             3, 3, "Critical heals give the target extra armor." },
                { "Tidal Mastery",                 4, 3, "More critical heals." },
                -- level 31-40
                { "Tidal Mastery",                 1, 3, "Tidal Mastery to 5/5." },
                { "Nature's Swiftness",            1, 3, "Cooldown: your next Nature spell is instant." },
                { "Healing Way",                   3, 3, "Healing Wave heals 25% more." },
                { "Mana Tide Totem",               1, 3, "A totem that restores mana to your group." },
                { "Purification",                  4, 3, "All your heals are 10% stronger." },
                -- level 41-50
                { "Purification",                  1, 3, "Purification to 5/5." },
                { "Riptide",                       1, 3, "WoW: Forever capstone: a heal over time that boosts Chain Heal." },
                { "Totemic Focus",                 5, 3, "Totems cost 25% less mana." },
                { "Healing Focus",                 2, 3, "Less pushback when you are hit while healing." },
                { "Restorative Totems",            1, 3, "Stronger Mana Spring and Healing Stream totems." },
                -- level 51-60
                { "Restorative Totems",            4, 3, "Restorative Totems to 5/5." },
                { "Ancestral Knowledge",           5, 2, "+10% Intellect - more mana (and attack power with Dexterity)." },
                { "Guardian Totems",               1, 2, "Stronger Stoneskin and Windwall totems." },
            },
            notes = {
                "WoW: Forever: Riptide only heals over time (no direct heal) and has a 12 sec cooldown.",
                "Include Water Shield in your mana plan; coordinate Mana Tide with other healers.",
            },
            rotation = {
                "Water Shield up; Mana Spring and Healing Stream totems down.",
                "Healing Wave on the player in danger first.",
                "Riptide on a target, then Chain Heal through it when several are hurt.",
                "Nature's Swiftness for an instant emergency heal.",
            },
            stats = {
                "Healing Power",
                "Mana per 5 sec",
                "Intellect",
                "Spell Critical Strike",
                "Stamina",
            },
        },
}
