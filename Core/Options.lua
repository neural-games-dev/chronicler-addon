--------------------------------------------------------------------
-- Chronicler :: Options
--
-- One list of options drives both the game's Settings panel
-- (Options > AddOns > Chronicler) and the Options tab in the main
-- window, so the two always show the same settings.
--
-- The Settings.RegisterAddOnSetting signature changed in 11.0, so the
-- whole registration is wrapped. A failure here should cost you the
-- Settings panel entry, not the addon or the Options tab.
--------------------------------------------------------------------

local ADDON, ns = ...

--- Frame strata, lowest to highest. These are the values
--- Frame:SetFrameStrata accepts (PARENT and WORLD are left out: PARENT
--- only makes sense for child frames, WORLD is reserved for the 3D
--- world layer).
ns.FRAME_STRATA = {
   { value = "BACKGROUND",        text = "Background" },
   { value = "LOW",               text = "Low" },
   { value = "MEDIUM",            text = "Medium" },
   { value = "HIGH",              text = "High" },
   { value = "DIALOG",            text = "Dialog" },
   { value = "FULLSCREEN",        text = "Fullscreen" },
   { value = "FULLSCREEN_DIALOG", text = "Fullscreen Dialog" },
   { value = "TOOLTIP",           text = "Tooltip" },
}

--- Position of a strata value in ns.FRAME_STRATA (1 = lowest), or nil.
function ns.StrataRank(value)
   for i, entry in ipairs(ns.FRAME_STRATA) do
      if entry.value == value then return i end
   end
   return nil
end

--- Options stored in ChroniclerDB. Add an entry here and it appears in
--- both places.
---   type    "boolean" (checkbox) or "choice" (dropdown of `choices`)
---   default the factory value, used by the Settings panel's Defaults
---           button; keep it in step with DEFAULTS in Core/Core.lua
ns.OPTIONS = {
   {
      key     = "hideCompleted",
      type    = "boolean",
      default = false,
      label   = "Hide completed quests",
      tooltip = "Hides fully completed quests from both trackers. Headers still " ..
         "show the completed count.",
   },
   {
      key     = "accountWide",
      type    = "boolean",
      default = false,
      label   = "Use warband-wide credit",
      tooltip = "Counts a quest as done if any character on the account has " ..
         "completed it, where the game exposes that information.",
   },
   {
      key     = "groupCompleted",
      type    = "boolean",
      default = false,
      label   = "Group Completed",
      tooltip = "Moves completed sections below the unfinished ones, under a " ..
         "divider, in whichever list you are viewing.",
   },
   {
      key     = "strata",
      type    = "choice",
      default = "MEDIUM",
      choices = ns.FRAME_STRATA,
      label   = "Strata",
      tooltip = "Which UI layer the Chronicler window draws on. Higher layers " ..
         "draw on top of more of the game's interface.",
   },
}

ns.settings = {}   -- option key -> Settings API setting object, once registered

--- Every option change ends up here, whichever side made it.
local function OnOptionChanged(key)
   ns.Bus:Fire("OPTION_CHANGED", key, ns.db[key])
   ns.MarkDirty()   -- re-renders the trackers and the Options tab
end

--- Change an option from anywhere in the addon. Goes through the
--- Settings API object when there is one, so the Settings panel stays
--- in sync; falls back to writing the saved variable directly.
function ns.SetOption(key, value)
   local setting = ns.settings[key]
   if setting then
      setting:SetValue(value)   -- writes ChroniclerDB and fires the change callback
   else
      ns.db[key] = value
      OnOptionChanged(key)
   end
end

--- Text for the current value of a choice option, for dropdown labels.
function ns.GetChoiceText(option)
   local value = ns.db[option.key]
   for _, choice in ipairs(option.choices) do
      if choice.value == value then return choice.text end
   end
   return tostring(value)
end

local function BuildPanel()
   if not Settings or not Settings.RegisterVerticalLayoutCategory then return end

   local category = Settings.RegisterVerticalLayoutCategory("Chronicler")
   ns.optionsCategory = category

   -- 11.0 renamed CreateDropDown to CreateDropdown.
   local CreateDropdown = Settings.CreateDropdown or Settings.CreateDropDown

   for _, option in ipairs(ns.OPTIONS) do
      local isChoice = option.type == "choice"

      local setting = Settings.RegisterAddOnSetting(
         category,
         "CHRONICLER_" .. option.key,   -- unique variable name
         option.key,                    -- key inside the table below
         ChroniclerDB,
         isChoice and Settings.VarType.String or Settings.VarType.Boolean,
         option.label,
         option.default
      )

      if isChoice then
         local function GetChoices()
            local container = Settings.CreateControlTextContainer()
            for _, choice in ipairs(option.choices) do
               container:Add(choice.value, choice.text)
            end
            return container:GetData()
         end
         CreateDropdown(category, setting, GetChoices, option.tooltip)
      else
         Settings.CreateCheckbox(category, setting, option.tooltip)
      end

      setting:SetValueChangedCallback(function()
         OnOptionChanged(option.key)
      end)
      ns.settings[option.key] = setting
   end

   Settings.RegisterAddOnCategory(category)
end

ns.Bus:On("READY", function()
   local ok, err = pcall(BuildPanel)
   if not ok then
      ns.Print("Could not build the options panel: " .. tostring(err))
      ns.Print("Use |cffffd100/chron|r -- the tracker itself is unaffected.")
   end
end)
