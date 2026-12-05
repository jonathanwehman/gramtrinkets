-- Gram Trinkets: the two trinket buttons, the swap column, cooldowns and proc glow.
local _, ns = ...

local SLOTS = { 13, 14 }
local EMPTY_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local holder, pending, testing
local buttons = {}

local function Readable(v)
    if issecretvalue then
        local ok, s = pcall(issecretvalue, v)
        if ok and s then return false end
    end
    return true
end

local function InCombat() return InCombatLockdown() end

-------------------------------------------------------------------------------
-- find the player frame (EllesmereUI first, then other unit frame addons, then Blizzard's)
-------------------------------------------------------------------------------
local NAMED = {
    "EllesmereUIUnitFrames_Player", "EllesmereUI_PlayerFrame", "EllesmereUIPlayerFrame",
    "EUI_PlayerFrame", "EUIUnitFramePlayer", "ElvUF_Player", "SUFUnitplayer", "oUF_Player",
}
local playerFrame

local function UnitOf(f)
    if not f or (f.IsForbidden and f:IsForbidden()) or not f.GetAttribute then return nil end
    local ok, u = pcall(f.GetAttribute, f, "unit")
    if ok and type(u) == "string" then return u end
    return nil
end

local function Usable(f)
    if not f or (f.IsForbidden and f:IsForbidden()) then return false end
    local ok, shown = pcall(f.IsVisible, f)
    if not ok or not shown then return false end
    local ok2, w = pcall(f.GetWidth, f)
    return ok2 and type(w) == "number" and w > 20
end

local function FindPlayerFrame()
    if playerFrame and Usable(playerFrame) then return playerFrame end
    playerFrame = nil
    for _, n in ipairs(NAMED) do
        local f = _G[n]
        if Usable(f) then playerFrame = f; return f end
    end
    -- any shown unit button for "player" that EllesmereUI owns, then any at all
    local euiPick, anyPick
    if EnumerateFrames then
        local f = EnumerateFrames()
        local n = 0
        while f and n < 20000 do
            n = n + 1
            if f ~= PlayerFrame and UnitOf(f) == "player" and Usable(f) then
                local ok, name = pcall(f.GetName, f)
                name = ok and type(name) == "string" and name:lower() or ""
                if name:find("ellesmere") or name:find("eui") then euiPick = euiPick or f
                elseif not name:find("gram") and not name:find("compact") and not name:find("party") and not name:find("raid") then
                    anyPick = anyPick or f
                end
            end
            f = EnumerateFrames(f)
        end
    end
    playerFrame = euiPick or anyPick or (Usable(PlayerFrame) and PlayerFrame) or nil
    return playerFrame
end
ns.FindPlayerFrame = FindPlayerFrame

-------------------------------------------------------------------------------
-- one square icon in the Gram style: dark back, zoomed art, thin border
-------------------------------------------------------------------------------
local function StyleIcon(b)
    b.bg = ns.Fill(b, { 0, 0, 0 }, 0.6)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ns.Border(b, { 0, 0, 0 }, 1, "OVERLAY")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(ns.FLAT)
    hl:SetVertexColor(1, 1, 1, 0.12)
    hl:SetAllPoints(b.icon)
    b.hl = hl
end

local function PaintIcon(b)
    local size, r, g, bl, a = ns.BorderLook()
    b:SetBorder(size, r, g, bl, a)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("TOPLEFT", size, -size)
    b.icon:SetPoint("BOTTOMRIGHT", -size, size)
    local w, h = ns.IconSize()
    b.icon:SetTexCoord(ns.TexCoords(w, h))
end

-------------------------------------------------------------------------------
-- swap column
-------------------------------------------------------------------------------
local flyout, flyBtns, flyFor = nil, {}, nil

local function BagTrinkets()
    local list = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return list end
    local equipped = {}
    for _, s in ipairs(SLOTS) do
        local id = GetInventoryItemID("player", s)
        if id then equipped[id] = (equipped[id] or 0) + 1 end
    end
    local seen = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not seen[id] then
                local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
                if equipLoc == "INVTYPE_TRINKET" then
                    seen[id] = true
                    list[#list + 1] = { bag = bag, slot = slot, id = id, icon = info.iconFileID, link = info.hyperlink }
                end
            end
        end
    end
    table.sort(list, function(x, y) return (x.link or "") < (y.link or "") end)
    return list
end

local function HideFlyout()
    if flyout then flyout:Hide() end
    flyFor = nil
end
ns.HideFlyout = HideFlyout

local function FlyButton(i)
    if flyBtns[i] then return flyBtns[i] end
    local b = CreateFrame("Button", nil, flyout)
    StyleIcon(b)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if self.data and self.data.bag then
            GameTooltip:SetBagItem(self.data.bag, self.data.slot)
            GameTooltip:AddLine("|cffff4fa3Click|r to equip in this slot", 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local d = self.data
        if not d or not flyFor then return end
        if InCombat() then ns.Print("can't swap trinkets in combat."); return end
        if d.fake then HideFlyout(); return end
        local target = flyFor.slot
        if C_Item and C_Item.EquipItemByName then
            C_Item.EquipItemByName(d.link or d.id, target)
        elseif EquipItemByName then
            EquipItemByName(d.link or d.id, target)
        end
        HideFlyout()
    end)
    flyBtns[i] = b
    return b
end

local FAKE_ICONS = { 133434, 133447, 135896 } -- preview icons for test mode

local function ShowFlyout(owner)
    if InCombat() and not testing then return end
    if not flyout then
        flyout = CreateFrame("Frame", "GramTrinketsSwap", UIParent)
        flyout:SetFrameStrata("DIALOG")
        flyout:SetClampedToScreen(true)
        flyout.none = ns.Label(flyout, 11, ns.MUTED, "no other trinkets")
        flyout:Hide()
    end
    local db = ns.db
    local list = BagTrinkets()
    if testing and #list == 0 then
        for i, ic in ipairs(FAKE_ICONS) do list[i] = { icon = ic, fake = true } end
    end
    for _, b in ipairs(flyBtns) do b:Hide() end
    local w, h = ns.IconSize()
    local sp = db.spacing
    local dir = db.growth or "UP"
    local horiz = dir == "LEFT" or dir == "RIGHT"
    flyout:ClearAllPoints()
    if dir == "DOWN" then flyout:SetPoint("TOP", owner, "BOTTOM", 0, -sp)
    elseif dir == "LEFT" then flyout:SetPoint("RIGHT", owner, "LEFT", -sp, 0)
    elseif dir == "RIGHT" then flyout:SetPoint("LEFT", owner, "RIGHT", sp, 0)
    else flyout:SetPoint("BOTTOM", owner, "TOP", 0, sp) end
    local n = math.min(#list, 12)
    for i = 1, n do
        local b = FlyButton(i)
        b.data = list[i]
        b:SetSize(w, h)
        PaintIcon(b)
        b.icon:SetTexture(list[i].icon or EMPTY_ICON)
        b:ClearAllPoints()
        if dir == "DOWN" then b:SetPoint("TOP", flyout, "TOP", 0, -(i - 1) * (h + sp))
        elseif dir == "LEFT" then b:SetPoint("RIGHT", flyout, "RIGHT", -(i - 1) * (w + sp), 0)
        elseif dir == "RIGHT" then b:SetPoint("LEFT", flyout, "LEFT", (i - 1) * (w + sp), 0)
        else b:SetPoint("BOTTOM", flyout, "BOTTOM", 0, (i - 1) * (h + sp)) end
        b:Show()
    end
    flyout.none:SetShown(n == 0)
    if n == 0 then
        flyout.none:SetFont(ns.Font(), 11, "")
        flyout:SetSize(math.max(w, flyout.none:GetStringWidth() + 8), 16)
        flyout.none:ClearAllPoints(); flyout.none:SetPoint("CENTER")
    else
        if horiz then flyout:SetSize(n * w + (n - 1) * sp, h) else flyout:SetSize(w, n * h + (n - 1) * sp) end
    end
    flyFor = owner
    flyout:Show()
end

local function ToggleFlyout(owner)
    if flyout and flyout:IsShown() and flyFor == owner then HideFlyout() else ShowFlyout(owner) end
end

-------------------------------------------------------------------------------
-- the two trinket buttons
-------------------------------------------------------------------------------
local function ItemSpellID(itemID)
    if not itemID then return nil end
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return nil end
    local ok, _, spellID = pcall(f, itemID)
    if ok and Readable(spellID) then return spellID end
    return nil
end

local function UpdateCooldown(b)
    if testing then return end
    local ok, start, dur = pcall(GetInventoryItemCooldown, "player", b.slot)
    if ok and start ~= nil then
        if not pcall(b.cd.SetCooldown, b.cd, start, dur) then b.cd:Clear() end
    else
        b.cd:Clear()
    end
end

local function SetGlow(b, on, remaining)
    if on and ns.db.procGlow then
        local c = ns.db.procColor
        b.glow:SetBorderColor(c[1], c[2], c[3], 1)
        b.glow:Show()
        if not b.glow.anim:IsPlaying() then b.glow.anim:Play() end
        b.procEnd = remaining and (GetTime() + remaining) or nil
    else
        b.glow.anim:Stop()
        b.glow:Hide()
        b.procEnd = nil
        b.proc:SetText("")
    end
end

local function UpdateProc(b)
    if testing then return end
    local spellID = b.spellID
    if not spellID or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then SetGlow(b, false); return end
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    if ok and aura then
        local exp = aura.expirationTime
        local rem
        if Readable(exp) and type(exp) == "number" and exp > 0 then rem = exp - GetTime() end
        SetGlow(b, true, rem)
    else
        SetGlow(b, false)
    end
end

local function UpdateButton(b)
    local id = GetInventoryItemID("player", b.slot)
    b.itemID = id
    b.spellID = ItemSpellID(id)
    local tex = GetInventoryItemTexture("player", b.slot)
    b.icon:SetTexture(tex or EMPTY_ICON)
    b.icon:SetDesaturated(not tex)
    b.icon:SetAlpha(tex and 1 or 0.4)
    UpdateCooldown(b)
    UpdateProc(b)
end

local function MakeButton(slot)
    local b = CreateFrame("Button", "GramTrinketsSlot" .. slot, holder, "SecureActionButtonTemplate")
    b.slot = slot
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("type1", "item")
    b:SetAttribute("item", tostring(slot))
    StyleIcon(b)

    local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    cd:SetAllPoints(b.icon)
    cd:SetDrawEdge(false)
    if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.7) end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    b.cd = cd

    -- proc glow: a pink frame that pulses, plus time left in the corner
    local glow = CreateFrame("Frame", nil, b)
    glow:SetPoint("TOPLEFT", -1, 1)
    glow:SetPoint("BOTTOMRIGHT", 1, -1)
    glow:SetFrameLevel(cd:GetFrameLevel() + 2)
    ns.Border(glow, ns.ACCENT, 2, "OVERLAY")
    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.6)
    glow.anim = ag
    glow:Hide()
    b.glow = glow
    local textHolder = CreateFrame("Frame", nil, b)
    textHolder:SetAllPoints()
    textHolder:SetFrameLevel(glow:GetFrameLevel() + 1)
    b.proc = ns.Label(textHolder, 10, ns.ACCENT, "")
    b.proc:SetPoint("TOPRIGHT", -2, -2)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetInventoryItem("player", self.slot)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffff4fa3Right-click|r swap   |cffff4fa3Shift + right-click|r sets", 0.8, 0.8, 0.8)
        GameTooltip:Show()
        if ns.db.swapMode == "HOVER" and not InCombat() then ShowFlyout(self) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:HookScript("OnClick", function(self, button)
        if button == "RightButton" and IsShiftKeyDown() then
            if ns.ToggleSetsMenu then ns.ToggleSetsMenu(holder) end
        elseif button == "RightButton" and ns.db.swapMode ~= "HOVER" then ToggleFlyout(self) end
    end)
    return b
end

local function StyleCountdown(b)
    local db = ns.db
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(not db.showDur) end
    local fs = b.cd.GetCountdownFontString and b.cd:GetCountdownFontString()
    if fs then
        fs:SetFont(ns.Font(), db.fontSize, "OUTLINE")
        local c = db.durColor or { 1, 1, 1 }
        fs:SetTextColor(c[1], c[2], c[3], 1)
        fs:ClearAllPoints(); fs:SetPoint("CENTER", 0, 0)
    end
    b.proc:SetFont(ns.Font(), math.max(8, db.fontSize - 2), "OUTLINE")
end

-------------------------------------------------------------------------------
-- layout (only outside combat: these are secure buttons)
-------------------------------------------------------------------------------
local function Place()
    local db = ns.db
    holder:ClearAllPoints()
    local pf = db.attach and FindPlayerFrame()
    if pf then
        holder:SetPoint("BOTTOMRIGHT", pf, "TOPRIGHT", db.offsetX, db.offsetY)
    elseif db.point then
        local p = db.point
        holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        holder:SetPoint("BOTTOM", UIParent, "BOTTOM", 160, 230)
    end
end

function ns.Layout()
    if not holder then return end
    if InCombat() then pending = true; return end
    pending = false
    local db = ns.db
    local w, h = ns.IconSize()
    local sp = db.spacing
    if db.vertical then holder:SetSize(w, h * 2 + sp) else holder:SetSize(w * 2 + sp, h) end
    local order = db.reverse and { buttons[14], buttons[13] } or { buttons[13], buttons[14] }
    for i, b in ipairs(order) do
        b:SetSize(w, h)
        b:ClearAllPoints()
        if db.vertical then
            b:SetPoint("TOP", holder, "TOP", 0, -(i - 1) * (h + sp))
        else
            b:SetPoint("LEFT", holder, "LEFT", (i - 1) * (w + sp), 0)
        end
        PaintIcon(b)
        StyleCountdown(b)
    end
    -- background box behind the bar
    if not holder.bg then
        holder.bg = holder:CreateTexture(nil, "BACKGROUND", nil, -8)
        holder.bg:SetTexture(ns.FLAT)
    end
    local pad = 2
    holder.bg:ClearAllPoints()
    holder.bg:SetPoint("TOPLEFT", -pad, pad)
    holder.bg:SetPoint("BOTTOMRIGHT", pad, -pad)
    local bc = db.bgColor
    holder.bg:SetVertexColor(bc[1], bc[2], bc[3], bc[4] or 0.8)
    holder.bg:SetShown(db.bgOn and true or false)
    holder:SetAlpha(math.max(0, math.min(100, db.opacity or 100)) / 100)
    Place()
    local vis = db.visibility or "ALWAYS"
    if testing or vis == "ALWAYS" then
        UnregisterStateDriver(holder, "visibility")
        holder:Show()
    elseif vis == "COMBAT" then
        RegisterStateDriver(holder, "visibility", "[combat] show; hide")
    else
        RegisterStateDriver(holder, "visibility", "[combat] hide; show")
    end
    if flyout and flyout:IsShown() and flyFor then ShowFlyout(flyFor) end
    if ns.mover and ns.mover:IsShown() then ns.mover:SetAllPoints(holder) end
end

function ns.Refresh()
    ns.Layout()
    for _, b in pairs(buttons) do UpdateButton(b) end
end

-------------------------------------------------------------------------------
-- move it by hand (pink box, same as Gram Combat)
-------------------------------------------------------------------------------
function ns.Unlock()
    if InCombat() then ns.Print("can't move it in combat."); return end
    if not ns.mover then
        local m = CreateFrame("Frame", nil, UIParent)
        m:SetFrameStrata("DIALOG")
        m:EnableMouse(true)
        m:RegisterForDrag("LeftButton")
        ns.Fill(m, ns.BG, 0.6)
        ns.Border(m, ns.ACCENT, 1, "OVERLAY")
        local bar = ns.Tex(m, "ARTWORK", ns.ACCENT, 1)
        bar:SetHeight(2); bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT")
        m.label = ns.Label(m, 10, ns.TEXT, "Trinkets")
        m.label:SetPoint("BOTTOM", m, "TOP", 0, 3)
        m:SetScript("OnDragStart", function()
            if InCombat() then return end
            holder:SetMovable(true)
            holder:SetClampedToScreen(true)
            holder:StartMoving()
        end)
        m:SetScript("OnDragStop", function()
            holder:StopMovingOrSizing()
            local p, _, rp, x, y = holder:GetPoint(1)
            ns.db.point = { p, rp, math.floor(x + 0.5), math.floor(y + 0.5) }
            ns.db.attach = false
            ns.Layout()
            if ns.RefreshOptions then ns.RefreshOptions() end
        end)
        ns.mover = m
    end
    ns.mover:SetAllPoints(holder)
    ns.mover:Show()
    ns.unlocked = true
    ns.Print("drag the pink box to move it. |cffff4fa3/gt lock|r when done. Turn \"Sit on Player\" back on in /gt to snap it back.")
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.Lock()
    if ns.mover then ns.mover:Hide() end
    ns.unlocked = false
    if ns.RefreshOptions then ns.RefreshOptions() end
end

-------------------------------------------------------------------------------
-- test mode: fake cooldown on one, a proc on the other, swap column open
-------------------------------------------------------------------------------
function ns.ToggleTest()
    if InCombat() then return end
    testing = not testing
    if testing then
        ns.Layout()
        holder:Show()
        local b1, b2 = buttons[13], buttons[14]
        if not GetInventoryItemTexture("player", 13) then b1.icon:SetTexture(133434); b1.icon:SetDesaturated(false); b1.icon:SetAlpha(1) end
        if not GetInventoryItemTexture("player", 14) then b2.icon:SetTexture(133447); b2.icon:SetDesaturated(false); b2.icon:SetAlpha(1) end
        b1.cd:SetCooldown(GetTime(), 90)
        b2.cd:Clear()
        SetGlow(b2, true, 15)
        ShowFlyout(b1)
        ns.Print("test mode on. |cffff4fa3/gt test|r again to stop.")
    else
        HideFlyout()
        ns.Refresh()
        ns.Print("test mode off.")
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end
function ns.IsTesting() return testing end

-------------------------------------------------------------------------------
-- events
-------------------------------------------------------------------------------
function ns.BuildBar()
    holder = CreateFrame("Frame", "GramTrinketsBar", UIParent, "SecureHandlerStateTemplate")
    holder:SetFrameStrata("MEDIUM")
    holder:SetFrameLevel(20)
    for _, s in ipairs(SLOTS) do buttons[s] = MakeButton(s) end
    ns.buttons = buttons

    local e = CreateFrame("Frame")
    for _, ev in ipairs({
        "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN",
        "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GET_ITEM_INFO_RECEIVED",
    }) do pcall(e.RegisterEvent, e, ev) end
    pcall(e.RegisterUnitEvent, e, "UNIT_AURA", "player")
    pcall(e.RegisterUnitEvent, e, "UNIT_INVENTORY_CHANGED", "player")
    pcall(e.RegisterEvent, e, "GLOBAL_MOUSE_DOWN")
    e:SetScript("OnEvent", function(_, event, arg1)
        if event == "PLAYER_ENTERING_WORLD" then
            ns.Refresh()
            -- unit frame addons build their frames a moment after login
            C_Timer.After(2, function() playerFrame = nil; ns.Refresh() end)
            C_Timer.After(6, function() playerFrame = nil; ns.Layout() end)
        elseif event == "PLAYER_REGEN_DISABLED" then
            HideFlyout()
        elseif event == "PLAYER_REGEN_ENABLED" then
            if pending then ns.Layout() end
        elseif event == "UNIT_AURA" then
            for _, b in pairs(buttons) do UpdateProc(b) end
        elseif event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then
            for _, b in pairs(buttons) do UpdateCooldown(b) end
        elseif event == "BAG_UPDATE_DELAYED" then
            if flyout and flyout:IsShown() and flyFor and not testing then ShowFlyout(flyFor) end
        elseif event == "GLOBAL_MOUSE_DOWN" then
            if flyout and flyout:IsShown() and not testing then
                local over = flyout:IsMouseOver() or (flyFor and flyFor:IsMouseOver())
                if not over and arg1 ~= "RightButton" then HideFlyout() end
            end
        else
            for _, b in pairs(buttons) do UpdateButton(b) end
            if event == "PLAYER_EQUIPMENT_CHANGED" and flyout and flyout:IsShown() and flyFor then ShowFlyout(flyFor) end
        end
    end)

    -- proc time left, and hover-mode closing
    local t = 0
    e:SetScript("OnUpdate", function(_, elapsed)
        t = t + elapsed
        if t < 0.1 then return end
        t = 0
        local now = GetTime()
        for _, b in pairs(buttons) do
            if b.procEnd then
                local left = b.procEnd - now
                if left > 0 then b.proc:SetText(left >= 10 and ("%d"):format(left) or ("%.1f"):format(left))
                else b.proc:SetText(""); if testing then SetGlow(b, false) end end
            end
        end
        if ns.db.swapMode == "HOVER" and flyout and flyout:IsShown() and not testing then
            if not (flyout:IsMouseOver(4, -4, -4, 4) or (flyFor and flyFor:IsMouseOver())) then HideFlyout() end
        end
    end)
    ns.Layout()
end
