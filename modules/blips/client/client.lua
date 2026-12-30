---@class CBlipsManager
---@field new fun(): CBlipsManager
local object <const> = lib.class('module.CBlipsManager')
local textureDict <const> = 'nt_squads_pings'
local textureName <const> = 'pin'
local pinHeight <const> = 0.032

function object:constructor()
    self:init()
end

function object:init()
    self.markers = {}
    self.arrows = {}

    RegisterNetEvent('nt-squads:pingSnapshot', function(squadId, markers)
        self.squadId = squadId or nil
        self.markers = markers
        self:startRenderer()
    end)

    RegisterNetEvent('nt-squads:pingAdded', function(id, marker)
        if not self.squadId then return end
        self.markers[id] = marker
        self:startRenderer()
    end)

    RegisterNetEvent('nt-squads:pingsRemoved', function(ids)
        for _, id in ipairs(ids) do
            self.markers[id] = nil
        end
    end)

    RegisterNUICallback('squadPingArrowsReady', function(_, cb)
        self:publishArrows()
        cb({})
    end)

    RegisterCommand('squadping', function()
        self:ping()
    end, false)
    RegisterKeyMapping('squadping', 'Place or clear a squad ping', 'MOUSE_BUTTONANY', 'MOUSE_MIDDLE')
end

function object:ping()
    local squadId = self.squadId
    if not squadId or Config.PingDistance <= 0 or self.casting or IsNuiFocused() or IsPauseMenuActive() then return end

    local now = GetGameTimer()
    if self.lastPing and now - self.lastPing < 400 then return end
    self.lastPing = now

    local id, ownCount = self:getAimedPing()
    if id then
        TriggerServerEvent('nt-squads:ping', squadId, 'clear', id)
        return
    end

    if ownCount >= Config.MaxPingsPerPlayer then
        lib.notify({ description = 'Remove one of your squad pings before placing another.', type = 'error' })
        return
    end

    self.casting = true
    local coords = self:raycast()
    self.casting = false

    if coords and self.squadId == squadId and not IsNuiFocused() and not IsPauseMenuActive() then
        TriggerServerEvent('nt-squads:ping', squadId, 'place', coords.x, coords.y, coords.z)
    end
end

function object:getAimedPing()
    local ownId = GetPlayerServerId(PlayerId())
    local aspect = GetAspectRatio(false)
    local closest, count = nil, 0
    local best = 0.035 ^ 2

    for id, marker in pairs(self.markers) do
        if marker.owner == ownId then
            count = count + 1
            local coords = marker.coords
            local visible, x, y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)
            if visible then
                local dx, dy = (x - 0.5) * aspect, y - 0.5
                local score = dx * dx + dy * dy
                if score < best then
                    closest, best = id, score
                end
            end
        end
    end

    return closest, count
end

function object:raycast()
    local origin = GetFinalRenderedCamCoord()
    local rotation = GetFinalRenderedCamRot(2)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local cosPitch = math.cos(pitch)
    local forward = vector3(-math.sin(yaw) * cosPitch, math.cos(yaw) * cosPitch, math.sin(pitch))
    local target = origin + forward * Config.PingDistance
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    local ignored = vehicle ~= 0 and vehicle or ped
    local probe = StartShapeTestLosProbe(origin.x, origin.y, origin.z, target.x, target.y, target.z, 19, ignored, 7)
    local deadline = GetGameTimer() + 250

    repeat
        local state, hit, coords = GetShapeTestResult(probe)
        if state == 2 then
            if hit == true or hit == 1 then return coords end
            return
        end
        if state == 0 then return end
        Wait(0)
    until GetGameTimer() >= deadline
end

function object:publishArrows()
    local entries = {}
    for _, arrow in pairs(self.arrows) do
        entries[#entries + 1] = arrow
    end
    SendNUIMessage({
        action = 'squadPingArrows',
        data = { entries = entries, metric = self.metric }
    })
end

function object:clearArrows()
    if not next(self.arrows) then return end
    self.arrows = {}
    self:publishArrows()
end

function object:startRenderer()
    if self.rendering or not next(self.markers) then return end
    if not self.texture then
        local txd = CreateRuntimeTxd(textureDict)
        self.texture = CreateRuntimeTextureFromImage(txd, textureName, 'modules/blips/ping.png')
    end

    self.rendering = true
    self.metric = ShouldUseMetricMeasurements()

    CreateThread(function()
        while next(self.markers) do
            if IsPauseMenuActive() or IsNuiFocused() then
                self:clearArrows()
            else
                self:renderFrame()
            end
            Wait(0)
        end

        self:clearArrows()
        self.rendering = false
    end)
end

function object:drawPin(marker, distance, aspect, x, y)
    DrawSprite(textureDict, textureName, x, y - pinHeight * 0.5,
        pinHeight / aspect, pinHeight, 0.0, 255, 255, 255, 255)

    if marker.labelDistance ~= distance or marker.labelMetric ~= self.metric then
        local display = self.metric and distance or math.floor(distance * 3.28084)
        marker.label = ('%s  %d %s'):format(marker.name:gsub('[~%c]', ''), display, self.metric and 'm' or 'ft')
        marker.labelDistance = distance
        marker.labelMetric = self.metric
    end

    SetTextFont(0)
    SetTextScale(0.0, 0.28)
    SetTextColour(255, 255, 255, 255)
    SetTextCentre(true)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(marker.label)
    EndTextCommandDisplayText(x, y + 0.002)
end

function object:edgePosition(offset, rotation, aspect)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local sinPitch, cosPitch = math.sin(pitch), math.cos(pitch)
    local sinYaw, cosYaw = math.sin(yaw), math.cos(yaw)
    local lateral = offset.x * cosYaw + offset.y * sinYaw
    local horizontalDepth = -offset.x * sinYaw + offset.y * cosYaw
    local depth = horizontalDepth * cosPitch + offset.z * sinPitch
    local dx = lateral / aspect
    local dy = horizontalDepth * sinPitch - offset.z * cosPitch

    -- Bias toward the bottom behind the camera so the arrow stays continuous through a turn.
    dy = dy + math.max(0, -depth)
    if math.abs(dx) + math.abs(dy) < 0.001 then dy = 1 end

    local scale = 1 / math.max(math.abs(dx) / 0.42, math.abs(dy) / 0.38)
    return math.floor((0.5 + dx * scale) * 1000 + 0.5),
        math.floor((0.5 + dy * scale) * 1000 + 0.5),
        math.floor(math.deg(math.atan(dy, lateral)) + 0.5)
end

function object:renderFrame()
    local changed = false
    for id in pairs(self.arrows) do
        if not self.markers[id] then
            self.arrows[id] = nil
            changed = true
        end
    end

    local origin = GetEntityCoords(PlayerPedId())
    local aspect = GetAspectRatio(false)
    local camera, rotation
    local drawOrigins = 0

    for id, marker in pairs(self.markers) do
        local coords = marker.coords
        local visible, x, y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z)
        local distance = math.floor(#(coords - origin))
        local arrow = self.arrows[id]

        if visible and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            if drawOrigins < 32 then
                SetDrawOrigin(coords.x, coords.y, coords.z, 0)
                self:drawPin(marker, distance, aspect, 0.0, 0.0)
                ClearDrawOrigin()
                drawOrigins = drawOrigins + 1
            else
                self:drawPin(marker, distance, aspect, x, y)
            end

            if arrow then
                self.arrows[id] = nil
                changed = true
            end
        else
            if not camera then
                camera = GetFinalRenderedCamCoord()
                rotation = GetFinalRenderedCamRot(2)
            end
            local edgeX, edgeY, angle = self:edgePosition(coords - camera, rotation, aspect)
            if not arrow or arrow.x ~= edgeX or arrow.y ~= edgeY or arrow.angle ~= angle or arrow.distance ~= distance then
                self.arrows[id] = { id = id, x = edgeX, y = edgeY, angle = angle, distance = distance, name = marker.name }
                changed = true
            end
        end
    end

    if changed then self:publishArrows() end
end

CBlipsManager = object:new()
