-- =====================================================================
--  Talent Compass - Plans/Druid.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Balance/Feral/Resto), why }
--  Optional per build: stats = { "Agility", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.DRUID = {
    {
        key = "feral_leveling_pve", name = "Feral leveling", mode = "PvE",
        -- written after Blizzard's 2 Nov 2026 druid tree reshuffle; level snapshots
        -- at 10/20/30/40/50/60, spread here one point per level in the page's order
        source = "wowforever.gg · 13 Nov 2026 · Cat-focused (Bear moves swapped)",
        -- Cat-focused: wowforever.gg's leveling build without its Bear moves (Lacerate,
        -- Primal Bite); those points go to Thick Hide and Natural Instinct (+20% crit
        -- damage). Feral Charge (Cat: leap behind, Bear: charge) is an optional pick.
        points = {
            -- level 10-20
            { "Ferocity",            5, 2, "Cheaper Claw, Rake and Shred - more attacks per fight." },
            { "Feral Swiftness",     2, 2, "Faster outdoors in Cat form - quicker questing." },
            { "Furor",               3, 2, "Energy when you shift into Cat form." },
            { "Thick Hide",          1, 2, "More armor in Cat form - take less damage while leveling." },
            -- level 21-30
            { "Shredding Attacks",   3, 2, "Cheaper Shred - your hardest hit from behind." },
            { "Sharpened Claws",     2, 2, "More critical strikes in Cat form." },
            { "Predatory Discipline", 1, 2, "Ferocious Bite keeps its extra energy; leads to Shifting Power." },
            { "Savage Fury",         2, 2, "More damage from Claw, Rake and Shred." },
            { "Thick Hide",          1, 2, "Thick Hide 2/3: even more armor." },
            { "Predatory Strikes",   1, 2, "More attack power in forms, growing with your level." },
            -- level 31-40
            { "Predatory Strikes",   2, 2, "More attack power in forms - the biggest kill-speed boost." },
            { "Leader of the Pack",  1, 2, "+3% critical strike for you and your party." },
            { "Blood Frenzy",        2, 2, "Critical strikes give extra combo points." },
            { "Rend and Tear",       4, 2, "More damage to bleeding targets - keep Rake up." },
            { "Shifting Power",      1, 2, "Capstone for Cat: turns mana into energy, keeps Cat form going." },
            -- level 41-50
            { "Furor",               2, 2, "Furor to 5/5: always get energy when shifting into Cat." },
            { "Natural Instinct",    2, 2, "Critical strikes hit 20% harder." },
            { "Heart of the Wild",   5, 3, "More Strength in Cat form and more Intellect." },
            { "Naturalist",          1, 3, "Faster Healing Touch and more physical damage." },
            -- level 51-60
            { "Naturalist",          4, 3, "Naturalist to 5/5." },
            { "Natural Shapeshifter", 3, 3, "Cheaper shapeshifting - shift more often." },
            { "Reflection",          3, 3, "Keep some mana regeneration while casting." },
        },
        notes = {
            "Made for Cat form. Tanking in Bear form? Pick the Bear tank build instead.",
            "WoW: Forever change: Berserk was removed - don't wait for it.",
        },
        optional = {
            { "Feral Charge", 1, 2, "Cat: leap behind the target for Shred. Bear: charge and interrupt.", instead = "Thick Hide" },
        },
        stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Stamina" },   -- from FLAG DRUID_2
    },
    {
        key = "feral_tank_pve", name = "Bear tank", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Bear tank dungeon preset) · adjusted",
        -- adjusted: the preset's Furor 5/5 (rage only when shifting into Bear) and
        -- Natural Shapeshifter 3/3 (tanks rarely shift) became Blood Frenzy, Natural
        -- Instinct, Rend and Tear 3/5 and Brutal Impact - rage, threat and an interrupt
        points = {
            -- level 10-20
            { "Ferocity",            5, 2, "Cheaper Maul and Swipe - more threat per rage." },
            { "Thick Hide",          3, 2, "More armor in Bear form - take less damage." },
            { "Feral Instinct",      3, 2, "Swipe hits 30% harder - better threat on packs." },
            -- level 21-30
            { "Feral Charge",        1, 2, "Charge in to interrupt casters and pull them to you." },
            { "Savage Fury",         2, 2, "More damage from Maul, Swipe and Claw." },
            { "Sharpened Claws",     2, 2, "More critical strikes - more rage." },
            { "Lacerate",            1, 2, "WoW: Forever talent: a stacking bleed with high threat." },
            { "Predatory Strikes",   3, 2, "More attack power in forms." },
            { "Leader of the Pack",  1, 2, "+3% critical strike for your whole group." },
            -- level 31-40
            { "Shredding Attacks",   3, 2, "Lacerate costs 3 less rage." },
            { "Feral Swiftness",     2, 2, "+4% dodge (and faster Cat form)." },
            { "Natural Reaction",    5, 2, "+5% dodge, and every dodge gives 5 rage." },
            -- level 41-50
            { "Primal Bite",         1, 2, "WoW: Forever talent: Bear capstone - a bite with high threat." },
            { "Rend and Tear",       2, 2, "More damage to bleeding targets - Lacerate is a bleed." },
            { "Blood Frenzy",        2, 2, "Every Bear critical strike gives 5 extra rage." },
            { "Natural Instinct",    2, 2, "Critical strikes hit 20% harder - more threat." },
            { "Heart of the Wild",   3, 3, "+Stamina in Bear form and more Intellect." },
            -- level 51-60
            { "Heart of the Wild",   2, 3, "Heart of the Wild to 5/5 (+20% Stamina in Bear)." },
            { "Naturalist",          5, 3, "+10% damage dealt - more threat." },
            { "Brutal Impact",       2, 2, "Bash comes back 30 sec sooner - interrupt casters more." },
            { "Rend and Tear",       1, 2, "Rend and Tear to 3/5 - more threat on bleeding targets." },
        },
        notes = {
            "WoW: Forever: Heart of the Wild sits in Restoration (row 1); Primal Bite needs Leader of the Pack.",
            "WoW: Forever change: Tiger's Fury and Berserk were removed.",
        },
        optional = {
            { "Furor", 2, 2, "Rage when you shift into Bear - after a heal or on the pull.", instead = "Brutal Impact" },
        },
        stats = { "Hit", "Defense", "Stamina", "Dodge", "Critical Strike", "Agility" },   -- from FLAG DRUID_2_BEAR
    },
    {
        key = "feral_dps_pve", name = "Cat damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Cat DPS raid preset) · adjusted",
        -- adjusted: the preset's Feral Charge point goes to Natural Instinct earlier and
        -- Genesis 1/5 (bleeds are periodic damage); Feral Charge (Cat: leap behind the
        -- target) stays available as an optional pick
        points = {
            -- level 10-20
            { "Ferocity",            5, 2, "Cheaper Claw and Rake - more attacks per fight." },
            { "Feral Swiftness",     2, 2, "Faster Cat form and a bit more dodge." },
            { "Furor",               3, 2, "Keep your energy when you shift back into Cat form." },
            { "Shredding Attacks",   1, 2, "Cheaper Shred." },
            -- level 21-30
            { "Shredding Attacks",   2, 2, "Shredding Attacks to 3/3." },
            { "Sharpened Claws",     2, 2, "More critical strikes in Cat form." },
            { "Savage Fury",         2, 2, "More damage from Claw, Rake and Shred." },
            { "Predatory Strikes",   3, 2, "More attack power in forms." },
            { "Blood Frenzy",        1, 2, "Critical strikes give extra combo points." },
            -- level 31-40
            { "Blood Frenzy",        1, 2, "Blood Frenzy to 2/2." },
            { "Predatory Discipline", 1, 2, "WoW: Forever talent: Ferocious Bite keeps your spare energy." },
            { "Leader of the Pack",  1, 2, "+3% critical strike for your whole group." },
            { "Natural Instinct",    1, 2, "Bigger melee critical strikes." },
            { "Rend and Tear",       5, 2, "+15% damage to bleeding targets." },
            { "Shifting Power",      1, 2, "WoW: Forever talent: Cat capstone - turn mana into 40 energy." },
            -- level 41-50
            { "Natural Instinct",    1, 2, "Natural Instinct to 2/2 (+20% crit damage)." },
            { "Furor",               2, 2, "Furor to 5/5." },
            { "Heart of the Wild",   5, 3, "+10% Strength in Cat form and more Intellect." },
            { "Naturalist",          1, 3, "+2% damage dealt." },
            -- level 51-60
            { "Naturalist",          4, 3, "Naturalist to 5/5 (+10% damage)." },
            { "Natural Shapeshifter", 3, 3, "Cheaper shapeshifting and Shifting Power." },
            { "Reflection",          3, 3, "Keep some mana regeneration while in combat." },
            { "Genesis",             1, 1, "Rake and Rip bleeds deal 2% more damage." },
        },
        notes = {
            "WoW: Forever change: Tiger's Fury was removed - old Classic rotations built on it don't apply.",
            "Shifting Power costs mana, so Natural Shapeshifter and Reflection keep it going longer.",
        },
        optional = {
            { "Feral Charge", 1, 2, "Cat: leap behind the target - get into Shred position fast.", instead = "Genesis" },
        },
        stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Attack Power" },   -- from FLAG DRUID_2
    },
    {
        key = "balance_dps_pve", name = "Balance", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Balance raid preset) · adjusted",
        -- adjusted: Improved Starfire (a stun - raid bosses are immune) became
        -- Genesis 5/5 (more Moonfire and Insect Swarm damage)
        points = {
            -- level 10-20
            { "Starlight Wrath",     5, 1, "Faster Wrath and Starfire casts, cheaper Wrath." },
            { "Moonglow",            3, 1, "Damage spells cost 25% less mana." },
            { "Moon and Stars",      2, 1, "Stronger Moonfire; no pushback on Starfire." },
            { "Nature's Majesty",    1, 1, "More critical strikes with spells." },
            -- level 21-30
            { "Nature's Majesty",    1, 1, "Nature's Majesty to 2/2." },
            { "Nature's Reach",      2, 1, "Longer spell range and +4% spell hit." },
            { "Nature's Splendor",   1, 1, "Moonfire and Insect Swarm last longer." },
            { "Insect Swarm",        1, 1, "A Nature damage over time spell that lowers enemy hit." },
            { "Vengeance",           5, 1, "Much bigger critical strikes with Arcane and Nature spells." },
            -- level 31-40
            { "Genesis",             2, 1, "More damage from Moonfire and Insect Swarm ticks." },
            { "Nature's Grace",      1, 1, "Spell crits make your next cast faster." },
            { "Eclipse",             3, 1, "Wrath crits more and speeds up your next Starfire casts." },
            { "Dreamstate",          3, 1, "Get Innervate's full effect when you cast it on someone else." },
            { "Moonkin Form",        1, 1, "+10% Arcane and Nature damage, more armor, crit aura." },
            -- level 41-50
            { "Dreamstate",          2, 1, "Dreamstate to 5/5." },
            { "Genesis",             3, 1, "Genesis to 5/5 (+10% periodic damage)." },
            { "Heart of the Wild",   5, 3, "+10% Intellect." },
            -- level 51-60
            { "Naturalist",          5, 3, "+10% damage dealt." },
            { "Reflection",          3, 3, "Keep some mana regeneration while casting." },
            -- kept: Subtlety (the sim gives threat no value for a damage build): a raid Moonkin's Starfire
            -- crits pull threat, and no other Restoration talent in rows 1-3 adds damage
            { "Subtlety",            2, 3, "20% less threat from Starfire and Wrath - keep casting without pulling aggro." },
        },
        notes = {
            "WoW: Forever change: Improved Starfire now has 2 ranks; Moonkin Form is the 31-point capstone.",
            "With 5/5 Dreamstate, agree on an Innervate target with your healers - you get its effect too.",
        },
        optional = {
            { "Improved Starfire", 2, 1, "Starfire stuns dungeon trash (raid bosses are immune).", instead = "Subtlety" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG DRUID_1
    },
    {
        key = "resto_heal_pve", name = "Restoration healing", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Restoration raid preset)",
        points = {
            -- level 10-20
            { "Heart of the Wild",   5, 3, "+10% Intellect - a bigger mana pool." },
            { "Naturalist",          5, 3, "Faster Healing Touch and Wild Growth casts." },
            { "Gift of Nature",      1, 3, "Stronger healing spells." },
            -- level 21-30
            { "Gift of Nature",      4, 3, "Gift of Nature to 5/5 (+10% healing)." },
            { "Improved Rejuvenation", 3, 3, "Stronger Rejuvenation." },
            { "Swiftmend",           1, 3, "Instant big heal that uses your own Rejuvenation or Regrowth." },
            { "Bloom",               1, 3, "WoW: Forever talent: an extra heal when your HoTs expire." },
            { "Nature's Swiftness",  1, 3, "Your next Nature spell is instant - an emergency save." },
            -- level 31-40
            { "Living Spirit",       3, 3, "+15% Spirit - more regen and stronger Bloom." },
            { "Reflection",          3, 3, "Keep half your mana regeneration while casting." },
            { "Improved Regrowth",   4, 3, "Regrowth crits much more often." },
            -- level 41-50
            { "Improved Regrowth",   1, 3, "Improved Regrowth to 5/5." },
            { "Wild Growth",         1, 3, "WoW: Forever talent: a heal over time on the whole party." },
            { "Tranquil Spirit",     3, 3, "Cheaper Healing Touch and Tranquility." },
            { "Nature's Focus",      4, 3, "Fewer cast pushbacks when you are hit." },
            { "Genesis",             1, 1, "Stronger heals over time." },
            -- level 51-60
            { "Genesis",             4, 1, "Genesis to 5/5 (+10% periodic healing)." },
            -- kept: Moonglow is the Balance row filler for Nature's Splendor (row 3 needs 10 points);
            -- the other rows 1-2 talents (Starlight Wrath, Moon and Stars, Nature's Reach) don't heal either
            { "Moonglow",            3, 1, "Row filler to reach Nature's Splendor; cheaper solo damage." },
            { "Nature's Majesty",    2, 1, "More critical strikes with spells." },
            { "Nature's Splendor",   1, 1, "Rejuvenation and Regrowth last longer." },
        },
        notes = {
            "WoW: Forever change: Swiftmend only consumes your own Rejuvenation or Regrowth.",
            "WoW: Forever: Wild Growth has a 3 sec cast; Naturalist makes it 2.5 sec, Nature's Swiftness instant.",
        },
        optional = {
            { "Improved Tranquility", 2, 3, "Tranquility far more often, no threat - raid AoE healing.", instead = "Nature's Focus" },
        },
        stats = { "Mana per 5", "Healing Power", "Intellect", "Spirit", "Haste", "Critical Strike" },   -- from FLAG DRUID_3
    },
    {
        key = "feral_dps_pvp", name = "Feral PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Feral PvP preset)",
        points = {
            -- level 10-20
            { "Ferocity",            5, 2, "Cheaper Claw, Rake and Maul." },
            { "Feral Swiftness",     2, 2, "Faster Cat form and +4% dodge." },
            { "Brutal Impact",       2, 2, "Longer Bash and Pounce stuns, shorter Bash cooldown." },
            { "Furor",               2, 2, "Energy or rage when you shift into a form." },
            -- level 21-30
            { "Feral Charge",        1, 2, "Charge in to interrupt and root - close the gap." },
            { "Sharpened Claws",     2, 2, "More critical strikes in forms." },
            { "Savage Fury",         2, 2, "More damage from Claw, Rake, Shred and Maul." },
            { "Predatory Strikes",   3, 2, "More attack power in forms." },
            { "Blood Frenzy",        2, 2, "Critical strikes give extra combo points." },
            -- level 31-40
            { "Predatory Discipline", 1, 2, "WoW: Forever talent: Ferocious Bite keeps your spare energy." },
            { "Leader of the Pack",  1, 2, "+3% critical strike for your group." },
            { "Thick Hide",          3, 2, "More armor in Cat and Bear form." },
            { "Rend and Tear",       5, 2, "+15% damage to bleeding targets." },
            -- level 41-50
            { "Shifting Power",      1, 2, "WoW: Forever talent: turn mana into 40 energy for a burst." },
            { "Natural Instinct",    2, 2, "Bigger melee crits and stronger self-heals." },
            { "Furor",               3, 2, "Furor to 5/5 - shift freely without losing energy." },
            { "Heart of the Wild",   4, 3, "+Strength in Cat, +Stamina in Bear, +Intellect." },
            -- level 51-60
            { "Heart of the Wild",   1, 3, "Heart of the Wild to 5/5." },
            { "Natural Shapeshifter", 3, 3, "Cheaper shapeshifting - break roots and slows often." },
            { "Naturalist",          3, 3, "More damage dealt." },
            { "Reflection",          3, 3, "Keep some mana regeneration in combat." },
        },
        notes = {
            "Shifting form breaks roots and slows; it makes you immune to new disarms but won't remove one.",
        },
        stats = { "Hit", "Agility", "Critical Strike", "Strength", "Haste", "Attack Power" },   -- from FLAG DRUID_2
    },
    {
        key = "balance_dps_pvp", name = "Balance PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        -- adjusted: Heart of the Wild 3 -> Moonglow 3 at levels 51-53: damage spells 25% cheaper is far
        -- more mana than +6% Intellect, and mana is what ends a Moonkin's PvP fight (sim +2.0)
        -- kept: Overgrowth and Improved Starfire (the sim prefers Starlight Wrath 5/5): rooting 3 players
        -- and a 15% Starfire stun are the build's control
        -- adjusted: Gift of Nature 1 -> Starlight Wrath 1 (4/5) at level 60: +2% healing only counts when
        -- you leave Moonkin Form to heal; 0.1 sec off every Wrath and Starfire counts all fight (sim +0.9)
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Balance PvP preset) · adjusted · simulated",
        points = {
            -- level 10-20
            { "Starlight Wrath",     3, 1, "Faster Wrath and Starfire casts." },
            { "Genesis",             2, 1, "Stronger damage and heals over time." },
            { "Moon and Stars",      2, 1, "Stronger Moonfire; no pushback on Starfire." },
            { "Nature's Majesty",    2, 1, "More critical strikes with spells." },
            { "Nature's Reach",      2, 1, "Longer spell range and +4% spell hit." },
            -- level 21-30
            { "Nature's Splendor",   1, 1, "Moonfire, Insect Swarm and HoTs last longer." },
            { "Improved Entangling Roots", 3, 1, "Roots deal more damage and break less often." },
            { "Insect Swarm",        1, 1, "Nature DoT that lowers the target's hit chance." },
            { "Vengeance",           5, 1, "Much bigger critical strikes with Arcane and Nature spells." },
            -- level 31-40
            { "Improved Starfire",   2, 1, "Starfire can stun the target." },
            { "Nature's Grace",      1, 1, "Spell crits make your next cast faster." },
            { "Eclipse",             3, 1, "Wrath crits more and speeds up your next Starfire casts." },
            { "Dreamstate",          3, 1, "Get Innervate's full effect when you cast it on someone else." },
            { "Moonkin Form",        1, 1, "+10% Arcane and Nature damage and much more armor." },
            -- level 41-50
            { "Overgrowth",          2, 1, "Root up to 2 more enemies at once." },
            { "Genesis",             3, 1, "Genesis to 5/5." },
            { "Nature's Focus",      5, 3, "Fewer cast pushbacks when you are hit." },
            -- level 51-60
            { "Moonglow",            3, 1, "Damage spells cost 25% less mana - last the whole fight." },
            { "Reflection",          3, 3, "Keep some mana regeneration while casting." },
            { "Naturalist", 3, 3, "+6% damage on everything you cast." },
            { "Starlight Wrath",     1, 1, "Starlight Wrath to 4/5 - Wrath and Starfire cast a little faster." },
        },
        notes = {
            "No healing in Moonkin Form - shifting out to heal costs mana, so plan it.",
        },
        optional = {
            { "Starlight Wrath", 1, 1, "Starlight Wrath to 5/5 if you rarely Innervate others.", instead = "Dreamstate" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG DRUID_1
    },
    {
        key = "resto_heal_pvp", name = "Restoration PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 26 Nov 2026 (talent calculator Restoration PvP preset) · adjusted",
        -- adjusted: Ferocity 1 (cheaper Maul/Claw - a healer never uses them) was
        -- only row filler; Thick Hide fills the row and the point goes to Gift of Nature
        points = {
            -- level 10-20
            { "Nature's Focus",      5, 3, "Fewer cast pushbacks when you are hit." },
            { "Naturalist",          5, 3, "Faster Healing Touch and Wild Growth casts." },
            { "Gift of Nature",      1, 3, "Stronger healing spells." },
            -- level 21-30
            { "Gift of Nature",      2, 3, "Gift of Nature to 3/5." },
            { "Bloom",               1, 3, "WoW: Forever talent: an extra heal when your HoTs expire." },
            { "Reflection",          1, 3, "Keep some mana regeneration while casting." },
            { "Improved Rejuvenation", 3, 3, "Stronger Rejuvenation." },
            { "Swiftmend",           1, 3, "Instant big heal that uses your own Rejuvenation or Regrowth." },
            { "Reflection",          1, 3, "Reflection to 2/3." },
            { "Nature's Swiftness",  1, 3, "Your next Nature spell is instant - a rescue tool." },
            -- level 31-40
            { "Living Spirit",       3, 3, "+15% Spirit - more regen and stronger Bloom." },
            { "Reflection",          1, 3, "Reflection to 3/3." },
            { "Improved Regrowth",   3, 3, "Regrowth crits more often." },
            { "Heart of the Wild",   2, 3, "More Intellect." },
            { "Wild Growth",         1, 3, "WoW: Forever talent: a heal over time on the whole party." },
            -- level 41-50
            { "Heart of the Wild",   3, 3, "Heart of the Wild to 5/5." },
            { "Natural Shapeshifter", 3, 3, "Cheaper shapeshifting - break roots and slows." },
            { "Furor",               4, 2, "Rage or energy when you shift - Bear form escapes." },
            -- level 51-60
            { "Furor",               1, 2, "Furor to 5/5." },
            { "Feral Swiftness",     2, 2, "Faster Cat form and +4% dodge - run to cover." },
            { "Thick Hide",          1, 2, "More armor in Bear and Cat form." },
            { "Brutal Impact",       2, 2, "Longer Bash stun and a shorter cooldown." },
            { "Feral Charge",        1, 2, "Charge to interrupt a caster from Bear form." },
            { "Thick Hide",          2, 2, "Thick Hide to 3/3." },
            { "Gift of Nature",      1, 3, "Gift of Nature to 4/5 - stronger heals." },
        },
        notes = {
            "Keep Nature's Swiftness for a real rescue, not every heal.",
        },
        stats = { "Mana per 5", "Healing Power", "Intellect", "Spirit", "Haste", "Critical Strike" },   -- from FLAG DRUID_3
    },
}
