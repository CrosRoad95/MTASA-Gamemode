local activeRaces = {}
local accountRaceRuns = {}
local raceStartBusy = {}

local function raceConfig()
	return type(RPG_CONFIG.playerEvents) == "table" and RPG_CONFIG.playerEvents or {}
end

local function getRaceRoute(jobKey)
	local jobs = type(RPG_CONFIG.jobs) == "table" and RPG_CONFIG.jobs or {}
	local key = tostring(jobKey or raceConfig().raceRouteJobKey or "taxi")
	local definition = jobs[key]
	local route = definition and definition.route
	if type(route) ~= "table" or #route < 2 then return false end
	local checkpoints = {}
	for _, point in ipairs(route) do
		local x, y, z = tonumber(point[1]), tonumber(point[2]), tonumber(point[3])
		if not x or not y or not z then return false end
		checkpoints[#checkpoints + 1] = { x = x, y = y, z = z }
	end
	return checkpoints, key
end

local function isRaceDriver(player)
	if not isElement(player) or getElementType(player) ~= "player" then return false end
	local vehicle = getPedOccupiedVehicle(player)
	return vehicle and isElement(vehicle) and getVehicleOccupant(vehicle, 0) == player
end

local function findRaceCheckpoint(race, runner, index)
	if index <= #race.route then return race.route[index] end
	return race.startPosition
end

local function sendRaceCheckpoint(race, runner)
	local position = findRaceCheckpoint(race, runner, runner.nextCheckpoint)
	if not position or not isElement(runner.player) then return end
	triggerClientEvent(runner.player, "rpg:playerRaceCheckpoint", resourceRoot, {
		eventId = race.eventId,
		index = runner.nextCheckpoint,
		total = #race.route + 1,
		position = position,
	})
end

local function broadcastRaceStandings(race)
	if not race or race.status ~= "running" then return end
	local ranking, placeByAccount = {}, {}
	for _, runner in pairs(race.runners) do
		local distance = math.huge
		if runner.status == "racing" and isElement(runner.player) then
			local target = findRaceCheckpoint(race, runner, runner.nextCheckpoint)
			local x, y, z = getElementPosition(runner.player)
			if target then distance = getDistanceBetweenPoints3D(x, y, z, target.x, target.y, target.z) end
		end
		ranking[#ranking + 1] = { runner = runner, distance = distance }
	end
	table.sort(ranking, function(first, second)
		local firstStatus = first.runner.status == "finished" and 1 or first.runner.status == "racing" and 2 or 3
		local secondStatus = second.runner.status == "finished" and 1 or second.runner.status == "racing" and 2 or 3
		if firstStatus ~= secondStatus then return firstStatus < secondStatus end
		if firstStatus == 1 and first.runner.elapsedMs ~= second.runner.elapsedMs then
			return first.runner.elapsedMs < second.runner.elapsedMs
		end
		if firstStatus == 2 and first.runner.checkpointsCompleted ~= second.runner.checkpointsCompleted then
			return first.runner.checkpointsCompleted > second.runner.checkpointsCompleted
		end
		if firstStatus == 2 and first.distance ~= second.distance then return first.distance < second.distance end
		return first.runner.accountId < second.runner.accountId
	end)
	local leaders = {}
	for place, entry in ipairs(ranking) do
		placeByAccount[entry.runner.accountId] = place
		if place <= 5 then
			leaders[#leaders + 1] = {
				place = place,
				name = tostring(entry.runner.username or "Kierowca"):gsub("#%x%x%x%x%x%x", ""):sub(1, 24),
				checkpoints = entry.runner.checkpointsCompleted,
				finished = entry.runner.status == "finished",
				elapsedMs = entry.runner.status == "finished" and entry.runner.elapsedMs or 0,
			}
		end
	end
	for accountId, runner in pairs(race.runners) do
		if isElement(runner.player) then
			triggerClientEvent(runner.player, "rpg:playerRaceStandings", resourceRoot, {
				eventId = race.eventId,
				place = placeByAccount[accountId] or 0,
				total = #ranking,
				checkpoints = runner.checkpointsCompleted,
				leaders = leaders,
			})
		end
	end
end

local function checkRaceFinished(race)
	if activeRaces[race.eventId] ~= race or race.status ~= "running" then return end
	for _, runner in pairs(race.runners) do
		if runner.status == "racing" then return end
	end
	finishPlayerEventRace(race)
end

function finishPlayerEventRace(race)
	if not race or activeRaces[race.eventId] ~= race or race.status ~= "running" then return end
	race.status = "completed"
	if race.timer and isTimer(race.timer) then killTimer(race.timer) end
	if race.standingsTimer and isTimer(race.standingsTimer) then killTimer(race.standingsTimer) end
	race.timer = nil
	race.standingsTimer = nil
	activeRaces[race.eventId] = nil
	for accountId in pairs(race.runners) do
		if accountRaceRuns[accountId] == race then accountRaceRuns[accountId] = nil end
	end
	local ranking = {}
	for _, runner in pairs(race.runners) do
		if runner.status == "finished" then ranking[#ranking + 1] = runner end
	end
	table.sort(ranking, function(first, second)
		if first.elapsedMs ~= second.elapsedMs then return first.elapsedMs < second.elapsedMs end
		return first.accountId < second.accountId
	end)
	local rewards = raceConfig().raceRewardsCents or {}
	async(function()
		awaitQuery("UPDATE player_event_races SET status='completed',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status='running'", race.eventId)
		awaitQuery("UPDATE player_event_race_results SET status='dnf' WHERE event_id=? AND status='racing'", race.eventId)
		for position, runner in ipairs(ranking) do
			local baseReward = math.max(0, math.floor(tonumber(rewards[position]) or 0))
			local reward = math.floor(baseReward * (tonumber(runner.skillRewardMultiplier) or 1))
			awaitQuery([[UPDATE player_event_race_results SET status='finished',checkpoints_completed=?,elapsed_ms=?,
				final_position=?,reward_cents=?,reward_status=? WHERE event_id=? AND account_id=?]],
				runner.checkpointsCompleted, runner.elapsedMs, position, reward, reward > 0 and "pending" or "none", race.eventId, runner.accountId)
			awaitQuery([[INSERT INTO player_event_attendance (event_id,account_id,marked_by,attended)
				SELECT ?,a.account_id,?,1 FROM player_event_attendees a WHERE a.event_id=? AND a.account_id=?
				ON DUPLICATE KEY UPDATE marked_by=VALUES(marked_by),attended=1,marked_at=CURRENT_TIMESTAMP]],
				race.eventId, race.hostAccountId, race.eventId, runner.accountId)
			awaitQuery([[INSERT IGNORE INTO player_event_skill_rewards (event_id,account_id,skill_experience,status)
				VALUES (?,?,30,'pending')]], race.eventId, runner.accountId)
			trackCityProjectProgressForAccount(runner.accountId, "city_events", 1)
			if type(trackDailyContractProgressForAccount) == "function" then
				trackDailyContractProgressForAccount(runner.accountId, "community_event", 1, getOnlinePlayerByAccountId(runner.accountId))
			end
			local participant = getOnlinePlayerByAccountId(runner.accountId)
			if participant then
				deliverPendingEventRewards(participant)
				deliverPendingPlayerEventRaceReward(participant)
				triggerClientEvent(participant, "rpg:playerRaceComplete", resourceRoot, race.eventId, position, runner.elapsedMs, reward)
				triggerClientEvent(participant, "rpg:playerRaceStatus", resourceRoot, race.eventId, "completed", position, runner.elapsedMs)
			end
		end
		if #ranking > 0 and type(grantPlayerEventHostSkillReward) == "function" then
			grantPlayerEventHostSkillReward(race.eventId, race.hostAccountId)
		end
		for _, runner in pairs(race.runners) do
			if runner.status == "dnf" and isElement(runner.player) then
				triggerClientEvent(runner.player, "rpg:playerRaceComplete", resourceRoot, race.eventId, 0, 0, 0)
				triggerClientEvent(runner.player, "rpg:playerRaceStatus", resourceRoot, race.eventId, "completed", false, false)
			end
		end
		local attendeeRows = awaitQuery("SELECT account_id FROM player_event_attendees WHERE event_id=? LIMIT 500", race.eventId)
		for _, attendee in ipairs(attendeeRows or {}) do
			local accountId = tonumber(attendee.account_id)
			local participant = accountId and getOnlinePlayerByAccountId(accountId)
			if participant and not race.runners[accountId] then
				triggerClientEvent(participant, "rpg:playerRaceStatus", resourceRoot, race.eventId, "completed", false, false)
			end
		end
		local host = getOnlinePlayerByAccountId(race.hostAccountId)
		if host then sendPlayerEvents(host) end
	end)
end

local function startPlayerEventRace(player, account, eventId)
	if raceStartBusy[player] or not checkRateLimit(player, "startPlayerEventRace", 4000) then return end
	raceStartBusy[player] = true
	async(function()
		local rows = awaitQuery([[SELECT e.host_account_id,e.event_type,e.starts_at,e.status,e.title,
			loc.x AS start_x,loc.y AS start_y,loc.z AS start_z,loc.interior,loc.dimension,r.status AS race_status,r.course_job_key
			FROM player_events e JOIN player_event_locations loc ON loc.event_id=e.id
			JOIN player_event_races r ON r.event_id=e.id WHERE e.id=? LIMIT 1]], eventId)
		local event = rows and rows[1]
		if not isElement(player) then raceStartBusy[player] = nil return end
		if not event or event.event_type ~= "race" or event.status ~= "open" or event.race_status ~= "registration"
			or tonumber(event.host_account_id) ~= tonumber(account.id) then
			raceStartBusy[player] = nil
			notifyPlayer(player, "To wydarzenie nie jest gotowe do rozpoczÄ™cia wyĹ›cigu.", "error")
			return
		end
		if tonumber(event.starts_at) > getRealTime().timestamp then
			raceStartBusy[player] = nil
			notifyPlayer(player, "WyĹ›cig moĹĽna rozpoczÄ…Ä‡ o zaplanowanej godzinie.", "error")
			return
		end
		local route, courseKey = getRaceRoute(event.course_job_key)
		if not route then
			raceStartBusy[player] = nil
			notifyPlayer(player, "Nie znaleziono poprawnej trasy wyĹ›cigu. SprawdĹş konfiguracjÄ™ prac.", "error")
			return
		end
		local startPosition = { x = tonumber(event.start_x), y = tonumber(event.start_y), z = tonumber(event.start_z) }
		local startRadius = math.max(10, tonumber(raceConfig().raceStartRadius) or 30)
		local startDimension = tonumber(event.dimension) or 0
		local startInterior = tonumber(event.interior) or 0
		if startDimension ~= 0 or startInterior ~= 0 then
			raceStartBusy[player] = nil
			notifyPlayer(player, "Punkt startu wyĹ›cigu musi znajdowaÄ‡ siÄ™ w otwartym Ĺ›wiecie.", "error")
			return
		end
		local attendeeRows = awaitQuery([[SELECT account_id FROM player_event_attendees WHERE event_id=? ORDER BY joined_at LIMIT 500]], eventId)
		local runners = {}
		for _, attendee in ipairs(attendeeRows or {}) do
			local accountId = tonumber(attendee.account_id)
			local participant = accountId and getOnlinePlayerByAccountId(accountId)
			if participant and not accountRaceRuns[accountId] and isRaceDriver(participant)
				and getElementDimension(participant) == startDimension and getElementInterior(participant) == startInterior then
				local x, y, z = getElementPosition(participant)
				if getDistanceBetweenPoints3D(x, y, z, startPosition.x, startPosition.y, startPosition.z) <= startRadius then
					local participantAccount = getAccountForPlayer(participant)
					runners[#runners + 1] = { accountId = accountId, player = participant,
						username = participantAccount and participantAccount.username or getPlayerName(participant) }
				end
			end
		end
		if #runners < 2 then
			raceStartBusy[player] = nil
			notifyPlayer(player, "Potrzeba dwĂłch zapisanych kierowcĂłw w pojazdach przy punkcie startu.", "error")
			return
		end
		local _, affected = awaitQuery([[UPDATE player_event_races SET status='running',course_job_key=?,started_at=CURRENT_TIMESTAMP,
			finished_at=NULL WHERE event_id=? AND status='registration']], courseKey, eventId)
		if tonumber(affected or 0) ~= 1 then
			raceStartBusy[player] = nil
			notifyPlayer(player, "KtoĹ› wĹ‚aĹ›nie rozpoczÄ…Ĺ‚ ten wyĹ›cig.", "error")
			return
		end
		awaitQuery("DELETE FROM player_event_race_results WHERE event_id=?", eventId)
		local slots, params = {}, {}
		for _, runner in ipairs(runners) do
			slots[#slots + 1] = "(?,?, 'racing',0,0,'none')"
			params[#params + 1] = eventId
			params[#params + 1] = runner.accountId
		end
		local result = awaitQuery([[INSERT INTO player_event_race_results
			(event_id,account_id,status,checkpoints_completed,elapsed_ms,reward_status) VALUES ]] .. table.concat(slots, ","), unpack(params))
		if result == false then
			awaitQuery("UPDATE player_event_races SET status='registration',started_at=NULL WHERE event_id=?", eventId)
			raceStartBusy[player] = nil
			notifyPlayer(player, "Nie udaĹ‚o siÄ™ przygotowaÄ‡ wynikĂłw wyĹ›cigu.", "error")
			return
		end
		local race = {
			eventId = eventId, title = tostring(event.title), hostAccountId = tonumber(account.id), status = "running",
			route = route, startPosition = startPosition, startDimension = startDimension, startInterior = startInterior,
			startedTick = getTickCount(), runners = {},
		}
		for _, runner in ipairs(runners) do
			local current = {
				accountId = runner.accountId, player = runner.player, status = "racing", nextCheckpoint = 1,
				username = runner.username, checkpointsCompleted = 0, elapsedMs = 0,
				skillRewardMultiplier = type(getPlayerSkillRewardMultiplier) == "function"
					and getPlayerSkillRewardMultiplier(runner.player, "street_racing") or 1,
			}
			race.runners[runner.accountId] = current
			accountRaceRuns[runner.accountId] = race
		end
		activeRaces[eventId] = race
		race.timer = setTimer(function()
			if activeRaces[eventId] ~= race then return end
			for _, runner in pairs(race.runners) do
				if runner.status == "racing" then runner.status = "dnf" end
			end
			checkRaceFinished(race)
		end, math.max(120, tonumber(raceConfig().raceMaximumSeconds) or 900) * 1000, 1)
		race.standingsTimer = setTimer(function()
			if activeRaces[eventId] == race then broadcastRaceStandings(race) end
		end, 1000, 0)
		raceStartBusy[player] = nil
		for _, runner in pairs(race.runners) do
			triggerClientEvent(runner.player, "rpg:playerRaceStart", resourceRoot, {
				eventId = eventId, title = race.title, route = route, startPosition = startPosition,
				total = #route + 1, checkpointRadius = math.max(6, tonumber(raceConfig().raceCheckpointRadius) or 14),
				maximumSeconds = math.max(120, tonumber(raceConfig().raceMaximumSeconds) or 900),
			})
			sendRaceCheckpoint(race, runner)
			triggerClientEvent(runner.player, "rpg:playerRaceStatus", resourceRoot, eventId, "running", false, false)
			notifyPlayer(runner.player, "WyĹ›cig wystartowaĹ‚. JedĹş przez kolejne punkty kontrolne i wrĂłÄ‡ na start.", "success")
		end
		broadcastRaceStandings(race)
		for _, attendee in ipairs(attendeeRows or {}) do
			local attendeeId = tonumber(attendee.account_id)
			if attendeeId and not race.runners[attendeeId] then
				local attendeePlayer = getOnlinePlayerByAccountId(attendeeId)
				if attendeePlayer then triggerClientEvent(attendeePlayer, "rpg:playerRaceStatus", resourceRoot, eventId, "running", false, false) end
			end
		end
		if type(sendPlayerEvents) == "function" then sendPlayerEvents(player) end
	end)
end

local function reachPlayerEventRaceCheckpoint(player, account, data)
	if not checkRateLimit(player, "playerRaceCheckpoint", 250) then return end
	local eventId = math.floor(tonumber(type(data) == "table" and data.eventId) or 0)
	local checkpointIndex = math.floor(tonumber(type(data) == "table" and data.checkpoint) or 0)
	local race = activeRaces[eventId]
	local runner = race and race.runners[tonumber(account.id)]
	if not race or race.status ~= "running" or not runner or runner.player ~= player or runner.status ~= "racing"
		or runner.nextCheckpoint ~= checkpointIndex or not isRaceDriver(player)
		or getElementDimension(player) ~= race.startDimension or getElementInterior(player) ~= race.startInterior then return end
	local target = findRaceCheckpoint(race, runner, checkpointIndex)
	local x, y, z = getElementPosition(player)
	local radius = math.max(6, tonumber(raceConfig().raceCheckpointRadius) or 14)
	if not target or getDistanceBetweenPoints3D(x, y, z, target.x, target.y, target.z) > radius then
		sendRaceCheckpoint(race, runner)
		return
	end
	runner.checkpointsCompleted = runner.checkpointsCompleted + 1
	runner.nextCheckpoint = runner.nextCheckpoint + 1
	if runner.nextCheckpoint > #race.route + 1 then
		runner.status = "finished"
		runner.elapsedMs = math.max(1, getTickCount() - race.startedTick)
		async(function()
			awaitQuery([[UPDATE player_event_race_results SET status='finished',checkpoints_completed=?,elapsed_ms=?
				WHERE event_id=? AND account_id=? AND status='racing']],
				runner.checkpointsCompleted, runner.elapsedMs, eventId, account.id)
		end)
		triggerClientEvent(player, "rpg:playerRaceCheckpoint", resourceRoot, { eventId = eventId, finished = true, total = #race.route + 1 })
		grantPlayerSkillExperience(player, "street_racing", 35)
		notifyPlayer(player, "Meta wyĹ›cigu zaliczona. Poczekaj na pozostaĹ‚ych kierowcĂłw.", "success")
		checkRaceFinished(race)
	else
		async(function()
			awaitQuery([[UPDATE player_event_race_results SET checkpoints_completed=?
				WHERE event_id=? AND account_id=? AND status='racing']], runner.checkpointsCompleted, eventId, account.id)
		end)
		sendRaceCheckpoint(race, runner)
	end
end

function cancelPlayerEventRace(eventId)
	eventId = math.floor(tonumber(eventId) or 0)
	local race = activeRaces[eventId]
	if race then
		race.status = "cancelled"
		if race.timer and isTimer(race.timer) then killTimer(race.timer) end
		if race.standingsTimer and isTimer(race.standingsTimer) then killTimer(race.standingsTimer) end
		activeRaces[eventId] = nil
		for accountId, runner in pairs(race.runners) do
			if accountRaceRuns[accountId] == race then accountRaceRuns[accountId] = nil end
			if isElement(runner.player) then
				triggerClientEvent(runner.player, "rpg:playerRaceStatus", resourceRoot, eventId, "cancelled", false, false)
			end
		end
	end
	async(function()
		awaitQuery("UPDATE player_event_race_results SET status='dnf' WHERE event_id=? AND status='racing'", eventId)
		awaitQuery("UPDATE player_event_races SET status='cancelled',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status IN ('registration','running')", eventId)
	end)
end

function deliverPendingPlayerEventRaceReward(player)
	local account = isElement(player) and getAccountForPlayer(player)
	if not account then return end
	async(function()
		local rows = awaitQuery([[SELECT event_id,reward_cents FROM player_event_race_results
			WHERE account_id=? AND reward_status='pending' AND reward_cents>0 ORDER BY event_id LIMIT 20]], account.id)
		for _, row in ipairs(rows or {}) do
			local _, affected = awaitQuery([[UPDATE player_event_race_results SET reward_status='applied',reward_applied_at=CURRENT_TIMESTAMP
				WHERE event_id=? AND account_id=? AND reward_status='pending']], row.event_id, account.id)
			if tonumber(affected or 0) == 1 then
				if isElement(player) and isPlayerLoggedIn(player) then
					local reward = math.max(0, math.floor(tonumber(row.reward_cents) or 0))
					giveMoneyToPlayer(player, reward, "nagroda za wyĹ›cig graczy")
					grantPlayerSkillExperience(player, "street_racing", 20)
					notifyPlayer(player, ("Nagroda za wyĹ›cig: %d,%02d zl."):format(math.floor(reward / 100), reward % 100), "success")
				else
					awaitQuery([[UPDATE player_event_race_results SET reward_status='pending',reward_applied_at=NULL
						WHERE event_id=? AND account_id=? AND reward_status='applied']], row.event_id, account.id)
				end
			end
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "startPlayerEventRace" then
		local account = getAccountForPlayer(player)
		local eventId = math.floor(tonumber(value) or 0)
		if account and eventId > 0 then startPlayerEventRace(player, account, eventId) end
	elseif action == "reachPlayerEventRaceCheckpoint" then
		local account = getAccountForPlayer(player)
		if account then reachPlayerEventRaceCheckpoint(player, account, value) end
	end
end)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	local accountId = account and tonumber(account.id)
	local race = accountId and accountRaceRuns[accountId]
	local runner = race and race.runners[accountId]
	if not runner or runner.player ~= source then return end
	runner.player = false
	runner.status = "dnf"
	accountRaceRuns[accountId] = nil
	async(function()
		awaitQuery("UPDATE player_event_race_results SET status='dnf' WHERE event_id=? AND account_id=? AND status='racing'", race.eventId, accountId)
	end)
	checkRaceFinished(race)
end)

addEventHandler("onResourceStart", resourceRoot, function()
	whenDatabaseReady(function()
		async(function()
			local rows = awaitQuery("SELECT event_id FROM player_event_races WHERE status='running'")
			for _, row in ipairs(rows or {}) do
				local eventId = tonumber(row.event_id)
				awaitQuery("DELETE FROM player_event_race_results WHERE event_id=?", eventId)
				awaitQuery([[UPDATE player_event_races SET status='registration',started_at=NULL
					WHERE event_id=? AND status='running']], eventId)
			end
		end)
	end)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, race in pairs(activeRaces) do
		if race.timer and isTimer(race.timer) then killTimer(race.timer) end
		if race.standingsTimer and isTimer(race.standingsTimer) then killTimer(race.standingsTimer) end
	end
end)
