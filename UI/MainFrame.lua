--------------------------------------------------------------------
-- Chronicler :: UI/MainFrame
--
-- Blizzard chrome only -- no shipped art. ButtonFrameTemplate for the
-- window, PanelTabButtonTemplate for the tabs, WowStyle1Dropdown for
-- the selector, WowScrollBoxList for the list.
--------------------------------------------------------------------

local ADDON, ns = ...

local UI = {}
ns.UI = UI

UI.TAB_CAMPAIGNS  = 1
UI.TAB_LOREMASTER = 2
UI.TAB_OPTIONS    = 3

--------------------------------------------------------------------
-- Construction
--------------------------------------------------------------------

function UI:Create()
   if self.frame then return self.frame end

   local f = CreateFrame("Frame", "ChroniclerFrame", UIParent, "ButtonFrameTemplate")
   f:SetSize(760, 560)
   f:SetPoint(unpack(ns.db.framePoint))
   f:SetMovable(true)
   f:EnableMouse(true)
   f:SetClampedToScreen(true)
   f:RegisterForDrag("LeftButton")
   f:SetScript("OnDragStart", f.StartMoving)
   f:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      local point, _, relPoint, x, y = self:GetPoint()
      ns.db.framePoint = { point, nil, relPoint, x, y }
   end)
   f:Hide()

   f:SetTitle("Chronicler")
   if f.SetPortraitToAsset then
      f:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09")
   end
   if ButtonFrameTemplate_HideButtonBar then
      ButtonFrameTemplate_HideButtonBar(f)
   end

   tinsert(UISpecialFrames, "ChroniclerFrame")   -- ESC closes it

   self:BuildTabs(f)
   self:BuildDropdown(f)
   self:BuildProgressBar(f)
   self:BuildScrollBox(f)

   self.frame = f
   self:ApplyStrata()
   return f
end

--- Put the window on the strata chosen in options. An unknown saved
--- value (hand-edited SavedVariables) falls back to MEDIUM.
function UI:ApplyStrata()
   local f = self.frame
   if not f then return end

   local strata = ns.db.strata
   if not ns.StrataRank(strata) then
      strata = "MEDIUM"
   end
   f:SetFrameStrata(strata)
end

--------------------------------------------------------------------

function UI:BuildTabs(f)
   local labels = { "Campaigns", "Loremaster", "Options" }
   f.Tabs = {}

   for i, label in ipairs(labels) do
      local tab = CreateFrame("Button", "ChroniclerFrameTab" .. i, f,
         "PanelTabButtonTemplate")
      tab:SetID(i)
      tab:SetText(label)
      tab:SetScript("OnClick", function(self)
         PanelTemplates_SetTab(f, self:GetID())
         ns.db.lastTab = self:GetID()
         PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
         UI:Refresh()
      end)

      if i == 1 then
         tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 11, 2)
      else
         tab:SetPoint("LEFT", f.Tabs[i - 1], "RIGHT", -14, 0)
      end

      f.Tabs[i] = tab
   end

   PanelTemplates_SetNumTabs(f, #labels)
   PanelTemplates_SetTab(f, ns.db.lastTab or UI.TAB_CAMPAIGNS)
end

--------------------------------------------------------------------

function UI:BuildDropdown(f)
   -- 11.0+ menu system. UIDropDownMenu is deprecated; do not use it.
   local dd = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
   dd:SetPoint("TOPLEFT", f.Inset, "TOPLEFT", 6, 34)
   dd:SetWidth(300)
   f.Dropdown = dd
end

--------------------------------------------------------------------

function UI:BuildProgressBar(f)
   local bar = CreateFrame("StatusBar", nil, f)
   bar:SetPoint("LEFT", f.Dropdown, "RIGHT", 14, 0)
   bar:SetPoint("RIGHT", f.Inset, "RIGHT", -6, 0)
   bar:SetHeight(20)
   bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
   bar:SetStatusBarColor(0.15, 0.55, 0.85)
   bar:SetMinMaxValues(0, 1)
   bar:SetValue(0)

   bar.BG = bar:CreateTexture(nil, "BACKGROUND")
   bar.BG:SetAllPoints()
   bar.BG:SetColorTexture(0, 0, 0, 0.5)

   bar.Border = CreateFrame("Frame", nil, bar, "BackdropTemplate")
   bar.Border:SetPoint("TOPLEFT", -3, 3)
   bar.Border:SetPoint("BOTTOMRIGHT", 3, -3)
   bar.Border:SetBackdrop({
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12,
   })
   bar.Border:SetBackdropBorderColor(0.6, 0.6, 0.6)

   bar.Text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
   bar.Text:SetPoint("CENTER")

   f.ProgressBar = bar
end

--------------------------------------------------------------------

function UI:BuildScrollBox(f)
   local box = CreateFrame("Frame", nil, f, "WowScrollBoxList")
   box:SetPoint("TOPLEFT", f.Inset, "TOPLEFT", 4, -4)
   box:SetPoint("BOTTOMRIGHT", f.Inset, "BOTTOMRIGHT", -22, 4)

   local scrollBar = CreateFrame("EventFrame", nil, f, "MinimalScrollBar")
   scrollBar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, 0)
   scrollBar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 0)

   local view = CreateScrollBoxListLinearView()

   view:SetElementExtentCalculator(function(_, elementData)
      return elementData.isHeader and 26 or 22
   end)

   -- Heterogeneous rows: pick the template per element.
   view:SetElementFactory(function(factory, elementData)
      if elementData.isHeader then
         factory("ChroniclerHeaderRowTemplate", function(frame, data)
            frame.Label:SetText(data.label or "")
            frame.Count:SetText(data.count or "")
         end)
      else
         factory("ChroniclerQuestRowTemplate", function(frame, data)
            frame:Init(data)
         end)
      end
   end)

   view:SetPadding(4, 4, 4, 4, 1)
   ScrollUtil.InitScrollBoxListWithScrollBar(box, scrollBar, view)

   f.ScrollBox = box
   f.ScrollBar = scrollBar
   f.ScrollView = view

   -- Shown when a tab has nothing to display.
   local empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
   empty:SetPoint("CENTER", f.Inset, "CENTER", 0, 0)
   empty:SetWidth(420)
   empty:Hide()
   f.EmptyText = empty
end

--------------------------------------------------------------------
-- Public surface
--------------------------------------------------------------------

function UI:Toggle()
   local f = self:Create()
   if f:IsShown() then
      HideUIPanel(f)
   else
      ShowUIPanel(f)
      self:Refresh()
   end
end

function UI:SetProgress(done, total, label)
   local bar = self.frame.ProgressBar
   local pct = (total > 0) and (done / total) or 0
   bar:SetValue(pct)
   bar.Text:SetFormattedText("%s   %d / %d   (%.1f%%)",
      label or "Overall", done, total, pct * 100)
end

function UI:SetList(elements, emptyMessage)
   local f = self.frame
   f.ScrollBox:SetDataProvider(CreateDataProvider(elements), true)

   if #elements == 0 and emptyMessage then
      f.EmptyText:SetText(emptyMessage)
      f.EmptyText:Show()
   else
      f.EmptyText:Hide()
   end
end

--- Respects the "hide completed quests" setting.
function UI:ShouldSkip(questEntry)
   return ns.db.hideCompleted and questEntry.completed
end

--------------------------------------------------------------------
-- Simple copy dialog for quest IDs.
--------------------------------------------------------------------

function UI:ShowCopyDialog(text)
   if not self.copyFrame then
      local cf = CreateFrame("Frame", nil, UIParent, "DialogBoxFrame")
      cf:SetSize(280, 120)
      cf:SetPoint("CENTER")

      local eb = CreateFrame("EditBox", nil, cf, "InputBoxTemplate")
      eb:SetSize(200, 24)
      eb:SetPoint("CENTER", 0, 10)
      eb:SetAutoFocus(true)
      eb:SetScript("OnEscapePressed", function() cf:Hide() end)
      eb:SetScript("OnEnterPressed", function() cf:Hide() end)

      cf.EditBox = eb
      self.copyFrame = cf
   end

   -- Keep the dialog above the main window, whatever strata it is on:
   -- DIALOG normally, or one step above the window when it is higher.
   local rank = math.max(ns.StrataRank("DIALOG"), (ns.StrataRank(self.frame:GetFrameStrata()) or 0) + 1)
   rank = math.min(rank, #ns.FRAME_STRATA)
   self.copyFrame:SetFrameStrata(ns.FRAME_STRATA[rank].value)
   if rank == #ns.FRAME_STRATA then
      -- Same top strata as the window: win on frame level instead.
      self.copyFrame:SetFrameLevel(self.frame:GetFrameLevel() + 50)
   end

   self.copyFrame.EditBox:SetText(text)
   self.copyFrame.EditBox:HighlightText()
   self.copyFrame:Show()
end

--------------------------------------------------------------------
-- Dispatch
--------------------------------------------------------------------

--- The tracker tabs share the dropdown, progress bar and list. The
--- Options tab replaces all of them with its own view.
function UI:ShowTrackerControls(show)
   local f = self.frame
   f.Dropdown:SetShown(show)
   f.ProgressBar:SetShown(show)
   f.ScrollBox:SetShown(show)
   f.ScrollBar:SetShown(show)
   if not show then
      f.EmptyText:Hide()
   end
   if f.OptionsView or not show then
      self:BuildOptionsView():SetShown(not show)
   end
end

function UI:Refresh()
   local f = self.frame
   if not f or not f:IsShown() then return end

   local tab = ns.db.lastTab or UI.TAB_CAMPAIGNS
   self:ShowTrackerControls(tab ~= UI.TAB_OPTIONS)

   if tab == UI.TAB_OPTIONS then
      self:RenderOptions()
   elseif tab == UI.TAB_LOREMASTER then
      self:SetupLoremasterDropdown()
      self:RenderLoremaster()
   else
      self:SetupCampaignDropdown()
      self:RenderCampaigns()
   end
end

ns.Bus:On("READY", function()
   ns.UI:Create()
end)

ns.Bus:On("DATA_DIRTY", function()
   ns.UI:Refresh()
end)

ns.Bus:On("OPTION_CHANGED", function(key)
   if key == "strata" then
      ns.UI:ApplyStrata()
   end
end)

ns.Bus:On("ZONE_CHANGED", function()
   -- Only matters when the Loremaster tab is following the player.
   if ns.db.lastTab == ns.UI.TAB_LOREMASTER and not ns.charDB.lastLoremaster then
      ns.UI:Refresh()
   end
end)
