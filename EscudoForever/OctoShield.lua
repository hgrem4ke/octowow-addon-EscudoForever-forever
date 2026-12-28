-- Priest Shield Forever, OctoWoW edition.
-- OctoWoW is a 1.12 server played with the Forever client. The server sends the
-- shield buff and its duration but no remaining absorb amount, so this mode never
-- pretends to know it: it shows the capacity of the shield's rank while the buff
-- is up. The duration line is the client's own.
local _, namespace = ...

local MEDIA = "Interface\\AddOns\\EscudoForever\\Media\\"
local DURATION = 30
local FOOT_CENTER_OFFSET = 0.100625

-- Vanilla values at each rank's highest scaling level. Only used when the client
-- has no tooltip text for the spell.
local RANK_VALUES = {
    [17] = 48, [592] = 94, [600] = 166, [3747] = 244, [6065] = 313,
    [6066] = 394, [10898] = 499, [10899] = 622, [10900] = 783, [10901] = 942,
}
local RANK_ORDER = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 }

local Octo = {}
namespace.Octo = Octo

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function PublicString(value)
    return not Secret(value) and type(value) == "string" and value ~= ""
end

local function PublicNumber(value)
    return not Secret(value) and type(value) == "number" and value == value
end

-- "... absorbing 1,083 damage. Lasts 30 sec. ..." -> 1083
function Octo.ParseCapacity(text)
    if not PublicString(text) then return end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    -- Thousands separators: comma, dot, space and both no-break spaces.
    for _, separator in ipairs({ ",", "%.", " ", "\194\160", "\226\128\175" }) do
        text = text:gsub("(%d)" .. separator .. "(%d%d%d)%f[%D]", "%1%2")
    end
    local best
    for digits in text:gmatch("%d+") do
        local number = tonumber(digits)
        -- Anything up to 30 is a duration (30 s buff, 15 s Weakened Soul).
        if number > DURATION and number <= 100000 and (not best or number > best) then best = number end
    end
    return best
end

-- Returns capacity and where it came from: "manual", "tooltip" or "table".
function Octo.GetCapacity(spellID, override)
    if override then return override, "manual" end
    if not spellID then return end
    if C_Spell and type(C_Spell.GetSpellDescription) == "function" then
        local ok, text = pcall(C_Spell.GetSpellDescription, spellID)
        if ok then
            local parsed = Octo.ParseCapacity(text)
            if parsed then return parsed, "tooltip" end
        end
    end
    if RANK_VALUES[spellID] then return RANK_VALUES[spellID], "table" end
end

function Octo.Preload()
    if not C_Spell or type(C_Spell.RequestLoadSpellData) ~= "function" then return end
    for _, spellID in ipairs(RANK_ORDER) do pcall(C_Spell.RequestLoadSpellData, spellID) end
end

-- Shields you cast, by recipient. Session only.
function Octo.CreateTracker()
    local records = {}
    local tracker = {}

    function tracker:Record(guid, spellID, successAt)
        if not PublicString(guid) or not PublicNumber(spellID) or not RANK_VALUES[spellID]
            or not PublicNumber(successAt) then return end
        local now = GetTime()
        for key, record in pairs(records) do
            if record.expires <= now then records[key] = nil end
        end
        records[guid] = { spell = spellID, castAt = successAt, expires = successAt + DURATION }
    end

    function tracker:Get(guid)
        if not PublicString(guid) then return end
        local record = records[guid]
        if record and record.expires <= GetTime() then
            records[guid] = nil
            return
        end
        return record
    end

    function tracker:Forget(guid)
        if PublicString(guid) then records[guid] = nil end
    end

    function tracker:Clear()
        records = {}
    end

    return tracker
end

-- True only when the client openly answers that the unit has no shield buff.
function Octo.ShieldMissing(unit)
    if not C_UnitAuras or type(C_UnitAuras.GetAuraDataBySpellName) ~= "function"
        or not C_Spell or type(C_Spell.GetSpellName) ~= "function" then return false end
    local named, name = pcall(C_Spell.GetSpellName, 17)
    if not named or not PublicString(name) then return false end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL")
    return ok and not Secret(aura) and aura == nil
end

local YELLOW, RED, GREY = { 1, 0.96, 0.38 }, { 1, 0.40, 0.43 }, { 0.75, 0.8, 0.82 }

local function Side(bar)
    if bar.unit == "player" then return "left", 1 end
    return "right", -1
end

-- The yellow curve and its red bottom quarter. Anchors only: a status bar a
-- quarter full draws the bottom quarter without ever needing a height.
local function BuildArt(parent, side)
    local texture = MEDIA .. "rectangles_" .. side .. ".tga"
    local fill = parent:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(texture)
    fill:SetVertexColor(unpack(YELLOW))
    fill:SetAllPoints(parent)

    local low = CreateFrame("StatusBar", nil, parent)
    low:SetAllPoints(parent)
    low:SetOrientation("VERTICAL")
    low:SetStatusBarTexture(texture)
    low:SetStatusBarColor(unpack(RED))
    low:SetMinMaxValues(0, 4)
    low:SetValue(1)
end

-- The number and the YOU/TARGET title under the curve.
local function BuildLabel(parent, bar, amountFont, titleFont, db)
    local _, sign = Side(bar)
    local amount = parent:CreateFontString(nil, "OVERLAY")
    amount:SetFontObject(amountFont)
    amount:SetPoint("TOP", parent, "BOTTOM", sign * db.width * FOOT_CENTER_OFFSET, -4)
    amount:SetWidth(110)
    amount:SetJustifyH("CENTER")
    amount:SetTextColor(unpack(YELLOW))
    amount:SetShadowColor(0, 0, 0, 0.65)
    amount:SetShadowOffset(0, -1)

    local title = parent:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(titleFont)
    title:SetPoint("TOP", amount, "BOTTOM", 0, -2)
    title:SetJustifyH("CENTER")
    title:SetTextColor(unpack(GREY))
    title:SetText(bar.unit == "player" and namespace.L.PLAYER_LABEL or namespace.L.TARGET_LABEL)
    return amount
end

local function ApplyFonts(amountFont, titleFont, db)
    amountFont:SetFont(STANDARD_TEXT_FONT, db.textSize, "THICKOUTLINE")
    titleFont:SetFont(STANDARD_TEXT_FONT, math.max(9, db.textSize - 5), "OUTLINE")
end

local function CreateFonts(bar, db)
    local name = "EscudoForeverOcto" .. bar.unit
    local amountFont, titleFont = CreateFont(name .. "Amount"), CreateFont(name .. "Title")
    ApplyFonts(amountFont, titleFont, db)
    return amountFont, titleFont
end

-- Estimated drain. The client keeps hit amounts secret from addon maths but lets
-- a status bar display them. Each fully absorbed hit fills one invisible bar with
-- the size of a recent unshielded hit; the bars stack from the top and the curve
-- is clipped below them. Lua never reads, adds or compares a secret amount.
local STEPS, EMPTY, SAMPLE_COUNT = 30, 0.01, 5
local samples = { player = {}, target = {} }
local absorbedHits, hitsHidden = 0, false

local function CreateDrain(bar, parent)
    local clip = CreateFrame("Frame", nil, parent)
    clip:SetClipsChildren(true)
    local steps, used = {}, 0
    local anchor, edge = bar.track, "TOP"
    for index = 1, STEPS do
        local step = CreateFrame("StatusBar", nil, parent)
        step:SetPoint("TOPLEFT", anchor, edge .. "LEFT", 0, 0)
        step:SetPoint("TOPRIGHT", anchor, edge .. "RIGHT", 0, 0)
        step:SetOrientation("VERTICAL")
        step:SetReverseFill(true)
        step:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        step:SetAlpha(0)
        step:SetMinMaxValues(0, 1)
        step:SetValue(0)
        steps[index] = step
        anchor, edge = step:GetStatusBarTexture(), "BOTTOM"
    end

    local drain = { clip = clip }
    local scaledTo, scaledHeight, clipping

    -- Only touch the bars when something changed: once fed a secret value their
    -- geometry is secret too.
    function drain:Scale(capacity, height)
        if capacity == scaledTo and height == scaledHeight then return end
        scaledTo, scaledHeight = capacity, height
        for index, step in ipairs(steps) do
            step:SetHeight(height)
            step:SetMinMaxValues(0, capacity)
            if index > used then step:SetValue(EMPTY) end
        end
    end

    function drain:Add(amount)
        if used >= STEPS then return end
        used = used + 1
        steps[used]:SetValue(amount)
    end

    function drain:Clear()
        for index = 1, used do steps[index]:SetValue(EMPTY) end
        used = 0
    end

    function drain:SetEnabled(enabled)
        if enabled == clipping then return end
        clipping = enabled
        clip:ClearAllPoints()
        if enabled then
            clip:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
        else
            clip:SetPoint("TOPLEFT", bar.track, "TOPLEFT", 0, 0)
        end
        clip:SetPoint("BOTTOMRIGHT", bar.track, "BOTTOMRIGHT", 0, 0)
    end

    return drain
end

local function KnownRank()
    for index = #RANK_ORDER, 1, -1 do
        if type(IsPlayerSpell) == "function" then
            local ok, known = pcall(IsPlayerSpell, RANK_ORDER[index])
            if ok and not Secret(known) and known == true then return RANK_ORDER[index] end
        end
    end
    return 10901
end

-- Drawn inside the client's own aura slots, so the client shows and hides it with
-- the real buff, in combat too. One extra slot per rank carries that rank's
-- number, so the right one appears for any priest's shield without reading the
-- aura. Everything in a slot is built once in initializeFrame: the client does
-- not let an addon script those frames, or safely touch them, afterwards.
local function CreateSlotView(bar, db)
    local side = Side(bar)
    local amountFont, titleFont = CreateFonts(bar, db)
    local view = { native = true }
    local host, art, labels, drain, signature
    local visible = false
    local currentSpell, firstAbsorb
    local cursor = 0

    local function ScaleDrain()
        local capacity = Octo.GetCapacity(currentSpell or KnownRank(), db[bar.unit].override)
        drain:Scale(capacity, db.height)
    end

    local function Capacities()
        local list = {}
        for index, spellID in ipairs(RANK_ORDER) do
            list[index] = tostring((Octo.GetCapacity(spellID, db[bar.unit].override)))
        end
        return table.concat(list, ",")
    end

    local function Build()
        local nextSignature = Capacities()
        -- Our own frame: safe to show and hide at any time.
        local nextHost = CreateFrame("Frame", nil, bar.opacityLayer)
        nextHost:SetAllPoints(bar.track)
        nextHost:Hide()
        local nextDrain = CreateDrain(bar, nextHost)

        local function NewContainer(parent)
            local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
            container:SetPoint("TOPLEFT", bar.track, "TOPLEFT", 0, 0)
            container:SetSize(1, 1)
            container:SetEditModePreviewEnabled(false)
            container:SetUnit(bar.unit)
            return container
        end
        -- The curve is clipped by the drain; the numbers underneath are not.
        local nextArt, nextLabels = NewContainer(nextDrain.clip), NewContainer(nextHost)

        local function AddSlot(container, key, spells, build)
            local ready, failure
            container:AddAuraSlot(key, "HELPFUL", {
                candidateFilters = { includeSpellIDs = spells },
                initializeFrame = function(button)
                    ready, failure = pcall(function()
                        button:SetAllPoints(bar.track)
                        button:SetMouseClickEnabled(false)
                        button:EnableMouseMotion(false)
                        build(button)
                    end)
                end,
            })
            if not ready then error(failure or ("aura slot " .. key .. " was not initialized"), 0) end
        end

        AddSlot(nextArt, "art", namespace.ShieldSpellIDs, function(button) BuildArt(button, side) end)
        for _, spellID in ipairs(RANK_ORDER) do
            AddSlot(nextLabels, "rank" .. spellID, { [spellID] = true }, function(button)
                local capacity = Octo.GetCapacity(spellID, db[bar.unit].override)
                BuildLabel(button, bar, amountFont, titleFont, db)
                    :SetText(string.format(namespace.L.OCTO_MAX, capacity))
            end)
        end
        for _, container in ipairs({ nextArt, nextLabels }) do
            container:SetEnabled(true)
            container:Show()
        end

        if host then
            host:Hide()
            pcall(art.SetEnabled, art, false)
            pcall(labels.SetEnabled, labels, false)
        end
        host, art, labels, drain, signature = nextHost, nextArt, nextLabels, nextDrain, nextSignature
        ScaleDrain()
        drain:SetEnabled(db.estimate ~= false)
        host:SetShown(visible)
    end

    -- A new number (manual capacity, late spell data) needs new slots.
    function view:Refresh()
        if InCombatLockdown() or Capacities() == signature then return end
        local ok, err = pcall(Build)
        if not ok then Octo.lastError = tostring(err) end
    end

    function view:Layout(settings)
        db = settings
        ApplyFonts(amountFont, titleFont, db)
        self:Refresh()
        ScaleDrain()
        drain:SetEnabled(db.estimate ~= false)
    end

    function view:ResetDrain()
        drain:Clear()
        firstAbsorb = nil
    end

    function view:NewShield(spellID)
        if spellID and not Secret(spellID) then currentSpell = spellID end
        self:ResetDrain()
        ScaleDrain()
    end

    -- UNIT_COMBAT: a fully absorbed hit drains, a hit on health means no shield.
    function view:Hit(action, flag, amount)
        if Secret(action) or Secret(flag) then hitsHidden = true; return end
        if flag == "ABSORB" or action == "ABSORB" then
            absorbedHits = absorbedHits + 1
            local now = GetTime()
            if firstAbsorb and now - firstAbsorb > DURATION then self:ResetDrain() end
            firstAbsorb = firstAbsorb or now
            local list = samples[bar.unit]
            if #list == 0 then list = samples.player end
            if #list > 0 then
                cursor = cursor % #list + 1
                drain:Add(list[cursor])
            end
        elseif action == "WOUND" then
            if (flag == "" or flag == nil)
                and (Secret(amount) or (type(amount) == "number" and amount > 0)) then
                local list = samples[bar.unit]
                table.insert(list, 1, amount)
                list[SAMPLE_COUNT + 1] = nil
            end
            self:ResetDrain()
        end
    end

    function view:SetShown(shown)
        if shown == visible then return end
        visible = shown
        host:SetShown(shown)
        if shown then
            pcall(art.UpdateAllAuras, art)
            pcall(labels.UpdateAllAuras, labels)
        end
    end

    Build()
    return view
end

-- Client without aura slots: our own frames, driven by your casts.
local function CreateOwnView(bar, db)
    local side = Side(bar)
    local amountFont, titleFont = CreateFonts(bar, db)
    local view = { native = false }

    local frame = CreateFrame("Frame", nil, bar.opacityLayer)
    frame:SetAllPoints(bar.track)
    frame:Hide()
    BuildArt(frame, side)
    local amount = BuildLabel(frame, bar, amountFont, titleFont, db)

    local rail = CreateFrame("StatusBar", nil, frame)
    namespace.StyleDurationRail(rail, MEDIA .. "rail_outer_" .. side .. ".tga", 1, 0.96, 0.66)
    rail:SetAllPoints(frame)
    namespace.EnablePublicDurationClock(rail, DURATION)
    rail:Hide()

    function view:Refresh() end
    function view:ResetDrain() end
    function view:NewShield() end
    function view:Hit() end

    function view:Layout(settings)
        ApplyFonts(amountFont, titleFont, settings)
    end

    function view:Render(record, text)
        amount:SetText(text)
        if record then
            namespace.SetPublicDurationExpiry(rail, record.expires)
        else
            rail:Hide()
        end
    end

    function view:SetShown(shown)
        frame:SetShown(shown)
    end

    return view
end

function Octo.CreateView(bar, db)
    local ok, view = pcall(CreateSlotView, bar, db)
    if ok then return view end
    Octo.lastError = tostring(view)
    return CreateOwnView(bar, db)
end

local function Describe(value)
    if Secret(value) then return "secret" end
    return tostring(value)
end

-- /efshield diag: what this client actually answers. Plain English on purpose,
-- so the output can be copied into a bug report.
function Octo.Diagnose(print, context)
    local version, build, _, interface = GetBuildInfo()
    print(string.format("diag: client %s build %s interface %s, source=%s, combat=%s",
        Describe(version), Describe(build), Describe(interface), context.source,
        Describe(InCombatLockdown())))

    for _, unit in ipairs({ "player", "target" }) do
        local bar = context.bars[unit]
        local slot = "none"
        if bar.auraTimer and bar.auraTimer.button then
            local ok, shown = pcall(bar.auraTimer.button.IsShown, bar.auraTimer.button)
            slot = ok and ("shown=" .. Describe(shown)) or "unreadable"
        end
        local absorbs = "unavailable"
        if type(UnitGetTotalAbsorbs) == "function" then
            local ok, amount = pcall(UnitGetTotalAbsorbs, unit)
            absorbs = ok and Describe(amount) or "error"
        end
        local aura = "unreadable"
        local named, name = pcall(C_Spell.GetSpellName, 17)
        if named and PublicString(name) then
            local ok, data = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL")
            if ok and Secret(data) then
                aura = "secret"
            elseif ok and data == nil then
                aura = "none"
            elseif ok and type(data) == "table" and not (issecrettable and issecrettable(data)) then
                local points = "none"
                if not Secret(data.points) and type(data.points) == "table" then points = Describe(data.points[1]) end
                aura = string.format("spell=%s duration=%s points=%s",
                    Describe(data.spellId), Describe(data.duration), points)
            end
        end
        local drawing = bar.octoView and (bar.octoView.native and "slot" or "fallback") or "failed"
        print(string.format("diag %s: view=%s slot %s | UnitGetTotalAbsorbs=%s | aura %s",
            unit, drawing, slot, absorbs, aura))
    end

    for _, spellID in ipairs(RANK_ORDER) do
        local known = false
        if type(IsPlayerSpell) == "function" then
            local ok, result = pcall(IsPlayerSpell, spellID)
            known = ok and not Secret(result) and result == true
        end
        if known or spellID == context.log.spell then
            local capacity, origin = Octo.GetCapacity(spellID)
            print(string.format("diag rank %d: %s (%s)", spellID, Describe(capacity), Describe(origin)))
        end
    end

    print(string.format("diag hits: absorbed=%d samples=%d hidden=%s", absorbedHits,
        #samples.player, tostring(hitsHidden)))
    if Octo.lastError then print("diag error: " .. Octo.lastError) end

    print(string.format("diag last cast: target=%s sent=%s confirmed=%s (%s)",
        Describe(context.log.target), Describe(context.log.sent), Describe(context.log.confirmed),
        Describe(context.log.success)))
end
