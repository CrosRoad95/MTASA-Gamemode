local rankNames = {}
for rank, name in pairs(RPG_CONFIG.administration.rankNames) do
	rankNames[tonumber(rank)] = name
end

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

addCommandHandler(RPG_CONFIG.administration.commands.help, function(player)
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

addCommandHandler(RPG_CONFIG.administration.commands.addAdmin, function(player, _, name, requestedRank)
	if not requireAdmin(player, 3) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local rank = RPG_CONFIG.administration.rankAliases[tostring(requestedRank or ""):lower()]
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

addCommandHandler(RPG_CONFIG.administration.commands.removeAdmin, function(player, _, name)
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

addCommandHandler(RPG_CONFIG.administration.commands.admins, function(player)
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

addCommandHandler(RPG_CONFIG.administration.commands.chat, function(player, _, ...)
	if not requireAdmin(player, 1) then
		return
	end

	local message = table.concat({ ... }, " "):sub(1, RPG_CONFIG.administration.maxChatLength)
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

addCommandHandler(RPG_CONFIG.administration.commands.kick, function(player, _, name, ...)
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
	reason = reason:sub(1, RPG_CONFIG.administration.maxReasonLength)
	auditAdminAction(player, "kick", target, reason)
	kickPlayer(target, player, reason)
end)

addCommandHandler(RPG_CONFIG.administration.commands.ban, function(player, _, name, minutes, ...)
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
	reason = reason:sub(1, RPG_CONFIG.administration.maxReasonLength)
	auditAdminAction(player, "ban", target, reason .. " (" .. duration .. " s)")
	banPlayer(target, false, false, false, player, reason, duration)
end)

addCommandHandler(RPG_CONFIG.administration.commands.setMoney, function(player, _, name, amount)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local value = tonumber(amount)
	if not account or not value or value < 0 or value > RPG_CONFIG.administration.moneyMaximum then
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

addCommandHandler(RPG_CONFIG.administration.commands.setLevel, function(player, _, name, level)
	if not requireAdmin(player, 2) then
		return
	end

	local target = name and getPlayerFromName(name)
	local account = target and getAccountForPlayer(target)
	local value = math.floor(tonumber(level) or 0)
	if not account or value < RPG_CONFIG.administration.levelMinimum or value > RPG_CONFIG.administration.levelMaximum then
		outputChatBox("Użycie: /setlevel nick poziom", player, 255, 180, 80)
		return
	end

	account.level = value
	account.experience = 0
	savePlayerAccount(target)
	sendPlayerProfile(target)
	auditAdminAction(player, "setlevel", target, value)
end)

addCommandHandler(RPG_CONFIG.administration.commands.setFaction, function(player, _, name, faction)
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

addCommandHandler(RPG_CONFIG.administration.commands.applications, function(player)
	if not requireAdmin(player, 2) then
		return
	end

	async(function()
		local rows = awaitQuery(
			"SELECT fa.id, a.username, fa.faction FROM faction_applications fa JOIN accounts a ON a.id=fa.account_id WHERE fa.status='pending' ORDER BY fa.created_at LIMIT " .. math.floor(RPG_CONFIG.administration.maxApplicationRows)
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

addCommandHandler(RPG_CONFIG.administration.commands.acceptApplication, function(player, _, applicationId)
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
		local target, account = getOnlinePlayerByAccountId(application.account_id)
		if target and account then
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
		auditAdminAction(player, "acceptfaction", application.account_id, application.faction)
	end)
end)

addCommandHandler(RPG_CONFIG.administration.commands.rejectApplication, function(player, _, applicationId)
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

addCommandHandler(RPG_CONFIG.administration.commands["goto"], function(player, _, name)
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

addCommandHandler(RPG_CONFIG.administration.commands.bring, function(player, _, name)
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

local function sendAdminFactionData(player)
	if not requireAdmin(player, 2) then
		return
	end
	if not checkRateLimit(player, "adminFactionPanel", RPG_CONFIG.administration.factionPanelCooldownMs) then
		return
	end

	async(function()
		local rowLimit = math.max(1, math.floor(RPG_CONFIG.administration.maxFactionPanelRows))
		local applications = awaitQuery(
			"SELECT fa.id, fa.faction, a.username, fa.created_at FROM faction_applications fa JOIN accounts a ON a.id=fa.account_id WHERE fa.status='pending' ORDER BY fa.created_at ASC LIMIT " .. rowLimit
		)
		local members = awaitQuery(
			"SELECT id, username, faction FROM accounts WHERE faction IS NOT NULL ORDER BY faction, username LIMIT " .. rowLimit
		)
		if not isElement(player) then
			return
		end

		local result = { applications = {}, members = {}, factions = {} }
		for key, definition in pairs(RPG_CONFIG.factions) do
			if type(definition) == "table" and definition.label then
				result.factions[#result.factions + 1] = { key = key, label = definition.label }
			end
		end
		table.sort(result.factions, function(first, second)
			return first.label < second.label
		end)
		for _, row in ipairs(applications or {}) do
			result.applications[#result.applications + 1] = {
				id = tonumber(row.id),
				username = row.username,
				faction = row.faction,
				factionLabel = RPG_CONFIG.factions[row.faction].label,
				createdAt = row.created_at,
			}
		end
		for _, row in ipairs(members or {}) do
			local faction = RPG_CONFIG.factions[row.faction]
			result.members[#result.members + 1] = {
				id = tonumber(row.id),
				username = row.username,
				faction = row.faction,
				factionLabel = faction and faction.label or row.faction,
			}
		end
		triggerClientEvent(player, "rpg:adminFactionData", resourceRoot, result)
	end)
end

local function reviewFactionApplication(player, payload)
	if not requireAdmin(player, 2) then
		return
	end
	if not checkRateLimit(player, "reviewFactionApplication", RPG_CONFIG.administration.factionPanelCooldownMs) then
		return
	end
	local decision, rawId = tostring(payload or ""):match("^([%a]+)|(%d+)$")
	local id = tonumber(rawId)
	if not id or (decision ~= "approve" and decision ~= "reject") then
		return
	end

	async(function()
		local rows = awaitQuery(
			"SELECT fa.account_id, fa.faction, a.username FROM faction_applications fa JOIN accounts a ON a.id=fa.account_id WHERE fa.id=? AND fa.status='pending' LIMIT 1",
			id
		)
		local application = rows and rows[1]
		if not application then
			notifyPlayer(player, "To podanie zostało już rozpatrzone.", "error")
			return
		end

		local reviewer = getPlayerName(player)
		if decision == "approve" then
			local _, affected = awaitQuery(
				"UPDATE accounts SET faction=? WHERE id=? AND faction IS NULL",
				application.faction,
				application.account_id
			)
			if (tonumber(affected) or 0) < 1 then
				notifyPlayer(player, "Kandydat należy już do frakcji.", "error")
				return
			end
			awaitQuery(
				"UPDATE faction_applications SET status='approved', reviewed_by=? WHERE id=? AND status='pending'",
				reviewer,
				id
			)
			local target, account = getOnlinePlayerByAccountId(application.account_id)
			if target and account then
					account.faction = application.faction
					sendPlayerProfile(target)
					notifyPlayer(target, "Przyjęto Cię do frakcji " .. RPG_CONFIG.factions[application.faction].label .. ".", "success")
			end
			auditAdminAction(player, "faction_application_approved", application.username, application.faction)
		else
			awaitQuery(
				"UPDATE faction_applications SET status='rejected', reviewed_by=? WHERE id=? AND status='pending'",
				reviewer,
				id
			)
			auditAdminAction(player, "faction_application_rejected", application.username, application.faction)
		end
		sendAdminFactionData(player)
	end)
end

local function updateFactionMember(player, payload)
	if not requireAdmin(player, 2) then
		return
	end
	if not checkRateLimit(player, "updateFactionMember", RPG_CONFIG.administration.factionPanelCooldownMs) then
		return
	end
	local rawId, faction = tostring(payload or ""):match("^(%d+)|([%w_]+)$")
	local accountId = tonumber(rawId)
	if not accountId or (faction ~= "none" and not RPG_CONFIG.factions[faction]) then
		return
	end

	async(function()
		if faction == "none" then
			awaitQuery("UPDATE accounts SET faction=NULL WHERE id=?", accountId)
		else
			awaitQuery("UPDATE accounts SET faction=? WHERE id=?", faction, accountId)
		end
		local rows = awaitQuery("SELECT username FROM accounts WHERE id=? LIMIT 1", accountId)
		local username = rows and rows[1] and rows[1].username
		if not username then
			notifyPlayer(player, "Nie znaleziono konta.", "error")
			return
		end
		local target, account = getOnlinePlayerByAccountId(accountId)
		if target and account then
				account.faction = faction == "none" and false or faction
				sendPlayerProfile(target)
				notifyPlayer(target, faction == "none" and "Administracja odebrała Ci członkostwo we frakcji." or "Administracja zmieniła Twoją frakcję.", "info")
		end
		auditAdminAction(player, "faction_member_updated", username, faction)
		notifyPlayer(player, "Zapisano zmianę członkostwa: " .. username .. ".", "success")
		sendAdminFactionData(player)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, payload)
	if action == "adminFactionData" then
		sendAdminFactionData(player)
		return
	elseif action == "adminFactionDecision" then
		reviewFactionApplication(player, payload)
		return
	elseif action == "adminFactionMember" then
		updateFactionMember(player, payload)
		return
	end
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
		if not amount or amount < 0 or amount > RPG_CONFIG.administration.moneyMaximum then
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
		if level < RPG_CONFIG.administration.levelMinimum or level > RPG_CONFIG.administration.levelMaximum then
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
		local rank = RPG_CONFIG.administration.rankAliases[value]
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
