local pendingAccountSessions = {}
local pendingAccountSessionsByPlayer = {}
local activeAccountHydrations = 0
local maxConcurrentAccountHydrations = math.max(
	1,
	math.min(64, tonumber(RPG_CONFIG.account.accountHydrationConcurrency) or 16)
)
local accountHydrationQueue = {}
local accountHydrationQueueHead = 1
local accountHydrationQueueTail = 0

local function resumeAccountHydration(thread)
	setTimer(function()
		local ok, err = coroutine.resume(thread)
		if not ok then
			outputDebugString("[San Andreas RPG] Błąd kolejki logowania: " .. tostring(err), 1)
		end
	end, 0, 1)
end

local function acquireAccountHydrationSlot(player)
	if activeAccountHydrations < maxConcurrentAccountHydrations then
		activeAccountHydrations = activeAccountHydrations + 1
		return true
	end
	local thread = coroutine.running()
	if not thread then return false end
	accountHydrationQueueTail = accountHydrationQueueTail + 1
	accountHydrationQueue[accountHydrationQueueTail] = { thread = thread, player = player }
	coroutine.yield()
	return true
end

local function releaseAccountHydrationSlot()
	while accountHydrationQueueHead <= accountHydrationQueueTail do
		local waiter = accountHydrationQueue[accountHydrationQueueHead]
		accountHydrationQueue[accountHydrationQueueHead] = nil
		accountHydrationQueueHead = accountHydrationQueueHead + 1
		if waiter and isElement(waiter.player) then
			resumeAccountHydration(waiter.thread)
			return
		end
	end
	accountHydrationQueue = {}
	accountHydrationQueueHead = 1
	accountHydrationQueueTail = 0
	activeAccountHydrations = math.max(0, activeAccountHydrations - 1)
end

local function releasePendingAccountSession(player)
	local accountId = pendingAccountSessionsByPlayer[player]
	if accountId and pendingAccountSessions[accountId] == player then
		pendingAccountSessions[accountId] = nil
	end
	pendingAccountSessionsByPlayer[player] = nil
end

local function loadOwnedVehicles(account, rows)
	account.vehicles = {}
	rows = rows or awaitReadQuery(
		[[SELECT v.id, v.model, v.name, v.state, m.id AS market_listing_id,
			org.organization_id
			FROM vehicles v
			LEFT JOIN vehicle_market m ON m.vehicle_id=v.id
			LEFT JOIN organization_vehicles org ON org.vehicle_id=v.id
			WHERE v.owner_id=? ORDER BY v.id]],
		account.id
	)
	for _, row in ipairs(rows or {}) do
		account.vehicles[#account.vehicles + 1] = {
			id = tonumber(row.id),
			model = tonumber(row.model),
			name = row.name,
			state = type(row.state) == "table" and row.state or fromJSON(row.state) or {},
			marketListingId = tonumber(row.market_listing_id) or false,
			organizationId = tonumber(row.organization_id) or false,
		}
	end
end

local function loadAccountForPlayer(player, row)
	if not isElement(player) or getAccountForPlayer(player) then
		return
	end
	local currentSession = getOnlinePlayerByAccountId(row.id)
	if currentSession and currentSession ~= player then
		triggerClientEvent(player, "rpg:authResult", resourceRoot, false, "To konto jest już zalogowane.")
		return
	end
	local accountId = tonumber(row.id)
	if not accountId or pendingAccountSessions[accountId] then
		triggerClientEvent(player, "rpg:authResult", resourceRoot, false, "Logowanie na to konto już trwa.")
		return
	end
	pendingAccountSessions[accountId] = player
	pendingAccountSessionsByPlayer[player] = accountId

	local account = {
		id = tonumber(row.id),
		username = row.username,
		moneyCents = math.floor((tonumber(row.money) or 0) * 100 + 0.5),
		level = tonumber(row.level) or 1,
		experience = tonumber(row.experience) or 0,
		faction = row.faction ~= "" and row.faction or false,
		licenses = {},
		inventory = {},
		vehicles = {},
		wardrobe = {},
		skin = 0,
		adminRank = 0,
	}
	if not acquireAccountHydrationSlot(player) then
		releasePendingAccountSession(player)
		return
	end
	if not isElement(player) then
		releaseAccountHydrationSlot()
		releasePendingAccountSession(player)
		return
	end
	local seededRows = awaitQueries({
		{ sql = "INSERT IGNORE INTO account_needs (account_id) VALUES (?)", params = { account.id } },
		{ sql = "INSERT IGNORE INTO bank_accounts (account_id, balance) VALUES (?, 0.00)", params = { account.id } },
		{ sql = "INSERT IGNORE INTO law_records (account_id) VALUES (?)", params = { account.id } },
	})
	if seededRows == false then
		releaseAccountHydrationSlot()
		releasePendingAccountSession(player)
		if isElement(player) then triggerClientEvent(player, "rpg:authResult", resourceRoot, false, "Baza danych jest chwilowo niedostępna.") end
		return
	end
	local accountReads = awaitReadQuery([[SELECT
		(SELECT JSON_OBJECT('hunger',n.hunger,'thirst',n.thirst) FROM account_needs n WHERE n.account_id=? LIMIT 1) AS needs_json,
		(SELECT a.admin_rank FROM administrators a WHERE a.account_id=? LIMIT 1) AS admin_rank,
		COALESCE((SELECT JSON_OBJECTAGG(i.item_name,i.amount) FROM inventory_items i WHERE i.account_id=?),JSON_OBJECT()) AS inventory_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('license_type',l.license_type)) FROM licenses l WHERE l.account_id=?),JSON_ARRAY()) AS licenses_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('skin_id',w.skin_id,'equipped',w.equipped)) FROM wardrobe w WHERE w.account_id=?),JSON_ARRAY()) AS wardrobe_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('id',v.id,'model',v.model,'name',v.name,'state',v.state,
			'market_listing_id',market.id,'organization_id',org.organization_id))
			FROM vehicles v LEFT JOIN vehicle_market market ON market.vehicle_id=v.id
			LEFT JOIN organization_vehicles org ON org.vehicle_id=v.id WHERE v.owner_id=?),JSON_ARRAY()) AS vehicles_json,
		(SELECT JSON_OBJECT('balance',b.balance) FROM bank_accounts b WHERE b.account_id=? LIMIT 1) AS bank_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('property_key',p.property_key)) FROM properties p WHERE p.owner_id=?),JSON_ARRAY()) AS properties_json,
		(SELECT JSON_OBJECT('property_key',p.property_key) FROM account_spawn_properties spawn
			JOIN properties p ON p.property_key=spawn.property_key AND p.owner_id=spawn.account_id
			WHERE spawn.account_id=? LIMIT 1) AS spawn_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('property_key',r.property_key,'expires_at',UNIX_TIMESTAMP(r.expires_at)))
			FROM property_rentals r WHERE r.tenant_account_id=? AND r.expires_at>CURRENT_TIMESTAMP),JSON_ARRAY()) AS rentals_json,
		(SELECT JSON_OBJECT('id',o.id,'name',o.name,'member_rank',m.member_rank)
			FROM organization_members m JOIN organizations o ON o.id=m.organization_id
			WHERE m.account_id=? LIMIT 1) AS organization_json,
		(SELECT JSON_OBJECT('wanted_level',law.wanted_level,'jail_until',law.jail_until,'last_crime',law.last_crime)
			FROM law_records law WHERE law.account_id=? LIMIT 1) AS law_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('skill_key',s.skill_key,'experience',s.experience,'level',s.level,
			'actions_completed',s.actions_completed)) FROM account_skill_progress s WHERE s.account_id=?),JSON_ARRAY()) AS skills_json,
		COALESCE((SELECT JSON_ARRAYAGG(JSON_OBJECT('job_key',j.job_key,'job_level',j.job_level,'job_experience',j.job_experience,
			'completed_runs',j.completed_runs,'total_earned',j.total_earned)) FROM account_job_skills j WHERE j.account_id=?),JSON_ARRAY()) AS job_skills_json]],
		account.id, account.id, account.id, account.id, account.id, account.id, account.id,
		account.id, account.id, account.id, account.id, account.id, account.id, account.id)
	releaseAccountHydrationSlot()
	if not accountReads or not accountReads[1] then
		releasePendingAccountSession(player)
		if isElement(player) then triggerClientEvent(player, "rpg:authResult", resourceRoot, false, "Baza danych jest chwilowo niedost??pna.") end
		return
	end
	local function decodeJSON(value)
		if type(value) == "table" then return value end
		local decoded = type(value) == "string" and fromJSON(value) or false
		return type(decoded) == "table" and decoded or {}
	end
	local data = accountReads[1]
	local needs = decodeJSON(data.needs_json)
	account.needs = {
		hunger = math.max(0, math.min(100, tonumber(needs.hunger) or 100)),
		thirst = math.max(0, math.min(100, tonumber(needs.thirst) or 100)),
	}
	account.adminRank = tonumber(data.admin_rank) or 0
	for itemName, amount in pairs(decodeJSON(data.inventory_json)) do
		account.inventory[itemName] = tonumber(amount) or 0
	end
	for _, license in ipairs(decodeJSON(data.licenses_json)) do
		account.licenses[license.license_type] = true
	end
	for _, outfit in ipairs(decodeJSON(data.wardrobe_json)) do
		local skin = tonumber(outfit.skin_id)
		account.wardrobe[#account.wardrobe + 1] = skin
		if tonumber(outfit.equipped) == 1 then account.skin = skin end
	end
	local vehicleRows = decodeJSON(data.vehicles_json)
	for _, vehicle in ipairs(vehicleRows) do
		if type(vehicle.state) == "string" then vehicle.state = fromJSON(vehicle.state) or {} end
		vehicle.id, vehicle.model = tonumber(vehicle.id), tonumber(vehicle.model)
		vehicle.market_listing_id = tonumber(vehicle.market_listing_id)
		vehicle.organization_id = tonumber(vehicle.organization_id)
	end
	loadOwnedVehicles(account, vehicleRows)
	loadSocialDataForAccount(account, {
		bank = data.bank_json and { decodeJSON(data.bank_json) } or {},
		properties = decodeJSON(data.properties_json),
		spawn = data.spawn_json and { decodeJSON(data.spawn_json) } or {},
		rentals = decodeJSON(data.rentals_json),
		organization = data.organization_json and { decodeJSON(data.organization_json) } or {},
	})
	loadLawRecord(account, data.law_json and { decodeJSON(data.law_json) } or {})
	loadSkillProgressForAccount(account, decodeJSON(data.skills_json))
	loadJobSkillProgressForAccount(account, decodeJSON(data.job_skills_json))
	if not isElement(player) then
		releasePendingAccountSession(player)
		return
	end
	local playerIp, playerSerial = getPlayerIP(player), getPlayerSerial(player)
	awaitQueries({
		{
			sql = "UPDATE accounts SET last_ip=?, last_serial=? WHERE id=?",
			params = { playerIp, playerSerial, account.id },
		},
		{
			sql = "INSERT INTO account_logins (account_id, ip_address, serial) VALUES (?, ?, ?)",
			params = { account.id, playerIp, playerSerial },
		},
	})

	if not setAccountForPlayer(player, account) then
		releasePendingAccountSession(player)
		return
	end
	if type(initializePlayerNeedsDecayClock) == "function" then initializePlayerNeedsDecayClock(player) end
	releasePendingAccountSession(player)
	local spawn = account.spawnPoint or RPG_CONFIG.startingSpawn
	spawnPlayer(
		player,
		spawn.x,
		spawn.y,
		spawn.z,
		spawn.rotation,
		account.skin,
		spawn.interior,
		spawn.dimension
	)
	fadeCamera(player, true)
	setCameraTarget(player, player)
	triggerClientEvent(player, "rpg:authenticated", resourceRoot, getPlayerProfile(player))
	sendSocialProfile(player)
end

addEvent("rpg:authAttempt", true)
addEventHandler("rpg:authAttempt", resourceRoot, function(mode, username, password)
	local player = client
	if
		not isElement(player)
		or source ~= resourceRoot
		or not checkRateLimit(player, "auth", RPG_CONFIG.account.authenticationCooldownMs)
	then
		return
	end
	if getAccountForPlayer(player) then
		return
	end
	if mode ~= "login" and mode ~= "register" then
		return
	end

	local config = RPG_CONFIG.account
	if
		type(username) ~= "string"
		or type(password) ~= "string"
		or #username < config.minUsername
		or #username > config.maxUsername
			or not username:match(RPG_CONFIG.account.usernamePattern)
		or #password < config.minPassword
		or #password > config.maxPassword
	then
		triggerClientEvent(
			player,
			"rpg:authResult",
			resourceRoot,
			false,
			("Login: %d–%d znaków. Hasło: %d–%d znaków."):format(
				config.minUsername,
				config.maxUsername,
				config.minPassword,
				config.maxPassword
			)
		)
		return
	end

	whenDatabaseReady(function()
		async(function()
			local rows = awaitReadQuery(
				"SELECT id, username, password_hash, money, level, experience, faction FROM accounts WHERE username=? LIMIT 1",
				username
			)
			local existing = rows and rows[1]

			if mode == "register" then
				if existing then
					triggerClientEvent(
						player,
						"rpg:authResult",
						resourceRoot,
						false,
						"Konto już istnieje."
					)
					return
				end

				passwordHash(password, config.passwordHashAlgorithm, {}, function(hash)
					if not isElement(player) or not hash then
						return
					end

					async(function()
						local result, _, accountId = awaitQuery(
							"INSERT INTO accounts (username, password_hash, money, last_ip, last_serial) VALUES (?, ?, ?, ?, ?)",
							username,
							hash,
							moneyToDatabase(RPG_CONFIG.startingMoney),
							getPlayerIP(player),
							getPlayerSerial(player)
						)
						if result == false then
							triggerClientEvent(
								player,
								"rpg:authResult",
								resourceRoot,
								false,
								"Błąd tworzenia konta."
							)
							return
						end

						awaitQuery(
							"INSERT INTO wardrobe (account_id, skin_id, equipped) VALUES (?, 0, 1)",
							accountId
						)
						local created = awaitReadQuery(
							"SELECT id, username, password_hash, money, level, experience, faction FROM accounts WHERE id=?",
							accountId
						)
						if created and created[1] then
							loadAccountForPlayer(player, created[1])
						end
					end)
				end)
				return
			end

			if not existing then
				triggerClientEvent(
					player,
					"rpg:authResult",
					resourceRoot,
					false,
					"Nie znaleziono konta."
				)
				return
			end

			passwordVerify(password, existing.password_hash, function(verified)
				if not isElement(player) then
					return
				end
				if not verified then
					triggerClientEvent(
						player,
						"rpg:authResult",
						resourceRoot,
						false,
						"Nieprawidłowe hasło."
					)
					return
				end
				async(function()
					loadAccountForPlayer(player, existing)
				end)
			end)
		end)
	end)
end)

addEventHandler("onPlayerQuit", root, function()
	releasePendingAccountSession(source)
end)
