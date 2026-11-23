local function getOnlinePlayerForAccount(accountId)
	for _, player in ipairs(getElementsByType("player")) do
		local account = getAccountForPlayer(player)
		if account and tonumber(account.id) == tonumber(accountId) then
			return player
		end
	end
	return false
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
		local number = tostring(RPG_CONFIG.phone.numberPrefix) .. ("%09d"):format(tonumber(row.id))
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
		notifyPlayer(player, "Kup smartfon w sklepie 24/7, aby korzystaÄ‡ z telefonu.", "error")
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
		local rows = awaitQuery(
			[[SELECT m.id, m.sender_account_id, m.receiver_account_id, m.message,
				DATE_FORMAT(m.sent_at, '%Y-%m-%d %H:%i') AS sent_at,
				sn.phone_number AS sender_number, rn.phone_number AS receiver_number,
				sa.username AS sender_name, ra.username AS receiver_name
				FROM phone_messages m
				JOIN accounts sa ON sa.id=m.sender_account_id
				JOIN accounts ra ON ra.id=m.receiver_account_id
				LEFT JOIN phone_numbers sn ON sn.account_id=m.sender_account_id
				LEFT JOIN phone_numbers rn ON rn.account_id=m.receiver_account_id
				WHERE m.sender_account_id=? OR m.receiver_account_id=?
				ORDER BY m.id DESC LIMIT 50]],
			account.id,
			account.id
		)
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
		})
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "openPhone" or action == "refreshPhone" then
		sendPhoneData(player)
		return
	end
	if action ~= "sendSms" then
		return
	end

	local account = getAccountForPlayer(player)
	if not account or (account.inventory.phone or 0) < 1 then
		notifyPlayer(player, "Nie masz smartfona.", "error")
		return
	end
	if not checkRateLimit(player, "sendSms", 1200) then
		return
	end

	local recipientNumber, message = tostring(value or ""):match("^([^|]+)|(.+)$")
	message = message and message:gsub("^%s+", ""):gsub("%s+$", "")
	local messageLength = message and utf8.len(message) or 0
	if not recipientNumber or not recipientNumber:match("^%d%d%d%d%d%d%d%d%d%d%d%d$")
		or not messageLength or messageLength < 1 or messageLength > RPG_CONFIG.phone.maxMessageLength
	then
		notifyPlayer(player, "Podaj 12-cyfrowy numer i wiadomoÅ›Ä‡ do 280 znakÃ³w.", "error")
		return
	end

	async(function()
		local ownRows = awaitQuery(
			"SELECT id FROM phone_numbers WHERE account_id=? LIMIT 1",
			account.id
		)
		if not ownRows or not ownRows[1] then
			ensurePhoneNumber(account)
		end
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
			notifyPlayer(player, "Nie moÅ¼esz wysÅ‚aÄ‡ SMS-a do siebie.", "error")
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
			notifyPlayer(player, "Za maÅ‚o gotÃ³wki na wysÅ‚anie SMS-a.", "error")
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
			notifyPlayer(player, "Nie udaÅ‚o siÄ™ wysÅ‚aÄ‡ wiadomoÅ›ci.", "error")
			return
		end

		account.moneyCents = math.max(0, account.moneyCents - fee)
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -fee, "SMS")
		notifyPlayer(player, "WiadomoÅ›Ä‡ SMS zostaÅ‚a wysÅ‚ana.", "success")
		local receiver = getOnlinePlayerForAccount(recipient.account_id)
		if receiver then
			notifyPlayer(receiver, "Otrzymano nowy SMS od " .. account.username .. ".", "info")
			if checkRateLimit(receiver, "phoneIncomingRefresh", 3000) then
				sendPhoneData(receiver)
			end
		end
		sendPhoneData(player)
	end)
end)
