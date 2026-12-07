"""
How to reach each dungeon, step by step, for FLAG Dungeons & Attunements.
From the "Location" sections and labeled map pins of Wowhead's WoW: Forever
dungeon guides (Dec 2026). Coordinates: (uiMapID, x, y). side: 1 Alliance,
2 Horde, 3 both. The LAST step with coordinates is the entrance.
"""

# uiMapIDs
ORG, BARRENS, DUROTAR, MULGORE = 1454, 1413, 1411, 1412
SW, ELWYNN, WESTFALL, DUSKWOOD, STV = 1453, 1429, 1436, 1431, 1434
IF, DUNMOROGH, LOCH, WETLANDS, ARATHI, BADLANDS = 1455, 1426, 1432, 1437, 1417, 1418
UC, TIRISFAL, SILVERPINE, HILLS, ALTERAC = 1458, 1420, 1421, 1424, 1416
WPL, EPL, ASHENVALE, AZSHARA, DESOLACE, FERALAS = 1422, 1423, 1440, 1447, 1443, 1444
DUSTWALLOW, TANARIS, UNGORO, SWAMP, SEARING, BURNING = 1445, 1446, 1449, 1435, 1427, 1428
RIVERGLADES = 2548

A, H, B = 1, 2, 3

ROUTES = {
    "Hall of Thanes": [
        (A, "Go to Ironforge and enter the High Seat (the throne room).", None),
        (B, "Just inside the High Seat, the open door on your left leads into Old Ironforge. Follow the path all the way down to the portal.", (IF, 42.0, 55.0)),
        (H, "Horde: a long walk - Tarren Mill, Arathi Highlands, Wetlands, Loch Modan, Dun Morogh, then Ironforge. Take your gear off before the guards: dying in Ironforge is likely.", None),
    ],
    "Ragefire Chasm": [
        (H, "In Orgrimmar, go into the Cleft of Shadow.", (ORG, 39.5, 54.0)),
        (H, "Follow the Cleft to the Ragefire Chasm entrance.", (ORG, 52.0, 49.0)),
        (A, "Alliance: Ragefire Chasm is inside Orgrimmar - not reachable without fighting the city guards.", None),
    ],
    "Ruins of Lordaeron": [
        (H, "From Brill or the Undercity, go to the ruins above the Undercity (Tirisfal Glades). The portal is in the ruins.", (TIRISFAL, 65.0, 70.0)),
        (A, "Take the boat from Stormwind Harbor to Auberdine.", (SW, 22.0, 55.0)),
        (A, "In Auberdine, take the boat on the other side of the port to Menethil Harbor. Stay on it until it reaches Southshore.", (HILLS, 50.0, 70.0)),
        (A, "Follow the road north from Southshore and go around Dalaran.", (HILLS, 30.0, 15.0)),
        (A, "Swim north through Lordamere Lake (Silverpine Forest) to Tirisfal Glades.", (SILVERPINE, 70.0, 8.0)),
        (A, "Follow the road to the ruins above the Undercity: the portal is in the ruins.", (TIRISFAL, 65.0, 70.0)),
    ],
    "Wailing Caverns": [
        (H, "Fly to the Crossroads (The Barrens).", (BARRENS, 51.0, 29.0)),
        (A, "Take the boat from Booty Bay to Ratchet.", (BARRENS, 63.0, 38.0)),
        (B, "The entrance is in the cave mouth of the Lushwater Oasis, south-west of the Crossroads.", (BARRENS, 46.0, 35.0)),
    ],
    "The Deadmines": [
        (A, "Fly to Sentinel Hill (Westfall), then go south-west to Moonbrook.", None),
        (H, "Horde: take the zeppelin from the Undercity to Grom'gol. When you arrive in Stranglethorn, swim north along the west coast to Westfall.", None),
        (B, "In Moonbrook, go into the mine (the Deadmines) and follow it down to the portal.", (WESTFALL, 42.4, 70.4)),
    ],
    "Shadowfang Keep": [
        (H, "Fly to the Sepulcher (Silverpine Forest) and follow the road south.", (SILVERPINE, 44.0, 40.0)),
        (A, "Take the boat (Stormwind - Auberdine - Menethil) to Southshore, then head north-west into Silverpine Forest.", (HILLS, 10.0, 43.0)),
        (B, "Shadowfang Keep is the castle above Pyrewood Village.", (SILVERPINE, 42.6, 66.6)),
    ],
    "The Stockade": [
        (A, "The Stockade is inside Stormwind City.", (SW, 51.0, 70.0)),
        (H, "Horde: the Stockade is inside Stormwind - not reachable without fighting the city guards.", None),
    ],
    "Excavation Site": [
        (A, "Fly or take the boat to Menethil Harbor (Wetlands), or walk in from Loch Modan.", None),
        (H, "Horde: walk through Hillsbrad Foothills and Arathi Highlands into the Wetlands (pick up the Tarren Mill and Hammerfall flight paths on the way).", None),
        (B, "Follow the new road up the hill to the meeting stone.", (WETLANDS, 53.4, 65.3)),
        (B, "The entrance is at the top of the hill.", (WETLANDS, 47.8, 56.3)),
    ],
    "Blackfathom Deeps": [
        (H, "Fly to Zoram'gar Outpost (Ashenvale).", (ASHENVALE, 12.5, 33.0)),
        (A, "Fly to Astranaar (Ashenvale) and travel west to the Zoram Strand.", (ASHENVALE, 34.5, 49.0)),
        (B, "The entrance is in the ruined temple in the water on the Zoram Strand: swim down into it.", (ASHENVALE, 15.5, 19.0)),
    ],
    "City of Dalaran": [
        (A, "From Southshore (Hillsbrad Foothills), go north to Dalaran. You enter through the sewers.", (HILLS, 49.0, 60.2)),
        (A, "The sewer entrance of Dalaran. One player with the Dalaran Sewer Key opens the gate.", (ALTERAC, 8.0, 61.2)),
        (H, "Get the Dalaran Sewer Key first (quests from Magus Wordeen Voidglare in Tarren Mill).", (HILLS, 60.6, 22.2)),
        (H, "Swim to Dalaran from Silverpine Forest (land at the Sepulcher side) - the Horde entrance is a special tunnel.", (SILVERPINE, 63.5, 64.0)),
    ],
    "Scarlet Monastery": [
        (H, "Leave the Undercity (or come from Brill / the zeppelin tower) and follow the road east.", (TIRISFAL, 61.0, 58.5)),
        (H, "Look for a path going north off the road (not a road - easy to miss).", (TIRISFAL, 66.0, 59.5)),
        (A, "Alliance: start in Southshore (Hillsbrad Foothills).", (HILLS, 50.3, 60.0)),
        (A, "Go north on the road, then north-west between Dalaran and the Ruins of Alterac.", (HILLS, 30.3, 25.0)),
        (A, "Swim north through Lordamere Lake and come out at the border of Silverpine Forest and Tirisfal Glades.", (ALTERAC, 20.3, 48.0)),
        (A, "Follow the road east through Tirisfal past the Undercity, then take the path north.", (TIRISFAL, 66.0, 59.5)),
        (B, "Follow the path north-east to the monastery. Four wings: Graveyard, Library, Armory, Cathedral.", (TIRISFAL, 84.3, 35.0)),
    ],
    "Gnomeregan": [
        (A, "From Ironforge or Kharanos, go west through Dun Morogh to the front gate of Gnomeregan.", None),
        (H, "Horde: a long trek into Dun Morogh - group up.", None),
        (B, "The front door is in the north-west of Dun Morogh.", (DUNMOROGH, 24.0, 38.0)),
    ],
    "Razorfen Kraul": [
        (H, "Fly to Camp Taurajo (The Barrens) and go south.", (BARRENS, 46.0, 60.0)),
        (A, "Take the boat from Booty Bay to Ratchet, then travel to the south of The Barrens.", (BARRENS, 62.0, 38.0)),
        (B, "The entrance is in the thorny hills at the southern edge of The Barrens (west of the road).", (BARRENS, 43.0, 90.0)),
    ],
    "The Drowned City": [
        (H, "Take the zeppelin from Durotar to Grom'gol (or the boat from Ratchet to Booty Bay).", (STV, 32.0, 28.0)),
        (A, "Fly to Booty Bay. No flight path there yet? Fly to Darkshire (Duskwood) and go south into Stranglethorn.", (STV, 25.0, 77.0)),
        (B, "Swim to the cave in the ocean off the west coast of Stranglethorn, south of the Haunted Isle.", (STV, 21.0, 28.0)),
    ],
    "Razorfen Downs": [
        (H, "Fly to Camp Taurajo and head to the south of The Barrens.", (BARRENS, 46.0, 60.0)),
        (A, "Take the boat from Booty Bay to Ratchet, then run to the south of The Barrens.", (BARRENS, 62.0, 38.0)),
        (B, "Turn east just before the Great Lift: the entrance is on the border with Thousand Needles.", (BARRENS, 50.0, 92.0)),
    ],
    "Krol'dok Stronghold": [
        (H, "Fly to Rog'Mar (Riverglades). No flight path yet? Walk in from the Badlands.", (RIVERGLADES, 58.0, 45.0)),
        (A, "Fly to Farholde Keep (Riverglades) and go north. No flight path yet? Walk in from Redridge Mountains.", (RIVERGLADES, 60.0, 82.0)),
        (B, "The portal is north of Sunnyglade, just east of the closed-off city entrance.", (RIVERGLADES, 39.0, 39.0)),
    ],
    "Uldaman": [
        (A, "Fly to Thelsamar (Loch Modan) and travel south into the Badlands.", (LOCH, 37.0, 49.0)),
        (H, "Fly to Kargath (Badlands). No flight path? Hammerfall, then south through the Wetlands and Loch Modan.", (BADLANDS, 5.0, 47.0)),
        (B, "Main entrance: just south of the Loch Modan border - you'll see Shadowforge dwarves. (Back entrance: a tunnel in Dustwind Gulch.)", (BADLANDS, 43.0, 13.0)),
    ],
    "Zul'Farrak": [
        (B, "Fly to Gadgetzan (Tanaris) and head north-west.", None),
        (B, "The entrance is the troll city in the north-west of Tanaris.", (TANARIS, 39.0, 19.0)),
    ],
    "Maraudon": [
        (H, "Fly to Shadowprey Village (Desolace) and go north.", (DESOLACE, 23.0, 70.0)),
        (A, "Fly to Nijel's Point (Desolace) and travel south-west.", (DESOLACE, 63.0, 10.0)),
        (B, "Valley of Spears, north of Shadowprey and west of the Kodo Graveyard: the big stone doors (centaur guards - group up). Inside: orange (Ambershard) and purple (Shadowshard) paths.", (DESOLACE, 28.0, 62.0)),
    ],
    "Alcaz Prison": [
        (H, "Fly to Brackenwall Village (Dustwallow Marsh), or come south from Ratchet.", (DUSTWALLOW, 36.0, 30.0)),
        (A, "Take the boat from Menethil Harbor to Theramore and go north.", (DUSTWALLOW, 67.0, 50.0)),
        (B, "Alcaz Island (north-east). Enter the island from the west, go to the keep on the north side: the portal is in the basement.", (DUSTWALLOW, 75.0, 15.0)),
    ],
    "Sunken Temple": [
        (H, "Fly to Stonard (Swamp of Sorrows).", (SWAMP, 45.0, 55.0)),
        (A, "Come in from Nethergarde Keep (Blasted Lands) into the Swamp of Sorrows.", (SWAMP, 34.0, 65.0)),
        (B, "Swim across the lake to the temple. The entrance faces south: climb the stairs. Inside, go down to the instance portal - enter as a group.", (SWAMP, 70.0, 55.0)),
    ],
    "Blackrock Depths": [
        (A, "Fly to Thorium Point (Searing Gorge) or Morgan's Vigil (Burning Steppes).", None),
        (H, "Fly to Kargath (Badlands), Thorium Point (Searing Gorge) or Flame Crest (Burning Steppes).", None),
        (B, "Enter Blackrock Mountain (from Searing Gorge: the south path; from Burning Steppes: the north path) and follow it into the Molten Span.", (SEARING, 35.2, 84.2)),
        (B, "Inside the mountain: take the long chain DOWN to the central platform (from Burning Steppes: the path up to the left runs straight into it).", None),
        (B, "Go through Forgewright's Tomb, around the middle platform, and down the next chain to the small landing at the bottom.", None),
        (B, "Take the doorway into the Grinding Quarry, go north-west through it, then straight north through the Masonry to the portal.", None),
    ],
    "Blackmaw Hold": [
        (H, "Fly to Valormok (Azshara). Or fly to Splintertree Post (Ashenvale) and go east.", (AZSHARA, 22.0, 57.0)),
        (A, "Fly to Talrendis Point (south-west Azshara). Or Astranaar (Ashenvale) / Ratchet and travel in.", (AZSHARA, 11.0, 78.0)),
        (B, "West of Timbermaw Hold: go through the furbolg tunnel, the portal is inside.", (AZSHARA, 39.0, 33.0)),
    ],
    "Lower Blackrock Spire": [
        (B, "Get into Blackrock Mountain (see Blackrock Depths: Searing Gorge or Burning Steppes side).", (SEARING, 35.2, 84.2)),
        (B, "Inside the mountain, go UP (not down the chains): the path climbs to the Blackrock Spire portal at the top.", None),
    ],
    "Shaper's Terrace": [
        (B, "Fly to Marshal's Refuge (Un'Goro Crater). No flight path? Fly to Gadgetzan and ride in.", (UNGORO, 49.0, 10.0)),
        (B, "Go east up the hill of the Northern Crystal Pylon.", (UNGORO, 56.0, 12.0)),
        (B, "Follow the path up the hill to the portal.", (UNGORO, 53.0, 7.0)),
    ],
    "Upper Blackrock Spire": [
        (B, "Same portal as Lower Blackrock Spire (top of Blackrock Mountain). You need the Seal of Ascension to open Upper.", (SEARING, 35.2, 84.2)),
    ],
    "Dire Maul": [
        (A, "Fly to Thalanaar (east Feralas) and go west on the main road - stay clear of Camp Mojache. Or Feathermoon Stronghold, then the boat east.", (FERALAS, 89.0, 46.0)),
        (H, "Fly to Camp Mojache (Feralas) and go west on the main road.", (FERALAS, 75.0, 43.0)),
        (B, "Partway across the High Wilderness, take the junction north.", (FERALAS, 59.0, 53.0)),
        (B, "Dire Maul: East, West and North wings are entered from the courtyard. Secret East entrance: a door at Lariss Pavilion.", (FERALAS, 59.0, 46.0)),
    ],
    "Scholomance": [
        (A, "Fly to Chillwind Camp (Western Plaguelands).", (WPL, 42.0, 82.0)),
        (H, "Fly to the Bulwark / come from the Undercity or Tarren Mill into the Western Plaguelands.", None),
        (B, "Scholomance is on Caer Darrow, the island in the lake: swim over. You need the Skeleton Key.", (WPL, 69.0, 77.0)),
    ],
    "Stratholme": [
        (B, "Fly to Light's Hope Chapel (Eastern Plaguelands) and go north-west to the city.", None),
        (B, "Live side: the main gate.", (EPL, 30.9, 16.8)),
        (B, "Undead side: the service entrance to the east.", (EPL, 41.5, 17.8)),
    ],
}
