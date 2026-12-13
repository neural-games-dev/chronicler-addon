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
| `/chron dumpcat [categoryID]` | Save an achievement category tree (default: Quests) with all criteria to `ChroniclerDB.devDump` |
| `/chron dumpcamp` | Save every campaign the client knows, with its chapters, to `ChroniclerDB.devDump` |
| `/chron dumpclear` | Delete the saved dumps |

The dump commands write to SavedVariables because their output is far larger
than the chat window holds. `/reload` afterwards to write the file, then read
`WTF/Account/<account>/SavedVariables/Chronicler.lua`.

## Where the tracker data comes from

Both tracker tabs read their quests from the client at runtime. No quest IDs
are shipped with the addon.

**Tab 2 (Loremaster)** walks achievement trees. Achievement **7520** (`The
Loremaster`) has 10 criteria, the per-continent metas from Eastern Kingdoms
through Shadowlands (including Cataclysm). Dragonflight, The War Within and
Midnight have their own Loremaster metas outside 7520 (16585, 20596, 62110),
listed in `LATER_METAS` in `Modules/Loremaster.lua`. Each meta's criteria are
zone achievements, whose criteria are quests. Some older zone achievements
(Northrend in particular) use storyline criteria without quest IDs; those zones
show as a single complete or incomplete line.

**Tab 1 (Campaigns)** uses the client's campaign system. `Data/Campaigns.lua`
only lists which campaign IDs to show per expansion, resolved per character
(faction, class order hall, Shadowlands covenant). Names and chapters come from
`C_CampaignInfo`, and each chapter ID is also a quest line ID, so
`C_QuestLine.GetQuestLineQuests(chapterID)` returns its quests. This works for
every campaign the client knows, unlocked or not. The client has no campaigns
for Classic through Warlords of Draenor; Tab 2 covers those.

To add a campaign, find its ID with `/chron dumpcamp` and add an entry to
`Data/Campaigns.lua`.

## Suggested build order

1. Drop the folder in and confirm both tracker tabs render.
2. Still open in `CONTINENT_OVERRIDES` (`Modules/Loremaster.lua`):
   - The Kul Tiras counterpart of "Loremaster of Zandalar". Run
     `/chron dumpmeta 7520` on an Alliance character and add it.
   - Midnight's continent uiMapID, so "Current Region" finds "Loremaster of
     Midnight".

   Cataclysm is deliberately unmapped, since its zones span several
   continents.
3. Check the Alliance side of the faction-split campaigns in
   `Data/Campaigns.lua` on an Alliance character.
4. Flip the warband toggle in settings if you want account-wide quest credit.

## Architecture

```
Core/Core.lua          namespace, saved vars, event bus, dirty-flag refresh
Core/QuestCache.lua    throttled async quest title resolution
Core/Harvester.lua     dev tooling: quest lines per map, achievement criteria
Core/DevDump.lua       dev tooling: achievement and campaign dumps to SavedVariables
Core/Options.lua       option list, Settings panel registration, ns.SetOption

Data/Expansions.lua    expansion name helpers
Data/Campaigns.lua     which campaign IDs Tab 1 lists, per expansion

Modules/Campaigns.lua  Tab 1 provider -> Collection
Modules/Loremaster.lua Tab 2 provider -> Collection

UI/Rows.lua            row mixin (loaded before the XML that uses it)
UI/Templates.xml       row templates
UI/MainFrame.lua       window, tabs, breadcrumbs (ns.UI:SetNav), search, progress bar, ScrollBox
UI/CampaignView.lua    Tab 1 breadcrumbs + render (all > expansion > campaign)
UI/LoremasterView.lua  Tab 2 breadcrumbs + render (all > Loremaster meta)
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
| Breadcrumbs | `NavBarTemplate` + `NavButtonTemplate` (the World Map's nav bar, from Blizzard_FrameXML) |
| Search | `SearchBoxTemplate` (searches everything below the current breadcrumb level; shared by both tracker tabs) |
| Dropdown (Options tab) | `WowStyle1DropdownTemplate` (`UIDropDownMenu` is deprecated) |
| List | `WowScrollBoxList` + `MinimalScrollBar` |
| Row hover / stripe | atlases `Options_List_Hover`, `Options_List_Active` |
| Checkmarks | `Interface\RaidFrame\ReadyCheck-Ready` / `-NotReady` / `-Waiting` |
| Bar fill | `Interface\TargetingFrame\UI-StatusBar` |
| Borders | `BackdropTemplate` + `Interface\Tooltips\UI-Tooltip-Border` |
| Fonts | `GameFontNormal`, `GameFontHighlightSmall`, `GameFontDisableSmall` |

Use `/framestack` while hovering Blizzard's own quest log to find the exact
template behind any piece of chrome you want to match.

## Notes

- `## Interface: 120107` is the 12.1.7 build token. Bump it each patch or the
  client flags the addon out of date.
- All achievement IDs in `Modules/Loremaster.lua` and campaign IDs in
  `Data/Campaigns.lua` come from in-game dumps on 12.1.7 (Horde character).
  Kul Tiras is left out rather than guessed.
- Campaign quest lists can include optional or alternate quests, so a
  campaign you finished may not read exactly 100%.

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
