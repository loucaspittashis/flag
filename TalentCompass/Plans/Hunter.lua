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
            -- adjusted again: Ferocity 1 -> Summon Hawk (row 4, same reach). One Ferocity rank is +2% pet
            -- crit; since the 10 Nov hotfix Summon Hawk is a real attack (two hawks fighting for 18 sec
            -- each) that costs only some Arcane Shots, which share its cooldown; sim +2.5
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
                { "Summon Hawk",             1, 1, "WoW: Forever talent: hawks dive at your target - alternate it with Arcane Shot." },
            },
            notes = {
                "Raid version plays without a pet: Lone Wolf (+20% damage) and Survival points instead of BM.",
            },
            optional = {
                { "Ferocity", 1, 1, "Your pet crits a little more often, if you'd rather keep every Arcane Shot.", instead = "Summon Hawk" },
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
                -- kept: the sim counts Survival Tactics only as trap control; in a raid a resisted Feign
                -- Death leaves you holding threat on the boss, and the 2 points have no damage talent in reach
                { "Survival Tactics",        2, 3, "Feign Death is resisted far less often - a safe threat drop on bosses." },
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
        {
            key = "beastmastery_dps_pve", name = "Beast Mastery damage", mode = "PvE",
            -- level 60 raid build (BM 31 / MM 20) from the wowforever.gg Hunter class page;
            -- the site gives no point order, so Beast Mastery is filled first in row order, then MM
            -- adjusted: Hawk Eye 3 (range - rarely matters in a raid) -> Improved Stings 3 (+20% Serpent Sting)
            source = "wowforever.gg · 26 Nov 2026 (Beast Mastery raid build, level 60) · adjusted · simulated",
            points = {
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: Aspect of the Hawk can speed up your shots." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Endurance Training",      3, 1, "Tougher pet - it survives raid damage." },
                { "Unleashed Fury",          5, 1, "+15% pet and hawk damage." },
                { "Bestial Swiftness",       1, 1, "Your pet runs faster; needed for Intimidation." },
                { "Ferocity",                5, 1, "Your pet and hawks crit more often." },
                { "Summon Hawk",             1, 1, "WoW: Forever talent: call a hawk to dive and attack." },
                { "Intimidation",            1, 1, "Pet stun; needed for Bestial Wrath." },
                { "Bestial Discipline",      2, 1, "WoW: Forever talent: more pet focus, and mana regen while casting." },
                { "Frenzy",                  5, 1, "Pet attacks faster after a crit." },
                { "Bestial Wrath",           1, 1, "Pet deals 50% more damage for 18 sec." },
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Improved Stings",         3, 2, "Serpent Sting does 20% more damage." },
                { "Careful Aim",             5, 2, "Intellect adds attack power; unlocks Mortal Shots." },
                { "Rapid Killing",           2, 2, "Rapid Fire comes back much sooner." },
                { "Trueshot Aura",           1, 2, "Ranged attack power for your whole group." },
                { "Mortal Shots",            4, 2, "Your ranged crits hit much harder." },
            },
            notes = {
                "Use Bestial Wrath together with Rapid Fire for the biggest burst.",
                "Keep your pet out of boss cleaves - a dead pet is a third of your damage gone.",
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Stamina", "Intellect" },   -- from FLAG HUNTER_1
        },
        {
            key = "marksmanship_dps_pvp", name = "Marksmanship PvP", mode = "PvP",
            -- level 60 PvP build (MM 33 / SV 18) from the wowforever.gg Hunter class page;
            -- the site gives no point order, so Marksmanship is filled first, then Survival
            -- adjusted: Improved Wing Clip 3 (20% chance to root) -> Barrage 3 (+15% Aimed Shot/Multi-Shot),
            -- Surefooted 2 (+2% hit, shorter slows) -> Rapid Recuperation 2 (mana regen while casting)
            source = "wowforever.gg · 26 Nov 2026 (Marksmanship PvP build, level 60) · adjusted · simulated",
            points = {
                { "Hawk Eye",                3, 2, "+6 yards range - start the fight from further away." },
                { "Lethal Attacks",          2, 2, "+2% critical strike chance with all attacks." },
                { "Improved Stings",         3, 2, "Stronger Serpent Sting, faster Viper Sting, longer Scorpid Sting." },
                { "Careful Aim",             5, 2, "Intellect adds attack power; unlocks Mortal Shots." },
                { "Rapid Killing",           2, 2, "Rapid Fire comes back much sooner." },
                { "Trueshot Aura",           1, 2, "More ranged attack power; needed for Sniper Shot." },
                { "Mortal Shots",            5, 2, "Your ranged crits hit much harder - big burst." },
                { "Scatter Shot",            1, 2, "Disorient a player - time for a trap or a bandage." },
                { "Barrage",                 3, 2, "+15% Aimed Shot and Multi-Shot damage - more burst." },
                { "Rapid Recuperation",      2, 2, "WoW: Forever talent: Serpent Sting keeps your mana regen going - lasts through Viper Sting and long fights." },
                { "Ranged Weapon Specialization", 5, 2, "+5% ranged weapon damage." },
                { "Sniper Shot",             1, 2, "WoW: Forever capstone: a long-range shot that hits hard." },
                { "Improved Concussive Shot", 5, 2, "Concussive Shot has a 20% chance to stun the target." },
                { "Improved Tracking",       5, 3, "WoW: Forever talent: +5% damage to the tracked type - track Humanoids." },
                { "Entrapment",              5, 3, "Your traps root everyone they catch." },
                { "Clever Traps",            2, 3, "Longer Freezing and Frost Traps." },
                { "Deterrence",              1, 3, "Dodge and parry much more for 10 sec - survive a melee burst." },
            },
            notes = {
                "Track Humanoids in PvP so Improved Tracking works on players.",
                "Scatter Shot then Freezing Trap, or Scatter Shot then a bandage - keep the range.",
                "wowforever.gg takes Improved Wing Clip 3 and Surefooted 2 instead of Barrage and Rapid Recuperation - pick them if melee players keep reaching you.",
            },
            optional = {
                { "Survivalist",             5, 3, "+10% health instead of trap roots - harder to kill.", instead = "Entrapment" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Intellect", "Stamina" },   -- from FLAG HUNTER_2
        },
        {
            key = "survival_dps_pvp", name = "Survival PvP", mode = "PvP",
            -- level 60 PvP build (MM 16 / SV 35) from the wowforever.gg Hunter class page;
            -- the site gives no point order, so Survival is filled first in row order, then MM
            -- adjusted: Survival Tactics 2 (+10% trap hit) -> Resourcefulness 2 (mana for a long
            -- fight against Viper Sting and mana burn)
            source = "wowforever.gg · 26 Nov 2026 (Survival PvP build, level 60) · adjusted · simulated",
            points = {
                { "Deflection",              5, 3, "+5% parry against melee players." },
                { "Entrapment",              5, 3, "Your traps root everyone they catch." },
                { "Deterrence",              1, 3, "Dodge and parry much more for 10 sec; needed for Counterattack." },
                { "Clever Traps",            2, 3, "Longer Freezing and Frost Traps." },
                { "Improved Wing Clip",      3, 3, "Wing Clip can root a melee player." },
                { "Predator's Edge",         5, 3, "WoW: Forever talent: bigger melee crits, stronger off-hand." },
                { "Counterattack",           1, 3, "After a parry: strike and root the attacker." },
                { "Expose Prey",             2, 3, "WoW: Forever talent: Hunter's Mark can enable Mongoose Bite." },
                { "Survivalist's Discipline", 2, 3, "WoW: Forever talent: traps and Deterrence come back sooner." },
                { "Strider Kick",            1, 3, "WoW: Forever talent: a kick that also speeds you up." },
                { "Resourcefulness",         2, 3, "WoW: Forever talent: much cheaper traps and melee; crits keep mana regen going." },
                { "Lightning Reflexes",      5, 3, "+15% Agility." },
                { "Lacerating Strikes",      1, 3, "WoW: Forever capstone: Mongoose Bite also makes them bleed." },
                { "Lethal Attacks",          2, 2, "+2% critical strike chance with all attacks." },
                { "Improved Concussive Shot", 3, 2, "Concussive Shot can stun the target." },
                { "Improved Stings",         3, 2, "Stronger Serpent Sting, faster Viper Sting, longer Scorpid Sting." },
                { "Careful Aim",             3, 2, "Intellect adds attack power." },
                { "Improved Concussive Shot", 2, 2, "Improved Concussive Shot to 5/5 (20% stun chance)." },
                { "Hawk Eye",                3, 2, "+6 yards range - start the fight from further away." },
            },
            notes = {
                "You win melee fights with parries, Counterattack and Mongoose Bite; kite casters with traps.",
                "Hunter's Mark the target first so Expose Prey can open Mongoose Bite.",
            },
            optional = {
                { "Survival Tactics",        2, 3, "Traps land more often on players - the wowforever.gg pick.", instead = "Resourcefulness" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Attack Power" },   -- from FLAG HUNTER_3
        },
}
