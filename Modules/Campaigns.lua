--------------------------------------------------------------------
-- Chronicler :: Modules/Campaigns  (Tab 1)
--
-- Reads the curated dataset in Data/Campaigns.lua and produces the
-- same Collection shape the Loremaster module produces, so the UI
-- renderer does not care where the data came from.
--
-- Collection = {
--     key, name, textureKit,
--     groups = { { name, completed, done, quests = { {questID, completed, inLog} } } },
--     done, total,
-- }
--------------------------------------------------------------------

local ADDON, ns = ...

local Campaigns = {}
ns.Campaigns = Campaigns

--- Every expansion that has at least one campaign defined, in order.
function Campaigns:GetExpansions()
    local out = {}
    for id = 0, ns.Data.MAX_EXPANSION do
        local entries = ns.Data.Campaigns[id]
        if entries and #entries > 0 then
            table.insert(out, {
                expansionID = id,
                name        = ns.Data.GetExpansionName(id),
                campaigns   = entries,
            })
        end
    end
    return out
end

--- Find a campaign definition by expansion + key.
function Campaigns:GetDefinition(expansionID, campaignKey)
    local entries = ns.Data.Campaigns[expansionID]
    if not entries then return nil end
    for _, def in ipairs(entries) do
        if def.key == campaignKey then return def end
    end
    return nil
end

--- Build a full Collection for one campaign.
function Campaigns:BuildCollection(expansionID, campaignKey)
    local def = self:GetDefinition(expansionID, campaignKey)
    if not def then return nil end

    -- Enrich the header from the live API when the campaign is unlocked.
    local liveName, textureKit
    if def.campaignID and C_CampaignInfo and C_CampaignInfo.GetCampaignInfo then
        local info = C_CampaignInfo.GetCampaignInfo(def.campaignID)
        if info then
            liveName   = info.name
            textureKit = info.uiTextureKit
        end
    end

    local collection = {
        key         = campaignKey,
        expansionID = expansionID,
        name        = liveName or def.name or campaignKey,
        textureKit  = textureKit,
        groups      = {},
        total       = 0,
        done        = 0,
    }

    for _, chapter in ipairs(def.chapters or {}) do
        local group = { name = chapter.name, quests = {}, done = 0 }

        for _, questID in ipairs(chapter.quests or {}) do
            local isDone = ns.IsQuestComplete(questID)
            table.insert(group.quests, {
                questID   = questID,
                completed = isDone,
                inLog     = (not isDone) and ns.IsQuestInLog(questID) or false,
            })
            if isDone then group.done = group.done + 1 end
        end

        group.completed  = (#group.quests > 0) and (group.done == #group.quests)
        collection.total = collection.total + #group.quests
        collection.done  = collection.done + group.done
        table.insert(collection.groups, group)

        ns.QuestCache:Prefetch(chapter.quests)
    end

    return collection
end

--- Roll every expansion up into the default dashboard view.
function Campaigns:BuildDashboard()
    local rows, grandTotal, grandDone = {}, 0, 0

    for _, exp in ipairs(self:GetExpansions()) do
        local expTotal, expDone, children = 0, 0, {}

        for _, def in ipairs(exp.campaigns) do
            local c = self:BuildCollection(exp.expansionID, def.key)
            if c then
                expTotal = expTotal + c.total
                expDone  = expDone + c.done
                table.insert(children, {
                    key         = c.key,
                    name        = c.name,
                    done        = c.done,
                    total       = c.total,
                    expansionID = exp.expansionID,
                })
            end
        end

        table.insert(rows, {
            expansionID = exp.expansionID,
            name        = exp.name,
            done        = expDone,
            total       = expTotal,
            children    = children,
            banner      = GetExpansionDisplayInfo and
                          GetExpansionDisplayInfo(exp.expansionID) or nil,
        })

        grandTotal = grandTotal + expTotal
        grandDone  = grandDone + expDone
    end

    return { rows = rows, done = grandDone, total = grandTotal }
end
