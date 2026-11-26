local fishingSessions = {}
local craftingSessions = {}

local function nearFishingSpot(player)
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return false
	end
	for _, spot in ipairs(RPG_CONFIG.activities.fishing.spots) do
		if distanceFromPoint(player, spot.position) <= RPG_CONFIG.activities.fishing.nearbyDistance then
			return true
		end
	end
	return false
end

local function nearCraftingStation(player, recipe)
	if recipe and recipe.station == "kitchen" then
		local kitchen = RPG_CONFIG.activities.crafting.kitchenStation
		return kitchen and getElementInterior(player) == 0 and getElementDimension(player) == 0
			and distanceFromPoint(player, kitchen.position) <= RPG_CONFIG.activities.crafting.nearbyDistance or false
	end
	local station = RPG_CONFIG.activities.crafting.station
	return getElementInterior(player) == 0
		and getElementDimension(player) == 0
		and distanceFromPoint(player, station.position) <= RPG_CONFIG.activities.crafting.nearbyDistance
end

function sendActivitiesData(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	async(function()
		awaitQuery("INSERT IGNORE INTO account_activities (account_id) VALUES (?)", account.id)
		local rows = awaitQuery(
			[[SELECT daily_streak, fishing_skill,
				(last_daily_claim IS NULL OR last_daily_claim < CURRENT_DATE) AS daily_ready
				FROM account_activities WHERE account_id=?]],
			account.id
		)
		if not isElement(player) or not rows or not rows[1] then
			return
		end
		triggerClientEvent(player, "rpg:activitiesData", resourceRoot, {
			dailyReady = tonumber(rows[1].daily_ready) == 1,
			dailyStreak = tonumber(rows[1].daily_streak) or 0,
			fishingSkill = tonumber(rows[1].fishing_skill) or 0,
			fishCount = tonumber(account.inventory.fish) or 0,
			rareFishCount = tonumber(account.inventory.rare_fish) or 0,
		})
	end)
end

local function claimDailyReward(player, account)
	async(function()
		awaitQuery("INSERT IGNORE INTO account_activities (account_id) VALUES (?)", account.id)
		local _, affected = awaitQuery(
			[[UPDATE account_activities
				SET daily_streak=IF(last_daily_claim=CURRENT_DATE - INTERVAL 1 DAY, daily_streak+1, 1),
					last_daily_claim=CURRENT_DATE
				WHERE account_id=? AND (last_daily_claim IS NULL OR last_daily_claim < CURRENT_DATE)]],
			account.id
		)
		if (tonumber(affected) or 0) < 1 then
			notifyPlayer(player, "Dzisiejsza nagroda została już odebrana.", "error")
			sendActivitiesData(player)
			return
		end

		local rows = awaitQuery(
			"SELECT daily_streak FROM account_activities WHERE account_id=?",
			account.id
		)
		local streak = tonumber(rows and rows[1] and rows[1].daily_streak) or 1
		local multiplier = math.min(streak, RPG_CONFIG.activities.dailyReward.streakCap)
		local reward = math.floor(RPG_CONFIG.activities.dailyReward.baseReward * multiplier
			* getPlayerSkillRewardMultiplier(player, "daily_reward"))
		giveMoneyToPlayer(player, reward, "codzienna nagroda")
		grantPlayerSkillExperience(player, "daily_reward", 15)
		trackAchievementProgress(player, "daily_reward", 1)
		notifyPlayer(
			player,
			("Odebrano %d,%02d zł. Seria logowań: %d dni."):format(
				math.floor(reward / 100),
				reward % 100,
				streak
			),
			"success"
		)
		sendActivitiesData(player)
	end)
end

local function finishFishing(player)
	fishingSessions[player] = nil
	if not isPlayerLoggedIn(player) then
		return
	end
	if getPedOccupiedVehicle(player) or not nearFishingSpot(player) then
		notifyPlayer(player, "Łowienie przerwane. Wróć na molo i pozostań na miejscu.", "error")
		return
	end

	local account = getAccountForPlayer(player)
	local skill = 0
	async(function()
		local rows = awaitQuery(
			"SELECT fishing_skill FROM account_activities WHERE account_id=?",
			account.id
		)
		local legacySkill = tonumber(rows and rows[1] and rows[1].fishing_skill) or 0
		local skillProgress = account.skillProgress and account.skillProgress.fishing
		skill = math.max(legacySkill, math.floor((skillProgress and skillProgress.experience or 0) / 10))
		local fishing = RPG_CONFIG.activities.fishing
		local rareChance = math.min(
			fishing.rareChanceMaximumPercent,
			fishing.rareBaseChancePercent + math.floor(skill / fishing.rareChancePerSkill)
		)
		local item = math.random(fishing.randomRange) <= rareChance and "rare_fish" or "fish"
		giveItemToPlayer(player, item, 1)
		grantPlayerSkillExperience(player, "fishing", 10)
		if recordWorkJobProgress then recordWorkJobProgress(player, "angler", 1) end
		trackAchievementProgress(player, "fish", 1)
		if item == "rare_fish" then
			trackAchievementProgress(player, "rare_fish", 1)
		end
		awaitQuery(
			"UPDATE account_activities SET fishing_skill=LEAST(fishing_skill+1, ?) WHERE account_id=?",
			fishing.maximumSkill,
			account.id
		)
		notifyPlayer(
			player,
			item == "rare_fish" and "Złowiono rzadką rybę!" or "Złowiono rybę.",
			"success"
		)
		sendActivitiesData(player)
	end)
end

local function startFishing(player, account)
	if not nearFishingSpot(player) then
		notifyPlayer(player, "Podejdź do oznaczonego łowiska.", "error")
		return
	end
	if getPedOccupiedVehicle(player) then
		notifyPlayer(player, "Wysiądź z pojazdu, aby rozpocząć łowienie.", "error")
		return
	end
	if (tonumber(account.inventory.fishing_rod) or 0) < 1 then
		notifyPlayer(player, "Najpierw zdobądź wędkę w rzemiośle.", "error")
		return
	end
	if fishingSessions[player] then
		notifyPlayer(player, "Już łowisz.", "error")
		return
	end

	fishingSessions[player] = setTimer(finishFishing, RPG_CONFIG.activities.fishing.durationMs, 1, player)
	notifyPlayer(player, "Zarzuciłeś wędkę. Poczekaj chwilę przy brzegu.")
end

local function craftItem(player, account, itemName)
	local recipe = RPG_CONFIG.activities.crafting.recipes[tostring(itemName or "")]
	if not recipe or craftingSessions[player] then
		return
	end
	if not nearCraftingStation(player, recipe) then
		if recipe.station == "kitchen" then
			notifyPlayer(player, "Podejdz do kuchni gospodarstwa, aby przygotowac ten posilek.", "error")
			return
		end
		notifyPlayer(player, "Wytwarzanie jest dostępne przy warsztacie rzemieślniczym.", "error")
		return
	end
	for ingredient, amount in pairs(recipe.requires) do
		if (tonumber(account.inventory[ingredient]) or 0) < amount then
			notifyPlayer(player, "Brakuje składników do wytworzenia: " .. recipe.label .. ".", "error")
			return
		end
	end

	craftingSessions[player] = true
	async(function()
		local names = {}
		local subtractCase = {}
		local sufficientChecks = {}
		local subtractParams = {}
		local checkParams = {}
		for ingredient, amount in pairs(recipe.requires) do
			names[#names + 1] = ingredient
			subtractCase[#subtractCase + 1] = "WHEN ? THEN ?"
			subtractParams[#subtractParams + 1] = ingredient
			subtractParams[#subtractParams + 1] = amount
			sufficientChecks[#sufficientChecks + 1] = "(item_name=? AND amount>=?)"
			checkParams[#checkParams + 1] = ingredient
			checkParams[#checkParams + 1] = amount
		end
		local nameSlots = {}
		for _ = 1, #names do
			nameSlots[#nameSlots + 1] = "?"
		end
		local sql = ([=[UPDATE inventory_items
			SET amount=amount-CASE item_name %s ELSE 0 END
			WHERE account_id=? AND item_name IN (%s)
			AND account_id IN (
				SELECT account_id FROM (
					SELECT account_id FROM inventory_items
					WHERE account_id=? AND (%s)
					GROUP BY account_id HAVING COUNT(*)=?
				) AS sufficient_materials
			)]=]):format(
			table.concat(subtractCase, " "),
			table.concat(nameSlots, ","),
			table.concat(sufficientChecks, " OR ")
		)
		local params = {}
		for _, value in ipairs(subtractParams) do
			params[#params + 1] = value
		end
		params[#params + 1] = account.id
		for _, name in ipairs(names) do
			params[#params + 1] = name
		end
		params[#params + 1] = account.id
		for _, value in ipairs(checkParams) do
			params[#params + 1] = value
		end
		params[#params + 1] = #names
		local _, affected = awaitQuery(sql, unpack(params))
		if (tonumber(affected) or 0) ~= #names then
			craftingSessions[player] = nil
			notifyPlayer(player, "Składniki zmieniły się. Odśwież ekwipunek i spróbuj ponownie.", "error")
			return
		end
		awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND amount=0", account.id)
		local skillKey = tostring(recipe.skill or "crafting")
		local craftingSkill = getPlayerSkillLevel(player, skillKey)
		local bonusChance = math.min(50, math.max(0, craftingSkill - 1) * 2)
		local outputAmount = recipe.amount + (bonusChance > 0 and math.random(100) <= bonusChance and 1 or 0)
		local outputResult = awaitQuery(
			[[INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?)
				ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]],
			account.id,
			itemName,
			outputAmount
		)
		if outputResult == false then
			for ingredient, amount in pairs(recipe.requires) do
				awaitQuery(
					[[INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?)
						ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]],
					account.id,
					ingredient,
					amount
				)
			end
			craftingSessions[player] = nil
			notifyPlayer(player, "Nie udało się zapisać wytworzonego przedmiotu. Składniki zwrócono.", "error")
			return
		end
		for ingredient, amount in pairs(recipe.requires) do
			account.inventory[ingredient] = account.inventory[ingredient] - amount
			if account.inventory[ingredient] <= 0 then
				account.inventory[ingredient] = nil
			end
		end
		account.inventory[itemName] = (tonumber(account.inventory[itemName]) or 0) + outputAmount
		trackAchievementProgress(player, "craft", outputAmount)
		if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "craft", outputAmount) end
		grantPlayerSkillExperience(player, skillKey, recipe.amount * 10)
		if skillKey == "food_cooking" then
			trackCityProjectProgress(player, "city_food", outputAmount)
			if recordWorkJobProgress then recordWorkJobProgress(player, "farm_chef", 1) end
			for ingredient, quantity in pairs(recipe.requires or {}) do
				if type(recordFarmMarketDemand) == "function" and tostring(ingredient):match("^farm_") then
					recordFarmMarketDemand(ingredient, quantity)
				end
			end
		end
		if recordWorkJobProgress then recordWorkJobProgress(player, "craftsman", 1) end
		craftingSessions[player] = nil
		if isElement(player) then
			triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
			notifyPlayer(player, "Wytworzono: " .. recipe.label .. ".", "success")
			sendActivitiesData(player)
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	if action == "refreshActivities" then
		if checkRateLimit(player, "refreshActivities", RPG_CONFIG.gameplay.cooldownsMs.activity) then
			sendActivitiesData(player)
		end
		return
	end
	if action == "claimDailyReward" then
		if checkRateLimit(player, "dailyReward", RPG_CONFIG.gameplay.cooldownsMs.activity) then
			claimDailyReward(player, account)
		end
		return
	end
	if action == "startFishing" then
		if checkRateLimit(player, "fishing", RPG_CONFIG.gameplay.cooldownsMs.activity) then
			startFishing(player, account)
		end
		return
	end
	if action == "craftItem" then
		if checkRateLimit(player, "crafting", RPG_CONFIG.gameplay.cooldownsMs.activity) then
			craftItem(player, account, value)
		end
		return
	end
	if action == "sellFish" then
		if not checkRateLimit(player, "sellFish", RPG_CONFIG.gameplay.cooldownsMs.activity) then
			return
		end
		if not nearFishingSpot(player) then
			notifyPlayer(player, "Sprzedaż ryb jest dostępna przy łowisku.", "error")
			return
		end
		local common = tonumber(account.inventory.fish) or 0
		local rare = tonumber(account.inventory.rare_fish) or 0
		local total = common + rare
		if total < 1 then
			notifyPlayer(player, "Nie masz ryb na sprzedaż.", "error")
			return
		end
		giveItemToPlayer(player, "fish", -common)
		giveItemToPlayer(player, "rare_fish", -rare)
		giveMoneyToPlayer(
			player,
			common * RPG_CONFIG.activities.fishing.fishPrice + rare * RPG_CONFIG.activities.fishing.fishPrice * 3,
			"sprzedaż ryb"
		)
		notifyPlayer(player, "Sprzedano cały połów.", "success")
		sendActivitiesData(player)
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	math.randomseed(getTickCount())
	local station = RPG_CONFIG.activities.crafting.station
	local stationPosition = station.position
	local stationStyle = RPG_CONFIG.presentation.markers.craftingStation
	local kitchen = RPG_CONFIG.activities.crafting.kitchenStation
	if kitchen then
		local position = kitchen.position
		local kitchenMarker = createMarker(position[1], position[2], position[3] - 1, "cylinder", stationStyle.radius,
			stationStyle.color[1], stationStyle.color[2], stationStyle.color[3], stationStyle.alpha)
		if kitchenMarker then
			setElementInterior(kitchenMarker, 0)
			setElementDimension(kitchenMarker, 0)
			createBlip(position[1], position[2], position[3], stationStyle.blipIcon, stationStyle.blipSize,
				stationStyle.color[1], stationStyle.color[2], stationStyle.color[3], 255, 0, stationStyle.blipDistance)
			addEventHandler("onMarkerHit", kitchenMarker, function(player, matchingDimension)
				if matchingDimension and isElement(player) and getElementType(player) == "player" and isPlayerLoggedIn(player) then
					notifyPlayer(player, "Kuchnia gospodarstwa: posilki z produktow farmy przygotujesz w panelu Aktywnosci F5.")
				end
			end)
		end
	end
	local stationMarker = createMarker(
		stationPosition[1],
		stationPosition[2],
		stationPosition[3] - 1,
		"cylinder",
		stationStyle.radius,
		stationStyle.color[1], stationStyle.color[2], stationStyle.color[3],
		stationStyle.alpha
	)
	createBlip(
		stationPosition[1], stationPosition[2], stationPosition[3],
		stationStyle.blipIcon, stationStyle.blipSize,
		stationStyle.color[1], stationStyle.color[2], stationStyle.color[3], 255, 0, stationStyle.blipDistance
	)
	addEventHandler("onMarkerHit", stationMarker, function(player, matchingDimension)
		if matchingDimension and isElement(player) and getElementType(player) == "player" and isPlayerLoggedIn(player) then
			notifyPlayer(player, "Warsztat rzemieślniczy: wytwarzanie jest dostępne w panelu F5 → Aktywności.")
		end
	end)
	for _, spot in ipairs(RPG_CONFIG.activities.fishing.spots) do
		local position = spot.position
		local fishingStyle = RPG_CONFIG.presentation.markers.fishingSpot
		local marker = createMarker(
			position[1], position[2], position[3] - 1,
			"cylinder", fishingStyle.radius,
			fishingStyle.color[1], fishingStyle.color[2], fishingStyle.color[3], fishingStyle.alpha
		)
		createBlip(
			position[1], position[2], position[3],
			fishingStyle.blipIcon, fishingStyle.blipSize,
			fishingStyle.color[1], fishingStyle.color[2], fishingStyle.color[3], 255, 0, fishingStyle.blipDistance
		)
		addEventHandler("onMarkerHit", marker, function(player, matchingDimension)
			if matchingDimension and isElement(player) and getElementType(player) == "player" and isPlayerLoggedIn(player) then
				notifyPlayer(player, spot.label .. ": łowienie i sprzedaż ryb są dostępne z panelu F5 → Aktywności.")
			end
		end)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	local timer = fishingSessions[source]
	if timer and isTimer(timer) then
		killTimer(timer)
	end
	fishingSessions[source] = nil
	craftingSessions[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player, timer in pairs(fishingSessions) do
		if isTimer(timer) then
			killTimer(timer)
		end
		fishingSessions[player] = nil
	end
end)
