local Core = exports.vorp_core:GetCore()
local cam
local props, blips = {}, {}
local shooting, viewing, photoId = nil, false, nil
local pose, returnTo, chair

local function dbg(msg, ...)
    if Config.Debug then print(('^3[jm_photostudio dbg]^7 ' .. msg):format(...)) end
end

local function justPressed(key)
    return IsControlJustPressed(0, key) or IsDisabledControlJustPressed(0, key)
end

-- bottom key bar in NUI ({ {key, label}, ... }), sent only on change; nil hides
local barSig
local function keyBar(list)
    local sig = list and json.encode(list) or ''
    if sig == barSig then return end
    barSig = sig
    SendNUIMessage({ action = 'keys', keys = list })
end

-- floating key badge in NUI, same look as jm_jewels; no pos hides it
local badge = { shown = false, x = -1, y = -1, text = nil, sent = 0 }
local function keyBadge(pos, label)
    local on, sx, sy = false, 0, 0
    if pos then on, sx, sy = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z) end
    if not on then
        if badge.shown then SendNUIMessage({ action = 'keyPrompt' }) end
        badge.shown, badge.text = false, nil
        return
    end
    local now = GetGameTimer()
    if label ~= badge.text or (now - badge.sent >= 50 and (math.abs(sx - badge.x) > 0.002 or math.abs(sy - badge.y) > 0.002)) then
        SendNUIMessage({ action = 'keyPrompt', key = Config.KeyLabels.Start, label = label, x = sx, y = sy })
        badge.shown, badge.x, badge.y, badge.text, badge.sent = true, sx, sy, label, now
    end
end

-- badge anchor: middle of the map camera prop near the studio, else the lens
local anchors = {}
local function anchor(s)
    local e = anchors[s.id]
    if not (e and DoesEntityExist(e)) and s.mapProp then
        e = GetClosestObjectOfType(s.camera.x, s.camera.y, s.camera.z, 3.0, GetHashKey(s.mapProp), false, false, false)
        anchors[s.id] = e ~= 0 and e or nil
        e = anchors[s.id]
    end
    if not e then return s.lensPos end
    local mn, mx = GetModelDimensions(GetEntityModel(e))
    local c = GetEntityCoords(e)
    return vector3(c.x, c.y, c.z + (mn.z + mx.z) * 0.5)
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

local operating = false
local aimNow, aimTo, aimSeq = nil, nil, 0

local function lensAt(s, height)
    return s.camera + s.fwd * s.lens.forward + vector3(0.0, 0.0, height)
end

-- the map camera prop sits around the lens; hide it locally while looking through it
local function hidePropFor(s, hidden)
    if not s then return end
    anchor(s)
    local e = anchors[s.id]
    if e and DoesEntityExist(e) then SetEntityVisible(e, not hidden) end
end

-- owner in frame: true = lens + panel, false = normal view to pose
local function cameraMode(on)
    operating = on
    SetNuiFocus(on, on)
    SendNUIMessage({ action = on and 'camera' or 'posing' })
    RenderScriptCams(on, true, Config.CameraEase, true, true)
    hidePropFor(Config.StudioById[shooting], on)
    hud(not on)
end

local function stopShooting()
    if not shooting then return end
    hidePropFor(Config.StudioById[shooting], false)
    shooting, operating, aimTo = nil, false, nil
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
    pose.anim = nil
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
    if pose.anim then ClearPedTasks(ped) end
    pose = nil
    keyBar(nil)
    if returnTo and not IsPedDeadOrDying(ped, true) then place(ped, returnTo.xyz, returnTo.w) end
    returnTo = nil
end

local POSE_KEYS = { 'PrevAnim', 'StopAnim', 'NextAnim', 'Replay', 'PrevMood', 'NextMood' }

local function playPose(ped)
    ClearPedTasksImmediately(ped)
    place(ped, pose.pos, pose.heading)
    if pose.anim then TaskStartScenarioInPlaceHash(ped, GetHashKey(Config.Poses[pose.anim]), -1, true, 0, -1.0, false) end
end

local function step(i, d, n) return (((i or (d > 0 and 0 or 1)) - 1 + d) % n) + 1 end

local function poseKeys(ped)
    if Config.Poses and not chair then
        local n = #Config.Poses
        if justPressed(Config.Keys.PrevAnim) then pose.anim = step(pose.anim, -1, n) playPose(ped)
        elseif justPressed(Config.Keys.NextAnim) then pose.anim = step(pose.anim, 1, n) playPose(ped)
        elseif justPressed(Config.Keys.Replay) and pose.anim then playPose(ped)
        elseif justPressed(Config.Keys.StopAnim) and pose.anim then pose.anim = nil playPose(ped) end
    end
    if Config.Moods then
        local n = #Config.Moods
        if justPressed(Config.Keys.PrevMood) then pose.mood = step(pose.mood, -1, n)
        elseif justPressed(Config.Keys.NextMood) then pose.mood = step(pose.mood, 1, n) end
        -- facial mood override only lasts one frame, layered over whatever body anim runs
        if pose.mood then Citizen.InvokeNative(0x8B3B71C80A29A4BB, ped, GetHashKey(Config.Moods[pose.mood]), 6) end
    end
end

local function pin()
    while pose do
        local ped = PlayerPedId()
        for _, c in ipairs(Config.LockedControls) do DisableControlAction(0, c, true) end
        for _, k in ipairs(POSE_KEYS) do DisableControlAction(0, Config.Keys[k], true) end
        if IsPedDeadOrDying(ped, true) then
            TriggerServerEvent('jm_photostudio:leave')
            release()
            break
        end
        local limit = chair and math.max(Config.PinDistance, 1.0) or Config.PinDistance
        if #(GetEntityCoords(ped).xy - pose.pos.xy) > limit then place(ped, pose.pos, pose.heading) end
        if shooting and operating then
            keyBar(nil)
        else
            local k = Config.KeyLabels
            local list = { { k.Leave, shooting and Locale.camera or Locale.leave } }
            if Config.Chair then list[#list + 1] = { k.Sit, chair and Locale.stand or Locale.sit } end
            if Config.Turn and not chair then list[#list + 1] = { k.Turn, Locale.turn } end
            if Config.Poses and not chair then
                list[#list + 1] = { k.PrevAnim, Locale.prev_anim }
                if pose.anim then
                    list[#list + 1] = { k.StopAnim, Locale.stop_anim }
                    list[#list + 1] = { k.Replay, Locale.replay_anim }
                end
                list[#list + 1] = { k.NextAnim, Locale.next_anim }
            end
            if Config.Moods then
                list[#list + 1] = { k.PrevMood, Locale.prev_mood }
                list[#list + 1] = { k.NextMood, Locale.next_mood }
            end
            keyBar(list)
            poseKeys(ped)
            -- A/D: MOVE_LR is locked above, so read the disabled value; turn within max of the slot heading
            local lr = Config.Turn and not chair and GetDisabledControlNormal(0, 0x4D8FB4C1) or 0.0
            if math.abs(lr) > 0.1 then
                local off = ((pose.heading - pose.base + 180.0) % 360.0) - 180.0
                off = math.max(-Config.Turn.max, math.min(Config.Turn.max, off - lr * Config.Turn.speed * GetFrameTime()))
                pose.heading = (pose.base + off) % 360.0
                SetEntityHeading(ped, pose.heading)
            end
            if justPressed(Config.Keys.Leave) then
                if shooting then cameraMode(true) else TriggerServerEvent('jm_photostudio:leave') end
            end
            if Config.Chair and justPressed(Config.Keys.Sit) then
                if chair then standUp(ped) else sitDown(ped) end
            end
        end
        Wait(0)
    end
    keyBar(nil)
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
    -- format switch keeps slot 1 in place; don't break a running emote or chair
    if not first and #(pose.pos - pos) < 0.05 then return end
    if first then
        local c = GetEntityCoords(ped)
        returnTo = vector4(c.x, c.y, c.z, GetEntityHeading(ped))
        Core.NotifyRightTip(Locale.posing, 4000)
    else
        standUp(ped)
    end
    local h = s.stage.heading or (s.heading + 180.0) % 360.0
    pose = { pos = pos, heading = h, base = h, label = s.label, anim = pose and pose.anim, mood = pose and pose.mood }
    place(ped, pose.pos, pose.heading)
    if first then CreateThread(pin) end
    if first and shooting == sid then cameraMode(false) end
end)

RegisterNetEvent('jm_photostudio:release', release)

RegisterNetEvent('jm_photostudio:open', function(sid, prices, fmt, seconds)
    local s = Config.StudioById[sid]
    if not s or shooting or viewing or pose then return TriggerServerEvent('jm_photostudio:cancel') end
    shooting, operating, aimSeq = sid, true, 0
    aimNow = { yaw = 0.0, pitch = s.lens.pitch, fov = s.lens.fov, height = s.lens.height }
    aimTo = { yaw = 0.0, pitch = s.lens.pitch, fov = s.lens.fov, height = s.lens.height }
    local l = lensAt(s, aimNow.height)
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', l.x, l.y, l.z, s.lens.pitch, 0.0, s.heading, s.lens.fov, false, 0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, Config.CameraEase, true, true)
    hidePropFor(s, true)
    hud(false)
    SetNuiFocus(true, true)
    dbg('open %s fmt %s %ss | backdrop %s', sid, tostring(fmt), tostring(seconds), tostring(GlobalState['jm_photostudio:bd:' .. sid]))
    SendNUIMessage({ action = 'open', debug = Config.Debug, locale = Locale, title = s.label, prices = prices, formats = Config.Formats,
        format = fmt, count = 0, photo = Config.Photo, aim = Config.Aim, pitch = s.lens.pitch, fov = s.lens.fov, height = s.lens.height,
        backdrops = s.backdrop and Config.Backdrops or nil, backdrop = GlobalState['jm_photostudio:bd:' .. sid] or Config.Backdrops[1].id })
    CreateThread(function()
        while shooting == sid and cam do
            if operating then
                local n, k = aimNow, Config.Aim.smooth
                for key, v in pairs(aimTo) do n[key] = n[key] + (v - n[key]) * k end
                local p = lensAt(s, n.height)
                SetCamCoord(cam, p.x, p.y, p.z)
                SetCamRot(cam, n.pitch, 0.0, s.heading + n.yaw, 2)
                SetCamFov(cam, n.fov)
                Wait(0)
            else
                Wait(100)
            end
        end
    end)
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

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- NUI sends targets; the cam thread eases toward them. seq drops callbacks that arrive out of order
RegisterNUICallback('aim', function(data, cb)
    cb({})
    local d = type(data) == 'table' and data or {}
    local yaw, pitch, fov, height, seq = tonumber(d.yaw), tonumber(d.pitch), tonumber(d.fov), tonumber(d.height), tonumber(d.seq)
    if not (shooting and aimTo and yaw and pitch and fov and height and seq) or seq <= aimSeq then return end
    local a = Config.Aim
    aimSeq = seq
    aimTo = { yaw = clamp(yaw, -a.yaw, a.yaw), pitch = clamp(pitch, a.pitchMin, a.pitchMax),
        fov = clamp(fov, a.fovMin, a.fovMax), height = clamp(height, a.heightMin, a.heightMax) }
end)

RegisterNUICallback('format', function(data, cb)
    local id = data and data.id
    if shooting and type(id) == 'string' and Config.FormatById[id] then TriggerServerEvent('jm_photostudio:format', id) end
    cb({})
end)

RegisterNUICallback('backdrop', function(data, cb)
    local id = data and data.id
    if shooting and type(id) == 'string' and Config.BackdropById[id] then TriggerServerEvent('jm_photostudio:backdrop', id) end
    cb({})
end)

RegisterNUICallback('pose', function(_, cb)
    if shooting and pose then cameraMode(false)
    elseif shooting then TriggerServerEvent('jm_photostudio:selfpose') end
    cb({})
end)

RegisterNUICallback('cancel', function(_, cb)
    TriggerServerEvent('jm_photostudio:cancel')
    stopShooting()
    cb({})
end)

RegisterNUICallback('photo', function(data, cb)
    local img, fmt = data and data.image, data and data.format
    dbg('photo cb: shooting %s | fmt %s | image %s', tostring(shooting), tostring(fmt),
        type(img) == 'string' and (#img .. ' chars, head ' .. img:sub(1, 30)) or type(img))
    if shooting and type(img) == 'string' and #img < 1000000 and type(fmt) == 'string' and Config.FormatById[fmt] then
        TriggerLatentServerEvent('jm_photostudio:shoot', 200000, fmt, img)
    else
        dbg('photo cb: cancelled, nothing sent')
        TriggerServerEvent('jm_photostudio:cancel')
    end
    stopShooting()
    cb({})
end)

RegisterNUICallback('debug', function(data, cb)
    if Config.Debug and data and type(data.msg) == 'string' then dbg('nui %s', data.msg:sub(1, 600)) end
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
            local key = open and Config.Keys.Join or Config.Keys.Start
            sleep = 0
            keyBadge(anchor(here), open and Locale.join or Locale.prompt)
            if justPressed(key) then
                keyBadge()
                TriggerServerEvent(open and 'jm_photostudio:join' or 'jm_photostudio:start', here.id)
            end
        else
            keyBadge()
        end
        Wait(sleep)
    end
end)

-- backdrop: local streamed wall prop between from/to, swapped when the owner picks another one
local walls = {}

local function dropWall(id)
    local e = walls[id]
    if e and DoesEntityExist(e.ent) then DeleteEntity(e.ent) end
    walls[id] = nil
end

local function placeWall(s, w, model)
    local m = loadModel(model)
    if not m then return dbg('wall %s: model %s not loaded (IsModelInCdimage %s) - streamed ytyp/ydr missing?', s.id, model, tostring(IsModelInCdimage(joaat(model)))) end
    local d = (w.to - w.from).xy
    local n = vector2(-d.y, d.x) / #d
    if #((w.from.xy + n) - s.frame.xy) > #((w.from.xy - n) - s.frame.xy) then n = -n end
    local mid = (w.from.xy + w.to.xy) / 2 + n * (w.offset or 0.0)  -- off the map wall, no z-fight
    local found, gz = GetGroundZFor_3dCoord(mid.x, mid.y, w.from.z + 1.0, false)
    local ent = CreateObject(m, mid.x, mid.y, found and gz or w.from.z - 1.0, false, false, false)
    SetModelAsNoLongerNeeded(m)
    if not DoesEntityExist(ent) then return end
    SetEntityHeading(ent, math.deg(math.atan(d.y, d.x)) % 360.0)  -- prop spans its local X
    FreezeEntityPosition(ent, true)
    walls[s.id] = { ent = ent, model = model }
    dbg('wall %s: %s at %.2f %.2f %.2f (ground %s) heading %.1f', s.id, model, mid.x, mid.y, found and gz or w.from.z - 1.0, tostring(found), GetEntityHeading(ent))
end

CreateThread(function()
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for _, s in ipairs(Config.Studios) do
            local w = s.backdrop
            if w then
                local d = #(pos - w.from)
                if d < 60.0 then
                    local b = Config.BackdropById[GlobalState['jm_photostudio:bd:' .. s.id]] or Config.Backdrops[1]
                    local cur = walls[s.id]
                    if not cur or cur.model ~= b.model or not DoesEntityExist(cur.ent) then
                        dropWall(s.id)
                        placeWall(s, w, b.model)
                    end
                elseif d > 80.0 and walls[s.id] then
                    dropWall(s.id)
                end
            end
        end
        Wait(500)
    end
end)

-- /photocam [height] [pitch] [fov]: live lens tuning, prints values to copy into config.lua
if Config.Debug then
    TriggerEvent('chat:addSuggestion', '/photocam', 'Debug: Kamera einstellen', {
        { name = 'height', help = 'Linsenhöhe über camera z, z. B. 0.9' },
        { name = 'pitch', help = 'optional, Neigung' }, { name = 'fov', help = 'optional, Zoom' } })
    RegisterCommand('photocam', function(_, args)
        local s = shooting and Config.StudioById[shooting]
        if not s then
            local p = GetEntityCoords(PlayerPedId())
            for _, st in ipairs(Config.Studios) do if #(p - st.camera) < 20.0 then s = st end end
        end
        if not s then return print('[jm_photostudio] no studio within 20 m') end
        local h, pitch, fov = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
        if h then s.lens.height = h end
        if pitch then s.lens.pitch = pitch end
        if fov then s.lens.fov = fov end
        if aimTo and (h or pitch or fov) then
            aimTo.height, aimTo.pitch, aimTo.fov = h or aimTo.height, pitch or aimTo.pitch, fov or aimTo.fov
            SendNUIMessage({ action = 'aimset', height = aimTo.height, pitch = aimTo.pitch, fov = aimTo.fov })
        end
        local a = aimTo or { yaw = 0.0, pitch = s.lens.pitch, fov = s.lens.fov, height = s.lens.height }
        local msg = ('%s: height %.2f | pitch %.1f | yaw %.1f | fov %.1f | lens z %.2f'):format(
            s.id, a.height, a.pitch, a.yaw, a.fov, lensAt(s, a.height).z)
        print('[jm_photostudio] ' .. msg)
        Core.NotifyRightTip(msg, 6000)
    end, false)
end

AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    for _, o in ipairs(props) do if DoesEntityExist(o) then DeleteEntity(o) end end
    for id in pairs(walls) do dropWall(id) end
    if chair and DoesEntityExist(chair) then DeleteEntity(chair) end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    if cam then DestroyCam(cam, false) end
    hidePropFor(Config.StudioById[shooting], false)
    if pose then release() end
    RenderScriptCams(false, false, 0, true, true)
    hud(true)
    SetNuiFocus(false, false)
end)
