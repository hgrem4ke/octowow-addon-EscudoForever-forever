local _, namespace = ...
local L = namespace.L

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function Rounded(value)
    return math.floor(value + 0.5)
end

local function Label(parent, text, x, y, width, style)
    local label = parent:CreateFontString(nil, "OVERLAY", style or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function Divider(parent, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", 22, y)
    line:SetSize(436, 1)
    line:SetColorTexture(0.55, 0.48, 0.29, 0.35)
end

function namespace.CreateSettingsPanel(config)
    local panel = CreateFrame("Frame", "EscudoForeverOptions", UIParent, "BackdropTemplate")
    panel:SetSize(480, config.inactiveReason and 180 or 710)
    panel:SetPoint("CENTER", UIParent, "CENTER", -390, 0)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    panel:SetBackdropColor(0.035, 0.045, 0.065, 0.97)
    panel:SetBackdropBorderColor(0.65, 0.56, 0.33, 0.85)
    panel.controls, panel.editButtons = {}, {}

    panel.dragHeader = CreateFrame("Frame", nil, panel)
    panel.dragHeader:SetPoint("TOPLEFT", 0, 0)
    panel.dragHeader:SetSize(440, 44)
    panel.dragHeader:EnableMouse(true)
    panel.dragHeader:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then panel:StartMoving() end
    end)
    panel.dragHeader:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then panel:StopMovingOrSizing() end
    end)
    panel.dragHeader:SetScript("OnHide", function() panel:StopMovingOrSizing() end)

    Label(panel, L.NAME, 22, -20, 410, "GameFontNormalLarge")
    panel.signature = Label(panel, "@ZanoX", 22, -620, 180, "GameFontNormalSmall")
    panel.signature:ClearAllPoints()
    panel.signature:SetPoint("BOTTOMLEFT", 22, 14)
    local version = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("BOTTOMRIGHT", -22, 14)
    version:SetText("v" .. config.version)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() panel:Hide() end)
    table.insert(UISpecialFrames, "EscudoForeverOptions")

    local function Button(text, x, y, width, callback)
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(width, 26)
        button:SetPoint("TOPLEFT", x, y)
        button:SetText(text)
        button:SetScript("OnClick", function()
            if InCombatLockdown() then panel:Refresh(); return end
            callback()
            panel:Refresh()
        end)
        panel.editButtons[#panel.editButtons + 1] = button
        return button
    end

    local function Slider(key, text, x, y, low, high, callback, suffix)
        local control = {}
        panel.controls[key] = control
        control.label = Label(panel, text, x, y, 160)
        control.value = Label(panel, "", x + 160, y, 44, "GameFontNormalSmall")
        control.value:SetJustifyH("RIGHT")
        local slider = CreateFrame("Slider", nil, panel, "BackdropTemplate")
        control.slider = slider
        slider:SetPoint("TOPLEFT", x + 4, y - 23)
        slider:SetSize(196, 14)
        slider:SetOrientation("HORIZONTAL")
        slider:EnableMouse(true)
        slider:SetMinMaxValues(low, high)
        slider:SetValueStep(1)
        slider:SetObeyStepOnDrag(true)
        slider:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        slider:SetBackdropColor(0.12, 0.15, 0.20, 1)
        slider:SetBackdropBorderColor(0.35, 0.38, 0.43, 1)
        slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        slider:GetThumbTexture():SetVertexColor(0.95, 0.82, 0.47, 1)
        slider:GetThumbTexture():SetSize(8, 20)
        slider:SetScript("OnValueChanged", function(_, value)
            if panel.refreshing then return end
            if InCombatLockdown() then panel:Refresh(); return end
            if (issecretvalue and issecretvalue(value)) or type(value) ~= "number"
                or value ~= value then return end
            callback(Clamp(Rounded(value), low, high))
            panel:Refresh()
        end)
        function control:Refresh(value, enabled)
            local displayed = Clamp(Rounded(value), low, high)
            self.slider:SetValue(displayed)
            self.value:SetText(tostring(displayed) .. (suffix or ""))
            self.slider:SetEnabled(enabled)
            self.slider:SetAlpha(enabled and 1 or 0.4)
            self.label:SetAlpha(enabled and 1 or 0.55)
            self.value:SetAlpha(enabled and 1 or 0.55)
        end
        return control
    end

    if config.inactiveReason then
        Label(panel, config.inactiveReason, 22, -58, 436)
        function panel:Refresh() end
    else
        Label(panel, L.VISUAL_INTRO, 22, -52, 436)
        Label(panel, L.VISUAL_HEADING, 22, -90, 436, "GameFontNormal")
        Slider("width", L.VISUAL_WIDTH, 22, -116, 12, 48,
            function(value) config.setVisual("width", value) end)
        Slider("height", L.VISUAL_HEIGHT, 254, -116, 120, 320,
            function(value) config.setVisual("height", value) end)
        Slider("opacity", L.VISUAL_OPACITY, 22, -172, 25, 100,
            function(value) config.setVisual("opacity", value / 100) end, "%")
        Slider("textSize", L.VISUAL_TEXT_SIZE, 254, -172, 10, 22,
            function(value) config.setVisual("textSize", value) end)
        panel.weakenedSoulCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        panel.weakenedSoulCheck:SetSize(26, 26)
        panel.weakenedSoulCheck:SetPoint("TOPLEFT", 22, -222)
        panel.weakenedSoulLabel = Label(panel, L.WEAKENED_SOUL_OPTION, 56, -228, 402)
        panel.weakenedSoulNote = Label(panel, L.WEAKENED_SOUL_NOTE, 56, -252, 402, "GameFontDisableSmall")
        panel.weakenedSoulCheck:SetScript("OnClick", function(self)
            if InCombatLockdown() then panel:Refresh(); return end
            config.setWeakenedSoul(not not self:GetChecked())
            panel:Refresh()
        end)
        panel.editButtons[#panel.editButtons + 1] = panel.weakenedSoulCheck
        Divider(panel, -290)
        Label(panel, L.SYMMETRY_HEADING, 22, -306, 436, "GameFontNormal")
        panel.symmetryHint = Label(panel, L.SYMMETRY_HELP, 22, -331, 436)
        Slider("gap", L.SYMMETRY_GAP, 22, -375, 40, 400, function(value)
            config.setSymmetric(value, panel.controls.vertical.slider:GetValue())
        end)
        Slider("vertical", L.SYMMETRY_VERTICAL, 254, -375, -250, 250, function(value)
            config.setSymmetric(panel.controls.gap.slider:GetValue(), value)
        end)

        panel.previewButton = Button(L.PREVIEW_BOTH_BUTTON, 22, -438, 436, config.preview)
        panel.previewButton:SetHeight(28)
        panel.moveButton = Button(L.MOVE_BUTTON, 22, -476, 140, config.move)
        panel.lockButton = Button(L.LOCK_BUTTON, 170, -476, 140, config.lock)
        panel.resetBarsButton = Button(L.RESET_BARS_BUTTON, 318, -476, 140, config.resetPositions)
        panel.state = Label(panel, "", 22, -514, 436, "GameFontDisableSmall")
        Divider(panel, -538)
        panel.referencesHeading = Label(panel, L.REFERENCES_HEADING, 22, -555, 436, "GameFontNormalSmall")
        panel.playerReference = Label(panel, "", 22, -580, 214)
        panel.targetReference = Label(panel, "", 254, -580, 204)
        panel.calibratePlayerButton = Button(L.CALIBRATE_PLAYER_BUTTON, 22, -604, 214,
            function() config.calibrate("player") end)
        panel.calibrateTargetButton = Button(L.CALIBRATE_TARGET_BUTTON, 244, -604, 214,
            function() config.calibrate("target") end)
        panel.dataNote = Label(panel, L.VISUAL_DATA_NOTE, 22, -647, 436, "GameFontDisableSmall")

        function panel:Refresh()
            local db = config.getSettings()
            local enabled = not InCombatLockdown()
            self.refreshing = true
            self.controls.width:Refresh(db.width, enabled)
            self.controls.height:Refresh(db.height, enabled)
            self.controls.opacity:Refresh(db.opacity * 100, enabled)
            self.controls.textSize:Refresh(db.textSize, enabled)
            self.controls.gap:Refresh((db.target.x - db.player.x) / 2, enabled)
            self.controls.vertical:Refresh((db.player.y + db.target.y) / 2, enabled)
            self.weakenedSoulCheck:SetChecked(db.showWeakenedSoul == true)
            self.weakenedSoulCheck:SetAlpha(enabled and 1 or 0.4)
            self.weakenedSoulLabel:SetAlpha(enabled and 1 or 0.55)
            self.weakenedSoulNote:SetAlpha(enabled and 1 or 0.55)
            self.refreshing = false
            -- Absorb references only exist with native amounts.
            local native = db.source == "native"
            for _, region in ipairs({ self.referencesHeading, self.playerReference, self.targetReference,
                self.calibratePlayerButton, self.calibrateTargetButton }) do
                region:SetShown(native)
            end
            self.dataNote:SetText(native and L.VISUAL_DATA_NOTE or L.OCTO_DATA_NOTE)
            for _, button in ipairs(self.editButtons) do button:SetEnabled(enabled) end
            self.state:SetText(enabled and L.VISUAL_SAVED or L.VISUAL_COMBAT)
            self.symmetryHint:SetText((db.player.x ~= -db.target.x or db.player.y ~= db.target.y)
                and L.SYMMETRY_ASYMMETRIC or L.SYMMETRY_HELP)
            self.previewButton:SetText(config.isPreview and config.isPreview()
                and L.PREVIEW_STOP_BUTTON or L.PREVIEW_BOTH_BUTTON)
        end
        panel:SetScript("OnShow", function(self) self:Refresh() end)
        panel:Refresh()
    end
    panel:Hide()
    return panel
end
