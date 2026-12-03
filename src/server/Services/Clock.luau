--!strict
-- Horloge du jeu pour le quotidien, les quêtes et le hors-ligne.
-- Dans Studio, Config.DEBUG_TIME_OFFSET décale l'heure pour tester séries et absences ; ignoré en ligne.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Logic.Config)

local Clock = {}

local isStudio = RunService:IsStudio()

function Clock.now(): number
	return os.time() + (if isStudio then Config.DEBUG_TIME_OFFSET else 0)
end

function Clock.day(): number
	return math.floor(Clock.now() / 86400)
end

return Clock
