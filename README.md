# FarmTracker

FarmTracker tracks farming sessions, dungeon runs, loot value, and gold per hour in WoW Forever.

## Features

- Floating tracker and live loot feed, with a LibDataBroker display for EllesmereUI DataBars and Titan Panel.
- Rolling dungeon lockout countdown and optional Dungeon Mode switching.
- Loot valuation through TradeSkillMaster, Auctionator, or BootyBayBroker, with vendor and disenchant estimates.
- Searchable Farm Finder with level filters, custom farms, and a pinned gold-per-hour benchmark.
- Session history grouped by session or zone, with conversion to hourly farm estimates.

## Slash Commands

| Command | Description |
| --- | --- |
| `/ft` | Toggle the tracker window. |
| `/ft config` | Open settings and profiles. |
| `/ft farms` | Open Farm Finder. |
| `/ft history` | Open Session History. |
| `/ft help` | List commands and aliases. |

## Requirements & Compatibility

- **WoW Version:** WoW Forever (interface `16001`).
- **Optional Integrations:** EllesmereUI, Titan Panel, TradeSkillMaster, Auctionator, and BootyBayBroker.
