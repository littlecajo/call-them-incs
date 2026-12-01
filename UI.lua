local _, ns = ...

local UI = {}
ns.UI = UI

local Core = ns.Core

local BUTTON_DEFS = {
    { label = "1", value = "1" },
    { label = "2", value = "2" },
    { label = "3", value = "3" },
    { label = "4", value = "4" },
    { label = "5", value = "5" },
    { label = "+", value = "5+" },
}

local COLORS = {
    bg         = { 0.07, 0.08, 0.10, 0.92 },
    border     = { 0.25, 0.28, 0.34, 1.00 },
    btnBg      = { 0.14, 0.16, 0.21, 0.95 },
    btnHover   = { 0.24, 0.29, 0.37, 1.00 },
    btnPress   = { 0.18, 0.45, 0.65, 1.00 },
    incText    = { 0.95, 0.35, 0.35, 1.00 },
    btnText    = { 0.95, 0.96, 0.98, 1.00 },
    capBg      = { 0.16, 0.28, 0.20, 0.95 },
    capHover   = { 0.22, 0.42, 0.28, 1.00 },
    capText    = { 0.65, 0.95, 0.72, 1.00 },
}

local BAR_PADDING = 4
local BTN_SIZE = 24
local BTN_GAP = 3
local INC_WIDTH = 30
local CAP_WIDTH = 34

local mainFrame
local capButton

-- Pure texture-based 1px flat UI (works on all WoW clients without BackdropTemplate)
local function ApplyFlatStyle(frame, bgColor, borderColor)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetColorTexture(unpack(bgColor))
    frame._flatBg = bg

    local top = frame:CreateTexture(nil, "BORDER")
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    top:SetColorTexture(unpack(borderColor))

    local bottom = frame:CreateTexture(nil, "BORDER")
    bottom:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    bottom:SetColorTexture(unpack(borderColor))

    local left = frame:CreateTexture(nil, "BORDER")
    left:SetWidth(1)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    left:SetColorTexture(unpack(borderColor))

    local right = frame:CreateTexture(nil, "BORDER")
    right:SetWidth(1)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    right:SetColorTexture(unpack(borderColor))
end

local function CreateFlatButton(parent, width, height, text, bgColor, hoverColor, textColor, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, height)
    ApplyFlatStyle(btn, bgColor, COLORS.border)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(text)
    fs:SetTextColor(unpack(textColor))
    btn.label = fs

    btn:SetScript("OnEnter", function(self)
        self._flatBg:SetColorTexture(unpack(hoverColor))
    end)
    btn:SetScript("OnLeave", function(self)
        self._flatBg:SetColorTexture(unpack(bgColor))
    end)
    btn:SetScript("OnMouseDown", function(self)
        self._flatBg:SetColorTexture(unpack(COLORS.btnPress))
    end)
    btn:SetScript("OnMouseUp", function(self)
        local color = self:IsMouseOver() and hoverColor or bgColor
        self._flatBg:SetColorTexture(unpack(color))
    end)
    btn:SetScript("OnClick", onClick)

    return btn
end

local function UpdateFrameWidth()
    if not mainFrame then
        return
    end
    local count = #BUTTON_DEFS
    local width = BAR_PADDING * 2 + INC_WIDTH + BTN_GAP + (count * BTN_SIZE) + ((count - 1) * BTN_GAP)
    if CallThemIncsDB and CallThemIncsDB.devMode then
        width = width + BTN_GAP + CAP_WIDTH
        capButton:Show()
    else
        capButton:Hide()
    end
    mainFrame:SetSize(width, BTN_SIZE + BAR_PADDING * 2)
end

function UI.IsCreated()
    return mainFrame ~= nil
end

function UI.GetDebugState()
    if not mainFrame then
        return "frame=nil"
    end
    local w, h = mainFrame:GetSize()
    return string.format("shown=%s visible=%s size=%.0fx%.0f scale=%.2f",
        tostring(mainFrame:IsShown()),
        tostring(mainFrame:IsVisible()),
        w or 0, h or 0,
        mainFrame:GetScale() or 1)
end

function UI.ApplySettings()
    if not mainFrame or not CallThemIncsDB then
        return
    end
    mainFrame:ClearAllPoints()
    mainFrame:SetPoint(
        CallThemIncsDB.point or "CENTER",
        UIParent,
        CallThemIncsDB.relativePoint or "CENTER",
        CallThemIncsDB.x or 0,
        CallThemIncsDB.y or -180
    )
    mainFrame:SetScale(CallThemIncsDB.scale or 1.0)
    UpdateFrameWidth()
end

function UI.RefreshVisibility()
    if not mainFrame then
        return
    end
    if Core.activeBG or Core.testMode then
        mainFrame:Show()
    else
        mainFrame:Hide()
    end
end

function UI.Create()
    if mainFrame then
        return
    end

    mainFrame = CreateFrame("Frame", "CallThemIncsFrame", UIParent)
    mainFrame:SetFrameStrata("HIGH")
    mainFrame:SetClampedToScreen(true)
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    ApplyFlatStyle(mainFrame, COLORS.bg, COLORS.border)

    mainFrame:SetScript("OnDragStart", function(self)
        if not CallThemIncsDB.locked or IsShiftKeyDown() then
            self:StartMoving()
        end
    end)
    mainFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        CallThemIncsDB.point = point
        CallThemIncsDB.relativePoint = relativePoint
        CallThemIncsDB.x = math.floor(x + 0.5)
        CallThemIncsDB.y = math.floor(y + 0.5)
    end)

    -- Static INC label
    local incLabel = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    incLabel:SetSize(INC_WIDTH, BTN_SIZE)
    incLabel:SetPoint("LEFT", mainFrame, "LEFT", BAR_PADDING, 0)
    incLabel:SetJustifyH("CENTER")
    incLabel:SetJustifyV("MIDDLE")
    incLabel:SetText("INC")
    incLabel:SetTextColor(unpack(COLORS.incText))

    -- Number buttons: 1, 2, 3, 4, 5, +
    local prevAnchor = incLabel
    for _, def in ipairs(BUTTON_DEFS) do
        local btn = CreateFlatButton(
            mainFrame,
            BTN_SIZE,
            BTN_SIZE,
            def.label,
            COLORS.btnBg,
            COLORS.btnHover,
            COLORS.btnText,
            function()
                Core.SendCallout(def.value)
            end
        )
        btn:SetPoint("LEFT", prevAnchor, "RIGHT", BTN_GAP, 0)
        prevAnchor = btn
    end

    -- Dev capture button (hidden unless /cti dev is enabled)
    capButton = CreateFlatButton(
        mainFrame,
        CAP_WIDTH,
        BTN_SIZE,
        "CAP",
        COLORS.capBg,
        COLORS.capHover,
        COLORS.capText,
        function()
            Core.CaptureDevSnapshot("button")
        end
    )
    capButton:SetPoint("LEFT", prevAnchor, "RIGHT", BTN_GAP, 0)

    UI.ApplySettings()
    UI.RefreshVisibility()
end
