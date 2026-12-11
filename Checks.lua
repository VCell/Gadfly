-- Checks.lua：所有检测项
-- 每个检测项：
--   key     唯一标识（也是设置项的键）
--   label   显示名（设置面板 / 鼠标提示）
--   needed()  返回 true 表示"需要提醒"
--   icon()    返回图标贴图
--   action()  （可选）返回左键点击时的安全属性表，如 {type="spell", spell=名字}
-- 以后加新提醒，往 list 里再加一项即可。
local ADDON, ns = ...

local QUESTION_MARK = 134400 -- INV_Misc_QuestionMark

------------------------------------------------------------
-- 兼容层（两种客户端 API 都兼容）
------------------------------------------------------------
local function SpellInfo(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if info then
            return info.name, info.iconID
        end
        return nil
    end
    local name, _, icon = GetSpellInfo(id)
    return name, icon
end

local function IsKnown(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        return C_SpellBook.IsSpellKnown(id)
    end
    if IsPlayerSpell then
        return IsPlayerSpell(id)
    end
    return IsSpellKnown(id)
end

local function HasAuraID(id)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(id) ~= nil
    end
    for i = 1, 40 do
        local name, _, _, _, _, _, _, _, _, spellId = UnitAura("player", i, "HELPFUL")
        if not name then
            break
        end
        if spellId == id then
            return true
        end
    end
    return false
end

local function ItemCount(id)
    if C_Item and C_Item.GetItemCount then
        return C_Item.GetItemCount(id)
    end
    return GetItemCount(id)
end

local function ItemIcon(id)
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, icon = C_Item.GetItemInfoInstant(id)
        return icon
    end
    local _, _, _, _, icon = GetItemInfoInstant(id)
    return icon
end

local function SpellReady(id)
    local duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(id)
        duration = info and info.duration
    else
        local _, d = GetSpellCooldown(id)
        duration = d
    end
    return (not duration) or duration <= 1.5 -- 1.5 秒以内视为公共冷却，不算冷却中
end

local function CurrentInstanceID()
    local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    return instanceID
end

local function ItemReady(id)
    local duration
    if C_Container and C_Container.GetItemCooldown then
        local _, d = C_Container.GetItemCooldown(id)
        duration = d
    elseif C_Item and C_Item.GetItemCooldown then
        local _, d = C_Item.GetItemCooldown(id)
        duration = d
    else
        local _, d = GetItemCooldown(id)
        duration = d
    end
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
