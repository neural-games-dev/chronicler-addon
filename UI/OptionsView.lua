--------------------------------------------------------------------
-- Chronicler :: UI/OptionsView  (Tab 3)
--
-- The same options as the game's Settings panel, built from
-- ns.OPTIONS (Core/Options.lua). Changes go through ns.SetOption, so
-- the Settings panel and this tab always agree.
--------------------------------------------------------------------

local ADDON, ns = ...
local UI = ns.UI

local CHECK_SIZE     = 26
local LABEL_GAP      = 4     -- space between a checkbox and its label
local DESC_WIDTH     = 600
local DROPDOWN_WIDTH = 180
local ROW_GAP        = 14    -- vertical space between options

--------------------------------------------------------------------
-- Controls. Each builder anchors its control under `anchor`, stores a
-- Sync() that pulls the saved value into the control, and returns the
-- region the next option should hang off plus the x offset that lines
-- the next control up with the left edge.
--------------------------------------------------------------------

local function AddDescription(view, anchorTo, option, gap)
   local desc = view:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
   desc:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, -gap)
   desc:SetWidth(DESC_WIDTH)
   desc:SetJustifyH("LEFT")
   desc:SetTextColor(0.7, 0.7, 0.7)
   desc:SetText(option.tooltip)
   return desc
end

local function BuildCheckbox(view, option, anchor, anchorX)
   local cb = CreateFrame("CheckButton", nil, view, "UICheckButtonTemplate")
   cb:SetSize(CHECK_SIZE, CHECK_SIZE)
   cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", anchorX, -ROW_GAP)

   local label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
   label:SetPoint("LEFT", cb, "RIGHT", LABEL_GAP, 1)
   label:SetText(option.label)

   -- Let a click on the label toggle the box too.
   cb:SetHitRectInsets(0, -(label:GetStringWidth() + 8), 0, 0)

   cb:SetScript("OnClick", function(self)
      local checked = self:GetChecked() and true or false
      PlaySound(checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
         or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
      ns.SetOption(option.key, checked)
   end)

   function cb:Sync()
      self:SetChecked(ns.db[option.key] and true or false)
   end

   -- The description sits under the label, indented past the box.
   local desc = AddDescription(view, label, option, 4)
   return cb, desc, -(CHECK_SIZE + LABEL_GAP)
end

local function BuildChoice(view, option, anchor, anchorX)
   local label = view:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
   label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", anchorX, -ROW_GAP - 6)
   label:SetText(option.label)

   local dd = CreateFrame("DropdownButton", nil, view, "WowStyle1DropdownTemplate")
   dd:SetPoint("LEFT", label, "RIGHT", 12, 0)
   dd:SetWidth(DROPDOWN_WIDTH)

   local function IsSelected(value)
      return ns.db[option.key] == value
   end

   local function SetSelected(value)
      ns.SetOption(option.key, value)
   end

   dd:SetupMenu(function(_, root)
      for _, choice in ipairs(option.choices) do
         root:CreateRadio(choice.text, IsSelected, SetSelected, choice.value)
      end
   end)

   function dd:Sync()
      self:OverrideText(ns.GetChoiceText(option))
   end

   -- The description lines up with the label, clear of the dropdown.
   local desc = AddDescription(view, label, option, 12)
   return dd, desc, 0
end

local BUILDERS = {
   boolean = BuildCheckbox,
   choice  = BuildChoice,
}

--------------------------------------------------------------------
-- Construction (lazy: built the first time the tab is shown)
--------------------------------------------------------------------

function UI:BuildOptionsView()
   local f = self.frame
   if f.OptionsView then return f.OptionsView end

   local view = CreateFrame("Frame", nil, f.Inset)
   view:SetPoint("TOPLEFT", f.Inset, "TOPLEFT", 16, -16)
   view:SetPoint("BOTTOMRIGHT", f.Inset, "BOTTOMRIGHT", -16, 16)
   view:Hide()

   local title = view:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
   title:SetPoint("TOPLEFT")
   title:SetText("Options")

   local hint = view:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
   hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
   hint:SetText("Also available in Options > AddOns > Chronicler.")

   view.Controls = {}
   local anchor, anchorX = hint, 0

   for _, option in ipairs(ns.OPTIONS) do
      local build = BUILDERS[option.type or "boolean"]
      local control
      control, anchor, anchorX = build(view, option, anchor, anchorX)
      table.insert(view.Controls, control)
   end

   f.OptionsView = view
   return view
end

--------------------------------------------------------------------
-- Render: sync every control with the saved values
--------------------------------------------------------------------

function UI:RenderOptions()
   local view = self:BuildOptionsView()
   for _, control in ipairs(view.Controls) do
      control:Sync()
   end
end
