--!strict
-- Accueil des nouveaux joueurs (état reçu avec stats.throws == 0), sans texte obligatoire :
--  1. une flèche 3D qui flotte au-dessus du couloir de lancer, devant le spawn ;
--  2. une main dessinée en Frames (aucune image) qui mime « maintenir puis relâcher » au-dessus de la
--     jauge (en bas au centre) ou au-dessus du bouton tactile « Lancer » ; seul texte : un court indice ;
--  3. dès le premier Toast « landed » : tout disparaît. Ensuite, tant que le jardin est vide et le sac
--     non vide, le bouton « Sac » du HUD brille, jusqu'à la première plantation.
-- GuiService.ReducedMotionEnabled : flèche immobile, main figée en pose « appui », lueur fixe.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Store = require(script.Parent.Store)
local Hud = require(script.Parent.Hud)
local ToastBus = require(script.Parent.Parent.ToastBus)
local ThrowController = require(script.Parent.Parent.Controllers.ThrowController)

local Onboarding = {}

local ARROW_POSITION = Vector3.new(0, 1, 16) -- au-dessus du couloir (spawn en Z = -4, couloir vers +Z)
local ARROW_OFFSET_LOW = Vector3.new(0, 4, 0)
local ARROW_OFFSET_HIGH = Vector3.new(0, 5.5, 0)
local COACH_SIZE = Vector2.new(220, 150)
local DESKTOP_BOTTOM = 165 -- px au-dessus du bas de l'écran (la jauge est à 110)
local HOLD_TIME = 1.2 -- même durée que la jauge (0 → 1)
local SKIN = Color3.fromRGB(255, 220, 185)
local OUTLINE = Color3.fromRGB(40, 35, 30)

local player = Players.LocalPlayer
local started = false
local reducedMotion = false

local arrowAnchor: Part? = nil
local coachGui: ScreenGui? = nil
local coachFrame: Frame? = nil
local animToken = 0
local coachActive = false

local bagGlow: Frame? = nil
local bagGlowTween: Tween? = nil
local planted = false

local function readReducedMotion(): boolean
	local ok, value = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and value == true
end

local function isTouchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

local function outline(parent: Instance, thickness: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

local function block(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, radius: UDim?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	Theme.corner(f, radius or UDim.new(0, 8))
	f.Parent = parent
	return f
end

----------------------------------------------------------------------------------------------------
-- Flèche 3D

local function buildArrow()
	local anchor = Instance.new("Part")
	anchor.Name = "OnboardingArrow"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = ARROW_POSITION

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Arrow"
	billboard.Size = UDim2.fromScale(4, 5) -- en studs : garde sa taille dans le monde
	billboard.StudsOffset = ARROW_OFFSET_LOW
	billboard.LightInfluence = 0
	billboard.MaxDistance = 250
	billboard.Parent = anchor

	-- Flèche vers le bas : tige + chevron (deux barres à ±45°).
	local color = Theme.Colors.coin
	local shaft = block(billboard, "Shaft", UDim2.fromScale(0.36, 0), UDim2.fromScale(0.28, 0.6), color, UDim.new(0.3, 0))
	outline(shaft, 3)
	for _, side in { -1, 1 } do
		local bar = block(billboard, "Head", UDim2.fromScale(0.5, 0.62), UDim2.fromScale(0.62, 0.2), color, UDim.new(0.5, 0))
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5 + side * 0.17, 0.66)
		bar.Rotation = side * -45
		outline(bar, 3)
	end

	anchor.Parent = Workspace
	arrowAnchor = anchor

	if not reducedMotion then
		TweenService:Create(
			billboard,
			TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ StudsOffset = ARROW_OFFSET_HIGH }
		):Play()
	end
end

----------------------------------------------------------------------------------------------------
-- Main qui mime le geste (index tendu vers le bas, vers la jauge ou le bouton tactile)

type Coach = { hand: Frame, ripple: Frame, gaugeFill: Frame }
local coach: Coach? = nil

local function buildHand(parent: Instance): Frame
	local hand = Instance.new("Frame")
	hand.Name = "Hand"
	hand.BackgroundTransparency = 1
	hand.AnchorPoint = Vector2.new(0.5, 1)
	hand.Size = UDim2.fromOffset(70, 92)
	hand.Parent = parent

	local sleeve = block(hand, "Sleeve", UDim2.fromOffset(17, 0), UDim2.fromOffset(36, 14), Theme.Colors.secondary, UDim.new(0, 4))
	outline(sleeve)
	local palm = block(hand, "Palm", UDim2.fromOffset(13, 10), UDim2.fromOffset(44, 40), SKIN, UDim.new(0, 14))
	outline(palm)
	local thumb = block(hand, "Thumb", UDim2.fromOffset(4, 22), UDim2.fromOffset(12, 26), SKIN, UDim.new(0.5, 0))
	thumb.Rotation = 25
	outline(thumb)
	local curled = block(hand, "Fingers", UDim2.fromOffset(38, 42), UDim2.fromOffset(20, 16), SKIN, UDim.new(0, 7))
	outline(curled)
	local index = block(hand, "Index", UDim2.fromOffset(25, 40), UDim2.fromOffset(14, 50), SKIN, UDim.new(0.5, 0))
	outline(index)
	index.ZIndex = 2
	return hand
end

local function buildCoach()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Onboarding"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6 -- au-dessus de la jauge (5)

	local frame = Instance.new("Frame")
	frame.Name = "Coach"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromOffset(COACH_SIZE.X, COACH_SIZE.Y)
	frame.Parent = gui

	-- Même mise à l'échelle que le reste de l'interface (App).
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = frame
	local camera = Workspace.CurrentCamera
	if camera then
		uiScale.Scale = math.clamp(camera.ViewportSize.Y / Theme.REFERENCE_HEIGHT, Theme.MIN_SCALE, Theme.MAX_SCALE)
	end

	local hint = Theme.label({
		name = "Hint",
		text = Labels.Onboarding.hint,
		position = UDim2.fromOffset(0, 0),
		size = UDim2.new(1, 0, 0, 26),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	hint.TextStrokeTransparency = 0.2

	local gauge = block(frame, "MiniGauge", UDim2.new(0.5, -60, 0, 32), UDim2.fromOffset(120, 14), Color3.fromRGB(25, 30, 25), UDim.new(0.5, 0))
	gauge.BackgroundTransparency = 0.25
	local gaugeStroke = Instance.new("UIStroke")
	gaugeStroke.Color = Color3.new(1, 1, 1)
	gaugeStroke.Thickness = 2
	gaugeStroke.Parent = gauge
	local fill = block(gauge, "Fill", UDim2.new(), UDim2.fromScale(0, 1), Theme.Colors.income, UDim.new(0.5, 0))

	local ripple = Instance.new("Frame")
	ripple.Name = "Ripple"
	ripple.AnchorPoint = Vector2.new(0.5, 0.5)
	ripple.Position = UDim2.new(0.5, -3, 1, -4)
	ripple.Size = UDim2.fromOffset(24, 24)
	ripple.BackgroundTransparency = 1
	Theme.corner(ripple, UDim.new(0.5, 0))
	local rippleStroke = Instance.new("UIStroke")
	rippleStroke.Name = "Ring"
	rippleStroke.Color = Color3.new(1, 1, 1)
	rippleStroke.Thickness = 3
	rippleStroke.Transparency = 1
	rippleStroke.Parent = ripple
	ripple.Parent = frame

	local hand = buildHand(frame)
	hand.Position = UDim2.new(0.5, 0, 1, 0)

	gui.Parent = player:WaitForChild("PlayerGui")
	coachGui = gui
	coachFrame = frame
	coach = { hand = hand, ripple = ripple, gaugeFill = fill }
end

-- Place la main au-dessus du bouton tactile, sinon en bas au centre (au-dessus de la jauge).
local function placeCoach()
	local frame = coachFrame
	if not frame then
		return
	end
	local button = if isTouchOnly() then ThrowController.getTouchButton() else nil
	if button and button.AbsoluteSize.X > 0 then
		local layer = button:FindFirstAncestorOfClass("ScreenGui")
		local insetY = if layer and not layer.IgnoreGuiInset then GuiService:GetGuiInset().Y else 0
		local center = button.AbsolutePosition + button.AbsoluteSize / 2
		frame.Position = UDim2.fromOffset(center.X, center.Y + insetY - button.AbsoluteSize.Y / 2 - 4)
	else
		frame.Position = UDim2.new(0.5, 0, 1, -DESKTOP_BOTTOM)
	end
end

local function tween(instance: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local t = TweenService:Create(instance, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function setPressed(c: Coach, pressed: boolean, time: number)
	local y = if pressed then 8 else 0
	tween(c.hand, time, { Position = UDim2.new(0.5, 0, 1, y) })
end

local function animateCoach(token: number)
	local c = coach
	if not c then
		return
	end
	local ring = c.ripple:FindFirstChild("Ring") :: UIStroke
	while coachActive and animToken == token do
		placeCoach()
		-- Appui
		setPressed(c, true, 0.2)
		c.ripple.Size = UDim2.fromOffset(24, 24)
		ring.Transparency = 0.2
		tween(c.ripple, HOLD_TIME, { Size = UDim2.fromOffset(46, 46) })
		c.gaugeFill.Size = UDim2.fromScale(0, 1)
		tween(c.gaugeFill, HOLD_TIME, { Size = UDim2.fromScale(0.85, 1) }, Enum.EasingStyle.Linear)
		task.wait(HOLD_TIME)
		if not coachActive or animToken ~= token then
			break
		end
		-- Relâchement
		setPressed(c, false, 0.15)
		tween(ring, 0.3, { Transparency = 1 })
		task.wait(0.35)
		tween(c.gaugeFill, 0.2, { Size = UDim2.fromScale(0, 1) })
		task.wait(0.8)
	end
end

local function showCoach()
	buildArrow()
	buildCoach()
	coachActive = true
	animToken += 1
	if reducedMotion then
		-- Pose fixe : doigt appuyé, jauge presque pleine.
		placeCoach()
		local c = coach
		if c then
			c.hand.Position = UDim2.new(0.5, 0, 1, 8)
			c.gaugeFill.Size = UDim2.fromScale(0.85, 1)
		end
		-- Le bouton tactile peut apparaître après coup : on réaligne quelques fois.
		task.spawn(function()
			for _ = 1, 5 do
				task.wait(1)
				if not coachActive then
					return
				end
				placeCoach()
			end
		end)
	else
		task.spawn(animateCoach, animToken)
	end
end

local function hideCoach()
	if not coachActive then
		return
	end
	coachActive = false
	animToken += 1
	if arrowAnchor then
		arrowAnchor:Destroy()
		arrowAnchor = nil
	end
	if coachGui then
		coachGui:Destroy()
		coachGui = nil
		coachFrame = nil
		coach = nil
	end
end

----------------------------------------------------------------------------------------------------
-- Lueur du bouton « Sac » jusqu'à la première plantation

local function startBagGlow()
	if bagGlow then
		return
	end
	local button = Hud.bagButton()
	if not button then
		return
	end
	-- Cadre à part : un 2e UIStroke sur le bouton entrerait en conflit avec son contour.
	local glow = Instance.new("Frame")
	glow.Name = "OnboardingGlow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.new(1, 8, 1, 8)
	glow.BackgroundTransparency = 1
	glow.ZIndex = button.ZIndex + 1
	Theme.corner(glow, UDim.new(0, Theme.CORNER.Offset + 4))
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.coin
	stroke.Thickness = 4
	stroke.Transparency = 0
	stroke.Parent = glow
	glow.Parent = button
	bagGlow = glow
	if not reducedMotion then
		local t = TweenService:Create(
			stroke,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Thickness = 7, Transparency = 0.7 }
		)
		t:Play()
		bagGlowTween = t
	end
end

local function stopBagGlow()
	if bagGlowTween then
		bagGlowTween:Cancel()
		bagGlowTween = nil
	end
	if bagGlow then
		bagGlow:Destroy()
		bagGlow = nil
	end
end

local function refreshBagGlow(state: Store.State)
	if planted then
		return
	end
	if #state.garden > 0 then
		planted = true
		stopBagGlow()
		return
	end
	-- Pas pendant la démonstration du lancer : un seul repère à la fois.
	if not coachActive and #state.bag > 0 then
		startBagGlow()
	else
		stopBagGlow()
	end
end

----------------------------------------------------------------------------------------------------

function Onboarding.start()
	if started then
		return
	end
	started = true
	reducedMotion = readReducedMotion()

	local decided = false
	Store.subscribe(function(state: Store.State)
		if not decided then
			decided = true
			local stats = state.stats
			if typeof(stats) == "table" and stats.throws == 0 then
				showCoach()
			end
		elseif coachActive then
			-- Repli si le Toast « landed » s'est perdu : un état avec un lancer suffit.
			local stats = state.stats
			if typeof(stats) == "table" and type(stats.throws) == "number" and stats.throws > 0 then
				hideCoach()
			end
		end
		refreshBagGlow(state)
	end)

	ToastBus.subscribe("landed", function()
		hideCoach()
		local state = Store.get()
		if state then
			refreshBagGlow(state)
		end
	end)
end

return Onboarding
