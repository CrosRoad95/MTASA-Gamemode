local function isPlayerAtShop(player, shopName)
	local shop = RPG_CONFIG.shops[shopName]
	return shop and distanceFromPoint(player, shop.position) <= RPG_CONFIG.gameplay.distances.shop
end

local farmRawItems = { wheat = true, corn = true, tomato = true, potato = true, strawberry = true, pumpkin = true, carrot = true, onion = true, grape = true }

local function isFarmSupplyItem(itemName)
	itemName = tostring(itemName or "")
	return itemName:match("^farm_") ~= nil or itemName:match("^seed_") ~= nil or farmRawItems[itemName] == true
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "openShop" then
		local shop = tostring(value or "")
		if not isPlayerAtShop(player, shop) then
			notifyPlayer(player, "Podejdź do właściwego sklepu.", "error")
			return
		end
		triggerClientEvent(player, "rpg:shopOpened", resourceRoot, shop)
		return
	end

	if action == "buyItem" then
		if not isPlayerAtShop(player, "items") then
			notifyPlayer(player, "Podejdź do sklepu 24/7.", "error")
			return
		end

		local item = RPG_CONFIG.itemCatalog[tostring(value or "")]
		local account = getAccountForPlayer(player)
		if not item or isFarmSupplyItem(value) then
			if isFarmSupplyItem(value) then notifyPlayer(player, "Produkty i nasiona farmy kupisz w gospodarstwie albo w sklepie gracza.", "info") end
			return
		end
		if account.moneyCents < item.price then
			notifyPlayer(player, "Za mało gotówki.", "error")
			return
		end

		account.moneyCents = account.moneyCents - item.price
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		giveItemToPlayer(player, value, 1)
		trackAchievementProgress(player, "purchase", 1)
		savePlayerAccount(player)
		triggerClientEvent(
			player,
			"rpg:moneyUpdated",
			resourceRoot,
			account.moneyCents,
			-item.price,
			item.label
		)
		sendPlayerProfile(player)
		return
	end

	if action == "buySkin" then
		if not isPlayerAtShop(player, "clothes") then
			notifyPlayer(player, "Podejdź do sklepu odzieżowego.", "error")
			return
		end

		local skin = tonumber(value)
		local price
		for _, outfit in ipairs(RPG_CONFIG.clothingCatalog) do
			if tonumber(outfit.model) == skin then
				price = tonumber(outfit.price)
				break
			end
		end
		local account = getAccountForPlayer(player)
		if not price then
			return
		end
		for _, ownedSkin in ipairs(account.wardrobe or {}) do
			if ownedSkin == skin then
				notifyPlayer(player, "Ten strój masz już w swojej szafie.")
				return
			end
		end
		if account.moneyCents < price then
			notifyPlayer(player, "Za mało gotówki.", "error")
			return
		end

		account.moneyCents = account.moneyCents - price
		async(function()
			awaitQuery("UPDATE wardrobe SET equipped=0 WHERE account_id=?", account.id)
			awaitQuery(
				"INSERT INTO wardrobe (account_id, skin_id, equipped) VALUES (?, ?, 1)",
				account.id,
				skin
			)
			awaitQuery(
				"UPDATE accounts SET money=? WHERE id=?",
				moneyToDatabase(account.moneyCents),
				account.id
			)

			account.wardrobe[#account.wardrobe + 1] = skin
			account.skin = skin
			setElementModel(player, skin)
			trackAchievementProgress(player, "clothing", 1)
			setPlayerMoney(player, math.floor(account.moneyCents / 100))
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				-price,
				"zakup ubrania"
			)
			sendPlayerProfile(player)
			notifyPlayer(player, "Strój kupiony i założony.", "success")
		end)
		return
	end

	if action == "useItem" then
		if not checkRateLimit(player, "useItem", RPG_CONFIG.gameplay.cooldownsMs.useItem) then
			return
		end
		local item = tostring(value or "")
		local account = getAccountForPlayer(player)
		if (account.inventory[item] or 0) < 1 then
			notifyPlayer(player, "Nie masz tego przedmiotu.", "error")
			return
		end
		local catalogItem = RPG_CONFIG.itemCatalog[item]
		if catalogItem and type(catalogItem.consumption) == "table" then
			if type(consumeProducedFood) == "function" then consumeProducedFood(player, item) end
			return
		end

		if item == "medkit" then
			setElementHealth(
				player,
				math.min(
					RPG_CONFIG.gameplay.health.maximum,
					getElementHealth(player) + RPG_CONFIG.gameplay.health.medkitRestore
				)
			)
		elseif item == "repairkit" then
			local vehicle = getPedOccupiedVehicle(player)
			if not vehicle or not getVehicleOwnerForPlayer(player, vehicle) then
				notifyPlayer(
					player,
					"Zestaw naprawczy działa przy Twoim lub organizacyjnym aucie.",
					"error"
				)
				return
			end
			fixVehicle(vehicle)
			setElementHealth(vehicle, RPG_CONFIG.gameplay.vehicle.maximumHealth)
			setVehicleWheelStates(vehicle, 0, 0, 0, 0)
			saveOwnedVehicle(vehicle)
			trackAchievementProgress(player, "tuning", 1)
		elseif item == "water" or item == "sandwich" then
			local needName = item == "water" and "thirst" or "hunger"
			local restored = item == "water"
				and RPG_CONFIG.survival.consumption.water
				or RPG_CONFIG.survival.consumption.sandwich
			if not adjustPlayerNeed(player, needName, restored) then
				notifyPlayer(player, "Potrzeba jest juz uzupelniona.", "info")
				return
			end
			notifyPlayer(
				player,
				item == "water" and "Wypito wodę." or "Zjedzono kanapkę.",
				"success"
			)
		else
			notifyPlayer(player, "Tego przedmiotu nie można użyć.", "error")
			return
		end

		giveItemToPlayer(player, item, -1)
		savePlayerAccount(player)
		if item == "water" or item == "sandwich" then
			trackAchievementProgress(player, "survival_item", 1)
		end
	end
end)

addCommandHandler("use", function(player, _, itemName)
	if not isPlayerLoggedIn(player) then
		return
	end
	triggerEvent("rpg:internalAction", resourceRoot, player, "useItem", tostring(itemName or ""))
end)

addCommandHandler("sklep", function(player)
	if not isPlayerLoggedIn(player) then
		return
	end
	triggerEvent("rpg:internalAction", resourceRoot, player, "openShop", "items")
end)

addCommandHandler("ubrania", function(player)
	if not isPlayerLoggedIn(player) then
		return
	end
	triggerEvent("rpg:internalAction", resourceRoot, player, "openShop", "clothes")
end)

addCommandHandler("warsztat", function(player)
	if not isPlayerLoggedIn(player) then
		return
	end
	triggerEvent("rpg:internalAction", resourceRoot, player, "openShop", "tuning")
end)

function isClothingSkinAvailable(skin)
	for _, outfit in ipairs(RPG_CONFIG.clothingCatalog) do
		if tonumber(outfit.model) == tonumber(skin) then
			return true
		end
	end
	return false
end
