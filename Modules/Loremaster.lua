--------------------------------------------------------------------
-- Chronicler :: Modules/Loremaster  (Tab 2)
--
-- Unlike campaigns, this whole tab is derivable at runtime from a
-- single achievement ID:
--
--   7520  "The Loremaster"           (root meta)
--     |-- 1676  Loremaster of Eastern Kingdoms
--     |-- 1678  Loremaster of Kalimdor
--     |-- ...   one per continent, through Midnight
--            |-- zone achievement
--                  |-- criteria, one per quest
--
-- No static dataset, localized names for free, self-updating each
-- patch. Everything below is a walk of that tree.
--------------------------------------------------------------------

local ADDON, ns = ...

local Loremaster = {}
ns.Loremaster = Loremaster

local ROOT_ACHIEVEMENT = 7520

-- Criteria types we care about. See Enum.AchievementCriteriaType.
local CRITERIA_META_ACHIEVEMENT = 8
local CRITERIA_COMPLETE_QUEST   = 27

--------------------------------------------------------------------
-- Continent uiMapID -> per-continent meta achievement.
--
-- Populated lazily. Explicit overrides win; otherwise a name
-- heuristic catches most of them, because the achievement name
-- contains the continent name in every locale ("Loremaster of
-- Kalimdor"). It does NOT catch Legion (zone: Broken Isles),
-- Cataclysm (no continent of its own), or Midnight, so fill those
-- in here once with:  /chron dumpmeta 7520
--------------------------------------------------------------------
local CONTINENT_OVERRIDES = {
    [13]   = 1676,   -- Eastern Kingdoms   (verified)
    [12]   = 1678,   -- Kalimdor           (verified)
    [101]  = 1262,   -- Outland            (verified)
    [113]  = 41,     -- Northrend          (verified)
    [424]  = 6541,   -- Pandaria           (verified)
    [572]  = 9923,   -- Draenor            (verified)
    [619]  = 11157,  -- Broken Isles       (verified)
    -- ^ "Loremaster of Legion"
    [875]  = 13294,  -- Zandalar           (verified)
    -- [876]  = nil,    -- Kul Tiras
    [1550] = 14280,  -- Shadowlands        (verified)
    -- [1978] = nil,    -- Dragon Isles
    -- [2274] = nil,    -- Khaz Algar
}

local metaCache          -- array of { id, name, completed }
local nameToID = {}

--------------------------------------------------------------------
-- Discovery
--------------------------------------------------------------------

--- All per-continent Loremaster metas, read from the root achievement.
function Loremaster:GetContinentMetas()
    if metaCache then return metaCache end

    metaCache = {}
    local count = GetAchievementNumCriteria(ROOT_ACHIEVEMENT)

    for i = 1, count do
        local desc, cType, completed, _, _, _, _, assetID =
            GetAchievementCriteriaInfo(ROOT_ACHIEVEMENT, i)

        if cType == CRITERIA_META_ACHIEVEMENT and assetID and assetID > 0 then
            local _, name = GetAchievementInfo(assetID)
            local entry = {
                id        = assetID,
                name      = name or desc or ("Achievement " .. assetID),
                completed = completed,
            }
            table.insert(metaCache, entry)
            nameToID[entry.name:lower()] = assetID
        end
    end

    -- Criteria are not reliably available before PLAYER_LOGIN. If we
    -- came up empty, do not poison the cache.
    if #metaCache == 0 then
        metaCache = nil
        return {}
    end

    return metaCache
end

function Loremaster:InvalidateCache()
    metaCache = nil
    nameToID = {}
end

--------------------------------------------------------------------
-- "Current region"
--------------------------------------------------------------------

--- Walk up from the player's map until we hit a continent.
function Loremaster:GetCurrentContinentMapID()
    local mapID = C_Map.GetBestMapForUnit("player")
    local guard = 0

    while mapID and mapID > 0 and guard < 20 do
        guard = guard + 1
        local info = C_Map.GetMapInfo(mapID)
        if not info then return nil end
        if info.mapType == Enum.UIMapType.Continent then return mapID end
        mapID = info.parentMapID
    end

    return nil
end

--- Best guess at the Loremaster meta for wherever the player is standing.
function Loremaster:GetMetaForCurrentRegion()
    local continentID = self:GetCurrentContinentMapID()
    if not continentID then return nil end

    if CONTINENT_OVERRIDES[continentID] then
        return CONTINENT_OVERRIDES[continentID]
    end

    local info = C_Map.GetMapInfo(continentID)
    if not info or not info.name then return nil end

    self:GetContinentMetas()

    local needle = info.name:lower()
    for name, id in pairs(nameToID) do
        if name:find(needle, 1, true) then
            CONTINENT_OVERRIDES[continentID] = id   -- memoize the hit
            return id
        end
    end

    return nil
end

--------------------------------------------------------------------
-- Tree expansion
--------------------------------------------------------------------

--- Expand a zone achievement into its quest criteria, recursing one
--- level for zone metas that chain storyline achievements.
function Loremaster:BuildZoneGroup(achievementID, fallbackName, criteriaCompleted, depth)
    depth = depth or 0

    local _, name, _, completed, _, _, _, _, _, icon = GetAchievementInfo(achievementID)

    local group = {
        achievementID = achievementID,
        name          = name or fallbackName or ("Achievement " .. achievementID),
        icon          = icon,
        completed     = completed or criteriaCompleted,
        quests        = {},
        done          = 0,
    }

    for i = 1, GetAchievementNumCriteria(achievementID) do
        local desc, cType, critDone, _, _, _, _, assetID =
            GetAchievementCriteriaInfo(achievementID, i)

        if cType == CRITERIA_COMPLETE_QUEST and assetID and assetID > 0 then
            -- Cross-check the criterion against the quest flag: criteria
            -- can read false until the client syncs the achievement.
            local isDone = critDone or ns.IsQuestComplete(assetID)
            table.insert(group.quests, {
                questID   = assetID,
                label     = desc,          -- Blizzard's own localized string
                completed = isDone,
            })
            if isDone then group.done = group.done + 1 end

        elseif cType == CRITERIA_META_ACHIEVEMENT and assetID and depth < 3 then
            local nested = self:BuildZoneGroup(assetID, desc, critDone, depth + 1)
            for _, q in ipairs(nested.quests) do
                table.insert(group.quests, q)
                if q.completed then group.done = group.done + 1 end
            end
        end
    end

    return group
end

--- Build a full Collection for one continent meta.
function Loremaster:BuildCollection(metaAchievementID)
    local _, metaName, _, metaCompleted, _, _, _, metaDesc, _, metaIcon =
        GetAchievementInfo(metaAchievementID)

    local collection = {
        key       = metaAchievementID,
        name      = metaName or ("Achievement " .. metaAchievementID),
        desc      = metaDesc,
        icon      = metaIcon,
        completed = metaCompleted,
        groups    = {},
        total     = 0,
        done      = 0,
    }

    for i = 1, GetAchievementNumCriteria(metaAchievementID) do
        local desc, cType, critDone, _, _, _, _, assetID =
            GetAchievementCriteriaInfo(metaAchievementID, i)

        if cType == CRITERIA_META_ACHIEVEMENT and assetID and assetID > 0 then
            local group = self:BuildZoneGroup(assetID, desc, critDone)

            -- A zone with no exposed quest criteria still counts as one
            -- unit of progress, so the bar does not silently ignore it.
            local weight = math.max(#group.quests, 1)
            local earned = group.completed and weight or group.done

            table.insert(collection.groups, group)
            collection.total = collection.total + weight
            collection.done  = collection.done + earned

        elseif cType == CRITERIA_COMPLETE_QUEST and assetID and assetID > 0 then
            -- Rare: a meta with direct quest criteria. Bucket them.
            local group = collection.groups[1]
            if not group or group.achievementID then
                group = { name = collection.name, quests = {}, done = 0, direct = true }
                table.insert(collection.groups, 1, group)
            end

            local isDone = critDone or ns.IsQuestComplete(assetID)
            table.insert(group.quests, {
                questID   = assetID,
                label     = desc,
                completed = isDone,
            })
            if isDone then
                group.done       = group.done + 1
                collection.done  = collection.done + 1
            end
            collection.total = collection.total + 1
        end
    end

    return collection
end

--- Default dashboard: every continent meta with a rolled-up count.
function Loremaster:BuildDashboard()
    local rows, doneCount = {}, 0

    for _, meta in ipairs(self:GetContinentMetas()) do
        local _, name, _, completed, _, _, _, _, _, icon = GetAchievementInfo(meta.id)
        table.insert(rows, {
            key       = meta.id,
            name      = name or meta.name,
            icon      = icon,
            completed = completed,
        })
        if completed then doneCount = doneCount + 1 end
    end

    return {
        rows  = rows,
        done  = doneCount,
        total = #rows,
        title = select(2, GetAchievementInfo(ROOT_ACHIEVEMENT)) or "The Loremaster",
    }
end

--------------------------------------------------------------------
-- Achievement data can arrive after login; drop the cache so the
-- next refresh re-reads it.
--------------------------------------------------------------------
ns.Bus:On("READY", function()
    C_Timer.After(2, function()
        Loremaster:InvalidateCache()
        ns.MarkDirty()
    end)
end)
