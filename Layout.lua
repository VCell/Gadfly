-- Layout.lua：图标布局（横向排列）、左键触发、右键拖动整体并保存位置
local ADDON, ns = ...
local L = ns.L

local Layout = {}
ns.Layout = Layout

local ICON_SIZE, GAP = 48, 8
local DEFAULT_POS = {"LEFT", "LEFT", 60, 0} -- point, relativePoint, x, y

local anchor -- 整体锚点（可拖动）
local buttons = {} -- key -> 按钮
local moving = false
local container -- 战斗中自动隐藏的容器（由安全状态驱动，战斗中也能隐藏）
local gate -- 用来控制整体透明度（战斗中也能改透明度），在状态刷新完成前保持透明

local function ApplyPosition()
    local p = (GadflyDB and GadflyDB.pos) or DEFAULT_POS
    anchor:ClearAllPoints()
    anchor:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function SavePosition()
    local point, _, relPoint, x, y = anchor:GetPoint()
    GadflyDB.pos = {point, relPoint, x, y}
end

local function CreateButton(check)
    local btn = CreateFrame("Button", "GadflyButton_" .. check.key, gate, "SecureActionButtonTemplate")
    btn:SetSize(ICON_SIZE, ICON_SIZE)
    btn:RegisterForClicks("LeftButtonUp", "LeftButtonDown") -- 只有左键触发动作

    btn.bg = btn:CreateTexture(nil, "BACKGROUND")
    btn.bg:SetPoint("TOPLEFT", -2, 2)
    btn.bg:SetPoint("BOTTOMRIGHT", 2, -2)
    btn.bg:SetColorTexture(1, 0.1, 0.1, 0.6)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()

    -- 右键拖动整体（战斗中不允许）
    btn:HookScript("OnMouseDown", function(_, button)
        if button == "RightButton" and not InCombatLockdown() then
            moving = true
            anchor:StartMoving()
        end
    end)
    btn:HookScript("OnMouseUp", function(_, button)
        if moving then
            moving = false
            anchor:StopMovingOrSizing()
            SavePosition()
        end
    end)

    -- 鼠标提示
    btn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(check.label())
        GameTooltip:AddLine(L["Left-click to resolve, right-drag to move"], 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    btn:Hide()
    buttons[check.key] = btn
end

function Layout.Init()
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(1, 1)
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)

    container = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    container:SetSize(1, 1)
    container:SetPoint("CENTER")
    RegisterStateDriver(container, "visibility", "[combat] hide; show")

    gate = CreateFrame("Frame", nil, container)
    gate:SetSize(1, 1)
    gate:SetPoint("CENTER")
    gate:SetAlpha(0) -- 第一次刷新完成之前保持透明

    ApplyPosition()

    for _, check in ipairs(ns.Checks.list) do
        CreateButton(check)
    end
end

-- 整体显示/隐藏，用透明度实现。战斗中也可以调用：
-- 有安全按钮作为子框体的框体，战斗中不能 Show/Hide，但可以改透明度。
function Layout.SetShown(shown)
    if shown then
        gate:SetAlpha(1)
    else
        gate:SetAlpha(0)
    end
end

-- active：当前需要显示的检测项数组（按顺序横向排列）。只能在非战斗状态调用。
function Layout.Update(active)
    local index = {}
    for i, check in ipairs(active) do
        index[check.key] = i
    end

    for _, check in ipairs(ns.Checks.list) do
        local btn = buttons[check.key]
        local i = index[check.key]
        if i then
            local action = check.action and check.action()
            btn:SetAttribute("type", action and action.type or nil)
            btn:SetAttribute("spell", action and action.spell or nil)
            btn:SetAttribute("item", action and action.item or nil)
            btn.icon:SetTexture(check.icon())
            btn:ClearAllPoints()
            btn:SetPoint("LEFT", anchor, "LEFT", (i - 1) * (ICON_SIZE + GAP), 0)
            btn:Show()
        else
            btn:Hide()
        end
    end
end
