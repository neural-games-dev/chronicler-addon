--------------------------------------------------------------------
-- Chronicler :: Options
--
-- The Settings.RegisterAddOnSetting signature changed in 11.0, so the
-- whole registration is wrapped. A failure here should cost you the
-- options panel, not the addon.
--------------------------------------------------------------------

local ADDON, ns = ...

local function BuildPanel()
    if not Settings or not Settings.RegisterVerticalLayoutCategory then return end

    local category = Settings.RegisterVerticalLayoutCategory("Chronicler")
    ns.optionsCategory = category

    local function AddCheckbox(key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(
            category,
            "CHRONICLER_" .. key,   -- unique variable name
            key,                    -- key inside the table below
            ChroniclerDB,
            Settings.VarType.Boolean,
            label,
            ChroniclerDB[key] and true or false
        )
        Settings.CreateCheckbox(category, setting, tooltip)
        setting:SetValueChangedCallback(function()
            ns.MarkDirty()
        end)
        return setting
    end

    AddCheckbox("hideCompleted",
        "Hide completed quests",
        "Hides fully completed quests from both trackers. Headers still " ..
        "show the completed count.")

    AddCheckbox("accountWide",
        "Use warband-wide credit",
        "Counts a quest as done if any character on the account has " ..
        "completed it, where the game exposes that information.")

    Settings.RegisterAddOnCategory(category)
end

ns.Bus:On("READY", function()
    local ok, err = pcall(BuildPanel)
    if not ok then
        ns.Print("Could not build the options panel: " .. tostring(err))
        ns.Print("Use |cffffd100/chron|r -- the tracker itself is unaffected.")
    end
end)
