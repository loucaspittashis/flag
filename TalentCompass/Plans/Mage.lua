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
        source = "wowforever.gg · 3 Nov 2026 (Frost leveling guide 1-60) · adjusted · simulated",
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
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Frost raid preset) · adjusted · simulated",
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
            { "Incineration",          4, 2, "More critical strikes on Ice Lance and Fire Blast." },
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
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Fire raid preset) · simulated",
        points = {
            -- level 10-20
            { "Incineration",          5, 2, "More critical strikes on Scorch and Fire Blast." },
            { "Ignite",                5, 2, "Fire crits leave a burn that deals extra damage." },
            { "Pyroblast",             1, 2, "A big hard-hitting opener." },
            -- level 21-30
            { "Burning Soul",          3, 2, "Less cast pushback and less threat on Fire spells." },
            { "Accelerant",            2, 2, "Faster Fireball casts." },
            { "Heating Up",            1, 2, "Fire spell procs that set up your next Pyroblast." },
            { "Improved Scorch",       3, 2, "Scorch makes the target take more Fire damage." },
            { "Critical Mass",         1, 2, "More critical strikes with Fire spells." },
            -- level 31-40
            { "Critical Mass",         2, 2, "Critical Mass to 3/3." },
            { "Master of Elements",    3, 2, "Spell crits refund part of their mana cost." },
            { "Fire Power",            3, 2, "More Fire damage for each of your burns on the target." },
            { "Accelerant",            1, 2, "Accelerant to 3/5." },
            { "Combustion",            1, 2, "Cooldown that stacks Fire critical strike chance." },
            -- level 41-50
            { "Accelerant",            2, 2, "Accelerant to 5/5." },
            -- kept: Flame Throwing - +6 yards lets you stand out of boss and cleave range without losing
            -- casts; every Fire talent left in reach is a stun, AoE or ward (the sim sees no range value)
            { "Flame Throwing",        2, 2, "+6 yd Fire spell range - keep casting from outside boss AoE." },
            { "Improved Fire Blast",   1, 2, "Faster Fire Blast cooldown." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            -- kept: Improved Channeling is the Arcane row-1 filler for Arcane Concentration and Missile
            -- Barrage; the other row-1 talents (Wand Specialization, Arcane Resilience) do even less
            { "Improved Channeling",   2, 1, "Row filler; Missile Barrage's free Arcane Missiles aren't pushed back." },
            -- level 51-60
            { "Improved Channeling",   3, 1, "Improved Channeling to 5/5 - opens Arcane Concentration." },
            { "Missile Barrage",       2, 1, "WoW: Forever: free fast Arcane Missiles procs." },
            { "Arcane Concentration",  5, 1, "Chance for your next spell to cost no mana." },
        },
        notes = {
            "Fire is mana hungry and threat heavy - watch the threat meter on early pulls.",
            "WoW: Forever change: Fire Blast shares an 8 second cooldown with Ice Lance.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_2
    },
    {
        key = "frost_dps_pvp", name = "Frost PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Frost PvP preset) · adjusted",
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
        source = "wowforever.gg · 13 Nov 2026 (Mage class guide, Arcane raid build) · simulated",
        -- adjusted: the preset's Magic Absorption 2 and Arcane Geometry 2 do nothing
        -- for raid damage; those 4 points go to Improved Fire Blast and Ignite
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
            { "Incineration",          5, 2, "WoW: Forever: also adds critical strike chance to Arcane Blast." },
            { "Accelerant",            1, 2, "WoW: Forever: faster Arcane Wrath casts." },
            -- level 51-60
            { "Accelerant",            4, 2, "Accelerant to 5/5." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target." },
            { "Improved Fire Blast",   2, 2, "Fire Blast more often - instant damage while moving." },
            { "Ignite",                2, 2, "Fire Blast crits leave a burn that deals extra damage." },
        },
        notes = {
            "Build Arcane Blast stacks only on targets that live long enough - each stack raises its mana cost.",
            "Line up Arcane Power, Presence of Mind and Arcane Wrath inside the same Arcane Blast window.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG MAGE_1
    },
    {
        key = "arcane_dps_pvp", name = "Arcane PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (Mage class guide, Arcane PvP build) · simulated",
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
        source = "wowforever.gg · 13 Nov 2026 (Mage class guide, Fire PvP build) · simulated",
        -- adjusted: the preset's Arcane Impact 3 and 3 of Improved Channeling's 5 did
        -- nothing for Fire; the 21 Arcane points now take Arcane Resilience 3/3,
        -- Missile Barrage (Fireball procs), Arcane Meditation and Magic Absorption 1
        -- instead of Arcane Impact and Arcane Shielding
        points = {
            -- level 10-20
            { "Incineration",          5, 2, "More critical strikes on Scorch and Fire Blast." },
            { "Ignite",                5, 2, "Fire crits leave a burn that deals extra damage." },
            { "Impact",                1, 2, "Fire spells can stun the target." },
            -- level 21-30
            { "Impact",                2, 2, "Impact to 3/3 - more stuns." },
            { "Burning Soul",          3, 2, "Fire casts get pushed back much less when you are hit." },
            { "Pyroblast",             1, 2, "A big hard-hitting nuke." },
            { "Heating Up",            1, 2, "WoW: Forever talent: Fire crits speed up your next Pyroblast." },
            { "Improved Fire Blast",   2, 2, "Faster Fire Blast cooldown and longer range." },
            { "Critical Mass",         1, 2, "More critical strikes with Fire spells." },
            -- level 31-40
            { "Critical Mass",         2, 2, "Critical Mass to 3/3." },
            { "Blast Wave",            1, 2, "Instant fire wave that slows everything around you." },
            { "Flame Throwing",        2, 2, "Longer range on Fire spells - outrange melee." },
            { "Fire Power",            3, 2, "More Fire damage for each of your burns on the target." },
            { "Accelerant",            1, 2, "Faster Fireball casts." },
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
