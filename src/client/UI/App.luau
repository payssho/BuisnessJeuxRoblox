--!strict
-- Construit l'interface principale : ScreenGui, mise à l'échelle, HUD, panneaux et bandeau d'erreur.
-- Mise à l'échelle : scale = clamp(hauteur de l'écran / 900, 0,75, 1,25). Le cadre racine fait
-- 1/scale de l'écran puis le UIScale le ramène pile à la taille de l'écran : les positions en
-- proportion (0,5 = milieu) restent justes et rien ne déborde.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Store)
local Panels = require(script.Parent.Panels)
local Hud = require(script.Parent.Hud)
local Bag = require(script.Parent.Bag)
local GardenUI = require(script.Parent.GardenUI)
local Upgrades = require(script.Parent.Upgrades)
local Toasts = require(script.Parent.Toasts)
local DailyUI = require(script.Parent.DailyUI)
local QuestsUI = require(script.Parent.QuestsUI)
local Shop = require(script.Parent.Shop)
local SeasonUI = require(script.Parent.SeasonUI)
local WheelUI = require(script.Parent.WheelUI)
local RebirthUI = require(script.Parent.RebirthUI)
local WelcomeBack = require(script.Parent.WelcomeBack)
local Onboarding = require(script.Parent.Onboarding)
local RewardFx = require(script.Parent.RewardFx)
local Nudge = require(script.Parent.Nudge)

local App = {}

local started = false

local function computeScale(viewportY: number): number
	return math.clamp(viewportY / Theme.REFERENCE_HEIGHT, Theme.MIN_SCALE, Theme.MAX_SCALE)
end

local function watchScale(root: Frame, uiScale: UIScale)
	local viewportConnection: RBXScriptConnection? = nil

	local function apply()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local s = computeScale(camera.ViewportSize.Y)
		uiScale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end

	local function bindCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
		end
		apply()
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	bindCamera()
end

-- La fenêtre de chat s'ouvre par défaut en haut à gauche, sous la barre Roblox : là où est le HUD.
-- On la déplace en bas à gauche (pcall : propriété absente avec l'ancien chat).
local function moveChatWindow()
	pcall(function()
		local config = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if config then
			(config :: any).VerticalAlignment = Enum.VerticalAlignment.Bottom
		end
	end)
end

function App.start()
	if started then
		return
	end
	started = true

	local gui = Instance.new("ScreenGui")
	gui.Name = "MainHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- sous la barre Roblox du haut
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 4 -- sous la jauge de lancer (5)

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = root
	watchScale(root, uiScale)

	Panels.init(root)
	Hud.build(root)
	Bag.build()
	GardenUI.build()
	Upgrades.build()
	QuestsUI.build()
	DailyUI.build()
	Shop.build()
	SeasonUI.build()
	WheelUI.build()
	RebirthUI.build()
	Toasts.build(root)
	WelcomeBack.build(root)
	RewardFx.start() -- écran d'effets à part (au-dessus du HUD), avant le premier état
	Nudge.start()
	Onboarding.start() -- après Hud (bouton Sac), avant Store.start (premier état)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	moveChatWindow()
	Store.start()
end

return App
