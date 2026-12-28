local _, namespace = ...
local MEDIA = "Interface\\AddOns\\EscudoForever\\Media\\"

function namespace.StyleDurationRail(frame, texture, r, g, b)
    frame:SetOrientation("VERTICAL")
    frame:SetStatusBarTexture(texture)
    frame:SetStatusBarColor(r, g, b)
    local fill = frame:GetStatusBarTexture()
    fill:SetSnapToPixelGrid(false)
    fill:SetTexelSnappingBias(0)
end

local function UpdatePublicRail(frame)
    if not frame.publicExpires then return end
    local remaining = frame.publicExpires - GetTime()
    if remaining <= 0 then frame:Hide(); return end
    frame:SetValue(remaining)
end

function namespace.EnablePublicDurationClock(frame, duration)
    frame:SetMinMaxValues(0, duration)
    -- Only preview and cast estimates have public timestamps; never attach to native aura bars.
    frame:SetScript("OnUpdate", UpdatePublicRail)
    frame:SetScript("OnHide", function(self) self.publicExpires = nil end)
end

function namespace.SetPublicDurationExpiry(frame, expires)
    if expires <= GetTime() then frame:Hide(); return end
    frame.publicExpires = expires
    UpdatePublicRail(frame)
    frame:Show()
end

function namespace.CreateAuraTimer(bar)
    if not namespace.ShieldSpellIDs or type(GetTime) ~= "function" then return nil end
    if C_AddOns and type(C_AddOns.LoadAddOn) == "function" then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
    local texture = MEDIA .. (bar.unit == "player" and "rail_outer_left.tga" or "rail_outer_right.tga")
    local host = CreateFrame("Frame", nil, bar.opacityLayer)
    host:SetAllPoints(bar.track)
    host:Hide()

    local container, realBar, preview, slotButton, holder
    local initialized = pcall(function()
        container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
        container:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        container:SetSize(1, 1)
        container:SetEditModePreviewEnabled(false)
        container:SetUnit(bar.unit)
        container:AddAuraSlot("shield", "HELPFUL", {
            candidateFilters = { includeSpellIDs = namespace.ShieldSpellIDs },
            initializeFrame = function(button)
                button:SetAllPoints(host)
                button:SetMouseClickEnabled(false)
                button:EnableMouseMotion(false)
                local status = CreateFrame("StatusBar", nil, button)
                namespace.StyleDurationRail(status, texture, 1, 0.96, 0.66)
                status:SetAllPoints(button)
                -- Native aura code owns identity, duration and visibility in combat.
                button:SetDurationBar(status, {
                    direction = Enum.StatusBarTimerDirection.RemainingTime,
                    interpolation = Enum.StatusBarInterpolation.Immediate,
                })
                realBar = status
                slotButton = button
                -- A child of the client's aura slot follows the real buff's visibility.
                -- A failure here must not take the native duration bar down with it.
                pcall(function()
                    local frame = CreateFrame("Frame", nil, button)
                    frame:SetAllPoints(button)
                    holder = frame
                end)
            end,
        })
        assert(realBar, "Native shield duration bar was not initialized")
        container:SetEnabled(true)
        container:Show()

        preview = CreateFrame("StatusBar", nil, bar.opacityLayer)
        namespace.StyleDurationRail(preview, texture, 1, 0.96, 0.66)
        preview:SetAllPoints(bar.track)
        namespace.EnablePublicDurationClock(preview, 15)
        preview:Hide()
    end)
    if not initialized then
        host:Hide()
        if preview then preview:Hide() end
        if container then pcall(function() container:SetEnabled(false) end) end
        return nil
    end

    local enabled = true
    local controller = { frame = realBar, previewFrame = preview, host = host,
        button = slotButton, holder = holder }

    function controller:Clear()
        host:Hide()
        preview:Hide()
        if enabled then
            pcall(function() container:SetEnabled(false) end)
            enabled = false
        end
    end

    function controller:Update(previewUntil)
        if not enabled then
            local ok = pcall(function()
                container:SetEnabled(true)
                container:UpdateAllAuras()
            end)
            if not ok then return end
            enabled = true
        end
        if not (issecretvalue and issecretvalue(previewUntil))
            and type(previewUntil) == "number" and previewUntil > GetTime()
            and not InCombatLockdown() then
            host:Hide()
            namespace.SetPublicDurationExpiry(preview, previewUntil)
            return
        end
        preview:Hide()
        host:Show()
    end

    return controller
end
