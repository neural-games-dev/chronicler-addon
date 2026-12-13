--------------------------------------------------------------------
-- Chronicler :: UI/MainFrame
--
-- Blizzard chrome only -- no shipped art. ButtonFrameTemplate for the
-- window, PanelTabButtonTemplate for the tabs, the World Map's
-- NavBarTemplate for breadcrumbs, WowScrollBoxList for the list.
--
-- Layout, top to bottom (offsets from the frame's TOPLEFT):
--   title bar
--   row 1  breadcrumbs   x 64 .. search box   (64 clears the portrait,
--                                              same as the World Map)
--          search box    right end of row 1   (as in the Encounter Journal)
--   row 2  progress bar  full width, below the portrait
--   Inset  the list
--------------------------------------------------------------------

local ADDON, ns = ...

local UI = {}
ns.UI = UI

UI.TAB_CAMPAIGNS  = 1
UI.TAB_LOREMASTER = 2
UI.TAB_OPTIONS    = 3

-- Portrait art reaches x ~57 and y ~-55 (circle ~-51) from the frame's
-- TOPLEFT (ButtonFrameTemplate / PortraitFrameBaseTemplate).
local NAV_LEFT      = 64    -- World Map uses the same x for its nav bar
local NAV_TOP       = -25   -- just under the title bar
local NAV_HEIGHT    = 34    -- NavBarTemplate's own height
local PROGRESS_TOP  = -66   -- below the portrait ring
local PROGRESS_SIDE = 12
local INSET_TOP     = -94   -- default is -60; moved down for row 2
local SEARCH_WIDTH  = 180   -- search box at the right end of row 1
local SEARCH_GAP    = 12    -- between the breadcrumbs and the search box

-- Size. Width is fixed; the window resizes vertically only, by giving
-- the resize bounds the same min and max width.
local FRAME_WIDTH      = 760
local MIN_FRAME_HEIGHT = 400
local MAX_FRAME_HEIGHT = 1400   -- also capped to the screen height

local function MaxFrameHeight()
   return math.min(MAX_FRAME_HEIGHT, math.floor(UIParent:GetHeight()))
end

local function ClampHeight(height)
   height = tonumber(height) or 560
   return math.max(MIN_FRAME_HEIGHT, math.min(MaxFrameHeight(), height))
end

local function SavePosition(frame)
   local point, _, relPoint, x, y = frame:GetPoint()
   ns.db.framePoint = { point, nil, relPoint, x, y }
end

--------------------------------------------------------------------
-- Construction
--------------------------------------------------------------------

function UI:Create()
   if self.frame then return self.frame end

   local f = CreateFrame("Frame", "ChroniclerFrame", UIParent, "ButtonFrameTemplate")
   f:SetSize(FRAME_WIDTH, ClampHeight(ns.db.frameHeight))
   f:SetPoint(unpack(ns.db.framePoint))
   f:SetMovable(true)
   f:SetResizable(true)
   f:SetResizeBounds(FRAME_WIDTH, MIN_FRAME_HEIGHT, FRAME_WIDTH, MaxFrameHeight())
   f:EnableMouse(true)
   f:SetClampedToScreen(true)
   f:RegisterForDrag("LeftButton")
   f:SetScript("OnDragStart", f.StartMoving)
   f:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      SavePosition(self)
   end)
   f:Hide()

   f:SetTitle("Chronicler")
   if f.SetPortraitToAsset then
      f:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09")
   end
   if ButtonFrameTemplate_HideButtonBar then
      ButtonFrameTemplate_HideButtonBar(f)
   end

   -- Make room for the breadcrumb and progress rows. Replacing only the
   -- TOPLEFT point keeps the bottom anchor the template set.
   f.Inset:SetPoint("TOPLEFT", f, "TOPLEFT", 4, INSET_TOP)

   tinsert(UISpecialFrames, "ChroniclerFrame")   -- ESC closes it

   self:BuildTabs(f)
   self:BuildNavBar(f)
   self:BuildProgressBar(f)
   self:BuildScrollBox(f)
   self:BuildSearchBox(f)
   self:BuildResizeGrip(f)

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

--- Bottom-right grip, the same art as chat windows. It drags the
--- bottom edge only, so the window grows and shrinks vertically.
function UI:BuildResizeGrip(f)
   local grip = CreateFrame("Button", nil, f)
   grip:SetSize(16, 16)
   grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
   grip:SetFrameLevel(f:GetFrameLevel() + 20)
   grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
   grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
   grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

   grip:SetScript("OnMouseDown", function(_, button)
      if button == "LeftButton" then
         -- The screen may have changed size since the window was built.
         f:SetResizeBounds(FRAME_WIDTH, MIN_FRAME_HEIGHT, FRAME_WIDTH, MaxFrameHeight())
         f:StartSizing("BOTTOM")
      end
   end)
   grip:SetScript("OnMouseUp", function()
      f:StopMovingOrSizing()
      ns.db.frameHeight = math.floor(f:GetHeight() + 0.5)
      -- Sizing can re-anchor the frame, so save its position as well.
      SavePosition(f)
   end)

   f.ResizeGrip = grip
end

--------------------------------------------------------------------

--- Search: Blizzard's SearchBoxTemplate (placeholder text and clear
--- button built in). Shared by the Campaigns and Loremaster tabs; it
--- filters whatever list is showing. HookScript keeps the template's
--- own OnTextChanged behaviour.
function UI:BuildSearchBox(f)
   local box = CreateFrame("EditBox", "ChroniclerFrameSearchBox", f, "SearchBoxTemplate")
   box:SetSize(SEARCH_WIDTH, 20)
   box:SetPoint("RIGHT", f, "TOPRIGHT", -(PROGRESS_SIDE + 4), NAV_TOP - NAV_HEIGHT / 2)
   box:SetAutoFocus(false)
   box:SetMaxLetters(60)
   box:HookScript("OnTextChanged", function(self)
      UI:SetSearch(self:GetText())
   end)
   f.SearchBox = box
end

--------------------------------------------------------------------

--- Breadcrumbs: Blizzard's NavBarTemplate (Blizzard_FrameXML, always
--- loaded), the same widget as the World Map and Encounter Journal.
--- The bar is named so its crumb buttons get unique global names.
function UI:BuildNavBar(f)
   local bar = CreateFrame("Frame", "ChroniclerFrameNavBar", f, "NavBarTemplate")
   bar:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_LEFT, NAV_TOP)
   bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(PROGRESS_SIDE + SEARCH_WIDTH + SEARCH_GAP), NAV_TOP)
   bar:SetHeight(NAV_HEIGHT)

   NavBar_Initialize(bar, "NavButtonTemplate", { name = "" }, bar.home, bar.overflow)
   f.NavBar = bar
end

--------------------------------------------------------------------

function UI:BuildProgressBar(f)
   local bar = CreateFrame("StatusBar", nil, f)
   bar:SetPoint("TOPLEFT", f, "TOPLEFT", PROGRESS_SIDE, PROGRESS_TOP)
   bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PROGRESS_SIDE, PROGRESS_TOP)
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
      if elementData.isDivider then return 20 end
      return elementData.isHeader and 26 or 22
   end)

   -- Heterogeneous rows: pick the template per element.
   view:SetElementFactory(function(factory, elementData)
      if elementData.isHeader then
         factory("ChroniclerHeaderRowTemplate", function(frame, data)
            frame:Init(data)
         end)
      elseif elementData.isDivider then
         factory("ChroniclerDividerRowTemplate", function(frame, data)
            frame.Label:SetText(data.label or "")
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
      self.expandedSections = {}   -- sections always reopen collapsed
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

--------------------------------------------------------------------
-- Collapsible sections
--
-- Views hand SetList the full list: header elements (isHeader) each
-- followed by their rows. Every header gets a +/- toggle and starts
-- collapsed. Expanding is temporary: the open set is cleared when the
-- breadcrumb path changes (SetNav) or the window is reopened, but it
-- survives the periodic data refresh.
--
-- A header's key is its position among the view's headers, which is
-- stable across refreshes of the same view.
--------------------------------------------------------------------

UI.expandedSections = {}

--- Lower-cased label with colour codes removed, for matching.
local function SearchableText(label)
   return (label or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
end

--- True if text contains the (already lower-cased) query. Used by the
--- views' search providers.
function UI.SearchMatches(text, query)
   return SearchableText(text):find(query, 1, true) ~= nil
end

--- Split the flat list into sections: { header = element|nil, rows = {...} }.
--- Rows before the first header form a section with no header.
local function BuildSections(elements)
   local sections, current = {}, { rows = {} }
   for _, element in ipairs(elements) do
      if element.isHeader then
         if current.header or #current.rows > 0 then table.insert(sections, current) end
         current = { header = element, rows = {} }
      else
         table.insert(current.rows, element)
      end
   end
   if current.header or #current.rows > 0 then table.insert(sections, current) end
   return sections
end

--- Show the list.
---
--- Normal: the view's full list through the expand/collapse state.
---
--- Searching: the view's search provider (UI.searchProvider, set by
--- the view on every render) returns results from everything below the
--- current breadcrumb level, not just the rows on screen. Results are
--- shown expanded, without +/- toggles. The provider also reports how
--- many quest names are still loading; results fill in as they arrive.
function UI:ApplySections()
   local f = self.frame
   local query = self.searchText or ""
   local searching = query ~= "" and self.searchProvider ~= nil

   local elements, pending = self.fullElements or {}, 0
   if searching then
      elements, pending = self.searchProvider(query)
      pending = pending or 0
   end

   -- Section keys come from the original order, so expand state holds
   -- when "Group Completed" reorders sections.
   local open, done = {}, {}
   for index, section in ipairs(BuildSections(elements)) do
      local header, rows = section.header, section.rows
      section.shownRows = rows

      if header then
         header.sectionKey = index
         if searching then
            header.childCount = 0      -- no toggle on search results
            header.expanded = true
         else
            header.childCount = #rows
            header.expanded = self.expandedSections[index] == true
            if not header.expanded then section.shownRows = {} end
         end
      end

      -- "Group Completed": completed yellow-header sections go last.
      -- Headerless rows (e.g. the Loremaster dashboard) stay in place.
      if ns.db.groupCompleted and header and header.completed then
         table.insert(done, section)
      else
         table.insert(open, section)
      end
   end

   local visible = {}
   local function Emit(section)
      if section.header then table.insert(visible, section.header) end
      -- Stripes alternate within each visible section.
      for stripe, row in ipairs(section.shownRows) do
         row.stripeIndex = stripe
         table.insert(visible, row)
      end
   end

   for _, section in ipairs(open) do Emit(section) end
   if #done > 0 then
      table.insert(visible, { isDivider = true, label = ("Completed (%d)"):format(#done) })
      for _, section in ipairs(done) do Emit(section) end
   end

   f.ScrollBox:SetDataProvider(CreateDataProvider(visible), true)

   local message
   if searching and #visible == 0 then
      if pending > 0 then
         message = ("Searching...\n\nLoading %d quest names."):format(pending)
      else
         message = ("No matches for \"%s\"."):format(query)
      end
   elseif not searching and #elements == 0 then
      message = self.emptyMessage
   end
   f.EmptyText:SetText(message or "")
   f.EmptyText:SetShown(message ~= nil)
end

--- Apply new search text. Trimmed and lower-cased; an unchanged query
--- does not re-filter.
function UI:SetSearch(text)
   local query = (text or ""):match("^%s*(.-)%s*$"):lower()
   if query == (self.searchText or "") then return end
   self.searchText = query
   if self.frame then self:ApplySections() end
end

--- Empty the search box (and the filter with it).
function UI:ClearSearch()
   self.searchText = ""
   local box = self.frame and self.frame.SearchBox
   if box and box:GetText() ~= "" then
      box:SetText("")
      box:ClearFocus()
   end
end

function UI:SetList(elements, emptyMessage)
   self.fullElements = elements
   self.emptyMessage = emptyMessage
   self:ApplySections()
end

--- Flip one section open or closed, without rebuilding the data.
function UI:ToggleSection(sectionKey)
   if not sectionKey then return end
   self.expandedSections[sectionKey] = not self.expandedSections[sectionKey] or nil
   self:ApplySections()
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

--------------------------------------------------------------------
-- Breadcrumbs
--
-- Views describe their path and the bar is rebuilt only when that path
-- changes, so the 0.5s data refresh does not close an open crumb menu.
--
--   UI:SetNav(homeName, onHome, crumbs)
--     crumbs[i] = {
--        id       = unique value for this crumb,
--        name     = text,
--        onClick  = function()   -- go to this level (optional)
--        list     = function() return { { text, value }, ... } end
--                   -- siblings for the crumb's arrow menu (optional)
--        onSelect = function(value)   -- a sibling was picked
--     }
--------------------------------------------------------------------

local function Noop() end

--- Run a navigation change, then redraw. Blizzard's NavBar may already
--- have trimmed crumbs on click, so the next SetNav always rebuilds.
function UI:Navigate(fn)
   fn()
   self.navSignature = nil
   self:Refresh()
end

function UI:SetNav(homeName, onHome, crumbs)
   local bar = self.frame.NavBar

   local parts = { homeName }
   for _, crumb in ipairs(crumbs) do
      table.insert(parts, tostring(crumb.id) .. "=" .. tostring(crumb.name))
   end
   local signature = table.concat(parts, "\031")
   if signature == self.navSignature then return end
   self.navSignature = signature
   self.expandedSections = {}   -- a new place starts fully collapsed
   self:ClearSearch()            -- and unfiltered

   bar.home:SetText(homeName)
   bar.home:SetWidth(math.min(128, bar.home.text:GetStringWidth() + 50))
   bar.home.myclick = function() UI:Navigate(onHome or Noop) end

   NavBar_Reset(bar)
   for _, crumb in ipairs(crumbs) do
      local listFunc
      if crumb.list then
         listFunc = function()
            local entries = {}
            for _, item in ipairs(crumb.list()) do
               table.insert(entries, {
                  text = item.text,
                  id   = item.value,
                  func = function(_, value)
                     UI:Navigate(function() crumb.onSelect(value) end)
                  end,
               })
            end
            return entries
         end
      end

      NavBar_AddButton(bar, {
         id       = crumb.id,
         name     = crumb.name,
         OnClick  = function() UI:Navigate(crumb.onClick or Noop) end,
         listFunc = listFunc,
      })
   end
end

--- The tracker tabs share the progress bar and list. The Options tab
--- replaces them with its own view; the breadcrumbs stay on every tab.
function UI:ShowTrackerControls(show)
   local f = self.frame
   f.ProgressBar:SetShown(show)
   f.SearchBox:SetShown(show)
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
      self.searchProvider = nil
      self:SetNav("Options", nil, {})
      self:RenderOptions()
   elseif tab == UI.TAB_LOREMASTER then
      self:UpdateLoremasterNav()
      self:RenderLoremaster()
   else
      self:UpdateCampaignNav()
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
