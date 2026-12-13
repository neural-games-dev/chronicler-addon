--------------------------------------------------------------------
-- Chronicler :: Data/Expansions
--
-- Expansion IDs are the LE_EXPANSION_* constants. They are written as
-- numeric literals here on purpose: referencing a constant that does
-- not exist on an older or newer client yields nil, and `[nil] = {}`
-- is a hard runtime error.
--
--   0  Classic            6  Legion
--   1  Burning Crusade    7  Battle for Azeroth
--   2  Wrath              8  Shadowlands
--   3  Cataclysm          9  Dragonflight
--   4  Mists             10  The War Within
--   5  Warlords          11  Midnight
--------------------------------------------------------------------

local ADDON, ns = ...

ns.Data = ns.Data or {}

ns.Data.MAX_EXPANSION = 20

--- Localized expansion name straight from the client globals.
function ns.Data.GetExpansionName(expansionID)
    return _G["EXPANSION_NAME" .. expansionID] or ("Expansion " .. expansionID)
end

--- The highest expansion this client knows about. Useful for
--- greying out or skipping content the player cannot reach.
function ns.Data.GetMaxExpansion()
    if GetMaximumExpansionLevel then
        return GetMaximumExpansionLevel()
    end
    return ns.Data.MAX_EXPANSION
end
