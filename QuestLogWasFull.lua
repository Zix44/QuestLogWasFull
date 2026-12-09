local addonName, ns = ...

-- Private namespace state and constants
ns.pins = {}
ns.PIN_SIZE = 18
ns.PIN_FRAME_STRATA = "HIGH"
ns.PIN_FRAME_LEVEL = 2000

-- Helper to resolve sub-zones/micro-dungeons up to the main Zone mapID
function ns:GetZoneMapID(mapID)
    if not mapID then return nil end
    local mapInfo = C_Map.GetMapInfo(mapID)
    while mapInfo and mapInfo.mapType and mapInfo.mapType > Enum.UIMapType.Zone do
        if not mapInfo.parentMapID or mapInfo.parentMapID == 0 then
            break
        end
        mapID = mapInfo.parentMapID
        mapInfo = C_Map.GetMapInfo(mapID)
    end
    return mapID
end


-- Creates or reuses a pooled map pin button
function ns:GetPinButton(index)
    if not self.pins[index] then
        local btn = CreateFrame("Button", nil, WorldMapFrame:GetCanvas())
        btn:SetSize(self.PIN_SIZE, self.PIN_SIZE)
        btn:SetFrameStrata(self.PIN_FRAME_STRATA)
        btn:SetFrameLevel(self.PIN_FRAME_LEVEL)

        local tex = btn:CreateTexture(nil, "OVERLAY", nil, 7)
        tex:SetAllPoints(btn)
        tex:SetAtlas("QuestNormal", false)
        btn.tex = tex

        btn:SetScript("OnEnter", function(pinBtn)
            GameTooltip:SetOwner(pinBtn, "ANCHOR_RIGHT")
            GameTooltip:SetText(pinBtn.noteText, 1, 1, 1, 1, true)
            GameTooltip:AddLine("Right-click to delete", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)

        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        btn:RegisterForClicks("RightButtonUp")
        btn:SetScript("OnClick", function(pinBtn)
            self:RemovePin(pinBtn.noteIndex)
        end)

        self.pins[index] = btn
    end

    return self.pins[index]
end

-- Adds a new note to SavedVariables and updates the map
function ns:AddPin(mapID, x, y, text)
    table.insert(QuestLogWasFullDB, {
        mapID = mapID,
        x = x,
        y = y,
        text = text,
    })

    print(string.format("|cffffd100%s:|r Pinned \"%s\" at %.1f, %.1f", addonName, text, x * 100, y * 100))
    self:RefreshPins()
end

-- Removes a note by index and updates the map
function ns:RemovePin(index)
    if not index or not QuestLogWasFullDB[index] then return end
    table.remove(QuestLogWasFullDB, index)
    GameTooltip:Hide()
    self:RefreshPins()
end

-- Draws all saved pins matching the currently viewed World Map zone
function ns:RefreshPins()
    for _, btn in ipairs(self.pins) do
        btn:Hide()
    end

    if not WorldMapFrame:IsShown() or not QuestLogWasFullDB then return end

    local currentMapID = WorldMapFrame:GetMapID()
    local canvas = WorldMapFrame:GetCanvas()
    local width, height = canvas:GetSize()
    local shownCount = 0

    for i, note in ipairs(QuestLogWasFullDB) do
        if note.mapID == currentMapID then
            shownCount = shownCount + 1
            local btn = self:GetPinButton(shownCount)
            btn.noteText = note.text
            btn.noteIndex = i
            btn:ClearAllPoints()
            btn:SetPoint("CENTER", canvas, "TOPLEFT", note.x * width, -note.y * height)
            btn:SetFrameStrata(self.PIN_FRAME_STRATA)
            btn:SetFrameLevel(self.PIN_FRAME_LEVEL + shownCount)
            btn.tex:SetAtlas("QuestNormal", false)
            btn.tex:Show()
            btn:Show()
        end
    end
end

-- Slash command handler (/qlwf <note>)
function ns:HandleSlashCommand(msg)
    local text = strtrim(msg or "")
    if text == "" then
        print(string.format("|cffffd100%s:|r Usage: /qlwf <note text>", addonName))
        return
    end

    local rawMapID = C_Map.GetBestMapForUnit("player")
    local mapID = self:GetZoneMapID(rawMapID)
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")

    if not pos then
        print(string.format("|cffffd100%s:|r Cannot place map pins inside instances.", addonName))
        return
    end

    local x, y = pos:GetXY()
    self:AddPin(mapID, x, y, text)
end


-- Initialization and event wiring
function ns:Init()
    QuestLogWasFullDB = QuestLogWasFullDB or {}

    hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
        self:RefreshPins()
    end)

    WorldMapFrame:HookScript("OnShow", function()
        self:RefreshPins()
    end)

    SLASH_QUESTLOGWASFULL1 = "/qlwf"
    SlashCmdList["QUESTLOGWASFULL"] = function(msg)
        self:HandleSlashCommand(msg)
    end
end

-- Private event frame
ns.eventFrame = CreateFrame("Frame")
ns.eventFrame:RegisterEvent("ADDON_LOADED")
ns.eventFrame:SetScript("OnEvent", function(_, _, loadedAddon)
    if loadedAddon ~= addonName then return end
    ns:Init()
end)
