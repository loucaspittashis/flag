import re, os
def plans(root, cls):
    src = open(os.path.join(root, 'TalentCompass/Plans', cls.capitalize() + '.lua'), encoding='utf-8').read()
    res = []
    for part in re.split(r'\bkey = "', src)[1:]:
        key = part.split('"', 1)[0]
        name = re.search(r'name = "([^"]+)"', part).group(1)
        body = part.split('points = {', 1)[1] if 'points = {' in part else ''
        body = re.split(r'\n\s*(?:notes|optional|stats|summary)\s*=', body)[0]
        tot = {}
        for n, r in re.findall(r'\{ "([^"]+)",\s*(\d+),', body):
            tot[n] = tot.get(n, 0) + int(r)
        res.append((key, name, tot))
    return res
