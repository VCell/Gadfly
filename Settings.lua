-- Settings.lua：存档初始化 + ESC → 选项 → 插件 里的设置面板
local ADDON, ns = ...

-- 某个检测项是否开启（默认开启）
function ns.IsEnabled(key)
    if not GadflyDB or not GadflyDB.enabled then
        return true
    end
    return GadflyDB.enabled[key] ~= false
end

local function InitDB()
    GadflyDB = GadflyDB or {}
    GadflyDB.enabled = GadflyDB.enabled or {}
    for _, c in ipairs(ns.Checks.list) do
        if GadflyDB.enabled[c.key] == nil then
            GadflyDB.enabled[c.key] = true
        end
    end
end

local function BuildPanel()
    local panel = CreateFrame("Frame")
    panel.name = "Gadfly"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Gadfly 小提醒")

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetText("勾选需要开启的提醒项。图标上按住鼠标右键可拖动整体位置。")

    local boxes = {}
    for i, c in ipairs(ns.Checks.list) do
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", 16, -60 - (i - 1) * 30)

        local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
        text:SetText(c.label)

        cb:SetScript("OnClick", function(self)
            GadflyDB.enabled[c.key] = self:GetChecked() and true or false
            ns.RequestRefresh()
        end)
        boxes[c.key] = cb
    end

    local function RefreshBoxes()
        for key, cb in pairs(boxes) do
            cb:SetChecked(ns.IsEnabled(key))
        end
    end
    panel:SetScript("OnShow", RefreshBoxes)
    panel.refresh = RefreshBoxes -- 旧版设置界面使用

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

ns.Settings = {
    Init = function()
        InitDB()
        BuildPanel()
    end
}
