local database
local databaseReady = false
local readinessWaiters = {}
local accountsByPlayer = {}
local unpackArgs = unpack or table.unpack

addEvent("rpg:internalAction", false)
addEvent("rpg:databaseReady", false)

local function log(message, level)
	outputDebugString("[SanAndreasRPG] " .. tostring(message), level or 3)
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

function awaitQuery(sql, ...)
	local thread = coroutine.running()
	if not thread then
		error("awaitQuery musi działać wewnątrz async")
	end
	if not database then
		error("Brak połączenia z MySQL")
	end
	local params = { n = select("#", ...), ... }
	dbQuery(function(queryHandle)
		local rows, affected, insertId = dbPoll(queryHandle, 0)
		setTimer(function()
			resume(thread, rows, affected, insertId)
		end, 0, 1)
	end, database, sql, unpackArgs(params, 1, params.n))
	return coroutine.yield()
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

function getAccountForPlayer(player)
	return isElement(player) and accountsByPlayer[player] or false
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
	accountsByPlayer[player] = account
	setPlayerMoney(player, math.floor((tonumber(account.moneyCents) or 0) / 100))
	return true
end

function clearAccountForPlayer(player)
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

function saveInventoryForPlayer(player)
	local account = getAccountForPlayer(player)
	if not account then
		return false
	end
	async(function()
		for item, count in pairs(account.inventory or {}) do
			awaitQuery(
				"INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=VALUES(amount)",
				account.id,
				item,
				count
			)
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
	dbExec(database, "DELETE FROM inventory_items WHERE account_id=?", account.id)
	for itemName, amount in pairs(account.inventory or {}) do
		dbExec(
			database,
			"INSERT INTO inventory_items (account_id, item_name, amount) VALUES (?, ?, ?)",
			account.id,
			itemName,
			amount
		)
	end
	return true
end

local schemaStarting = false
local function createSchema()
	if schemaStarting or databaseReady then
		return
	end
	schemaStarting = true
	local statements = {
		[[CREATE TABLE IF NOT EXISTS accounts (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            username VARCHAR(24) NOT NULL UNIQUE,
            password_hash VARCHAR(255) NOT NULL,
            money DECIMAL(12,2) NOT NULL DEFAULT 2500.00,
            level INT UNSIGNED NOT NULL DEFAULT 1,
            experience INT UNSIGNED NOT NULL DEFAULT 0,
            faction VARCHAR(16) NULL,
            last_ip VARCHAR(45) NULL,
            last_serial VARCHAR(64) NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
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
		[[CREATE TABLE IF NOT EXISTS faction_applications (
            id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            account_id INT UNSIGNED NOT NULL,
            faction VARCHAR(16) NOT NULL,
            status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
            reviewed_by VARCHAR(64) NULL,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY uq_faction_application (account_id, faction),
            CONSTRAINT fk_application_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
		[[CREATE TABLE IF NOT EXISTS bank_accounts (
			account_id INT UNSIGNED NOT NULL PRIMARY KEY,
			balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_bank_account FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE CASCADE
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
		[[CREATE TABLE IF NOT EXISTS organizations (
			id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
			name VARCHAR(32) NOT NULL UNIQUE,
			leader_id INT UNSIGNED NOT NULL,
			created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			CONSTRAINT fk_organization_leader FOREIGN KEY (leader_id) REFERENCES accounts(id) ON DELETE CASCADE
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
			CONSTRAINT fk_phone_message_sender FOREIGN KEY (sender_account_id) REFERENCES accounts(id) ON DELETE CASCADE,
			CONSTRAINT fk_phone_message_receiver FOREIGN KEY (receiver_account_id) REFERENCES accounts(id) ON DELETE CASCADE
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
		databaseReady = true
		schemaStarting = false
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
		if not databaseReady then
			if database then
				destroyElement(database)
				database = nil
			end
			schemaStarting = false
			connectDatabase()
		end
	end, 10000, 0)
end)
