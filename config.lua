Config = {}
Config.Debug = true                                   -- /photocam lens tuning, false on live

Config.Keys = {                                       -- control hashes
    Start = 0xE30CD707,                               -- R, open session
    Join  = 0xE30CD707,                               -- R, step into picture
    Leave = 0xE30CD707,                               -- R, leave picture
    Sit   = 0xB2F377E8,                               -- F, chair on or off
    PrevAnim = 0x26E9DC00,                            -- Y on QWERTZ (Z key slot)
    StopAnim = 0x8CC9CD42,                            -- X
    NextAnim = 0x9959A6F0,                            -- C
    Replay   = 0x4CC0E2FE,                            -- B
    PrevMood = 0x4BC9DABB,                            -- N
    NextMood = 0xE31C6A41,                            -- M
}
Config.KeyLabels = { Start = 'R', Leave = 'R', Sit = 'F', Turn = 'A/D',
    PrevAnim = 'Y', StopAnim = 'X', NextAnim = 'C', Replay = 'B', PrevMood = 'N', NextMood = 'M' }  -- letters shown, match Keys
Config.Poses = {                                      -- standing scenarios cycled with Y/C, false disables
    'GENERIC_STANDING_SCENARIO',
    'MP_LOBBY_STANDING_A', 'MP_LOBBY_STANDING_B', 'MP_LOBBY_STANDING_C', 'MP_LOBBY_STANDING_D',
    'MP_LOBBY_STANDING_E', 'MP_LOBBY_STANDING_F', 'MP_LOBBY_STANDING_G', 'MP_LOBBY_STANDING_H',
    'MP_COOP_LOBBY_STANDING_A', 'MP_COOP_LOBBY_STANDING_B', 'MP_COOP_LOBBY_STANDING_C', 'MP_COOP_LOBBY_STANDING_D',
}
Config.Moods = { 'MoodNormal', 'MoodHappy', 'MoodSmug', 'MoodSad', 'MoodScared', 'MoodAngry' }  -- face only, N/M, false disables
Config.Chair = {                                      -- poser may sit, false disables
    model    = 'p_chair04x',                          -- also a jm_animations seat
    yaw      = 0.0,                                   -- fix if chair faces backwards
    scenario = 'PROP_HUMAN_SEAT_CHAIR',
    height   = 0.5,                                   -- seat above ground
}
Config.PromptRadius  = 1.5                            -- prompt distance to camera
Config.PinDistance   = 0.4                            -- drift before snapping back
Config.Turn          = { speed = 60.0, max = 45.0 }   -- A/D turn while posing: deg/s, max from slot heading; false disables
Config.BlockArea     = 'session'                      -- always, session or never
Config.LockedControls = {                             -- disabled while posing
    0x4D8FB4C1, 0xFDA83190, 0x8FFC75D6, 0xD9D0E1C0, 0xDB096B85, 0xDE794E3E,
}
Config.CameraEase    = 400                            -- ms camera blend
Config.HideHud       = true                           -- hide hud behind lens
Config.Aim = {                                        -- photographer aims, lens stays put
    yaw        = 12.0,                                -- max swing left/right
    pitchMin   = -10.0,
    pitchMax   = 6.0,
    fovMin     = 20.0,                                -- most zoomed in
    fovMax     = 70.0,                                -- most zoomed out
    heightMin  = 0.15,                                -- lens height slider range
    heightMax  = 1.2,
    sensitivity = 0.03,                               -- degrees per pixel dragged
    zoomStep   = 2.5,                                 -- fov per wheel notch
    smooth     = 0.12,                                -- 0-1 per frame, lower = softer
}

Config.Studios = {
    {
        id       = 'saintdenis',
        label    = 'Photoatelier Saint Denis',
        camera   = vector3(2733.4, -1119.2, 49.1),    -- map p_studiocamera01x foot
        heading  = 202.9,                             -- lens looks this way
        prop     = false,                             -- map already has p_studiocamera01x
        mapProp  = 'p_studiocamera01x',               -- R badge sits on this map prop, false uses lens
        propYaw  = 0.0,                               -- fix if model faces backwards
        lens     = { forward = 0.35, height = 0.95, pitch = -4.0, fov = 45.0 },
        stage    = { center = vector3(2734.1, -1120.6, 49.1), heading = 42.0, radius = 1.0 },  -- posing spot + facing (or distance = m in front), blocked area
        blip     = { sprite = 'blip_photo_studio', name = 'Photoatelier' },  -- false hides
        backdrop = { from = vector3(2735.9, -1120.6, 49.1), to = vector3(2733.0, -1122.0, 49.1), offset = 0.06 },  -- streamed wall between these points; offset pulls it off the map wall; false hides
    },
}

Config.Backdrops = {                                  -- streamed walls (tools/build_backdrop.py), first = default
    { id = 'white',     model = 'jm_ps_backdrop_white' },
    { id = 'grey',      model = 'jm_ps_backdrop_grey' },
    { id = 'drape',     model = 'jm_ps_backdrop_drape' },
    { id = 'sky',       model = 'jm_ps_backdrop_sky' },
    { id = 'landscape', model = 'jm_ps_backdrop_landscape' },
}
Config.BackdropById = {}
for _, b in ipairs(Config.Backdrops) do Config.BackdropById[b.id] = b end

Config.DefaultFormat = 'cabinet'
Config.Formats = {                                    -- ordered; prices in config_server.lua
    {
        id = 'portrait', w = 768, h = 1024,           -- Hochformat
        slots = { vector2(0.0, 0.0) },                -- x right, y away from camera, from stage centre
    },
    {
        id = 'couple', w = 768, h = 1024,             -- Hochformat, two people
        slots = { vector2(0.0, 0.0), vector2(0.8, 0.0) },
    },
    {
        id = 'cabinet', w = 1024, h = 768,            -- Querformat
        slots = { vector2(0.0, 0.0), vector2(-0.9, 0.0), vector2(0.9, 0.0) },
    },
    {
        id = 'panorama', w = 1280, h = 640,           -- Breitformat
        slots = { vector2(0.0, 0.0), vector2(-1.0, 0.0), vector2(1.0, 0.0), vector2(-2.0, 0.2), vector2(2.0, 0.2) },
    },
}

Config.Photo = {
    quality  = 0.82,                                  -- jpeg quality 0-1
    filter   = 'grayscale(1) sepia(.75) contrast(1.12) brightness(.96)',  -- css filter
    vignette = 0.7,                                   -- edge darkness 0-1
    flash    = true,                                  -- white flash
}

Config.Viewer = {
    studioName = 'Photoatelier',                      -- printed on mount
    handFont   = '"Segoe Script", "Lucida Handwriting", "Brush Script MT", cursive',
    inkColor   = '#1a1410',
}

Config.Dedication = {
    enabled   = true,
    maxLength = 280,                                  -- characters
    editable  = false,                                -- false writes once
}

Config.FormatById = {}
for _, f in ipairs(Config.Formats) do
    f.max = #f.slots
    Config.FormatById[f.id] = f
end

Config.StudioById = {}
for _, s in ipairs(Config.Studios) do
    local h = math.rad(s.heading)
    s.fwd   = vector3(-math.sin(h), math.cos(h), 0.0)
    s.right = vector3(math.cos(h), math.sin(h), 0.0)
    s.lensPos = s.camera + s.fwd * s.lens.forward + vector3(0.0, 0.0, s.lens.height)
    s.frame   = s.stage.center or s.camera + s.fwd * s.stage.distance
    Config.StudioById[s.id] = s
end

function Config.SlotCoords(studio, fmt, i)
    local s, f = Config.StudioById[studio], Config.FormatById[fmt]
    local slot = s and f and f.slots[i]
    return slot and s.frame + s.right * slot.x + s.fwd * slot.y
end
