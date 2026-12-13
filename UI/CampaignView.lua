--------------------------------------------------------------------
-- Chronicler :: UI/CampaignView  (Tab 1)
--------------------------------------------------------------------

local ADDON, ns = ...
local UI = ns.UI

local DASHBOARD = "__dashboard__"

--------------------------------------------------------------------
-- Dropdown: "Overall Progress", then one submenu per expansion
--------------------------------------------------------------------

function UI:LabelForCampaign(value)
    local expID, key = tostring(value):match("^(%d+):(.+)$")
    if not expID then return "Overall Progress" end

    local def = ns.Campaigns:GetDefinition(tonumber(expID), key)
    return def and (def.name or def.key) or key
end

function UI:SetupCampaignDropdown()
    local dd = self.frame.Dropdown

    local function IsSelected(value)
        local current = ns.charDB.lastCampaign or DASHBOARD
        return current == value
    end

    local function SetSelected(value)
        ns.charDB.lastCampaign = (value ~= DASHBOARD) and value or nil
        UI:Refresh()
    end

    dd:SetupMenu(function(_, root)
        root:CreateRadio("Overall Progress", IsSelected, SetSelected, DASHBOARD)

        local expansions = ns.Campaigns:GetExpansions()
        if #expansions > 0 then
            root:CreateDivider()
        end

        for _, exp in ipairs(expansions) do
            local submenu = root:CreateButton(exp.name)
            for _, def in ipairs(exp.campaigns) do
                local value = exp.expansionID .. ":" .. def.key
                submenu:CreateRadio(def.name or def.key, IsSelected, SetSelected, value)
            end
        end
    end)

    dd:OverrideText(ns.charDB.lastCampaign
        and self:LabelForCampaign(ns.charDB.lastCampaign)
        or "Overall Progress")
end

--------------------------------------------------------------------
-- Render
--------------------------------------------------------------------

function UI:RenderCampaigns()
    local selected = ns.charDB.lastCampaign
    local elements = {}

    if not selected then
        ------------------------------------------------------------
        -- Dashboard
        ------------------------------------------------------------
        local dash = ns.Campaigns:BuildDashboard()
        self:SetProgress(dash.done, dash.total, "All Campaigns")

        for _, row in ipairs(dash.rows) do
            table.insert(elements, {
                isHeader = true,
                label    = row.name,
                count    = ("%d / %d"):format(row.done, row.total),
            })

            for i, child in ipairs(row.children) do
                local complete = child.total > 0 and child.done >= child.total
                table.insert(elements, {
                    index     = i,
                    label     = ("%s  |cff808080(%d/%d)|r")
                                    :format(child.name, child.done, child.total),
                    completed = complete,
                })
            end
        end

        self:SetList(elements,
            "No campaign data yet.\n\nRun |cffffd100/chron harvest|r in a zone " ..
            "and paste the output into Data\\Campaigns.lua.")
        return
    end

    ----------------------------------------------------------------
    -- Single campaign
    ----------------------------------------------------------------
    local expID, key = tostring(selected):match("^(%d+):(.+)$")
    local collection = expID and ns.Campaigns:BuildCollection(tonumber(expID), key)

    if not collection then
        ns.charDB.lastCampaign = nil
        return self:RenderCampaigns()
    end

    self:SetProgress(collection.done, collection.total, collection.name)

    local index = 0
    for _, group in ipairs(collection.groups) do
        table.insert(elements, {
            isHeader = true,
            label    = group.name,
            count    = ("%d / %d"):format(group.done, #group.quests),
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
