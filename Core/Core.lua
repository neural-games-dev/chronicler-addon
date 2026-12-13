--------------------------------------------------------------------
-- Chronicler :: Core
-- Namespace, saved variables, event bus, slash commands.
--------------------------------------------------------------------

local ADDON, ns = ...

ns.ADDON = ADDON
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"

--------------------------------------------------------------------
-- Event bus
--
-- Modules publish, the UI subscribes. Keeps the UI layer from having
-- to register a dozen game events it only half-cares about, and keeps
-- a bad handler from taking the whole addon down with it.
--------------------------------------------------------------------

local Bus = CreateFrame("Frame")
Bus.listeners = {}
ns.Bus = Bus

function Bus:On(message, fn)
   self.listeners[message] = self.listeners[message] or {}
   table.insert(self.listeners[message], fn)
end

function Bus:Fire(message, ...)
   local list = self.listeners[message]
   if not list then
      return
   end
   for _, fn in ipairs(list) do
      local ok, err = pcall(fn, ...)
      if not ok then
         geterrorhandler()(("%s: %s handler error: %s"):format(ADDON, message, err))
      end
   end
end

--------------------------------------------------------------------
-- Saved variables
--------------------------------------------------------------------

local DEFAULTS = {
   version = 1,
   lastTab = 1,
   hideCompleted = false,
   accountWide = false, -- use warband-wide quest credit
   framePoint = { "CENTER", nil, "CENTER", 0, 0 },
}

local CHAR_DEFAULTS = {
   lastCampaign = nil, -- "<expansionID>:<campaignKey>", or nil for dashboard
   lastLoremaster = nil, -- achievementID, or nil for dashboard
}

local function ApplyDefaults(target, defaults)
   for k, v in pairs(defaults) do
      if target[k] == nil then
         target[k] = (type(v) == "table") and CopyTable(v) or v
      end
   end
   return target
end

--------------------------------------------------------------------
-- Dirty-flag refresh
--
-- QUEST_LOG_UPDATE fires constantly. Never recompute a 900-quest tree
-- synchronously inside it -- coalesce into one refresh per half second.
--------------------------------------------------------------------

local dirty, timer = false, nil

local function MarkDirty()
   dirty = true
   if timer then
      return
   end
   timer = C_Timer.NewTimer(0.5, function()
      timer = nil
      if dirty then
         dirty = false
         ns.Bus:Fire("DATA_DIRTY")
      end
   end)
end
ns.MarkDirty = MarkDirty

--------------------------------------------------------------------
-- Game events
--------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_ACCEPTED")
events:RegisterEvent("QUEST_REMOVED")
events:RegisterEvent("ACHIEVEMENT_EARNED")
events:RegisterEvent("CRITERIA_UPDATE")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")

events:SetScript("OnEvent", function(_, event, arg1)
   if event == "ADDON_LOADED" then
      if arg1 ~= ADDON then
         return
      end
      ChroniclerDB = ApplyDefaults(ChroniclerDB or {}, DEFAULTS)
      ChroniclerCharDB = ApplyDefaults(ChroniclerCharDB or {}, CHAR_DEFAULTS)
      ns.db, ns.charDB = ChroniclerDB, ChroniclerCharDB
      ns.Bus:Fire("DB_READY")
   elseif event == "PLAYER_LOGIN" then
      ns.Bus:Fire("READY")
   elseif event == "ZONE_CHANGED_NEW_AREA" then
      ns.Bus:Fire("ZONE_CHANGED")
      MarkDirty()
   else
      MarkDirty()
   end
end)

--------------------------------------------------------------------
-- Completion helpers
--------------------------------------------------------------------

--- True if the quest is flagged complete. Respects the account-wide
--- (warband) setting when the client exposes that API.
function ns.IsQuestComplete(questID)
   if ns.db and ns.db.accountWide and C_QuestLog.IsQuestFlaggedCompletedOnAccount then
      return C_QuestLog.IsQuestFlaggedCompletedOnAccount(questID)
   end
   return C_QuestLog.IsQuestFlaggedCompleted(questID)
end

--- True if the quest is currently sitting in the player's quest log.
function ns.IsQuestInLog(questID)
   return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil
end

function ns.Print(...)
   print("|cff33ff99" .. ADDON .. "|r:", ...)
end

--------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------

SLASH_CHRONICLER1, SLASH_CHRONICLER2 = "/chronicler", "/chron"

SlashCmdList.CHRONICLER = function(msg)
   local cmd, rest = msg:match("^(%S*)%s*(.-)$")
   cmd = (cmd or ""):lower()

   if cmd == "" or cmd == "toggle" then
      ns.UI:Toggle()
   elseif cmd == "harvest" then
      ns.Harvester:Run(rest)
   elseif cmd == "dumpmeta" then
      ns.Harvester:DumpAchievement(tonumber(rest))
   elseif cmd == "survey" then
      ns.Harvester:SurveyContinents()
   elseif cmd == "config" or cmd == "options" then
      if ns.optionsCategory and Settings and Settings.OpenToCategory then
         Settings.OpenToCategory(ns.optionsCategory:GetID())
      else
         ns.Print("Options panel unavailable on this client build.")
      end
   else
      ns.Print("Commands:")
      ns.Print("  |cffffd100/chron|r                  toggle the window")
      ns.Print("  |cffffd100/chron config|r           open settings")
      ns.Print("  |cffffd100/chron harvest [mapID]|r  dump quest lines for a zone")
      ns.Print("  |cffffd100/chron dumpmeta <id>|r    dump an achievement's criteria")
      ns.Print("  |cffffd100/chron survey|r           list continents with cached quest lines")
   end
end

function Chronicler_OnCompartmentClick()
   ns.UI:Toggle()
end
