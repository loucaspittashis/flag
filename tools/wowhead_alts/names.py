import json, sys, re, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from decoder import decode
from plans import plans
CLASSW = r' (Druid|Hunter|Mage|Paladin|Priest|Rogue|Shaman|Warlock|Warrior)'
KEEP = {  # earlier hand names, by build code
 '050022-50230302123110124011-055_t0': 'Bear tank - hybrid', '050022-5023030212310112501-055_t0': 'Bear tank - raid',
 '050205223101311531-5500003-003_t0': 'Pure Arcane', '050205220102211531-505230012001_t0': 'Arcane/Fire PvP',
 '-5550000123011303-2035000311113002_t0': 'Frostfire', '050205220002201-35523001230103-002_t0': 'Fire/Arcane PvP',
 '50320015222121251-5-052300002_t0': 'Holy healing - dungeons', '05025211220021-0530210221310152_t0': 'Holy/Protection tank',
 '-05302102213101-5223330120100035_t0': 'Protection/Retribution tank', '05025211220021--5523300120100033_t0': 'Holy/Retribution tank',
 '50325210020021-503221300130215_t0': 'Holy/Protection PvP', '520015031333011-30505110102-005_t0': 'Discipline leveling',
 '005305201333011331-3020511302_t0': 'Discipline/Holy PvP', '00530020033-3-55002221201312051_t0': 'Shadow PvP - Blackout',
 '2550001013520105--0550305003_t0': 'Affliction/Destruction raid (SM/Ruin)', '2550001013520105--0550205103_t0': 'Affliction/Destruction dungeons',
 '2252002013421105-0050233201201101_t0': 'Soul Link PvP', '2152002013521104--20500551031_t0': 'Affliction/Destruction PvP',
 '011-0305003201220301351-0050055003_t0': 'Demonology (Fire)', '0052030313021-0050233201201131151_t0': 'Demonic Pact/Affliction PvP',
 '0052-0050233201201131351-00550001_t0': 'Demonic Pact/Shadowburn PvP', '2252000013001-0050203201221231-20530001_t0': 'Tri-spec PvP',
 '205-0050203001-0050355103101351_t0': 'Destruction - Demonic Sacrifice', '-1050203201221101-20550551031003_t0': 'Soul Link/Conflagrate PvP',
 '-0050203201201-2050055133101351_t0': 'Fel Domination/Destruction PvP', '2252000013021--2051055103101351_t0': 'Curse of Exhaustion/Destruction PvP',
 '353030130020152-05-050033120301_t0': 'Arms/Protection tank',
}
def gaps(root, S):
    B = json.load(open(S + '/builds_all.json')); out, seen = [], set()
    for i, b in enumerate(B):
        got, bad = decode(b['cls'], b['code'], root)
        if bad or sum(got.values()) != 51 or b['code'] in seen: continue
        pl = plans(root, b['cls'])
        best = min((sum(abs(got.get(n, 0) - t.get(n, 0)) for n in set(got) | set(t)), k) for k, _, t in pl)
        if best[0] < 14: continue
        seen.add(b['code']); out.append((i, b, got, best))
    return out
def auto_name(b):
    h = re.sub(r'^(Talent Builds for |Best )', '', b['h2']); h = re.sub(r' in WoW:? Forever', '', h)
    h = re.sub(CLASSW, '', h).replace(' and Dungeon', '').replace(' Dungeon and Raid', '').replace(' and Raiding', '')
    h = re.sub(r'^Leveling as (a |an )?', '', h).replace(' DPS', '').replace(' Healer', '').replace(' Tank', ' tank')
    h = h.replace('PvE Raid Builds', 'raid').replace('PvE Raid Build', 'raid').replace('PvE Dungeon Build', 'dungeons').replace('PvE Build', '').replace('Build', '').replace('Builds', '').strip()
    if b['page'].endswith('leveling-tips') and 'leveling' not in h.lower(): h += ' leveling'
    tab = b['tab'] if b['tab'] and len(b['tab']) > 1 and b['tab'] not in ('Restoration', 'Levels 1-60', 'Standard PvP') else ''
    if tab: h = f'{h} - {tab}'
    return re.sub(r'\s+', ' ', h).strip()
if __name__ == '__main__':
    root = sys.argv[1]
    for i, b, got, best in gaps(root, os.path.dirname(os.path.abspath(__file__))):
        print(i, b['cls'], '|', KEEP.get(b['code']) or auto_name(b), '|', best)
