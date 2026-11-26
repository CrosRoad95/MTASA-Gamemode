local configFile = fileOpen("config.json", true)
if not configFile then
	error("Brak config.json w katalogu zasobu.")
end
local configJson = fileRead(configFile, fileGetSize(configFile))
fileClose(configFile)
RPG_CONFIG = configJson and fromJSON(configJson) or false
if type(RPG_CONFIG) ~= "table" then
	error("config.json zawiera nieprawidłowy JSON.")
end
if
	type(RPG_CONFIG.account) ~= "table"
	or RPG_CONFIG.account.maxUsername > RPG_CONFIG.account.databaseUsernameLength
	or RPG_CONFIG.account.databaseUsernameLength > 191
then
	error("Ustaw account.maxUsername nie większe niż account.databaseUsernameLength (maks. 191).")
end

local database
local readDatabases = {}
local readDatabaseCursor = 0
local readDatabaseCount = 0
local databaseReady = false
local readinessWaiters = {}
local accountsByPlayer = {}
local onlinePlayersByAccountId = {}
local onlinePlayersByUsername = {}
local onlinePlayersByOrganizationId = {}
local onlinePlayersByBusinessId = {}
local databaseMetrics = {
	active = 0, queued = 0, completed = 0, failed = 0, rejected = 0,
	totalLatencyMs = 0, maxLatencyMs = 0, totalQueueWaitMs = 0, queueWaitSamples = 0, maxQueueWaitMs = 0,
}
local databaseQueryQueue, databaseQueryQueueHead, databaseQueryQueueTail = {}, 1, 0
local dispatchingDatabaseQueue = false
local runtimeMetricsCleanupAt = 0
local lastDatabaseQueueOverflowLogAt = 0
local processMemorySnapshot = false
local processMemorySnapshotAt = -15000
vehicleMutationLocks = {}
local unpackArgs = unpack or table.unpack

addEvent("rpg:internalAction", false)
addEvent("rpg:databaseReady", false)

local function log(message, level)
	outputDebugString("[" .. tostring(RPG_CONFIG.serverName) .. "] " .. tostring(message), level or 3)
end

local function resume(thread, ...)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		log("Coroutine error: " .. tostring(err), 1)
	end
end

local function getMaxConcurrentDatabaseQueries()
	return math.max(1, math.min(256, math.floor(tonumber(RPG_CONFIG.database.maxConcurrentQueries) or 64)))
end

local function getMaxQueuedDatabaseQueries()
	return math.max(128, math.min(50000, math.floor(tonumber(RPG_CONFIG.database.maxQueuedQueries) or 4096)))
end

local startDatabaseQuery
local function dispatchQueuedDatabaseQueries()
	if dispatchingDatabaseQueue then return end
	dispatchingDatabaseQueue = true
	local maxConcurrent = getMaxConcurrentDatabaseQueries()
	while databaseMetrics.active < maxConcurrent and databaseQueryQueueHead <= databaseQueryQueueTail do
		local queuedJob = databaseQueryQueue[databaseQueryQueueHead]
		databaseQueryQueue[databaseQueryQueueHead] = nil
		databaseQueryQueueHead = databaseQueryQueueHead + 1
		databaseMetrics.queued = math.max(0, databaseMetrics.queued - 1)
		if queuedJob then startDatabaseQuery(queuedJob) end
	end
	if databaseQueryQueueHead > databaseQueryQueueTail then
		databaseQueryQueue, databaseQueryQueueHead, databaseQueryQueueTail = {}, 1, 0
	end
	dispatchingDatabaseQueue = false
end

startDatabaseQuery = function(job)
	databaseMetrics.active = databaseMetrics.active + 1
	local startedAt = getTickCount()
	if job.queuedAt then
		local queueWait = math.max(0, startedAt - job.queuedAt)
		databaseMetrics.totalQueueWaitMs = databaseMetrics.totalQueueWaitMs + queueWait
		databaseMetrics.queueWaitSamples = databaseMetrics.queueWaitSamples + 1
		databaseMetrics.maxQueueWaitMs = math.max(databaseMetrics.maxQueueWaitMs, queueWait)
	end
	local queryCallOk, queryHandle = pcall(dbQuery, function(handle)
		local rows, affected, insertId = dbPoll(handle, 0)
		local elapsed = math.max(0, getTickCount() - startedAt)
		databaseMetrics.active = math.max(0, databaseMetrics.active - 1)
		databaseMetrics.completed = databaseMetrics.completed + 1
		databaseMetrics.totalLatencyMs = databaseMetrics.totalLatencyMs + elapsed
		databaseMetrics.maxLatencyMs = math.max(databaseMetrics.maxLatencyMs, elapsed)
		if rows == false then databaseMetrics.failed = databaseMetrics.failed + 1 end
		dispatchQueuedDatabaseQueries()
		job.callback(rows, affected, insertId)
	end, job.connection, job.sql, unpackArgs(job.params, 1, job.params.n))
	if not queryCallOk or not queryHandle then
		if not queryCallOk then log("Nie udało się uruchomić zapytania MySQL: " .. tostring(queryHandle), 1) end
		local elapsed = math.max(0, getTickCount() - startedAt)
		databaseMetrics.active = math.max(0, databaseMetrics.active - 1)
		databaseMetrics.completed = databaseMetrics.completed + 1
		databaseMetrics.failed = databaseMetrics.failed + 1
		databaseMetrics.totalLatencyMs = databaseMetrics.totalLatencyMs + elapsed
		databaseMetrics.maxLatencyMs = math.max(databaseMetrics.maxLatencyMs, elapsed)
		dispatchQueuedDatabaseQueries()
		job.callback(false, 0, 0)
	end
end

local function submitDatabaseQuery(connection, sql, params, callback)
	local job = { connection = connection, sql = sql, params = params, callback = callback }
	local maxConcurrent = getMaxConcurrentDatabaseQueries()
	if databaseMetrics.active < maxConcurrent then
		startDatabaseQuery(job)
		return
	end
	if databaseMetrics.queued >= getMaxQueuedDatabaseQueries() then
		databaseMetrics.rejected = databaseMetrics.rejected + 1
		local now = getTickCount()
		if now - lastDatabaseQueueOverflowLogAt >= 10000 then
			lastDatabaseQueueOverflowLogAt = now
			log(("Przeciążenie MySQL: kolejka osiągnęła limit %d; odrzucono zapytanie. Sprawdź opóźnienia i pojemność bazy.")
				:format(getMaxQueuedDatabaseQueries()), 2)
		end
		job.callback(false, 0, 0)
		return
	end
	databaseQueryQueueTail = databaseQueryQueueTail + 1
	job.queuedAt = getTickCount()
	databaseQueryQueue[databaseQueryQueueTail] = job
	databaseMetrics.queued = databaseMetrics.queued + 1
end

function async(callback, ...)
	local args = { ... }
	local thread = coroutine.create(function()
		callback(unpackArgs(args))
	end)
	local ok, err = coroutine.resume(thread)
	if not ok then
		log("Coroutine start error: " .. tostring(err), 1)
	end
	return thread
end

local function awaitQueryOnConnection(connection, sql, params)
	local thread = coroutine.running()
	if not thread then error("awaitQuery must run inside async") end
	if not connection or not isElement(connection) then error("No MySQL connection is available") end
	submitDatabaseQuery(connection, sql, params, function(rows, affected, insertId)
		setTimer(function() resume(thread, rows, affected, insertId) end, 0, 1)
	end)
	return coroutine.yield()
end

function awaitQuery(sql, ...)
	local params = { n = select("#", ...), ... }
	return awaitQueryOnConnection(database, sql, params)
end

local function getReadDatabase()
	local count = readDatabaseCount
	if count == 0 then return database end
	for _ = 1, count do
		readDatabaseCursor = readDatabaseCursor % count + 1
		local connection = readDatabases[readDatabaseCursor]
		if connection and isElement(connection) then return connection end
	end
	return database
end

function awaitReadQuery(sql, ...)
	if type(sql) ~= "string" or not sql:match("^%s*[Ss][Ee][Ll][Ee][Cc][Tt]%s") then
		error("awaitReadQuery accepts SELECT statements only")
	end
	local params = { n = select("#", ...), ... }
	return awaitQueryOnConnection(getReadDatabase(), sql, params)
end

function awaitQueries(requests, readOnly)
	local thread = coroutine.running()
	if not thread then error("awaitQueries must run inside async") end
	if not database and not readOnly then error("No MySQL connection is available") end
	local count = #requests
	if count == 0 then return {} end
	if readOnly then
		for _, request in ipairs(requests) do
			if type(request.sql) ~= "string" or not request.sql:match("^%s*[Ss][Ee][Ll][Ee][Cc][Tt]%s") then
				error("awaitReadQueries accepts SELECT statements only")
			end
		end
	end
	local results, completed = {}, 0
	local function finish(index, rows, affected, insertId)
		results[index] = { rows = rows, affected = affected, insertId = insertId }
		completed = completed + 1
		if completed == count then
			setTimer(function() resume(thread, results) end, 0, 1)
		end
	end
	for index, request in ipairs(requests) do
		local params = request.params or {}
		local paramCount = tonumber(params.n) or #params
		local connection = readOnly and getReadDatabase() or database
		params.n = paramCount
		submitDatabaseQuery(connection, request.sql, params, function(rows, affected, insertId)
			finish(index, rows, affected, insertId)
		end)
	end
	local completedResults = coroutine.yield()
	for _, result in ipairs(completedResults) do
		if result.rows == false then return false, completedResults end
	end
	return completedResults
end

function awaitReadQueries(requests)
	return awaitQueries(requests, true)
end

function whenDatabaseReady(callback)
	if databaseReady then
		async(callback)
		return
	end
	readinessWaiters[#readinessWaiters + 1] = callback
end

function executeQueryImmediately(sql, ...)
	if not database then
		return false
	end
	local params = { n = select("#", ...), ... }
	return dbExec(database, sql, unpackArgs(params, 1, params.n))
end

function getDatabaseRuntimeMetrics()
	local completed = databaseMetrics.completed
	local function memoryMiB(bytes)
		return tonumber(bytes) and math.floor((tonumber(bytes) / 1048576) * 10 + 0.5) / 10 or nil
	end
	local now = getTickCount()
	if type(getProcessMemoryStats) == "function"
		and (now < processMemorySnapshotAt or now - processMemorySnapshotAt >= 15000) then
		local memory = getProcessMemoryStats()
		processMemorySnapshot = type(memory) == "table" and {
			resident = memoryMiB(memory.resident), private = memoryMiB(memory.private),
		} or false
		processMemorySnapshotAt = now
	end
	local availableReadConnections = 0
	for index = 1, readDatabaseCount do
		if readDatabases[index] and isElement(readDatabases[index]) then
			availableReadConnections = availableReadConnections + 1
		end
	end
	return {
		databaseReady = databaseReady,
		readConnections = availableReadConnections,
		activeQueries = databaseMetrics.active,
		queuedQueries = databaseMetrics.queued,
		averageQueueWaitMs = databaseMetrics.queueWaitSamples > 0
			and math.floor(databaseMetrics.totalQueueWaitMs / databaseMetrics.queueWaitSamples) or 0,
		maxQueueWaitMs = databaseMetrics.maxQueueWaitMs,
		queriesInWindow = completed,
		failedQueries = databaseMetrics.failed,
		rejectedQueries = databaseMetrics.rejected,
		residentMemoryMiB = processMemorySnapshot and processMemorySnapshot.resident or nil,
		privateMemoryMiB = processMemorySnapshot and processMemorySnapshot.private or nil,
		averageLatencyMs = completed > 0 and math.floor(databaseMetrics.totalLatencyMs / completed) or 0,
		maxLatencyMs = databaseMetrics.maxLatencyMs,
		playerCount = getPlayerCount(),
		maxPlayers = tonumber(getMaxPlayers()) or 0,
	}
end

function getAccountForPlayer(player)
	return isElement(player) and accountsByPlayer[player] or false
end

function getOnlinePlayerByAccountId(accountId)
	local id = tonumber(accountId)
	if not id then return false, false end
	local player = onlinePlayersByAccountId[id]
	if isElement(player) and accountsByPlayer[player] then return player, accountsByPlayer[player] end
	return false, false
end

function getOnlinePlayerByUsername(username)
	local key = tostring(username or ""):lower()
	local player = onlinePlayersByUsername[key]
	if key ~= "" and isElement(player) and accountsByPlayer[player] then return player end
	return false
end

local function updateOrganizationPlayerIndex(player, organizationId, add)
	organizationId = tonumber(organizationId)
	if not organizationId then return end
	local members = onlinePlayersByOrganizationId[organizationId]
	if add then
		members = members or {}
		onlinePlayersByOrganizationId[organizationId] = members
		members[player] = true
	elseif members then
		members[player] = nil
		if not next(members) then onlinePlayersByOrganizationId[organizationId] = nil end
	end
end

function setOrganizationForPlayer(player, organization)
	local account = getAccountForPlayer(player)
	if not account then return false end
	local previous = account.organization
	if previous and previous.id then updateOrganizationPlayerIndex(player, previous.id, false) end
	account.organization = type(organization) == "table" and organization or false
	if account.organization and account.organization.id then
		updateOrganizationPlayerIndex(player, account.organization.id, true)
	end
	return true
end

function getOnlinePlayersByOrganizationId(organizationId)
	local id = tonumber(organizationId)
	local members = id and onlinePlayersByOrganizationId[id]
	local players = {}
	for player in pairs(members or {}) do
		if isElement(player) and accountsByPlayer[player] then
			players[#players + 1] = player
		else
			members[player] = nil
		end
	end
	if members and not next(members) then onlinePlayersByOrganizationId[id] = nil end
	return players
end

local function updateBusinessPlayerIndex(player, businessId, add)
	businessId = tonumber(businessId)
	if not businessId then return end
	local members = onlinePlayersByBusinessId[businessId]
	if add then
		members = members or {}
		onlinePlayersByBusinessId[businessId] = members
		members[player] = true
	elseif members then
		members[player] = nil
		if not next(members) then onlinePlayersByBusinessId[businessId] = nil end
	end
end

function setBusinessForPlayer(player, business)
	local account = getAccountForPlayer(player)
	if not account then return false end
	local previous = account.business
	if previous and previous.id then updateBusinessPlayerIndex(player, previous.id, false) end
	account.business = type(business) == "table" and business or false
	if account.business and account.business.id then updateBusinessPlayerIndex(player, account.business.id, true) end
	return true
end

function getOnlinePlayersByBusinessId(businessId)
	local id = tonumber(businessId)
	local members = id and onlinePlayersByBusinessId[id]
	local players = {}
	for player in pairs(members or {}) do
		local account = isElement(player) and accountsByPlayer[player]
		if account and account.business and tonumber(account.business.id) == id then
			players[#players + 1] = player
		else
			members[player] = nil
		end
	end
	if members and not next(members) then onlinePlayersByBusinessId[id] = nil end
	return players
end

function getMoneyForPlayer(player)
	local account = getAccountForPlayer(player)
	return account and tonumber(account.moneyCents) or 0
end

function getInventoryForPlayer(player)
	local account = getAccountForPlayer(player)
	return account and account.inventory or {}
end

function getFactionForPlayer(player)
	local account = getAccountForPlayer(player)
	return account and account.faction or false
end

function getJobForPlayer(player)
	return activeJobs and activeJobs[player] or false
end

function getVehiclesForPlayer(player)
	local account = getAccountForPlayer(player)
	return account and account.vehicles or {}
end

function setAccountForPlayer(player, account)
	if not isElement(player) or type(account) ~= "table" then
		return false
	end
	local previous = accountsByPlayer[player]
	if previous and tonumber(previous.id) and onlinePlayersByAccountId[tonumber(previous.id)] == player then
		onlinePlayersByAccountId[tonumber(previous.id)] = nil
	end
	if previous and previous.username then
		local oldUsername = tostring(previous.username):lower()
		if onlinePlayersByUsername[oldUsername] == player then onlinePlayersByUsername[oldUsername] = nil end
	end
	if previous and previous.organization and previous.organization.id then
		updateOrganizationPlayerIndex(player, previous.organization.id, false)
	end
	if previous and previous.business and previous.business.id then
		updateBusinessPlayerIndex(player, previous.business.id, false)
	end
	accountsByPlayer[player] = account
	if tonumber(account.id) then onlinePlayersByAccountId[tonumber(account.id)] = player end
	if account.username then onlinePlayersByUsername[tostring(account.username):lower()] = player end
	if account.organization and account.organization.id then
		updateOrganizationPlayerIndex(player, account.organization.id, true)
	end
	if account.business and account.business.id then
		updateBusinessPlayerIndex(player, account.business.id, true)
	end
	setPlayerMoney(player, math.floor((tonumber(account.moneyCents) or 0) / 100))
	return true
end

function clearAccountForPlayer(player)
	local account = accountsByPlayer[player]
	if account and tonumber(account.id) and onlinePlayersByAccountId[tonumber(account.id)] == player then
		onlinePlayersByAccountId[tonumber(account.id)] = nil
	end
	if account and account.username then
		local username = tostring(account.username):lower()
		if onlinePlayersByUsername[username] == player then onlinePlayersByUsername[username] = nil end
	end
	if account and account.organization and account.organization.id then
		updateOrganizationPlayerIndex(player, account.organization.id, false)
	end
	if account and account.business and account.business.id then
		updateBusinessPlayerIndex(player, account.business.id, false)
	end
	accountsByPlayer[player] = nil
end

function giveMoneyToPlayer(player, amount, reason)
	local account = getAccountForPlayer(player)
	amount = math.floor(tonumber(amount) or 0)
	if not account or amount == 0 then
		return false
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) + amount)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	local cents = math.max(0, math.floor(account.moneyCents))
	local decimal = ("%d.%02d"):format(math.floor(cents / 100), cents % 100)
	async(function()
		awaitQuery("UPDATE accounts SET money=? WHERE id=?", decimal, account.id)
	end)
	triggerClientEvent(
		player,
		"rpg:moneyUpdated",
		resourceRoot,
		account.moneyCents,
		amount,
		tostring(reason or "")
	)
	return true
end

function giveItemToPlayer(player, itemName, amount)
	local account = getAccountForPlayer(player)
	amount = math.floor(tonumber(amount) or 0)
	if not account or type(itemName) ~= "string" or #itemName > 32 or amount == 0 then
		return false
	end
	local inventory = account.inventory or {}
	local nextAmount = math.max(0, (tonumber(inventory[itemName]) or 0) + amount)
	if nextAmount == 0 then
		inventory[itemName] = nil
	else
		inventory[itemName] = nextAmount
	end
	account.inventory = inventory
	async(function()
		if nextAmount == 0 then
			awaitQuery(
				"DELETE FROM inventory_items WHERE account_id=? AND item_name=?",
				account.id,
				itemName
			)
		else
			awaitQuery(
				"INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=VALUES(amount)",
				account.id,
				itemName,
				nextAmount
			)
		end
	end)
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, inventory)
	return true
end

function buildInventoryUpsertBatches(rows, batchSize)
	local batches, values, params = {}, {}, {}
	local limit = math.max(1, math.min(500, math.floor(tonumber(batchSize) or 300)))
	local function flush()
		if #values == 0 then return end
		batches[#batches + 1] = {
			sql = "INSERT INTO inventory_items (account_id,item_name,amount) VALUES " .. table.concat(values, ",") ..
				" ON DUPLICATE KEY UPDATE amount=VALUES(amount)",
			params = params,
		}
		values, params = {}, {}
	end
	for _, row in ipairs(rows or {}) do
		local item, count = row.itemName, math.floor(tonumber(row.amount) or 0)
		local accountId = tonumber(row.accountId)
		if accountId and type(item) == "string" and #item > 0 and #item <= 32 and count > 0 then
			values[#values + 1] = "(?,?,?)"
			params[#params + 1] = accountId
			params[#params + 1] = item
			params[#params + 1] = count
			if #values >= limit then flush() end
		end
	end
	flush()
	return batches
end

local function getAccountInventoryUpsertBatches(accountId, inventory)
	local rows = {}
	for itemName, amount in pairs(inventory or {}) do
		rows[#rows + 1] = { accountId = accountId, itemName = itemName, amount = amount }
	end
	return buildInventoryUpsertBatches(rows)
end

function saveInventoryForPlayer(player)
	local account = getAccountForPlayer(player)
	if not account then return false end
	local batches = getAccountInventoryUpsertBatches(account.id, account.inventory)
	if #batches == 0 then return true end
	async(function()
		for _, batch in ipairs(batches) do
			if awaitQuery(batch.sql, unpackArgs(batch.params, 1, #batch.params)) == false then return end
		end
	end)
	return true
end

function flushAccountForPlayer(player)
	local account = getAccountForPlayer(player)
	if not account or not database then
		return false
	end

	local cents = math.max(0, math.floor(account.moneyCents or 0))
	local decimal = ("%d.%02d"):format(math.floor(cents / 100), cents % 100)
	dbExec(
		database,
		"UPDATE accounts SET money=?, level=?, experience=?, faction=?, last_ip=?, last_serial=? WHERE id=?",
		decimal,
		account.level,
		account.experience,
		account.faction or nil,
		getPlayerIP(player),
		getPlayerSerial(player),
		account.id
	)
	if account.needs then
		dbExec(
			database,
			[[INSERT INTO account_needs (account_id, hunger, thirst) VALUES (?, ?, ?)
				ON DUPLICATE KEY UPDATE hunger=VALUES(hunger), thirst=VALUES(thirst)]],
			account.id,
			account.needs.hunger,
			account.needs.thirst
		)
	end
	dbExec(database, "DELETE FROM inventory_items WHERE account_id=?", account.id)
	for _, batch in ipairs(getAccountInventoryUpsertBatches(account.id, account.inventory)) do
		if not dbExec(database, batch.sql, unpackArgs(batch.params, 1, #batch.params)) then return false end
	end
	return true
end

local schemaStarting = false
local function ensureReadDatabases()
	local cfg = RPG_CONFIG.database
	local connectionCount = math.max(0, math.min(4, math.floor(tonumber(cfg.readConnectionCount) or 2)))
	readDatabaseCount = connectionCount
	for index = 1, connectionCount do
		if not readDatabases[index] or not isElement(readDatabases[index]) then
			local queueName = tostring(getResourceName(getThisResource())) .. "_read_" .. tostring(index)
			readDatabases[index] = dbConnect(
				"mysql",
				("dbname=%s;host=%s;port=%d;charset=%s"):format(cfg.name, cfg.host, cfg.port, cfg.charset),
				cfg.user,
				cfg.password,
				"share=0;autoreconnect=1;queue=" .. queueName .. ";tag=" .. queueName
			)
			if not readDatabases[index] then
				log("Nie udało się otworzyć dodatkowego połączenia odczytu; zapytania użyją połączenia głównego.", 2)
			end
		end
	end
end

local function createSchema()
	if schemaStarting or databaseReady then
		return
	end
	schemaStarting = true
	local statements = {
		[[CREATE TABLE IF NOT EXISTS schema_migrations (
			migration_key VARCHAR(96) NOT NULL PRIMARY KEY,
			applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		([[CREATE TABLE IF NOT EXISTS accounts (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            username VARCHAR(%d) NOT NULL UNIQUE,
            password_hash VARCHAR(255) NOT NULL,
            money DECIMAL(12,2) NOT NULL DEFAULT 2500.00,
            level INT UNSIGNED NOT NULL DEFAULT 1,
            experience INT UNSIGNED NOT NULL DEFAULT 0,
            faction VARCHAR(16) NULL,
            last_ip VARCHAR(45) NULL,
            last_serial VARCHAR(64) NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]]):format(RPG_CONFIG.account.databaseUsernameLength),
		[[CREATE TABLE IF NOT EXISTS vehicles (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            owner_id INT UNSIGNED NOT NULL,
            model SMALLINT UNSIGNED NOT NULL,
            name VARCHAR(48) NOT NULL,
            color1 INT NOT NULL DEFAULT 0,
            color2 INT NOT NULL DEFAULT 0,
            state LONGTEXT NOT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_vehicle_owner FOREIGN KEY (owner_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS vehicle_service_catalog (
			service_key VARCHAR(32) NOT NULL PRIMARY KEY,
			display_name VARCHAR(48) NOT NULL,
			base_price_cents INT UNSIGNED NOT NULL DEFAULT 0,
			price_per_damage_point_cents INT UNSIGNED NOT NULL DEFAULT 0,
			maximum_price_cents INT UNSIGNED NOT NULL DEFAULT 0,
		enabled TINYINT(1) NOT NULL DEFAULT 1,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS vehicle_service_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			vehicle_id INT UNSIGNED NOT NULL,
			owner_id INT UNSIGNED NOT NULL,
			service_key VARCHAR(32) NOT NULL,
			status ENUM('pending','completed','cancelled') NOT NULL DEFAULT 'pending',
			health_before SMALLINT UNSIGNED NOT NULL,
			health_after SMALLINT UNSIGNED NOT NULL,
			cost_cents INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_vehicle_service_owner_time (owner_id, created_at),
			INDEX idx_vehicle_service_vehicle_time (vehicle_id, created_at),
			CONSTRAINT fk_vehicle_service_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
			CONSTRAINT fk_vehicle_service_owner FOREIGN KEY (owner_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_vehicle_service_catalog FOREIGN KEY (service_key) REFERENCES vehicle_service_catalog(service_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS vehicle_service_order_items (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			service_order_id BIGINT UNSIGNED NOT NULL,
			item_key VARCHAR(32) NOT NULL,
			quantity SMALLINT UNSIGNED NOT NULL DEFAULT 1,
			unit_cost_cents INT UNSIGNED NOT NULL,
			total_cost_cents INT UNSIGNED NOT NULL,
			INDEX idx_vehicle_service_items_order (service_order_id, id),
			CONSTRAINT fk_vehicle_service_item_order FOREIGN KEY (service_order_id) REFERENCES vehicle_service_orders(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS parking_tickets (
			vehicle_id INT UNSIGNED NOT NULL PRIMARY KEY,
			owner_id INT UNSIGNED NOT NULL,
			meter_key VARCHAR(32) NOT NULL,
			expires_at TIMESTAMP NOT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_parking_ticket_expiry (expires_at),
			CONSTRAINT fk_parking_ticket_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
			CONSTRAINT fk_parking_ticket_owner FOREIGN KEY (owner_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS licenses (
            account_id INT UNSIGNED NOT NULL,
            license_type VARCHAR(16) NOT NULL,
            issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (account_id, license_type),
            CONSTRAINT fk_license_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS inventory_items (
            account_id INT UNSIGNED NOT NULL,
            item_name VARCHAR(32) NOT NULL,
            amount INT UNSIGNED NOT NULL DEFAULT 1,
            PRIMARY KEY (account_id, item_name),
            CONSTRAINT fk_inventory_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_needs (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			hunger TINYINT UNSIGNED NOT NULL DEFAULT 100,
			thirst TINYINT UNSIGNED NOT NULL DEFAULT 100,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_needs_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS wardrobe (
            account_id INT UNSIGNED NOT NULL,
            skin_id SMALLINT UNSIGNED NOT NULL,
            equipped TINYINT(1) NOT NULL DEFAULT 0,
            purchased_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (account_id, skin_id),
            CONSTRAINT fk_wardrobe_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_stats (
            account_id INT UNSIGNED NOT NULL PRIMARY KEY,
            jobs_completed INT UNSIGNED NOT NULL DEFAULT 0,
            total_playtime INT UNSIGNED NOT NULL DEFAULT 0,
            CONSTRAINT fk_stats_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_activities (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			last_daily_claim DATE NULL,
			daily_streak INT UNSIGNED NOT NULL DEFAULT 0,
			fishing_skill INT UNSIGNED NOT NULL DEFAULT 0,
			CONSTRAINT fk_activities_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_achievements (
			account_id INT UNSIGNED NOT NULL,
			achievement_key VARCHAR(32) NOT NULL,
			progress INT UNSIGNED NOT NULL DEFAULT 0,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			reward_claimed TINYINT(1) NOT NULL DEFAULT 0,
			PRIMARY KEY (account_id, achievement_key),
			INDEX idx_achievement_completion (account_id, completed_at),
			CONSTRAINT fk_achievement_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_daily_contracts (
			account_id INT UNSIGNED NOT NULL,
			contract_date DATE NOT NULL,
			contract_key VARCHAR(48) NOT NULL,
			progress INT UNSIGNED NOT NULL DEFAULT 0,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			claimed_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (account_id, contract_date, contract_key),
			CONSTRAINT fk_daily_contract_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS city_project_periods (
			project_key VARCHAR(48) NOT NULL,
			period_key CHAR(8) NOT NULL,
			progress INT UNSIGNED NOT NULL DEFAULT 0,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (project_key, period_key),
			INDEX idx_city_project_period_status (period_key, completed_at)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS city_project_contributions (
			project_key VARCHAR(48) NOT NULL,
			period_key CHAR(8) NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			progress INT UNSIGNED NOT NULL DEFAULT 0,
			claimed_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (project_key, period_key, account_id),
			INDEX idx_city_project_contributor (account_id, period_key),
			CONSTRAINT fk_city_project_contribution_period FOREIGN KEY (project_key, period_key)
				REFERENCES city_project_periods(project_key, period_key) ON DELETE CASCADE,
			CONSTRAINT fk_city_project_contribution_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_job_skills (
			account_id INT UNSIGNED NOT NULL,
			job_key VARCHAR(48) NOT NULL,
			job_level SMALLINT UNSIGNED NOT NULL DEFAULT 1,
			job_experience INT UNSIGNED NOT NULL DEFAULT 0,
			completed_runs INT UNSIGNED NOT NULL DEFAULT 0,
			total_earned DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			last_completed_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (account_id, job_key),
			INDEX idx_job_skill_rank (job_key, job_level, job_experience),
			CONSTRAINT fk_job_skill_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_job_runs (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			job_key VARCHAR(48) NOT NULL,
			status ENUM('completed','cancelled','abandoned') NOT NULL,
			checkpoints_completed SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			reward DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			duration_seconds INT UNSIGNED NOT NULL DEFAULT 0,
			started_at DATETIME NOT NULL,
			finished_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_job_run_history (account_id, finished_at),
			INDEX idx_job_run_account_id (account_id, id),
			INDEX idx_job_run_job_status (job_key, status, finished_at),
			CONSTRAINT fk_job_run_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS job_competition_periods (
			period_key CHAR(8) NOT NULL PRIMARY KEY,
			starts_at DATETIME NOT NULL,
			ends_at DATETIME NOT NULL,
			status ENUM('active','closed') NOT NULL DEFAULT 'active',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_job_period_status_end (status,ends_at)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_job_period_stats (
			period_key CHAR(8) NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			job_key VARCHAR(48) NOT NULL,
			completed_runs INT UNSIGNED NOT NULL DEFAULT 0,
			score_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			checkpoints_completed INT UNSIGNED NOT NULL DEFAULT 0,
			duration_seconds BIGINT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (period_key,account_id,job_key),
			INDEX idx_job_period_ranking (period_key,job_key,score_cents,completed_runs),
			CONSTRAINT fk_job_period_stat_period FOREIGN KEY (period_key) REFERENCES job_competition_periods(period_key) ON DELETE CASCADE,
			CONSTRAINT fk_job_period_stat_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS job_competition_rewards (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			source_period_key CHAR(8) NOT NULL,
			active_period_key CHAR(8) NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			job_key VARCHAR(48) NOT NULL,
			rank_position SMALLINT UNSIGNED NOT NULL,
			bonus_percent TINYINT UNSIGNED NOT NULL,
			awarded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_job_competition_award (source_period_key,account_id,job_key),
			INDEX idx_job_competition_active_bonus (active_period_key,account_id,job_key),
			CONSTRAINT fk_job_reward_source FOREIGN KEY (source_period_key) REFERENCES job_competition_periods(period_key) ON DELETE CASCADE,
			CONSTRAINT fk_job_reward_active FOREIGN KEY (active_period_key) REFERENCES job_competition_periods(period_key) ON DELETE CASCADE,
			CONSTRAINT fk_job_reward_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_skill_progress (
			account_id INT UNSIGNED NOT NULL,
			skill_key VARCHAR(64) NOT NULL,
			skill_domain ENUM('faction','activity') NOT NULL,
			experience INT UNSIGNED NOT NULL DEFAULT 0,
			level SMALLINT UNSIGNED NOT NULL DEFAULT 1,
			actions_completed INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id, skill_key),
			INDEX idx_skill_domain_rank (skill_domain, skill_key, level, experience),
			CONSTRAINT fk_skill_progress_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS service_calls (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			caller_account_id INT UNSIGNED NOT NULL,
			responder_account_id INT UNSIGNED NULL,
			service VARCHAR(16) NOT NULL,
			description VARCHAR(180) NOT NULL,
			pos_x DOUBLE NOT NULL,
			pos_y DOUBLE NOT NULL,
			pos_z DOUBLE NOT NULL,
			interior_id SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			dimension_id INT UNSIGNED NOT NULL DEFAULT 0,
			status ENUM('open','accepted','closed','cancelled','expired') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			accepted_at TIMESTAMP NULL DEFAULT NULL,
			closed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_service_calls_status_time (status, created_at),
			INDEX idx_service_calls_responder (responder_account_id, status),
			INDEX idx_service_calls_caller_status (caller_account_id, status),
			CONSTRAINT fk_service_call_caller FOREIGN KEY (caller_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_service_call_responder FOREIGN KEY (responder_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_logins (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            account_id INT UNSIGNED NOT NULL,
            ip_address VARCHAR(45) NOT NULL,
            serial VARCHAR(64) NOT NULL,
            logged_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_account_logins_account_time (account_id, logged_at),
            CONSTRAINT fk_login_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS administrators (
            account_id INT UNSIGNED NOT NULL PRIMARY KEY,
            admin_rank TINYINT UNSIGNED NOT NULL DEFAULT 1,
            granted_by VARCHAR(64) NOT NULL,
            granted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            CONSTRAINT fk_admin_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS admin_audit (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            actor_account_id INT UNSIGNED NULL,
            actor_name VARCHAR(24) NOT NULL,
            action VARCHAR(48) NOT NULL,
            target_name VARCHAR(64) NULL,
            details TEXT NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_admin_audit_time (created_at),
            CONSTRAINT fk_audit_actor FOREIGN KEY (actor_account_id) REFERENCES accounts(id) ON DELETE SET NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS server_runtime_metrics (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			captured_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			online_players SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			max_players SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			active_queries SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			queries_per_minute INT UNSIGNED NOT NULL DEFAULT 0,
			failed_queries INT UNSIGNED NOT NULL DEFAULT 0,
			average_latency_ms INT UNSIGNED NOT NULL DEFAULT 0,
			max_latency_ms INT UNSIGNED NOT NULL DEFAULT 0,
			INDEX idx_runtime_metrics_time (captured_at)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS faction_applications (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            account_id INT UNSIGNED NOT NULL,
            faction VARCHAR(16) NOT NULL,
            status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
            reviewed_by VARCHAR(64) NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY uq_faction_application (account_id, faction),
			INDEX idx_faction_application_status_created (status, created_at, id),
            CONSTRAINT fk_application_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS faction_service_time (
			account_id INT UNSIGNED NOT NULL,
			faction VARCHAR(16) NOT NULL,
			week_start DATE NOT NULL,
			seconds INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id, faction, week_start),
			CONSTRAINT fk_faction_service_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS bank_accounts (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_bank_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS bank_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			counterparty_account_id INT UNSIGNED NULL,
			transaction_type VARCHAR(24) NOT NULL,
			amount DECIMAL(12,2) NOT NULL,
			description VARCHAR(160) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_bank_transactions_account (account_id, id),
			CONSTRAINT fk_bank_transaction_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_bank_transaction_counterparty FOREIGN KEY (counterparty_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS bank_savings_goals (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			title VARCHAR(40) NOT NULL,
			target_amount DECIMAL(12,2) NOT NULL,
			saved_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			status ENUM('active','completed','cancelled') NOT NULL DEFAULT 'active',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_bank_savings_account (account_id, status, id),
			CONSTRAINT fk_bank_savings_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS bank_savings_contributions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			goal_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			amount DECIMAL(12,2) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_bank_savings_contribution (goal_id, id),
			INDEX idx_bank_savings_contribution_account (account_id, id),
			CONSTRAINT fk_bank_savings_contribution_goal FOREIGN KEY (goal_id) REFERENCES bank_savings_goals(id) ON DELETE CASCADE,
			CONSTRAINT fk_bank_savings_contribution_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS properties (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			property_key VARCHAR(32) NOT NULL UNIQUE,
			name VARCHAR(64) NOT NULL,
			price DECIMAL(12,2) NOT NULL,
			owner_id INT UNSIGNED NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_property_owner (owner_id),
			CONSTRAINT fk_property_owner FOREIGN KEY (owner_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS account_spawn_properties (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			property_key VARCHAR(32) NOT NULL UNIQUE,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_spawn_property_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_spawn_property_key FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_storage (
			account_id INT UNSIGNED NOT NULL,
			property_key VARCHAR(32) NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			amount INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id, property_key, item_name),
			CONSTRAINT fk_storage_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_storage_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_storage_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			property_key VARCHAR(32) NOT NULL,
			storage_account_id INT UNSIGNED NOT NULL,
			actor_account_id INT UNSIGNED NULL,
			actor_name VARCHAR(24) NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			direction ENUM('deposit','withdraw') NOT NULL,
			amount INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_property_storage_log (property_key, storage_account_id, id),
			INDEX idx_property_storage_actor (actor_account_id, id),
			CONSTRAINT fk_property_storage_log_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE,
			CONSTRAINT fk_property_storage_log_storage_owner FOREIGN KEY (storage_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_property_storage_log_actor FOREIGN KEY (actor_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_rental_listings (
			property_key VARCHAR(32) NOT NULL PRIMARY KEY,
			owner_id INT UNSIGNED NOT NULL,
			weekly_rent DECIMAL(12,2) NOT NULL,
			is_open TINYINT(1) NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_rental_listing_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE,
			CONSTRAINT fk_rental_listing_owner FOREIGN KEY (owner_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_rentals (
			property_key VARCHAR(32) NOT NULL PRIMARY KEY,
			tenant_account_id INT UNSIGNED NOT NULL,
			weekly_rent DECIMAL(12,2) NOT NULL,
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			expires_at TIMESTAMP NOT NULL,
			INDEX idx_property_rental_tenant_expiry (tenant_account_id, expires_at),
			CONSTRAINT fk_rental_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE,
			CONSTRAINT fk_rental_tenant FOREIGN KEY (tenant_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_access_grants (
			property_key VARCHAR(32) NOT NULL,
			owner_account_id INT UNSIGNED NOT NULL,
			grantee_account_id INT UNSIGNED NOT NULL,
			access_level ENUM('guest','resident') NOT NULL DEFAULT 'guest',
			granted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (property_key, grantee_account_id),
			INDEX idx_property_access_grantee (grantee_account_id, property_key),
			CONSTRAINT fk_property_access_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE,
			CONSTRAINT fk_property_access_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_property_access_grantee FOREIGN KEY (grantee_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS property_access_audit (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			property_key VARCHAR(32) NOT NULL,
			owner_account_id INT UNSIGNED NOT NULL,
			grantee_account_id INT UNSIGNED NOT NULL,
		event_type ENUM('granted','updated','revoked') NOT NULL,
			access_level ENUM('guest','resident') NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_property_access_audit_property (property_key, id),
			INDEX idx_property_access_audit_grantee (grantee_account_id, id),
			CONSTRAINT fk_property_access_audit_property FOREIGN KEY (property_key) REFERENCES properties(property_key) ON DELETE CASCADE,
			CONSTRAINT fk_property_access_audit_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_property_access_audit_grantee FOREIGN KEY (grantee_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organizations (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			name VARCHAR(32) NOT NULL UNIQUE,
			leader_id INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_organization_leader FOREIGN KEY (leader_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_events (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			host_account_id INT UNSIGNED NOT NULL,
			title VARCHAR(64) NOT NULL,
			event_type ENUM('race','derby','meetup','tournament','convoy','quiz','other') NOT NULL DEFAULT 'other',
			description VARCHAR(500) NOT NULL,
			location VARCHAR(64) NOT NULL,
			starts_at INT UNSIGNED NOT NULL,
			capacity SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			registered_count SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			status ENUM('open','completed','cancelled') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_player_events_board (status, starts_at, id),
			INDEX idx_player_events_host (host_account_id, status, starts_at),
			CONSTRAINT fk_player_event_host FOREIGN KEY (host_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_locations (
			event_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
			x DECIMAL(10,2) NOT NULL,
			y DECIMAL(10,2) NOT NULL,
			z DECIMAL(8,2) NOT NULL,
			interior SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			dimension SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_player_event_location_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_attendees (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (event_id, account_id),
			INDEX idx_player_event_attendee_account (account_id, event_id),
			CONSTRAINT fk_player_event_attendee_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_attendee_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_attendance (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			marked_by INT UNSIGNED NOT NULL,
			attended TINYINT(1) NOT NULL,
			marked_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (event_id, account_id),
			INDEX idx_player_event_attendance_account (account_id, marked_at),
			CONSTRAINT fk_player_event_attendance_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_attendance_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_attendance_marker FOREIGN KEY (marked_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_skill_rewards (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			skill_experience SMALLINT UNSIGNED NOT NULL DEFAULT 30,
			status ENUM('pending','applied') NOT NULL DEFAULT 'pending',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			applied_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (event_id, account_id),
			INDEX idx_player_event_reward_account (account_id, status, event_id),
			CONSTRAINT fk_player_event_reward_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_reward_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_quizzes (
			event_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
			status ENUM('registration','running','completed','cancelled') NOT NULL DEFAULT 'registration',
			current_round TINYINT UNSIGNED NOT NULL DEFAULT 0,
			started_at TIMESTAMP NULL DEFAULT NULL,
			finished_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_player_event_quiz_status (status,updated_at),
			CONSTRAINT fk_player_event_quiz_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_quiz_scores (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			score SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			answers_count TINYINT UNSIGNED NOT NULL DEFAULT 0,
			response_time_ms INT UNSIGNED NOT NULL DEFAULT 0,
			final_position SMALLINT UNSIGNED NULL DEFAULT NULL,
			reward_cents INT UNSIGNED NOT NULL DEFAULT 0,
			reward_status ENUM('none','pending','applied') NOT NULL DEFAULT 'none',
			reward_applied_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (event_id,account_id),
			INDEX idx_player_event_quiz_leaderboard (event_id,score,response_time_ms),
			INDEX idx_player_event_quiz_pending (account_id,reward_status,event_id),
			CONSTRAINT fk_player_event_quiz_score_event FOREIGN KEY (event_id) REFERENCES player_event_quizzes(event_id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_quiz_score_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_quiz_answers (
			event_id BIGINT UNSIGNED NOT NULL,
			round_number TINYINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			answer_index TINYINT UNSIGNED NOT NULL,
			is_correct TINYINT(1) NOT NULL DEFAULT 0,
			response_time_ms INT UNSIGNED NOT NULL DEFAULT 0,
			answered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (event_id,round_number,account_id),
			INDEX idx_player_event_quiz_answer_account (account_id,event_id,round_number),
			CONSTRAINT fk_player_event_quiz_answer_quiz FOREIGN KEY (event_id) REFERENCES player_event_quizzes(event_id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_quiz_answer_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_races (
			event_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
			status ENUM('registration','running','completed','cancelled') NOT NULL DEFAULT 'registration',
			course_job_key VARCHAR(48) NOT NULL DEFAULT 'taxi',
			started_at TIMESTAMP NULL DEFAULT NULL,
			finished_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_player_event_race_status (status,updated_at),
			CONSTRAINT fk_player_event_race_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_race_results (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			status ENUM('racing','finished','dnf') NOT NULL DEFAULT 'racing',
			checkpoints_completed SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			elapsed_ms INT UNSIGNED NOT NULL DEFAULT 0,
			final_position SMALLINT UNSIGNED NULL DEFAULT NULL,
			reward_cents INT UNSIGNED NOT NULL DEFAULT 0,
			reward_status ENUM('none','pending','applied') NOT NULL DEFAULT 'none',
			reward_applied_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (event_id,account_id),
			INDEX idx_player_event_race_leaderboard (event_id,status,elapsed_ms),
			INDEX idx_player_event_race_pending (account_id,reward_status,event_id),
			CONSTRAINT fk_player_event_race_result_event FOREIGN KEY (event_id) REFERENCES player_event_races(event_id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_race_result_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_derbies (
			event_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
			status ENUM('registration','running','completed','cancelled') NOT NULL DEFAULT 'registration',
			arena_radius SMALLINT UNSIGNED NOT NULL DEFAULT 120,
			maximum_participants SMALLINT UNSIGNED NOT NULL DEFAULT 32,
			started_at TIMESTAMP NULL DEFAULT NULL,
			finished_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_player_event_derby_status (status,updated_at),
			CONSTRAINT fk_player_event_derby_event FOREIGN KEY (event_id) REFERENCES player_events(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_event_derby_results (
			event_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			status ENUM('alive','eliminated','finished') NOT NULL DEFAULT 'alive',
			eliminated_reason ENUM('vehicle_destroyed','left_arena','left_vehicle','disconnected','time_limit') NULL DEFAULT NULL,
			survival_ms INT UNSIGNED NOT NULL DEFAULT 0,
			health_remaining SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			final_position SMALLINT UNSIGNED NULL DEFAULT NULL,
			reward_cents INT UNSIGNED NOT NULL DEFAULT 0,
			reward_status ENUM('none','pending','applied') NOT NULL DEFAULT 'none',
			reward_applied_at TIMESTAMP NULL DEFAULT NULL,
			skill_status ENUM('pending','applied') NOT NULL DEFAULT 'pending',
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (event_id,account_id),
			INDEX idx_player_event_derby_leaderboard (event_id,status,survival_ms),
			INDEX idx_player_event_derby_pending (account_id,reward_status,event_id),
			CONSTRAINT fk_player_event_derby_result_event FOREIGN KEY (event_id) REFERENCES player_event_derbies(event_id) ON DELETE CASCADE,
			CONSTRAINT fk_player_event_derby_result_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS community_suggestions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			author_account_id INT UNSIGNED NULL,
			author_name VARCHAR(24) NOT NULL,
			title VARCHAR(80) NOT NULL,
			details VARCHAR(1000) NOT NULL,
			category ENUM('jobs','businesses','factions','vehicles','activities','quality_of_life','other') NOT NULL DEFAULT 'other',
			status ENUM('open','reviewing','planned','in_progress','implemented','declined') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_suggestions_status_feed (status,created_at,id),
			INDEX idx_suggestions_author_feed (author_account_id,created_at,id),
			CONSTRAINT fk_suggestion_author FOREIGN KEY (author_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS community_suggestion_votes (
			suggestion_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			vote ENUM('support','oppose') NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (suggestion_id,account_id),
			INDEX idx_suggestion_votes_tally (suggestion_id,vote),
			INDEX idx_suggestion_votes_account (account_id,updated_at),
			CONSTRAINT fk_suggestion_vote_suggestion FOREIGN KEY (suggestion_id) REFERENCES community_suggestions(id) ON DELETE CASCADE,
			CONSTRAINT fk_suggestion_vote_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS community_suggestion_comments (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			suggestion_id BIGINT UNSIGNED NOT NULL,
			author_account_id INT UNSIGNED NULL,
			author_name VARCHAR(24) NOT NULL,
			body VARCHAR(500) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_suggestion_comments_feed (suggestion_id,id),
			INDEX idx_suggestion_comments_author (author_account_id,created_at),
			CONSTRAINT fk_suggestion_comment_suggestion FOREIGN KEY (suggestion_id) REFERENCES community_suggestions(id) ON DELETE CASCADE,
			CONSTRAINT fk_suggestion_comment_author FOREIGN KEY (author_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS community_suggestion_status_history (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			suggestion_id BIGINT UNSIGNED NOT NULL,
			previous_status ENUM('open','reviewing','planned','in_progress','implemented','declined') NULL,
			new_status ENUM('open','reviewing','planned','in_progress','implemented','declined') NOT NULL,
			changed_by INT UNSIGNED NULL,
			note VARCHAR(300) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_suggestion_status_history (suggestion_id,id),
			INDEX idx_suggestion_status_actor (changed_by,created_at),
			CONSTRAINT fk_suggestion_history_suggestion FOREIGN KEY (suggestion_id) REFERENCES community_suggestions(id) ON DELETE CASCADE,
			CONSTRAINT fk_suggestion_history_actor FOREIGN KEY (changed_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_businesses (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			owner_account_id INT UNSIGNED NOT NULL,
			name VARCHAR(48) NOT NULL UNIQUE,
			business_type ENUM('mechanic','transport','media','racing','hospitality','other') NOT NULL DEFAULT 'other',
			description VARCHAR(400) NOT NULL,
			status ENUM('active','closed') NOT NULL DEFAULT 'active',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_player_businesses_directory (status, business_type, name),
			INDEX idx_player_businesses_status_created (status, created_at, id),
			INDEX idx_player_businesses_owner (owner_account_id, status),
			CONSTRAINT fk_player_business_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_members (
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			member_role ENUM('owner','employee') NOT NULL DEFAULT 'employee',
			joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (business_id, account_id),
			UNIQUE KEY uq_player_business_member_account (account_id),
			INDEX idx_player_business_members_role (business_id, member_role, joined_at),
			CONSTRAINT fk_player_business_member_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_member_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_employment_contracts (
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			position_title VARCHAR(32) NOT NULL,
			hourly_wage_cents INT UNSIGNED NOT NULL DEFAULT 0,
			status ENUM('active','ended') NOT NULL DEFAULT 'active',
			hired_by INT UNSIGNED NOT NULL,
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			ended_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (business_id,account_id),
			INDEX idx_business_contract_status (business_id,status,position_title),
			CONSTRAINT fk_business_contract_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_contract_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_contract_hirer FOREIGN KEY (hired_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_shifts (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			active_account_id INT UNSIGNED NULL,
			station_id INT UNSIGNED NULL,
			hourly_wage_cents INT UNSIGNED NOT NULL,
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			ended_at TIMESTAMP NULL DEFAULT NULL,
			seconds_worked INT UNSIGNED NOT NULL DEFAULT 0,
			gross_pay_cents INT UNSIGNED NOT NULL DEFAULT 0,
			status ENUM('open','closed','paid','cancelled') NOT NULL DEFAULT 'open',
			UNIQUE KEY uq_business_shift_active_account (active_account_id),
			INDEX idx_business_shift_employee (account_id,status,id),
			INDEX idx_business_shift_business (business_id,status,id),
			INDEX idx_business_shift_status (status,id),
			CONSTRAINT fk_business_shift_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_shift_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_shift_active_account FOREIGN KEY (active_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_shift_tasks (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			shift_id BIGINT UNSIGNED NOT NULL,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			task_type ENUM('service_order','transport_delivery','shop_sale','fuel_sale','farm_purchase') NOT NULL,
			reference_id BIGINT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_business_shift_task (shift_id,task_type,reference_id),
			INDEX idx_business_shift_tasks_account (account_id,created_at,id),
			CONSTRAINT fk_business_shift_task_shift FOREIGN KEY (shift_id) REFERENCES player_business_shifts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_shift_task_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_shift_task_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_payroll_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			shift_id BIGINT UNSIGNED NOT NULL UNIQUE,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			processed_by INT UNSIGNED NULL,
			amount_cents INT UNSIGNED NOT NULL,
			status ENUM('pending','paid','void') NOT NULL DEFAULT 'pending',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			paid_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_business_payroll_account (account_id,status,id),
			INDEX idx_business_payroll_business (business_id,status,id),
			CONSTRAINT fk_business_payroll_shift FOREIGN KEY (shift_id) REFERENCES player_business_shifts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_payroll_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_payroll_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_payroll_processor FOREIGN KEY (processed_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_applications (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			applicant_account_id INT UNSIGNED NOT NULL,
			message VARCHAR(400) NOT NULL,
			status ENUM('pending','accepted','rejected','withdrawn') NOT NULL DEFAULT 'pending',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			reviewed_by INT UNSIGNED NULL,
			reviewed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_player_business_applications_queue (business_id, status, created_at),
			INDEX idx_player_business_applications_applicant (applicant_account_id, status, created_at),
			CONSTRAINT fk_player_business_application_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_application_applicant FOREIGN KEY (applicant_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_application_reviewer FOREIGN KEY (reviewed_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_locations (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			station_type ENUM('shop','warehouse','workshop','depot','office','fuel_station') NOT NULL,
			station_name VARCHAR(48) NOT NULL,
			x DOUBLE NOT NULL,
			y DOUBLE NOT NULL,
			z DOUBLE NOT NULL,
			interior SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			dimension SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			status ENUM('open','closed') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_player_business_station_type (business_id, station_type),
			INDEX idx_player_business_location_business (business_id, status, station_type),
			CONSTRAINT fk_player_business_location_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_fuel_stations (
			location_id INT UNSIGNED NOT NULL PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			price_per_liter_cents SMALLINT UNSIGNED NOT NULL DEFAULT 650,
			stock_liters DECIMAL(12,1) UNSIGNED NOT NULL DEFAULT 0.0,
			capacity_liters DECIMAL(12,1) UNSIGNED NOT NULL DEFAULT 20000.0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_business_fuel_station (business_id,location_id),
			CONSTRAINT fk_business_fuel_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_fuel_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		"ALTER TABLE player_business_locations MODIFY COLUMN station_type ENUM('shop','warehouse','workshop','depot','office','fuel_station') NOT NULL",
		[[CREATE TABLE IF NOT EXISTS player_business_fuel_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			location_id INT UNSIGNED NOT NULL,
			business_id INT UNSIGNED NOT NULL,
			customer_account_id INT UNSIGNED NULL,
			vehicle_id INT UNSIGNED NULL,
			liters DECIMAL(12,1) UNSIGNED NOT NULL,
			unit_price_cents SMALLINT UNSIGNED NOT NULL,
			total_cents BIGINT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_business_fuel_sales (location_id,id),
			INDEX idx_business_fuel_customer (customer_account_id,id),
			CONSTRAINT fk_business_fuel_sale_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_fuel_sale_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_fuel_sale_customer FOREIGN KEY (customer_account_id) REFERENCES accounts(id) ON DELETE SET NULL,
			CONSTRAINT fk_business_fuel_sale_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_fuel_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			location_id INT UNSIGNED NOT NULL,
			business_id INT UNSIGNED NOT NULL,
			paid_by INT UNSIGNED NULL,
			liters DECIMAL(12,1) UNSIGNED NOT NULL,
			unit_cost_cents SMALLINT UNSIGNED NOT NULL,
			total_cents BIGINT UNSIGNED NOT NULL,
			status ENUM('open','received','cancelled') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_business_fuel_orders_station (location_id,id),
			INDEX idx_business_fuel_orders_actor (paid_by,id),
			CONSTRAINT fk_business_fuel_order_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_fuel_order_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_fuel_order_actor FOREIGN KEY (paid_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_service_catalog (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			location_id INT UNSIGNED NOT NULL,
			service_name VARCHAR(64) NOT NULL,
			description VARCHAR(300) NOT NULL,
			price_cents INT UNSIGNED NOT NULL,
			enabled TINYINT(1) NOT NULL DEFAULT 1,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_business_service_location (location_id,enabled,id),
			INDEX idx_business_service_business (business_id,enabled,id),
			CONSTRAINT fk_business_service_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_service_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			location_id INT UNSIGNED NOT NULL,
			service_id INT UNSIGNED NULL,
			customer_account_id INT UNSIGNED NOT NULL,
			assigned_account_id INT UNSIGNED NULL,
			service_name VARCHAR(64) NOT NULL,
			customer_note VARCHAR(240) NOT NULL DEFAULT '',
			price_cents INT UNSIGNED NOT NULL,
			status ENUM('requested','in_progress','completed','cancelled','declined') NOT NULL DEFAULT 'requested',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			started_at TIMESTAMP NULL DEFAULT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_business_service_orders_board (business_id,status,id),
			INDEX idx_business_service_orders_location (location_id,status,id),
			INDEX idx_business_service_orders_customer (customer_account_id,status,id),
			INDEX idx_business_service_orders_employee (assigned_account_id,status,id),
			CONSTRAINT fk_business_service_order_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_order_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_order_service FOREIGN KEY (service_id) REFERENCES player_business_service_catalog(id) ON DELETE SET NULL,
			CONSTRAINT fk_business_service_order_customer FOREIGN KEY (customer_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_order_employee FOREIGN KEY (assigned_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_service_order_events (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			order_id BIGINT UNSIGNED NOT NULL,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NULL,
			event_type ENUM('requested','accepted','reopened','completed','cancelled','declined') NOT NULL,
			details VARCHAR(180) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_business_service_order_event (order_id,id),
			INDEX idx_business_service_event_business (business_id,id),
			CONSTRAINT fk_business_service_event_order FOREIGN KEY (order_id) REFERENCES player_business_service_orders(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_event_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_event_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_service_reviews (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			order_id BIGINT UNSIGNED NOT NULL UNIQUE,
			business_id INT UNSIGNED NOT NULL,
			customer_account_id INT UNSIGNED NOT NULL,
			rating TINYINT UNSIGNED NOT NULL,
			body VARCHAR(300) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_business_service_review_rating (business_id,rating,id),
			INDEX idx_business_service_review_customer (customer_account_id,id),
			CONSTRAINT fk_business_service_review_order FOREIGN KEY (order_id) REFERENCES player_business_service_orders(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_review_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_review_customer FOREIGN KEY (customer_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_review_stats (
			business_id INT UNSIGNED NOT NULL PRIMARY KEY,
			review_count INT UNSIGNED NOT NULL DEFAULT 0,
			rating_total BIGINT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_player_business_review_stats_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_service_review_replies (
			review_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			author_account_id INT UNSIGNED NOT NULL,
			body VARCHAR(300) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_business_service_review_reply_business (business_id,review_id),
			CONSTRAINT fk_business_service_reply_review FOREIGN KEY (review_id) REFERENCES player_business_service_reviews(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_reply_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_service_reply_author FOREIGN KEY (author_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_inventory (
			business_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			amount INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (business_id, item_name),
			INDEX idx_player_business_stock_item (item_name, amount),
			CONSTRAINT fk_player_business_stock_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_location_inventory (
			location_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			amount INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (location_id,item_name),
			INDEX idx_business_location_stock_item (item_name,amount),
			CONSTRAINT fk_business_location_stock_location FOREIGN KEY (location_id) REFERENCES player_business_locations(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_inventory_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			station_id INT UNSIGNED NULL,
			account_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			action ENUM('deposit','withdraw','sale','restock','adjustment') NOT NULL,
			amount INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_player_business_stock_history (business_id, id),
			INDEX idx_player_business_stock_actor (account_id, id),
			CONSTRAINT fk_player_business_stock_tx_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_stock_tx_station FOREIGN KEY (station_id) REFERENCES player_business_locations(id) ON DELETE SET NULL,
			CONSTRAINT fk_player_business_stock_tx_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_products (
			business_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			price_cents INT UNSIGNED NOT NULL,
			enabled TINYINT(1) NOT NULL DEFAULT 1,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (business_id, item_name),
			INDEX idx_player_business_product_sale (enabled, business_id),
			CONSTRAINT fk_player_business_product_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_finances (
			business_id INT UNSIGNED NOT NULL PRIMARY KEY,
			balance_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_player_business_finance_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_finance_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NULL,
			counterparty_account_id INT UNSIGNED NULL,
			transaction_type ENUM('sale','invoice','deposit','withdrawal','service','transport','adjustment') NOT NULL,
			amount_cents BIGINT UNSIGNED NOT NULL,
			memo VARCHAR(140) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_player_business_finance_history (business_id, id),
			CONSTRAINT fk_player_business_finance_tx_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_finance_tx_actor FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE SET NULL,
			CONSTRAINT fk_player_business_finance_tx_counterparty FOREIGN KEY (counterparty_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_invoices (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			station_id INT UNSIGNED NULL,
			issuer_account_id INT UNSIGNED NOT NULL,
			customer_account_id INT UNSIGNED NOT NULL,
			title VARCHAR(80) NOT NULL,
			details VARCHAR(400) NOT NULL,
			amount_cents INT UNSIGNED NOT NULL,
			due_at INT UNSIGNED NOT NULL,
			status ENUM('open','paid','cancelled') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			paid_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_player_business_invoice_business (business_id, status, created_at),
			INDEX idx_player_business_invoice_customer (customer_account_id, status, due_at),
			INDEX idx_player_business_invoice_issuer (issuer_account_id, created_at),
			CONSTRAINT fk_player_business_invoice_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_invoice_station FOREIGN KEY (station_id) REFERENCES player_business_locations(id) ON DELETE SET NULL,
			CONSTRAINT fk_player_business_invoice_issuer FOREIGN KEY (issuer_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_invoice_customer FOREIGN KEY (customer_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_vehicles (
			vehicle_id INT UNSIGNED NOT NULL PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			assigned_by INT UNSIGNED NOT NULL,
			assigned_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_player_business_vehicle_business (business_id, assigned_at),
			CONSTRAINT fk_player_business_vehicle_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_vehicle_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_vehicle_assigner FOREIGN KEY (assigned_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_documents (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			created_by INT UNSIGNED NOT NULL,
			recipient_account_id INT UNSIGNED NOT NULL,
			related_vehicle_id INT UNSIGNED NULL,
			document_type ENUM('employment','service','vehicle','transport','other') NOT NULL DEFAULT 'other',
			title VARCHAR(96) NOT NULL,
			body TEXT NOT NULL,
			status ENUM('sent','signed','rejected','void') NOT NULL DEFAULT 'sent',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			responded_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_player_business_document_business (business_id, status, created_at),
			INDEX idx_player_business_document_recipient (recipient_account_id, status, created_at),
			INDEX idx_player_business_document_creator (created_by, created_at),
			CONSTRAINT fk_player_business_document_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_document_creator FOREIGN KEY (created_by) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_document_recipient FOREIGN KEY (recipient_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_player_business_document_vehicle FOREIGN KEY (related_vehicle_id) REFERENCES vehicles(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_transport_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			business_id INT UNSIGNED NOT NULL,
			created_by INT UNSIGNED NOT NULL,
			pickup_location_id INT UNSIGNED NOT NULL,
			destination_location_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			quantity INT UNSIGNED NOT NULL,
			reward_cents INT UNSIGNED NOT NULL,
			status ENUM('open','in_transit','delivered','cancelled') NOT NULL DEFAULT 'open',
			accepted_by INT UNSIGNED NULL,
			vehicle_id INT UNSIGNED NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			picked_up_at TIMESTAMP NULL DEFAULT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_business_transport_board (business_id, status, created_at),
			INDEX idx_business_transport_driver (accepted_by, status, id),
			INDEX idx_business_transport_destination (destination_location_id, status),
			CONSTRAINT fk_business_transport_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_transport_creator FOREIGN KEY (created_by) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_transport_pickup FOREIGN KEY (pickup_location_id) REFERENCES player_business_locations(id),
			CONSTRAINT fk_business_transport_destination FOREIGN KEY (destination_location_id) REFERENCES player_business_locations(id),
			CONSTRAINT fk_business_transport_driver FOREIGN KEY (accepted_by) REFERENCES accounts(id) ON DELETE SET NULL,
			CONSTRAINT fk_business_transport_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS player_business_transport_order_events (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			order_id BIGINT UNSIGNED NOT NULL,
			business_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NULL,
			event_type ENUM('created','picked_up','delivered','cancelled','returned') NOT NULL,
			details VARCHAR(180) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_business_transport_event_order (order_id, id),
			INDEX idx_business_transport_event_business (business_id, id),
			CONSTRAINT fk_business_transport_event_order FOREIGN KEY (order_id) REFERENCES player_business_transport_orders(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_transport_event_business FOREIGN KEY (business_id) REFERENCES player_businesses(id) ON DELETE CASCADE,
			CONSTRAINT fk_business_transport_event_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_regions (
			region_key VARCHAR(32) NOT NULL PRIMARY KEY,
			name VARCHAR(64) NOT NULL,
			center_x DECIMAL(10,2) NOT NULL,
			center_y DECIMAL(10,2) NOT NULL,
			center_z DECIMAL(8,2) NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_seasons (
			season_key VARCHAR(16) NOT NULL PRIMARY KEY,
			name VARCHAR(32) NOT NULL,
			start_month TINYINT UNSIGNED NOT NULL,
			end_month TINYINT UNSIGNED NOT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_season_rules (
			region_key VARCHAR(32) NOT NULL,
			season_key VARCHAR(16) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			yield_percent SMALLINT UNSIGNED NOT NULL DEFAULT 100,
			plantable TINYINT(1) NOT NULL DEFAULT 1,
			PRIMARY KEY (region_key, season_key, crop_key),
			CONSTRAINT fk_farm_rule_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key) ON DELETE CASCADE,
			CONSTRAINT fk_farm_rule_season FOREIGN KEY (season_key) REFERENCES farm_seasons(season_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_plots (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			plot_key VARCHAR(32) NOT NULL UNIQUE,
			name VARCHAR(64) NOT NULL,
			x DECIMAL(10,2) NOT NULL,
			y DECIMAL(10,2) NOT NULL,
			z DECIMAL(8,2) NOT NULL,
			lease_price_cents INT UNSIGNED NOT NULL DEFAULT 0,
			owner_account_id INT UNSIGNED NULL,
			status ENUM('available','leased','closed') NOT NULL DEFAULT 'available',
			INDEX idx_farm_plot_region_status (region_key,status),
			CONSTRAINT fk_farm_plot_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_plot_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_plot_workers (
			plot_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			granted_by INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (plot_id, account_id),
			INDEX idx_farm_plot_worker_account (account_id, plot_id),
			CONSTRAINT fk_farm_plot_worker_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_plot_worker_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_plot_worker_granted_by FOREIGN KEY (granted_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_worker_postings (
			plot_id INT UNSIGNED NOT NULL PRIMARY KEY,
			owner_account_id INT UNSIGNED NOT NULL,
			message VARCHAR(240) NOT NULL,
			status ENUM('open','closed') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_farm_worker_posting_board (status,updated_at),
			INDEX idx_farm_worker_posting_owner (owner_account_id,status),
			CONSTRAINT fk_farm_worker_posting_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_worker_posting_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_worker_applications (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			plot_id INT UNSIGNED NOT NULL,
			owner_account_id INT UNSIGNED NOT NULL,
			applicant_account_id INT UNSIGNED NOT NULL,
			message VARCHAR(240) NOT NULL,
			status ENUM('pending','accepted','declined','cancelled') NOT NULL DEFAULT 'pending',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			reviewed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_farm_worker_application_owner (plot_id,status,created_at),
			INDEX idx_farm_worker_application_owner_account (owner_account_id,status,created_at),
			INDEX idx_farm_worker_application_player (applicant_account_id,status,created_at),
			INDEX idx_farm_worker_application_plot_player (plot_id,applicant_account_id,status),
			CONSTRAINT fk_farm_worker_application_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_worker_application_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_worker_application_account FOREIGN KEY (applicant_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_leases (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			plot_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			weekly_price_cents INT UNSIGNED NOT NULL,
			status ENUM('active','expired','cancelled') NOT NULL DEFAULT 'active',
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			expires_at TIMESTAMP NOT NULL,
			INDEX idx_farm_lease_account (account_id,status,expires_at),
			INDEX idx_farm_lease_plot (plot_id,status,expires_at),
			CONSTRAINT fk_farm_lease_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_lease_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_soil (
			plot_id INT UNSIGNED NOT NULL PRIMARY KEY,
			fertility TINYINT UNSIGNED NOT NULL DEFAULT 70,
			moisture TINYINT UNSIGNED NOT NULL DEFAULT 55,
			last_tended_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_farm_soil_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crop_catalog (
			crop_key VARCHAR(24) NOT NULL PRIMARY KEY,
			name VARCHAR(48) NOT NULL,
			seed_item VARCHAR(32) NOT NULL,
			harvest_item VARCHAR(32) NOT NULL,
			seed_price_cents INT UNSIGNED NOT NULL,
			base_price_cents INT UNSIGNED NOT NULL,
			growth_seconds INT UNSIGNED NOT NULL,
			base_yield SMALLINT UNSIGNED NOT NULL DEFAULT 3,
			enabled TINYINT(1) NOT NULL DEFAULT 1
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crop_rotation (
			plot_id INT UNSIGNED NOT NULL PRIMARY KEY,
			last_crop_key VARCHAR(24) NOT NULL,
			consecutive_crops TINYINT UNSIGNED NOT NULL DEFAULT 1,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_farm_crop_rotation_crop (last_crop_key,consecutive_crops),
			CONSTRAINT fk_farm_crop_rotation_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_crop_rotation_crop FOREIGN KEY (last_crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crops (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			plot_id INT UNSIGNED NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			planted_by INT UNSIGNED NOT NULL,
			planted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			expected_yield SMALLINT UNSIGNED NOT NULL,
			seed_mastery_level TINYINT UNSIGNED NOT NULL DEFAULT 1,
			quality_percent TINYINT UNSIGNED NOT NULL DEFAULT 50,
			status ENUM('growing','ready','harvested','withered') NOT NULL DEFAULT 'growing',
			harvested_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_farm_crop_plot (plot_id,status,id),
			INDEX idx_farm_crop_growth (status,planted_at),
			CONSTRAINT fk_farm_crop_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_crop_kind FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key),
			CONSTRAINT fk_farm_crop_planter FOREIGN KEY (planted_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crop_events (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			crop_id BIGINT UNSIGNED NOT NULL,
			plot_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NULL,
			event_type ENUM('planted','watered','fertilized','harvested','withered') NOT NULL,
			details VARCHAR(160) NOT NULL DEFAULT '',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_crop_event (crop_id,id),
			INDEX idx_farm_plot_event (plot_id,id),
			CONSTRAINT fk_farm_event_crop FOREIGN KEY (crop_id) REFERENCES farm_crops(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_event_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_event_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crop_threats (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			crop_id BIGINT UNSIGNED NOT NULL,
			threat_key ENUM('aphids','fungus','weeds') NOT NULL,
			severity TINYINT UNSIGNED NOT NULL DEFAULT 1,
			status ENUM('active','resolved') NOT NULL DEFAULT 'active',
		treated_by INT UNSIGNED NULL,
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			last_escalated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			treated_at TIMESTAMP NULL DEFAULT NULL,
			resolved_at TIMESTAMP NULL DEFAULT NULL,
			UNIQUE KEY uq_farm_crop_threat (crop_id),
			INDEX idx_farm_crop_threat_status (status,started_at),
			INDEX idx_farm_crop_threat_actor (treated_by,treated_at),
			CONSTRAINT fk_farm_crop_threat_crop FOREIGN KEY (crop_id) REFERENCES farm_crops(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_crop_threat_actor FOREIGN KEY (treated_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_crop_mastery (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			crop_id BIGINT UNSIGNED NOT NULL UNIQUE,
			account_id INT UNSIGNED NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			experience_awarded SMALLINT UNSIGNED NOT NULL,
			quality_percent TINYINT UNSIGNED NOT NULL,
			harvest_quantity SMALLINT UNSIGNED NOT NULL,
			harvested_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_crop_mastery_player (account_id,crop_key,harvested_at),
			CONSTRAINT fk_farm_crop_mastery_harvest FOREIGN KEY (crop_id) REFERENCES farm_crops(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_crop_mastery_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_crop_mastery_kind FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_seed_inventory (
			account_id INT UNSIGNED NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			quantity INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id,crop_key),
			CONSTRAINT fk_farm_seed_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_seed_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_storage (
			account_id INT UNSIGNED NOT NULL,
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			quantity INT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id,region_key,crop_key),
			CONSTRAINT fk_farm_storage_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_storage_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_storage_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_storage_capacity (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			capacity INT UNSIGNED NOT NULL DEFAULT 600,
			level TINYINT UNSIGNED NOT NULL DEFAULT 1,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_farm_storage_capacity_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_storage_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			action ENUM('harvest','market_sale','contract_delivery','business_deposit','business_withdrawal','consumed') NOT NULL,
			quantity INT UNSIGNED NOT NULL,
			unit_price_cents INT UNSIGNED NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_storage_ledger (account_id,created_at),
			CONSTRAINT fk_farm_storage_tx_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_storage_tx_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_storage_tx_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_market_prices (
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			price_cents INT UNSIGNED NOT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (region_key,crop_key),
			CONSTRAINT fk_farm_market_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_market_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_market_price_history (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			price_cents INT UNSIGNED NOT NULL,
			price_source ENUM('season','weather','trade') NOT NULL DEFAULT 'trade',
			recorded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_market_history (region_key,crop_key,recorded_at),
			CONSTRAINT fk_farm_market_history_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_market_history_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_contracts (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			quantity INT UNSIGNED NOT NULL,
			reward_cents INT UNSIGNED NOT NULL,
			accepted_by INT UNSIGNED NULL,
			status ENUM('open','accepted','completed','expired','cancelled') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			expires_at TIMESTAMP NOT NULL,
			INDEX idx_farm_contract_board (region_key,status,expires_at),
			INDEX idx_farm_contract_player (accepted_by,status,expires_at),
			CONSTRAINT fk_farm_contract_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_contract_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key),
			CONSTRAINT fk_farm_contract_player FOREIGN KEY (accepted_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_contract_deliveries (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			contract_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			quantity INT UNSIGNED NOT NULL,
			reward_cents INT UNSIGNED NOT NULL,
			delivered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_delivery_contract (contract_id,delivered_at),
			INDEX idx_farm_delivery_player (account_id,delivered_at),
			CONSTRAINT fk_farm_delivery_contract FOREIGN KEY (contract_id) REFERENCES farm_contracts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_delivery_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_cooperative_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NOT NULL,
			target_quantity INT UNSIGNED NOT NULL,
			delivered_quantity INT UNSIGNED NOT NULL DEFAULT 0,
			reward_cents INT UNSIGNED NOT NULL,
			status ENUM('open','completed','expired','cancelled') NOT NULL DEFAULT 'open',
			expires_at TIMESTAMP NOT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_coop_board (region_key,status,expires_at,id),
			CONSTRAINT fk_farm_coop_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_coop_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_cooperative_contributions (
			order_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			quantity INT UNSIGNED NOT NULL DEFAULT 0,
			reward_cents INT UNSIGNED NOT NULL DEFAULT 0,
			first_delivery_at TIMESTAMP NULL DEFAULT NULL,
			last_delivery_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (order_id,account_id),
			INDEX idx_farm_coop_contributor (account_id,last_delivery_at),
			CONSTRAINT fk_farm_coop_contribution_order FOREIGN KEY (order_id) REFERENCES farm_cooperative_orders(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_coop_contribution_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_machinery (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			machine_key VARCHAR(24) NOT NULL,
			name VARCHAR(48) NOT NULL,
			condition_percent TINYINT UNSIGNED NOT NULL DEFAULT 100,
			upgrade_level TINYINT UNSIGNED NOT NULL DEFAULT 1,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_machine_owner (account_id,machine_key),
			UNIQUE KEY uq_farm_machine_owner_type (account_id,machine_key),
			CONSTRAINT fk_farm_machine_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_vehicle_fleet (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			vehicle_key VARCHAR(24) NOT NULL,
			model SMALLINT UNSIGNED NOT NULL,
			name VARCHAR(48) NOT NULL,
			last_state LONGTEXT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			UNIQUE KEY uq_farm_vehicle_owner_type (account_id,vehicle_key),
			INDEX idx_farm_vehicle_model (model,vehicle_key),
			CONSTRAINT fk_farm_vehicle_machinery FOREIGN KEY (account_id,vehicle_key) REFERENCES farm_machinery(account_id,machine_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_products (
			product_key VARCHAR(32) NOT NULL PRIMARY KEY,
			name VARCHAR(48) NOT NULL,
			building_key VARCHAR(24) NOT NULL,
			output_item VARCHAR(32) NOT NULL,
			input_item VARCHAR(32) NOT NULL,
			input_crop_key VARCHAR(24) NULL,
			input_quantity SMALLINT UNSIGNED NOT NULL,
			output_quantity SMALLINT UNSIGNED NOT NULL,
			production_seconds INT UNSIGNED NOT NULL,
			market_price_cents INT UNSIGNED NOT NULL,
			minimum_level SMALLINT UNSIGNED NOT NULL DEFAULT 1,
			enabled TINYINT(1) NOT NULL DEFAULT 1,
			INDEX idx_farm_product_building (building_key,enabled,minimum_level),
			CONSTRAINT fk_farm_product_crop FOREIGN KEY (input_crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_cooperative_product_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			product_key VARCHAR(32) NOT NULL,
			target_quantity INT UNSIGNED NOT NULL,
			delivered_quantity INT UNSIGNED NOT NULL DEFAULT 0,
			reward_cents BIGINT UNSIGNED NOT NULL,
			status ENUM('open','completed','expired','cancelled') NOT NULL DEFAULT 'open',
			expires_at TIMESTAMP NOT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_coop_product_board (region_key,status,expires_at,id),
			CONSTRAINT fk_farm_coop_product_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key),
			CONSTRAINT fk_farm_coop_product_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_cooperative_product_contributions (
			order_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			quantity INT UNSIGNED NOT NULL DEFAULT 0,
			reward_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			first_delivery_at TIMESTAMP NULL DEFAULT NULL,
			last_delivery_at TIMESTAMP NULL DEFAULT NULL,
			PRIMARY KEY (order_id,account_id),
			INDEX idx_farm_coop_product_contributor (account_id,last_delivery_at),
			CONSTRAINT fk_farm_coop_prod_contribution_order FOREIGN KEY (order_id) REFERENCES farm_cooperative_product_orders(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_coop_prod_contribution_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_production_buildings (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_key VARCHAR(24) NOT NULL,
			level TINYINT UNSIGNED NOT NULL DEFAULT 1,
			queue_slots TINYINT UNSIGNED NOT NULL DEFAULT 2,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			UNIQUE KEY uq_farm_building_owner_type (account_id,building_key),
			INDEX idx_farm_building_account (account_id,level),
			CONSTRAINT fk_farm_building_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_building_queues (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_key VARCHAR(24) NOT NULL,
			product_key VARCHAR(32) NOT NULL,
			input_item VARCHAR(32) NOT NULL,
			input_crop_key VARCHAR(24) NULL,
			input_quantity SMALLINT UNSIGNED NOT NULL,
			output_item VARCHAR(32) NOT NULL,
			output_quantity SMALLINT UNSIGNED NOT NULL,
			duration_seconds INT UNSIGNED NOT NULL,
			status ENUM('queued','processing','ready','collected','cancelled') NOT NULL DEFAULT 'queued',
			started_at TIMESTAMP NULL DEFAULT NULL,
			completes_at TIMESTAMP NULL DEFAULT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_farm_queue_owner_state (account_id,status,id),
			INDEX idx_farm_queue_due (status,completes_at),
			CONSTRAINT fk_farm_queue_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_queue_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_product_ingredients (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			product_key VARCHAR(32) NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NULL,
			quantity SMALLINT UNSIGNED NOT NULL,
			sort_order TINYINT UNSIGNED NOT NULL DEFAULT 1,
			UNIQUE KEY uq_farm_recipe_ingredient (product_key,item_name),
			INDEX idx_farm_recipe_ingredient_item (item_name,product_key),
			CONSTRAINT fk_farm_recipe_ingredient_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key) ON DELETE CASCADE,
			CONSTRAINT fk_farm_recipe_ingredient_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_building_queue_ingredients (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			queue_id BIGINT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			crop_key VARCHAR(24) NULL,
			quantity SMALLINT UNSIGNED NOT NULL,
			reserved_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_farm_queue_ingredient (queue_id,item_name),
			INDEX idx_farm_queue_ingredient_item (item_name,queue_id),
			CONSTRAINT fk_farm_queue_ingredient_queue FOREIGN KEY (queue_id) REFERENCES farm_building_queues(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_queue_ingredient_crop FOREIGN KEY (crop_key) REFERENCES farm_crop_catalog(crop_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_processed_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			queue_id BIGINT UNSIGNED NULL,
			product_key VARCHAR(32) NOT NULL,
			action ENUM('collected','market_sale') NOT NULL,
			quantity INT UNSIGNED NOT NULL,
			amount_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_processed_owner_history (account_id,created_at,id),
			INDEX idx_farm_processed_product_history (product_key,created_at),
			CONSTRAINT fk_farm_processed_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_processed_queue FOREIGN KEY (queue_id) REFERENCES farm_building_queues(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_processed_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_building_mastery (
			account_id INT UNSIGNED NOT NULL,
			building_key VARCHAR(24) NOT NULL,
			production_seconds BIGINT UNSIGNED NOT NULL DEFAULT 0,
			completed_jobs INT UNSIGNED NOT NULL DEFAULT 0,
			mastery_level TINYINT UNSIGNED NOT NULL DEFAULT 0,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (account_id,building_key),
			INDEX idx_farm_mastery_level (building_key,mastery_level,production_seconds),
			CONSTRAINT fk_farm_mastery_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_product_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			region_key VARCHAR(32) NOT NULL,
			product_key VARCHAR(32) NOT NULL,
			quantity SMALLINT UNSIGNED NOT NULL,
			reward_cents INT UNSIGNED NOT NULL,
			destination_key VARCHAR(24) NOT NULL DEFAULT 'commerce',
			destination_name VARCHAR(48) NOT NULL DEFAULT 'Los Santos Commerce',
			destination_x DECIMAL(10,3) NOT NULL DEFAULT 1352.310,
			destination_y DECIMAL(10,3) NOT NULL DEFAULT -1758.300,
			destination_z DECIMAL(8,3) NOT NULL DEFAULT 12.510,
			status ENUM('open','accepted','completed','expired','cancelled') NOT NULL DEFAULT 'open',
			accepted_by INT UNSIGNED NULL,
			expires_at TIMESTAMP NOT NULL,
			accepted_at TIMESTAMP NULL DEFAULT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_product_orders_board (region_key,status,expires_at,id),
			INDEX idx_farm_product_orders_player (accepted_by,status,expires_at),
			CONSTRAINT fk_farm_product_order_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key) ON DELETE CASCADE,
			CONSTRAINT fk_farm_product_order_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key),
			CONSTRAINT fk_farm_product_order_account FOREIGN KEY (accepted_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_product_order_deliveries (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			order_id BIGINT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			product_key VARCHAR(32) NOT NULL,
			quantity SMALLINT UNSIGNED NOT NULL,
			reward_cents INT UNSIGNED NOT NULL,
			delivered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_product_delivery_player (account_id,delivered_at,id),
			CONSTRAINT fk_farm_product_delivery_order FOREIGN KEY (order_id) REFERENCES farm_product_orders(id),
			CONSTRAINT fk_farm_product_delivery_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_product_delivery_product FOREIGN KEY (product_key) REFERENCES farm_products(product_key)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_livestock_buildings (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_key VARCHAR(24) NOT NULL,
			level TINYINT UNSIGNED NOT NULL DEFAULT 1,
			capacity TINYINT UNSIGNED NOT NULL DEFAULT 3,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			UNIQUE KEY uq_farm_livestock_owner_building (account_id,building_key),
			INDEX idx_farm_livestock_account (account_id,level),
			CONSTRAINT fk_farm_livestock_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_animals (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			building_id BIGINT UNSIGNED NOT NULL,
			animal_key VARCHAR(16) NOT NULL,
			sex ENUM('female','male') NOT NULL DEFAULT 'female',
			birth_order_id BIGINT UNSIGNED NULL,
			status ENUM('hungry','producing','ready','breeding') NOT NULL DEFAULT 'hungry',
			fed_at TIMESTAMP NULL DEFAULT NULL,
			ready_at TIMESTAMP NULL DEFAULT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_animals_cycle (building_id,status,ready_at,id),
			INDEX idx_farm_animals_type (animal_key,status),
			UNIQUE KEY uq_farm_animal_birth_order (birth_order_id),
			CONSTRAINT fk_farm_animal_building FOREIGN KEY (building_id) REFERENCES farm_livestock_buildings(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_livestock_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_id BIGINT UNSIGNED NULL,
			animal_key VARCHAR(16) NOT NULL,
			action ENUM('purchased','fed','collected') NOT NULL,
			item_name VARCHAR(32) NULL,
			quantity SMALLINT UNSIGNED NOT NULL DEFAULT 1,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_livestock_history (account_id,created_at,id),
			INDEX idx_farm_livestock_building_history (building_id,created_at),
			CONSTRAINT fk_farm_livestock_tx_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_livestock_tx_building FOREIGN KEY (building_id) REFERENCES farm_livestock_buildings(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_animal_breeding_orders (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_id BIGINT UNSIGNED NOT NULL,
			parent_one_animal_id BIGINT UNSIGNED NULL,
			parent_two_animal_id BIGINT UNSIGNED NULL,
			produced_animal_id BIGINT UNSIGNED NULL,
			feed_item_name VARCHAR(32) NOT NULL DEFAULT 'carrot',
			feed_crop_key VARCHAR(24) NOT NULL DEFAULT 'carrot',
			feed_quantity SMALLINT UNSIGNED NOT NULL DEFAULT 3,
			cost_cents INT UNSIGNED NOT NULL DEFAULT 12500,
			status ENUM('pending','gestating','ready','collecting','completed','cancelled') NOT NULL DEFAULT 'pending',
			started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			ready_at TIMESTAMP NOT NULL,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_farm_breeding_owner_status (account_id,status,ready_at,id),
			INDEX idx_farm_breeding_building (building_id,status,ready_at),
			CONSTRAINT fk_farm_breeding_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_breeding_building FOREIGN KEY (building_id) REFERENCES farm_livestock_buildings(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_breeding_parent_one FOREIGN KEY (parent_one_animal_id) REFERENCES farm_animals(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_breeding_parent_two FOREIGN KEY (parent_two_animal_id) REFERENCES farm_animals(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_breeding_animal FOREIGN KEY (produced_animal_id) REFERENCES farm_animals(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_animal_sales (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL,
			building_id BIGINT UNSIGNED NOT NULL,
			animal_key VARCHAR(16) NOT NULL,
			refund_cents INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_animal_sales_owner (account_id,created_at,id),
			INDEX idx_farm_animal_sales_building (building_id,created_at),
			CONSTRAINT fk_farm_animal_sales_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_animal_sales_building FOREIGN KEY (building_id) REFERENCES farm_livestock_buildings(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_animal_market_listings (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			seller_account_id INT UNSIGNED NOT NULL,
			buyer_account_id INT UNSIGNED NULL,
			source_building_id BIGINT UNSIGNED NOT NULL,
			animal_key VARCHAR(16) NOT NULL,
			animal_sex ENUM('female','male') NOT NULL DEFAULT 'female',
			asking_price_cents INT UNSIGNED NOT NULL,
			status ENUM('pending','open','sold','cancelled') NOT NULL DEFAULT 'pending',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			completed_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_farm_animal_market_status (status,created_at,id),
			INDEX idx_farm_animal_market_seller (seller_account_id,status,created_at),
			CONSTRAINT fk_farm_animal_market_seller FOREIGN KEY (seller_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_animal_market_buyer FOREIGN KEY (buyer_account_id) REFERENCES accounts(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_animal_market_source FOREIGN KEY (source_building_id) REFERENCES farm_livestock_buildings(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_orchard_trees (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			plot_id INT UNSIGNED NOT NULL,
			tree_key VARCHAR(16) NOT NULL,
			planted_by INT UNSIGNED NOT NULL,
			status ENUM('growing','ready','regrowing','stump','removed') NOT NULL DEFAULT 'growing',
			harvests_remaining TINYINT UNSIGNED NOT NULL DEFAULT 3,
			planted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			ready_at TIMESTAMP NULL DEFAULT NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			UNIQUE KEY uq_farm_orchard_plot (plot_id),
			INDEX idx_farm_orchard_cycle (status,ready_at,id),
			INDEX idx_farm_orchard_owner (planted_by,status,tree_key),
			CONSTRAINT fk_farm_orchard_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_orchard_planter FOREIGN KEY (planted_by) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_orchard_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			tree_id BIGINT UNSIGNED NULL,
			plot_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			tree_key VARCHAR(16) NOT NULL,
			action ENUM('planted','harvested','stump_cleared') NOT NULL,
			item_name VARCHAR(32) NULL,
			quantity SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_orchard_tx_account (account_id,created_at,id),
			INDEX idx_farm_orchard_tx_plot (plot_id,created_at),
			CONSTRAINT fk_farm_orchard_tx_tree FOREIGN KEY (tree_id) REFERENCES farm_orchard_trees(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_orchard_tx_plot FOREIGN KEY (plot_id) REFERENCES farm_plots(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_orchard_tx_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_market_listings (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			seller_account_id INT UNSIGNED NOT NULL,
			item_name VARCHAR(32) NOT NULL,
			listed_quantity SMALLINT UNSIGNED NOT NULL,
			remaining_quantity SMALLINT UNSIGNED NOT NULL,
			unit_price_cents INT UNSIGNED NOT NULL,
			status ENUM('open','sold','cancelled') NOT NULL DEFAULT 'open',
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			INDEX idx_farm_market_board (status,created_at,id),
			INDEX idx_farm_market_seller (seller_account_id,status,created_at),
			INDEX idx_farm_market_item (item_name,status,remaining_quantity),
			CONSTRAINT fk_farm_market_seller FOREIGN KEY (seller_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_market_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			listing_id BIGINT UNSIGNED NULL,
			action ENUM('listed','purchased','cancelled') NOT NULL,
			seller_account_id INT UNSIGNED NOT NULL,
			buyer_account_id INT UNSIGNED NULL,
			item_name VARCHAR(32) NOT NULL,
			quantity SMALLINT UNSIGNED NOT NULL,
			unit_price_cents INT UNSIGNED NOT NULL,
			gross_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			fee_cents BIGINT UNSIGNED NOT NULL DEFAULT 0,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_farm_market_tx_seller (seller_account_id,created_at,id),
			INDEX idx_farm_market_tx_buyer (buyer_account_id,created_at,id),
			INDEX idx_farm_market_tx_listing (listing_id,created_at),
			CONSTRAINT fk_farm_market_tx_listing FOREIGN KEY (listing_id) REFERENCES farm_market_listings(id) ON DELETE SET NULL,
			CONSTRAINT fk_farm_market_tx_seller FOREIGN KEY (seller_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_farm_market_tx_buyer FOREIGN KEY (buyer_account_id) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS farm_weather (
			region_key VARCHAR(32) NOT NULL PRIMARY KEY,
			condition_key ENUM('sunny','cloudy','rain','storm') NOT NULL DEFAULT 'sunny',
			precipitation_percent TINYINT UNSIGNED NOT NULL DEFAULT 0,
			forecast_key ENUM('sunny','cloudy','rain','storm') NOT NULL DEFAULT 'cloudy',
			forecast_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_farm_weather_region FOREIGN KEY (region_key) REFERENCES farm_regions(region_key) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organization_members (
			organization_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL UNIQUE,
			member_rank ENUM('leader','member') NOT NULL DEFAULT 'member',
			joined_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (organization_id, account_id),
			CONSTRAINT fk_org_member_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
			CONSTRAINT fk_org_member_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organization_vehicles (
			vehicle_id INT UNSIGNED NOT NULL PRIMARY KEY,
			organization_id INT UNSIGNED NOT NULL,
			assigned_by INT UNSIGNED NULL,
			assigned_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_org_vehicles_organization (organization_id, assigned_at),
			CONSTRAINT fk_org_vehicle_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
			CONSTRAINT fk_org_vehicle_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
			CONSTRAINT fk_org_vehicle_assigned_by FOREIGN KEY (assigned_by) REFERENCES accounts(id) ON DELETE SET NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organization_treasury (
			organization_id INT UNSIGNED NOT NULL PRIMARY KEY,
			balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_org_treasury_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organization_treasury_transactions (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			organization_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			transaction_type ENUM('deposit','withdraw') NOT NULL,
			amount DECIMAL(12,2) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_org_treasury_history (organization_id, id),
			CONSTRAINT fk_org_transaction_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
			CONSTRAINT fk_org_transaction_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS organization_messages (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			organization_id INT UNSIGNED NOT NULL,
			account_id INT UNSIGNED NOT NULL,
			message VARCHAR(280) NOT NULL,
			sent_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_organization_messages (organization_id, id),
			CONSTRAINT fk_organization_message_org FOREIGN KEY (organization_id) REFERENCES organizations(id) ON DELETE CASCADE,
			CONSTRAINT fk_organization_message_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS vehicle_market (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			vehicle_id INT UNSIGNED NOT NULL UNIQUE,
			seller_account_id INT UNSIGNED NOT NULL,
			asking_price DECIMAL(12,2) NOT NULL,
			listed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_vehicle_market_price (asking_price),
			CONSTRAINT fk_market_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id) ON DELETE CASCADE,
			CONSTRAINT fk_market_seller FOREIGN KEY (seller_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS phone_numbers (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			account_id INT UNSIGNED NOT NULL UNIQUE,
			phone_number VARCHAR(16) NULL UNIQUE,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_phone_number_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS phone_messages (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			sender_account_id INT UNSIGNED NOT NULL,
			receiver_account_id INT UNSIGNED NOT NULL,
			message VARCHAR(280) NOT NULL,
			sent_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			read_at TIMESTAMP NULL DEFAULT NULL,
			INDEX idx_phone_inbox (receiver_account_id, sent_at),
			INDEX idx_phone_outbox (sender_account_id, sent_at),
			INDEX idx_phone_inbox_order (receiver_account_id, id),
			INDEX idx_phone_outbox_order (sender_account_id, id),
			INDEX idx_phone_unread (receiver_account_id, read_at),
			CONSTRAINT fk_phone_message_sender FOREIGN KEY (sender_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_phone_message_receiver FOREIGN KEY (receiver_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS phone_contacts (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			owner_account_id INT UNSIGNED NOT NULL,
			phone_number VARCHAR(16) NOT NULL,
			contact_name VARCHAR(32) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_phone_contact_number (owner_account_id, phone_number),
			INDEX idx_phone_contact_name (owner_account_id, contact_name),
			CONSTRAINT fk_phone_contact_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS phone_blocked_numbers (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			owner_account_id INT UNSIGNED NOT NULL,
			phone_number VARCHAR(16) NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			UNIQUE KEY uq_phone_blocked_number (owner_account_id, phone_number),
			CONSTRAINT fk_phone_block_owner FOREIGN KEY (owner_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS law_records (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			wanted_level TINYINT UNSIGNED NOT NULL DEFAULT 0,
			jail_until BIGINT UNSIGNED NULL,
			last_crime VARCHAR(180) NULL,
			updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			CONSTRAINT fk_law_record_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS police_tickets (
			id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			officer_account_id INT UNSIGNED NULL,
			target_account_id INT UNSIGNED NOT NULL,
			amount DECIMAL(12,2) NOT NULL,
			reason VARCHAR(180) NOT NULL,
			issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_police_ticket_target (target_account_id, issued_at),
			CONSTRAINT fk_ticket_officer FOREIGN KEY (officer_account_id) REFERENCES accounts(id) ON DELETE SET NULL,
			CONSTRAINT fk_ticket_target FOREIGN KEY (target_account_id) REFERENCES accounts(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		"ALTER TABLE accounts MODIFY COLUMN money DECIMAL(12,2) NOT NULL DEFAULT 2500.00",
		("ALTER TABLE accounts MODIFY COLUMN username VARCHAR(%d) NOT NULL"):
			format(RPG_CONFIG.account.databaseUsernameLength),
		"ALTER TABLE player_business_shift_tasks MODIFY COLUMN task_type ENUM('service_order','transport_delivery','shop_sale','fuel_sale','farm_purchase') NOT NULL",
	}
	local indexMigrations = {
		{ tableName = "account_job_runs", indexName = "idx_job_run_account_id", columns = "account_id,id" },
		{ tableName = "service_calls", indexName = "idx_service_calls_caller_status", columns = "caller_account_id,status" },
		{ tableName = "faction_applications", indexName = "idx_faction_application_status_created", columns = "status,created_at,id" },
		{ tableName = "bank_savings_contributions", indexName = "idx_bank_savings_contribution_account", columns = "account_id,id" },
		{ tableName = "phone_messages", indexName = "idx_phone_inbox_order", columns = "receiver_account_id,id" },
		{ tableName = "phone_messages", indexName = "idx_phone_outbox_order", columns = "sender_account_id,id" },
		{ tableName = "phone_messages", indexName = "idx_phone_unread", columns = "receiver_account_id,read_at" },
		{ tableName = "player_businesses", indexName = "idx_player_businesses_status_created", columns = "status,created_at,id" },
	}
	async(function()
		for _, sql in ipairs(statements) do
			local result = awaitQuery(sql)
			if result == false then
				schemaStarting = false
				log(
					"Nie udało się utworzyć schematu MySQL; ponowię próbę po odtworzeniu połączenia.",
					1
				)
				if database then
					destroyElement(database)
					database = nil
				end
				return
			end
		end
		local farmCropQualityColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_crops' AND COLUMN_NAME='quality_percent' LIMIT 1]])
		if farmCropQualityColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic jakosci upraw; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not farmCropQualityColumn or not farmCropQualityColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_crops ADD COLUMN quality_percent TINYINT UNSIGNED NOT NULL DEFAULT 50 AFTER expected_yield")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac jakosci upraw; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local farmCropMasteryLevelColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_crops' AND COLUMN_NAME='seed_mastery_level' LIMIT 1]])
		if farmCropMasteryLevelColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic mistrzostwa upraw; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not farmCropMasteryLevelColumn or not farmCropMasteryLevelColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_crops ADD COLUMN seed_mastery_level TINYINT UNSIGNED NOT NULL DEFAULT 1 AFTER expected_yield")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac mistrzostwa upraw; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local farmMachineUpgradeColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_machinery' AND COLUMN_NAME='upgrade_level' LIMIT 1]])
		if farmMachineUpgradeColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic poziomow maszyn farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not farmMachineUpgradeColumn or not farmMachineUpgradeColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_machinery ADD COLUMN upgrade_level TINYINT UNSIGNED NOT NULL DEFAULT 1 AFTER condition_percent")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac poziomow maszyn farmy; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local eventTypeRows = awaitQuery([[SELECT COLUMN_TYPE FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='player_events' AND COLUMN_NAME='event_type' LIMIT 1]])
		if eventTypeRows == false then
			schemaStarting = false
			log("Nie udaĹ‚o siÄ™ sprawdziÄ‡ typu wydarzeĹ„ w schemacie MySQL; ponowiÄ™ poĹ‚Ä…czenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local eventType = eventTypeRows and eventTypeRows[1] and tostring(eventTypeRows[1].COLUMN_TYPE or "") or ""
		if not eventType:find("'derby'", 1, true) then
			local migrated = awaitQuery("ALTER TABLE player_events MODIFY COLUMN event_type ENUM('race','derby','meetup','tournament','convoy','quiz','other') NOT NULL DEFAULT 'other'")
			if migrated == false then
				schemaStarting = false
				log("Nie udaĹ‚o siÄ™ rozszerzyÄ‡ typĂłw wydarzeĹ„ MySQL; ponowiÄ™ poĹ‚Ä…czenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local farmStorageActionRows = awaitQuery([[SELECT COLUMN_TYPE FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_storage_transactions' AND COLUMN_NAME='action' LIMIT 1]])
		if farmStorageActionRows == false then
			schemaStarting = false
			log("Nie udaĹ‚o siÄ™ sprawdziÄ‡ dziennika magazynu farmy; ponowiÄ™ poĹ‚Ä…czenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local farmStorageActionType = farmStorageActionRows and farmStorageActionRows[1]
			and tostring(farmStorageActionRows[1].COLUMN_TYPE or "") or ""
		if farmStorageActionType ~= "" and not farmStorageActionType:find("'consumed'", 1, true) then
			local migrated = awaitQuery([[ALTER TABLE farm_storage_transactions MODIFY COLUMN action
				ENUM('harvest','market_sale','contract_delivery','business_deposit','business_withdrawal','consumed') NOT NULL]])
			if migrated == false then
				schemaStarting = false
				log("Nie udaĹ‚o siÄ™ dodaÄ‡ wpisu zuĹĽycia plonĂłw do dziennika farmy; ponowiÄ™ poĹ‚Ä…czenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local derbySkillColumns = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='player_event_derby_results' AND COLUMN_NAME='skill_status' LIMIT 1]])
		if derbySkillColumns == false then
			schemaStarting = false
			log("Nie udało się sprawdzić postępu umiejętności derby w MySQL; ponowię połączenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not derbySkillColumns or not derbySkillColumns[1] then
			local migrated = awaitQuery("ALTER TABLE player_event_derby_results ADD COLUMN skill_status ENUM('pending','applied') NOT NULL DEFAULT 'pending' AFTER reward_applied_at")
			if migrated == false then
				schemaStarting = false
				log("Nie udało się dodać postępu umiejętności derby w MySQL; ponowię połączenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local farmOrderColumnRows = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_product_orders'
			AND COLUMN_NAME IN ('destination_key','destination_name','destination_x','destination_y','destination_z')]])
		if farmOrderColumnRows == false then
			schemaStarting = false
			log("Nie udało się sprawdzić kolumn tras dostaw farmy; ponowię połączenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local farmOrderColumns = {}
		for _, row in ipairs(farmOrderColumnRows or {}) do farmOrderColumns[tostring(row.COLUMN_NAME)] = true end
		local farmOrderMigrations = {
			{ "destination_key", "ALTER TABLE farm_product_orders ADD COLUMN destination_key VARCHAR(24) NOT NULL DEFAULT 'commerce'" },
			{ "destination_name", "ALTER TABLE farm_product_orders ADD COLUMN destination_name VARCHAR(48) NOT NULL DEFAULT 'Los Santos Commerce'" },
			{ "destination_x", "ALTER TABLE farm_product_orders ADD COLUMN destination_x DECIMAL(10,3) NOT NULL DEFAULT 1352.310" },
			{ "destination_y", "ALTER TABLE farm_product_orders ADD COLUMN destination_y DECIMAL(10,3) NOT NULL DEFAULT -1758.300" },
			{ "destination_z", "ALTER TABLE farm_product_orders ADD COLUMN destination_z DECIMAL(8,3) NOT NULL DEFAULT 12.510" },
		}
		for _, migration in ipairs(farmOrderMigrations) do
			if not farmOrderColumns[migration[1]] then
				local migrated = awaitQuery(migration[2])
				if migrated == false then
					schemaStarting = false
					log("Nie udało się dodać kolumny trasy dostawy farmy: " .. migration[1], 1)
					if database then destroyElement(database); database = nil end
					return
				end
			end
		end
		local animalSexColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animals' AND COLUMN_NAME='sex' LIMIT 1]])
		if animalSexColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic plci zwierzat farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not animalSexColumn or not animalSexColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_animals ADD COLUMN sex ENUM('female','male') NOT NULL DEFAULT 'female' AFTER animal_key")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac plci zwierzat farmy; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local animalSexMigration = awaitQuery("SELECT migration_key FROM schema_migrations WHERE migration_key='farm_animal_sex_v1' LIMIT 1")
		if animalSexMigration == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic migracji plci zwierzat; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not animalSexMigration or not animalSexMigration[1] then
			local backfilled = awaitQuery("UPDATE farm_animals SET sex=IF(MOD(id,2)=0,'male','female')")
			if backfilled == false then
				schemaStarting = false
				log("Nie udalo sie uzupelnic plci posiadanych zwierzat; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
			local marked = awaitQuery("INSERT IGNORE INTO schema_migrations (migration_key) VALUES ('farm_animal_sex_v1')")
			if marked == false then
				schemaStarting = false
				log("Nie udalo sie zapisac migracji plci zwierzat; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local animalStatusColumn = awaitQuery([[SELECT COLUMN_TYPE FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animals' AND COLUMN_NAME='status' LIMIT 1]])
		if animalStatusColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic stanu zwierzat farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local animalStatusType = animalStatusColumn and animalStatusColumn[1] and tostring(animalStatusColumn[1].COLUMN_TYPE or "") or ""
		if animalStatusType ~= "" and not animalStatusType:find("'breeding'", 1, true) then
			local migrated = awaitQuery("ALTER TABLE farm_animals MODIFY COLUMN status ENUM('hungry','producing','ready','breeding') NOT NULL DEFAULT 'hungry'")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac stanu rozrodu zwierzat; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local animalBirthColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animals' AND COLUMN_NAME='birth_order_id' LIMIT 1]])
		if animalBirthColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic identyfikatora potomstwa farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not animalBirthColumn or not animalBirthColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_animals ADD COLUMN birth_order_id BIGINT UNSIGNED NULL UNIQUE AFTER sex")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac identyfikatora potomstwa farmy; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local breedingStatusColumn = awaitQuery([[SELECT COLUMN_TYPE FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animal_breeding_orders' AND COLUMN_NAME='status' LIMIT 1]])
		if breedingStatusColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic statusu rozrodu farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local breedingStatusType = breedingStatusColumn and breedingStatusColumn[1]
			and tostring(breedingStatusColumn[1].COLUMN_TYPE or "") or ""
		if breedingStatusType ~= "" and (not breedingStatusType:find("'collecting'", 1, true) or not breedingStatusType:find("'pending'", 1, true)) then
			local migrated = awaitQuery("ALTER TABLE farm_animal_breeding_orders MODIFY COLUMN status ENUM('pending','gestating','ready','collecting','completed','cancelled') NOT NULL DEFAULT 'pending'")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac stanu odbioru potomstwa; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local breedingColumnRows = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animal_breeding_orders'
			AND COLUMN_NAME IN ('parent_one_animal_id','parent_two_animal_id','feed_item_name')]])
		if breedingColumnRows == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic kolumn rozrodu zwierzat; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local breedingColumns = {}
		for _, row in ipairs(breedingColumnRows or {}) do breedingColumns[tostring(row.COLUMN_NAME)] = true end
		local breedingMigrations = {
			{ "parent_one_animal_id", "ALTER TABLE farm_animal_breeding_orders ADD COLUMN parent_one_animal_id BIGINT UNSIGNED NULL AFTER building_id" },
			{ "parent_two_animal_id", "ALTER TABLE farm_animal_breeding_orders ADD COLUMN parent_two_animal_id BIGINT UNSIGNED NULL AFTER parent_one_animal_id" },
			{ "feed_item_name", "ALTER TABLE farm_animal_breeding_orders ADD COLUMN feed_item_name VARCHAR(32) NOT NULL DEFAULT 'carrot' AFTER produced_animal_id" },
		}
		for _, migration in ipairs(breedingMigrations) do
			if not breedingColumns[migration[1]] then
				local migrated = awaitQuery(migration[2])
				if migrated == false then
					schemaStarting = false
					log("Nie udalo sie dodac kolumny rozrodu zwierzat: " .. migration[1], 1)
					if database then destroyElement(database); database = nil end
					return
				end
			end
		end
		local listingSexColumn = awaitQuery([[SELECT COLUMN_NAME FROM information_schema.columns
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='farm_animal_market_listings' AND COLUMN_NAME='animal_sex' LIMIT 1]])
		if listingSexColumn == false then
			schemaStarting = false
			log("Nie udalo sie sprawdzic plci zwierzat na gieldzie farmy; ponowie polaczenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		if not listingSexColumn or not listingSexColumn[1] then
			local migrated = awaitQuery("ALTER TABLE farm_animal_market_listings ADD COLUMN animal_sex ENUM('female','male') NOT NULL DEFAULT 'female' AFTER animal_key")
			if migrated == false then
				schemaStarting = false
				log("Nie udalo sie dodac plci zwierzat na gieldzie farmy; ponowie polaczenie.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local indexRows = awaitQuery([[SELECT TABLE_NAME, INDEX_NAME FROM information_schema.statistics
			WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME IN
			('account_job_runs','service_calls','faction_applications','bank_savings_contributions','phone_messages','player_businesses')]])
		if indexRows == false then
			schemaStarting = false
			log("Nie udało się sprawdzić indeksów schematu MySQL; ponowię połączenie.", 1)
			if database then destroyElement(database); database = nil end
			return
		end
		local existingIndexes = {}
		for _, index in ipairs(indexRows or {}) do
			existingIndexes[tostring(index.TABLE_NAME) .. ":" .. tostring(index.INDEX_NAME)] = true
		end
		for _, migration in ipairs(indexMigrations) do
			local key = migration.tableName .. ":" .. migration.indexName
			if not existingIndexes[key] then
				local migrated = awaitQuery(("CREATE INDEX %s ON %s (%s) ALGORITHM=INPLACE LOCK=NONE"):format(
					migration.indexName, migration.tableName, migration.columns
				))
				if migrated == false then
					schemaStarting = false
					log("Nie udało się dodać indeksu " .. migration.indexName .. "; ponowię połączenie.", 1)
					if database then destroyElement(database); database = nil end
					return
				end
			end
		end
		local propertyRows, propertyParams = {}, {}
		for _, property in ipairs(RPG_CONFIG.properties or {}) do
			propertyRows[#propertyRows + 1] = "(?,?,?)"
			propertyParams[#propertyParams + 1] = property.key
			propertyParams[#propertyParams + 1] = property.name
			propertyParams[#propertyParams + 1] = moneyToDatabase(property.price)
		end
		if #propertyRows > 0 then
			local seeded = awaitQuery(
				"INSERT INTO properties (property_key,name,price) VALUES " .. table.concat(propertyRows, ",") ..
					" ON DUPLICATE KEY UPDATE name=VALUES(name),price=VALUES(price)",
				unpackArgs(propertyParams, 1, #propertyParams)
			)
			if seeded == false then
				schemaStarting = false
				log("Nie udało się zsynchronizować katalogu nieruchomości; ponowię połączenie z MySQL.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		local engineService = RPG_CONFIG.vehicleService and RPG_CONFIG.vehicleService.engineRepair
		if type(engineService) == "table" then
			local serviceKey = tostring(engineService.serviceKey or "engine_repair")
			local seededService = awaitQuery(
				[[INSERT INTO vehicle_service_catalog
					(service_key,display_name,base_price_cents,price_per_damage_point_cents,maximum_price_cents,enabled)
					VALUES (?,?,?,?,?,1)
					ON DUPLICATE KEY UPDATE display_name=VALUES(display_name),
					base_price_cents=VALUES(base_price_cents),
					price_per_damage_point_cents=VALUES(price_per_damage_point_cents),
					maximum_price_cents=VALUES(maximum_price_cents),enabled=1]],
				serviceKey,
				tostring(engineService.label or "Naprawa silnika"),
				math.max(0, math.floor(tonumber(engineService.basePriceCents) or 0)),
				math.max(0, math.floor(tonumber(engineService.pricePerDamagePointCents) or 0)),
				math.max(0, math.floor(tonumber(engineService.maximumPriceCents) or 0))
			)
			if seededService == false then
				schemaStarting = false
				log("Nie udało się zsynchronizować katalogu serwisu pojazdów; ponowię połączenie z MySQL.", 1)
				if database then destroyElement(database); database = nil end
				return
			end
		end
		databaseReady = true
		schemaStarting = false
		ensureReadDatabases()
		log("MySQL połączony; schemat gotowy.", 3)
		for _, callback in ipairs(readinessWaiters) do
			async(callback)
		end
		readinessWaiters = {}
		triggerEvent("rpg:databaseReady", resourceRoot)
	end)
end

local function connectDatabase()
	if database or databaseReady then
		return
	end
	local cfg = RPG_CONFIG.database
	database = dbConnect(
		"mysql",
		("dbname=%s;host=%s;port=%d;charset=%s"):format(cfg.name, cfg.host, cfg.port, cfg.charset),
		cfg.user,
		cfg.password,
		"share=0"
	)
	if not database then
		log("Nie można połączyć z MySQL. Sprawdź, czy docker compose up -d działa.", 1)
		return
	end
	createSchema()
end

addEventHandler("onResourceStart", resourceRoot, function()
	connectDatabase()
	setTimer(function()
		local snapshot = getDatabaseRuntimeMetrics()
		if databaseMetrics.completed > 0 then
			log(("MySQL 60s: %d queries, average %d ms, max %d ms, max queue wait %d ms, errors %d, active %d, queued %d, read connections %d/%d."):format(
				databaseMetrics.completed,
				snapshot.averageLatencyMs,
				databaseMetrics.maxLatencyMs,
				databaseMetrics.maxQueueWaitMs,
				databaseMetrics.failed,
				databaseMetrics.active,
				databaseMetrics.queued,
				snapshot.readConnections,
				readDatabaseCount
			))
		end
		if databaseReady then
			ensureReadDatabases()
			local cleanup = getRealTime().timestamp >= runtimeMetricsCleanupAt + 86400
			async(function()
				awaitQuery([[INSERT INTO server_runtime_metrics
					(online_players,max_players,active_queries,queries_per_minute,failed_queries,average_latency_ms,max_latency_ms)
					VALUES (?,?,?,?,?,?,?)]],
					snapshot.playerCount,
					snapshot.maxPlayers,
					snapshot.activeQueries,
					snapshot.queriesInWindow,
					snapshot.failedQueries,
					snapshot.averageLatencyMs,
					snapshot.maxLatencyMs
				)
				if cleanup then
					local cleanupResult = awaitQuery(
						"DELETE FROM server_runtime_metrics WHERE captured_at < CURRENT_TIMESTAMP - INTERVAL 30 DAY"
					)
					if cleanupResult ~= false then runtimeMetricsCleanupAt = getRealTime().timestamp end
				end
			end)
		end
		databaseMetrics.completed = 0
		databaseMetrics.failed = 0
		databaseMetrics.rejected = 0
		databaseMetrics.totalLatencyMs = 0
		databaseMetrics.maxLatencyMs = 0
		databaseMetrics.totalQueueWaitMs = 0
		databaseMetrics.queueWaitSamples = 0
		databaseMetrics.maxQueueWaitMs = 0
	end, 60000, 0)
	setTimer(function()
		if not databaseReady and not schemaStarting then
			if database then
				destroyElement(database)
				database = nil
			end
			connectDatabase()
		end
	end, RPG_CONFIG.gameplay.runtime.databaseReconnectIntervalMs, 0)
end)
