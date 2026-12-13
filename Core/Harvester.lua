--------------------------------------------------------------------
-- Chronicler :: Harvester (developer tooling)
--
-- There is no API that returns "every quest in every expansion
-- campaign". This generates paste-ready Lua for Data/Campaigns.lua by
-- walking the quest lines the client has cached for a given map.
--
-- Caveat: C_QuestLine.GetAvailableQuestLines only returns data for
-- maps the client has actually loaded. Open the world map to that
-- zone first, or you will get an empty table.
--------------------------------------------------------------------

local ADDON, ns = ...

local Harvester = {}
ns.Harvester = Harvester

--- Dump every cached quest line for a map as a Lua chapter table.
--- Usage: /chron harvest           (uses the player's current map)
---        /chron harvest 2248      (explicit uiMapID)
function Harvester:Run(arg)
   local uiMapID = tonumber(arg) or C_Map.GetBestMapForUnit("player")
   if not uiMapID then
      return ns.Print("No map context. Try |cffffd100/chron harvest <uiMapID>|r.")
   end

   local mapInfo = C_Map.GetMapInfo(uiMapID)
   local mapName = mapInfo and mapInfo.name or "Unknown"

   local lines = C_QuestLine.GetAvailableQuestLines(uiMapID)
   if not lines or #lines == 0 then
      return ns.Print(("No quest lines cached for %s (%d). Open the world map " ..
         "to that zone first, then re-run."):format(mapName, uiMapID))
   end

   ns.Print(("---- %s (uiMapID %d) ----"):format(mapName, uiMapID))
   for _, line in ipairs(lines) do
      local quests = C_QuestLine.GetQuestLineQuests(line.questLineID) or {}
      local ids = {}
      for _, questID in ipairs(quests) do
         table.insert(ids, tostring(questID))
      end
      -- %q quotes and escapes the name, so a quest line name containing
      -- a double quote or backslash still pastes as valid Lua.
      print(("{ name = %q, questLineID = %d, quests = { %s } },")
         :format(line.questLineName or "?", line.questLineID, table.concat(ids, ", ")))
   end
   ns.Print(("---- %d quest line(s) ----"):format(#lines))
end

--- Dump an achievement's criteria. Use this to fill the continent
--- override table in Modules/Loremaster.lua:
---     /chron dumpmeta 7520
function Harvester:DumpAchievement(achievementID)
   if not achievementID then
      return ns.Print("Usage: |cffffd100/chron dumpmeta <achievementID>|r")
   end

   local _, name = GetAchievementInfo(achievementID)
   if not name then
      return ns.Print(("No achievement data for %d."):format(achievementID))
   end

   local count = GetAchievementNumCriteria(achievementID)
   ns.Print(("---- %s (%d) -- %d criteria ----"):format(name, achievementID, count))

   for i = 1, count do
      local desc, cType, completed, _, _, _, _, assetID =
         GetAchievementCriteriaInfo(achievementID, i)

      local assetName = ""
      if cType == 8 and assetID then
         assetName = " -> " .. (select(2, GetAchievementInfo(assetID)) or "?")
      elseif cType == 27 and assetID then
         assetName = " -> quest " .. tostring(assetID)
      end

      print(("  [%2d] type=%-3s asset=%-8s done=%-5s %s%s"):format(
         i,
         tostring(cType),
         tostring(assetID),
         tostring(completed),
         desc or "",
         assetName))
   end
end

--- Convenience: walk every continent map and report which ones have
--- quest line data cached, so you know where harvesting will work.
---     /chron survey
function Harvester:SurveyContinents()
   local cosmic = 946
   local worlds = C_Map.GetMapChildrenInfo(cosmic, Enum.UIMapType.World, true) or {}
   ns.Print("---- continent survey ----")
   for _, world in ipairs(worlds) do
      local continents = C_Map.GetMapChildrenInfo(
         world.mapID, Enum.UIMapType.Continent, true) or {}
      for _, c in ipairs(continents) do
         local lines = C_QuestLine.GetAvailableQuestLines(c.mapID)
         print(("  %-28s uiMapID=%-6d questLines=%d")
            :format(c.name or "?", c.mapID, lines and #lines or 0))
      end
   end
end
