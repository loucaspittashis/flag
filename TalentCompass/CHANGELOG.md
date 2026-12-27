# FLAG Talent Compass changelog

Newest first. The release workflow uses the section of the version being released
as the GitHub and CurseForge notes (`## 1.0.0 - 2026-12-02 - Title`).

## 1.3.5 - 2026-12-27 - Two simulated Enhancement PvP builds

**New**
- Shaman: two Enhancement PvP builds under More builds, found by simulating every legal 51-point split for a "tough enough to survive the opener, then burst" playstyle:
  - Enhancement PvP (0/44/7): Toughness, Anticipation and Spirit Weapons for survival, Rage of the Farseer and Stormstrike for burst, and Tidal Focus for the 5% hit PvP needs - so your gear can stay Stamina, Strength and crit.
  - Enhancement PvP (13/38/0): the Elemental twin, with Elemental Warding against casters instead of the hit.

## 1.3.4 - 2026-12-19 - Right next point, every time

**Fixed**
- Two optional talents that replace the same talent (Hunter: Scatter Shot and Efficiency, Spirit Bond and Pathfinding) both count now - NEXT no longer asks for a rank that doesn't exist.
- Right after logging in, while the game is still loading talent names, the Compass says "Loading talent names..." instead of a wrong NEXT or "Build complete".
- Previewing another spec's build for a respec no longer shows a green NEXT or the "talent points to spend" note for it - it says "Respec first" instead.
- Loading a shared build code only changes the character you loaded it on, not every character of that class.
- Respec planner: the totals say "12g + ?" (or "?") while some prices are still unknown, instead of a total that leaves them out.
- Respec planner: an empty slot whose only upgrades cost more than your budget says "over your budget", not "nothing on your AH".

**Builds**
- Warrior Protection PvP (both versions): Iron Will has only 3 ranks since the 18 December patch - the 2 points that went to ranks 4 and 5 now go to Anticipation.

## 1.3.3 - 2026-12-14 - Respec preview is back

**Fixed**
- Planning a respec works again: pick a build from another tree (for example Restoration while you play Feral) and the talent tree shows the whole build, every talent with its points, in grey-blue - "after a respec". When you follow a build and a few points no longer fit, only those show in grey-blue. NEXT still only shows when you have a point to spend.
- "Build out of date" no longer shows by mistake right after logging in, while the game is still loading talent names. Those talents also stay in your share codes now.
- Taking the first rank of an optional talent no longer sends you back to the talent it replaces.
- The respec planner shows "?" for prices it doesn't know yet (and "12g + ?" when it knows only some) instead of 0.
- "Next build" in the respec planner no longer gets stuck: it skips your main build and reaches every build.
- Share codes: a code pasted in lower case now loads, a talent listed twice counts once, and a code that breaks the talent row rules says so instead of loading.
- A new character no longer starts with the build an older Talent Compass version saved for your whole account.
- The level-up card stays closed after you close it, until your next level.
- The "Ready" line in chat shows once per character instead of every login.
- The update check ignores protected messages in instances and combat safely.

**Improved**
- Faster: your talent tree is read once and kept until your talents, points or level change, instead of again for every item FLAG scores and every second in the respec planner.
- The Compass refreshes once when your talents change (including points spent one by one), not several times.

## 1.3.2 - 2026-12-12 - NEXT only when you have a point

**Fixed**
- The green NEXT frame (and the "+N" markers) could show on the talent tree when you had no talent points left. Talent Compass worked out your free points from your level and the talents it could read, and a talent whose name hadn't loaded yet went uncounted. It now uses the game's own count of free points.

## 1.3.1 - 2026-12-07 - Now FLAG Talent Compass, with themes

**New**
- Themes: Options > Theme picks how Talent Compass looks - Forsaken, Classic, Ironforged or Clean - with its own frame, glowing buttons and a compass on the title plate. Options > Effects: Full, Subtle or Off (information always shows at once). With FLAG installed, both follow the same choice.
- Update banner: when a newer FLAG Talent Compass is out you also get a short banner, not just the chat line.

**Fixed**
- Closing the Compass now also takes its hints (NEXT, +N, opt) off the game's talent tree; opening it puts them back.

**Improved**
- Update notice: when a newer FLAG Talent Compass is out, one line in chat tells you (it hears about it from users in your guild or group, and from FLAG's hourly prices).
- Talent Compass is now called FLAG Talent Compass, to show it's part of the FLAG family (FLAG, and soon FLAG Dungeons & Attunements). Nothing else changes: your builds and settings stay, and /tc still opens it.

## 1.3.0 - 2026-12-06 - More builds from Wowhead

**New**
- 72 more builds: Wowhead's other WoW: Forever builds for every class - for example Soul Link PvP, Affliction/Destruction PvP and Demonic Pact PvP for Warlocks, Frostfire for Mages, Shockadin for Paladins, Mutilate PvP and Deep Subtlety for Rogues, Survival melee for Hunters, Restoration raid and dungeon builds for Druids. Open the build menu and click "More builds" to see them. Each one has Wowhead's talents exactly (51 points, checked against the real talent tree); the point order is Talent Compass's - the main tree first, row by row. Compass's own build stays the default for each spec: in our simulation it scores as high as or higher than these, which are for a playstyle or situation (the build's notes say which).
- "Another build fits you better": when your talents match a different build clearly better than the one picked (for example you follow Soul Link but Compass shows Affliction damage), Compass says so and offers to switch. "Keep this build" hides the hint.

**Fixed**
- Talent tree hints only count points you really have. If you spent points outside your build (for example 11 in Demonology on an Affliction build), the tree still showed the build's whole remaining path ("NEXT +1", "+3"...) even with no points left. Now NEXT only shows when you have a point to spend, and the +N badges never add up to more than the points you still get by level 60. The Next point card says when your next point comes ("at level 59"), and how many planned points no longer fit (a respec at your class trainer follows the build fully).

## 1.2.4 - 2026-12-04 - Budget for the respec planner

**New**
- Respec planner: a gold budget box. Type how much you want to spend and the planner picks the set of auction house upgrades that helps your other spec most for that money - cheaper pieces in more slots rather than one expensive one. Slots it skips show their best piece greyed, "over your budget", and the footer shows what the set costs out of your budget. Leave it empty for the best piece in every slot. Needs FLAG 1.7.7 or newer; saved per character.

**Fixed**
- The planner now only lists gear you can wear at your level (with FLAG 1.7.7).
- Ring upgrades: with two ring slots the % is measured against your weaker ring (the one it replaces), but the row showed your best ring next to it, so a ring could look far better than your best one. The row now says which ring it beats ("+134% over ..."), or "fills your 2nd ring slot".

## 1.2.3 - 2026-12-04 - Talent tree labels

**Fixed**
- On the next talent to take, the "+N" points badge sat on the green frame and over the NEXT label. They're now one label above the frame, e.g. "NEXT +2".

## 1.2.2 - 2026-12-03 - Audit fixes

**Fixed**
- Six builds changed themselves as you followed them: when a talent was both part of the build and an optional extra (for example Anticipation in Protection warrior, Rend and Tear in Cat damage), taking the planned points switched the build to the optional version. Only points beyond the build's own now count as choosing the swap.
- A talent that a game update removed, renamed or gave fewer ranks froze the guide on that point forever. Such talents are now skipped and listed under "Build out of date"; on a non-English game client (talents are matched by English name) the panel says so instead of guiding wrongly.
- Your build choice is now per character. It was shared by all your characters, so picking a build on one changed the others, and builds with the same name on two classes (Protection, Holy) carried over.

## 1.2.1 - 2026-12-02 - Builds checked against Wowhead

**Changed**
- Every build was compared talent by talent with the WoW: Forever guides on Wowhead and Icy Veins and with what players actually pick on talentsforever.com. 34 of the 64 builds changed where those sources (and the game's own talent text) showed a better pick - for example the Cat raid build now matches Wowhead's (Genesis, Nature's Majesty and Nature's Reach for crit and hit), and Feral leveling takes Feral Charge instead of Shredding Attacks. The other 30 already matched or stay different for a reason given in their tooltip. Each build's source line now names the guides it matches.

## 1.2.0 - 2026-12-02 - PvE and PvP builds for every spec

**New**
- 24 new builds: every class now has PvE and PvP builds for all three specs, plus a leveling build - 64 builds in all. New: Beast Mastery damage, Marksmanship PvP, Survival PvP (Hunter); Arcane damage, Arcane PvP, Fire PvP (Mage); Holy PvP, Protection PvP, Retribution PvP (Paladin); Discipline healing, Discipline PvP, Holy PvP (Priest); Subtlety damage, Combat PvP, Assassination PvP (Rogue); Elemental PvP, Enhancement PvP, Restoration PvP (Shaman); Demonology damage, Demonology PvP, Destruction PvP (Warlock); Arms damage, Fury PvP, Protection PvP (Warrior). Each starts from the current WoW: Forever guides on wowforever.gg, is checked against the game's own talent data and tuned with the talent simulator.
- Every build was re-simulated: 14 points across the older builds were swapped for better picks (for example Weaponmaster in Arms leveling, Frostbite in Frost raid, Moonglow and Starlight Wrath in Balance PvP), and the talents that stay for a reason the simulator can't see (PvP control, a row you need to unlock) now say why in their tooltip.
- An "i" button at the top of the Compass panel shows what Talent Compass does together with FLAG (gear scores for your build, the respec planner's gear and auction house prices, keeping your other spec's gear) and whether FLAG is installed.

**Changed**
- Respec planner: keeping a spec's gear is now your choice. Picking a spec in the "Respec to" dropdown only shows it; tick "Keep gear for this spec" (bottom right) and FLAG keeps the gear you own for it, never selling or disenchanting it. Untick to stop. Because looking at a spec used to switch keeping on by itself, that automatic choice is cleared once when you update - tick the box again for the spec you collect gear for.

**Fixed**
- Respec planner: your main spec now comes from the talents you actually have. It used to show the build picked in the Compass dropdown, so browsing another build (for example Restoration PvP while you play Feral) changed your "main spec".

## 1.1.0 - 2026-12-02 - Respec planner

**New**
- Respec planner: your main spec is picked up from your build; choose the spec to respec to from a dropdown and see its talents. With FLAG installed it also shows, for every gear slot, the best piece you already own for that spec and where it is (worn, bags, bank or an alt), the best piece to buy on your auction house for each missing slot, and what it all costs. Each piece shows its icon, where it is and how much better the upgrade is. Open it with the respec button at the top of the Compass panel (next to the X), the "Respec planner" button in the Compass tab, or /tc kit.
- With FLAG, the gear you own for your second spec is kept: FLAG never offers it for sale.

**Fixed**
- The X at the top of the Compass panel now closes the whole panel (it only hid the title bar). Reopen it with /tc or by opening your talents again.
- The Compass panel no longer opens with your spellbook: it follows the talents page only.

## 1.0.1 - 2026-12-01 - Fixes

**Fixed**
- The X at the top of the Compass panel now closes the whole panel (it only hid the title bar). Reopen it with /tc or by opening your talents again.

## 1.0.0 - 2026-12-01 - First release

**New**
- Shows the next talent to pick, right on the game's talent tree: a green frame on the next talent and "+N" points still to add on every talent of your build (green = due at your level, grey = later). Switch it between Off, Next and Build.
- A Compass tab beside the talent window: next point, coming up, optional talents, stats to look for and notes for your build.
- 40 builds for all 9 classes: leveling, dungeons and raids, and PvP. Each one is checked against WoW: Forever's own talent data - every talent, row and prerequisite.
- Optional talents in blue: good alternatives you can swap in. Take one and the Compass adapts instead of telling you you're off-plan.
- Compass tips in talent tooltips: when to take a talent and why.
- A small reminder when you level up with a talent point to spend - click it to open your talents.
- Share codes: copy your talents as a code, or load a friend's code as a build.
- With FLAG installed, the stats list matches FLAG's gear scores, and FLAG scores gear for the build you picked here.
