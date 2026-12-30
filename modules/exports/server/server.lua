---@class SquadsExports
---@field new fun(): SquadsExports
local object <const> = lib.class('module.SquadsExports')

function object:constructor()
    self:init()
end

function object:init()
    exports('GetCurrentSquad', function(playerId)
        return self:getSquad(SquadsManager.membership[tonumber(playerId)])
    end)

    exports('GetCurrentSquadId', function(playerId)
        return SquadsManager.membership[tonumber(playerId)]
    end)

    exports('GetSquad', function(squadId)
        return self:getSquad(tonumber(squadId))
    end)

    exports('GetSquads', function()
        return SquadsManager:snapshot().squads
    end)

    exports('GetSquadMembers', function(squadId)
        local squad = SquadsManager.squads[tonumber(squadId)]
        return squad and SquadsManager:getRoster(squad) or {}
    end)

    exports('IsInSquad', function(playerId)
        return SquadsManager.membership[tonumber(playerId)] ~= nil
    end)

    exports('ArePlayersInSameSquad', function(firstPlayerId, secondPlayerId)
        local firstSquad = SquadsManager.membership[tonumber(firstPlayerId)]
        return firstSquad ~= nil and firstSquad == SquadsManager.membership[tonumber(secondPlayerId)]
    end)
end

function object:getSquad(id)
    local squad = SquadsManager.squads[id]
    if not squad then return end

    local snapshot = SquadsManager:getSquadSummary(id, squad)
    snapshot.members = SquadsManager:getRoster(squad)
    return snapshot
end

SquadsExports = object:new()
