--------------------------------------------------------------------
-- Chronicler :: UI/Rows
--
-- Loaded before Templates.xml so the mixin global exists by the time
-- a frame is built from the template.
--------------------------------------------------------------------

local ADDON, ns = ...

local READY     = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NOT_READY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local WAITING   = "Interface\\RaidFrame\\ReadyCheck-Waiting"

ChroniclerQuestRowMixin = {}

function ChroniclerQuestRowMixin:OnLoad()
    self:RegisterForClicks("LeftButtonUp")
end

function ChroniclerQuestRowMixin:Init(data)
    self.data = data
    self.Label:SetText(data.label or "...")

    if data.completed then
        self.Check:SetTexture(READY)
        self.Label:SetTextColor(0.55, 0.85, 0.55)
    elseif data.inLog then
        self.Check:SetTexture(WAITING)
        self.Label:SetTextColor(1.00, 0.82, 0.00)
    else
        self.Check:SetTexture(NOT_READY)
        self.Label:SetTextColor(0.60, 0.60, 0.60)
    end

    local index = data.index or 0
    self.Stripe:SetShown(index % 2 == 0)
    self.Stripe:SetAlpha(0.15)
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

    if data.questID then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to copy the quest ID.", 0.5, 0.5, 0.5)
    end

    GameTooltip:Show()
end

function ChroniclerQuestRowMixin:OnLeave()
    GameTooltip:Hide()
end

function ChroniclerQuestRowMixin:OnClick()
    if self.data and self.data.questID then
        ns.UI:ShowCopyDialog(tostring(self.data.questID))
    end
end
