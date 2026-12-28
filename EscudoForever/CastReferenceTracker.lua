-- Correlate public cast/recipient identities without inspecting secret amounts.
-- Player: snapshot at success. Ally: absorb event before or <= 1s after success.
-- GetReference(spellID, guid, unit) returns knownBoolean, maximum.
-- ApplyReference(unit, guid, spellID, maximum, castGUID, successAt) consumes it.

local _, namespace = ...
local shieldSpellIDs = {
    [17] = true, [592] = true, [600] = true, [3747] = true,
    [6065] = true, [6066] = true, [10898] = true, [10899] = true,
    [10900] = true, [10901] = true,
}
if namespace then namespace.ShieldSpellIDs = shieldSpellIDs end

function EscudoForeverCreateCastReferenceTracker(api)
    assert(type(api) == "table", "A cast tracker API table is required")
    local pending, pendingCount = {}, 0
    local ranks = shieldSpellIDs
    local tracker = {}
    local TTL, ABSORB_WAIT, LIMIT = 5, 1, 32

    local function Secret(value)
        return api.IsSecret and api.IsSecret(value)
    end

    local function PlainString(value)
        return not Secret(value) and type(value) == "string"
            and #value > 0 and #value <= 256
    end

    local function PlainNumber(value, low, high)
        return not Secret(value) and type(value) == "number"
            and value == value and value >= low and value <= high
    end

    local function Call(fn, ...)
        if type(fn) ~= "function" then return false end
        return pcall(fn, ...)
    end

    local function Now()
        local ok, now = Call(api.GetTime)
        if ok and PlainNumber(now, 0, 1000000000000) then return now end
    end

    local function Generation(unit)
        if api.GetGeneration == nil then return 0 end
        local ok, generation = Call(api.GetGeneration, unit)
        if ok and PlainNumber(generation, 0, 1000000000000) then return generation end
    end

    local function Realm(value)
        if not PlainString(value) then return end
        -- Realm formatting removes spaces; preserve punctuation to avoid
        -- merging two different realm names merely because they look similar.
        local normalized = value:gsub("%s", ""):lower()
        if normalized ~= "" and not normalized:find("|", 1, true) then return normalized end
    end

    local function NameAliases(name, realm)
        if not PlainString(name) or name:find("[%s|%-]") then return end
        -- OctoWoW is a single-realm 1.12 server: the SENT payload may carry the
        -- bare name, and the realm may be missing. Two different GUIDs sharing a
        -- name are still refused as ambiguous.
        local bare = name:lower()
        local normalizedRealm = Realm(realm)
        if not normalizedRealm then return { [bare] = true } end
        -- Forever's live SENT payload uses "Name Realm". Build both accepted
        -- aliases from the observed identity; never split arbitrary spaces in
        -- an event payload or guess which part is a name versus a realm.
        local aliases = { [bare] = true }
        for _, separator in ipairs({ "-", " " }) do
            aliases[(name .. separator .. realm):lower()] = true
            aliases[name:lower() .. separator .. normalizedRealm] = true
        end
        return aliases
    end

    local function Identity(unit)
        if unit == "target" then
            local ok, friendly = Call(api.UnitCanAssist, "player", "target")
            if not ok or Secret(friendly) or friendly ~= true then return end
        end
        local ok, name, realm = Call(api.UnitFullName, unit)
        if not ok or Secret(name) or Secret(realm) then return end
        if realm == nil or realm == "" then
            local realmOK, localRealm = Call(api.GetNormalizedRealmName)
            if realmOK and not Secret(localRealm) then realm = localRealm else realm = nil end
        end
        local aliases = NameAliases(name, realm)
        if not aliases then return end
        local guidOK, guid = Call(api.UnitGUID, unit)
        if guidOK and PlainString(guid) then return { aliases = aliases, guid = guid, unit = unit } end
    end

    function tracker:ResolveRecipient(targetString)
        if not PlainString(targetString) then return nil, "recipient-unqualified-or-hidden" end
        local full = targetString:match("^%s*(.-)%s*$"):lower()
        local match
        for _, unit in ipairs({ "player", "target" }) do
            local identity = Identity(unit)
            if identity and identity.aliases[full] then
                if match and match.guid ~= identity.guid then return nil, "recipient-ambiguous" end
                -- Prefer the player bar when target refers to the player too.
                if not match then match = identity end
            end
        end
        if match then return match.unit, match.guid end
        return nil, "recipient-not-tracked"
    end

    local function Remove(castGUID)
        if pending[castGUID] then
            pending[castGUID] = nil
            pendingCount = pendingCount - 1
        end
    end

    local function Prune(now)
        for castGUID, record in pairs(pending) do
            if now < record.sentAt or now - record.sentAt > TTL
                or (record.succeeded and now - record.successAt > ABSORB_WAIT) then
                Remove(castGUID)
            end
        end
    end

    local function ValidateRecipient(record)
        local recipient, guid = tracker:ResolveRecipient(record.target)
        if recipient ~= record.unit or guid ~= record.guid then return false, "recipient-changed" end
        local generation = Generation(recipient)
        if generation == nil or generation ~= record.generation then return false, "generation-changed" end
        return true
    end

    local function ReadMaximum(record)
        local ok, known, maximum = Call(api.GetReference, record.spellID, record.guid, record.unit)
        if not ok or Secret(known) or known ~= true then return false, "reference-unavailable" end
        -- The caller's separate plain flag declares whether an opaque amount
        -- exists. A secret zero cannot be inspected: ordering is established by
        -- the public absorb event instead of comparing the amount in Lua.
        if not Secret(maximum) and not PlainNumber(maximum, 1, 10000000) then
            return false, "reference-invalid"
        end
        return true, maximum
    end

    local function Apply(record, castGUID)
        Remove(castGUID) -- Consume before invoking the caller; never recapture.
        local applied = Call(api.ApplyReference, record.unit, record.guid, record.spellID,
            record.maximum, castGUID, record.successAt)
        if not applied then return false, "apply-failed" end
        return true, "reference-applied"
    end

    local function CastArguments(unit, castGUID, spellID)
        if Secret(unit) or unit ~= "player" or not PlainString(castGUID)
            or not PlainNumber(spellID, 1, 1000000000) or not ranks[spellID] then return false end
        return true
    end

    function tracker:Sent(unit, targetString, castGUID, spellID)
        if not CastArguments(unit, castGUID, spellID) then return false, "cast-hidden-or-unrelated" end
        local now = Now()
        if not now then return false, "time-unavailable" end
        Prune(now)
        if pending[castGUID] then return false, "cast-duplicate" end
        local recipient, guid = self:ResolveRecipient(targetString)
        if not recipient then return false, guid end
        local generation = Generation(recipient)
        if generation == nil then return false, "generation-unavailable" end
        if pendingCount >= LIMIT then return false, "pending-limit" end
        pending[castGUID] = {
            unit = recipient, guid = guid, target = targetString, spellID = spellID,
            sentAt = now, generation = generation,
        }
        pendingCount = pendingCount + 1
        return true, "cast-pending"
    end

    function tracker:Succeeded(unit, castGUID, spellID)
        if not CastArguments(unit, castGUID, spellID) then return false, "cast-hidden-or-unrelated" end
        local now = Now()
        if not now then return false, "time-unavailable" end
        Prune(now)
        local record = pending[castGUID]
        if not record then
            -- A translating server may answer with its own cast GUID. Accept it
            -- only when exactly one unconfirmed cast of this rank is pending.
            local match, count = nil, 0
            for key, candidate in pairs(pending) do
                if not candidate.succeeded and candidate.spellID == spellID then
                    match, count = key, count + 1
                end
            end
            if count == 1 then castGUID, record = match, pending[match] end
        end
        if not record then return false, "cast-not-pending" end
        if record.succeeded then return false, "cast-already-succeeded" end
        if spellID ~= record.spellID then Remove(castGUID); return false, "spell-mismatch" end
        local valid, reason = ValidateRecipient(record)
        if not valid then Remove(castGUID); return false, reason end
        record.succeeded, record.successAt = true, now
        -- Public, recipient-validated success; optional estimates do not depend on absorption.
        Call(api.CastConfirmed, record.unit, record.guid, record.spellID, castGUID, now)
        if record.unit == "player" then
            local ready, maximum = ReadMaximum(record)
            if not ready then Remove(castGUID); return false, maximum end
            record.maximum, record.hasSnapshot = maximum, true
        elseif not record.hasSnapshot then
            -- The target's absorb update can arrive after cast success. Keep
            -- this confirmed cast pending, without sampling a stale secret 0.
            return true, "reference-pending"
        end
        return Apply(record, castGUID)
    end

    function tracker:AbsorbChanged(unit)
        if not PlainString(unit) then return false, "unit-hidden" end
        local now = Now()
        if not now then return false, "time-unavailable" end
        Prune(now)
        local ok, guid = Call(api.UnitGUID, unit)
        if not ok or not PlainString(guid) then return false, "identity-unavailable" end
        local matches = {}
        for castGUID, record in pairs(pending) do
            if record.unit == "target" and record.guid == guid then
                local valid = ValidateRecipient(record)
                if valid then matches[#matches + 1] = castGUID
                else Remove(castGUID) end
            end
        end
        if #matches == 0 then return false, "cast-not-pending" end
        if #matches > 1 then
            -- An absorb event has no cast identifier. Refuse to assign the
            -- same amount to two competing casts on the same recipient.
            for _, castGUID in ipairs(matches) do Remove(castGUID) end
            return false, "absorb-ambiguous"
        end
        local castGUID = matches[1]
        local record = pending[castGUID]
        local ready, maximum = ReadMaximum(record)
        if not ready then
            -- Before success, retain the validated recipient for CastConfirmed,
            -- but discard any earlier snapshot. Never reuse a stale maximum.
            record.maximum, record.hasSnapshot = nil, false
            if record.succeeded then Remove(castGUID) end
            return false, maximum
        end
        -- Latest event before success, or the first one after success. The
        -- explicit flag is public; maximum itself may be an opaque secret.
        record.maximum, record.hasSnapshot = maximum, true
        if record.succeeded then return Apply(record, castGUID) end
        return true, "snapshot-stored"
    end

    function tracker:HasPending(unit)
        if not PlainString(unit) then return false end
        local now = Now()
        if not now then return false end
        Prune(now)
        for _, record in pairs(pending) do
            if record.unit == unit then return true end
        end
        return false
    end

    function tracker:TargetChanged()
        for castGUID, record in pairs(pending) do
            if record.unit == "target" then Remove(castGUID) end
        end
    end

    function tracker:Failed(unit, castGUID)
        if Secret(unit) or unit ~= "player" or not PlainString(castGUID) then return false end
        Remove(castGUID)
        return true
    end

    function tracker:Reset()
        pending, pendingCount = {}, 0
    end

    return tracker
end
