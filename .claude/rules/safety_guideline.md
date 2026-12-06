---
paths:
  - "**/*.lua"
---

# Safety Guideline (VORP + oxmysql)

Loading: path-scoped rule. Loads automatically when any `.lua` file is read or edited.
Applies to: every resource in RedMStuff. Threat model: every client event, NUI callback and argument may be forged, replayed or spammed.

## Authority

- MUST let the server decide anything of value: items, money, XP, prices, recipes, rewards, answers, cooldowns.
- MUST accept only intent from the client (an action plus a whitelisted id).
- NEVER accept amounts, prices, item names, metadata or outcomes from the client.
- MUST keep secret data (prices, loot, answers, webhooks, admin lists) in `server_scripts` only.
- MUST read positions on the server: `GetEntityCoords(GetPlayerPed(src))`.

## Event validation

Every `RegisterNetEvent` handler MUST run, in order: type check, whitelist, character loaded, permission/job, distance, cooldown, busy lock.

```lua
RegisterNetEvent('jm_name:craft', function(id)
    local src = source
    if type(id) ~= 'string' or not Config.Recipes[id] then return end
    local user = Core.getUser(src)
    local char = user and user.getUsedCharacter
    if not char then return end
    if not near(src, Config.Bench, Config.BenchRadius) then return end
    if busy[src] or not cooldown(src, 'craft', Config.Cooldown) then return end
    busy[src] = true
    local ok, err = pcall(craft, src, char, Config.Recipes[id])
    busy[src] = nil
    if not ok then print(('[jm_name] craft failed %s: %s'):format(char.charIdentifier, err)) end
end)
```

- MUST check numbers with `math.type(n) == 'integer'` and explicit min/max.
- MUST cap string length on the server. NEVER rely on HTML `maxlength`.
- MUST check permissions on every event, not only when the UI opens.

## Anti-dupe

- MUST follow the order: check carry space, then remove inputs, then give output. Give only if the removal succeeded.
- MUST hold a per-player busy lock around every multi-step transaction. Release it on every path (use `pcall`).
- MUST check `char.money >= price` before `removeCurrency`. Amounts MUST be positive.
- MUST build item metadata on the server. Strip `<`, `>` and control characters from player text.
- MUST key one-time rewards by `charIdentifier`, and mark them claimed in the DB before giving:

```lua
local res = MySQL.update.await('UPDATE jm_claims SET claimed = 1 WHERE char_id = ? AND day = ? AND claimed = 0', { cid, day })
if res ~= 1 then return end
```

## Rate limits and cleanup

```lua
local busy, last = {}, {}
local function cooldown(src, key, ms)
    local k, now = src .. ':' .. key, GetGameTimer()
    if last[k] and now - last[k] < ms then return false end
    last[k] = now
    return true
end
AddEventHandler('playerDropped', function()
    local s = source
    busy[s] = nil
    for k in pairs(last) do if k:find('^' .. s .. ':') then last[k] = nil end end
end)
```

- MUST rate-limit every event that touches the DB, the inventory or a broadcast.
- MUST log repeated violations and `DropPlayer` the offender.
- MUST clear all per-player tables on `playerDropped`.

## NUI

- MUST route every value-changing `RegisterNUICallback` through a validated server event.
- MUST call `cb({})` in every NUI callback.
- MUST call `SetNuiFocus(false, false)` on close, on death and on `onResourceStop`.
- MUST insert player text with `textContent`. NEVER put it in `innerHTML`.
- NEVER poll with `setInterval`. Push updates with `SendNUIMessage` when something changes.
- MUST type-check every NUI callback `data` field in Lua (`math.tointeger`, `type(x) == 'string'` plus length cap) before using or forwarding it.
- Skins: host item data (labels, metadata, descriptions) is player-controlled. Insert it with `.text()` / `textContent`; image names only after `/^[\w-]+$/`.

## Database

- MUST use `?` parameters. NEVER concatenate SQL.
- MUST use async or `.await` calls inside threads. NEVER query in loops or per tick.
- MUST index every column used in a `WHERE` (`char_id`, `day`).
- MUST make claims and stock changes atomic (`WHERE ... AND claimed = 0`, then check affected rows).

## Performance

- NEVER run `Wait(0)` unless drawing or reading controls that frame. Distance-gate the loop instead:

```lua
CreateThread(function()
    while true do
        local sleep = 1000
        if #(GetEntityCoords(PlayerPedId()) - Config.Bench) < 10.0 then
            sleep = 0
            drawPrompt()
        end
        Wait(sleep)
    end
end)
```

- MUST cache `PlayerPedId()` and coords once per loop iteration.
- NEVER `TriggerClientEvent(name, -1, ...)` with large payloads or on a timer. Target only the players who need it.
- MUST send big tables once, then send ids or deltas.
- Resmon target: idle ≤ 0.02 ms, active ≤ 0.2 ms.

## Entities (crash prevention)

- MUST call `RequestModel` with a timeout of about 5 s, then `SetModelAsNoLongerNeeded`.
- MUST check `DoesEntityExist` before every entity native.
- MUST spawn props locally (`isNetwork = false`) unless other players must see them.
- MUST cap spawned props, peds and particles. NEVER spawn a model name sent by the client.
- MUST track every entity, prompt, blip and camera, and clean them all up on stop:

```lua
AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    for _, e in pairs(spawned) do if DoesEntityExist(e) then DeleteEntity(e) end end
    RenderScriptCams(false, false, 0, true, true)
    SetNuiFocus(false, false)
end)
```

- MUST wrap `json.decode` of client data in `pcall` on the server.

## Secrets and logging

- NEVER put webhooks, keys or admin lists in client or shared files.
- MUST gate admin commands with `RegisterCommand(name, fn, true)` and an ACE check.
- MUST log rejected events, failed validations, high-value rewards and cooldown abuse, with `charIdentifier`, name and args.
- MUST keep logging async and rate-limited.
