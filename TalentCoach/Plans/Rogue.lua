-- =====================================================================
--  Talent Coach - Plans/Rogue.lua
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
            -- exact level-by-level order from the site's leveling guide (data-curated-order)
            source = "wowforever.gg · 3 Nov 2026 (leveling guide, exact per-level order; talent data 26 Nov 2026) · adjusted",
            points = {
                -- level 10-20
                { "Efficient Strikes",             2, 2, "Cheaper Sinister Strike - more attacks per fight." },
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Deflection",                    3, 2, "+6% parry - you take less melee damage. Needed for Riposte." },
                { "Precision",                     3, 2, "+3% chance to hit - fewer wasted attacks." },
                -- level 21-30
                { "Riposte",                       1, 2, "After a parry, a strong strike that also disarms the enemy." },
                { "Endurance",                     2, 2, "Sprint and Evasion come back much faster - safer questing." },
                { "Improved Sprint",               1, 2, "Sprint also breaks slows and roots - a reliable escape." },
                { "Weapon Expertise",              2, 2, "Fewer attacks dodged or parried by the enemy." },
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
                { "Dual Wield Specialization",     1, 2, "Your off-hand weapon deals 50% more damage." },
                -- level 31-40
                { "Dual Wield Specialization",     1, 2, "Dual Wield Specialization to 2/2." },
                { "Blade Flurry",                  1, 2, "Faster attacks that also hit a second nearby enemy." },
                { "Hack and Slash",                4, 2, "WoW: Forever talent: bonus that depends on your weapon type." },
                { "Flash of Steel",                3, 2, "WoW: Forever talent: Shank gives more Energy, shorter cooldown." },
                { "Adrenaline Rush",               1, 2, "Capstone: doubles Energy regeneration for 15 sec." },
                -- level 41-50
                -- adjusted: the guide took Improved Gouge 3 and Improved Expose Armor 2
                -- (Expose Armor is a group/raid debuff, Gouge rarely used solo); those 5
                -- points go to Malice 5/5, Improved Slice and Dice 3/3 and Lethality 2/2.
                { "Remorseless Attacks",           2, 1, "After a kill, your next strike is much more likely to crit." },
                { "Malice",                        5, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                -- level 51-60
                { "Improved Slice and Dice",       3, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Lethality",                     2, 1, "Bigger critical hits from Sinister Strike." },
                { "Vile Poisons",                  5, 1, "Poisons hit much harder and are hard to dispel." },
            },
            notes = {
                "WoW: Forever: Shank (level 24) builds Energy; Flash of Steel makes it better - use it on cooldown.",
                "Hack and Slash changes with your weapon: swords/axes get extra attacks, daggers/fists more crits.",
                "Weapons matter most: keep main-hand and off-hand up to date and pick poisons for the enemy.",
            },
            optional = {
                { "Improved Gouge",                2, 1, "Longer Gouge - time to bandage or escape when a pull goes wrong.", instead = "Lethality" },
            },
            stats = {
                "Agility",
                "Hit",
                "Critical Strike",
                "Attack Power",
                "Stamina",
            },
        },
        {
            key = "combat_dps_pve", name = "Combat damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Efficient Strikes",             2, 2, "Cheaper Sinister Strike - more attacks per fight." },
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Deflection",                    3, 2, "Row filler: +6% parry - less damage if the boss turns on you." },
                { "Precision",                     3, 2, "+3% chance to hit - fewer wasted attacks." },
                -- level 21-30
                { "Endurance",                     2, 2, "Row filler: Sprint and Evasion come back much faster." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                { "Weapon Expertise",              2, 2, "Fewer attacks dodged or parried by the enemy." },
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
                { "Dual Wield Specialization",     1, 2, "Your off-hand weapon deals 50% more damage." },
                -- level 31-40
                { "Dual Wield Specialization",     1, 2, "Dual Wield Specialization to 2/2." },
                { "Blade Flurry",                  1, 2, "Faster attacks that also hit a second nearby enemy." },
                { "Hack and Slash",                3, 2, "WoW: Forever talent: bonus that depends on your weapon type." },
                { "Flash of Steel",                3, 2, "WoW: Forever talent: Shank gives more Energy, shorter cooldown." },
                { "Flawless Execution",            1, 2, "Eviscerate costs 15 less Energy." },
                { "Adrenaline Rush",               1, 2, "Capstone: doubles Energy regeneration for 15 sec." },
                -- level 41-50
                { "Malice",                        5, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Improved Slice and Dice",       2, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                -- level 51-60
                { "Improved Slice and Dice",       1, 1, "Improved Slice and Dice to 3/3." },
                { "Vigor",                         2, 1, "+10 maximum Energy - more attacks before you run dry." },
                { "Lethality",                     2, 1, "Bigger critical hits from Sinister Strike, Backstab and Mutilate." },
                { "Vile Poisons",                  5, 1, "Poisons hit much harder and are hard to dispel." },
            },
            notes = {
                "Since the 20 Nov hotfix Blade Flurry also copies Shank's damage to a second target.",
                "Don't waste Adrenaline Rush during forced downtime - save it for time on the boss.",
            },
            stats = {
                "Hit",
                "Agility",
                "Critical Strike",
                "Attack Power",
                "Weapon Skill",
            },
        },
        {
            key = "assassination_dps_pve", name = "Assassination damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Malice",                        5, 1, "More critical strikes with attacks and poisons." },
                { "Ruthlessness",                  3, 1, "Finishers can give you a free combo point for the next one." },
                { "Improved Slice and Dice",       2, 1, "Slice and Dice lasts much longer - less time refreshing it." },
                { "Lethality",                     1, 1, "Bigger critical hits from Sinister Strike, Backstab and Mutilate." },
                -- level 21-30
                { "Lethality",                     1, 1, "Lethality to 2/2." },
                { "Vigor",                         2, 1, "+10 maximum Energy - more attacks before you run dry." },
                { "Blood Splatter",                1, 1, "WoW: Forever talent: longer Rupture and Garrote bleeds." },
                { "Cold Blood",                    1, 1, "Cooldown: your next big attack is a guaranteed critical hit." },
                { "Vile Poisons",                  5, 1, "Poisons hit much harder and are hard to dispel." },
                -- level 31-40
                { "Relentless Strikes",            5, 1, "Finishers often refund Energy - keeps the attacks coming." },
                { "Seal Fate",                     3, 1, "Critical hits add an extra combo point - faster finishers." },
                { "Venom",                         1, 1, "Shank boosts your poison damage and poison procs for 6 sec." },
                { "Mutilate",                      1, 1, "Capstone: hits with both daggers for 2 combo points." },
                -- level 41-50
                { "Coup de Grace",                 3, 2, "Eviscerate (and Death Mark) deals 20% more damage." },
                { "Efficient Strikes",             2, 2, "Row filler: cheaper Sinister Strike when you lack daggers." },
                { "Puncturing Wounds",             3, 2, "Backstab crits much more often and can add extra combo points." },
                { "Precision",                     2, 2, "+3% chance to hit - fewer wasted attacks." },
                -- level 51-60
                { "Endurance",                     2, 2, "Row filler: Sprint and Evasion come back much faster." },
                { "Precision",                     1, 2, "Precision to 3/3." },
                { "Composure",                     2, 2, "WoW: Forever talent: Poised makes your next attack even cheaper." },
                { "Weapon Expertise",              2, 2, "Fewer attacks dodged or parried by the enemy." },
                { "Aggression",                    3, 2, "Sinister Strike and Eviscerate deal 15% more damage." },
            },
            notes = {
                "WoW: Forever: Venom is passive - Shank boosts your poisons for 6 sec, so keep Shank rolling.",
                "Needs daggers for Mutilate; check poisons before every pull.",
            },
            stats = {
                "Hit",
                "Agility",
                "Critical Strike",
                "Attack Power",
                "Stamina",
            },
        },
        {
            key = "subtlety_dps_pvp", name = "Subtlety PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 PvP build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Opportunity",                   2, 3, "Backstab, Ambush and Garrote deal 20% more damage." },
                { "Master of Deception",           3, 3, "Harder to spot while in Stealth." },
                { "Camouflage",                    3, 3, "Faster while stealthed and Stealth comes back sooner." },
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
            stats = {
                "Stamina",
                "Agility",
                "Hit",
                "Critical Strike",
                "Attack Power",
            },
        },
}
