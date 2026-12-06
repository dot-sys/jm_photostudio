local Core = exports.vorp_core:GetCore()
local cam, group
local props, blips, prompts = {}, {}, {}
local shooting, viewing, photoId = nil, false, nil
local pose, returnTo, chair

local function newPrompt(key, text)
    local id = Citizen.InvokeNative(0x04F97DE45A519419, Citizen.ResultAsInteger())
    Citizen.InvokeNative(0xB5352B7494A08258, id, key)
    Citizen.InvokeNative(0x5DD02A8318420DD7, id, CreateVarString(10, 'LITERAL_STRING', text))
    Citizen.InvokeNative(0xCC6656799977741B, id, true)
    Citizen.InvokeNative(0x2F11D3A254169EA4, id, group, 0)
    Citizen.InvokeNative(0xF7AA2696A22AD8B9, id)
    Citizen.InvokeNative(0x71215ACCFDE075EE, id, false)
    Citizen.InvokeNative(0x8A0FB4D03A630D21, id, false)
    return { id = id, shown = false }
end

local function setPrompt(p, show)
    if p.shown == show then return end
    p.shown = show
    Citizen.InvokeNative(0x71215ACCFDE075EE, p.id, show)
    Citizen.InvokeNative(0x8A0FB4D03A630D21, p.id, show)
end

local function showGroup(label)
    Citizen.InvokeNative(0xC65A45D4453C2627, group, CreateVarString(10, 'LITERAL_STRING', label), 0, 0, 0, 0)
end

local function pressed(p)
    return Citizen.InvokeNative(0xC92AC953F0A982AE, p.id, 0, Citizen.ResultAsInteger()) == 1
end

local function spawnProp(s)
    if not s.prop then return end
    local model = GetHashKey(s.prop)
    RequestModel(model)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(50) end
    if not HasModelLoaded(model) then return end
    local obj = CreateObject(model, s.camera.x, s.camera.y, s.camera.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if not DoesEntityExist(obj) then return end
    SetEntityHeading(obj, s.heading + s.propYaw)
    FreezeEntityPosition(obj, true)
    props[#props + 1] = obj
end

local function addBlip(s)
    if not s.blip then return end
    local b = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, s.camera.x, s.camera.y, s.camera.z)
    SetBlipSprite(b, GetHashKey(s.blip.sprite), true)
    Citizen.InvokeNative(0x9CB1A1623062F402, b, s.blip.name or s.label)
    blips[#blips + 1] = b
end

local function place(ent, pos, heading)
    local found, gz = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 1.0, false)
    SetEntityCoordsNoOffset(ent, pos.x, pos.y, found and gz or pos.z, false, false, false)
    if heading then SetEntityHeading(ent, heading) end
end

local function hud(show)
    if not Config.HideHud then return end
    DisplayRadar(show)
    DisplayHud(show)
end

local function stopShooting()
    if not shooting then return end
    shooting = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    RenderScriptCams(false, true, Config.CameraEase, true, true)
    if cam then DestroyCam(cam, false) cam = nil end
    hud(true)
end

local function loadModel(name)
    local model = GetHashKey(name)
    RequestModel(model)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < t do Wait(50) end
    return HasModelLoaded(model) and model
end

local function standUp(ped)
    if not chair then return end
    if DoesEntityExist(chair) then DeleteEntity(chair) end
    chair = nil
    ClearPedTasks(ped)
    if pose then place(ped, pose.pos, pose.heading) end
end

local function sitDown(ped)
    if chair or not Config.Chair then return end
    local model = loadModel(Config.Chair.model)
    if not model or not pose then return end
    local p = pose.pos
    local found, gz = GetGroundZFor_3dCoord(p.x, p.y, p.z + 1.0, false)
    local z = found and gz or p.z
    chair = CreateObject(model, p.x, p.y, z, true, true, false)
    SetModelAsNoLongerNeeded(model)
    if not DoesEntityExist(chair) then chair = nil return end
    SetEntityHeading(chair, (pose.heading + 180.0 + Config.Chair.yaw) % 360.0)
    FreezeEntityPosition(chair, true)
    TaskStartScenarioAtPosition(ped, GetHashKey(Config.Chair.scenario), p.x, p.y, z + Config.Chair.height, pose.heading,
        -1, true, true, 0, -1.0, false)
end

local function release()
    if not pose then return end
    local ped = PlayerPedId()
    standUp(ped)
    pose = nil
    setPrompt(prompts.leave, false)
    setPrompt(prompts.sit, false)
    setPrompt(prompts.stand, false)
    if returnTo and not IsPedDeadOrDying(ped, true) then place(ped, returnTo.xyz, returnTo.w) end
    returnTo = nil
end

local function pin()
    while pose do
        local ped = PlayerPedId()
        for _, c in ipairs(Config.LockedControls) do DisableControlAction(0, c, true) end
        if IsPedDeadOrDying(ped, true) then
            TriggerServerEvent('jm_photostudio:leave')
            release()
            break
        end
        local limit = chair and math.max(Config.PinDistance, 1.0) or Config.PinDistance
        if #(GetEntityCoords(ped).xy - pose.pos.xy) > limit then place(ped, pose.pos, pose.heading) end
        setPrompt(prompts.leave, true)
        if Config.Chair then
            setPrompt(prompts.sit, not chair)
            setPrompt(prompts.stand, chair ~= nil)
        end
        showGroup(pose.label)
        if pressed(prompts.leave) then TriggerServerEvent('jm_photostudio:leave') end
        if Config.Chair and pressed(chair and prompts.stand or prompts.sit) then
            if chair then standUp(ped) else sitDown(ped) end
        end
        Wait(0)
    end
end

local function keepOut(s, ped)
    if pose or Config.BlockArea == 'never' then return end
    if Config.BlockArea == 'session' and GlobalState['jm_photostudio:' .. s.id] ~= true then return end
    local ent = IsPedOnMount(ped) and GetMount(ped) or ped
    local off = GetEntityCoords(ent) - s.frame
    local flat = vector3(off.x, off.y, 0.0)
    if #flat >= s.stage.radius or math.abs(off.z) > 3.0 then return end
    local dir = #flat > 0.01 and flat / #flat or -s.fwd
    place(ent, s.frame + dir * (s.stage.radius + 0.3))
end

RegisterNetEvent('jm_photostudio:pose', function(sid, fmt, i)
    local pos = Config.SlotCoords(sid, fmt, i)
    if not pos then return end
    local s = Config.StudioById[sid]
    local ped = PlayerPedId()
    local first = pose == nil
    if first then
        local c = GetEntityCoords(ped)
        returnTo = vector4(c.x, c.y, c.z, GetEntityHeading(ped))
        Core.NotifyRightTip(Locale.posing, 4000)
    else
        standUp(ped)
    end
    pose = { pos = pos, heading = (s.heading + 180.0) % 360.0, label = s.label }
    place(ped, pose.pos, pose.heading)
    if first then CreateThread(pin) end
end)

RegisterNetEvent('jm_photostudio:release', release)

RegisterNetEvent('jm_photostudio:open', function(sid, prices, fmt, seconds)
    local s = Config.StudioById[sid]
    if not s or shooting or viewing or pose then return TriggerServerEvent('jm_photostudio:cancel') end
    shooting = sid
    local l = s.lensPos
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', l.x, l.y, l.z, s.lens.pitch, 0.0, s.heading, s.lens.fov, false, 0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, Config.CameraEase, true, true)
    hud(false)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', locale = Locale, title = s.label, prices = prices, formats = Config.Formats,
        format = fmt, count = 0, photo = Config.Photo, aim = Config.Aim, pitch = s.lens.pitch, fov = s.lens.fov })
    local deadline = GetGameTimer() + (tonumber(seconds) or 0) * 1000
    CreateThread(function()
        local lastLeft
        while shooting do
            local left = math.max(0, math.ceil((deadline - GetGameTimer()) / 1000))
            if left ~= lastLeft then
                lastLeft = left
                SendNUIMessage({ action = 'timer', seconds = left })
            end
            if IsPedDeadOrDying(PlayerPedId(), true) then
                TriggerServerEvent('jm_photostudio:cancel')
                stopShooting()
            end
            Wait(250)
        end
    end)
end)

RegisterNetEvent('jm_photostudio:state', function(fmt, count)
    if shooting then SendNUIMessage({ action = 'state', format = fmt, count = count }) end
end)

RegisterNetEvent('jm_photostudio:close', stopShooting)

RegisterNetEvent('jm_photostudio:show', function(id, image, info)
    if shooting or type(image) ~= 'string' or type(info) ~= 'table' then return end
    viewing, photoId = true, id
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'photo', locale = Locale, image = image, viewer = Config.Viewer,
        maxLength = Config.Dedication.maxLength, format = Config.FormatById[info.format] or Config.FormatById.cabinet,
        taken = info.taken, dedication = info.dedication, canWrite = info.canWrite })
end)

RegisterNetEvent('jm_photostudio:dedicated', function(id, text, editable)
    if viewing and id == photoId then SendNUIMessage({ action = 'dedicated', dedication = text, canWrite = editable }) end
end)

RegisterNUICallback('aim', function(data, cb)
    local s = shooting and Config.StudioById[shooting]
    local yaw, pitch, fov = tonumber(data and data.yaw), tonumber(data and data.pitch), tonumber(data and data.fov)
    if s and cam and yaw and pitch and fov then
        local a = Config.Aim
        yaw = math.max(-a.yaw, math.min(a.yaw, yaw))
        pitch = math.max(a.pitchMin, math.min(a.pitchMax, pitch))
        fov = math.max(a.fovMin, math.min(a.fovMax, fov))
        SetCamRot(cam, pitch, 0.0, s.heading + yaw, 2)
        SetCamFov(cam, fov)
    end
    cb({})
end)

RegisterNUICallback('format', function(data, cb)
    local id = data and data.id
    if shooting and type(id) == 'string' and Config.FormatById[id] then TriggerServerEvent('jm_photostudio:format', id) end
    cb({})
end)

RegisterNUICallback('cancel', function(_, cb)
    TriggerServerEvent('jm_photostudio:cancel')
    stopShooting()
    cb({})
end)

RegisterNUICallback('photo', function(data, cb)
    local img, fmt = data and data.image, data and data.format
    if shooting and type(img) == 'string' and #img < 1000000 and type(fmt) == 'string' and Config.FormatById[fmt] then
        TriggerLatentServerEvent('jm_photostudio:shoot', 200000, fmt, img)
    else
        TriggerServerEvent('jm_photostudio:cancel')
    end
    stopShooting()
    cb({})
end)

RegisterNUICallback('dedicate', function(data, cb)
    local text = data and data.text
    if viewing and photoId and type(text) == 'string' and #text <= Config.Dedication.maxLength * 4 then
        TriggerServerEvent('jm_photostudio:dedicate', photoId, text)
    end
    cb({})
end)

RegisterNUICallback('closePhoto', function(_, cb)
    viewing, photoId = false, nil
    SetNuiFocus(false, false)
    cb({})
end)

CreateThread(function()
    group = GetRandomIntInRange(0, 0xffffff)
    prompts.start = newPrompt(Config.Keys.Start, Locale.prompt)
    prompts.join = newPrompt(Config.Keys.Join, Locale.join)
    prompts.leave = newPrompt(Config.Keys.Leave, Locale.leave)
    prompts.sit = newPrompt(Config.Keys.Sit, Locale.sit)
    prompts.stand = newPrompt(Config.Keys.Sit, Locale.stand)
    for _, s in ipairs(Config.Studios) do
        spawnProp(s)
        addBlip(s)
    end
    while true do
        local sleep = 1000
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local here
        for _, s in ipairs(Config.Studios) do
            local d = #(pos - s.camera)
            if d < 20.0 then
                sleep = 250
                keepOut(s, ped)
                if d <= Config.PromptRadius then here = s end
            end
        end
        if here and not shooting and not viewing and not pose and not IsPedDeadOrDying(ped, true) then
            local open = GlobalState['jm_photostudio:' .. here.id] == true
            sleep = 0
            setPrompt(prompts.start, not open)
            setPrompt(prompts.join, open)
            showGroup(here.label)
            if not open and pressed(prompts.start) then TriggerServerEvent('jm_photostudio:start', here.id) end
            if open and pressed(prompts.join) then TriggerServerEvent('jm_photostudio:join', here.id) end
        else
            setPrompt(prompts.start, false)
            setPrompt(prompts.join, false)
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    for _, p in pairs(prompts) do Citizen.InvokeNative(0x00EDE88D4D13CF59, p.id) end
    for _, o in ipairs(props) do if DoesEntityExist(o) then DeleteEntity(o) end end
    if chair and DoesEntityExist(chair) then DeleteEntity(chair) end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    if cam then DestroyCam(cam, false) end
    if pose then release() end
    RenderScriptCams(false, false, 0, true, true)
    hud(true)
    SetNuiFocus(false, false)
end)
