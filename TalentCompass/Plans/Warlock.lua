-- =====================================================================
--  Talent Compass - Plans/Warlock.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Affliction/Demonology/Destruction), why }
--  Optional per build: stats = { "Intellect", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.WARLOCK = {
    {
        key = "affliction_leveling_pve", name = "Affliction leveling", mode = "PvE",
        -- the guide gives snapshots at 10/20/30/40/50/60; spread here one point
        -- per level, keeping each snapshot's talents inside its 10-level window
        -- adjusted: Master Summoner 2 -> Soul Harvest 2 at levels 59-60: finishing mobs with Drain Soul
        -- (for shards anyway) then refills mana - less Life Tap and drinking; a faster resummon only
        -- matters after the Voidwalker dies (sim +1.1)
        -- kept: Unholy Power and Improved Voidwalker over Improved Shadow Bolt - a DoT leveler casts few
        -- Shadow Bolts at ~10% crit, so the debuff is rarely up; the sim's Improved Shadow Bolt value
        -- assumes raid uptime. The Voidwalker tanks every pull, so its damage and toughness count
        source = "wowforever.gg · 13 Nov 2026 (Affliction leveling guide 1-60) · adjusted · simulated",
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
            { "Unholy Power",           5, 2, "Your Voidwalker deals 10% more damage - it fights every pull with you." },
            -- level 51-60
            { "Improved Voidwalker",    3, 2, "A tougher Voidwalker that holds threat better - fewer mobs reach you." },
            { "Fel Vitality",           3, 2, "More health and mana for your demon, more mana for you." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Skin and Demon Armor." },
            { "Soul Harvest",           2, 1, "Drain Soul kills refill your mana - less Life Tap between pulls." },
        },
        notes = {
            "WoW: Forever change: Wrack is the Affliction capstone - DoTs tick twice as fast while you channel it.",
            "WoW: Forever change: Shadow Mastery now gives up to +10% Shadow damage (was 5%).",
        },
        optional = {
            { "Master Summoner", 2, 2, "Faster, cheaper demon summons - if your Voidwalker dies often.", instead = "Soul Harvest" },
        },
        stats = { "Hit", "Spell Power", "Intellect", "Critical Strike", "Mana per 5", "Spirit" },   -- from FLAG WARLOCK_1
    },
    {
        key = "affliction_dps_pve", name = "Affliction damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Affliction raid preset) · adjusted",
        -- adjusted: the preset's last point was Destructive Reach (range only);
        -- Ruin 1/5 gives bigger Shadow Bolt crits for the same point
        -- adjusted again: Grim Reach 2 (range only) -> Ruin 3/5; Bane starts 2 levels sooner. The sim
        -- prefers Soul Harvest (+1.2) but values its mana as if every pull ended in a Drain Soul kill -
        -- on a boss it procs once; Ruin works on every Shadow Bolt crit (sim 48.3 -> 48.7)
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
            { "Bane",                   3, 3, "Faster Shadow Bolt casts." },
            -- level 51-60
            { "Bane",                   2, 3, "Bane to 5/5." },
            { "Improved Shadow Bolt",   5, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            { "Ruin",                   3, 3, "Bigger Shadow Bolt critical strikes - Shadow Bolt is a quarter of your damage." },
        },
        notes = {
            "Dungeon preset takes Soul Harvest and Shadowburn; the raid preset's Grim Reach points are Ruin here.",
        },
        optional = {
            { "Fel Concentration", 2, 1, "Drains and Wrack resist pushback from raid damage.", instead = "Ruin" },
            { "Soul Harvest", 2, 1, "Dungeons and trash: Drain Soul kills refill your mana.", instead = "Ruin" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_1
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
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_3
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
            -- kept: Grim Reach and Master Summoner over Soul Harvest (which needs a player to die under
            -- your Drain Soul): 20% more range on Fear and DoTs, and a 4 sec faster Felhunter after it dies
            { "Grim Reach",             2, 1, "20% longer range on Affliction spells - and on Fear." },
            { "Demonic Embrace",        4, 2, "More Stamina - survive focus fire." },
            -- level 51-60
            { "Demonic Embrace",        1, 2, "Demonic Embrace to 5/5 (+15% Stamina)." },
            { "Fel Vitality",           3, 2, "A tougher demon and more mana for you." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Armor." },
            { "Demonic Energies",       2, 2, "Your damage heals your demon; Life Tap gives it mana." },
            { "Master Summoner",        2, 2, "Demon summons 4 sec faster and 40% cheaper - your Felhunter is back mid-fight." },
        },
        notes = {
            "Siphon Life helps, but it won't save you from focus fire - Fear or run first.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_1
    },
    {
        key = "demonology_dps_pve", name = "Demonology damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Demonology raid preset) · simulated",
        points = {
            -- level 10-20
            { "Unholy Power",           5, 2, "Your demon deals 10% more damage." },
            { "Improved Imp",           3, 2, "A stronger Imp Firebolt and Fire Shield while you level." },
            { "Demonic Embrace",        2, 2, "More Stamina - more health for Life Tap." },
            { "Fel Vitality",           1, 2, "More health and mana for your demon, more mana for you." },
            -- level 21-30
            { "Fel Vitality",           2, 2, "Fel Vitality to 3/3 (+15% mana)." },
            { "Demonic Energies",       2, 2, "Your damage heals your demon; Life Tap gives it mana." },
            { "Demonic Sacrifice",      1, 2, "Sacrifice the Imp for +15% Shadow damage." },
            { "Master Summoner",        2, 2, "Faster, cheaper demon summons." },
            { "Improved Sayaad",        2, 2, "A stronger Succubus Lash of Pain." },
            -- level 31-40
            { "Decimation",             2, 2, "WoW: Forever talent: fast, free Soul Fire on targets below 35% health." },
            { "Demonic Brand",          2, 2, "WoW: Forever talent: Searing Pain brands the target for extra demon damage." },
            { "Soul Link",              1, 2, "You and your demon deal 3% more damage; it takes some of your damage." },
            { "Demonic Knowledge",      3, 2, "WoW: Forever talent: more spell damage for you and your demon while it is out." },
            -- level 41-50
            { "Master Demonologist",    5, 2, "Succubus out: +10% Shadow damage for you and the Succubus." },
            { "Demonic Pact",           1, 2, "WoW: Forever talent: keep the Imp's sacrifice buff with the Succubus out." },
            { "Suppression",            4, 1, "Better hit chance and less threat." },
            -- level 51-60
            { "Suppression",            1, 1, "Suppression to 5/5." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Improved Shadow Bolt",   5, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            { "Bane",                   5, 3, "Faster Shadow Bolt casts." },
        },
        notes = {
            "Sacrifice the Imp (+15% Shadow), then summon the Succubus: Demonic Pact keeps the buff, Master Demonologist adds +10% Shadow.",
            "WoW: Forever change: Demonic Sacrifice and Master Demonologist pair opposite schools so Demonic Pact can stack them.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_2
    },
    {
        key = "demonology_dps_pvp", name = "Demonology PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        -- adjusted: the preset's Grim Reach 2/2 (range) became Decimation 2/2 (execute Soul Fire) - sim +1.7
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Demonology PvP preset) · adjusted · simulated",
        points = {
            -- level 10-20
            { "Demonic Embrace",        5, 2, "+15% Stamina - survive focus fire." },
            { "Unholy Power",           5, 2, "Your demon deals 10% more damage." },
            { "Demonic Aegis",          1, 2, "Stronger Demon Skin and Demon Armor." },
            -- level 21-30
            { "Demonic Aegis",          1, 2, "Demonic Aegis to 2/2." },
            { "Fel Vitality",           3, 2, "A tougher demon and more mana for you." },
            { "Demonic Sacrifice",      1, 2, "Sacrifice a demon for a long buff." },
            { "Improved Sayaad",        3, 2, "Longer Seduction and a stronger Succubus." },
            { "Master Summoner",        2, 2, "Faster, cheaper demon summons - resummon fast." },
            -- level 31-40
            { "Fel Domination",         1, 2, "An almost instant resummon when your demon dies." },
            { "Improved Felhunter",     3, 2, "WoW: Forever talent: Spell Lock comes back 6 sec sooner." },
            { "Soul Link",              1, 2, "Your demon takes 30% of the damage you take." },
            { "Demonic Knowledge",      3, 2, "WoW: Forever talent: more spell damage for you and your demon while it is out." },
            { "Master Demonologist",    2, 2, "Felhunter out: you take less magic damage." },
            -- level 41-50
            { "Master Demonologist",    3, 2, "Master Demonologist to 5/5." },
            { "Demonic Energies",       2, 2, "Your damage heals your demon; Life Tap gives it mana." },
            { "Demonic Pact",           1, 2, "WoW: Forever talent: keep the sacrifice buff with another demon out." },
            { "Improved Corruption",    4, 1, "Faster Corruption that hits harder." },
            -- level 51-60
            { "Improved Corruption",    1, 1, "Instant Corruption - cast it on the move." },
            { "Suppression",            3, 1, "Better hit chance - fewer resisted spells." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Improved Drains",        2, 1, "Stronger Drain Life - more healing in fights." },
            { "Decimation",             2, 2, "WoW: Forever talent: fast, free Soul Fire to finish a target below 35% health." },
        },
        notes = {
            "Sacrifice the Imp for +15% Shadow, then fight with the Felhunter (Spell Lock) or the Succubus (Seduction).",
            "Soul Link and Master Demonologist make you hard to kill while your demon lives - keep it alive with Health Funnel.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_2
    },
    {
        key = "destruction_dps_pvp", name = "Destruction PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Destruction PvP preset) · simulated",
        points = {
            -- level 10-20
            { "Bane",                   5, 3, "Faster Shadow Bolt, Immolate and Incinerate casts." },
            { "Aftermath",              5, 3, "Immolate hits harder up front; Conflagrate dazes." },
            { "Ruin",                   1, 3, "Much bigger critical strikes with Destruction spells." },
            -- level 21-30
            { "Ruin",                   4, 3, "Ruin to 5/5." },
            { "Shadowburn",             1, 3, "Instant Shadow hit - a finisher on the move." },
            { "Conflagrate",            1, 3, "Instant Fire burst on a target that has your Immolate." },
            { "Agonizing Flames",       3, 3, "+10% damage on all Destruction spells." },
            { "Bane of Havoc",          1, 3, "Part of your damage also hits a second, cursed target." },
            -- level 31-40
            { "Fire and Brimstone",     3, 3, "Conflagrate crits much more often." },
            { "Molten Skin",            5, 3, "WoW: Forever talent: you take 10% less damage." },
            { "Shadow and Flame",       2, 3, "WoW: Forever talent: Conflagrate and Shadowburn raise your Shadow and Fire damage." },
            -- level 41-50
            { "Shadow and Flame",       3, 3, "Shadow and Flame to 5/5 - Conflagrate keeps Immolate." },
            { "Intensity",              3, 3, "Destruction spells are harder to interrupt with damage." },
            { "Incinerate",             1, 3, "WoW: Forever talent: a big Fire nuke, stronger with Immolate." },
            { "Destructive Reach",      2, 3, "Longer range - cast from further away." },
            { "Demonic Embrace",        1, 2, "More Stamina - survive focus fire." },
            -- level 51-60
            { "Demonic Embrace",        4, 2, "Demonic Embrace to 5/5 (+15% Stamina)." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Armor." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Suppression",            2, 1, "Better hit chance - fewer resisted spells." },
        },
        notes = {
            "Immolate, Conflagrate, Shadowburn: Shadow and Flame keeps Immolate and refunds the Soul Shard, so the burst repeats.",
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_3
    },
}
