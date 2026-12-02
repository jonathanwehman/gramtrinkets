-- Gram Trinkets: /gt settings panel. Flat dark with a pink accent, same widgets as Gram Combat.
local _, ns = ...

local ACCENT, BG, PANEL, TEXT, MUTED = ns.ACCENT, ns.BG, ns.PANEL, ns.TEXT, ns.MUTED
local panel
local refreshers = {}

local function Toggle(parent, get, set)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(32, 16)
    f.track = ns.Fill(f, { 0.27, 0.26, 0.30 })
    ns.Border(f, { 0, 0, 0 }, 1)
    f.knob = ns.Tex(f, "ARTWORK", { 0.97, 0.97, 0.99 })
    f.knob:SetSize(12, 12)
    function f:Refresh()
        self.on = get() and true or false
        self.knob:ClearAllPoints()
        if self.on then
            self.track:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3])
            self.knob:SetPoint("RIGHT", -2, 0)
        else
            self.track:SetVertexColor(0.27, 0.26, 0.30)
            self.knob:SetPoint("LEFT", 2, 0)
        end
    end
    f:SetScript("OnClick", function(self)
        set(not self.on)
        self:Refresh()
        if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    end)
    f:Refresh()
    return f
end

local function Slider(parent, min, max, step, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(170, 18)
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("LEFT"); s:SetPoint("RIGHT", -36, 0)
    s:SetHeight(14)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = ns.Tex(s, "BACKGROUND", { 0.30, 0.29, 0.34 })
    track:SetHeight(3); track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    local fill = ns.Tex(s, "BORDER", ACCENT)
    fill:SetHeight(3); fill:SetPoint("LEFT")
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(ns.FLAT)
    thumb:SetVertexColor(0.95, 0.95, 0.97)
    thumb:SetSize(8, 14)
    s:SetThumbTexture(thumb)
    local val = ns.Label(f, 12, TEXT)
    val:SetPoint("RIGHT", 0, 0)
    local busy = false
    local function Paint(v)
        local w = s:GetWidth()
        if w and w > 0 then fill:SetWidth(math.max(1, (v - min) / (max - min) * w)) end
        val:SetText(tostring(v))
    end
    function f:Refresh()
        busy = true
        local v = get()
        s:SetValue(v)
        Paint(v)
        busy = false
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Paint(v)
        if not busy then set(v) end
    end)
    s:SetScript("OnSizeChanged", function() Paint(math.floor(s:GetValue() / step + 0.5) * step) end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, d)
        s:SetValue(math.min(max, math.max(min, s:GetValue() + d * step)))
    end)
    f:Refresh()
    return f
end

local function Button(parent, text, onClick, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, 22)
    ns.Fill(b, { 0.26, 0.20, 0.32 })
    ns.Border(b, { 0, 0, 0 }, 1)
    b.text = ns.Label(b, 12, TEXT, text)
    b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self) self.fill:SetVertexColor(ACCENT[1] * 0.7, ACCENT[2] * 0.7, ACCENT[3] * 0.7) end)
    b:SetScript("OnLeave", function(self) self.fill:SetVertexColor(0.26, 0.20, 0.32) end)
    b:SetScript("OnClick", function(self) onClick(self) end)
    return b
end

-- click to step through a short list of choices
local function Choice(parent, choices, get, set, width)
    local b = Button(parent, "", function(self)
        local cur, idx = get(), 1
        for i, c in ipairs(choices) do if c[1] == cur then idx = i end end
        idx = idx % #choices + 1
        set(choices[idx][1])
        self:Refresh()
    end, width or 120)
    function b:Refresh()
        local cur = get()
        for _, c in ipairs(choices) do if c[1] == cur then self.text:SetText(c[2]) end end
    end
    b:Refresh()
    return b
end

local function Swatch(parent, key)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(32, 16)
    b.color = ns.Fill(b, { 1, 1, 1 })
    ns.Border(b, { 0, 0, 0 }, 1)
    function b:Refresh()
        local c = ns.Get(key)
        self.color:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnClick", function(self)
        local c = ns.Get(key)
        local old = { c[1], c[2], c[3], c[4] }
        local function apply()
            local r, g, bl = ColorPickerFrame:GetColorRGB()
            ns.Set(key, { r, g, bl, 1 }); self:Refresh()
        end
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = c[1], g = c[2], b = c[3], hasOpacity = false,
                swatchFunc = apply,
                cancelFunc = function() ns.Set(key, old); self:Refresh() end,
            })
        end
    end)
    b:Refresh()
    return b
end

local function Build()
    local f = CreateFrame("Frame", "GramTrinketsPanel", UIParent)
    f:SetSize(560, 500)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ns.Fill(f, BG, 0.97)
    ns.Border(f, { 0, 0, 0 }, 1)
    tinsert(UISpecialFrames, "GramTrinketsPanel")

    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(48)
    ns.Fill(head, PANEL, 1)
    local accent = ns.Tex(head, "ARTWORK", ACCENT, 1)
    accent:SetHeight(2); accent:SetPoint("BOTTOMLEFT"); accent:SetPoint("BOTTOMRIGHT")
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() f:StartMoving() end)
    head:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\GramTrinkets\\Media\\icon")
    logo:SetSize(30, 30)
    logo:SetPoint("LEFT", 12, 0)
    local title = ns.Label(head, 20, TEXT, "|cffff4fa3Gram|r Trinkets")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local ver = ns.Label(head, 11, MUTED, "v" .. ns.version)
    ver:SetPoint("LEFT", title, "RIGHT", 8, -2)
    local close = Button(head, "X", function() f:Hide() end, 28)
    close:SetPoint("RIGHT", -10, 0)

    local y = -64
    local col = 0
    local function Section(text)
        if col == 1 then col = 0; y = y - 30 end
        local s = ns.Label(f, 13, ACCENT, text:upper())
        s:SetPoint("TOPLEFT", 20, y)
        local line = ns.Tex(f, "ARTWORK", { 1, 1, 1 }, 0.08)
        line:SetHeight(1)
        line:SetPoint("LEFT", s, "RIGHT", 10, 0)
        line:SetPoint("RIGHT", f, "RIGHT", -20, 0)
        y = y - 26
    end
    local function Row(label, widget)
        local x = col == 0 and 20 or 290
        local l = ns.Label(f, 12, TEXT, label)
        l:SetPoint("TOPLEFT", x, y)
        widget:SetPoint("TOPLEFT", x + 100, y + 2)
        if widget.Refresh then refreshers[#refreshers + 1] = widget end
        if col == 0 then col = 1 else col = 0; y = y - 30 end
    end
    local function Num(k, lo, hi, step) return Slider(f, lo, hi, step or 1, function() return ns.Get(k) end, function(v) ns.Set(k, v) end) end
    local function Bool(k) return Toggle(f, function() return ns.Get(k) end, function(v) ns.Set(k, v) end) end

    Section("Size")
    Row("Icon Width", Num("width", 16, 64))
    Row("Icon Height", Num("height", 16, 64))
    Row("Spacing", Num("spacing", 0, 12))
    Row("Text Size", Num("fontSize", 8, 24))

    Section("Spot")
    Row("Sit on Player", Toggle(f, function() return ns.Get("attach") end, function(v)
        ns.Set("attach", v)
        if v and ns.Lock then ns.Lock() end
    end))
    Row("Swap Trinkets", Bool("reverse"))
    Row("Nudge Left/Right", Num("offsetX", -200, 200))
    Row("Nudge Up/Down", Num("offsetY", -100, 200))

    Section("Look")
    Row("Match EllesmereUI", Bool("matchEUI"))
    Row("Font", Choice(f, { { "Expressway", "Expressway" }, { "ArialNarrow", "Arial Narrow" }, { "Friz", "Friz Quadrata" } },
        function() return ns.Get("font") end, function(v) ns.Set("font", v) end, 150))
    Row("Border Size", Num("border", 0, 4))
    Row("Border Color", Swatch(f, "borderColor"))
    Row("Proc Glow", Bool("procGlow"))
    Row("Glow Color", Swatch(f, "procColor"))

    Section("Swap Column")
    Row("Opens On", Choice(f, { { "RIGHT", "Right-click" }, { "HOVER", "Mouse over" } },
        function() return ns.Get("swapMode") end, function(v) ns.Set("swapMode", v) end, 150))
    Row("Grows", Choice(f, { { "UP", "Up" }, { "DOWN", "Down" } },
        function() return ns.Get("growth") end, function(v) ns.Set("growth", v) end, 150))
    Row("Only in Combat", Bool("hideOOC"))
    Row("Shared Profile", Toggle(f, function() return GramTrinketsCharDB.useShared end, function(v)
        GramTrinketsCharDB.useShared = v
        ns.ApplyProfile()
        ns.Refresh()
        ns.RefreshOptions()
    end))

    -- bottom buttons
    local unlock = Button(f, "Unlock & Move", function()
        if ns.unlocked then ns.Lock() else ns.Unlock() end
    end, 130)
    unlock:SetPoint("BOTTOMLEFT", 20, 16)
    f.unlock = unlock
    local test = Button(f, "Test Mode", function() ns.ToggleTest() end, 110)
    test:SetPoint("LEFT", unlock, "RIGHT", 8, 0)
    f.test = test
    local reset = Button(f, "Reset", function() ns.Reset(); ns.RefreshOptions() end, 80)
    reset:SetPoint("LEFT", test, "RIGHT", 8, 0)
    local hint = ns.Label(f, 11, MUTED, "Left-click: use  ·  Right-click: swap")
    hint:SetPoint("BOTTOMRIGHT", -20, 21)

    panel = f
end

function ns.RefreshOptions()
    if not panel then return end
    for _, w in ipairs(refreshers) do w:Refresh() end
    panel.unlock.text:SetText(ns.unlocked and "Lock" or "Unlock & Move")
    panel.test.text:SetText(ns.IsTesting and ns.IsTesting() and "Stop Test" or "Test Mode")
end

function ns.OpenOptions()
    if not panel then Build() end
    if panel:IsShown() then panel:Hide() return end
    ns.RefreshOptions()
    panel:Show()
end
