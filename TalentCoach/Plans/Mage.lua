-- =====================================================================
--  Talent Coach - Plans/Mage.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Arcane/Fire/Frost), why }
--  Optional per build: rotation = { lines }, stats = { "Intellect", ... }, notes.
--  The game's real tree always wins: talents are matched by name, live.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.MAGE = {
    {
        key = "frost_leveling_pve", name = "Frost leveling", mode = "PvE",
        -- the guide gives snapshots at 10/20/30/40/50/60; spread here one point
        -- per level, keeping each snapshot's talents inside its 10-level window
        source = "wowforever.gg · 3 Nov 2026 (Frost leveling guide 1-60)",
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts - more damage per minute." },
            { "Frostbite",             3, 3, "Frost spells can freeze the target in place." },
            { "Permafrost",            3, 3, "Your chill effects last longer and slow harder." },
            -- level 21-30
            { "Ice Lance",             1, 3, "Instant spell that hits frozen targets very hard." },
            { "Frost Channeling",      3, 3, "Cheaper Frost spells - longer between drinks." },
            { "Improved Blizzard",     1, 3, "Blizzard slows enemies - safer group pulls." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - an emergency escape." },
            { "Arctic Reach",          1, 3, "Longer Frostbolt range and a wider Frost Nova." },
            -- level 31-40
            { "Arctic Reach",          1, 3, "Arctic Reach to 2/2." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - free Ice Lance hits." },
            { "Cold Snap",             1, 3, "Resets your Frost cooldowns, like a second Frost Nova." },
            { "Ice Shards",            5, 3, "Much bigger critical strikes with Frost spells." },
            { "Ice Barrier",           1, 3, "A damage shield that also boosts your Frost damage." },
            -- level 41-50
            { "Improved Channeling",   5, 1, "Arcane Missiles can no longer be pushed back by damage." },
            { "Missile Barrage",       2, 1, "Frostbolt can proc a fast, free Arcane Missiles." },
            { "Arcane Concentration",  3, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  2, 1, "Arcane Concentration to 5/5 - more free casts." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Resilience",     1, 1, "Extra armor based on your Intellect." },
            { "Arcane Meditation",     3, 1, "Keep some mana regeneration while casting." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target." },
        },
        notes = {
            "WoW: Forever change: Ice Lance does 200% more damage to frozen targets (was 300%).",
            "WoW: Forever change: Ice Lance and Fire Blast share an 8 second cooldown.",
            "WoW: Forever change: Ice Barrier gives +15% Frost damage for a minute, +5% more while it holds.",
        },
        rotation = {
            "Open with Frostbolt from max range.",
            "When the target gets close, Frost Nova and step back.",
            "Spend the frozen window on Ice Lance (Shatter crits), then Frostbolt again.",
            "Groups: Frost Nova, back off, then Blizzard - keep an escape ready.",
            "Keep Ice Barrier up between pulls; Ice Block and Cold Snap are your safety net.",
        },
        stats = { "Intellect", "Spell Power", "Stamina", "Spirit", "Critical Strike" },
    },
    {
        key = "frost_dps_pve", name = "Frost damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Frost raid preset)",
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts - your main damage spell." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Ice Shards",            3, 3, "Bigger critical strikes with Frost spells." },
            -- level 21-30
            { "Ice Shards",            2, 3, "Ice Shards to 5/5." },
            { "Frost Channeling",      3, 3, "Cheaper Frost spells and less threat." },
            { "Ice Lance",             1, 3, "Instant spell that hits frozen targets very hard." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - an emergency escape." },
            -- level 31-40
            { "Arctic Reach",          2, 3, "Longer Frostbolt and Blizzard range, wider Frost Nova." },
            { "Cold Snap",             1, 3, "Resets your Frost cooldowns." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - more Ice Lance damage." },
            { "Improved Cone of Cold", 3, 3, "Stronger Cone of Cold." },
            { "Winter's Chill",        2, 3, "Frostbolt builds stacks that power up your next Cone of Cold." },
            -- level 41-50
            { "Winter's Chill",        3, 3, "Winter's Chill to 5/5." },
            { "Ice Barrier",           1, 3, "A shield that also gives +15% Frost damage for a minute." },
            { "Improved Channeling",   5, 1, "Arcane Missiles can no longer be pushed back by damage." },
            { "Arcane Concentration",  1, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  4, 1, "Arcane Concentration to 5/5 - more free casts." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Incineration",          4, 2, "More critical strikes on Ice Lance and Fire Blast." },
        },
        notes = {
            "WoW: Forever change: Ice Barrier is a damage cooldown too - cast it before big burn windows.",
            "Dungeon preset trades Winter's Chill for Improved Blizzard, Permafrost and Improved Frost Nova.",
        },
        rotation = {
            "Cast Ice Barrier before the pull for the Frost damage bonus.",
            "Frostbolt is your main spell - keep casting it.",
            "Use Ice Lance only on frozen targets or Fingers of Frost procs.",
            "Recast Ice Barrier when it breaks or the bonus runs out.",
            "Close to the target with 5 Winter's Chill stacks? Spend them on Cone of Cold.",
        },
        stats = { "Spell Power", "Hit", "Intellect", "Critical Strike", "Stamina" },
    },
    {
        key = "fire_dps_pve", name = "Fire damage", mode = "PvE",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Fire raid preset)",
        points = {
            -- level 10-20
            { "Incineration",          5, 2, "More critical strikes on Scorch and Fire Blast." },
            { "Ignite",                5, 2, "Fire crits leave a burn that deals extra damage." },
            { "Pyroblast",             1, 2, "A big hard-hitting opener." },
            -- level 21-30
            { "Burning Soul",          3, 2, "Less cast pushback and less threat on Fire spells." },
            { "Accelerant",            2, 2, "Faster Fireball casts." },
            { "Heating Up",            1, 2, "Fire spell procs that set up your next Pyroblast." },
            { "Improved Scorch",       3, 2, "Scorch makes the target take more Fire damage." },
            { "Critical Mass",         1, 2, "More critical strikes with Fire spells." },
            -- level 31-40
            { "Critical Mass",         2, 2, "Critical Mass to 3/3." },
            { "Master of Elements",    3, 2, "Spell crits refund part of their mana cost." },
            { "Fire Power",            3, 2, "More Fire damage for each of your burns on the target." },
            { "Accelerant",            1, 2, "Accelerant to 3/5." },
            { "Combustion",            1, 2, "Cooldown that stacks Fire critical strike chance." },
            -- level 41-50
            { "Accelerant",            2, 2, "Accelerant to 5/5." },
            { "Flame Throwing",        2, 2, "Longer range on Fire spells." },
            { "Improved Fire Blast",   1, 2, "Faster Fire Blast cooldown." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Improved Channeling",   2, 1, "Arcane Missiles can no longer be pushed back by damage." },
            -- level 51-60
            { "Improved Channeling",   3, 1, "Improved Channeling to 5/5." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Concentration",  5, 1, "Chance for your next spell to cost no mana." },
        },
        notes = {
            "Fire is mana hungry and threat heavy - watch the threat meter on early pulls.",
            "WoW: Forever change: Fire Blast shares an 8 second cooldown with Ice Lance.",
        },
        rotation = {
            "Open with Pyroblast while the tank builds threat.",
            "Keep Improved Scorch stacks on the boss.",
            "Fireball as your filler; use Heating Up procs on Pyroblast.",
            "Pop Combustion when you can keep casting for its whole duration.",
        },
        stats = { "Spell Power", "Hit", "Critical Strike", "Intellect", "Stamina" },
    },
    {
        key = "frost_dps_pvp", name = "Frost PvP", mode = "PvP",
        -- calculator preset gives only the final 51-point build; order is ours
        source = "wowforever.gg · 3 Nov 2026 (talent calculator Frost PvP preset)",
        points = {
            -- level 10-20
            { "Improved Frostbolt",    5, 3, "Faster Frostbolt casts." },
            { "Frostbite",             3, 3, "Frost spells can freeze the target in place." },
            { "Permafrost",            3, 3, "Longer, stronger slows - kite melee players." },
            -- level 21-30
            { "Improved Frost Nova",   2, 3, "Shorter Frost Nova cooldown - root more often." },
            { "Ice Lance",             1, 3, "Instant burst on frozen targets." },
            { "Precision",             3, 3, "+6% spell hit - fewer resisted casts." },
            { "Shatter",               3, 3, "Much higher critical strike chance on frozen targets." },
            { "Ice Block",             1, 3, "Become immune for a few seconds - escape a kill." },
            -- level 31-40
            { "Cold Snap",             1, 3, "Resets Frost Nova, Ice Block and Ice Barrier." },
            { "Fingers of Frost",      2, 3, "Chance to treat targets as frozen - more Ice Lance burst." },
            { "Arctic Reach",          2, 3, "Longer Frostbolt range and a wider Frost Nova." },
            { "Ice Shards",            3, 3, "Bigger critical strikes with Frost spells." },
            { "Frost Warding",         2, 3, "More armor from Frost Armor and a stronger Ice Barrier." },
            -- level 41-50
            { "Ice Barrier",           1, 3, "A damage shield on a short cooldown." },
            { "Improved Channeling",   5, 1, "Arcane Missiles can no longer be pushed back by damage." },
            { "Arcane Concentration",  4, 1, "Chance for your next spell to cost no mana." },
            -- level 51-60
            { "Arcane Concentration",  1, 1, "Arcane Concentration to 5/5." },
            { "Arcane Subtlety",       2, 1, "Targets resist your spells less often." },
            { "Arcane Resilience",     3, 1, "Armor equal to 75% of your Intellect - less melee damage." },
            { "Arcane Shielding",      2, 1, "Mana Shield costs less mana; Mage Armor gives more resistance." },
            { "Improved Counterspell", 2, 1, "Counterspell also silences the target." },
        },
        notes = {
            "WoW: Forever change: Ice Lance and Fire Blast share an 8 second cooldown - pick one.",
            "Keep Blink and Ice Block as separate escapes; Cold Snap gives a second Ice Block.",
        },
        rotation = {
            "Slow the target with Frostbolt and keep distance.",
            "Frost Nova when they reach you, then Ice Lance or Frostbolt for Shatter crits.",
            "Counterspell healers and big casts.",
            "Ice Barrier on cooldown; Blink, then Ice Block, then Cold Snap when focused.",
        },
        stats = { "Stamina", "Spell Power", "Intellect", "Hit", "Critical Strike" },
    },
}
