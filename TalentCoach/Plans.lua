-- =====================================================================
--  Talent Coach - Plans.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  tree: 1/2/3 = left/middle/right classic tree (Druid: Balance/Feral/Resto)
--  agree: how many of the sources take this talent by level 60
--  PREVIEW: druid Feral leveling (PvE) only - from 3 WoW: Forever guides.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = {
    DRUID = {
        {
            key = "feral_leveling_pve", name = "Feral leveling", mode = "PvE",
            sources = {
                "classicwowforever.com (22 Nov 2026, client 1.60.1)",
                "Maxroll via timesaver.gg (3 Nov 2026)",
                "theforeverguides.com (24 Nov 2026)",
            },
            -- in order; each entry = { talent, ranks, tree, agree, why }
            points = {
                { "Ferocity",             5, 2, 3, "Cheaper Maul, Swipe and Claw - more attacks per fight." },
                { "Feral Swiftness",      2, 2, 3, "Faster outside of combat in Cat form: quicker questing." },
                { "Feral Instinct",       3, 2, 3, "More threat in Bear and stealth in Cat form." },
                { "Feral Charge",         1, 2, 3, "Charge in: Cat leaps behind the target, Bear stuns and interrupts." },
                { "Savage Fury",          2, 2, 3, "More damage from Claw, Rake, Maul and Swipe." },
                { "Sharpened Claws",      2, 2, 3, "More critical strikes in Cat and Bear form." },
                { "Lacerate",             1, 2, 1, "New in WoW: Forever: a stacking bleed with high threat. Guides split - see notes." },
                { "Predatory Strikes",    3, 2, 3, "More attack power in forms, growing with your level. Biggest kill-speed boost." },
                { "Shredding Attacks",    1, 2, 3, "Cheaper Shred and Lacerate." },
                { "Leader of the Pack",   1, 2, 3, "+3% critical strike for you and your party." },
                { "Shredding Attacks",    1, 2, 3, "Cheaper Shred and Lacerate." },
                { "Natural Instinct",     2, 2, 2, "Part of your Intellect becomes healing power - self-heals between fights." },
                { "Predatory Discipline", 1, 2, 2, "New in WoW: Forever: changes Ferocious Bite; needed for Shifting Power." },
                { "Rend and Tear",        5, 2, 3, "More damage to bleeding targets - pairs with Rake and Lacerate." },
                { "Shifting Power",       1, 2, 2, "Turns mana into energy - keeps Cat form going longer." },
                { "Blood Frenzy",         2, 2, 3, "Critical strikes give extra combo points." },
                { "Thick Hide",           3, 2, 1, "More armor: safer leveling. Only one guide takes it." },
                { "Heart of the Wild",    5, 3, 3, "More Intellect, Strength in Cat, Stamina in Bear. Moved to Restoration in WoW: Forever." },
                { "Naturalist",           5, 3, 3, "Faster Healing Touch and more physical damage." },
                { "Furor",                5, 3, 3, "Rage or energy when you shift into a form." },
            },
            notes = {
                "Lacerate (level 25): the guides split. Great if you tank in Bear form; for Cat leveling two guides take Predatory Discipline earlier instead. Either is fine.",
                "WoW: Forever change: Berserk was removed - don't wait for it at 31.",
                "WoW: Forever change: Heart of the Wild is now in the Restoration tree. You'll take it after level 43.",
                "Ferocity first is the common pick; one guide starts with Furor instead.",
            },
        },
    },
}
