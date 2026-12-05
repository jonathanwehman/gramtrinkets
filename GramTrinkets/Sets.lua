-- Gram Trinkets: trinket sets. Save the pair you have on as "Tank", "DPS", etc.,
-- then put a whole pair on with one click. Shift + right-click either trinket
-- (or /gt sets) opens the list. Clicked in combat, the swap waits for combat to end.
local _, ns = ...

local menu, rows = nil, {}
local queued -- set waiting for combat to end

local function Sets()
    GramTrinketsCharDB.sets = GramTrinketsCharDB.sets or {}
    return GramTrinketsCharDB.sets
end

local function Equipped(slot)
    return GetInventoryItemID("player", slot), GetInventoryItemLink("player", slot)
end

-- does the pair on you right now match this set (either order counts)
local function IsWorn(set)
    local a, b = GetInventoryItemID("player", 13), GetInventoryItemID("player", 14)
    return (a == set.id13 and b == set.id14) or (a == set.id14 and b == set.id13)
end
ns.IsSetWorn = IsWorn

local function EquipTo(item, slot)
    if not item then return end
    if C_Item and C_Item.EquipItemByName then C_Item.EquipItemByName(item, slot)
    elseif EquipItemByName then EquipItemByName(item, slot) end
end

function ns.WearSet(set)
    if not set then return end
    if InCombatLockdown() then
        queued = set
        ns.Print(("|cffff4fa3%s|r goes on when combat ends."):format(set.name))
        return
    end
    queued = nil
    if IsWorn(set) then return end
    local cur13 = GetInventoryItemID("player", 13)
    local cur14 = GetInventoryItemID("player", 14)
    -- already wearing one of them in the other slot: just leave it there
    if cur13 == set.id14 and cur14 ~= set.id13 then
        EquipTo(set.link13 or set.id13, 14)
        return
    end
    if cur14 == set.id13 and cur13 ~= set.id14 then
        EquipTo(set.link14 or set.id14, 13)
        return
    end
    if cur13 ~= set.id13 then EquipTo(set.link13 or set.id13, 13) end
    -- second slot a moment later so the game finishes the first swap
    C_Timer.After(0.3, function()
        if not InCombatLockdown() and GetInventoryItemID("player", 14) ~= set.id14 then
            EquipTo(set.link14 or set.id14, 14)
        end
    end)
    ns.Print(("wearing |cffff4fa3%s|r."):format(set.name))
end

local function SaveCurrent(name)
    name = name and name:gsub("^%s+", ""):gsub("%s+$", "")
    if not name or name == "" then return end
    local id13, link13 = Equipped(13)
    local id14, link14 = Equipped(14)
    if not id13 and not id14 then ns.Print("put some trinkets on first."); return end
    local list = Sets()
    local found
    for _, s in ipairs(list) do if s.name:lower() == name:lower() then found = s end end
    found = found or {}
    found.name, found.id13, found.link13, found.id14, found.link14 = name, id13, link13, id14, link14
    if not tContains(list, found) then list[#list + 1] = found end
    ns.Print(("saved |cffff4fa3%s|r."):format(name))
    if ns.RefreshSetsMenu then ns.RefreshSetsMenu() end
end

StaticPopupDialogs["GRAMTRINKETS_SAVESET"] = {
    text = "Name this trinket set:",
    button1 = SAVE or "Save",
    button2 = CANCEL or "Cancel",
    hasEditBox = 1,
    maxLetters = 24,
    OnAccept = function(self)
        local eb = self.editBox or self.EditBox
        SaveCurrent(eb and eb:GetText())
    end,
    EditBoxOnEnterPressed = function(self)
        SaveCurrent(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}

StaticPopupDialogs["GRAMTRINKETS_DELETESET"] = {
    text = "Delete trinket set \"%s\"?",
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
local ROW_H, W = 26, 190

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

local function Row(i)
    if rows[i] then return rows[i] end
    local b = CreateFrame("Button", nil, menu)
    b:SetHeight(ROW_H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = ns.Tex(b, "HIGHLIGHT", ns.ACCENT, 0.18); hl:SetAllPoints()
    b.i1 = Icon(b); b.i1:SetPoint("LEFT", 6, 0)
    b.i2 = Icon(b); b.i2:SetPoint("LEFT", b.i1, "RIGHT", 2, 0)
    b.label = ns.Label(b, 12, ns.TEXT, "")
    b.label:SetPoint("LEFT", b.i2, "RIGHT", 8, 0)
    b.label:SetPoint("RIGHT", -8, 0)
    b.label:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self, button)
        if self.isSave then
            StaticPopup_Show("GRAMTRINKETS_SAVESET")
        elseif button == "RightButton" then
            StaticPopup_Show("GRAMTRINKETS_DELETESET", self.set.name, nil, self.set)
        else
            ns.WearSet(self.set)
            menu:Hide()
        end
    end)
    b:SetScript("OnEnter", function(self)
        if self.isSave then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.set.name, 1, 0.31, 0.64)
        GameTooltip:AddLine("Click: wear this pair", 1, 1, 1)
        GameTooltip:AddLine("Right-click: delete", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = b
    return b
end

local function ItemIcon(id)
    if not id then return "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" end
    local tex = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    return tex or 134400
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
        r.i1:Show(); r.i2:Show()
        r.i1.tex:SetTexture(ItemIcon(s.id13)); r.i2.tex:SetTexture(ItemIcon(s.id14))
        r.label:SetText(s.name)
        local worn = IsWorn(s)
        local c = worn and ns.ACCENT or ns.TEXT
        r.label:SetTextColor(c[1], c[2], c[3])
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 1, -(26 + (i - 1) * ROW_H))
        r:SetPoint("TOPRIGHT", -1, -(26 + (i - 1) * ROW_H))
        r:Show()
    end
    local save = Row(n + 1)
    save.isSave, save.set = true, nil
    save.i1:Hide(); save.i2:Hide()
    save.label:SetText("|cffff4fa3+|r  Save what I'm wearing")
    save.label:SetTextColor(ns.MUTED[1], ns.MUTED[2], ns.MUTED[3])
    save:ClearAllPoints()
    save:SetPoint("TOPLEFT", 1, -(26 + n * ROW_H))
    save:SetPoint("TOPRIGHT", -1, -(26 + n * ROW_H))
    save:Show()
    menu:SetSize(W, 26 + (n + 1) * ROW_H + 4)
end

function ns.ToggleSetsMenu(owner)
    if not menu then
        menu = CreateFrame("Frame", "GramTrinketsSets", UIParent)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        ns.Fill(menu, { 0.075, 0.078, 0.086 }, 0.97)
        ns.Border(menu, { 0, 0, 0 }, 1)
        local bar = ns.Tex(menu, "ARTWORK", ns.ACCENT, 1)
        bar:SetHeight(2); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1)
        menu.title = ns.Label(menu, 11, ns.MUTED, "TRINKET SETS")
        menu.title:SetPoint("TOPLEFT", 8, -9)
        tinsert(UISpecialFrames, "GramTrinketsSets")
        menu:Hide()
    end
    if menu:IsShown() then menu:Hide(); return end
    if ns.HideFlyout then ns.HideFlyout() end
    menu:ClearAllPoints()
    local anchor = owner or _G.GramTrinketsBar or UIParent
    menu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
    menu:Show()
    ns.RefreshSetsMenu()
end

-- close the list when clicking somewhere else
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "GLOBAL_MOUSE_DOWN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if queued then C_Timer.After(0.2, function() ns.WearSet(queued) end) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        ns.RefreshSetsMenu()
    elseif menu and menu:IsShown() and not menu:IsMouseOver() then
        local bar = _G.GramTrinketsBar
        if not (bar and bar:IsMouseOver()) and not (StaticPopup_Visible and StaticPopup_Visible("GRAMTRINKETS_SAVESET")) then
            menu:Hide()
        end
    end
end)
