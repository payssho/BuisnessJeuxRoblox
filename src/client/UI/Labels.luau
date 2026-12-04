--!strict
-- Textes anglais de l'interface (raretés, météo, messages d'erreur).

local Labels = {}

Labels.Rarity = {
	common = "Common",
	rare = "Rare",
	epic = "Epic",
	legendary = "Legendary",
	mythic = "Mythic",
} :: { [string]: string }

Labels.Weather = {
	sunny = "Sunny",
	rain = "Rain",
	snow = "Snow",
	storm = "Storm",
	aurora = "Aurora",
} :: { [string]: string }

-- Erreurs générales (hors lancer). bag_full est affiché par ThrowController.
Labels.Error = {
	garden_full = "Garden full",
	not_enough_coins = "Not enough coins",
	max_slots = "Max slots reached",
	server_full = "Too many plants on this server",
	no_item = "Nothing to plant",
	quest_not_ready = "Quest not done yet",
	quest_claimed = "Reward already claimed",
	daily_claimed = "Gift already claimed",
	bag_full_daily = "Bag full: coins instead",
	bag_full_auto = "Bag full: Auto Throw paused",
	season_bag_full = "Bag full: free a slot to claim",
	season_not_reached = "Tier not reached yet",
	season_claimed = "Reward already claimed",
	season_no_premium = "Premium track locked",
	season_bad_tier = "Invalid tier",
	season_bad_track = "Invalid track",
	wheel_no_spin = "No spins available",
	paid_random_restricted = "Purchase unavailable for your account",
	rebirth_not_ready = "Not enough coins to rebirth",
} :: { [string]: string }

-- Vente (sac) et retrait (jardin).
Labels.Garden = {
	sell = "Sell %s",
	uproot = "Remove",
	sold = "Sold: +%s coins",
	uprooted = "%s put back in your bag",
	replaced = "%s replaced, back in your bag",
	nothingGrowing = "Nothing growing",
}

-- Réponses à un code promo refusé.
Labels.Code = {
	unknown = "Unknown code",
	used = "Code already used",
	expired = "Code expired",
	cooldown = "Wait a moment",
} :: { [string]: string }

-- Intitulés des quêtes (n = objectif déjà mis en forme).
Labels.Quest = {
	throw = "Throw %s seeds",
	harvest = "Harvest %s plants",
	plantRare = "Plant %s rare plant or better",
	earn = "Earn %s coins",
} :: { [string]: string }

Labels.Menu = {
	quests = "Quests",
	daily = "Gift",
	shop = "Shop",
	season = "Pass",
	wheel = "Wheel",
	rebirth = "Rebirth",
}

-- Boutique : nom et effet de chaque pass / produit (clés de Config.Monetization).
Labels.Shop = {
	title = "Shop",
	tabs = { passes = "Passes", boosts = "Boosts", coins = "Coins" },
	buy = "Buy",
	owned = "Owned",
	soon = "Soon",
	studioTest = "Test (Studio)",
	price = "R$ %s",
	offerTag = "Starter Offer",
	luckActive = "Luck x2 active: %s left",
	coinsAmount = "+%s coins",
	auto = "Auto: %s",
	on = "ON",
	off = "OFF",
	vip = "VIP",
	items = {
		coins2x = { name = "2x Coins", effect = "Your plants earn twice as much, forever" },
		strength2x = { name = "2x Strength", effect = "Your throws go twice as far" },
		autoThrow = { name = "Auto Throw", effect = "An automatic throw every 2s (Auto button)" },
		slots6 = { name = "+6 Garden Slots", effect = "6 more garden slots (up to 30)" },
		vip = { name = "VIP", effect = "+20% rarity luck and a VIP badge", effectNoLuck = "VIP badge" },
		superLuck = { name = "Super Luck", effect = "Rarity luck x2, forever" },
		seasonPass = { name = "Season Pass", effect = "Premium track: more coins, rare seeds, guaranteed Golden, title" },
		starter = { name = "Starter Pack", effect = "Coins, an Epic seed and 30 min of Luck x2", effectNoLuck = "Coins and an Epic seed" },
		luck15 = { name = "15-min Luck Boost", effect = "Rarity luck x2 for 15 min (stackable)" },
		instantGrow = { name = "Instant Grow", effect = "All plants in your garden are ready right now" },
		forceWeather = { name = "Summon Storm", effect = "A storm for the whole server, with your name shown" },
		mysterySeed = { name = "Mystery Seed", effect = "A seed from your zone, rolled with Luck x2" },
		boost3x = { name = "3x Coins (10 min)", effect = "3x income for 10 min, stacks with 2x" },
		mysteryTriple = { name = "3 Mystery Seeds", effect = "Three seeds from your zone, rolled with Luck x2" },
		seasonSkip = { name = "Season Skip", effect = "+5 Season Pass tiers right now" },
		wheelSpin = { name = "Wheel Spin", effect = "One extra spin of the lucky wheel" },
		coins25 = { name = "Coin Pouch", effect = "At least 5 min of income" },
		coins99 = { name = "Coin Bag", effect = "At least 25 min of income" },
		coins299 = { name = "Coin Chest", effect = "At least 1h 30m of income" },
		coins999 = { name = "Coin Treasure", effect = "At least 6h of income" },
	} :: { [string]: { name: string, effect: string, effectNoLuck: string? } },
	-- Toast « purchase » (merci !).
	thanks = "Thanks! %s",
	gotPass = "Pass unlocked: %s",
	gotCoins = "+%s coins",
	gotSeed = "%s added to your bag",
	gotLuck = "Luck x2 for %s",
	gotGrow = "%d plant(s) ready",
	gotWeather = "Storm summoned!",
	gotSeeds = "%d seeds added to your bag",
	gotSeedsCoins = "%d seed(s) in your bag, +%s coins (bag full)",
	gotBoost3x = "3x Coins for %s",
	gotSkip = "+%d season tiers (tier %d)",
	gotSkipCoins = " · +%s coins for the missing tiers",
	boost3xActive = "3x Coins active: %s left",
	seasonMax = "Max tier",
	odds = "Odds: %s",
	oddsMystery = "Odds with your current Luck and this seed's x2: %s",
	oddsBoost = "Odds with this boost: %s",
	oddsRounding = " (rounded to 0.1%)",
}

-- Pass Saison.
Labels.Season = {
	title = "Season Pass",
	tier = "Tier %d",
	free = "Free",
	premium = "Premium",
	claim = "Claim",
	claimed = "Claimed",
	locked = "Locked",
	notReached = "Coming up",
	unlock = "Unlock (%s R$)",
	unlocked = "Premium track unlocked",
	lockedHint = "Unlock the premium track to claim its rewards",
	progress = "Tier %d / %d · %s / %s XP",
	maxed = "All tiers reached!",
	endsIn = "Season ends in %s",
	how = "XP: throw +%d, plant +%d, quest +%d",
	rewardCoins = "%s of income (min. %s)",
	rewardSeed = "%s seed",
	rewardLuck = "Luck x2 · %s",
	rewardGolden = "Next plant Golden",
	rewardTitle = "Title: %s",
	-- Toast à la réclamation.
	gotCoins = "+%s coins",
	gotSeed = "%s added to your bag",
	gotSeedCoins = "Bag full: +%s coins instead of the seed",
	gotLuck = "Luck x2 for %s",
	gotGolden = "Your next plant will be Golden!",
	gotGoldenMany = "Your next %d plants will be Golden!",
	gotTitle = "Title \"%s\" shown on your plot",
}

-- Renaissance : panneau et confirmation en deux temps.
Labels.Rebirth = {
	title = "Rebirth",
	count = "Rebirths done: %d",
	progress = "%s / %s coins",
	ready = "You can rebirth!",
	lostTitle = "You lose",
	lost = "Coins, Strength level, garden slots, garden and bag",
	keptTitle = "You keep",
	kept = "Passes, Season Pass, wheel, quests, daily gift, record",
	gainTitle = "You gain forever",
	gainIncome = "Income: x%s  ->  x%s",
	gainStrength = "Strength: x%s  ->  x%s",
	gainOther = "+1 wheel spin, +%d season XP, title on your plot",
	button = "Rebirth",
	locked = "%s more coins needed",
	confirmTitle = "Sure you want to rebirth?",
	confirmYes = "Yes, rebirth",
	confirmNo = "Cancel",
	done = "Rebirth %d! Income x%s, Strength x%s",
} :: { [string]: string }

-- Roue de la chance. segments : nom court (sur la roue) et description (liste des probabilités).
Labels.Wheel = {
	title = "Lucky Wheel",
	hint = "1 free spin a day, plus 1 for every new biome you reach!",
	spinFree = "Spin (free)",
	spinN = "Spin (%d)",
	buy = "Extra spin (%s R$)",
	soon = "Extra spin: soon",
	tomorrow = "Come back tomorrow for a free spin",
	unavailable = "Purchase unavailable",
	spinning = "Spinning…",
	spinsLine = "Spins available: %d",
	oddsTitle = "Odds",
	newBiome = "New biome: %s! A free wheel spin",
	won = "You won: %s",
	gotCoins = "+%s coins",
	gotSeed = "%s added to your bag",
	gotSeedCoins = "Bag full: +%s coins instead of the seed",
	gotLuck = "Luck x2 for %s",
	gotBoost3x = "3x Coins for %s",
	gotGolden = "Your next plant will be Golden!",
	gotGoldenMany = "Your next %d plants will be Golden!",
	segments = {
		coins_small = { name = "Coins", desc = "Coins (2 min of income)" },
		luck = { name = "Luck x2", desc = "Luck x2 · 15 min" },
		coins_big = { name = "Jackpot", desc = "Coins (10 min of income)" },
		boost3x = { name = "3x Coins", desc = "3x Coins · 10 min" },
		seed_epic = { name = "Epic", desc = "Epic seed" },
		golden = { name = "Golden", desc = "Next plant Golden" },
		seed_legendary = { name = "Legendary", desc = "Legendary seed" },
		seed_mythic = { name = "Mythic", desc = "Mythic seed" },
	} :: { [string]: { name: string, desc: string } },
}

Labels.Daily = {
	title = "Daily Gift",
	day = "Day %d",
	legendary = "Legendary seed",
	claim = "Claim",
	claimed = "Come back tomorrow!",
	today = "Today",
	done = "Claimed",
	hint = "Come back every day: day 7 gives a Legendary seed!",
	rewardCoins = "Day %d: +%s coins",
	rewardPlant = "Day %d: %s!",
}

Labels.Quests = {
	title = "Daily Quests",
	claim = "Claim",
	claimed = "Claimed",
	inProgress = "In progress",
	reward = "Reward: %s coins",
	codePlaceholder = "Gift code",
	codeButton = "Redeem",
	codeOk = "Code accepted: +%s coins",
	empty = "Quests are coming…",
}

-- Accueil : seul texte, facultatif (la main mime le geste).
Labels.Onboarding = {
	hint = "Hold, then release",
}

Labels.Welcome = {
	title = "Welcome back!",
	body = "While you were away, your plants made %s coins",
	away = "Away for %s (max 8h counted)",
	ok = "OK",
}

return Labels
