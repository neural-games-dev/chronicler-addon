--------------------------------------------------------------------
-- Chronicler :: Modules/Campaigns  (Tab 1)
--
-- Data/Campaigns.lua says which campaign IDs to list. Everything else
-- comes from the client:
--
--   C_CampaignInfo.GetCampaignInfo(campaignID)        name, art kit
--   C_CampaignInfo.GetChapterIDs(campaignID)          ordered chapters
--   C_CampaignInfo.GetCampaignChapterInfo(chapterID)  chapter name
--   C_QuestLine.GetQuestLineQuests(chapterID)         chapter quests
--                                                     (chapter ID == quest line ID)
--
-- Produces the same Collection shape the Loremaster module produces,
-- so the UI renderer does not care where the data came from.
--
-- Collection = {
--    key, name, textureKit,
--    groups = { { name, completed, done, quests = { {questID, completed, inLog} } } },
--    done, total,
-- }
--------------------------------------------------------------------

local ADDON, ns = ...

local Campaigns = {}
ns.Campaigns = Campaigns

--------------------------------------------------------------------
-- Which campaign an entry means for this character
--------------------------------------------------------------------

local function ActiveCovenantID()
   if C_Covenants and C_Covenants.GetActiveCovenantID then
      local id = C_Covenants.GetActiveCovenantID()
      if id and id > 0 then return id end
   end
   return nil
end

--- The campaign ID an entry resolves to for the current character, or
--- nil when it does not apply (other faction, no order hall, no covenant).
local function ResolveCampaignID(def)
   if def.campaign then
      return def.campaign
   elseif def.faction then
      return def.faction[UnitFactionGroup("player") or ""]
   elseif def.class then
      local _, classToken = UnitClass("player")
      return def.class[classToken or ""]
   elseif def.covenant then
      local covenantID = ActiveCovenantID()
      return covenantID and def.covenant[covenantID]
   end
   return nil
end

--------------------------------------------------------------------
-- Campaign structure from the client. Static game data, so it is
-- cached for the session; only completion is recomputed on refresh.
--------------------------------------------------------------------

local structureCache = {}   -- campaignID -> { name, textureKit, chapters = { {id, name, quests} } }

local function GetStructure(campaignID)
   local cached = structureCache[campaignID]
   if cached then return cached end

   local info = C_CampaignInfo.GetCampaignInfo(campaignID)
   if not info then return nil end

   local structure = {
      name       = info.name,
      textureKit = info.uiTextureKit,
      chapters   = {},
   }

   for index, chapterID in ipairs(C_CampaignInfo.GetChapterIDs(campaignID) or {}) do
      local quests = C_QuestLine.GetQuestLineQuests(chapterID) or {}
      -- A handful of chapters expose no quests (e.g. a placeholder
      -- chapter); they would only add an empty header.
      if #quests > 0 then
         local chapterInfo = C_CampaignInfo.GetCampaignChapterInfo(chapterID)
         table.insert(structure.chapters, {
            id     = chapterID,
            name   = (chapterInfo and chapterInfo.name) or ("Chapter " .. index),
            quests = quests,
         })
      end
   end

   -- Do not cache an empty result: the data may simply not be ready yet.
   if #structure.chapters > 0 then
      structureCache[campaignID] = structure
   end
   return structure
end

--------------------------------------------------------------------
-- Public
--------------------------------------------------------------------

--- Resolve one Data/Campaigns entry for this character.
--- Returns { key, campaignID, name } or nil if it does not apply.
function Campaigns:Resolve(def)
   local campaignID = ResolveCampaignID(def)
   if not campaignID then return nil end

   local structure = GetStructure(campaignID)
   if not structure or #structure.chapters == 0 then return nil end

   return {
      key        = def.key,
      campaignID = campaignID,
      name       = structure.name or def.name or def.key,
   }
end

--- Every expansion with at least one campaign that applies to this
--- character, in expansion order. `campaigns` holds resolved entries.
function Campaigns:GetExpansions()
   local out = {}
   for id = 0, ns.Data.MAX_EXPANSION do
      local resolved = {}
      for _, def in ipairs(ns.Data.Campaigns[id] or {}) do
         local entry = self:Resolve(def)
         if entry then table.insert(resolved, entry) end
      end

      if #resolved > 0 then
         table.insert(out, {
            expansionID = id,
            name        = ns.Data.GetExpansionName(id),
            campaigns   = resolved,
         })
      end
   end
   return out
end

--- Find a resolved campaign by expansion + key.
function Campaigns:GetDefinition(expansionID, campaignKey)
   for _, def in ipairs(ns.Data.Campaigns[expansionID] or {}) do
      if def.key == campaignKey then
         return self:Resolve(def)
      end
   end
   return nil
end

--- Build a full Collection for one campaign.
function Campaigns:BuildCollection(expansionID, campaignKey)
   local entry = self:GetDefinition(expansionID, campaignKey)
   if not entry then return nil end

   local structure = GetStructure(entry.campaignID)

   local collection = {
      key         = campaignKey,
      expansionID = expansionID,
      campaignID  = entry.campaignID,
      name        = entry.name,
      textureKit  = structure.textureKit,
      groups      = {},
      total       = 0,
      done        = 0,
   }

   for _, chapter in ipairs(structure.chapters) do
      local group = { name = chapter.name, quests = {}, done = 0 }

      for _, questID in ipairs(chapter.quests) do
         local isDone = ns.IsQuestComplete(questID)
         table.insert(group.quests, {
            questID   = questID,
            completed = isDone,
            inLog     = (not isDone) and ns.IsQuestInLog(questID) or false,
         })
         if isDone then group.done = group.done + 1 end
      end

      group.completed  = group.done == #group.quests
      collection.total = collection.total + #group.quests
      collection.done  = collection.done + group.done
      table.insert(collection.groups, group)
   end

   return collection
end

--- Roll one expansion (from GetExpansions) up into a summary row:
--- totals plus one child per campaign.
local function SummarizeExpansion(self, exp)
   local expTotal, expDone, children = 0, 0, {}

   for _, entry in ipairs(exp.campaigns) do
      local c = self:BuildCollection(exp.expansionID, entry.key)
      if c then
         expTotal = expTotal + c.total
         expDone  = expDone + c.done
         table.insert(children, {
            key         = c.key,
            name        = c.name,
            done        = c.done,
            total       = c.total,
            expansionID = exp.expansionID,
         })
      end
   end

   return {
      expansionID = exp.expansionID,
      name        = exp.name,
      done        = expDone,
      total       = expTotal,
      children    = children,
      banner      = GetExpansionDisplayInfo and
         GetExpansionDisplayInfo(exp.expansionID) or nil,
   }
end

--- Summary for a single expansion, or nil if it has no campaigns that
--- apply to this character.
function Campaigns:BuildExpansionSummary(expansionID)
   for _, exp in ipairs(self:GetExpansions()) do
      if exp.expansionID == expansionID then
         return SummarizeExpansion(self, exp)
      end
   end
   return nil
end

--- Roll every expansion up into the default dashboard view.
function Campaigns:BuildDashboard()
   local rows, grandTotal, grandDone = {}, 0, 0

   for _, exp in ipairs(self:GetExpansions()) do
      local row = SummarizeExpansion(self, exp)
      table.insert(rows, row)
      grandTotal = grandTotal + row.total
      grandDone  = grandDone + row.done
   end

   return { rows = rows, done = grandDone, total = grandTotal }
end
