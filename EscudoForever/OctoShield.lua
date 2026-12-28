-- Priest Shield Forever, OctoWoW edition.
-- OctoWoW is a 1.12 server played with the Forever client. The server sends the
-- shield buff but no remaining absorb amount, so this mode never pretends to know
-- it: it shows the capacity of the rank you cast while the buff is up, plus a
-- 30 s timer started by your own cast.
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

-- The drawing lives inside the client's own aura slot when there is one: the
-- client then shows and hides it with the real buff, in combat too.
function Octo.CreateView(bar)
    local holder = bar.auraTimer and bar.auraTimer.holder
    local view = { native = holder ~= nil }

    local frame = CreateFrame("Frame", nil, holder or bar.opacityLayer)
    frame:SetAllPoints(holder or bar.track)

    local side = bar.unit == "player" and "left" or "right"
    local texture = MEDIA .. "rectangles_" .. side .. ".tga"

    local fill = frame:CreateTexture(nil, "ARTWORK", nil, 0)
    fill:SetTexture(texture)
    fill:SetVertexColor(1, 0.96, 0.38)
    fill:SetAllPoints(frame)

    local low = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    low:SetTexture(texture)
    low:SetVertexColor(1, 0.40, 0.43)
    low:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    low:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    low:SetTexCoord(0, 1, 0.75, 1)

    local amount = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    amount:SetWidth(110)
    amount:SetJustifyH("CENTER")
    amount:SetTextColor(1, 0.96, 0.38)
    amount:SetShadowColor(0, 0, 0, 0.65)
    amount:SetShadowOffset(0, -1)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOP", amount, "BOTTOM", 0, -2)
    title:SetJustifyH("CENTER")
    title:SetTextColor(0.75, 0.8, 0.82)

    local rail = CreateFrame("StatusBar", nil, frame)
    namespace.StyleDurationRail(rail, MEDIA .. "rail_outer_" .. side .. ".tga", 1, 0.96, 0.66)
    rail:SetAllPoints(frame)
    namespace.EnablePublicDurationClock(rail, DURATION)
    rail:Hide()

    view.frame, view.amount, view.title, view.rail = frame, amount, title, rail

    function view:Layout(db)
        low:SetHeight(db.height * 0.25)
        amount:ClearAllPoints()
        amount:SetPoint("TOP", frame, "BOTTOM",
            (bar.unit == "player" and 1 or -1) * db.width * FOOT_CENTER_OFFSET, -4)
        amount:SetFont(STANDARD_TEXT_FONT, db.textSize, "THICKOUTLINE")
        title:SetFont(STANDARD_TEXT_FONT, math.max(9, db.textSize - 5), "OUTLINE")
        title:SetText(bar.unit == "player" and namespace.L.PLAYER_LABEL or namespace.L.TARGET_LABEL)
    end

    -- record is nil for a shield we did not see being cast: the client's own
    -- duration bar then stays visible instead of ours.
    function view:Render(record, text)
        amount:SetText(text)
        if record then
            namespace.SetPublicDurationExpiry(rail, record.expires)
        else
            rail:Hide()
        end
        local clientRail = bar.auraTimer and bar.auraTimer.frame
        if clientRail then pcall(clientRail.SetAlpha, clientRail, record and 0 or 1) end
    end

    function view:Hide()
        frame:Hide()
        local clientRail = bar.auraTimer and bar.auraTimer.frame
        if clientRail then pcall(clientRail.SetAlpha, clientRail, 1) end
    end

    function view:Show()
        frame:Show()
    end

    return view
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

    print(string.format("diag last cast: target=%s sent=%s confirmed=%s (%s)",
        Describe(context.log.target), Describe(context.log.sent), Describe(context.log.confirmed),
        Describe(context.log.success)))
end
