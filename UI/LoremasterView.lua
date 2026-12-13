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

local function RenderMeta(self, elements, pinned)
   local collection = ns.Loremaster:BuildCollection(pinned)
   self:SetProgress(collection.done, collection.total, collection.name)

   local index = 0
   for _, group in ipairs(collection.groups) do
      table.insert(elements, {
         isHeader = true,
         label     = group.name,
         count     = (#group.quests > 0)
            and ("%d / %d"):format(group.done, #group.quests)
            or (group.completed and "Complete" or "Incomplete"),
         completed = group.completed or (#group.quests > 0 and group.done >= #group.quests),
      })

      for _, quest in ipairs(group.quests) do
         if not self:ShouldSkip(quest) then
            index = index + 1
            table.insert(elements, {
               index     = index,
               questID   = quest.questID,
               -- Blizzard's criteria string is already localized, so
               -- it renders instantly; the cache is only a fallback.
               label     = (quest.label and quest.label ~= "" and quest.label)
                  or ns.QuestCache:GetTitle(quest.questID)
                  or ("Quest " .. quest.questID),
               completed = quest.completed,
            })
         end
      end
   end

   self:SetList(elements, "No criteria exposed for this achievement.")
end

function UI:RenderLoremaster()
   local elements = {}
   local pinned = ns.charDB.lastLoremaster

   if pinned then
      RenderMeta(self, elements, pinned)
   else
      RenderHome(self, elements)
   end
end
