-- =====================================================================
--  Talent Coach - Plans/Priest.lua
--  Builds, each a list of talent points in order (level 10 = first point).
--  Every point: { talent, ranks, tree (1/2/3 = Discipline/Holy/Shadow), why }
--  Talent names and trees from wowforever.gg's talent data (26 Nov 2026,
--  after the 2 Nov 2026 tree changes). The game's real tree always wins.
-- =====================================================================
local ADDON, ns = ...

ns.Plans = ns.Plans or {}
ns.Plans.PRIEST = {
        {
            key = "shadow_leveling_pve", name = "Shadow leveling", mode = "PvE",
            -- exact level-by-level order from the site's leveling guide (data-curated-order)
            source = "wowforever.gg · 3 Nov 2026 (leveling guide, exact per-level order; talent data 26 Nov 2026)",
            points = {
                -- level 10-20
                { "Wand Specialization",           2, 1, "Wand hits 25% harder - great for finishing enemies cheaply." },
                { "Spirit Tap",                    5, 3, "After a kill, double Spirit for fast mana regen - less drinking." },
                { "Improved Shadow Word: Pain",    2, 3, "Shadow Word: Pain lasts 6 sec longer." },
                { "Shadow Focus",                  2, 3, "Shadow spells miss less often." },
                -- level 21-30
                { "Shadow Focus",                  1, 3, "Shadow Focus to 3/5." },
                { "Shadow Reach",                  2, 3, "Longer range for your Shadow spells." },
                { "Mind Flay",                     1, 3, "Channeled damage that slows - your main filler spell." },
                { "Improved Mind Flay",            2, 3, "WoW: Forever talent: each Mind Flay tick hits harder." },
                { "Vampiric Embrace",              1, 3, "Your Shadow damage heals you and your party." },
                { "Shadow Weaving",                3, 3, "Your Shadow spells stack up bonus Shadow damage." },
                -- level 31-40
                { "Shadow Focus",                  2, 3, "Shadow Focus to 5/5." },
                { "Dark Inspiration",              4, 3, "WoW: Forever talent: Mind Blast and Mind Flay boost party Spirit." },
                { "Darkness",                      4, 3, "+10% Shadow damage." },
                -- level 41-50
                { "Darkness",                      1, 3, "Darkness to 5/5." },
                { "Shadowform",                    1, 3, "Capstone: more Shadow damage, cheaper spells, less damage taken." },
                { "Power in Light",                5, 1, "WoW: Forever talent: Smite and Penance hit harder on dotted foes." },
                { "Holy Precision",                3, 1, "WoW: Forever talent: Holy spells miss less often." },
                -- level 51-60
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Mental Agility",                3, 1, "Cheaper Smite, Holy Fire and instant spells." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Mental Strength",               3, 1, "+10% Intellect - a bigger mana pool." },
            },
            notes = {
                "Keep an up-to-date wand: it shortens fights and lets Spirit Tap refill your mana.",
                "WoW: Forever: Vampiric Embrace heals the party for 10% of your Shadow damage, you get double.",
            },
            rotation = {
                "Shadow Word: Pain first, then open with Mind Blast.",
                "Mind Flay as your filler between other spells.",
                "Finish the enemy with your wand so mana can recover.",
                "Power Word: Shield yourself before taking hits.",
            },
            stats = {
                "Spirit",
                "Spell Damage",
                "Intellect",
                "Stamina",
            },
        },
        {
            key = "shadow_dps_pve", name = "Shadow damage", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Shadow Focus",                  5, 3, "Shadow spells miss less often." },
                { "Improved Shadow Word: Pain",    2, 3, "Shadow Word: Pain lasts 6 sec longer." },
                { "Shadow Reach",                  1, 3, "Longer range for your Shadow spells." },
                { "Improved Mind Blast",           2, 3, "Mind Blast comes back 2.5 sec sooner." },
                { "Mind Flay",                     1, 3, "Channeled damage that slows - your main filler spell." },
                -- level 21-30
                { "Improved Mind Flay",            2, 3, "WoW: Forever talent: each Mind Flay tick hits harder." },
                { "Improved Mind Blast",           2, 3, "Improved Mind Blast to 4/5." },
                { "Vampiric Embrace",              1, 3, "Your Shadow damage heals you and your party." },
                { "Shadow Weaving",                3, 3, "Your Shadow spells stack up bonus Shadow damage." },
                { "Dark Inspiration",              2, 3, "WoW: Forever talent: Mind Blast and Mind Flay boost party Spirit." },
                -- level 31-40
                { "Dark Inspiration",              3, 3, "Dark Inspiration to 5/5." },
                { "Improved Mind Blast",           1, 3, "Improved Mind Blast to 5/5." },
                { "Darkness",                      5, 3, "+10% Shadow damage." },
                { "Shadowform",                    1, 3, "Capstone: more Shadow damage, cheaper spells, less damage taken." },
                -- level 41-50
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                { "Mental Strength",               5, 1, "+10% Intellect - a bigger mana pool." },
                -- level 51-60
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Mental Agility",                3, 1, "Cheaper Smite, Holy Fire and instant spells." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Silent Resolve",                3, 1, "Less threat from your spells and shorter stuns and fears on you." },
            },
            notes = {
                "Dark Inspiration does not stack with another Shadow Priest's in the same party.",
                "Healing means leaving Shadowform - budget the mana and the lost damage.",
            },
            rotation = {
                "Shadowform on, Vampiric Embrace on the target.",
                "Keep Shadow Word: Pain on long-lived targets.",
                "Mind Blast on cooldown, Mind Flay as filler.",
                "Inner Focus for a free, likely-crit Mind Blast.",
            },
            stats = {
                "Spell Damage",
                "Spell Hit",
                "Intellect",
                "Spirit",
                "Spell Critical Strike",
            },
        },
        {
            key = "holy_heal_pve", name = "Holy healing", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 Raids build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Improved Renew",                3, 2, "Renew heals 15% more." },
                { "Holy Specialization",           5, 2, "More critical strikes with Holy spells." },
                { "Divine Fury",                   3, 2, "Faster Smite, Holy Fire, Heal and Greater Heal casts." },
                -- level 21-30
                { "Divine Fury",                   2, 2, "Divine Fury to 5/5." },
                { "Inspiration",                   3, 2, "Your critical heals give the target extra armor." },
                { "Improved Healing",              3, 2, "Your main heals cost 15% less mana." },
                { "Holy Reach",                    1, 2, "Longer range for Smite and bigger Prayer of Healing radius." },
                { "Spirit of Redemption",          1, 2, "On death you can keep healing for 15 sec." },
                -- level 31-40
                { "Spiritual Guidance",            4, 2, "More healing from your Spirit." },
                { "Spiritual Healing",             3, 2, "All your heals are 10% stronger." },
                { "Litany of Light",               2, 2, "WoW: Forever talent: get mana back when you switch heals." },
                { "Prayer of Mending",             1, 2, "WoW: Forever capstone: a heal that jumps between allies." },
                -- level 41-50
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                { "Mental Strength",               5, 1, "+10% Intellect - a bigger mana pool." },
                -- level 51-60
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Improved Power Word: Shield",   3, 1, "Power Word: Shield absorbs 20% more damage." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Mental Agility",                3, 1, "Cheaper Smite, Holy Fire and instant spells." },
            },
            notes = {
                "WoW: Forever capstone Prayer of Mending jumps up to 5 times - place it before damage, not after.",
                "Litany of Light rewards switching between different heals.",
            },
            rotation = {
                "Put Prayer of Mending on a target before damage comes in.",
                "Heal (or Greater Heal) for steady damage, Flash Heal for emergencies.",
                "Prayer of Healing only when several party members are hurt.",
                "Renew on players who will keep taking damage.",
            },
            stats = {
                "Healing Power",
                "Spirit",
                "Intellect",
                "Mana per 5 sec",
                "Stamina",
            },
        },
        {
            key = "shadow_dps_pvp", name = "Shadow PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            source = "wowforever.gg · 3 Nov 2026 (level 60 PvP build; point order ours, not the site's)",
            points = {
                -- level 10-20
                { "Shadow Focus",                  2, 3, "Shadow spells miss less often." },
                { "Blackout",                      3, 3, "Shadow spells can stun the target for 3 sec." },
                { "Improved Shadow Word: Pain",    2, 3, "Shadow Word: Pain lasts 6 sec longer." },
                { "Shadow Reach",                  2, 3, "Longer range for your Shadow spells." },
                { "Blackout",                      1, 3, "Blackout to 4/5." },
                { "Mind Flay",                     1, 3, "Channeled damage that slows - your main filler spell." },
                -- level 21-30
                { "Improved Mind Flay",            2, 3, "WoW: Forever talent: each Mind Flay tick hits harder." },
                { "Blackout",                      1, 3, "Blackout to 5/5." },
                { "Improved Mind Blast",           1, 3, "Mind Blast comes back 2.5 sec sooner." },
                { "Vampiric Embrace",              1, 3, "Your Shadow damage heals you and your party." },
                { "Shadow Weaving",                3, 3, "Your Shadow spells stack up bonus Shadow damage." },
                { "Improved Mind Blast",           2, 3, "Improved Mind Blast to 3/5." },
                -- level 31-40
                { "Improved Mind Blast",           2, 3, "Improved Mind Blast to 5/5." },
                { "Improved Psychic Scream",       2, 3, "Psychic Scream comes back 4 sec sooner." },
                { "Darkness",                      4, 3, "+10% Shadow damage." },
                { "Silence",                       1, 3, "Silence the target and stop their cast." },
                { "Shadowform",                    1, 3, "Capstone: more Shadow damage, cheaper spells, less damage taken." },
                -- level 41-50
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                { "Twilight Focus",                3, 2, "Less spell pushback when you are hit while casting." },
                { "Improved Renew",                2, 2, "Renew heals 15% more." },
                -- level 51-60
                { "Holy Specialization",           2, 2, "More critical strikes with Holy spells." },
                { "Spell Warding",                 5, 2, "Take 10% less spell damage." },
                { "Blessed Recovery",              3, 2, "Heals you back after big hits." },
            },
            notes = {
                "Shadow Word: Death backlash is 30% of your max health if the target survives.",
                "Healing needs you to leave Shadowform - pick the moment carefully.",
            },
            rotation = {
                "Shadowform, then Shadow Word: Pain and Vampiric Embrace on your target.",
                "Mind Blast on cooldown, Mind Flay to slow and finish.",
                "Psychic Scream and Silence to stop healers and casters.",
                "Shield yourself and keep your dots on several targets.",
            },
            stats = {
                "Stamina",
                "Spell Damage",
                "Spell Hit",
                "Intellect",
                "Spell Critical Strike",
            },
        },
}
