Config = {}

Config.Keys = {                                       -- control hashes
    Start = 0xCEFD9220,                               -- E, open session
    Join  = 0xE30CD707,                               -- R, step into picture
    Leave = 0xE30CD707,                               -- R, leave picture
    Sit   = 0xB2F377E8,                               -- F, chair on or off
}
Config.Chair = {                                      -- poser may sit, false disables
    model    = 'p_chair04x',                          -- also a jm_animations seat
    yaw      = 0.0,                                   -- fix if chair faces backwards
    scenario = 'PROP_HUMAN_SEAT_CHAIR',
    height   = 0.5,                                   -- seat above ground
}
Config.PromptRadius  = 1.5                            -- prompt distance to camera
Config.PinDistance   = 0.4                            -- drift before snapping back
Config.BlockArea     = 'always'                       -- always, session or never
Config.LockedControls = {                             -- disabled while posing
    0x4D8FB4C1, 0xFDA83190, 0x8FFC75D6, 0xD9D0E1C0, 0xDB096B85, 0xDE794E3E,
}
Config.CameraEase    = 400                            -- ms camera blend
Config.HideHud       = true                           -- hide hud behind lens
Config.Aim = {                                        -- photographer aims, lens stays put
    yaw        = 35.0,                                -- max swing left/right
    pitchMin   = -25.0,
    pitchMax   = 15.0,
    fovMin     = 12.0,                                -- most zoomed in
    fovMax     = 70.0,                                -- most zoomed out
    sensitivity = 0.08,                               -- degrees per pixel dragged
    zoomStep   = 2.5,                                 -- fov per wheel notch
}

Config.Studios = {
    {
        id       = 'valentine',
        label    = 'Photoatelier Valentine',
        camera   = vector3(-297.0, 791.0, 117.6),     -- tripod foot position
        heading  = 0.0,                               -- lens looks this way
        prop     = 'p_camera01x',                     -- false if map has one
        propYaw  = 0.0,                               -- fix if model faces backwards
        lens     = { forward = 0.35, height = 1.45, pitch = -4.0, fov = 45.0 },
        stage    = { distance = 4.0, radius = 2.6 },  -- posing spot, blocked area
        blip     = { sprite = 'blip_photo_studio', name = 'Photoatelier' },  -- false hides
    },
}

Config.DefaultFormat = 'cabinet'
Config.Formats = {                                    -- ordered; prices in config_server.lua
    {
        id = 'portrait', w = 768, h = 1024,           -- Hochformat
        slots = { vector2(0.0, -1.2) },               -- x right, y away from camera
    },
    {
        id = 'couple', w = 768, h = 1024,             -- Hochformat, two people
        slots = { vector2(-0.4, -1.0), vector2(0.4, -1.0) },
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
    s.frame   = s.camera + s.fwd * s.stage.distance
    Config.StudioById[s.id] = s
end

function Config.SlotCoords(studio, fmt, i)
    local s, f = Config.StudioById[studio], Config.FormatById[fmt]
    local slot = s and f and f.slots[i]
    return slot and s.frame + s.right * slot.x + s.fwd * slot.y
end
