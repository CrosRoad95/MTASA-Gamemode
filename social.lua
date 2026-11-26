local propertyMarkers = {}
local organizationInvites = {}
local organizationInviteBusy = {}
local organizationChatBusy = {}
local organizationTreasuryBusy = {}
local organizationManagementBusy = {}
local currentProperties = {}
local propertyAccessByPlayer = {}
local propertyOwnerAccountByPlayer = {}
local playersInProperties = {}
local propertyStorageBusyAccounts = {}
local propertyAccessBusyKeys = {}
local propertyRentalBusyKeys = {}
local propertySpawnBusy = {}
local bankSavingsBusy = {}
local vehicleMarketCache, vehicleMarketCacheAt
local vehicleMarketCacheLoading = false
local vehicleMarketCacheVersion = 0
local vehicleMarketCacheWaiters = {}

local function invalidateVehicleMarketCache()
	vehicleMarketCacheVersion = vehicleMarketCacheVersion + 1
	vehicleMarketCacheAt = nil
end

local function centsFromDecimal(value)
	return math.floor((tonumber(value) or 0) * 100 + 0.5)
end

local function recordBankTransaction(accountId, counterpartyId, kind, amount, description)
	return awaitQuery(
		"INSERT INTO bank_transactions (account_id, counterparty_account_id, transaction_type, amount, description) VALUES (?, ?, ?, ?, ?)",
		accountId,
		counterpartyId,
		kind,
		moneyToDatabase(amount),
		description
	)
end

local function sendBankSavingsData(player)
	local account = getAccountForPlayer(player)
	if not account then return end
	async(function()
		local savingsReads = awaitReadQueries({
			{
				sql = [[SELECT id, title, target_amount, saved_amount, status,
				DATE_FORMAT(created_at, '%Y-%m-%d') AS created_at,
				DATE_FORMAT(completed_at, '%Y-%m-%d') AS completed_at
				FROM bank_savings_goals WHERE account_id=? ORDER BY id DESC LIMIT 20]],
				params = { account.id },
			},
			{
				sql = [[SELECT c.goal_id, g.title, c.amount,
				DATE_FORMAT(c.created_at, '%Y-%m-%d %H:%i') AS created_at
				FROM bank_savings_contributions c
				JOIN bank_savings_goals g ON g.id=c.goal_id
				WHERE c.account_id=? ORDER BY c.id DESC LIMIT 20]],
				params = { account.id },
			},
		})
		local goals = savingsReads and savingsReads[1] and savingsReads[1].rows or {}
		local contributions = savingsReads and savingsReads[2] and savingsReads[2].rows or {}
		if isElement(player) then
			triggerClientEvent(player, "rpg:bankSavings", resourceRoot, {
				goals = goals or {},
				contributions = contributions or {},
			})
		end
	end)
end


local function sendBankTransactionsData(player)
	local account = getAccountForPlayer(player)
	if not account then return end
	async(function()
		local rows = awaitReadQuery(
			[[SELECT t.transaction_type, t.amount, t.description,
				DATE_FORMAT(t.created_at, '%Y-%m-%d %H:%i') AS created_at,
				counterparty.username AS counterparty_name
				FROM bank_transactions t
				LEFT JOIN accounts counterparty ON counterparty.id=t.counterparty_account_id
				WHERE t.account_id=? ORDER BY t.id DESC LIMIT 50]],
			account.id
		)
		if isElement(player) then
			triggerClientEvent(player, "rpg:bankTransactions", resourceRoot, rows or {})
		end
	end)
end

local function configuredProperty(key)
	for _, property in ipairs(RPG_CONFIG.properties) do
		if property.key == key then
			return property
		end
	end
	return false
end

local function setPlayerPropertyAccess(player, propertyKey, accessLevel, ownerAccountId)
	local previousKey = currentProperties[player]
	if previousKey then
		local occupants = playersInProperties[previousKey]
		if occupants then
			occupants[player] = nil
			if not next(occupants) then playersInProperties[previousKey] = nil end
		end
	end
	if not propertyKey then
		currentProperties[player] = nil
		propertyAccessByPlayer[player] = nil
		propertyOwnerAccountByPlayer[player] = nil
		return
	end
	currentProperties[player] = propertyKey
	propertyAccessByPlayer[player] = accessLevel
	propertyOwnerAccountByPlayer[player] = tonumber(ownerAccountId)
	playersInProperties[propertyKey] = playersInProperties[propertyKey] or {}
	playersInProperties[propertyKey][player] = true
end

local function propertyStorageAccountId(player, propertyKey, account)
	if account and account.properties and account.properties[propertyKey] then return tonumber(account.id) end
	if currentProperties[player] == propertyKey and propertyAccessByPlayer[player] == "resident" then
		return propertyOwnerAccountByPlayer[player]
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

local function propertyProfileForAccount(account, reads)
	account.properties = {}
	local rows = reads and reads.properties
	for _, row in ipairs(rows or {}) do
		account.properties[row.property_key] = true
	end
	local spawnRows = reads and reads.spawn
	account.spawnPropertyKey = spawnRows and spawnRows[1] and spawnRows[1].property_key or false
	local spawnProperty = account.spawnPropertyKey and configuredProperty(account.spawnPropertyKey)
	account.spawnPoint = spawnProperty and {
		x = spawnProperty.exterior[1],
		y = spawnProperty.exterior[2],
		z = spawnProperty.exterior[3],
		rotation = spawnProperty.exteriorRotation or RPG_CONFIG.startingSpawn.rotation,
		interior = 0,
		dimension = 0,
	} or false
	account.rentals = {}
	local rentals = reads and reads.rentals
	for _, row in ipairs(rentals or {}) do
		account.rentals[row.property_key] = tonumber(row.expires_at)
	end

	local organizations = reads and reads.organization
	local organization = organizations and organizations[1]
	account.organization = organization
			and {
				id = tonumber(organization.id),
				name = organization.name,
				rank = organization.member_rank,
			}
		or false
end

function loadSocialDataForAccount(account, reads)
	if not reads then
		local result = awaitQueries({
			{ sql = "INSERT IGNORE INTO bank_accounts (account_id, balance) VALUES (?, 0.00)", params = { account.id } },
			{ sql = "SELECT balance FROM bank_accounts WHERE account_id=?", params = { account.id } },
			{ sql = "SELECT property_key FROM properties WHERE owner_id=?", params = { account.id } },
			{
				sql = [[SELECT p.property_key FROM account_spawn_properties spawn
					JOIN properties p ON p.property_key=spawn.property_key AND p.owner_id=spawn.account_id
					WHERE spawn.account_id=? LIMIT 1]],
				params = { account.id },
			},
			{
				sql = [[SELECT property_key, UNIX_TIMESTAMP(expires_at) AS expires_at
					FROM property_rentals
					WHERE tenant_account_id=? AND expires_at>CURRENT_TIMESTAMP]],
				params = { account.id },
			},
			{
				sql = [[SELECT o.id, o.name, m.member_rank
					FROM organization_members m
					JOIN organizations o ON o.id=m.organization_id
					WHERE m.account_id=? LIMIT 1]],
				params = { account.id },
			},
		})
		reads = result and {
			bank = result[2] and result[2].rows,
			properties = result[3] and result[3].rows,
			spawn = result[4] and result[4].rows,
			rentals = result[5] and result[5].rows,
			organization = result[6] and result[6].rows,
		} or {}
	end
	local bank = reads.bank
	account.bankCents = centsFromDecimal(bank and bank[1] and bank[1].balance)
	propertyProfileForAccount(account, reads)
end

function sendSocialProfile(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	async(function()
		local reads = awaitReadQueries({
			{
				sql = [[SELECT p.property_key, p.owner_id, owner.username AS owner_name,
				listing.is_open, listing.weekly_rent,
				rental.tenant_account_id, tenant.username AS tenant_name,
				UNIX_TIMESTAMP(rental.expires_at) AS expires_at
				FROM properties p
				LEFT JOIN accounts owner ON owner.id=p.owner_id
				LEFT JOIN property_rental_listings listing ON listing.property_key=p.property_key
				LEFT JOIN property_rentals rental ON rental.property_key=p.property_key
					AND rental.expires_at>CURRENT_TIMESTAMP
				LEFT JOIN accounts tenant ON tenant.id=rental.tenant_account_id
				ORDER BY p.property_key]],
				params = {},
			},
			{
				sql = [[SELECT g.property_key, g.grantee_account_id, g.access_level, a.username
				FROM property_access_grants g
				JOIN accounts a ON a.id=g.grantee_account_id
				JOIN properties p ON p.property_key=g.property_key AND p.owner_id=g.owner_account_id
				WHERE g.owner_account_id=? ORDER BY g.property_key,a.username]],
				params = { account.id },
			},
			{
				sql = [[SELECT h.property_key, h.grantee_account_id, a.username, h.event_type,
					h.access_level, DATE_FORMAT(h.created_at, '%Y-%m-%d %H:%i') AS created_at
					FROM property_access_audit h
					JOIN accounts a ON a.id=h.grantee_account_id
					JOIN properties p ON p.property_key=h.property_key AND p.owner_id=h.owner_account_id
					WHERE h.owner_account_id=? ORDER BY h.id DESC LIMIT 40]],
				params = { account.id },
			},
		})
		if not isElement(player) then
			return
		end
		local rows = reads and reads[1] and reads[1].rows or {}
		local grantRows = reads and reads[2] and reads[2].rows or {}
		local accessHistoryRows = reads and reads[3] and reads[3].rows or {}
		local propertyStatus = {}
		for _, row in ipairs(rows or {}) do
			local definition = configuredProperty(row.property_key)
			propertyStatus[row.property_key] = {
				ownerName = row.owner_name or false,
				isOwner = tonumber(row.owner_id) == tonumber(account.id),
				isSpawnPoint = account.spawnPropertyKey == row.property_key,
				isTenant = tonumber(row.tenant_account_id) == tonumber(account.id),
				tenantName = row.tenant_name or false,
				listingOpen = tonumber(row.is_open) == 1,
				rented = row.tenant_account_id ~= nil,
				rentPriceCents = row.weekly_rent and centsFromDecimal(row.weekly_rent)
					or tonumber(definition and definition.rentPriceCents)
					or 0,
				expiresAt = tonumber(row.expires_at) or false,
			}
		end
		for _, row in ipairs(grantRows or {}) do
			propertyStatus[row.property_key] = propertyStatus[row.property_key] or { accessGrants = {} }
			local grants = propertyStatus[row.property_key].accessGrants
			grants[#grants + 1] = {
				accountId = tonumber(row.grantee_account_id),
				username = row.username,
				accessLevel = row.access_level,
			}
		end
		for _, row in ipairs(accessHistoryRows or {}) do
			propertyStatus[row.property_key] = propertyStatus[row.property_key] or { accessHistory = {} }
			local history = propertyStatus[row.property_key].accessHistory
			history[#history + 1] = {
				accountId = tonumber(row.grantee_account_id),
				username = row.username,
				eventType = row.event_type,
				accessLevel = row.access_level or false,
				createdAt = row.created_at,
			}
		end
		triggerClientEvent(player, "rpg:socialData", resourceRoot, {
			bankCents = account.bankCents or 0,
			properties = account.properties or {},
			rentals = account.rentals or {},
			propertyStatus = propertyStatus,
			organization = account.organization or false,
			propertyCatalog = RPG_CONFIG.properties,
			organizationFee = RPG_CONFIG.organization.creationFee,
			organizationChatSettings = {
				maxLength = RPG_CONFIG.organization.chatMaxLength,
				historyLimit = RPG_CONFIG.organization.chatHistoryLimit,
			},
		})
	end)
end

local function publishSocialUpdate(player)
	sendSocialProfile(player)
	sendPlayerProfile(player)
end

local function resumeVehicleMarketWaiters(waiters, rows, first)
	local last = math.min(#waiters, first + 49)
	for index = first, last do
		local thread = waiters[index]
		if thread and coroutine.status(thread) == "suspended" then
			local ok, err = coroutine.resume(thread, rows)
			if not ok then outputDebugString("[San Andreas RPG] Blad kolejki gieldy pojazdow: " .. tostring(err), 1) end
		end
	end
	if last < #waiters then
		setTimer(function() resumeVehicleMarketWaiters(waiters, rows, last + 1) end, 50, 1)
	end
end

local function awaitVehicleMarketListings()
	local now = getTickCount()
	local cacheAge = vehicleMarketCacheAt and now - vehicleMarketCacheAt or -1
	if vehicleMarketCache and cacheAge >= 0 and cacheAge < 5000 then return vehicleMarketCache end
	if vehicleMarketCacheLoading then
		local thread = coroutine.running()
		if not thread then return false end
		vehicleMarketCacheWaiters[#vehicleMarketCacheWaiters + 1] = thread
		return coroutine.yield()
	end

	vehicleMarketCacheLoading = true
	local version = vehicleMarketCacheVersion
	local sql = [[SELECT m.id, m.vehicle_id, m.asking_price, v.model, v.name, a.username AS seller
		FROM vehicle_market m
		JOIN vehicles v ON v.id=m.vehicle_id
		JOIN accounts a ON a.id=m.seller_account_id
		ORDER BY m.id DESC LIMIT ]] .. tostring(math.max(1, math.floor(RPG_CONFIG.gameplay.limits.marketRows)))
	local listings = awaitReadQuery(sql)
	if version ~= vehicleMarketCacheVersion then
		version = vehicleMarketCacheVersion
		listings = awaitReadQuery(sql)
	end
	if listings ~= false then
		vehicleMarketCache = listings or {}
		vehicleMarketCacheAt = getTickCount()
	end
	vehicleMarketCacheLoading = false
	local waiters = vehicleMarketCacheWaiters
	vehicleMarketCacheWaiters = {}
	if #waiters > 0 then
		setTimer(function() resumeVehicleMarketWaiters(waiters, listings, 1) end, 0, 1)
	end
	return listings
end

local function sendVehicleMarket(player)
	async(function()
		local listings = awaitVehicleMarketListings()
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
	return getOnlinePlayerByAccountId(accountId)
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

local function sendPropertyStorageData(player, propertyKey)
	local account = getAccountForPlayer(player)
	local property = configuredProperty(propertyKey)
	local storageAccountId = propertyStorageAccountId(player, propertyKey, account)
	if not account or not property or currentProperties[player] ~= propertyKey or not storageAccountId then
		return false
	end
	async(function()
		local reads = awaitReadQueries({
			{
				sql = "SELECT item_name, amount FROM property_storage WHERE account_id=? AND property_key=? ORDER BY item_name",
				params = { storageAccountId, propertyKey },
			},
			{
				sql = [[SELECT t.direction,t.item_name,t.amount,COALESCE(a.username,t.actor_name) AS username,
					DATE_FORMAT(t.created_at,'%Y-%m-%d %H:%i') AS created_at
					FROM property_storage_transactions t
					LEFT JOIN accounts a ON a.id=t.actor_account_id
					WHERE t.storage_account_id=? AND t.property_key=? ORDER BY t.id DESC LIMIT 20]],
				params = { storageAccountId, propertyKey },
			},
		})
		if not isElement(player) or currentProperties[player] ~= propertyKey
			or propertyStorageAccountId(player, propertyKey, getAccountForPlayer(player)) ~= storageAccountId then
			return
		end
		local items = {}
		local rows = reads and reads[1] and reads[1].rows or {}
		for _, row in ipairs(rows) do
			items[#items + 1] = { name = row.item_name, amount = tonumber(row.amount) or 0 }
		end
		local transactions = reads and reads[2] and reads[2].rows or {}
		triggerClientEvent(player, "rpg:propertyStorageData", resourceRoot, {
			propertyKey = propertyKey,
			propertyName = property.name,
			items = items,
			transactions = transactions,
			maximumSlots = RPG_CONFIG.propertyStorage.maximumSlots,
			maximumStack = RPG_CONFIG.propertyStorage.maximumStack,
			blockedItems = RPG_CONFIG.propertyStorage.blockedItems,
		})
	end)
	return true
end

local function enterProperty(player, property)
	local account = getAccountForPlayer(player)
	if not account then
		return false
	end
	async(function()
		local rows = awaitQuery(
			[[SELECT p.id, p.owner_id, rental.tenant_account_id, access.access_level
				FROM properties p
				LEFT JOIN property_rentals rental ON rental.property_key=p.property_key
					AND rental.tenant_account_id=? AND rental.expires_at>CURRENT_TIMESTAMP
				LEFT JOIN property_access_grants access ON access.property_key=p.property_key
					AND access.owner_account_id=p.owner_id AND access.grantee_account_id=?
				WHERE p.property_key=? LIMIT 1]],
			account.id,
			account.id,
			property.key
		)
		if not rows or not rows[1] or not isElement(player) then
			return
		end
		local ownsProperty = tonumber(rows[1].owner_id) == tonumber(account.id)
		local hasActiveRental = tonumber(rows[1].tenant_account_id) == tonumber(account.id)
		local accessLevel = rows[1].access_level
		if not ownsProperty and not hasActiveRental and accessLevel ~= "guest" and accessLevel ~= "resident" then
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.notTenant, "error")
			return
		end
		local propertyDimension = RPG_CONFIG.gameplay.storage.propertyDimensionBase + tonumber(rows[1].id)
		setElementInterior(player, property.interiorId)
		setElementDimension(player, propertyDimension)
		setElementPosition(player, property.interior[1], property.interior[2], property.interior[3])
		setPlayerPropertyAccess(player, property.key,
			ownsProperty and "owner" or hasActiveRental and "tenant" or accessLevel,
			rows[1].owner_id)
		if RPG_CONFIG.propertyStorage.enabled then
			sendPropertyStorageData(player, property.key)
		end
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
	if not account or currentProperties[player] ~= property.key then
		return false
	end
	async(function()
		local rows = awaitQuery("SELECT id FROM properties WHERE property_key=? LIMIT 1", property.key)
		if not rows or not rows[1] or not isElement(player) then
			return
		end
		setElementInterior(player, 0)
		setElementDimension(player, 0)
		setElementPosition(player, property.exterior[1], property.exterior[2], property.exterior[3])
		setPlayerPropertyAccess(player, nil)
		triggerClientEvent(player, "rpg:propertyStorageData", resourceRoot, false)
		local markers = propertyMarkers[property.key]
		if markers and isElement(markers.exit) then
			setElementDimension(markers.exit, RPG_CONFIG.gameplay.storage.propertyExitDimension)
		end
		setCameraTarget(player, player)
	end)
	return true
end

local function createPropertyMarkers()
	for _, property in ipairs(RPG_CONFIG.properties) do
		local currentProperty = property
		local entryStyle = RPG_CONFIG.presentation.markers.propertyEntry
		local exitStyle = RPG_CONFIG.presentation.markers.propertyExit
		local entryMarker = createMarker(
			property.exterior[1],
			property.exterior[2],
			property.exterior[3] - 1,
			"cylinder",
			entryStyle.radius,
			entryStyle.color[1],
			entryStyle.color[2],
			entryStyle.color[3],
			entryStyle.alpha
		)
		local exitMarker = createMarker(
			property.interior[1],
			property.interior[2],
			property.interior[3] - 1,
			"cylinder",
			exitStyle.radius,
			exitStyle.color[1],
			exitStyle.color[2],
			exitStyle.color[3],
			exitStyle.alpha
		)
		setElementInterior(exitMarker, property.interiorId)
		setElementDimension(exitMarker, RPG_CONFIG.gameplay.storage.propertyExitDimension)
		propertyMarkers[property.key] = { entry = entryMarker, exit = exitMarker }

		addEventHandler("onMarkerHit", entryMarker, function(hit, matchingDimension)
			if not isElement(hit) or getElementType(hit) ~= "player" then
				return
			end
			if not matchingDimension or not isPlayerLoggedIn(hit) then
				return
			end
			local account = getAccountForPlayer(hit)
			if
				(account.properties and account.properties[currentProperty.key])
				or (account.rentals and account.rentals[currentProperty.key])
			then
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
		local style = RPG_CONFIG.presentation.markers.bank
		local marker = createMarker(
			bank.position[1],
			bank.position[2],
			bank.position[3] - 1,
			"cylinder",
			style.radius,
			style.color[1],
			style.color[2],
			style.color[3],
			style.alpha
		)
		createBlip(
			bank.position[1], bank.position[2], bank.position[3],
			style.blipIcon, style.blipSize,
			style.color[1], style.color[2], style.color[3], 255, 0, style.blipDistance
		)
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
	local marketStyle = RPG_CONFIG.presentation.markers.vehicleMarket
	local marketMarker = createMarker(
		marketPosition[1],
		marketPosition[2],
		marketPosition[3] - 1,
		"cylinder",
		marketStyle.radius,
		marketStyle.color[1],
		marketStyle.color[2],
		marketStyle.color[3],
		marketStyle.alpha
	)
	createBlip(
		marketPosition[1], marketPosition[2], marketPosition[3],
		marketStyle.blipIcon, marketStyle.blipSize,
		marketStyle.color[1], marketStyle.color[2], marketStyle.color[3], 255, 0, marketStyle.blipDistance
	)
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

local function transferPropertyItem(player, direction, propertyKey, itemName, amount)
	local account = getAccountForPlayer(player)
	local settings = RPG_CONFIG.propertyStorage
	local storageAccountId = propertyStorageAccountId(player, propertyKey, account)
	if
		not settings.enabled
		or not account
		or currentProperties[player] ~= propertyKey
		or not storageAccountId
		or (direction ~= "deposit" and direction ~= "withdraw")
	then
		return false
	end
	if not itemName:match("^[%w_]+$") or #itemName > 32 or amount < 1 or amount > settings.maximumStack then
		return false
	end
	if direction == "deposit" and (tonumber(account.inventory and account.inventory[itemName]) or 0) < amount then
		notifyPlayer(player, "Nie masz takiej ilości przedmiotu.", "error")
		return false
	end
	for _, blockedName in ipairs(settings.blockedItems or {}) do
		if itemName == blockedName then
			notifyPlayer(player, "Tego przedmiotu nie można przechowywać w nieruchomości.", "error")
			return false
		end
	end
	if not checkRateLimit(player, "propertyStorage", settings.cooldownMs) then
		return false
	end
	local storageLockKey = tostring(storageAccountId) .. ":" .. propertyKey
	if propertyStorageBusyAccounts[storageLockKey] then
		return false
	end
	propertyStorageBusyAccounts[storageLockKey] = true

	async(function()
		local function releaseStorageLock()
			propertyStorageBusyAccounts[storageLockKey] = nil
		end
		if direction == "deposit" then
			local stored = awaitQuery(
				"SELECT amount FROM property_storage WHERE account_id=? AND property_key=? AND item_name=? LIMIT 1",
				storageAccountId,
				propertyKey,
				itemName
			)
			local currentStack = tonumber(stored and stored[1] and stored[1].amount) or 0
			if currentStack + amount > settings.maximumStack then
				releaseStorageLock()
				notifyPlayer(player, "Przekroczono limit stosu w schowku.", "error")
				return
			end
			if currentStack == 0 then
				local slots = awaitQuery(
					"SELECT COUNT(*) AS used_slots FROM property_storage WHERE account_id=? AND property_key=? AND amount>0",
					storageAccountId,
					propertyKey
				)
				if (tonumber(slots and slots[1] and slots[1].used_slots) or 0) >= settings.maximumSlots then
					releaseStorageLock()
					notifyPlayer(player, "Schowek jest pełny.", "error")
					return
				end
			end
			if not isElement(player) or propertyStorageAccountId(player, propertyKey, getAccountForPlayer(player)) ~= storageAccountId then
				releaseStorageLock()
				return
			end
			local _, removed = awaitQuery(
				"UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=? AND amount>=?",
				amount,
				account.id,
				itemName,
				amount
			)
			if (tonumber(removed) or 0) < 1 then
				releaseStorageLock()
				notifyPlayer(player, "Nie masz takiej ilości przedmiotu.", "error")
				return
			end
			awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, itemName)
			local result = awaitQuery(
				"INSERT INTO property_storage (account_id, property_key, item_name, amount) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)",
				storageAccountId,
				propertyKey,
				itemName,
				amount
			)
			if result == false then
				awaitQuery(
					"INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)",
					account.id,
					itemName,
					amount
				)
				releaseStorageLock()
				return
			end
		else
			if not isElement(player) or propertyStorageAccountId(player, propertyKey, getAccountForPlayer(player)) ~= storageAccountId then
				releaseStorageLock()
				return
			end
			local _, removed = awaitQuery(
				"UPDATE property_storage SET amount=amount-? WHERE account_id=? AND property_key=? AND item_name=? AND amount>=?",
				amount,
				storageAccountId,
				propertyKey,
				itemName,
				amount
			)
			if (tonumber(removed) or 0) < 1 then
				releaseStorageLock()
				notifyPlayer(player, "Schowek nie zawiera takiej ilości przedmiotu.", "error")
				return
			end
			awaitQuery(
				"DELETE FROM property_storage WHERE account_id=? AND property_key=? AND item_name=? AND amount=0",
				storageAccountId,
				propertyKey,
				itemName
			)
			local result = awaitQuery(
				"INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)",
				account.id,
				itemName,
				amount
			)
			if result == false then
				awaitQuery(
					"INSERT INTO property_storage (account_id, property_key, item_name, amount) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)",
					storageAccountId,
					propertyKey,
					itemName,
					amount
				)
				releaseStorageLock()
				return
			end
		end
		local historyResult = awaitQuery(
			"INSERT INTO property_storage_transactions (property_key,storage_account_id,actor_account_id,actor_name,item_name,direction,amount) VALUES (?,?,?,?,?,?,?)",
			propertyKey, storageAccountId, account.id, account.username, itemName, direction, amount
		)
		if historyResult == false then
			outputDebugString("[San Andreas RPG] Nie udało się zapisać historii schowka domu.", 2)
		end
		releaseStorageLock()

		local inventory = account.inventory or {}
		local updated = math.max(0, (tonumber(inventory[itemName]) or 0) + (direction == "deposit" and -amount or amount))
		inventory[itemName] = updated > 0 and updated or nil
		account.inventory = inventory
		if isElement(player) then
			triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, inventory)
			sendPropertyStorageData(player, propertyKey)
			notifyPlayer(player, direction == "deposit" and "Przedmiot odłożono w schowku." or "Przedmiot wyjęto ze schowka.", "success")
			trackAchievementProgress(player, "storage", amount)
		end
	end)
	return true
end

local function isNearPropertyEntrance(player, property)
	return getElementInterior(player) == 0
		and getElementDimension(player) == 0
		and distanceFromPoint(player, property.exterior) <= RPG_CONFIG.gameplay.distances.property
end

local function runPropertyRentalAction(player, propertyKey, allowInside, callback)
	local settings = RPG_CONFIG.propertyRentals
	local account = getAccountForPlayer(player)
	local property = configuredProperty(propertyKey)
	if not account then
		return false
	end
	if not settings.enabled then
		notifyPlayer(player, settings.messages.disabled, "error")
		return false
	end
	if not property or (not isNearPropertyEntrance(player, property) and not (allowInside and currentProperties[player] == propertyKey)) then
		notifyPlayer(player, settings.messages.tooFar, "error")
		return false
	end
	if not checkRateLimit(player, "propertyRental", settings.cooldownMs) then
		return false
	end
	if propertyRentalBusyKeys[propertyKey] then
		return false
	end
	propertyRentalBusyKeys[propertyKey] = true
	async(function()
		local released = false
		local function release()
			if not released then
				propertyRentalBusyKeys[propertyKey] = nil
				released = true
			end
		end
		callback(property, account, release)
		release()
	end)
	return true
end

local function togglePropertyRental(player, propertyKey)
	return runPropertyRentalAction(player, propertyKey, false, function(property, account, release)
		local rows = awaitQuery(
			[[SELECT p.owner_id, listing.is_open, rental.tenant_account_id
				FROM properties p
			LEFT JOIN property_rental_listings listing ON listing.property_key=p.property_key
			LEFT JOIN property_rentals rental ON rental.property_key=p.property_key
				AND rental.expires_at>CURRENT_TIMESTAMP
			WHERE p.property_key=? LIMIT 1]],
			property.key
		)
		local row = rows and rows[1]
		if not row or tonumber(row.owner_id) ~= tonumber(account.id) then
			release()
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.notOwner, "error")
			return
		end
		if (tonumber(row.is_open) == 1) and row.tenant_account_id then
			release()
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.activeTenant, "error")
			return
		end
		local defaultRent = math.floor(tonumber(property.rentPriceCents) or 0)
		if defaultRent <= 0 then
			release()
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.disabled, "error")
			return
		end
		awaitQuery(
			"INSERT IGNORE INTO property_rental_listings (property_key, owner_id, weekly_rent, is_open) VALUES (?, ?, ?, 0)",
			property.key,
			account.id,
			moneyToDatabase(defaultRent)
		)
		local nextOpen = tonumber(row.is_open) ~= 1
		local _, affected = awaitQuery(
			"UPDATE property_rental_listings SET is_open=?, weekly_rent=IF(weekly_rent<=0, ?, weekly_rent) WHERE property_key=? AND owner_id=?",
			nextOpen and 1 or 0,
			moneyToDatabase(defaultRent),
			property.key,
			account.id
		)
		release()
		if (tonumber(affected) or 0) < 1 then
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.notOwner, "error")
			return
		end
		publishSocialUpdate(player)
		notifyPlayer(
			player,
			nextOpen and RPG_CONFIG.propertyRentals.messages.listingOpened or RPG_CONFIG.propertyRentals.messages.listingClosed,
			"success"
		)
	end)
end

local function setPropertyRentPrice(player, payload)
	local propertyKey, priceText = tostring(payload or ""):match("^([%w_]+)|(%d+)$")
	local settings = RPG_CONFIG.propertyRentals
	local priceCents = math.floor(tonumber(priceText) or 0)
	if not propertyKey then
		return false
	end
	if priceCents < settings.minimumWeeklyRentCents or priceCents > settings.maximumWeeklyRentCents then
		notifyPlayer(player, settings.messages.invalidRentPrice, "error")
		return false
	end
	return runPropertyRentalAction(player, propertyKey, false, function(property, account, release)
		local rows = awaitQuery("SELECT owner_id FROM properties WHERE property_key=? LIMIT 1", property.key)
		if not rows or not rows[1] or tonumber(rows[1].owner_id) ~= tonumber(account.id) then
			release()
			notifyPlayer(player, settings.messages.notOwner, "error")
			return
		end
		awaitQuery(
			"INSERT IGNORE INTO property_rental_listings (property_key, owner_id, weekly_rent, is_open) VALUES (?, ?, ?, 0)",
			property.key,
			account.id,
			moneyToDatabase(priceCents)
		)
		local _, affected = awaitQuery(
			"UPDATE property_rental_listings SET weekly_rent=? WHERE property_key=? AND owner_id=?",
			moneyToDatabase(priceCents),
			property.key,
			account.id
		)
		release()
		if (tonumber(affected) or 0) < 1 then
			notifyPlayer(player, settings.messages.notOwner, "error")
			return
		end
		publishSocialUpdate(player)
		notifyPlayer(player, settings.messages.rentPriceSaved, "success")
	end)
end

local function updateOnlinePropertyAccess(propertyKey, granteeAccountId, accessLevel)
	local property = configuredProperty(propertyKey)
	if not property then return end
	for occupant in pairs(playersInProperties[propertyKey] or {}) do
		local account = getAccountForPlayer(occupant)
		if account and tonumber(account.id) == tonumber(granteeAccountId) then
			if accessLevel then
				propertyAccessByPlayer[occupant] = accessLevel
				if accessLevel == "resident" then
					sendPropertyStorageData(occupant, propertyKey)
				else
					triggerClientEvent(occupant, "rpg:propertyStorageData", resourceRoot, false)
				end
			else
				local rentalExpiry = tonumber(account.rentals and account.rentals[propertyKey]) or 0
				if rentalExpiry > getRealTime().timestamp then
					propertyAccessByPlayer[occupant] = "tenant"
					triggerClientEvent(occupant, "rpg:propertyStorageData", resourceRoot, false)
				else
					setPlayerPropertyAccess(occupant, nil)
					setElementInterior(occupant, 0)
					setElementDimension(occupant, 0)
					setElementPosition(occupant, property.exterior[1], property.exterior[2], property.exterior[3])
					triggerClientEvent(occupant, "rpg:propertyStorageData", resourceRoot, false)
					notifyPlayer(occupant, "Właściciel cofnął Ci dostęp do nieruchomości.", "error")
				end
			end
		end
	end
end

local function changePropertyAccess(player, payload, revoke)
	local account = getAccountForPlayer(player)
	if not account or not checkRateLimit(player, "propertyAccess", 1200) then return false end
	local propertyKey, username, accessLevel, targetAccountId
	if revoke then
		propertyKey, targetAccountId = tostring(payload or ""):match("^([%w_]+)|(%d+)$")
		targetAccountId = tonumber(targetAccountId)
	else
		propertyKey, username, accessLevel = tostring(payload or ""):match("^([%w_]+)|([%w_]+)|([%a]+)$")
		if not propertyKey or #username < RPG_CONFIG.account.minUsername
			or #username > RPG_CONFIG.account.maxUsername
			or not username:match(RPG_CONFIG.account.usernamePattern)
			or (accessLevel ~= "guest" and accessLevel ~= "resident")
		then return false end
	end
	local property = propertyKey and configuredProperty(propertyKey)
	if not property or (not isNearPropertyEntrance(player, property) and currentProperties[player] ~= propertyKey) then
		notifyPlayer(player, "Zarządzanie dostępem jest dostępne przy Twojej nieruchomości.", "error")
		return false
	end
	local lockKey = tostring(account.id) .. ":" .. propertyKey
	if propertyAccessBusyKeys[lockKey] then return false end
	propertyAccessBusyKeys[lockKey] = true
	async(function()
		local function release()
			propertyAccessBusyKeys[lockKey] = nil
		end
		local owners = awaitQuery("SELECT owner_id FROM properties WHERE property_key=? LIMIT 1", propertyKey)
		if not isElement(player) or not owners or not owners[1]
			or tonumber(owners[1].owner_id) ~= tonumber(account.id)
		then
			release()
			if isElement(player) then notifyPlayer(player, "Tylko właściciel może zarządzać dostępem.", "error") end
			return
		end
		local grantee
		if revoke then
			local rows = awaitQuery("SELECT id,username FROM accounts WHERE id=? LIMIT 1", targetAccountId)
			grantee = rows and rows[1]
		else
			local rows = awaitQuery("SELECT id,username FROM accounts WHERE username=? LIMIT 1", username)
			grantee = rows and rows[1]
		end
		if not grantee or tonumber(grantee.id) == tonumber(account.id) then
			release()
			if isElement(player) then notifyPlayer(player, "Nie znaleziono innego konta o podanej nazwie.", "error") end
			return
		end
		local oldRows = awaitQuery(
			"SELECT access_level FROM property_access_grants WHERE property_key=? AND owner_account_id=? AND grantee_account_id=? LIMIT 1",
			propertyKey, account.id, grantee.id
		)
		local oldLevel = oldRows and oldRows[1] and oldRows[1].access_level
		if propertyStorageBusyAccounts[tostring(account.id) .. ":" .. propertyKey] then
			release()
			notifyPlayer(player, "Poczekaj na zakończenie przenoszenia przedmiotów w schowku.", "info")
			return
		end
		if revoke then
			if not oldLevel then
				release()
				notifyPlayer(player, "To konto nie ma klucza do tej nieruchomości.", "info")
				return
			end
			local _, affected = awaitQuery(
				"DELETE FROM property_access_grants WHERE property_key=? AND owner_account_id=? AND grantee_account_id=?",
				propertyKey, account.id, grantee.id
			)
			if (tonumber(affected) or 0) < 1 then
				release()
				notifyPlayer(player, "Nie udało się cofnąć dostępu.", "error")
				return
			end
			awaitQuery(
				"INSERT INTO property_access_audit (property_key,owner_account_id,grantee_account_id,event_type,access_level) VALUES (?,?,?,'revoked',?)",
				propertyKey, account.id, grantee.id, oldLevel
			)
			updateOnlinePropertyAccess(propertyKey, grantee.id, false)
			release()
			publishSocialUpdate(player)
			notifyPlayer(player, "Klucz został cofnięty.", "success")
			return
		end
		if oldLevel ~= accessLevel then
			if not oldLevel then
				local counts = awaitQuery("SELECT COUNT(*) AS total FROM property_access_grants WHERE property_key=?", propertyKey)
				if (tonumber(counts and counts[1] and counts[1].total) or 0) >= 10 then
					release()
					notifyPlayer(player, "Ta nieruchomość ma już 10 aktywnych kluczy.", "error")
					return
				end
			end
			local result = awaitQuery(
				[[INSERT INTO property_access_grants (property_key,owner_account_id,grantee_account_id,access_level)
					VALUES (?,?,?,?) ON DUPLICATE KEY UPDATE owner_account_id=VALUES(owner_account_id),access_level=VALUES(access_level)]],
				propertyKey, account.id, grantee.id, accessLevel
			)
			if result == false then
				release()
				notifyPlayer(player, "Nie udało się nadać klucza.", "error")
				return
			end
			awaitQuery(
				"INSERT INTO property_access_audit (property_key,owner_account_id,grantee_account_id,event_type,access_level) VALUES (?,?,?,?,?)",
				propertyKey, account.id, grantee.id, oldLevel and "updated" or "granted", accessLevel
			)
			updateOnlinePropertyAccess(propertyKey, grantee.id, accessLevel)
		end
		release()
		publishSocialUpdate(player)
		notifyPlayer(player, oldLevel == accessLevel and "Ten gracz ma już taki poziom dostępu." or "Dostęp do nieruchomości został zapisany.",
			oldLevel == accessLevel and "info" or "success")
	end)
	return true
end

local function rentProperty(player, propertyKey)
	return runPropertyRentalAction(player, propertyKey, false, function(property, account, release)
		local settings = RPG_CONFIG.propertyRentals
		local rows = awaitQuery(
			[[SELECT p.owner_id, listing.is_open, listing.weekly_rent,
				rental.tenant_account_id, rental.expires_at
				FROM properties p
			LEFT JOIN property_rental_listings listing ON listing.property_key=p.property_key
			LEFT JOIN property_rentals rental ON rental.property_key=p.property_key
				AND rental.expires_at>CURRENT_TIMESTAMP
			WHERE p.property_key=? LIMIT 1]],
			property.key
		)
		local row = rows and rows[1]
		local ownerId = row and tonumber(row.owner_id)
		if not row or not ownerId or tonumber(row.is_open) ~= 1 or not row.weekly_rent then
			release()
			notifyPlayer(player, settings.messages.unavailable, "error")
			return
		end
		if ownerId == tonumber(account.id) then
			release()
			notifyPlayer(player, settings.messages.cannotRentOwn, "error")
			return
		end
		local isRenewal = tonumber(row.tenant_account_id) == tonumber(account.id)
		if row.tenant_account_id and not isRenewal then
			release()
			notifyPlayer(player, settings.messages.occupied, "error")
			return
		end
		if not isRenewal then
			local active = awaitQuery(
				"SELECT COUNT(*) AS active_count FROM property_rentals WHERE tenant_account_id=? AND expires_at>CURRENT_TIMESTAMP",
				account.id
			)
			if (tonumber(active and active[1] and active[1].active_count) or 0) >= settings.maximumActivePerTenant then
				release()
				notifyPlayer(player, settings.messages.tenantLimit, "error")
				return
			end
		end

		local rentCents = centsFromDecimal(row.weekly_rent)
		if not debitPlayer(player, rentCents) then
			release()
			notifyPlayer(player, settings.messages.insufficientFunds, "error")
			return
		end

		awaitQuery("INSERT IGNORE INTO bank_accounts (account_id, balance) VALUES (?, 0.00)", ownerId)
		local _, bankAffected = awaitQuery(
			"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
			moneyToDatabase(rentCents),
			ownerId
		)
		if (tonumber(bankAffected) or 0) < 1 then
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(rentCents), account.id)
			account.moneyCents = account.moneyCents + rentCents
			setPlayerMoney(player, math.floor(account.moneyCents / 100))
			release()
			notifyPlayer(player, settings.messages.paymentFailed, "error")
			return
		end

		local termSeconds = math.max(1, math.floor(tonumber(settings.termDays) or 7)) * 86400
		local leaseResult, leaseAffected
		if isRenewal then
			leaseResult, leaseAffected = awaitQuery(
				[[UPDATE property_rentals
					SET weekly_rent=?, expires_at=DATE_ADD(GREATEST(expires_at, CURRENT_TIMESTAMP), INTERVAL ? SECOND)
					WHERE property_key=? AND tenant_account_id=? AND expires_at>CURRENT_TIMESTAMP]],
				moneyToDatabase(rentCents),
				termSeconds,
				property.key,
				account.id
			)
		else
			awaitQuery(
				"DELETE FROM property_rentals WHERE property_key=? AND expires_at<=CURRENT_TIMESTAMP",
				property.key
			)
			leaseResult, leaseAffected = awaitQuery(
				[[INSERT INTO property_rentals (property_key, tenant_account_id, weekly_rent, started_at, expires_at)
					VALUES (?, ?, ?, CURRENT_TIMESTAMP, DATE_ADD(CURRENT_TIMESTAMP, INTERVAL ? SECOND))]],
				property.key,
				account.id,
				moneyToDatabase(rentCents),
				termSeconds
			)
		end
		if leaseResult == false or (tonumber(leaseAffected) or 0) < 1 then
			awaitQuery(
				"UPDATE bank_accounts SET balance=balance-? WHERE account_id=? AND balance>=?",
				moneyToDatabase(rentCents),
				ownerId,
				moneyToDatabase(rentCents)
			)
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(rentCents), account.id)
			account.moneyCents = account.moneyCents + rentCents
			setPlayerMoney(player, math.floor(account.moneyCents / 100))
			release()
			notifyPlayer(player, settings.messages.paymentFailed, "error")
			return
		end

		recordBankTransaction(ownerId, account.id, "rent_income", rentCents,
			"Czynsz: " .. tostring(property.name or property.key))
		local expiryRows = awaitQuery(
			"SELECT UNIX_TIMESTAMP(expires_at) AS expires_at FROM property_rentals WHERE property_key=? AND tenant_account_id=? LIMIT 1",
			property.key,
			account.id
		)
		account.rentals = account.rentals or {}
		account.rentals[property.key] = tonumber(expiryRows and expiryRows[1] and expiryRows[1].expires_at)
		local ownerPlayer, ownerAccount = findOnlineAccount(ownerId)
		if ownerAccount then
			ownerAccount.bankCents = (tonumber(ownerAccount.bankCents) or 0) + rentCents
			publishSocialUpdate(ownerPlayer)
			notifyPlayer(ownerPlayer, settings.messages.rentReceived, "success")
		end
		triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -rentCents, settings.messages.moneyReason)
		publishSocialUpdate(player)
		trackAchievementProgress(player, "property_rent", 1)
		trackAchievementProgressForAccount(ownerId, "rental_income", 1, ownerPlayer)
		release()
		notifyPlayer(player, isRenewal and settings.messages.renewed or settings.messages.rented, "success")
	end)
end

local function endPropertyRental(player, propertyKey)
	return runPropertyRentalAction(player, propertyKey, true, function(property, account, release)
		local _, affected = awaitQuery(
			"DELETE FROM property_rentals WHERE property_key=? AND tenant_account_id=? AND expires_at>CURRENT_TIMESTAMP",
			property.key,
			account.id
		)
		release()
		if (tonumber(affected) or 0) < 1 then
			notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.notTenant, "error")
			return
		end
		account.rentals[property.key] = nil
		if currentProperties[player] == property.key then
			leaveProperty(player, property)
		end
		publishSocialUpdate(player)
		notifyPlayer(player, RPG_CONFIG.propertyRentals.messages.cancelled, "success")
	end)
end

local function togglePropertySpawn(player, propertyKey)
	local account = getAccountForPlayer(player)
	local property = configuredProperty(tostring(propertyKey or ""))
	if not account or not property or not account.properties[property.key] then
		notifyPlayer(player, "Miejsce spawnu możesz ustawić tylko we własnej nieruchomości.", "error")
		return
	end
	if propertySpawnBusy[player] or not checkRateLimit(player, "propertySpawn", RPG_CONFIG.gameplay.cooldownsMs.property or 1200) then
		return
	end
	propertySpawnBusy[player] = true
	async(function()
		local rows = awaitQuery("SELECT owner_id FROM properties WHERE property_key=? LIMIT 1", property.key)
		if not isElement(player) or not rows or not rows[1] or tonumber(rows[1].owner_id) ~= tonumber(account.id) then
			propertySpawnBusy[player] = nil
			if isElement(player) then notifyPlayer(player, "Nie jesteś właścicielem tej nieruchomości.", "error") end
			return
		end
		if account.spawnPropertyKey == property.key then
			local result = awaitQuery("DELETE FROM account_spawn_properties WHERE account_id=?", account.id)
			propertySpawnBusy[player] = nil
			if result == false then
				notifyPlayer(player, "Nie udało się zmienić miejsca spawnu.", "error")
				return
			end
			account.spawnPropertyKey = false
			account.spawnPoint = false
		else
			awaitQuery("DELETE FROM account_spawn_properties WHERE property_key=? AND account_id<>?", property.key, account.id)
			local result = awaitQuery(
				[[INSERT INTO account_spawn_properties (account_id, property_key) VALUES (?, ?)
					ON DUPLICATE KEY UPDATE property_key=VALUES(property_key)]],
				account.id,
				property.key
			)
			propertySpawnBusy[player] = nil
			if result == false then
				notifyPlayer(player, "Nie udało się zmienić miejsca spawnu.", "error")
				return
			end
			account.spawnPropertyKey = property.key
			account.spawnPoint = {
				x = property.exterior[1],
				y = property.exterior[2],
				z = property.exterior[3],
				rotation = property.exteriorRotation or RPG_CONFIG.startingSpawn.rotation,
				interior = 0,
				dimension = 0,
			}
		end
		if not isElement(player) then return end
		publishSocialUpdate(player)
		notifyPlayer(
			player,
			account.spawnPropertyKey and "Miejsce spawnu ustawione. Zadziała przy następnym logowaniu."
				or "Przywrócono domyślne miejsce spawnu.",
			"success"
		)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	if action == "grantPropertyAccess" then
		changePropertyAccess(player, value, false)
		return
	elseif action == "revokePropertyAccess" then
		changePropertyAccess(player, value, true)
		return
	end
	if action == "refreshBankTransactions" then
		if not checkRateLimit(player, "bankTransactionsRefresh", 1000) then return end
		sendBankTransactionsData(player)
		return
	end
	if action == "refreshBankSavings" then
		if checkRateLimit(player, "bankSavingsRefresh", 1000) then sendBankSavingsData(player) end
		return
	end
	if action == "createBankSavingsGoal" then
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Utworzenie celu jest dostępne przy banku lub bankomacie.", "error")
			return
		end
		if not checkRateLimit(player, "bankSavingsCreate", 1500) then return end
		local title, rawTarget = tostring(value or ""):match("^([^|]+)|(%d+)$")
		title = title and title:gsub("^%s+", ""):gsub("%s+$", "")
		local titleLength = title and utf8.len(title) or 0
		local target = tonumber(rawTarget)
		if not titleLength or titleLength < 1 or titleLength > 40 or not target
			or target < 10000 or target > RPG_CONFIG.gameplay.limits.bankTransferCents then
			notifyPlayer(player, "Podaj nazwę i cel od 100 zł do limitu przelewu.", "error")
			return
		end
		async(function()
			local counts = awaitQuery("SELECT COUNT(*) AS total FROM bank_savings_goals WHERE account_id=? AND status='active'", account.id)
			local activeCount = tonumber(counts and counts[1] and counts[1].total) or 0
			if activeCount >= 10 then
				notifyPlayer(player, "Możesz mieć maksymalnie 10 aktywnych celów.", "error")
				return
			end
			local _, inserted = awaitQuery(
				"INSERT INTO bank_savings_goals (account_id, title, target_amount) VALUES (?, ?, ?)",
				account.id, title, moneyToDatabase(target)
			)
			if not inserted or inserted < 1 then
				notifyPlayer(player, "Nie udało się utworzyć celu.", "error")
				return
			end
			notifyPlayer(player, "Utworzono cel oszczędnościowy.", "success")
			sendBankSavingsData(player)
		end)
		return
	end
	if action == "contributeBankSavingsGoal" then
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Wpłaty na cel są dostępne przy banku lub bankomacie.", "error")
			return
		end
		if bankSavingsBusy[player] or not checkRateLimit(player, "bankSavingsContribution", 1200) then return end
		local goalIdText, amountText = tostring(value or ""):match("^(%d+)|(%d+)$")
		local goalId, amount = tonumber(goalIdText), tonumber(amountText)
		if not goalId or not amount or amount < 100 or amount > RPG_CONFIG.gameplay.limits.bankTransferCents then
			notifyPlayer(player, "Wpłata musi wynosić od 1 zł do limitu przelewu.", "error")
			return
		end
		bankSavingsBusy[player] = true
		async(function()
			local _, debited = awaitQuery(
				"UPDATE bank_accounts SET balance=balance-? WHERE account_id=? AND balance>=?",
				moneyToDatabase(amount), account.id, moneyToDatabase(amount)
			)
			if not debited or debited < 1 then
				bankSavingsBusy[player] = nil
				notifyPlayer(player, "Brakuje środków na rachunku.", "error")
				return
			end
			local _, updated = awaitQuery(
				[[UPDATE bank_savings_goals SET saved_amount=saved_amount+?,
					status=IF(saved_amount>=target_amount, 'completed', 'active'),
					completed_at=IF(saved_amount>=target_amount, CURRENT_TIMESTAMP, NULL)
					WHERE id=? AND account_id=? AND status='active' AND saved_amount+?<=target_amount]],
				moneyToDatabase(amount), goalId, account.id, moneyToDatabase(amount)
			)
			if not updated or updated < 1 then
				awaitQuery("UPDATE bank_accounts SET balance=balance+? WHERE account_id=?", moneyToDatabase(amount), account.id)
				bankSavingsBusy[player] = nil
				notifyPlayer(player, "Cel jest ukończony albo wpłata przekroczyłaby jego wartość.", "error")
				return
			end
			local _, inserted = awaitQuery(
				"INSERT INTO bank_savings_contributions (goal_id, account_id, amount) VALUES (?, ?, ?)",
				goalId, account.id, moneyToDatabase(amount)
			)
			if not inserted or inserted < 1 then
				awaitQuery("UPDATE bank_savings_goals SET saved_amount=saved_amount-?, status='active', completed_at=NULL WHERE id=? AND account_id=?",
					moneyToDatabase(amount), goalId, account.id)
				awaitQuery("UPDATE bank_accounts SET balance=balance+? WHERE account_id=?", moneyToDatabase(amount), account.id)
				bankSavingsBusy[player] = nil
				notifyPlayer(player, "Nie udało się zapisać wpłaty; środki wróciły na konto.", "error")
				return
			end
			account.bankCents = math.max(0, (tonumber(account.bankCents) or 0) - amount)
			recordBankTransaction(account.id, nil, "savings_contribution", amount, "Wpłata na cel oszczędnościowy")
			bankSavingsBusy[player] = nil
			publishSocialUpdate(player)
			sendBankTransactionsData(player)
			trackAchievementProgress(player, "bank_transaction", 1)
			notifyPlayer(player, "Wpłata na cel została zapisana.", "success")
			sendBankSavingsData(player)
		end)
		return
	end
	if action == "cancelBankSavingsGoal" then
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Cele oszczędnościowe możesz zamknąć przy banku lub bankomacie.", "error")
			return
		end
		if bankSavingsBusy[player] or not checkRateLimit(player, "bankSavingsCancel", 1200) then return end
		local goalId = tonumber(value)
		if not goalId or goalId < 1 then return end
		bankSavingsBusy[player] = true
		async(function()
			local rows = awaitQuery(
				"SELECT saved_amount FROM bank_savings_goals WHERE id=? AND account_id=? AND status='active' LIMIT 1",
				goalId, account.id
			)
			if not rows or not rows[1] then
				bankSavingsBusy[player] = nil
				notifyPlayer(player, "Cel nie jest aktywny.", "error")
				return
			end
			local saved = centsFromDecimal(rows[1].saved_amount)
			local _, cancelled = awaitQuery(
				"UPDATE bank_savings_goals SET status='cancelled' WHERE id=? AND account_id=? AND status='active'",
				goalId, account.id
			)
			if not cancelled or cancelled < 1 then
				bankSavingsBusy[player] = nil
				return
			end
			if saved > 0 then
				local _, credited = awaitQuery(
					"UPDATE bank_accounts SET balance=balance+? WHERE account_id=?",
					moneyToDatabase(saved), account.id
				)
				if not credited or credited < 1 then
					awaitQuery("UPDATE bank_savings_goals SET status='active' WHERE id=? AND account_id=? AND status='cancelled'", goalId, account.id)
					bankSavingsBusy[player] = nil
					notifyPlayer(player, "Nie udało się zwrócić oszczędności.", "error")
					return
				end
				account.bankCents = (tonumber(account.bankCents) or 0) + saved
				recordBankTransaction(account.id, nil, "savings_refund", saved, "Zwrot z zamkniętego celu")
			end
			bankSavingsBusy[player] = nil
			publishSocialUpdate(player)
			sendBankTransactionsData(player)
			sendBankSavingsData(player)
			notifyPlayer(player, "Cel zamknięto; niewydane środki wróciły na rachunek.", "success")
		end)
		return
	end
	if action == "togglePropertyRental" then
		togglePropertyRental(player, tostring(value or ""))
		return
	elseif action == "setPropertyRentPrice" then
		setPropertyRentPrice(player, value)
		return
	elseif action == "rentProperty" then
		rentProperty(player, tostring(value or ""))
		return
	elseif action == "endPropertyRental" then
		endPropertyRental(player, tostring(value or ""))
		return
	elseif action == "togglePropertySpawn" then
		togglePropertySpawn(player, tostring(value or ""))
		return
	end
	if action == "openPropertyStorage" then
		sendPropertyStorageData(player, currentProperties[player])
		return
	elseif action == "propertyStorageTransfer" then
		local direction, propertyKey, itemName, amount = tostring(value or ""):match("^([%a]+)|([%w_]+)|([%w_]+)|(%d+)$")
		if direction == "deposit" or direction == "withdraw" then
			transferPropertyItem(player, direction, propertyKey, itemName, tonumber(amount))
		end
		return
	end

	if action == "openBank" then
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Podejdź do banku lub bankomatu.", "error")
			return
		end
		sendSocialProfile(player)
		triggerClientEvent(player, "rpg:shopOpened", resourceRoot, "bank")
		return
	end

	if action == "bankDeposit" or action == "bankWithdraw" then
		if not checkRateLimit(player, "bank", RPG_CONFIG.gameplay.cooldownsMs.bank) then
			return
		end
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Transakcje są dostępne przy banku lub bankomacie.", "error")
			return
		end
		local amount = math.floor(tonumber(value) or 0)
		if amount <= 0 or amount > RPG_CONFIG.gameplay.limits.bankTransferCents then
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
			recordBankTransaction(account.id, nil,
				action == "bankDeposit" and "deposit" or "withdraw",
				amount,
				action == "bankDeposit" and "Wplata gotowki" or "Wyplata gotowki")
			sendBankTransactionsData(player)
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
			trackAchievementProgress(player, "bank_transaction", 1)
		end)
		return
	end

	if action == "bankTransfer" then
		if not checkRateLimit(player, "bankTransfer", RPG_CONFIG.gameplay.cooldownsMs.bankTransfer) then
			return
		end
		if not playerNearAnyPoint(player, RPG_CONFIG.banks, RPG_CONFIG.gameplay.distances.bank) then
			notifyPlayer(player, "Przelewy są dostępne przy banku lub bankomacie.", "error")
			return
		end
		local username, rawAmount = tostring(value or ""):match("^([%w_]+),(%d+)$")
		local amount = tonumber(rawAmount)
		if not username or not amount or amount <= 0 or amount > RPG_CONFIG.gameplay.limits.bankTransferCents then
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
			recordBankTransaction(account.id, target.id, "transfer_out", amount, "Przelew do " .. target.username)
			recordBankTransaction(target.id, account.id, "transfer_in", amount, "Przelew od " .. account.username)
			sendBankTransactionsData(player)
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
			trackAchievementProgress(player, "bank_transfer", 1)
		end)
		return
	end

	if action == "buyProperty" then
		if not checkRateLimit(player, "property", RPG_CONFIG.gameplay.cooldownsMs.property or 1200) then
			return
		end
		local property = configuredProperty(tostring(value or ""))
		if not property or distanceFromPoint(player, property.exterior) > RPG_CONFIG.gameplay.distances.property then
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
		if not checkRateLimit(player, "listVehicle", RPG_CONFIG.gameplay.cooldownsMs.vehicleMarket) then
			return
		end
		if distanceFromPoint(player, RPG_CONFIG.vehicleMarket.position) > RPG_CONFIG.gameplay.distances.vehicleMarket then
			notifyPlayer(player, "Podejdź do giełdy pojazdów, aby wystawić auto.", "error")
			return
		end
		local vehicleId, priceCents = tostring(value or ""):match("^(%d+),(%d+)$")
		vehicleId = tonumber(vehicleId)
		priceCents = tonumber(priceCents)
		if not vehicleId or not priceCents or priceCents < RPG_CONFIG.gameplay.limits.vehicleListingMinCents or priceCents > RPG_CONFIG.gameplay.limits.vehicleListingMaxCents then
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
		if not ownedVehicle or ownedVehicle.marketListingId or ownedVehicle.organizationId then
			notifyPlayer(player, "To nie jest wolny pojazd z Twojego garażu.", "error")
			return
		end
		if vehicleMutationLocks[vehicleId] then
			notifyPlayer(player, "Pojazd jest właśnie przenoszony między garażem a giełdą.", "error")
			return
		end
		vehicleMutationLocks[vehicleId] = true
		async(function()
			local result, affected, listingId = awaitQuery(
				[[INSERT INTO vehicle_market (vehicle_id, seller_account_id, asking_price)
					SELECT v.id, ?, ? FROM vehicles v
					LEFT JOIN organization_vehicles ov ON ov.vehicle_id=v.id
					WHERE v.id=? AND v.owner_id=? AND ov.vehicle_id IS NULL]],
				account.id,
				moneyToDatabase(priceCents),
				vehicleId,
				account.id
			)
			vehicleMutationLocks[vehicleId] = nil
			if result == false or (tonumber(affected) or 0) < 1 then
				notifyPlayer(player, "Nie udało się wystawić pojazdu.", "error")
				return
			end
			ownedVehicle.marketListingId = tonumber(listingId)
			invalidateVehicleMarketCache()
			sendPlayerProfile(player)
			sendVehicleMarket(player)
			notifyPlayer(player, "Pojazd wystawiony na giełdzie.", "success")
		end)
		return
	end

	if action == "buyVehicleListing" then
		if not checkRateLimit(player, "buyVehicleListing", RPG_CONFIG.gameplay.cooldownsMs.vehicleMarket) then
			return
		end
		if distanceFromPoint(player, RPG_CONFIG.vehicleMarket.position) > RPG_CONFIG.gameplay.distances.vehicleMarket then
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

			awaitQuery("UPDATE parking_tickets SET owner_id=? WHERE vehicle_id=?", account.id, listing.vehicle_id)
			awaitQuery("DELETE FROM vehicle_market WHERE id=?", listingId)
			invalidateVehicleMarketCache()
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
			trackAchievementProgressForAccount(listing.seller_account_id, "market_sale", 1, sellerPlayer)

			sendPlayerProfile(player)
			sendVehicleMarket(player)
			notifyPlayer(player, "Pojazd kupiony. Znajdziesz go w swoim garażu.", "success")
		end)
		return
	end

	if action == "createOrganization" then
		if not checkRateLimit(player, "createOrganization", RPG_CONFIG.gameplay.cooldownsMs.organization) then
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
			awaitQuery("INSERT IGNORE INTO organization_treasury (organization_id) VALUES (?)", organizationId)
			setOrganizationForPlayer(player, { id = tonumber(organizationId), name = name, rank = "leader" })
			trackAchievementProgress(player, "organization", 1)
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
			revokeOrganizationVehicleAccess(player, organization.id)
			setOrganizationForPlayer(player, false)
			publishSocialUpdate(player)
		end)
	end
end)

local function sendOrganizationInviteData(player)
	if not isElement(player) then return end
	local account = getAccountForPlayer(player)
	local invite = organizationInvites[player]
	if invite and (invite.expiresAt <= getTickCount() or not account or account.organization) then
		organizationInvites[player] = nil
		invite = nil
	end
	local rows = {}
	if invite then
		rows[1] = {
			organizationId = invite.id,
			organizationName = invite.name,
			inviterName = invite.inviterName,
			expiresInSeconds = math.max(0, math.ceil((invite.expiresAt - getTickCount()) / 1000)),
		}
	end
	triggerClientEvent(player, "rpg:organizationInviteData", resourceRoot, rows)
end

local function inviteOrganizationMember(player, username)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization or organization.rank ~= "leader" then
		notifyPlayer(player, "Zaproszenia może wysyłać lider organizacji.", "error")
		return
	end
	if not checkRateLimit(player, "organizationInvite", RPG_CONFIG.organization.inviteCooldownMs) then return end
	username = tostring(username or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if #username < RPG_CONFIG.account.minUsername or #username > RPG_CONFIG.account.maxUsername then
		notifyPlayer(player, "Wpisz login gracza, którego chcesz zaprosić.", "error")
		return
	end
	local target = getOnlinePlayerByUsername(username)
	if not target or target == player then
		notifyPlayer(player, "Ten gracz nie jest teraz online.", "error")
		return
	end
	local targetAccount = getAccountForPlayer(target)
	if not targetAccount or targetAccount.organization then
		notifyPlayer(player, "Gracz należy już do organizacji.", "error")
		return
	end
	local invite = {
		id = organization.id,
		leaderId = account.id,
		name = organization.name,
		inviterName = account.username,
		expiresAt = getTickCount() + RPG_CONFIG.organization.invitationLifetimeMs,
		token = getTickCount(),
	}
	organizationInvites[target] = invite
	sendOrganizationInviteData(target)
	triggerClientEvent(target, "rpg:organizationInvitationNotice", resourceRoot, organization.name)
	local inviteToken = invite.token
	setTimer(function(targetPlayer, organizationId, token)
		local pending = organizationInvites[targetPlayer]
		if pending and pending.id == organizationId and pending.token == token then
			organizationInvites[targetPlayer] = nil
			sendOrganizationInviteData(targetPlayer)
		end
	end, RPG_CONFIG.organization.invitationLifetimeMs, 1, target, organization.id, inviteToken)
	notifyPlayer(player, "Zaproszenie pojawiło się w panelu organizacji gracza.", "success")
end

local function respondToOrganizationInvite(player, response)
	local account = getAccountForPlayer(player)
	local invite = organizationInvites[player]
	if not account or not invite or invite.expiresAt <= getTickCount() or account.organization then
		organizationInvites[player] = nil
		sendOrganizationInviteData(player)
		notifyPlayer(player, "To zaproszenie nie jest już ważne.", "error")
		return
	end
	if response == "decline" then
		organizationInvites[player] = nil
		sendOrganizationInviteData(player)
		notifyPlayer(player, "Odrzucono zaproszenie do organizacji.", "info")
		return
	end
	if response ~= "accept" or organizationInviteBusy[player] then return end
	organizationInviteBusy[player] = true
	async(function()
		local rows = awaitQuery(
			"SELECT o.id, o.name FROM organizations o JOIN organization_members m ON m.organization_id=o.id WHERE o.id=? AND m.account_id=? AND m.member_rank='leader' LIMIT 1",
			invite.id,
			invite.leaderId
		)
		local currentInvite = organizationInvites[player]
		if not isElement(player) or currentInvite ~= invite or invite.expiresAt <= getTickCount() then
			organizationInviteBusy[player] = nil
			if isElement(player) and currentInvite == invite then
				organizationInvites[player] = nil
				sendOrganizationInviteData(player)
				notifyPlayer(player, "Zaproszenie wygasło.", "error")
			end
			return
		end
		local currentAccount = getAccountForPlayer(player)
		if not currentAccount or currentAccount.organization or not rows or not rows[1] then
			organizationInviteBusy[player] = nil
			organizationInvites[player] = nil
			sendOrganizationInviteData(player)
			notifyPlayer(player, "Nie można już dołączyć do tej organizacji.", "error")
			return
		end
		local result = awaitQuery(
			"INSERT INTO organization_members (organization_id, account_id, member_rank) VALUES (?, ?, 'member')",
			invite.id,
			currentAccount.id
		)
		organizationInviteBusy[player] = nil
		organizationInvites[player] = nil
		sendOrganizationInviteData(player)
		if result == false then
			notifyPlayer(player, "Nie udało się dołączyć do organizacji.", "error")
			return
		end
		setOrganizationForPlayer(player, { id = tonumber(invite.id), name = rows[1].name, rank = "member" })
		trackAchievementProgress(player, "organization_join", 1)
		publishSocialUpdate(player)
		notifyPlayer(player, "Dołączono do organizacji.", "success")
	end)
end

local function sendOrganizationRosterData(player)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization then
		if isElement(player) then
			triggerClientEvent(player, "rpg:organizationRosterData", resourceRoot, { members = {}, canManage = false })
		end
		return
	end
	async(function()
		local rows = awaitQuery(
			[[SELECT m.account_id AS id, a.username, m.member_rank,
				DATE_FORMAT(m.joined_at, '%d.%m.%Y') AS joined_at, viewer.member_rank AS viewer_rank
				FROM organization_members m
				JOIN accounts a ON a.id=m.account_id
				JOIN organization_members viewer ON viewer.organization_id=m.organization_id AND viewer.account_id=?
				WHERE m.organization_id=?
				ORDER BY (m.member_rank='leader') DESC, a.username]],
			account.id,
			organization.id
		)
		if not isElement(player) then return end
		local members = {}
		for _, row in ipairs(rows or {}) do
			members[#members + 1] = {
				id = tonumber(row.id),
				username = row.username,
				rank = row.member_rank,
				joinedAt = row.joined_at,
			}
		end
		triggerClientEvent(player, "rpg:organizationRosterData", resourceRoot, {
			organizationId = tonumber(organization.id),
			members = members,
			canManage = rows and rows[1] and rows[1].viewer_rank == "leader" or false,
		})
	end)
end

local function removeOrganizationMember(player, targetId)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	targetId = tonumber(targetId)
	if not account or not organization or organization.rank ~= "leader" then
		notifyPlayer(player, "Tylko lider może zarządzać składem organizacji.", "error")
		return
	end
	if not targetId or targetId ~= math.floor(targetId) or targetId == tonumber(account.id) then return end
	if organizationManagementBusy[player] or not checkRateLimit(player, "organizationManagement", RPG_CONFIG.organization.managementCooldownMs) then return end
	organizationManagementBusy[player] = true
	async(function()
		local _, affected = awaitQuery(
			[[DELETE target FROM organization_members target
				JOIN organization_members leader ON leader.organization_id=target.organization_id
					AND leader.account_id=? AND leader.member_rank='leader'
				WHERE target.organization_id=? AND target.account_id=? AND target.member_rank='member']],
			account.id,
			organization.id,
			targetId
		)
		organizationManagementBusy[player] = nil
		if (tonumber(affected) or 0) < 1 then
			if isElement(player) then notifyPlayer(player, "Nie znaleziono członka do usunięcia.", "error") end
			return
		end
		local targetPlayer, targetAccount = findOnlineAccount(targetId)
		if targetAccount and targetAccount.organization and tonumber(targetAccount.organization.id) == tonumber(organization.id) then
			revokeOrganizationVehicleAccess(targetPlayer, organization.id)
			setOrganizationForPlayer(targetPlayer, false)
			publishSocialUpdate(targetPlayer)
			notifyPlayer(targetPlayer, "Lider usunął Cię z organizacji.", "error")
		end
		for _, memberPlayer in ipairs(getOnlinePlayersByOrganizationId(organization.id)) do
			sendOrganizationRosterData(memberPlayer)
		end
		if isElement(player) then
			notifyPlayer(player, "Członek został usunięty z organizacji.", "success")
		end
	end)
end

local function sendOrganizationTreasuryData(player)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization then
		if isElement(player) then
			triggerClientEvent(player, "rpg:organizationTreasuryData", resourceRoot, {
				balanceCents = 0,
				transactions = {},
				canWithdraw = false,
			})
		end
		return
	end
	async(function()
		awaitQuery("INSERT IGNORE INTO organization_treasury (organization_id) VALUES (?)", organization.id)
		local rows = awaitQuery(
			[[SELECT t.balance, m.member_rank FROM organization_members m
				JOIN organization_treasury t ON t.organization_id=m.organization_id
				WHERE m.organization_id=? AND m.account_id=? LIMIT 1]],
			organization.id,
			account.id
		)
		if not isElement(player) then return end
		if not rows or not rows[1] then
			triggerClientEvent(player, "rpg:organizationTreasuryData", resourceRoot, {
				balanceCents = 0,
				transactions = {},
				canWithdraw = false,
			})
			return
		end
		local history = awaitQuery(
			[[SELECT tx.id, tx.transaction_type, tx.amount, a.username AS actor,
				DATE_FORMAT(tx.created_at, '%H:%i %d.%m') AS created_at
				FROM organization_treasury_transactions tx
				JOIN accounts a ON a.id=tx.account_id
				JOIN organization_members m ON m.organization_id=tx.organization_id AND m.account_id=?
				WHERE tx.organization_id=? ORDER BY tx.id DESC LIMIT 15]],
			account.id,
			organization.id
		)
		if not isElement(player) then return end
		local transactions = {}
		for _, row in ipairs(history or {}) do
			transactions[#transactions + 1] = {
				id = tonumber(row.id),
				type = row.transaction_type,
				amountCents = centsFromDecimal(row.amount),
				actor = row.actor,
				time = row.created_at,
			}
		end
		triggerClientEvent(player, "rpg:organizationTreasuryData", resourceRoot, {
			balanceCents = centsFromDecimal(rows[1].balance),
			transactions = transactions,
			canWithdraw = rows[1].member_rank == "leader",
		})
	end)
end

local function transferOrganizationTreasury(player, payload)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	local direction, rawAmount = tostring(payload or ""):match("^([a-z]+)|(%d+)$")
	local amount = math.floor(tonumber(rawAmount) or 0)
	if not account or not organization or (direction ~= "deposit" and direction ~= "withdraw") then return end
	if amount <= 0 or amount > RPG_CONFIG.gameplay.limits.bankTransferCents then
		notifyPlayer(player, "Podaj poprawną kwotę w groszach.", "error")
		return
	end
	if direction == "withdraw" and organization.rank ~= "leader" then
		notifyPlayer(player, "Wypłaty ze skarbca może wykonywać tylko lider.", "error")
		return
	end
	if organizationTreasuryBusy[player] or not checkRateLimit(player, "organizationTreasury", RPG_CONFIG.organization.treasuryCooldownMs) then return end
	organizationTreasuryBusy[player] = true
	async(function()
		local members = awaitQuery(
			"SELECT member_rank FROM organization_members WHERE organization_id=? AND account_id=? LIMIT 1",
			organization.id,
			account.id
		)
		if not isElement(player) or not members or not members[1] then
			organizationTreasuryBusy[player] = nil
			if isElement(player) then notifyPlayer(player, "Nie należysz już do tej organizacji.", "error") end
			return
		end
		if direction == "withdraw" and members[1].member_rank ~= "leader" then
			organizationTreasuryBusy[player] = nil
			notifyPlayer(player, "Wypłaty ze skarbca może wykonywać tylko lider.", "error")
			return
		end
		awaitQuery("INSERT IGNORE INTO organization_treasury (organization_id) VALUES (?)", organization.id)
		local result, affected
		if direction == "deposit" then
			result, affected = awaitQuery(
				[[UPDATE accounts a
					JOIN organization_treasury t ON t.organization_id=?
					JOIN organization_members m ON m.organization_id=t.organization_id AND m.account_id=a.id
					SET a.money=a.money-?, t.balance=t.balance+?
					WHERE a.id=? AND a.money>=?]],
				organization.id,
				moneyToDatabase(amount),
				moneyToDatabase(amount),
				account.id,
				moneyToDatabase(amount)
			)
		else
			result, affected = awaitQuery(
				[[UPDATE accounts a
					JOIN organization_treasury t ON t.organization_id=?
					JOIN organization_members m ON m.organization_id=t.organization_id AND m.account_id=a.id
					SET a.money=a.money+?, t.balance=t.balance-?
					WHERE a.id=? AND t.balance>=? AND m.member_rank='leader']],
				organization.id,
				moneyToDatabase(amount),
				moneyToDatabase(amount),
				account.id,
				moneyToDatabase(amount)
			)
		end
		if result == false or (tonumber(affected) or 0) < 1 then
			organizationTreasuryBusy[player] = nil
			if isElement(player) then
				notifyPlayer(player, direction == "deposit" and "Brakuje gotówki na wpłatę." or "Skarbiec nie ma takiego salda.", "error")
			end
			return
		end
		local moneyDelta = direction == "deposit" and -amount or amount
		if isElement(player) then
			updateOnlineMoney(player, account, moneyDelta, direction == "deposit" and "wpłata do skarbca organizacji" or "wypłata ze skarbca organizacji")
		else
			account.moneyCents = math.max(0, account.moneyCents + moneyDelta)
		end
		awaitQuery(
			"INSERT INTO organization_treasury_transactions (organization_id, account_id, transaction_type, amount) VALUES (?, ?, ?, ?)",
			organization.id,
			account.id,
			direction,
			moneyToDatabase(amount)
		)
		for _, memberPlayer in ipairs(getOnlinePlayersByOrganizationId(organization.id)) do
			sendOrganizationTreasuryData(memberPlayer)
		end
		organizationTreasuryBusy[player] = nil
		if isElement(player) then
			notifyPlayer(player, direction == "deposit" and "Wpłata do skarbca zakończona." or "Wypłata ze skarbca zakończona.", "success")
		end
	end)
end

local function sendOrganizationChatData(player)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization then
		triggerClientEvent(player, "rpg:organizationChatData", resourceRoot, {
			organization = false,
			messages = {},
			maximumLength = RPG_CONFIG.organization.chatMaxLength,
			historyLimit = RPG_CONFIG.organization.chatHistoryLimit,
		})
		return
	end
	async(function()
		local rows = awaitQuery(
			([[SELECT m.id, a.username AS sender, m.message,
				DATE_FORMAT(m.sent_at, '%%H:%%i') AS sent_at
				FROM organization_messages m
				JOIN accounts a ON a.id=m.account_id
				JOIN organization_members om ON om.organization_id=m.organization_id
					AND om.account_id=?
				WHERE m.organization_id=?
				ORDER BY m.id DESC LIMIT %d]]):format(
				math.max(1, math.floor(RPG_CONFIG.organization.chatHistoryLimit))
			),
			account.id,
			organization.id
		)
		if not isElement(player) then return end
		local messages = {}
		for index = #(rows or {}), 1, -1 do
			local row = rows[index]
			messages[#messages + 1] = {
				id = tonumber(row.id),
				sender = row.sender,
				message = row.message,
				time = row.sent_at,
			}
		end
		triggerClientEvent(player, "rpg:organizationChatData", resourceRoot, {
			organization = organization.name,
			organizationId = tonumber(organization.id),
			messages = messages,
			maximumLength = RPG_CONFIG.organization.chatMaxLength,
			historyLimit = RPG_CONFIG.organization.chatHistoryLimit,
		})
	end)
end

local function sendOrganizationChatMessage(player, message)
	local account = getAccountForPlayer(player)
	local organization = account and account.organization
	if not account or not organization then
		notifyPlayer(player, "Czat jest dostępny tylko dla członków organizacji.", "error")
		return
	end
	if organizationChatBusy[player] or not checkRateLimit(player, "organizationChat", RPG_CONFIG.organization.chatCooldownMs) then return end
	message = tostring(message or ""):gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	local messageLength = utf8 and utf8.len and utf8.len(message) or #message
	if message == "" or not messageLength or messageLength > RPG_CONFIG.organization.chatMaxLength then
		notifyPlayer(player, ("Wiadomość musi mieć od 1 do %d znaków."):format(RPG_CONFIG.organization.chatMaxLength), "error")
		return
	end
	organizationChatBusy[player] = true
	async(function()
		local membership = awaitQuery(
			"SELECT 1 AS member FROM organization_members WHERE organization_id=? AND account_id=? LIMIT 1",
			organization.id,
			account.id
		)
		if not isElement(player) or not membership or not membership[1] then
			organizationChatBusy[player] = nil
			if isElement(player) then notifyPlayer(player, "Nie należysz już do tej organizacji.", "error") end
			return
		end
		local result, _, messageId = awaitQuery(
			"INSERT INTO organization_messages (organization_id, account_id, message) VALUES (?, ?, ?)",
			organization.id,
			account.id,
			message
		)
		if result == false then
			organizationChatBusy[player] = nil
			if isElement(player) then notifyPlayer(player, "Nie udało się wysłać wiadomości.", "error") end
			return
		end
		local rows = awaitQuery(
			[[SELECT m.id, a.username AS sender, m.message,
				DATE_FORMAT(m.sent_at, '%H:%i') AS sent_at
				FROM organization_messages m JOIN accounts a ON a.id=m.account_id
				WHERE m.id=? AND m.organization_id=? LIMIT 1]],
			messageId,
			organization.id
		)
		local row = rows and rows[1]
		if not row then
			organizationChatBusy[player] = nil
			return
		end
		local payload = {
			id = tonumber(row.id),
			sender = row.sender,
			message = row.message,
			time = row.sent_at,
		}
		for _, memberPlayer in ipairs(getOnlinePlayersByOrganizationId(organization.id)) do
			triggerClientEvent(memberPlayer, "rpg:organizationChatMessage", resourceRoot, payload)
		end
		organizationChatBusy[player] = nil
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "inviteOrganizationMember" then
		inviteOrganizationMember(player, value)
	elseif action == "respondOrganizationInvite" then
		respondToOrganizationInvite(player, tostring(value or ""))
	elseif action == "refreshOrganizationInvites" then
		sendOrganizationInviteData(player)
	elseif action == "refreshOrganizationChat" then
		if not checkRateLimit(player, "organizationPanelRefresh", 1000) then return end
		sendOrganizationChatData(player)
		sendOrganizationRosterData(player)
		sendOrganizationTreasuryData(player)
	elseif action == "removeOrganizationMember" then
		removeOrganizationMember(player, value)
	elseif action == "refreshOrganizationTreasury" then
		if not checkRateLimit(player, "organizationTreasuryRefresh", 1000) then return end
		sendOrganizationTreasuryData(player)
	elseif action == "transferOrganizationTreasury" then
		transferOrganizationTreasury(player, value)
	elseif action == "sendOrganizationChatMessage" then
		sendOrganizationChatMessage(player, value)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	organizationInvites[source] = nil
	organizationInviteBusy[source] = nil
	organizationChatBusy[source] = nil
	organizationTreasuryBusy[source] = nil
	organizationManagementBusy[source] = nil
	propertySpawnBusy[source] = nil
	setPlayerPropertyAccess(source, nil)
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
