Config = {}

Config.Camera        = vector3(-297.0, 791.0, 117.6)  -- tripod foot position
Config.Heading       = 0.0                            -- lens looks this way
Config.PropModel     = `p_camera01x`
Config.PropYaw       = 0.0                            -- fix if model faces backwards
Config.Radius        = 1.5                            -- prompt distance to camera
Config.UseKey        = 0xCEFD9220                     -- control hash, E
Config.JoinKey       = 0xE30CD707                     -- control hash, R
Config.LensForward   = 0.35                           -- lens in front of prop
Config.LensHeight    = 1.45                           -- lens above tripod foot
Config.Pitch         = -4.0                           -- lens tilt in degrees
Config.Fov           = 45.0
Config.FrameDistance = 4.0                            -- posing spot from camera
Config.FrameRadius   = 2.6                            -- blocked area around spot
Config.PinDistance   = 0.4                            -- drift before snapping back
Config.DefaultFormat = 'cabinet'
Config.Formats = {                                    -- ordered; prices in config_server.lua
    { id = 'portrait', w = 768,  h = 1024 },          -- Hochformat
    { id = 'cabinet',  w = 1024, h = 768 },           -- Querformat
    { id = 'panorama', w = 1280, h = 640 },           -- Breitformat
}
Config.Slots = {                                      -- x right, y away from camera
    portrait = { vector2(0.0, -1.2) },
    cabinet  = { vector2(0.0, 0.0), vector2(-0.9, 0.0), vector2(0.9, 0.0), vector2(-0.45, 0.7), vector2(0.45, 0.7) },
    panorama = { vector2(0.0, 0.0), vector2(-1.0, 0.0), vector2(1.0, 0.0), vector2(-2.0, 0.2), vector2(2.0, 0.2) },
}

Config.FormatById = {}
for _, f in ipairs(Config.Formats) do
    f.max = #Config.Slots[f.id]
    Config.FormatById[f.id] = f
end

local h = math.rad(Config.Heading)
local fwd = vector3(-math.sin(h), math.cos(h), 0.0)
local right = vector3(math.cos(h), math.sin(h), 0.0)
Config.Lens  = Config.Camera + fwd * Config.LensForward + vector3(0.0, 0.0, Config.LensHeight)
Config.Frame = Config.Camera + fwd * Config.FrameDistance

function Config.SlotCoords(fmt, i)
    local s = Config.Slots[fmt] and Config.Slots[fmt][i]
    return s and Config.Frame + right * s.x + fwd * s.y
end
