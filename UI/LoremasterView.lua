--------------------------------------------------------------------
-- Chronicler :: UI/LoremasterView  (Tab 2)
--------------------------------------------------------------------

local ADDON, ns = ...
local UI = ns.UI

local DASHBOARD = 0

--------------------------------------------------------------------
-- Dropdown: dashboard, the player's current region, then all metas
--------------------------------------------------------------------

function UI:SetupLoremasterDropdown()
   local dd = self.frame.Dropdown

   local function IsSelected(value)
      return (ns.charDB.lastLoremaster or DASHBOARD) == value
   end

   local function SetSelected(value)
      ns.charDB.lastLoremaster = (value ~= DASHBOARD) and value or nil
      UI:Refresh()
   end

   local current = ns.Loremaster:GetMetaForCurrentRegion()
   local metas   = ns.Loremaster:GetContinentMetas()

   dd:SetupMenu(function(_, root)
      root:CreateRadio("Overall Progress", IsSelected, SetSelected, DASHBOARD)

      if current then
         root:CreateDivider()
         local _, name = GetAchievementInfo(current)
         root:CreateRadio(
            ("|cff00ff00Current Region:|r %s"):format(name or "?"),
            IsSelected, SetSelected, current)
      end

      if #metas > 0 then
         root:CreateDivider()
         for _, meta in ipairs(metas) do
            root:CreateRadio(meta.name, IsSelected, SetSelected, meta.id)
         end
      end
   end)

   local selected = ns.charDB.lastLoremaster
   if selected then
      dd:OverrideText(select(2, GetAchievementInfo(selected)) or "?")
   else
      dd:OverrideText("Overall Progress")
   end
end

--------------------------------------------------------------------
-- Render
--------------------------------------------------------------------

function UI:RenderLoremaster()
   local elements = {}
   local pinned   = ns.charDB.lastLoremaster

   if not pinned then
      ------------------------------------------------------------
      -- Dashboard: every continent meta, rolled up
      ------------------------------------------------------------
      local dash = ns.Loremaster:BuildDashboard()
      self:SetProgress(dash.done, dash.total, dash.title)

      table.insert(elements, {
         isHeader = true,
         label    = dash.title,
         count    = ("%d / %d continents"):format(dash.done, dash.total),
      })

      for i, row in ipairs(dash.rows) do
         table.insert(elements, {
            index     = i,
            label     = row.name,
            completed = row.completed,
         })
      end

      -- Below the summary, expand whichever region the player is in.
      local current = ns.Loremaster:GetMetaForCurrentRegion()
      if current then
         local collection = ns.Loremaster:BuildCollection(current)
         table.insert(elements, {
            isHeader = true,
            label    = ("Current Region: %s"):format(collection.name),
            count    = ("%d / %d"):format(collection.done, collection.total),
         })

         -- One row per zone. Restart the stripe count so the section
         -- alternates cleanly under its own header. Zones with no quest
         -- criteria show no count, matching the pinned view.
         for i, group in ipairs(collection.groups) do
            local label = group.name
            if #group.quests > 0 then
               label = ("%s  |cff808080(%d/%d)|r"):format(group.name, group.done, #group.quests)
            end
            table.insert(elements, {
               index     = i,
               label     = label,
               completed = group.completed or (#group.quests > 0 and group.done >= #group.quests),
            })
         end
      end

      self:SetList(elements,
         "Achievement data is not loaded yet.\n\nOpen the Achievements " ..
         "panel once, then reopen Chronicler.")
      return
   end

   ----------------------------------------------------------------
   -- One continent meta, expanded to zones and quests
   ----------------------------------------------------------------
   local collection = ns.Loremaster:BuildCollection(pinned)
   self:SetProgress(collection.done, collection.total, collection.name)

   local index = 0
   for _, group in ipairs(collection.groups) do
      table.insert(elements, {
         isHeader = true,
         label    = group.name,
         count    = (#group.quests > 0)
            and ("%d / %d"):format(group.done, #group.quests)
            or (group.completed and "Complete" or "Incomplete"),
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
