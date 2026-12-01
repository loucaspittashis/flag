# Simulation data (tools/talent_sim.py)

One file per class: `Warrior.json`, `Paladin.json`, ... with two parts.

```json
{
  "source": "talentsforever.com game-client data, generated 2026-11-27 (CC BY 4.0)",
  "talents": {
    "Natural Instinct": [
      { "kind": "critdmg", "per_rank": 10, "scope": "melee", "note": "+10% crit damage bonus per rank (melee abilities)" }
    ],
    "Lacerate": [
      { "kind": "custom", "parts": { "damage": 1.5, "threat": 4 }, "form": "Bear Form", "note": "Bear-only bleed ability" }
    ]
  },
  "profiles": {
    "feral_leveling_pve": { "goal": "leveling", "form": "Cat Form", "resource": "energy", "abilities": { "Claw": 0.30 } }
  }
}
```

## talents: every talent of the class, each a list of effects

Write effects from the talent's **in-game text** (talentsforever.com `desc`, per rank) and its `cost` line
(e.g. "Requires Bear Form"). Every talent must be present; a talent with no combat value gets `[]`.

| kind | value means | example |
|---|---|---|
| `damage` | % more damage | Savage Fury: 5 per rank, abilities [Claw, Rake, Shred, Maul, Swipe] |
| `crit` | +% crit chance | Sharpened Claws: 3 per rank, form Cat Form (if the text limits forms, use the build-relevant one; see below) |
| `critdmg` | +% crit damage bonus | Natural Instinct: 10 per rank, scope melee |
| `hit` | +% hit | |
| `haste` | +% attack/cast speed | |
| `healing` | % more healing | |
| `cost` | % cheaper (convert flat costs: -5 Energy on a 45-Energy Claw = 11%) | Ferocity |
| `resource` | % more resource per minute (estimate) | Furor (Cat part), Blood Frenzy |
| `casttime` | seconds faster cast | |
| `cooldown` | % more uses of the scoped ability, as damage % of its share | |
| `mitigation` | % less damage taken | |
| `armor` | % more armor | Thick Hide |
| `avoid` | +% dodge / parry / block | |
| `selfheal` | % health regained (rough) | |
| `stat` | +% of a stat, needs "stat": strength/agility/intellect/stamina/spirit | Heart of the Wild |
| `ap` | flat attack power at level 60 | Predatory Strikes: 150% of level -> per_rank 30 |
| `spellpower` | flat spell power at level 60 | |
| `threat` | % more threat | |
| `speed` | % movement speed | |
| `control` | a stun/root/interrupt/snare: value 2-6 for how useful | |
| `custom` | anything else: `"parts": {"damage": x, "survival": y, "downtime": z, "utility": u, "threat": t, "healing": h}` **per rank**, in % terms | procs, new abilities, capstones |

Optional fields on an effect:
- `"abilities": [...]` - only these abilities (exact spell names from the spellbook / talents)
- `"school": "Fire"` - only that spell school
- `"scope": "melee" | "spells" | "periodic"` - only melee / only spells / only periodic damage
- `"form": "Cat Form"` - only works in that form (the engine gives 0 if the build plays another form)
- `"values": [r1, r2, ...]` instead of `per_rank` when ranks aren't linear
- `"note"` - short reason (keep it; it's printed by --explain)

A talent that does two different things gets two effects. If a talent works in two forms with different
effects (Furor: Bear rage AND Cat energy), write one effect per form.

## profiles: one per build key in TalentCompass/Plans/<Class>.lua

| field | meaning |
|---|---|
| goal | leveling / damage / tank / heal / pvp |
| form | the form/stance the build fights in ("" if none); `alsoForms` for others it uses |
| resource | energy / rage / mana |
| abilities | share of the build's damage (healers: healing) per ability, sums to ~1 (white melee hits are not an ability: leave them out, they count via scope "melee") |
| uses | other spells it casts (talents on them get a small value) |
| schools | damage (or healing) share per school for casters |
| meleeShare / spellShare | share of damage from melee vs spells |
| periodic | share of damage over time |
| crit, critMult | typical crit chance (0.2 = 20%) and crit multiplier (2.0 melee, 1.5 spells) |
| castTime | typical cast time (casters) |
| apBase / spBase | typical attack power / spell power at the build's level range (for `ap` / `spellpower`) |
| apShare | share of damage that scales with attack power (~0.6 melee) |
| stats | what +1% of a stat is worth per part, e.g. `"strength": {"damage": 0.45}` |
| hitValue | value of 1% hit vs 1% damage (0.8 default; lower if usually hit-capped) |
