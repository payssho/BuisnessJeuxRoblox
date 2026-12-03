--!strict
-- Contrôle du lancer : maintenir (clic, gâchette R2 ou bouton tactile « Lancer ») charge une jauge
-- qui fait l'aller-retour 0 → 1 en 1,2 s ; relâcher envoie Remotes.Throw:FireServer(charge).
-- La réponse Toast "landed" déclenche les effets ; "error" affiche un court message.
-- Si aucune réponse n'arrive en 3 s (le serveur ignore en silence certains envois), l'état se réinitialise.
-- Un "landed" marqué auto (lancer automatique) joue une version légère sans caméra et ne touche jamais
-- à l'attente d'un lancer manuel. Perte de focus de la fenêtre → la charge est annulée.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Remotes = require(Shared.Remotes)
local Effects = require(script.Parent.Effects)
local ToastBus = require(script.Parent.Parent.ToastBus)

local ThrowController = {}

local ACTION = "Throw"
local CHARGE_PERIOD = 1.2 -- 0 → 1 en 1,2 s, puis 1 → 0
-- Marge au-dessus du délai serveur : la latence peut rapprocher deux envois à l'arrivée.
local CLIENT_COOLDOWN = Config.THROW_COOLDOWN + 0.1
local RESPONSE_TIMEOUT = 3
local TOUCH_BUTTON_POSITION = UDim2.new(1, -250, 1, -130)
local TOUCH_BUTTON_SIZE = UDim2.fromOffset(90, 90)

local ERROR_TEXT: { [string]: string } = {
	bag_full = "Sac plein !",
	no_item = "Rien à planter",
	garden_full = "Jardin plein !",
	server_full = "Trop de plantes ici",
	not_enough_coins = "Pas assez de pièces",
	max_slots = "Maximum atteint",
}

type State = "idle" | "charging" | "waiting"

local player = Players.LocalPlayer
local state: State = "idle"
local chargeStart = 0
local charge = 0
local activeInput: InputObject? = nil
local lastFire = -math.huge
local lastLook = Vector3.new(0, 0, 1) -- direction capturée au relâchement
local waitToken = 0

local gaugeFrame: Frame
local gaugeFill: Frame
local errorLabel: TextLabel

local function getRoot(): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function pingPong(elapsed: number): number
	local phase = (elapsed / CHARGE_PERIOD) % 2
	return if phase <= 1 then phase else 2 - phase
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ThrowGauge"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -110)
	frame.Size = UDim2.new(0.5, 0, 0, 44)
	frame.BackgroundColor3 = Color3.fromRGB(25, 30, 25)
	frame.BackgroundTransparency = 0.25
	frame.Visible = false
	frame.Parent = gui

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = Vector2.new(200, 44)
	sizeLimit.MaxSize = Vector2.new(420, 56)
	sizeLimit.Parent = frame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = frame

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = frame

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 12)
	fillCorner.Parent = fill

	-- Dégradé vert → jaune → rouge sur toute la largeur de la barre.
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 220, 90)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 220, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 60)),
	})
	gradient.Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "Error"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -165)
	label.Size = UDim2.fromOffset(360, 40)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 110, 90)
	label.TextStrokeTransparency = 0.2
	label.TextTransparency = 1
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.Text = ""
	label.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	gaugeFrame = frame
	gaugeFill = fill
	errorLabel = label
end

local function setGauge(value: number)
	gaugeFill.Size = UDim2.new(value, 0, 1, 0)
end

local function showError(reason: string)
	errorLabel.Text = ERROR_TEXT[reason] or "Impossible pour l'instant"
	errorLabel.TextTransparency = 0
	errorLabel.TextStrokeTransparency = 0.2
	local info = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1.5)
	TweenService:Create(errorLabel, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

local function beginCharge(input: InputObject)
	if state == "charging" then
		-- Fin d'appui perdue (ou deuxième appui) : on recommence la charge plutôt que de rester bloqué.
		activeInput = input
		chargeStart = os.clock()
		charge = 0
		setGauge(0)
		return
	end
	if state ~= "idle" then
		return
	end
	if os.clock() - lastFire < CLIENT_COOLDOWN then
		return
	end
	if not getRoot() then
		return
	end
	state = "charging"
	activeInput = input
	chargeStart = os.clock()
	charge = 0
	setGauge(0)
	gaugeFrame.Visible = true
end

local function release(input: InputObject?)
	if state ~= "charging" then
		return
	end
	if input and activeInput and input ~= activeInput then
		return -- un autre doigt ou bouton : on attend le relâchement de celui qui a commencé
	end
	charge = math.clamp(pingPong(os.clock() - chargeStart), 0, 1)
	activeInput = nil
	gaugeFrame.Visible = false

	local root = getRoot()
	if not root then
		state = "idle"
		return
	end
	lastLook = root.CFrame.LookVector

	state = "waiting"
	lastFire = os.clock()
	waitToken += 1
	local token = waitToken
	Remotes.Throw:FireServer(charge)

	task.delay(RESPONSE_TIMEOUT, function()
		if state == "waiting" and waitToken == token then
			state = "idle"
		end
	end)
end

local function cancelCharge()
	if state == "charging" then
		state = "idle"
		activeInput = nil
		gaugeFrame.Visible = false
	end
end

local function onAction(_name: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		beginCharge(input)
	elseif inputState == Enum.UserInputState.End then
		release(input)
	elseif inputState == Enum.UserInputState.Cancel then
		cancelCharge()
	end
	-- Pass : les autres contrôles continuent de recevoir l'entrée.
	return Enum.ContextActionResult.Pass
end

local function resizeTouchButton()
	local button = ContextActionService:GetButton(ACTION)
	if button then
		button.Size = TOUCH_BUTTON_SIZE
	end
end

local function onToast(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.kind == "landed" then
		local auto = payload.auto == true
		if not auto and state == "waiting" then
			state = "idle"
		end
		local distance = payload.distance
		local plantId = payload.plantId
		local root = getRoot()
		if root and typeof(distance) == "number" and distance == distance and typeof(plantId) == "string" then
			if auto then
				Effects.playLanded(root, root.CFrame.LookVector, distance, plantId, { camera = false })
			else
				Effects.playLanded(root, lastLook, distance, plantId)
			end
		end
	elseif payload.kind == "error" then
		-- Les erreurs d'autres actions (achat, jardin, lancer auto) sont affichées par leurs propres écrans.
		if state == "waiting" and payload.reason ~= "bag_full_auto" then
			state = "idle"
			if typeof(payload.reason) == "string" then
				showError(payload.reason)
			end
		end
	end
end

-- Bouton tactile « Lancer » (nil sans écran tactile ou avant sa création) : l'accueil s'y aligne.
function ThrowController.getTouchButton(): ImageButton?
	return ContextActionService:GetButton(ACTION) :: any
end

local started = false

function ThrowController.start()
	if started then
		return
	end
	started = true

	buildGui()

	ContextActionService:BindAction(
		ACTION,
		onAction,
		true,
		Enum.UserInputType.MouseButton1,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:SetPosition(ACTION, TOUCH_BUTTON_POSITION)
	ContextActionService:SetTitle(ACTION, "Lancer")
	resizeTouchButton()
	-- Le bouton tactile est recréé à chaque réapparition : on réapplique la taille.
	player.CharacterAdded:Connect(function()
		task.delay(0.2, resizeTouchButton)
	end)

	RunService.RenderStepped:Connect(function()
		if state ~= "charging" then
			return
		end
		if not getRoot() then
			cancelCharge()
			return
		end
		charge = pingPong(os.clock() - chargeStart)
		setGauge(charge)
	end)

	ToastBus.subscribe("landed", onToast)
	ToastBus.subscribe("error", onToast)

	player.CharacterRemoving:Connect(cancelCharge)
	-- Alt-Tab pendant l'appui : la fin d'appui n'arrivera jamais.
	UserInputService.WindowFocusReleased:Connect(cancelCharge)
end

return ThrowController
