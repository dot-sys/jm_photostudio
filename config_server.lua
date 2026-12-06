Config.Prices = {                -- dollars per format
    portrait = 50.0,
    couple   = 75.0,
    cabinet  = 100.0,
    panorama = 125.0,
}
Config.StudioPrices = {          -- per studio overrides, false disables
    -- valentine = { panorama = false },
}
Config.Currency    = 0           -- 0 money, 1 gold
Config.Jobs        = false       -- or { photographer = 0 }, job = min grade
Config.Item        = 'jm_photo'
Config.SessionTime = 300         -- seconds until session expires
Config.Cooldown    = 3000        -- ms between actions
Config.MaxImage    = 600000      -- max base64 characters
Config.DateFormat  = '%d.%m.1899'  -- os.date pattern on the back

Config.Storage = {
    type  = 'file',              -- file, mysql or http
    file  = { folder = 'server/photos' },  -- inside this resource
    mysql = { table = 'jm_photostudio' },  -- created on start
    http  = {                    -- PUT body to url, GET it back
        url     = 'https://photos.example.com/jm/%s',  -- %s is the key
        headers = { ['Authorization'] = 'Bearer change-me' },
        timeout = 10000,         -- ms
    },
}
