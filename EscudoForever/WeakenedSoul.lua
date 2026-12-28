local _, namespace = ...
local MEDIA = "Interface\\AddOns\\EscudoForever\\Media\\"
local ESTIMATED_DURATION = 15

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function PublicGUID(value)
    return not Secret(value) and type(value) == "string" and #value > 0 and #value <= 256
end

function namespace.CreateWeakenedSoulBar(bar)
    local frame = CreateFrame("StatusBar", nil, bar.opacityLayer)
    frame:SetAllPoints(bar.track)
    namespace.StyleDurationRail(frame,
        MEDIA .. (bar.unit == "player" and "rail_inner_left.tga" or "rail_inner_right.tga"), 0.76, 0.57, 1)
    namespace.EnablePublicDurationClock(frame, ESTIMATED_DURATION)
    frame:Hide()
    return frame
end

function namespace.CreateWeakenedSoulTracker()
    local records, playerGUID = {}, nil
    local tracker = {}

    function tracker:Clear()
        records, playerGUID = {}, nil
    end

    -- This is a cast-based estimate, not a reading of the actual debuff.
    function tracker:Record(unit, guid, successAt)
        if Secret(unit) or (unit ~= "player" and unit ~= "target") or not PublicGUID(guid)
            or Secret(successAt) or type(successAt) ~= "number" or successAt ~= successAt then return end
        local now = GetTime()
        if successAt > now or successAt < now - ESTIMATED_DURATION then return end
        local count = 0
        for key, expires in pairs(records) do
            if expires <= now then records[key] = nil else count = count + 1 end
        end
        if count >= 128 and not records[guid] then return end
        records[guid] = successAt + ESTIMATED_DURATION
        if unit == "player" then playerGUID = guid end
    end

    function tracker:Update(bar, enabled, previewUntil)
        local frame = bar.weakenedSoul
        if not frame then return end
        if enabled ~= true then frame:Hide(); return end
        local now = GetTime()
        if not Secret(previewUntil) and type(previewUntil) == "number"
            and previewUntil > now and not InCombatLockdown() then
            namespace.SetPublicDurationExpiry(frame, math.min(previewUntil, now + ESTIMATED_DURATION))
            return
        end
        local guid = playerGUID
        if bar.unit == "target" then
            local ok, identity = pcall(UnitGUID, "target")
            if not ok or not PublicGUID(identity) then frame:Hide(); return end
            guid = identity
        end
        local expires = guid and records[guid]
        if not expires or expires <= now then frame:Hide(); return end
        namespace.SetPublicDurationExpiry(frame, expires)
    end

    return tracker
end
