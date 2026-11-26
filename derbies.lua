local activeDerbies, accountDerbyRuns, derbyStartBusy = {}, {}, {}

local function derbyConfig()
	return type(RPG_CONFIG.playerEvents) == "table" and RPG_CONFIG.playerEvents or {}
end

local function isDerbyDriver(player)
	if not isElement(player) then return false end
	local vehicle = getPedOccupiedVehicle(player)
	return vehicle and isElement(vehicle) and getVehicleOccupant(vehicle, 0) == player
end

local function derbyMessage(derby, message, r, g, b)
	for _, racer in pairs(derby.racers) do
		if isElement(racer.player) then outputChatBox(message, racer.player, r or 235, g or 240, b or 250) end
	end
end

local function broadcastDerbyStatus(derby)
	if not derby or derby.status ~= "running" then return end
	local alive, rows = 0, {}
	for _, racer in pairs(derby.racers) do
		if racer.status == "alive" then alive = alive + 1 end
		rows[#rows + 1] = racer
	end
	table.sort(rows, function(a, b)
		if a.status ~= b.status then return a.status == "alive" end
		if a.status == "alive" and a.health ~= b.health then return a.health > b.health end
		if a.survivalMs ~= b.survivalMs then return a.survivalMs > b.survivalMs end
		return a.accountId < b.accountId
	end)
	for place, racer in ipairs(rows) do
		if isElement(racer.player) then
			triggerClientEvent(racer.player, "rpg:playerDerbyStatus", resourceRoot, {
				eventId = derby.eventId, alive = alive, total = #rows, remaining = math.max(0, math.ceil((derby.maximumMs - (getTickCount() - derby.startedTick)) / 1000)),
				place = place, status = racer.status, leaders = place <= 5 and rows or nil,
			})
		end
	end
end

local function finishPlayerEventDerby(derby, timedOut)
	if not derby or activeDerbies[derby.eventId] ~= derby or derby.status ~= "running" then return end
	derby.status = "completed"
	if derby.timer and isTimer(derby.timer) then killTimer(derby.timer) end
	activeDerbies[derby.eventId] = nil
	local ranking = {}
	for _, racer in pairs(derby.racers) do
		if racer.status == "alive" then
			racer.survivalMs = timedOut and derby.maximumMs or math.max(0, getTickCount() - derby.startedTick)
			if isElement(racer.vehicle) then racer.health = getElementHealth(racer.vehicle) end
		end
		ranking[#ranking + 1] = racer
	end
	table.sort(ranking, function(a, b)
		local aAlive, bAlive = a.status == "alive", b.status == "alive"
		if aAlive ~= bAlive then return aAlive end
		if aAlive and a.health ~= b.health then return a.health > b.health end
		if a.survivalMs ~= b.survivalMs then return a.survivalMs > b.survivalMs end
		return a.accountId < b.accountId
	end)
	local prizes = derbyConfig().derbyRewardsCents or {}
	async(function()
		awaitQuery("UPDATE player_event_derbies SET status='completed',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status='running'", derby.eventId)
		for position, racer in ipairs(ranking) do
			local baseReward = math.max(0, math.floor(tonumber(prizes[position]) or 0))
			local reward = math.floor(baseReward * (tonumber(racer.skillRewardMultiplier) or 1))
			local finalStatus = racer.status == "alive" and "finished" or "eliminated"
			awaitQuery([[UPDATE player_event_derby_results SET status=?,survival_ms=?,health_remaining=?,final_position=?,reward_cents=?,reward_status=?
				WHERE event_id=? AND account_id=?]], finalStatus, racer.survivalMs, math.max(0, math.min(1000, math.floor(racer.health))),
				position, reward, reward > 0 and "pending" or "none", derby.eventId, racer.accountId)
			awaitQuery([[INSERT INTO player_event_attendance (event_id,account_id,marked_by,attended)
				VALUES (?,?,?,1) ON DUPLICATE KEY UPDATE marked_by=VALUES(marked_by),attended=1,marked_at=CURRENT_TIMESTAMP]],
				derby.eventId, racer.accountId, derby.hostAccountId)
			awaitQuery([[INSERT IGNORE INTO player_event_skill_rewards (event_id,account_id,skill_experience,status)
				VALUES (?,?,30,'pending')]], derby.eventId, racer.accountId)
			trackCityProjectProgressForAccount(racer.accountId, "city_events", 1)
			if type(trackDailyContractProgressForAccount) == "function" then
				trackDailyContractProgressForAccount(racer.accountId, "community_event", 1, getOnlinePlayerByAccountId(racer.accountId))
			end
			local participant = getOnlinePlayerByAccountId(racer.accountId)
			if participant then
				deliverPendingEventRewards(participant)
				deliverPendingPlayerEventDerbyReward(participant)
				triggerClientEvent(participant, "rpg:playerDerbyComplete", resourceRoot, derby.eventId, position, reward, finalStatus)
			end
		end
		if #ranking > 0 and type(grantPlayerEventHostSkillReward) == "function" then
			grantPlayerEventHostSkillReward(derby.eventId, derby.hostAccountId)
		end
		local attendeeRows = awaitQuery("SELECT account_id FROM player_event_attendees WHERE event_id=? LIMIT 500", derby.eventId)
		for _, attendee in ipairs(attendeeRows or {}) do
			local participant = getOnlinePlayerByAccountId(tonumber(attendee.account_id))
			if participant and not derby.racers[tonumber(attendee.account_id)] then
				triggerClientEvent(participant, "rpg:playerDerbyStop", resourceRoot, derby.eventId)
			end
		end
		local host = getOnlinePlayerByAccountId(derby.hostAccountId)
		if host and type(sendPlayerEvents) == "function" then sendPlayerEvents(host) end
	end)
	derbyMessage(derby, timedOut and "Limit czasu minął. Zwycięzców wyłonił stan pojazdów." or "Derby zakończone. Wyniki i nagrody są w panelu wydarzeń.", 125, 220, 255)
	for accountId in pairs(derby.racers) do if accountDerbyRuns[accountId] == derby then accountDerbyRuns[accountId] = nil end end
end

local function eliminateRacer(derby, racer, reason)
	if racer.status ~= "alive" then return end
	racer.status = "eliminated"
	racer.eliminatedReason = reason
	racer.survivalMs = math.max(0, getTickCount() - derby.startedTick)
	racer.health = isElement(racer.vehicle) and math.max(0, getElementHealth(racer.vehicle)) or 0
	async(function()
		awaitQuery([[UPDATE player_event_derby_results SET status='eliminated',eliminated_reason=?,survival_ms=?,health_remaining=0
			WHERE event_id=? AND account_id=? AND status='alive']], reason, racer.survivalMs, derby.eventId, racer.accountId)
	end)
	if isElement(racer.player) then
		triggerClientEvent(racer.player, "rpg:playerDerbyEliminated", resourceRoot, derby.eventId, reason)
		outputChatBox("Odpadłeś z derby. Możesz obserwować pozostałych kierowców.", racer.player, 245, 145, 105)
	end
	local alive = 0
	for _, current in pairs(derby.racers) do if current.status == "alive" then alive = alive + 1 end end
	derbyMessage(derby, (racer.username .. " odpada z derby. Pozostało: " .. alive .. "."), 205, 205, 215)
end

local function startPlayerEventDerby(player, account, eventId)
	if derbyStartBusy[player] or not checkRateLimit(player, "startPlayerEventDerby", 4000) then return end
	derbyStartBusy[player] = true
	async(function()
		local rows = awaitQuery([[SELECT e.host_account_id,e.event_type,e.starts_at,e.status,e.title,loc.x AS arena_x,loc.y AS arena_y,loc.z AS arena_z,
			loc.interior,loc.dimension,d.status AS derby_status,d.arena_radius,d.maximum_participants FROM player_events e
			JOIN player_event_locations loc ON loc.event_id=e.id JOIN player_event_derbies d ON d.event_id=e.id WHERE e.id=? LIMIT 1]], eventId)
		local event = rows and rows[1]
		if not isElement(player) then derbyStartBusy[player] = nil return end
		if not event or event.event_type ~= "derby" or event.status ~= "open" or event.derby_status ~= "registration"
			or tonumber(event.host_account_id) ~= tonumber(account.id) then
			derbyStartBusy[player] = nil notifyPlayer(player, "To wydarzenie nie jest gotowe do rozpoczęcia derby.", "error") return
		end
		if tonumber(event.starts_at) > getRealTime().timestamp then
			derbyStartBusy[player] = nil notifyPlayer(player, "Derby można rozpocząć o zaplanowanej godzinie.", "error") return
		end
		local arena = { x = tonumber(event.arena_x), y = tonumber(event.arena_y), z = tonumber(event.arena_z) }
		local radius = math.max(50, tonumber(event.arena_radius) or 120)
		if (tonumber(event.dimension) or 0) ~= 0 or (tonumber(event.interior) or 0) ~= 0 then
			derbyStartBusy[player] = nil notifyPlayer(player, "Arena derby musi znajdować się w otwartym świecie.", "error") return
		end
		local attendees = awaitQuery("SELECT account_id FROM player_event_attendees WHERE event_id=? ORDER BY joined_at LIMIT 500", eventId)
		local racers = {}
		for _, attendee in ipairs(attendees or {}) do
			local accountId = tonumber(attendee.account_id)
			local participant = accountId and getOnlinePlayerByAccountId(accountId)
			if participant and not accountDerbyRuns[accountId] and isDerbyDriver(participant)
				and getElementDimension(participant) == 0 and getElementInterior(participant) == 0 then
				local x, y, z = getElementPosition(participant)
				if getDistanceBetweenPoints3D(x, y, z, arena.x, arena.y, arena.z) <= radius then
					local participantAccount = getAccountForPlayer(participant)
					racers[#racers + 1] = { accountId = accountId, player = participant, vehicle = getPedOccupiedVehicle(participant),
						username = participantAccount and participantAccount.username or getPlayerName(participant), health = getElementHealth(getPedOccupiedVehicle(participant)),
						status = "alive", survivalMs = 0,
						skillRewardMultiplier = type(getPlayerSkillRewardMultiplier) == "function"
							and getPlayerSkillRewardMultiplier(participant, "vehicle_derby") or 1 }
				end
			end
		end
		local maximum = math.max(2, math.min(64, tonumber(event.maximum_participants) or 32))
		while #racers > maximum do table.remove(racers) end
		if #racers < 2 then
			derbyStartBusy[player] = nil notifyPlayer(player, "Potrzeba co najmniej dwóch zapisanych kierowców w pojazdach na arenie.", "error") return
		end
		local _, affected = awaitQuery([[UPDATE player_event_derbies SET status='running',started_at=CURRENT_TIMESTAMP,finished_at=NULL
			WHERE event_id=? AND status='registration']], eventId)
		if tonumber(affected or 0) ~= 1 then derbyStartBusy[player] = nil notifyPlayer(player, "Ktoś już rozpoczyna te derby.", "error") return end
		awaitQuery("DELETE FROM player_event_derby_results WHERE event_id=?", eventId)
		local slots, params = {}, {}
		for _, racer in ipairs(racers) do
			slots[#slots + 1] = "(?,?,'alive',0,?,'none')"
			params[#params + 1], params[#params + 2], params[#params + 3] = eventId, racer.accountId, math.max(0, math.floor(racer.health))
		end
		local inserted = awaitQuery([[INSERT INTO player_event_derby_results (event_id,account_id,status,survival_ms,health_remaining,reward_status) VALUES ]] .. table.concat(slots, ","), unpack(params))
		if inserted == false then
			awaitQuery("UPDATE player_event_derbies SET status='registration',started_at=NULL WHERE event_id=?", eventId)
			derbyStartBusy[player] = nil notifyPlayer(player, "Nie udało się przygotować wyników derby.", "error") return
		end
		local derby = { eventId = eventId, title = tostring(event.title), hostAccountId = tonumber(account.id), status = "running", arena = arena,
			radius = radius, dimension = 0, interior = 0, startedTick = getTickCount(), racers = {},
			maximumMs = math.max(120, tonumber(derbyConfig().derbyMaximumSeconds) or 300) * 1000 }
		for _, racer in ipairs(racers) do
			derby.racers[racer.accountId] = racer
			accountDerbyRuns[racer.accountId] = derby
			triggerClientEvent(racer.player, "rpg:playerDerbyStart", resourceRoot, { eventId = eventId, title = derby.title,
				center = arena, radius = radius, maximumSeconds = derby.maximumMs / 1000 })
		end
		activeDerbies[eventId] = derby
		derby.timer = setTimer(function()
			if activeDerbies[eventId] ~= derby then return end
			local alive = 0
			for _, racer in pairs(derby.racers) do
				if racer.status == "alive" then
					if not isElement(racer.player) then eliminateRacer(derby, racer, "disconnected")
					elseif not isElement(racer.vehicle) or getVehicleOccupant(racer.vehicle, 0) ~= racer.player then eliminateRacer(derby, racer, "left_vehicle")
					else
						local x, y, z = getElementPosition(racer.player)
						racer.health = getElementHealth(racer.vehicle)
						if racer.health <= 250 then eliminateRacer(derby, racer, "vehicle_destroyed")
						elseif getElementDimension(racer.player) ~= derby.dimension or getElementInterior(racer.player) ~= derby.interior
							or getDistanceBetweenPoints3D(x, y, z, derby.arena.x, derby.arena.y, derby.arena.z) > derby.radius then
							eliminateRacer(derby, racer, "left_arena")
						else alive = alive + 1 end
					end
				end
			end
			if activeDerbies[eventId] ~= derby then return end
			broadcastDerbyStatus(derby)
			if getTickCount() - derby.startedTick >= derby.maximumMs then
				for _, racer in pairs(derby.racers) do
					if racer.status == "alive" then racer.survivalMs = derby.maximumMs end
				end
				finishPlayerEventDerby(derby, true)
			elseif alive <= 1 then finishPlayerEventDerby(derby, false) end
		end, 1000, 0)
		derbyStartBusy[player] = nil
		derbyMessage(derby, "Derby wystartowały! Pozostań w pojeździe i na arenie. Zwycięża ostatni kierowca.", 100, 220, 155)
		broadcastDerbyStatus(derby)
		for _, attendee in ipairs(attendees or {}) do
			local attendeeId = tonumber(attendee.account_id)
			local attendeePlayer = attendeeId and getOnlinePlayerByAccountId(attendeeId)
			if attendeePlayer and not derby.racers[attendeeId] then
				triggerClientEvent(attendeePlayer, "rpg:playerDerbyStop", resourceRoot, eventId, false, "running")
			end
		end
		if type(sendPlayerEvents) == "function" then sendPlayerEvents(player) end
	end)
end

function cancelPlayerEventDerby(eventId)
	eventId = math.floor(tonumber(eventId) or 0)
	local derby = activeDerbies[eventId]
	if derby then
		derby.status = "cancelled"
		if derby.timer and isTimer(derby.timer) then killTimer(derby.timer) end
		activeDerbies[eventId] = nil
		for accountId, racer in pairs(derby.racers) do
			if accountDerbyRuns[accountId] == derby then accountDerbyRuns[accountId] = nil end
			if isElement(racer.player) then triggerClientEvent(racer.player, "rpg:playerDerbyStop", resourceRoot, eventId) end
		end
	end
	async(function()
		awaitQuery("UPDATE player_event_derby_results SET status='eliminated' WHERE event_id=? AND status='alive'", eventId)
		awaitQuery("UPDATE player_event_derbies SET status='cancelled',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status IN ('registration','running')", eventId)
		local attendees = awaitQuery("SELECT account_id FROM player_event_attendees WHERE event_id=? LIMIT 500", eventId)
		for _, attendee in ipairs(attendees or {}) do
			local participant = getOnlinePlayerByAccountId(tonumber(attendee.account_id))
			if participant then triggerClientEvent(participant, "rpg:playerDerbyStop", resourceRoot, eventId, false, "cancelled") end
		end
	end)
end

function deliverPendingPlayerEventDerbyReward(player)
	local account = isElement(player) and getAccountForPlayer(player)
	if not account then return end
	async(function()
		local rows = awaitQuery([[SELECT event_id,reward_cents,skill_status FROM player_event_derby_results
			WHERE account_id=? AND ((reward_status='pending' AND reward_cents>0) OR skill_status='pending') ORDER BY event_id LIMIT 20]], account.id)
		for _, row in ipairs(rows or {}) do
			if row.skill_status == "pending" then
				local _, skillAffected = awaitQuery([[UPDATE player_event_derby_results SET skill_status='applied'
					WHERE event_id=? AND account_id=? AND skill_status='pending']], row.event_id, account.id)
				if tonumber(skillAffected or 0) == 1 then
					if isElement(player) and isPlayerLoggedIn(player) then
						grantPlayerSkillExperience(player, "vehicle_derby", math.max(1, tonumber(derbyConfig().derbySkillExperience) or 25))
					else
						awaitQuery([[UPDATE player_event_derby_results SET skill_status='pending'
							WHERE event_id=? AND account_id=? AND skill_status='applied']], row.event_id, account.id)
					end
				end
			end
		if tonumber(row.reward_cents) > 0 then
			local _, rewardAffected = awaitQuery([[UPDATE player_event_derby_results SET reward_status='applied',reward_applied_at=CURRENT_TIMESTAMP
				WHERE event_id=? AND account_id=? AND reward_status='pending']], row.event_id, account.id)
			if tonumber(rewardAffected or 0) == 1 then
				if isElement(player) and isPlayerLoggedIn(player) then
					local reward = math.max(0, math.floor(tonumber(row.reward_cents) or 0))
					giveMoneyToPlayer(player, reward, "nagroda za derby graczy")
					grantPlayerSkillExperience(player, "vehicle_derby", 20)
					notifyPlayer(player, ("Nagroda za derby: %d,%02d zł."):format(math.floor(reward / 100), reward % 100), "success")
				else
					awaitQuery([[UPDATE player_event_derby_results SET reward_status='pending',reward_applied_at=NULL
						WHERE event_id=? AND account_id=? AND reward_status='applied']], row.event_id, account.id)
				end
			end
		end
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action ~= "startPlayerEventDerby" then return end
	local account = getAccountForPlayer(player)
	local eventId = math.floor(tonumber(value) or 0)
	if account and eventId > 0 then startPlayerEventDerby(player, account, eventId) end
end)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	local accountId = account and tonumber(account.id)
	local derby = accountId and accountDerbyRuns[accountId]
	local racer = derby and derby.racers[accountId]
	if racer and racer.player == source then
		racer.player = false
		eliminateRacer(derby, racer, "disconnected")
		if activeDerbies[derby.eventId] == derby then
			local alive = 0
			for _, current in pairs(derby.racers) do if current.status == "alive" then alive = alive + 1 end end
			if alive <= 1 then finishPlayerEventDerby(derby, false) end
		end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	whenDatabaseReady(function()
		async(function()
			local rows = awaitQuery("SELECT event_id FROM player_event_derbies WHERE status='running'")
			for _, row in ipairs(rows or {}) do
				local eventId = tonumber(row.event_id)
				awaitQuery("DELETE FROM player_event_derby_results WHERE event_id=?", eventId)
				awaitQuery("UPDATE player_event_derbies SET status='registration',started_at=NULL WHERE event_id=? AND status='running'", eventId)
			end
		end)
	end)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, derby in pairs(activeDerbies) do if derby.timer and isTimer(derby.timer) then killTimer(derby.timer) end end
end)
