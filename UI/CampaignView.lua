--------------------------------------------------------------------
-- Chronicler :: UI/CampaignView  (Tab 1)
--
-- Three levels, shown as breadcrumbs:
--   Campaigns                       every expansion, every campaign
--   Campaigns > Expansion           that expansion's campaigns
--   Campaigns > Expansion > Name    one campaign, chapters and quests
--
-- Selection lives in the per-character SavedVariables:
--   charDB.lastCampaign           "<expansionID>:<campaignKey>" or nil
--   charDB.lastCampaignExpansion  expansionID or nil (expansion level)
--------------------------------------------------------------------

local ADDON, ns = ...
local UI = ns.UI

--------------------------------------------------------------------
-- Selection
--------------------------------------------------------------------

local function SelectHome()
   ns.charDB.lastCampaign = nil
   ns.charDB.lastCampaignExpansion = nil
end

local function SelectExpansion(expansionID)
   ns.charDB.lastCampaign = nil
   ns.charDB.lastCampaignExpansion = expansionID
end

local function SelectCampaign(expansionID, campaignKey)
   ns.charDB.lastCampaign = expansionID .. ":" .. campaignKey
   ns.charDB.lastCampaignExpansion = expansionID
end

--- Current selection as (expansionID, campaignKey); either may be nil.
--- A saved selection that no longer resolves for this character (data
--- changed, different faction or covenant) falls back a level.
local function GetSelection()
   local expID, key = tostring(ns.charDB.lastCampaign or ""):match("^(%d+):(.+)$")
   expID = tonumber(expID)

   if expID and key then
      if ns.Campaigns:GetDefinition(expID, key) then
         return expID, key
      end
      SelectExpansion(expID)
   end

   local expansionID = ns.charDB.lastCampaignExpansion
   if expansionID and ns.Campaigns:BuildExpansionSummary(expansionID) then
      return expansionID, nil
   end

   SelectHome()
   return nil, nil
end

local function Go(fn, ...)
   local args = { ... }
   return function()
      UI:Navigate(function() fn(unpack(args)) end)
   end
end

--------------------------------------------------------------------
-- Breadcrumbs
--------------------------------------------------------------------

function UI:UpdateCampaignNav()
   local expID, key = GetSelection()
   local crumbs = {}

   if expID then
      table.insert(crumbs, {
         id       = "exp:" .. expID,
         name     = ns.Data.GetExpansionName(expID),
         onClick  = function() SelectExpansion(expID) end,
         list     = function()
            local items = {}
            for _, exp in ipairs(ns.Campaigns:GetExpansions()) do
               table.insert(items, { text = exp.name, value = exp.expansionID })
            end
            return items
         end,
         onSelect = SelectExpansion,
      })
   end

   if expID and key then
      local entry = ns.Campaigns:GetDefinition(expID, key)
      table.insert(crumbs, {
         id       = "campaign:" .. expID .. ":" .. key,
         name     = entry and entry.name or key,
         list     = function()
            local items = {}
            for _, exp in ipairs(ns.Campaigns:GetExpansions()) do
               if exp.expansionID == expID then
                  for _, campaign in ipairs(exp.campaigns) do
                     table.insert(items, { text = campaign.name, value = campaign.key })
                  end
               end
            end
            return items
         end,
         onSelect = function(campaignKey) SelectCampaign(expID, campaignKey) end,
      })
   end

   self:SetNav("Campaigns", SelectHome, crumbs)
end

--------------------------------------------------------------------
-- Render
--------------------------------------------------------------------

--- One clickable row per campaign of an expansion summary.
local function AddCampaignRows(elements, row)
   for i, child in ipairs(row.children) do
      table.insert(elements, {
         index     = i,
         label     = ("%s  |cff808080(%d/%d)|r"):format(child.name, child.done, child.total),
         completed = child.total > 0 and child.done >= child.total,
         onClick   = Go(SelectCampaign, row.expansionID, child.key),
      })
   end
end

local function RenderHome(self, elements)
   local dash = ns.Campaigns:BuildDashboard()
   self:SetProgress(dash.done, dash.total, "All Campaigns")

   for _, row in ipairs(dash.rows) do
      table.insert(elements, {
         isHeader = true,
         label     = row.name,
         count     = ("%d / %d"):format(row.done, row.total),
         completed = row.total > 0 and row.done >= row.total,
         onClick   = Go(SelectExpansion, row.expansionID),
      })
      AddCampaignRows(elements, row)
   end

   -- Players get a plain message; the data hint is for dev mode only.
   local emptyMessage = "No campaign data yet."
   if ns.IsDevMode() then
      emptyMessage = emptyMessage .. "\n\nList campaign IDs in Data\\Campaigns.lua. " ..
         "|cffffd100/chron dumpcamp|r shows every campaign the client knows."
   end
   self:SetList(elements, emptyMessage)
end

local function RenderExpansion(self, elements, expID)
   local row = ns.Campaigns:BuildExpansionSummary(expID)
   self:SetProgress(row.done, row.total, row.name)
   AddCampaignRows(elements, row)
   self:SetList(elements, "No campaigns for this expansion.")
end

local function RenderCampaign(self, elements, expID, key)
   local collection = ns.Campaigns:BuildCollection(expID, key)
   self:SetProgress(collection.done, collection.total, collection.name)

   local index = 0
   for _, group in ipairs(collection.groups) do
      table.insert(elements, {
         isHeader = true,
         label     = group.name,
         count     = ("%d / %d"):format(group.done, #group.quests),
         completed = group.completed,
      })

      for _, quest in ipairs(group.quests) do
         if not self:ShouldSkip(quest) then
            index = index + 1
            table.insert(elements, {
               index     = index,
               questID   = quest.questID,
               label     = ns.QuestCache:GetTitle(quest.questID)
                  or ("Quest " .. quest.questID),
               completed = quest.completed,
               inLog     = quest.inLog,
            })
         end
      end
   end

   self:SetList(elements, "Nothing to show for this campaign.")
end

--------------------------------------------------------------------
-- Search: everything below the current level
--
-- Home searches every campaign, an expansion its campaigns, a campaign
-- itself. Matching expansion and campaign names come first as rows that
-- open them; matching chapters and quests follow, grouped by chapter
-- (a chapter-name match brings all of that chapter's quests).
--
-- Quest titles load on demand: GetTitle queues every unknown one, each
-- arrival refreshes the view, and the results fill in as names load.
--------------------------------------------------------------------

local function SearchCampaigns(query, scopeExp, scopeKey)
   local Matches = UI.SearchMatches
   local top, sections = {}, {}

   for _, exp in ipairs(ns.Campaigns:GetExpansions()) do
      if not scopeExp or exp.expansionID == scopeExp then
         if not scopeExp and Matches(exp.name, query) then
            table.insert(top, {
               label   = exp.name,
               onClick = Go(SelectExpansion, exp.expansionID),
            })
         end

         for _, campaign in ipairs(exp.campaigns) do
            if not scopeKey or campaign.key == scopeKey then
               local collection = ns.Campaigns:BuildCollection(exp.expansionID, campaign.key)
               local open = Go(SelectCampaign, exp.expansionID, campaign.key)

               if not scopeKey and Matches(campaign.name, query) then
                  table.insert(top, {
                     label     = ("%s  |cff808080(%d/%d)|r")
                        :format(campaign.name, collection.done, collection.total),
                     completed = collection.total > 0 and collection.done >= collection.total,
                     onClick   = open,
                  })
               end

               for _, group in ipairs(collection.groups) do
                  local chapterMatch = Matches(group.name, query)
                  local rows = {}
                  for _, quest in ipairs(group.quests) do
                     local label = ns.QuestCache:GetTitle(quest.questID) or ("Quest " .. quest.questID)
                     if chapterMatch or Matches(label, query) then
                        table.insert(rows, {
                           questID   = quest.questID,
                           label     = label,
                           completed = quest.completed,
                           inLog     = quest.inLog,
                        })
                     end
                  end

                  if #rows > 0 then
                     table.insert(sections, {
                        isHeader  = true,
                        -- Inside one campaign the chapter name is enough.
                        label     = scopeKey and group.name or (campaign.name .. ": " .. group.name),
                        count     = ("%d / %d"):format(group.done, #group.quests),
                        completed = group.completed,
                        onClick   = (not scopeKey) and open or nil,
                     })
                     for _, row in ipairs(rows) do table.insert(sections, row) end
                  end
               end
            end
         end
      end
   end

   -- Name matches first (headerless rows), then the chapter sections.
   for _, element in ipairs(sections) do table.insert(top, element) end

   local _, _, queued, inFlight = ns.QuestCache:GetStats()
   return top, queued + inFlight
end

function UI:RenderCampaigns()
   local expID, key = GetSelection()
   local elements = {}

   self.searchProvider = function(query)
      return SearchCampaigns(query, expID, key)
   end

   if expID and key then
      RenderCampaign(self, elements, expID, key)
   elseif expID then
      RenderExpansion(self, elements, expID)
   else
      RenderHome(self, elements)
   end
end
