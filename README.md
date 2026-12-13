# Chronicler

Campaign and Loremaster completion tracking for World of Warcraft retail (12.1.0).

## Install

Unzip so the folder lands at:

```
World of Warcraft/_retail_/Interface/AddOns/Chronicler/
```

`Chronicler.toc` must sit directly inside `Chronicler/`, not one level deeper.
Then `/reload` or restart the client.

## Commands

| Command | Does |
| --- | --- |
| `/chron` | Toggle the window |
| `/chron config` | Open the settings panel |

`/chronicler` works as a long-form alias.

### Developer commands

Dataset tooling is hidden from players. `/chron dev` toggles dev mode (saved
account-wide, and never listed in `/chron` help). While dev mode is on, these
commands work and appear in help; while it is off they are treated as unknown.

| Command | Does |
| --- | --- |
| `/chron dev` | Toggle dev mode |
| `/chron harvest [uiMapID]` | Dump cached quest lines for a zone as paste-ready Lua |
| `/chron survey` | List every continent and how many quest lines the client has cached for it |
| `/chron dumpmeta <achievementID>` | Dump an achievement's criteria tree |

## Two tracker tabs, two very different data sources

**Tab 2 (Loremaster) works out of the box.** It derives everything at runtime
from achievement **7520** (`The Loremaster`), whose criteria are the
per-continent metas, whose criteria are zone achievements, whose criteria are
individual quest IDs. No dataset, localized names for free, self-updating each
patch.

7520 has 10 criteria, Eastern Kingdoms through Shadowlands (including
Cataclysm). Dragonflight, The War Within and Midnight are not part of it, so
they do not appear in Tab 2.

**Tab 1 (Campaigns) needs data you supply.** No API enumerates every quest in
every expansion campaign:

- `C_CampaignInfo` only exposes campaigns the character has already unlocked,
  and chapters do not expose their quest lists.
- `C_QuestLine.GetQuestLineQuests` gets close, but only per-map and only for
  lines the client has cached.

So `Data/Campaigns.lua` is a curated table, and `/chron harvest` generates it.
Every addon in this space ships a dataset for the same reason.

## Suggested build order

1. Drop the folder in and confirm Tab 2 renders. This validates the whole
   Collection to renderer pipeline against real data.
2. `CONTINENT_OVERRIDES` in `Modules/Loremaster.lua` is filled from
   `/chron dumpmeta 7520`. Still open: the Kul Tiras counterpart of
   "Loremaster of Zandalar". Run the dump on an Alliance character and add it.
   Cataclysm is deliberately unmapped, since its zones span several
   continents.
3. Turn on dev mode (`/chron dev`). Run `/chron survey` to see which
   continents have quest lines cached, then
   walk each expansion's zones with the world map open, run `/chron harvest`,
   paste into `Data/Campaigns.lua`. Budget real time here, this is the work.
4. Flip the warband toggle in settings if you want account-wide quest credit.

## Architecture

```
Core/Core.lua          namespace, saved vars, event bus, dirty-flag refresh
Core/QuestCache.lua    throttled async quest title resolution
Core/Harvester.lua     dev tooling, builds campaign datasets
Core/Options.lua       option list, Settings panel registration, ns.SetOption

Data/Expansions.lua    expansion name helpers
Data/Campaigns.lua     THE CURATED DATASET

Modules/Campaigns.lua  Tab 1 provider -> Collection
Modules/Loremaster.lua Tab 2 provider -> Collection

UI/Rows.lua            row mixin (loaded before the XML that uses it)
UI/Templates.xml       row templates
UI/MainFrame.lua       window, tabs, dropdown, progress bar, ScrollBox
UI/CampaignView.lua    Tab 1 dropdown + render
UI/LoremasterView.lua  Tab 2 dropdown + render
UI/OptionsView.lua     Tab 3, the same options as the Settings panel
```

Both modules emit the same `Collection` shape, so the renderer does not care
which tab it is drawing.

Tab 3 (Options) shows the same settings as Options > AddOns > Chronicler.
Both are built from `ns.OPTIONS` in `Core/Options.lua`, and changes go through
the same Settings API object, so either place updates the other. Add an option
to that list and it appears in both.

## Gotchas already handled

- `QUEST_LOG_UPDATE` fires constantly. All refreshes are coalesced through a
  half-second dirty flag rather than recomputing a 900-quest tree inline.
- Quest titles are not client-side until requested. `QuestCache` queues loads
  with a cap of 15 in flight; firing hundreds at once gets you throttled and
  empty strings back. Only results for quests it requested count against the
  cap, and unanswered requests time out after 10 seconds and are retried once.
- Achievement criteria can read `completed = false` until the client syncs.
  Every quest criterion is cross-checked against the quest completion flag.
- `C_QuestLine.GetAvailableQuestLines` returns nothing for maps the client has
  not loaded. Open the world map to a zone before harvesting it.
- `Settings.RegisterAddOnSetting` changed signature in 11.0, so options panel
  registration is wrapped in `pcall`. A failure there costs you the panel, not
  the addon.

## Blizzard assets used

| Need | Asset |
| --- | --- |
| Window chrome | `ButtonFrameTemplate` |
| Tabs | `PanelTabButtonTemplate` |
| Dropdown | `WowStyle1DropdownTemplate` (`UIDropDownMenu` is deprecated) |
| List | `WowScrollBoxList` + `MinimalScrollBar` |
| Row hover / stripe | atlases `Options_List_Hover`, `Options_List_Active` |
| Checkmarks | `Interface\RaidFrame\ReadyCheck-Ready` / `-NotReady` / `-Waiting` |
| Bar fill | `Interface\TargetingFrame\UI-StatusBar` |
| Borders | `BackdropTemplate` + `Interface\Tooltips\UI-Tooltip-Border` |
| Fonts | `GameFontNormal`, `GameFontHighlightSmall`, `GameFontDisableSmall` |

Use `/framestack` while hovering Blizzard's own quest log to find the exact
template behind any piece of chrome you want to match.

## Notes

- `## Interface: 120100` is the 12.1.0 build token. Bump it each patch or the
  client flags the addon out of date.
- All 10 achievement IDs in `CONTINENT_OVERRIDES` match an in-game
  `/chron dumpmeta 7520` (12.1.x). Kul Tiras is left out rather than guessed.
- Sample quest IDs in `Data/Campaigns.lua` are placeholders and clearly marked
  as such. Replace them before trusting any number in Tab 1.

## Development

- Formatting follows `.editorconfig` (3-space indent, LF, 120 columns).
- Lint with [luacheck](https://github.com/lunarmodules/luacheck): run `luacheck .`
  from the repo root. `.luacheckrc` lists the WoW globals the addon uses; add
  new API globals there as you start using them. CI runs the same check on
  every push and pull request.
- Releases are built by the [BigWigs packager](https://github.com/BigWigsMods/packager)
  from `.pkgmeta`. Pushing a tag such as `v0.2.0` builds the zip and attaches
  it to a GitHub release. CurseForge, Wago and WoWInterface uploads are wired
  in `.github/workflows/release.yml` but stay off until their API keys and
  project IDs are set.

## License

MIT. See [LICENSE](LICENSE).
