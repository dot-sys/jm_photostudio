local Core = exports.vorp_core:GetCore()
local Inv = exports.vorp_inventory
local RES = GetCurrentResourceName()
local busy, last = {}, {}
local session

local function cooldown(src, key, ms)
    local k, now = src .. ':' .. key, GetGameTimer()
    if last[k] and now - last[k] < ms then return false end
    last[k] = now
    return true
end

local function near(src, pos, radius)
    return #(GetEntityCoords(GetPlayerPed(src)) - pos) <= radius
end

local function inFrame()
    local n = 0
    for _, id in ipairs(GetPlayers()) do
        if near(tonumber(id), Config.Frame, Config.FrameRadius + 0.5) then n = n + 1 end
    end
    return n
end

local function character(src)
    local user = Core.getUser(src)
    return user and user.getUsedCharacter
end

local function active()
    if session and os.time() - session.t > Config.SessionTime then session = nil end
    return session
end

local function log(src, char, msg)
    print(('[%s] %s (%s): %s'):format(RES, char and char.charIdentifier or '?', GetPlayerName(src) or src, msg))
end

local function cheapest()
    local p
    for _, v in pairs(Config.Prices) do p = (not p or v < p) and v or p end
    return p
end

local function shoot(src, char, fmt, image)
    local price = Config.Prices[fmt]
    if not Inv:canCarryItem(src, Config.Item, 1) then
        return Core.NotifyRightTip(src, Locale.full, 4000)
    end
    if char.money < price then
        return Core.NotifyRightTip(src, Locale.poor, 4000)
    end
    local id = ('%d%06d'):format(os.time(), math.random(0, 999999))
    if not SaveResourceFile(RES, 'server/photos/' .. id .. '.txt', image, -1) then
        log(src, char, 'photo save failed')
        return Core.NotifyRightTip(src, Locale.failed, 4000)
    end
    char.removeCurrency(0, price)
    Inv:addItem(src, Config.Item, 1, { photo = id, format = fmt,
        description = Locale['fmt_' .. fmt] .. '. ' .. Locale.photo_desc:format(os.date('%d.%m')) })
    Core.NotifyRightTip(src, Locale.done, 4000)
end

RegisterNetEvent('jm_photostudio:start', function()
    local src = source
    local char = character(src)
    if not char then return end
    if not near(src, Config.Camera, Config.Radius + 1.0) then return Core.NotifyRightTip(src, Locale.too_far, 4000) end
    if not cooldown(src, 'start', Config.Cooldown) then return end
    local s = active()
    if s and s.owner ~= src then return Core.NotifyRightTip(src, Locale.busy, 4000) end
    if char.money < cheapest() then return Core.NotifyRightTip(src, Locale.poor, 4000) end
    session = { owner = src, t = os.time() }
    TriggerClientEvent('jm_photostudio:open', src, Config.Prices)
end)

RegisterNetEvent('jm_photostudio:cancel', function()
    local s = active()
    if s and s.owner == source then session = nil end
end)

RegisterNetEvent('jm_photostudio:shoot', function(fmt, image)
    local src = source
    if type(fmt) ~= 'string' or not Config.FormatById[fmt] or not Config.Prices[fmt] then return end
    if type(image) ~= 'string' or #image > Config.MaxImage then return end
    local s = active()
    if not s or s.owner ~= src then return end
    session = nil
    local char = character(src)
    if not char then return end
    if image:sub(1, 23) ~= 'data:image/jpeg;base64,' or image:find('[^%w%+/=]', 24) then
        return log(src, char, 'rejected malformed photo')
    end
    if not near(src, Config.Camera, Config.Radius + 2.0) then return Core.NotifyRightTip(src, Locale.too_far, 4000) end
    local n = inFrame()
    if n == 0 then return Core.NotifyRightTip(src, Locale.empty, 4000) end
    if n > Config.FormatById[fmt].max then return Core.NotifyRightTip(src, Locale.too_many, 4000) end
    if busy[src] then return end
    busy[src] = true
    local ok, err = pcall(shoot, src, char, fmt, image)
    busy[src] = nil
    if not ok then log(src, char, err) end
end)

Inv:registerUsableItem(Config.Item, function(data)
    local src = data.source
    Inv:closeInventory(src)
    if not cooldown(src, 'view', 1000) then return end
    local meta = data.item and data.item.metadata or {}
    local id = type(meta.photo) == 'string' and meta.photo:match('^%d+$')
    local image = id and LoadResourceFile(RES, 'server/photos/' .. id .. '.txt')
    if not image then return Core.NotifyRightTip(src, Locale.lost, 4000) end
    TriggerLatentClientEvent('jm_photostudio:show', src, 200000, image, meta.description, meta.format)
end, RES)

AddEventHandler('playerDropped', function()
    local s = source
    busy[s] = nil
    if session and session.owner == s then session = nil end
    for k in pairs(last) do
        if k:find('^' .. s .. ':') then last[k] = nil end
    end
end)

AddEventHandler('onResourceStop', function(r)
    if r == RES then Inv:unRegisterUsableItem(Config.Item) end
end)
