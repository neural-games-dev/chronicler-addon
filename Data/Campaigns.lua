--------------------------------------------------------------------
-- Chronicler :: Data/Campaigns
--
-- Which campaigns Tab 1 lists, per expansion. Only campaign IDs live
-- here: names, chapters and every chapter's quests come from the
-- client at runtime (C_CampaignInfo + C_QuestLine; a campaign chapter
-- ID is also a quest line ID).
--
-- Picked from `/chron dumpcamp` on 12.1.7: each expansion's main
-- story plus its patch campaigns. Left out on purpose: test, skip,
-- catch-up, intro, tutorial and Lorewalking campaigns; campaigns whose
-- quests are all inside a listed one (e.g. the War Within zone
-- campaigns are chapters of 312); renown-style storylines.
--
-- Classic through Warlords of Draenor have no campaigns in the
-- client's campaign system; the Loremaster tab covers them.
--
-- SCHEMA
--   ns.Data.Campaigns[expansionID] = {
--      { key = "stable_key", campaign = 312 },                      -- everyone
--      { key = "stable_key", faction  = { Horde = 247, Alliance = 248 } },
--      { key = "stable_key", class    = { WARRIOR = 286, ... } },   -- UnitClass token
--      { key = "stable_key", covenant = { [1] = 119, ... } },       -- active covenant ID
--   }
--   Optional on any entry: name = "Fallback name", used only if the
--   client returns no campaign name.
--
-- An entry that resolves to no campaign for the current character
-- (wrong faction, class without an order hall, no covenant) is hidden.
--
-- `key` is what gets written to SavedVariables, so do not rename keys
-- casually or you will orphan people's last-viewed selection.
--------------------------------------------------------------------

local ADDON, ns = ...

ns.Data = ns.Data or {}

ns.Data.Campaigns = {

   ----------------------------------------------------------------
   -- 4 :: Mists of Pandaria
   -- 247/248 already contain Landfall, the Thunder King and the
   -- Siege of Orgrimmar as chapters.
   ----------------------------------------------------------------
   [4] = {
      { key = "mop_main", faction = { Horde = 247, Alliance = 248 } },
   },

   ----------------------------------------------------------------
   -- 6 :: Legion
   ----------------------------------------------------------------
   [6] = {
      { key = "legion_azsuna",       campaign = 275 },
      { key = "legion_valsharah",    campaign = 277 },
      { key = "legion_highmountain", campaign = 278 },
      { key = "legion_stormheim",    campaign = 280 },
      { key = "legion_nightfallen",  campaign = 288 },
      { key = "legion_insurrection", campaign = 289 },
      { key = "legion_legionfall",   campaign = 290 },
      { key = "legion_argus",        campaign = 291 },
      {
         key   = "legion_orderhall",
         class = {
            WARRIOR     = 286,
            PALADIN     = 292,
            HUNTER      = 293,
            ROGUE       = 294,
            PRIEST      = 295,
            SHAMAN      = 296,
            MAGE        = 297,
            WARLOCK     = 298,
            MONK        = 299,
            DRUID       = 300,
            DEMONHUNTER = 301,
            DEATHKNIGHT = 302,
         },
      },
   },

   ----------------------------------------------------------------
   -- 7 :: Battle for Azeroth
   -- 215/226 are the zone stories, 216/225 the War Campaign; the two
   -- do not overlap. (Campaigns 1 and 2 are an older War Campaign
   -- layout that duplicates both.)
   ----------------------------------------------------------------
   [7] = {
      { key = "bfa_zones",    faction = { Horde = 226, Alliance = 215 } },
      { key = "bfa_war",      faction = { Horde = 225, Alliance = 216 } },
      { key = "bfa_nazjatar", faction = { Horde = 223, Alliance = 217 } },
      { key = "bfa_mechagon", faction = { Horde = 222, Alliance = 218 } },
      { key = "bfa_visions",  faction = { Horde = 224, Alliance = 219 } },
   },

   ----------------------------------------------------------------
   -- 8 :: Shadowlands
   -- 156 is the main story through all four zones (130 is a
   -- near-identical copy).
   ----------------------------------------------------------------
   [8] = {
      { key = "sl_main", campaign = 156 },
      {
         key      = "sl_covenant",
         covenant = {
            [1] = 119,   -- Kyrian
            [2] = 113,   -- Venthyr
            [3] = 117,   -- Night Fae
            [4] = 115,   -- Necrolord ("The Art of War")
         },
      },
      { key = "sl_chains",    campaign = 138 },
      { key = "sl_firstones", campaign = 158 },
   },

   ----------------------------------------------------------------
   -- 9 :: Dragonflight
   -- 256 covers every zone plus the Blue, Green, Zaralek and Emerald
   -- Dream patch stories as chapters.
   ----------------------------------------------------------------
   [9] = {
      { key = "df_main",          campaign = 256 },
      { key = "df_silverpurpose", campaign = 192 },
   },

   ----------------------------------------------------------------
   -- 10 :: The War Within
   -- 312 holds the four zone campaigns as chapters.
   ----------------------------------------------------------------
   [10] = {
      { key = "tww_main",        campaign = 312 },
      { key = "tww_darkheart",   campaign = 240 },
      { key = "tww_lingering",   campaign = 260 },
      { key = "tww_sirenisle",   campaign = 276 },
      { key = "tww_undermine",   campaign = 264 },
      { key = "tww_kirintor",    campaign = 265 },
      { key = "tww_reddawn",     campaign = 267 },
      { key = "tww_knifesedge",  campaign = 271 },
      { key = "tww_ecological",  campaign = 283 },
      { key = "tww_shadowedsun", campaign = 269 },
   },

   ----------------------------------------------------------------
   -- 11 :: Midnight
   -- 324 includes "The Call of the Void" (333) as its last chapter.
   ----------------------------------------------------------------
   [11] = {
      { key = "mid_main",        campaign = 270 },
      { key = "mid_lightshadow", campaign = 284 },
      { key = "mid_ulatek",      campaign = 324 },
      { key = "mid_tomorrow",    campaign = 349 },
      { key = "mid_coreway",     campaign = 351 },
      { key = "mid_omnium",      campaign = 381 },
      { key = "mid_folio",       campaign = 380 },
   },
}
