local function getOnlinePlayerForAccount(accountId)
	return getOnlinePlayerByAccountId(accountId)
end

local function ensurePhoneNumber(account)
	awaitQuery("INSERT IGNORE INTO phone_numbers (account_id) VALUES (?)", account.id)
	local rows = awaitQuery(
		"SELECT id, phone_number FROM phone_numbers WHERE account_id=? LIMIT 1",
		account.id
	)
	local row = rows and rows[1]
	if not row then
		return false
	end

	if not row.phone_number then
		local prefix = tostring(RPG_CONFIG.phone.numberPrefix)
		local suffixDigits = math.max(1, RPG_CONFIG.phone.numberDigits - #prefix)
		local number = prefix .. ("%0" .. suffixDigits .. "d"):format(tonumber(row.id) % (10 ^ suffixDigits))
		awaitQuery(
			"UPDATE phone_numbers SET phone_number=? WHERE id=? AND phone_number IS NULL",
			number,
			row.id
		)
		rows = awaitQuery(
			"SELECT phone_number FROM phone_numbers WHERE account_id=? LIMIT 1",
			account.id
		)
		row = rows and rows[1]
	end
	return row and tostring(row.phone_number) or false
end

local function sendPhoneData(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	if (account.inventory.phone or 0) < 1 then
		notifyPlayer(player, "Kup smartfon w sklepie 24/7, aby korzystać z telefonu.", "error")
		return
	end

	async(function()
		local number = ensurePhoneNumber(account)
		if not number or not isElement(player) then
			return
		end
		awaitQuery(
			"UPDATE phone_messages SET read_at=CURRENT_TIMESTAMP WHERE receiver_account_id=? AND read_at IS NULL",
			account.id
		)
		local phoneReads = awaitQueries({
			{
				sql = [[SELECT m.id, m.sender_account_id, m.receiver_account_id, m.message,
				DATE_FORMAT(m.sent_at, '%Y-%m-%d %H:%i') AS sent_at,
				sn.phone_number AS sender_number, rn.phone_number AS receiver_number,
				sa.username AS sender_name, ra.username AS receiver_name
				FROM phone_messages m
				JOIN accounts sa ON sa.id=m.sender_account_id
				JOIN accounts ra ON ra.id=m.receiver_account_id
				LEFT JOIN phone_numbers sn ON sn.account_id=m.sender_account_id
				LEFT JOIN phone_numbers rn ON rn.account_id=m.receiver_account_id
				WHERE m.sender_account_id=? OR m.receiver_account_id=?
				ORDER BY m.id DESC LIMIT ]] .. tostring(math.max(1, math.floor(RPG_CONFIG.phone.messageHistoryLimit))),
				params = { n = 2, account.id, account.id },
			},
			{
				sql = "SELECT phone_number, contact_name FROM phone_contacts WHERE owner_account_id=? ORDER BY contact_name LIMIT 100",
				params = { account.id },
			},
			{
				sql = "SELECT phone_number FROM phone_blocked_numbers WHERE owner_account_id=? ORDER BY phone_number LIMIT 100",
				params = { account.id },
			},
		})
		local rows = phoneReads and phoneReads[1] and phoneReads[1].rows or {}
		local contacts = phoneReads and phoneReads[2] and phoneReads[2].rows or {}
		local blockedNumbers = phoneReads and phoneReads[3] and phoneReads[3].rows or {}
		if not isElement(player) then
			return
		end
		for _, message in ipairs(rows or {}) do
			message.outgoing = tonumber(message.sender_account_id) == tonumber(account.id)
		end
		triggerClientEvent(player, "rpg:phoneData", resourceRoot, {
			number = number,
			smsFee = RPG_CONFIG.phone.smsFee,
			messages = rows or {},
			contacts = contacts or {},
			blockedNumbers = blockedNumbers or {},
		})
	end)
end

local function isValidPhoneNumber(number)
	local numberPattern = "^" .. string.rep("%d", RPG_CONFIG.phone.numberDigits) .. "$"
	return number and tostring(number):match(numberPattern) ~= nil
end

local function managePhoneContact(player, action, value)
	if action ~= "savePhoneContact" and action ~= "deletePhoneContact"
		and action ~= "blockPhoneNumber" and action ~= "unblockPhoneNumber" then
		return false
	end
	local account = getAccountForPlayer(player)
	if not account or (account.inventory.phone or 0) < 1 then
		notifyPlayer(player, "Nie masz smartfona.", "error")
		return true
	end
	if not checkRateLimit(player, "phoneContactManagement", 1000) then return true end
	value = tostring(value or "")
	if action == "savePhoneContact" then
		local number, name = value:match("^([^|]+)|(.+)$")
		name = name and name:gsub("^%s+", ""):gsub("%s+$", "")
		local nameLength = name and utf8.len(name) or 0
		if not isValidPhoneNumber(number) or not nameLength or nameLength < 1 or nameLength > 32 then
			notifyPlayer(player, "Podaj poprawny numer i nazwę kontaktu do 32 znaków.", "error")
			return true
		end
		async(function()
			local ownNumber = ensurePhoneNumber(account)
			if number == ownNumber then
				notifyPlayer(player, "Nie możesz zapisać własnego numeru jako kontaktu.", "error")
				return
			end
			local found = awaitQuery("SELECT account_id FROM phone_numbers WHERE phone_number=? LIMIT 1", number)
			if not found or not found[1] then
				notifyPlayer(player, "Ten numer nie należy do żadnego gracza.", "error")
				return
			end
			awaitQuery(
				[[INSERT INTO phone_contacts (owner_account_id, phone_number, contact_name) VALUES (?, ?, ?)
					ON DUPLICATE KEY UPDATE contact_name=VALUES(contact_name)]],
				account.id, number, name
			)
			notifyPlayer(player, "Kontakt zapisano.", "success")
			sendPhoneData(player)
		end)
		return true
	end
	if action == "deletePhoneContact" then
		if not isValidPhoneNumber(value) then return true end
		async(function()
			awaitQuery("DELETE FROM phone_contacts WHERE owner_account_id=? AND phone_number=?", account.id, value)
			sendPhoneData(player)
		end)
		return true
	end
	if action == "blockPhoneNumber" then
		if not isValidPhoneNumber(value) then return true end
		async(function()
			awaitQuery("INSERT IGNORE INTO phone_blocked_numbers (owner_account_id, phone_number) VALUES (?, ?)", account.id, value)
			notifyPlayer(player, "Numer dodano do listy blokowanych.", "success")
			sendPhoneData(player)
		end)
		return true
	end
	if action == "unblockPhoneNumber" then
		if not isValidPhoneNumber(value) then return true end
		async(function()
			awaitQuery("DELETE FROM phone_blocked_numbers WHERE owner_account_id=? AND phone_number=?", account.id, value)
			notifyPlayer(player, "Numer odblokowano.", "success")
			sendPhoneData(player)
		end)
		return true
	end
	return false
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "openPhone" or action == "refreshPhone" then
		sendPhoneData(player)
		return
	end
	if managePhoneContact(player, action, value) then return end
	if action ~= "sendSms" then
		return
	end

	local account = getAccountForPlayer(player)
	if not account or (account.inventory.phone or 0) < 1 then
		notifyPlayer(player, "Nie masz smartfona.", "error")
		return
	end
	if not checkRateLimit(player, "sendSms", RPG_CONFIG.phone.sendCooldownMs) then
		return
	end

	local recipientNumber, message = tostring(value or ""):match("^([^|]+)|(.+)$")
	message = message and message:gsub("^%s+", ""):gsub("%s+$", "")
	local messageLength = message and utf8.len(message) or 0
	if not isValidPhoneNumber(recipientNumber)
		or not messageLength or messageLength < 1 or messageLength > RPG_CONFIG.phone.maxMessageLength
	then
		notifyPlayer(player, ("Podaj numer składający się z %d cyfr i wiadomość do %d znaków."):format(RPG_CONFIG.phone.numberDigits, RPG_CONFIG.phone.maxMessageLength), "error")
		return
	end

	async(function()
		local senderNumber = ensurePhoneNumber(account)
		local recipients = awaitQuery(
			[[SELECT p.account_id, a.username FROM phone_numbers p
				JOIN accounts a ON a.id=p.account_id WHERE p.phone_number=? LIMIT 1]],
			recipientNumber
		)
		local recipient = recipients and recipients[1]
		if not recipient then
			notifyPlayer(player, "Nie znaleziono takiego numeru.", "error")
			return
		end
		if tonumber(recipient.account_id) == tonumber(account.id) then
			notifyPlayer(player, "Nie możesz wysłać SMS-a do siebie.", "error")
			return
		end
		local blocked = awaitQuery(
			"SELECT id FROM phone_blocked_numbers WHERE owner_account_id=? AND phone_number=? LIMIT 1",
			recipient.account_id,
			senderNumber
		)
		if blocked and blocked[1] then
			notifyPlayer(player, "Odbiorca zablokował Twój numer.", "error")
			return
		end

		local fee = math.floor(tonumber(RPG_CONFIG.phone.smsFee) or 0)
		local _, affected = awaitQuery(
			"UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
			moneyToDatabase(fee),
			account.id,
			moneyToDatabase(fee)
		)
		if not affected or affected < 1 then
			notifyPlayer(player, "Za mało gotówki na wysłanie SMS-a.", "error")
			return
		end

		local _, inserted = awaitQuery(
			"INSERT INTO phone_messages (sender_account_id, receiver_account_id, message) VALUES (?, ?, ?)",
			account.id,
			recipient.account_id,
			message
		)
		if not inserted or inserted < 1 then
			awaitQuery(
				"UPDATE accounts SET money=money+? WHERE id=?",
				moneyToDatabase(fee),
				account.id
			)
			notifyPlayer(player, "Nie udało się wysłać wiadomości.", "error")
			return
		end

		account.moneyCents = math.max(0, account.moneyCents - fee)
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -fee, "SMS")
		notifyPlayer(player, "Wiadomość SMS została wysłana.", "success")
		trackAchievementProgress(player, "sms", 1)
		local receiver = getOnlinePlayerForAccount(recipient.account_id)
		if receiver then
			notifyPlayer(receiver, "Otrzymano nowy SMS od " .. account.username .. ".", "info")
			if checkRateLimit(receiver, "phoneIncomingRefresh", RPG_CONFIG.phone.incomingRefreshCooldownMs) then
				sendPhoneData(receiver)
			end
		end
		sendPhoneData(player)
	end)
end)
