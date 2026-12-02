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
            -- adjusted (cross-check): Spirit Bond 2 -> Bestial Discipline 2 (Wowhead BM leveling guide;
            -- 86% of BM builds on talentsforever.com): mana regen keeps running while you shoot, and
            -- mana, not health, is what makes a hunter stop between pulls; +20% pet focus = more pet damage.
            -- Mortal Shots 5 -> Trueshot Aura 1 + Improved Tracking 4 (Wowhead BM leveling and raid
            -- text: Improved Tracking beats Mortal Shots as a flat damage bonus). Sim 24.6 -> 27.3
            source = "wowforever.gg · Wowhead (20 Nov 2026) · checked against talentsforever.com pick rates and leveling orders · simulated",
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
                { "Bestial Discipline",      2, 1, "WoW: Forever talent: half your mana regen keeps going while you shoot - less drinking; more pet focus." },
                { "Frenzy",                  5, 1, "Pet attacks faster after a crit." },
                { "Bestial Wrath",           1, 1, "Pet deals 50% more damage for 18 sec." },
                -- level 41-50
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Improved Stings",                3, 2, "Serpent Sting does much more damage." },
                { "Careful Aim",             2, 2, "Intellect adds attack power." },
                -- level 51-60
                { "Careful Aim",             3, 2, "Careful Aim to 5/5." },
                { "Rapid Killing",           2, 2, "Rapid Fire comes back much sooner." },
                { "Trueshot Aura",           1, 2, "More ranged attack power for you (and your group)." },
                { "Improved Tracking",       4, 3, "WoW: Forever talent: +4% damage to the creature type you track - track what you are killing." },
            },
            notes = {
                "Summon Hawk costs 11% of base mana at every rank and attacks the target it was summoned on.",
                "Dismiss Pet also sends your summoned hawks away.",
                "Improved Tracking only works on the type you track: Beasts or Humanoids for most quests.",
            },
            optional = {
                { "Spirit Bond",             2, 1, "You and your pet regain health - less eating if pulls hurt more than they cost mana.", instead = "Bestial Discipline" },
                { "Pathfinding",             2, 1, "Faster Aspect of the Cheetah if you travel a lot.", instead = "Bestial Discipline" },
                { "Mortal Shots",            4, 2, "Bigger ranged crits instead, if you don't want to switch tracking.", instead = "Improved Tracking" },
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
            -- adjusted (cross-check): Scatter Shot 1 + Efficiency 2 -> Improved Tracking 3 (Survival row 1).
            -- Icy Veins' pet build and Wowhead's build both take Improved Tracking and skip Scatter Shot for
            -- PvE: +3% to everything you hit vs a utility shot and a little mana; sim 33.4 -> 34.1
            -- kept: the pet. Wowhead's only MM PvE build and Icy Veins' main one are Lone Wolf (5/41/5, no
            -- pet); Icy Veins lists this pet build as the alternative. A pet tanks strays and adds damage in
            -- dungeons; the Lone Wolf build is in the notes
            source = "wowforever.gg · close to Icy Veins pet build (4 Nov 2026) · checked against Wowhead (4 Nov 2026) and talentsforever.com pick rates · simulated",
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
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: Aspect of the Hawk can speed up shots." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Endurance Training",      3, 1, "Tougher pet." },
                { "Unleashed Fury",          5, 1, "+15% pet damage." },
                { "Summon Hawk",             1, 1, "WoW: Forever talent: hawks dive at your target - alternate it with Arcane Shot." },
                { "Improved Tracking",       3, 3, "WoW: Forever talent: +3% damage to the creature type you track - track the boss's type." },
            },
            notes = {
                "Raid version plays without a pet (Wowhead and Icy Veins main build): Deadly Aspects 5, Marksmanship 41 with Lone Wolf (+20% damage), Improved Tracking 5.",
                "Track the type of the mobs you fight so Improved Tracking works.",
            },
            optional = {
                { "Ferocity", 1, 1, "Your pet crits a little more often, if you'd rather keep every Arcane Shot.", instead = "Summon Hawk" },
                { "Scatter Shot",            1, 2, "Disorient a target - control if your group needs it.", instead = "Improved Tracking" },
                { "Efficiency",              2, 2, "Cheaper shots and stings for long fights without drinking.", instead = "Improved Tracking" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Intellect", "Stamina" },   -- from FLAG HUNTER_2
        },
        {
            key = "survival_dps_pve", name = "Survival damage", mode = "PvE",
            -- level 60 raid build (BM 10 / MM 6 / SV 35) from wowforever.gg; the site gives no
            -- point order, so Survival is filled first in row order, then Beast Mastery, then MM
            -- adjusted (cross-check): now the weaving build of Wowhead (17 Nov) and Icy Veins (30 Nov), which
            -- agree on it point for point except one filler (Wowhead: Improved Arcane Shot, Icy Veins:
            -- Efficiency): Survival 31 / Marksmanship 20 with Lone Wolf, no pet. Out: Survival Tactics 2,
            -- Survivalist's Discipline 2, Deadly Aspects 5, Focused Fire 2, Endurance Training 3; in:
            -- Improved Stings 3, Careful Aim 5 (was 1), Lone Wolf, Trueshot Aura, Mortal Shots 4, Improved
            -- Arcane Shot 1. Lone Wolf's +20% to all your damage outweighs a pet that does ~10% of it;
            -- Survival Tactics (28% pick rate) was the old kept threat-drop point - with every point now
            -- in a damage talent there is no free point for it. Sim 31.8 -> 34.5 (the sim does not even
            -- count Lone Wolf, its profile assumes a pet)
            source = "Wowhead weaving build (17 Nov 2026) · Icy Veins weaving build (30 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                { "Improved Tracking",       5, 3, "+5% damage to the creature type you track." },
                { "Savage Strikes",          2, 3, "Melee abilities crit more often." },
                { "Survivalist",             3, 3, "More health; fills the row." },
                { "Surefooted",              3, 3, "+3% hit and shorter slows on you." },
                { "Clever Traps",            2, 3, "Longer freezing traps, stronger fire traps." },
                { "Predator's Edge",         5, 3, "WoW: Forever talent: bigger melee crits, stronger off-hand." },
                { "Expose Prey",             2, 3, "WoW: Forever talent: Hunter's Mark can enable Mongoose Bite." },
                { "Resourcefulness",         2, 3, "Cheaper traps and melee; crits help mana regen." },
                { "Strider Kick",            1, 3, "WoW: Forever talent: a kick that also speeds you up." },
                { "Lightning Reflexes",      5, 3, "+15% Agility." },
                { "Lacerating Strikes",      1, 3, "WoW: Forever capstone: Mongoose Bite also makes them bleed - stronger with a two-hander." },
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Careful Aim",             5, 2, "Intellect adds attack power." },
                { "Improved Stings",         3, 2, "Serpent Sting does 20% more damage." },
                { "Improved Arcane Shot",    1, 2, "A little more Arcane Shot; fills the row for Lone Wolf." },
                { "Lone Wolf",               1, 2, "+20% damage with all attacks while you have no pet out." },
                { "Trueshot Aura",           1, 2, "Ranged attack power for you and your group." },
                { "Mortal Shots",            4, 2, "Your ranged crits hit much harder." },
            },
            notes = {
                "Weave: shoot, and step in for Raptor Strike, Mongoose Bite and Strider Kick between shots - with a two-handed weapon.",
                "Keep your pet dismissed - Lone Wolf only works with no active pet.",
                "Melee only when mechanics and your assignment allow it.",
                "Resourcefulness is not triggered by trap critical strikes.",
                "Full melee instead (Wowhead/Icy Veins melee build): no Lightning Reflexes or Lacerating Strikes; Beast Mastery to Summon Hawk instead.",
            },
            optional = {
                { "Efficiency",              1, 2, "Icy Veins' filler: cheaper shots.", instead = "Improved Arcane Shot" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Attack Power" },   -- from FLAG HUNTER_3
        },
        {
            key = "beastmastery_dps_pvp", name = "Beast Mastery PvP", mode = "PvP",
            -- was: level 60 PvP build (BM 33 / MM 5 / SV 13) from wowforever.gg; the site gives no
            -- point order, so Beast Mastery was filled first in row order, then Survival, then MM
            -- adjusted (cross-check): now Wowhead's BM PvP build (1 Dec 2026): BM 31 / MM 16 / SV 4.
            -- The old wowforever.gg build (BM 33 / MM 5 / SV 13) had no Summon Hawk, Lethal Attacks or
            -- Careful Aim and only Deadly Aspects 3; Wowhead: Summon Hawk has no minimum range (it keeps
            -- hitting while a melee player is on you) and the crit/attack power talents are worth too much
            -- to skip. Pick rates agree (BM builds: Summon Hawk 88%, Lethal Attacks 82%, Careful Aim 69%).
            -- Out: Deflection 5, Entrapment 5, Clever Traps 2, Deterrence, Endurance Training 4, Improved
            -- Revive Pet 2, Frenzy 2; in: Lethal Attacks 5, Careful Aim 5, Summon Hawk, Trueshot Aura,
            -- Improved Aspect of the Monkey 3, Improved Tracking 4, Deadly Aspects 5. Sim 16.3 -> 17.6.
            -- Point order: Beast Mastery first (Bestial Wrath at 40), then MM, then Survival
            source = "Wowhead (1 Dec 2026) · Beast Mastery tree close to Icy Veins PvP/world build (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                { "Deadly Aspects",          5, 1, "WoW: Forever talent: Aspect of the Hawk can speed up your shots." },
                { "Focused Fire",            2, 1, "+2% damage for you and your pet." },
                { "Improved Aspect of the Monkey", 3, 1, "More dodge in Monkey - and your pet gets half - when a melee player reaches you." },
                { "Bestial Swiftness",       1, 1, "Your pet runs faster - it keeps up with players." },
                { "Unleashed Fury",          5, 1, "+15% pet and hawk damage." },
                { "Ferocity",                5, 1, "Your pet and hawks crit more often." },
                { "Summon Hawk",             1, 1, "WoW: Forever talent: hawks with no minimum range - damage even with a melee player on you." },
                { "Intimidation",            1, 1, "Pet stuns the target on its next hit." },
                { "Bestial Discipline",      2, 1, "WoW: Forever talent: pet focus and your mana regen while casting." },
                { "Spirit Bond",             2, 1, "You and your pet slowly regain health." },
                { "Frenzy",                  3, 1, "Pet attacks faster after a crit." },
                { "Bestial Wrath",           1, 1, "Pet deals 50% more damage and cannot be stopped." },
                { "Lethal Attacks",          5, 2, "+5% critical strike chance with all attacks." },
                { "Careful Aim",             5, 2, "Intellect adds attack power - your pet gets a share too." },
                { "Improved Concussive Shot", 5, 2, "Concussive Shot has a 20% chance to stun the target." },
                { "Trueshot Aura",           1, 2, "More ranged attack power for you and your group." },
                { "Improved Tracking",       4, 3, "WoW: Forever talent: +4% damage to the tracked type - track Humanoids." },
            },
            notes = {
                "Do not send the pet through extra enemies or behind cover it cannot reach.",
                "Track Humanoids in PvP so Improved Tracking works on players.",
            },
            optional = {
                { "Hawk Eye",                3, 2, "+6 yards range (Icy Veins' pick) - start the fight from further away.", instead = "Improved Tracking" },
            },
            stats = { "Hit", "Agility", "Critical Strike", "Haste", "Intellect", "Stamina" },   -- from FLAG HUNTER_1
        },
        {
            key = "beastmastery_dps_pve", name = "Beast Mastery damage", mode = "PvE",
            -- level 60 raid build (BM 31 / MM 20) from the wowforever.gg Hunter class page;
            -- the site gives no point order, so Beast Mastery is filled first in row order, then MM
            -- adjusted: Hawk Eye 3 (range - rarely matters in a raid) -> Improved Stings 3 (+20% Serpent Sting)
            -- cross-check: matches Wowhead's BM PvE build point for point; Icy Veins takes Mortal Shots 5
            -- instead of Trueshot Aura + Mortal Shots 4 and Endurance Training 1 + Pathfinding 2 instead of
            -- Endurance Training 3 - same damage core
            source = "wowforever.gg · Wowhead (1 Dec 2026) · close to Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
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
            -- kept (cross-check): Wowhead's MM PvP build (4 Nov) is a no-pet Lone Wolf "do-or-die" build
            -- (MM 40 with Improved Arcane Shot 5 and Lethal Attacks 5, Survival 11 with Survivalist 5 and
            -- Deterrence); Icy Veins' PvP/world build keeps a pet (BM 18 / MM 33 with Hawk Eye). This build
            -- shares their core (Sniper Shot, Mortal Shots, Barrage, Scatter Shot, Concussive stuns,
            -- Improved Tracking, Deterrence) and adds trap roots for kiting melee; the sim rates it above
            -- Wowhead's (16.7 vs 15.4, Lone Wolf not counted) - no clear evidence to switch
            source = "wowforever.gg · 26 Nov 2026 (Marksmanship PvP build, level 60) · checked against Wowhead and Icy Veins (4 Nov 2026) and talentsforever.com pick rates · adjusted · simulated",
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
            -- kept (cross-check): Wowhead's SV PvP build (17 Nov) is BM 22 (Summon Hawk, Intimidation) / SV 29
            -- and skips Lightning Reflexes and Lacerating Strikes; this one goes 35 deep with Deflection and
            -- full Entrapment plus Concussive stuns. Both share Predator's Edge, Counterattack, Expose Prey,
            -- Survivalist's Discipline, Strider Kick, Improved Wing Clip, Deterrence; sim 19.9 (ours) vs 18.5.
            -- Icy Veins has no Survival PvP build
            source = "wowforever.gg · 26 Nov 2026 (Survival PvP build, level 60) · checked against Wowhead (17 Nov 2026) and talentsforever.com pick rates · adjusted · simulated",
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
