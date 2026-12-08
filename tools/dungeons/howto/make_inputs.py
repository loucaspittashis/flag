import json, re
g = json.load(open('wowhead_guides.json', encoding='utf-8'))
dq = open('../../FLAG/DungeonQuests.lua', encoding='utf-8').read()
names = {int(a): b for a, b in re.findall(r'\[(\d+)\] = \{ n = "([^"]*)"', dq)}
groups = {"a": ["Hall of Thanes", "Ragefire Chasm", "Ruins of Lordaeron", "Wailing Caverns", "The Deadmines", "Shadowfang Keep", "The Stockade", "Excavation Site"],
          "b": ["Blackfathom Deeps", "City of Dalaran", "Scarlet Monastery", "Gnomeregan", "Razorfen Kraul", "The Drowned City"],
          "c": ["Razorfen Downs", "Krol'dok Stronghold", "Uldaman"],
          "d": ["Zul'Farrak", "Maraudon", "Alcaz Prison", "Sunken Temple"],
          "e": ["Blackrock Depths", "Blackmaw Hold"],
          "f": ["Lower Blackrock Spire", "Shaper's Terrace", "Upper Blackrock Spire"],
          "g": ["Dire Maul", "Scholomance", "Stratholme"]}
ids = dict(g['G'])
for k, ds in groups.items():
    data = [{"dungeon": d, "guide": "https://www.wowhead.com/forever/guide/%d" % ids[d],
             "quests": [{"id": q, "name": names.get(q, "?")} for q in g['GD'][d]['quests']]} for d in ds]
    json.dump(data, open(f'howto/input_{k}.json', 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
    print(k, sum(len(x['quests']) for x in data), sum(1 for x in data for q in x['quests'] if q['name'] == '?'))
