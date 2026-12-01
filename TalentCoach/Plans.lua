-- =====================================================================
--  Talent Coach - Plans.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Balance/Feral/Resto), why }
--  The tree is CHECKED against your real talent tree in game; where a
--  guide and the game disagree, the game wins (and the Coach tab says so).
--  PREVIEW: druid Feral leveling (PvE) only.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = {
    DRUID = {
        {
            key = "feral_leveling_pve", name = "Feral leveling", mode = "PvE",
            -- written after Blizzard's 2 Nov 2026 druid tree reshuffle; level snapshots
            -- at 10/20/30/40/50/60, spread here one point per level in the page's order
            source = "wowforever.gg · 13 Nov 2026 (after the druid tree reshuffle)",
            points = {
                -- level 10-20
                { "Ferocity",            5, 2, "Cheaper Maul, Swipe and Claw - more attacks per fight." },
                { "Feral Swiftness",     2, 2, "Faster outdoors in Cat form - quicker questing." },
                { "Furor",               3, 2, "Energy or rage when you shift into a form." },
                { "Feral Charge",        1, 2, "Charge in: Cat leaps behind the target, Bear stuns and interrupts." },
                -- level 21-30
                { "Shredding Attacks",   3, 2, "Cheaper Shred and Lacerate." },
                { "Sharpened Claws",     2, 2, "More critical strikes in Cat and Bear form." },
                { "Predatory Discipline", 1, 2, "WoW: Forever talent: changes Ferocious Bite; needed for Shifting Power." },
                { "Savage Fury",         2, 2, "More damage from Claw, Rake, Maul and Swipe." },
                { "Lacerate",            1, 2, "WoW: Forever talent: a stacking bleed with high threat." },
                { "Predatory Strikes",   1, 2, "More attack power in forms, growing with your level." },
                -- level 31-40
                { "Predatory Strikes",   2, 2, "More attack power in forms - the biggest kill-speed boost." },
                { "Leader of the Pack",  1, 2, "+3% critical strike for you and your party." },
                { "Blood Frenzy",        2, 2, "Critical strikes give extra combo points." },
                { "Rend and Tear",       4, 2, "More damage to bleeding targets - pairs with Rake and Lacerate." },
                { "Shifting Power",      1, 2, "Capstone for Cat: turns mana into energy, keeps Cat form going." },
                -- level 41-50
                { "Furor",               2, 2, "Furor to 5/5: always get energy or rage when shifting." },
                { "Primal Bite",         1, 2, "WoW: Forever talent: a bite with extra threat (the Bear capstone)." },
                { "Heart of the Wild",   5, 2, "More Intellect, Strength in Cat, Stamina in Bear." },
                { "Naturalist",          2, 3, "Faster Healing Touch and more physical damage." },
                -- level 51-60
                { "Naturalist",          3, 3, "Naturalist to 5/5." },
                { "Natural Shapeshifter", 3, 3, "Cheaper shapeshifting - shift more often." },
                { "Reflection",          3, 3, "Keep some mana regeneration while casting." },
                { "Gift of Nature",      1, 3, "Stronger healing spells." },
            },
            notes = {
                "Older guides (before 2 Nov) put Furor and Heart of the Wild in Restoration. In the live game they're in Feral - this plan follows the game.",
                "Capstone choice: Shifting Power for Cat damage, Primal Bite if you tank in Bear form.",
                "WoW: Forever change: Berserk was removed - don't wait for it.",
            },
        },
    },
}
