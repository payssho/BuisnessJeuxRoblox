--!strict
-- Reçus d'achat déjà accordés (idempotence de ProcessReceipt). Aucune API Roblox ici.
-- profile.receipts = { ids = { [purchaseId] = true }, order = { purchaseId... } } : on garde les MAX derniers (FIFO).

local Receipts = {}

Receipts.MAX = 200

type Store = { ids: { [string]: boolean }, order: { string } }

local function storeOf(profile: any): Store
	local r = profile.receipts
	if type(r) ~= "table" then
		r = {}
		profile.receipts = r
	end
	if type(r.ids) ~= "table" then
		r.ids = {}
	end
	if type(r.order) ~= "table" then
		r.order = {}
	end
	return r :: Store
end

function Receipts.alreadyGranted(profile: any, purchaseId: string): boolean
	local r = profile.receipts
	return type(r) == "table" and type(r.ids) == "table" and r.ids[purchaseId] == true
end

-- Note l'achat comme accordé ; les ids les plus anciens sortent au-delà de MAX.
function Receipts.mark(profile: any, purchaseId: string)
	local r = storeOf(profile)
	if r.ids[purchaseId] then
		return
	end
	r.ids[purchaseId] = true
	table.insert(r.order, purchaseId)
	while #r.order > Receipts.MAX do
		local oldest = table.remove(r.order, 1)
		if oldest ~= nil then
			r.ids[oldest] = nil
		end
	end
end

return Receipts
