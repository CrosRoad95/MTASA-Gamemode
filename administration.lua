local rankNames = {
	[1] = "Moderator",
	[2] = "Administrator",
	[3] = "Właściciel",
}

local function adminLevel(player)
	if not isElement(player) then
		return 3
	end

	local account = getAccountForPlayer(player)
	if account and account.adminRank then
		return account.adminRank
	end
	if hasObjectPermissionTo(player, "function.kickPlayer", false) then
		return 3
	end
	return 0
end

local function auditAdminAction(actor, action, target, details)
	local account = getAccountForPlayer(actor)
	async(function()
		awaitQuery(
			"INSERT INTO admin_audit (actor_account_id, actor_name, action, target_name, details) VALUES (?, ?, ?, ?, ?)",
			account and account.id or nil,
			isElement(actor) and getPlayerName(actor) or "Console",
			action,
			target and (isElement(target) and getPlayerName(target) or tostring(target)) or nil,
			tostring(details or "")
		)
	end)
end

local function requireAdmin(player, minimumRank)
	if adminLevel(player) >= (minimumRank or 1) then
		return true
	end
	if isElement(player) then
		outputChatBox("Brak uprawnień.", player, 255, 90, 90)
	end
	return false
end

addCommandHandler("adminhelp", function(player)
	if not requireAdmin(player, 1) then
		return
	end
	outputChatBox("Admin: /admins, /a, /kickrpg, /goto, /gethere", player, 120, 190, 255)
	if adminLevel(player) >= 2 then
		outputChatBox(
			"Starszy admin: /banrpg, /setmoney, /setlevel, /setfaction, /factionapps",
			player,
			120,
			190,
			255
		)
	end
	if adminLevel(player) >= 3 then
		outputChatBox("Właściciel: /adminadd, /admindel", player, 120, 190, 255)
	end
end)

addCommandHandler("adminadd", function(player, _, name, requestedRank)
	if not requireAdmin(player, 3) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local ranks = { moderator = 1, admin = 2, owner = 3 }
	local rank = ranks[tostring(requestedRank or ""):lower()]
	if not account or not rank then
		outputChatBox(
			"Użycie: /adminadd nick moderator|admin|owner. Cel musi być zalogowany.",
			player,
			255,
			180,
			80
		)
		return
	end

	async(function()
		awaitQuery(
			"INSERT INTO administrators (account_id, admin_rank, granted_by) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE admin_rank=VALUES(admin_rank), granted_by=VALUES(granted_by), granted_at=CURRENT_TIMESTAMP",
			account.id,
			rank,
			isElement(player) and getPlayerName(player) or "Console"
		)
		account.adminRank = rank
		auditAdminAction(player, "adminadd", target, requestedRank)
		sendPlayerProfile(target)
		notifyPlayer(target, "Nadano rangę: " .. rankNames[rank] .. ".", "success")
	end)
end)

addCommandHandler("admindel", function(player, _, name)
	if not requireAdmin(player, 3) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	if not account then
		outputChatBox("Gracz musi być zalogowany.", player, 255, 180, 80)
		return
	end

	async(function()
		awaitQuery("DELETE FROM administrators WHERE account_id=?", account.id)
		account.adminRank = 0
		auditAdminAction(player, "admindel", target)
		sendPlayerProfile(target)
	end)
end)

addCommandHandler("admins", function(player)
	local online = {}
	for _, target in ipairs(getElementsByType("player")) do
		local account = getAccountForPlayer(target)
		if account and account.adminRank > 0 then
			online[#online + 1] = getPlayerName(target)
				.. " ("
				.. rankNames[account.adminRank]
				.. ")"
		end
	end
	outputChatBox(
		"Administracja online: " .. (#online > 0 and table.concat(online, ", ") or "brak"),
		player,
		120,
		190,
		255
	)
end)

addCommandHandler("a", function(player, _, ...)
	if not requireAdmin(player, 1) then
		return
	end

	local message = table.concat({ ... }, " ")
	if message == "" then
		return
	end
	for _, target in ipairs(getElementsByType("player")) do
		if adminLevel(target) > 0 then
			outputChatBox(
				"[ADMIN] " .. getPlayerName(player) .. ": " .. message,
				target,
				255,
				150,
				70
			)
		end
	end
	auditAdminAction(player, "admin_chat", nil, message)
end)

addCommandHandler("kickrpg", function(player, _, name, ...)
	if not requireAdmin(player, 1) then
		return
	end

	local target = name and getPlayerFromName(name)
	local reason = table.concat({ ... }, " ")
	if not target then
		outputChatBox("Użycie: /kickrpg nick powód", player, 255, 180, 80)
		return
	end
	if reason == "" then
		reason = "Decyzja administracji"
	end
	auditAdminAction(player, "kick", target, reason)
	kickPlayer(target, player, reason)
end)

addCommandHandler("banrpg", function(player, _, name, minutes, ...)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local duration = math.max(0, tonumber(minutes) or 0) * 60
	local reason = table.concat({ ... }, " ")
	if not target then
		outputChatBox(
			"Użycie: /banrpg nick minuty powód (0 = permanentnie)",
			player,
			255,
			180,
			80
		)
		return
	end
	if reason == "" then
		reason = "Decyzja administracji"
	end
	auditAdminAction(player, "ban", target, reason .. " (" .. duration .. " s)")
	banPlayer(target, false, false, false, player, reason, duration)
end)

addCommandHandler("setmoney", function(player, _, name, amount)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local value = tonumber(amount)
	if not account or not value or value < 0 or value > 9999999999 then
		outputChatBox("Użycie: /setmoney nick kwota (np. 1250.50)", player, 255, 180, 80)
		return
	end

	local previous = account.moneyCents
	account.moneyCents = math.floor(value * 100 + 0.5)
	setPlayerMoney(target, math.floor(account.moneyCents / 100))
	savePlayerAccount(target)
	sendPlayerProfile(target)
	triggerClientEvent(
		target,
		"rpg:moneyUpdated",
		resourceRoot,
		account.moneyCents,
		account.moneyCents - previous,
		"administracja"
	)
	auditAdminAction(player, "setmoney", target, moneyToDatabase(account.moneyCents))
end)

addCommandHandler("setlevel", function(player, _, name, level)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local value = math.floor(tonumber(level) or 0)
	if not account or value < 1 or value > 1000 then
		outputChatBox("Użycie: /setlevel nick poziom", player, 255, 180, 80)
		return
	end

	account.level = value
	account.experience = 0
	savePlayerAccount(target)
	sendPlayerProfile(target)
	auditAdminAction(player, "setlevel", target, value)
end)

addCommandHandler("setfaction", function(player, _, name, faction)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	if
		not account
		or (faction ~= "police" and faction ~= "fire" and faction ~= "ems" and faction ~= "none")
	then
		outputChatBox("Użycie: /setfaction nick police|fire|ems|none", player, 255, 180, 80)
		return
	end

	account.faction = faction == "none" and false or faction
	savePlayerAccount(target)
	sendPlayerProfile(target)
	auditAdminAction(player, "setfaction", target, faction)
end)

addCommandHandler("factionapps", function(player)
	if not requireAdmin(player, 2) then
		return
	end

	async(function()
		local rows = awaitQuery(
			"SELECT fa.id, a.username, fa.faction FROM faction_applications fa JOIN accounts a ON a.id=fa.account_id WHERE fa.status='pending' ORDER BY fa.created_at LIMIT 12"
		)
		if not rows or #rows == 0 then
			outputChatBox("Brak oczekujących podań.", player)
			return
		end
		for _, row in ipairs(rows) do
			local faction = RPG_CONFIG.factions[row.faction]
			outputChatBox(
				("#%s — %s — %s"):format(
					row.id,
					row.username,
					faction and faction.label or row.faction
				),
				player,
				120,
				190,
				255
			)
		end
		outputChatBox("Rozpatrz: /acceptfaction ID lub /rejectfaction ID", player, 180, 200, 225)
	end)
end)

addCommandHandler("acceptfaction", function(player, _, applicationId)
	if not requireAdmin(player, 2) then
		return
	end

	local id = tonumber(applicationId)
	if not id then
		return
	end
	async(function()
		local rows = awaitQuery(
			"SELECT account_id, faction FROM faction_applications WHERE id=? AND status='pending' LIMIT 1",
			id
		)
		local application = rows and rows[1]
		if not application then
			notifyPlayer(player, "Nie znaleziono oczekującego podania.", "error")
			return
		end

		local reviewer = isElement(player) and getPlayerName(player) or "Console"
		awaitQuery(
			"UPDATE faction_applications SET status='approved', reviewed_by=? WHERE id=?",
			reviewer,
			id
		)
		awaitQuery(
			"UPDATE accounts SET faction=? WHERE id=?",
			application.faction,
			application.account_id
		)
		for _, target in ipairs(getElementsByType("player")) do
			local account = getAccountForPlayer(target)
			if account and account.id == tonumber(application.account_id) then
				account.faction = application.faction
				savePlayerAccount(target)
				sendPlayerProfile(target)
				notifyPlayer(
					target,
					"Przyjęto Cię do frakcji "
						.. RPG_CONFIG.factions[application.faction].label
						.. ".",
					"success"
				)
			end
		end
		auditAdminAction(player, "acceptfaction", application.account_id, application.faction)
	end)
end)

addCommandHandler("rejectfaction", function(player, _, applicationId)
	if not requireAdmin(player, 2) then
		return
	end

	local id = tonumber(applicationId)
	if not id then
		return
	end
	async(function()
		local reviewer = isElement(player) and getPlayerName(player) or "Console"
		awaitQuery(
			"UPDATE faction_applications SET status='rejected', reviewed_by=? WHERE id=? AND status='pending'",
			reviewer,
			id
		)
		auditAdminAction(player, "rejectfaction", id)
	end)
end)

addCommandHandler("goto", function(player, _, name)
	if not requireAdmin(player, 1) then
		return
	end
	local target = name and getPlayerFromName(name)
	if not target then
		return
	end
	local x, y, z = getElementPosition(target)
	setElementInterior(player, getElementInterior(target))
	setElementDimension(player, getElementDimension(target))
	setElementPosition(player, x + 1, y, z)
	auditAdminAction(player, "goto", target)
end)

addCommandHandler("gethere", function(player, _, name)
	if not requireAdmin(player, 1) then
		return
	end
	local target = name and getPlayerFromName(name)
	if not target then
		return
	end
	local x, y, z = getElementPosition(player)
	setElementInterior(target, getElementInterior(player))
	setElementDimension(target, getElementDimension(player))
	setElementPosition(target, x + 1, y, z)
	auditAdminAction(player, "gethere", target)
end)

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, payload)
	if action ~= "adminCommand" or type(payload) ~= "string" then
		return
	end

	local command, name, value, reason = payload:match("^([^|]*)|([^|]*)|([^|]*)|(.*)$")
	local requiredRanks = {
		kick = 1,
		ban = 2,
		setmoney = 2,
		setlevel = 2,
		setfaction = 2,
		adminadd = 3,
		admindel = 3,
	}
	local requiredRank = requiredRanks[command]
	if not requiredRank or not requireAdmin(player, requiredRank) then
		return
	end

	local target = name ~= "" and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	if not target or not account then
		notifyPlayer(player, "Wpisz login gracza online.", "error")
		return
	end

	if command == "kick" then
		local kickReason = reason ~= "" and reason or "Decyzja administracji"
		auditAdminAction(player, "kick", target, kickReason)
		kickPlayer(target, player, kickReason)
	elseif command == "ban" then
		local seconds = math.max(0, tonumber(value) or 0) * 60
		local banReason = reason ~= "" and reason or "Decyzja administracji"
		auditAdminAction(player, "ban", target, banReason .. " (" .. seconds .. " s)")
		banPlayer(target, false, false, false, player, banReason, seconds)
	elseif command == "setmoney" then
		local amount = tonumber(value)
		if not amount or amount < 0 or amount > 9999999999 then
			notifyPlayer(player, "Podaj prawidłową kwotę.", "error")
			return
		end
		local previous = account.moneyCents
		account.moneyCents = math.floor(amount * 100 + 0.5)
		setPlayerMoney(target, math.floor(account.moneyCents / 100))
		savePlayerAccount(target)
		sendPlayerProfile(target)
		triggerClientEvent(
			target,
			"rpg:moneyUpdated",
			resourceRoot,
			account.moneyCents,
			account.moneyCents - previous,
			"administracja"
		)
		auditAdminAction(player, "setmoney", target, moneyToDatabase(account.moneyCents))
	elseif command == "setlevel" then
		local level = math.floor(tonumber(value) or 0)
		if level < 1 or level > 1000 then
			notifyPlayer(player, "Poziom musi być z zakresu 1–1000.", "error")
			return
		end
		account.level = level
		account.experience = 0
		savePlayerAccount(target)
		sendPlayerProfile(target)
		auditAdminAction(player, "setlevel", target, level)
	elseif command == "setfaction" then
		if value ~= "police" and value ~= "fire" and value ~= "ems" and value ~= "none" then
			return
		end
		account.faction = value == "none" and false or value
		savePlayerAccount(target)
		sendPlayerProfile(target)
		auditAdminAction(player, "setfaction", target, value)
	elseif command == "adminadd" then
		local ranks = { moderator = 1, admin = 2, owner = 3 }
		local rank = ranks[value]
		if not rank then
			return
		end
		async(function()
			awaitQuery(
				"INSERT INTO administrators (account_id, admin_rank, granted_by) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE admin_rank=VALUES(admin_rank), granted_by=VALUES(granted_by), granted_at=CURRENT_TIMESTAMP",
				account.id,
				rank,
				getPlayerName(player)
			)
			account.adminRank = rank
			sendPlayerProfile(target)
			auditAdminAction(player, "adminadd", target, value)
		end)
	elseif command == "admindel" then
		async(function()
			awaitQuery("DELETE FROM administrators WHERE account_id=?", account.id)
			account.adminRank = 0
			sendPlayerProfile(target)
			auditAdminAction(player, "admindel", target)
		end)
	end
end)
