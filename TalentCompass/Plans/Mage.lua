-- =====================================================================
--  Talent Compass - Plans/Mage.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Arcane/Fire/Frost), why }
--  Optional per build: stats = { "Intellect", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.MAGE = {
    {
        key = "frost_leveling_pve", name = "Frost leveling", mode = "PvE",
        -- the guide gives snapshots at 10/20/30/40/50/60; spread here one point
        -- per level, keeping each snapshot's talents inside its 10-level window
        -- adjusted: Improved Counterspell 2 -> Precision 2 at levels 59-60 (+4% spell hit covers
        -- the 4% base miss on same-level mobs on every cast; the silence only matters on caster mobs)
        -- kept: Improved Blizzard, Permafrost and Arctic Reach - the guide's AoE-kiting kit (Blizzard
        -- slows the pack, longer chills and 20% more range keep it off you); the sim scores single
        -- targets only and sees no value in slowing a pack
        -- kept (cross-check): Wowhead's Frost leveling build (30 Nov 2026) is 7/0/44 - Wand Specialization 2
        -- first, then deep Frost with Winter's Chill, Improved Cone of Cold and Frost Channeling, finishing
        -- with Arcane Resilience and Arcane Subtlety. This build spends those points on Arcane sustain
        -- (Missile Barrage, Arcane Concentration, Arcane Meditation - fewer drink breaks) instead; the sim
        -- scores the two the same (40.2 vs 40.4), so the wowforever.gg leveling path stays
        source = "wowforever.gg · 3 Nov 2026 (Frost leveling guide 1-60) · adjusted · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts - more damage per minute." },
            { "Frostbite",             3, 3, "Frost spells can freeze the target in place." },
            { "Permafrost",            3, 3, "Your chill effects last longer and slow harder." },
            -- level 21-30
            { "Ice Lance",             1, 3, "Instant spell that hits frozen targets very hard." },
            { "Frost Channeling",      3, 3, "Cheaper Frost spells - longer between drinks." },
            { "Improved Blizzard",     1, 3, "Blizzard slows the whole pack - the key to AoE-kiting groups of mobs." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - an emergency escape." },
            { "Arctic Reach",          1, 3, "Longer Frostbolt and Blizzard range, wider Frost Nova - kite more safely." },
            -- level 31-40
            { "Arctic Reach",          1, 3, "Arctic Reach to 2/2 - a wider Nova catches the whole pack." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - free Ice Lance hits." },
            { "Cold Snap",             1, 3, "Resets your Frost cooldowns, like a second Frost Nova." },
            { "Ice Shards",            5, 3, "Much bigger critical strikes with Frost spells." },
            { "Ice Barrier",           1, 3, "A damage shield that also boosts your Frost damage." },
            -- level 41-50
            { "Improved Channeling",   5, 1, "Arcane Missiles can no longer be pushed back by damage." },
            { "Missile Barrage",       2, 1, "Frostbolt can proc a fast, free Arcane Missiles." },
            { "Arcane Concentration",  3, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  2, 1, "Arcane Concentration to 5/5 - more free casts." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Resilience",     1, 1, "Extra armor based on your Intellect." },
            { "Arcane Meditation",     3, 1, "Keep some mana regeneration while casting." },
            { "Precision",             2, 3, "+4% spell hit - fewer missed Frostbolts on same-level mobs." },
        },
        notes = {
            "WoW: Forever change: Ice Lance does 200% more damage to frozen targets (was 300%).",
            "WoW: Forever change: Ice Lance and Fire Blast share an 8 second cooldown.",
            "WoW: Forever change: Ice Barrier gives +15% Frost damage for a minute, +5% more while it holds.",
        },
        optional = {
            { "Improved Counterspell", 2, 1, "Counterspell also silences - for zones full of caster mobs.", instead = "Precision" },
            { "Arcane Resilience", 2, 1, "More armor if melee mobs reach you a lot.", instead = "Precision" },
        },
        stats = { "Hit", "Spell Power", "Intellect", "Critical Strike", "Mana per 5", "Haste" },   -- from FLAG MAGE_3
    },
    {
        key = "frost_dps_pve", name = "Frost damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        -- adjusted: Arctic Reach 2 -> Frostbite 2 at levels 37-38 (same row reach): range adds no damage,
        -- while Frostbite freezes trash and adds for Shatter crits and Ice Lance (bosses are immune; sim +1.2)
        -- adjusted (cross-check): Incineration 4 -> Arcane Subtlety 2 + Incineration 2. Every Frost raid build
        -- on Wowhead (30 Nov 2026) and Icy Veins (10 Nov 2026) takes Arcane Subtlety 2/2 (-15 target
        -- resistance on every spell), while Incineration only adds crit to Ice Lance (sim 64.6 -> 65.6)
        -- kept: Missile Barrage and Improved Channeling where both guides take Wand Specialization, Arcane
        -- Resilience, Magic Absorption, Arcane Geometry and Arcane Meditation: in Forever every Frostbolt can
        -- proc a free fast Arcane Missiles (the sim's 4th best talent here, 58% of Frost builds take it);
        -- Icy Veins itself calls its no-Meditation variant the highest-damage one
        -- kept: Frostbite 2 and Ice Block (the guides take Arctic Reach / Frost Channeling 2 or Improved
        -- Blizzard there) - see the adjusted note above
        source = "wowforever.gg · close to Wowhead (30 Nov 2026) and Icy Veins (10 Nov 2026) Frost raid builds · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts - your main damage spell." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Ice Shards",            3, 3, "Bigger critical strikes with Frost spells." },
            -- level 21-30
            { "Ice Shards",            2, 3, "Ice Shards to 5/5." },
            { "Frost Channeling",      3, 3, "Cheaper Frost spells and less threat." },
            { "Ice Lance",             1, 3, "Instant spell that hits frozen targets very hard." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - an emergency escape." },
            -- level 31-40
            { "Frostbite",             2, 3, "Chills can freeze trash and adds - Shatter crits and full Ice Lance hits." },
            { "Cold Snap",             1, 3, "Resets your Frost cooldowns." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - more Ice Lance damage." },
            { "Improved Cone of Cold", 3, 3, "Stronger Cone of Cold." },
            { "Winter's Chill",        2, 3, "Frostbolt builds stacks that power up your next Cone of Cold." },
            -- level 41-50
            { "Winter's Chill",        3, 3, "Winter's Chill to 5/5." },
            { "Ice Barrier",           1, 3, "A shield that also gives +15% Frost damage for a minute." },
            { "Improved Channeling",   5, 1, "Arcane Missiles can no longer be pushed back by damage." },
            { "Arcane Concentration",  1, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  4, 1, "Arcane Concentration to 5/5 - more free casts." },
            { "Missile Barrage",       2, 1, "WoW: Forever: free fast Arcane Missiles procs." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often - boss resistances hit every cast." },
            { "Incineration",          2, 2, "More critical strikes on Ice Lance and Fire Blast." },
        },
        notes = {
            "WoW: Forever change: Ice Barrier is a damage cooldown too - cast it before big burn windows.",
            "Dungeon preset trades Winter's Chill for Improved Blizzard, Permafrost and Improved Frost Nova.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_3
    },
    {
        key = "fire_dps_pve", name = "Fire damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        -- adjusted (cross-check): now the Deep Fire build Wowhead (4 Nov 2026) and Icy Veins (4 Nov 2026,
        -- "Fire Arcane") both give, point for point: Burning Soul 3, Flame Throwing 2 and 1 Arcane-row filler
        -- -> Improved Fire Blast 2/2 (more Fire Blasts = more Heating Up stacks), Arcane Subtlety 2, Arcane
        -- Blast 1 (keep 1-2 stacks up: +12% of Intellect as spell damage per stack, for every spell) and
        -- Arcane Meditation 1 (sim 51.4 -> 54.6). The old Flame Throwing "kept" reason (nothing better left
        -- in Fire) no longer holds once those points go to Arcane
        -- kept: Improved Channeling is the Arcane row-1 filler for Arcane Concentration and Missile
        -- Barrage; the other row-1 talents (Wand Specialization, Arcane Resilience) do even less
        source = "wowforever.gg · Wowhead (4 Nov 2026) · Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Incineration",          5, 2, "More critical strikes on Scorch and Fire Blast." },
            { "Ignite",                5, 2, "Fire crits leave a burn that deals extra damage." },
            { "Pyroblast",             1, 2, "A big hard-hitting nuke - fast once Heating Up is stacked." },
            -- level 21-30
            { "Improved Fire Blast",   2, 2, "Fire Blast every 6 sec - each one adds a Heating Up stack." },
            { "Accelerant",            3, 2, "Faster Fireball casts." },
            { "Heating Up",            1, 2, "Fire crits and Fire Blasts speed up your next Pyroblast." },
            { "Improved Scorch",       3, 2, "Scorch makes the target take more Fire damage." },
            { "Critical Mass",         1, 2, "More critical strikes with Fire spells." },
            -- level 31-40
            { "Critical Mass",         2, 2, "Critical Mass to 3/3." },
            { "Master of Elements",    3, 2, "Spell crits refund part of their mana cost." },
            { "Fire Power",            3, 2, "More Fire damage for each of your burns on the target." },
            { "Accelerant",            2, 2, "Accelerant to 5/5." },
            -- level 41-50
            { "Combustion",            1, 2, "Cooldown that stacks Fire critical strike chance." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Improved Channeling",   5, 1, "Row filler; Missile Barrage's free Arcane Missiles aren't pushed back." },
            { "Arcane Concentration",  1, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  4, 1, "Arcane Concentration to 5/5 - more free casts." },
            { "Missile Barrage",       2, 1, "WoW: Forever: Fireball can proc a fast, free Arcane Missiles." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Blast",          1, 1, "Keep 1-2 stacks up: each gives 12% of your Intellect as spell damage to every spell." },
            { "Arcane Meditation",     1, 1, "Keep some mana regeneration while casting." },
        },
        notes = {
            "Fire is mana hungry and threat heavy - watch the threat meter on early pulls.",
            "Cast Arcane Blast once or twice before the pull and refresh it every 18 sec - its spell damage buff helps every spell.",
            "WoW: Forever change: Fire Blast shares an 8 second cooldown with Ice Lance.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_2
    },
    {
        key = "frost_dps_pvp", name = "Frost PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Frost PvP preset) · adjusted · checked against talentsforever.com pick rates · simulated",
        -- kept (cross-check): Wowhead's Frost PvP build (30 Nov 2026) has the same 17/0/34 split but skips
        -- Precision, Improved Frost Nova and Frost Warding for Improved Cone of Cold 3, Winter's Chill 4,
        -- Wand Specialization 2 and Arcane Geometry 2; its author calls it a beginning PvP spec. Hit against
        -- players, more Frost Nova roots and a stronger Ice Barrier stay here (sim 29.6 vs 30.6)
        -- adjusted: the preset had Improved Channeling 5/5, but this build never
        -- casts Arcane Missiles; 2 points stay as row filler, the other 3 go to
        -- Magic Absorption (resistances) and Missile Barrage (Frostbolt procs)
        -- adjusted: Arcane Shielding 2 -> Ice Shards 2 (5/5): Shatter combos are the Frost PvP kill and
        -- +40% crit bonus on them beats cheaper Mana Shield / more Mage Armor resistance (sim +1.1)
        -- kept: Arctic Reach (20% more Frostbolt range and a wider Frost Nova - kiting and roots; the sim
        -- prefers Ice Shards there too, but range is how a Frost mage stays alive) and Improved
        -- Channeling 2 (row filler for Arcane Concentration)
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts." },
            { "Frostbite",             3, 3, "Frost spells can freeze the target in place." },
            { "Permafrost",            3, 3, "Longer, stronger slows - kite melee players." },
            -- level 21-30
            { "Improved Frost Nova",   2, 3, "Shorter Frost Nova cooldown - root more often." },
            { "Ice Lance",             1, 3, "Instant burst on frozen targets." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - escape a kill." },
            -- level 31-40
            { "Cold Snap",             1, 3, "Resets Frost Nova, Ice Block and Ice Barrier." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - more Ice Lance burst." },
            { "Arctic Reach",          2, 3, "Longer Frostbolt range and a wider Frost Nova." },
            { "Ice Shards",            3, 3, "Bigger critical strikes with Frost spells." },
            { "Frost Warding",         2, 3, "More armor from Frost Armor and a stronger Ice Barrier." },
            -- level 41-50
            { "Ice Barrier",           1, 3, "A damage shield on a short cooldown." },
            { "Improved Channeling",   2, 1, "Row filler; Missile Barrage casts are harder to push back." },
            { "Arcane Resilience",     3, 1, "Armor equal to 75% of your Intellect - less melee damage." },
            { "Arcane Concentration",  4, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  1, 1, "Arcane Concentration to 5/5." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Magic Absorption",      2, 1, "+10 to all resistances; full resists refund some mana." },
            { "Missile Barrage",       1, 1, "Frostbolt can proc a fast, free Arcane Missiles." },
            { "Ice Shards",            2, 3, "Ice Shards to 5/5 - Frost crits deal double damage, the payoff of every Shatter combo." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target." },
        },
        notes = {
            "WoW: Forever change: Ice Lance and Fire Blast share an 8 second cooldown - pick one.",
            "Keep Blink and Ice Block as separate escapes; Cold Snap gives a second Ice Block.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_3
    },
    {
        key = "arcane_dps_pve", name = "Arcane damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg (Arcane talents) · Wowhead (18 Nov 2026) · Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
        -- adjusted: the preset's Magic Absorption 2 and Arcane Geometry 2 do nothing
        -- for raid damage; those 4 points go to Improved Fire Blast and Ignite
        -- adjusted (cross-check): now the "Arcane Fire" raid build Wowhead (18 Nov 2026) and Icy Veins
        -- (4 Nov 2026) both give, point for point: Improved Counterspell 2 and Accelerant 3 -> Ignite 3 (5/5),
        -- Pyroblast and Heating Up. Fire Blast on cooldown builds Heating Up, then a 1.5 sec Pyroblast
        -- (Arcane Blast's spell damage stacks boost it). Counterspell's silence adds no raid damage.
        -- The sim scores 41.1 -> 39.9 only because its Arcane profile has no Pyroblast casts, so it
        -- gives Heating Up and Pyroblast no value; both guides build the rotation around them
        points = {
            -- level 10-20
            { "Improved Channeling",   5, 1, "Arcane Missiles, Arcane Blast and Arcane Wrath get pushed back less by damage." },
            { "Arcane Concentration",  5, 1, "Chance for your next damage spell to cost no mana." },
            { "Arcane Impact",         1, 1, "More critical strikes with Arcane spells." },
            -- level 21-30
            { "Arcane Impact",         2, 1, "Arcane Impact to 3/3." },
            { "Arcane Blast",          1, 1, "WoW: Forever talent: fast Arcane nuke that grows stronger (and costlier) with each cast." },
            { "Missile Barrage",       2, 1, "WoW: Forever: Arcane Blast often procs a fast, free Arcane Missiles." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Meditation",     3, 1, "Keep half your mana regeneration while casting." },
            -- level 31-40
            { "Arcane Wrath",          1, 1, "WoW: Forever talent: hard-hitting Arcane bolt that scales with your maximum mana." },
            { "Arcane Mind",           5, 1, "+10% Intellect and much bigger Arcane critical strikes." },
            { "Presence of Mind",      1, 1, "Makes your next spell instant." },
            { "Arcane Instability",    3, 1, "+3% spell damage and +3% critical strike chance." },
            -- level 41-50
            { "Arcane Power",          1, 1, "Cooldown: +30% spell damage for 15 seconds." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Incineration",          5, 2, "WoW: Forever: also adds critical strike chance to Arcane Blast and Fire Blast." },
            { "Ignite",                1, 2, "Fire crits leave a burn that deals extra damage." },
            -- level 51-60
            { "Ignite",                4, 2, "Ignite to 5/5 - Fire Blast and Pyroblast crits burn hard." },
            { "Accelerant",            2, 2, "WoW: Forever: faster Arcane Wrath casts." },
            { "Pyroblast",             1, 2, "Big Fire nuke - cast it when Heating Up makes it fast." },
            { "Improved Fire Blast",   2, 2, "Fire Blast every 6 sec - each one adds a Heating Up stack." },
            { "Heating Up",            1, 2, "Fire Blast and Fire crits stack up to a 1.5 sec Pyroblast." },
        },
        notes = {
            "Build Arcane Blast stacks only on targets that live long enough - each stack raises its mana cost.",
            "Line up Arcane Power, Presence of Mind and Arcane Wrath inside the same Arcane Blast window.",
            "Fire Blast on cooldown; at 3 Heating Up stacks cast the fast Pyroblast.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_1
    },
    {
        key = "arcane_dps_pvp", name = "Arcane PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (Mage class guide, Arcane PvP build) · checked against talentsforever.com pick rates · simulated",
        -- kept (cross-check): Wowhead's Arcane PvP build (18 Nov 2026) is a 32/19/0 Arcane/Fire "Pyro PoM
        -- Pyro" burst build (Impact stuns, Heating Up, Pyroblast). This one stays the Arcane/Frost control
        -- build (Frost Nova roots, Permafrost, Ice Lance) - the shape most Arcane PvP builds on
        -- talentsforever.com take (31/0/20 is the top PvP-tagged Arcane build); the Pyroblast burst
        -- style is covered by Fire PvP
        -- adjusted: Frostbite 3 -> Arcane Meditation 3 (an Arcane caster chills too
        -- rarely for Frostbite to proc; Ice Lance still shatters Frost Nova roots)
        points = {
            -- level 10-20
            { "Improved Channeling",   5, 1, "Arcane casts get pushed back less when you are hit." },
            { "Arcane Concentration",  5, 1, "Chance for your next damage spell to cost no mana." },
            { "Arcane Impact",         1, 1, "More critical strikes with Arcane spells." },
            -- level 21-30
            { "Arcane Impact",         2, 1, "Arcane Impact to 3/3." },
            { "Arcane Blast",          1, 1, "WoW: Forever talent: fast Arcane nuke that grows stronger with each cast." },
            { "Missile Barrage",       2, 1, "WoW: Forever: Arcane Blast often procs a fast, free Arcane Missiles." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target - stops healers and casters." },
            { "Arcane Wrath",          1, 1, "WoW: Forever talent: hard-hitting Arcane bolt that scales with your maximum mana." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            -- level 31-40
            { "Arcane Mind",           5, 1, "+10% Intellect and much bigger Arcane critical strikes." },
            { "Presence of Mind",      1, 1, "Makes your next spell instant - instant Polymorph or burst." },
            { "Arcane Instability",    3, 1, "+3% spell damage and +3% critical strike chance." },
            { "Arcane Power",          1, 1, "Cooldown: +30% spell damage for 15 seconds - your kill window." },
            -- level 41-50
            { "Arcane Shielding",      2, 1, "Mana Shield costs less mana; Mage Armor gives more resistance." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Frost Warding",         2, 3, "More armor from Frost Armor and a stronger Ice Barrier." },
            { "Permafrost",            3, 3, "Longer, stronger slows - kite melee players." },
            -- level 51-60
            { "Improved Frost Nova",   2, 3, "Shorter Frost Nova cooldown - root more often." },
            { "Ice Lance",             1, 3, "Instant burst on targets rooted by Frost Nova." },
            { "Arcane Meditation",     3, 1, "Keep half your mana regeneration while casting." },
            { "Incineration",          4, 2, "WoW: Forever: more critical strikes on Arcane Blast and Ice Lance." },
        },
        notes = {
            "Open with Presence of Mind and Arcane Power together, behind your team's control.",
            "WoW: Forever change: Ice Lance and Fire Blast share an 8 second cooldown - pick one.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_1
    },
    {
        key = "fire_dps_pvp", name = "Fire PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · close to Wowhead (4 Nov 2026) Fire PvP build · checked against talentsforever.com pick rates · simulated",
        -- adjusted: the preset's Arcane Impact 3 and 3 of Improved Channeling's 5 did
        -- nothing for Fire; the 21 Arcane points now take Arcane Resilience 3/3,
        -- Missile Barrage (Fireball procs), Arcane Meditation and Magic Absorption 1
        -- instead of Arcane Impact and Arcane Shielding
        -- adjusted (cross-check): Burning Soul 3 -> Improved Scorch 3 and Incineration 2 -> Accelerant 2, as
        -- in Wowhead's Fire PvP build (4 Nov 2026): shorter Fireballs leave less time to be interrupted
        -- than pushback protection saves, and Improved Scorch stacks +15% Fire damage over a longer fight
        -- (talentsforever: Accelerant 81%, Improved Scorch 79%, Burning Soul 58% of Fire builds; sim 20.8 -> 24.6)
        -- kept: Blast Wave, Fire Power and Arcane Resilience where Wowhead takes Precision 2, Arcane Geometry 2
        -- and Improved Channeling 5/5 - Blast Wave's slow peels melee, and Wowhead's own text calls its
        -- build a starting point for PvP
        points = {
            -- level 10-20
            { "Incineration",          3, 2, "More critical strikes on Scorch and Fire Blast." },
            { "Accelerant",            2, 2, "Faster Fireball casts - less time to get interrupted." },
            { "Ignite",                5, 2, "Fire crits leave a burn that deals extra damage." },
            { "Pyroblast",             1, 2, "A big hard-hitting nuke." },
            -- level 21-30
            { "Impact",                3, 2, "Fire spells can stun the target." },
            { "Improved Fire Blast",   2, 2, "Faster Fire Blast cooldown and longer range." },
            { "Heating Up",            1, 2, "WoW: Forever talent: Fire crits speed up your next Pyroblast." },
            { "Improved Scorch",       3, 2, "Scorch stacks up to +15% Fire damage taken - for longer fights." },
            { "Critical Mass",         1, 2, "More critical strikes with Fire spells." },
            -- level 31-40
            { "Critical Mass",         2, 2, "Critical Mass to 3/3." },
            { "Blast Wave",            1, 2, "Instant fire wave that slows everything around you." },
            { "Flame Throwing",        2, 2, "Longer range on Fire spells - outrange melee." },
            { "Fire Power",            3, 2, "More Fire damage for each of your burns on the target." },
            { "Accelerant",            1, 2, "Accelerant to 3/5." },
            { "Arcane Resilience",     1, 1, "Extra armor based on your Intellect." },
            -- level 41-50
            { "Arcane Resilience",     2, 1, "Arcane Resilience to 3/3 - armor equal to 75% of your Intellect." },
            { "Improved Channeling",   2, 1, "Free Arcane Missiles procs get pushed back less." },
            { "Arcane Concentration",  5, 1, "Chance for your next damage spell to cost no mana." },
            { "Arcane Subtlety",       1, 1, "Targets resist your spells less often." },
            -- level 51-60
            { "Arcane Subtlety",       1, 1, "Arcane Subtlety to 2/2." },
            { "Missile Barrage",       2, 1, "WoW: Forever: Fireball can proc a fast, free Arcane Missiles." },
            { "Magic Absorption",      1, 1, "+5 to all resistances." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target." },
            { "Arcane Meditation",     3, 1, "Keep half your mana regeneration while casting." },
            { "Presence of Mind",      1, 1, "Makes your next spell instant - an instant Pyroblast." },
        },
        notes = {
            "Use Fire Blast to build Heating Up, then cast the faster Pyroblast.",
            "Keep Blast Wave and other area damage off targets your team has crowd-controlled.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_2
    },
}
