-- Priest Shield Forever: native absorb rendering for the Forever 1.60.1 client.
-- Secret values flow ONLY to native display APIs. Never derive damage from them.
local ADDON, namespace = ...
local L = namespace.L
local VERSION = "1.0.0-octowow.3"
local db, options, minimapButton, inactiveReason
local Update
local castTracker
local weakenedSoulTracker
local octoTracker
local castLog = {} -- last shield cast, for /efshield diag
local bars = {}
local previewUntil = 0
local elapsed = 0
local CURVE_TEXTURE = "Interface\\AddOns\\EscudoForever\\Media\\rectangles_right.tga"
local MIRRORED_TEXTURE = "Interface\\AddOns\\EscudoForever\\Media\\rectangles_left.tga"
local LOW_FRACTION = 0.25
local SHIELD_COLOR = { 1, 0.96, 0.38 }
-- Bottom capsule centers are 102.24/256 and its mirror in the original masks.
local FOOT_CENTER_OFFSET = 0.100625
local shieldReferences = {}
local shieldReferenceCount = 0
local defaults = {
    locked = true, width = 48, height = 180, opacity = 1, textSize = 14,
    showWeakenedSoul = false,
    player = { x = -95, y = 12, reference = 1000 },
    target = { x = 95, y = 12, reference = 1000 },
}

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function PlainNumber(value, low, high)
    return not Secret(value) and type(value) == "number"
        and value == value and value >= low and value <= high
end

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffb8ddff" .. L.NAME .. ":|r " .. message)
end

local function GetInactiveReason()
    if type(UnitClass) ~= "function" then return L.CLIENT_UNSUPPORTED end
    local ok, _, class = pcall(UnitClass, "player")
    if not ok or Secret(class) or type(class) ~= "string" then return L.CLIENT_UNSUPPORTED end
    if class ~= "PRIEST" then return L.PRIEST_ONLY end
    if type(UnitGetTotalAbsorbs) ~= "function"
        or not C_Spell or type(C_Spell.GetSpellName) ~= "function"
        or not C_UnitAuras or type(C_UnitAuras.GetAuraDataBySpellName) ~= "function" then
        return L.CLIENT_UNSUPPORTED
    end
end

local function InitializeSettings()
    if type(EscudoForeverDB) ~= "table" then EscudoForeverDB = {} end
    db = EscudoForeverDB
    local migrateLayout = db.layoutVersion ~= 2
    local compactStyle = db.styleVersion == 1
    local migrateStyle = db.styleVersion ~= 2
    local resetSize = migrateLayout or (migrateStyle and not compactStyle)
    if type(db.locked) ~= "boolean" then db.locked = defaults.locked end
    if type(db.showWeakenedSoul) ~= "boolean" then db.showWeakenedSoul = defaults.showWeakenedSoul end
    if resetSize or not PlainNumber(db.width, 12, 48) then db.width = defaults.width end
    if resetSize or not PlainNumber(db.height, 120, 320) then db.height = defaults.height end
    if not PlainNumber(db.opacity, 0.25, 1) then db.opacity = defaults.opacity end
    if not PlainNumber(db.textSize, 10, 22) then db.textSize = defaults.textSize end
    if compactStyle then
        if db.width == 14 then db.width = defaults.width end
        if db.height == 128 then db.height = defaults.height end
    end
    if db.artVersion ~= 1 and db.width == 34 and db.height == 132 then
        db.width, db.height = defaults.width, defaults.height
    end
    for _, unit in ipairs({ "player", "target" }) do
        if type(db[unit]) ~= "table" then db[unit] = {} end
        for key, value in pairs(defaults[unit]) do
            local low, high = -10000, 10000
            if key == "reference" then low, high = 1, 10000000 end
            if not PlainNumber(db[unit][key], low, high) then db[unit][key] = value end
        end
        local oldX = unit == "player" and -115 or 115
        if migrateLayout or (compactStyle and db[unit].x == oldX and db[unit].y == -35) then
            db[unit].x, db[unit].y = defaults[unit].x, defaults[unit].y
        end
    end
    if db.source ~= "native" then db.source = "octo" end
    for _, unit in ipairs({ "player", "target" }) do
        if not PlainNumber(db[unit].override, 1, 10000000) then db[unit].override = nil end
    end
    db.layoutVersion = 2
    db.styleVersion = 2
    db.artVersion = 1
end

local function IsFriendlyTarget()
    local exists = UnitExists("target")
    if Secret(exists) or exists ~= true then return false end
    local friendly = UnitCanAssist("player", "target")
    return not Secret(friendly) and friendly == true
end

local function ApplyPosition(bar)
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", db[bar.unit].x, db[bar.unit].y)
    -- Keep the existing anchor position when switching to the lateral timer.
    bar:SetSize(112, db.height + 70 + math.max(0, db.textSize - 14) * 3)
    bar.track:SetSize(db.width, db.height)
    bar.status:SetSize(db.width, db.height)
    bar.lowClip:SetSize(db.width, db.height * LOW_FRACTION)
    bar.lowStatus:SetSize(db.width, db.height)
    bar.opacityLayer:SetAlpha(db.opacity)
    bar.amount:ClearAllPoints()
    bar.amount:SetPoint("TOP", bar.track, "BOTTOM",
        (bar.unit == "player" and 1 or -1) * db.width * FOOT_CENTER_OFFSET, -4)
    bar.amount:SetFont(STANDARD_TEXT_FONT, db.textSize, "THICKOUTLINE")
    bar.title:SetFont(STANDARD_TEXT_FONT, math.max(9, db.textSize - 5), "OUTLINE")
    if bar.octoView then
        local ok, err = pcall(bar.octoView.Layout, bar.octoView, db)
        if not ok then namespace.Octo.lastError = tostring(err) end
    end
end

local function SetInteraction()
    local movable = not db.locked and not InCombatLockdown()
    for _, bar in pairs(bars) do
        bar:EnableMouse(movable)
        bar:SetBackdropBorderColor(0.9, 0.75, 0.42, movable and 0.75 or 0)
        bar:SetBackdropColor(0.035, 0.045, 0.07, movable and 0.35 or 0)
        if not movable then bar:StopMovingOrSizing() end
    end
end

local function Reference(bar)
    -- Use a separate public flag; branching on runtimeReference itself is unsafe.
    if bar.hasRuntimeReference then return bar.runtimeReference end
    return db[bar.unit].reference
end

local function ReadShieldApplication(unit)
    if not C_UnitAuras or type(C_UnitAuras.GetAuraDataBySpellName) ~= "function"
        or not C_Spell or type(C_Spell.GetSpellName) ~= "function" then return end
    local ok, name = pcall(C_Spell.GetSpellName, 17)
    if not ok or Secret(name) or type(name) ~= "string" then return end
    local found, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL")
    -- A nil/hidden aura does NOT prove that the shield was removed. Retain the
    -- previous application and maximum until a new public application is seen.
    if not found or Secret(aura) or type(aura) ~= "table" then return end
    if issecrettable and issecrettable(aura) then return end
    if not PlainNumber(aura.auraInstanceID, 1, 1000000000000)
        or not PlainNumber(aura.spellId, 1, 1000000000)
        or not PlainNumber(aura.expirationTime, 0.001, 1000000000000)
        or not PlainNumber(aura.duration, 0.001, 1000000000) then return end
    return aura
end

local function ReadLiveAmount(unit)
    if type(UnitGetTotalAbsorbs) ~= "function" then return false end
    local ok, amount = pcall(UnitGetTotalAbsorbs, unit)
    if not ok or (not Secret(amount) and type(amount) ~= "number") then return false end
    return true, amount
end

local function UpdateAutomaticReference(bar)
    -- A confirmed allied cast may precede the recipient's absorb update. Its
    -- event-correlated capture owns the reference while pending; an aura timer
    -- must not snapshot the recipient's old (possibly secret zero) amount.
    if bar.unit == "target" and castTracker and castTracker:HasPending("target") then return end
    local ok, guid = pcall(UnitGUID, bar.unit)
    -- Never use a secret identity as a table key, including for friendly units.
    -- Without a public target identity we cannot safely restore its old shield.
    if not ok or Secret(guid) or type(guid) ~= "string" then
        bar.trackedGuid = nil
        return
    end
    local alreadyTracked = bar.trackedGuid == guid
    bar.trackedGuid = guid
    local record = shieldReferences[guid]
    -- Restore a current reference even if this bar observed the record before
    -- another bar captured it. Manual changes update the record itself.
    if record and record.captured and record.expires > GetTime() then
        bar.runtimeReference = record.amount
        bar.hasRuntimeReference = true
        bar.autoRecord = record
    end
    local aura = ReadShieldApplication(bar.unit)
    if not aura then return end
    if record and record.source == "cast" then
        local startedAt = aura.expirationTime - aura.duration
        -- The cast snapshot already owns this application. A stale aura event
        -- or the same aura becoming readable after combat must not recalibrate
        -- the shield from its remaining (possibly damaged) amount.
        if startedAt <= record.castAt + 1 then
            if aura.spellId == record.spell and math.abs(startedAt - record.castAt) <= 1 then
                record.id = aura.auraInstanceID
                record.expires = aura.expirationTime
            end
            return
        end
        -- A genuinely later public application can use the original fallback.
    end
    local sameApplication = record and record.id == aura.auraInstanceID
        and record.spell == aura.spellId and record.expires == aura.expirationTime
    if not sameApplication then
        if shieldReferenceCount >= 128 then
            -- Bounded, session-only cache. Removing an entry never fills an old
            -- shield: the freshness check below still applies on rediscovery.
            shieldReferences = {}
            shieldReferenceCount = 0
        end
        if not shieldReferences[guid] then shieldReferenceCount = shieldReferenceCount + 1 end
        local age = GetTime() - (aura.expirationTime - aura.duration)
        record = { id = aura.auraInstanceID, spell = aura.spellId,
            expires = aura.expirationTime, captured = false,
            eligible = alreadyTracked and age >= -0.25 and age <= 1,
            captureOwner = bar, captureGeneration = bar.referenceGeneration }
        shieldReferences[guid] = record
    end
    if record.captured then
        bar.runtimeReference = record.amount
        bar.hasRuntimeReference = true
        bar.autoRecord = record
        return
    end
    bar.autoRecord = record
    if not record.eligible or record.captureOwner ~= bar then return end
    if record.captureGeneration ~= bar.referenceGeneration then
        record.eligible = false
        return
    end
    local age = GetTime() - (aura.expirationTime - aura.duration)
    if age < -0.25 or age > 1 then record.eligible = false; return end
    if record.pending or not C_Timer or type(C_Timer.After) ~= "function" then return end
    record.pending = true
    -- Aura and absorb events can arrive in either order. Wait one frame, then
    -- reread both before capturing; a public zero/error can retry within the
    -- freshness window. Secret amounts are never compared or transformed.
    C_Timer.After(0, function()
        record.pending = false
        if bar.unit == "target" and castTracker and castTracker:HasPending("target") then return end
        if shieldReferences[guid] ~= record or record.captured or not record.eligible then return end
        if bar.referenceGeneration ~= record.captureGeneration then
            record.eligible = false
            return
        end
        local identityOK, currentGuid = pcall(UnitGUID, bar.unit)
        if not identityOK or Secret(currentGuid) or type(currentGuid) ~= "string"
            or currentGuid ~= guid or bar.trackedGuid ~= guid then
            record.eligible = false
            return
        end
        local currentAura = ReadShieldApplication(bar.unit)
        if not currentAura then return end
        if currentAura.auraInstanceID ~= record.id or currentAura.spellId ~= record.spell
            or currentAura.expirationTime ~= record.expires then return end
        local currentAge = GetTime() - (currentAura.expirationTime - currentAura.duration)
        if currentAge < -0.25 or currentAge > 1 then record.eligible = false; return end
        local amountOK, amount = ReadLiveAmount(bar.unit)
        if not amountOK then return end
        if not Secret(amount) and not PlainNumber(amount, 1, 10000000) then return end
        record.amount = amount
        record.captured = true
        record.eligible = false
        bar.runtimeReference = amount
        bar.hasRuntimeReference = true
        bar.autoRecord = record
        if Update then Update() end
    end)
end

local function InitializeCastTracker()
    if type(EscudoForeverCreateCastReferenceTracker) ~= "function" then return end
    castTracker = EscudoForeverCreateCastReferenceTracker({
        IsSecret = Secret,
        GetTime = GetTime,
        UnitFullName = UnitFullName,
        UnitGUID = UnitGUID,
        UnitCanAssist = UnitCanAssist,
        GetNormalizedRealmName = GetNormalizedRealmName,
        GetGeneration = function(unit) return bars[unit].referenceGeneration or 0 end,
        GetReference = function(_, _, unit)
            -- Player traces update before SUCCEEDED. Allied casts instead use
            -- the recipient's correlated absorb event, which may arrive later.
            -- Both paths capture once; later damage does not recalibrate.
            -- Damage already processed can lower the snapshot, and other
            -- simultaneous absorbs are included. No rank formula is assumed.
            return ReadLiveAmount(unit)
        end,
        CastConfirmed = function(unit, guid, spellID, castGUID, successAt)
            castLog.confirmed = true
            if octoTracker then octoTracker:Record(guid, spellID, successAt) end
            local view = bars[unit].octoView
            if view then
                local ok, err = pcall(view.NewShield, view, spellID)
                if not ok then namespace.Octo.lastError = tostring(err) end
            end
            if db.showWeakenedSoul and weakenedSoulTracker then
                weakenedSoulTracker:Record(unit, guid, successAt)
            end
        end,
        ApplyReference = function(unit, guid, spellID, maximum, castGUID, successAt)
            local bar = bars[unit]
            local now = GetTime()
            local castAt = successAt or now
            if shieldReferenceCount >= 128 and not shieldReferences[guid] then
                shieldReferences, shieldReferenceCount = {}, 0
            end
            if not shieldReferences[guid] then shieldReferenceCount = shieldReferenceCount + 1 end
            local record = {
                source = "cast", spell = spellID, castAt = castAt, castGUID = castGUID,
                expires = castAt + 30, amount = maximum, captured = true, eligible = false,
            }
            -- Replacing the record also cancels any old deferred aura capture.
            shieldReferences[guid] = record
            bar.runtimeReference, bar.hasRuntimeReference = maximum, true
            bar.autoRecord, bar.trackedGuid = record, guid
            bar.lastCastSpellID, bar.lastCastAppliedAt, bar.lastCastGUID = spellID, now, castGUID
        end,
    })
end

local function RenderAmount(bar, amount, reference, forceVisible)
    -- Identical full-height native fills. The red one is clipped to the bottom
    -- quarter by a static viewport; Lua never computes a ratio from secrets.
    bar.status:SetMinMaxValues(0, reference)
    bar.lowStatus:SetMinMaxValues(0, reference)
    bar.status:SetValue(amount)
    bar.lowStatus:SetValue(amount)
    bar.amount:SetFormattedText("%d", amount)
    -- Native alpha clamps integer absorbs to [0, 1]. Never compare the secret
    -- to zero in Lua. Constant visual opacity lives in a separate child frame.
    if forceVisible then bar.absorbLayer:SetAlpha(1)
    else bar.absorbLayer:SetAlpha(amount) end
end

-- OctoWoW: capacity of the shield's rank while the buff is up. No remaining amount.
local function UpdateOctoBar(bar, preview)
    local view = bar.octoView
    local override = db[bar.unit].override

    if preview or (not db.locked and not InCombatLockdown()) then
        if view then view:SetShown(false) end
        RenderAmount(bar, 1000, 1000, true)
        local sample = namespace.Octo.GetCapacity(10901, override)
        bar.amount:SetFormattedText(L.OCTO_MAX, sample)
        return
    end

    bar.absorbLayer:SetAlpha(0)
    if not view then return end
    if bar.unit == "target" and not IsFriendlyTarget() then view:SetShown(false); return end
    -- The client's aura slots follow the buff and carry the number themselves.
    if view.native then
        if not InCombatLockdown() and namespace.Octo.ShieldMissing(bar.unit) then view:ResetDrain() end
        view:SetShown(true)
        return
    end

    local ok, guid = pcall(UnitGUID, bar.unit)
    local record = ok and octoTracker and octoTracker:Get(guid) or nil
    -- Without the client's aura slot, an early break is only visible when the
    -- client answers openly (out of combat).
    if record and not InCombatLockdown()
        and GetTime() - record.castAt > 1 and namespace.Octo.ShieldMissing(bar.unit) then
        octoTracker:Forget(guid)
        record = nil
    end

    local capacity = namespace.Octo.GetCapacity(record and record.spell, override)
    view:Render(record, capacity and string.format(L.OCTO_MAX, capacity) or L.OCTO_UNKNOWN)
    view:SetShown(record ~= nil)
end

local function UpdateBar(bar, preview)
    if db.source == "octo" then
        UpdateOctoBar(bar, preview)
        return
    end
    if bar.octoView then bar.octoView:SetShown(false) end
    local forceVisible = preview or (not db.locked and not InCombatLockdown())
    if preview then
        -- Keep observing real applications while the demonstration is visible.
        if type(UnitGetTotalAbsorbs) == "function"
            and (bar.unit == "player" or IsFriendlyTarget()) then
            local ok, amount = pcall(UnitGetTotalAbsorbs, bar.unit)
            if ok and (Secret(amount) or type(amount) == "number") then
                UpdateAutomaticReference(bar, amount)
            end
        end
        local remaining = previewUntil - GetTime()
        local amount
        if remaining > 10 then amount = bar.unit == "player" and 720 or 430
        elseif remaining > 5 then amount = bar.unit == "player" and 180 or 120
        else amount = 1000 end
        RenderAmount(bar, amount, 1000, true)
        return
    end

    local reference = Reference(bar)
    if bar.unit == "target" and not IsFriendlyTarget() then
        RenderAmount(bar, 0, reference, forceVisible)
        bar.amount:SetText("—")
        return
    end

    if type(UnitGetTotalAbsorbs) ~= "function" then
        RenderAmount(bar, 0, reference, forceVisible)
        bar.amount:SetText("—")
        return
    end
    local ok, amount = pcall(UnitGetTotalAbsorbs, bar.unit)
    if not ok then
        RenderAmount(bar, 0, reference, forceVisible)
        bar.amount:SetText("—")
        return
    end
    if not Secret(amount) and type(amount) ~= "number" then
        RenderAmount(bar, 0, reference, forceVisible)
        bar.amount:SetText("—")
        return
    end
    UpdateAutomaticReference(bar, amount)
    reference = Reference(bar)
    -- No `or 0`, comparisons, arithmetic or string.format on secret amounts.
    RenderAmount(bar, amount, reference, forceVisible)
end

Update = function()
    if not db or inactiveReason then return end
    local preview = GetTime() < previewUntil and not InCombatLockdown()
    UpdateBar(bars.player, preview)
    bars.target:SetShown(preview or IsInGroup())
    UpdateBar(bars.target, preview)
    if bars.player.auraTimer then bars.player.auraTimer:Update(preview and previewUntil or 0) end
    if bars.target.auraTimer then
        if preview or (IsInGroup() and IsFriendlyTarget()) then
            bars.target.auraTimer:Update(preview and previewUntil or 0)
        else
            bars.target.auraTimer:Clear()
        end
    end
    if weakenedSoulTracker then
        weakenedSoulTracker:Update(bars.player, db.showWeakenedSoul, preview and previewUntil or 0)
        if preview or (IsInGroup() and IsFriendlyTarget()) then
            weakenedSoulTracker:Update(bars.target, db.showWeakenedSoul, preview and previewUntil or 0)
        elseif bars.target.weakenedSoul then
            bars.target.weakenedSoul:Hide()
        end
    end
    if options then
        options.playerReference:SetFormattedText(L.PLAYER_REFERENCE, Reference(bars.player))
        options.targetReference:SetFormattedText(L.TARGET_REFERENCE, Reference(bars.target))
        if options:IsShown() then options:Refresh() end
    end
end

local function MakeBar(unit)
    local bar = CreateFrame("Frame", "EscudoForever_" .. unit, UIParent, "BackdropTemplate")
    bar.unit = unit
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bar:SetBackdropColor(0, 0, 0, 0)

    bar.opacityLayer = CreateFrame("Frame", nil, bar)
    bar.opacityLayer:SetAllPoints(bar)
    bar.opacityLayer:SetAlpha(1)
    bar.absorbLayer = CreateFrame("Frame", nil, bar.opacityLayer)
    bar.absorbLayer:SetAllPoints(bar.opacityLayer)
    bar.track = CreateFrame("Frame", nil, bar.absorbLayer)
    bar.track:SetPoint("TOP", bar, "TOP", 0, -18)
    local texture = unit == "player" and MIRRORED_TEXTURE or CURVE_TEXTURE

    bar.status = CreateFrame("StatusBar", nil, bar.absorbLayer)
    bar.status:SetFrameLevel(bar:GetFrameLevel() + 2)
    bar.status:SetPoint("BOTTOMLEFT", bar.track, "BOTTOMLEFT", 0, 0)
    bar.status:SetOrientation("VERTICAL")
    bar.status:SetStatusBarTexture(texture)
    bar.status:SetStatusBarColor(unpack(SHIELD_COLOR))

    bar.lowClip = CreateFrame("Frame", nil, bar.absorbLayer)
    bar.lowClip:SetFrameLevel(bar:GetFrameLevel() + 3)
    bar.lowClip:SetPoint("BOTTOMLEFT", bar.status, "BOTTOMLEFT", 0, 0)
    bar.lowClip:SetClipsChildren(true)
    bar.lowStatus = CreateFrame("StatusBar", nil, bar.lowClip)
    bar.lowStatus:SetFrameLevel(bar:GetFrameLevel() + 4)
    bar.lowStatus:SetPoint("BOTTOMLEFT", bar.lowClip, "BOTTOMLEFT", 0, 0)
    bar.lowStatus:SetOrientation("VERTICAL")
    bar.lowStatus:SetStatusBarTexture(texture)
    bar.lowStatus:SetStatusBarColor(1, 0.40, 0.43)

    bar.amount = bar.absorbLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bar.amount:SetPoint("TOP", bar.track, "BOTTOM", 0, -4)
    bar.amount:SetFont(STANDARD_TEXT_FONT, 14, "THICKOUTLINE")
    bar.amount:SetWidth(110)
    bar.amount:SetJustifyH("CENTER")
    bar.amount:SetTextColor(unpack(SHIELD_COLOR))
    bar.amount:SetShadowColor(0, 0, 0, 0.65)
    bar.amount:SetShadowOffset(0, -1)
    bar.title = bar.absorbLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bar.title:SetPoint("TOP", bar.amount, "BOTTOM", 0, -2)
    bar.title:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    bar.title:SetJustifyH("CENTER")
    bar.title:SetTextColor(0.75, 0.8, 0.82)
    bar.title:SetText(unit == "player" and L.PLAYER_LABEL or L.TARGET_LABEL)

    if namespace.CreateAuraTimer then
        bar.auraTimer = namespace.CreateAuraTimer(bar)
    end
    if namespace.CreateWeakenedSoulBar then
        bar.weakenedSoul = namespace.CreateWeakenedSoulBar(bar)
    end
    if namespace.Octo then
        local ok, view = pcall(namespace.Octo.CreateView, bar, db)
        if ok then bar.octoView = view else namespace.Octo.lastError = tostring(view) end
    end

    bar:SetScript("OnDragStart", function(self)
        if not db.locked and not InCombatLockdown() then self:StartMoving() end
    end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if InCombatLockdown() then return end
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        db[unit].x, db[unit].y = x - cx, y - cy
        ApplyPosition(self)
        Update()
    end)
    ApplyPosition(bar)
    return bar
end

local function Preview()
    if InCombatLockdown() then Print(L.PREVIEW_COMBAT); return end
    if GetTime() < previewUntil then previewUntil = 0
    else previewUntil = GetTime() + 15 end
    Update()
    return true
end

local function PreserveManualReference(bar, value)
    local ok, guid = pcall(UnitGUID, bar.unit)
    if not ok or Secret(guid) or type(guid) ~= "string" then return end
    local record = shieldReferences[guid]
    if not record then return end
    -- Preserve the application identity so it cannot be recaptured from a
    -- damaged amount. Retargeting this same shield must restore the user's
    -- override, not the obsolete maximum previously cached for this GUID.
    record.amount, record.captured, record.eligible = value, true, false
    bar.autoRecord = record
end

local function RefreshOctoViews()
    for _, bar in pairs(bars) do
        if bar.octoView then bar.octoView:Refresh() end
    end
end

local function SetReference(value, unit)
    if not PlainNumber(value, 1, 10000000) then
        Print(L.INVALID_REFERENCE)
        return
    end
    if db.source == "octo" then
        for key in pairs(bars) do
            if not unit or unit == key then db[key].override = value end
        end
        previewUntil = 0
        RefreshOctoViews()
        Update()
        Print(string.format(L.OCTO_OVERRIDE_SAVED, value))
        return
    end
    for key, bar in pairs(bars) do
        if not unit or unit == key then
            bar.referenceGeneration = (bar.referenceGeneration or 0) + 1
            PreserveManualReference(bar, value)
            db[key].reference = value
            bar.hasRuntimeReference = false
            bar.runtimeReference = nil
        end
    end
    previewUntil = 0
    Update()
    Print(string.format(L.REFERENCE_SAVED, value))
end

local function ClearOverride(unit)
    for key in pairs(bars) do
        if not unit or unit == key then db[key].override = nil end
    end
    RefreshOctoViews()
    Update()
    Print(L.OCTO_OVERRIDE_CLEARED)
end

local function SetSource(source)
    if InCombatLockdown() then Print(L.SOURCE_COMBAT); return end
    db.source = source
    previewUntil = 0
    Update()
    Print(source == "octo" and L.SOURCE_OCTO or L.SOURCE_NATIVE)
end

local function Calibrate(unit)
    if db.source == "octo" then Print(L.OCTO_NO_CALIBRATE); return end
    if InCombatLockdown() then Print(L.CALIBRATE_COMBAT); return end
    if unit == "target" and not IsFriendlyTarget() then Print(L.SELECT_ALLY); return end
    if type(UnitGetTotalAbsorbs) ~= "function" then Print(L.ABSORB_UNAVAILABLE); return end
    local ok, value = pcall(UnitGetTotalAbsorbs, unit)
    if not ok then Print(L.ABSORB_READ_FAILED); return end
    -- Manual capture has no correlated cast/absorb event to prove freshness,
    -- so an opaque value cannot safely be distinguished from a stale zero.
    if Secret(value) then Print(L.CALIBRATE_PROTECTED); return end
    if not PlainNumber(value, 1, 10000000) then Print(L.NO_VALID_SHIELD); return end
    SetReference(value, unit)
end

local function Lock(locked)
    if InCombatLockdown() then Print(L.MOVE_COMBAT); return end
    db.locked = locked
    SetInteraction()
    Update()
    Print(locked and L.LOCKED or L.UNLOCKED)
end

local function ResetBarPositions()
    if InCombatLockdown() then Print(L.RESET_COMBAT); return end
    db.width, db.height = defaults.width, defaults.height
    db.opacity, db.textSize = defaults.opacity, defaults.textSize
    for unit, bar in pairs(bars) do
        bar:StopMovingOrSizing()
        db[unit].x, db[unit].y = defaults[unit].x, defaults[unit].y
        ApplyPosition(bar)
    end
    Update()
    Print(L.RESET_POSITIONS_DONE)
    return true
end

local visualLimits = { width = {12, 48}, height = {120, 320},
    opacity = {0.25, 1}, textSize = {10, 22} }

local function SetVisual(key, value)
    if InCombatLockdown() then Print(L.VISUAL_COMBAT); return false end
    local limits = visualLimits[key]
    if not limits or not PlainNumber(value, limits[1], limits[2]) then return false end
    db[key] = value
    for _, bar in pairs(bars) do
        bar:StopMovingOrSizing()
        ApplyPosition(bar)
    end
    Update()
    return true
end

local function SetSymmetric(gap, y)
    if InCombatLockdown() then Print(L.MOVE_COMBAT); return false end
    if not PlainNumber(gap, 40, 400) or not PlainNumber(y, -250, 250) then return false end
    db.player.x, db.target.x = -gap, gap
    db.player.y, db.target.y = y, y
    for _, bar in pairs(bars) do
        bar:StopMovingOrSizing()
        ApplyPosition(bar)
    end
    Update()
    return true
end

local function ShowOptions()
    if not options then
        options = namespace.CreateSettingsPanel({
            version = VERSION, inactiveReason = inactiveReason,
            getSettings = function() return db end,
            isPreview = function() return GetTime() < previewUntil end,
            setVisual = SetVisual, setSymmetric = SetSymmetric,
            setWeakenedSoul = function(enabled)
                if InCombatLockdown() or type(enabled) ~= "boolean" then return end
                db.showWeakenedSoul = enabled
                if not enabled and weakenedSoulTracker then weakenedSoulTracker:Clear() end
                Update()
            end,
            move = function() Lock(false) end, lock = function() Lock(true) end,
            preview = Preview, resetPositions = ResetBarPositions, calibrate = Calibrate,
        })
    end
    Update()
    options:Refresh()
    options:SetShown(not options:IsShown())
end

local function CreateMinimapButton()
    if minimapButton or not Minimap then return end
    -- A normal named Minimap child is also discoverable by MinimapButtonButton.
    -- The collector owns its position after reparenting; do not reposition it.
    minimapButton = CreateFrame("Button", "EscudoForeverMinimapButton", Minimap)
    minimapButton:SetSize(31, 31)
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", -65, -65)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    minimapButton:RegisterForClicks("LeftButtonUp")
    -- Match the inset of the native tracking border (its art is not centered
    -- in the full texture). Leave clearance between the square icon and ring.
    local background = minimapButton:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = minimapButton:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture("Interface\\Icons\\Spell_Holy_PowerWordShield")
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    local border = minimapButton:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    minimapButton:SetScript("OnClick", function()
        GameTooltip:Hide()
        ShowOptions()
    end)
    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L.NAME)
        GameTooltip:AddLine(L.MINIMAP_TOOLTIP, 1, 1, 1)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local commandAliases = { move = "mover", lock = "bloquear", test = "prueba",
    calibrate = "calibrar", width = "ancho", height = "alto", source = "fuente" }
local unitAliases = { self = "yo", ally = "aliado" }

local function Command(message)
    local command, arg, who = string.match(string.lower(message or ""), "^%s*(%S*)%s*(%S*)%s*(%S*)")
    command = commandAliases[command] or command
    arg, who = unitAliases[arg] or arg, unitAliases[who] or who
    if command == "" then ShowOptions()
    elseif inactiveReason then Print(inactiveReason)
    elseif command == "mover" then Lock(false)
    elseif command == "bloquear" then Lock(true)
    elseif command == "prueba" then Preview()
    elseif command == "fuente" then
        if arg == "octo" then SetSource("octo")
        elseif arg == "native" or arg == "nativo" then SetSource("native")
        else Print(L.SOURCE_USAGE) end
    elseif command == "estimate" or command == "estimacion" then
        db.estimate = arg ~= "off"
        for _, bar in pairs(bars) do ApplyPosition(bar) end
        Print(db.estimate and L.OCTO_ESTIMATE_ON or L.OCTO_ESTIMATE_OFF)
    elseif command == "diag" then
        namespace.Octo.Diagnose(Print, { bars = bars, source = db.source, log = castLog })
    elseif command == "calibrar" then
        if arg ~= "" and arg ~= "yo" and arg ~= "aliado" then Print(L.CALIBRATE_USAGE); return end
        Calibrate(arg == "aliado" and "target" or "player")
    elseif command == "max" then
        if who ~= "" and who ~= "yo" and who ~= "aliado" then Print(L.MAX_USAGE); return end
        local unit
        if who == "yo" then unit = "player" elseif who == "aliado" then unit = "target" end
        if arg == "auto" then ClearOverride(unit) else SetReference(tonumber(arg), unit) end
    elseif command == "ancho" or command == "alto" then
        local size = tonumber(arg)
        local key = command == "ancho" and "width" or "height"
        local low, high = 12, 48
        if key == "height" then low, high = 120, 320 end
        if not PlainNumber(size, low, high) then Print(string.format(L.SIZE_RANGE, low, high)); return end
        SetVisual(key, size)
    elseif command == "reset" then
        if InCombatLockdown() then Print(L.RESET_COMBAT); return end
        EscudoForeverDB = nil
        InitializeSettings()
        previewUntil = 0
        shieldReferences, shieldReferenceCount = {}, 0
        if castTracker then castTracker:Reset() end
        if weakenedSoulTracker then weakenedSoulTracker:Clear() end
        if octoTracker then octoTracker:Clear() end
        for _, bar in pairs(bars) do
            bar.referenceGeneration = (bar.referenceGeneration or 0) + 1
            bar.hasRuntimeReference, bar.runtimeReference = false, nil
            bar.autoRecord = nil
            bar.trackedGuid = nil
            bar.lastCastSpellID, bar.lastCastAppliedAt, bar.lastCastGUID = nil, nil, nil
            ApplyPosition(bar)
        end
        SetInteraction()
        Update()
        Print(L.RESET_DONE)
    else
        Print(L.COMMAND_HELP)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, unit, arg2, arg3, arg4)
    if event == "ADDON_LOADED" then
        if unit ~= ADDON or db then return end
        InitializeSettings()
        inactiveReason = GetInactiveReason()
        SLASH_ESCUDOFOREVER1 = "/escudo"
        SLASH_ESCUDOFOREVER2 = "/efshield"
        SlashCmdList.ESCUDOFOREVER = Command
        CreateMinimapButton()
        if inactiveReason then
            Print(inactiveReason)
            return
        end
        if namespace.Octo then
            namespace.Octo.Preload()
            octoTracker = namespace.Octo.CreateTracker()
        end
        bars.player = MakeBar("player")
        bars.target = MakeBar("target")
        if namespace.CreateWeakenedSoulTracker then
            weakenedSoulTracker = namespace.CreateWeakenedSoulTracker()
        end
        InitializeCastTracker()
        for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
            self:RegisterEvent(name)
        end
        self:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player", "target")
        self:RegisterUnitEvent("UNIT_AURA", "player", "target")
        self:RegisterUnitEvent("UNIT_COMBAT", "player", "target")
        self:RegisterUnitEvent("UNIT_NAME_UPDATE", "target")
        self:RegisterUnitEvent("UNIT_FLAGS", "target")
        self:RegisterUnitEvent("UNIT_FACTION", "target")
        for _, name in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
            self:RegisterUnitEvent(name, "player")
        end
        self:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed >= 0.2 then elapsed = 0; Update() end
        end)
        SetInteraction()
        Update()
        Print(string.format(db.source == "octo" and L.LOADED_OCTO or L.LOADED, VERSION))
        return
    end
    if not db or inactiveReason then return end
    if event == "UNIT_COMBAT" then
        -- arg2 action, arg3 flag, arg4 amount (secret on OctoWoW)
        local bar = not Secret(unit) and bars[unit]
        if bar and bar.octoView and db.source == "octo" then
            local ok, err = pcall(bar.octoView.Hit, bar.octoView, arg2, arg3, arg4)
            if not ok then namespace.Octo.lastError = tostring(err) end
        end
        return
    end
    if event == "PLAYER_TARGET_CHANGED" and bars.target.octoView then bars.target.octoView:ResetDrain() end
    if castTracker then
        if event == "UNIT_SPELLCAST_SENT" then
            local _, reason = castTracker:Sent(unit, arg2, arg3, arg4)
            if not Secret(arg4) and namespace.ShieldSpellIDs[arg4] then
                castLog.spell, castLog.target, castLog.sent = arg4, arg2, reason
                castLog.success, castLog.confirmed = nil, false
            end
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local _, reason = castTracker:Succeeded(unit, arg2, arg3)
            if not Secret(arg3) and namespace.ShieldSpellIDs[arg3] then
                castLog.spell, castLog.success = arg3, reason
            end
        elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then castTracker:AbsorbChanged(unit)
        elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then castTracker:Failed(unit, arg2)
        elseif event == "PLAYER_TARGET_CHANGED" then castTracker:TargetChanged()
        elseif event == "PLAYER_ENTERING_WORLD" then castTracker:Reset() end
    end
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        if bars.target.auraTimer then bars.target.auraTimer:Clear() end
        bars.target.hasRuntimeReference = false
        bars.target.runtimeReference = nil
        bars.target.autoRecord = nil
        bars.target.trackedGuid = nil
    end
    if event == "PLAYER_ENTERING_WORLD" then
        bars.player.trackedGuid = nil
        if weakenedSoulTracker then weakenedSoulTracker:Clear() end
        if bars.player.auraTimer then bars.player.auraTimer:Clear() end
    end
    if event == "PLAYER_REGEN_DISABLED" then previewUntil = 0 end
    if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then RefreshOctoViews() end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then SetInteraction() end
    Update()
end)
