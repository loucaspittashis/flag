# FLAG Dungeons & Attunements - to do

- Sleeping bag quest: suggest the sleeping bag quest chain to the player when they reach the right level, and show every step of the chain (giver, where, what to do), like the attunement chains. Look up the Forever quest chain on Wowhead first: quest IDs, levels, faction(s). (User request, 6 Dec 2026)
- Krol'dok Moulding (94973): Wowhead only maps the hand-in (Kreza Darkthorn); the start is a drop.
- Check whether Alliance needs anything to get into City of Dalaran.

## Quest giver / hand-in positions (quest_points.json)
- Done (28): Onyxia chains up to 6585 (both factions). Read from each quest page's `new Mapper({...})` objectives (start/end points), in the browser, ~10 s apart.
- Fetched 8 Dec 2026 (26 more, in the browser, 10 s apart). Still to fetch (Wowhead answered 405 after ~28 pages): 93680 92434 96984 97287 92432 92458 92459
- 4742/4743 (Scarshield Infiltrator) is inside Blackrock Spire: Wowhead has no map coordinates for it.
- 4903 Warlord's Command: Wowhead's map only had the hand-in (Goretooth, Kargath 5.8, 47.4); the giver is the same NPC.
