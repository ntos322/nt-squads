---@class CSquadsExports
---@field new fun(): CSquadsExports
local object <const> = lib.class('module.CSquadsExports')

function object:constructor()
    self:init()
end

function object:init()
    exports('GetCurrentSquad', function()
        local summary = CSquadsManager.squadSummary
        if not summary then return end

        local squad = lib.table.deepclone(summary)
        squad.members = lib.table.deepclone(CSquadsManager.roster)
        return squad
    end)

    exports('GetCurrentSquadId', function()
        local summary = CSquadsManager.squadSummary
        return summary and summary.id
    end)

    exports('GetSquadMembers', function()
        return lib.table.deepclone(CSquadsManager.roster)
    end)

    exports('IsInSquad', function()
        return CSquadsManager.squadSummary ~= nil
    end)

    exports('IsSquadMember', function(playerId)
        return CSquadsManager.members[tonumber(playerId)] ~= nil
    end)
end

CSquadsExports = object:new()
