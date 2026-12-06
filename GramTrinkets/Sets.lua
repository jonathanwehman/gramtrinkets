-- Gram Trinkets: gear sets.
--   * Trinket sets (just the two trinkets) or whole-outfit sets.
--   * Open the list with Shift + right-click on a trinket, /gt sets, the Trinket
--     Sets button in /gt, or the Gram Sets button on the character window.
--   * Click a set to wear it. In combat it waits for combat to end.
--   * Right-click a set: tie it to your current spec (it goes on by itself when
--     you switch to that spec), update it to what you're wearing, or delete it.
local _, ns = ...

local GEAR_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 } -- no shirt / tabard
local TRINKETS = { 13, 14 }

local menu, ctx, rows = nil, nil, {}
local queued          -- set waiting for combat to end
local lastSpec        -- spec key we last saw, so we only swap on a real change
local busy            -- a swap is running

local function Sets()
    GramTrinketsCharDB.sets = GramTrinketsCharDB.sets or {}
    return GramTrinketsCharDB.sets
end

-- slot -> { id, link } for a set (older trinket sets saved id13/id14)
local function Items(set)
    if set.items then return set.items end
    local t = {}
    if set.id13 then t[13] = { id = set.id13, link = set.link13 } end
    if set.id14 then t[14] = { id = set.id14, link = set.link14 } end
    return t
end

local function IsWorn(set)
    local items = Items(set)
    if not set.full then
        local a, b = GetInventoryItemID("player", 13), GetInventoryItemID("player", 14)
        local w13, w14 = items[13] and items[13].id, items[14] and items[14].id
        return (a == w13 and b == w14) or (a == w14 and b == w13)
    end
    for slot, it in pairs(items) do
        if GetInventoryItemID("player", slot) ~= it.id then return false end
    end
    return true
end
ns.IsSetWorn = IsWorn

local function EquipTo(item, slot)
    if not item then return end
    if C_Item and C_Item.EquipItemByName then C_Item.EquipItemByName(item, slot)
    elseif EquipItemByName then EquipItemByName(item, slot) end
end

local function HaveItem(id)
    if not id then return false end
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return true end
    local ok, n = pcall(f, id, false)
    return not ok or (n or 0) > 0
end

-------------------------------------------------------------------------------
-- spec
-------------------------------------------------------------------------------
local function CurrentSpec()
    if GetSpecialization and GetSpecializationInfo then
        local ok, i = pcall(GetSpecialization)
        if ok and i and i > 0 then
            local ok2, _, name = pcall(GetSpecializationInfo, i)
            return "spec" .. i, ok2 and name or ("Spec " .. i)
        end
    end
    local g
    for _, f in ipairs({
        C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or false,
        GetActiveSpecGroup or false, GetActiveTalentGroup or false,
    }) do
        if f and not g then
            local ok, v = pcall(f)
            if ok and v then g = v end
        end
    end
    if g then return "group" .. g, g == 1 and "Primary Spec" or "Secondary Spec" end
    return nil
end
ns.CurrentSpec = CurrentSpec

-------------------------------------------------------------------------------
-- wearing a set
-------------------------------------------------------------------------------
function ns.WearSet(set, quiet)
    if not set then return end
    if InCombatLockdown() then
        queued = set
        ns.Print(("|cffff4fa3%s|r goes on when combat ends."):format(set.name))
        return
    end
    queued = nil
    if IsWorn(set) then return end
    local items = Items(set)

    if not set.full then
        local w13, w14 = items[13], items[14]
        local cur13, cur14 = GetInventoryItemID("player", 13), GetInventoryItemID("player", 14)
        -- one of them already on in the other slot: leave it there
        if w14 and cur13 == w14.id and w13 and cur14 ~= w13.id then EquipTo(w13.link or w13.id, 14); return end
        if w13 and cur14 == w13.id and w14 and cur13 ~= w14.id then EquipTo(w14.link or w14.id, 13); return end
    end

    -- one slot at a time, a moment apart, so the game finishes each swap
    local todo, missing = {}, {}
    for _, slot in ipairs(set.full and GEAR_SLOTS or TRINKETS) do
        local it = items[slot]
        if it and GetInventoryItemID("player", slot) ~= it.id then
            if HaveItem(it.id) then todo[#todo + 1] = { slot = slot, it = it }
            else missing[#missing + 1] = it.link or tostring(it.id) end
        end
    end
    busy = true
    local i = 0
    local function Step()
        i = i + 1
        local job = todo[i]
        if not job then
            busy = false
            if ns.RefreshSetsMenu then ns.RefreshSetsMenu() end
            return
        end
        if InCombatLockdown() then busy = false; queued = set; return end
        EquipTo(job.it.link or job.it.id, job.slot)
        C_Timer.After(0.25, Step)
    end
    Step()
    if not quiet then ns.Print(("wearing |cffff4fa3%s|r."):format(set.name)) end
    if #missing > 0 then ns.Print("not in your bags: " .. table.concat(missing, ", ")) end
end

local function Capture(full)
    local t = {}
    for _, slot in ipairs(full and GEAR_SLOTS or TRINKETS) do
        local id = GetInventoryItemID("player", slot)
        if id then t[slot] = { id = id, link = GetInventoryItemLink("player", slot) } end
    end
    return t
end

local function SaveCurrent(name, full)
    name = name and name:gsub("^%s+", ""):gsub("%s+$", "")
    if not name or name == "" then return end
    local items = Capture(full)
    if not next(items) then ns.Print("nothing equipped to save."); return end
    local list = Sets()
    local found
    for _, s in ipairs(list) do if s.name:lower() == name:lower() then found = s end end
    found = found or {}
    found.name, found.full, found.items = name, full and true or nil, items
    found.id13, found.link13, found.id14, found.link14 = nil, nil, nil, nil
    if not tContains(list, found) then list[#list + 1] = found end
    ns.Print(("saved |cffff4fa3%s|r (%s)."):format(name, full and "whole outfit" or "trinkets"))
    if ns.RefreshSetsMenu then ns.RefreshSetsMenu() end
end

local function PopupText(self)
    local eb = self.editBox or self.EditBox
    return eb and eb:GetText()
end

StaticPopupDialogs["GRAMTRINKETS_SAVESET"] = {
    text = "Name this set:",
    button1 = "Whole Outfit",
    button2 = CANCEL or "Cancel",
    button3 = "Trinkets Only",
    hasEditBox = 1,
    maxLetters = 24,
    OnAccept = function(self) SaveCurrent(PopupText(self), true) end,
    OnAlt = function(self) SaveCurrent(PopupText(self), false) end,
    EditBoxOnEnterPressed = function(self)
        SaveCurrent(self:GetText(), true)
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}

StaticPopupDialogs["GRAMTRINKETS_DELETESET"] = {
    text = "Delete set \"%s\"?",
    button1 = DELETE or "Delete",
    button2 = CANCEL or "Cancel",
    OnAccept = function(_, data)
        local list = Sets()
        for i, s in ipairs(list) do if s == data then table.remove(list, i) break end end
        if ns.RefreshSetsMenu then ns.RefreshSetsMenu() end
    end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}

-------------------------------------------------------------------------------
-- the list (Gram style)
-------------------------------------------------------------------------------
local ROW_H, W = 26, 230
local BG = { 0.075, 0.078, 0.086 }

local function Panel(name)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    ns.Fill(f, BG, 0.97)
    ns.Border(f, { 0, 0, 0 }, 1)
    local bar = ns.Tex(f, "ARTWORK", ns.ACCENT, 1)
    bar:SetHeight(2); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1)
    if name then tinsert(UISpecialFrames, name) end
    f:Hide()
    return f
end

local function Icon(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(18, 18)
    ns.Fill(f, { 0, 0, 0 }, 1)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return f
end

local function ItemIcon(id)
    if not id then return "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" end
    local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    return tex or 134400
end

local OpenContext

local function Row(i)
    if rows[i] then return rows[i] end
    local b = CreateFrame("Button", nil, menu)
    b:SetHeight(ROW_H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = ns.Tex(b, "HIGHLIGHT", ns.ACCENT, 0.18); hl:SetAllPoints()
    b.worn = ns.Tex(b, "BACKGROUND", ns.ACCENT, 0.16); b.worn:SetAllPoints()
    b.i1 = Icon(b); b.i1:SetPoint("LEFT", 6, 0)
    b.i2 = Icon(b); b.i2:SetPoint("LEFT", b.i1, "RIGHT", 2, 0)
    b.label = ns.Label(b, 12, ns.TEXT, "")
    b.label:SetPoint("LEFT", b.i2, "RIGHT", 8, 0)
    b.label:SetJustifyH("LEFT")
    b.tag = ns.Label(b, 10, ns.MUTED, "")
    b.tag:SetPoint("RIGHT", -8, 0)
    b.label:SetPoint("RIGHT", b.tag, "LEFT", -6, 0)
    b:SetScript("OnClick", function(self, button)
        if self.isSave then
            StaticPopup_Show("GRAMTRINKETS_SAVESET")
        elseif button == "RightButton" then
            OpenContext(self)
        else
            ns.WearSet(self.set)
            menu:Hide()
        end
    end)
    b:SetScript("OnEnter", function(self)
        if self.isSave then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.set.name, 1, 0.31, 0.64)
        GameTooltip:AddLine(self.set.full and "Whole outfit" or "Trinkets only", 0.8, 0.8, 0.8)
        if self.set.specName then GameTooltip:AddLine("Goes on by itself in " .. self.set.specName, 0.8, 0.8, 0.8) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: wear it", 1, 1, 1)
        GameTooltip:AddLine("Right-click: spec, update, delete", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = b
    return b
end

function ns.RefreshSetsMenu()
    if not menu or not menu:IsShown() then return end
    for _, r in ipairs(rows) do r:Hide() end
    local list = Sets()
    local n = 0
    for i, s in ipairs(list) do
        n = i
        local r = Row(i)
        r.isSave, r.set = false, s
        local items = Items(s)
        r.i1:Show(); r.i2:Show()
        r.i1.tex:SetTexture(ItemIcon(items[13] and items[13].id))
        r.i2.tex:SetTexture(ItemIcon(items[14] and items[14].id))
        r.label:SetText(s.name)
        local tag = s.specName or ""
        if s.full then tag = (tag ~= "" and (tag .. " · ") or "") .. "outfit" end
        r.tag:SetText(tag)
        local worn = IsWorn(s)
        r.worn:SetShown(worn)
        local c = worn and ns.ACCENT or ns.TEXT
        r.label:SetTextColor(c[1], c[2], c[3])
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 1, -(26 + (i - 1) * ROW_H))
        r:SetPoint("TOPRIGHT", -1, -(26 + (i - 1) * ROW_H))
        r:Show()
    end
    local save = Row(n + 1)
    save.isSave, save.set = true, nil
    save.i1:Hide(); save.i2:Hide(); save.worn:Hide()
    save.tag:SetText("")
    save.label:SetText("|cffff4fa3+|r  Save what I'm wearing")
    save.label:SetTextColor(ns.MUTED[1], ns.MUTED[2], ns.MUTED[3])
    save:ClearAllPoints()
    save:SetPoint("TOPLEFT", 1, -(26 + n * ROW_H))
    save:SetPoint("TOPRIGHT", -1, -(26 + n * ROW_H))
    save:Show()
    menu:SetSize(W, 26 + (n + 1) * ROW_H + 4)
end

-- right-click menu on a set
local ctxBtns = {}
local function CtxButton(i)
    if ctxBtns[i] then return ctxBtns[i] end
    local b = CreateFrame("Button", nil, ctx)
    b:SetHeight(24)
    b:SetPoint("TOPLEFT", 1, -6 - (i - 1) * 24)
    b:SetPoint("TOPRIGHT", -1, -6 - (i - 1) * 24)
    local hl = ns.Tex(b, "HIGHLIGHT", ns.ACCENT, 0.18); hl:SetAllPoints()
    b.label = ns.Label(b, 12, ns.TEXT, "")
    b.label:SetPoint("LEFT", 10, 0)
    ctxBtns[i] = b
    return b
end

OpenContext = function(row)
    local set = row.set
    if not ctx then ctx = Panel("GramTrinketsSetMenu"); ctx:SetFrameStrata("FULLSCREEN_DIALOG") end
    local key, specName = CurrentSpec()
    local items = {}
    if key then
        if set.spec == key then
            items[#items + 1] = { "Stop wearing in " .. specName, function() set.spec, set.specName = nil, nil end }
        else
            items[#items + 1] = { "Wear in |cffff4fa3" .. specName .. "|r", function()
                for _, s in ipairs(Sets()) do if s.spec == key then s.spec, s.specName = nil, nil end end
                set.spec, set.specName = key, specName
                lastSpec = key
            end }
        end
    end
    items[#items + 1] = { "Update to what I'm wearing", function()
        set.items = Capture(set.full)
        set.id13, set.link13, set.id14, set.link14 = nil, nil, nil, nil
        ns.Print(("updated |cffff4fa3%s|r."):format(set.name))
    end }
    items[#items + 1] = { "|cffff6060Delete|r", function()
        StaticPopup_Show("GRAMTRINKETS_DELETESET", set.name, nil, set)
    end }
    for _, b in ipairs(ctxBtns) do b:Hide() end
    for i, it in ipairs(items) do
        local b = CtxButton(i)
        b.label:SetText(it[1])
        b:SetScript("OnClick", function() ctx:Hide(); it[2](); ns.RefreshSetsMenu() end)
        b:Show()
    end
    ctx:SetSize(200, #items * 24 + 12)
    ctx:ClearAllPoints()
    ctx:SetPoint("TOPLEFT", row, "TOPRIGHT", 4, 0)
    ctx:Show()
end

function ns.ToggleSetsMenu(owner, side)
    if not menu then
        menu = Panel("GramTrinketsSets")
        menu.title = ns.Label(menu, 11, ns.MUTED, "GEAR SETS")
        menu.title:SetPoint("TOPLEFT", 8, -9)
        menu.spec = ns.Label(menu, 10, ns.MUTED, "")
        menu.spec:SetPoint("TOPRIGHT", -8, -9)
        menu:SetScript("OnHide", function() if ctx then ctx:Hide() end end)
    end
    if menu:IsShown() then menu:Hide(); return end
    if ns.HideFlyout then ns.HideFlyout() end
    local _, specName = CurrentSpec()
    menu.spec:SetText(specName or "")
    menu:ClearAllPoints()
    local anchor = owner or _G.GramTrinketsBar or UIParent
    if side == "RIGHT" then
        menu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    else
        menu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
    end
    menu:Show()
    ns.RefreshSetsMenu()
end

-------------------------------------------------------------------------------
-- button on the character window
-------------------------------------------------------------------------------
local charBtn
local function MakeCharButton()
    if charBtn then return end
    local parent = _G.PaperDollFrame or _G.CharacterFrame
    local frame = _G.CharacterFrame
    if not parent or not frame then return end
    local b = CreateFrame("Button", "GramTrinketsCharButton", parent)
    b:SetSize(96, 24)
    b:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, -28)
    b:SetFrameStrata("HIGH")
    ns.Fill(b, BG, 0.97)
    ns.Border(b, { 0, 0, 0 }, 1)
    local bar = ns.Tex(b, "ARTWORK", ns.ACCENT, 1)
    bar:SetWidth(2); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("BOTTOMLEFT", 1, 1)
    b.text = ns.Label(b, 12, ns.TEXT, "|cffff4fa3Gram|r Sets")
    b.text:SetPoint("CENTER", 2, 0)
    b:SetScript("OnEnter", function(self) self:SetBorderColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1) end)
    b:SetScript("OnLeave", function(self) self:SetBorderColor(0, 0, 0, 1) end)
    b:SetScript("OnClick", function(self) ns.ToggleSetsMenu(self, "RIGHT") end)
    charBtn = b
end

-------------------------------------------------------------------------------
-- events
-------------------------------------------------------------------------------
local function CheckSpec()
    local key = CurrentSpec()
    if not key then return end
    if lastSpec == nil then lastSpec = key; return end -- first look after login: no swap
    if key == lastSpec then return end
    lastSpec = key
    for _, s in ipairs(Sets()) do
        if s.spec == key then ns.WearSet(s); return end
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({
    "GLOBAL_MOUSE_DOWN", "PLAYER_REGEN_ENABLED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_ENTERING_WORLD" then
        MakeCharButton()
        C_Timer.After(3, CheckSpec)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if queued then C_Timer.After(0.2, function() ns.WearSet(queued) end) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if not busy then ns.RefreshSetsMenu() end
    elseif event == "GLOBAL_MOUSE_DOWN" then
        if menu and menu:IsShown() and not menu:IsMouseOver() and not (ctx and ctx:IsShown() and ctx:IsMouseOver()) then
            local bar = _G.GramTrinketsBar
            local over = (bar and bar:IsMouseOver()) or (charBtn and charBtn:IsMouseOver())
                or (StaticPopup_Visible and (StaticPopup_Visible("GRAMTRINKETS_SAVESET") or StaticPopup_Visible("GRAMTRINKETS_DELETESET")))
            if not over then menu:Hide() end
        end
    else
        if event == "PLAYER_SPECIALIZATION_CHANGED" and arg1 and arg1 ~= "player" then return end
        C_Timer.After(0.5, CheckSpec)
    end
end)
