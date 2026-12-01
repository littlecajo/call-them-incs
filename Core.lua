local addonName, ns = ...

local Core = {}
ns.Core = Core

local DB = ns.DB

local DEFAULTS = {
    locked = false,
    scale = 1.0,
    channel = "AUTO", -- "AUTO" | "INSTANCE_CHAT" | "RAID" | "BATTLEGROUND"
    devMode = false,
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = -180,
    devLog = {},
}

-- Runtime state (no polling; updated strictly via events)
Core.activeBG = nil
Core.activeMapID = nil
Core.cachedPOIs = {} -- { { name = "CAMP", x = 0.5, y = 0.5 }, ... }
Core.testMode = false

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7[CallThemIncs]|r " .. tostring(msg))
end
Core.Print = Print

local function InitSavedVariables()
    if type(CallThemIncsDB) ~= "table" then
        CallThemIncsDB = {}
    end
    for k, v in pairs(DEFAULTS) do
        if CallThemIncsDB[k] == nil then
            if type(v) == "table" then
                CallThemIncsDB[k] = {}
            else
                CallThemIncsDB[k] = v
            end
        end
    end
end

local function GetPlayerMapAndPos()
    if not (C_Map and C_Map.GetBestMapForUnit) then
        return nil, nil, nil
    end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then
        return nil, nil, nil
    end
    if C_Map.GetPlayerMapPosition then
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        if pos then
            local x, y
            if pos.GetXY then
                x, y = pos:GetXY()
            else
                x, y = pos.x, pos.y
            end
            return mapID, x, y
        end
    end
    return mapID, nil, nil
end

-- Try to fetch base POI coordinates dynamically from the map API once per BG entry
local function CacheMapPOIs(bg, mapID)
    wipe(Core.cachedPOIs)
    if not (bg and mapID and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap and C_AreaPoiInfo.GetAreaPOIInfo) then
        return
    end

    local ok, poiIDs = pcall(C_AreaPoiInfo.GetAreaPOIForMap, mapID)
    if not ok or type(poiIDs) ~= "table" then
        return
    end

    local seen = {}
    for _, poiID in ipairs(poiIDs) do
        local infoOk, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, mapID, poiID)
        if infoOk and info and info.name and info.position then
            local norm = DB.NormalizeName(info.name)
            local engName = bg.bases[norm]
            if engName and not seen[engName] then
                local x, y
                if info.position.GetXY then
                    x, y = info.position:GetXY()
                else
                    x, y = info.position.x, info.position.y
                end
                if x and y then
                    seen[engName] = true
                    table.insert(Core.cachedPOIs, { name = engName, x = x, y = y })
                end
            end
        end
    end
end

local function UpdateBattlegroundState()
    local inInstance, instanceType = IsInInstance()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
    local realZone = GetRealZoneText and GetRealZoneText() or ""
    local mapName = ""
    if mapID and C_Map and C_Map.GetMapInfo then
        local mapInfo = C_Map.GetMapInfo(mapID)
        if mapInfo and mapInfo.name then
            mapName = mapInfo.name
        end
    end

    local bg = nil
    if inInstance and instanceType == "pvp" then
        bg = DB.FindBattleground(mapID, realZone ~= "" and realZone or mapName)
    end

    local bgChanged = (bg ~= Core.activeBG) or (mapID ~= Core.activeMapID)
    Core.activeBG = bg
    Core.activeMapID = mapID

    if bg and bgChanged then
        CacheMapPOIs(bg, mapID)
    elseif not bg then
        wipe(Core.cachedPOIs)
    end

    if ns.UI and ns.UI.RefreshVisibility then
        ns.UI.RefreshVisibility()
    end
end

function Core.ResolveChatChannel()
    local pref = CallThemIncsDB and CallThemIncsDB.channel or "AUTO"
    if pref ~= "AUTO" then
        return pref
    end

    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid and IsInRaid() then
        return "RAID"
    end
    if IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

local function FindNearestBase(bg, x, y)
    if not (bg and x and y) then
        return nil
    end

    local candidates = (#Core.cachedPOIs > 0) and Core.cachedPOIs or bg.fallbackCoords
    if not candidates or #candidates == 0 then
        return nil
    end

    local bestName = nil
    local bestDistSq = math.huge
    for _, entry in ipairs(candidates) do
        local dx = x - entry.x
        local dy = y - entry.y
        local distSq = dx * dx + dy * dy
        if distSq < bestDistSq then
            bestDistSq = distSq
            bestName = entry.name
        end
    end
    return bestName
end

-- Returns preposition ("AT" | "NEAR" | nil) and baseName (UPPERCASE English or fallback)
function Core.ResolveLocation()
    local bg = Core.activeBG
    local subZone = GetSubZoneText and GetSubZoneText() or ""
    if subZone == "" and GetMinimapZoneText then
        local mini = GetMinimapZoneText()
        local real = GetRealZoneText and GetRealZoneText() or ""
        if mini ~= "" and mini ~= real then
            subZone = mini
        end
    end

    if bg and subZone ~= "" then
        local norm = DB.NormalizeName(subZone)
        local eng = bg.bases[norm]
        if eng then
            return "AT", eng
        end
    end

    -- Between bases (empty or unknown subzone): try nearest base by player coordinates
    if bg then
        local _, x, y = GetPlayerMapAndPos()
        local nearest = FindNearestBase(bg, x, y)
        if nearest then
            return "NEAR", nearest
        end
    end

    -- Fallback to client subzone language if non-empty
    if subZone ~= "" then
        return "AT", string.upper(subZone)
    end

    return nil, nil
end

function Core.SendCallout(countLabel)
    local prep, baseName = Core.ResolveLocation()
    local msg
    if prep and baseName then
        msg = string.format("INCOMING %s %s %s", countLabel, prep, baseName)
    else
        msg = string.format("INCOMING %s", countLabel)
    end

    local channel = Core.ResolveChatChannel()
    local sendFn = SendChatMessage or (C_ChatInfo and C_ChatInfo.SendChatMessage)

    if channel and sendFn then
        sendFn(msg, channel)
    else
        -- Outside a group (e.g. /cti test) -> local preview instead of erroring
        Print("Preview: " .. msg)
    end
end

-- Dev capture: records exact mapID, zone/subzone strings, coordinates, and AreaPOIs to SavedVariables
function Core.CaptureDevSnapshot(label)
    local inInstance, instanceType = IsInInstance()
    local mapID, x, y = GetPlayerMapAndPos()
    local mapName = ""
    if mapID and C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(mapID)
        if info and info.name then
            mapName = info.name
        end
    end

    local pois = {}
    if mapID and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap and C_AreaPoiInfo.GetAreaPOIInfo then
        local ok, poiIDs = pcall(C_AreaPoiInfo.GetAreaPOIForMap, mapID)
        if ok and type(poiIDs) == "table" then
            for _, poiID in ipairs(poiIDs) do
                local infoOk, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, mapID, poiID)
                if infoOk and info then
                    local px, py
                    if info.position then
                        if info.position.GetXY then
                            px, py = info.position:GetXY()
                        else
                            px, py = info.position.x, info.position.y
                        end
                    end
                    table.insert(pois, {
                        poiID = poiID,
                        name = info.name,
                        x = px and tonumber(string.format("%.4f", px)) or nil,
                        y = py and tonumber(string.format("%.4f", py)) or nil,
                    })
                end
            end
        end
    end

    local snapshot = {
        timestamp = date and date("%Y-%m-%d %H:%M:%S") or "",
        label = label or "",
        locale = GetLocale and GetLocale() or "",
        inInstance = inInstance,
        instanceType = instanceType,
        mapID = mapID,
        mapName = mapName,
        realZone = GetRealZoneText and GetRealZoneText() or "",
        subZone = GetSubZoneText and GetSubZoneText() or "",
        minimapZone = GetMinimapZoneText and GetMinimapZoneText() or "",
        x = x and tonumber(string.format("%.4f", x)) or nil,
        y = y and tonumber(string.format("%.4f", y)) or nil,
        inRaid = IsInRaid and IsInRaid() or false,
        inInstanceGroup = (IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) or false,
        detectedChannel = Core.ResolveChatChannel(),
        areaPOIs = pois,
    }

    table.insert(CallThemIncsDB.devLog, snapshot)
    Print(string.format(
        "Captured #%d | mapID=%s | zone='%s' | sub='%s' | pos=(%s, %s) | POIs=%d",
        #CallThemIncsDB.devLog,
        tostring(mapID),
        snapshot.realZone,
        snapshot.subZone,
        tostring(snapshot.x),
        tostring(snapshot.y),
        #pois
    ))
end

local function PrintDebugInfo()
    local inInstance, instanceType = IsInInstance()
    local mapID, x, y = GetPlayerMapAndPos()
    local realZone = GetRealZoneText and GetRealZoneText() or ""
    local subZone = GetSubZoneText and GetSubZoneText() or ""
    local miniZone = GetMinimapZoneText and GetMinimapZoneText() or ""
    local prep, baseName = Core.ResolveLocation()

    Print(string.format("inInstance=%s (%s) | mapID=%s | BG=%s",
        tostring(inInstance), tostring(instanceType), tostring(mapID),
        Core.activeBG and Core.activeBG.displayName or "none"))
    Print(string.format("realZone='%s' | subZone='%s' | minimap='%s'", realZone, subZone, miniZone))
    Print(string.format("pos=(%s, %s) | cachedPOIs=%d | resolved='%s %s'",
        x and string.format("%.4f", x) or "nil",
        y and string.format("%.4f", y) or "nil",
        #Core.cachedPOIs,
        tostring(prep), tostring(baseName)))
    Print(string.format("channelPref=%s | resolvedChannel=%s",
        tostring(CallThemIncsDB.channel), tostring(Core.ResolveChatChannel())))
    if ns.UI and ns.UI.GetDebugState then
        Print("UI: " .. ns.UI.GetDebugState())
    end
end

-- Slash commands
SLASH_CALLTHEMINCS1 = "/cti"
SLASH_CALLTHEMINCS2 = "/callthemincs"
SlashCmdList["CALLTHEMINCS"] = function(rawMsg)
    local cmd, arg = string.match(rawMsg or "", "^%s*(%S+)%s*(.-)%s*$")
    cmd = cmd and string.lower(cmd) or ""

    if cmd == "lock" then
        CallThemIncsDB.locked = not CallThemIncsDB.locked
        Print(CallThemIncsDB.locked and "Position gesperrt." or "Position entsperrt (Shift+Drag oder Drag zum Verschieben).")
    elseif cmd == "scale" then
        local num = tonumber(arg)
        if num and num >= 0.7 and num <= 1.5 then
            CallThemIncsDB.scale = num
            if ns.UI and ns.UI.ApplySettings then
                ns.UI.ApplySettings()
            end
            Print("Skalierung gesetzt auf " .. string.format("%.2f", num))
        else
            Print("Nutzung: /cti scale <0.7 - 1.5>")
        end
    elseif cmd == "channel" then
        local c = string.lower(arg or "")
        local map = {
            auto = "AUTO",
            instance = "INSTANCE_CHAT",
            raid = "RAID",
            bg = "BATTLEGROUND",
        }
        if map[c] then
            CallThemIncsDB.channel = map[c]
            Print("Chat-Channel gesetzt auf: " .. CallThemIncsDB.channel)
        else
            Print("Nutzung: /cti channel <auto|instance|raid|bg>")
        end
    elseif cmd == "test" then
        Core.testMode = not Core.testMode
        if ns.UI then
            if ns.UI.IsCreated and not ns.UI.IsCreated() and ns.UI.Create then
                InitSavedVariables()
                local ok, err = pcall(ns.UI.Create)
                if not ok then
                    Print("UI.Create Fehler: " .. tostring(err))
                end
            end
            if ns.UI.RefreshVisibility then
                local ok, err = pcall(ns.UI.RefreshVisibility)
                if not ok then
                    Print("RefreshVisibility Fehler: " .. tostring(err))
                end
            end
        end
        Print(Core.testMode and "Test-Modus AN." or "Test-Modus AUS.")
        if Core.testMode then
            PrintDebugInfo()
            Core.CaptureDevSnapshot("test")
        end
    elseif cmd == "dev" then
        CallThemIncsDB.devMode = not CallThemIncsDB.devMode
        if ns.UI and ns.UI.ApplySettings then
            ns.UI.ApplySettings()
        end
        Print(CallThemIncsDB.devMode and "Dev-Capture-Button AN." or "Dev-Capture-Button AUS.")
    elseif cmd == "cap" or cmd == "capture" then
        Core.CaptureDevSnapshot(arg)
    elseif cmd == "clearlog" then
        wipe(CallThemIncsDB.devLog)
        Print("Dev-Log geleert.")
    elseif cmd == "debug" then
        PrintDebugInfo()
    else
        Print("Befehle: /cti test | lock | scale <0.7-1.5> | channel <auto|instance|raid|bg> | dev | cap [label] | debug")
    end
end

-- Event frame
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("MINIMAP_ZONE_CHANGED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            InitSavedVariables()
            if ns.UI and ns.UI.Create then
                ns.UI.Create()
            end
        end
        return
    end

    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        UpdateBattlegroundState()
    elseif event == "ZONE_CHANGED" or event == "MINIMAP_ZONE_CHANGED" then
        -- No-op unless we need to refresh anything; location is resolved on click for zero overhead
    end
end)
