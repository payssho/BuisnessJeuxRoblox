--!strict
-- HUD en haut à gauche : pièces, revenu/s, portée max, météo ; boutons Sac / Jardin / Améliorer,
-- puis Quêtes / Cadeau (Cadeau en doré quand le cadeau du jour est disponible).
-- Quand les pièces augmentent, un « +N » s'envole à côté du compteur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Logic.Format)
local Throw = require(Shared.Logic.Throw)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)

local Hud = {}

local WIDTH = 270
local ROW = 32
local MENU_GAP = 6
local POPUP_TIME = 1.2

local coinsLabel: TextLabel
local incomeLabel: TextLabel
local rangeLabel: TextLabel
local weatherLabel: TextLabel
local weatherDot: Frame
local bagButton: TextButton
local dailyButton: TextButton
local dailyReady = false
local menuButtons: { TextButton } = {}
local popupLayer: Frame
local lastCoins: number? = nil

local function statRow(parent: Instance, order: number, color: Color3, textColor: Color3?, textSize: number?): (Frame, TextLabel)
	local row = Instance.new("Frame")
	row.Name = "Stat" .. order
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, ROW)
	row.LayoutOrder = order
	row.Parent = parent
	local dot = Theme.dot(color, 18, row)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.new(0, 2, 0.5, 0)
	local label = Theme.label({
		position = UDim2.fromOffset(30, 0),
		size = UDim2.new(1, -30, 1, 0),
		font = Theme.Font,
		textSize = textSize or 20,
		color = textColor,
		parent = row,
	})
	return dot, label
end

local function popCoins(amount: number)
	local popup = Theme.label({
		name = "CoinPopup",
		text = "+" .. Format.number(amount),
		position = UDim2.fromOffset(0, 0),
		size = UDim2.fromOffset(120, ROW),
		font = Theme.Font,
		textSize = 24,
		color = Theme.Colors.coin,
		parent = popupLayer,
	})
	popup.TextStrokeTransparency = 0.2
	local tween = TweenService:Create(
		popup,
		TweenInfo.new(POPUP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(10, -28), TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tween.Completed:Connect(function()
		popup:Destroy()
	end)
	tween:Play()
end

local function renderWeather()
	local id = ReplicatedStorage:GetAttribute("Weather")
	local forcedBy = ReplicatedStorage:GetAttribute("WeatherForcedBy")
	local name = if type(id) == "string" then Labels.Weather[id] or id else "…"
	if type(forcedBy) == "string" and forcedBy ~= "" then
		name ..= ` (offert par {forcedBy})`
	end
	weatherLabel.Text = name
	weatherDot.BackgroundColor3 = if type(id) == "string" and Theme.Weather[id]
		then Theme.Weather[id]
		else Theme.Colors.disabled
end

local function refreshMenuColors()
	local openId = Panels.openId()
	for _, button in menuButtons do
		local active = button:GetAttribute("PanelId") == openId
		button.BackgroundColor3 = if active
			then Theme.Colors.primary
			elseif button == dailyButton and dailyReady then Theme.Colors.coin
			else Theme.Colors.panelLight
	end
end

local function render(state: Store.State)
	coinsLabel.Text = Format.number(state.coins)
	incomeLabel.Text = `+{Format.number(state.incomePerSecond)}/s`
	rangeLabel.Text = `Portée {Format.number(Throw.strengthAt(state.strengthLevel))} m`
	bagButton.Text = `Sac {#state.bag}`
	local status = state.dailyStatus
	dailyReady = typeof(status) == "table" and status.canClaim == true
	refreshMenuColors()
	if lastCoins ~= nil and state.coins > lastCoins then
		popCoins(state.coins - lastCoins)
	end
	lastCoins = state.coins
end

local function menuButton(parent: Instance, order: number, text: string, panelId: string, perRow: number?): TextButton
	local n = perRow or 3
	local button = Theme.button({
		name = "Menu_" .. panelId,
		text = text,
		width = (WIDTH - (n - 1) * MENU_GAP) / n,
		textSize = 20,
		color = Theme.Colors.panelLight,
		parent = parent,
	})
	button.LayoutOrder = order
	-- Texte réduit si besoin (« Améliorer » sur un petit bouton), jamais au-delà de 20.
	button.TextScaled = true
	local maxText = Instance.new("UITextSizeConstraint")
	maxText.MaxTextSize = 20
	maxText.Parent = button
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = button
	button:SetAttribute("PanelId", panelId)
	Theme.onClick(button, function()
		Panels.toggle(panelId)
	end)
	return button
end

function Hud.build(parent: Instance)
	local column = Instance.new("Frame")
	column.Name = "HudColumn"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(12, 10)
	column.Size = UDim2.fromOffset(WIDTH, 0)
	column.AutomaticSize = Enum.AutomaticSize.Y
	column.Parent = parent
	Theme.list(column, Enum.FillDirection.Vertical, 8)

	local stats = Instance.new("Frame")
	stats.Name = "Stats"
	stats.Size = UDim2.fromOffset(WIDTH, 4 * ROW + 2 * 8 + 3 * 2)
	stats.BackgroundColor3 = Theme.Colors.panel
	stats.BackgroundTransparency = 0.25
	stats.LayoutOrder = 1
	Theme.corner(stats)
	Theme.stroke(stats, 2, 0.5)
	Theme.padding(stats, 8)
	Theme.list(stats, Enum.FillDirection.Vertical, 2)
	stats.Parent = column

	local _, coins = statRow(stats, 1, Theme.Colors.coin, Theme.Colors.coin, 26)
	coinsLabel = coins
	coinsLabel.Text = "0"
	-- Calque des « +N » : à droite du nombre de pièces, hors du flux de la liste.
	popupLayer = Instance.new("Frame")
	popupLayer.Name = "Popups"
	popupLayer.BackgroundTransparency = 1
	popupLayer.Size = UDim2.fromScale(1, 1)
	popupLayer.Position = UDim2.fromOffset(150, 0)
	popupLayer.Parent = coins

	local _, income = statRow(stats, 2, Theme.Colors.income, Theme.Colors.income)
	incomeLabel = income
	incomeLabel.Text = "+0/s"
	local _, range = statRow(stats, 3, Theme.Colors.secondary)
	rangeLabel = range
	weatherDot, weatherLabel = statRow(stats, 4, Theme.Colors.disabled)

	local menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.BackgroundTransparency = 1
	menu.Size = UDim2.fromOffset(WIDTH, Theme.BUTTON_HEIGHT)
	menu.LayoutOrder = 2
	menu.Parent = column
	Theme.list(menu, Enum.FillDirection.Horizontal, MENU_GAP)

	local menu2 = Instance.new("Frame")
	menu2.Name = "Menu2"
	menu2.BackgroundTransparency = 1
	menu2.Size = UDim2.fromOffset(WIDTH, Theme.BUTTON_HEIGHT)
	menu2.LayoutOrder = 3
	menu2.Parent = column
	Theme.list(menu2, Enum.FillDirection.Horizontal, MENU_GAP)

	menuButtons = {
		menuButton(menu, 1, "Sac", "bag"),
		menuButton(menu, 2, "Jardin", "garden"),
		menuButton(menu, 3, "Améliorer", "upgrades"),
		menuButton(menu2, 1, Labels.Menu.quests, "quests", 2),
		menuButton(menu2, 2, Labels.Menu.daily, "daily", 2),
	}
	bagButton = menuButtons[1]
	dailyButton = menuButtons[5]

	-- Bouton du panneau ouvert mis en évidence.
	Panels.onChanged(function()
		refreshMenuColors()
	end)

	renderWeather()
	ReplicatedStorage:GetAttributeChangedSignal("Weather"):Connect(renderWeather)
	ReplicatedStorage:GetAttributeChangedSignal("WeatherForcedBy"):Connect(renderWeather)

	Store.subscribe(render)
end

return Hud
