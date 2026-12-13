--------------------------------------------------------------------
-- Chronicler :: Modules/Loremaster  (Tab 2)
--
-- This whole tab is derivable at runtime from achievement IDs:
--
--   7520  "The Loremaster"           (root meta, 10 criteria)
--     |-- 1676  Loremaster of Eastern Kingdoms
--     |-- 1678  Loremaster of Kalimdor
--     |-- ...   one per continent/expansion, through Shadowlands
--            |-- zone achievement
--                  |-- criteria, one per quest
--
-- 7520 stops at Shadowlands. Later expansions have their own
-- Loremaster meta in Achievements > Quests > <expansion> that is not a
-- criterion of 7520; those are listed in LATER_METAS and appended.
--
-- No static quest dataset, localized names for free, self-updating
-- each patch. Everything below is a walk of those trees.
--------------------------------------------------------------------

local ADDON, ns = ...

local Loremaster = {}
ns.Loremaster = Loremaster

local ROOT_ACHIEVEMENT = 7520

-- Per-expansion Loremaster metas that 7520 does not include, in
-- expansion order. From `/chron dumpcat` (12.1.7). Add one per new
-- expansion.
local LATER_METAS = {
   16585,   -- Loremaster of the Dragon Isles (Dragonflight)
   20596,   -- Loremaster of Khaz Algar (The War Within)
   62110,   -- Loremaster of Midnight (Midnight)
}

-- Criteria types we care about. See Enum.AchievementCriteriaType.
local CRITERIA_META_ACHIEVEMENT = 8
local CRITERIA_COMPLETE_QUEST   = 27

--------------------------------------------------------------------
-- Continent uiMapID -> per-continent meta achievement.
--
-- Explicit entries win; anything missing falls back to a name
-- heuristic (achievement name contains the continent's map name,
-- e.g. "Loremaster of Kalimdor"), and hits are memoized here.
--
-- Achievement IDs below match `/chron dumpmeta 7520` (12.1.x,
-- 2026-12-12). They are listed explicitly so region detection does
-- not depend on the heuristic or on the client's locale.
--
-- Not mapped, on purpose:
--   * Cataclysm (4875). Its zones are spread across Kalimdor, the
--     Eastern Kingdoms and the Maelstrom, so no single continent maps
--     to it. It is still listed in the dropdown and the dashboard.
--   * Kul Tiras. The dump above came from a character whose 7520
--     lists Zandalar (13294) for the BfA slot; the Kul Tiras
--     counterpart has not been confirmed. Add it once dumped.
--   * Dragon Isles and Khaz Algar. Not listed because the name
--     heuristic already matches them ("Loremaster of the Dragon
--     Isles", "Loremaster of Khaz Algar").
--   * Midnight (62110). "Loremaster of Midnight" names no continent,
--     so it needs an explicit entry here once the continent uiMapID
--     is confirmed in game.
--------------------------------------------------------------------
local CONTINENT_OVERRIDES = {
   [13]   = 1676,   -- Eastern Kingdoms -> Loremaster of Eastern Kingdoms
   [12]   = 1678,   -- Kalimdor         -> Loremaster of Kalimdor
   [101]  = 1262,   -- Outland          -> Loremaster of Outland
   [113]  = 41,     -- Northrend        -> Loremaster of Northrend
   [424]  = 6541,   -- Pandaria         -> Loremaster of Pandaria
   [572]  = 9923,   -- Draenor          -> Loremaster of Draenor
   [619]  = 11157,  -- Broken Isles     -> Loremaster of Legion
   [875]  = 13294,  -- Zandalar         -> Loremaster of Zandalar
   [1550] = 14280,  -- Shadowlands      -> Loremaster of Shadowlands
}

local metaCache          -- array of { id, name, completed }
local nameToID = {}

--------------------------------------------------------------------
-- Discovery
--------------------------------------------------------------------

--- All per-expansion Loremaster metas: the criteria of the root
--- achievement, then LATER_METAS.
function Loremaster:GetContinentMetas()
   if metaCache then return metaCache end

   metaCache = {}
   local seen = {}

   local function Add(achievementID, fallbackName, completed)
      if seen[achievementID] then return end
      local _, name, _, achCompleted = GetAchievementInfo(achievementID)
      if not name and not fallbackName then return end   -- unknown on this client
      seen[achievementID] = true
      local entry = {
         id        = achievementID,
         name      = name or fallbackName,
         completed = completed or achCompleted or false,
      }
      table.insert(metaCache, entry)
      nameToID[entry.name:lower()] = achievementID
   end

   for i = 1, GetAchievementNumCriteria(ROOT_ACHIEVEMENT) do
      local desc, cType, completed, _, _, _, _, assetID =
         GetAchievementCriteriaInfo(ROOT_ACHIEVEMENT, i)

      if cType == CRITERIA_META_ACHIEVEMENT and assetID and assetID > 0 then
         Add(assetID, desc or ("Achievement " .. assetID), completed)
      end
   end

   -- Criteria are not reliably available before PLAYER_LOGIN. If the
   -- root came up empty, do not poison the cache.
   if #metaCache == 0 then
      metaCache = nil
      nameToID = {}
      return {}
   end

   for _, achievementID in ipairs(LATER_METAS) do
      Add(achievementID)
   end

   return metaCache
end

function Loremaster:InvalidateCache()
   metaCache = nil
   nameToID = {}
end

--------------------------------------------------------------------
-- "Current region"
--------------------------------------------------------------------

--- Walk up from the player's map until we hit a continent.
function Loremaster:GetCurrentContinentMapID()
   local mapID = C_Map.GetBestMapForUnit("player")
   local guard = 0

   while mapID and mapID > 0 and guard < 20 do
      guard = guard + 1
      local info = C_Map.GetMapInfo(mapID)
      if not info then return nil end
      if info.mapType == Enum.UIMapType.Continent then return mapID end
      mapID = info.parentMapID
   end

   return nil
end

--- Best guess at the Loremaster meta for wherever the player is standing.
function Loremaster:GetMetaForCurrentRegion()
   local continentID = self:GetCurrentContinentMapID()
   if not continentID then return nil end

   if CONTINENT_OVERRIDES[continentID] then
      return CONTINENT_OVERRIDES[continentID]
   end

   local info = C_Map.GetMapInfo(continentID)
   if not info or not info.name then return nil end

   self:GetContinentMetas()

   local needle = info.name:lower()
   for name, id in pairs(nameToID) do
      if name:find(needle, 1, true) then
         CONTINENT_OVERRIDES[continentID] = id   -- memoize the hit
         return id
      end
   end

   return nil
end

--------------------------------------------------------------------
-- Tree expansion
--------------------------------------------------------------------

--- Expand a zone achievement into its criteria, recursing one level for
--- zone metas that chain storyline achievements.
---
--- Most zones list individual quests (criteria type 27). Older ones,
--- and a few newer, list storyline chapters instead (e.g. Ghostlands:
--- "Citizens of Tranquillien"); those criteria carry no quest ID, so
--- they become label-only rows with their own done flag rather than
--- being dropped.
function Loremaster:BuildZoneGroup(achievementID, fallbackName, criteriaCompleted, depth)
   depth = depth or 0

   local _, name, _, completed, _, _, _, _, _, icon = GetAchievementInfo(achievementID)

   local group = {
      achievementID = achievementID,
      name          = name or fallbackName or ("Achievement " .. achievementID),
      icon          = icon,
      completed     = completed or criteriaCompleted,
      quests        = {},
      done          = 0,
   }

   for i = 1, GetAchievementNumCriteria(achievementID) do
      local desc, cType, critDone, quantity, reqQuantity, _, _, assetID =
         GetAchievementCriteriaInfo(achievementID, i)

      if cType == CRITERIA_COMPLETE_QUEST and assetID and assetID > 0 then
         -- Cross-check the criterion against the quest flag: criteria
         -- can read false until the client syncs the achievement.
         local isDone = critDone or ns.IsQuestComplete(assetID)
         table.insert(group.quests, {
            questID   = assetID,
            label     = desc,          -- Blizzard's own localized string
            completed = isDone,
         })
         if isDone then group.done = group.done + 1 end

      elseif cType == CRITERIA_META_ACHIEVEMENT and assetID and depth < 3 then
         local nested = self:BuildZoneGroup(assetID, desc, critDone, depth + 1)
         for _, q in ipairs(nested.quests) do
            table.insert(group.quests, q)
            if q.completed then group.done = group.done + 1 end
         end

      elseif desc and desc ~= "" then
         -- Storyline chapter or other non-quest criterion. A completed
         -- achievement counts every criterion as done, which covers
         -- criteria that have not synced yet.
         local isDone = critDone or group.completed or false
         local label = desc
         if reqQuantity and reqQuantity > 1 then
            label = ("%s (%d/%d)"):format(desc, quantity or 0, reqQuantity)
         end
         table.insert(group.quests, {
            label     = label,
            completed = isDone,
         })
         if isDone then group.done = group.done + 1 end
      end
   end

   return group
end

--- Build a full Collection for one continent meta.
function Loremaster:BuildCollection(metaAchievementID)
   local _, metaName, _, metaCompleted, _, _, _, metaDesc, _, metaIcon =
      GetAchievementInfo(metaAchievementID)

   local collection = {
      key       = metaAchievementID,
      name      = metaName or ("Achievement " .. metaAchievementID),
      desc      = metaDesc,
      icon      = metaIcon,
      completed = metaCompleted,
      groups    = {},
      total     = 0,
      done      = 0,
   }

   for i = 1, GetAchievementNumCriteria(metaAchievementID) do
      local desc, cType, critDone, _, _, _, _, assetID =
         GetAchievementCriteriaInfo(metaAchievementID, i)

      if cType == CRITERIA_META_ACHIEVEMENT and assetID and assetID > 0 then
         local group = self:BuildZoneGroup(assetID, desc, critDone)

         -- A zone with no exposed quest criteria still counts as one
         -- unit of progress, so the bar does not silently ignore it.
         local weight = math.max(#group.quests, 1)
         local earned = group.completed and weight or group.done

         table.insert(collection.groups, group)
         collection.total = collection.total + weight
         collection.done  = collection.done + earned

      elseif cType == CRITERIA_COMPLETE_QUEST and assetID and assetID > 0 then
         -- Rare: a meta with direct quest criteria. Bucket them.
         local group = collection.groups[1]
         if not group or group.achievementID then
            group = { name = collection.name, quests = {}, done = 0, direct = true }
            table.insert(collection.groups, 1, group)
         end

         local isDone = critDone or ns.IsQuestComplete(assetID)
         table.insert(group.quests, {
            questID   = assetID,
            label     = desc,
            completed = isDone,
         })
         if isDone then
            group.done       = group.done + 1
            collection.done  = collection.done + 1
         end
         collection.total = collection.total + 1
      end
   end

   return collection
end

--- Default dashboard: every continent meta with a rolled-up count.
function Loremaster:BuildDashboard()
   local rows, doneCount = {}, 0

   for _, meta in ipairs(self:GetContinentMetas()) do
      local _, name, _, completed, _, _, _, _, _, icon = GetAchievementInfo(meta.id)
      table.insert(rows, {
         key       = meta.id,
         name      = name or meta.name,
         icon      = icon,
         completed = completed,
      })
      if completed then doneCount = doneCount + 1 end
   end

   return {
      rows  = rows,
      done  = doneCount,
      total = #rows,
      title = "Loremaster",   -- spans 7520 and LATER_METAS, so not 7520's own name
   }
end

--------------------------------------------------------------------
-- Achievement data can arrive after login; drop the cache so the
-- next refresh re-reads it.
--------------------------------------------------------------------
ns.Bus:On("READY", function()
   C_Timer.After(2, function()
      Loremaster:InvalidateCache()
      ns.MarkDirty()
   end)
end)
