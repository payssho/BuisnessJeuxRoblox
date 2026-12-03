--!strict
-- Entonnoir d'accueil (analytics) : étapes 1 à 5, chacune enregistrée une seule fois par joueur.
-- L'étape k n'est validée que si l'étape k-1 l'a été ; les anciens joueurs sont sortis de l'entonnoir.
-- Aucune API Roblox ici : l'appelant envoie l'événement quand une fonction renvoie true.

local Onboarding = {}

Onboarding.STEPS = {
	"Arrivée",
	"Premier lancer",
	"Première récolte",
	"Première plantation",
	"Première amélioration",
}
Onboarding.DONE = #Onboarding.STEPS

type ProfileLike = {
	onboarding: { step: number },
	stats: { throws: number },
	garden: { any },
	strengthLevel: number,
}

-- À la connexion. Nouveau joueur (aucun lancer, rien de planté, aucune amélioration) : passe à
-- l'étape 1 et renvoie true. Ancien joueur sans entonnoir (profil antérieur) : marqué terminé, false.
function Onboarding.arrive(profile: ProfileLike): boolean
	local state = profile.onboarding
	if state.step ~= 0 then
		return false
	end
	if profile.stats.throws > 0 or #profile.garden > 0 or profile.strengthLevel > 0 then
		state.step = Onboarding.DONE
		return false
	end
	state.step = 1
	return true
end

-- Valide l'étape `step` (2 à DONE) si c'est la suivante attendue. Renvoie true si elle vient d'être validée.
function Onboarding.advance(profile: ProfileLike, step: number): boolean
	if step < 2 or step > Onboarding.DONE then
		return false
	end
	local state = profile.onboarding
	if state.step ~= step - 1 then
		return false
	end
	state.step = step
	return true
end

return Onboarding
