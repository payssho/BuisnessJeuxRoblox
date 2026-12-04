--!strict
-- HUD en haut à gauche : pièces, revenu/s, portée max, météo ; boutons Sac / Jardin / Améliorer,
-- puis Quêtes / Cadeau / Boutique, puis Pass / Roue (Pass Saison et roue de la chance, demi-largeur ; Cadeau en doré quand le cadeau du jour est disponible, Boutique
-- toujours dorée). Badge « VIP » sur le cadre des stats si le pass est possédé ; bouton « Auto : ON/OFF »
-- dans la rangée Pass / Roue, visible seulement avec le pass Lancer auto (état gardé par le serveur).
-- Une 4e rangée « Renaissance » (pleine largeur) apparaît quand le coût approche (Rebirth.visible) : à 667×375
-- (UIScale 0,75) le HUD fait alors 432 unités de haut, soit 324 px pour 339 disponibles sous la barre Roblox.
-- Quand les pièces augmentent, un « +N » s'envole à côté du compteur ; les vrais gains font voler des pièces
-- jusqu'au compteur (RewardFx). Flèches rouges sur les boutons quand une action utile est possible (Nudge).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Throw = require(Shared.Logic.Throw)
local Rebirth = require(Shared.Logic.Rebirth)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local RewardFx = require(script.Parent.RewardFx)
local Nudge = require(script.Parent.Nudge)
local Rewards = require(Shared.Logic.Rewards)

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
local shopButton: TextButton
local seasonButton: TextButton
local wheelButton: TextButton
local autoButton: TextButton
local rebirthButton: TextButton
local menu4: Frame
local vipBadge: Frame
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
			elseif button == shopButton then Theme.Colors.coin
			elseif button == seasonButton then Theme.Colors.secondary
			elseif button == wheelButton then Theme.Rarity.epic
			elseif button == rebirthButton then Theme.Rarity.mythic
			else Theme.Colors.panelLight
	end
end

local function render(state: Store.State)
	coinsLabel.Text = Format.number(state.coins)
	incomeLabel.Text = `+{Format.number(state.incomePerSecond)}/s`
	-- Même règle que ThrowService : le pass x2 Force double la portée.
	local rangeMult = (if state.passes.strength2x == true then 2 else 1) * Rebirth.strengthMult(state.rebirths)
	rangeLabel.Text = `Portée {Format.number(Throw.strengthAt(state.strengthLevel) * rangeMult)} m`
	bagButton.Text = `Sac {#state.bag}`
	local status = state.dailyStatus
	dailyReady = typeof(status) == "table" and status.canClaim == true
	refreshMenuColors()
	local passes = state.passes
	vipBadge.Visible = passes.vip == true
	autoButton.Visible = passes.autoThrow == true
	-- Rangée Renaissance : seulement quand le coût approche ou après une première renaissance (hauteur du HUD).
	menu4.Visible = Rebirth.visible(state.coins, state.rebirths)
	-- Rangée Pass / Roue : trois boutons avec « Auto », deux sans.
	local perRow = if autoButton.Visible then 3 else 2
	local rowWidth = UDim2.new(0, (WIDTH - (perRow - 1) * MENU_GAP) / perRow, 0, Theme.BUTTON_HEIGHT)
	seasonButton.Size = rowWidth
	wheelButton.Size = rowWidth
	local autoOn = state.autoThrowOn == true
	autoButton.Text = string.format(Labels.Shop.auto, if autoOn then Labels.Shop.on else Labels.Shop.off)
	autoButton.BackgroundColor3 = if autoOn then Theme.Colors.primary else Theme.Colors.panelLight
	if lastCoins ~= nil and state.coins > lastCoins then
		local gain = state.coins - lastCoins
		-- Revenu passif et petits gains : le « +N » discret ; vrais gains : pièces qui volent jusqu'au compteur.
		if Rewards.shouldFly(gain, lastCoins, state.incomePerSecond) then
			RewardFx.coins(gain, nil, Rewards.isHuge(gain, lastCoins, state.incomePerSecond))
		else
			popCoins(gain)
		end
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

-- Bouton « Sac » (l'accueil le fait briller jusqu'à la première plantation).
function Hud.bagButton(): TextButton?
	return bagButton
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

	local coinDot, coins = statRow(stats, 1, Theme.Colors.coin, Theme.Colors.coin, 26)
	coinsLabel = coins
	RewardFx.setCoinTarget(coinDot, coinsLabel)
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

	menu4 = Instance.new("Frame")
	menu4.Name = "Menu4"
	menu4.BackgroundTransparency = 1
	menu4.Size = UDim2.fromOffset(WIDTH, Theme.BUTTON_HEIGHT)
	menu4.LayoutOrder = 5
	menu4.Visible = false
	menu4.Parent = column

	local menu3 = Instance.new("Frame")
	menu3.Name = "Menu3"
	menu3.BackgroundTransparency = 1
	menu3.Size = UDim2.fromOffset(WIDTH, Theme.BUTTON_HEIGHT)
	menu3.LayoutOrder = 4
	menu3.Parent = column
	Theme.list(menu3, Enum.FillDirection.Horizontal, MENU_GAP)

	menuButtons = {
		menuButton(menu, 1, "Sac", "bag"),
		menuButton(menu, 2, "Jardin", "garden"),
		menuButton(menu, 3, "Améliorer", "upgrades"),
		menuButton(menu2, 1, Labels.Menu.quests, "quests"),
		menuButton(menu2, 2, Labels.Menu.daily, "daily"),
		menuButton(menu2, 3, Labels.Menu.shop, "shop"),
		menuButton(menu3, 1, Labels.Menu.season, "season", 3),
		menuButton(menu3, 2, Labels.Menu.wheel, "wheel", 3),
		menuButton(menu4, 1, Labels.Menu.rebirth, "rebirth", 1),
	}
	bagButton = menuButtons[1]
	dailyButton = menuButtons[5]
	shopButton = menuButtons[6]
	seasonButton = menuButtons[7]
	wheelButton = menuButtons[8]
	rebirthButton = menuButtons[9]
	-- Flèches rouges (clés de Nudges.compute).
	Nudge.attach(menuButtons[1], "bag")
	Nudge.attach(menuButtons[3], "upgrades")
	Nudge.attach(menuButtons[4], "quests")
	Nudge.attach(menuButtons[5], "daily")
	Nudge.attach(menuButtons[6], "shop")
	Nudge.attach(menuButtons[7], "season")
	Nudge.attach(wheelButton, "wheel")
	Nudge.attach(rebirthButton, "rebirth")
	shopButton.BackgroundColor3 = Theme.Colors.coin
	seasonButton.BackgroundColor3 = Theme.Colors.secondary
	wheelButton.BackgroundColor3 = Theme.Rarity.epic

	-- Lancer auto (pass) : bascule côté serveur, l'état revient dans le prochain instantané.
	autoButton = Theme.button({
		name = "AutoThrow",
		text = string.format(Labels.Shop.auto, Labels.Shop.off),
		width = (WIDTH - 2 * MENU_GAP) / 3,
		textSize = 20,
		color = Theme.Colors.panelLight,
		parent = menu3,
	})
	autoButton.TextScaled = true
	local autoMax = Instance.new("UITextSizeConstraint")
	autoMax.MaxTextSize = 20
	autoMax.Parent = autoButton
	autoButton.LayoutOrder = 3
	autoButton.Visible = false
	Theme.onClick(autoButton, function()
		Remotes.ToggleAuto:FireServer()
	end)

	-- Badge VIP à droite de la ligne des pièces (hors de la liste du cadre des stats).
	vipBadge = Instance.new("Frame")
	vipBadge.Name = "VipBadge"
	vipBadge.AnchorPoint = Vector2.new(1, 0.5)
	vipBadge.Position = UDim2.new(1, 0, 0.5, 0)
	vipBadge.Size = UDim2.fromOffset(56, 26)
	vipBadge.BackgroundColor3 = Theme.Colors.coin
	vipBadge.Visible = false
	vipBadge.ZIndex = 2
	Theme.corner(vipBadge, UDim.new(0, 8))
	Theme.stroke(vipBadge, 2, 0.3)
	vipBadge.Parent = coinsLabel.Parent
	local vipText = Theme.label({
		name = "Text",
		text = Labels.Shop.vip,
		size = UDim2.fromScale(1, 1),
		font = Theme.Font,
		textSize = 18,
		align = Enum.TextXAlignment.Center,
		color = Theme.Colors.panel,
		parent = vipBadge,
	})
	vipText.TextStrokeTransparency = 1
	vipText.ZIndex = 2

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
