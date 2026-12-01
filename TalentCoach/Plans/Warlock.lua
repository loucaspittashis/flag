-- =====================================================================
--  Talent Coach - Plans/Warlock.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Affliction/Demonology/Destruction), why }
--  Optional per build: rotation = { lines }, stats = { "Intellect", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.WARLOCK = {
    {
        key = "affliction_leveling_pve", name = "Affliction leveling", mode = "PvE",
        -- the guide gives snapshots at 10/20/30/40/50/60; spread here one point
        -- per level, keeping each snapshot's talents inside its 10-level window
        source = "wowforever.gg · 13 Nov 2026 (Affliction leveling guide 1-60)",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption that hits harder - cast it on the move." },
            { "Improved Drains",        3, 1, "Stronger Drain Life and Drain Soul." },
            { "Suppression",            2, 1, "Better hit chance and less threat." },
            { "Fel Concentration",      1, 1, "Drains and Wrack are harder to interrupt." },
            -- level 21-30
            { "Fel Concentration",      2, 1, "Fel Concentration to 3/3." },
            { "Improved Bane of Agony", 2, 1, "Bane of Agony deals more damage." },
            { "Nightfall",              2, 1, "Corruption and drains can proc an instant Shadow Bolt." },
            { "Pandemic",               3, 1, "Your damage over time effects crit much harder." },
            { "Siphon Life",            1, 1, "A damage over time spell that heals you." },
            -- level 31-40
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Soul Siphon",            2, 1, "Drains and Wrack hit harder for each of your DoTs up." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            { "Wrack",                  1, 1, "WoW: Forever talent: a channel that makes your DoTs tick 2x faster." },
            -- level 41-50
            { "Demonic Embrace",        5, 2, "+15% Stamina - more health for Life Tap." },
            { "Unholy Power",           5, 2, "Your demon deals 10% more damage." },
            -- level 51-60
            { "Improved Voidwalker",    3, 2, "A tougher Voidwalker that holds threat better." },
            { "Fel Vitality",           3, 2, "More health and mana for your demon, more mana for you." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Skin and Demon Armor." },
            { "Master Summoner",        2, 2, "Faster, cheaper demon summons." },
        },
        notes = {
            "WoW: Forever change: Wrack is the Affliction capstone - DoTs tick twice as fast while you channel it.",
            "WoW: Forever change: Shadow Mastery now gives up to +10% Shadow damage (was 5%).",
        },
        rotation = {
            "Send your demon in first so it holds threat.",
            "Corruption, Bane of Agony and Siphon Life on the target.",
            "Channel Wrack while all three DoTs are up, then Drain Life or Shadow Bolt.",
            "Use Nightfall procs (instant Shadow Bolt) right away.",
            "Life Tap only with health to spare, and Drain Life it back.",
        },
        stats = { "Stamina", "Spell Power", "Intellect", "Spirit", "Hit" },
    },
    {
        key = "affliction_dps_pve", name = "Affliction damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Affliction raid preset)",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption that hits harder." },
            { "Improved Drains",        3, 1, "Stronger Drain Life and Drain Soul." },
            { "Suppression",            2, 1, "Better hit chance and less threat." },
            { "Improved Bane of Agony", 1, 1, "Bane of Agony deals more damage." },
            -- level 21-30
            { "Improved Bane of Agony", 1, 1, "Improved Bane of Agony to 2/2." },
            { "Pandemic",               3, 1, "Your damage over time effects crit much harder." },
            { "Nightfall",              2, 1, "Corruption and drains can proc an instant Shadow Bolt." },
            { "Malevolence",            3, 1, "More critical strikes with Shadow spells." },
            { "Siphon Life",            1, 1, "A damage over time spell that heals you." },
            -- level 31-40
            { "Soul Siphon",            3, 1, "Drains and Wrack hit harder for each of your DoTs up." },
            { "Malevolence",            2, 1, "Malevolence to 5/5." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            -- level 41-50
            { "Wrack",                  1, 1, "WoW: Forever talent: a channel that makes your DoTs tick 2x faster." },
            { "Amplify Curse",          1, 1, "Makes your next Bane of Agony 50% stronger." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Suppression",            3, 1, "Suppression to 5/5 - more hit, less threat." },
            { "Grim Reach",             2, 1, "Longer range on Affliction spells." },
            { "Bane",                   1, 3, "Faster Shadow Bolt casts." },
            -- level 51-60
            { "Bane",                   4, 3, "Bane to 5/5." },
            { "Improved Shadow Bolt",   5, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            { "Destructive Reach",      1, 3, "Longer range on Destruction spells." },
        },
        notes = {
            "Dungeon preset swaps Grim Reach and Destructive Reach for Soul Harvest and Shadowburn.",
        },
        rotation = {
            "Corruption, Bane of Agony and Siphon Life on the boss; add a support Curse.",
            "Channel Wrack while all three DoTs are up - don't refresh them early.",
            "Fill with Shadow Bolt; spend Nightfall procs at once.",
            "Life Tap when mana runs low and the healers are comfortable.",
        },
        stats = { "Spell Power", "Hit", "Critical Strike", "Intellect", "Stamina" },
    },
    {
        key = "destruction_dps_pve", name = "Destruction damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Destruction raid preset)",
        points = {
            -- level 10-20
            { "Improved Shadow Bolt",   5, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            { "Bane",                   5, 3, "Faster Shadow Bolt and Immolate casts." },
            { "Ruin",                   1, 3, "Much bigger critical strikes with Destruction spells." },
            -- level 21-30
            { "Ruin",                   4, 3, "Ruin to 5/5." },
            { "Cataclysm",              3, 3, "Destruction spells cost 10% less mana." },
            { "Conflagrate",            1, 3, "Fire burst on a target that has your Immolate." },
            { "Agonizing Flames",       2, 3, "+10% damage on all Destruction spells." },
            -- level 31-40
            { "Agonizing Flames",       1, 3, "Agonizing Flames to 3/3." },
            { "Bane of Havoc",          1, 3, "Part of your damage also hits a second, cursed target." },
            { "Fire and Brimstone",     3, 3, "Conflagrate crits much more often." },
            { "Shadow and Flame",       5, 3, "Conflagrate gives +20% Shadow damage and keeps Immolate up." },
            -- level 41-50
            { "Incinerate",             1, 3, "Destruction capstone: a big Fire nuke, stronger with Immolate." },
            { "Shadowburn",             1, 3, "Instant Shadow hit; Shadow and Flame turns it into +20% Fire." },
            { "Aftermath",              5, 3, "Immolate hits much harder up front." },
            { "Suppression",            3, 1, "Better hit chance and less threat." },
            -- level 51-60
            { "Suppression",            2, 1, "Suppression to 5/5." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Unholy Power",           5, 2, "Your demon deals 10% more damage." },
            { "Improved Imp",           1, 2, "A stronger Imp Firebolt and Fire Shield." },
        },
        notes = {
            "WoW: Forever change: Shadow and Flame raises Shadow or Fire damage by 20%, and Conflagrate keeps Immolate.",
        },
        rotation = {
            "Immolate the target and keep it up.",
            "Conflagrate on cooldown - it no longer eats Immolate and gives +20% Shadow damage.",
            "Shadowburn for the +20% Fire damage buff when you have shards.",
            "Fill with Shadow Bolt or Incinerate, matching the school you have buffed.",
            "Bane of Havoc on a second target when there is one.",
        },
        stats = { "Spell Power", "Hit", "Critical Strike", "Intellect", "Stamina" },
    },
    {
        key = "affliction_dps_pvp", name = "Affliction PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Affliction PvP preset)",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption - cast it on the move." },
            { "Improved Drains",        3, 1, "Stronger Drain Life - more healing in fights." },
            { "Suppression",            2, 1, "Better hit chance - fewer resisted spells." },
            { "Amplify Curse",          1, 1, "Makes your next curse or Bane stronger." },
            -- level 21-30
            { "Pandemic",               3, 1, "Your damage over time effects crit much harder." },
            { "Fel Concentration",      1, 1, "Drains and Wrack are harder to interrupt." },
            { "Nightfall",              2, 1, "Corruption and drains can proc an instant Shadow Bolt." },
            { "Curse of Exhaustion",    1, 1, "Slows the target by 30% - keep melee off you." },
            { "Malevolence",            1, 1, "More critical strikes with Shadow spells." },
            { "Fel Concentration",      1, 1, "Fel Concentration to 2/3." },
            { "Siphon Life",            1, 1, "A damage over time spell that heals you." },
            -- level 31-40
            { "Soul Siphon",            3, 1, "Drains and Wrack hit harder for each of your DoTs up." },
            { "Fel Concentration",      1, 1, "Fel Concentration to 3/3." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            { "Wrack",                  1, 1, "WoW: Forever talent: a channel that makes your DoTs tick 2x faster." },
            -- level 41-50
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Suppression",            2, 1, "Suppression to 4/5." },
            { "Grim Reach",             2, 1, "Longer range on Affliction spells - and on Fear." },
            { "Demonic Embrace",        4, 2, "More Stamina - survive focus fire." },
            -- level 51-60
            { "Demonic Embrace",        1, 2, "Demonic Embrace to 5/5 (+15% Stamina)." },
            { "Fel Vitality",           3, 2, "A tougher demon and more mana for you." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Armor." },
            { "Demonic Energies",       2, 2, "Your damage heals your demon; Life Tap gives it mana." },
            { "Master Summoner",        2, 2, "Faster, cheaper demon summons - resummon fast." },
        },
        notes = {
            "Siphon Life helps, but it won't save you from focus fire - Fear or run first.",
        },
        rotation = {
            "Curse of Exhaustion on melee, then Corruption, Bane of Agony and Siphon Life.",
            "Fear one enemy, keep DoTs rolling on everyone you can reach.",
            "Channel Wrack on your kill target when all three DoTs are up.",
            "Drain Life to stay alive; instant Shadow Bolt on Nightfall procs.",
        },
        stats = { "Stamina", "Spell Power", "Hit", "Intellect", "Critical Strike" },
    },
}
