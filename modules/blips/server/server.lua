---@class BlipsManager
---@field new fun(): BlipsManager
local object <const> = lib.class('module.BlipsManager')

function object:constructor()
    self:init()
end

function object:init()
    self.lastPing = {}
    self.nextId = 0

    RegisterNetEvent('nt-squads:ping', function(squadId, action, x, y, z)
        self:request(tonumber(source), squadId, action, x, y, z)
    end)
end

function object:request(player, squadId, action, x, y, z)
    local currentId = SquadsManager.membership[player]
    if not currentId or currentId ~= squadId or Config.PingDistance <= 0 then return end

    local squad = SquadsManager.squads[currentId]
    local now = GetGameTimer()
    if self.lastPing[player] and now - self.lastPing[player] < 350 then return end
    self.lastPing[player] = now

    if action == 'clear' then
        local marker = type(x) == 'number' and squad.markers[x]
        if marker and marker.owner == player then
            squad.markers[x] = nil
            self:publishRemoval(squad, { x })
        end
        return
    end

    if action ~= 'place' or not self:isValidPosition(player, x, y, z) then return end

    local count = 0
    for _, marker in pairs(squad.markers) do
        if marker.owner == player then count = count + 1 end
    end
    if count >= Config.MaxPingsPerPlayer then return end

    self.nextId = self.nextId + 1
    local marker = { owner = player, coords = vector3(x, y, z), name = squad.members[player].name }
    squad.markers[self.nextId] = marker
    for recipient in pairs(squad.members) do
        TriggerClientEvent('nt-squads:pingAdded', recipient, self.nextId, marker)
    end
end

function object:isValidPosition(player, x, y, z)
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then return false end
    if not (math.abs(x) <= 20000 and math.abs(y) <= 20000 and math.abs(z) <= 4000) then return false end

    local ped = GetPlayerPed(player)
    if ped == 0 or not DoesEntityExist(ped) then return false end

    return #(GetEntityCoords(ped) - vector3(x, y, z)) <= Config.PingDistance + 40
end

function object:publishRemoval(squad, ids)
    for player in pairs(squad.members) do
        TriggerClientEvent('nt-squads:pingsRemoved', player, ids)
    end
end

function object:removePlayerPings(squad, player)
    self.lastPing[player] = nil
    local removed = {}
    for id, marker in pairs(squad.markers) do
        if marker.owner == player then
            squad.markers[id] = nil
            removed[#removed + 1] = id
        end
    end
    if #removed > 0 then self:publishRemoval(squad, removed) end
end

BlipsManager = object:new()
