--!strict
-- Roue de la chance : panneau avec une roue de 8 parts (dessinée en Frames : chaque part est un petit escalier de
-- rectangles arrondis tournés autour du centre), une aiguille en haut, la liste des probabilités et le bouton
-- « Tourner ». Le serveur tire la case (Toast "wheel" { index, segment, reward }) ; le client fait tourner la roue
-- (>= 4 tours, ralentissement Quint, ~3,5 s) pour que la case tirée s'arrête sous l'aiguille, avec un « tic » à chaque
-- case franchie, puis révélation et confettis (RewardFx).
-- Bouton : « Tourner (gratuit) » / « Tourner (n) » s'il reste un tour, sinon « Tour en plus (25 R$) » (même invite que
-- la boutique, y compris le mode Studio) ; l'achat est masqué si PolicyService restreint les objets aléatoires payants.
-- S'ouvre tout seul au premier Toast "new_biome" de la session, après la caméra du lancer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Wheel = require(Shared.Logic.Wheel)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local RewardFx = require(script.Parent.RewardFx)
local Shop = require(script.Parent.Shop)
local ToastBus = require(script.Parent.Parent.ToastBus)

local WheelUI = {}

local PANEL_ID = "wheel"
local DISC = 260 -- diamètre de la roue (unités virtuelles : le UIScale de l'App adapte à l'écran)
local RIM = 12 -- épaisseur de la jante dorée
local POINTER_H = 40
local STEP_GAP = 6 -- vide entre deux parts voisines
local SPIN_TURNS = 4 -- tours complets avant de s'arrêter (>= 3)
local SPIN_TIME = 3.5 -- durée de l'animation (le serveur accepte un nouveau tour après Config.Wheel.COOLDOWN = 3 s, donc dès l'arrêt de la roue)
local AFTER_LANDED_DELAY = 4.1 -- laisse la caméra du lancer revenir (3,6 s), comme DailyUI
local WAIT_RESULT_TIMEOUT = 6 -- sans réponse du serveur, le bouton se libère
local TICK_MIN_GAP = 0.04
local SEGMENT_ANGLE = 360 / Wheel.COUNT

-- Escalier de rectangles qui épouse la part : { rayon intérieur, rayon extérieur } (largeur = corde au rayon extérieur).
local STEPS = { { 22, 54 }, { 54, 92 }, { 92, 126 } }

local SEGMENT_COLORS: { [string]: Color3 } = {
	coins_small = Theme.Colors.primary,
	golden = Color3.fromRGB(255, 225, 110),
	luck = Theme.Colors.secondary,
	seed_legendary = Theme.Rarity.legendary,
	coins_big = Color3.fromRGB(40, 165, 150),
	seed_epic = Theme.Rarity.epic,
	boost3x = Color3.fromRGB(240, 120, 40),
	seed_mythic = Theme.Rarity.mythic,
}

local panel: Panels.Panel
local disc: Frame
local pointer: TextLabel
local spinButton: TextButton
local spinsLabel: TextLabel
local resultLabel: TextLabel
local tickSound: Sound
local segmentSteps: { { Frame } } = {}
local random = Random.new()

local busy = false -- tour demandé ou roue qui tourne : l'affichage des tours est figé jusqu'au résultat
local animating = false
local waitToken = 0
local autoOpened = false

local function colorOf(id: string): Color3
	return SEGMENT_COLORS[id] or Theme.Colors.coin
end

-- Tours -----------------------------------------------------------------------------------------------

local function spinsOf(state: Store.State): number
	return if type(state.wheelSpins) == "number" then state.wheelSpins else 0
end

local function render(state: Store.State)
	if busy then
		return
	end
	local spins = spinsOf(state)
	local L = Labels.Wheel
	spinsLabel.Text = string.format(L.spinsLine, spins)
	if spins > 0 then
		spinButton.Text = if state.wheelFree == true then L.spinFree else string.format(L.spinN, spins)
		Theme.setEnabled(spinButton, true)
	elseif state.paidRandomRestricted ~= false then
		-- Objets aléatoires payants restreints (ou politique pas encore connue) : aucun achat proposé.
		spinButton.Text = L.tomorrow
		Theme.setEnabled(spinButton, false)
	elseif not Shop.canBuy("wheelSpin") then
		spinButton.Text = L.soon
		Theme.setEnabled(spinButton, false)
	else
		spinButton.Text = string.format(L.buy, Shop.priceText("wheelSpin"))
		Theme.setEnabled(spinButton, true)
	end
	Nudge.mark(spinButton, spins > 0)
end

local function rerender()
	local state = Store.get()
	if state then
		render(state)
	end
end

local function releaseButton()
	busy = false
	animating = false
	rerender()
end

local function onSpinClicked()
	if busy then
		return
	end
	local state = Store.get()
	if not state then
		return
	end
	if spinsOf(state) > 0 then
		busy = true
		spinButton.Text = Labels.Wheel.spinning
		Theme.setEnabled(spinButton, false)
		Nudge.mark(spinButton, false)
		resultLabel.Text = ""
		waitToken += 1
		local token = waitToken
		Remotes.SpinWheel:FireServer()
		-- Réponse perdue ou tour refusé : on libère le bouton.
		task.delay(WAIT_RESULT_TIMEOUT, function()
			if token == waitToken and busy and not animating then
				releaseButton()
			end
		end)
	elseif state.paidRandomRestricted == false then
		Shop.buy("wheelSpin")
	end
end

-- Résultat --------------------------------------------------------------------------------------------

local function plantName(id: any): string
	local def = if type(id) == "string" then Config.Plants[id] else nil
	return if def then def.name else "Plante"
end

local function rewardText(reward: { [string]: any }): string
	local L = Labels.Wheel
	if type(reward.plantId) == "string" and reward.bagFull ~= true then
		return string.format(L.gotSeed, plantName(reward.plantId))
	elseif reward.bagFull == true and type(reward.coins) == "number" then
		return string.format(L.gotSeedCoins, Format.number(reward.coins))
	elseif type(reward.coins) == "number" then
		return string.format(L.gotCoins, Format.number(reward.coins))
	elseif type(reward.luckSeconds) == "number" then
		return string.format(L.gotLuck, Format.duration(reward.luckSeconds))
	elseif type(reward.coinsBoostSeconds) == "number" then
		return string.format(L.gotBoost3x, Format.duration(reward.coinsBoostSeconds))
	elseif reward.golden == true then
		return if type(reward.pending) == "number" and reward.pending > 1
			then string.format(L.gotGoldenMany, reward.pending)
			else L.gotGolden
	end
	return ""
end

-- Les parts de la case gagnante clignotent (plus claires puis normales).
local function flash(index: number)
	local steps = segmentSteps[index]
	local segment = Wheel.SEGMENTS[index]
	if steps == nil or segment == nil then
		return
	end
	local base = colorOf(segment.id)
	task.spawn(function()
		for n = 1, 6 do
			local color = if n % 2 == 1 then base:Lerp(Color3.new(1, 1, 1), 0.65) else base
			for _, step in steps do
				step.BackgroundColor3 = color
			end
			task.wait(0.14)
		end
		for _, step in steps do
			step.BackgroundColor3 = base
		end
	end)
end

local function finish(index: number, reward: { [string]: any }, animated: boolean)
	local segment = Wheel.SEGMENTS[index]
	local text = rewardText(reward)
	if text ~= "" then
		resultLabel.Text = string.format(Labels.Wheel.won, text)
		Toasts.show(string.format(Labels.Wheel.won, text), Theme.Colors.primary)
	end
	if animated then
		flash(index)
	end
	-- Fête : révélation plein écran pour une vraie graine (une seule à la fois, RewardFx fait la file), confettis toujours.
	RewardFx.confetti(colorOf(segment.id))
	if type(reward.plantId) == "string" and reward.bagFull ~= true then
		RewardFx.reveal(reward.plantId)
	end
	releaseButton()
end

-- Animation --------------------------------------------------------------------------------------------

local lastTickAt = 0

local function playTick()
	local now = os.clock()
	if now - lastTickAt < TICK_MIN_GAP then
		return
	end
	lastTickAt = now
	tickSound.TimePosition = 0
	tickSound:Play()
	-- L'aiguille est poussée par la dent puis revient.
	pointer.Rotation = -16
	TweenService:Create(pointer, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
end

-- Case sous l'aiguille (0..7) pour une rotation donnée de la roue (sens horaire, 0 = case 1 centrée en haut − 22,5°).
local function segmentUnderPointer(rotation: number): number
	return math.floor(((-rotation) % 360) / SEGMENT_ANGLE)
end

local function spinTo(index: number, reward: { [string]: any })
	animating = true
	busy = true
	local centerAngle = (index - 0.5) * SEGMENT_ANGLE
	-- Arrêt à un endroit quelconque de la part (jamais sur la frontière).
	local desired = -(centerAngle + random:NextNumber(-0.35, 0.35) * SEGMENT_ANGLE)
	local current = disc.Rotation % 360
	disc.Rotation = current
	local target = current + 360 * SPIN_TURNS + ((desired - current) % 360)

	local lastSegment = segmentUnderPointer(current)
	local connection = RunService.Heartbeat:Connect(function()
		local now = segmentUnderPointer(disc.Rotation)
		if now ~= lastSegment then
			lastSegment = now
			playTick()
		end
	end)
	local tween = TweenService:Create(
		disc,
		TweenInfo.new(SPIN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Rotation = target }
	)
	tween.Completed:Connect(function()
		connection:Disconnect()
		disc.Rotation = target % 360 -- même position visible, sans compteur qui grossit
		finish(index, reward, true)
	end)
	tween:Play()
end

local function onWheelToast(payload: { [string]: any })
	local index = payload.index
	local reward = payload.reward
	if type(index) ~= "number" or index < 1 or index > Wheel.COUNT or index % 1 ~= 0 then
		return
	end
	if typeof(reward) ~= "table" then
		reward = {}
	end
	waitToken += 1
	if Panels.isOpen(PANEL_ID) and not animating then
		spinTo(index, reward)
	else
		-- Panneau fermé entre-temps : pas d'animation, seulement le résultat.
		finish(index, reward, false)
	end
end

-- Nouveau biome -----------------------------------------------------------------------------------------

local function onNewBiome(payload: { [string]: any })
	local name: string? = nil
	for _, biome in Config.Biomes do
		if biome.id == payload.biome then
			name = biome.name
		end
	end
	if name == nil then
		return
	end
	Toasts.show(string.format(Labels.Wheel.newBiome, name), Theme.Rarity.epic)
	if autoOpened then
		return
	end
	autoOpened = true
	task.delay(AFTER_LANDED_DELAY, function()
		local state = Store.get()
		if state and spinsOf(state) > 0 and Panels.openId() == nil then
			Panels.open(PANEL_ID)
		end
	end)
end

-- Construction -----------------------------------------------------------------------------------------

local function buildSegment(parent: Instance, index: number)
	local segment = Wheel.SEGMENTS[index]
	local color = colorOf(segment.id)
	local half = math.tan(math.rad(SEGMENT_ANGLE / 2))

	-- Cadre plein format tourné autour du centre de la roue : les parts sont dessinées « vers le haut ».
	local holder = Instance.new("Frame")
	holder.Name = "Segment" .. index
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(DISC, DISC)
	holder.BackgroundTransparency = 1
	holder.Rotation = (index - 0.5) * SEGMENT_ANGLE
	holder.Parent = parent

	local steps: { Frame } = {}
	for _, band in STEPS do
		local inner, outer = band[1], band[2]
		local step = Instance.new("Frame")
		step.Name = "Step"
		step.AnchorPoint = Vector2.new(0.5, 1)
		step.Position = UDim2.fromOffset(DISC / 2, DISC / 2 - inner)
		step.Size = UDim2.fromOffset(math.max(8, 2 * outer * half - STEP_GAP), outer - inner)
		step.BackgroundColor3 = color
		step.BorderSizePixel = 0
		Theme.corner(step, UDim.new(0, 5))
		step.Parent = holder
		table.insert(steps, step)
	end
	segmentSteps[index] = steps

	-- Nom couché le long du rayon, de l'intérieur vers le bord.
	local label = Theme.label({
		name = "Name",
		text = Labels.Wheel.segments[segment.id].name,
		size = UDim2.fromOffset(86, 26),
		font = Theme.Font,
		textSize = 18,
		align = Enum.TextXAlignment.Center,
		parent = holder,
	})
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(DISC / 2, DISC / 2 - 84)
	label.Rotation = -90
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3
	label.ZIndex = 3
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 18
	limit.MinTextSize = 8
	limit.Parent = label
end

local function buildWheel(parent: Instance)
	local height = POINTER_H - 12 + DISC + 2 * RIM + 8
	local holder = Instance.new("Frame")
	holder.Name = "WheelHolder"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, height)
	holder.LayoutOrder = 2
	holder.Parent = parent

	-- Jante dorée (fixe) puis disque sombre (tourne).
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0)
	rim.Position = UDim2.new(0.5, 0, 0, POINTER_H - 12)
	rim.Size = UDim2.fromOffset(DISC + 2 * RIM, DISC + 2 * RIM)
	rim.BackgroundColor3 = Theme.Colors.coin
	Theme.corner(rim, UDim.new(0.5, 0))
	Theme.stroke(rim, 3, 0.2)
	rim.Parent = holder

	disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(DISC, DISC)
	disc.BackgroundColor3 = Color3.fromRGB(28, 30, 36)
	disc.BorderSizePixel = 0
	Theme.corner(disc, UDim.new(0.5, 0))
	disc.Parent = rim
	for i = 1, Wheel.COUNT do
		buildSegment(disc, i)
	end

	-- Moyeu central (fixe).
	local hub = Instance.new("Frame")
	hub.Name = "Hub"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromOffset(46, 46)
	hub.BackgroundColor3 = Theme.Colors.coin
	hub.ZIndex = 4
	Theme.corner(hub, UDim.new(0.5, 0))
	Theme.stroke(hub, 3, 0.2)
	hub.Parent = rim

	-- Aiguille rouge en haut, pointe vers le bas, sur la jante.
	pointer = Theme.label({
		name = "Pointer",
		text = "▼",
		size = UDim2.fromOffset(46, POINTER_H),
		font = Enum.Font.GothamBlack,
		textSize = 40,
		align = Enum.TextXAlignment.Center,
		color = Color3.fromRGB(235, 40, 40),
		parent = holder,
	})
	pointer.AnchorPoint = Vector2.new(0.5, 0)
	pointer.Position = UDim2.new(0.5, 0, 0, 0)
	pointer.TextStrokeColor3 = Color3.new(1, 1, 1)
	pointer.TextStrokeTransparency = 0
	pointer.ZIndex = 6
end

local function buildOdds(parent: Instance)
	local title = Theme.label({
		name = "OddsTitle",
		text = Labels.Wheel.oddsTitle,
		size = UDim2.new(1, 0, 0, 30),
		font = Theme.Font,
		textSize = 22,
		parent = parent,
	})
	title.LayoutOrder = 10
	for i, entry in Wheel.odds() do
		local row = Panels.row(parent, 36, 10 + i)
		row.Name = "Odds_" .. entry.id
		Theme.padding(row, 4)
		local dot = Theme.dot(colorOf(entry.id), 20, row)
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, 2, 0.5, 0)
		Theme.label({
			name = "Name",
			text = Labels.Wheel.segments[entry.id].desc,
			position = UDim2.fromOffset(32, 0),
			size = UDim2.new(1, -110, 1, 0),
			textSize = 16,
			parent = row,
		})
		local percent = Theme.label({
			name = "Percent",
			text = Format.percent(entry.percent),
			position = UDim2.new(1, -72, 0, 0),
			size = UDim2.fromOffset(72, 36),
			font = Theme.Font,
			textSize = 18,
			color = Theme.Colors.coin,
			align = Enum.TextXAlignment.Right,
			parent = row,
		})
		percent.TextTruncate = Enum.TextTruncate.None
	end
end

function WheelUI.build()
	panel = Panels.create(PANEL_ID, Labels.Wheel.title, Theme.BUTTON_HEIGHT)

	local hint = Theme.label({
		name = "Hint",
		text = Labels.Wheel.hint,
		size = UDim2.new(1, 0, 0, 44),
		textSize = 16,
		color = Theme.Colors.textDim,
		parent = panel.content,
	})
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	hint.LayoutOrder = 0

	spinsLabel = Theme.label({
		name = "Spins",
		size = UDim2.new(1, 0, 0, 28),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		color = Theme.Colors.coin,
		parent = panel.content,
	})
	spinsLabel.LayoutOrder = 1

	buildWheel(panel.content)

	resultLabel = Theme.label({
		name = "Result",
		size = UDim2.new(1, 0, 0, 30),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		color = Theme.Colors.income,
		parent = panel.content,
	})
	resultLabel.LayoutOrder = 3

	buildOdds(panel.content)

	tickSound = Instance.new("Sound")
	tickSound.Name = "Tick"
	tickSound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	tickSound.Volume = 0.35
	tickSound.PlaybackSpeed = 1.8
	tickSound.Parent = panel.frame

	spinButton = Theme.button({ name = "Spin", text = Labels.Wheel.spinFree, parent = panel.footer })
	Theme.onClick(spinButton, onSpinClicked)

	ToastBus.subscribe("wheel", onWheelToast)
	ToastBus.subscribe("new_biome", onNewBiome)
	ToastBus.subscribe("error", function(payload)
		-- Tour refusé par le serveur : on libère le bouton tout de suite.
		if payload.reason == "wheel_no_spin" and busy and not animating then
			releaseButton()
		end
	end)
	Store.subscribe(render)
end

return WheelUI
