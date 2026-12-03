--!strict
-- Fenêtre « Bon retour » : revenu hors-ligne crédité à la connexion (Toast kind = "welcomeBack").
-- Au-dessus des panneaux ; se ferme avec OK.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Logic.Format)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)

local WelcomeBack = {}

local SIZE = Vector2.new(440, 280)

local frame: Frame
local bodyLabel: TextLabel
local awayLabel: TextLabel

function WelcomeBack.show(coins: number, seconds: number)
	bodyLabel.Text = string.format(Labels.Welcome.body, Format.number(coins))
	awayLabel.Text = string.format(Labels.Welcome.away, Format.duration(seconds))
	frame.Visible = true
end

function WelcomeBack.build(parent: Instance)
	frame = Instance.new("Frame")
	frame.Name = "WelcomeBack"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	frame.BackgroundColor3 = Theme.Colors.panel
	frame.Active = true -- pas de lancer à travers la fenêtre
	frame.Visible = false
	frame.ZIndex = 30
	Theme.corner(frame)
	Theme.stroke(frame, 3, 0.2)
	Theme.padding(frame, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = SIZE
	limit.Parent = frame
	-- Rétrécit sur un écran étroit (téléphone en portrait).
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = SIZE.X / SIZE.Y
	ratio.Parent = frame

	Theme.label({
		name = "Title",
		text = Labels.Welcome.title,
		size = UDim2.new(1, 0, 0, 40),
		font = Theme.Font,
		textSize = 32,
		color = Theme.Colors.coin,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	bodyLabel = Theme.label({
		name = "Body",
		position = UDim2.fromOffset(0, 46),
		size = UDim2.new(1, 0, 0, 70),
		font = Theme.Font,
		textSize = 22,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})
	bodyLabel.TextWrapped = true
	bodyLabel.TextTruncate = Enum.TextTruncate.None
	awayLabel = Theme.label({
		name = "Away",
		position = UDim2.fromOffset(0, 118),
		size = UDim2.new(1, 0, 0, 24),
		textSize = 16,
		color = Theme.Colors.textDim,
		align = Enum.TextXAlignment.Center,
		parent = frame,
	})

	local ok = Theme.button({ name = "Ok", text = Labels.Welcome.ok, width = 160, parent = frame })
	ok.AnchorPoint = Vector2.new(0.5, 1)
	ok.Position = UDim2.fromScale(0.5, 1)
	Theme.onClick(ok, function()
		frame.Visible = false
	end)

	frame.Parent = parent

	Remotes.Toast.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or payload.kind ~= "welcomeBack" then
			return
		end
		if type(payload.coins) == "number" and type(payload.seconds) == "number" then
			WelcomeBack.show(payload.coins, payload.seconds)
		end
	end)
end

return WelcomeBack
