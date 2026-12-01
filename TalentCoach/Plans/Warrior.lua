-- =====================================================================
--  Talent Coach - Plans/Warrior.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Arms/Fury/Protection), why }
--  Optional per build: rotation = { lines }, stats = { "Strength", ... }, notes.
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
            source = "wowforever.gg · 3 Nov 2026 (Arms leveling 1-60, after the Forever talent update)",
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
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Two-Handed Weapon Specialization", 3, 1, "More damage with two-handed weapons." },
                { "Sweeping Strikes",        1, 1, "Hit a second enemy with your next attacks." },
                -- level 31-40
                { "Improved Heroic Strike",  3, 1, "Cheaper Heroic Strike - more of them per fight." },
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
                { "Bloodthrill",             2, 1, "WoW: Forever talent: Rend can open up free Overpowers." },
                { "Improved Slam",           2, 1, "Faster Slam that no longer resets your swing." },
                { "Mortal Strike",           1, 1, "Your big hitting strike - press it on cooldown." },
                -- level 41-50
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                -- level 51-60
                { "Blood Craze",             3, 2, "Heal a little after big hits - less downtime." },
                { "Piercing Howl",           1, 2, "Slow everything around you - stop runners." },
                { "Enrage",                  5, 2, "Getting hit can boost your damage by 10%." },
                { "Lingering Rage",          1, 2, "WoW: Forever talent: Rage lasts longer between pulls." },
            },
            notes = {
                "Spearing Strike and Bloodthrill are WoW: Forever talents - they are not in the old Classic tree.",
                "A slow two-handed weapon with high top-end damage is your biggest upgrade while leveling.",
            },
            rotation = {
                "Open with Charge, then apply Rend.",
                "Use Overpower every time it lights up.",
                "Mortal Strike on cooldown once you have it (level 40).",
                "Heroic Strike only with spare Rage; pull two mobs together for Sweeping Strikes.",
            },
            stats = { "Strength", "Hit", "Critical Strike", "Agility", "Stamina" },
        },
        {
            key = "fury_dps_pve", name = "Fury damage", mode = "PvE",
            -- level 60 raid build (Arms 18 / Fury 33) from wowforever.gg; the site gives no
            -- point order, so Fury is filled first in row order, then Arms
            source = "wowforever.gg · 3 Nov 2026 (Fury raid build, level 60)",
            points = {
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Furious Precision",       3, 2, "WoW: Forever talent: off-hand attacks hit more often." },
                { "Enrage",                  2, 2, "Getting hit can boost your damage." },
                { "Dual Wield Specialization", 5, 2, "Off-hand hits harder and gives more Rage." },
                { "Death Wish",              1, 2, "Big damage cooldown - also makes you immune to Fear." },
                { "Enrage",                  3, 2, "Enrage to 5/5." },
                { "Raging Blows",            1, 2, "WoW: Forever talent: cheaper Cleave and Whirlwind." },
                { "Flurry",                  3, 2, "Attack much faster after a crit." },
                { "Improved Whirlwind",      2, 2, "WoW: Forever talent: Whirlwind comes back sooner, hits harder." },
                { "Bloodthirst",             1, 2, "Your main attack - press it on cooldown." },
                { "Improved Execute",        2, 2, "Cheaper Execute for the end of the fight." },
                { "Improved Rend",           3, 1, "Needed for Deep Wounds." },
                { "Improved Heroic Strike",  2, 1, "Cheaper Heroic Strike to dump spare Rage." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the fight." },
                { "Improved Overpower",      2, 1, "Overpower crits far more often." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Deep Wounds",             3, 1, "Your crits make the target bleed." },
                { "Impale",                  2, 1, "Your ability crits hit much harder." },
            },
            notes = {
                "Dungeon version swaps 1 Improved Execute for Piercing Howl.",
                "Furious Precision, Raging Blows and Improved Whirlwind are WoW: Forever talents.",
            },
            rotation = {
                "Keep Rage for Bloodthirst - it comes first.",
                "Whirlwind when it is ready and Bloodthirst is on cooldown.",
                "Spend extra Rage on Heroic Strike (Cleave on several targets).",
                "Use Death Wish in a safe melee phase; Execute at the end of the fight.",
            },
            stats = { "Hit", "Strength", "Critical Strike", "Agility", "Attack Power", "Stamina" },
        },
        {
            key = "protection_tank_pve", name = "Protection tank", mode = "PvE",
            -- level 60 dungeon build (Arms 11 / Fury 5 / Prot 35) from wowforever.gg; the site
            -- gives no point order, so Protection is filled first in row order, then Arms, then Fury
            source = "wowforever.gg · 3 Nov 2026 (Protection dungeon build, level 60)",
            points = {
                { "Shield Specialization",   5, 3, "Block more often and gain Rage when you block." },
                { "Improved Revenge",        3, 3, "Revenge hits much harder - more threat." },
                { "Anticipation",            2, 3, "More Defense - mobs miss you more." },
                { "Defiance",                3, 3, "More threat in Defensive Stance with a shield." },
                { "Last Stand",              1, 3, "Emergency button: a big burst of extra health." },
                { "Master of Defense",       2, 3, "WoW: Forever talent: dodges and parries give Rage." },
                { "Improved Sunder Armor",   3, 3, "Cheaper Sunder Armor." },
                { "Improved Bloodrage",      2, 3, "More Rage from Bloodrage at the start of a pull." },
                { "Concussion Blow",         1, 3, "Stun a target - stops casters and dangerous mobs." },
                { "Focused Rage",            3, 3, "WoW: Forever talent: all your attacks cost less Rage." },
                { "Bastion",                 5, 3, "WoW: Forever talent: +10% damage with a shield." },
                { "Shield Slam",             1, 3, "Your big threat attack - press it on cooldown." },
                { "Improved Thunder Clap",   3, 3, "Cheaper Thunder Clap for holding packs." },
                { "Vanguard",                1, 3, "WoW: Forever talent: Charge from Defensive Stance." },
                { "Deflection",              5, 1, "More parries, so you take less damage." },
                { "Improved Tactical Mastery", 3, 1, "Keep Rage when you swap stances." },
                { "Improved Charge",         2, 1, "Charge gives more Rage to open the pull." },
                { "Anger Management",        1, 1, "Free Rage over time while in combat." },
                { "Cruelty",                 5, 2, "+5% critical strike chance." },
            },
            notes = {
                "Raid version: Anticipation 5/5, Improved Shield Wall, Improved Overpower; no Thunder Clap or Vanguard.",
                "Save Last Stand and Shield Wall for big hits, not just low health.",
            },
            rotation = {
                "Shield Slam on cooldown, then Revenge whenever it lights up.",
                "Sunder Armor to fill; Thunder Clap on packs.",
                "Heroic Strike with spare Rage; keep Shield Block for dangerous hits.",
            },
            stats = { "Stamina", "Defense", "Armor", "Hit", "Strength" },
        },
        {
            key = "arms_dps_pvp", name = "Arms PvP", mode = "PvP",
            -- level 60 PvP build (Arms 33 / Fury 18) from wowforever.gg; the site gives no
            -- point order, so Arms is filled first in row order, then Fury
            source = "wowforever.gg · 3 Nov 2026 (Arms PvP build, level 60)",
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
                { "Cruelty",                 5, 2, "+5% melee critical strike chance." },
                { "Unbridled Wrath",         5, 2, "Melee hits often give extra Rage." },
                { "Piercing Howl",           1, 2, "Slow everyone around you." },
                { "Blood Craze",             2, 2, "Heal a little after big hits." },
                { "Enrage",                  5, 2, "Getting hit can boost your damage by 10%." },
            },
            notes = {
                "Weaponmaster gives a different bonus per weapon type - read the tooltip for yours.",
            },
            rotation = {
                "Keep Mortal Strike on your focus target.",
                "Hamstring runners; Piercing Howl when several enemies are close.",
                "Overpower after dodges; keep Rage for an interrupt (Pummel).",
                "Hold a defensive answer for the counterattack.",
            },
            stats = { "Strength", "Stamina", "Critical Strike", "Hit", "Agility" },
        },
}
