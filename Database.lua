local _, ns = ...

local DB = {}
ns.DB = DB

-- Normalize subzone/zone strings for resilient matching across locales
function DB.NormalizeName(text)
    if not text or text == "" then
        return ""
    end
    local s = string.lower(text)
    -- Trim leading/trailing whitespace
    s = s:match("^%s*(.-)%s*$") or s
    -- Strip common German/English leading articles
    s = s:gsub("^die%s+", "")
    s = s:gsub("^der%s+", "")
    s = s:gsub("^das%s+", "")
    s = s:gsub("^the%s+", "")
    return s
end

-- Supported battleground definitions
-- Keyed by internal ID; matched either by uiMapID or normalized zone name
DB.Battlegrounds = {
    ARATHI = {
        id = "ARATHI",
        displayName = "Arathi Basin",
        mapIDs = {
            [1461] = true,
            [93] = true,
        },
        zonePatterns = {
            "arathi basin",
            "arathibecken",
        },
        -- Subzone (normalized) -> English uppercase callout name
        bases = {
            ["stables"] = "STABLES",
            ["ställe"] = "STABLES",
            ["stall"] = "STABLES",

            ["blacksmith"] = "BLACKSMITH",
            ["schmiede"] = "BLACKSMITH",

            ["lumber mill"] = "LUMBER MILL",
            ["sägewerk"] = "LUMBER MILL",

            ["gold mine"] = "GOLD MINE",
            ["goldmine"] = "GOLD MINE",
            ["mine"] = "GOLD MINE",

            ["farm"] = "FARM",
            ["hof"] = "FARM",
        },
        -- Static fallback normalized coordinates (0..1) if C_AreaPoiInfo yields no base POIs
        fallbackCoords = {
            { name = "STABLES",     x = 0.374, y = 0.295 },
            { name = "BLACKSMITH",  x = 0.462, y = 0.453 },
            { name = "LUMBER MILL", x = 0.403, y = 0.562 },
            { name = "GOLD MINE",   x = 0.574, y = 0.308 },
            { name = "FARM",        x = 0.558, y = 0.600 },
        },
    },

    DARKSPEAR = {
        id = "DARKSPEAR",
        displayName = "Darkspear Islands",
        mapIDs = {
            -- Will be populated once captured in-game via /cti dev
        },
        zonePatterns = {
            "darkspear",
        },
        bases = {
            ["shipwreck cove"] = "SHIPWRECK COVE",
            ["schiffbruchbucht"] = "SHIPWRECK COVE",
            ["schiffbruchgrotte"] = "SHIPWRECK COVE",
            ["schiffswrackbucht"] = "SHIPWRECK COVE",

            ["abandoned tower"] = "ABANDONED TOWER",
            ["verlassener turm"] = "ABANDONED TOWER",
            ["verlassene turm"] = "ABANDONED TOWER",

            ["ruins"] = "RUINS",
            ["ruinen"] = "RUINS",

            ["camp"] = "CAMP",
            ["lager"] = "CAMP",

            ["darkspear flag"] = "FLAG",
            ["darkspear-flagge"] = "FLAG",
            ["darkspear flagge"] = "FLAG",
            ["flag"] = "FLAG",
            ["flagge"] = "FLAG",
        },
        -- Approximate normalized coordinates (0..1) from map percentages; refined via /cti dev if needed
        fallbackCoords = {
            { name = "ABANDONED TOWER", x = 0.616, y = 0.452 },
            { name = "CAMP",            x = 0.421, y = 0.624 },
            { name = "RUINS",           x = 0.613, y = 0.621 },
            { name = "SHIPWRECK COVE",  x = 0.415, y = 0.434 },
            { name = "FLAG",            x = 0.511, y = 0.524 },
        },
    },
}

-- Resolve a battleground entry from uiMapID and/or zone name
function DB.FindBattleground(mapID, zoneText)
    if mapID then
        for _, bg in pairs(DB.Battlegrounds) do
            if bg.mapIDs[mapID] then
                return bg
            end
        end
    end

    local normZone = DB.NormalizeName(zoneText)
    if normZone ~= "" then
        for _, bg in pairs(DB.Battlegrounds) do
            for _, pattern in ipairs(bg.zonePatterns) do
                if normZone:find(pattern, 1, true) then
                    return bg
                end
            end
        end
    end

    return nil
end
