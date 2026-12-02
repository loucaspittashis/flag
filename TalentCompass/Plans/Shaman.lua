-- =====================================================================
--  Talent Compass - Plans/Shaman.lua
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
            source = "wowforever.gg · 3 Nov 2026 (leveling guide, per-level order; talent data 26 Nov 2026) · close to Wowhead (Enhancement leveling, 18 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            -- adjusted (cross-check): Improved Lightning Shield 3 -> Ancestral Knowledge 3, and Mental Dexterity
            -- moved to levels 15-17 (Wowhead's leveling build and talentsforever's most common order both go
            -- TS 5 -> Mental Dexterity 3 -> Ancestral Knowledge; Improved Lightning Shield is in under 20% of
            -- Enhancement builds); Convection 5 -> 3 pays for Improved Stormstrike 2 (Wowhead: "later Improved
            -- Stormstrike" for mana; 93% of Enhancement builds take it)
            points = {
                -- level 10-20
                { "Thundering Strikes",            5, 2, "+5% critical strike chance with spells and attacks." },
                { "Mental Dexterity",              3, 2, "WoW: Forever talent: your Intellect also gives attack power." },
                { "Ancestral Knowledge",           3, 2, "+6% Intellect - more mana and more attack power with Dexterity." },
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
                { "Improved Stormstrike",          2, 2, "WoW: Forever talent: Stormstrike keeps half your mana regen going while casting - less drinking." },
                { "Concussion",                    5, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                { "Convection",                    3, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                -- level 51-60
                { "Elemental Devastation",         3, 1, "Spell crits raise your melee crit chance for 10 sec." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                { "Tidal Focus",                   3, 3, "+hit chance and cheaper heals - fewer misses." },
                { "Call of Flame",                 3, 1, "Stronger Flame Shock and fire totems; Flame Shock lasts longer." },
            },
            notes = {
                "WoW: Forever: Mental Dexterity turns Intellect into attack power - good, but Strength is still better per point.",
                "Maelstrom Weapon stacks make Lightning Bolt fast and cheap - use 5 stacks to damage or heal.",
                "Drop totems only when the fight is long enough to be worth the mana.",
            },
            optional = {
                { "Ancestral Knowledge",           2, 2, "More Intellect, so more attack power via Mental Dexterity.", instead = "Improved Ghost Wolf" },
            },
            stats = { "Hit", "Strength", "Intellect", "Critical Strike", "Agility", "Attack Power" },   -- from FLAG SHAMAN_2
        },
        {
            key = "elemental_dps_pve", name = "Elemental damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's) · Wowhead (Mana Tide Totem raid build, 16 Nov 2026) · checked against talentsforever.com pick rates · adjusted · simulated",
            -- adjusted: the site took Improved Healing Wave 5 (a healing talent) as Restoration row filler;
            -- Tidal Focus 5 (+5% spell hit) reaches the same rows.
            -- adjusted (cross-check): now Wowhead's Mana Tide Totem raid build. Reverberation 5 -> Eye of the
            -- Storm 3 + Trial by Fire 1 (Wowhead's single-target rotation only keeps Flame Shock up, which lasts
            -- 30 sec with Call of Flame, so a shorter shock cooldown does little), and Natural Grace 2 +
            -- Improved Reincarnation 1 -> Thundering Strikes 4 (+4% spell crit, doubled by Elemental Fury;
            -- 82% of Elemental builds take Thundering Strikes, Natural Grace is under 20%). Natural Grace 1
            -- stays as the point that opens Mana Tide Totem's row.
            points = {
                -- level 10-20
                { "Convection",                    5, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                { "Concussion",                    5, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                -- level 21-30
                { "Elemental Alacrity",            3, 1, "Faster Lightning Bolt and Chain Lightning casts." },
                { "Call of Flame",                 3, 1, "Stronger Flame Shock and fire totems; Flame Shock lasts longer." },
                { "Eye of the Storm",              3, 1, "Lightning Bolt keeps casting when raid damage hits you." },
                { "Call of Thunder",               1, 1, "WoW: Forever talent: +5% crit on Lightning Bolt and Chain." },
                -- level 31-40
                { "Lightning Overload",            3, 1, "Lightning spells can cast a free second copy." },
                { "Trial by Fire",                 1, 1, "Magma Totem lasts longer and Fire Nova hits harder - for packs." },
                { "Elemental Fury",                5, 1, "Much bigger critical hits with your spells." },
                { "Lightning Mastery",             1, 1, "Capstone: faster Lightning Bolt and no Chain Lightning cooldown." },
                -- level 41-50
                { "Tidal Focus",                   5, 3, "+5% chance to hit with spells - fewer missed bolts." },
                { "Thundering Strikes",            4, 2, "+4% spell crit - every crit is doubled by Elemental Fury." },
                { "Mindfulness",                   1, 3, "WoW: Forever talent: keep mana regen while casting." },
                -- level 51-60
                { "Mindfulness",                   2, 3, "Mindfulness to 3/3 - keep 50% of mana regen while casting." },
                { "Natural Grace",                 1, 3, "Opens Mana Tide Totem's row; 5% less spell threat." },
                { "Totemic Focus",                 5, 3, "Totems cost 25% less mana - more mana for Lightning Bolt." },
                { "Water Shield",                  1, 3, "WoW: Forever talent: a shield that gives you mana back." },
                { "Mana Tide Totem",               1, 3, "A totem that restores mana to your group." },
            },
            notes = {
                "WoW: Forever: Chain Lightning now has a 2.5 sec cast and costs much more mana - pick its casts.",
                "Plan Lightning Mastery for your main damage window.",
            },
            stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG SHAMAN_1
        },
        {
            key = "enhancement_dps_pve", name = "Enhancement damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's) · close to Wowhead (raid build, 19 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            -- kept (cross-check): Wowhead's raid build differs by 4 points: Ancestral Knowledge 3 + Improved Ghost Wolf 2
            -- (travel) where we take Ancestral Knowledge 5 (more Intellect = attack power and mana), and Reverberation 3 +
            -- Trial by Fire 2 where we take Convection 4 + Reverberation 1. Neither swap adds raid damage.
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
            stats = { "Hit", "Strength", "Critical Strike", "Intellect", "Agility", "Attack Power" },   -- from FLAG SHAMAN_2
        },
        {
            key = "restoration_heal_pve", name = "Restoration healing", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's) · Wowhead (Restorative Totems raid build, 24 Nov 2026) · checked against talentsforever.com pick rates · adjusted",
            -- adjusted (cross-check): Totemic Focus 5 + Guardian Totems 1 -> Thundering Strikes 5 + Healing Focus 3/3.
            -- Both Wowhead raid builds take Thundering Strikes 5 and skip Totemic Focus: heal crits refill mana
            -- through Water Shield and give the armor buff from Ancestral Healing. Talentsforever agrees
            -- (Thundering Strikes in 88% of Restoration builds, Totemic Focus in 37%). Same as Wowhead's
            -- Restorative Totems build, and talentsforever's most popular Restoration build (0/10/41).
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
                { "Healing Focus",                 3, 3, "70% chance to keep casting a heal when you are hit." },
                { "Restorative Totems",            5, 3, "Stronger Mana Spring and Healing Stream totems." },
                -- level 51-60
                { "Ancestral Knowledge",           5, 2, "+10% Intellect - a bigger mana bar." },
                { "Thundering Strikes",            5, 2, "+5% crit on heals - each crit refills mana through Water Shield." },
            },
            notes = {
                "WoW: Forever: Riptide only heals over time (no direct heal) and has a 12 sec cooldown.",
                "Include Water Shield in your mana plan; coordinate Mana Tide with other healers.",
            },
            optional = {
                { "Guardian Totems",               2, 2, "Stronger Stoneskin for the tank's group and a faster Grounding Totem, for 2% less heal crit.", instead = "Thundering Strikes" },
            },
            stats = { "Mana per 5", "Healing Power", "Intellect", "Haste", "Critical Strike", "Spirit" },   -- from FLAG SHAMAN_3
        },
        {
            key = "elemental_dps_pvp", name = "Elemental PvP", mode = "PvP",
            -- the guide gives only the finished 51-point build; the order here is ours
            source = "wowforever.gg · 3 Nov 2026 (Elemental guide, PvP level 60 sample build; point order ours) · close to Wowhead (Deep Elemental PvP, 16 Nov 2026) · checked against talentsforever.com pick rates · adjusted · simulated",
            -- adjusted: the guide's Earth's Grasp 2 and Improved Lightning Shield 3 (Enhancement
            -- row filler) go to Thundering Strikes 5/5, Ancestral Knowledge 5/5 and Anticipation 3/3
            points = {
                -- level 10-20
                { "Convection",                    5, 1, "Cheaper shocks and lightning spells - more casts per mana bar." },
                { "Concussion",                    5, 1, "Lightning Bolt, Chain Lightning and Earth Shock hit harder." },
                { "Elemental Alacrity",            1, 1, "Faster Lightning Bolt and Chain Lightning casts." },
                -- level 21-30
                { "Elemental Alacrity",            2, 1, "Elemental Alacrity to 3/3." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                { "Elemental Warding",             1, 1, "Less Fire, Frost and Nature damage taken - good against casters." },
                { "Earthbound",                    1, 1, "Earthbind Totem roots enemies around it for 5 sec when you drop it." },
                { "Eye of the Storm",              2, 1, "Much less pushback on Lightning Bolt when you are hit." },
                { "Elemental Warding",             2, 1, "Elemental Warding to 3/3." },
                { "Call of Thunder",               1, 1, "WoW: Forever talent: +5% crit on Lightning Bolt and Chain." },
                -- level 31-40
                { "Lightning Overload",            3, 1, "Lightning spells can cast a free second copy." },
                { "Elemental Reach",               1, 1, "Longer range on Lightning Bolt and Flame Shock - cast from safety." },
                { "Elemental Fury",                5, 1, "Much bigger critical hits with your spells." },
                { "Lightning Mastery",             1, 1, "Capstone: faster Lightning Bolt and no Chain Lightning cooldown - your burst." },
                -- level 41-50
                { "Elemental Reach",               1, 1, "Elemental Reach to 2/2." },
                { "Thundering Strikes",            5, 2, "+5% critical strike chance with spells." },
                { "Ancestral Knowledge",           4, 2, "More Intellect - a bigger mana bar for long fights." },
                -- level 51-60
                { "Ancestral Knowledge",           1, 2, "Ancestral Knowledge to 5/5." },
                { "Guardian Totems",               2, 2, "Stronger Stoneskin and a faster Grounding Totem to eat enemy spells." },
                -- adjusted (cross-check): Toughness 2 -> Shamanistic Focus 1 + Eye of the Storm 3/3 (Wowhead's Deep
                -- Elemental PvP build: shocks are your interrupt and kiting tools, 45% cheaper keeps them going)
                { "Shamanistic Focus",             1, 2, "WoW: Forever talent: Earth and Frost Shock cost 45% less - interrupt and slow more." },
                { "Anticipation",                  3, 2, "+6% dodge against melee." },
                { "Improved Ghost Wolf",           2, 2, "Instant Ghost Wolf - run away or catch up fast." },
                { "Eye of the Storm",              1, 1, "Eye of the Storm to 3/3 - 70% chance to ignore pushback." },
            },
            notes = {
                "Drop Grounding Totem before a big enemy cast; Earthbind roots melee chasing you.",
                "Save Lightning Mastery for when the target can't get away or interrupt you.",
            },
            stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG SHAMAN_1
        },
        {
            key = "enhancement_dps_pvp", name = "Enhancement PvP", mode = "PvP",
            -- the guide gives only the finished 51-point build; the order here is ours
            source = "wowforever.gg · 3 Nov 2026 (Enhancement guide, PvP level 60 sample build; point order ours) · checked against talentsforever.com pick rates · adjusted · simulated",
            -- adjusted: Elemental Weapons 3 -> Anticipation 3 (same row) and
            -- Earth's Grasp 2 -> Improved Stormstrike 2 (mana while casting, Stormstrike resets)
            points = {
                -- level 10-20
                { "Thundering Strikes",            5, 2, "+5% critical strike chance with spells and attacks." },
                { "Mental Dexterity",              3, 2, "WoW: Forever talent: your Intellect also gives attack power." },
                { "Ancestral Knowledge",           2, 2, "More Intellect - more mana and attack power with Dexterity." },
                { "Anticipation",                  1, 2, "+2% dodge against melee." },
                -- level 21-30
                { "Anticipation",                  2, 2, "Anticipation to 3/3 - +6% dodge." },
                { "Shamanistic Focus",             1, 2, "WoW: Forever talent: shocks and Lightning Shield cost much less." },
                { "Ancestral Knowledge",           1, 2, "Ancestral Knowledge to 3/5." },
                { "Flurry",                        5, 2, "After a melee crit, your next 3 swings are 30% faster." },
                { "Stormstrike",                   1, 2, "Instant strike that makes your next shock or bolt hit harder." },
                -- level 31-40
                { "Improved Ghost Wolf",           2, 2, "Instant Ghost Wolf - chase or escape fast." },
                { "Mental Quickness",              2, 2, "WoW: Forever talent: Intellect raises your spell damage and heals." },
                { "Maelstrom Weapon",              5, 2, "WoW: Forever talent: melee hits make Lightning Bolt fast and cheap." },
                { "Spirit Weapons",                1, 2, "Parry some melee attacks." },
                -- level 41-50
                { "Rage of the Farseer",           1, 2, "WoW: Forever capstone: 30% faster attacks for 25 sec." },
                { "Improved Stormstrike",          2, 2, "WoW: Forever talent: Stormstrike gives mana regen while casting and can reset." },
                { "Concussion",                    5, 1, "Earth Shock and Lightning Bolt hit harder." },
                { "Reverberation",                 2, 1, "Shorter cooldown on your shocks." },
                -- level 51-60
                { "Reverberation",                 3, 1, "Reverberation to 5/5 - shocks every 5 sec." },
                { "Elemental Focus",               1, 1, "Spells can make your next damage spell free." },
                { "Elemental Warding",             3, 1, "Less Fire, Frost and Nature damage taken - good against casters." },
                { "Call of Flame",                 1, 1, "Stronger Flame Shock; it lasts longer." },
                { "Earthbound",                    1, 1, "Earthbind Totem roots enemies around it for 5 sec when you drop it." },
                { "Eye of the Storm",              1, 1, "Less pushback on Lightning Bolt when you are hit." },
            },
            notes = {
                "Use 5 Maelstrom stacks for an instant Lightning Bolt to finish a target, or an instant heal to save yourself.",
                "Earth Shock interrupts casters and Frost Shock slows runners - keep one ready.",
            },
            stats = { "Hit", "Strength", "Critical Strike", "Intellect", "Agility", "Attack Power" },   -- from FLAG SHAMAN_2
        },
        {
            key = "restoration_heal_pvp", name = "Restoration PvP", mode = "PvP",
            -- the guide gives only the finished 51-point build; the order here is ours
            source = "wowforever.gg · 3 Nov 2026 (Restoration guide, PvP level 60 sample build; point order ours) · close to Wowhead (Deep Restoration PvP, 24 Nov 2026) · checked against talentsforever.com pick rates · adjusted · simulated",
            -- adjusted: Improved Lightning Shield 3 (you wear Water Shield, not Lightning Shield)
            -- and Earth's Grasp 2 go to Thundering Strikes 5/5 (+5% crit on heals)
            points = {
                -- level 10-20
                { "Improved Healing Wave",         5, 3, "Faster Healing Wave casts." },
                { "Mindfulness",                   3, 3, "WoW: Forever talent: keep 50% of mana regen while casting." },
                { "Tidal Focus",                   2, 3, "Cheaper heals and fewer missed spells." },
                { "Water Shield",                  1, 3, "WoW: Forever talent: a shield that gives you mana back when hit." },
                -- level 21-30
                { "Healing Focus",                 3, 3, "70% chance to keep casting a heal when you are hit." },
                { "Tidal Focus",                   1, 3, "Tidal Focus to 3/5." },
                { "Mana Tide Totem",               1, 3, "A totem that restores mana to your group." },
                { "Tidal Mastery",                 2, 3, "More critical heals." },
                { "Tidal Focus",                   2, 3, "Tidal Focus to 5/5." },
                { "Healing Way",                   1, 3, "Healing Wave heals more." },
                -- level 31-40
                { "Healing Way",                   2, 3, "Healing Way to 3/3 - Healing Wave heals 25% more." },
                { "Nature's Swiftness",            1, 3, "Cooldown: your next Nature spell is instant - a rescue heal." },
                -- adjusted (cross-check): Totemic Focus 1 + Improved Reincarnation 1 + Toughness 2 -> Tidal Mastery
                -- 5/5 + Shamanistic Focus 1 (Wowhead's Deep Restoration PvP build: Shamanistic Focus "mandatory" for
                -- cheap Earth Shock interrupts and Purge, and heal crits refill mana through Water Shield)
                { "Tidal Mastery",                 1, 3, "More critical heals." },
                { "Purification",                  5, 3, "All your heals are 10% stronger." },
                { "Riptide",                       1, 3, "WoW: Forever capstone: an instant heal over time that boosts Chain Heal." },
                -- level 41-50
                { "Tidal Mastery",                 2, 3, "Tidal Mastery to 5/5 - crit heals give mana back through Water Shield." },
                { "Ancestral Knowledge",           5, 2, "+10% Intellect - a bigger mana bar." },
                { "Thundering Strikes",            3, 2, "More critical heals." },
                -- level 51-60
                { "Thundering Strikes",            2, 2, "Thundering Strikes to 5/5 - +5% crit on heals." },
                { "Guardian Totems",               2, 2, "Stronger Stoneskin and a faster Grounding Totem to eat enemy spells." },
                { "Shamanistic Focus",             1, 2, "WoW: Forever talent: Earth Shock costs 45% less - interrupt and Purge often." },
                { "Anticipation",                  3, 2, "+6% dodge against melee." },
                { "Improved Ghost Wolf",           2, 2, "Instant Ghost Wolf - run to your team or out of line of sight." },
            },
            notes = {
                "WoW: Forever: Riptide only heals over time - put it on the target before the burst lands.",
                "Grounding Totem and Tremor Totem stop enemy control - drop them before you need them.",
            },
            stats = { "Mana per 5", "Healing Power", "Intellect", "Haste", "Critical Strike", "Spirit" },   -- from FLAG SHAMAN_3
        },
}
