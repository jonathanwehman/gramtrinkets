-- Gram Trinkets: settings, fonts and the shared flat style (same look as Gram Frames / Gram Combat).
local ADDON, ns = ...
ns.version = "1.2.0"

ns.FLAT = "Interface\\Buttons\\WHITE8X8"
ns.ACCENT = { 1, 0.31, 0.64 }        -- ff4fa3
ns.BG = { 0.11, 0.11, 0.12 }
ns.PANEL = { 0.15, 0.15, 0.16 }
ns.TEXT = { 0.92, 0.92, 0.94 }
ns.MUTED = { 0.62, 0.62, 0.66 }

-------------------------------------------------------------------------------
-- settings
-------------------------------------------------------------------------------
ns.defaults = {
    width = 30, height = 30,           -- icon size
    spacing = 2,                       -- gap between the two icons and between swap icons
    offsetX = 0, offsetY = 2,          -- nudge from the spot above the player frame
    attach = true,                     -- sit right-aligned on top of the player frame
    point = nil,                       -- saved spot when moved by hand (attach off)
    border = 1,
    borderColor = { 0, 0, 0, 1 },
    font = "Expressway",
    fontSize = 12,
    growth = "UP",                     -- swap column direction: UP or DOWN
    swapMode = "RIGHT",                -- RIGHT = right-click opens it, HOVER = mouse over opens it
    procGlow = true,
    procColor = { 1, 0.31, 0.64, 1 },
    matchEUI = true,                   -- copy EllesmereUI's border size / color when it's running
    reverse = false,                   -- false: trinket 1 left, trinket 2 right
    visibility = "ALWAYS",             -- ALWAYS, COMBAT (only in combat), NOCOMBAT (only out of combat)
    vertical = false,                  -- stack the two trinkets top to bottom
    bgOn = false,                      -- dark box behind the bar
    bgColor = { 0.05, 0.05, 0.06, 0.8 },
    opacity = 100,                     -- whole bar, percent
    borderStyle = "SOLID",             -- SOLID or NONE
    zoom = 0.08,                       -- icon art zoom (0 = full art with the game's edge)
    shape = "SQUARE",                  -- SQUARE or CROPPED (wider than tall)
    crop = 15,                         -- CROPPED: percent cut from the height
    durColor = { 1, 1, 1, 1 },         -- cooldown timer color
    showDur = true,
}

local function Copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = Copy(v) end
    return o
end
ns.Copy = Copy

local function Fill(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then dst[k] = Copy(v)
        elseif type(v) == "table" and type(dst[k]) == "table" then Fill(dst[k], v) end
    end
end

function ns.InitDB()
    GramTrinketsDB = GramTrinketsDB or {}
    GramTrinketsCharDB = GramTrinketsCharDB or {}
    GramTrinketsDB.shared = GramTrinketsDB.shared or {}
    GramTrinketsCharDB.profile = GramTrinketsCharDB.profile or {}
    if GramTrinketsCharDB.useShared == nil then GramTrinketsCharDB.useShared = true end
    for _, t in ipairs({ GramTrinketsDB.shared, GramTrinketsCharDB.profile }) do
        if t.hideOOC ~= nil then
            if t.hideOOC and t.visibility == nil then t.visibility = "COMBAT" end
            t.hideOOC = nil
        end
        Fill(t, ns.defaults)
    end
    ns.ApplyProfile()
end

function ns.ApplyProfile()
    ns.db = GramTrinketsCharDB.useShared and GramTrinketsDB.shared or GramTrinketsCharDB.profile
end

function ns.Get(k) return ns.db and ns.db[k] end
function ns.Set(k, v)
    ns.db[k] = v
    if ns.Refresh then ns.Refresh() end
end

function ns.Reset()
    wipe(ns.db)
    Fill(ns.db, ns.defaults)
    if ns.Refresh then ns.Refresh() end
end

-------------------------------------------------------------------------------
-- fonts: Expressway from whatever addon has it (it's a paid font, never shipped),
-- else EllesmereUI's own font, else Arial Narrow
-------------------------------------------------------------------------------
local EXPRESSWAY = {
    "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF",
    "Interface\\AddOns\\ElvUI\\Core\\Media\\Fonts\\Expressway.ttf",
    "Interface\\AddOns\\ElvUI\\Media\\Fonts\\Expressway.ttf",
    "Interface\\AddOns\\SharedMedia_MyMedia\\font\\Expressway.ttf",
}
ns.fontChoices = {
    { "Expressway", "Expressway" },
    { "ArialNarrow", "Arial Narrow", "Fonts\\ARIALN.TTF" },
    { "Friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
}

local function AddonLoaded(name)
    local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not f then return false end
    local ok, loaded = pcall(f, name)
    return ok and loaded and true or false
end
ns.AddonLoaded = AddonLoaded

local probe
local function CanLoad(path)
    probe = probe or CreateFrame("Frame")
    local fs = probe:CreateFontString()
    local ok, res = pcall(fs.SetFont, fs, path, 12, "")
    if not ok or res == false then return false end
    return fs:GetFont() ~= nil
end

local cache = {}
function ns.Font(key)
    key = key or (ns.db and ns.db.font) or "Expressway"
    if cache[key] then return cache[key] end
    local found
    if key == "Expressway" then
        local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
        found = lsm and lsm:Fetch("font", "Expressway", true)
        if not found then
            for _, p in ipairs(EXPRESSWAY) do
                local owner = p:match("^Interface\\AddOns\\([^\\]+)\\")
                if owner and AddonLoaded(owner) and CanLoad(p) then found = p; break end
            end
        end
        if not found and lsm and AddonLoaded("EllesmereUI") then
            for _, path in pairs(lsm:HashTable("font")) do
                if type(path) == "string" and path:lower():find("\\ellesmereui", 1, true) then found = path; break end
            end
        end
    else
        for _, c in ipairs(ns.fontChoices) do
            if c[1] == key then found = c[3] end
        end
    end
    found = found or "Fonts\\ARIALN.TTF"
    cache[key] = found
    return found
end

-------------------------------------------------------------------------------
-- flat style helpers
-------------------------------------------------------------------------------
function ns.Tex(parent, layer, col, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(ns.FLAT)
    t:SetVertexColor(col[1], col[2], col[3], a or col[4] or 1)
    return t
end

function ns.Fill(f, col, a)
    local t = ns.Tex(f, "BACKGROUND", col, a)
    t:SetAllPoints()
    f.fill = t
    return t
end

-- four thin edges drawn on the INSIDE of the frame, so the icon size you set is the real size
function ns.Border(f, col, size, layer)
    local edges = {}
    for i = 1, 4 do edges[i] = ns.Tex(f, layer or "OVERLAY", col or { 0, 0, 0 }, 1) end
    f.edges = edges
    function f:SetBorder(sz, r, g, b, a)
        sz = math.max(0, sz or 1)
        local e = self.edges
        for _, t in ipairs(e) do t:ClearAllPoints(); t:SetVertexColor(r or 0, g or 0, b or 0, a or 1); t:SetShown(sz > 0) end
        e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(sz)
        e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(sz)
        e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(sz)
        e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(sz)
        self.borderSize = sz
    end
    function f:SetBorderColor(r, g, b, a)
        for _, t in ipairs(self.edges) do t:SetVertexColor(r, g, b, a or 1) end
    end
    f:SetBorder(size or 1, (col or {})[1], (col or {})[2], (col or {})[3], 1)
    return edges
end

function ns.Label(parent, size, col, text)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Font(), size or 12, "")
    col = col or ns.TEXT
    fs:SetTextColor(col[1], col[2], col[3])
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    if text then fs:SetText(text) end
    return fs
end

function ns.Print(msg)
    print("|cffff4fa3Gram|r Trinkets: " .. tostring(msg))
end

-- EllesmereUI's border look, when it's running and "Match EllesmereUI" is on
function ns.BorderLook()
    local db = ns.db
    local size, c = db.border, db.borderColor
    if db.borderStyle == "NONE" then return 0, 0, 0, 0, 0 end
    if db.matchEUI and AddonLoaded("EllesmereUI") then
        return math.max(1, size), 0, 0, 0, 1
    end
    return size, c[1], c[2], c[3], c[4] or 1
end

-- real icon size after the shape setting, plus the art crop to match
function ns.IconSize()
    local db = ns.db
    local w, h = db.width, db.height
    if db.shape == "CROPPED" then h = math.max(8, math.floor(h * (1 - (db.crop or 0) / 100) + 0.5)) end
    return w, h
end

function ns.TexCoords(w, h)
    local z = math.max(0, math.min(0.3, ns.db.zoom or 0.08))
    local l, r, t, b = z, 1 - z, z, 1 - z
    if w > h then
        local keep = (b - t) * (h / w)
        local mid = 0.5
        t, b = mid - keep / 2, mid + keep / 2
    elseif h > w then
        local keep = (r - l) * (w / h)
        l, r = 0.5 - keep / 2, 0.5 + keep / 2
    end
    return l, r, t, b
end

-------------------------------------------------------------------------------
-- start-up + /gt
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    ns.InitDB()
    if ns.BuildBar then ns.BuildBar() end
end)

SLASH_GRAMTRINKETS1 = "/gt"
SLASH_GRAMTRINKETS2 = "/gtrink"
SLASH_GRAMTRINKETS3 = "/gramtrinkets"
SlashCmdList.GRAMTRINKETS = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "unlock" or msg == "move" then
        if ns.Unlock then ns.Unlock() end
    elseif msg == "lock" then
        if ns.Lock then ns.Lock() end
    elseif msg == "sets" or msg == "set" then
        if ns.ToggleSetsMenu then ns.ToggleSetsMenu() end
    elseif msg == "test" then
        if ns.ToggleTest then ns.ToggleTest() end
    elseif msg == "reset" then
        ns.Reset(); ns.Print("settings reset.")
    else
        if ns.OpenOptions then ns.OpenOptions() end
    end
end
