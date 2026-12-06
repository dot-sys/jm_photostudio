local Core = exports.vorp_core:GetCore()
local prop, cam, group
local prompts = {}
local shooting, viewing = false, false
local pose, returnTo
local MOVE = { 0x4D8FB4C1, 0xFDA83190, 0x8FFC75D6, 0xD9D0E1C0, 0xDB096B85, 0xDE794E3E }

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

local function showGroup()
    Citizen.InvokeNative(0xC65A45D4453C2627, group, CreateVarString(10, 'LITERAL_STRING', Locale.title), 0, 0, 0, 0)
end

local function pressed(p)
    return Citizen.InvokeNative(0xC92AC953F0A982AE, p.id, 0, Citizen.ResultAsInteger()) == 1
end

local function spawnProp()
    RequestModel(Config.PropModel)
    local t = GetGameTimer() + 5000
    while not HasModelLoaded(Config.PropModel) and GetGameTimer() < t do Wait(50) end
    if not HasModelLoaded(Config.PropModel) then return end
    local c = Config.Camera
    prop = CreateObject(Config.PropModel, c.x, c.y, c.z, false, false, false)
    SetModelAsNoLongerNeeded(Config.PropModel)
    if not DoesEntityExist(prop) then return end
    SetEntityHeading(prop, Config.Heading + Config.PropYaw)
    FreezeEntityPosition(prop, true)
end

local function place(ped, pos, heading)
    local found, gz = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 1.0, false)
    SetEntityCoordsNoOffset(ped, pos.x, pos.y, found and gz or pos.z, false, false, false)
    if heading then SetEntityHeading(ped, heading) end
end

local function stopShooting()
    if not shooting then return end
    shooting = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    RenderScriptCams(false, true, 400, true, true)
    if cam then DestroyCam(cam, false) cam = nil end
    DisplayRadar(true)
    DisplayHud(true)
end

local function release()
    if not pose then return end
    pose = nil
    setPrompt(prompts.leave, false)
    local ped = PlayerPedId()
    if returnTo and not IsPedDeadOrDying(ped, true) then place(ped, returnTo.xyz, returnTo.w) end
    returnTo = nil
end

local function pin()
    while pose do
        local ped = PlayerPedId()
        for _, c in ipairs(MOVE) do DisableControlAction(0, c, true) end
        if IsPedDeadOrDying(ped, true) then
            TriggerServerEvent('jm_photostudio:leave')
            release()
            break
        end
        if #(GetEntityCoords(ped).xy - pose.pos.xy) > Config.PinDistance then place(ped, pose.pos, pose.heading) end
        setPrompt(prompts.leave, true)
        showGroup()
        if pressed(prompts.leave) then TriggerServerEvent('jm_photostudio:leave') end
        Wait(0)
    end
end

RegisterNetEvent('jm_photostudio:pose', function(fmt, i)
    local pos = Config.SlotCoords(fmt, i)
    if not pos then return end
    local ped = PlayerPedId()
    local first = pose == nil
    if first then
        local c = GetEntityCoords(ped)
        returnTo = vector4(c.x, c.y, c.z, GetEntityHeading(ped))
        Core.NotifyRightTip(Locale.posing, 4000)
    end
    pose = { pos = pos, heading = (Config.Heading + 180.0) % 360.0 }
    place(ped, pose.pos, pose.heading)
    if first then CreateThread(pin) end
end)

RegisterNetEvent('jm_photostudio:release', release)

RegisterNetEvent('jm_photostudio:open', function(prices, fmt)
    if shooting or viewing or pose then return TriggerServerEvent('jm_photostudio:cancel') end
    shooting = true
    local l = Config.Lens
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', l.x, l.y, l.z, Config.Pitch, 0.0, Config.Heading, Config.Fov, false, 0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 400, true, true)
    DisplayRadar(false)
    DisplayHud(false)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', locale = Locale, prices = prices, formats = Config.Formats, format = fmt, count = 0 })
    CreateThread(function()
        while shooting do
            if IsPedDeadOrDying(PlayerPedId(), true) then
                TriggerServerEvent('jm_photostudio:cancel')
                stopShooting()
            end
            Wait(500)
        end
    end)
end)

RegisterNetEvent('jm_photostudio:state', function(fmt, count)
    if shooting then SendNUIMessage({ action = 'state', format = fmt, count = count }) end
end)

RegisterNetEvent('jm_photostudio:close', stopShooting)

RegisterNetEvent('jm_photostudio:show', function(image, caption, format)
    if shooting or type(image) ~= 'string' then return end
    viewing = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'photo', locale = Locale, image = image, caption = caption,
        format = Config.FormatById[format] or Config.FormatById.cabinet })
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

RegisterNUICallback('closePhoto', function(_, cb)
    viewing = false
    SetNuiFocus(false, false)
    cb({})
end)

CreateThread(function()
    spawnProp()
    group = GetRandomIntInRange(0, 0xffffff)
    prompts.start = newPrompt(Config.UseKey, Locale.prompt)
    prompts.join = newPrompt(Config.JoinKey, Locale.join)
    prompts.leave = newPrompt(Config.JoinKey, Locale.leave)
    while true do
        local sleep = 1000
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local d = #(pos - Config.Camera)
        if d < 20.0 then sleep = 250 end
        if not pose then
            local ent = IsPedOnMount(ped) and GetMount(ped) or ped
            local off = GetEntityCoords(ent) - Config.Frame
            local flat = vector3(off.x, off.y, 0.0)
            if #flat < Config.FrameRadius and math.abs(off.z) < 3.0 then
                local dir = #flat > 0.01 and flat / #flat or vector3(0.0, -1.0, 0.0)
                place(ent, Config.Frame + dir * (Config.FrameRadius + 0.3))
            end
        end
        local idle = d <= Config.Radius and not shooting and not viewing and not pose and not IsPedDeadOrDying(ped, true)
        local open = GlobalState.jm_photostudio == true
        if idle then
            sleep = 0
            setPrompt(prompts.start, not open)
            setPrompt(prompts.join, open)
            showGroup()
            if not open and pressed(prompts.start) then TriggerServerEvent('jm_photostudio:start') end
            if open and pressed(prompts.join) then TriggerServerEvent('jm_photostudio:join') end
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
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    if cam then DestroyCam(cam, false) end
    if pose then release() end
    RenderScriptCams(false, false, 0, true, true)
    DisplayRadar(true)
    DisplayHud(true)
    SetNuiFocus(false, false)
end)
