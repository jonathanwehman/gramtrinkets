-- Gram Trinkets: /gt settings, laid out like EllesmereUI's options:
-- grey section titles, two columns of rows, dropdowns, sliders with a number box,
-- pill toggles, color squares, and a ⋮ button that pops out extra settings.
local _, ns = ...

local ACCENT, TEXT, MUTED = ns.ACCENT, ns.TEXT, ns.MUTED
local WIN_BG   = { 0.075, 0.078, 0.086 }
local ROW_BG   = { 0.115, 0.118, 0.128 }
local BOX_BG   = { 0.085, 0.088, 0.096 }
local BOX_EDGE = { 0.26, 0.27, 0.29 }
local LINE     = { 1, 1, 1 }
local CIRCLE = "Interface\\AddOns\\GramTrinkets\\Media\\circle"
local PILL = "Interface\\AddOns\\GramTrinkets\\Media\\pill"

-- let round art scale smoothly instead of snapping to whole pixels
local function Smooth(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

local panel, content
local refreshers = {}
local openPopup -- the one dropdown list or ⋮ popover that's open

local function CloseOpen()
    if openPopup then openPopup:Hide(); openPopup = nil end
end

local function Watch(w) refreshers[#refreshers + 1] = w; return w end

local function Box(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    ns.Fill(f, BOX_BG, 1)
    ns.Border(f, BOX_EDGE, 1)
    return f
end

local function Round(parent, size, col, layer)
    local t = parent:CreateTexture(nil, layer or "OVERLAY")
    t:SetTexture(CIRCLE, "CLAMP", "CLAMP", "TRILINEAR")
    t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
    t:SetSize(size, size)
    return Smooth(t)
end

-- little chevron made of two rotated bars
local function Chevron(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(12, 8)
    for i, rot in ipairs({ -0.785, 0.785 }) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.FLAT)
        t:SetVertexColor(0.75, 0.75, 0.78, 1)
        t:SetSize(7, 1.5)
        t:SetPoint("CENTER", i == 1 and -2.4 or 2.4, 0)
        if t.SetRotation then t:SetRotation(rot) end
    end
    return f
end

-------------------------------------------------------------------------------
-- controls
-------------------------------------------------------------------------------
local function Toggle(parent, get, set)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(36, 18)
    local track = f:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(PILL, "CLAMP", "CLAMP", "TRILINEAR")
    track:SetAllPoints()
    Smooth(track)
    local knob = Round(f, 14, { 0.96, 0.96, 0.98 }, "OVERLAY")
    function f:Refresh()
        self.on = get() and true or false
        local c = self.on and ACCENT or { 0.32, 0.32, 0.35 }
        track:SetVertexColor(c[1], c[2], c[3], 1)
        knob:ClearAllPoints()
        knob:SetPoint(self.on and "RIGHT" or "LEFT", self.on and -2 or 2, 0)
    end
    f:SetScript("OnClick", function(self) set(not self.on); self:Refresh() end)
    f:Refresh()
    return Watch(f)
end

local function Slider(parent, min, max, step, get, set, width)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize((width or 160) + 50, 26)
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("LEFT"); s:SetWidth(width or 160); s:SetHeight(16)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = ns.Tex(s, "BACKGROUND", { 0.30, 0.31, 0.33 })
    track:SetHeight(2); track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(CIRCLE, "CLAMP", "CLAMP", "TRILINEAR")
    thumb:SetVertexColor(0.97, 0.97, 0.99)
    thumb:SetSize(14, 14)
    Smooth(thumb)
    s:SetThumbTexture(thumb)

    local box = Box(f, 38, 24)
    box:SetPoint("RIGHT")
    local eb = CreateFrame("EditBox", nil, box)
    eb:SetAllPoints()
    eb:SetAutoFocus(false)
    eb:SetJustifyH("CENTER")
    eb:SetFont(ns.Font(), 12, "")
    eb:SetTextColor(TEXT[1], TEXT[2], TEXT[3])

    local busy = false
    local function Fmt(v)
        if step < 1 then return ("%.2f"):format(v) end
        return tostring(math.floor(v + 0.5))
    end
    local function Snap(v)
        v = math.floor(v / step + 0.5) * step
        return math.min(max, math.max(min, v))
    end
    function f:Refresh()
        busy = true
        local v = get()
        s:SetValue(v)
        eb:SetText(Fmt(v))
        busy = false
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        eb:SetText(Fmt(v))
        if not busy then set(v) end
    end)
    eb:SetScript("OnEnterPressed", function(self)
        local v = tonumber(self:GetText())
        if v then s:SetValue(Snap(v)) end
        self:ClearFocus()
    end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Refresh() end)
    f:Refresh()
    return Watch(f)
end

local function Dropdown(parent, choices, get, set, width)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(width or 160, 26)
    ns.Fill(f, BOX_BG, 1)
    ns.Border(f, BOX_EDGE, 1)
    f.text = ns.Label(f, 12, TEXT, "")
    f.text:SetPoint("LEFT", 10, 0)
    local chev = Chevron(f)
    chev:SetPoint("RIGHT", -10, 0)
    function f:Refresh()
        local cur = get()
        for _, c in ipairs(choices) do if c[1] == cur then self.text:SetText(c[2]) end end
    end
    f:SetScript("OnEnter", function(self) self:SetBorderColor(0.45, 0.45, 0.48, 1) end)
    f:SetScript("OnLeave", function(self) self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1) end)
    f:SetScript("OnClick", function(self)
        if openPopup and openPopup.owner == self then CloseOpen(); return end
        CloseOpen()
        local list = CreateFrame("Frame", nil, self)
        list:SetFrameStrata("FULLSCREEN_DIALOG")
        list.owner = self
        ns.Fill(list, BOX_BG, 1)
        ns.Border(list, BOX_EDGE, 1)
        list:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
        list:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2)
        list:SetHeight(#choices * 24 + 4)
        for i, c in ipairs(choices) do
            local b = CreateFrame("Button", nil, list)
            b:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 24)
            b:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * 24)
            b:SetHeight(24)
            local hl = ns.Tex(b, "HIGHLIGHT", ACCENT, 0.25); hl:SetAllPoints()
            local l = ns.Label(b, 12, c[1] == get() and ACCENT or TEXT, c[2])
            l:SetPoint("LEFT", 8, 0)
            b:SetScript("OnClick", function() set(c[1]); CloseOpen(); self:Refresh() end)
        end
        openPopup = list
        list:Show()
    end)
    f:Refresh()
    return Watch(f)
end

local function Swatch(parent, key, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.color = ns.Fill(b, { 1, 1, 1 })
    ns.Border(b, { 0, 0, 0 }, 1)
    local hl = ns.Tex(b, "HIGHLIGHT", { 1, 1, 1 }, 0.15); hl:SetAllPoints()
    function b:Refresh()
        local c = ns.Get(key)
        self.color:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnEnter", function(self)
        if label then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(label); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local c = ns.Get(key)
        local old = { c[1], c[2], c[3], c[4] }
        local hasAlpha = key == "bgColor"
        local function apply()
            local r, g, bl = ColorPickerFrame:GetColorRGB()
            local a = old[4] or 1
            if hasAlpha and ColorPickerFrame.GetColorAlpha then a = ColorPickerFrame:GetColorAlpha() end
            ns.Set(key, { r, g, bl, a }); self:Refresh()
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = c[1], g = c[2], b = c[3], opacity = c[4] or 1, hasOpacity = hasAlpha,
                swatchFunc = apply, opacityFunc = apply,
                cancelFunc = function() ns.Set(key, old); self:Refresh() end,
            })
        end
    end)
    b:Refresh()
    return Watch(b)
end

-- ⋮ button: opens a small box of extra settings under it
local function Dots(parent, title, build)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(10, 20)
    for i = 1, 3 do
        local d = Round(b, 3, { 0.70, 0.70, 0.73 }, "OVERLAY")
        d:ClearAllPoints(); d:SetPoint("CENTER", 0, (2 - i) * 5)
    end
    b:SetScript("OnClick", function(self)
        if openPopup and openPopup.owner == self then CloseOpen(); return end
        CloseOpen()
        local p = CreateFrame("Frame", nil, self)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        p.owner = self
        ns.Fill(p, WIN_BG, 0.98)
        ns.Border(p, BOX_EDGE, 1)
        p:SetPoint("TOP", self, "BOTTOM", 0, -6)
        local t = ns.Label(p, 12, TEXT, title)
        t:SetPoint("TOP", 0, -10)
        local h = build(p)
        p:SetSize(300, 34 + h)
        openPopup = p
        p:Show()
    end)
    return b
end

-------------------------------------------------------------------------------
-- layout helpers
-------------------------------------------------------------------------------
local COL_W, ROW_H = 385, 44
local y

local function Section(text)
    local s = ns.Label(content, 11, MUTED, text:upper())
    s:SetPoint("TOPLEFT", 4, y)
    y = y - 20
    local bg = ns.Tex(content, "BACKGROUND", ROW_BG, 0.85)
    bg:SetPoint("TOPLEFT", 0, y)
    bg:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    return bg
end

local function EndSection(bg, rows)
    bg:SetHeight(rows * ROW_H + 8)
    local div = ns.Tex(content, "BORDER", LINE, 0.07)
    div:SetWidth(1)
    div:SetPoint("TOP", bg, "TOP", 0, -6)
    div:SetPoint("BOTTOM", bg, "BOTTOM", 0, 6)
    y = y - rows * ROW_H - 8 - 22
end

-- one cell: label on the left, controls lined up to the right
local function Cell(row, col, label, sub, controls)
    local x = col == 1 and 0 or (COL_W + 12)
    local top = y - 4 - (row - 1) * ROW_H
    local l = ns.Label(content, 13, TEXT, label)
    l:SetPoint("LEFT", content, "TOPLEFT", x + 18, top - ROW_H / 2)
    if sub then
        local sl = ns.Label(content, 10, MUTED, sub)
        sl:SetPoint("LEFT", l, "RIGHT", 6, -1)
    end
    local right = x + COL_W - 14
    for i = #controls, 1, -1 do
        local c = controls[i]
        c:SetPoint("RIGHT", content, "TOPLEFT", right, top - ROW_H / 2)
        right = right - c:GetWidth() - 10
    end
end

-------------------------------------------------------------------------------
-- the window
-------------------------------------------------------------------------------
local function Build()
    local f = CreateFrame("Frame", "GramTrinketsPanel", UIParent)
    f:SetSize(820, 600)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ns.Fill(f, WIN_BG, 0.97)
    ns.Border(f, { 0, 0, 0 }, 1)
    tinsert(UISpecialFrames, "GramTrinketsPanel")
    f:SetScript("OnHide", CloseOpen)

    -- header: logo, name, version, close
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(52)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\GramTrinkets\\Media\\icon")
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 16, 0)
    local title = ns.Label(head, 20, TEXT, "|cffff4fa3Gram|r Trinkets")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local ver = ns.Label(head, 11, MUTED, "v" .. ns.version)
    ver:SetPoint("LEFT", title, "RIGHT", 8, -2)
    local close = CreateFrame("Button", nil, head)
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", -14, 0)
    for _, rot in ipairs({ 0.785, -0.785 }) do
        local t = close:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.FLAT); t:SetVertexColor(0.75, 0.75, 0.78); t:SetSize(14, 1.5); t:SetPoint("CENTER")
        if t.SetRotation then t:SetRotation(rot) end
    end
    close:SetScript("OnClick", function() f:Hide() end)
    local cow = ns.CowCredit(head, title, 11)
    cow:SetPoint("RIGHT", close, "LEFT", -14, 0)
    local hline = ns.Tex(head, "ARTWORK", LINE, 0.06)
    hline:SetHeight(1); hline:SetPoint("BOTTOMLEFT", 12, 0); hline:SetPoint("BOTTOMRIGHT", -12, 0)

    -- scroll area
    local sf = CreateFrame("ScrollFrame", nil, f)
    sf:SetPoint("TOPLEFT", 12, -62)
    sf:SetPoint("BOTTOMRIGHT", -12, 56)
    content = CreateFrame("Frame", nil, sf)
    content:SetSize(COL_W * 2 + 12, 10)
    sf:SetScrollChild(content)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, d)
        CloseOpen()
        local maxS = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(maxS, math.max(0, self:GetVerticalScroll() - d * 40)))
    end)

    local function Num(k, lo, hi, step, w) return Slider(content, lo, hi, step or 1, function() return ns.Get(k) end, function(v) ns.Set(k, v) end, w) end
    local function Bool(k) return Toggle(content, function() return ns.Get(k) end, function(v) ns.Set(k, v) end) end
    local function Pick(k, choices, w) return Dropdown(content, choices, function() return ns.Get(k) end, function(v) ns.Set(k, v) end, w) end

    y = -4
    -- BAR LAYOUT ------------------------------------------------------------
    local bg = Section("Bar Layout")
    Cell(1, 1, "Visibility", nil, { Pick("visibility", { { "ALWAYS", "Always" }, { "COMBAT", "In Combat" }, { "NOCOMBAT", "Out of Combat" } }, 160) })
    Cell(1, 2, "Bar Opacity", nil, { Num("opacity", 0, 100, 1, 130) })
    Cell(2, 1, "Bar Background", nil, { Swatch(content, "bgColor", "Background color"), Bool("bgOn") })
    Cell(2, 2, "Vertical Orientation", nil, { Bool("vertical") })
    Cell(3, 1, "Swap Trinket Order", nil, { Bool("reverse") })
    Cell(3, 2, "Sit on Player Frame", nil, { Toggle(content, function() return ns.Get("attach") end, function(v)
        ns.Set("attach", v); if v and ns.Lock then ns.Lock() end
    end) })
    Cell(4, 1, "Nudge Left / Right", nil, { Num("offsetX", -200, 200, 1, 130) })
    Cell(4, 2, "Nudge Up / Down", nil, { Num("offsetY", -100, 200, 1, 130) })
    EndSection(bg, 4)

    -- ICON DISPLAY ----------------------------------------------------------
    bg = Section("Icon Display")
    local sizeDots = Dots(content, "Icon Size", function(p)
        local w = Slider(p, 16, 64, 1, function() return ns.Get("width") end, function(v) ns.Set("width", v) end, 150)
        local h = Slider(p, 16, 64, 1, function() return ns.Get("height") end, function(v) ns.Set("height", v) end, 150)
        local lw = ns.Label(p, 12, TEXT, "Width"); lw:SetPoint("TOPLEFT", 14, -40)
        local lh = ns.Label(p, 12, TEXT, "Height"); lh:SetPoint("TOPLEFT", 14, -74)
        w:SetPoint("TOPRIGHT", -12, -34); h:SetPoint("TOPRIGHT", -12, -68)
        return 70
    end)
    Cell(1, 1, "Icon Size", nil, { sizeDots, Slider(content, 16, 64, 1, function() return ns.Get("width") end, function(v)
        ns.db.height = v; ns.Set("width", v)
    end, 130) })
    Cell(1, 2, "Icon Spacing", nil, { Num("spacing", 0, 12, 1, 130) })
    Cell(2, 1, "Border Style", nil, { Pick("borderStyle", { { "SOLID", "Solid" }, { "NONE", "None" } }, 160) })
    Cell(2, 2, "Border Size", nil, { Swatch(content, "borderColor", "Border color"), Num("border", 0, 4, 1, 100) })
    local cropDots = Dots(content, "Custom Icon Shape", function(p)
        local s = Slider(p, 0, 45, 1, function() return ns.Get("crop") end, function(v) ns.Set("crop", v) end, 150)
        local l = ns.Label(p, 12, TEXT, "Adjust Crop"); l:SetPoint("TOPLEFT", 14, -40)
        s:SetPoint("TOPRIGHT", -12, -34)
        return 36
    end)
    Cell(3, 1, "Custom Icon Shape", nil, { cropDots, Pick("shape", { { "SQUARE", "Square" }, { "CROPPED", "Cropped" } }, 160) })
    Cell(3, 2, "Icon Zoom", nil, { Num("zoom", 0, 0.3, 0.01, 130) })
    Cell(4, 1, "Duration Size", nil, { Swatch(content, "durColor", "Timer color"), Num("fontSize", 8, 24, 1, 100) })
    Cell(4, 2, "Show Duration", nil, { Bool("showDur") })
    Cell(5, 1, "Match EllesmereUI", "(borders)", { Bool("matchEUI") })
    Cell(5, 2, "Font", nil, { Pick("font", { { "Expressway", "Expressway" }, { "ArialNarrow", "Arial Narrow" }, { "Friz", "Friz Quadrata" } }, 160) })
    EndSection(bg, 5)

    -- PROCS & SWAPPING ------------------------------------------------------
    bg = Section("Procs & Swapping")
    Cell(1, 1, "Proc Glow", nil, { Swatch(content, "procColor", "Glow color"), Bool("procGlow") })
    Cell(1, 2, "Swap Menu Opens", nil, { Pick("swapMode", { { "RIGHT", "Right-click" }, { "HOVER", "Mouse over" } }, 130) })
    Cell(2, 1, "Swap Menu Grows", nil, { Pick("growth", { { "UP", "Up" }, { "DOWN", "Down" }, { "LEFT", "Left" }, { "RIGHT", "Right" } }, 160) })
    Cell(2, 2, "Shared Profile", "(all characters)", { Toggle(content, function() return GramTrinketsCharDB.useShared end, function(v)
        GramTrinketsCharDB.useShared = v
        ns.ApplyProfile(); ns.Refresh(); ns.RefreshOptions()
    end) })
    EndSection(bg, 2)

    content:SetHeight(-y + 4)

    -- bottom buttons
    local function Btn(text, w, onClick)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(w, 28)
        ns.Fill(b, BOX_BG, 1)
        ns.Border(b, BOX_EDGE, 1)
        b.text = ns.Label(b, 12, TEXT, text); b.text:SetPoint("CENTER")
        b:SetScript("OnEnter", function(self) self:SetBorderColor(ACCENT[1], ACCENT[2], ACCENT[3], 1) end)
        b:SetScript("OnLeave", function(self) self:SetBorderColor(BOX_EDGE[1], BOX_EDGE[2], BOX_EDGE[3], 1) end)
        b:SetScript("OnClick", onClick)
        return b
    end
    f.unlock = Btn("Unlock & Move", 140, function() if ns.unlocked then ns.Lock() else ns.Unlock() end end)
    f.unlock:SetPoint("BOTTOMLEFT", 16, 16)
    f.test = Btn("Test Mode", 120, function() ns.ToggleTest() end)
    f.test:SetPoint("LEFT", f.unlock, "RIGHT", 8, 0)
    local sets = Btn("Trinket Sets", 120, function() ns.ToggleSetsMenu(f.setsBtn) end)
    sets:SetPoint("LEFT", f.test, "RIGHT", 8, 0)
    f.setsBtn = sets
    local reset = Btn("Reset", 90, function() ns.Reset(); ns.RefreshOptions() end)
    reset:SetPoint("LEFT", sets, "RIGHT", 8, 0)
    local hint = ns.Label(f, 11, MUTED, "Right-click: swap   ·   Shift + right-click: sets")
    hint:SetPoint("BOTTOMRIGHT", -18, 24)

    panel = f
end

function ns.RefreshOptions()
    if not panel then return end
    for _, w in ipairs(refreshers) do if w.Refresh then w:Refresh() end end
    panel.unlock.text:SetText(ns.unlocked and "Lock" or "Unlock & Move")
    panel.test.text:SetText(ns.IsTesting and ns.IsTesting() and "Stop Test" or "Test Mode")
end

function ns.OpenOptions()
    if not panel then Build() end
    if panel:IsShown() then panel:Hide() return end
    ns.RefreshOptions()
    panel:Show()
end
