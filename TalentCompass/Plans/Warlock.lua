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
        -- started from the wowforever.gg leveling guide (snapshots at 10/20/.../60, one point per level)
        -- adjusted: Master Summoner 2 -> Soul Harvest 2: finishing mobs with Drain Soul
        -- (for shards anyway) then refills mana - less Life Tap and drinking (sim +1.1)
        -- adjusted (cross-check): now Wowhead's Affliction leveling build (11 Nov 2026): 41 Affliction
        -- with Malevolence 5/5 and Soul Siphon 3/3 (we had 0/5 and 2/3 - Icy Veins also maxes both),
        -- Unholy Power + Demonic Energies for the demon that fights with you, Shadow Mastery 42-46,
        -- Wrack 47, Malevolence 48-52 as Wowhead orders them. Two of Wowhead's own flex picks:
        -- Soul Harvest 2/2 instead of Fel Concentration 3/3 (our Drain Soul finish, see above; the third
        -- point goes to Demonic Embrace), and Demonic Embrace instead of Improved Shadow Bolt 3/5.
        -- Improved Voidwalker, Demonic Aegis, Fel Vitality went (survival only). Sim 29.3 -> 30.7
        -- kept: Demonic Embrace over Wowhead's Improved Shadow Bolt 3/5 - a DoT leveler casts few
        -- Shadow Bolts (mostly Nightfall procs), so the debuff is rarely up; the sim's Improved Shadow
        -- Bolt value assumes raid uptime
        source = "Wowhead (11 Nov 2026, Affliction leveling, with its Soul Harvest and Demonic Embrace flex picks) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption that hits harder - cast it on the move." },
            { "Suppression",            3, 1, "Better hit chance and less threat." },
            { "Unholy Power",           3, 2, "Your demon deals more damage - it fights every pull with you." },
            -- level 21-30
            { "Unholy Power",           2, 2, "Unholy Power to 5/5 (+10% demon damage)." },
            { "Demonic Energies",       2, 2, "Your spells heal your demon, so it tanks longer." },
            { "Improved Drains",        3, 1, "Stronger Drain Life and Drain Soul - ready for draining at 30." },
            { "Suppression",            2, 1, "Suppression to 5/5 - fewer resisted DoTs and Fears." },
            { "Amplify Curse",          1, 1, "A 50% stronger Bane of Agony every few pulls." },
            -- level 31-40
            { "Improved Bane of Agony", 2, 1, "Bane of Agony deals more damage." },
            { "Pandemic",               3, 1, "Your DoT and drain crits hit much harder." },
            { "Nightfall",              2, 1, "Corruption and drains can proc an instant Shadow Bolt." },
            { "Siphon Life",            1, 1, "A damage over time spell that heals you." },
            { "Soul Siphon",            2, 1, "Drains and Wrack hit harder for each of your DoTs up." },
            -- level 41-50
            { "Soul Siphon",            1, 1, "Soul Siphon to 3/3 (up to +36%)." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            { "Wrack",                  1, 1, "WoW: Forever talent: a channel that makes your DoTs tick 2x faster." },
            { "Malevolence",            3, 1, "More critical strikes with Shadow spells." },
            -- level 51-60
            { "Malevolence",            2, 1, "Malevolence to 5/5 (+5% Shadow crit)." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Soul Harvest",           2, 1, "Drain Soul kills refill your mana - less Life Tap between pulls." },
            { "Demonic Embrace",        4, 2, "More Stamina - more health for Life Tap." },
        },
        notes = {
            "WoW: Forever change: Wrack is the Affliction capstone - DoTs tick twice as fast while you channel it.",
            "WoW: Forever change: Shadow Mastery now gives up to +10% Shadow damage (was 5%).",
            "Wowhead levels with the Sayaad out from 20; the Voidwalker works too if you prefer a tank.",
        },
        optional = {
            { "Fel Concentration", 2, 1, "Drains rarely pushed back - Wowhead's default pick.", instead = "Soul Harvest" },
        },
        stats = { "Hit", "Spell Power", "Intellect", "Critical Strike", "Mana per 5", "Spirit" },   -- from FLAG WARLOCK_1
    },
    {
        key = "affliction_dps_pve", name = "Affliction damage", mode = "PvE",
        -- guides give only the final 51-point build; order is ours
        -- was the wowforever.gg raid preset (13 Nov 2026) with Ruin for its range points: 38/0/13,
        -- Improved Drains + Bane/Improved Shadow Bolt/Ruin with a Shadow Bolt filler
        -- adjusted (cross-check): now the 35/11/5 Wrack build that Wowhead (11 Nov 2026, "the
        -- strongest") and Icy Veins (16 Nov 2026, "updated for buffed Wrack") both give, talent for
        -- talent, and talentsforever.com's #1/#2 Warlock build. Wrack is the filler and Shadow Bolt is
        -- cast only on instant Nightfall procs, so Bane (cast time) and Ruin do little; Improved Drains
        -- does not touch Wrack (in-game text). Their 18 points buy Demonic Sacrifice (Imp: +15% Shadow,
        -- every spell here is Shadow) and the Demonology path to it. Sim 48.7 -> 47.1: the sim profile
        -- still has Shadow Bolt as a quarter of the damage and values Demonic Sacrifice at a flat 4
        source = "Wowhead (11 Nov 2026) · Icy Veins (16 Nov 2026) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption that hits harder." },
            { "Suppression",            3, 1, "Better hit chance and less threat." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap - Wrack gives none back while you channel." },
            { "Pandemic",               1, 1, "Your DoT and Wrack crits hit much harder." },
            -- level 21-30
            { "Pandemic",               2, 1, "Pandemic to 3/3." },
            { "Improved Bane of Agony", 2, 1, "Bane of Agony deals more damage - your only Bane here." },
            { "Nightfall",              2, 1, "Corruption and Wrack can proc an instant Shadow Bolt." },
            { "Suppression",            2, 1, "Suppression to 5/5 - more hit, less threat." },
            { "Malevolence",            1, 1, "More critical strikes with Shadow spells." },
            { "Siphon Life",            1, 1, "A DoT that heals you - and one of the three Wrack speeds up." },
            -- level 31-40
            { "Soul Siphon",            3, 1, "Wrack hits 12% harder for each of your 3 DoTs up." },
            { "Malevolence",            1, 1, "Malevolence to 2/5." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            { "Wrack",                  1, 1, "WoW: Forever talent: your filler channel - DoTs tick 2x faster." },
            -- level 41-50
            { "Demonic Embrace",        5, 2, "More Stamina - the path to Demonic Sacrifice." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Armor - the path to Demonic Sacrifice." },
            { "Fel Vitality",           3, 2, "+15% mana - the path to Demonic Sacrifice." },
            -- level 51-60
            { "Demonic Sacrifice",      1, 2, "Sacrifice the Imp: +15% Shadow damage, no demon needed." },
            { "Malevolence",            3, 1, "Malevolence to 5/5 (+5% Shadow crit)." },
            { "Amplify Curse",          1, 1, "Makes your next Bane of Agony 50% stronger." },
            { "Improved Shadow Bolt",   5, 3, "Nightfall Shadow Bolt crits make Wrack and DoTs hit harder." },
        },
        notes = {
            "Sacrifice the Imp and play without a demon. Wrack is your filler; cast Shadow Bolt only on Nightfall procs.",
            "Have Corruption, Siphon Life and Bane of Agony up before you channel Wrack - Soul Siphon counts all three.",
            "Wowhead's SM/Ruin build (30/0/21, Shadow Bolt filler, demon out) is behind; for dungeons it adds Shadowburn.",
        },
        optional = {
            { "Fel Concentration", 2, 1, "Once your gear gives 17% hit: Wrack resists pushback.", instead = "Suppression" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_1
    },
    {
        key = "destruction_dps_pve", name = "Destruction damage", mode = "PvE",
        -- guides give only the final 51-point build; order is ours
        -- was the wowforever.gg raid preset (13 Nov 2026): 7/6/38 with Improved Shadow Bolt 5/5
        -- adjusted (cross-check): now Wowhead's Imp raid build (4 Nov 2026), talent for talent. Wowhead
        -- and Icy Veins both fill with Incinerate (Fire) and never cast Shadow Bolt, so Improved Shadow
        -- Bolt 5/5 did nothing; its points go to Improved Corruption, Pandemic and Amplify Curse for the
        -- DoTs, and Improved Imp 3/3 + Demonic Energies so the Imp hits harder and keeps casting.
        -- Destruction core unchanged except Aftermath 3/5 (Wowhead pays for the Imp talents with it).
        -- Sim 63.2 -> 61.4: the sim profile still gives Shadow Bolt 12% of the damage
        source = "Wowhead (4 Nov 2026, Imp raid build) · close to Icy Veins (4 Nov 2026, same Destruction core) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Bane",                   5, 3, "Faster Immolate and Incinerate casts." },
            { "Aftermath",              3, 3, "Immolate hits much harder up front." },
            { "Cataclysm",              2, 3, "Destruction spells cost less mana." },
            { "Ruin",                   1, 3, "Much bigger critical strikes with Destruction spells." },
            -- level 21-30
            { "Ruin",                   4, 3, "Ruin to 5/5." },
            { "Agonizing Flames",       3, 3, "+10% damage on all Destruction spells." },
            { "Conflagrate",            1, 3, "Fire burst on a target that has your Immolate." },
            { "Shadowburn",             1, 3, "Instant Shadow hit; Shadow and Flame turns it into +20% Fire." },
            { "Fire and Brimstone",     1, 3, "Conflagrate crits much more often." },
            -- level 31-40
            { "Fire and Brimstone",     2, 3, "Fire and Brimstone to 3/3." },
            { "Bane of Havoc",          1, 3, "Part of your damage also hits a second, cursed target." },
            { "Cataclysm",              1, 3, "Cataclysm to 3/3 (-10% mana cost)." },
            { "Shadow and Flame",       5, 3, "Conflagrate and Shadowburn give +20% Shadow and Fire damage." },
            { "Incinerate",             1, 3, "Destruction capstone and your filler: a big Fire nuke." },
            -- level 41-50
            { "Suppression",            5, 1, "Better hit chance and less threat." },
            { "Improved Life Tap",      2, 1, "More mana from Life Tap." },
            { "Improved Corruption",    3, 1, "Corruption casts in 0.8 sec and hits harder." },
            -- level 51-60
            { "Pandemic",               3, 1, "Your DoT crits hit much harder." },
            { "Amplify Curse",          1, 1, "Makes your next Bane of Agony 50% stronger." },
            { "Improved Imp",           3, 2, "+30% Imp Firebolt damage." },
            { "Unholy Power",           2, 2, "Your Imp deals 4% more damage." },
            { "Demonic Energies",       1, 2, "Your Imp gets your Life Tap mana - it casts all fight." },
        },
        notes = {
            "WoW: Forever change: Shadow and Flame raises Shadow or Fire damage by 20%, and Conflagrate keeps Immolate.",
            "Incinerate is the filler; cast Conflagrate and Shadowburn on cooldown for the Shadow and Flame bonuses.",
            "Wowhead's top pick keeps the Sayaad out: Unholy Power 4/5 and Aftermath 5/5 instead of the Imp talents.",
        },
        optional = {
            { "Improved Corruption", 2, 1, "Dungeons: instant Corruption, once gear covers your hit.", instead = "Suppression" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_3
    },
    {
        key = "affliction_dps_pvp", name = "Affliction PvP", mode = "PvP",
        -- guides give only the final 51-point build; order is ours
        -- was the wowforever.gg PvP preset (13 Nov 2026): 37/14/0 - the same 31-point drain/Wrack
        -- Affliction core as below, plus Suppression 4, Improved Life Tap and Demonology pet/mana talents
        -- adjusted (cross-check): now Wowhead's drain/Wrack PvP build (11 Nov 2026), talent for talent.
        -- Its 13 Destruction points buy Molten Skin (10% less damage taken - Wowhead: this build
        -- channels a lot and relies on it), Improved Shadow Bolt for Nightfall crits and an instant
        -- Shadowburn finisher, instead of Suppression 4, Improved Life Tap, Fel Vitality, Demonic
        -- Energies and Master Summoner. Wowhead assumes the 4% PvP hit cap from gear (see optional).
        -- Sim 23.9 -> 24.7
        -- kept: Grim Reach over Soul Harvest (which needs a player to die under your Drain Soul):
        -- 20% more range on Fear and DoTs - Wowhead takes it too
        source = "Wowhead (11 Nov 2026, drain/Wrack PvP build) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Improved Corruption",    5, 1, "Instant Corruption - cast it on the move." },
            { "Improved Drains",        3, 1, "Stronger Drain Life and Drain Mana - more healing in fights." },
            { "Grim Reach",             2, 1, "20% longer range on Affliction spells - and on Fear." },
            { "Amplify Curse",          1, 1, "Makes your next curse or Bane stronger." },
            -- level 21-30
            { "Pandemic",               3, 1, "Your damage over time effects crit much harder." },
            { "Fel Concentration",      1, 1, "Drains and Wrack are harder to interrupt." },
            { "Nightfall",              2, 1, "Corruption and drains can proc an instant Shadow Bolt." },
            { "Curse of Exhaustion",    1, 1, "Slows the target by 30% - keep melee off you." },
            { "Fel Concentration",      1, 1, "Fel Concentration to 2/3." },
            { "Malevolence",            1, 1, "More critical strikes with Shadow spells." },
            { "Siphon Life",            1, 1, "A damage over time spell that heals you." },
            -- level 31-40
            { "Soul Siphon",            3, 1, "Drains and Wrack hit harder for each of your DoTs up." },
            { "Fel Concentration",      1, 1, "Fel Concentration to 3/3." },
            { "Shadow Mastery",         5, 1, "+10% Shadow damage." },
            { "Wrack",                  1, 1, "WoW: Forever talent: a channel that makes your DoTs tick 2x faster." },
            -- level 41-50
            { "Demonic Embrace",        5, 2, "+15% Stamina - survive focus fire." },
            { "Demonic Aegis",          2, 2, "Stronger Demon Armor." },
            { "Destructive Reach",      2, 3, "Longer range on Destruction spells." },
            { "Improved Shadow Bolt",   1, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            -- level 51-60
            { "Improved Shadow Bolt",   4, 3, "Improved Shadow Bolt to 5/5 - for your Nightfall procs." },
            { "Molten Skin",            5, 3, "WoW: Forever talent: you take 10% less damage." },
            { "Shadowburn",             1, 3, "Instant Shadow hit - a finisher on the move." },
        },
        notes = {
            "Siphon Life helps, but it won't save you from focus fire - Fear or run first.",
            "Wowhead calls this drain build its weakest PvP pick: it wants good gear and about 4% hit from it.",
            "Wowhead's solo Battleground pick is Shadow Mastery / Soul Link (30/21/0) - less channeling, tankier.",
        },
        optional = {
            { "Suppression", 2, 1, "Until your gear gives 4% hit: fewer resisted Fears and DoTs.", instead = "Improved Shadow Bolt" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_1
    },
    {
        key = "demonology_dps_pve", name = "Demonology damage", mode = "PvE",
        -- guides give only the final 51-point build; order is ours
        -- was the wowforever.gg raid preset (13 Nov 2026): 7/34/10
        -- adjusted (cross-check): now Wowhead's Shadow raid build (4 Nov 2026), talent for talent;
        -- Icy Veins (4 Nov 2026) gives the same build with Improved Corruption 2/5 for Suppression 1/5.
        -- Out: Improved Imp 3/3 (the Imp is sacrificed - it did nothing), Demonic Embrace 2,
        -- Suppression 4 and Improved Life Tap (hit comes from gear). In: Ruin 5/5 and Agonizing Flames
        -- 3/3 (+10% Shadow Bolt damage), Improved Sayaad and Demonic Brand to 3/3. Sim 68.0 -> 73.0
        source = "Wowhead (4 Nov 2026, Shadow raid build) · close to Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
        points = {
            -- level 10-20
            { "Unholy Power",           5, 2, "Your demon deals 10% more damage." },
            { "Fel Vitality",           3, 2, "More health and mana for your demon, +15% mana for you." },
            { "Demonic Energies",       2, 2, "Your damage heals your demon; Life Tap gives it mana." },
            { "Improved Sayaad",        1, 2, "A stronger Sayaad Lash of Pain." },
            -- level 21-30
            { "Improved Sayaad",        2, 2, "Improved Sayaad to 3/3." },
            { "Demonic Sacrifice",      1, 2, "Sacrifice the Imp for +15% Shadow damage." },
            { "Master Summoner",        2, 2, "Faster, cheaper demon summons - the path down the tree." },
            { "Decimation",             2, 2, "WoW: Forever talent: Shadow Bolts deal 6% more below 35% health." },
            { "Demonic Brand",          3, 2, "WoW: Forever talent: Searing Pain brands the target for extra demon damage." },
            -- level 31-40
            { "Soul Link",              1, 2, "You and your demon deal 3% more damage; it takes some of your damage." },
            { "Demonic Knowledge",      3, 2, "WoW: Forever talent: more spell damage for you and your demon while it is out." },
            { "Master Demonologist",    5, 2, "Sayaad out: +10% Shadow damage for you and the Sayaad." },
            { "Demonic Pact",           1, 2, "WoW: Forever talent: keep the Imp's sacrifice buff with the Sayaad out." },
            -- level 41-50
            { "Improved Shadow Bolt",   5, 3, "Shadow Bolt crits make the target take more Shadow damage." },
            { "Bane",                   5, 3, "Faster Shadow Bolt casts - your filler." },
            -- level 51-60
            { "Ruin",                   5, 3, "Much bigger Shadow Bolt critical strikes." },
            { "Agonizing Flames",       3, 3, "+10% damage on all Destruction spells, Shadow Bolt included." },
            { "Suppression",            1, 1, "Better hit chance and less threat." },
            { "Improved Corruption",    1, 1, "Corruption casts close to the global cooldown." },
        },
        notes = {
            "Sacrifice the Imp (+15% Shadow), then summon the Sayaad: Demonic Pact keeps the buff, Master Demonologist adds +10% Shadow.",
            "WoW: Forever change: Demonic Sacrifice and Master Demonologist pair opposite schools so Demonic Pact can stack them.",
            "Wowhead's Fire version (Imp out, Sayaad sacrificed; Improved Imp and Aftermath) is ahead on long fights and AoE.",
        },
        optional = {
            { "Improved Life Tap", 1, 1, "Once your gear gives 17% hit (Wowhead).", instead = "Suppression" },
        },
        stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG WARLOCK_2
    },
    {
        key = "demonology_dps_pvp", name = "Demonology PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        -- adjusted: the preset's Grim Reach 2/2 (range) became Decimation 2/2 (execute Soul Fire) - sim +1.7
        -- kept (cross-check): Wowhead (4 Nov 2026) has three Demonology PvP builds; its Soul Link /
        -- Shadowburn one (7/33/11) shares our 29-point Demonology core (Soul Link, Demonic Pact, Improved
        -- Felhunter, Master Demonologist, Demonic Knowledge 3/3). It spends the other 17 on Improved
        -- Voidwalker, Grim Reach, Bane, Molten Skin and Shadowburn and assumes 4% hit from gear; ours
        -- keeps Improved Sayaad (longer Seduction), Unholy Power, Decimation and Suppression 3/5 for hit.
        -- Neither is clearly ahead (sim 26.8 ours vs 26.0), so ours stays
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Demonology PvP preset) · adjusted · close to Wowhead (4 Nov 2026, Soul Link / Shadowburn PvP, same Demonology core) · checked against talentsforever.com pick rates · simulated",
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
        -- kept (cross-check): our 40 Destruction points minus Molten Skin are exactly Wowhead's deep
        -- Destruction PvP build (4 Nov 2026, 0/16/35). Wowhead spends the other 9 on Fel Vitality,
        -- Demonic Energies, Demonic Sacrifice, Master Summoner and Fel Domination (fast resummon for a
        -- crowd-control demon); ours takes Molten Skin 5/5 (10% less damage taken - Wowhead's Soul Link /
        -- Conflagrate PvP build takes it too), Improved Life Tap and Suppression 2/5. Sim 31.9 ours vs 31.1
        source = "wowforever.gg · 13 Nov 2026 (talent calculator Destruction PvP preset) · close to Wowhead (4 Nov 2026, deep Destruction PvP, same Destruction core) · checked against talentsforever.com pick rates · simulated",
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
