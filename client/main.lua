local prop, cam, group, prompt
local shooting, viewing = false, false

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

local function inFrame()
    local n = 0
    for _, p in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(p)
        if DoesEntityExist(ped) and #(GetEntityCoords(ped) - Config.Frame) <= Config.FrameRadius then n = n + 1 end
    end
    return n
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

RegisterNetEvent('jm_photostudio:open', function(prices)
    if shooting or viewing then return end
    shooting = true
    local l = Config.Lens
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', l.x, l.y, l.z, Config.Pitch, 0.0, Config.Heading, Config.Fov, false, 0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 400, true, true)
    DisplayRadar(false)
    DisplayHud(false)
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', locale = Locale, prices = prices, formats = Config.Formats, count = inFrame() })
    CreateThread(function()
        local last
        while shooting do
            local n = inFrame()
            if n ~= last then
                last = n
                SendNUIMessage({ action = 'count', count = n })
            end
            if IsPedDeadOrDying(PlayerPedId(), true) then
                TriggerServerEvent('jm_photostudio:cancel')
                stopShooting()
            end
            Wait(500)
        end
    end)
end)

RegisterNetEvent('jm_photostudio:show', function(image, caption, format)
    if shooting or type(image) ~= 'string' then return end
    viewing = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'photo', locale = Locale, image = image, caption = caption,
        format = Config.FormatById[format] or Config.FormatById.cabinet })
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
    prompt = newPrompt(Config.UseKey, Locale.prompt)
    while true do
        local sleep = 1000
        local ped = PlayerPedId()
        local d = #(GetEntityCoords(ped) - Config.Camera)
        if d < 15.0 then sleep = 250 end
        if d <= Config.Radius and not shooting and not viewing and not IsPedDeadOrDying(ped, true) then
            sleep = 0
            setPrompt(prompt, true)
            Citizen.InvokeNative(0xC65A45D4453C2627, group, CreateVarString(10, 'LITERAL_STRING', Locale.title), 0, 0, 0, 0)
            if Citizen.InvokeNative(0xC92AC953F0A982AE, prompt.id, 0, Citizen.ResultAsInteger()) == 1 then
                TriggerServerEvent('jm_photostudio:start')
            end
        else
            setPrompt(prompt, false)
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    if prompt then Citizen.InvokeNative(0x00EDE88D4D13CF59, prompt.id) end
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    if cam then DestroyCam(cam, false) end
    RenderScriptCams(false, false, 0, true, true)
    DisplayRadar(true)
    DisplayHud(true)
    SetNuiFocus(false, false)
end)
