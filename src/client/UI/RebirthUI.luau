--!strict
-- Panneau « Renaissance » : barre de progression vers le coût, ce que le joueur perd / garde / gagne, et le bouton
-- « Renaître » en deux temps (Renaître, puis « Oui, je renais » / « Annuler »). Le serveur re-vérifie le coût et
-- applique la renaissance (Remotes.Rebirth) ; il répond par le Toast { kind = "rebirth", n } : confettis et bandeau.
-- La confirmation se referme toute seule : fermeture du panneau, pièces insuffisantes, ou CONFIRM_TIMEOUT secondes.
-- État lu dans Store : coins, rebirths.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Logic.Format)
local Rebirth = require(Shared.Logic.Rebirth)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)
local Panels = require(script.Parent.Panels)
local Store = require(script.Parent.Store)
local Nudge = require(script.Parent.Nudge)
local Toasts = require(script.Parent.Toasts)
local RewardFx = require(script.Parent.RewardFx)
local ToastBus = require(script.Parent.Parent.ToastBus)

local RebirthUI = {}

local PANEL_ID = "rebirth"
local CONFIRM_TIMEOUT = 8
local CLICK_COOLDOWN = 2 -- comme le serveur (Rebirth.COOLDOWN)
local BAR_HEIGHT = 26

local panel: Panels.Panel
local countLabel: TextLabel
local barFill: Frame
local barLabel: TextLabel
local statusLabel: TextLabel
local mainButton: TextButton
local confirmFrame: Frame
local confirmTitle: TextLabel
local yesButton: TextButton
local noButton: TextButton
local confirming = false
local confirmToken = 0
local lastClick = -math.huge

local function mult(n: number): string
	return Format.number(n)
end

local function setConfirming(on: boolean)
	confirming = on
	confirmToken += 1
	confirmFrame.Visible = on
	mainButton.Visible = not on
	if on then
		local token = confirmToken
		task.delay(CONFIRM_TIMEOUT, function()
			if token == confirmToken and confirming then
				setConfirming(false)
			end
		end)
	end
end

local function render(state: Store.State)
	local n = state.rebirths
	local cost = Rebirth.cost(n)
	local can = Rebirth.canRebirth(state.coins, n)
	countLabel.Text = string.format(Labels.Rebirth.count, n)
	barFill.Size = UDim2.fromScale(math.clamp(state.coins / cost, 0, 1), 1)
	barLabel.Text = string.format(Labels.Rebirth.progress, Format.number(state.coins), Format.number(cost))
	statusLabel.Text = if can then Labels.Rebirth.ready else string.format(Labels.Rebirth.locked, Format.number(cost - state.coins))
	statusLabel.TextColor3 = if can then Theme.Colors.income else Theme.Colors.textDim
	Theme.setEnabled(mainButton, can)
	Nudge.mark(mainButton, can)
	if confirming and not can then
		setConfirming(false)
	end
	if confirming then
		-- Les gains annoncés dépendent de n : ils sont recalculés ci-dessous, la confirmation les montre aussi.
		confirmTitle.Text = Labels.Rebirth.confirmTitle
	end
end

local function textLine(parent: Instance, order: number, text: string, color: Color3?, size: number?, height: number?): TextLabel
	local label = Theme.label({
		name = "Line" .. order,
		text = text,
		size = UDim2.new(1, 0, 0, height or 24),
		textSize = size or 17,
		color = color,
		parent = parent,
	})
	label.TextWrapped = true
	label.TextTruncate = Enum.TextTruncate.None
	label.LayoutOrder = order
	return label
end

-- Les lignes « gains » suivent le nombre de renaissances : relues à chaque état.
local gainIncome: TextLabel
local gainStrength: TextLabel

local function renderGains(state: Store.State)
	local n = state.rebirths
	gainIncome.Text = string.format(Labels.Rebirth.gainIncome, mult(Rebirth.incomeMult(n)), mult(Rebirth.incomeMult(n + 1)))
	gainStrength.Text =
		string.format(Labels.Rebirth.gainStrength, mult(Rebirth.strengthMult(n)), mult(Rebirth.strengthMult(n + 1)))
end

function RebirthUI.build()
	panel = Panels.create(PANEL_ID, Labels.Rebirth.title)
	local content = panel.content

	countLabel = textLine(content, 1, "", Theme.Colors.coin, 22, 30)

	-- Barre de progression vers le coût.
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	bar.BackgroundColor3 = Theme.Colors.row
	bar.LayoutOrder = 2
	Theme.corner(bar, UDim.new(0, 10))
	Theme.stroke(bar, 2, 0.6)
	bar.Parent = content
	barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Theme.Rarity.mythic
	barFill.BorderSizePixel = 0
	Theme.corner(barFill, UDim.new(0, 10))
	barFill.Parent = bar
	barLabel = Theme.label({
		name = "Text",
		size = UDim2.fromScale(1, 1),
		textSize = 16,
		align = Enum.TextXAlignment.Center,
		parent = bar,
	})
	barLabel.ZIndex = 2

	statusLabel = textLine(content, 3, "", Theme.Colors.textDim, 17)

	textLine(content, 4, Labels.Rebirth.gainTitle, Theme.Colors.income, 19)
	gainIncome = textLine(content, 5, "", Theme.Colors.text, 17)
	gainStrength = textLine(content, 6, "", Theme.Colors.text, 17)
	textLine(content, 7, string.format(Labels.Rebirth.gainOther, Rebirth.SEASON_XP), Theme.Colors.text, 17, 40)
	textLine(content, 8, Labels.Rebirth.lostTitle, Theme.Colors.danger, 19)
	textLine(content, 9, Labels.Rebirth.lost, Theme.Colors.text, 17, 40)
	textLine(content, 10, Labels.Rebirth.keptTitle, Theme.Colors.secondary, 19)
	textLine(content, 11, Labels.Rebirth.kept, Theme.Colors.text, 17, 40)

	-- Zone de boutons : « Renaître » OU la confirmation, jamais les deux.
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, Theme.BUTTON_HEIGHT * 2 + 34)
	actions.LayoutOrder = 12
	actions.Parent = content

	mainButton = Theme.button({
		name = "Rebirth",
		text = Labels.Rebirth.button,
		color = Theme.Rarity.mythic,
		parent = actions,
	})
	Theme.onClick(mainButton, function()
		setConfirming(true)
	end)

	confirmFrame = Instance.new("Frame")
	confirmFrame.Name = "Confirm"
	confirmFrame.BackgroundTransparency = 1
	confirmFrame.Size = UDim2.fromScale(1, 1)
	confirmFrame.Visible = false
	confirmFrame.Parent = actions
	confirmTitle = Theme.label({
		name = "Title",
		text = Labels.Rebirth.confirmTitle,
		size = UDim2.new(1, 0, 0, 26),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		color = Theme.Colors.coin,
		parent = confirmFrame,
	})
	yesButton = Theme.button({
		name = "Yes",
		text = Labels.Rebirth.confirmYes,
		color = Theme.Rarity.mythic,
		parent = confirmFrame,
	})
	yesButton.Position = UDim2.fromOffset(0, 30)
	noButton = Theme.button({
		name = "No",
		text = Labels.Rebirth.confirmNo,
		color = Theme.Colors.panelLight,
		parent = confirmFrame,
	})
	noButton.Position = UDim2.fromOffset(0, 30 + Theme.BUTTON_HEIGHT + 4)
	Theme.onClick(yesButton, function()
		-- Le serveur re-vérifie le coût et limite à une renaissance par CLICK_COOLDOWN secondes.
		if os.clock() - lastClick < CLICK_COOLDOWN then
			return
		end
		lastClick = os.clock()
		setConfirming(false)
		Remotes.Rebirth:FireServer()
	end)
	Theme.onClick(noButton, function()
		setConfirming(false)
	end)

	Panels.onChanged(function(openId)
		if openId ~= PANEL_ID and confirming then
			setConfirming(false)
		end
	end)

	ToastBus.subscribe("rebirth", function(payload)
		local n = if type(payload.n) == "number" then payload.n else 0
		if n <= 0 then
			return
		end
		RewardFx.confetti(Theme.Rarity.mythic)
		Toasts.show(
			string.format(Labels.Rebirth.done, n, mult(Rebirth.incomeMult(n)), mult(Rebirth.strengthMult(n))),
			Theme.Rarity.mythic
		)
	end)

	Store.subscribe(function(state)
		render(state)
		renderGains(state)
	end)
end

return RebirthUI
