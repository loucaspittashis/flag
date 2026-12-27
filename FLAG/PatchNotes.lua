-- =====================================================================
--  FLAG - PatchNotes.lua
--  The "Patch notes" tab, the "FLAG was updated" message, and the release
--  notes on CurseForge / GitHub (tools/patch_notes.py reads this file).
--  Newest first. "feature" = only shown once that staged feature is on
--  (Config.lua > features), so notes for an unreleased patch stay hidden.
--  Keep the simple format: one string per line, no line breaks inside.
-- =====================================================================
local ADDON, ns = ...

ns.PatchNotes = {
    {
        version = "1.19.8", date = "2026-12-27", title = "Settings per character, zeppelin times without a ride",
        new = {
            "Settings for one character: Settings > This character gives that character its own copy of every FLAG setting (switches, choices, the XP bar's place, the theme). Turn the XP bar off on your max-level characters and keep it on your alts. Prices, auctions and bags stay shared. (Thanks for the idea!)",
        },
        improved = {
            "FLAG XP bar: at max level it steps aside and the game's own bar comes back (Settings > Leveling & quests > Hide it at max level, on by default).",
            "Zeppelins (Orgrimmar - Undercity, Orgrimmar - Grom'gol, Undercity - Grom'gol) and the Booty Bay - Ratchet boat show their next departure straight away, with no ride or click needed: they run a fixed loop on the server's clock. Loop lengths from NauticusClassic (MIT), checked against FLAG rides over 8 days.",
            "Menethil - Theramore, Auberdine - Rut'theran and the Feathermoon ferry start from measured loop lengths instead of rough guesses.",
        },
        fixed = {
            "Zeppelin & boat timers: a time seen days ago no longer goes back to \"not timed yet\" on those routes, and a shared time that doesn't fit the loop is ignored.",
        },
    },
    {
        version = "1.19.7", date = "2026-12-22", title = "Cancel undercut auctions",
        new = {
            "Cancel undercut: at the auction house, FLAG's Post tab has a \"Cancel undercut (3)\" button. Each click cancels one of your auctions that another seller now undercuts, most-undercut first (the game allows one cancel per click). Hover it to see the auction and what cancelling costs before you click.",
            "Key binding \"Cancel next undercut auction\" (Options > Keybindings > AddOns > FLAG): one key press = one cancel.",
            "Black Lotus log: /flag lotus shows every Black Lotus picked by you and other FLAG users in the last 14 days, by zone: where and when it was last picked, the spots seen most, the usual wait between picks and when the next one is likely.",
            "Herb map: 47 Black Lotus spots in Mount Hyjal (from GatherLite's WoW: Forever data, MIT licence).",
        },
        improved = {
            "Only auctions where FLAG's live check found a lower price from someone else in the last 15 minutes are cancelled. An item with no live price is never cancelled.",
            "Less work while playing: the herb map redraws only when Herbalism or Mining changes (not on every weapon skill-up), the main window redraws at most once a second during the live AH check, and the melee-range check listens to your target only.",
            "Less work, part 2: shared herb spots redraw the map once per batch (not once per spot), FLAG Bags lay out once per bag change (not twice), looting gold only updates the gold line, cooldowns redraw at most 10 times a second, and boat cycles are worked out once instead of every second.",
        },
        fixed = {
            "Herb map route: after zooming, the Black Lotus loop could join the spots in the wrong order, with lines crossing the whole map. It is now worked out again whenever the pins change.",
            "Live AH check: reopening the AH within a few minutes (all prices still fresh) left the check stuck, so your auctions were never checked for undercuts and the undercut warning never came. It now finishes right away.",
            "My Gold's undercut list: after a Blackwater visit, your Blackwater auctions were compared with your faction AH's prices. They are now compared with the AH they are on.",
            "Price alerts: \"1.5g\" was read as 5g. It is now 1g 50s.",
            "Profession craft cost: \"You have every material\" showed when a material with no price was still missing, and a total with no prices showed 0c. Both now say the price is unknown.",
            "Gear posting: the optional 1c undercut no longer undercuts your own auction or a price that already undercuts.",
            "XP bar: reading quest XP no longer changes the quest selected in your quest log. XP per hour shows \"--\" for the first minute instead of 0.",
            "Goal planner: a \"<profession> to 300\" goal is quietly cleared once that skill is 300 (the tips said \"go get it!\" for Enchanting you already had).",
            "Cancel undercut tooltip: shows what the AH says cancelling costs (nothing, when it says 0) instead of a red \"You lose the deposit: 0c\".",
            "Black Lotus log: picks shared on by someone else are no longer shown as found by them, a player can't flood the log, zone answers are sent once per 15 minutes, old picks are left out of the report, and times are never shown as negative.",
            "Gear tab: says \"Loading item data\" instead of \"No upgrades\" while items are still loading after login.",
            "Quick panel at the AH: \"All posted\" no longer shows the last item and clickable buttons.",
            "FLAG Bags: the worth and keep-mode text no longer runs under the header buttons on narrow bags, and keep mode no longer puts invisible click spots where the hidden game bags sit.",
            "Minimap button tooltip: shows \"-\" instead of 0 before your bags are scanned.",
            "Dungeon quest card: if it closes during a fight it can only turn invisible (game rule), and a click on that spot cleared or changed your target. Its Target button now does nothing in combat.",
            "Buff reminder: buffs you already have fade to faint in combat instead of invisible, so you never click an invisible button and recast a buff by accident.",
            "FLAG Bags opened for the first time in a fight: the game blocks building item buttons in combat. It now says your items show when the fight ends, and builds them then.",
            "Market list: \"0/day\" and \"0 listed\" showed when the number wasn't known. It now shows \"?\".",
            "Item level on your character and inspect frames: the average read too low while items were still loading. It now waits until all are loaded.",
            "FLAG Bags sell sub-headings: show \"+\" when some items have no price and \"?\" when none do, like the group headers.",
            "Main window tabs: on small screens the last tabs could run past the window's edge. Their spacing now shrinks to fit.",
            "Boat timetables: shared departure times must match the boat's known cycle and one player can share at most 60 an hour, so a broken client can't scramble everyone's times.",
            "Herb map: spots shared by other players are forgotten after 60 days unseen (at most 6,000 kept), only zones with herbs or ore are accepted, and one player can add at most 300 spots an hour.",
        },
    },
    {
        version = "1.19.6", date = "2026-12-19", title = "Material cost box moves out of the way",
        fixed = {
            "Profession material cost box: it always sat to the right of the profession window, right where the character window opens, so the two overlapped. It now picks a free spot - right of the profession window, else below it, else left of it - and moves again when the character window, bags, a vendor, the mailbox and other windows open or close.",
        },
    },
    {
        version = "1.19.5", date = "2026-12-19", title = "Minimap herb rings stay put",
        fixed = {
            "Herbs & ore map: in caves, tunnels and some towns the minimap rings slid along with you instead of staying on the ground. FLAG now reads whether the minimap is in its indoor or outdoor scale from the minimap itself, not from the game's indoors check, which didn't always match.",
            "Herbs & ore map: no more Peacebloom and Silverleaf rings inside Orgrimmar and the other capital cities. The spawn data filed a few spots from the fields around them under the city. Spots you gathered yourself still show.",
        },
    },
    {
        version = "1.19.4", date = "2026-12-18", title = "Shared herb spots per zone, heals stay on you",
        improved = {
            "Herbs & ore map: shared spots actually arrive now. When you enter a zone, FLAG asks the other FLAG users online for the spots they gathered there, and each answers with their most-picked spots. Before, you only got a spot if someone found a brand-new one while you were online. Spots from others show with a blue edge.",
            "New /flag gather share: whether sharing is on, whether you're on FLAG's realm channel, how many messages went out and came in, and which FLAG users you heard this session.",
        },
        fixed = {
            "Icons over nearby herbs & ore: with no target, heals and buffs could land on a nearby vendor or other friendly NPC instead of you. The icon now only switches on while a herb or vein you can gather is within 45 yards, and never in towns, inns, dungeons or battlegrounds - everywhere else your own game settings are back.",
        },
    },
    {
        version = "1.19.3", date = "2026-12-18", title = "A calmer herb map",
        improved = {
            "Herbs & ore map: spots close together now merge into one pin with a number, whatever herb or ore they are. Its icon is your own gathered spot, else the herb that gives you the most skill. Hover it for what's inside (\"9 spots here: 5 Mountain Silversage, 3 Dreamfoil...\"). A zone map shows about half as many pins as before, and the pins are a little smaller.",
        },
        fixed = {
            "Routes only draw on a zone's own map. On a continent map (Kalimdor, Eastern Kingdoms) the loop joined spots from different zones with long lines across the whole map.",
        },
    },
    {
        version = "1.19.2", date = "2026-12-18", title = "Quest reward marks only at turn-in",
        fixed = {
            "Quest reward pick: the mark from your last turn-in stayed on the reward buttons, so it showed up on the next quest you looked at to accept - on an item FLAG never picked for you (leather for a mage, for example). Marks now clear as soon as a quest is shown to accept and only appear when you turn a quest in.",
        },
    },
    {
        version = "1.19.1", date = "2026-12-18", title = "Herb routes, quick map switch",
        new = {
            "Herbs & ore map: routes. The FLAG button on the world map has a Route choice - a Black Lotus loop, or a loop through every pin shown (pick the herb with Show and Spots). FLAG draws the shortest loop it finds, without crossing lines, so you can ride it round and round.",
            "A quick on/off switch next to the FLAG button on the world map hides or shows the herb and ore pins with one click (the minimap keeps its rings).",
        },
        improved = {
            "Minimap: herb and ore rings right on top of your arrow fade out, so your arrow stays visible.",
        },
        fixed = {
            "FLAG Bags \"Toss first\" only counts free slots in normal bags. Free slots in herb, mining, enchanting, soul and other profession bags can't take just any item, so a player with 8 free slots all in a reagent bag now gets the toss list.",
        },
    },
    {
        version = "1.19.0", date = "2026-12-18", title = "Toss first, and map filters",
        new = {
            "FLAG Bags: when 5 or fewer slots are free, a red \"Toss first\" group appears on top with your 5 least valuable items, cheapest first - delete or sell the first one to make room. Upgrades, kept items, quest items still needed and soulbound gear are never in it. It goes away once more than 5 slots are free.",
            "Herbs & ore map: choose which spots to show - All (every known spawn point), Gathered (spots you or other FLAG users picked) or Mine (only where you gathered yourself). With Gathered or Mine the world map shows all of them, also herbs that no longer give skill. /flag gather all, found or mine.",
            "A FLAG button at the top right of the world map: pick herbs, ore or both, which spots, and whether the map shows only what still gives skill.",
        },
        improved = {
            "Settings > Herbs & ore map: Show (herbs, ore or both) and Spots are right at the top now.",
        },
    },
    {
        version = "1.18.4", date = "2026-12-18", title = "Demonsage and Marefoil on the map",
        improved = {
            "Herbs & ore map: every Demonsage (88) and Marefoil (35) spawn point in Mount Hyjal is on the map now - the new WoW: Forever herbs, about 3g each and the best chance at a Death Lotus. They show once your Herbalism is 300.",
        },
    },
    {
        version = "1.18.3", date = "2026-12-17", title = "Your arrow on top of the herb map",
        fixed = {
            "World map: herb and ore pins covered your own arrow and your group's dots. They now sit just under them (and still above the map, so they stay bright).",
        },
    },
    {
        version = "1.18.1", date = "2026-12-17", title = "PvP gear is never sold",
        fixed = {
            "Soulbound PvP items are always kept, like soulbound trinkets in 1.18.0: honor rank gear (Blood Guard's, Knight-Lieutenant's, Warlord's...), Warsong Gulch, Arathi Basin and Alterac Valley reputation gear, and anything that requires a PvP rank or a battleground reputation. They never go on the vendor or disenchant list, even with \"Include soulbound items\" on.",
        },
    },
    {
        version = "1.18.0", date = "2026-12-17", title = "A map of every herb and vein",
        new = {
            "Herbs & ore map: every herb and vein you gather is pinned on your world map and minimap, on top of about 21,000 known spawn points from Wowhead's WoW: Forever database. Ring colour = your skill: orange and yellow still give skill-ups, green and grey don't. Your own spots glow gold and show how often you picked them. (New files: restart the game fully after updating - a /reload is not enough.)",
            "The world map keeps it readable: only herbs and ore that still raise your skill, and crowded spots of the same herb merged into one pin with a number. Hover a pin for the skill it needs and what its yield is worth; click for a waypoint; right-click hides that herb. The minimap shows open rings for every spot near you - the game's own tracking dot shows inside the ring when the herb is up.",
            "Spots you gather are shared with other FLAG users in your guild, group and on your realm (blue glow), so the map fills up faster. Nothing shows in chat.",
            "Icon over nearby herbs & ore (Settings > Herbs & ore map, off by default): the game's own icon pops up above the herb or vein in front of you, so you don't have to search the ground. Turning it off puts your old game settings back.",
            "/flag gather: how often you gathered each herb and vein, where most, and what each is worth. /flag gather herbs, ore or both picks what the maps show. Everything else is in Settings > Herbs & ore map.",
            "Battleground ready window: a countdown above it shows how long you have left to click Enter before the queue is lost - green, then yellow, then red, with one warning sound at 15 seconds.",
        },
        improved = {
            "Post to AH panel: the status line at the bottom is green, wraps onto two lines instead of being cut off, and keeps clear of the border.",
        },
        fixed = {
            "Soulbound trinkets - the PvP trinket, quest and raid trinkets - are always kept: they never go on the vendor or disenchant list, even with \"Include soulbound items\" on.",
        },
    },
    {
        version = "1.17.3", date = "2026-12-16", title = "Know which quest items to toss",
        new = {
            "FLAG Bags: a quest item that no quest in your log uses any more - left over from a quest you dropped or never finished - gets the skull and moves to the end of the Quest group, like items whose quests are done. Hover it: \"Not needed - no quest in your log uses it (it was for The Apes of Un'Goro)\". Keys, summoning items, Marks of Honor, vendor items and repeatable turn-ins are never marked.",
            "/flag questitems lists every quest item in your bags with what FLAG decided and why (in your quest log, a quest objective, starts a quest...).",
        },
        fixed = {
            "About half of all quest items were unknown to FLAG (their quest data came in a shape FLAG skipped), so their skull never showed even when the quest was done. FLAG now knows 2,983 quest items.",
        },
    },
    {
        version = "1.17.2", date = "2026-12-16", title = "A fuller battleground history",
        new = {
            "Battlegrounds tab: your PvP rank with its badge and how far you are to the next one, this week's honor and HKs, and today's games (won, lost, honor) - under your name.",
            "Battlegrounds tab: honor for every game, and honor per game for each battleground. In the wide tab also HKs, objectives (flags captured, bases assaulted... as FC 2, BA 1) and the reputation each game gave you. Hover a game for all of it.",
        },
        improved = {
            "Honor now counts the bonus the game adds a moment after the end (your game shows the same honor as the scoreboard's final number).",
            "The Battlegrounds tab only redraws when something on it changes, and only counts up when you open it - it no longer replays over and over while you play.",
        },
        fixed = {
            "Lost battlegrounds were saved as \"?\" instead of LOST. Fixed - and games already saved this way are repaired: a finished game with no result was a loss.",
        },
    },
    {
        version = "1.17.1", date = "2026-12-15", title = "Honest vendor prices",
        improved = {
            "Market > Flips > Sell to a vendor: with the AH open, FLAG checks those items live too, so the AH price matches what you see (marked \"live\"), and a deal whose cheap listings are gone leaves the list.",
        },
        fixed = {
            "Sell to a vendor showed 2g 50s for Golem Heart, Lich's Index Finger, Bottled Screams, Undeath Engine, Essence of Anarchy and Maker's Spark - a vendor pays 50s. FLAG now uses the game's own sell price, and only lists deals where a vendor pays at least 10% more than the AH.",
        },
    },
    {
        version = "1.17.0", date = "2026-12-15", title = "Material cost next to the crafting window",
        new = {
            "Material cost box next to the game's crafting window, for every profession (Enchanting too): each material with its icon, how many you have, and its price at your AH (or the vendor's, when a trade vendor sells it cheaper), the total for one craft, what you still need to buy and - when the recipe makes an item - what it sells for and your profit or loss per craft, said in plain words.",
        },
        improved = {
            "Professions tab: a recipe a vendor sells one at a time is marked with a * (\"if it's not on the vendor's list, someone bought it - it comes back later\"), and the recipe's AH price is shown too. When the AH has it cheaper, the step says so (e.g. Enchant Cloak - Superior Defense: AH 16g instead of 20g at Lorelae Wintersong).",
            "Zeppelin and boat timers: one ride now times the trip back too (the ship leaves 60 seconds after docking).",
        },
        fixed = {
            "Zeppelin and boat timers no longer get stuck on \"after 1 more ride\" when your rides were hours or days apart. A time FLAG can't trust any more shows \"not timed yet\" with Arrived / Left, instead of a made-up countdown.",
            "Dungeon quest card at Light's Hope (and anywhere DungeonJournal's giver spots are off): FLAG now uses its own checked spots, so the map pin and \"(here)\" point at the giver you're standing next to.",
        },
    },
    {
        version = "1.16.0", date = "2026-12-14", title = "Item level everywhere",
        new = {
            "Item level everywhere: in every item tooltip (also the compare tooltips and chat links), on each slot of your character sheet and when you inspect someone - with the average item level under the name - and in the corner of armour and weapons in the game's own bags and bank. Settings > Gear > Item level everywhere, and Settings > Bags > Item level on gear.",
        },
        improved = {
            "Choice buttons in Settings (At the auction house, At vendors, Messages, Effects...) show clearly which one is picked: a tick and gold text, the others faded. In some themes all of them looked alike.",
            "The trend next to Gold per hour and XP per hour is plain text now (\"+12% vs usual\", or \"below usual\" when far under) - the arrow drew as a speck.",
        },
        fixed = {
            "Picking Everything (or another setup) after Quiet left the small panel at the auction house and vendors switched off and chat on Few. Leaving Quiet now undoes what only Quiet changed.",
        },
    },
    {
        version = "1.15.0", date = "2026-12-14", title = "A cleaner, calmer look",
        new = {
            "Trend arrows: My Gold's gold per hour and the XP tab's XP per hour show a green or red arrow with how far you are above or below your usual (updated each time you log out after 15 minutes or more of play).",
            "Icons on the tabs - quicker to find than the words. The tab you're on is in full colour; on a narrow window the icons step aside so the names still fit.",
        },
        improved = {
            "Every tab's numbers at the top are now tiles like the Battlegrounds board: a coloured strip, the value big and centred, and numbers and gold count up to their new value (Settings > Look > Effects: Off makes them change at once).",
            "Lists: every other row a touch lighter, and item icons framed in their rarity colour.",
            "Empty pages say why they're empty and what to do, with a button where it helps (Post to AH points to Vendor & DE and back; Market and Farming to hourly prices).",
            "A calmer header: one short price line (hover it for the details) and one status chip - Auction House, Vendor or Bank, red at a neutral auction house with its 15% cut.",
        },
    },
    {
        version = "1.14.0", date = "2026-12-14", title = "Guided settings, a small panel at the AH",
        new = {
            "Settings, made clear: sections down the left (Start here, Selling, Bags, Gear, Leveling & quests, Travel & PvP, Look, Messages, Hourly prices), a short intro for each, and every setting explains in full what it does and when you'd want it. A search box finds any setting.",
            "Start here: pick how you play - Making gold, Leveling, PvP (they add up), Everything or Quiet - and FLAG switches on what helps. Picked ones light up. Plus buttons to set up hourly prices and to report a bug.",
            "A small FLAG panel at the auction house: how many items are ready and what they're worth, the next item with its price, Post next and Skip. At a vendor: your junk with Sell all - only when there's something to sell, so buying never gets in the way. Settings > Selling: Small panel, Full window or Nothing.",
            "Messages (Settings): Few, Normal or All - how much FLAG writes in chat. Each item you post is now only listed with All.",
            "Report a bug: /flag bug (or Settings > Start here) opens a ready-to-copy report with FLAG's recent errors - without your character's name or realm - to paste into a GitHub issue or a CurseForge comment.",
        },
        improved = {
            "Restock suggests only the reagent your best rank uses (read from your spell's own tooltip): Wild Thornroot for Gift of the Wild rank 2, the right Rebirth seed - no old-rank reagents. The card has room for everything now.",
            "The game's own bags: FLAG Keep is a small round icon inside the bag's title bar, next to the X - it no longer sits outside the bag, over the next one.",
        },
        fixed = {
            "Items a quest in your log uses (a tool like Draco-Incarcinatrix 900, an item you hand in) were offered for the auction house. They're kept now, with a quest mark, until the quest is done.",
            "After a FLAG update, Hourly prices could say OFF and show the setup steps, as if the helper needed installing again. FLAG now remembers the helper: \"FLAG was just updated - nothing to reinstall\", and the helper brings new prices back within the hour.",
        },
    },
    {
        version = "1.13.0", date = "2026-12-13", title = "Your battlegrounds",
        new = {
            "Battlegrounds tab: every battleground you play is saved from the game's own end-of-game scoreboard - win or loss, length, honor, your damage, healing, killing blows and deaths, and your place on your team and in the whole game. A line in chat after each game tells you how you did.",
            "Battlegrounds tab: win rate, how often you were top damage / top healer on your team, your average place and per-minute numbers, your best game, a table per battleground and your last games (hover one for everything the scoreboard said). Switch between Damage and Healing, and between All and one battleground. /flag bg opens it.",
        },
    },
    {
        version = "1.12.2", date = "2026-12-13", title = "Kept items marked again",
        fixed = {
            "FLAG Bags: items you chose to keep lost their KEEP mark with the new calmer look. They now have a small green KEEP mark in the corner again (a little smaller and softer than the other marks).",
        },
    },
    {
        version = "1.12.1", date = "2026-12-13", title = "No false missing buffs in battlegrounds",
        fixed = {
            "Missing buffs: in battlegrounds the game doesn't let addons see your buffs, so the reminder showed buffs you had (Mark of the Wild, Thorns...) as missing. It's now off inside battlegrounds and works as before everywhere else.",
            "Missing buffs: a higher rank of a buff, or one whose name the game hides, is recognised by its spell. /flag buffs shows what the game lets FLAG see.",
        },
    },
    {
        version = "1.12.0", date = "2026-12-12", title = "Cleaner FLAG Bags",
        new = {
            "FLAG Bags: a calmer look. Every slot shows the item's rarity (the game's own quality border), and FLAG only adds a small corner mark where something needs you: a hot price, a quest to start, a finished quest item (dimmed), an upgrade. The Sell group is split into Auction house, Disenchant and Vendor, each with its gold total, instead of a tag on every item. Want the old look? Settings > Display > Bold bag markers.",
            "FLAG Bags: item level in the corner of armour and weapons (Settings > Display > Item level on gear).",
            "FLAG Bags: smarter search. | = or, ! = not, numbers = item level (50-60, >55, <40), plus boe, bound, junk, green, blue, purple, done, upgrade and hot. e.g. \"ore | cloth\", \"!bound green\", \"boe 50-60\". Hover the search box for help.",
            "FLAG Bags and Bank: move what you searched for. Search at the bank or a mailbox and a new button moves every match: bags to bank, bank to bags, or onto the letter you're writing.",
        },
        improved = {
            "FLAG Bags: the cooldown countdown on items (\"45m\") is small now instead of covering half the icon.",
        },
    },
    {
        version = "1.11.1", date = "2026-12-12", title = "No more near-tie upgrades",
        fixed = {
            "Upgrade check: gear only counts as an upgrade when it's at least 5% better for your spec (it was 1%). A chest that trades 6 mana per 5 and spirit for 5 spell damage is about the same, not \"+2% Upgrade\". Same for the UP arrow in your bags, the quest reward pick and the gear finder.",
        },
    },
    {
        version = "1.11.0", date = "2026-12-12", title = "Finished quest items, boat arrivals",
        new = {
            "FLAG Bags: quest items whose quests are all finished get a skull marked DONE, and the tooltip says which quest it was for and that it's safe to destroy. Only when every quest that uses it is done on this character (quests of the other faction or another class don't count). Anything still in your log, still to do or abandoned is left alone, and so are keys and summoning items that stay useful. Bags full? These are offered first.",
            "Zeppelin & boat timers show when it ARRIVES: \"arrives in 1:20\", and \"here, leaves in 0:42\" while it waits at the dock (every ship waits 60 seconds, from the game's own data).",
            "Zeppelin & boat timers: no ride needed. Saw it arrive or leave? Click Arrived or Left on its row and FLAG counts down from there.",
            "Zeppelin & boat times are now shared with FLAG users on your whole realm, not just your guild and group, through a hidden addon channel (nothing shows in chat). Turn it off in Settings > Helpers > Share boat times on the realm.",
            "/flag dq lists every dungeon quest in your zone and why it does or doesn't pop up.",
        },
        improved = {
            "Zeppelin & boat timers keep counting (with a \"?\") when the last ride was more than 6 hours ago, instead of asking for a new ride. Rides far apart also make the timetable more exact.",
        },
        fixed = {
            "Post to AH: an item the auction house didn't take while it was slow could drop out of the queue and stay in your bags. FLAG now looks again until the post is settled, and puts it back in the queue.",
        },
    },
    {
        version = "1.10.11", date = "2026-12-11", title = "Upgrade check compares both rings",
        improved = {
            "Upgrade check: rings, trinkets and dual-wield weapons are now compared with BOTH of the ones you wear. The main line still names the one it would replace (the weaker one for your spec), and a second line shows how it does against the other one.",
        },
    },
    {
        version = "1.10.10", date = "2026-12-09", title = "Hearthstone works from FLAG Bags",
        fixed = {
            "After a while in game, using an item from FLAG Bags (Hearthstone, quest items) could show 'FLAG has been blocked from an action' until a reload, while the same item still worked from your action bars. FLAG hid the game's own bag windows by moving them, which made the game treat its bag code as FLAG's. They now stay where they are, just see-through and click-through while FLAG Bags is on.",
            "If the game ever blocks an item again, FLAG's saved report now says which slot was clicked and when it was made, so the cause can be found faster.",
        },
    },
    {
        version = "1.10.9", date = "2026-12-09", title = "Currencies in FLAG Bags",
        new = {
            "FLAG Bags shows every currency you have, under the footer line: icon and amount, with the game's tooltip when you point at one. It updates as you earn or spend, skips anything at 0 or in your Unused section, and keeps showing a currency even after you close its header in the Currency tab.",
        },
    },
    {
        version = "1.10.8", date = "2026-12-09", title = "Quest items work from FLAG Bags",
        fixed = {
            "Using a quest item from FLAG Bags (one you use on a target, like at Bael'Gar, or one that starts something) could show 'FLAG has been blocked from an action'. Closing FLAG Bank ended the bank visit from addon code, and the game then blocked those items until a reload. FLAG no longer does that.",
            "Closing FLAG Bank only closes FLAG's window: the bank itself stays open until you walk away or press Esc once more.",
        },
    },
    {
        version = "1.10.7", date = "2026-12-08", title = "Faster live AH check, no self-undercut",
        improved = {
            "Live AH check: faster. It no longer pauses between searches and carries on the moment the auction house allows the next one, so your items to post are priced sooner (the AH's own search limit still sets the top speed).",
        },
        fixed = {
            "Post price under your own auction: when nobody else was selling an item you already had up (e.g. your Righteous Orbs at 9g 55s), FLAG fell back to the older hourly price (~7g) and undercut you. It now prices like your own auction.",
            "An item whose live search got no answer from a busy AH quietly kept the hourly price. Your items to post now get a second try.",
        },
    },
    {
        version = "1.10.6", date = "2026-12-08", title = "Right total for sold auctions",
        fixed = {
            "\"Auctions sold - on its way by mail\" banner and My Gold's waiting total: sold stacks were counted far too high (each stack's incoming gold was multiplied by the stack size and the AH cut taken twice), so 7g 90s showed as 70g. They now show exactly what the AH's \"Incoming Amount\" column adds up to.",
        },
    },
    {
        version = "1.10.5", date = "2026-12-08", title = "Boat timers after one ride, everywhere",
        improved = {
            "Zeppelin & boat timers: every route now starts with an expected round trip, so one ride is enough to count down - also for the Zephras Isle airships, Auberdine - Stormwind, the Menethil loop and the Powderfuse Port boat, which needed two rides before. The time shows a \"?\" until a second ride confirms it.",
            "Sources don't agree on how fast WoW: Forever's ships run, so every built-in time is only a starting point: as soon as your rides (or your guild's) disagree with it, FLAG uses what it measured.",
        },
        fixed = {
            "Dungeon quest pop-up with DungeonJournal installed: a quest you start from a thing (e.g. Trinkets... from the Hoard of the Black Dragonflight, the chest next to Squire Maltrake) showed a Target button that could never work, and chat repeated \"Can't target...\" on every click. Things now say \"click the Hoard of the Black Dragonflight\" with no Target button, and that chat line comes once.",
        },
    },
    {
        version = "1.10.4", date = "2026-12-08", title = "Dungeon quests: every one, until you have them",
        improved = {
            "Dungeon quest pop-up: it now lists every dungeon quest you can pick up there - up to 12, each on its own line with its giver - and says how many (\"Dungeon quests in Kargath: 9 to pick up\"). Before, a busy town like Kargath showed 6 and \"and N more\", and the rest never came up again that session.",
            "The pop-up stays until you've picked them up: each quest you take comes off the list with a quiet tick, and Target moves on to the next giver. When you have them all it says so and closes. It also closes when you walk away from the givers or leave the town (or with the X).",
        },
    },
    {
        version = "1.10.3", date = "2026-12-08", title = "Target the quest giver, readable NEW badge",
        fixed = {
            "Dungeon quest pop-up: Target showed a red \"You can't do that right now\" on some quest givers (e.g. Alexi Barov): the target worked, but the game won't put a star on every NPC. That message is gone now. If the giver can't be found (too far, out of view), the star no longer lands on your old target, and chat says to get closer.",
            "The \"NEW\" badge on What's new stays solid gold and readable when the window background is see-through, and no longer hangs over the button next to it.",
        },
    },
    {
        version = "1.10.2", date = "2026-12-07", title = "Crisp text on a see-through window",
        improved = {
            "Settings > Window > Background under 70%: the FLAG window's text gets a thin black outline and shadow, so it stays sharp and readable over the busy world behind it. Back at 70% or more it's the normal clean text again.",
        },
    },
    {
        version = "1.10.1", date = "2026-12-07", title = "Load new prices, always there",
        improved = {
            "Hourly prices: the green \"Load new prices\" button now shows whenever your prices are an hour old or more. Before, it only came after 20 minutes of play, so right after logging in with older prices there was no button. WoW doesn't let addons look at your files, so FLAG can't tell whether the helper has downloaded newer prices yet: if a reload changes nothing, try again a bit later.",
        },
    },
    {
        version = "1.10.0", date = "2026-12-07", title = "Themes",
        new = {
            "Themes: pick how FLAG looks in Settings > Window > Theme. Forsaken (dark thorns, violet glow), Classic (stone and gold with sapphires), Ironforged (steel and bronze with amber gems) or Clean (the look you know). Each theme has its own window frame, title plate and glowing buttons. The frame sits just outside the window, so it never covers anything and stays thin when you resize.",
            "Effects: Full, Subtle (the default) or Off. The frame's glow and a quick fade when a window opens. Information always shows at once - effects never make you wait.",
            "FLAG Talent Compass and FLAG Dungeons & Attunements follow the same theme and effects, each with its own emblem on the title plate.",
            "Sale banners: a banner when auctions sold while you were away, and a big one with a coin sound for a 100g+ sale. Never in combat (they wait until the fight ends), one at a time. Settings > Display > Sale banners turns them off; /flag banner shows an example.",
            "Melee range brackets (off by default, Settings > Display): in combat, two brackets with IN or OUT between them close in when your target is in melee range and spread out when it isn't. /flag melee to drag them where you want them.",
            "Update banner: when a newer FLAG is out you also get a short banner, not just the chat line.",
        },
        improved = {
            "Settings and the patch notes show a scrollbar when the window is too short for everything.",
            "Settings > Window > Background: make the FLAG window see-through (100% = solid, down to 15%), like FLAG Bags' Customize > Look. Text, icons and edges stay solid.",
            "Update notice: when a newer FLAG is out, one line in chat tells you (\"FLAG 1.10.1 is available (you have 1.10.0). Update it in the CurseForge app.\"). FLAG hears about it from FLAG users in your guild or group, and with the hourly helper from the price file itself. FLAG Talent Compass and FLAG Dungeons & Attunements do the same.",
            "Zeppelin & boat timers count down after your first ride on Booty Bay - Ratchet, Menethil - Theramore, Auberdine - Rut'theran and the Feathermoon ferry: FLAG now knows their round trip (from Warcraft Wiki). Until a second ride confirms it the time shows a \"?\"; if WoW: Forever runs them differently, FLAG switches to what it measured.",
            "Tooltips on a stack: the price of one item now sits with the label - \"Worth (2 x 18s 99c)   37s 97c (AH)\" - instead of two amounts side by side on the right, which was easy to misread.",
            "Zeppelin & boat timers: at a dock the window shows again even before FLAG knows the time (\"not known yet\", with a line on how it learns), so you know it's there.",
        },
        fixed = {
            "Zeppelin & boat timers never learned a time for some players: WoW: Forever can hide your exact position from addons, so FLAG never saw the ride. It now also reads your position from the map.",
        },
    },
    {
        version = "1.9.7", date = "2026-12-07", title = "Honest price line",
        fixed = {
            "The price line said \"hourly helper: no new prices yet\" to EU Horde players who never installed the hourly helper, which looked like FLAG wasn't working. Those prices came with the FLAG update itself.",
        },
        improved = {
            "The price line now says plainly where your prices come from: \"from your FLAG update - want hourly prices? Click here\" (opens the hourly prices steps), or, with the helper installed but not updated yet, \"hourly helper hasn't updated yet (PC asleep?) - /reload in a few min\". Old prices show in yellow, not red: FLAG is working, the prices are just older.",
            "Hover the price line for what that means for you, and which auction house FLAG uses.",
            "Dungeon quest alerts: a dungeon quest you can already pick up is shown even when it's for a higher level (e.g. Blackmaw Magic, a level 59 quest you can take at 52), with its level next to it. Before, only quests up to 4 levels above you were shown. Quests more than 5 levels below you are still skipped.",
        },
    },
    {
        version = "1.9.6", date = "2026-12-07", title = "Boat timer only at the dock",
        fixed = {
            "Zeppelin & boat timers: the window popped up on a flight path or at a nearby flight master (e.g. landing in Ratchet). It now shows only when you stand at the boarding spot, and never on a flight path.",
        },
        improved = {
            "Zeppelin & boat timers: at a dock the window lists just the time to the next departure (\"Boat to Booty Bay  3:20\"), and only for routes FLAG knows. /flag boats still shows every route.",
        },
    },
    {
        version = "1.9.5", date = "2026-12-07", title = "A real button to load new prices",
        improved = {
            "Hourly prices: when newer AH prices are waiting, a green \"Load new prices\" button shows in the FLAG window's header. The game only loads them on a reload, and the old way (clicking the price line) was hard to find.",
            "No more \"newer prices are waiting\" chat line when you open the Auction House: there FLAG checks live prices anyway.",
        },
    },
    {
        version = "1.9.4", date = "2026-12-06", title = "Best dungeon: correct bosses",
        fixed = {
            "Best dungeon (Farming): checked every dungeon against WoW: Forever's dungeon guides. 21 normal enemies were counted as bosses (Smolderthorn and Rage Talon mobs in Blackrock Spire, Crimson mobs in Stratholme, and others), which made those dungeons look richer than they are. They're gone.",
            "18 bosses were missing and are counted now: Oggleflint and Bazzalan (Ragefire Chasm), all five Stockade bosses, Theka, Velratha, Nekrum, Ruuzlu and Sandarr (Zul'Farrak), the four Sunken Temple dragons, Obsidian Sentinel (Uldaman) and Watchman Doomgrip (Blackrock Depths).",
            "Blackrock Depths was listed twice (as two halves): it's one dungeon now. Blackrock Spire is split into Lower and Upper, so a Lower run no longer counts Upper's bosses.",
        },
    },
    {
        version = "1.9.3", date = "2026-12-06", title = "Fix: zeppelin timer error",
        fixed = {
            "\"Error in Transport ... attempt to compare local 'mine' (a secret number value)\": in some situations (e.g. fights) the game hides your movement speed from addons, and the zeppelin & boat timer tripped over it. It now skips those moments, and doesn't look for rides during fights at all.",
        },
    },
    {
        version = "1.9.2", date = "2026-12-06", title = "Dungeon quests: several givers at once; timer Turn off",
        improved = {
            "Dungeon quest pop-up: when several quest givers stand close together, they're on one card now - a line per quest with its giver, the nearest one lit up and on the Target button, and one sound. Before, a new card replaced the last one every 2 seconds, each with its own sound.",
            "Givers who come in range later join the same card (a new giver plays the sound once), and Target moves to whichever giver is nearest as you walk.",
            "Arriving in a town shows its dungeon quests on one card as before; walking up to one of those givers now lights them up on that card (with Target) instead of replacing it.",
            "Zeppelin & boat timers: a \"Turn off\" link on the timer window (same as Settings > Helpers > Zeppelin & boat timers).",
        },
    },
    {
        version = "1.9.1", date = "2026-12-06", title = "Missing buffs in a fight",
        fixed = {
            "Missing buffs (every class): a buff you cast during a fight (Mark or Gift of the Wild, Arcane Intellect or Brilliance, Fortitude, Blessings...) kept its icon until the fight ended - in combat the game hides buff data from addons. Your own cast now clears the icon at once.",
            "Missing buffs: a group buff on you (e.g. Gift of the Wild instead of Mark of the Wild) could still show the single buff as missing. FLAG now also reads through all your buffs by name. If the reminder ever shows a buff you have, /flag buffs prints what it sees.",
        },
    },
    {
        version = "1.9.0", date = "2026-12-06", title = "Customize FLAG Bags, zeppelin & boat timers",
        new = {
            "Zeppelin, airship & boat timers: at a dock, a small window shows when the next one leaves (\"Zeppelin to Undercity - leaves in 1:42\"). All 13 WoW: Forever routes, including the new ones: Stormwind - Auberdine, the Menethil - Southshore - Auberdine loop, Steamwheedle Port - Powderfuse Port, the Feathermoon ferry and both airships to Zephras Isle. The game doesn't tell addons this, so FLAG learns each route from rides - yours, and those of FLAG users in your guild or group, shared silently. A route needs one or two rides before it can count down; a \"?\" means the last ride was a while ago. /flag boats shows every route; turn it off in Settings > Helpers.",
            "Your own groups in FLAG Bags and FLAG Bank: drag an item onto \"+ Group\" (bottom of the bags) for a new group, or onto a group's name to put it there - drop it on one of FLAG's groups to give it back. Name your groups and give them words to match (\"potion, elixir\") so items join by themselves. Sell markers and gold values stay on every item.",
            "Customize (gear button in the bags): reorder all groups, hide FLAG's groups you don't want (their items go to Everything else), and change the look - a see-through background, gold, thin or no edges, and the window size.",
            "Layout: columns, icon size, spacing, sort inside a group (FLAG's order, name or quality), or one bag with no groups.",
        },
        improved = {
            "FLAG Bags and FLAG Bank always sit above FLAG's main window, also while you drag them.",
        },
    },
    {
        version = "1.8.3", date = "2026-12-06", title = "Hourly prices setup finds your game",
        fixed = {
            "Hourly prices helper: setup could stop with \"Cannot find drive. A drive with the name 'E' does not exist\" and schedule nothing. It now looks for WoW: Forever where Blizzard installed it, and in the usual folders on every drive your PC has; if it still can't find it, it asks you for the folder instead of stopping.",
        },
    },
    {
        version = "1.8.2", date = "2026-12-06", title = "Quest reward gold value",
        fixed = {
            "Quest rewards: the gold chip on a reward used the base item's vendor price, but WoW: Forever rewards come in item-level versions with their own price - e.g. Dark Iron Signet showed 3g and really sells for 1g 24s. Each reward is now valued from the exact version you'd get.",
        },
    },
    {
        version = "1.8.1", date = "2026-12-06", title = "Finding the \"FLAG has been blocked\" cause",
        improved = {
            "Sometimes, after a while in game, using an item from FLAG Bags (a drink, a book) shows \"FLAG has been blocked from an action only available to the Blizzard UI\". A /reload fixes it. FLAG now notes the exact cause the moment it happens (which value the game's bag code found changed, and by which addon), so the next update can remove it for good.",
        },
    },
    {
        version = "1.8.0", date = "2026-12-05", title = "Hide a dungeon quest, or turn the pop-up off",
        new = {
            "Dungeon quest pop-up: a \"Hide quest\" button. The quest (or all quests on a town card) never pops up again on this character - for quests you don't want to do. /flag showquests brings hidden quests back.",
            "Dungeon quest pop-up: \"Turn off\" at the top of the card switches the pop-ups off. Turn them back on in Settings > Helpers > Dungeon quests nearby.",
        },
        improved = {
            "Snipes, Gaps and Flips now use what items REALLY sell for. Each hourly sync notes the price of every auction that sold, per item and per version (\"of the Eagle\" apart from \"of the Monkey\"), and keeps two weeks of them. Before, Snipes compared with what was listed - asking prices nobody pays, mixed across versions - so a 9g wand looked like a 75g one.",
            "Snipes: gear listed at half or less of what the same version really sold for (and never above what the others ask now). The row says \"Sells for\"; hover it to see how many sales that is based on.",
            "Gaps and Flips: the sell price is never above the item's real recent sale price. Items with fewer than 3 sales seen are left out until FLAG knows their price - so the lists start short and fill in over the next hours (gear can take a few days).",
            "FLAG Bags and FLAG Bank: all armour and weapons are in the Gear group now, including gear to sell - it keeps its AH, DE or VEND marker. Upgrades stay in Upgrades.",
        },
        fixed = {
            "Class spell books (e.g. Book: Gift of the Wild for Druids) were marked Vendor. Books for your own class now show LEARN - or are kept until you reach the level they need. Books for spells you already know, or for other classes, can still be sold.",
            "Settings: at the normal window size the bottom buttons (Hourly prices & auction house, Reset Session Skips) stuck out below the window. The Settings page now scrolls with the mouse wheel, so everything stays inside at any size.",
        },
    },
    {
        version = "1.7.9", date = "2026-12-05", title = "Price gaps you can really sell at, dungeon quests you can take",
        fixed = {
            "Price gaps: gear that comes in versions (\"of the Monkey\", \"of the Eagle\"...) is no longer listed. Its prices mixed the versions, so a cheap version on Blackwater was compared with a dearer one at home - a profit you couldn't actually make (e.g. Frostsaber Boots).",
            "Dungeon quest here: no more quests you can't pick up yet. With DungeonJournal installed, the steps leading up to a dungeon quest used the dungeon quest's level instead of the step's own, so FLAG pointed you at givers whose quest needs a higher level (e.g. A Reliquary of Purity, level 56). Each step now uses its own level, faction and class.",
        },
    },
    {
        version = "1.7.8", date = "2026-12-04", title = "Gear group in FLAG Bags and Bank",
        new = {
            "FLAG Bags and FLAG Bank: armour and weapons now have their own Gear group instead of sitting in Everything else, sorted by slot like your character sheet - head, neck, shoulders down to weapons and ranged. Gear kept for your second spec is in it too. Gear to sell stays in Sell and upgrades stay in Upgrades.",
        },
    },
    {
        version = "1.7.7", date = "2026-12-04", title = "Gear you can wear now, budget for the respec planner",
        new = {
            "Respec planner (Talent Compass 1.2.4): a gold budget. Type how much you want to spend and the planner picks the set of auction house upgrades that helps your other spec most for that money - cheaper pieces in more slots rather than one expensive one. Slots it skips show their best piece greyed, \"over your budget\".",
        },
        fixed = {
            "AH finder and Respec planner: gear up to 3 levels above you was listed (a level 54 cape at level 52). They now only show gear you can wear now, going by the level requirement the game itself shows. Upgrades already in your bags are still kept for a few levels ahead.",
            "AH finder and Respec planner: an item could show in the wrong slot when FLAG's item list disagreed with the game. The slot the game gives the item now wins.",
            "Dungeon quests nearby: the Blackrock Depths chain in Searing Gorge (Divine Retribution, The Flawless Flame...) named the giver \"Kalaran Windblade\", his old name, so the Target button found no one. He's Velarok Windblade on WoW: Forever, and both the card and the Target button now use that name.",
            "With DungeonJournal installed, chain steps now use the quest giver's name and place from the journal (which has WoW: Forever's names) wherever it has them.",
        },
    },
    {
        version = "1.7.6", date = "2026-12-04", title = "Half-percent stats read right",
        fixed = {
            "Gear with \"Improves your chance to get a critical strike by 0.5%\" (or hit, dodge, parry, block by a half percent) was read as 5%, ten times too much. Such items were shown as big upgrades (e.g. Raincaster Drape: \"Upgrade +158%\" for a Warlock over a better cloak). Decimal percents are now read as written.",
        },
    },
    {
        version = "1.7.5", date = "2026-12-04", title = "Healer gear and two-handers compared fairly",
        fixed = {
            "Healers (Holy / Discipline Priest, Restoration Shaman and Druid, Holy Paladin): gear with \"Increases damage and healing done by magical spells and effects\" or \"+N Spell Power\" was valued as damage only, about a third of its worth for healing. It now counts for healing too.",
            "Two-handers vs two one-handers: an off-hand weapon's damage was counted in full, but off-hand hits only do half damage. Two swords always looked better than a stronger two-hander, so real two-hander upgrades weren't shown. The off hand's weapon damage now counts half.",
        },
    },
    {
        version = "1.7.4", date = "2026-12-04", title = "Gear stats read correctly",
        fixed = {
            "\"+120 Attack Power in Cat, Bear, Dire Bear and Moonkin forms\" (Feral staves and maces) was counted as normal Attack Power, so Warriors, Rogues and Hunters were shown these weapons as upgrades, and Druids could get it counted twice. It now only counts for Druids in those forms.",
            "Stats FLAG didn't read from the item text when the game's stat lookup left them out: Defense (\"Increased Defense +7\"), shield block value, dodge / parry / block chance, ranged Attack Power, and healing gear in the \"healing done by up to 22 and damage done by up to 8\" wording. Any \"by N%\" stat the lookup misses now counts too.",
            "Gear with \"Equip: Improves your chance to get a critical strike by 1%\" could be scored as 14% crit and shown as a huge upgrade (e.g. Bloodsplattered Bandana: \"Upgrade +700%\" over a cap with more Strength and Agility). On WoW: Forever the game's stat lookup gives such items a rating (14) instead of the 1%. FLAG now takes the percent the item's own text states.",
        },
    },
    {
        version = "1.7.3", date = "2026-12-04", title = "Missing buffs visible again",
        fixed = {
            "The Missing buffs row could stay invisible after a fight, even with buffs missing: it fades during combat, and when that fade happened just as the fight ended, the row was never made visible again until the next fight. It's now always fully visible out of combat.",
        },
    },
    {
        version = "1.7.2", date = "2026-12-04", title = "Dungeon quest fixes",
        improved = {
            "With the DungeonJournal addon installed, Dungeon quests nearby uses its hand-checked list of WoW: Forever's dungeon quests, their chains and lead-in quests (read in game, not copied into FLAG). FLAG's own quest data only fills in quest giver positions the journal doesn't have, and is used on its own when DungeonJournal isn't installed.",
        },
        fixed = {
            "Dungeon quests nearby showed quests you already had in your quest log: right after login the game hadn't loaded your quest log yet, and a quest can be in your log under a different ID than in the quest data. FLAG now re-reads your quest log whenever it changes and also matches quests by name.",
            "Some ordinary quests were shown as leading to a dungeon (e.g. Another Power Source? as leading to Zul'Farrak) only because they're handed in to someone who also gives a dungeon quest. Only real \"go and speak with\" quests that send you to a dungeon chain count now; about 50 wrong links are gone.",
            "The dungeon quest card's text could run under its buttons when a quest line was long. The card is wider and grows with its text.",
        },
    },
    {
        version = "1.7.1", date = "2026-12-04", title = "Item quality on markers",
        fixed = {
            "Dungeon quests nearby could show a quest you had already done (e.g. Tiara of the Deep): on WoW: Forever the game doesn't always mark a finished quest as completed. FLAG now also remembers every quest you hand in, and asks the DungeonJournal addon (if installed), which keeps its own record.",
        },
        improved = {
            "The coloured frame FLAG draws around marked items (UP, AH, VEND...) covered the game's quality border, so you couldn't tell an epic upgrade from a green one. The frame now shows the item's quality - green, blue, purple or orange - and the marker colour stays on the tag in the corner. Grey and white items keep the marker colour.",
        },
    },
    {
        version = "1.7.0", date = "2026-12-04", title = "Dungeon quests nearby",
        new = {
            "Dungeon quests nearby: when you walk past someone who gives a dungeon quest - or a quest earlier in a dungeon's chain, like the first Defias Brotherhood quest in Sentinel Hill - and you can take it right now, FLAG shows a card with the quest, which dungeon it leads to, a Target button (targets the quest giver and puts a star over their head) and a Map pin button, plays a warning sound and adds a chat line. With the DungeonJournal addon installed, a \"Dungeon Journal\" button opens that quest there (a step earlier in a chain opens the dungeon quest it leads to). Only quests you haven't done, meet the level, race and class for, and have done the earlier steps of; only quests for your level (from 5 levels below you to 4 above) are shown. When you arrive in a town or zone, a card also lists the dungeon quests whose givers are there, with their coordinates - for givers you'd never pass close to, like Apothecary Zinge (\"Vivian Lagrave\") deep in Undercity's Apothecarium. Covers the classic dungeons and Forever's new ones (Alcaz Prison, Blackmaw Hold, The Drowned City, Krol'dok Stronghold, The Shaper's Terrace), including \"go and speak with\" quests that send you to a chain, like The Missing Kor'kron. Raid quests are left out. Once per quest per session, never in combat. Turn it off in Settings > Helpers. Quest data from QuestieDB.",
        },
    },
    {
        version = "1.6.4", date = "2026-12-03", title = "Posts the AH dropped",
        fixed = {
            "Post to AH could empty out while items marked AH were still in your bags. When the auction house is busy (for example while FLAG checks live prices) it can silently drop a post, and FLAG had already taken the item off the list until you left the AH. Now an item that's still in your bags a few seconds after you clicked Post goes back on the list, with a chat line saying it wasn't posted.",
        },
    },
    {
        version = "1.6.3", date = "2026-12-03", title = "Missing buffs and newer prices",
        improved = {
            "The game only loads FLAG's price file when you log in or /reload, so after a few hours of play the window showed \"AH prices from 3h ago\" - or even \"hourly helper: no new prices yet\" - although your PC had newer prices waiting. With hourly prices on, the price line now says \"newer prices ready: click here to reload\", one click reloads, and the first AH visit tells you once in chat.",
        },
        fixed = {
            "The Missing buffs row could pop up when a fight started even though you had all your buffs (the game hides buff details from addons in combat, and FLAG read that as missing). It now never adds icons during a fight; it checks again shortly after the fight ends.",
            "A buff you get during a fight (cast by you or given by someone else) now fades its Missing buffs icon right away, instead of the icon staying until combat ends.",
            "Arcane Brilliance, Prayer of Fortitude and Gift of the Wild from another player now count as having Arcane Intellect, Power Word: Fortitude and Mark of the Wild.",
        },
    },
    {
        version = "1.6.2", date = "2026-12-03", title = "Quest starters fixed",
        fixed = {
            "Items that begin a quest didn't get their START marker when they can't be sold (soulbound, no vendor price - most quest starters, e.g. Crystal Infused Scale): FLAG skipped such items before checking. They're now checked first, and the tooltip's \"This Item Begins a Quest\" line is used too when the game gives no quest ID.",
        },
        improved = {
            "Items that begin a quest now have a START tag and a thick cyan border that pulses in your bags, so they stand out from ordinary quest items.",
        },
    },
    {
        version = "1.6.1", date = "2026-12-03", title = "Items that begin a quest",
        new = {
            "Items that begin a quest (\"This Item Begins a Quest\") now stand out: a START marker with the yellow \"!\" in your bags, first in FLAG Bags' Quest group, a tooltip line \"Begins a quest - right-click it to start the quest\", and a chat message when you get one. They're never offered for sale, vendoring or tossing. Once you've done the quest, the item gets normal advice again.",
        },
    },
    {
        version = "1.6.0", date = "2026-12-03", title = "Faster live prices",
        improved = {
            "The live AH price check is several times faster: no fixed pause between searches any more (the auction house's own limit still applies), a search with no answer is skipped after 2 seconds instead of 3, and fewer background market checks per visit (price gaps and flips). Your Post to AH items are checked first and priced as soon as their answers are in - even while you're on the auction house's Sell tab (only the background market checks wait while you post). The status line says which part it's on: \"Checking your items to post 2/3\", then \"Your items are priced. Checking the market...\".",
        },
    },
    {
        version = "1.5.9", date = "2026-12-03", title = "Audit fixes",
        fixed = {
            "Quest items stay protected until you hand the quest in. Once an objective was complete (10/10) FLAG stopped keeping its items, so Vendor All or Post could sell them on the way back.",
            "Bags full: the items FLAG suggests tossing never include quest items, recipes you can learn or gear still being checked.",
            "Gear scores: small rating numbers were counted ten times too high (\"+4 Hit\" as 4% hit). FLAG now reads from the tooltip whether a stat is a rating or a percent.",
            "Profession routes: Alliance players got the Horde route (Horde recipe vendors) unless they ran their own hourly prices - there is now a route per faction. Herbs that vendors only stock a few of (Peacebloom, Silverleaf, Mageroyal...) no longer count as cheap vendor materials.",
            "The second spec whose gear FLAG keeps is now per character (it was shared by all your characters).",
        },
        improved = {
            "The \"Open all AH mail\" button on the mailbox is gone - the game's own Open All does the same, and FLAG still records every sale and expiry for My auctions however you open your mail. /flag mail still opens only auction house mail.",
        },
    },
    {
        version = "1.5.8", date = "2026-12-03", title = "Faster live prices, recipe vendors",
        improved = {
            "Profession routes now use WoW: Forever's real vendors (QuestieDB Forever data) instead of classic ones, for your faction only: no more recipes that only the other faction's vendors sell, or that Forever vendors don't sell at all. Hover a step to see WHO sells its recipe and where (e.g. Recipe: Brilliant Smallfish - Lizbeth Cromwell, Undercity 81, 31; Orgrimmar's fishing supplier doesn't have it), and click the step for a map pin on the nearest one.",
            "Live AH prices: your Post to AH items are checked first and re-priced as soon as they're done, instead of waiting behind your other auctions and market checks (31 searches before). Items checked in the last 5 minutes aren't searched again.",
        },
        fixed = {
            "Items you posted or skipped stayed hidden from Post to AH until /reload - also when they came back by mail (expired or cancelled) into the same bag slot, while your bags still marked them AH. Posted and skipped now only hold until you leave the auction house.",
        },
    },
    {
        version = "1.5.7", date = "2026-12-03", title = "Profession routes: clearer",
        improved = {
            "Professions > cheapest route: the column that said \"vendor 40c\" is the price of the RECIPE, not the materials - it now says \"recipe: vendor 40c\" (or \"recipe: trainer\" / \"recipe known\"). Hover a step to see each material and where it comes from: a vendor, or the AH / gathering and fishing (e.g. Raw Brilliant Smallfish is fished or bought on the AH; only the recipe is sold by cooking vendors).",
        },
    },
    {
        version = "1.5.6", date = "2026-12-02", title = "Second spec gear fix",
        fixed = {
            "Respec planner / second spec: gear for your main spec no longer counts as gear for your other spec. A Feral helm (Agility, Strength, Stamina) scored a little for Balance through its Stamina, so the planner showed it as your Balance helm and FLAG kept it from being sold. An item now has to get most of its value from stats your other spec really uses; for tanks, Stamina and Armor still count.",
        },
    },
    {
        version = "1.5.5", date = "2026-12-02", title = "Bags full: what to toss",
        fixed = {
            "Gear FLAG keeps for your second spec (KEEP marker) could not be unkept. The FLAG Keep button (and right-click in Post to AH / Vendor & DE) now releases it too, and FLAG remembers that you released it.",
        },
        improved = {
            "Bags full while looting: all three items the card suggests tossing now get the skull (DROP) marker and a pulsing glow in your bags, so you can find them and toss more than one. The marks go away when the card closes.",
            "Tooltips on a stack now show the price of one item too: \"Vendor (x4)  6s  (1s 50c each)\", \"AH (x4) after 5% cut  8s 29c  (2s 7c each)\", and the same on the short tooltip's Worth line.",
            "Quest rewards: FLAG's pick (the upgrade \"+12%\" or the most gold \"7g\") is now a small chip on the item's icon with a coloured frame, so it no longer runs into long item names that wrap to two lines.",
        },
    },
    {
        version = "1.5.4", date = "2026-12-02", title = "Feral weapon procs",
        improved = {
            "Feral druids: \"Chance on hit\" effects on weapons now count in upgrade scores too. On WoW: Forever they fire in Cat and Bear form (Classic Era rules said they don't, so FLAG used to skip them).",
        },
    },
    {
        version = "1.5.3", date = "2026-12-02", title = "Fixes",
        fixed = {
            "Fixed a Lua error (\"attempt to compare a secret number value\") when leveling up or looting in combat or a dungeon. The game hides your hit chance from addons there; FLAG now uses the last value it could read.",
            "FLAG Bags: \"Tidy up\" no longer freezes the game. While the game sorts, the window shows \"Tidying up...\" and waits, then updates once when the sort is done (it used to rebuild the window and re-price your bags on every item the game moved).",
        },
    },
    {
        version = "1.5.2", date = "2026-12-02", title = "Auction history in items",
        fixed = {
            "My auctions > Each item didn't add up (e.g. \"posted 9, sold 4, expired 11\"): posts made in the game's own auction window weren't counted, and a stack that sold in parts counted once per sale mail. It now counts items: every post (FLAG's button or the game's window), every item sold and every item returned, and the price is per item (\"1g 30s each\"). Older records are shown greyed as \"older record\" until new results come in.",
            "Item tooltips and the chance-to-sell estimate use the same item counts.",
        },
    },
    {
        version = "1.5.1", date = "2026-12-02", title = "Second spec kit",
        new = {
            "Second spec kit (with Talent Compass): pick your second spec's build in Talent Compass and see the gear you already own for it (worn, bags, bank or an alt), what's missing, the best piece on your auction house for each missing slot and the total cost.",
            "Gear you own for your second spec is kept: never offered for sale or disenchanting, so your healing set is safe while you play Feral.",
        },
        improved = {
            "No more HOT (\"Price rising\") on gear with a random suffix like \"of the Owl\" or \"of the Eagle\". The auction house data mixes every version of such an item, so its trend says little about yours - it now gets normal advice (usually Post on AH). The tooltip's trend line says \"(all versions)\" for these items.",
            "Bag markers: the short tag (AH, HOT, VEND, QUEST...) moved to the top-left corner, so it never covers the stack count at the bottom of the slot.",
            "\"Chance on hit\" effects now count in upgrade scores, as an estimate (about one proc per minute): extra damage, or the average value of a stat boost. Melee specs only. Feral counts procs on rings and trinkets, but not on the weapon, because Cat and Bear form attacks don't swing it.",
        },
    },
    {
        version = "1.5.0", date = "2026-12-02", title = "Short tooltips",
        improved = {
            "Item tooltips are short now: FLAG's advice, what the item is worth and the upgrade verdict. Hold Shift for the full details (prices, trend, forecast, who has it, the stat-by-stat comparison) - handy when inspecting other players. /flag tooltip full shows the details always.",
        },
    },
    {
        version = "1.4.9", date = "2026-12-02", title = "Fix: faded game bags",
        fixed = {
            "With FLAG Bags turned off, the game's own bag windows (like a Herb Pouch in the reagent bag slot) could look faded. FLAG now puts each bag window back exactly where the game keeps it, and leaves them alone while FLAG Bags is off.",
            "Bag 5 (the reagent bag slot) is always recognised as your own bag, so it never goes missing from FLAG Bags after a slow login.",
        },
    },
    {
        version = "1.4.8", date = "2026-12-02", title = "Deposits and gold per hour",
        fixed = {
            "Gold per hour waits until you've played 10 minutes (\"after 10 min\"). Before, one vendor trip in the first minutes could show silly numbers like 157g per hour.",
            "A Hunter's arrows and bullets and a Rogue's poisons are always kept: they're never in Sell or \"Sell all\" at a vendor, and they show in your class group in FLAG Bags.",
            "Restock: clicking Buy twice no longer buys everything twice.",
            "FLAG Bank no longer changes the game's bank window in a way other bank and bag addons could notice, and hiding the whole interface (Alt+Z) at the bank no longer ends your bank visit.",
            "Post to AH: an auction you just posted can't pop back into the list for a moment.",
            "Recipes: no advice until FLAG can read your professions, so a recipe for your own profession is never marked VEND by mistake.",
        },
        improved = {
            "Post to AH shows the deposit: for the next auction next to its price, and the total for everything in the queue (you get deposits back when the auction sells).",
        },
    },
    {
        version = "1.4.7", date = "2026-12-02", title = "Fix: FLAG Bank shows your whole bank",
        fixed = {
            "FLAG Bank showed only the main bank: hiding the game's bank window made the game end your bank visit, so your bank tabs looked empty. FLAG Bank now keeps the visit open and shows every tab.",
            "Post to AH: an item you skipped, or already posted from that bag slot this session, now says so in its tooltip (and how to bring it back). A slot that gets more of the item after posting shows up in the list again.",
        },
    },
    {
        version = "1.4.6", date = "2026-12-01", title = "Fix: bank tabs in FLAG Bank",
        fixed = {
            "FLAG Bank now shows your bank tabs, not just the main bank. Some game versions report bank tabs as empty to addons; FLAG now learns each tab's size from the game's own bank window and reads every item in it.",
            "FLAG no longer thinks you left the bank when FLAG Bank hides the game's bank window, so bank items get their markers and advice.",
        },
    },
    {
        version = "1.4.5", date = "2026-12-01", title = "Fix: the whole bank in FLAG Bank",
        fixed = {
            "FLAG Bank showed only part of your bank (for example one bag). It now shows every part of it: the main bank, every bank bag and every bank tab. Bank items also get their markers and advice again.",
            "/flag debugbank lists every bag and bank container with its items and slots, if something still looks missing.",
        },
    },
    {
        version = "1.4.4", date = "2026-12-01", title = "Fix: using items from FLAG Bags",
        fixed = {
            "Using potions, Spellstones and other items from FLAG Bags no longer shows \"FLAG has been blocked from an action only available to the Blizzard UI\". Everything you can use from the game's bags works the same in FLAG Bags and FLAG Bank.",
            "In combat, FLAG Bags no longer moves items around (they only update their icon, count and cooldown); new loot is sorted in when the fight ends.",
        },
    },
    {
        version = "1.4.3", date = "2026-12-01", title = "Recipes",
        improved = {
            "Recipes, plans, patterns and formulas get advice: a pink LEARN marker when it's for your profession and you have the skill (right-click to learn), LEARN kept for later when your skill is still too low, and VEND when you already know it or it isn't your profession (soulbound ones can't go on the AH).",
            "Items with no marker now say why in the tooltip, for example \"No advice: AH value under 2s - not worth posting\" (/flag minpost changes that minimum).",
        },
    },
    {
        version = "1.4.2", date = "2026-12-01", title = "FLAG Bank & class supplies",
        improved = {
            "FLAG Bags: your class's supplies get their own group - Soul Shards for Warlocks (all shards in one slot with the total), Ammo for Hunters, Poisons for Rogues, Class reagents for everyone else. The count turns red when you're running low (under 3 shards or 200 shots).",
            "Soul Shards are now on the Warlock reagent list: never suggested for sale.",
            "Gear scores read your talents for more than hit, for every class: crit is worth less until you take the talent that makes crits hit harder (Pandemic, Ruin, Ice Shards, Ignite, Arcane Mind, Shadowform, Elemental Fury, Vengeance, Impale, Mortal Shots, Lethality, Natural Instinct), and Intellect or Spirit count for less until talents like Champion of the Light, Careful Aim, Mental Dexterity or Spiritual Guidance turn them into damage, attack power or healing.",
        },
        new = {
            "FLAG Bank: at the banker, your bank opens in the same FLAG design next to your bags - Upgrades, Quest, class supplies, Sell (with gold value) and Everything else, empty slots folded into one, search and Keep. Right-click an item to move it between bank and bags, as usual.",
            "The note button in FLAG Bank's header shows the game's own bank window too, for buying bank tabs or slots and depositing gold.",
            "Restock reminder: at a vendor that sells what your class uses (Ankhs, candles, runes, powders, Infernal Stones...) or the ammo you have equipped, a small card next to the merchant window lists what you're low on and what it costs. Nothing is bought until you click Buy.",
            "Use -/+ to choose how many to keep, and x to stop suggesting an item. Only reagents you have used before are suggested. Turn it off in Settings > Helpers (or /flag restock).",
        },
    },
    {
        version = "1.4.1", date = "2026-12-01", title = "Roomier window",
        improved = {
            "The FLAG window opens bigger by default (930 x 645), so every tab has room. The restore button next to the X goes back to this size.",
        },
        fixed = {
            "In a small window, the line under FLAG's name no longer runs under the Settings cog and buttons - it ends with \"...\" instead (hover it for the details).",
            "Settings > Display > FLAG Bags now shows whether FLAG Bags is on - also when it turned on by itself (no other bag addon). Untick it for the game's own bags.",
        },
    },
    {
        version = "1.4.0", date = "2026-12-01", title = "FLAG Bags, loot & market",
        feature = "rollAdvisor,hourlyStatus,marketWarnings,lootCard,flagBags",
        new = {
            "FLAG Bags: one compact bag window in four groups - Upgrades, Quest, Sell (AH, disenchant and vendor, with their gold value) and Everything else (gear, consumables, trade goods, tools, keys...) - each neatly sorted inside.",
            "FLAG Bags: all your empty slots fold into one free slot at the end (drop an item on it). Click a group's name to fold it. Search by item name or by kind (\"vendor\", \"gear\", \"potion\"...). The bar at the bottom shows how full your bags are.",
            "FLAG Bags: clicking, using, selling and dragging items work exactly like the game's bags, and items never move while your mouse is over the window. Your bank bags open as usual.",
            "FLAG Bags is optional: turn it off in Settings > Display > FLAG Bags (or /flag bags off) and the game's own bags are back at once. If you use another bag addon, FLAG Bags stays off unless you turn it on.",
            "Loot roll advisor: every group loot roll shows NEED (an upgrade for your spec, and by how much) or GREED (what the item is worth on your auction house, and how fast it sells). Bind-on-pickup items are valued by vendor or disenchant price, and it never suggests NEED when the game doesn't let you need the item.",
            "Market warnings for items you own: when something is bought out on your auction house, FLAG tells you to hold it (the price is likely going up); when it's flooded, it tells you to wait before posting. Shown once per price update in chat, in the daily briefing and in item tooltips. Ask FLAG: \"any market crash?\"",
            "Bags full while looting: a small card next to the loot window compares the loot with the cheapest things in your bags (AH, vendor or disenchant value - whichever is best) and says what to toss, or to leave it. Click an item to pick it up - FLAG never deletes anything, and never suggests upgrades, quest items, reagents or kept items.",
        },
        improved = {
            "Bag addons: FLAG's bag markers (UP, AH, HOT, VEND, DE, QUEST, KEEP) now show in Baganator, Bagnon, BetterBags and other bag addons, not just the game's own bags. The FLAG Keep button sits beside their bag window. Markers only show on your current character's bags, never on an alt's bags.",
            "Window: Settings is now a cog in the header, next to What's new. The tabs have more room and a divider between them, and squeeze neatly when the window is small.",
            "Hourly prices helper: \"hourly prices on\" in the window header when it's working, and a one-time \"working\" message the first time its prices load.",
        },
        fixed = {
            "Bank items no longer get the SELL marker just because their price went up: only items worth posting on the AH do. Cheap stacks (under 2s on the AH) and quest, kept, reagent and upgrade items keep their normal advice.",
        },
    },
    {
        version = "1.3.0", date = "2026-12-01", title = "Best dungeon for you", feature = "bestDungeon,welcomeCard",
        new = {
            "Farming > Best dungeon: every dungeon near your level, scored by the boss drops that are upgrades for your spec and the gold per run at your auction house's prices.",
            "Hover a dungeon to see each upgrade with its boss, drop chance and how much better it is, plus the most valuable drops.",
            "Ask FLAG: \"best dungeon\".",
        },
        improved = {
            "Quest items: anything your active quests still need (\"2/10\") is kept with a yellow QUEST marker and never offered for sale, however well it sells. A small second tag still shows what the market says (HOT, AH...), and normal advice returns once the quest is done.",
            "Items you chose to keep now show a KEEP marker in your bags, so they don't look forgotten.",
            "FLAG Keep button on your bag window's title bar: click it, then click items in your bags or bank to keep them - click a kept item again to unkeep it. Click FLAG Done when finished (or type /flag keep).",
            "A short welcome card the first time you open FLAG, showing how to get new prices every hour (optional). It only appears once.",
        },
    },
    {
        version = "1.2.3", date = "2026-12-01", title = "No more guessing",
        fixed = {
            "When item data hasn't loaded yet, FLAG now says \"loading\" and checks again, instead of treating the item as worthless. This fixes wrong advice on the loot card (\"leave it\"), the roll advisor (\"Greed, worth 0c\"), the quest reward picker and the AH upgrade finder (\"+100%\").",
            "Items with no AH price are no longer valued at their vendor price: no more \"toss your BoE blue\" and no \"disenchant it\" for gear that may sell for much more.",
            "Disenchant values, gold per kill, best dungeon, profession costs and gold per hour skip prices that aren't known yet, and say so, instead of counting them as 0.",
            "Live AH prices ignore impossible results (more than 5x the usual price).",
            "Bags: the game's own yellow upgrade arrow is hidden while FLAG's badges are on - it only compares item level (a caster staff got it for a Feral druid). FLAG's green UP marker compares the stats for your spec. Turn the badges off to get the game's arrow back.",
            "Gear: a build picked in Talent Compass no longer overrides your real talents. FLAG uses it only while you have few talent points, or when it matches your talents (for example Cat or Bear). Your own pick in FLAG's Gear tab still comes first.",
        },
    },
    {
        version = "1.2.2", date = "2026-12-01", title = "Gear fixes",
        fixed = {
            "Gear: every item's stats are now cross-checked with its tooltip. The game sometimes leaves stats out - random suffixes like \"of Agility\" or \"of the Monkey\" - and FLAG now fills them in, so upgrade advice compares the right numbers.",
            "Gear: an item you're wearing is never treated as an empty slot any more (that showed false \"Upgrade +100%\" on loot rolls and tooltips). If your worn item really has nothing for your spec, the tooltip says so by name.",
            "Gear: when a worn item or weapon isn't loaded yet, FLAG waits and checks again instead of guessing.",
            "Gear: Enhancement shamans while leveling now value Strength above Intellect (Intellect only adds attack power through Mental Dexterity).",
        },
    },
    {
        version = "1.2.1", date = "2026-12-01", title = "Fixes",
        fixed = {
            "The Patch notes tab could stick out of the window on smaller screens - it is now a \"What's new\" button at the top, and the tabs always fit.",
            "Settings > Hourly prices said OFF when the helper was installed but its prices were a few hours old. It now shows: working / no new prices for a while / off.",
            "Gear: spell school damage counts now - \"Increases damage done by Fire spells\" is worth full spell power to a Fire mage (Shadow for warlocks and shadow priests, Nature for Balance and Elemental, and so on). Such items were undervalued before.",
            "Gear: hit knows what you already have. If your talents and gear already cover the hit you need (for example a mage's Precision talent while leveling), more hit on gear counts for much less.",
            "The bags-full skull could mark an upgrade or an item you chose to keep as the one to throw away. It never does now.",
        },
        improved = {
            "Fresher hourly prices: the price files are now updated up to 4 times an hour, and the hourly helper checks every 20 minutes (re-run install.cmd from the new FLAG-HourlyPrices.zip to get this).",
        },
    },
    {
        version = "1.2.0", date = "2026-12-01", title = "Smarter gold",
        new = {
            "AH upgrade finder (Gear tab): the best gear for sale on your auction house for your spec - or any other spec of your class - grouped by slot. Every version counts (\"of the Monkey\", \"of the Eagle\"...). Build the best set for a budget.",
            "24-hour price forecasts, learned from your auction house's own history. Tooltips say when to hold and when to sell, and how often the forecast was right.",
            "Ask FLAG: type /flag ask and a question - what should I sell, what will go up, where should I farm, can I afford 100g, price of an item...",
            "Daily briefing: your best money moves, once a day at login.",
            "Goal planner (My Gold tab): pick a mount, a profession or your own goal - FLAG plans what to sell and how long to farm.",
            "Quest reward picker: marks the best reward at turn-in - the upgrade for you, or the one worth the most gold.",
            "Best day and time to sell, shown on your own clock.",
            "Tooltips show where you have the item: this character and your alts - bags, bank and worn (alts update when you log in on them; banks when you open them).",
            "Your class's reagents are always kept - Rebirth seeds, Ankhs, Symbols, candles, powders, runes - never suggested for the AH or a vendor.",
            "Right-click an item in Post to AH to keep it: it's never posted, sold or disenchanted (/flag unkeep to undo).",
            "Patch notes tab (this one!).",
        },
        improved = {
            "Bag markers are easier to tell apart: each has its own colour, corner icon and a short tag - UP (green, upgrade), AH (blue), HOT (orange), VEND (red), DE (purple).",
            "Hourly prices window: clear step-by-step cards.",
            "Window: a restore button next to the X, and it can never be bigger than your screen.",
            "Main hand and off hand upgrades are compared with your two-hander.",
            "Sales per day are much more accurate: auctions that are cancelled and reposted no longer count as sales (for herbs, ore, essences and other stackable goods too), and partly bought stacks now count.",
            "Price gaps: realistic quantities.",
            "Market > Farm shows \"gold traded per day\" on the whole AH - clearly labelled, it isn't your profit.",
            "Settings cards and stat cards stretch properly when you resize the window.",
        },
        fixed = {
            "The game could freeze when opening the AH finder.",
            "A Lua error when opening the Blackwater auction house.",
            "\"Not enough money\" while posting no longer blocks the item for good.",
            "Upgrade arrows on one-handers for warriors, rogues and hunters wearing a two-hander.",
            "Gold waiting in the mailbox could be counted twice.",
            "Live price checks could run twice at once after posting.",
            "Many smaller fixes from a full code review.",
        },
    },
    {
        version = "1.1.0", date = "2026-11-29", title = "Hello, FLAG",
        new = {
            "New name: FLAG - Farming, Leveling, Auctions & Gear.",
            "Automatic auction house detection for Horde and Alliance on every realm.",
            "Optional hourly prices helper for your PC (Settings > Hourly prices).",
            "Resizable window: drag the corner for more rows and wider columns.",
        },
    },
    {
        version = "1.0.0", date = "2026-11-29", title = "First release",
        new = {
            "Post to AH, Vendor & Disenchant, Market tips, Farming, Professions, Gear, XP and My Gold tabs.",
            "Prices from your own auction house, with live checks while you're at the AH.",
            "Upgrade arrows for your spec, buff reminders and a better XP bar.",
        },
    },
}

-- Notes the player can see now (staged features only once switched on)
function ns.VisiblePatchNotes()
    local out = {}
    for _, n in ipairs(ns.PatchNotes) do
        if not n.feature or ns.Feature(n.feature) then out[#out + 1] = n end
    end
    return out
end
