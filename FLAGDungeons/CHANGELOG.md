# FLAG Dungeons & Attunements changelog

Newest first. The release workflow uses the section of the version being released
as the GitHub and CurseForge notes (`## 1.0.0 - 2026-12-08 - Title`).

## 1.0.2 - 2026-12-19 - Attunements and runs, sorted

**Fixed**
- Attunement steps you do side by side (like Onyxia's four Test of Skulls quests) no longer show as done when you hand in just one of them - the ones still in your quest log stay "Now", and the chain no longer says "Attuned!" too early.
- Popping into another dungeon and coming back within 30 minutes keeps your boss ticks: each dungeon remembers its own run.
- A /reload inside a dungeon after a slow loading screen no longer clears boss ticks.
- Inviting someone while you're alone in a dungeon no longer clears your boss ticks.
- "Mark" and "Guide me" with TomTom: one FLAG Dungeons arrow at a time - the old one is removed instead of piling up.
- Stratholme's Mark goes to the main gate (Live side); the service entrance is still in the route steps.
- A chain step above your level says "Next, at level 48" and when you can pick it up, and isn't listed as a step to do in the dungeon yet.
- A dungeon card you closed stays closed on the run back after dying; it comes back for your next run.

## 1.0.1 - 2026-12-14 - Boss ticks you can trust

**Fixed**
- Boss ticks no longer vanish in the middle of a long run (BRD, Stratholme, Blackrock Spire): the 30 minutes now count from when you left the dungeon, not from when you came in, so a /reload or a run back after dying keeps them.
- Killing Sneed in the Deadmines ticks Sneed, not Sneed's Shredder (every boss now matches its exact name first).
- "Dungeon cleared!" shows when it should: rares, secret bosses and side fights don't have to die for a clear, wings count on their own (Scarlet Monastery, Dire Maul, Maraudon, Stratholme - "Wing cleared!"), and Blackrock Depths is cleared when the Emperor dies.
- Boss tooltips show every boss - long lists like Blackrock Depths and Dire Maul were cut off after six.
- In Blackrock Spire the small card shows Upper Blackrock Spire once you kill a boss there (it always showed Lower).
- Changing zones inside a dungeon no longer moves the open window back to the dungeon page.
- Class quests (paladin, warlock, mage, shaman) are only suggested to that class.
- Dragonkin Menace is no longer listed as a Blackrock Depths quest (it's done outdoors in the Burning Steppes).

**Improved**
- Mark: when the game can't put a pin on that map, FLAG Dungeons says where the place is instead of doing nothing. With TomTom installed, the point goes to TomTom too.
- A boss kill that isn't on the dungeon's list is mentioned once in chat, so you know to tick it yourself.
- Optional bosses say so in their tooltip, and the boss count only counts the ones needed for a clear.

## 1.0.0 - 2026-12-12 - First release

**New**
- Every WoW: Forever dungeon (29), including Forever's new ones: level range, where the entrance is and how to get there, and which ones fit your level right now.
- Bosses in the order you meet them, ticked off as you kill them, with a banner when one goes down and when the dungeon is cleared.
- Boss ticks start fresh with a fresh dungeon: when you or your group leader reset it, when you join someone else's group or leave yours, and when you come back after 30 minutes away (the game's own reset).
- Your quests for each dungeon with their progress, plus the dungeon quests you haven't picked up yet and who gives them.
- How to do each dungeon quest: a short note for 429 quests, in the dungeon window and when you hover a quest in the objective tracker. Notes not yet confirmed for WoW: Forever say so.
- Every attunement and key chain step by step for your faction: Onyxia's Lair (Drakefire Amulet), Upper Blackrock Spire (Seal of Ascension), Molten Core, Scholomance (Skeleton Key), Dalaran Sewers and the Krol'dok Compound Key. Banners for each step and "Attuned!".
- The Cozy Sleeping Bag chain, suggested at the right level, with where to pick up each piece.
- Opens by itself when you enter a dungeon (/fd auto to turn off).
- Inside a dungeon a small card shows where you are; close the big window and you are back on the small card.
- Minimap button with the FLAG Dungeons key: click to open, drag to move it, hover for the dungeons that fit your level (/fd minimap hides it).
- Themes shared with FLAG and FLAG Talent Compass: Forsaken, Classic, Ironforged or Clean.

Commands: /fd opens or closes it, /fd help lists the rest.
