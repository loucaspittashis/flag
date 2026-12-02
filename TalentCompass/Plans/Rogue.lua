-- =====================================================================
--  Talent Compass - Plans/Rogue.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Assassination/Combat/Subtlety), why }
--  Talent names and trees from wowforever.gg's talent data (26 Nov 2026,
--  after the 2 Nov 2026 tree changes). The game's real tree always wins.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.ROGUE = {
        {
            key = "combat_leveling_pve", name = "Combat leveling", mode = "PvE",
            -- order: Icy Veins' leveling build (Riposte at 20), Dual Wield Specialization moved up
            -- adjusted (cross-check): Wowhead's and Icy Veins' leveling builds (16/35/0) agree on the
            -- whole Combat part - Composure, Flawless Execution, Hack and Slash 5/5 and Flash of Steel
            -- 5/5 instead of Improved Sprint, Endurance 2/2 and Improved Poisons 5/5 (poison procs on
            -- short questing fights), and Cold Blood instead of the 20th Assassination point; sim 36.0 -> 39.9.
            -- Ruthlessness 3/3 as Icy Veins (Wowhead: Ruthlessness 1 + Vigor 2, sim 38.6)
            source = "Wowhead (18 Nov 2026) · Icy Veins (30 Nov 2026) leveling builds (Combat part exact) · talentsforever.com leveling order · simulated",
            points = {
                -- level 10-20
                { "Efficient Strikes",             2, 2, "Cheaper Sinister Strike - more attacks per fight." },
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Precision",                     2, 2, "+2% chance to hit - fewer wasted attacks." },
                { "Deflection",                    3, 2, "+6% parry - you take less melee damage. Needed for Riposte." },
                { "Riposte",                       1, 2, "After a parry, a strong strike that also disarms the enemy." },
                -- level 21-30
                { "Precision",                     1, 2, "Precision to 3/3." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                { "Endurance",                     1, 2, "Sprint and Evasion come back sooner - safer questing." },
                { "Flawless Execution",            1, 2, "Eviscerate costs 15 less Energy." },
                { "Weapon Expertise",              2, 2, "Fewer attacks dodged or parried by the enemy." },
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
                -- level 31-40
                { "Dual Wield Specialization",     2, 2, "Your off-hand weapon deals 50% more damage." },
                { "Blade Flurry",                  1, 2, "Faster attacks that also hit a second nearby enemy." },
                { "Hack and Slash",                5, 2, "WoW: Forever talent: bonus that depends on your weapon type." },
                { "Flash of Steel",                2, 2, "WoW: Forever talent: Shank gives more Energy, shorter cooldown." },
                -- level 41-50
                { "Flash of Steel",                3, 2, "Flash of Steel to 5/5." },
                { "Adrenaline Rush",               1, 2, "Capstone: doubles Energy regeneration for 15 sec." },
                { "Remorseless Attacks",           2, 1, "After a kill, your next strike is much more likely to crit." },
                { "Malice",                        4, 1, "More critical strikes with attacks and poisons." },
                -- level 51-60
                { "Malice",                        1, 1, "Malice to 5/5." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Improved Slice and Dice",       3, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Lethality",                     2, 1, "Bigger critical hits from Sinister Strike." },
                { "Cold Blood",                    1, 1, "Cooldown: your next Sinister Strike or Eviscerate surely crits." },
            },
            notes = {
                "WoW: Forever: Shank (level 24) builds Energy; Flash of Steel makes it better - use it on cooldown.",
                "Hack and Slash changes with your weapon: swords/axes get extra attacks, daggers/fists more crits.",
                "Riposte is off the global cooldown and cheap - press it after every parry.",
                "Weapons matter most: keep main-hand and off-hand up to date and pick poisons for the enemy.",
            },
            optional = {
                { "Improved Gouge",                2, 1, "Longer Gouge - time to bandage or escape when a pull goes wrong.", instead = "Lethality" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Strength", "Attack Power" },   -- from FLAG ROGUE_2
        },
        {
            key = "combat_dps_pve", name = "Combat damage", mode = "PvE",
            -- the guides give only the finished 51-point build; the order here is ours, row by row
            -- adjusted (cross-check): Wowhead's "Combat Sinister Strike" build (16/35/0; Icy Veins'
            -- Sinister Strike build differs by 4 points) takes Hack and Slash 5/5, Flash of Steel 5/5
            -- and Cold Blood where wowforever.gg had Improved Poisons 5/5 and Deflection 3/3 - Shank
            -- Energy and the weapon bonus are worth more than poison procs: sim 54.0 -> 57.5
            source = "Wowhead (24 Nov 2026, Sinister Strike build) · close to Icy Veins (30 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Efficient Strikes",             2, 2, "Cheaper Sinister Strike - more attacks per fight." },
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Precision",                     3, 2, "+3% chance to hit - fewer wasted attacks." },
                { "Improved Sprint",               2, 2, "Row filler: Sprint also breaks slows and roots." },
                { "Deflection",                    1, 2, "Row filler: +2% parry - the 15th point for row 4." },
                -- level 21-30
                { "Endurance",                     2, 2, "Row filler: Sprint and Evasion come back much faster." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                { "Weapon Expertise",              2, 2, "Fewer attacks dodged or parried by the enemy." },
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
                { "Flawless Execution",            1, 2, "Eviscerate costs 15 less Energy." },
                -- level 31-40
                { "Dual Wield Specialization",     2, 2, "Your off-hand weapon deals 50% more damage." },
                { "Blade Flurry",                  1, 2, "Faster attacks that also hit a second nearby enemy." },
                { "Hack and Slash",                5, 2, "WoW: Forever talent: bonus that depends on your weapon type." },
                { "Flash of Steel",                2, 2, "WoW: Forever talent: Shank gives more Energy, shorter cooldown." },
                -- level 41-50
                { "Flash of Steel",                3, 2, "Flash of Steel to 5/5." },
                { "Adrenaline Rush",               1, 2, "Capstone: doubles Energy regeneration for 15 sec." },
                { "Malice",                        5, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  1, 1, "Finishers can give you a free combo point for the next one." },
                -- level 51-60
                { "Ruthlessness",                  2, 1, "Ruthlessness to 3/3." },
                { "Improved Slice and Dice",       3, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Vigor",                         2, 1, "+10 maximum Energy - more attacks before you run dry." },
                { "Lethality",                     2, 1, "Bigger critical hits from Sinister Strike." },
                { "Cold Blood",                    1, 1, "Cooldown: your next Sinister Strike or Eviscerate surely crits." },
            },
            notes = {
                "Since the 20 Nov hotfix Blade Flurry also copies Shank's damage to a second target.",
                "Don't waste Adrenaline Rush during forced downtime - save it for time on the boss.",
                "Built for a slow main-hand and Sinister Strike; Wowhead also lists a dagger Backstab variant.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Strength", "Attack Power" },   -- from FLAG ROGUE_2
        },
        {
            key = "assassination_dps_pve", name = "Assassination damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            -- kept (cross-check): Wowhead's build (31/19/1, 24 Nov) shares 43 of 51 points; it takes Vile
            -- Poisons 3, Aggression 3, Flawless Execution and Improved Slice and Dice 3/3 where this has
            -- Improved Poisons 5/5, Weapon Expertise 2, Opportunity 3 and Vigor 2/2 - sim 59.0 vs 59.9, too
            -- close to call, so the reviewed build stays. Icy Veins (33/18/0, 4 Nov) sims lower (56.7)
            source = "wowforever.gg · 3 Nov 2026 (Raids build; point order ours) · checked against Wowhead (24 Nov 2026), Icy Veins (4 Nov 2026) and talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Malice",                       5, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Improved Slice and Dice",       2, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Lethality",                     1, 1, "Bigger critical hits from Sinister Strike, Backstab and Mutilate." },
                -- level 21-30
                { "Lethality",                     1, 1, "Lethality to 2/2." },
                { "Vigor",                         2, 1, "+10 maximum Energy - more attacks before you run dry." },
                { "Blood Splatter",                1, 1, "WoW: Forever talent: longer Rupture and Garrote bleeds." },
                { "Cold Blood",                    1, 1, "Cooldown: your next big attack is a guaranteed critical hit." },
                { "Improved Poisons",                  5, 1, "Poisons proc much more often - more poison damage." },
                -- level 31-40
                { "Relentless Strikes",            5, 1, "Finishers often refund Energy - keeps the attacks coming." },
                { "Seal Fate",                     3, 1, "Critical hits add an extra combo point - faster finishers." },
                { "Venom",                         1, 1, "Shank boosts your poison damage and poison procs for 6 sec." },
                { "Mutilate",                      1, 1, "Capstone: hits with both daggers for 2 combo points." },
                -- level 41-50
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                -- kept: Efficient Strikes is a row-1 filler for the Combat rows (Mutilate never uses it);
                -- Lightning Reflexes or Deflection would only add dodge/parry a raid rogue doesn't need
                { "Efficient Strikes",             2, 2, "Row filler: cheaper Sinister Strike when you lack daggers." },
                { "Puncturing Wounds",             3, 2, "Backstab crits much more often and can add extra combo points." },
                { "Precision",                     2, 2, "+3% chance to hit - fewer wasted attacks." },
                -- level 51-60
                { "Endurance",                     2, 2, "Row filler: Sprint and Evasion come back much faster." },
                { "Precision",                     1, 2, "Precision to 3/3." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                -- kept: the sim gives Weapon Expertise only 0.8% per rank and calls Opportunity +1.0 better;
                -- from behind a boss 2% fewer dodges is ~2% more of every swing, Mutilate and poison proc -
                -- about what Opportunity 5/5 adds to Mutilate alone - so the guide's pick stays
                { "Weapon Expertise",              2, 2, "2% fewer dodged attacks - every swing, Mutilate and poison proc lands more." },
                { "Opportunity",                    3, 3, "WoW: Forever: stronger Mutilate and Backstab." },
            },
            notes = {
                "WoW: Forever: Venom is passive - Shank boosts your poisons for 6 sec, so keep Shank rolling.",
                "Needs daggers for Mutilate; check poisons before every pull.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Attack Power", "Strength" },   -- from FLAG ROGUE_1
        },
        {
            key = "subtlety_dps_pvp", name = "Subtlety PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            -- kept (cross-check): Wowhead's one Rogue PvP build (16/14/21, Cold Blood + Preparation, no
            -- capstone) sims 22.0 vs 29.7 here; talentsforever.com's PvP-tagged builds are mostly deep
            -- Subtlety with Improved Gouge, Malice, Vigor, Lethality and Cold Blood, like this one
            source = "wowforever.gg · 3 Nov 2026 (PvP build; point order ours) · checked against Wowhead (24 Nov 2026) and talentsforever.com PvP builds · simulated",
            points = {
                -- level 10-20
                { "Opportunity",                   2, 3, "Backstab, Ambush and Garrote deal 20% more damage." },
                { "Master of Deception",           3, 3, "Harder to spot while in Stealth." },
                { "Improved Ambush",                    3, 3, "Ambush crits far more often - a deadly opener." },
                { "Dirty Tricks",                  1, 3, "WoW: Forever talent: Sap and Blind cost half the Energy." },
                { "Dirty Deeds",                   1, 3, "Cheaper Cheap Shot and Garrote; Garrote works from the front." },
                { "Initiative",                    1, 3, "Ambush, Garrote and Cheap Shot give an extra combo point." },
                -- level 21-30
                { "Initiative",                    2, 3, "Initiative to 3/3." },
                { "Serrated Blades",               2, 3, "Ignore some armor and Rupture hits much harder." },
                { "Ghostly Strike",                1, 3, "Builds a combo point and boosts your dodge for 7 sec." },
                { "Serrated Blades",               1, 3, "Serrated Blades to 3/3." },
                { "Premeditation",                 1, 3, "2 free combo points before you open - a stronger first finisher." },
                { "Dirty Deeds",                   1, 3, "Dirty Deeds to 2/2." },
                { "Elusiveness",                   1, 3, "Vanish and Blind come back 90 sec sooner." },
                { "Hemorrhage",                    1, 3, "Instant attack that builds a combo point and boosts your bleeds." },
                -- level 31-40
                { "Preparation",                   1, 3, "Resets your other rogue cooldowns - a second Vanish or Sprint." },
                { "Elusiveness",                   1, 3, "Elusiveness to 2/2." },
                { "Heightened Senses",             2, 3, "See stealthed enemies better and get hit less by spells." },
                { "Boot Knife",                    5, 3, "WoW: Forever talent: Shank adds 2 combo points." },
                { "Death Mark",                    1, 3, "WoW: Forever capstone: stores your damage and releases it later." },
                -- level 41-50
                { "Improved Gouge",                3, 1, "Longer Gouge - more time to bandage, reposition or escape." },
                { "Malice",                        2, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Malice",                        2, 1, "Malice to 4/5." },
                -- level 51-60
                { "Malice",                        1, 1, "Malice to 5/5." },
                { "Vigor",                         2, 1, "+10 maximum Energy - more attacks before you run dry." },
                { "Lethality",                     2, 1, "Bigger critical hits from Sinister Strike, Backstab and Mutilate." },
                { "Vile Poisons",                  4, 1, "Poisons hit much harder and are hard to dispel." },
                { "Cold Blood",                    1, 1, "Cooldown: your next big attack is a guaranteed critical hit." },
            },
            notes = {
                "WoW: Forever capstone Death Mark stores your damage for 6 sec; Garrote and Rupture count double.",
                "Preparation only resets rogue cooldowns - plan your second Vanish around it.",
                "Bleeds break Blind and Gouge - don't Rupture a target you want to keep controlled.",
            },
            optional = {
                { "Opportunity",                   3, 3, "More Backstab and Ambush damage if you rarely need stealth depth.", instead = "Master of Deception" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Strength", "Attack Power" },   -- from FLAG ROGUE_3
        },
        {
            key = "subtlety_dps_pve", name = "Subtlety damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours
            -- adjusted: the site's Raids build (20/0/31) spends 9 points on Stealth/Sap talents
            -- (Master of Deception, Camouflage, Dirty Tricks, Vile Poisons 4); here the Subtlety
            -- core stays and the rest goes to Opportunity 5, Improved Ambush and 8 Combat points
            -- (Coup de Grace, Efficient Strikes for cheaper Hemorrhage, Precision): sim 43.4 -> 53.5
            -- kept (cross-check): Wowhead's Deep Sub build (24 Nov) and talentsforever.com's #2 Rogue build
            -- (12/8/31) are this build with Camouflage 3/3 instead of Camouflage 1 + Heightened Senses 2;
            -- Camouflage does nothing on a boss, Heightened Senses cuts spell hits taken - same sim (52.0)
            source = "wowforever.gg · 13 Nov 2026 (Raids build) · adjusted · close to Wowhead (24 Nov 2026, Deep Sub) · checked against Icy Veins (4 Nov 2026) and talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Opportunity",                   5, 3, "Backstab, Ambush and Garrote deal 20% more damage." },
                { "Dirty Deeds",                   2, 3, "Cheaper Garrote, and Garrote works from the front." },
                { "Improved Ambush",               3, 3, "Ambush crits far more often - a strong opener." },
                { "Initiative",                    1, 3, "Ambush and Garrote give an extra combo point." },
                -- level 21-30
                { "Initiative",                    2, 3, "Initiative to 3/3." },
                { "Serrated Blades",               3, 3, "Ignore some armor and Rupture hits much harder." },
                { "Premeditation",                 1, 3, "2 free combo points before you open." },
                { "Ghostly Strike",                1, 3, "Builds a combo point and lets you Ambush out of Stealth." },
                { "Elusiveness",                   2, 3, "Row filler: Vanish comes back much sooner - an extra Ambush." },
                { "Hemorrhage",                    1, 3, "Your main attack: builds a combo point and boosts your bleeds." },
                -- level 31-40
                { "Preparation",                   1, 3, "Resets your rogue cooldowns; needed for Death Mark." },
                { "Heightened Senses",             2, 3, "Row filler: get hit less by spells and ranged attacks." },
                -- kept: Camouflage is the 25th Subtlety point that unlocks Boot Knife (row 6); every other
                -- row 1-5 talent is full or does nothing on a boss (Setup needs you to dodge, Master of
                -- Deception and Dirty Tricks are Stealth/Sap tools)
                { "Camouflage",                    1, 3, "Row filler for Boot Knife; shorter Stealth cooldown for the next opener." },
                { "Boot Knife",                    5, 3, "WoW: Forever talent: Shank adds 2 combo points." },
                { "Death Mark",                    1, 3, "WoW: Forever capstone: stores your damage and releases it later." },
                -- level 41-50
                { "Coup de Grace",                 3, 2, "Eviscerate and Death Mark deal 20% more damage." },
                { "Efficient Strikes",             2, 2, "Hemorrhage costs 5 less Energy - more attacks per fight." },
                { "Precision",                     3, 2, "+3% chance to hit - fewer wasted attacks." },
                { "Malice",                        2, 1, "More critical strikes with attacks and poisons." },
                -- level 51-60
                { "Malice",                        3, 1, "Malice to 5/5." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Improved Slice and Dice",       3, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Blood Splatter",                1, 1, "WoW: Forever talent: longer Rupture and Garrote bleeds." },
            },
            notes = {
                "WoW: Forever capstone Death Mark stores your damage for 6 sec; Garrote and Rupture count double.",
                "Keep Rupture up and Hemorrhage on the target - it boosts your bleeds.",
                "Shank with Boot Knife gives 2 combo points - use it on cooldown.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Strength", "Attack Power" },   -- from FLAG ROGUE_3
        },
        {
            key = "combat_dps_pvp", name = "Combat PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours
            -- adjusted: the site's build (0/31/20) takes Quick Getaway 2 without Dirty Tricks,
            -- which the game's tree requires, and skips Aggression. Here: Aggression 3,
            -- Flash of Steel 5 and Improved Ambush instead of Lightning Reflexes, Hack and Slash,
            -- Camouflage and Quick Getaway: sim 31.4 (site build made legal) -> 36.0
            -- kept (cross-check): Wowhead has no Combat PvP build, only one Rogue PvP build for every
            -- spec (16/14/21, no capstone), which sims 21.0 vs 34.8 for this one
            source = "wowforever.gg · 13 Nov 2026 (PvP build) · adjusted · checked against Wowhead (24 Nov 2026) and talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Efficient Strikes",             2, 2, "Cheaper Sinister Strike - more attacks per fight." },
                { "Precision",                     3, 2, "+3% chance to hit - fewer wasted attacks." },
                { "Deflection",                    3, 2, "+6% parry - less melee damage taken. Needed for Riposte." },
                -- level 21-30
                { "Improved Sprint",               2, 2, "Sprint also breaks slows and roots - a reliable escape." },
                { "Endurance",                     2, 2, "Sprint and Evasion come back much faster." },
                { "Riposte",                       1, 2, "After a parry, a strong strike that disarms the enemy for 6 sec." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                { "Improved Kick",                 2, 2, "Kick also silences for 2 sec - stops the next cast too." },
                { "Flawless Execution",            1, 2, "Eviscerate costs 15 less Energy." },
                -- level 31-40
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
                { "Blade Flurry",                  1, 2, "Faster attacks that also hit a second nearby enemy." },
                { "Dual Wield Specialization",     2, 2, "Your off-hand weapon deals 50% more damage." },
                { "Flash of Steel",                4, 2, "WoW: Forever talent: Shank gives more Energy, shorter cooldown." },
                -- level 41-50
                { "Flash of Steel",                1, 2, "Flash of Steel to 5/5." },
                { "Adrenaline Rush",               1, 2, "Capstone: doubles Energy regeneration for 15 sec." },
                { "Master of Deception",           3, 3, "Harder to spot while in Stealth - you pick the fight." },
                { "Opportunity",                   2, 3, "Ambush and Garrote deal more damage." },
                { "Dirty Deeds",                   2, 3, "Cheaper Cheap Shot and Garrote; Garrote works from the front." },
                { "Improved Ambush",               1, 3, "Ambush crits more often - a stronger opener." },
                -- level 51-60
                { "Improved Ambush",               2, 3, "Improved Ambush to 3/3." },
                { "Initiative",                    3, 3, "Ambush, Garrote and Cheap Shot give an extra combo point." },
                { "Premeditation",                 1, 3, "2 free combo points before you open - a faster Kidney Shot." },
                { "Serrated Blades",               1, 3, "Ignore some of the target's armor." },
                { "Elusiveness",                   2, 3, "Vanish and Blind come back 90 sec sooner." },
                { "Ghostly Strike",                1, 3, "Builds a combo point and boosts your dodge for 7 sec." },
            },
            notes = {
                "Open with Premeditation + Cheap Shot, then Kidney Shot; Riposte disarms melee after a parry.",
                "Improved Kick's silence stops healers casting the next spell as well.",
                "Bleeds break Blind and Gouge - don't Rupture a target you want to keep controlled.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Strength", "Attack Power" },   -- from FLAG ROGUE_2
        },
        {
            key = "assassination_dps_pvp", name = "Assassination PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours
            -- adjusted: the site's Subtlety part takes Quick Getaway 2 without Dirty Tricks, which
            -- the game's tree requires; Opportunity 5 (stronger Mutilate) and Improved Ambush
            -- replace Camouflage, Quick Getaway and 1 Master of Deception: sim 32.8 -> 35.0
            -- kept (cross-check): Wowhead's Mutilate PvP (31/8/12, 24 Nov) skips Relentless Strikes for
            -- Improved Kidney Shot and Improved Poisons, and spends 8 Combat points (Efficient Strikes does
            -- nothing for Mutilate) and Camouflage 3 instead of Initiative/Improved Ambush: sim 32.1 vs 35.0
            source = "wowforever.gg · 13 Nov 2026 (PvP build) · adjusted · checked against Wowhead (24 Nov 2026) and talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Malice",                        5, 1, "More critical strikes with attacks and poisons." },
                { "Improved Gouge",                2, 1, "Longer Gouge - more time to bandage, reposition or open again." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Lethality",                     1, 1, "Bigger critical hits from Mutilate and Backstab." },
                -- level 21-30
                { "Lethality",                     1, 1, "Lethality to 2/2." },
                { "Vigor",                         2, 1, "+10 maximum Energy - a bigger opener burst." },
                { "Blood Splatter",                1, 1, "WoW: Forever talent: longer Rupture and Garrote bleeds." },
                { "Vile Poisons",                  5, 1, "Poisons hit much harder and are hard to dispel." },
                { "Cold Blood",                    1, 1, "Cooldown: your next big attack is a guaranteed critical hit." },
                -- level 31-40
                { "Relentless Strikes",            5, 1, "Finishers often refund Energy - keeps the pressure on." },
                { "Venom",                         1, 1, "Shank boosts your poison damage and poison procs for 6 sec." },
                { "Seal Fate",                     3, 1, "Critical hits add an extra combo point - faster finishers." },
                { "Mutilate",                      1, 1, "Capstone: hits with both daggers for 2 combo points." },
                -- level 41-50
                { "Opportunity",                   5, 3, "Mutilate, Ambush and Garrote deal 20% more damage." },
                -- kept: Master of Deception is PvP stealth control (you see them first and choose the opener);
                -- the sim's Efficient Strikes swap counted Eviscerate, but it only cheapens Sinister Strike
                -- and Hemorrhage, which this Mutilate build never presses (sim_data fixed)
                { "Master of Deception",           2, 3, "Harder to spot while in Stealth - you pick the fight." },
                { "Dirty Deeds",                   2, 3, "Cheaper Cheap Shot and Garrote; Garrote works from the front." },
                { "Improved Ambush",               1, 3, "Ambush crits more often - a stronger opener." },
                -- level 51-60
                { "Improved Ambush",               2, 3, "Improved Ambush to 3/3." },
                { "Initiative",                    3, 3, "Ambush, Garrote and Cheap Shot give an extra combo point." },
                { "Premeditation",                 1, 3, "2 free combo points before you open - a faster Kidney Shot." },
                { "Serrated Blades",               1, 3, "Ignore some of the target's armor." },
                { "Elusiveness",                   2, 3, "Vanish and Blind come back 90 sec sooner." },
                { "Ghostly Strike",                1, 3, "Builds a combo point and boosts your dodge for 7 sec." },
            },
            notes = {
                "Needs daggers for Mutilate; Cold Blood + Mutilate or Eviscerate is your burst.",
                "Vile Poisons makes your poisons hard to dispel - use Crippling Poison on the off-hand.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Attack Power", "Strength" },   -- from FLAG ROGUE_1
        },
}
