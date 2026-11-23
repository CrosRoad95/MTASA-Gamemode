local fishingSessions = {}
local craftingSessions = {}

local function nearFishingSpot(player)
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return false
	end
	for _, spot in ipairs(RPG_CONFIG.activities.fishing.spots) do
		if distanceFromPoint(player, spot.position) <= 8 then
			return true
		end
	end
	return false
end

local function nearCraftingStation(player)
	local station = RPG_CONFIG.activities.crafting.station
	return getElementInterior(player) == 0
		and getElementDimension(player) == 0
		and distanceFromPoint(player, station.position) <= 8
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
		local reward = RPG_CONFIG.activities.dailyReward.baseReward * multiplier
		giveMoneyToPlayer(player, reward, "codzienna nagroda")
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
		skill = tonumber(rows and rows[1] and rows[1].fishing_skill) or 0
		local rareChance = math.min(25, 8 + math.floor(skill / 6))
		local item = math.random(100) <= rareChance and "rare_fish" or "fish"
		giveItemToPlayer(player, item, 1)
		trackAchievementProgress(player, "fish", 1)
		awaitQuery(
			"UPDATE account_activities SET fishing_skill=LEAST(fishing_skill+1, 100) WHERE account_id=?",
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
	if not nearCraftingStation(player) then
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
		local outputResult = awaitQuery(
			[[INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?)
				ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]],
			account.id,
			itemName,
			recipe.amount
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
		account.inventory[itemName] = (tonumber(account.inventory[itemName]) or 0) + recipe.amount
		trackAchievementProgress(player, "craft", recipe.amount)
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
		if checkRateLimit(player, "refreshActivities", 1000) then
			sendActivitiesData(player)
		end
		return
	end
	if action == "claimDailyReward" then
		if checkRateLimit(player, "dailyReward", 1000) then
			claimDailyReward(player, account)
		end
		return
	end
	if action == "startFishing" then
		if checkRateLimit(player, "fishing", 1000) then
			startFishing(player, account)
		end
		return
	end
	if action == "craftItem" then
		if checkRateLimit(player, "crafting", 1000) then
			craftItem(player, account, value)
		end
		return
	end
	if action == "sellFish" then
		if not checkRateLimit(player, "sellFish", 1000) then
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
	local stationMarker = createMarker(
		stationPosition[1],
		stationPosition[2],
		stationPosition[3] - 1,
		"cylinder",
		1.5,
		235,
		150,
		65,
		150
	)
	createBlip(stationPosition[1], stationPosition[2], stationPosition[3], 27, 2, 235, 150, 65, 255, 0, 250)
	addEventHandler("onMarkerHit", stationMarker, function(player, matchingDimension)
		if matchingDimension and isElement(player) and getElementType(player) == "player" and isPlayerLoggedIn(player) then
			notifyPlayer(player, "Warsztat rzemieślniczy: wytwarzanie jest dostępne w panelu F5 → Aktywności.")
		end
	end)
	for _, spot in ipairs(RPG_CONFIG.activities.fishing.spots) do
		local position = spot.position
		local marker = createMarker(position[1], position[2], position[3] - 1, "cylinder", 2, 65, 170, 235, 145)
		createBlip(position[1], position[2], position[3], 9, 2, 65, 170, 235, 255, 0, 250)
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
