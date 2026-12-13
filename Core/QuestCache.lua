--------------------------------------------------------------------
-- Chronicler :: QuestCache
--
-- Quest titles are not in the client until requested. Firing 900
-- requests at once gets you throttled and empty strings back, so
-- everything goes through a queue with a cap on in-flight requests.
--------------------------------------------------------------------

local ADDON, ns = ...

local QuestCache = {}
ns.QuestCache = QuestCache

local titles    = {}   -- questID -> title | false (permanently unavailable)
local requested = {}   -- questID -> true
local queue     = {}

local inFlight        = 0
local MAX_IN_FLIGHT   = 15

local listener = CreateFrame("Frame")
listener:RegisterEvent("QUEST_DATA_LOAD_RESULT")

local function Pump()
    while inFlight < MAX_IN_FLIGHT and #queue > 0 do
        local questID = table.remove(queue, 1)
        inFlight = inFlight + 1
        C_QuestLog.RequestLoadQuestByID(questID)
    end
end

listener:SetScript("OnEvent", function(_, _, questID, success)
    inFlight = math.max(0, inFlight - 1)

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
