-- Checks.lua：所有检测项
-- 每个检测项：
--   key     唯一标识（也是设置项的键）
--   label   显示名（设置面板 / 鼠标提示）
--   needed()  返回 true 表示"需要提醒"；抛出错误表示"这一项当前读不到可靠数据"，会被跳过
--   icon()    返回图标贴图
--   action()  （可选）返回左键点击时的安全属性表，如 {type="spell", spell=名字}
-- 以后加新提醒，往 list 里再加一项即可。
local ADDON, ns = ...

local QUESTION_MARK = 134400 -- INV_Misc_QuestionMark

------------------------------------------------------------
-- API 封装（只面向无限服客户端 16001）
------------------------------------------------------------
-- 战斗 / 首领战 / PvP 中，光环和冷却数据可能是"受限值"，读不到真实数据。
-- 此时不能把"读不到"当成"没有 buff / 冷却完毕"，所以在读取前先判断：
--   C_Secrets.ShouldAurasBeSecret()     光环查询通常会返回受限值
--   C_Secrets.ShouldCooldownsBeSecret() 冷却查询通常会返回受限值
-- 为 true 时抛出错误，Gadfly.lua 里的 pcall 会跳过这一项（既不提醒，也不误判）。
-- 注意：C_Secrets.HasSecretRestrictions() 表示"这个客户端是否启用了受限机制"（构建级开关），
--       不是"当前是否受限"，所以不能用来做这个判断。
local function CheckAurasReadable()
    if C_Secrets.ShouldAurasBeSecret() then
        error("aura data is secret", 0)
    end
end

local function CheckCooldownsReadable()
    if C_Secrets.ShouldCooldownsBeSecret() then
        error("cooldown data is secret", 0)
    end
end

local function SpellInfo(id)
    local info = C_Spell.GetSpellInfo(id)
    if info then
        return info.name, info.iconID
    end
    return nil
end

local function IsKnown(id)
    return C_SpellBook.IsSpellKnown(id)
end

local function HasAuraID(id)
    CheckAurasReadable()
    return C_UnitAuras.GetPlayerAuraBySpellID(id) ~= nil
end

local function ItemCount(id)
    return C_Item.GetItemCount(id)
end

local function ItemIcon(id)
    local _, _, _, _, icon = C_Item.GetItemInfoInstant(id)
    return icon
end

local function SpellReady(id)
    CheckCooldownsReadable()
    local info = C_Spell.GetSpellCooldown(id)
    local duration = info and info.duration
    return (not duration) or duration <= 1.5 -- 1.5 秒以内视为公共冷却，不算冷却中
end

local function CurrentInstanceID()
    local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    return instanceID
end

local function ItemReady(id)
    CheckCooldownsReadable()
    local _, duration = C_Container.GetItemCooldown(id)
    return (not duration) or duration <= 1.5
end

------------------------------------------------------------
-- 复用的小工具
------------------------------------------------------------
local function SpellIcon(id)
    local _, icon = SpellInfo(id)
    return icon or QUESTION_MARK
end

local function SpellAction(id)
    local name = SpellInfo(id)
    if name then
        return {
            type = "spell",
            spell = name
        }
    end
end

------------------------------------------------------------
-- 检测项
------------------------------------------------------------
local FIND_MINERALS, FIND_HERBS = 2580, 2383
local MAGIC_ITEM, MAGIC_BUFF = 275730, 1297774 -- 奥术香炉 / 魔法感知
local COMMISSION_ITEMS = {13209, 19812, 12846} -- 点击时按此顺序找背包里的第一件并装备
local COMMISSION_BUFF = 17670 -- 银色黎明委任勋章
local FOCUS_SPELL = 1225469 -- 潜心研究
local TRANSMUTE_ARCANITE = 17187 -- 炼金术：奥金锭
local SALT_ITEM = 15846 -- 请核实：能使用并产出精炼石中盐的物品

-- 副本 instanceID：斯坦索姆 329，通灵学院 289
local COMMISSION_INSTANCES = {
    [329] = true,
    [289] = true
}

ns.Checks = {
    list = {{
        key = "mining",
        label = "采矿：未开启搜索矿点",
        needed = function()
            return IsKnown(FIND_MINERALS) and not HasAuraID(FIND_MINERALS)
        end,
        icon = function()
            return SpellIcon(FIND_MINERALS)
        end,
        action = function()
            return SpellAction(FIND_MINERALS)
        end
    }, {
        key = "herbs",
        label = "采药：未开启搜索草药",
        needed = function()
            return IsKnown(FIND_HERBS) and not HasAuraID(FIND_HERBS)
        end,
        icon = function()
            return SpellIcon(FIND_HERBS)
        end,
        action = function()
            return SpellAction(FIND_HERBS)
        end
    }, {
        key = "magic",
        label = "魔法感知：使用奥术香炉",
        needed = function()
            return ItemCount(MAGIC_ITEM) > 0 and not HasAuraID(MAGIC_BUFF)
        end,
        icon = function()
            return ItemIcon(MAGIC_ITEM) or QUESTION_MARK
        end,
        action = function()
            return {
                type = "item",
                item = "item:" .. MAGIC_ITEM
            }
        end
    }, {
        key = "commission",
        label = "银色黎明委任勋章：未装备",
        needed = function()
            return COMMISSION_INSTANCES[CurrentInstanceID()] and not HasAuraID(COMMISSION_BUFF)
        end,
        icon = function()
            return SpellIcon(COMMISSION_BUFF)
        end,
        action = function()
            -- 依次检查背包，找到第一件就装备（对可装备物品，"使用"即为装备）
            for _, itemID in ipairs(COMMISSION_ITEMS) do
                if ItemCount(itemID) > 0 then
                    return {
                        type = "item",
                        item = "item:" .. itemID
                    }
                end
            end
        end
    }, {
        key = "focus",
        label = "潜心研究：技能可用",
        needed = function()
            return IsKnown(FOCUS_SPELL) and SpellReady(FOCUS_SPELL)
        end,
        icon = function()
            return SpellIcon(FOCUS_SPELL)
        end,
        action = function()
            return SpellAction(FOCUS_SPELL)
        end
    }, {
        key = "arcanite",
        label = "炼金术：奥金锭可制造",
        needed = function()
            return IsKnown(TRANSMUTE_ARCANITE) and SpellReady(TRANSMUTE_ARCANITE)
        end,
        icon = function()
            return SpellIcon(TRANSMUTE_ARCANITE)
        end,
        action = function()
            return SpellAction(TRANSMUTE_ARCANITE)
        end
    }, {
        key = "salt",
        label = "制皮：精炼石中盐可制造",
        needed = function()
            return ItemCount(SALT_ITEM) > 0 and ItemReady(SALT_ITEM)
        end,
        icon = function()
            return ItemIcon(SALT_ITEM) or QUESTION_MARK
        end,
        action = function()
            return {
                type = "item",
                item = "item:" .. SALT_ITEM
            }
        end
    }}
}
