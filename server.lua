activeJobs = {}
local rateLimits = {}
local lastSentProfileSnapshots = setmetatable({}, { __mode = "k" })
local farmRawShopItems = { wheat = true, corn = true, tomato = true, potato = true, strawberry = true, pumpkin = true, carrot = true, onion = true, grape = true, sunflower = true, cotton = true }

local function copyProfileValue(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, entry in pairs(value) do copy[key] = copyProfileValue(entry) end
	return copy
end

local function profileValuesEqual(first, second)
	if first == second then return true end
	if type(first) ~= "table" or type(second) ~= "table" then return false end
	for key, value in pairs(first) do
		if second[key] == nil or not profileValuesEqual(value, second[key]) then return false end
	end
	for key in pairs(second) do
		if first[key] == nil then return false end
	end
	return true
end

function notifyPlayer(player, message, kind)
	if isElement(player) then
		triggerClientEvent(player, "rpg:notify", resourceRoot, tostring(message), kind or "info")
	end
end

function isPlayerLoggedIn(player)
	return isElement(player) and getAccountForPlayer(player) ~= false
end

function checkRateLimit(player, name, milliseconds)
	local now = getTickCount()
	rateLimits[player] = rateLimits[player] or {}
	if (rateLimits[player][name] or 0) > now then
		return false
	end
	rateLimits[player][name] = now + milliseconds
	return true
end

function distanceFromPoint(player, point)
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, point[1], point[2], point[3])
end

function moneyToDatabase(cents)
	cents = math.max(0, math.floor(tonumber(cents) or 0))
	return ("%d.%02d"):format(math.floor(cents / 100), cents % 100)
end

function getPlayerProfile(player, compact)
	local account = getAccountForPlayer(player)
	if not account then
		return false
	end

	local job = activeJobs[player]
	local jobCatalog = {}
	if not compact then
	for key, definition in pairs(RPG_CONFIG.jobs) do
		jobCatalog[#jobCatalog + 1] = {
			key = key,
			label = definition.label,
			level = definition.level,
			pay = definition.pay,
			description = definition.description,
			cooperative = definition.cooperative == true,
			workMode = definition.workMode == true,
			tasksPerShift = tonumber(definition.tasksPerShift) or 0,
			start = definition.start,
			requiredFaction = definition.requiredFaction,
			businessShiftType = definition.businessShiftType,
		}
	end
	table.sort(jobCatalog, function(first, second)
		if first.level == second.level then
			return first.label < second.label
		end
		return first.level < second.level
	end)
	end
	local jobSkills = {}
	for key, skill in pairs(account.jobSkills or {}) do
		jobSkills[#jobSkills + 1] = {
			job_key = key,
			job_level = tonumber(skill.level) or 1,
			job_experience = tonumber(skill.experience) or 0,
			completed_runs = tonumber(skill.completedRuns) or 0,
			total_earned = tonumber(skill.totalEarned) or 0,
		}
	end

	local shopItems = {}
	if not compact then
	for key, item in pairs(RPG_CONFIG.itemCatalog) do
		-- Farm goods must come from real farms and player-run shops, not an infinite NPC shelf.
		if not key:match("^farm_") and not key:match("^seed_") and not farmRawShopItems[key] then
		local description = item.description
		if RPG_CONFIG.survival.enabled and key == "water" then
			description = ("Odnawia pragnienie o %d pkt."):format(RPG_CONFIG.survival.consumption.water)
		elseif RPG_CONFIG.survival.enabled and key == "sandwich" then
			description = ("Odnawia głód o %d pkt."):format(RPG_CONFIG.survival.consumption.sandwich)
		end
		shopItems[#shopItems + 1] = {
			key = key,
			label = item.label,
			price = item.price,
			description = description,
		}
		end
	end
	table.sort(shopItems, function(first, second)
		return first.label < second.label
	end)
	end

	local clothingCatalog = {}
	if not compact then
	for _, outfit in ipairs(RPG_CONFIG.clothingCatalog) do
		clothingCatalog[#clothingCatalog + 1] = {
			model = outfit.model,
			label = outfit.label,
			price = outfit.price,
		}
	end
	table.sort(clothingCatalog, function(first, second)
		return first.model < second.model
	end)
	end

	local factionCatalog = {}
	if not compact then
	for key, definition in pairs(RPG_CONFIG.factions) do
		if type(definition) == "table" and definition.label then
			factionCatalog[key] = definition.label
		end
	end
	end
	local profile = {
		serverName = RPG_CONFIG.serverName,
		controls = RPG_CONFIG.controls,
		ui = RPG_CONFIG.ui,
		accountSettings = RPG_CONFIG.account,
		presentation = RPG_CONFIG.presentation,
		username = account.username,
		moneyCents = account.moneyCents,
		level = account.level,
		experience = account.experience,
		faction = account.faction or false,
		onDuty = account.faction and isPlayerOnFactionDuty(player, account.faction) or false,
		factionSettings = {
			radioMessageMaxLength = RPG_CONFIG.factions.radioMessageMaxLength,
		},
		needs = account.needs or { hunger = 100, thirst = 100 },
		licenses = account.licenses,
		inventory = account.inventory,
		vehicles = account.vehicles,
		wardrobe = account.wardrobe,
		skin = account.skin or false,
		bankCents = account.bankCents or 0,
		properties = account.properties or {},
		organization = account.organization or false,
		job = job and job.key or false,
		jobWorkProgress = job and job.workMode and {
			label = RPG_CONFIG.jobs[job.key] and RPG_CONFIG.jobs[job.key].label or job.key,
			done = tonumber(job.taskCount) or 0,
			total = tonumber(RPG_CONFIG.jobs[job.key] and RPG_CONFIG.jobs[job.key].tasksPerShift) or 0,
			airportTask = type(getAirportGroundTaskForPlayer) == "function" and getAirportGroundTaskForPlayer(player) or false,
			warehouseTask = type(getWarehouseSortingTaskForPlayer) == "function" and getWarehouseSortingTaskForPlayer(player) or false,
		} or false,
		adminRank = account.adminRank or 0,
		jobCatalog = jobCatalog,
		jobSkills = jobSkills,
		skillCatalog = RPG_CONFIG.skills.catalog,
		skillProgress = account.skillProgress or {},
		skillExperiencePerLevel = RPG_CONFIG.skills.experiencePerLevel,
		jobExperiencePerLevel = RPG_CONFIG.skills.jobExperiencePerLevel,
		skillMaximumLevel = RPG_CONFIG.skills.maximumLevel,
		shopItems = shopItems,
		clothingCatalog = clothingCatalog,
		factionCatalog = factionCatalog,
		vehiclePriceCents = RPG_CONFIG.vehicleDealer.purchasePrice,
		licenseFeeCents = RPG_CONFIG.drivingLicense.fee * 100,
		tuningPrices = {
			repair = RPG_CONFIG.tuning.repairPrice,
			upgrade = RPG_CONFIG.tuning.upgradePrice,
			paint = RPG_CONFIG.tuning.paintPrice,
		},
		defaultUpgradeId = RPG_CONFIG.tuning.defaultUpgradeId,
		themeColors = {
			primary = RPG_CONFIG.theme.primary,
			secondary = RPG_CONFIG.theme.secondary,
			opacity = RPG_CONFIG.theme.opacity,
			palette = RPG_CONFIG.presentation.palette,
		},
	}
	if compact then
		profile.serverName = nil
		profile.controls = nil
		profile.ui = nil
		profile.accountSettings = nil
		profile.presentation = nil
		profile.factionSettings = nil
		profile.jobCatalog = nil
		profile.skillCatalog = nil
		profile.skillExperiencePerLevel = nil
		profile.jobExperiencePerLevel = nil
		profile.skillMaximumLevel = nil
		profile.shopItems = nil
		profile.clothingCatalog = nil
		profile.factionCatalog = nil
		profile.vehiclePriceCents = nil
		profile.licenseFeeCents = nil
		profile.tuningPrices = nil
		profile.defaultUpgradeId = nil
		profile.themeColors = nil
	end
	return profile
end

function sendPlayerProfile(player)
	local profile = getPlayerProfile(player, true)
	if not profile or not isElement(player) then return false end
	local snapshot = lastSentProfileSnapshots[player] or {}
	local delta = {}
	for key, value in pairs(profile) do
		if not profileValuesEqual(snapshot[key], value) then
			delta[key] = value
			snapshot[key] = copyProfileValue(value)
		end
	end
	lastSentProfileSnapshots[player] = snapshot
	if next(delta) then triggerClientEvent(player, "rpg:profile", resourceRoot, delta) end
	return true
end

function savePlayerAccount(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	async(function()
		awaitQuery(
			"UPDATE accounts SET money=?, level=?, experience=?, faction=?, last_ip=?, last_serial=? WHERE id=?",
			moneyToDatabase(account.moneyCents),
			account.level,
			account.experience,
			account.faction or nil,
			getPlayerIP(player),
			getPlayerSerial(player),
			account.id
		)
		if account.needs then
			awaitQuery(
				[[INSERT INTO account_needs (account_id, hunger, thirst) VALUES (?, ?, ?)
					ON DUPLICATE KEY UPDATE hunger=VALUES(hunger), thirst=VALUES(thirst)]],
				account.id,
				account.needs.hunger,
				account.needs.thirst
			)
		end
	end)
	saveInventoryForPlayer(player)
end

local function appendCaseAssignments(assignments, params, accountId, value)
	assignments[#assignments + 1] = "WHEN ? THEN ?"
	params[#params + 1] = accountId
	params[#params + 1] = value
end

local function savePlayerAccountsBatch(players)
	local accountRows, needRows, inventoryRows = {}, {}, {}
	for _, player in ipairs(players) do
		local account = isElement(player) and getAccountForPlayer(player)
		if account then
			accountRows[#accountRows + 1] = {
				id = tonumber(account.id),
				money = moneyToDatabase(account.moneyCents),
				level = tonumber(account.level) or 1,
				experience = tonumber(account.experience) or 0,
				faction = account.faction or "",
				ip = getPlayerIP(player),
				serial = getPlayerSerial(player),
			}
			if account.needs then
				needRows[#needRows + 1] = {
					id = tonumber(account.id),
					hunger = tonumber(account.needs.hunger) or 100,
					thirst = tonumber(account.needs.thirst) or 100,
				}
			end
			for itemName, amount in pairs(account.inventory or {}) do
				amount = math.floor(tonumber(amount) or 0)
				if type(itemName) == "string" and #itemName > 0 and #itemName <= 32 and amount > 0 then
					inventoryRows[#inventoryRows + 1] = { accountId = account.id, itemName = itemName, amount = amount }
				end
			end
		end
	end
	if #accountRows == 0 then return end

	local requests = {}
	local accountParams, accountIds = {}, {}
	local fields = {
		{ column = "money", key = "money" },
		{ column = "level", key = "level" },
		{ column = "experience", key = "experience" },
		{ column = "faction", key = "faction" },
		{ column = "last_ip", key = "ip" },
		{ column = "last_serial", key = "serial" },
	}
	local assignments = {}
	for _, field in ipairs(fields) do
		local cases = {}
		for _, row in ipairs(accountRows) do
			appendCaseAssignments(cases, accountParams, row.id, row[field.key])
		end
		assignments[#assignments + 1] = field.column .. "=CASE id " .. table.concat(cases, " ") .. " ELSE " .. field.column .. " END"
	end
	for _, row in ipairs(accountRows) do
		accountIds[#accountIds + 1] = "?"
		accountParams[#accountParams + 1] = row.id
	end
	requests[#requests + 1] = {
		sql = "UPDATE accounts SET " .. table.concat(assignments, ",") .. " WHERE id IN (" .. table.concat(accountIds, ",") .. ")",
		params = accountParams,
	}

	if #needRows > 0 then
		local values, params = {}, {}
		for _, row in ipairs(needRows) do
			values[#values + 1] = "(?,?,?)"
			params[#params + 1] = row.id
			params[#params + 1] = row.hunger
			params[#params + 1] = row.thirst
		end
		requests[#requests + 1] = {
			sql = "INSERT INTO account_needs (account_id,hunger,thirst) VALUES " .. table.concat(values, ",") ..
				" ON DUPLICATE KEY UPDATE hunger=VALUES(hunger),thirst=VALUES(thirst)",
			params = params,
		}
	end

	local inventoryBatches = buildInventoryUpsertBatches(inventoryRows)

	async(function()
		local results = awaitQueries(requests)
		if results == false then
			outputDebugString("[San Andreas RPG] Zapis paczki kont nie powiodl sie; kolejny autosave ponowi zapis.", 2)
			return
		end
		for _, inventoryBatch in ipairs(inventoryBatches) do
			if awaitQuery(inventoryBatch.sql, unpack(inventoryBatch.params)) == false then
				outputDebugString("[San Andreas RPG] Zapis ekwipunku przerwany; kolejny autosave ponowi brakujace dane.", 2)
				return
			end
		end
	end)
end

local pendingQuitAccountSaves, quitAccountSaveRunning = {}, false

function queuePlayerAccountQuitSave(player)
	local account = getAccountForPlayer(player)
	if not account then return false end
	local inventory = {}
	for itemName, amount in pairs(account.inventory or {}) do
		inventory[itemName] = math.max(0, math.floor(tonumber(amount) or 0))
	end
	local accountId = tonumber(account.id)
	pendingQuitAccountSaves[accountId] = {
		id = accountId,
		money = moneyToDatabase(account.moneyCents),
		level = tonumber(account.level) or 1,
		experience = tonumber(account.experience) or 0,
		faction = account.faction or "",
		ip = getPlayerIP(player),
		serial = getPlayerSerial(player),
		needs = account.needs and {
			hunger = tonumber(account.needs.hunger) or 100,
			thirst = tonumber(account.needs.thirst) or 100,
		} or false,
		inventory = inventory,
	}
	return true
end

local function flushQuitAccountSaveBatch()
	if quitAccountSaveRunning or not next(pendingQuitAccountSaves) or not getDatabaseRuntimeMetrics().databaseReady then return end
	local batch, ids = {}, {}
	for accountId, snapshot in pairs(pendingQuitAccountSaves) do
		batch[#batch + 1], ids[#ids + 1] = snapshot, accountId
		if #batch >= 25 then break end
	end
	if #batch == 0 then return end
	quitAccountSaveRunning = true
	async(function()
		local assignments, accountParams, idSlots = {}, {}, {}
		local fields = {
			{ column = "money", key = "money" }, { column = "level", key = "level" },
			{ column = "experience", key = "experience" }, { column = "faction", key = "faction" },
			{ column = "last_ip", key = "ip" }, { column = "last_serial", key = "serial" },
		}
		for _, field in ipairs(fields) do
			local cases = {}
			for _, row in ipairs(batch) do appendCaseAssignments(cases, accountParams, row.id, row[field.key]) end
			assignments[#assignments + 1] = field.column .. "=CASE id " .. table.concat(cases, " ") .. " ELSE " .. field.column .. " END"
		end
		for _, accountId in ipairs(ids) do idSlots[#idSlots + 1] = "?" accountParams[#accountParams + 1] = accountId end
		local requests = { {
			sql = "UPDATE accounts SET " .. table.concat(assignments, ",") .. " WHERE id IN (" .. table.concat(idSlots, ",") .. ")",
			params = accountParams,
		} }
		local needSlots, needParams, inventoryRows = {}, {}, {}
		for _, row in ipairs(batch) do
			if row.needs then
				needSlots[#needSlots + 1] = "(?,?,?)"
				needParams[#needParams + 1] = row.id
				needParams[#needParams + 1] = row.needs.hunger
				needParams[#needParams + 1] = row.needs.thirst
			end
			for itemName, amount in pairs(row.inventory) do
				if type(itemName) == "string" and #itemName > 0 and #itemName <= 32 and amount > 0 then
					inventoryRows[#inventoryRows + 1] = { accountId = row.id, itemName = itemName, amount = amount }
				end
			end
		end
		if #needSlots > 0 then
			requests[#requests + 1] = {
				sql = "INSERT INTO account_needs (account_id,hunger,thirst) VALUES " .. table.concat(needSlots, ",") ..
					" ON DUPLICATE KEY UPDATE hunger=VALUES(hunger),thirst=VALUES(thirst)", params = needParams,
			}
		end
		local results = awaitQueries(requests)
		if results == false then
			outputDebugString("[San Andreas RPG] Zapis paczki wylogowanych kont nie powiódł się; kolejka ponowi zapis.", 2)
			quitAccountSaveRunning = false
			return
		end
		local deleteResult = awaitQuery("DELETE FROM inventory_items WHERE account_id IN (" .. table.concat(idSlots, ",") .. ")", unpack(ids))
		if deleteResult == false then
			quitAccountSaveRunning = false
			return
		end
		for _, inventoryBatch in ipairs(buildInventoryUpsertBatches(inventoryRows)) do
			local inventoryResult = awaitQuery(inventoryBatch.sql, unpack(inventoryBatch.params))
			if inventoryResult == false then
				quitAccountSaveRunning = false
				return
			end
		end
		for index, accountId in ipairs(ids) do
			if pendingQuitAccountSaves[accountId] == batch[index] then pendingQuitAccountSaves[accountId] = nil end
		end
		quitAccountSaveRunning = false
		if next(pendingQuitAccountSaves) then setTimer(flushQuitAccountSaveBatch, 100, 1) end
	end)
end

setTimer(flushQuitAccountSaveBatch, 250, 0)

local function flushPendingQuitAccountSavesImmediately()
	for _, snapshot in pairs(pendingQuitAccountSaves) do
		executeQueryImmediately([[UPDATE accounts SET money=?,level=?,experience=?,faction=?,last_ip=?,last_serial=? WHERE id=?]],
			snapshot.money, snapshot.level, snapshot.experience, snapshot.faction, snapshot.ip, snapshot.serial, snapshot.id)
		if snapshot.needs then
			executeQueryImmediately([[INSERT INTO account_needs (account_id,hunger,thirst) VALUES (?,?,?)
				ON DUPLICATE KEY UPDATE hunger=VALUES(hunger),thirst=VALUES(thirst)]],
				snapshot.id, snapshot.needs.hunger, snapshot.needs.thirst)
		end
		executeQueryImmediately("DELETE FROM inventory_items WHERE account_id=?", snapshot.id)
		local inventoryRows = {}
		for itemName, amount in pairs(snapshot.inventory or {}) do
			inventoryRows[#inventoryRows + 1] = { accountId = snapshot.id, itemName = itemName, amount = amount }
		end
		for _, inventoryBatch in ipairs(buildInventoryUpsertBatches(inventoryRows)) do
			executeQueryImmediately(inventoryBatch.sql, unpack(inventoryBatch.params))
		end
	end
end

addEvent("rpg:serverAction", true)
addEventHandler("rpg:serverAction", resourceRoot, function(action, argument)
	local player = client
	if not isElement(player) or type(action) ~= "string" then
		return
	end
	if action == "serverInfo" then
		triggerClientEvent(
			player,
			"rpg:serverInfo",
			resourceRoot,
			RPG_CONFIG.serverName,
			RPG_CONFIG.controls,
			RPG_CONFIG.presentation,
			RPG_CONFIG.ui,
			RPG_CONFIG.account,
			RPG_CONFIG.phone,
			RPG_CONFIG.theme,
			RPG_CONFIG.roleplay,
			RPG_CONFIG.crime,
			RPG_CONFIG.propertyRentals
		)
		return
	end
	if not isPlayerLoggedIn(player) then
		return
	end
	if action == "requestRuntimeMetrics" then
		local account = getAccountForPlayer(player)
		if not account or (tonumber(account.adminRank) or 0) < 2
			or not checkRateLimit(player, "runtimeMetrics", 2000) then return end
		async(function()
			local history = awaitReadQuery(
				[[SELECT captured_at,online_players,max_players,active_queries,queries_per_minute,
					failed_queries,average_latency_ms,max_latency_ms
					FROM server_runtime_metrics ORDER BY id DESC LIMIT 60]]
			)
			if isElement(player) then
				triggerClientEvent(player, "rpg:runtimeMetricsData", resourceRoot,
					getDatabaseRuntimeMetrics(), history or {})
			end
		end)
		return
	end

	if action == "open" then
		sendPlayerProfile(player)
		return
	end

	triggerEvent("rpg:internalAction", resourceRoot, player, action, argument)
end)

addEventHandler("onResourceStart", resourceRoot, function()
	local targetSlots = math.max(1, tonumber(RPG_CONFIG.gameplay.runtime.targetPlayerSlots) or 500)
	local configuredSlots = tonumber(getServerConfigSetting("maxplayers")) or tonumber(getMaxPlayers())
	if configuredSlots and configuredSlots < targetSlots then
		outputDebugString(("[RPG] Skonfiguruj maxplayers=%d w mtaserver.conf; aktualny limit to %d."):format(
			targetSlots,
			configuredSlots
		), 2)
	end
	for key, shop in pairs(RPG_CONFIG.shops) do
		local position = shop.position
		local style = RPG_CONFIG.presentation.markers.shop
		local variant = RPG_CONFIG.presentation.markers.shopVariants[key]
		local color = variant and variant.color or style.color
		local blipIcon = variant and variant.blipIcon or style.blipIcon

		createMarker(
			position[1],
			position[2],
			position[3] - 1,
			"cylinder",
			style.radius,
			color[1],
			color[2],
			color[3],
			style.alpha
		)
		createBlip(
			position[1],
			position[2],
			position[3],
			blipIcon,
			style.blipSize,
			color[1],
			color[2],
			color[3],
			255,
			0,
			style.blipDistance
		)
	end

	local school = RPG_CONFIG.drivingLicense.school
	local schoolStyle = RPG_CONFIG.presentation.markers.drivingSchool
	createMarker(
		school.x, school.y, school.z - 1, "cylinder", schoolStyle.radius,
		schoolStyle.color[1], schoolStyle.color[2], schoolStyle.color[3], schoolStyle.alpha
	)
	createBlip(
		school.x, school.y, school.z, schoolStyle.blipIcon, schoolStyle.blipSize,
		schoolStyle.color[1], schoolStyle.color[2], schoolStyle.color[3],
		255, 0, schoolStyle.blipDistance
	)

	for _, job in pairs(RPG_CONFIG.jobs) do
		local style = RPG_CONFIG.presentation.markers.jobStart
		createMarker(
			job.start[1],
			job.start[2],
			job.start[3] - 1,
			"cylinder",
			style.radius,
			style.color[1],
			style.color[2],
			style.color[3],
			style.alpha
		)
	end
end)

addEventHandler("onPlayerJoin", root, function()
	local player = source
	setPlayerHudComponentVisible(player, "all", false)
	setTimer(function()
		if isElement(player) then
			triggerClientEvent(player, "rpg:showAuth", resourceRoot, RPG_CONFIG.serverName)
		end
	end, RPG_CONFIG.gameplay.runtime.initialAuthDelayMs, 1)
end)

addEventHandler("onPlayerSpawn", root, function()
	setPlayerHudComponentVisible(source, "all", false)
end)

addEventHandler("onPlayerQuit", root, function()
	local player = source
	queuePlayerAccountQuitSave(player)
	queueOwnedVehiclesForQuit(player)
	cleanPlayerJob(player)
	cleanPlayerLicenseTrial(player)
	stopPlayerFactionDuty(player)
	clearAccountForPlayer(player)
	rateLimits[player] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	flushPendingQuitAccountSavesImmediately()
	for _, player in ipairs(getElementsByType("player")) do
		flushAccountForPlayer(player)
		flushOwnedVehiclesImmediately(player)
	end
end)

local function processAutosaveBatch(players, firstIndex)
	local runtime = RPG_CONFIG.gameplay.runtime
	local batchSize = math.max(1, math.min(50, math.floor(tonumber(runtime.autosaveBatchSize) or 10)))
	local lastIndex = math.min(#players, firstIndex + batchSize - 1)
	local batch = {}
	for index = firstIndex, lastIndex do
		local player = players[index]
		if isElement(player) and isPlayerLoggedIn(player) then
			batch[#batch + 1] = player
		end
	end
	if #batch > 0 then
		savePlayerAccountsBatch(batch)
		saveOwnedVehiclesForPlayers(batch)
	end
	if lastIndex < #players then
		local interval = math.max(100, math.floor(tonumber(runtime.autosaveBatchIntervalMs) or 500))
		setTimer(processAutosaveBatch, interval, 1, players, lastIndex + 1)
	end
end

setTimer(function()
	local players = {}
	for _, player in ipairs(getElementsByType("player")) do
		if isPlayerLoggedIn(player) then players[#players + 1] = player end
	end
	if #players > 0 then processAutosaveBatch(players, 1) end
end, RPG_CONFIG.autosaveMinutes * 60000, 0)

addEvent("rpg:databaseReady", false)
addEventHandler("rpg:databaseReady", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		triggerClientEvent(player, "rpg:showAuth", resourceRoot, RPG_CONFIG.serverName)
	end
end)

addCommandHandler("konto", function(player)
	if not isPlayerLoggedIn(player) then
		triggerClientEvent(player, "rpg:showAuth", resourceRoot, RPG_CONFIG.serverName)
		return
	end

	sendPlayerProfile(player)
	triggerClientEvent(player, "rpg:toggle", resourceRoot, true)
end)
