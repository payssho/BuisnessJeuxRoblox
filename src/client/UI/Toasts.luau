--!strict
-- Bandeau d'erreur général (achats, plantation, quêtes, quotidien) en haut de l'écran ; Toasts.show(texte, couleur)
-- sert aussi aux bonnes nouvelles (codes, cadeau du jour).
-- bag_full est ignoré ici : ThrowController l'affiche déjà pendant un lancer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)
local Theme = require(script.Parent.Theme)
local Labels = require(script.Parent.Labels)

local Toasts = {}

-- Centré dans la zone à droite de la colonne du HUD (12 + 270 px) pour ne jamais la recouvrir.
local HUD_RIGHT = 282
local SHOW_TIME = 2
local FADE_TIME = 0.3

local banner: Frame
local label: TextLabel
local stroke: UIStroke
local showToken = 0

local function setTransparency(value: number)
	banner.BackgroundTransparency = 0.1 + 0.9 * value
	label.TextTransparency = value
	label.TextStrokeTransparency = 0.5 + 0.5 * value
	stroke.Transparency = 0.3 + 0.7 * value
end

-- color : fond du bandeau (rouge d'erreur par défaut ; ex. Theme.Colors.primary pour une bonne nouvelle).
function Toasts.show(text: string, color: Color3?)
	showToken += 1
	local token = showToken
	banner.BackgroundColor3 = color or Theme.Colors.toast
	label.Text = text
	banner.Visible = true
	setTransparency(0)
	task.delay(SHOW_TIME, function()
		if token ~= showToken then
			return
		end
		local value = Instance.new("NumberValue")
		value.Value = 0
		value.Changed:Connect(function(v)
			if token == showToken then
				setTransparency(v)
			end
		end)
		local tween = TweenService:Create(value, TweenInfo.new(FADE_TIME), { Value = 1 })
		tween.Completed:Connect(function()
			value:Destroy()
			if token == showToken then
				banner.Visible = false
			end
		end)
		tween:Play()
	end)
end

function Toasts.build(parent: Instance)
	banner = Instance.new("Frame")
	banner.Name = "ErrorBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, HUD_RIGHT / 2, 0, 10)
	banner.Size = UDim2.fromOffset(360, 52)
	banner.BackgroundColor3 = Theme.Colors.toast
	banner.Visible = false
	banner.ZIndex = 20
	Theme.corner(banner)
	stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.stroke
	stroke.Thickness = 2
	stroke.Parent = banner

	label = Theme.label({
		name = "Text",
		size = UDim2.fromScale(1, 1),
		font = Theme.Font,
		textSize = 24,
		align = Enum.TextXAlignment.Center,
		parent = banner,
	})
	banner.Parent = parent

	Remotes.Toast.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or payload.kind ~= "error" then
			return
		end
		local text = Labels.Error[payload.reason]
		if text then
			Toasts.show(text)
		end
	end)
end

return Toasts
