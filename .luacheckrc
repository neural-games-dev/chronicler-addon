-- luacheck configuration for Chronicler (WoW Retail, Lua 5.1).
-- Run from the repo root:  luacheck .

std = "lua51"
max_line_length = 120
codes = true

exclude_files = {
   ".release/",
   "BU-dotgit/",
}

ignore = {
   "211/ADDON",   -- every file unpacks `local ADDON, ns = ...`; not all of them use ADDON
   "212/self",    -- methods that do not touch self
   "432/self",    -- script handlers declare their own self inside UI methods
}

-- Globals this addon defines or writes.
globals = {
   -- SavedVariables (Chronicler.toc)
   "ChroniclerDB",
   "ChroniclerCharDB",

   -- Referenced by name from Templates.xml and the TOC
   "ChroniclerQuestRowMixin",
   "ChroniclerHeaderRowMixin",
   "Chronicler_OnCompartmentClick",

   -- Slash command registration
   "SLASH_CHRONICLER1",
   "SLASH_CHRONICLER2",
   "SlashCmdList",
}

-- WoW API the addon reads. Add new entries as you start using them.
read_globals = {
   -- C_ namespaces
   "C_AddOns",
   "C_CampaignInfo",
   "C_Covenants",
   "C_Map",
   "C_QuestLine",
   "C_QuestLog",
   "C_Timer",

   -- Functions
   "ButtonFrameTemplate_HideButtonBar",
   "CopyTable",
   "CreateFont",
   "CreateDataProvider",
   "CreateFrame",
   "CreateScrollBoxListLinearView",
   "GetAchievementCriteriaInfo",
   "GetAchievementInfo",
   "GetAchievementNumCriteria",
   "GetBuildInfo",
   "GetCategoryInfo",
   "GetCategoryList",
   "GetCategoryNumAchievements",
   "GetExpansionDisplayInfo",
   "GetMaximumExpansionLevel",
   "GetNextAchievement",
   "GetPreviousAchievement",
   "GetTime",
   "HideUIPanel",
   "NavBar_AddButton",
   "NavBar_Initialize",
   "NavBar_Reset",
   "PanelTemplates_SetNumTabs",
   "PanelTemplates_SetTab",
   "PlaySound",
   "ShowUIPanel",
   "UnitClass",
   "UnitFactionGroup",
   "UnitLevel",
   "date",
   "geterrorhandler",
   "tinsert",

   -- Tables and frames
   "Enum",
   "GameFontHighlightSmall",
   "GameTooltip",
   "ScrollUtil",
   "Settings",
   "SOUNDKIT",
   "UIParent",
   "UISpecialFrames",
}
