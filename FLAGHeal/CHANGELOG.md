# FLAG Healing Party Raid Frames changelog

Newest first.

## 1.1.3 - 2026-12-27 - Dispelled HoTs in battlegrounds

**Fixed**
- Dispelled HoTs in battlegrounds: the game hides parts of its buff messages there, and FLAG Healing Party Raid Frames stopped reading a message as soon as it met a hidden part, which there is nearly every message. It now reads every part it can, so a dispelled HoT goes when the game says which buff was removed.
- Dispelled HoTs: once a second FLAG Healing Party Raid Frames asks the game whether each of your HoTs it matched is still there, so a dispelled one goes even when the game's "buff removed" message leaves out which buff it was.

**Improved**
- /fh auras keeps your last battleground's counts after a /reload, and shows how many HoTs could be checked that way.

## 1.1.2 - 2026-12-22 - Click-casting and a minimap button

**New**
- Minimap button: left-click opens the options, right-click turns the bars on or off, drag it around the minimap. /fh minimap hides or shows it.
- Optional click-casting, off by default. Open /fh > "Click-casting (optional)" (or type /fh clicks), tick it on and put a spell on Left, Right or Middle click, alone or with Shift, Ctrl or Alt. Pick from your own spellbook, at "Max rank" (always your highest, also after you learn a new one) or a set lower rank that costs less mana. Left-click keeps targeting and right-click keeps the menu unless you put a spell on them; hovering a bar and pressing your keys works as before. The game doesn't let addons change click bindings in combat, so changes made in a fight apply as soon as it ends (the window says so).

**Fixed**
- Dispelled HoTs: when the game showed the new buff a split second before your cast counted (and named it, as it does outside battlegrounds), FLAG Healing Party Raid Frames lost track of it, so a dispelled HoT stayed until its timer ended.

**Improved**
- /fh auras has a "last battleground" line: what the game's aura events carried in your last battleground (buff IDs readable or hidden, full refreshes), so the dispel check can be read for battlegrounds alone.

## 1.1.1 - 2026-12-16 - Battleground fixes

**Fixed**
- A HoT that gets dispelled (or purged) in a battleground disappears from the bar when the game shows the buff removed, instead of staying until its timer ends. The game hides buffs there, so FLAG Healing Party Raid Frames remembers the buff your cast created by its ID; /fh auras shows whether the game gives those IDs where you are.
- Entering a battleground, some bars could stay blank or stop updating until a /reload (the game fills the battleground raid in steps, after FLAG Healing Party Raid Frames had already matched bars to players). The bars now re-check every second and fix themselves.
- Role icons no longer show inside battlegrounds, where nobody picks a role and the game gives everyone the same one.

## 1.1.0 - 2026-12-16 - Range whispers, role icons and a new name

**New**
- Range whispers: a member of your own group who was fighting near you and then runs out of your healing range gets one whisper - "Healer here - you're out of my healing range. Pull back toward me so I can heal you!" - after 4 seconds out of range. The same player isn't whispered again for 3 minutes, never more than one whisper every 20 seconds in all, and nothing while you're dead or out of combat. Off by default: tick "Whisper my group when they run out of my range" in /fh, or type /fh whisper. /fh whisper test shows what they get. A player who also has FLAG Healing Party Raid Frames gets it as a big warning on screen with the raid-warning sound too ("OUT OF HEALER RANGE - Cerdin can't reach you. Pull back!"), at most once every 20 seconds.
- Role icons: a small tank, healer or damage icon at the top right of each bar (the role picked in the group finder or role check; a raid's main tank shows as tank). On by default; turn off with "Role icons" in /fh.
- Option to hide the game's own party and raid frames while FLAG Healing Party Raid Frames's bars are on: tick "Hide the game's own party and raid frames" in /fh, or type /fh blizzard. Off by default. Untick it (or turn the bars off) and they come back at once, no /reload. Changes made in combat wait until combat ends.

**Improved**
- New name: FLAG Heal is now FLAG Healing Party Raid Frames. Your settings, /fh and the CurseForge address stay the same.
- The LINE OF SIGHT warning sits on a dark band so it's readable on any bar colour, and wraps onto two lines on narrow bars.

**Fixed**
- Wild Growth (and other group spells such as Gift of the Wild) no longer shows on players it never reached. Your target gets the icon; the rest of their group only when the game shows a new buff on them right after your cast - players too far away stay clear. Battlegrounds hide positions from addons, so this is how FLAG Healing Party Raid Frames tells.

## 1.0.0 - 2026-12-14 - First release

**New**
- Looks: class colour, dark (missing health in colour) or by health (green to red); flat, smooth or glossy bars with a soft shade; smooth gliding bars; optional red pulse under a chosen health % (off by default); raid marks; class icons; shields as white stripes; skull and resurrection icon; "Group N" titles; space between bars.
- FLAG's themes (Forsaken, Classic, Ironforged, Clean), shared with FLAG, Talent Compass and FLAG Dungeons: a themed frame around the bars and on the /fh window - Theme on: Both, Bars only or Settings only.
- Every class's friendly HoTs and buffs with their real lengths (druid, priest, paladin, mage, warlock, shaman). Group spells land on the right players in battlegrounds: Wild Growth, Gift of the Wild, Prayers and Arcane Brilliance on the target's group, Greater Blessings on everyone of that class.
- Off by default for new players: /fh (Bars: ON) or /fh on turns the bars on. Players who already used it stay on.
- Healer bars for battlegrounds in the game's own secure group frames: one column per raid group, party bars in a party. Hover a bar and press your heal keys (Mouseover Cast), left-click targets (also with Shift, Ctrl or Alt), right-click opens the menu.
- Near enough to heal: bright with a green frame. Too far: dark, faded, with "40+ yd" (exact yards where the game allows it).
- Health as a full number, %, or missing; incoming heals (yours bright, others' darker); a mana / energy / rage strip.
- Your HoTs on each player with seconds left. In battlegrounds, where the game blocks reading buffs, FLAG Healing Party Raid Frames remembers your own casts (any lasting spell, its length read from the spell text). "HoTs only", "All mine", "All" or "None"; /fh hide to never show a buff.
- Debuffs: icons framed red (optional red frame around the bar); a LINE OF SIGHT warning when a heal fails for line of sight.
- Your target: a thin, bright glowing white border, also on faded far players.
- Per group size (party, 10, 15, 40): bar width, height, growth (down or right), groups per line and its own place on screen. Options in /fh with a labelled preview.
