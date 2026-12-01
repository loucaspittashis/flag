# FLAG – Farming, Leveling, Auctions & Gear

A World of Warcraft: Forever addon that tells you, for every item in your bags and bank, **whether it goes to the Auction House, a vendor or disenchanting**. It also helps with farming, leveling and gear.

> **Players: you don't need Python or anything else in this repository.**
> The `.py` files here are our own developer tools. They are not part of the addon.
> If you're a developer, see [DEVELOPERS.md](DEVELOPERS.md).

## Install (1 minute)

1. Install **FLAG** from **CurseForge**, either in the CurseForge app or from the CurseForge website.
   *Manual install:* download the latest `FLAG-x.y.z.zip` from [Releases](../../releases) and extract it into
   `World of Warcraft\_forever_\Interface\AddOns\`, so you get `...\AddOns\FLAG\`.
2. Start the game and type **`/flag`**.

That's it. FLAG already includes recent prices for **every WoW: Forever auction house** (EU and US), and it picks yours automatically from your realm and faction. Open the Auction House once so it can confirm.

### Optional: fresher prices every hour

The prices inside the download are updated with each FLAG release. For **new prices every hour**:

- In game, open **FLAG > Settings > Hourly prices & auction house**. It shows step by step how to set up the small helper.
- The helper is a separate download (`FLAG-HourlyPrices.zip` on the [Releases](../../releases) page). Extract it and double-click `install.cmd`.
- It needs no Python and no account. It only downloads one public price file every hour.

## What it does

| Tab | What it's for |
|---|---|
| **Post to AH** | Items worth more on the AH. One click posts one auction (Blizzard's rules). |
| **Vendor & DE** | Junk and items better sold to a vendor or disenchanted. One button sells them, after you confirm. |
| **Market** | Price gaps between your AH and Blackwater, crafting profits, best materials to farm, snipes, trending prices and your price alerts. |
| **Farming** | Best mobs and nodes for gold at your AH's prices. Click a row for a map pin. Your own loot is recorded and replaces the estimates. |
| **Professions** | Cheapest route to 300 at your AH's prices: steps, shopping list and gold needed. |
| **Gear** | Upgrades for your spec, plus the best gear for sale on your AH within a budget. |
| **XP** | XP per hour, time to level, quest XP waiting and level history. |
| **My Gold** | Gold per hour, gold waiting in the mailbox, your auctions and a goal planner. |
| **What's new** (header button) | What's new in each version. |
| **Settings** (cog in the header) | Every option, grouped. |

**FLAG Bags.** Press B: one compact bag window in four groups - Upgrades, Quest, Sell (with its gold value) and Everything else - with all empty slots folded into one. Search by name or kind ("vendor", "gear"). Optional: Settings > Display > FLAG Bags, or `/flag bags off` for the game's own bags. It stays off if you use another bag addon.

**Loot help.** Need or Greed advice on group loot rolls, and a small card when your bags are full while looting that says what to toss.

**Bag badges.** Each item gets a colour, a corner icon and a short tag:
- **UP** (green arrow): an upgrade for you.
- **AH** (blue): post it.
- **HOT** (orange): the price is rising.
- **VEND** (red): sell it to a vendor.
- **DE** (purple): disenchant it.
- **SELL** (silver): a bank item whose price is spiking.
- **Skull**: the least valuable item when your bags are full.

**Tooltips.** Vendor value, AH value after the cut, trend, sales speed, best day and time to sell, a 24-hour forecast, and which of your characters already has the item.

**Also included.** A daily briefing, *Ask FLAG* (`/flag ask what should I sell`), a quest reward picker and the class reagents you always keep.

## Commands

| Command | What it does |
|---|---|
| `/flag` | Open or close the window |
| `/flag post` · `vendor` · `market` · `farm` · `prof` · `gear` · `xp` · `gold` · `settings` | Jump to a tab |
| `/flag brief` | Today's money moves |
| `/flag goal` | Goal planner |
| `/flag ask <question>` | Ask FLAG, e.g. `/flag ask price of Linen Cloth` |
| `/flag notes` | Patch notes |
| `/flag unkeep` | Undo "keep" on items |

`/fgr` works too, from FLAG's old name.

## Is it safe and allowed?

- **It never scans the Auction House in game.** Prices come from Blizzard's official public API, so there's no lag at the AH.
- **Every auction takes one real click.** Selling to a vendor happens only after you click and confirm. There's no automation.
- **It can't see or send anything private.** Addons can't use the internet; the optional helper only downloads a public price file.

## Good to know

- Badges show on the game's own bags and in bag addons like Baganator, Bagnon and BetterBags . They show only on your current character's bags, not when a bag addon shows an alt's bags.
- Bank items use your bank's contents from the last time you opened it.
- Posting uses the latest synced price. If the market just moved, check the price before you click.

## Problems or ideas?

Open an [issue](../../issues), or comment on the CurseForge page.
