-- =====================================================================
--  Talent Compass - Plans/Hunter.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Beast Mastery/Marksmanship/Survival), why }
--  Optional per build: stats = { "Agility", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.HUNTER = {
        {
            key = "beastmastery_leveling_pve", name = "Beast Mastery leveling", mode = "PvE",
            -- wowforever.gg gives snapshots at 10/20/30/40/50/60 plus core-talent levels
            -- (Bestial Swiftness 27, Summon Hawk 28, Intimidation 34, Bestial Wrath 40);
            -- spread here one point per level in the page's order
            -- adjusted: Improved Aspect of the Monkey (melee dodge - you shoot in Hawk) and
            -- Improved Revive Pet -> Endurance Training 3 (pet tanks every mob); Pathfinding ->
            -- Spirit Bond (health regen for you and the pet - less downtime)
            source = "wowforever.gg · 26 Nov 2026 (Beast Mastery leveling 1-60, Forever talent tree) · adjusted · simulated",
            points = {
                -- level 10-20
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: Aspect of the Hawk can speed up your shots." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Endurance Training",      3, 1, "Tougher pet - it holds mobs off you longer." },
                { "Unleashed Fury",          1, 1, "+3% pet and hawk damage per point." },
                -- level 21-30
                { "Unleashed Fury",          4, 1, "Unleashed Fury to 5/5." },
                { "Bestial Swiftness",       1, 1, "Your pet runs faster; needed for Intimidation." },
                { "Summon Hawk",             1, 1, "WoW: Forever talent: call a hawk to dive and attack." },
                { "Ferocity",                4, 1, "Your pet and hawks crit more often." },
                -- level 31-40
                { "Ferocity",                1, 1, "Ferocity to 5/5; unlocks Frenzy." },
                { "Intimidation",            1, 1, "Pet stuns the target - get a mob off you." },
                { "Spirit Bond",             2, 1, "You and your pet regain health - less resting." },
                { "Frenzy",                  5, 1, "Pet attacks faster after a crit." },
                { "Bestial Wrath",           1, 1, "Pet deals 50% more damage for 18 sec." },
                -- level 41-50
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Improved Stings",                3, 2, "Serpent Sting does much more damage." },
                { "Careful Aim",             2, 2, "Intellect adds attack power." },
                -- level 51-60
                { "Careful Aim",             3, 2, "Careful Aim to 5/5; unlocks Mortal Shots." },
                { "Rapid Killing",           2, 2, "Rapid Fire comes back much sooner." },
                { "Mortal Shots",            5, 2, "Your ranged crits hit much harder." },
            },
            notes = {
                "Summon Hawk costs 11% of base mana at every rank and attacks the target it was summoned on.",
                "Dismiss Pet also sends your summoned hawks away.",
            },
            optional = {
                { "Pathfinding",             2, 1, "Faster Aspect of the Cheetah if you travel a lot.", instead = "Spirit Bond" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Stamina", "Intellect" },   -- from FLAG HUNTER_1
        },
        {
            key = "marksmanship_dps_pve", name = "Marksmanship damage", mode = "PvE",
            -- level 60 dungeon build (BM 16 / MM 35) from wowforever.gg; the site gives no
            -- point order, so Marksmanship is filled first in row order, then Beast Mastery
            -- adjusted: Bestial Swiftness (pet run speed) -> Ferocity 1 (pet crit), same row reach
            source = "wowforever.gg · 3 Nov 2026 (Marksmanship dungeon build, level 60) · adjusted · simulated",
            points = {
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Careful Aim",             5, 2, "Intellect adds attack power." },
                { "Rapid Killing",           2, 2, "Rapid Fire comes back much sooner." },
                { "Improved Stings",                3, 2, "Serpent Sting does much more damage." },
                { "Trueshot Aura",           1, 2, "Ranged attack power for your whole group." },
                { "Mortal Shots",            5, 2, "Your ranged crits hit much harder." },
                { "Barrage",                 3, 2, "Stronger Multi-Shot, Aimed Shot and Volley." },
                { "Rapid Recuperation",      2, 2, "Stings and Rapid Killing help your mana." },
                { "Ranged Weapon Specialization", 5, 2, "+5% ranged weapon damage." },
                { "Sniper Shot",             1, 2, "WoW: Forever capstone: a long-range shot that hits hard." },
                { "Scatter Shot",            1, 2, "Disorient a target - handy control." },
                { "Efficiency",              2, 2, "Cheaper shots and stings." },
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: Aspect of the Hawk can speed up shots." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Endurance Training",      3, 1, "Tougher pet." },
                { "Unleashed Fury",          5, 1, "+15% pet damage." },
                { "Ferocity",                1, 1, "Your pet crits a little more often." },
            },
            notes = {
                "Raid version plays without a pet: Lone Wolf (+20% damage) and Survival points instead of BM.",
            },
            optional = {
                { "Summon Hawk", 1, 1, "WoW: Forever: a hawk companion - a bit more damage.", instead = "Ferocity" },
                { "Improved Arcane Shot",    1, 2, "More Arcane Shots if the group needs no extra control.", instead = "Scatter Shot" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Intellect", "Stamina" },   -- from FLAG HUNTER_2
        },
        {
            key = "survival_dps_pve", name = "Survival damage", mode = "PvE",
            -- level 60 raid build (BM 10 / MM 6 / SV 35) from wowforever.gg; the site gives no
            -- point order, so Survival is filled first in row order, then Beast Mastery, then MM
            source = "wowforever.gg · 3 Nov 2026 (Survival raid build, level 60)",
            points = {
                { "Improved Tracking",       5, 3, "+5% damage to the creature type you track." },
                { "Survivalist",             3, 3, "More health." },
                { "Savage Strikes",          2, 3, "Melee abilities crit more often." },
                { "Surefooted",              3, 3, "+3% hit and shorter slows on you." },
                { "Clever Traps",            2, 3, "Longer freezing traps, stronger fire traps." },
                { "Predator's Edge",         5, 3, "WoW: Forever talent: bigger melee crits, stronger off-hand." },
                { "Expose Prey",             2, 3, "WoW: Forever talent: Hunter's Mark can enable Mongoose Bite." },
                { "Resourcefulness",         2, 3, "Cheaper traps and melee; crits help mana regen." },
                { "Strider Kick",            1, 3, "WoW: Forever talent: a kick that also speeds you up." },
                { "Lightning Reflexes",      5, 3, "+15% Agility." },
                { "Lacerating Strikes",      1, 3, "WoW: Forever capstone: Mongoose Bite also makes them bleed." },
                { "Survival Tactics",        2, 3, "Traps and Feign Death land more reliably." },
                { "Survivalist's Discipline", 2, 3, "WoW: Forever talent: traps and Deterrence come back sooner." },
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: your Aspects add damage procs." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Endurance Training",      3, 1, "Tougher pet." },
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Careful Aim",             1, 2, "Intellect adds a little attack power." },
            },
            notes = {
                "Melee only when mechanics and your assignment allow it.",
                "Resourcefulness is not triggered by trap critical strikes.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Attack Power" },   -- from FLAG HUNTER_3
        },
        {
            key = "beastmastery_dps_pvp", name = "Beast Mastery PvP", mode = "PvP",
            -- level 60 PvP build (BM 33 / MM 5 / SV 13) from wowforever.gg; the site gives no
            -- point order, so Beast Mastery is filled first in row order, then Survival, then MM
            source = "wowforever.gg · 26 Nov 2026 (Beast Mastery PvP build, level 60)",
            points = {
                { "Deadly Aspects",          3, 1, "WoW: Forever talent: your Aspects add damage procs." },
                { "Endurance Training",      2, 1, "Tougher pet." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Improved Revive Pet",     2, 1, "Faster, cheaper Revive Pet." },
                { "Endurance Training",      1, 1, "Endurance Training to 3/5." },
                { "Bestial Swiftness",       1, 1, "Your pet runs faster - it keeps up with players." },
                { "Unleashed Fury",          5, 1, "+15% pet damage." },
                { "Ferocity",                5, 1, "Your pet crits more often." },
                { "Intimidation",            1, 1, "Pet stuns the target on its next hit." },
                { "Spirit Bond",             2, 1, "You and your pet slowly regain health." },
                { "Bestial Discipline",      1, 1, "WoW: Forever talent: pet focus and your mana regen." },
                { "Frenzy",                  5, 1, "Pet attacks faster after a crit." },
                { "Bestial Wrath",           1, 1, "Pet deals 50% more damage and cannot be stopped." },
                { "Bestial Discipline",      1, 1, "Bestial Discipline to 2/2." },
                { "Endurance Training",      1, 1, "Endurance Training to 4/5." },
                { "Deflection",              5, 3, "More parries against melee players." },
                { "Entrapment",              5, 3, "Your traps root everyone they catch." },
                { "Clever Traps",            2, 3, "Longer freezing traps." },
                { "Deterrence",              1, 3, "Dodge and parry much more for 10 sec." },
                { "Improved Concussive Shot", 5, 2, "Concussive Shot can stun the target." },
            },
            notes = {
                "Do not send the pet through extra enemies or behind cover it cannot reach.",
            },
            optional = {
                { "Lethal Attacks",          5, 2, "+5% crit instead of Concussive stuns - more burst.", instead = "Improved Concussive Shot" },
                { "Survivalist",             5, 3, "+10% health instead of trap roots - harder to kill.", instead = "Entrapment" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Intellect", "Stamina" },   -- from FLAG HUNTER_1
        },
}
