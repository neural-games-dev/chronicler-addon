--------------------------------------------------------------------
-- Chronicler :: DevDump (developer tooling, dev mode only)
--
-- Snapshots what the client exposes about achievements and campaigns
-- into ChroniclerDB.devDump, so it can be read from the
-- SavedVariables file after a /reload. Chat is far too small for this
-- much output, and SavedVariables is the only file an addon can write.
--
--   /chron dumpcat [categoryID]   achievement category tree (default:
--                                 the Quests category) with every
--                                 achievement's criteria
--   /chron dumpcamp               every campaign ID the client knows,
--                                 with its chapters
--   /chron dumpclear              delete the stored dumps
--
-- Nothing here runs unless one of those commands is typed.
--------------------------------------------------------------------

local ADDON, ns = ...

local DevDump = {}
ns.DevDump = DevDump

local QUESTS_CATEGORY = 96     -- Achievements > Quests
local MAX_CAMPAIGN_ID = 2000   -- probe range for C_CampaignInfo

--------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------

--- Copy an API result into plain data SavedVariables can store:
--- strings, numbers, booleans and nested tables only.
local function Plain(value, depth)
   depth = depth or 0
   if type(value) ~= "table" then
      local t = type(value)
      if t == "string" or t == "number" or t == "boolean" then return value end
      return nil
   end
   if depth > 4 then return nil end

   local copy = {}
   for k, v in pairs(value) do
      local plain = Plain(v, depth + 1)
      if plain ~= nil and (type(k) == "string" or type(k) == "number") then
         copy[k] = plain
      end
   end
   return copy
end

--- Call an API function that may not exist on this client build.
--- Returns nil instead of erroring.
local function Try(fn, ...)
   if type(fn) ~= "function" then return nil end
   local results = { pcall(fn, ...) }
   if not results[1] then return nil end
   return unpack(results, 2)
end

local function Header()
   local version, build, _, toc = GetBuildInfo()
   return {
      date    = date("%Y-%m-%d %H:%M:%S"),
      build   = ("%s.%s"):format(version or "?", build or "?"),
      toc     = toc,
      faction = UnitFactionGroup("player"),
      level   = UnitLevel("player"),
   }
end

local function Store(key, data)
   ns.db.devDump = ns.db.devDump or {}
   ns.db.devDump[key] = data
end

--------------------------------------------------------------------
-- Achievements: category tree
--------------------------------------------------------------------

--- parentID -> ordered list of child category IDs, from the full list.
local function BuildCategoryChildren()
   local children = {}
   for _, id in ipairs(GetCategoryList() or {}) do
      local _, parentID = GetCategoryInfo(id)
      parentID = parentID or -1
      children[parentID] = children[parentID] or {}
      table.insert(children[parentID], id)
   end
   return children
end

local function DumpCriteria(achievementID)
   local list = {}
   for i = 1, (GetAchievementNumCriteria(achievementID) or 0) do
      local desc, cType, done, quantity, reqQuantity, _, flags, assetID, _, criteriaID =
         GetAchievementCriteriaInfo(achievementID, i)
      table.insert(list, {
         desc = desc,
         type = cType,
         asset = assetID,
         done = done,
         qty = quantity,
         req = reqQuantity,
         flags = flags,
         id = criteriaID,
      })
   end
   return list
end

local function DumpAchievement(achievementID)
   local _, name, points, completed, _, _, _, description, flags =
      GetAchievementInfo(achievementID)
   return {
      id = achievementID,
      name = name,
      points = points,
      completed = completed,
      description = description,
      flags = flags,
      prev = Try(GetPreviousAchievement, achievementID),
      next = Try(GetNextAchievement, achievementID),
      criteria = DumpCriteria(achievementID),
   }
end

--- Depth-first walk from rootID. Returns the flat list of categories
--- plus totals for the chat summary.
local function WalkCategories(rootID)
   local children = BuildCategoryChildren()
   local out, totals = {}, { categories = 0, achievements = 0, criteria = 0 }

   local function Walk(categoryID, depth)
      local title, parentID = GetCategoryInfo(categoryID)
      local entry = {
         id = categoryID,
         title = title,
         parent = parentID,
         depth = depth,
         achievements = {},
      }

      -- includeAll = true also returns achievements the frame hides,
      -- such as later steps of a series.
      local count = GetCategoryNumAchievements(categoryID, true) or 0
      for i = 1, count do
         local achievementID = GetAchievementInfo(categoryID, i)
         if achievementID then
            local achievement = DumpAchievement(achievementID)
            table.insert(entry.achievements, achievement)
            totals.achievements = totals.achievements + 1
            totals.criteria = totals.criteria + #achievement.criteria
         end
      end

      table.insert(out, entry)
      totals.categories = totals.categories + 1

      for _, childID in ipairs(children[categoryID] or {}) do
         Walk(childID, depth + 1)
      end
   end

   Walk(rootID, 0)
   return out, totals
end

function DevDump:Categories(arg)
   local rootID = tonumber(arg) or QUESTS_CATEGORY
   local title = GetCategoryInfo(rootID)

   if not title then
      ns.Print(("No achievement category %d. Top-level categories:"):format(rootID))
      for _, id in ipairs(BuildCategoryChildren()[-1] or {}) do
         print(("  %-6d %s"):format(id, (GetCategoryInfo(id))))
      end
      return
   end

   local categories, totals = WalkCategories(rootID)
   local data = Header()
   data.root = rootID
   data.categories = categories
   Store("categories", data)

   ns.Print(("Dumped '%s' (%d): %d categories, %d achievements, %d criteria.")
      :format(title, rootID, totals.categories, totals.achievements, totals.criteria))
   for _, category in ipairs(categories) do
      if category.depth == 1 then
         print(("  %-6d %-28s %d achievements"):format(category.id, category.title or "?",
            #category.achievements))
      end
   end
   ns.Print("Saved to ChroniclerDB.devDump.categories. |cffffd100/reload|r to write it to disk.")
end

--------------------------------------------------------------------
-- Campaigns
--------------------------------------------------------------------

function DevDump:Campaigns()
   if not C_CampaignInfo or not C_CampaignInfo.GetCampaignInfo then
      return ns.Print("C_CampaignInfo is not available on this client build.")
   end

   local campaigns, chapterCount, questLineHits = {}, 0, 0

   for campaignID = 1, MAX_CAMPAIGN_ID do
      local info = Try(C_CampaignInfo.GetCampaignInfo, campaignID)
      if info then
         local entry = {
            id = campaignID,
            info = Plain(info),
            state = Try(C_CampaignInfo.GetState, campaignID),
            chapters = {},
         }

         for _, chapterID in ipairs(Try(C_CampaignInfo.GetChapterIDs, campaignID) or {}) do
            -- Probe: is a chapter ID also a quest line ID? If so, its
            -- quests come back from C_QuestLine for free.
            local questLineQuests = Try(C_QuestLine.GetQuestLineQuests, chapterID)
            if questLineQuests and #questLineQuests > 0 then
               questLineHits = questLineHits + 1
            end

            table.insert(entry.chapters, {
               id = chapterID,
               info = Plain(Try(C_CampaignInfo.GetCampaignChapterInfo, chapterID)),
               questLineQuests = Plain(questLineQuests),
            })
            chapterCount = chapterCount + 1
         end

         table.insert(campaigns, entry)
      end
   end

   local data = Header()
   data.available = Plain(Try(C_CampaignInfo.GetAvailableCampaigns))
   data.campaigns = campaigns
   Store("campaigns", data)

   ns.Print(("Dumped %d campaigns, %d chapters (%d chapter IDs returned quest line quests).")
      :format(#campaigns, chapterCount, questLineHits))
   ns.Print("Saved to ChroniclerDB.devDump.campaigns. |cffffd100/reload|r to write it to disk.")
end

--------------------------------------------------------------------

function DevDump:Clear()
   ns.db.devDump = nil
   ns.Print("Dev dumps cleared. |cffffd100/reload|r to remove them from disk.")
end
