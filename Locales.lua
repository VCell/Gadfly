-- Locales.lua：界面文字本地化
-- 用法：代码里写 L["英文原文"]；没有对应翻译时，直接显示英文原文。
-- 想加别的语言（比如 zhTW），照下面 zhCN 的写法再加一段 if 即可。
local ADDON, ns = ...

local L = setmetatable({}, {
    __index = function(_, key)
        return key
    end
})
ns.L = L

if GetLocale() == "zhCN" then
    -- 设置面板
    L["Gadfly Reminders"] = "Gadfly 小提醒"
    L["Check the reminders you want enabled. Hold the right mouse button on an icon to drag the whole group."] =
        "勾选需要开启的提醒项。图标上按住鼠标右键可拖动整体位置。"

    -- 鼠标提示
    L["Left-click to resolve, right-drag to move"] = "左键点击解决，右键拖动可移动位置"

    -- 提醒项（%s 会被替换成游戏里的法术 / 物品名，所以英文和中文客户端都能显示正确名字）
    L["Mining: %s is not active"] = "采矿：未开启%s"
    L["Herbalism: %s is not active"] = "采药：未开启%s"
    L["%s: %s is not active"] = "%s：未开启%s"
    L["%s: not equipped"] = "%s：未装备"
    L["Ready to use: %s"] = "可使用：%s"
    L["Ready to craft: %s"] = "可制造：%s"
end
