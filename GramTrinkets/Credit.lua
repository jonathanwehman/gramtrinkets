-- Gram addons: "Influenced by CowClassic" line for the settings menus.
-- Click it: a small box pops up with his Twitch link selected, ready for Ctrl+C
-- (the game doesn't let addons open web pages).
local _, ns = ...

local URL = "https://www.twitch.tv/cowclassic"
local ACCENT = { 1, 0.31, 0.64 }
local MUTED = { 0.62, 0.62, 0.66 }

local function Edges(f, r, g, b)
    for i = 1, 4 do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(r, g, b, 1)
        if i == 1 then t:SetPoint("TOPLEFT"); t:SetPoint("TOPRIGHT"); t:SetHeight(1)
        elseif i == 2 then t:SetPoint("BOTTOMLEFT"); t:SetPoint("BOTTOMRIGHT"); t:SetHeight(1)
        elseif i == 3 then t:SetPoint("TOPLEFT"); t:SetPoint("BOTTOMLEFT"); t:SetWidth(1)
        else t:SetPoint("TOPRIGHT"); t:SetPoint("BOTTOMRIGHT"); t:SetWidth(1) end
    end
end

local function Popup(font)
    local f = _G.GramCowLink   -- shared by every Gram addon: first one makes it
    if not f then
        f = CreateFrame("Frame", "GramCowLink", UIParent)
        f:SetSize(380, 100)
        f:SetPoint("CENTER", 0, 140)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.075, 0.078, 0.086, 0.97)
        Edges(f, 0, 0, 0)
        local line = f:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        line:SetPoint("TOPLEFT", 1, -1); line:SetPoint("TOPRIGHT", -1, -1); line:SetHeight(2)

        f.title = f:CreateFontString(nil, "OVERLAY")
        f.title:SetPoint("TOPLEFT", 16, -14)
        f.hint = f:CreateFontString(nil, "OVERLAY")
        f.hint:SetPoint("BOTTOMLEFT", 16, 12)

        local box = CreateFrame("Frame", nil, f)
        box:SetPoint("TOPLEFT", 14, -36)
        box:SetPoint("TOPRIGHT", -14, -36)
        box:SetHeight(26)
        local bbg = box:CreateTexture(nil, "BACKGROUND")
        bbg:SetAllPoints()
        bbg:SetColorTexture(0.085, 0.088, 0.096, 1)
        Edges(box, 0.26, 0.27, 0.29)

        local eb = CreateFrame("EditBox", nil, box)
        eb:SetPoint("TOPLEFT", 8, 0)
        eb:SetPoint("BOTTOMRIGHT", -8, 0)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnEnterPressed", function() f:Hide() end)
        -- keep the link as-is and selected, whatever gets typed
        eb:SetScript("OnTextChanged", function(self, user)
            if user then self:SetText(URL); self:HighlightText() end
        end)
        eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        eb:SetScript("OnMouseUp", function(self) self:HighlightText() end)
        f.eb = eb

        local close = CreateFrame("Button", nil, f)
        close:SetSize(22, 22)
        close:SetPoint("TOPRIGHT", -8, -8)
        close.t = close:CreateFontString(nil, "OVERLAY")
        close.t:SetPoint("CENTER")
        close:SetScript("OnClick", function() f:Hide() end)
        f.close = close

        tinsert(UISpecialFrames, "GramCowLink")   -- Escape closes it
    end
    font = font or "Fonts\\ARIALN.TTF"
    f.title:SetFont(font, 14, "")
    f.title:SetText("|cffff4fa3CowClassic|r on Twitch")
    f.hint:SetFont(font, 11, "")
    f.hint:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    f.hint:SetText("Press Ctrl+C to copy, then paste it in your browser.")
    f.eb:SetFont(font, 13, "")
    f.eb:SetTextColor(1, 1, 1)
    f.close.t:SetFont(font, 15, "")
    f.close.t:SetTextColor(MUTED[1], MUTED[2], MUTED[3])
    f.close.t:SetText("x")
    f:Show()
    f.eb:SetText(URL)
    f.eb:SetFocus()
    f.eb:HighlightText()
end

-- the line itself. fontFrom: any font string in your menu, so the credit uses the same font.
function ns.CowCredit(parent, fontFrom, size)
    local font = fontFrom and fontFrom.GetFont and fontFrom:GetFont() or "Fonts\\ARIALN.TTF"
    size = size or 11
    local b = CreateFrame("Button", nil, parent)
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font, size, "")
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    fs:SetPoint("CENTER")
    local function Paint(hot)
        local c = hot and "|cffffffff" or "|cff9e9ea8"
        fs:SetText(c .. "Influenced by|r |cffff4fa3CowClassic|r" .. c .. "  ·  twitch.tv/cowclassic|r")
    end
    Paint(false)
    local w = fs:GetStringWidth() or 0
    if w < 20 then w = size * 22 end   -- font not measured yet: rough width
    b:SetSize(w + 8, size + 8)
    b:SetScript("OnEnter", function(self)
        Paint(true)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("CowClassic", ACCENT[1], ACCENT[2], ACCENT[3])
        GameTooltip:AddLine("Click to get his Twitch link.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() Paint(false); GameTooltip:Hide() end)
    b:SetScript("OnClick", function() Popup(font) end)
    b.label = fs
    return b
end
