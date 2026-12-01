-- =====================================================================
--  Talent Coach - Plans/Paladin.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Holy/Protection/Retribution), why }
--  Optional per build: rotation = { lines }, stats = { "Strength", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.PALADIN = {
        {
            key = "retribution_leveling_pve", name = "Retribution leveling", mode = "PvE",
            -- wowforever.gg gives snapshots at 10/20/30/40/50/60 plus core-talent levels
            -- (Seal of Command 20, Sacred Arbiter 25, Repentance 34, Unsealed Wrath 40);
            -- spread here one point per level in the page's order
            source = "wowforever.gg · 13 Nov 2026 (Retribution leveling 1-60, Forever talent tree)",
            points = {
                -- level 10-20
                { "Benediction",             5, 3, "Cheaper instant spells and Judgement - more mana." },
                { "Conviction",              3, 3, "+6% critical strike chance for attacks and spells." },
                { "Sanctified Judgement",    2, 3, "WoW: Forever talent: Judgement refunds mana." },
                { "Seal of Command",         1, 3, "Your main leveling seal - extra Holy damage on hits." },
                -- level 21-30
                { "Sanctified Judgement",    1, 3, "Sanctified Judgement to 3/3." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner." },
                { "Pursuit of Justice",      1, 3, "Run and ride faster - quicker questing." },
                { "Sacred Arbiter",          1, 3, "WoW: Forever talent: Holy Strike hits harder, refreshes Judgements." },
                { "Pursuit of Justice",      1, 3, "Pursuit of Justice to 2/2." },
                { "Two-Handed Weapon Specialization", 3, 3, "More damage with two-handed weapons." },
                { "Eye for an Eye",          1, 3, "Crits against you hurt the attacker too." },
                -- level 31-40
                { "Vengeance",               3, 3, "Your crits stack up a damage bonus." },
                { "Repentance",              1, 3, "Incapacitate a humanoid - handy for adds." },
                { "Champion of the Light",   5, 3, "WoW: Forever talent: Intellect adds spell damage." },
                { "Unsealed Wrath",          1, 3, "WoW: Forever capstone: swings store your Seal for extra hits." },
                -- level 41-50
                { "Divine Strength",         5, 1, "+10% Strength." },
                { "Healing Light",           3, 1, "Stronger heals between pulls." },
                { "Spiritual Focus",         2, 1, "Fewer heal pushbacks when you heal under attack." },
                -- level 51-60
                { "Spiritual Focus",         2, 1, "Spiritual Focus to 4/5." },
                { "Reverence",               2, 1, "WoW: Forever talent: some mana regen while casting." },
                { "Purifying Power",         1, 1, "WoW: Forever talent: cheaper Cleanse, faster Exorcism." },
                { "Infusion of Light",       2, 1, "WoW: Forever talent: crits speed up your next Holy Light." },
                { "Illumination",            3, 1, "Healing crits give mana back." },
            },
            notes = {
                "Unsealed Wrath: swap to a different Seal after 3 stacks to cash in the stored Seal procs.",
                "Judgement counts as a ranged attack: it uses ranged hit and does not trigger melee effects.",
            },
            rotation = {
                "Keep Seal of Command up and open with Judgement.",
                "Use Holy Strike and melee as they come off cooldown.",
                "Re-seal after each Judgement; keep mana for heals and big pulls.",
            },
            stats = { "Strength", "Critical Strike", "Hit", "Intellect", "Stamina" },
        },
        {
            key = "holy_heal_pve", name = "Holy healing", mode = "PvE",
            -- level 60 raid build (Holy 35 / Prot 11 / Ret 5) from wowforever.gg; the site
            -- gives no point order, so Holy is filled first in row order, then Protection, then Ret
            source = "wowforever.gg · 3 Nov 2026 (Holy raid build, level 60)",
            points = {
                { "Spiritual Focus",         5, 1, "Your heals are rarely pushed back when you are hit." },
                { "Healing Light",           3, 1, "+12% healing from Holy Light, Flash and Holy Shock." },
                { "Reverence",               2, 1, "WoW: Forever talent: some mana regen while casting." },
                { "Illumination",            5, 1, "Healing crits give mana back." },
                { "Divine Favor",            1, 1, "Next heal is a guaranteed crit - save it for spikes." },
                { "Infusion of Light",       2, 1, "WoW: Forever talent: crits speed up your next Holy Light." },
                { "Oath of Light",           1, 1, "WoW: Forever talent: bonus healing on one sworn ally." },
                { "Divine Precision",        2, 1, "WoW: Forever talent: shorter silences on you." },
                { "Holy Shock",              1, 1, "Instant heal (or damage) on a short cooldown." },
                { "Boundless Light",         2, 1, "WoW: Forever talent: Holy Shock crits more on others." },
                { "Divine Strength",         2, 1, "A little more Strength to reach Holy Power." },
                { "Holy Power",              5, 1, "Bigger critical heals." },
                { "Light's Vigil",           1, 1, "WoW: Forever capstone: Holy Shock heals a whole party." },
                { "Purifying Power",         2, 1, "WoW: Forever talent: cheaper Cleanse." },
                { "Holy Conduit",            1, 1, "WoW: Forever talent: cheaper Consecration and Exorcism." },
                { "Divine Intellect",        5, 2, "+10% Intellect - a bigger mana pool." },
                { "Redoubt",                 1, 2, "A small block bonus when hit." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: shorter Divine Shield cooldown." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Benediction",             5, 3, "Cheaper instant spells." },
            },
            notes = {
                "Light's Vigil heals the target's party only - one Paladin does not cover the whole raid.",
                "Dungeon version: Holy Conduit 2/2 and Improved Hammer of Justice; no Divine Strength, Benediction 3/5.",
            },
            rotation = {
                "Holy Light for big tank damage, Flash of Light for small gaps.",
                "Mark a party with Light's Vigil, then Holy Shock them for party healing.",
                "Save Divine Favor for a healing spike; Cleanse and bless before the pull.",
            },
            stats = { "Healing Power", "Intellect", "Mana per 5 sec", "Critical Strike", "Stamina" },
        },
        {
            key = "protection_tank_pve", name = "Protection tank", mode = "PvE",
            -- level 60 dungeon build (Holy 14 / Prot 32 / Ret 5) from wowforever.gg; the site
            -- gives no point order, so Protection is filled first in row order, then Holy, then Ret
            source = "wowforever.gg · 3 Nov 2026 (Protection dungeon build, level 60)",
            points = {
                { "Redoubt",                 5, 2, "Getting hit can greatly raise your block chance." },
                { "Precision",               3, 2, "+3% chance to hit - fewer missed attacks." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: defensive cooldowns come back sooner." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Shield Specialization",   2, 2, "More block value; blocks give mana back." },
                { "Toughness",               3, 2, "More armor from items." },
                { "Swift Judgement",         1, 2, "WoW: Forever talent: unleash your Seal for extra threat." },
                { "Improved Righteous Fury", 3, 2, "Take 9% less damage with Righteous Fury on." },
                { "Holy Shield",             1, 2, "More block and Holy damage on every block." },
                { "Reckoning",               3, 2, "Blocks and crits on you store extra attacks." },
                { "Anticipation",            2, 2, "More Defense - mobs miss you more." },
                { "Iron Creed",              3, 2, "WoW: Forever talent: Holy Strike gives threat and protection." },
                { "Divine Intellect",        2, 2, "More Intellect - more mana for long pulls." },
                { "Shieldsworn",             1, 2, "WoW: Forever capstone: Holy Strike uses your shield." },
                { "Divine Strength",         5, 1, "+10% Strength." },
                { "Improved Seals",          5, 1, "WoW: Forever talent: Seals and Judgements hit harder." },
                { "Purifying Power",         2, 1, "WoW: Forever talent: cheaper Cleanse." },
                { "Holy Conduit",            2, 1, "WoW: Forever talent: much cheaper Consecration." },
                { "Deflection",              5, 3, "More parries, so you take less damage." },
            },
            notes = {
                "Templar's Bulwark applies Forbearance - plan it together with your immunities.",
                "Shieldsworn lets Holy Strike trigger your block talents and block spells for 6 sec.",
            },
            rotation = {
                "Turn on Righteous Fury, then Holy Shield before the pull hits you.",
                "Consecration on packs; Holy Strike and Judgement on cooldown.",
                "Refresh Holy Shield and keep mana for the next pull.",
            },
            stats = { "Stamina", "Defense", "Armor", "Spell Damage", "Intellect" },
        },
        {
            key = "retribution_dps_pve", name = "Retribution damage", mode = "PvE",
            -- level 60 raid build (Holy 10 / Prot 8 / Ret 33) from wowforever.gg; the site
            -- gives no point order, so Retribution is filled first in row order, then Holy, then Prot
            source = "wowforever.gg · 25 Nov 2026 (Retribution raid build, level 60)",
            points = {
                { "Benediction",             5, 3, "Cheaper instant spells and Judgement." },
                { "Conviction",              3, 3, "+6% critical strike chance for attacks and spells." },
                { "Sanctified Judgement",    2, 3, "WoW: Forever talent: Judgement refunds mana." },
                { "Seal of Command",         1, 3, "Extra Holy damage on your weapon hits." },
                { "Sanctified Judgement",    1, 3, "Sanctified Judgement to 3/3." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner." },
                { "Vindication",             3, 3, "Your hits can lower the target's attack power." },
                { "Sacred Arbiter",          1, 3, "WoW: Forever talent: Holy Strike refreshes Judgements." },
                { "Two-Handed Weapon Specialization", 3, 3, "More damage with two-handed weapons." },
                { "Vengeance",               3, 3, "Your crits stack up a damage bonus." },
                { "Repentance",              1, 3, "Incapacitate a humanoid; needed for Unsealed Wrath." },
                { "Champion of the Light",   5, 3, "WoW: Forever talent: Intellect adds spell damage." },
                { "Unsealed Wrath",          1, 3, "WoW: Forever capstone: swings store your Seal for extra hits." },
                { "Pursuit of Justice",      2, 3, "Move faster - more time hitting the boss." },
                { "Divine Strength",         5, 1, "+10% Strength." },
                { "Improved Seals",          5, 1, "WoW: Forever talent: Seals and Judgements hit harder." },
                { "Redoubt",                 5, 2, "Needed to reach Precision." },
                { "Precision",               3, 2, "+3% chance to hit." },
            },
            notes = {
                "Assign Judgements with the other Paladins before the pull.",
                "Do not force every Seal swap: lost melee time or empty mana can cost more than the echo gains.",
            },
            rotation = {
                "Keep a Seal up and build 3 Unsealed Wrath stacks with melee hits.",
                "Hit with a different Seal to cash in the stored stacks.",
                "Holy Strike on cooldown to refresh your Judgements.",
                "Plan Judgements and Seal swaps around your mana.",
            },
            stats = { "Strength", "Hit", "Critical Strike", "Intellect", "Agility", "Stamina" },
        },
}
