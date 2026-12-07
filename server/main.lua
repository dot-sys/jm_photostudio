local Core = exports.vorp_core:GetCore()
local Inv = exports.vorp_inventory
local RES = GetCurrentResourceName()
local busy, last, sessions = {}, {}, {}
local Store = {}

local function cooldown(src, key, ms)
    local k, now = src .. ':' .. key, GetGameTimer()
    if last[k] and now - last[k] < ms then return false end
    last[k] = now
    return true
end

local function near(src, pos, radius)
    return #(GetEntityCoords(GetPlayerPed(src)) - pos) <= radius
end

local function character(src)
    local user = Core.getUser(src)
    return user and user.getUsedCharacter
end

local function log(src, char, msg)
    print(('[%s] %s (%s): %s'):format(RES, char and char.charIdentifier or '?', src and GetPlayerName(src) or '-', msg))
end

local function dbg(msg, ...)
    if Config.Debug then print(('^3[%s dbg]^7 ' .. msg):format(RES, ...)) end
end

local function notify(src, text)
    Core.NotifyRightTip(src, text, 4000)
end

local function await(start)
    local p = promise.new()
    start(function(...) p:resolve({ ... }) end)
    return table.unpack(Citizen.Await(p))
end

local function storeFile(key)
    return Config.Storage.file.folder .. '/' .. key .. '.txt'
end

Store.file = {
    get = function(key) return LoadResourceFile(RES, storeFile(key)) end,
    put = function(key, data)
        local ret = SaveResourceFile(RES, storeFile(key), data, -1)  -- return value differs between server builds; read back instead
        local saved = LoadResourceFile(RES, storeFile(key))
        dbg('file put %s | SaveResourceFile -> %s | wrote %d, read back %s', storeFile(key), tostring(ret), #data, saved and #saved or 'nil')
        return saved ~= nil and #saved == #data
    end,
}

Store.mysql = {
    init = function()
        local t = Config.Storage.mysql.table
        assert(t:match('^[%w_]+$'), 'invalid Config.Storage.mysql.table')
        await(function(cb)
            exports.oxmysql:query(('CREATE TABLE IF NOT EXISTS `%s` (`id` VARCHAR(64) NOT NULL PRIMARY KEY, `data` LONGTEXT NOT NULL, '
                .. '`updated` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)'):format(t), {}, cb)
        end)
    end,
    get = function(key)
        return await(function(cb)
            exports.oxmysql:scalar(('SELECT `data` FROM `%s` WHERE `id` = ?'):format(Config.Storage.mysql.table), { key }, cb)
        end)
    end,
    put = function(key, data)
        local n = await(function(cb)
            exports.oxmysql:update(('INSERT INTO `%s` (`id`, `data`) VALUES (?, ?) ON DUPLICATE KEY UPDATE `data` = VALUES(`data`)')
                :format(Config.Storage.mysql.table), { key, data }, cb)
        end)
        return (tonumber(n) or 0) > 0
    end,
}

local function request(method, key, body)
    local h = Config.Storage.http
    local headers = { ['Content-Type'] = 'text/plain' }
    for k, v in pairs(h.headers or {}) do headers[k] = v end
    local p, done = promise.new(), false
    local function finish(r)
        if done then return end
        done = true
        p:resolve(r)
    end
    PerformHttpRequest(h.url:format(key), function(status, data) finish({ status, data }) end, method, body or '', headers)
    SetTimeout(h.timeout or 10000, function() finish({ 0 }) end)
    local r = Citizen.Await(p)
    return r[1], r[2]
end

Store.http = {
    get = function(key)
        local status, data = request('GET', key)
        if status >= 200 and status < 300 and data and data ~= '' then return data end
    end,
    put = function(key, data)
        local status = request('PUT', key, data)
        return status >= 200 and status < 300
    end,
}

local storage = Store[Config.Storage.type]
assert(storage, ('[%s] unknown Config.Storage.type %s'):format(RES, tostring(Config.Storage.type)))

local function price(studio, fmt)
    local o = Config.StudioPrices[studio]
    if o and o[fmt] ~= nil then return o[fmt] or nil end
    return Config.Prices[fmt]
end

local function prices(studio)
    local t = {}
    for _, f in ipairs(Config.Formats) do t[f.id] = price(studio, f.id) end
    return t
end

local function cheapest(studio)
    local p
    for _, v in pairs(prices(studio)) do p = (not p or v < p) and v or p end
    return p
end

local function allowed(char)
    if not Config.Jobs then return true end
    local min = Config.Jobs[char.job]
    return min ~= nil and (tonumber(char.jobGrade) or 0) >= min
end

local function findPoser(src)
    for sid, s in pairs(sessions) do
        for i, p in ipairs(s.posers) do
            if p == src then return sid, i end
        end
    end
end

local function ownerSession(src)
    for sid, s in pairs(sessions) do
        if s.owner == src then return sid, s end
    end
end

local function sync(sid)
    local s = sessions[sid]
    for i, p in ipairs(s.posers) do
        TriggerClientEvent('jm_photostudio:pose', p, sid, s.format, i)
    end
    TriggerClientEvent('jm_photostudio:state', s.owner, s.format, #s.posers)
end

local function endSession(sid, notifyPosers)
    local s = sessions[sid]
    if not s then return end
    sessions[sid] = nil
    GlobalState['jm_photostudio:' .. sid] = false
    for _, p in ipairs(s.posers) do
        TriggerClientEvent('jm_photostudio:release', p)
        if notifyPosers then notify(p, Locale.ended) end
    end
    TriggerClientEvent('jm_photostudio:close', s.owner)
end

local function removePoser(src)
    local sid, i = findPoser(src)
    if not sid then return end
    table.remove(sessions[sid].posers, i)
    TriggerClientEvent('jm_photostudio:release', src)
    sync(sid)
end

local function ownsPhoto(src, id)
    for _, item in pairs(Inv:getUserInventoryItems(src) or {}) do
        if item.name == Config.Item and item.metadata and item.metadata.photo == id then return item end
    end
end

local function clean(text)
    text = text:gsub('\r', ''):gsub('[\0-\9\11-\31\127<>]', ''):gsub('\n\n\n+', '\n\n')
    return text:match('^%s*(.-)%s*$')
end

local function shoot(src, char, sid, fmt, image)
    local cost = price(sid, fmt)
    local carry = Inv:canCarryItem(src, Config.Item, 1)
    dbg('shoot %s %s | cost %s | money %s | canCarry %s %s | storage %s', sid, fmt, tostring(cost), tostring(char.money), Config.Item, tostring(carry), Config.Storage.type)
    if not carry then return notify(src, Locale.full) end
    if char.money < cost then return notify(src, Locale.poor) end
    local id = ('%d%06d'):format(os.time(), math.random(0, 999999))
    local stored = storage.put(id, image)
    dbg('shoot %s stored %s', id, tostring(stored))
    if not stored then
        log(src, char, 'photo save failed')
        return notify(src, Locale.failed)
    end
    char = character(src)
    if not char or char.money < cost then return notify(src, Locale.poor) end
    char.removeCurrency(Config.Currency, cost)
    local studio = Config.StudioById[sid]
    Inv:addItem(src, Config.Item, 1, {
        photo = id, format = fmt, studio = sid, taken = os.date(Config.DateFormat),
        description = Locale.item_desc:format(Locale['fmt_' .. fmt] or fmt, studio.label),
    })
    notify(src, Locale.done)
end

RegisterNetEvent('jm_photostudio:start', function(sid)
    local src = source
    local studio = type(sid) == 'string' and Config.StudioById[sid]
    if not studio then return end
    local char = character(src)
    if not char then return end
    if not allowed(char) then return notify(src, Locale.no_job) end
    if not near(src, studio.camera, Config.PromptRadius + 1.0) then return notify(src, Locale.too_far) end
    if not cooldown(src, 'start', Config.Cooldown) then return end
    if sessions[sid] then return notify(src, Locale.busy) end
    if ownerSession(src) or findPoser(src) then return end
    local min = cheapest(sid)
    if not min then return end
    if char.money < min then return notify(src, Locale.poor) end
    local fmt = price(sid, Config.DefaultFormat) and Config.DefaultFormat
    if not fmt then
        for _, f in ipairs(Config.Formats) do
            if not fmt and price(sid, f.id) then fmt = f.id end
        end
    end
    sessions[sid] = { owner = src, t = os.time(), format = fmt, posers = { src } }
    GlobalState['jm_photostudio:' .. sid] = true
    TriggerClientEvent('jm_photostudio:open', src, sid, prices(sid), fmt, Config.SessionTime)
    sync(sid)
end)

RegisterNetEvent('jm_photostudio:join', function(sid)
    local src = source
    local studio = type(sid) == 'string' and Config.StudioById[sid]
    if not studio or not character(src) then return end
    if not near(src, studio.camera, Config.PromptRadius + 1.0) then return notify(src, Locale.too_far) end
    if not cooldown(src, 'join', Config.Cooldown) then return end
    local s = sessions[sid]
    if not s then return notify(src, Locale.no_session) end
    if ownerSession(src) or findPoser(src) then return end
    if #s.posers >= Config.FormatById[s.format].max then return notify(src, Locale.stage_full) end
    s.posers[#s.posers + 1] = src
    sync(sid)
end)

RegisterNetEvent('jm_photostudio:selfpose', function()
    local src = source
    local sid, s = ownerSession(src)
    if not s or not character(src) or findPoser(src) then return end
    if not cooldown(src, 'selfpose', Config.Cooldown) then return end
    if not near(src, Config.StudioById[sid].camera, Config.PromptRadius + 2.0) then return notify(src, Locale.too_far) end
    if #s.posers >= Config.FormatById[s.format].max then return notify(src, Locale.stage_full) end
    s.posers[#s.posers + 1] = src
    sync(sid)
end)

RegisterNetEvent('jm_photostudio:leave', function()
    removePoser(source)
end)

RegisterNetEvent('jm_photostudio:format', function(fmt)
    local src = source
    local sid, s = ownerSession(src)
    if not s or type(fmt) ~= 'string' or not Config.FormatById[fmt] or not price(sid, fmt) then return end
    if not cooldown(src, 'format', 500) then return end
    if #s.posers <= Config.FormatById[fmt].max then s.format = fmt end
    sync(sid)
end)

-- backdrop stays after the session; every client swaps its local wall prop from GlobalState
RegisterNetEvent('jm_photostudio:backdrop', function(id)
    local src = source
    local sid, s = ownerSession(src)
    if not s or type(id) ~= 'string' or not Config.BackdropById[id] or not Config.StudioById[sid].backdrop then return end
    if not cooldown(src, 'backdrop', 500) then return end
    GlobalState['jm_photostudio:bd:' .. sid] = id
end)

RegisterNetEvent('jm_photostudio:cancel', function()
    local sid = ownerSession(source)
    if sid then endSession(sid, true) end
end)

RegisterNetEvent('jm_photostudio:shoot', function(fmt, image)
    local src = source
    dbg('shoot event from %s | fmt %s | image %s (max %s)', src, tostring(fmt), type(image) == 'string' and #image or type(image), tostring(Config.MaxImage))
    if type(fmt) ~= 'string' or type(image) ~= 'string' or #image > Config.MaxImage then return dbg('shoot rejected: type/size') end
    local sid, s = ownerSession(src)
    if not s or s.format ~= fmt then return dbg('shoot rejected: no session or format %s ~= %s', tostring(fmt), tostring(s and s.format)) end
    local studio = Config.StudioById[sid]
    local n = 0
    for _, p in ipairs(s.posers) do
        if near(p, studio.frame, studio.stage.radius + 2.5) then n = n + 1 end  -- panorama slots sit 2 m out
        dbg('poser %s at %.2f m from frame', p, #(GetEntityCoords(GetPlayerPed(p)) - studio.frame))
    end
    endSession(sid, false)
    local char = character(src)
    if not char then return dbg('shoot rejected: no character') end
    if image:sub(1, 23) ~= 'data:image/jpeg;base64,' or image:find('[^%w%+/=]', 24) then
        dbg('shoot rejected: head %q', image:sub(1, 30))
        return log(src, char, 'rejected malformed photo')
    end
    local atCamera = near(src, studio.camera, Config.PromptRadius + 2.0) or near(src, studio.frame, studio.stage.radius + 1.0)
    dbg('shoot posers in frame %d/%d | owner at camera %s', n, #s.posers, tostring(atCamera))
    if not atCamera then return notify(src, Locale.too_far) end
    if n == 0 then return notify(src, Locale.empty) end
    if n > Config.FormatById[fmt].max then return notify(src, Locale.too_many) end
    if busy[src] then return end
    busy[src] = true
    local ok, err = pcall(shoot, src, char, sid, fmt, image)
    busy[src] = nil
    if not ok then log(src, char, err) end
    dbg('shoot done ok %s', tostring(ok))
end)

RegisterNetEvent('jm_photostudio:dedicate', function(id, text)
    local src = source
    if not Config.Dedication.enabled then return end
    if type(id) ~= 'string' or not id:match('^%d+$') or #id > 32 then return end
    if type(text) ~= 'string' or #text > Config.Dedication.maxLength * 4 then return end
    text = clean(text)
    if text == '' or utf8.len(text) == nil or utf8.len(text) > Config.Dedication.maxLength then return end
    local char = character(src)
    if not char then return end
    if not cooldown(src, 'dedicate', Config.Cooldown) then return end
    if busy[src] then return end
    busy[src] = true
    local ok, err = pcall(function()
        if not ownsPhoto(src, id) then return notify(src, Locale.not_owner) end
        if not Config.Dedication.editable and storage.get(id .. '_back') then return notify(src, Locale.ded_locked) end
        if not storage.put(id .. '_back', text) then return notify(src, Locale.ded_failed) end
        notify(src, Locale.dedicated)
        TriggerClientEvent('jm_photostudio:dedicated', src, id, text, Config.Dedication.editable)
    end)
    busy[src] = nil
    if not ok then log(src, char, err) end
end)

Inv:registerUsableItem(Config.Item, function(data)
    local src = data.source
    Inv:closeInventory(src)
    if not cooldown(src, 'view', 1000) then return end
    local meta = data.item and data.item.metadata or {}
    local id = type(meta.photo) == 'string' and meta.photo:match('^%d+$')
    if not id then return notify(src, Locale.lost) end
    CreateThread(function()
        local image = storage.get(id)
        if not image then return notify(src, Locale.lost) end
        local back = Config.Dedication.enabled and storage.get(id .. '_back') or nil
        local studio = Config.StudioById[meta.studio]
        TriggerLatentClientEvent('jm_photostudio:show', src, 200000, id, image, {
            format = meta.format,
            taken = Locale.taken:format(meta.taken or '?', studio and studio.label or Config.Viewer.studioName),
            dedication = back,
            canWrite = Config.Dedication.enabled and (Config.Dedication.editable or back == nil),
        })
    end)
end, RES)

CreateThread(function()
    if storage.init then storage.init() end
    for _, s in ipairs(Config.Studios) do GlobalState['jm_photostudio:' .. s.id] = false end
    while true do
        Wait(5000)
        local now = os.time()
        for sid, s in pairs(sessions) do
            if now - s.t > Config.SessionTime then endSession(sid, true) end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    busy[src] = nil
    local sid = ownerSession(src)
    if sid then endSession(sid, true) else removePoser(src) end
    for k in pairs(last) do
        if k:find('^' .. src .. ':') then last[k] = nil end
    end
end)

AddEventHandler('onResourceStop', function(r)
    if r ~= RES then return end
    Inv:unRegisterUsableItem(Config.Item)
    for _, s in ipairs(Config.Studios) do GlobalState['jm_photostudio:' .. s.id] = false end
end)
