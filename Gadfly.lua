-- Gadfly.lua：事件入口、整体初始化与刷新控制
local ADDON, ns = ...

-- 战场 / 竞技场里不显示任何提醒（想在战场里也提醒就改成 false）
local HIDE_IN_PVP = true

local SHORT_DELAY = 0.5 -- 普通事件：合并短时间内的多次事件
local LONG_DELAY = 3 -- 读条/复活/换区/首领战结束后：buff、冷却状态可能还没就绪，等久一点

local frame = CreateFrame("Frame")
local delay -- 延迟刷新倒计时
local encounterActive = false -- 首领战进行中（ENCOUNTER_START ~ ENCOUNTER_END）

local function Refresh()
    if InCombatLockdown() then
        ns.Layout.SetShown(false)
        return
    end

    local active = {}

    local _, instanceType = IsInInstance()
    local pvp = HIDE_IN_PVP and (instanceType == "pvp" or instanceType == "arena")

    -- 战场里、首领战中、死亡时：不提醒
    -- （数据受限的情况由 Checks.lua 里各项检测自己判断：读不到就抛错，由下面的 pcall 跳过该项）
    if not pvp and not encounterActive and not UnitIsDeadOrGhost("player") then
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
    ns.Layout.SetShown(true) -- 状态已更新完，才重新显示整体
end

-- 请求刷新（短延迟合并多次事件；已有更长的倒计时时保留较长的，避免被频繁事件饿死或提前触发）
function ns.RequestRefresh(seconds)
    delay = math.max(delay or 0, seconds or SHORT_DELAY)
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

-- 这些事件之后状态（buff、冷却）可能还没就绪，用更长的延迟
local SLOW_EVENTS = {
    PLAYER_ENTERING_WORLD = true,
    ZONE_CHANGED_NEW_AREA = true,
    PLAYER_ALIVE = true,
    PLAYER_UNGHOST = true
}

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
        frame:RegisterEvent("BAG_UPDATE_COOLDOWN")
        frame:RegisterUnitEvent("UNIT_AURA", "player")
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("ENCOUNTER_START")
        frame:RegisterEvent("ENCOUNTER_END")
        return
    end

    -- 进入战斗：立刻隐藏整体（隐藏的是普通框体，战斗中也可以操作）
    if event == "PLAYER_REGEN_DISABLED" then
        ns.Layout.SetShown(false)
        return
    end

    -- 脱战：先不显示，等延迟后重新检查完再显示，避免闪一下战斗前的旧状态
    if event == "PLAYER_REGEN_ENABLED" then
        ns.RequestRefresh(SHORT_DELAY)
        return
    end

    if event == "ENCOUNTER_START" then
        encounterActive = true
        ns.Layout.SetShown(false)
        return
    end

    if event == "ENCOUNTER_END" then
        encounterActive = false
        ns.RequestRefresh(LONG_DELAY)
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        encounterActive = false -- 读条/重载后重置，避免标记卡死（受限状态由 IsRestricted 兜底）
    end

    ns.RequestRefresh(SLOW_EVENTS[event] and LONG_DELAY or SHORT_DELAY)
end)

frame:RegisterEvent("ADDON_LOADED")
