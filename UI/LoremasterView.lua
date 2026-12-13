--------------------------------------------------------------------
-- Chronicler :: UI/LoremasterView  (Tab 2)
--
-- Two levels, shown as breadcrumbs:
--   Loremaster                   every Loremaster meta; the player's
--                                current region is marked on the right
--   Loremaster > <meta>          that meta's zones and quests
--
-- Selection: charDB.lastLoremaster = meta achievementID, or nil.
--------------------------------------------------------------------

local ADDON, ns = ...
local UI = ns.UI

-- Same green as the breadcrumb menu's "Current Region:" entry.
local CURRENT_REGION = "|cff00ff00Current Region|r"

local function SelectHome()
   ns.charDB.lastLoremaster = nil
end

local function SelectMeta(achievementID)
   ns.charDB.lastLoremaster = achievementID
end

local function Go(achievementID)
   return function()
      UI:Navigate(function() SelectMeta(achievementID) end)
   end
end

--------------------------------------------------------------------
-- Breadcrumbs
--------------------------------------------------------------------

function UI:UpdateLoremasterNav()
   local pinned = ns.charDB.lastLoremaster
   local crumbs = {}

   if pinned then
      table.insert(crumbs, {
         id       = pinned,
         name     = select(2, GetAchievementInfo(pinned)) or ("Achievement " .. pinned),
         -- Siblings: the current region first (marked), then every meta.
         list     = function()
            local items = {}
            local current = ns.Loremaster:GetMetaForCurrentRegion()
            if current then
               local _, name = GetAchievementInfo(current)
               table.insert(items, {
                  text  = ("|cff00ff00Current Region:|r %s"):format(name or "?"),
                  value = current,
               })
            end
            for _, meta in ipairs(ns.Loremaster:GetContinentMetas()) do
               table.insert(items, { text = meta.name, value = meta.id })
            end
            return items
         end,
         onSelect = SelectMeta,
      })
   end

   self:SetNav("Loremaster", SelectHome, crumbs)
end

--------------------------------------------------------------------
-- Render
--------------------------------------------------------------------

local function RenderHome(self, elements)
   -- No summary header: the progress bar already shows "x / 13", and
   -- rows with no header above them are always visible (never collapsed).
   local dash = ns.Loremaster:BuildDashboard()
   self:SetProgress(dash.done, dash.total, dash.title)

   -- The meta for wherever the player is standing gets a green marker
   -- on the right, matching the breadcrumb menu's "Current Region".
   local current = ns.Loremaster:GetMetaForCurrentRegion()

   for i, row in ipairs(dash.rows) do
      table.insert(elements, {
         index     = i,
         label     = row.name,
         completed = row.completed,
         note      = (row.key == current) and CURRENT_REGION or nil,
         onClick   = Go(row.key),
      })
   end

   self:SetList(elements,
      "Achievement data is not loaded yet.\n\nOpen the Achievements " ..
      "panel once, then reopen Chronicler.")
end

--- Header element for one zone of a meta.
local function ZoneHeader(group, label)
   return {
      isHeader  = true,
      label     = label or group.name,
      count     = (#group.quests > 0)
         and ("%d / %d"):format(group.done, #group.quests)
         or (group.completed and "Complete" or "Incomplete"),
      completed = group.completed or (#group.quests > 0 and group.done >= #group.quests),
   }
end

--- Display text for a zone entry. Blizzard's criteria string is already
--- localized, so it renders instantly; the quest cache is a fallback.
--- Storyline entries always have a label and no quest ID.
local function EntryLabel(quest)
   return (quest.label and quest.label ~= "" and quest.label)
      or ns.QuestCache:GetTitle(quest.questID)
      or ("Quest " .. quest.questID)
end

local function RenderMeta(self, elements, pinned)
   local collection = ns.Loremaster:BuildCollection(pinned)
   self:SetProgress(collection.done, collection.total, collection.name)

   local index = 0
   for _, group in ipairs(collection.groups) do
      table.insert(elements, ZoneHeader(group))

      for _, quest in ipairs(group.quests) do
         if not self:ShouldSkip(quest) then
            index = index + 1
            table.insert(elements, {
               index     = index,
               questID   = quest.questID,
               label     = EntryLabel(quest),
               completed = quest.completed,
            })
         end
      end
   end

   self:SetList(elements, "No criteria exposed for this achievement.")
end

--------------------------------------------------------------------
-- Search: everything below the current level
--
-- Home searches every Loremaster meta, a meta itself. Matching meta
-- names come first as rows that open them; matching zones and entries
-- follow, grouped by zone (a zone-name match brings all its entries).
--------------------------------------------------------------------

local function SearchLoremaster(query, pinned)
   local Matches = UI.SearchMatches
   local current = ns.Loremaster:GetMetaForCurrentRegion()
   local top, sections = {}, {}

   for _, meta in ipairs(ns.Loremaster:GetContinentMetas()) do
      if not pinned or meta.id == pinned then
         local collection = ns.Loremaster:BuildCollection(meta.id)

         if not pinned and Matches(collection.name, query) then
            table.insert(top, {
               label     = collection.name,
               completed = collection.completed,
               note      = (meta.id == current) and CURRENT_REGION or nil,
               onClick   = Go(meta.id),
            })
         end

         for _, group in ipairs(collection.groups) do
            local zoneMatch = Matches(group.name, query)
            local rows = {}
            for _, quest in ipairs(group.quests) do
               local label = EntryLabel(quest)
               if zoneMatch or Matches(label, query) then
                  table.insert(rows, {
                     questID   = quest.questID,
                     label     = label,
                     completed = quest.completed,
                  })
               end
            end

            if zoneMatch or #rows > 0 then
               -- Inside one meta the zone name is enough.
               local header = ZoneHeader(group, pinned and group.name or (collection.name .. ": " .. group.name))
               if not pinned then header.onClick = Go(meta.id) end
               table.insert(sections, header)
               for _, row in ipairs(rows) do table.insert(sections, row) end
            end
         end
      end
   end

   -- Name matches first (headerless rows), then the zone sections.
   for _, element in ipairs(sections) do table.insert(top, element) end

   local _, _, queued, inFlight = ns.QuestCache:GetStats()
   return top, queued + inFlight
end

function UI:RenderLoremaster()
   local elements = {}
   local pinned = ns.charDB.lastLoremaster

   self.searchProvider = function(query)
      return SearchLoremaster(query, pinned)
   end

   if pinned then
      RenderMeta(self, elements, pinned)
   else
      RenderHome(self, elements)
   end
end
