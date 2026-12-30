ScriptHost:LoadScript("scripts/itemMaps.lua")

local reqKeyItemMap = {
    act_1_boss_unlock_requirement = "act1req",
    act_2_boss_unlock_requirement = "act2req",
    act_3_boss_unlock_requirement = "act3req",
    act_4_boss_unlock_requirement = "act4req",
    act_5_boss_unlock_requirement = "act5req",
    act_6_boss_unlock_requirement = "act6req",
    act_7_boss_unlock_requirement = "act7req",
}

function string.trim(str)
    return str:match("^%s*(.-)%s*$")

end

---@param index number
---@param itemID number
---@param itemName string
local onItem = function(index, itemID, itemName)
    if RD_Maps.IgnoreItems[itemID] then
        return
    end

    print("RD: received item: id:" .. itemID .. "; name:" .. itemName)

    local item = Tracker:FindObjectForCode(tostring(itemID))
    ---@cast item JsonItem
    if item ~= nil then
        item.Active = true
    end

end

local onLocation = function(locationId, locationName)
    print("RD: Location received: " .. locationName)

    -- Rhythm weightlifter
    local WeightLifterLocation = RD_Maps.WeightLifterLocationMap[locationId]
    if WeightLifterLocation ~= nil then
        local weightLifterRank = Tracker:FindObjectForCode("@5-B1 - Rhythm Weightlifter/Stage " .. tostring(WeightLifterLocation) .. " Clear")
        ---@cast weightLifterRank LocationSection
        if weightLifterRank ~= nil then
            weightLifterRank.AvailableChestCount = 0
        end
        return
    end


    local locationStr = tostring(locationId)

    local mapping = RD_Maps.LocationLevelMap[locationStr]
    if mapping == nil then
        print("RD: Location did not exist in location map: " .. locationStr)
        return
    end

    local levelName = RD_Maps.LevelNames[mapping.level]
    if levelName == nil then
        print("RD: Level name could not be found for level: " .. mapping.level)
        return
    end

    local rankName = RD_Maps.LevelRanks[mapping.rank]
    if mapping.isBoss then
        rankName = RD_Maps.BossRanks[mapping.rank]
    end

    local levelRank = Tracker:FindObjectForCode("@" .. levelName .. "/" .. rankName)
    ---@cast levelRank LocationSection
    if levelRank ~= nil then
        levelRank.AvailableChestCount = 0
    else
        print("RD: Location object was not found in tracker: " .. "@" .. levelName .. "/" .. rankName)
    end
end

---@param data { [string]: any }
local onClear = function(data)
    Reset()

    for key, value in pairs(data) do
        print("RD: slot data: key: " .. key .. "; value: " .. tostring(value))

        if key == "end_goal" then
            local goalSelector = Tracker:FindObjectForCode("end_goal")
            ---@cast goalSelector JsonItem
            if goalSelector ~= nil then
                -- 0 = Helping Hands, 1 = All B Rank, 2 = All A Rank, 3 = All S Rank
                goalSelector.CurrentStage = value
            end
        end

        if reqKeyItemMap[key] ~= nil then
            local reqObject = Tracker:FindObjectForCode(reqKeyItemMap[key])
            ---@cast reqObject JsonItem
            if reqObject ~= nil then
                reqObject.AcquiredCount = value
            end
        end

        if key == "perfect_rank_locations" then
            local rankLocObj = Tracker:FindObjectForCode("perfect_rank")
            ---@cast rankLocObj JsonItem
            if rankLocObj ~= nil then
                rankLocObj.Active = value == 1
            end
        end

        if key == "boss_unlock_requirement" then
            local bossReqObject = Tracker:FindObjectForCode("boss_requirement")
            ---@cast bossReqObject JsonItem
            if bossReqObject ~= nil then
                bossReqObject.CurrentStage = value
            end
        end
    end

end

function Reset()
    print("RD: Resetting state")

    -- Reset regular locations
    for location, _ in pairs(RD_Maps.LocationLevelMap) do
        local mapping = RD_Maps.LocationLevelMap[location]
        if mapping == nil then
            print("RD: Location did not exist in location map: " .. location)
            return
        end

        local levelName = RD_Maps.LevelNames[mapping.level]
        if levelName == nil then
            print("RD: Level name could not be found for level: " .. mapping.level)
            return
        end

        local rankName = RD_Maps.LevelRanks[mapping.rank]
        if mapping.isBoss then
            rankName = RD_Maps.BossRanks[mapping.rank]
        end

        local levelRank = Tracker:FindObjectForCode("@" .. levelName .. "/" .. rankName)
        ---@cast levelRank LocationSection
        if levelRank ~= nil then
            levelRank.AvailableChestCount = 1
        else
            print("RD: Location object was not found in tracker: " .. "@" .. levelName .. "/" .. rankName)
        end
    end

    -- Reset weightlifter locations
    for location, _ in pairs(RD_Maps.WeightLifterLocationMap) do
        local WeightLifterLocation = RD_Maps.WeightLifterLocationMap[location]
        if WeightLifterLocation ~= nil then
            local weightLifterRank = Tracker:FindObjectForCode("@5-B1 - Rhythm Weightlifter/Stage " .. tostring(WeightLifterLocation) .. " Clear")
            ---@cast weightLifterRank LocationSection
            if weightLifterRank ~= nil then
                weightLifterRank.AvailableChestCount = 1
            end
        end
    end

    -- Reset items
    for itemId, _ in pairs(RD_Maps.LevelNames) do
        if tonumber(itemId) ~= nil then
            local item = Tracker:FindObjectForCode(tostring(itemId))
            ---@cast item JsonItem
            if item ~= nil then
                item.Active = false
            end
        end
    end

    print("RD: Reset complete")

end

---@param chapter string
function GetChapterLevelInfo(chapter)
    local requirement = Tracker:ProviderCountForCode("act" .. chapter .. "req")

    local bossReqObj = Tracker:FindObjectForCode("boss_requirement")
    ---@cast bossReqObj JsonItem
    local rankBeatRequirement = 0
    if bossReqObj ~= nil then
        ---@cast bossReqObj.CurrentStage integer
        rankBeatRequirement = bossReqObj.CurrentStage
    end

    local levelsUnlocked = 0
    local levelsCompleted = 0
    for _, levelCode in pairs(RD_Maps.BossLevels[tonumber(chapter)]) do
        local levelName = RD_Maps.LevelNames[levelCode]
        local rankName = RD_Maps.LevelRanks[rankBeatRequirement]
        if RD_Maps.HasBossLocations[levelCode] ~= nil then
            rankName = RD_Maps.BossRanks[rankBeatRequirement]
        end

        local levelRankLocation = Tracker:FindObjectForCode("@" .. levelName .. "/" .. rankName)
        ---@cast levelRankLocation LocationSection
        if levelRankLocation ~= nil then
            if levelRankLocation.AccessibilityLevel == AccessibilityLevel.Cleared then
                levelsCompleted = levelsCompleted + 1
                levelsUnlocked = levelsUnlocked + 1
            end
            if levelRankLocation.AccessibilityLevel == AccessibilityLevel.Normal then
                levelsUnlocked = levelsUnlocked + 1
            end
        end
    end

    return {
        isInLogic = levelsUnlocked >= requirement,
        hasRequirementCompleted = levelsCompleted >= requirement,
    };
end

---@param chapter string
function IsBossInLogic(chapter)
    local info = GetChapterLevelInfo(chapter)
    return info.isInLogic
end

---@param chapter string
function IsBossUnlocked(chapter)
    local info = GetChapterLevelInfo(chapter)
    return info.hasRequirementCompleted
end

function HasAllBossesInLogic()
    return IsBossInLogic("1") and
        IsBossInLogic("2") and
        IsBossInLogic("3") and
        IsBossInLogic("4") and
        IsBossInLogic("5") and
        IsBossInLogic("6") and
        IsBossInLogic("7")
end

function HasAllBossesUnlocked()
    return IsBossUnlocked("1") and
        IsBossUnlocked("2") and
        IsBossUnlocked("3") and
        IsBossUnlocked("4") and
        IsBossUnlocked("5") and
        IsBossUnlocked("6") and
        IsBossUnlocked("7")
end

Archipelago:AddClearHandler("Clear", onClear)
Archipelago:AddItemHandler("Item", onItem)
Archipelago:AddLocationHandler("Location", onLocation)
print("Rhythm-Doctor archipelago setup completed")
