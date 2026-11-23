local itemCatalog = {
	water = { label = "Woda", price = 150 },
	sandwich = { label = "Kanapka", price = 450 },
	medkit = { label = "Apteczka", price = 2500 },
	repairkit = { label = "Zestaw naprawczy", price = 4000 },
	phone = { label = "Smartfon", price = 30000 },
}

local outfitCatalog = {
	[7] = 80000,
	[15] = 120000,
	[23] = 95000,
	[29] = 75000,
	[46] = 150000,
	[60] = 110000,
}

local function isPlayerAtShop(player, shopName)
	local shop = RPG_CONFIG.shops[shopName]
	return shop and distanceFromPoint(player, shop.position) <= 12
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

		local item = itemCatalog[tostring(value or "")]
		local account = getAccountForPlayer(player)
		if not item then
			return
		end
		if account.moneyCents < item.price then
			notifyPlayer(player, "Za mało gotówki.", "error")
			return
		end

		account.moneyCents = account.moneyCents - item.price
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		giveItemToPlayer(player, value, 1)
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
		local price = skin and outfitCatalog[skin]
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
		local item = tostring(value or "")
		local account = getAccountForPlayer(player)
		if (account.inventory[item] or 0) < 1 then
			notifyPlayer(player, "Nie masz tego przedmiotu.", "error")
			return
		end

		if item == "medkit" then
			setElementHealth(player, math.min(100, getElementHealth(player) + 50))
		elseif item == "repairkit" then
			local vehicle = getPedOccupiedVehicle(player)
			if not vehicle or not getVehicleOwnerForPlayer(player, vehicle) then
				notifyPlayer(
					player,
					"Zestaw naprawczy działa przy Twoim prywatnym aucie.",
					"error"
				)
				return
			end
			fixVehicle(vehicle)
			setElementHealth(vehicle, 1000)
			setVehicleWheelStates(vehicle, 0, 0, 0, 0)
			saveOwnedVehicle(vehicle)
		elseif item == "water" or item == "sandwich" then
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
	return outfitCatalog[tonumber(skin)] ~= nil
end
