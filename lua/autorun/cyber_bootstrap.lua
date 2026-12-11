-- Cyber Soldier — shared bootstrap.
-- Load order matters: the config must exist before any client/server code runs.

if SERVER then
	AddCSLuaFile("cyber/core/config.lua")
	AddCSLuaFile("cyber/core/localization.lua")
	AddCSLuaFile("cyber/core/client.lua")
	AddCSLuaFile("cyber/modules/charger/client.lua")
end

include("cyber/core/config.lua")
