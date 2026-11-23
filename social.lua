local propertyMarkers = {}
local organizationInvites = {}
local currentProperties = {}

local function centsFromDecimal(value)
	return math.floor((tonumber(value) or 0) * 100 + 0.5)
end

local function configuredProperty(key)
	for _, property in ipairs(RPG_CONFIG.properties) do
		if property.key == key then
			return property
		end
	end
	return false
end

local function playerNearAnyPoint(player, points, maxDistance)
	for _, point in ipairs(points) do
		if distanceFromPoint(player, point.position) <= maxDistance then
			return true
		end
	end
	return false
end

local function propertyProfileForAccount(account)
	account.properties = {}
	local rows = awaitQuery("SELECT property_key FROM properties WHERE owner_id=?", account.id)
	for _, row in ipairs(rows or {}) do
		account.properties[row.property_key] = true
	end

	local organizations = awaitQuery(
		[[SELECT o.id, o.name, m.member_rank
			FROM organization_members m
			JOIN organizations o ON o.id=m.organization_id
			WHERE m.account_id=? LIMIT 1]],
		account.id
	)
	local organization = organizations and organizations[1]
	account.organization = organization
			and {
				id = tonumber(organization.id),
				name = organization.name,
				rank = organization.member_rank,
			}
		or false
end

function loadSocialDataForAccount(account)
	awaitQuery(
		"INSERT IGNORE INTO bank_accounts (account_id, balance) VALUES (?, 0.00)",
		account.id
	)
	local bank = awaitQuery("SELECT balance FROM bank_accounts WHERE account_id=?", account.id)
	account.bankCents = centsFromDecimal(bank and bank[1] and bank[1].balance)

	for _, property in ipairs(RPG_CONFIG.properties) do
		awaitQuery(
			[[INSERT INTO properties (property_key, name, price)
				VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name=VALUES(name), price=VALUES(price)]],
			property.key,
			property.name,
			moneyToDatabase(property.price)
		)
	end

	propertyProfileForAccount(account)
end

function sendSocialProfile(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	triggerClientEvent(player, "rpg:socialData", resourceRoot, {
		bankCents = account.bankCents or 0,
		properties = account.properties or {},
		organization = account.organization or false,
		propertyCatalog = RPG_CONFIG.properties,
		organizationFee = RPG_CONFIG.organization.creationFee,
	})
end

local function publishSocialUpdate(player)
	sendSocialProfile(player)
	sendPlayerProfile(player)
end

local function sendVehicleMarket(player)
	async(function()
		local listings = awaitQuery(
			[[SELECT m.id, m.vehicle_id, m.asking_price, v.model, v.name, a.username AS seller
				FROM vehicle_market m
				JOIN vehicles v ON v.id=m.vehicle_id
				JOIN accounts a ON a.id=m.seller_account_id
				ORDER BY m.listed_at DESC LIMIT 100]]
		)
		local result = {}
		for _, row in ipairs(listings or {}) do
			result[#result + 1] = {
				id = tonumber(row.id),
				vehicleId = tonumber(row.vehicle_id),
				priceCents = centsFromDecimal(row.asking_price),
				model = tonumber(row.model),
				name = row.name,
				seller = row.seller,
			}
		end
		triggerClientEvent(player, "rpg:marketData", resourceRoot, result)
	end)
end

local function findOnlineAccount(accountId)
	for _, target in ipairs(getElementsByType("player")) do
		local account = getAccountForPlayer(target)
		if account and tonumber(account.id) == tonumber(accountId) then
			return target, account
		end
	end
	return false, false
end

local function updateOnlineMoney(player, account, delta, reason)
	account.moneyCents = math.max(0, account.moneyCents + delta)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, delta, reason)
end

local function debitPlayer(player, amountCents)
	local account = getAccountForPlayer(player)
	if not account or amountCents <= 0 then
		return false
	end
	local _, affected = awaitQuery(
		"UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
		moneyToDatabase(amountCents),
		account.id,
		moneyToDatabase(amountCents)
	)
	if (tonumber(affected) or 0) < 1 then
		return false
	end
	account.moneyCents = account.moneyCents - amountCents
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	return true
end

local function creditPlayer(player, amountCents)
	local account = getAccountForPlayer(player)
	if not account or amountCents <= 0 then
		return false
	end
	local _, affected = awaitQuery(
		"UPDATE accounts SET money=money+? WHERE id=?",
		moneyToDatabase(amountCents),
		account.id
	)
	if (tonumber(affected) or 0) < 1 then
		return false
	end
	account.moneyCents = account.moneyCents + amountCents
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	return true
end

local function enterProperty(player, property)
	local account = getAccountForPlayer(player)
	if not account or not account.properties[property.key] then
		return false
	end
	async(function()
		local rows = awaitQuery(
			"SELECT id FROM properties WHERE property_key=? AND owner_id=?",
			property.key,
			account.id
		)
		if not rows or not rows[1] or not isElement(player) then
			return
		end
		local propertyDimension = 6000 + tonumber(rows[1].id)
		setElementInterior(player, property.interiorId)
		setElementDimension(player, propertyDimension)
		setElementPosition(player, property.interior[1], property.interior[2], property.interior[3])
		currentProperties[player] = property.key
		local markers = propertyMarkers[property.key]
		if markers and isElement(markers.exit) then
			setElementDimension(markers.exit, propertyDimension)
		end
		setCameraTarget(player, player)
		notifyPlayer(player, "Witaj w nieruchomości: " .. property.name .. ".", "success")
	end)
	return true
end

local function leaveProperty(player, property)
	local account = getAccountForPlayer(player)
	if not account or not account.properties[property.key] then
		return false
	end
	async(function()
		local rows = awaitQuery(
			"SELECT id FROM properties WHERE property_key=? AND owner_id=?",
			property.key,
			account.id
		)
		if not rows or not rows[1] or not isElement(player) then
			return
		end
		setElementInterior(player, 0)
		setElementDimension(player, 0)
		setElementPosition(player, property.exterior[1], property.exterior[2], property.exterior[3])
		currentProperties[player] = nil
		local markers = propertyMarkers[property.key]
		if markers and isElement(markers.exit) then
			setElementDimension(markers.exit, 65535)
		end
		setCameraTarget(player, player)
	end)
	return true
end

local function createPropertyMarkers()
	for _, property in ipairs(RPG_CONFIG.properties) do
		local currentProperty = property
		local entryMarker = createMarker(
			property.exterior[1],
			property.exterior[2],
			property.exterior[3] - 1,
			"cylinder",
			1.3,
			95,
			185,
			245,
			150
		)
		local exitMarker = createMarker(
			property.interior[1],
			property.interior[2],
			property.interior[3] - 1,
			"cylinder",
			1.1,
			245,
			185,
			85,
			150
		)
		setElementInterior(exitMarker, property.interiorId)
		setElementDimension(exitMarker, 65535)
		propertyMarkers[property.key] = { entry = entryMarker, exit = exitMarker }

		addEventHandler("onMarkerHit", entryMarker, function(hit, matchingDimension)
			if not isElement(hit) or getElementType(hit) ~= "player" then
				return
			end
			if not matchingDimension or not isPlayerLoggedIn(hit) then
				return
			end
			local account = getAccountForPlayer(hit)
			if account.properties and account.properties[currentProperty.key] then
				enterProperty(hit, currentProperty)
			else
				notifyPlayer(
					hit,
					currentProperty.name
						.. " — cena: "
						.. moneyToDatabase(currentProperty.price)
						.. " zł. Otwórz F5 → Nieruchomości."
				)
				triggerClientEvent(hit, "rpg:toggle", resourceRoot, true)
				sendSocialProfile(hit)
				triggerClientEvent(hit, "rpg:shopOpened", resourceRoot, "properties")
			end
		end)
		addEventHandler("onMarkerHit", exitMarker, function(hit, matchingDimension)
			if not isElement(hit) or getElementType(hit) ~= "player" or not matchingDimension then
				return
			end
			leaveProperty(hit, currentProperty)
		end)
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	for _, bank in ipairs(RPG_CONFIG.banks) do
		local marker = createMarker(
			bank.position[1],
			bank.position[2],
			bank.position[3] - 1,
			"cylinder",
			1.3,
			90,
			195,
			155,
			150
		)
		createBlip(bank.position[1], bank.position[2], bank.position[3], 52, 2, 90, 195, 155)
		addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
			if not matchingDimension or not isElement(hit) or getElementType(hit) ~= "player" then
				return
			end
			if not isPlayerLoggedIn(hit) then
				return
			end
			sendSocialProfile(hit)
			triggerClientEvent(hit, "rpg:shopOpened", resourceRoot, "bank")
		end)
	end
	local marketPosition = RPG_CONFIG.vehicleMarket.position
	local marketMarker = createMarker(
		marketPosition[1],
		marketPosition[2],
		marketPosition[3] - 1,
		"cylinder",
		1.5,
		235,
		185,
		70,
		160
	)
	createBlip(marketPosition[1], marketPosition[2], marketPosition[3], 55, 2, 235, 185, 70)
	addEventHandler("onMarkerHit", marketMarker, function(hit, matchingDimension)
		if not matchingDimension or not isElement(hit) or getElementType(hit) ~= "player" then
			return
		end
		if not isPlayerLoggedIn(hit) then
			return
		end
		sendVehicleMarket(hit)
		triggerClientEvent(hit, "rpg:shopOpened", resourceRoot, "vehicleMarket")
	end)
	createPropertyMarkers()
end)

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	if action == "openBank" then
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, 10) then
			notifyPlayer(player, "Podejdź do banku lub bankomatu.", "error")
			return
		end
		sendSocialProfile(player)
		triggerClientEvent(player, "rpg:shopOpened", resourceRoot, "bank")
		return
	end

	if action == "bankDeposit" or action == "bankWithdraw" then
		if not checkRateLimit(player, "bank", 800) then
			return
		end
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, 10) then
			notifyPlayer(player, "Transakcje są dostępne przy banku lub bankomacie.", "error")
			return
		end
		local amount = math.floor(tonumber(value) or 0)
		if amount <= 0 or amount > 100000000 then
			notifyPlayer(player, "Podaj poprawną kwotę w groszach.", "error")
			return
		end

		async(function()
			if action == "bankDeposit" then
				if not debitPlayer(player, amount) then
					notifyPlayer(player, "Nie masz tyle gotówki.", "error")
					return
				end
				awaitQuery(
					"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
					moneyToDatabase(amount),
					account.id
				)
				account.bankCents = account.bankCents + amount
			else
				local _, affected = awaitQuery(
					"UPDATE bank_accounts SET balance=balance-? WHERE account_id=? AND balance>=?",
					moneyToDatabase(amount),
					account.id,
					moneyToDatabase(amount)
				)
				if (tonumber(affected) or 0) < 1 then
					notifyPlayer(player, "Nie masz takiego salda w banku.", "error")
					return
				end
				account.bankCents = account.bankCents - amount
				if not creditPlayer(player, amount) then
					awaitQuery(
						"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
						moneyToDatabase(amount),
						account.id
					)
					account.bankCents = account.bankCents + amount
					notifyPlayer(player, "Nie udało się wypłacić gotówki.", "error")
					return
				end
			end
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				action == "bankDeposit" and -amount or amount,
				"operacja bankowa"
			)
			publishSocialUpdate(player)
			notifyPlayer(player, "Operacja bankowa zakończona.", "success")
		end)
		return
	end

	if action == "bankTransfer" then
		if not checkRateLimit(player, "bankTransfer", 1200) then
			return
		end
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, 10) then
			notifyPlayer(player, "Przelewy są dostępne przy banku lub bankomacie.", "error")
			return
		end
		local username, rawAmount = tostring(value or ""):match("^([%w_]+),(%d+)$")
		local amount = tonumber(rawAmount)
		if not username or not amount or amount <= 0 or amount > 100000000 then
			notifyPlayer(player, "Podaj login odbiorcy i kwotę w groszach.", "error")
			return
		end
		async(function()
			local targets =
				awaitQuery("SELECT id, username FROM accounts WHERE username=? LIMIT 1", username)
			local target = targets and targets[1]
			if not target or tonumber(target.id) == account.id then
				notifyPlayer(player, "Nie znaleziono odbiorcy lub wskazano własne konto.", "error")
				return
			end
			local _, removed = awaitQuery(
				"UPDATE bank_accounts SET balance=balance-? WHERE account_id=? AND balance>=?",
				moneyToDatabase(amount),
				account.id,
				moneyToDatabase(amount)
			)
			if (tonumber(removed) or 0) < 1 then
				notifyPlayer(player, "Niewystarczające saldo bankowe.", "error")
				return
			end
			awaitQuery(
				"INSERT IGNORE INTO bank_accounts (account_id, balance) VALUES (?, 0.00)",
				target.id
			)
			local _, added = awaitQuery(
				"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
				moneyToDatabase(amount),
				target.id
			)
			if (tonumber(added) or 0) < 1 then
				awaitQuery(
					"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
					moneyToDatabase(amount),
					account.id
				)
				notifyPlayer(
					player,
					"Przelew nie powiódł się. Środki wróciły na konto.",
					"error"
				)
				return
			end
			account.bankCents = account.bankCents - amount
			local targetPlayer, targetAccount = findOnlineAccount(target.id)
			if targetAccount then
				targetAccount.bankCents = (targetAccount.bankCents or 0) + amount
				sendSocialProfile(targetPlayer)
				notifyPlayer(
					targetPlayer,
					"Otrzymano przelew od " .. account.username .. ".",
					"success"
				)
			end
			publishSocialUpdate(player)
			notifyPlayer(player, "Przelew został wysłany.", "success")
		end)
		return
	end

	if action == "buyProperty" then
		if not checkRateLimit(player, "property", 1200) then
			return
		end
		local property = configuredProperty(tostring(value or ""))
		if not property or distanceFromPoint(player, property.exterior) > 12 then
			notifyPlayer(player, "Podejdź do wybranej nieruchomości.", "error")
			return
		end
		async(function()
			local rows = awaitQuery(
				"SELECT id, owner_id FROM properties WHERE property_key=? LIMIT 1",
				property.key
			)
			if not rows or not rows[1] or rows[1].owner_id then
				notifyPlayer(player, "Ta nieruchomość jest już zajęta.", "error")
				return
			end
			if not debitPlayer(player, property.price) then
				notifyPlayer(player, "Brakuje gotówki na zakup nieruchomości.", "error")
				return
			end
			local _, affected = awaitQuery(
				"UPDATE properties SET owner_id=? WHERE id=? AND owner_id IS NULL",
				account.id,
				rows[1].id
			)
			if (tonumber(affected) or 0) < 1 then
				awaitQuery(
					"UPDATE accounts SET money=money+? WHERE id=?",
					moneyToDatabase(property.price),
					account.id
				)
				account.moneyCents = account.moneyCents + property.price
				setPlayerMoney(player, math.floor(account.moneyCents / 100))
				notifyPlayer(player, "Ktoś kupił tę nieruchomość przed Tobą.", "error")
				return
			end
			account.properties[property.key] = true
			trackAchievementProgress(player, "property", 1)
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				-property.price,
				"zakup nieruchomości"
			)
			publishSocialUpdate(player)
			notifyPlayer(player, "Nieruchomość została kupiona.", "success")
		end)
		return
	end

	if action == "listVehicle" then
		if not checkRateLimit(player, "listVehicle", 1200) then
			return
		end
		if distanceFromPoint(player, RPG_CONFIG.vehicleMarket.position) > 14 then
			notifyPlayer(player, "Podejdź do giełdy pojazdów, aby wystawić auto.", "error")
			return
		end
		local vehicleId, priceCents = tostring(value or ""):match("^(%d+),(%d+)$")
		vehicleId = tonumber(vehicleId)
		priceCents = tonumber(priceCents)
		if not vehicleId or not priceCents or priceCents < 10000 or priceCents > 100000000000 then
			notifyPlayer(player, "Cena musi wynosić co najmniej 100,00 zł.", "error")
			return
		end
		if isOwnedVehicleSpawnedForPlayer(player, vehicleId) then
			notifyPlayer(player, "Schowaj pojazd przed wystawieniem go na giełdzie.", "error")
			return
		end
		local ownedVehicle
		for _, vehicle in ipairs(account.vehicles or {}) do
			if vehicle.id == vehicleId then
				ownedVehicle = vehicle
				break
			end
		end
		if not ownedVehicle or ownedVehicle.marketListingId then
			notifyPlayer(player, "To nie jest wolny pojazd z Twojego garażu.", "error")
			return
		end
		async(function()
			local result, _, listingId = awaitQuery(
				"INSERT INTO vehicle_market (vehicle_id, seller_account_id, asking_price) VALUES (?, ?, ?)",
				vehicleId,
				account.id,
				moneyToDatabase(priceCents)
			)
			if result == false then
				notifyPlayer(player, "Nie udało się wystawić pojazdu.", "error")
				return
			end
			ownedVehicle.marketListingId = tonumber(listingId)
			sendPlayerProfile(player)
			sendVehicleMarket(player)
			notifyPlayer(player, "Pojazd wystawiony na giełdzie.", "success")
		end)
		return
	end

	if action == "buyVehicleListing" then
		if not checkRateLimit(player, "buyVehicleListing", 1200) then
			return
		end
		if distanceFromPoint(player, RPG_CONFIG.vehicleMarket.position) > 14 then
			notifyPlayer(player, "Zakup na giełdzie jest dostępny przy jej markerze.", "error")
			return
		end
		if not account.licenses.B then
			notifyPlayer(player, "Do zakupu pojazdu potrzebujesz prawa jazdy B.", "error")
			return
		end
		local listingId = tonumber(value)
		if not listingId then
			return
		end
		async(function()
			local rows = awaitQuery(
				[[SELECT m.id, m.vehicle_id, m.seller_account_id, m.asking_price, v.model, v.name, v.state
					FROM vehicle_market m JOIN vehicles v ON v.id=m.vehicle_id WHERE m.id=? LIMIT 1]],
				listingId
			)
			local listing = rows and rows[1]
			if not listing or tonumber(listing.seller_account_id) == account.id then
				notifyPlayer(player, "To ogłoszenie nie jest dostępne do zakupu.", "error")
				return
			end
			local priceCents = centsFromDecimal(listing.asking_price)
			if not debitPlayer(player, priceCents) then
				notifyPlayer(player, "Nie masz wystarczającej gotówki.", "error")
				return
			end

			local _, affected = awaitQuery(
				"UPDATE vehicles SET owner_id=? WHERE id=? AND owner_id=?",
				account.id,
				listing.vehicle_id,
				listing.seller_account_id
			)
			if (tonumber(affected) or 0) < 1 then
				awaitQuery(
					"UPDATE accounts SET money=money+? WHERE id=?",
					moneyToDatabase(priceCents),
					account.id
				)
				account.moneyCents = account.moneyCents + priceCents
				setPlayerMoney(player, math.floor(account.moneyCents / 100))
				notifyPlayer(player, "Ktoś kupił ten pojazd przed Tobą.", "error")
				return
			end

			local sellerPlayer, sellerAccount = findOnlineAccount(listing.seller_account_id)
			local _, sellerAffected = awaitQuery(
				"UPDATE accounts SET money=money+? WHERE id=?",
				moneyToDatabase(priceCents),
				listing.seller_account_id
			)
			if (tonumber(sellerAffected) or 0) < 1 then
				awaitQuery(
					"UPDATE vehicles SET owner_id=? WHERE id=? AND owner_id=?",
					listing.seller_account_id,
					listing.vehicle_id,
					account.id
				)
				awaitQuery(
					"UPDATE accounts SET money=money+? WHERE id=?",
					moneyToDatabase(priceCents),
					account.id
				)
				account.moneyCents = account.moneyCents + priceCents
				setPlayerMoney(player, math.floor(account.moneyCents / 100))
				notifyPlayer(player, "Nie udało się rozliczyć sprzedającego.", "error")
				return
			end

			awaitQuery("DELETE FROM vehicle_market WHERE id=?", listingId)
			local purchasedVehicle = {
				id = tonumber(listing.vehicle_id),
				model = tonumber(listing.model),
				name = listing.name,
				state = fromJSON(listing.state) or {},
				marketListingId = false,
			}
			account.vehicles[#account.vehicles + 1] = purchasedVehicle
			trackAchievementProgress(player, "vehicle", 1)
			triggerClientEvent(
				player,
				"rpg:moneyUpdated",
				resourceRoot,
				account.moneyCents,
				-priceCents,
				"zakup pojazdu z giełdy"
			)

			if sellerAccount then
				updateOnlineMoney(
					sellerPlayer,
					sellerAccount,
					priceCents,
					"sprzedaż pojazdu na giełdzie"
				)
				for index, vehicle in ipairs(sellerAccount.vehicles or {}) do
					if tonumber(vehicle.id) == tonumber(listing.vehicle_id) then
						table.remove(sellerAccount.vehicles, index)
						break
					end
				end
				sendPlayerProfile(sellerPlayer)
				notifyPlayer(sellerPlayer, "Twój pojazd został sprzedany.", "success")
			end

			sendPlayerProfile(player)
			sendVehicleMarket(player)
			notifyPlayer(player, "Pojazd kupiony. Znajdziesz go w swoim garażu.", "success")
		end)
		return
	end

	if action == "createOrganization" then
		if not checkRateLimit(player, "createOrganization", 2000) then
			return
		end
		if account.organization then
			notifyPlayer(player, "Masz już organizację.", "error")
			return
		end
		local name = tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if #name < RPG_CONFIG.organization.nameMin or #name > RPG_CONFIG.organization.nameMax then
			notifyPlayer(player, "Nazwa organizacji musi mieć 3–32 znaki.", "error")
			return
		end
		if not name:match("^[%w%s%-_]+$") then
			notifyPlayer(player, "Nazwa zawiera niedozwolone znaki.", "error")
			return
		end
		async(function()
			if not debitPlayer(player, RPG_CONFIG.organization.creationFee) then
				notifyPlayer(player, "Nie masz środków na założenie organizacji.", "error")
				return
			end
			local result, _, organizationId = awaitQuery(
				"INSERT INTO organizations (name, leader_id) VALUES (?, ?)",
				name,
				account.id
			)
			if result == false then
				awaitQuery(
					"UPDATE accounts SET money=money+? WHERE id=?",
					moneyToDatabase(RPG_CONFIG.organization.creationFee),
					account.id
				)
				account.moneyCents = account.moneyCents + RPG_CONFIG.organization.creationFee
				setPlayerMoney(player, math.floor(account.moneyCents / 100))
				notifyPlayer(player, "Ta nazwa organizacji jest już zajęta.", "error")
				return
			end
			awaitQuery(
				"INSERT INTO organization_members (organization_id, account_id, member_rank) VALUES (?, ?, 'leader')",
				organizationId,
				account.id
			)
			account.organization = { id = tonumber(organizationId), name = name, rank = "leader" }
			publishSocialUpdate(player)
			notifyPlayer(player, "Organizacja została założona.", "success")
		end)
		return
	end

	if action == "leaveOrganization" then
		local organization = account.organization
		if not organization then
			return
		end
		if organization.rank == "leader" then
			notifyPlayer(
				player,
				"Lider musi przekazać przywództwo lub usunąć organizację.",
				"error"
			)
			return
		end
		async(function()
			awaitQuery(
				"DELETE FROM organization_members WHERE organization_id=? AND account_id=?",
				organization.id,
				account.id
			)
			account.organization = false
			publishSocialUpdate(player)
		end)
	end
end)

addCommandHandler("orginvite", function(player, _, targetName)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	local target = targetName and getPlayerFromName(targetName)
	if not organization or organization.rank ~= "leader" or not target then
		notifyPlayer(player, "Użycie: /orginvite nick (lider organizacji)", "error")
		return
	end
	if not isPlayerLoggedIn(target) or getAccountForPlayer(target).organization then
		notifyPlayer(player, "Gracz ma już organizację albo nie jest zalogowany.", "error")
		return
	end
	organizationInvites[target] = { id = organization.id, name = organization.name }
	notifyPlayer(target, "Zaproszenie do " .. organization.name .. ". Wpisz /orgaccept.", "success")
	notifyPlayer(player, "Zaproszenie wysłane.", "success")
end)

addCommandHandler("orgaccept", function(player)
	local account = getAccountForPlayer(player)
	local invite = organizationInvites[player]
	if not account or not invite or account.organization then
		notifyPlayer(player, "Brak ważnego zaproszenia.", "error")
		return
	end
	async(function()
		local organization = awaitQuery("SELECT id, name FROM organizations WHERE id=?", invite.id)
		if not organization or not organization[1] then
			organizationInvites[player] = nil
			notifyPlayer(player, "Organizacja już nie istnieje.", "error")
			return
		end
		local result = awaitQuery(
			"INSERT INTO organization_members (organization_id, account_id, member_rank) VALUES (?, ?, 'member')",
			invite.id,
			account.id
		)
		organizationInvites[player] = nil
		if result == false then
			notifyPlayer(player, "Nie udało się dołączyć do organizacji.", "error")
			return
		end
		account.organization =
			{ id = tonumber(invite.id), name = organization[1].name, rank = "member" }
		publishSocialUpdate(player)
		notifyPlayer(player, "Dołączono do organizacji.", "success")
	end)
end)

addCommandHandler("orgleave", function(player)
	local account = getAccountForPlayer(player)
	if not account or not account.organization then
		notifyPlayer(player, "Nie należysz do organizacji.", "error")
		return
	end
	triggerEvent("rpg:internalAction", resourceRoot, player, "leaveOrganization")
end)

addEventHandler("onPlayerQuit", root, function()
	organizationInvites[source] = nil
	currentProperties[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player, key in pairs(currentProperties) do
		local property = configuredProperty(key)
		if isElement(player) and property then
			setElementInterior(player, 0)
			setElementDimension(player, 0)
			setElementPosition(
				player,
				property.exterior[1],
				property.exterior[2],
				property.exterior[3]
			)
		end
	end
end)
