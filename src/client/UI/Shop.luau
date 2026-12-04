--!strict
-- Panneau Boutique : onglets Passes / Boosts / Pièces. Chaque carte : nom, effet, prix « R$ N » et bouton
-- Acheter (invite Roblox), « Possédé » pour un pass déjà acheté, « Bientôt » (grisé) tant que l'id vaut 0.
-- Prix affiché : celui de GetProductInfo quand l'id existe, sinon Config.Monetization.Prices.
-- Le pack de départ n'apparaît que si l'état serveur dit starterOffer (jamais acheté, < 3 jours).
-- Toast "purchase" (achat accordé par le serveur) → bandeau vert.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Season = require(Shared.Logic.Season)
local Throw = require(Shared.Logic.Throw)
local Wheel = require(Shared.Logic.Wheel)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local ToastBus = require(script.Parent.Parent.ToastBus)

local Shop = {}

local M = Config.Monetization
local L = Labels.Shop
local CARD_HEIGHT = 124
local ODDS_CARD_HEIGHT = 220 -- cartes à objet aléatoire : place pour la ligne « Probabilités »
local ODDS_HEIGHT = 78
local BUY_WIDTH = 190
local PROMPT_COOLDOWN = 0.5

local TABS = { "passes", "boosts", "coins" }
local ITEMS: { [string]: { string } } = {
	passes = { "seasonPass", "coins2x", "strength2x", "autoThrow", "slots6", "vip", "superLuck" },
	boosts = { "starter", "luck15", "boost3x", "wheelSpin", "instantGrow", "forceWeather", "mysterySeed", "mysteryTriple", "seasonSkip" },
	coins = { "coins25", "coins99", "coins299", "coins999" },
}

-- Objets aléatoires payants : probabilités affichées, carte masquée si PolicyService les restreint.
-- (luck15 / superLuck : même mécanisme que côté serveur ; vip et starter restent vendus mais sans leur part chance.)
local PAID_RANDOM = { wheelSpin = true, mysterySeed = true, mysteryTriple = true, luck15 = true, superLuck = true }
-- Cartes qui affichent leurs probabilités chiffrées (objets aléatoires + tout ce qui modifie la chance).
local SHOWS_ODDS = {
	wheelSpin = true,
	mysterySeed = true,
	mysteryTriple = true,
	luck15 = true,
	superLuck = true,
	vip = true,
	starter = true,
}
-- Avantages mixtes : leur part chance disparaît pour un joueur restreint.
local MIXED_LUCK = { vip = true, starter = true }

type Card = { frame: Frame, title: TextLabel, effect: TextLabel, price: TextLabel, button: TextButton, tab: string, odds: TextLabel? }

local panel: Panels.Panel
local tabButtons: { [string]: TextButton } = {}
local cards: { [string]: Card } = {}
local currentTab = "passes"
local tabChosen = false -- le joueur a choisi un onglet : on ne bascule plus tout seul sur Boosts
local prices: { [string]: number } = {}
local lastPrompt = -math.huge
-- Dans Studio, un achat sans id Roblox (0) est simulé par le serveur (remote StudioBuy).
local IS_STUDIO = RunService:IsStudio()

local function isPass(key: string): boolean
	return M.Passes[key] ~= nil
end

local function idOf(key: string): number
	return if isPass(key) then M.Passes[key] else M.Products[key]
end

-- 1199 → "1,199" (virgule des milliers).
local function robux(n: number): string
	local text = tostring(math.floor(n))
	text = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	return (string.gsub(text, "^,", ""))
end

local function priceOf(key: string): number
	return prices[key] or M.Prices[key] or 0
end

local function prompt(key: string)
	local id = idOf(key)
	local state = Store.get()
	if PAID_RANDOM[key] and (state == nil or state.paidRandomRestricted ~= false) then
		return -- le serveur refuse aussi : on n'ouvre même pas l'invite
	end
	if os.clock() - lastPrompt < PROMPT_COOLDOWN then
		return
	end
	if id == 0 then
		if IS_STUDIO then
			lastPrompt = os.clock()
			Remotes.StudioBuy:FireServer(key)
		end
		return
	end
	lastPrompt = os.clock()
	local player = Players.LocalPlayer
	local ok, err = pcall(function()
		if isPass(key) then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end)
	if not ok then
		warn(`[Shop] invite d'achat {key} : {err}`)
	end
end

-- Chance actuelle du joueur, calculée comme le serveur (Economy.luck), avec en option un bonus supposé acheté.
local function currentLuck(state: Store.State?, extra: { vip: boolean?, superLuck: boolean?, timed: boolean? }?): number
	local passes = if state then state.passes else {}
	local restricted = state == nil or state.paidRandomRestricted ~= false
	local timedUntil = if state and type(state.luckBoostUntil) == "number" then state.luckBoostUntil else 0
	local paidUntil = if state and type(state.paidLuckUntil) == "number" then state.paidLuckUntil else 0
	local now = Workspace:GetServerTimeNow()
	if extra and extra.timed then
		paidUntil = math.max(paidUntil, now + 1)
	end
	return Economy.luck({
		vip = passes.vip == true or (extra ~= nil and extra.vip == true),
		superLuck = passes.superLuck == true or (extra ~= nil and extra.superLuck == true),
		luckBoostUntil = timedUntil,
		paidLuckUntil = paidUntil,
	}, now, restricted)
end

local function rarityOddsText(luck: number): string
	local parts = {}
	for _, entry in Throw.displayOdds(luck) do
		table.insert(parts, `{Labels.Rarity[entry.id] or entry.id} {Format.percent(entry.percent)}`)
	end
	return table.concat(parts, " · ")
end

-- Ligne « Probabilités » d'une carte : roue = pourcentages de base ; graines mystère = chance ACTUELLE du joueur
-- x2 de l'achat ; boosts de chance = probabilités une fois l'objet appliqué à la chance actuelle.
local function oddsText(key: string, state: Store.State?): string
	local parts = {}
	if key == "wheelSpin" then
		for _, entry in Wheel.odds() do
			local name = Labels.Wheel.segments[entry.id].name
			table.insert(parts, `{name} {Format.percent(entry.percent)}`)
		end
		return string.format(L.odds, table.concat(parts, " · "))
	end
	if key == "mysterySeed" or key == "mysteryTriple" then
		return string.format(L.oddsMystery, rarityOddsText(currentLuck(state) * M.MYSTERY_LUCK_MULT)) .. L.oddsRounding
	end
	local extra = if key == "vip" then { vip = true } elseif key == "superLuck" then { superLuck = true } else { timed = true }
	return string.format(L.oddsBoost, rarityOddsText(currentLuck(state, extra))) .. L.oddsRounding
end

local function buildCard(key: string, tab: string, order: number): Card
	local frame = Panels.row(panel.content, if SHOWS_ODDS[key] then ODDS_CARD_HEIGHT else CARD_HEIGHT, order)
	frame.Name = "Card_" .. key
	Theme.padding(frame, 10)
	local item = L.items[key]
	local title = Theme.label({
		name = "Title",
		text = item.name,
		size = UDim2.new(1, 0, 0, 30),
		font = Theme.Font,
		textSize = 24,
		parent = frame,
	})
	local effect = Theme.label({
		name = "Effect",
		text = item.effect,
		position = UDim2.fromOffset(0, 32),
		size = UDim2.new(1, 0, 0, 22),
		textSize = 16,
		color = Theme.Colors.textDim,
		parent = frame,
	})
	local odds: TextLabel? = nil
	if SHOWS_ODDS[key] then
		odds = Theme.label({
			name = "Odds",
			text = oddsText(key, Store.get()),
			position = UDim2.fromOffset(0, 58),
			size = UDim2.new(1, 0, 0, ODDS_HEIGHT),
			textSize = 14,
			color = Theme.Colors.text,
			parent = frame,
		})
		local label = odds :: TextLabel
		label.TextWrapped = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextYAlignment = Enum.TextYAlignment.Top
	end
	local price = Theme.label({
		name = "Price",
		position = UDim2.new(0, 0, 1, -Theme.BUTTON_HEIGHT),
		size = UDim2.new(1, -(BUY_WIDTH + 8), 0, Theme.BUTTON_HEIGHT),
		font = Theme.Font,
		textSize = 24,
		color = Theme.Colors.coin,
		parent = frame,
	})
	local button = Theme.button({
		name = "Buy",
		text = L.buy,
		width = BUY_WIDTH,
		color = Theme.Colors.primary,
		parent = frame,
	})
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.fromScale(1, 1)
	Theme.onClick(button, function()
		prompt(key)
	end)
	if key == "starter" then
		-- Offre mise en avant : contour doré.
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.Colors.coin
		stroke.Thickness = 3
		stroke.Parent = frame
		title.Text = `{item.name} · {L.offerTag}`
		title.TextColor3 = Theme.Colors.coin
	end
	return { frame = frame, title = title, effect = effect, price = price, button = button, tab = tab, odds = odds }
end

-- Pousse instantanée : utile seulement si une plante du jardin n'est pas encore mûre.
local function anyGrowing(state: Store.State): boolean
	local now = Workspace:GetServerTimeNow()
	for _, plant in state.garden do
		if plant.readyAt > now then
			return true
		end
	end
	return false
end

local function renderCard(key: string, card: Card, state: Store.State)
	local id = idOf(key)
	local owned = isPass(key) and state.passes[key] == true
	card.price.Text = string.format(L.price, robux(priceOf(key)))

	local pack = M.CoinPacks[key]
	if pack then
		local coins = Economy.packCoins(pack.floor, pack.seconds, state.incomePerSecond)
		card.effect.Text = string.format(L.coinsAmount, Format.number(coins)) .. " · " .. L.items[key].effect
	elseif key == "luck15" then
		local now = if type(state.serverTime) == "number" then state.serverTime else os.time()
		local left = (if type(state.paidLuckUntil) == "number" then state.paidLuckUntil else 0) - now
		card.effect.Text = if left > 0
			then string.format(L.luckActive, Format.duration(left))
			else L.items[key].effect
	elseif key == "boost3x" then
		local now = if type(state.serverTime) == "number" then state.serverTime else os.time()
		local left = (if type(state.coinsBoostUntil) == "number" then state.coinsBoostUntil else 0) - now
		card.effect.Text = if left > 0
			then string.format(L.boost3xActive, Format.duration(left))
			else L.items[key].effect
	end

	local restricted = state.paidRandomRestricted ~= false
	if MIXED_LUCK[key] and restricted then
		-- Joueur restreint : la part chance du VIP / pack de départ n'est ni appliquée ni mentionnée.
		card.effect.Text = L.items[key].effectNoLuck or L.items[key].effect
	elseif MIXED_LUCK[key] then
		card.effect.Text = L.items[key].effect
	end
	if card.odds then
		card.odds.Visible = not (MIXED_LUCK[key] and restricted)
		card.odds.Text = oddsText(key, state)
	end

	if owned then
		card.button.Text = L.owned
		Theme.setEnabled(card.button, false)
	elseif id == 0 and not IS_STUDIO then
		card.button.Text = L.soon
		Theme.setEnabled(card.button, false)
	elseif key == "instantGrow" and not anyGrowing(state) then
		card.button.Text = Labels.Garden.nothingGrowing
		Theme.setEnabled(card.button, false)
	elseif key == "seasonSkip" and Season.tierOf(state.season.xp) >= Season.TIERS then
		card.button.Text = L.seasonMax
		Theme.setEnabled(card.button, false)
	else
		card.button.Text = if id == 0 then L.studioTest else L.buy
		Theme.setEnabled(card.button, true)
	end

	-- Flèche rouge : offre de départ, ou fiches Chance / Pièces x3 juste après un lancer Épique+.
	local purchasable = card.button:GetAttribute("Enabled") == true
	local hint = (key == "starter" and state.starterOffer == true)
		or ((key == "luck15" or key == "boost3x") and Nudge.boostHint(state))
	Nudge.mark(card.button, purchasable and hint)

	local visible = card.tab == currentTab
	if key == "starter" then
		visible = visible and state.starterOffer == true
	end
	if PAID_RANDOM[key] and state.paidRandomRestricted ~= false then
		visible = false -- restreint (ou politique pas encore connue) : jamais proposé
	end
	card.frame.Visible = visible
end

local function render(state: Store.State)
	if not tabChosen and state.starterOffer == true then
		currentTab = "boosts"
	end
	for _, tab in TABS do
		local button = tabButtons[tab]
		button.BackgroundColor3 = if tab == currentTab then Theme.Colors.primary else Theme.Colors.panelLight
	end
	for key, card in cards do
		renderCard(key, card, state)
	end
end

local function rerender()
	local state = Store.get()
	if state then
		render(state)
	end
end

-- Prix réels (pcall, une requête par id existant) ; repli sur la table de Config.
local function fetchPrices()
	for key in cards do
		local id = idOf(key)
		if id ~= 0 then
			task.spawn(function()
				local infoType = if isPass(key) then Enum.InfoType.GamePass else Enum.InfoType.Product
				local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
				if ok and typeof(info) == "table" and type(info.PriceInRobux) == "number" then
					prices[key] = info.PriceInRobux
					rerender()
				end
			end)
		end
	end
end

local function onPurchase(payload: { [string]: any })
	local key = payload.key
	if type(key) ~= "string" or L.items[key] == nil then
		return
	end
	local name = L.items[key].name
	local text: string
	if payload.pass == true then
		text = string.format(L.gotPass, name)
	elseif type(payload.plantIds) == "table" then
		local count = #payload.plantIds
		text = if type(payload.coins) == "number"
			then string.format(L.gotSeedsCoins, count, Format.number(payload.coins))
			else string.format(L.gotSeeds, count)
	elseif type(payload.spins) == "number" then
		text = Labels.Wheel.spinsLine:format(payload.spins)
	elseif type(payload.coinsBoostSeconds) == "number" then
		text = string.format(L.gotBoost3x, Format.duration(payload.coinsBoostSeconds))
	elseif type(payload.tiers) == "number" then
		text = string.format(L.gotSkip, payload.tiers, payload.tier or 0)
		if type(payload.coins) == "number" then
			text ..= string.format(L.gotSkipCoins, Format.number(payload.coins))
		end
	elseif type(payload.plantId) == "string" then
		local def = Config.Plants[payload.plantId]
		text = string.format(L.gotSeed, if def then def.name else payload.plantId)
	elseif type(payload.coins) == "number" then
		text = string.format(L.gotCoins, Format.number(payload.coins))
	elseif type(payload.luckSeconds) == "number" then
		text = string.format(L.gotLuck, Format.duration(payload.luckSeconds))
	elseif type(payload.plants) == "number" then
		text = string.format(L.gotGrow, payload.plants)
	elseif payload.weather ~= nil then
		text = L.gotWeather
	else
		text = name
	end
	Toasts.show(string.format(L.thanks, text), Theme.Colors.primary)
end

-- Prix affiché d'un produit (« 25 »), sans « R$ ».
function Shop.priceText(key: string): string
	return robux(priceOf(key))
end

-- L'achat est-il possible ici ? (id Roblox créé, ou mode Studio)
function Shop.canBuy(key: string): boolean
	return idOf(key) ~= 0 or IS_STUDIO
end

-- Invite d'achat (ou achat simulé dans Studio) : utilisée aussi par le panneau Pass.
function Shop.buy(key: string)
	prompt(key)
end

function Shop.build()
	panel = Panels.create("shop", L.title)

	local tabsRow = Instance.new("Frame")
	tabsRow.Name = "Tabs"
	tabsRow.BackgroundTransparency = 1
	tabsRow.Size = UDim2.new(1, 0, 0, Theme.BUTTON_HEIGHT)
	tabsRow.LayoutOrder = 0
	tabsRow.Parent = panel.content
	Theme.list(tabsRow, Enum.FillDirection.Horizontal, 6)
	for i, tab in TABS do
		local button = Theme.button({
			name = "Tab_" .. tab,
			text = L.tabs[tab],
			color = Theme.Colors.panelLight,
			textSize = 20,
			parent = tabsRow,
		})
		button.Size = UDim2.new(1 / #TABS, -4, 0, Theme.BUTTON_HEIGHT)
		button.LayoutOrder = i
		Theme.onClick(button, function()
			tabChosen = true
			currentTab = tab
			rerender()
		end)
		tabButtons[tab] = button
	end

	local order = 1
	for _, tab in TABS do
		for _, key in ITEMS[tab] do
			cards[key] = buildCard(key, tab, order)
			cards[key].frame.Visible = tab == currentTab and key ~= "starter"
			order += 1
		end
	end

	fetchPrices()
	ToastBus.subscribe("purchase", onPurchase)
	Store.subscribe(render)
end

return Shop
