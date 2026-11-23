local function loadOwnedVehicles(account)
	account.vehicles = {}
	local rows = awaitQuery(
		[[SELECT v.id, v.model, v.name, v.state, m.id AS market_listing_id
			FROM vehicles v
			LEFT JOIN vehicle_market m ON m.vehicle_id=v.id
			WHERE v.owner_id=? ORDER BY v.id]],
		account.id
	)
	for _, row in ipairs(rows or {}) do
		account.vehicles[#account.vehicles + 1] = {
			id = tonumber(row.id),
			model = tonumber(row.model),
			name = row.name,
			state = fromJSON(row.state) or {},
			marketListingId = tonumber(row.market_listing_id) or false,
		}
	end
end

local function loadAccountForPlayer(player, row)
	if not isElement(player) or getAccountForPlayer(player) then
		return
	end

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

	local admins =
		awaitQuery("SELECT admin_rank FROM administrators WHERE account_id=?", account.id)
	if admins and admins[1] then
		account.adminRank = tonumber(admins[1].admin_rank) or 0
	end

	local items =
		awaitQuery("SELECT item_name, amount FROM inventory_items WHERE account_id=?", account.id)
	for _, item in ipairs(items or {}) do
		account.inventory[item.item_name] = tonumber(item.amount) or 0
	end

	local licenses = awaitQuery("SELECT license_type FROM licenses WHERE account_id=?", account.id)
	for _, license in ipairs(licenses or {}) do
		account.licenses[license.license_type] = true
	end

	local wardrobe =
		awaitQuery("SELECT skin_id, equipped FROM wardrobe WHERE account_id=?", account.id)
	for _, outfit in ipairs(wardrobe or {}) do
		local skin = tonumber(outfit.skin_id)
		account.wardrobe[#account.wardrobe + 1] = skin
		if tonumber(outfit.equipped) == 1 then
			account.skin = skin
		end
	end

	loadOwnedVehicles(account)
	loadSocialDataForAccount(account)
	loadLawRecord(account)
	awaitQuery(
		"UPDATE accounts SET last_ip=?, last_serial=? WHERE id=?",
		getPlayerIP(player),
		getPlayerSerial(player),
		account.id
	)
	awaitQuery(
		"INSERT INTO account_logins (account_id, ip_address, serial) VALUES (?, ?, ?)",
		account.id,
		getPlayerIP(player),
		getPlayerSerial(player)
	)

	setAccountForPlayer(player, account)
	spawnPlayer(
		player,
		RPG_CONFIG.startingSpawn.x,
		RPG_CONFIG.startingSpawn.y,
		RPG_CONFIG.startingSpawn.z,
		RPG_CONFIG.startingSpawn.rotation,
		account.skin,
		RPG_CONFIG.startingSpawn.interior,
		RPG_CONFIG.startingSpawn.dimension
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
		or not checkRateLimit(player, "auth", 1200)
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
		or not username:match("^[%w_]+$")
		or #password < config.minPassword
		or #password > config.maxPassword
	then
		triggerClientEvent(
			player,
			"rpg:authResult",
			resourceRoot,
			false,
			"Login: 3–24 znaki. Hasło: 8–72 znaki."
		)
		return
	end

	whenDatabaseReady(function()
		async(function()
			local rows = awaitQuery(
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

				passwordHash(password, "bcrypt", {}, function(hash)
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
						local created = awaitQuery(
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
