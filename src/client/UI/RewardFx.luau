--!strict
-- Récompenses visuelles : pièces qui volent vers le compteur, « +N » géant, révélation Épique+,
-- confettis, petit tremblement de caméra. Tout vit dans un ScreenGui à part (« RewardFx », sans UIScale,
-- DisplayOrder 6 au-dessus du HUD, IgnoreGuiInset = false comme MainHud) : les positions en pixels
-- (AbsolutePosition) des deux écrans sont donc dans le même repère.
-- Règles : calques Active = false, jamais plus de 2,5 s (Debris), un seul effet plein écran à la fois
-- (file d'attente : révélation et gros confettis ; les confettis en trop sont abandonnés).
-- Les pièces qui volent sont déclenchées par le HUD (différence de pièces entre deux instantanés).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Format = require(Shared.Logic.Format)
local Rewards = require(Shared.Logic.Rewards)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Store = require(script.Parent.Store)
local Toasts = require(script.Parent.Toasts)
local ToastBus = require(script.Parent.Parent.ToastBus)

local RewardFx = {}

local MAX_LIFETIME = 2.4 -- tout calque disparaît avant 2,5 s
local MAX_QUEUE = 4
local MAX_COIN_FLIGHTS = 3
local PING_SOUND = "rbxasset://sounds/electronicpingshort.wav" -- déjà utilisé par Controllers/Effects
local SHAKE_TIME = 0.25
local SHAKE_SIZE = 0.35
local CONFETTI_COUNT = 40
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(120, 230, 120),
	Color3.fromRGB(255, 130, 220),
	Color3.fromRGB(255, 255, 255),
}
local RARITY_PITCH: { [string]: number } = { epic = 1.2, legendary = 1.4, mythic = 1.7 }

local gui: ScreenGui? = nil
local counterAnchor: GuiObject? = nil -- point d'arrivée des pièces (la pastille du compteur)
local counterText: GuiObject? = nil -- ce qui grossit à l'arrivée
local flights = 0

local function now(): number
	return os.clock()
end

local random = Random.new()

-- Conteneur d'un effet : plein écran, transparent, ne reçoit aucun clic ; détruit au plus tard après `life`.
local function newContainer(kind: string, life: number?, canvas: boolean?): GuiObject?
	local screen = gui
	if screen == nil then
		return nil
	end
	local frame: GuiObject = if canvas then Instance.new("CanvasGroup") else Instance.new("Frame")
	frame.Name = kind
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Active = false
	frame.Parent = screen
	Debris:AddItem(frame, math.min(life or MAX_LIFETIME, MAX_LIFETIME))
	return frame
end

local function playSound(parent: Instance, pitch: number, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = PING_SOUND
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.Parent = parent
	sound:Play()
end

-- File d'attente des effets plein écran ---------------------------------------------------------

type Job = { run: (done: () -> ()) -> (), priority: number, at: number }
local queue: { Job } = {}
local playing = false

local PRIORITY_CONFETTI = 1
local PRIORITY_HUGE = 2
local PRIORITY_REVEAL = 3
local STALE_CONFETTI = 2 -- un confetti en attente depuis plus de 2 s n'a plus de sens

local function pump()
	if playing then
		return
	end
	-- Confettis périmés abandonnés.
	for i = #queue, 1, -1 do
		if queue[i].priority == PRIORITY_CONFETTI and now() - queue[i].at > STALE_CONFETTI then
			table.remove(queue, i)
		end
	end
	local job = table.remove(queue, 1)
	if job == nil then
		return
	end
	playing = true
	local finished = false
	local function done()
		if finished then
			return
		end
		finished = true
		playing = false
		pump()
	end
	task.delay(MAX_LIFETIME + 0.1, done) -- filet de sécurité : la file ne reste jamais bloquée
	local ok = pcall(job.run, done)
	if not ok then
		done()
	end
end

-- Une seule file pour tout effet plein écran. La révélation passe devant le gros « +N », qui passe
-- devant les confettis ; au plus un confetti en attente (le plus récent remplace l'ancien).
local function enqueue(run: (done: () -> ()) -> (), priority: number)
	if priority == PRIORITY_CONFETTI then
		for i = #queue, 1, -1 do
			if queue[i].priority == PRIORITY_CONFETTI then
				table.remove(queue, i)
			end
		end
	elseif #queue >= MAX_QUEUE then
		return
	end
	local job: Job = { run = run, priority = priority, at = now() }
	local index = #queue + 1
	for i, other in queue do
		if other.priority < priority then
			index = i
			break
		end
	end
	table.insert(queue, index, job)
	pump()
end

-- Compteur qui grossit puis revient -------------------------------------------------------------

function RewardFx.bump(target: GuiObject)
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		local base = target:GetAttribute("BumpBase")
		if type(base) ~= "number" then
			base = target.TextSize
			target:SetAttribute("BumpBase", base)
		end
		local baseSize: number = base :: number
		target.TextSize = math.floor(baseSize * 1.3)
		TweenService:Create(target, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextSize = baseSize }):Play()
	else
		local found = target:FindFirstChild("BumpScale")
		local s: UIScale
		if found and found:IsA("UIScale") then
			s = found
		else
			s = Instance.new("UIScale")
			s.Name = "BumpScale"
			s.Parent = target
		end
		s.Scale = 1.3
		TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

-- Le HUD indique où les pièces arrivent (pastille) et ce qui « pulse » (nombre de pièces).
function RewardFx.setCoinTarget(anchor: GuiObject, pulse: GuiObject)
	counterAnchor = anchor
	counterText = pulse
end

-- Pièces qui volent ------------------------------------------------------------------------------

local function layerOrigin(container: GuiObject): Vector2
	return container.AbsolutePosition
end

-- fromScreen : point de départ dans le repère de AbsolutePosition (nil = centre de l'écran).
-- huge : affiche aussi un « +N » géant au centre.
function RewardFx.coins(amount: number, fromScreen: Vector2?, huge: boolean?)
	local anchor, pulse = counterAnchor, counterText
	if pulse then
		-- Même sans animation (trop de vols en cours) le compteur réagit.
		if flights >= MAX_COIN_FLIGHTS or anchor == nil then
			RewardFx.bump(pulse)
		end
	end
	if anchor == nil or flights >= MAX_COIN_FLIGHTS then
		return
	end
	local container = newContainer("CoinFlight", MAX_LIFETIME)
	if container == nil then
		return
	end
	flights += 1
	Debris:AddItem(container, MAX_LIFETIME)
	local origin0 = layerOrigin(container)
	local size = container.AbsoluteSize
	local start = (if fromScreen then fromScreen else origin0 + size / 2) - origin0
	local target = anchor.AbsolutePosition + anchor.AbsoluteSize / 2 - origin0

	local count = Rewards.iconCount(amount)
	local arrived = 0
	local released = false
	local function release()
		if not released then
			released = true
			flights -= 1
		end
	end
	task.delay(MAX_LIFETIME, release)

	playSound(container, 1.3, 0.35)
	for i = 1, count do
		local coin = Theme.dot(Theme.Colors.coin, 24, container)
		coin.AnchorPoint = Vector2.new(0.5, 0.5)
		coin.Position = UDim2.fromOffset(start.X, start.Y)
		coin.ZIndex = 5
		local angle = random:NextNumber(0, math.pi * 2)
		local radius = random:NextNumber(40, 110)
		local burst = start + Vector2.new(math.cos(angle), math.sin(angle)) * radius
		task.spawn(function()
			local out = TweenService:Create(
				coin,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Position = UDim2.fromOffset(burst.X, burst.Y) }
			)
			out:Play()
			task.wait(0.25 + (i - 1) * 0.03)
			if coin.Parent == nil then
				return
			end
			local fly = TweenService:Create(
				coin,
				TweenInfo.new(random:NextNumber(0.5, 0.7), Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(14, 14) }
			)
			fly:Play()
			task.wait(0.8) -- attente bornée (durée max du vol 0,7 s), jamais bloquée par un objet détruit
			coin:Destroy()
			arrived += 1
			if pulse and pulse.Parent then
				RewardFx.bump(pulse)
			end
			if arrived >= count then
				release()
			end
		end)
	end

	if huge == true then
		enqueue(function(done)
			local popup = newContainer("BigGain", 1.6)
			if popup == nil then
				done()
				return
			end
			local label = Theme.label({
				name = "BigGainText",
				text = "+" .. Format.number(amount),
				position = UDim2.fromScale(0.5, 0.4),
				size = UDim2.fromOffset(360, 80),
				font = Theme.Font,
				textSize = 64,
				color = Theme.Colors.coin,
				align = Enum.TextXAlignment.Center,
				parent = popup,
			})
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.TextScaled = true
			label.TextStrokeTransparency = 0
			label.Active = false
			local constraint = Instance.new("UITextSizeConstraint")
			constraint.MaxTextSize = 64
			constraint.Parent = label
			local scale = Instance.new("UIScale")
			scale.Scale = 0.3
			scale.Parent = label
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			task.delay(0.9, function()
				if label.Parent then
					TweenService:Create(
						label,
						TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{ Position = UDim2.fromScale(0.5, 0.3), TextTransparency = 1, TextStrokeTransparency = 1 }
					):Play()
				end
			end)
			task.delay(1.5, function()
				popup:Destroy()
				done()
			end)
		end, PRIORITY_HUGE)
	end
end

-- Confettis -------------------------------------------------------------------------------------

function RewardFx.confetti(color: Color3?)
	enqueue(function(done)
		local container = newContainer("Confetti", 2.2)
		if container == nil then
			done()
			return
		end
		for i = 1, CONFETTI_COUNT do
			local piece = Instance.new("Frame")
			piece.Name = "Piece"
			piece.Size = UDim2.fromOffset(random:NextInteger(7, 11), random:NextInteger(11, 16))
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			local x = random:NextNumber(0.02, 0.98)
			piece.Position = UDim2.fromScale(x, -0.05)
			piece.Rotation = random:NextNumber(0, 360)
			piece.BorderSizePixel = 0
			piece.Active = false
			piece.BackgroundColor3 = if color ~= nil and i % 3 == 0
				then color
				else CONFETTI_COLORS[random:NextInteger(1, #CONFETTI_COLORS)]
			piece.Parent = container
			local fall = random:NextNumber(1.2, 1.7)
			TweenService:Create(piece, TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, random:NextNumber(0, 0.3)), {
				Position = UDim2.fromScale(math.clamp(x + random:NextNumber(-0.1, 0.1), 0, 1), 1.08),
				Rotation = piece.Rotation + random:NextNumber(-540, 540),
			}):Play()
		end
		task.delay(2.0, function()
			container:Destroy()
			done()
		end)
	end, PRIORITY_CONFETTI)
end

-- Tremblement de caméra : minuscule, <= 0,3 s, jamais si la caméra est scriptée (suivi du lancer) ---

local shaking = false

local function shakeCamera()
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable or shaking then
		return
	end
	shaking = true
	local name = "RewardFxShake"
	local startedAt = now()
	local function stop()
		pcall(function()
			RunService:UnbindFromRenderStep(name)
		end)
		shaking = false
	end
	local ok = pcall(function()
		RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
			local cam = Workspace.CurrentCamera
			local t = (now() - startedAt) / SHAKE_TIME
			if cam == nil or cam.CameraType == Enum.CameraType.Scriptable or t >= 1 then
				stop()
				return
			end
			local amp = SHAKE_SIZE * (1 - t)
			cam.CFrame = cam.CFrame * CFrame.new(random:NextNumber(-amp, amp), random:NextNumber(-amp, amp), 0)
		end)
	end)
	if not ok then
		shaking = false
		return
	end
	task.delay(SHAKE_TIME + 0.1, stop) -- filet de sécurité
end

-- Révélation Épique+ ----------------------------------------------------------------------------

local function playReveal(plantId: string, mutations: { string }?, done: () -> ())
	local def = Config.Plants[plantId]
	if def == nil then
		done()
		return
	end
	local container = newContainer("Reveal", MAX_LIFETIME, true)
	if container == nil then
		done()
		return
	end
	local color = Theme.Rarity[def.rarity] or Theme.Colors.coin

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Active = false
	dim.Parent = container
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.55 }):Play()

	-- Rayons : 6 bandes qui se croisent au centre (12 rayons), l'ensemble tourne.
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(1100, 1100)
	rays.BackgroundTransparency = 1
	rays.Active = false
	rays.Parent = container
	for i = 0, 5 do
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, 26, 1, 0)
		ray.Rotation = i * 30
		ray.BackgroundColor3 = color
		ray.BackgroundTransparency = 0.55
		ray.BorderSizePixel = 0
		ray.Active = false
		ray.Parent = rays
	end
	TweenService:Create(rays, TweenInfo.new(2.2, Enum.EasingStyle.Linear), { Rotation = 120 }):Play()

	-- Bandeau centré.
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.5)
	banner.Size = UDim2.new(1, 0, 0, 12)
	banner.BackgroundColor3 = Theme.Colors.panel
	banner.BackgroundTransparency = 0.1
	banner.BorderSizePixel = 0
	banner.Active = false
	banner.ClipsDescendants = true
	banner.Parent = container
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 4
	stroke.Parent = banner
	TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 170) }):Play()

	local function line(name: string, text: string, y: number, h: number, textColor: Color3): TextLabel
		local label = Theme.label({
			name = name,
			text = text,
			position = UDim2.new(0, 8, 0, y),
			size = UDim2.new(1, -16, 0, h),
			font = Theme.Font,
			textSize = h,
			color = textColor,
			align = Enum.TextXAlignment.Center,
			parent = banner,
		})
		label.TextScaled = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		label.Active = false
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = h
		cap.Parent = label
		TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
		return label
	end
	line("Rarity", (Labels.Rarity[def.rarity] or def.rarity) .. " !", 12, 56, color)
	line("Name", def.name, 74, 46, Theme.Colors.text)
	local names = {}
	for _, id in mutations or {} do
		local m = Config.Mutations[id]
		if m then
			table.insert(names, m.name)
		end
	end
	if #names > 0 then
		line("Mutations", table.concat(names, " · "), 126, 30, Theme.Colors.coin)
	end

	local rank = Rewards.rarityRank(def.rarity, Config.Rarities)
	playSound(container, RARITY_PITCH[def.rarity] or 1.2, 0.7)
	task.delay(0.15, function()
		playSound(container, (RARITY_PITCH[def.rarity] or 1.2) * 1.25, 0.5)
	end)
	if rank >= Rewards.EPIC_RANK then
		shakeCamera()
	end

	-- Tout s'estompe puis le calque disparaît (< 2,5 s en tout).
	task.delay(1.8, function()
		if container.Parent then
			TweenService:Create(container :: CanvasGroup, TweenInfo.new(0.45), { GroupTransparency = 1 }):Play()
		end
	end)
	task.delay(2.3, function()
		container:Destroy()
		done()
	end)
end

function RewardFx.reveal(plantId: string, mutations: { string }?)
	enqueue(function(done)
		playReveal(plantId, mutations, done)
	end, PRIORITY_REVEAL)
end

-- Branchements ----------------------------------------------------------------------------------

local started = false

function RewardFx.build()
	if gui then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "RewardFx"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false -- comme MainHud : même repère pour AbsolutePosition
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 6 -- au-dessus du HUD (4) et de la jauge de lancer (5)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

function RewardFx.start()
	if started then
		return
	end
	started = true
	RewardFx.build()

	ToastBus.subscribe("landed", function(payload)
		local plantId = payload.plantId
		local def = if type(plantId) == "string" then Config.Plants[plantId] else nil
		if def == nil then
			return
		end
		local rank = Rewards.rarityRank(def.rarity, Config.Rarities)
		if rank < Rewards.EPIC_RANK then
			return
		end
		if Rewards.wantsReveal(rank, payload.auto == true) then
			RewardFx.reveal(plantId, if type(payload.mutations) == "table" then payload.mutations else nil)
		else
			-- Lancer auto : un simple bandeau, jamais de plein écran.
			Toasts.show(
				string.format("%s : %s !", Labels.Rarity[def.rarity] or def.rarity, def.name),
				Theme.Rarity[def.rarity]
			)
		end
	end)
	ToastBus.subscribe("purchase", function(payload)
		if payload.kind == "purchase" then
			RewardFx.confetti(Theme.Colors.coin)
		end
	end)
	ToastBus.subscribe("daily", function()
		RewardFx.confetti(Theme.Colors.coin)
	end)
	ToastBus.subscribe("season", function(payload)
		RewardFx.confetti(if payload.track == "premium" then Theme.Colors.coin else Theme.Colors.primary)
	end)

	-- Amélioration (force, cases) et quête réclamée : repérées par la différence entre deux instantanés.
	local prev: Store.State? = nil
	Store.subscribe(function(state)
		local before = prev
		prev = state
		if before == nil then
			return
		end
		if state.strengthLevel > before.strengthLevel or state.slots > before.slots then
			RewardFx.confetti(Theme.Colors.primary)
		end
		local oldQuests, newQuests = before.quests, state.quests
		if typeof(oldQuests) == "table" and typeof(newQuests) == "table" then
			for i, quest in newQuests do
				local old = oldQuests[i]
				if
					typeof(quest) == "table"
					and typeof(old) == "table"
					and quest.claimed == true
					and old.claimed ~= true
					and old.kind == quest.kind
					and old.target == quest.target
				then
					RewardFx.confetti(Theme.Colors.secondary)
					break
				end
			end
		end
	end)
end

return RewardFx
