-- Settings.lua：存档初始化 + ESC → 选项 → 插件 里的设置面板
local ADDON, ns = ...
local L = ns.L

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
    title:SetText(L["Gadfly Reminders"])

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetText(L["Check the reminders you want enabled. Hold the right mouse button on an icon to drag the whole group."])

    local rows = {}
    for i, c in ipairs(ns.Checks.list) do
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", 16, -60 - (i - 1) * 30)

        local text = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("LEFT", cb, "RIGHT", 4, 1)

        cb:SetScript("OnClick", function(self)
            GadflyDB.enabled[c.key] = self:GetChecked() and true or false
            ns.RequestRefresh()
        end)
        rows[#rows + 1] = {
            check = c,
            cb = cb,
            text = text
        }
    end

    -- 每次打开面板时刷新勾选状态和文字（法术/物品名可能刚刚才加载完）
    panel:SetScript("OnShow", function()
        for _, row in ipairs(rows) do
            row.cb:SetChecked(ns.IsEnabled(row.check.key))
            row.text:SetText(row.check.label())
        end
    end)

    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
end

ns.Settings = {
    Init = function()
        InitDB()
        BuildPanel()
    end
}
