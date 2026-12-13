--------------------------------------------------------------------
-- Chronicler :: Data/Campaigns
--
-- THIS IS THE CURATED PART. There is no API that enumerates every
-- quest in every expansion campaign:
--
--   * C_CampaignInfo only exposes campaigns the character has already
--     unlocked, and chapters do not expose their quest lists.
--   * C_QuestLine.GetQuestLineQuests gets you most of the way there,
--     but only per-map and only for lines the client has cached.
--
-- So: run /chron harvest in each zone and paste the output below.
-- Every addon in this space (AllTheThings, Storyline, WoW-Pro) ships
-- a dataset for exactly this reason.
--
-- SCHEMA
--   ns.Data.Campaigns[expansionID] = {
--       {
--           key        = "unique_string",   -- required, stable
--           name       = "Display Name",    -- optional if campaignID set
--           campaignID = 190,               -- optional, enriches header art
--           chapters   = {
--               { name = "Chapter Name", quests = { 12345, 12346 } },
--           },
--       },
--   }
--
-- `key` is what gets written to SavedVariables, so do not rename keys
-- casually or you will orphan people's last-viewed selection.
--------------------------------------------------------------------

local ADDON, ns = ...

ns.Data = ns.Data or {}

ns.Data.Campaigns = {

    ----------------------------------------------------------------
    -- 10 :: The War Within
    ----------------------------------------------------------------
    [10] = {
        {
            key  = "tww_main",
            name = "The War Within",
            -- campaignID = nil,  -- set once you've confirmed it in game
            chapters = {
                -- SAMPLE DATA -- these IDs are placeholders and are NOT
                -- verified. Replace with harvester output before relying
                -- on any of the numbers here.
                { name = "Call of the Worldsoul", quests = { 78708, 78709, 78710 } },
                { name = "Isle of Dorn",          quests = { 78711, 78712 } },
            },
        },
    },

    ----------------------------------------------------------------
    -- Populate these as you harvest. Empty tables are skipped by the
    -- UI, so it is safe to leave them in place as reminders.
    ----------------------------------------------------------------
    [0]  = {},   -- Classic
    [1]  = {},   -- Burning Crusade
    [2]  = {},   -- Wrath of the Lich King
    [3]  = {},   -- Cataclysm
    [4]  = {},   -- Mists of Pandaria
    [5]  = {},   -- Warlords of Draenor
    [6]  = {},   -- Legion
    [7]  = {},   -- Battle for Azeroth
    [8]  = {},   -- Shadowlands
    [9]  = {},   -- Dragonflight
    [11] = {},   -- Midnight
}
