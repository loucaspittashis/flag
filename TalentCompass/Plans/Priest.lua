-- =====================================================================
--  Talent Compass - Plans/Priest.lua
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
            -- adjusted: Shadow Reach 2 -> Improved Mind Blast 2 at levels 24-25 (same row, same reach):
            -- Mind Blast every 7 sec instead of 8 is damage on every pull, 20% more range is not (sim 41.8 -> 42.8)
            -- kept: Dark Inspiration (row filler to reach Darkness, and Spirit for you after every Mind
            -- Blast - less drinking), Shadow Focus (+hit vs. higher-level and elite quest mobs),
            -- Improved Power Word: Shield and Mental Agility (a shield on every pull is a leveling priest's
            -- armor and Mental Agility makes it cheap; quest mobs die in a few casts, so Improved Mind Blast
            -- past 2/5 adds less than the sim's raid-length fight assumes)
            -- kept (cross-check): Wowhead's Shadow leveling build (8 Nov 2026) shares the Shadow core (Spirit Tap,
            -- Mind Flay, Shadow Weaving, Vampiric Embrace, Darkness, Shadowform) but reaches Darkness with
            -- Silence and Devouring Contagion instead of Dark Inspiration, takes Improved Mind Blast 4, and in
            -- Discipline/Holy takes Silent Resolve, Twilight Focus and Mental Strength 5 instead of the shield
            -- talents and Inner Focus. Ours stays: the kept reasons above are about solo questing, where
            -- Silence and Silent Resolve's threat cut do little and a shield on every pull also stops pushback.
            source = "wowforever.gg · 3 Nov 2026 (leveling guide, exact per-level order; talent data 26 Nov 2026) · checked against Wowhead (8 Nov 2026, differs - see kept) and talentsforever.com pick rates · adjusted",
            points = {
                -- level 10-20
                { "Wand Specialization",           2, 1, "Wand hits 25% harder - great for finishing enemies cheaply." },
                { "Spirit Tap",                    5, 3, "After a kill, double Spirit for fast mana regen - less drinking." },
                { "Improved Shadow Word: Pain",    2, 3, "Shadow Word: Pain lasts 6 sec longer." },
                { "Shadow Focus",                  2, 3, "Shadow spells miss less often." },
                -- level 21-30
                { "Shadow Focus",                  1, 3, "Shadow Focus to 3/5." },
                { "Improved Mind Blast",           2, 3, "Mind Blast comes back 1 sec sooner - faster kills." },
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
                -- adjusted: the guide took Power in Light 5 and Holy Precision 3 (Smite,
                -- Penance and Holy hit - spells a Shadowform leveler doesn't cast); those
                -- 8 points go to Twin Disciplines 5 and Improved Power Word: Shield 3.
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: Shadow Word: Pain and shields 5% stronger." },
                { "Mental Strength",               3, 1, "+10% Intellect - a bigger mana pool." },
                -- level 51-60
                { "Improved Power Word: Shield",   3, 1, "Power Word: Shield absorbs 20% more - fewer deaths, less drinking." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Mental Agility",                3, 1, "Cheaper instant spells like Shadow Word: Pain and shields." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
            },
            notes = {
                "Keep an up-to-date wand: it shortens fights and lets Spirit Tap refill your mana.",
                "WoW: Forever: Vampiric Embrace heals the party for 10% of your Shadow damage, you get double.",
            },
            optional = {
                { "Shadow Reach",                  2, 3, "20% more range for Shadow spells - pull from farther away.", instead = "Improved Mind Blast" },
            },
            stats = { "Hit", "Spell Power", "Intellect", "Critical Strike", "Haste", "Mana per 5" },   -- from FLAG PRIEST_3
        },
        {
            key = "shadow_dps_pve", name = "Shadow damage", mode = "PvE",
            -- the guides give only the finished 51-point build; the order here is ours, row by row
            -- adjusted (cross-check): now the Wowhead raid build talent for talent (Icy Veins differs only by
            -- Silence 1 for the 2nd Shadow Reach point). Improved Mind Blast 5 -> 4 (Mind Blast at 6 sec fits
            -- exactly four 1.5 sec casts; 5.5 sec doesn't let you cast it more often), Mental Agility 3 +
            -- Inner Focus 1 + Mental Strength 5th point -> Devouring Contagion 2 (half-cost Devouring Plague,
            -- spreads on death; 90% of Shadow builds take it) and Twilight Focus 3 (raid damage pushes back
            -- Mind Blast; both guides take it). Shadow Reach 2 as on Wowhead.
            source = "wowforever.gg · Wowhead (raid build, 4 Nov 2026) · close to Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Shadow Focus",                  5, 3, "Shadow spells miss less often." },
                { "Improved Shadow Word: Pain",    2, 3, "Shadow Word: Pain lasts 6 sec longer." },
                { "Shadow Reach",                  2, 3, "20% more range - stand back from boss splash." },
                { "Improved Mind Blast",           1, 3, "Mind Blast comes back 0.5 sec sooner." },
                { "Mind Flay",                     1, 3, "Channeled damage that slows - your main filler spell." },
                -- level 21-30
                { "Improved Mind Flay",            2, 3, "WoW: Forever talent: each Mind Flay tick hits harder." },
                { "Improved Mind Blast",           3, 3, "Improved Mind Blast to 4/5 - Mind Blast every 6 sec, four casts between. The 5th point gains no extra Mind Blasts." },
                { "Vampiric Embrace",              1, 3, "Your Shadow damage heals you and your party." },
                { "Shadow Weaving",                3, 3, "Your Shadow spells stack up bonus Shadow damage." },
                { "Devouring Contagion",           1, 3, "Devouring Plague costs 25% less mana." },
                -- level 31-40
                { "Devouring Contagion",           1, 3, "Devouring Contagion to 2/2 - half-cost Devouring Plague that spreads when its target dies." },
                { "Dark Inspiration",              3, 3, "WoW: Forever talent: Mind Blast and Mind Flay boost party Spirit." },
                { "Darkness",                      5, 3, "+10% Shadow damage." },
                { "Shadowform",                    1, 3, "Capstone: more Shadow damage, cheaper spells, less damage taken." },
                -- level 41-50
                { "Dark Inspiration",              2, 3, "Dark Inspiration to 5/5." },
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                { "Silent Resolve",                3, 1, "30% less threat from your spells and shorter stuns and fears on you." },
                -- level 51-60
                { "Mental Strength",               2, 1, "+4% Intellect - a bigger mana pool." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Mental Strength",               2, 1, "Mental Strength to 4/5 - +8% Intellect." },
                { "Twilight Focus",                3, 2, "70% chance raid damage doesn't push back your casts." },
            },
            optional = {
                { "Inner Focus",                   1, 1, "Cooldown: a free spell with more crit - a tiny damage gain.", instead = "Mental Strength" },
            },
            notes = {
                "Dark Inspiration does not stack with another Shadow Priest's in the same party.",
                "Healing means leaving Shadowform - budget the mana and the lost damage.",
                "Need an interrupt? Silence (1 point) can replace the 2nd Shadow Reach point once you have 20 Shadow points - Icy Veins takes it.",
            },
            stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG PRIEST_3
        },
        {
            key = "holy_heal_pve", name = "Holy healing", mode = "PvE",
            -- the guides give only the finished 51-point build; the order here is ours, row by row
            -- adjusted (cross-check): now the Wowhead raid build talent for talent. Holy Reach 1 -> Holy Binding 1
            -- (Wowhead, 63% of Holy builds vs 33%, sim +0.5); Improved Power Word: Shield 3 -> Spiritual Guidance
            -- 5th point + Twilight Focus 2 (more healing from Spirit, and raid damage pushes back Heal and Greater
            -- Heal; a raid Holy priest rarely shields). Icy Veins (4 Nov) takes Silent Resolve 3, Holy Nova and
            -- Searing Light instead of Mental Agility, Twilight Focus and Holy Binding.
            source = "wowforever.gg · Wowhead (raid build, 28 Nov 2026) · close to Icy Veins (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Improved Renew",                3, 2, "Renew heals 15% more." },
                { "Holy Specialization",           5, 2, "More critical strikes with Holy spells." },
                { "Divine Fury",                   3, 2, "Faster Smite, Holy Fire, Heal and Greater Heal casts." },
                -- level 21-30
                { "Divine Fury",                   2, 2, "Divine Fury to 5/5." },
                { "Inspiration",                   3, 2, "Your critical heals give the target extra armor." },
                { "Improved Healing",              3, 2, "Your main heals cost 15% less mana." },
                { "Holy Binding",                  1, 2, "Flash Heal on others also heals you for half - covers raid splash on you." },
                { "Spirit of Redemption",          1, 2, "On death you can keep healing for 15 sec." },
                -- level 31-40
                { "Spiritual Guidance",            4, 2, "More healing from your Spirit." },
                { "Spiritual Healing",             3, 2, "All your heals are 10% stronger." },
                { "Litany of Light",               2, 2, "WoW: Forever talent: get mana back when you switch heals." },
                { "Prayer of Mending",             1, 2, "WoW: Forever capstone: a heal that jumps between allies." },
                -- level 41-50
                { "Spiritual Guidance",            1, 2, "Spiritual Guidance to 5/5 - healing +25% of your Spirit." },
                { "Twilight Focus",                2, 2, "47% chance damage doesn't push back your Heal and Greater Heal." },
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                -- level 51-60
                { "Mental Strength",               5, 1, "+10% Intellect - a bigger mana pool." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Mental Agility",                3, 1, "Renew and other instant spells cost 10% less." },
            },
            notes = {
                "WoW: Forever capstone Prayer of Mending jumps up to 5 times - place it before damage, not after.",
                "Litany of Light rewards switching between different heals.",
            },
            optional = {
                { "Holy Reach",                    1, 2, "Bigger Prayer of Healing radius - if your group spreads out.", instead = "Holy Binding" },
                { "Improved Power Word: Shield",   3, 1, "Shields absorb 20% more - if you shield the tank a lot.", instead = "Mental Agility" },
            },
            stats = { "Mana per 5", "Healing Power", "Spirit", "Intellect", "Haste", "Critical Strike" },   -- from FLAG PRIEST_2
        },
        {
            key = "shadow_dps_pvp", name = "Shadow PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours: the site's leveling order where it overlaps, then row by row
            -- adjusted: Improved Renew 2 -> Silent Resolve 2 (Renew can't be cast in Shadowform; 10% shorter
            -- stuns, fears and silences work all the time; Holy Specialization 2 stays as the Holy row filler
            -- for Spell Warding and Blessed Recovery)
            -- kept: Twin Disciplines 5 (+5% Shadow Word: Pain and shields, always on) over Spirit Tap, which
            -- needs a kill and was valued at leveling kill rates (sim_data: PvP hand value added)
            -- adjusted (cross-check): Improved Mind Blast 5 -> 4 and Darkness 4 -> 5 (the site had Darkness at
            -- 4/5, which reads +8% Shadow damage; Wowhead's PvP build takes Darkness 5 and Improved Mind Blast
            -- at most 4 - the 5th point only moves Mind Blast from 6 to 5.5 sec)
            -- kept (cross-check): Wowhead's PvP build (4 Nov, written as "a starting point") spends 14 points on
            -- Shadow Focus 5/5, Devouring Contagion 2, Silent Resolve 3/3, Martyrdom 2, Improved Power Word:
            -- Shield 3 and Meditation 3 (and no Improved Mind Blast); ours keeps Improved Mind Blast 4 (burst)
            -- and takes Holy's Spell Warding 5 (10% less spell damage, always on) and Blessed Recovery 3 -
            -- same Shadow core (Blackout, Improved Psychic Scream, Silence, Shadowform), different defensive half
            source = "wowforever.gg · 3 Nov 2026 (level 60 PvP build; point order ours, not the site's) · close to Wowhead in the Shadow tree (PvP build, 4 Nov 2026) · checked against talentsforever.com pick rates · adjusted · simulated",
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
                { "Improved Mind Blast",           1, 3, "Mind Blast comes back 0.5 sec sooner." },
                { "Vampiric Embrace",              1, 3, "Your Shadow damage heals you and your party." },
                { "Shadow Weaving",                3, 3, "Your Shadow spells stack up bonus Shadow damage." },
                { "Improved Mind Blast",           2, 3, "Improved Mind Blast to 3/5." },
                -- level 31-40
                { "Improved Mind Blast",           1, 3, "Improved Mind Blast to 4/5 - Mind Blast every 6 sec." },
                { "Improved Psychic Scream",       2, 3, "Psychic Scream comes back 4 sec sooner." },
                { "Silence",                       1, 3, "Silence the target and stop their cast." },
                { "Darkness",                      5, 3, "+10% Shadow damage." },
                { "Shadowform",                    1, 3, "Capstone: more Shadow damage, cheaper spells, less damage taken." },
                -- level 41-50
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells deal and heal 5% more." },
                { "Twilight Focus",                3, 2, "Less spell pushback when you are hit while casting." },
                { "Silent Resolve",                2, 1, "Stuns, fears and silences on you end 10% sooner." },
                -- level 51-60
                { "Holy Specialization",           2, 2, "Row filler: opens Spell Warding and Blessed Recovery." },
                { "Spell Warding",                 5, 2, "Take 10% less spell damage." },
                { "Blessed Recovery",              3, 2, "Heals you back after big hits." },
            },
            notes = {
                "Shadow Word: Death backlash is 30% of your max health if the target survives.",
                "Healing needs you to leave Shadowform - pick the moment carefully.",
            },
            optional = {
                { "Improved Renew",                2, 2, "Renew heals 15% more, if you often leave Shadowform to heal.", instead = "Silent Resolve" },
            },
            stats = { "Hit", "Spell Power", "Critical Strike", "Haste", "Intellect", "Mana per 5" },   -- from FLAG PRIEST_3
        },
        {
            key = "discipline_heal_pve", name = "Discipline healing", mode = "PvE",
            -- the site gives only the finished 51-point build; the order here is ours
            -- kept (cross-check): the Discipline tree is Wowhead's (23 Nov) and Icy Veins' (4 Nov) point for point;
            -- Holy matches Wowhead except the 20th Holy point (a row filler): Wowhead takes Blessed Recovery 1,
            -- Icy Veins Holy Reach 1 as here - both small, Holy Binding stays the optional pick (sim +0.5)
            source = "wowforever.gg · 13 Nov 2026 (Priest class page, level 60 Discipline Raids build; point order ours) · close to Wowhead (raid build, 23 Nov 2026; 50 of 51 points) · Icy Veins Discipline tree (4 Nov 2026) · checked against talentsforever.com pick rates · simulated",
            points = {
                -- level 10-20
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells like Renew and shields heal 5% more." },
                { "Mental Strength",               5, 1, "+10% Intellect - a bigger mana pool." },
                { "Improved Power Word: Shield",   1, 1, "Power Word: Shield absorbs more damage." },
                -- level 21-30
                { "Improved Power Word: Shield",   2, 1, "Improved Power Word: Shield to 3/3." },
                { "Mental Agility",                3, 1, "Cheaper instant spells - shields and Renew cost 10% less." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Soul Warding",                  1, 1, "WoW: Forever talent: Power Word: Shield is cheaper and has a shorter cooldown." },
                -- level 31-40
                { "Penance",                       1, 1, "WoW: Forever talent: a quick channel of holy bolts that heals an ally or hurts an enemy." },
                { "Renewed Hope",                  5, 1, "WoW: Forever talent: heals on shielded targets crit more and shorten Weakened Soul." },
                { "Divine Aegis",                  3, 1, "WoW: Forever talent: your critical heals leave an absorb shield." },
                { "Power Infusion",                1, 1, "Capstone: +20% spell damage and healing for 15 sec on you or an ally." },
                -- level 41-50
                { "Improved Renew",                3, 2, "Renew heals 15% more." },
                { "Holy Specialization",           5, 2, "More critical heals - feeds Divine Aegis and Renewed Hope." },
                { "Divine Fury",                   2, 2, "Faster Heal and Greater Heal casts." },
                -- level 51-60
                { "Divine Fury",                   3, 2, "Divine Fury to 5/5." },
                { "Inspiration",                   3, 2, "Your critical heals give the target extra armor." },
                { "Improved Healing",              3, 2, "Your main heals and Penance cost 15% less mana." },
                { "Holy Reach",                    1, 2, "Bigger Prayer of Healing radius." },
            },
            notes = {
                "Shield first, then heal: Renewed Hope only boosts heals on targets with Weakened Soul.",
                "Power Infusion can go on yourself in a heavy phase or on your best caster.",
            },
            optional = {
                { "Holy Binding",                  1, 2, "Flash Heal on others also heals you - for fights with splash damage.", instead = "Holy Reach" },
            },
            stats = { "Mana per 5", "Healing Power", "Intellect", "Spirit", "Haste", "Critical Strike" },   -- from FLAG PRIEST_1
        },
        {
            key = "discipline_heal_pvp", name = "Discipline PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours
            -- adjusted (cross-check): Mental Strength 3, Mental Agility 1, Holy Specialization 2 and Improved
            -- Renew's 3rd point -> Silent Resolve 3, Improved Inner Fire 3 and Inspiration's 3rd point. Wowhead's
            -- Disc PvP build (23 Nov) calls Silent Resolve essential in PvP (stuns, fears and silences on you end
            -- 15% sooner) and takes Improved Inner Fire (45% more armor against melee; sim +0.6 over Twilight
            -- Focus). Wowhead spends 5 points on Blackout and says they can go to more healing: ours keeps those
            -- 5 in Divine Aegis 3, Power Infusion and Holy Nova (heal on the move).
            source = "wowforever.gg · 13 Nov 2026 (Priest class page, level 60 Discipline PvP build; point order ours) · close to Wowhead (PvP build, 23 Nov 2026, with its Blackout points moved to healing as it suggests) · checked against talentsforever.com pick rates · adjusted · simulated",
            points = {
                -- level 10-20
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells like Renew and shields heal 5% more." },
                { "Silent Resolve",                3, 1, "Stuns, fears and silences on you end 15% sooner." },
                { "Martyrdom",                     2, 1, "After a melee or ranged crit on you, cast without pushback for 6 sec." },
                { "Improved Power Word: Shield",   1, 1, "Power Word: Shield absorbs more damage." },
                -- level 21-30
                { "Improved Power Word: Shield",   2, 1, "Improved Power Word: Shield to 3/3." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
                { "Soul Warding",                  1, 1, "WoW: Forever talent: Power Word: Shield is cheaper and has a shorter cooldown." },
                { "Improved Mana Burn",            2, 1, "Mana Burn casts 1 sec faster - drain enemy healers." },
                { "Improved Inner Fire",           1, 1, "Inner Fire gives more armor and more charges." },
                -- level 31-40
                { "Improved Inner Fire",           2, 1, "Improved Inner Fire to 3/3 - 45% more armor against melee." },
                { "Penance",                       1, 1, "WoW: Forever talent: a quick channel of holy bolts that heals an ally or hurts an enemy." },
                { "Renewed Hope",                  5, 1, "WoW: Forever talent: heals on shielded targets crit more and shorten Weakened Soul." },
                { "Divine Aegis",                  2, 1, "WoW: Forever talent: your critical heals leave an absorb shield." },
                -- level 41-50
                { "Divine Aegis",                  1, 1, "Divine Aegis to 3/3." },
                { "Power Infusion",                1, 1, "Capstone: +20% spell damage and healing for 15 sec on you or an ally." },
                { "Twilight Focus",                3, 2, "Less spell pushback when you are hit while casting." },
                { "Improved Renew",                2, 2, "Renew heals 10% more." },
                { "Spell Warding",                 3, 2, "Take less spell damage." },
                -- level 51-60
                { "Spell Warding",                 2, 2, "Spell Warding to 5/5 - 10% less spell damage." },
                { "Blessed Recovery",              3, 2, "Heals you back after big hits." },
                { "Inspiration",                   3, 2, "Your critical heals give the target extra armor." },
                { "Holy Nova",                     1, 2, "Instant group heal and damage around you - heal while running." },
                { "Holy Binding",                  1, 2, "Flash Heal on others also heals you." },
            },
            notes = {
                "Shield yourself and your partner before the fight starts - Soul Warding makes it cheap.",
                "Mana Burn the enemy healer when your team is safe.",
            },
            stats = { "Mana per 5", "Healing Power", "Intellect", "Spirit", "Haste", "Critical Strike" },   -- from FLAG PRIEST_1
        },
        {
            key = "holy_heal_pvp", name = "Holy PvP", mode = "PvP",
            -- the site gives only the finished 51-point build; the order here is ours
            -- kept (cross-check): Wowhead's "Holy PvP" build (28 Nov) is really Discipline-led (34/17/0, to Power
            -- Infusion) - our Discipline PvP build covers that; this one stays the deep-Holy Prayer of Mending
            -- build (Icy Veins has no PvP builds)
            source = "wowforever.gg · 13 Nov 2026 (Priest class page, level 60 Holy PvP build; point order ours) · checked against Wowhead (28 Nov 2026, different: Discipline-led) and talentsforever.com pick rates · adjusted · simulated",
            -- adjusted: the site took Mental Agility 3 (Discipline); those 3 points go to
            -- Improved Renew 3 - Renew is the Holy PvP heal on the move (sim +0.7)
            points = {
                -- level 10-20
                { "Improved Renew",                3, 2, "Renew heals 15% more - your main heal on the move." },
                { "Holy Specialization",           5, 2, "More critical strikes with Holy spells." },
                -- kept: Spell Warding stays over Divine Fury - 10% less spell damage keeps a focused healer
                -- alive, and Divine Fury only speeds Heal/Greater Heal, not Flash Heal or Renew
                { "Spell Warding",                 3, 2, "Take less spell damage - casters focus the healer." },
                -- level 21-30
                { "Spell Warding",                 2, 2, "Spell Warding to 5/5 - 10% less spell damage." },
                { "Blessed Recovery",              3, 2, "Heals you back after big hits." },
                { "Inspiration",                   3, 2, "Your critical heals give the target extra armor." },
                { "Holy Binding",                  1, 2, "Flash Heal on others also heals you." },
                { "Twilight Focus",                3, 2, "Less spell pushback when you are hit while casting." },
                { "Spirit of Redemption",          1, 2, "On death you can keep healing for 15 sec." },
                -- level 31-40
                { "Spiritual Guidance",            4, 2, "More healing from your Spirit." },
                { "Litany of Light",               2, 2, "WoW: Forever talent: get mana back when you switch heals." },
                { "Spiritual Healing",             3, 2, "All your heals are 10% stronger." },
                { "Prayer of Mending",             1, 2, "WoW: Forever capstone: a heal that jumps between allies." },
                -- level 41-50
                { "Twin Disciplines",              5, 1, "WoW: Forever talent: instant spells like Renew and shields heal 5% more." },
                { "Mental Strength",               3, 1, "+6% Intellect - a bigger mana pool." },
                { "Martyrdom",                     2, 1, "After a melee or ranged crit on you, cast without pushback for 6 sec." },
                -- level 51-60
                { "Improved Power Word: Shield",   3, 1, "Power Word: Shield absorbs 20% more damage." },
                { "Meditation",                    3, 1, "Keep 50% of your mana regeneration while casting." },
                { "Inner Focus",                   1, 1, "Cooldown: your next spell is free and more likely to crit." },
            },
            notes = {
                "Keep Prayer of Mending bouncing on your team before the burst lands.",
                "Spirit of Redemption: enemies stop focusing you, but you still heal for 15 sec.",
            },
            stats = { "Mana per 5", "Healing Power", "Spirit", "Intellect", "Haste", "Critical Strike" },   -- from FLAG PRIEST_2
        },
}
