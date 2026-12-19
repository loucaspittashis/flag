-- =====================================================================
--  Talent Compass - Plans/Warrior.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Arms/Fury/Protection), why }
--  Optional per build: stats = { "Strength", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.WARRIOR = {
        {
            key = "arms_leveling_pve", name = "Arms leveling", mode = "PvE",
            -- wowforever.gg gives snapshots at 10/20/30/40/50/60 plus core-talent levels
            -- (Spearing Strike 25, Anger Management 26, Sweeping Strikes 30, Mortal Strike 40,
            -- Piercing Howl 54); spread here one point per level in the page's order
            -- adjusted: Blood Craze 3 -> Weaponmaster 3 (Blood Craze only heals 3% over 6 sec after a
            -- crit or a 20% hit, which questing mobs rarely land; Weaponmaster is +3% crit with an axe,
            -- armor ignore with a mace, extra attacks with a sword on every pull; sim +1.2)
            -- adjusted (cross-check): Improved Heroic Strike 3 -> Weaponmaster 5/5 at 31-35 + Deflection 3/5
            -- (Wowhead's Arms leveling guide: Heroic Strike is very low priority while questing - it stops
            -- your swing making Rage; Wowhead, Icy Veins and 96% of planned Arms leveling orders take
            -- Weaponmaster 5/5, most at 31-35; sim +0.4); Unbridled Wrath 5 -> Lingering Rage 5 at 46-50
            -- (Wowhead and Icy Veins leveling builds both take it: questing is chain-pulling, and Rage kept
            -- for the next mob opens with Mortal Strike; the sim only counts Rage inside a fight, so it
            -- scores this -2.7); Impale moved to 51-52 (Wowhead: Overpower, Bloodthrill, Improved Slam and
            -- Mortal Strike are the leveling power spikes; Icy Veins takes Impale last)
            source = "wowforever.gg · close to Wowhead (Arms leveling, 18 Nov 2026) · close to Icy Veins (Arms leveling, 16 Nov 2026) · checked against talentsforever.com pick rates · adjusted · simulated",
            points = {
                -- level 10-20
                { "Improved Rend",           3, 1, "Rend bleeds harder - great on every questing mob." },
                { "Deflection",              2, 1, "More parries, so you take less melee damage." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the fight." },
                { "Improved Overpower",      2, 1, "Overpower crits far more often." },
                { "Improved Tactical Mastery", 2, 1, "Keep Rage when you swap stances." },
                -- level 21-30
                { "Improved Tactical Mastery", 1, 1, "Tactical Mastery to 3/3; unlocks Anger Management." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Spearing Strike",         1, 1, "WoW: Forever talent: extra attack, big vs Giants and Dragonkin." },
                { "Anger Management",        1, 1, "Free Rage over time, and you lose less Rage between fights." },
                { "Two-Handed Weapon Specialization", 3, 1, "More damage with two-handed weapons." },
                { "Sweeping Strikes",        1, 1, "Hit a second enemy with your next attacks." },
                -- level 31-40
                { "Weaponmaster",            5, 1, "WoW: Forever talent: a bonus for your weapon type - +5% crit with an axe." },
                { "Bloodthrill",             2, 1, "WoW: Forever talent: Rend can open up free Overpowers." },
                { "Improved Slam",           2, 1, "Faster Slam that no longer resets your swing - start using Slam now." },
                { "Mortal Strike",           1, 1, "Your big hitting strike - press it on cooldown." },
                -- level 41-50
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Lingering Rage",          5, 2, "Rage waits 50 sec before it decays - carry it into the next mob." },
                -- level 51-60
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
                { "Deflection",              1, 1, "Deflection to 3/5." },
                { "Piercing Howl",           1, 2, "Slow everything around you - stop runners." },
                { "Enrage",                  5, 2, "Getting hit can boost your damage by 10%." },
                { "Reckless Swings",          1, 2, "WoW: Forever talent: burst of extra Rage on demand." },
            },
            notes = {
                "Spearing Strike and Bloodthrill are WoW: Forever talents - they are not in the old Classic tree.",
                "A slow two-handed weapon with high top-end damage is your biggest upgrade while leveling.",
                "Don't spend your last Rage on a mob that is about to die - Lingering Rage lets you carry it into the next pull.",
            },
            stats = { "Hit", "Strength", "Stamina", "Critical Strike", "Attack Power", "Haste" },   -- from FLAG WARRIOR_1
        },
        {
            key = "fury_dps_pve", name = "Fury damage", mode = "PvE",
            -- level 60 raid build (Arms 18 / Fury 33 on the site, 17/34 here) from wowforever.gg; the site gives no
            -- point order, so Fury is filled first in row order, then Arms
            -- adjusted: 1 Improved Charge -> Improved Heroic Strike 3/3 (Charge is used once
            -- per raid pull; Heroic Strike is the Rage dump all fight); Raging Blows ->
            -- Reckless Swings (Raging Blows is missing from the game's data since the 1 Oct
            -- Fury rework, per talentsforever.com; Reckless Swings is in both sources)
            -- adjusted (cross-check): Enrage 5th point -> Improved Berserker Rage 2/2 (Wowhead's raid build,
            -- updated 1 Dec: a raid damage dealer is rarely hit, so the last Enrage rank procs little, while
            -- Berserker Rage on cooldown gives 10 Rage instead of 5; sim +0.6). Now 17/34, the same as Wowhead.
            source = "wowforever.gg · Wowhead (Fury raid build, 1 Dec 2026) · close to Icy Veins (16 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Furious Precision",       3, 2, "WoW: Forever talent: off-hand attacks hit more often." },
                { "Enrage",                  2, 2, "Getting hit can boost your damage." },
                { "Dual Wield Specialization", 5, 2, "Off-hand hits harder and gives more Rage." },
                { "Death Wish",              1, 2, "Big damage cooldown - also makes you immune to Fear." },
                { "Enrage",                  2, 2, "Enrage to 4/5 - you are rarely hit in a raid, so the 5th point waits." },
                { "Reckless Swings",         1, 2, "WoW: Forever talent: burst of extra Rage on demand." },
                { "Improved Berserker Rage", 2, 2, "Berserker Rage gives 10 Rage - use it on cooldown." },
                { "Flurry",                  3, 2, "Attack much faster after a crit." },
                { "Improved Whirlwind",      2, 2, "WoW: Forever talent: Whirlwind comes back sooner, hits harder." },
                { "Bloodthirst",             1, 2, "Your main attack - press it on cooldown." },
                { "Improved Execute",        2, 2, "Cheaper Execute for the end of the fight." },
                { "Improved Rend",           3, 1, "Needed for Deep Wounds." },
                { "Improved Heroic Strike",  3, 1, "Cheaper Heroic Strike to dump spare Rage." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                -- kept: Improved Overpower is a row filler - Impale (row 4) needs 15 Arms points and
                -- Fury never uses Tactical Mastery's or Charge's other ranks; no Arms talent in rows 1-2 helps more
                { "Improved Overpower",      2, 1, "Row filler to reach Impale; Overpower crits more if you stance-dance after a dodge." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
            },
            notes = {
                "Furious Precision, Reckless Swings and Improved Whirlwind are WoW: Forever talents.",
            },
            optional = {
                { "Piercing Howl", 1, 2, "Dungeons: slow fleeing or loose mobs in a pack.", instead = "Improved Execute" },
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG WARRIOR_2
        },
        {
            key = "protection_tank_pve", name = "Protection tank", mode = "PvE",
            -- level 60 dungeon build (Arms 11 / Fury 5 / Prot 35) from wowforever.gg; the site
            -- gives no point order, so Protection is filled first in row order, then Fury, then Arms
            -- adjusted (cross-check): now Wowhead's dungeon build (4/15/32). Improved Sunder Armor 3,
            -- Improved Bloodrage 2, Improved Tactical Mastery 3, Improved Charge 2, Anger Management 1 and
            -- 1 Deflection -> Unbridled Wrath 5, Enrage 5, Improved Shield Wall 2. Wowhead: Rage from the hits
            -- you take makes the Rage-cost talents worth little, and Enrage is up ~67% of the time on one
            -- target and nearly always on a pack (+10% damage = threat); Icy Veins' raid and dungeon builds
            -- skip the same talents for Enrage too, and the sim gives Tactical Mastery 0 for a tank (no
            -- stance swaps); sim +2.1
            source = "wowforever.gg · Wowhead (Protection dungeon build, 4 Nov 2026) · close to Icy Veins (16 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                { "Shield Specialization",   5, 3, "Block more often and gain Rage when you block." },
                { "Improved Revenge",        3, 3, "Revenge hits much harder - more threat." },
                { "Anticipation",            2, 3, "More Defense - mobs miss you more." },
                { "Defiance",                3, 3, "More threat in Defensive Stance with a shield." },
                { "Last Stand",              1, 3, "Emergency button: a big burst of extra health." },
                { "Master of Defense",       2, 3, "WoW: Forever talent: dodges and parries give Rage." },
                { "Improved Thunder Clap",   3, 3, "Cheaper Thunder Clap for holding packs." },
                { "Vanguard",                1, 3, "WoW: Forever talent: Charge from Defensive Stance." },
                { "Concussion Blow",         1, 3, "Stun a target - stops casters and dangerous mobs." },
                { "Focused Rage",            3, 3, "WoW: Forever talent: all your attacks cost less Rage." },
                { "Improved Shield Wall",    2, 3, "Shield Wall comes back 11 min sooner - use it on big pulls." },
                { "Bastion",                 5, 3, "WoW: Forever talent: +10% damage with a shield." },
                { "Shield Slam",             1, 3, "Your big threat attack - press it on cooldown." },
                { "Cruelty",                 5, 2, "+5% critical strike chance - more threat." },
                { "Unbridled Wrath",         5, 2, "Your hits often give extra Rage." },
                { "Enrage",                  5, 2, "Getting hit often gives +10% damage - nearly always up on a pack." },
                { "Deflection",              4, 1, "More parries, so you take less damage." },
            },
            notes = {
                "Raid version (Wowhead): Anticipation 5/5 instead of Improved Thunder Clap - see the optional swap.",
                "Save Last Stand and Shield Wall for big hits, not just low health.",
            },
            optional = {
                { "Anticipation", 3, 3, "Raids: more Defense matters more than cheap Thunder Clap.", instead = "Improved Thunder Clap" },
            },
            stats = { "Stamina", "Defense", "Block Value", "Dodge", "Parry", "Block" },   -- from FLAG WARRIOR_3
        },
        {
            key = "arms_dps_pvp", name = "Arms PvP", mode = "PvP",
            -- level 60 PvP build (Arms 33 / Fury 18) from wowforever.gg; the site gives no
            -- point order, so Arms is filled first in row order, then Fury
            -- adjusted: Blood Craze 2 -> Bloodthrill 2 (Rend is up on every target you fight, so main-hand
            -- hits open free Overpowers - an unblockable hit you can't be dodged out of; Blood Craze 2/3 only
            -- heals 2% over 6 sec; sim +1.6)
            -- kept (cross-check): Wowhead's PvP build (4 Nov) shares 44 of these 51 points; it has Booming
            -- Voice 5 + Improved Slam 2 where this has Unbridled Wrath 5 + Improved Charge 2 (Wowhead itself
            -- says Rage is scarce in PvP; Unbridled Wrath gives Rage on every hit and Charge opens every
            -- fight, while cheaper shouts and Slam - a cast you get kited out of - help less; sim 37.4 vs 36.0)
            source = "wowforever.gg · 3 Nov 2026 (Arms PvP build, level 60) · checked against Wowhead (4 Nov 2026) and talentsforever.com pick rates · adjusted · simulated",
            points = {
                { "Improved Rend",           3, 1, "Rend bleeds harder; needed for Deep Wounds." },
                { "Deflection",              2, 1, "More parries against melee players." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the fight." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Improved Overpower",      2, 1, "Overpower crits far more often." },
                { "Spearing Strike",         1, 1, "WoW: Forever talent: dismounts mounted players." },
                { "Two-Handed Weapon Specialization", 3, 1, "More damage with two-handed weapons." },
                { "Sweeping Strikes",        1, 1, "Hit a second enemy; needed for Mortal Strike." },
                { "Weaponmaster",            5, 1, "WoW: Forever talent: a bonus based on your weapon type." },
                { "Improved Hamstring",      3, 1, "Hamstring can root the target in place." },
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
                { "Mortal Strike",           1, 1, "Big hit that cuts the target's healing in half." },
                { "Deflection",              1, 1, "Deflection to 3/5." },
                { "Bloodthrill",             2, 1, "WoW: Forever talent: hits on a Rended target can open a free Overpower." },
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Piercing Howl",           1, 2, "Slow everyone around you." },
                { "Enrage",                  5, 2, "Getting hit can boost your damage by 10%." },
            },
            notes = {
                "Weaponmaster gives a different bonus per weapon type - read the tooltip for yours.",
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG WARRIOR_1
        },
        {
            key = "arms_dps_pve", name = "Arms damage", mode = "PvE",
            -- level 60 raid build (Arms 31 / Fury 20 on the site, 32/17/2 here) from wowforever.gg; the site gives no
            -- point order, so Arms is filled first in row order, then Fury
            -- adjusted: Raging Blows -> Reckless Swings (Raging Blows is missing from the
            -- game's data since the Fury rework, per talentsforever.com); Lingering Rage 2
            -- -> Improved Bloodrage 2 (Rage decay out of combat barely matters in a raid;
            -- the sim gives Improved Bloodrage +0.8)
            -- adjusted (cross-check, now 32/17/2): 1 Improved Execute -> Spearing Strike (Wowhead's and Icy
            -- Veins' raid builds both take it - 75% weapon damage, doubled on Dragonkin and Giants, which
            -- many raid bosses are; 54% of planned Arms builds; sim +1.1). Now the same as Icy Veins' raid build.
            -- kept: Unbridled Wrath 5 + Reckless Swings, where Wowhead has Lingering Rage 5 + Improved Execute 2/2
            -- (Lingering Rage only delays Rage decay after combat - nothing in a boss fight; Wowhead itself
            -- names Unbridled Wrath for the most Rage, and Icy Veins takes it; sim 62.7 for Wowhead's vs 71.5)
            source = "wowforever.gg · Icy Veins (Arms raid build, 4 Nov 2026) · close to Wowhead (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- Arms
                { "Improved Rend",           3, 1, "Rend bleeds harder; needed for Deep Wounds." },
                { "Improved Heroic Strike",  2, 1, "Cheaper Heroic Strike to dump spare Rage." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap to Berserker for Whirlwind." },
                { "Improved Overpower",      2, 1, "Overpower crits far more often." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Improved Heroic Strike",  1, 1, "Improved Heroic Strike to 3/3." },
                { "Two-Handed Weapon Specialization", 3, 1, "More damage with two-handed weapons." },
                { "Spearing Strike",         1, 1, "WoW: Forever talent: extra attack, double damage on Dragonkin and Giants." },
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
                { "Sweeping Strikes",        1, 1, "Hit a second enemy; needed for Mortal Strike." },
                { "Bloodthrill",             2, 1, "WoW: Forever talent: Rend can open up free Overpowers." },
                { "Weaponmaster",            2, 1, "WoW: Forever talent: a bonus based on your weapon type." },
                { "Improved Slam",           2, 1, "Faster Slam that no longer resets your swing." },
                { "Weaponmaster",            3, 1, "Weaponmaster to 5/5." },
                { "Mortal Strike",           1, 1, "Your big hitting strike - press it on cooldown." },
                -- Fury
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Enrage",                  5, 2, "Getting hit can boost your damage by 10%." },
                { "Reckless Swings",         1, 2, "WoW: Forever talent: burst of extra Rage on demand." },
                { "Improved Execute",        1, 2, "Cheaper Execute for the end of the fight." },
                -- Protection
                { "Improved Bloodrage",      2, 3, "More Rage from Bloodrage all fight long." },
            },
            notes = {
                "Weaponmaster gives a different bonus per weapon type - an axe or polearm gives +5% crit.",
                "Weave Slam between swings; Improved Slam stops it from resetting your swing timer.",
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG WARRIOR_1
        },
        {
            key = "fury_dps_pvp", name = "Fury PvP", mode = "PvP",
            -- level 60 PvP build (Arms 17 / Fury 34) from wowforever.gg; the site gives no
            -- point order, so Fury is filled first in row order, then Arms
            -- adjusted (15/36 here): Improved Overpower 2 -> Improved Whirlwind 2 (Whirlwind is
            -- a main Fury button, sim +1.8); Improved Intercept 2 -> Improved Berserker Rage 2
            -- (Rage plus a sure snare/root break, sim +0.9)
            -- kept (cross-check): Wowhead's Fury PvP build (1 Dec) skips Unbridled Wrath, Dual Wield
            -- Specialization and Improved Execute for Booming Voice 5, Improved Intercept 2, Impale, Improved
            -- Overpower, Reckless Swings and 1 Furious Precision; a dual-wield Fury warrior lives on off-hand
            -- damage and Rage from hits (Wowhead's own Fury raid build maxes both), so this stays; sim 38.5 vs 35.9
            source = "wowforever.gg · 13 Nov 2026 (Fury PvP build, level 60) · checked against Wowhead (1 Dec 2026) and talentsforever.com pick rates · adjusted · simulated",
            points = {
                -- Fury
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Piercing Howl",           1, 2, "Slow everyone around you." },
                { "Blood Craze",             3, 2, "Heal a little after big hits; needed for Gore Drinker." },
                { "Enrage",                  1, 2, "Getting hit can boost your damage." },
                { "Dual Wield Specialization", 4, 2, "Off-hand hits harder and gives more Rage." },
                { "Improved Execute",        1, 2, "Cheaper Execute to finish players off." },
                { "Death Wish",              1, 2, "Big damage cooldown - also makes you immune to Fear." },
                { "Gore Drinker",            2, 2, "WoW: Forever talent: Bloodthirst and your rage buttons heal you." },
                { "Improved Berserker Rage", 2, 2, "Berserker Rage gives Rage and breaks snares and roots." },
                { "Enrage",                  4, 2, "Enrage to 5/5 - you get hit a lot in PvP." },
                { "Improved Execute",        1, 2, "Improved Execute to 2/2." },
                { "Flurry",                  3, 2, "Attack much faster after a crit." },
                { "Improved Whirlwind",      2, 2, "WoW: Forever talent: Whirlwind comes back sooner, hits harder." },
                { "Bloodthirst",             1, 2, "Your main attack - press it on cooldown." },
                -- Arms
                { "Improved Rend",           3, 1, "Rend bleeds harder; needed for Deep Wounds." },
                { "Deflection",              2, 1, "More parries against melee players." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the fight." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Deflection",              1, 1, "Deflection to 3/5." },
            },
            notes = {
                "No Mortal Strike: pair up with someone who can cut healing, or focus the healer.",
                "Gore Drinker is a WoW: Forever talent - Bloodthirst every 6 sec keeps you topped up.",
            },
            optional = {
                { "Improved Intercept", 2, 2, "More Intercept stuns if snares are rarely your problem.", instead = "Improved Berserker Rage" },
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG WARRIOR_2
        },
        {
            key = "protection_tank_pvp", name = "Protection PvP", mode = "PvP",
            -- level 60 PvP build (Arms 11 / Fury 6 / Prot 34) from wowforever.gg; the site
            -- gives no point order, so Protection is filled first in row order, then Arms, then Fury
            -- kept (cross-check): Wowhead's Protection PvP build (4 Nov) has the same Protection talents except
            -- Improved Shield Wall, and puts the rest in Fury (Unbridled Wrath, Piercing Howl, Blood Craze,
            -- Enrage) instead of Deflection 5 / Tactical Mastery / Improved Charge / Booming Voice; the sim
            -- scores them the same (41.6 vs 41.5) and this one is built to survive - Deflection 5 and a
            -- shorter Shield Wall for flag carrying - so it stays. Wowhead's is the more aggressive choice.
            source = "wowforever.gg · 13 Nov 2026 (Protection PvP build, level 60) · close to Wowhead in Protection (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- Protection
                { "Shield Specialization",   5, 3, "Block more often and gain Rage when you block." },
                { "Improved Revenge",        3, 3, "Revenge hits much harder." },
                { "Iron Will",               2, 3, "Shorter stuns and fears on you." },
                { "Last Stand",              1, 3, "Emergency button: a big burst of extra health." },
                { "Master of Defense",       2, 3, "WoW: Forever talent: dodges and parries give Rage." },
                { "Improved Disarm",         2, 3, "Disarm melee players far more often." },
                { "Vanguard",                1, 3, "WoW: Forever talent: Charge from Defensive Stance." },
                { "Improved Shield Bash",    2, 3, "Shield Bash also silences casters for 3 sec." },
                { "Improved Disarm",         1, 3, "Improved Disarm to 3/3." },
                { "Iron Will",               1, 3, "Iron Will to 3/3." },
                { "Concussion Blow",         1, 3, "Stun a target for 5 sec." },
                { "Focused Rage",            3, 3, "WoW: Forever talent: all your attacks cost less Rage." },
                { "Improved Shield Wall",    1, 3, "Shield Wall far more often." },
                { "Bastion",                 5, 3, "WoW: Forever talent: +10% damage with a shield." },
                { "Shield Slam",             1, 3, "Your big hit - can also strip a magic buff." },
                { "Improved Shield Wall",    1, 3, "Improved Shield Wall to 2/2." },
                { "Anticipation",            2, 3, "More Defense: you get hit and crit less. (Iron Will only has 3 ranks since the 18 Dec patch.)" },
                -- Arms
                { "Deflection",              5, 1, "More parries against melee players." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the fight." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                -- Fury
                { "Cruelty",                 5, 2, "+5% critical strike chance." },
                { "Booming Voice",           1, 2, "Cheaper shouts - Demoralizing and Intimidating Shout." },
            },
            notes = {
                "Built to survive: great for carrying the flag or guarding a base.",
                "Shield Slam can strip a magic buff - use it on shields and heal-over-time effects.",
            },
            stats = { "Stamina", "Defense", "Block Value", "Dodge", "Parry", "Block" },   -- from FLAG WARRIOR_3
        },
}
