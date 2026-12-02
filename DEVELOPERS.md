# FLAG – developer notes

> **Players don't need anything on this page.** Install FLAG from CurseForge and type `/flag`; see [README.md](README.md).
> This page is for building FLAG's data yourself: the Python tools, the Blizzard API sync and packaging.

*(formerly "Forever Gold Router". The saved-data variable keeps its old name `ForeverGoldRouterDB`, so existing settings carry over.)*

## Price files per auction house

A GitHub Action syncs **every WoW: Forever auction house** (EU + US) every hour and publishes the files on the
[`data` branch](../../tree/data): `<region>/<house>.lua`. Copy the file for your house into `AddOns/FLAG/` as
`MarketTrends.lua` and `/reload`. The header shows the faction the file is for and warns if it doesn't match your character.
(Run `python sync_trends.py --list-houses` to see house numbers: Alliance and Horde houses come in groups with their Blackwater house.)

## Tabs (the number on a tab = things waiting for you)

| Tab | What it's for | Number on the tab |
|---|---|---|
| Post to AH | Items worth more on the AH; one click per auction | items ready to post |
| Vendor & DE | Junk and items better sold to a vendor or disenchanted | items to sell/disenchant |
| Market | Gaps, Flips, Crafting, Farm, Snipes, Trending, Supply, Bank, and your price **Alerts** | price alerts that triggered |
| Farming | Best mobs and nodes for gold, your loot log, map pins | - |
| Professions | Cheapest route to 300 for your crafting professions at your AH prices: steps, shopping list, gold needed (data: `build_profession_db.py`, run once) | - |
| Gear | Upgrade check for your spec, compare two items, stat values | upgrades in your bags |
| XP | XP per hour, time to level, quest XP, level history | - |
| My Gold | Gold per hour, gold waiting in mail, your auctions (undercut/sold/expired) | auctions undercut |
| Settings | Every option, grouped: Pricing, Auctions, Selling, Display, Helpers | - |

Commands: `/flag` or `/fgr` (`post`, `vendor`, `market`, `farm`, `prof`, `gear`, `xp`, `alerts`, `gold`, `settings`).

A light World of Warcraft: Forever addon (`Interface: 16001`) that answers one question for every item in your bags and bank: **should this go to the Auction House or to a vendor?**

- **Bag & bank badges** (colour + corner icon + a short tag): **UP** green arrow = upgrade for your spec, **AH** blue square = post it, **HOT** orange circle = price rising, **VEND** red cross = vendor it, **DE** purple diamond = disenchant, **SELL** silver moon = bank item spiking, **DROP** skull = least valuable item when bags are full
- **Post Queue:** one click posts one auction. Blizzard rules don't allow posting everything at once.
- **Vendor Cleanup:** one button sells all junk at a merchant. It asks you to confirm first and never sells epics.
- **Market & Alerts:** one list with filter chips:
  - **Bank:** your bank items spiking in price
  - **Gaps:** buy on Blackwater (neutral) and sell on your Horde AH, or the reverse. Profits include both AH cuts.
  - **Crafting:** recipes whose crafted item sells for more than its materials cost
  - **Farm:** materials that sell the most gold per day
  - **Snipes:** gear listed at half its usual price or less
  - **Flips:** items listed below vendor price
  - **Trending:** biggest 24h price rises
  - **Supply:** items where many listings expire soon, so prices often go up
- **Farming tab:** mobs ranked by **gold per kill** at your AH prices (coins plus drop chance × item value). Filters: Near my level, All levels, Dungeons & raids, My loot log. **Click a row** to put a pin on the map (also a TomTom arrow, if you have TomTom).
  - **Your own loot is recorded automatically:** kills, coins and drops per mob. After 20 kills of a mob, your real numbers replace the estimates; those rows are marked "(yours)".
  - **Mining & Herbs:** every vein and herb by zone with **gold per node**, required skill (red when above yours), number of spawn points, and map pins.
  - **Skinning:** with "Add skinning value" ticked and Skinning learned, skinnable beasts include their leather/hide value in gold per kill.
- **XP bar** (replaces Blizzard's): **deep blue** = your XP, **gold** = XP waiting in completed quests you haven't turned in, **light cyan** = rested bonus. The text shows XP/hour, time and kills to level, session time and time at this level. Hover it for details; Shift-drag to move it. You can switch it off in the XP tab.
- **XP tab:** XP per hour, time to level, quest XP ready, rested XP, time this session, time at this level, how long your last level took, total played; completed quests with their XP; where this session's XP came from; and how long each level took.
- **My Gold tab:**
  - **This session:** gold looted, vendored, from AH mail, spent, items looted (at AH value), and **gold per hour**.
  - **My auctions:** per item, posted/sold/expired and average sale price ("sells well" / "vendor it next time").
  - **Recent AH activity:** your latest posts, sales and expiries.
- **Open all AH mail:** a button on the mailbox (or `/fgr mail`) collects all auction mail and records sales for your history.
- **Bags-full helper:** when 2 or fewer bag slots are free, your least valuable item gets a **skull** marker and you get a chat message.
- **Alerts tab:** watch any item ("below 1.5g" / "above 9g"). When an alert triggers you get an on-screen warning, a sound and a chat line, plus a **Windows notification** from the hourly sync.
- **Disenchant compare:** green, blue and epic gear also shows its **disenchant value**: the average worth of the materials at your AH prices. If it beats both the AH and the vendor, the item gets a **purple diamond** badge and appears under "Disenchant instead" in the Vendor & DE tab. The Vendor All button never sells these. The tooltip says when your Enchanting skill is too low. Data comes from `build_disenchant_db.py` (VMaNGOS, vanilla rules).
- **Minimap button:** left-click opens or closes the window, right-click opens Settings, drag to move it around the minimap, and hover for a quick summary. `/fgr minimap` hides or shows it.
- **Hover help:** every tab name and every column title marked (?) explains itself when you hover it.
- **Undercut wall:** the Post Queue and tooltips show roughly how many units are listed cheaper than your price
- **Best time to post:** after 3+ days of syncs, tooltips show the hour an item's price is usually highest
- **Tooltips:** vendor value, net AH value after the cut, how much more the AH earns in gold **and** %, 24h trend and sales speed
- **Smart pricing:** fast sellers are posted 10% above market and slow sellers 5% below; change these numbers in `Config.lua` or turn it off in Settings
- **Price buttons:** −5% / −1% / +1% / +5% / Reset on the next item before you post it
- **Keybinding:** Esc → Options → Keybindings → AddOns → FLAG → "Post next item". One key press posts one auction.

## Why it's light

The addon **never scans the Auction House in-game.** The market analysis runs on your PC in `sync_trends.py`, which downloads the whole AH from Blizzard's official Web API and saves the results to `MarketTrends.lua`. In the game, the addon:

1. reads that file once when you log in or `/reload`
2. re-checks only your own bag slots, and only when they change (bursts of changes are grouped into one check)

Opening the AH sends no search queries and adds no lag.

## Files

| File | What it does | Edit it? |
|---|---|---|
| `FLAG/Config.lua` | **All settings: rules, colors, sizes, fonts, badge icons** | Yes, start here |
| `FLAG/Core.lua` | Pricing math, bag scanner, posting, vendoring, `/fgr` | When changing logic |
| `FLAG/UI.lua` | The window and its 4 tabs | When changing layout |
| `FLAG/Overlays.lua` | Bag/bank badges and tooltip lines | Rarely |
| `FLAG/MarketTrends.lua` | Price data (generated) | No, `sync_trends.py` overwrites it |
| `sync_trends.py` | Downloads AH data and writes `MarketTrends.lua` | Settings block at the top |
| `market_insights.py` | Price gaps, crafting, farming, snipes, supply, best hour | Settings block at the top |
| `sync_hourly.pyw` | Silent wrapper the hourly scheduled task runs | No |
| `desktop_alerts.py` | Windows notifications for your price alerts | Rarely |
| `build_farm_db.py` | Builds `sync_data/farm_db.json` (mobs, locations, drop rates) | Settings block at the top |
| `FLAG/Farming.lua` | Loot recorder + Farming tab | When changing the tab |
| `FLAG/Alerts.lua` | Price alerts + Alerts tab | When changing the tab |
| `FLAG/MyGold.lua` | Session tracker, auction history, Open all AH mail, My Gold tab | When changing the tab |
| `build_gather_db.py` | Builds `sync_data/gather_db.json` (mining/herb nodes, skinning) | Settings block at the top |
| `build_disenchant_db.py` | Builds `sync_data/disenchant_db.json` | Rarely |

### Farming data (`build_farm_db.py`)
Run it once, then again after big game patches:
```bash
python build_farm_db.py
```
- **Mob names, levels, map locations, and which mob drops what:** from **QuestieDB** (your installed Questie addon, WoW: Forever build).
- **Who sells each recipe and material on WoW: Forever, for which faction, and where:** also from **QuestieDB** (Forever build), used by `build_profession_db.py`. Profession routes only count a vendor that serves your faction; recipe items QuestieDB doesn't know keep the VMaNGOS (classic) source.
- **Drop chances and coin drops:** from the open-source **VMaNGOS** database (vanilla 1.12 data, downloaded once, about 30 MB). These are **estimates**: WoW: Forever-only mobs and items have no rates, and Forever loot changes aren't included. Your own loot recordings replace the estimates as you play.
- Both projects are **GPL-licensed**. Using them on your own PC is fine. If you publish this addon with their data inside, the addon must also be GPL.

`MarketTrends.lua` ships with **sample prices**, so everything works right away. The window header says "Sample prices" until you run the sync script.

## Install the addon

1. Copy the `FLAG` folder into
   `World of Warcraft\_forever_\Interface\AddOns\`.
   The game folder name may differ; it's the one containing your WoW: Forever `Interface` folder.
2. Start the game and type `/fgr`.

### Slash commands

| Command | Action |
|---|---|
| `/fgr` | Open or close the window |
| `/fgr post` / `vendor` / `market` / `settings` | Jump to a tab |
| `/fgr profit 25` | Minimum profit over vendor (5–100%) |
| `/fgr reset` | Bring back skipped and posted items |
| `/fgr scan` | Rescan bags now |

## Set up live prices (`sync_trends.py`)

### 1. Get free Blizzard API credentials
1. Go to <https://develop.battle.net/access/clients> and log in.
2. Create a client with any name. The redirect URL can be `http://localhost`.
3. Copy the **Client ID** and **Client Secret**. Keep the secret private.

### 2. Install Python requirements
Install Python 3.9 or newer, then run:
```bash
pip install requests
```

### 3. Save your credentials as environment variables
Windows (PowerShell):
```powershell
setx BLIZZARD_CLIENT_ID "your-client-id"
setx BLIZZARD_CLIENT_SECRET "your-client-secret"
```
Close the terminal and open a new one so the variables load.

### 4. Find your ruleset and auction house IDs
```bash
python sync_trends.py --region eu --list-houses
```

### 5. Sync
```bash
python sync_trends.py --region eu --ruleset <ID> --house <ID>
```
Then type `/reload` in game.

Blizzard refreshes AH data about **once an hour**, so running the script more often won't give fresher prices.

### Automatic hourly sync
A Windows scheduled task named **"Forever Gold Router Sync"** runs `sync_hourly.pyw` every 10 minutes while your PC is on. Each run first checks (cheaply) whether Blizzard has published a new AH snapshot and only downloads when there is one, so your data is at most ~10 minutes behind Blizzard. It runs silently, with no window, and writes to both the project folder and your game's AddOns folder. In game, type `/reload` to load the new prices.

- **Log:** `sync_data/sync.log` shows each run's time, OK or FAILED, and its output.
- **Pause:** `Disable-ScheduledTask -TaskName "Forever Gold Router Sync"`
- **Resume:** `Enable-ScheduledTask -TaskName "Forever Gold Router Sync"`
- **Remove:** `Unregister-ScheduledTask -TaskName "Forever Gold Router Sync" -Confirm:$false`

### How the numbers are calculated
- **Price:** the average of the cheapest 15% of listed units. This keeps a single troll-cheap listing from skewing the price.
- **24h trend:** today's price compared with the snapshot closest to 24 hours ago, stored in the `sync_data` folder, one history file per auction house. You need about a day of syncs before trends show up.
- **Sales velocity** (`HIGH`/`NORMAL`/`SLOW`, or `UNKNOWN` until there are 12 hours of history): an **estimate**. Smart pricing leaves `UNKNOWN` items at the market price. Blizzard's API shows listings, not sales, so the script counts auctions that disappeared between runs while they still had time left. It needs several runs to become meaningful.
- **Below-vendor flips:** items listed for less than an NPC vendor pays for them.

### If the API returns 404
Blizzard hasn't published documentation for the WoW: Forever API yet. The script uses the `dynamic-forever-{region}` namespace and the `/data/wow/ruleset/{id}/auctions/{house}` paths. If Blizzard uses different ones, change the **SETTINGS** block at the top of `sync_trends.py`, or pass `--namespace` / `--static-namespace`.

## Blizzard ToS compliance
- Each auction is posted by **one real mouse click** (`C_AuctionHouse.PostItem` / `PostCommodity` run inside the button's `OnClick`). There's no automation or looping.
- Selling to a vendor uses the normal `UseContainerItem` that any "sell junk" addon uses, and only after you click and confirm.
- Market data comes from Blizzard's **official public API**.

## Package for CurseForge
Zip **only the addon folder**. The zip must contain `FLAG/` at its root, and the Python script and history files must stay out.

PowerShell:
```powershell
Compress-Archive -Path FLAG -DestinationPath FLAG-1.0.0.zip -Force
```

## Limitations
- Badges work on Blizzard's default bags. Bag replacement addons like Bagnon or ArkInventory draw their own slots and won't show them, but tooltips and the window still work.
- Bank alerts use your bank's contents from the last time you opened it.
- Posting uses the synced price. If the market moved since your last sync, check the price before clicking.
