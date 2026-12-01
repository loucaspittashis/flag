# Releasing FLAG

Releases are staged: features are already in the code but switched off in
`FLAG/Config.lua` (`features = { ... }`), and turned on one per release.

| Version | Feature switch    | Title                          | Planned    |
|---------|-------------------|--------------------------------|------------|
| 1.2.0   | -                 | Smarter gold                   | 2026-12-01 |
| 1.3.0   | `bestDungeon`     | Best dungeon for you           | 2026-12-02 |
| 1.4.0   | `rollAdvisor`     | Need or Greed?                 | 2026-12-03 |
| 1.5.0   | `marketWarnings`  | Market crash & spike warnings  | 2026-12-04 |
| 1.6.0   | `lootCard`        | Bags full? Toss or leave       | 2026-12-05 |

Some releases switch on two features (`feature = "a,b"` in PatchNotes.lua):
1.3.0 also turns on `welcomeCard`, 1.4.0 also `hourlyStatus`. Turn on every switch listed.

## Each release

1. In `FLAG/Config.lua`, set that version's feature to `true` (1.2.0 has none).
2. In `FLAG/PatchNotes.lua`, set its `date` to today.
3. Commit, then tag and push:
   ```
   git tag v1.3.0
   git push origin main v1.3.0
   ```
4. The Release workflow:
   - checks that the patch notes parse and that the version's feature is on (it fails otherwise);
   - builds the zips;
   - creates the GitHub release with the patch notes;
   - uploads to CurseForge with the same notes as the changelog.

Players get a one-time "Updated to x.y - see /flag notes" message, and a NEW badge on the Patch notes tab.

## Preview on your own PC

`/flag preview on`, then `/reload`. This turns on every staged feature for you only.

Each release must be a real feature with real notes. CurseForge bans "fake update streams".
