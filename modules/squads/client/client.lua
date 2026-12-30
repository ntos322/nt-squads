---@class CSquadsManager
---@field new fun(): CSquadsManager
local object <const> = lib.class('module.CSquadsManager')
local corners <const> = {
    ['top-left'] = true,
    ['top-right'] = true,
    ['bottom-left'] = true,
    ['bottom-right'] = true
}

function object:constructor()
    self:init()
end

function object:init()
    self.visible = false
    self.roster = {}
    self.members = {}
    self.blips = {}
    self.blipDistanceSquared = math.max(0, Config.BlipDistance) ^ 2
    local corner = GetResourceKvpString('squadHudCorner')
    self.hudSettings = {
        corner = corners[corner] and corner or 'top-right',
        x = GetResourceKvpInt('squadHudX'),
        y = GetResourceKvpInt('squadHudY'),
        enabled = GetResourceKvpInt('squadHudHidden') == 0
    }

    RegisterNetEvent('nt-squads:roster', function(roster, summary)
        self.squadSummary = summary
        self.roster = roster
        self.members = {}
        for _, member in ipairs(roster) do
            self.members[member.id] = member
        end
        self:updateBlips()
        SendNUIMessage({ action = 'squadRoster', data = roster })
    end)

    RegisterNetEvent('nt-squads:vitals', function(changes)
        for _, change in ipairs(changes) do
            local member = self.members[change[1]]
            if member then
                member.health = change[2] or nil
                member.armor = change[3] or nil
            end
        end
        SendNUIMessage({ action = 'squadVitals', data = changes })
    end)

    RegisterNUICallback('squadHudReady', function(_, cb)
        SendNUIMessage({ action = 'squadRoster', data = self.roster })
        SendNUIMessage({ action = 'squadHudSettings', data = self.hudSettings })
        cb({})
    end)

    RegisterNUICallback('saveSquadHud', function(data, cb)
        local settings = self:saveHudSettings(data)
        cb(settings and { settings = settings } or { error = 'Invalid HUD settings.' })
    end)

    RegisterCommand('squads', function()
        self:setVisible(not self.visible)
    end, false)

    RegisterNUICallback('hideUI', function(_, cb)
        self:setVisible(false)
        cb({})
    end)

    RegisterNUICallback('squadRequest', function(data, cb)
        if not self.visible or type(data) ~= 'table' then
            cb({ error = 'The squads menu is closed.' })
            return
        end

        local ok, response = pcall(lib.callback.await, 'nt-squads:request', false, data.action, data)
        cb(ok and response or { error = 'Unable to reach the squads server.' })
    end)

    AddEventHandler('onClientResourceStop', function(resource)
        if resource ~= GetCurrentResourceName() then return end
        for id in pairs(self.blips) do
            self:removeBlip(id)
        end
        if self.visible then SetNuiFocus(false, false) end
    end)
end

function object:removeBlip(id)
    local blip = self.blips[id]
    if not blip then return end

    if DoesBlipExist(blip.handle) then RemoveBlip(blip.handle) end
    self.blips[id] = nil
end

function object:getNearbyPed(id, origin)
    local player = GetPlayerFromServerId(id)
    if player == -1 then return end

    local ped = GetPlayerPed(player)
    if ped == 0 or not DoesEntityExist(ped) then return end

    local coords = GetEntityCoords(ped)
    local dx, dy, dz = coords.x - origin.x, coords.y - origin.y, coords.z - origin.z
    if dx * dx + dy * dy + dz * dz <= self.blipDistanceSquared then
        return ped
    end
end

function object:updateMemberBlip(id, name, ped)
    local blip = self.blips[id]
    if blip and (blip.ped ~= ped or not DoesBlipExist(blip.handle)) then
        self:removeBlip(id)
        blip = nil
    end
    if not ped then return end

    if not blip then
        local handle = AddBlipForEntity(ped)
        if handle == 0 then return end
        SetBlipSprite(handle, 171)
        SetBlipDisplay(handle, 2)
        blip = { handle = handle, ped = ped }
        self.blips[id] = blip
    end

    if blip.name ~= name then
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(name)
        EndTextCommandSetBlipName(blip.handle)
        blip.name = name
    end
end

function object:updateBlips()
    for id in pairs(self.blips) do
        if not self.members[id] then self:removeBlip(id) end
    end

    if self.blipDistanceSquared == 0 or #self.roster < 2 then return end

    local ownId = GetPlayerServerId(PlayerId())
    local origin = GetEntityCoords(PlayerPedId())

    for id, member in pairs(self.members) do
        if id ~= ownId then
            self:updateMemberBlip(id, member.name, self:getNearbyPed(id, origin))
        end
    end

    if self.blipUpdatePending then return end
    self.blipUpdatePending = true
    SetTimeout(750, function()
        self.blipUpdatePending = false
        self:updateBlips()
    end)
end

function object:saveHudSettings(data)
    if type(data) ~= 'table' or not corners[data.corner] or type(data.enabled) ~= 'boolean' then return end

    local x = type(data.x) == 'number' and math.tointeger(data.x)
    local y = type(data.y) == 'number' and math.tointeger(data.y)
    if not x or not y or x < 0 or y < 0 or x > 40 or y > 40 then return end

    self.hudSettings = { corner = data.corner, x = x, y = y, enabled = data.enabled }
    SetResourceKvp('squadHudCorner', data.corner)
    SetResourceKvpInt('squadHudX', x)
    SetResourceKvpInt('squadHudY', y)
    SetResourceKvpInt('squadHudHidden', data.enabled and 0 or 1)
    return self.hudSettings
end

function object:setVisible(visible)
    self.visible = visible
    SetNuiFocus(visible, visible)
    if visible then
        SendNUIMessage({ action = 'squadMenuTheme', data = Config.MenuTheme })
    end
    SendNUIMessage({ action = 'setVisible', data = visible })
end

CSquadsManager = object:new()
