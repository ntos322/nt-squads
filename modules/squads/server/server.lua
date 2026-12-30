---@class SquadsManager
---@field new fun(): SquadsManager
local object <const> = lib.class('module.SquadsManager')

function object:constructor()
    self:init()
end

function object:init()
    self.squads = {}
    self.membership = {}
    self.nextId = 0

    lib.callback.register('nt-squads:request', function(player, action, data)
        return self:request(player, action, data)
    end)

    AddEventHandler('playerDropped', function()
        self:leave(tonumber(source), true)
    end)
end

function object:getSquadSummary(id, squad)
    return {
        id = id,
        name = squad.name,
        locked = squad.password ~= '',
        count = squad.count
    }
end

function object:snapshot(player)
    local squads = {}

    for id, squad in pairs(self.squads) do
        squads[#squads + 1] = self:getSquadSummary(id, squad)
    end

    table.sort(squads, function(a, b)
        return a.id < b.id
    end)

    return { squads = squads, currentId = self.membership[player] }
end

function object:getCharacterName(player)
    if Config.Framework == 'esx' and GetResourceState('es_extended') == 'started' then
        local framework = exports.es_extended:getSharedObject()
        local xPlayer = framework.GetPlayerFromId(player)
        return xPlayer and xPlayer.getName()
    end

    if Config.Framework == 'qb' and GetResourceState('qb-core') == 'started' then
        local framework = exports['qb-core']:GetCoreObject()
        local qbPlayer = framework.Functions.GetPlayer(player)
        local character = qbPlayer and qbPlayer.PlayerData and qbPlayer.PlayerData.charinfo
        if character then
            local name = ('%s %s'):format(character.firstname or '', character.lastname or '')
            return name:match('^%s*(.-)%s*$')
        end
    end
end

function object:getMemberName(player)
    if Config.NameSource == 'character' then
        local ok, name = pcall(self.getCharacterName, self, player)
        if ok and type(name) == 'string' and name:find('%S') then return name end
    end

    return GetPlayerName(player) or ('Player %d'):format(player)
end

function object:join(player, id, password)
    local squad = self.squads[id]
    if not squad then return 'That squad no longer exists.' end
    if squad.password ~= '' and squad.password ~= password then
        return 'Incorrect squad password.'
    end

    self.membership[player] = id
    squad.count = squad.count + 1
    squad.members[player] = { id = player, name = self:getMemberName(player) }
    if Config.SyncHealth or Config.SyncArmor then
        self:updateVitals(squad.members[player])
    end
    self:publishRoster(id, squad)
    if Config.PingDistance > 0 then
        TriggerClientEvent('nt-squads:pingSnapshot', player, id, squad.markers)
    end
    self:scheduleVitals()
end

function object:create(player, name, password)
    if type(name) ~= 'string' or #name > 128 or name:find('%c') then
        return 'Enter a valid squad name.'
    end
    if type(password) ~= 'string' or #password > 128 then
        return 'Enter a valid password.'
    end

    name = name:match('^%s*(.-)%s*$')
    local length = utf8.len(name)
    if not length or length > 32 then
        return 'Squad names can have up to 32 characters.'
    end

    self.nextId = self.nextId + 1
    local id = self.nextId

    self.squads[id] = {
        name = name ~= '' and name or ('Squad %d'):format(id),
        password = password,
        count = 0,
        members = {},
        markers = {}
    }

    return self:join(player, id, password)
end

function object:leave(player, disconnected)
    local id = self.membership[player]
    if not id then return end

    self.membership[player] = nil
    local squad = self.squads[id]
    squad.count = squad.count - 1
    squad.members[player] = nil
    BlipsManager:removePlayerPings(squad, player)
    if not disconnected and GetPlayerName(player) then
        if Config.PingDistance > 0 then
            TriggerClientEvent('nt-squads:pingSnapshot', player, false, {})
        end
        TriggerClientEvent('nt-squads:roster', player, {})
    end

    if squad.count == 0 then
        self.squads[id] = nil
    else
        self:publishRoster(id, squad)
    end
end

function object:getRoster(squad)
    local roster = {}
    for _, member in pairs(squad.members) do
        roster[#roster + 1] = {
            id = member.id,
            name = member.name,
            health = member.health,
            armor = member.armor
        }
    end

    table.sort(roster, function(a, b)
        return a.id < b.id
    end)
    return roster
end

function object:publishRoster(id, squad)
    local roster = self:getRoster(squad)
    local summary = self:getSquadSummary(id, squad)
    for player in pairs(squad.members) do
        TriggerClientEvent('nt-squads:roster', player, roster, summary)
    end
end

function object:updateVitals(member)
    local ped = GetPlayerPed(member.id)
    local health = Config.SyncHealth and -1 or nil
    local armor = Config.SyncArmor and -1 or nil

    if ped ~= 0 and DoesEntityExist(ped) then
        if Config.SyncHealth then
            local maxHealth = GetEntityMaxHealth(ped)
            if maxHealth > 0 then
                local baseHealth = maxHealth > 100 and 100 or 0
                local percent = (GetEntityHealth(ped) - baseHealth) * 100 / (maxHealth - baseHealth)
                health = math.floor(math.max(0, math.min(100, percent)) + 0.5)
            end
        end

        if Config.SyncArmor then
            armor = math.max(0, math.min(100, GetPedArmour(ped)))
        end
    end

    if health == member.health and armor == member.armor then return end
    member.health = health
    member.armor = armor
    return { member.id, health or false, armor or false }
end

function object:scheduleVitals()
    if self.vitalsScheduled or not next(self.squads) then return end
    if not Config.SyncHealth and not Config.SyncArmor then return end
    self.vitalsScheduled = true

    -- this will prob impact performance, just so u know
    SetTimeout(500, function()
        self.vitalsScheduled = false

        for _, squad in pairs(self.squads) do
            local changes
            for _, member in pairs(squad.members) do
                local change = self:updateVitals(member)
                if change then
                    changes = changes or {}
                    changes[#changes + 1] = change
                end
            end

            if changes then
                for player in pairs(squad.members) do
                    TriggerClientEvent('nt-squads:vitals', player, changes)
                end
            end
        end

        self:scheduleVitals()
    end)
end

function object:request(player, action, data)
    if action == 'list' then
        return { snapshot = self:snapshot(player) }
    end

    if action == 'leave' then
        self:leave(player)
        return { snapshot = self:snapshot(player) }
    end

    if self.membership[player] then
        return { error = 'Leave your current squad first.', snapshot = self:snapshot(player) }
    end

    if type(data) ~= 'table' then
        return { error = 'Invalid squad request.' }
    end

    local errorMessage
    if action == 'create' then
        errorMessage = self:create(player, data.name or '', data.password or '')
    elseif action == 'join' and type(data.id) == 'number' then
        errorMessage = self:join(player, data.id, data.password)
    else
        return { error = 'Invalid squad request.' }
    end

    return { error = errorMessage, snapshot = self:snapshot(player) }
end

SquadsManager = object:new()
