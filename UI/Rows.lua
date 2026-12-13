--------------------------------------------------------------------
-- Chronicler :: UI/Rows
--
-- Loaded before Templates.xml so the mixin globals exist by the time
-- a frame is built from the templates.
--------------------------------------------------------------------

local ADDON, ns = ...

local READY     = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NOT_READY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local WAITING   = "Interface\\RaidFrame\\ReadyCheck-Waiting"

local PLUS  = { up = "Interface\\Buttons\\UI-PlusButton-Up",  down = "Interface\\Buttons\\UI-PlusButton-Down" }
local MINUS = { up = "Interface\\Buttons\\UI-MinusButton-Up", down = "Interface\\Buttons\\UI-MinusButton-Down" }

-- Row text colours. Completed is a muted green, everything else white;
-- the check / X / waiting icon carries the rest of the state. Header
-- rows colour their "n / n" count the same way.
local DONE_COLOR = { 0.45, 0.68, 0.45 }
local TODO_COLOR = { 1.00, 1.00, 1.00 }

--------------------------------------------------------------------
-- Row font: GameFontHighlightSmall, 1 pt larger. Created here, before
-- Templates.xml loads, so the row template can inherit it by name.
--------------------------------------------------------------------

local rowFont = CreateFont("ChroniclerRowFont")
rowFont:CopyFontObject(GameFontHighlightSmall)
do
   local path, size, flags = rowFont:GetFont()
   if path and size then
      rowFont:SetFont(path, size + 1, flags or "")
   end
end

--------------------------------------------------------------------
-- Quest / summary rows
--------------------------------------------------------------------

ChroniclerQuestRowMixin = {}

function ChroniclerQuestRowMixin:OnLoad()
   self:RegisterForClicks("LeftButtonUp")
end

function ChroniclerQuestRowMixin:Init(data)
   self.data = data
   self.Label:SetText(data.label or "...")
   self.Note:SetText(data.note or "")

   if data.completed then
      self.Check:SetTexture(READY)
   elseif data.inLog then
      self.Check:SetTexture(WAITING)
   else
      self.Check:SetTexture(NOT_READY)
   end
   self.Label:SetTextColor(unpack(data.completed and DONE_COLOR or TODO_COLOR))

   -- stripeIndex is set by UI:ApplySections so stripes alternate within
   -- whatever is visible (including filtered search results).
   local index = data.stripeIndex or data.index or 0
   self.Stripe:SetShown(index % 2 == 0)
   self.Stripe:SetAlpha(0.15)
end

--- Quest rows copy their quest ID on click, but only in dev mode.
local function CanCopy(data)
   return data.questID ~= nil and ns.IsDevMode()
end

function ChroniclerQuestRowMixin:OnEnter()
   local data = self.data
   if not data then return end

   GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
   GameTooltip:SetText(data.label or "", 1, 1, 1, 1, true)

   if data.questID then
      GameTooltip:AddLine(("Quest ID: %d"):format(data.questID), 0.6, 0.6, 0.6)
   end

   if data.completed then
      GameTooltip:AddLine("Completed", 0.2, 1, 0.2)
   elseif data.inLog then
      GameTooltip:AddLine("In your quest log", 1, 0.82, 0)
   else
      GameTooltip:AddLine("Not completed", 1, 0.3, 0.3)
   end

   if data.onClick then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Click to open.", 0.5, 0.5, 0.5)
   elseif CanCopy(data) then
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Click to copy the quest ID.", 0.5, 0.5, 0.5)
   end

   GameTooltip:Show()
end

function ChroniclerQuestRowMixin:OnLeave()
   GameTooltip:Hide()
end

--- Rows that lead somewhere (a campaign, a Loremaster meta) carry an
--- onClick; quest rows copy their quest ID in dev mode.
function ChroniclerQuestRowMixin:OnClick()
   local data = self.data
   if not data then return end

   if data.onClick then
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
      data.onClick()
   elseif CanCopy(data) then
      ns.UI:ShowCopyDialog(tostring(data.questID))
   end
end

--------------------------------------------------------------------
-- Section header rows
--
-- The +/- Toggle collapses or expands the rows under the header; it is
-- hidden when there are none. Clicking the header body opens it when
-- it leads somewhere (onClick), otherwise it toggles too. Sections
-- start collapsed; see UI:SetList / UI:ToggleSection in MainFrame.lua.
--------------------------------------------------------------------

ChroniclerHeaderRowMixin = {}

function ChroniclerHeaderRowMixin:OnLoad()
   self:RegisterForClicks("LeftButtonUp")
   self.Toggle:SetScript("OnClick", function()
      self:ToggleSection()
   end)
end

function ChroniclerHeaderRowMixin:Init(data)
   self.Label:SetText(data.label or "")
   self.Count:SetText(data.count or "")
   self.Count:SetTextColor(unpack(data.completed and DONE_COLOR or TODO_COLOR))
   self.onClick = data.onClick
   self.sectionKey = data.sectionKey

   local hasChildren = (data.childCount or 0) > 0
   self.hasChildren = hasChildren
   self.Toggle:SetShown(hasChildren)

   local textures = data.expanded and MINUS or PLUS
   self.Toggle:SetNormalTexture(textures.up)
   self.Toggle:SetPushedTexture(textures.down)

   self:EnableMouse(data.onClick ~= nil or hasChildren)
end

function ChroniclerHeaderRowMixin:ToggleSection()
   if not self.hasChildren then return end
   PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
   ns.UI:ToggleSection(self.sectionKey)
end

function ChroniclerHeaderRowMixin:OnClick()
   if self.onClick then
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
      self.onClick()
   else
      self:ToggleSection()
   end
end
