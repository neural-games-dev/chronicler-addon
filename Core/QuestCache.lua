--------------------------------------------------------------------
-- Chronicler :: QuestCache
--
-- Quest titles are not in the client until requested. Firing 900
-- requests at once gets you throttled and empty strings back, so
-- everything goes through a queue with a cap on in-flight requests.
--
-- QUEST_DATA_LOAD_RESULT fires for every quest load in the client,
-- including ones requested by Blizzard's UI and other addons, so
-- only results for IDs in `pending` are counted against our cap.
-- A request whose result never arrives is timed out and retried,
-- so a lost reply cannot wedge the queue.
--------------------------------------------------------------------

local ADDON, ns = ...

local QuestCache = {}
ns.QuestCache = QuestCache

local MAX_IN_FLIGHT   = 15
local REQUEST_TIMEOUT = 10   -- seconds before an unanswered request is dropped
local MAX_ATTEMPTS    = 2    -- total tries per quest before giving up

local titles    = {}   -- questID -> title | false (permanently unavailable)
local requested = {}   -- questID -> true once queued, so it is queued only once
local attempts  = {}   -- questID -> number of load requests sent
local pending   = {}   -- questID -> GetTime() when the in-flight request was sent
local queue     = {}

local inFlight       = 0
local sweepScheduled = false

local Pump

--- Free the slots of requests that never got a result. Retry them
--- once more, then mark them unavailable.
local function Sweep()
   sweepScheduled = false
   local now = GetTime()

   for questID, sentAt in pairs(pending) do
      if now - sentAt >= REQUEST_TIMEOUT then
         pending[questID] = nil   -- clearing a field during pairs() is safe
         inFlight = inFlight - 1

         if attempts[questID] < MAX_ATTEMPTS then
            table.insert(queue, questID)
         else
            titles[questID] = false
         end
      end
   end

   Pump()
end

function Pump()
   while inFlight < MAX_IN_FLIGHT and #queue > 0 do
      local questID = table.remove(queue, 1)
      attempts[questID] = (attempts[questID] or 0) + 1
      pending[questID]  = GetTime()
      inFlight = inFlight + 1
      C_QuestLog.RequestLoadQuestByID(questID)
   end

   if inFlight > 0 and not sweepScheduled then
      sweepScheduled = true
      C_Timer.After(REQUEST_TIMEOUT, Sweep)
   end
end

local listener = CreateFrame("Frame")
listener:RegisterEvent("QUEST_DATA_LOAD_RESULT")

listener:SetScript("OnEvent", function(_, _, questID, success)
   -- Not one of ours (Blizzard UI, another addon), or a late reply to
   -- a request that already timed out. Leave the in-flight count alone.
   if not pending[questID] then return end

   pending[questID] = nil
   inFlight = inFlight - 1

   if success then
      local title = C_QuestLog.GetTitleForQuestID(questID)
      if title and title ~= "" then
         titles[questID] = title
         ns.MarkDirty()
      else
         titles[questID] = false
      end
   else
      -- Quest ID is invalid or not available to this client build.
      -- Record the failure so we never ask again.
      titles[questID] = false
   end

   Pump()
end)

--- Returns the quest title, or nil if it is not loaded yet.
--- A load request is queued on the first miss.
function QuestCache:GetTitle(questID)
   if not questID then return nil end

   local cached = titles[questID]
   if cached ~= nil then
      return cached or nil
   end

   local title = C_QuestLog.GetTitleForQuestID(questID)
   if title and title ~= "" then
      titles[questID] = title
      return title
   end

   if not requested[questID] then
      requested[questID] = true
      table.insert(queue, questID)
      Pump()
   end

   return nil
end

--- Warm a batch of titles ahead of rendering so rows do not pop in
--- one at a time as the player scrolls.
function QuestCache:Prefetch(questIDs)
   if not questIDs then return end
   for _, id in ipairs(questIDs) do
      self:GetTitle(id)
   end
end

--- Diagnostics.
function QuestCache:GetStats()
   local known, failed = 0, 0
   for _, v in pairs(titles) do
      if v then known = known + 1 else failed = failed + 1 end
   end
   return known, failed, #queue, inFlight
end
