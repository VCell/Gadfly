-- Gadfly.lua：事件入口、整体初始化与刷新控制
local ADDON, ns = ...

local frame = CreateFrame("Frame")
local delay -- 延迟刷新倒计时
local pending -- 战斗中请求过刷新，脱战后补做

local function Refresh()
    if InCombatLockdown() then
        pending = true -- 安全按钮战斗中不能显示/隐藏/移动
        return
    end
    pending = false

    local active = {}
    if not UnitIsDeadOrGhost("player") then
        for _, check in ipairs(ns.Checks.list) do
            if ns.IsEnabled(check.key) then
                local ok, needed = pcall(check.needed)
                if ok and needed then
                    active[#active + 1] = check
                end
            end
        end
    end
    ns.Layout.Update(active)
end

-- 请求刷新（短延迟合并多次事件；不重置倒计时，避免被频繁事件饿死）
function ns.RequestRefresh()
    delay = delay or 0.5
end

frame:SetScript("OnUpdate", function(_, elapsed)
    if not delay then
        return
    end
    delay = delay - elapsed
    if delay <= 0 then
        delay = nil
        Refresh()
    end
end)

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then
            return
        end
        frame:UnregisterEvent("ADDON_LOADED")
        ns.Settings.Init()
        ns.Layout.Init()

        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        frame:RegisterEvent("PLAYER_ALIVE")
        frame:RegisterEvent("PLAYER_DEAD")
        frame:RegisterEvent("PLAYER_UNGHOST")
        frame:RegisterEvent("SPELLS_CHANGED")
        frame:RegisterEvent("SKILL_LINES_CHANGED")
        frame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        frame:RegisterEvent("BAG_UPDATE_DELAYED")
        frame:RegisterEvent("UNIT_AURA")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("BAG_UPDATE_COOLDOWN")
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        if pending then
            Refresh()
        end
        return
    end

    if event == "UNIT_AURA" and arg1 ~= "player" then
        return
    end

    ns.RequestRefresh()
end)

frame:RegisterEvent("ADDON_LOADED")
