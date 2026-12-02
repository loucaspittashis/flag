-- =====================================================================
--  Talent Compass - Plans/Paladin.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Holy/Protection/Retribution), why }
--  Optional per build: stats = { "Strength", ... }, notes.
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
            -- Holy points 41-60 are the guide's own: self-healing talents for a solo
            -- paladin who heals through fights (Spiritual Focus, Illumination, Infusion of Light)
            -- kept (cross-check): Wowhead (23 Nov 2026) levels into its raid build 12/8/31 (Holy: Divine
            -- Strength, Improved Seals, Holy Conduit; Protection: Divine Intellect, Precision; Unyielding Faith 1
            -- instead of Eye for an Eye 1), and so do Icy Veins and the talentsforever.com leveling order. The
            -- Retribution points are the same; the Holy self-heal points stay (user decision, see below) and
            -- Wowhead itself calls the single Unyielding Faith point free to place elsewhere
            source = "wowforever.gg · 13 Nov 2026 (Retribution leveling 1-60) · Retribution points close to Wowhead (23 Nov 2026) and the talentsforever.com leveling order · simulated",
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
                { "Healing Light",           3, 1, "Stronger Holy Light and Flash of Light - heal through fights." },
                -- kept: Spiritual Focus, Illumination and Infusion of Light stay on purpose (the guide's
                -- self-heal kit, and the user's decision for Ret); the sim only counts them as small
                -- downtime and suggests Improved Seals, which stays listed under optional
                { "Spiritual Focus",         2, 1, "Self-heal kit: Holy Light isn't pushed back while a mob hits you." },
                -- level 51-60
                { "Spiritual Focus",         2, 1, "Spiritual Focus to 4/5 - heal yourself mid-fight without losing the cast." },
                { "Reverence",               2, 1, "WoW: Forever talent: some mana regen while casting." },
                { "Purifying Power",         1, 1, "WoW: Forever talent: cheaper Cleanse, faster Exorcism." },
                { "Infusion of Light",       2, 1, "Self-heal kit: Flash of Light crits speed up your next Holy Light." },
                { "Illumination",            3, 1, "Self-heal kit: healing crits give mana back - less drinking." },
            },
            notes = {
                "Unsealed Wrath: swap to a different Seal after 3 stacks to cash in the stored Seal procs.",
                "Judgement counts as a ranged attack: it uses ranged hit and does not trigger melee effects.",
            },
            optional = {
                { "Improved Seals", 4, 1, "More Seal and Judgement damage if you rarely heal mid-fight.", instead = "Spiritual Focus" },
                { "Holy Conduit", 2, 1, "Cheaper Exorcism and Consecration for more spell damage.", instead = "Infusion of Light" },
            },
            stats = { "Hit", "Strength", "Stamina", "Intellect", "Mana per 5", "Critical Strike" },   -- from FLAG PALADIN_3
        },
        {
            key = "holy_heal_pve", name = "Holy healing", mode = "PvE",
            -- level 60 raid build (Holy 35 / Prot 11 / Ret 5) from wowforever.gg; the site
            -- gives no point order, so Holy is filled first in row order, then Protection, then Ret
            -- adjusted: Divine Strength 2 and Holy Conduit 1 (no healing value) moved to
            -- Conviction 3 - +6% crit on spells feeds Illumination, Holy Power and Infusion
            -- kept (cross-check): Wowhead (4 Nov 2026) and Icy Veins (28 Nov 2026) use the same 31-point Holy
            -- core, then Divine Intellect, Sacred Duty, Benediction and Conviction like here; their last 5 points
            -- go to Sanctified Judgement 3 + Pursuit of Justice 2 instead of Templar's Bulwark (with its Redoubt
            -- filler), Guardian's Favor and a second Purifying Power/Divine Precision point. Wowhead calls those
            -- last points utility; a raid healer judges once and refreshes by auto-attack, so Sanctified
            -- Judgement returns almost no mana (sim 38.9 here vs 38.5 for theirs). talentsforever.com's most
            -- popular Holy build is this one (32/11/8, Precision 1 as the filler instead of Redoubt 1)
            source = "wowforever.gg · 3 Nov 2026 (Holy raid build, level 60) · adjusted · close to Wowhead (4 Nov 2026) and Icy Veins (28 Nov 2026) · talentsforever.com's most popular Holy build · simulated",
            points = {
                { "Spiritual Focus",         5, 1, "Your heals are rarely pushed back when you are hit." },
                { "Healing Light",           3, 1, "+12% healing from Holy Light, Flash and Holy Shock." },
                { "Reverence",               2, 1, "WoW: Forever talent: some mana regen while casting." },
                { "Illumination",            5, 1, "Healing crits give mana back." },
                { "Divine Favor",            1, 1, "Next heal is a guaranteed crit - save it for spikes." },
                { "Infusion of Light",       2, 1, "WoW: Forever talent: crits speed up your next Holy Light." },
                { "Oath of Light",           1, 1, "WoW: Forever talent: bonus healing on one sworn ally." },
                -- kept: Divine Precision is the row filler for Holy Shock (row 5 needs 20 Holy points); the
                -- rows 1-4 talents left are Divine Strength, Improved Seals and Holy Conduit, all no better
                { "Divine Precision",        2, 1, "Row filler to reach Holy Shock; also 20% shorter silences on you." },
                { "Holy Shock",              1, 1, "Instant heal (or damage) on a short cooldown." },
                { "Boundless Light",         2, 1, "WoW: Forever talent: Holy Shock crits more on others." },
                { "Purifying Power",         2, 1, "WoW: Forever talent: cheaper Cleanse." },
                { "Holy Power",              5, 1, "Bigger critical heals." },
                { "Light's Vigil",           1, 1, "WoW: Forever capstone: Holy Shock heals a whole party." },
                { "Divine Intellect",        5, 2, "+10% Intellect - a bigger mana pool." },
                -- kept: Redoubt 1 is the row filler for Templar's Bulwark (row 3 needs 10 Protection
                -- points); the only other row 1-2 choice is Precision (melee/spell hit), worth nothing here
                { "Redoubt",                 1, 2, "Row filler to reach Templar's Bulwark; a small block bonus when hit." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: shorter Divine Shield cooldown." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Benediction",             5, 3, "Cheaper instant spells." },
                { "Conviction",              3, 3, "+6% crit on spells - more Illumination mana and big heals." },
            },
            notes = {
                "Light's Vigil heals the target's party only - one Paladin does not cover the whole raid.",
                "Dungeon version (guide): Holy Conduit 2/2 and Improved Hammer of Justice, Benediction 3/5.",
            },
            stats = { "Spell Power", "Healing Power", "Mana per 5", "Intellect", "Critical Strike", "Haste" },   -- from FLAG PALADIN_1
        },
        {
            key = "protection_tank_pve", name = "Protection tank", mode = "PvE",
            -- level 60 dungeon build, first from wowforever.gg (Holy 12 / Prot 34 / Ret 5)
            -- adjusted (cross-check): now Wowhead's Protection dungeon build (Prot 32 / Ret 19). Wowhead, Icy
            -- Veins and talentsforever.com (most popular Protection build 0/35/16) all skip the Holy tree for
            -- Retribution: Pursuit of Justice (Wowhead: one of the most important dungeon talents), Vindication
            -- (pulls hit you less hard), Conviction, Sanctified Judgement and Sacred Arbiter. Divine Strength,
            -- Improved Seals, Holy Conduit, Divine Intellect 2 and Anticipation 2 went; sim 36.7 -> 37.1.
            -- Order as Icy Veins' Protection leveling: the 12 Retribution points first (Pursuit of Justice
            -- 2/2 at level 21, as Wowhead's leveling guide says), then Protection, then the rest
            source = "Wowhead (4 Nov 2026, Protection dungeon build) · close to Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                { "Deflection",              5, 3, "+5% parry - you take less damage." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner - more threat." },
                { "Conviction",              3, 3, "+6% critical strike chance - more threat." },
                { "Pursuit of Justice",      2, 3, "Run 15% faster - quicker pulls and runs between packs." },
                { "Redoubt",                 5, 2, "Getting hit can greatly raise your block chance." },
                { "Precision",               3, 2, "+3% chance to hit - fewer missed attacks." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: defensive cooldowns come back sooner." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Shield Specialization",   2, 2, "More block value; blocks give mana back." },
                { "Toughness",               3, 2, "More armor from items." },
                { "Swift Judgement",         1, 2, "WoW: Forever talent: unleash your Seal for extra threat." },
                { "Improved Righteous Fury", 3, 2, "Take 9% less damage with Righteous Fury on." },
                { "Holy Shield",             1, 2, "More block and Holy damage on every block." },
                { "Reckoning",               5, 2, "Blocks and crits on you store extra attacks - more threat." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Iron Creed",              3, 2, "WoW: Forever talent: Holy Strike gives threat and protection." },
                { "Shieldsworn",             1, 2, "WoW: Forever capstone: Holy Strike uses your shield." },
                { "Sanctified Judgement",    3, 3, "WoW: Forever talent: Judgement refunds mana - longer pulls." },
                { "Vindication",             3, 3, "Your hits lower the mobs' attack power - they hit you softer." },
                { "Sacred Arbiter",          1, 3, "WoW: Forever talent: Holy Strike hits harder and refreshes Judgements." },
            },
            notes = {
                "Templar's Bulwark applies Forbearance - plan it together with your immunities.",
                "Shieldsworn lets Holy Strike trigger your block talents and block spells for 6 sec.",
            },
            stats = { "Stamina", "Spell Power", "Defense", "Block", "Hit", "Dodge" },   -- from FLAG PALADIN_2
        },
        {
            key = "retribution_dps_pve", name = "Retribution damage", mode = "PvE",
            -- level 60 raid build (Holy 10 / Prot 8 / Ret 33) from wowforever.gg; the site
            -- gives no point order, so Retribution is filled first in row order, then Holy, then Prot
            -- adjusted: Redoubt 5 (shield block, useless with a two-hander) -> Divine Intellect 5,
            -- which feeds Champion of the Light and mana; both unlock Precision
            -- adjusted (cross-check): Vindication 3 -> Holy Conduit 2 + Unyielding Faith 1, and the point
            -- order now follows Wowhead's table. Wowhead, Icy Veins and talentsforever.com's #1 Paladin build
            -- (12/8/31) all take this; Vindication adds no damage (only an attack power debuff that Warriors
            -- and Druids usually bring), Holy Conduit makes Consecration and Exorcism 40% cheaper
            source = "wowforever.gg · Wowhead (24 Nov 2026) · Icy Veins (4 Nov 2026) · talentsforever.com's most popular Paladin build · simulated",
            points = {
                { "Benediction",             5, 3, "Cheaper instant spells and Judgement." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner." },
                { "Sanctified Judgement",    3, 3, "WoW: Forever talent: Judgement refunds mana." },
                { "Seal of Command",         1, 3, "Extra Holy damage on your weapon hits." },
                { "Pursuit of Justice",      2, 3, "Move faster - more time hitting the boss." },
                { "Conviction",              2, 3, "+4% critical strike chance for attacks and spells." },
                { "Sacred Arbiter",          1, 3, "WoW: Forever talent: Holy Strike refreshes Judgements." },
                { "Two-Handed Weapon Specialization", 3, 3, "More damage with two-handed weapons." },
                { "Conviction",              1, 3, "Conviction to 3/3: +6% critical strike chance." },
                { "Vengeance",               3, 3, "Your crits stack up a damage bonus." },
                { "Repentance",              1, 3, "Incapacitate a humanoid; needed for Unsealed Wrath." },
                { "Unyielding Faith",        1, 3, "Row filler on the way to Champion of the Light; shorter fears (some bosses fear)." },
                { "Champion of the Light",   5, 3, "WoW: Forever talent: Intellect adds spell damage." },
                { "Unsealed Wrath",          1, 3, "WoW: Forever capstone: swings store your Seal for extra hits." },
                { "Divine Strength",         5, 1, "+10% Strength." },
                { "Improved Seals",          5, 1, "WoW: Forever talent: Seals and Judgements hit harder." },
                { "Holy Conduit",            2, 1, "Consecration and Exorcism cost 40% less mana - cast them more often." },
                { "Divine Intellect",        5, 2, "+10% Intellect - more spell damage and mana." },
                { "Precision",               3, 2, "+3% chance to hit." },
            },
            notes = {
                "Assign Judgements with the other Paladins before the pull.",
                "Do not force every Seal swap: lost melee time or empty mana can cost more than the echo gains.",
            },
            optional = {
                { "Reverence", 2, 1, "More mana while fighting, if your gear already has enough hit (Wowhead and Icy Veins option).", instead = "Precision" },
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG PALADIN_3
        },
        {
            key = "holy_heal_pvp", name = "Holy PvP", mode = "PvP",
            -- level 60 PvP build (Holy 32 / Prot 19) from the wowforever.gg Paladin class page;
            -- the site gives no point order, so Holy is filled first in row order, then Protection
            -- kept (cross-check): the 32 Holy points are exactly Wowhead's Holy PvP build (4 Nov 2026); Wowhead
            -- spends the other 19 on Divine Intellect, Guardian's Favor, Benediction, Improved Judgement,
            -- Conviction and Pursuit of Justice. These Protection points stay: Templar's Bulwark (an absorb of
            -- 100% of your health), Sacred Duty and Improved Hammer of Justice keep a focused healer alive and
            -- stop kills (sim 29.1 here vs 28.1 for Wowhead's)
            source = "wowforever.gg · 13 Nov 2026 (Holy PvP build, level 60) · Holy tree as Wowhead (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- Holy
                { "Spiritual Focus",         5, 1, "Heals rarely pushed back while you are being hit." },
                { "Healing Light",           3, 1, "+12% healing from Holy Light, Flash and Holy Shock." },
                { "Reverence",               2, 1, "WoW: Forever talent: some mana regen while casting." },
                { "Illumination",            5, 1, "Healing crits give mana back." },
                { "Divine Favor",            1, 1, "Next heal is a guaranteed crit - an emergency button." },
                { "Purifying Power",         2, 1, "WoW: Forever talent: cheaper Cleanse - dispel a lot." },
                { "Divine Precision",        2, 1, "WoW: Forever talent: shorter silences on you." },
                { "Infusion of Light",       2, 1, "WoW: Forever talent: crits speed up your next Holy Light." },
                { "Oath of Light",           1, 1, "WoW: Forever talent: bonus healing on one sworn ally." },
                { "Holy Shock",              1, 1, "Instant heal you can cast while running." },
                { "Boundless Light",         2, 1, "WoW: Forever talent: Holy Shock crits more on others." },
                { "Holy Power",              5, 1, "Bigger critical heals." },
                { "Light's Vigil",           1, 1, "WoW: Forever capstone: Holy Shock heals a whole party." },
                -- Protection
                { "Divine Intellect",        5, 2, "+10% Intellect - a bigger mana pool." },
                { "Redoubt",                 4, 2, "Melee hits can raise your block chance - you get chased." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: Divine Shield back much sooner." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Improved Hammer of Justice", 3, 2, "Stun more often - stop a kill or an enemy heal." },
                { "Toughness",               2, 2, "More armor from items." },
            },
            notes = {
                "Use a shield: Redoubt only works when you can block.",
                "Templar's Bulwark applies Forbearance - it shares the lockout with Divine Shield.",
            },
            stats = { "Spell Power", "Healing Power", "Mana per 5", "Intellect", "Critical Strike", "Haste" },   -- from FLAG PALADIN_1
        },
        {
            key = "protection_tank_pvp", name = "Protection PvP", mode = "PvP",
            -- level 60 PvP build (Prot 36 / Ret 15) from the wowforever.gg Paladin class page;
            -- the site gives no point order, so Protection is filled first in row order, then Ret
            -- adjusted: Divine Intellect 2 and Vindication 1 -> Improved Righteous Fury 3
            -- (9% less damage taken all the time - the build is about staying alive)
            -- kept (cross-check): Wowhead's Protection PvP build (4 Nov 2026) is a different idea - a 23/28/0
            -- "shockprot" off-healer with Holy Shock burst; this one is a hard-to-kill flag carrier
            source = "wowforever.gg · 13 Nov 2026 (Protection PvP build, level 60) · adjusted · checked against talentsforever.com pick rates · simulated",
            points = {
                -- Protection
                { "Redoubt",                 5, 2, "Melee hits can greatly raise your block chance." },
                { "Precision",               3, 2, "+3% chance to hit - Judgements and stuns land." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: defensive cooldowns come back sooner." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Improved Hammer of Justice", 3, 2, "Stun more often - stop a chase or a cast." },
                { "Shield Specialization",   2, 2, "Stronger blocks; blocks give mana back." },
                { "Toughness",               3, 2, "More armor from items." },
                { "Swift Judgement",         1, 2, "WoW: Forever talent: a second Judgement on its own cooldown." },
                { "Improved Righteous Fury", 3, 2, "Take 9% less damage with Righteous Fury on." },
                { "Stoicism",                2, 2, "Shorter stuns and charms on you." },
                { "Holy Shield",             1, 2, "More block and Holy damage on every block." },
                { "Reckoning",               5, 2, "Blocks and crits on you store extra attacks." },
                { "Iron Creed",              3, 2, "WoW: Forever talent: Holy Strike lowers damage you take." },
                { "Shieldsworn",             1, 2, "WoW: Forever capstone: Holy Strike blocks spells for 6 sec." },
                -- Retribution
                { "Benediction",             5, 3, "Cheaper instant spells and Judgement." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner." },
                { "Conviction",              3, 3, "+6% critical strike chance for attacks and spells." },
                -- kept: Unyielding Faith and Pursuit of Justice stay over Sanctified Judgement (the sim only
                -- sees Judgement mana); a flag carrier needs 30% shorter fears and +15% run speed more than mana
                { "Unyielding Faith",        2, 3, "Fears and disorients on you last 30% shorter - Warlocks and Priests lose their hold." },
                { "Pursuit of Justice",      2, 3, "+15% run and ride speed - carry the flag home, catch runners." },
            },
            notes = {
                "Keep Righteous Fury on: Iron Creed's damage reduction only works with it.",
                "Shieldsworn: Holy Strike blocks spells for 6 sec - use it before a big cast lands.",
            },
            stats = { "Stamina", "Spell Power", "Defense", "Block", "Hit", "Dodge" },   -- from FLAG PALADIN_2
        },
        {
            key = "retribution_dps_pvp", name = "Retribution PvP", mode = "PvP",
            -- level 60 PvP build (Prot 14 / Ret 37) from the wowforever.gg Paladin class page;
            -- the site gives no point order, so Retribution is filled first in row order, then Prot
            -- adjusted: Redoubt 5 (shield block, useless with a two-hander) -> Divine Intellect 5,
            -- which feeds Champion of the Light and mana; both unlock Guardian's Favor / Sacred Duty.
            -- Deflection 3 (+3% parry) -> Sanctified Judgement 3: PvP fights are long and mana runs out
            -- kept (cross-check): Wowhead's Retribution PvP build (24 Nov 2026) is its raid build with Deflection
            -- for Benediction (12/8/31: Divine Strength, Improved Seals, Holy Conduit, Precision 3). This one
            -- trades those for PvP tools - Templar's Bulwark, Sacred Duty, Guardian's Favor, Improved Hammer of
            -- Justice, Unyielding Faith 2, Eye for an Eye, Vindication - like the Retribution PvP builds most
            -- tagged PvP on talentsforever.com (0/20/31 with the same Protection talents); sim 28.4 vs 28.0
            source = "wowforever.gg · 13 Nov 2026 (Retribution PvP build, level 60) · adjusted · close to talentsforever.com's most-tagged Retribution PvP build · simulated",
            points = {
                -- Retribution
                { "Benediction",             5, 3, "Cheaper instant spells and Judgement." },
                { "Conviction",              3, 3, "+6% critical strike chance for attacks and spells." },
                { "Improved Judgement",      2, 3, "Judgement comes back 2 sec sooner." },
                { "Sanctified Judgement",    3, 3, "WoW: Forever talent: Judgement refunds mana - no running dry." },
                { "Seal of Command",         1, 3, "Extra Holy damage on your weapon hits - your burst." },
                { "Vindication",             3, 3, "Your hits can lower the target's attack power." },
                { "Unyielding Faith",        2, 3, "Shorter fears and disorients on you." },
                { "Pursuit of Justice",      2, 3, "Run faster - stay on your target." },
                { "Sacred Arbiter",          1, 3, "WoW: Forever talent: Holy Strike hits harder, refreshes Judgements." },
                { "Two-Handed Weapon Specialization", 3, 3, "More damage with two-handed weapons." },
                { "Eye for an Eye",          2, 3, "Crits against you hurt the attacker too." },
                { "Repentance",              1, 3, "Incapacitate a player for 6 sec; needed for Unsealed Wrath." },
                { "Vengeance",               3, 3, "Your crits stack up a damage bonus." },
                { "Champion of the Light",   5, 3, "WoW: Forever talent: Intellect adds spell damage." },
                { "Unsealed Wrath",          1, 3, "WoW: Forever capstone: swings store your Seal for extra hits." },
                -- Protection
                { "Divine Intellect",        5, 2, "+10% Intellect - more spell damage and mana." },
                { "Precision",               1, 2, "+1% chance to hit." },
                { "Guardian's Favor",        2, 2, "Blessing of Protection back sooner, longer Freedom." },
                { "Sacred Duty",             2, 2, "WoW: Forever talent: Divine Shield back much sooner." },
                { "Templar's Bulwark",       1, 2, "WoW: Forever talent: a big absorb shield on yourself." },
                { "Improved Hammer of Justice", 3, 2, "Stun more often - Hammer, then burst." },
            },
            notes = {
                "Unsealed Wrath: build 3 stacks, then swap Seal (e.g. to Seal of Justice) to cash them in.",
                "Templar's Bulwark applies Forbearance - it shares the lockout with Divine Shield.",
            },
            stats = { "Hit", "Strength", "Critical Strike", "Attack Power", "Haste", "Agility" },   -- from FLAG PALADIN_3
        },
}
