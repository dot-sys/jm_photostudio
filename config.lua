Config = {}

Config.Camera        = vector3(-297.0, 791.0, 117.6)  -- tripod foot position
Config.Heading       = 0.0                            -- lens looks this way
Config.PropModel     = `p_camera01x`
Config.PropYaw       = 0.0                            -- fix if model faces backwards
Config.Radius        = 1.5                            -- prompt distance to camera
Config.UseKey        = 0xCEFD9220                     -- control hash, E
Config.LensForward   = 0.35                           -- lens in front of prop
Config.LensHeight    = 1.45                           -- lens above tripod foot
Config.Pitch         = -4.0                           -- lens tilt in degrees
Config.Fov           = 45.0
Config.FrameDistance = 4.0                            -- posing spot from camera
Config.FrameRadius   = 2.2                            -- posing spot size
Config.Formats = {                                    -- ordered; prices in config_server.lua
    { id = 'portrait', w = 768,  h = 1024, max = 1 },  -- Hochformat, one person
    { id = 'cabinet',  w = 1024, h = 768,  max = 5 },  -- Querformat
    { id = 'panorama', w = 1280, h = 640,  max = 5 },  -- Breitformat
}
Config.FormatById = {}
for _, f in ipairs(Config.Formats) do Config.FormatById[f.id] = f end

local h = math.rad(Config.Heading)
local fwd = vector3(-math.sin(h), math.cos(h), 0.0)
Config.Lens  = Config.Camera + fwd * Config.LensForward + vector3(0.0, 0.0, Config.LensHeight)
Config.Frame = Config.Camera + fwd * Config.FrameDistance
