local cooperativeWaiter

local jobVehicles = {
	courier = 482,
	cleaner = 408,
	taxi = 420,
	lumber = 515,
	trucker = 514,
	bus = 431,
}

local function awardJobCompletion(player, job, experience)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	giveMoneyToPlayer(player, job.pay * 100, "ukończenie pracy")
	trackAchievementProgress(player, "jobs", 1)
	account.experience = account.experience + experience
	if account.experience >= account.level * 100 then
		account.experience = account.experience - account.level * 100
		account.level = account.level + 1
		notifyPlayer(player, "Awans na poziom " .. account.level .. "!", "success")
	end
	sendPlayerProfile(player)
end

local function createJobCheckpoint(player, job)
	local run = activeJobs[player]
	if not run then
		return
	end

	local point = job.route[run.stage]
	if not point then
		awardJobCompletion(player, job, 30)
		if isElement(run.vehicle) then
			destroyElement(run.vehicle)
		end
		activeJobs[player] = nil
		savePlayerAccount(player)
		sendPlayerProfile(player)
		notifyPlayer(player, "Praca ukończona. Wypłata: " .. job.pay .. ",00 zł.", "success")
		return
	end

	local marker =
		createMarker(point[1], point[2], point[3] - 1, "checkpoint", 3.5, 55, 180, 245, 180)
	run.marker = marker
	setElementDimension(marker, getElementDimension(player))
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if hit ~= player or not matchingDimension or not activeJobs[player] then
			return
		end
		if run.vehicle and getPedOccupiedVehicle(player) ~= run.vehicle then
			notifyPlayer(player, "Dojedź do punktu pojazdem służbowym.", "error")
			return
		end

		if job.itemReward then
			giveItemToPlayer(player, job.itemReward.name, job.itemReward.amount)
		end
		destroyElement(marker)
		run.stage = run.stage + 1
		createJobCheckpoint(player, job)
	end)
end

local function createCoopCheckpoint(group)
	local job = RPG_CONFIG.jobs.coop
	local point = job.route[group.stage]
	if not point then
		for member in pairs(group.players) do
			if isElement(member) then
				awardJobCompletion(member, job, 80)
				activeJobs[member] = nil
				savePlayerAccount(member)
				sendPlayerProfile(member)
				notifyPlayer(
					member,
					"Wspólna praca ukończona. Wypłata: " .. job.pay .. ",00 zł.",
					"success"
				)
			end
		end
		if isElement(group.vehicle) then
			destroyElement(group.vehicle)
		end
		return
	end

	local marker =
		createMarker(point[1], point[2], point[3] - 1, "checkpoint", 4, 235, 175, 45, 180)
	group.marker = marker
	setElementDimension(marker, getElementDimension(group.driver))
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if
			not matchingDimension
			or not group.players[hit]
			or getPedOccupiedVehicle(hit) ~= group.vehicle
		then
			return
		end

		local x, y, z = getElementPosition(group.vehicle)
		for member in pairs(group.players) do
			if not isElement(member) then
				return
			end
			local mx, my, mz = getElementPosition(member)
			if getDistanceBetweenPoints3D(x, y, z, mx, my, mz) > 12 then
				notifyPlayer(hit, "Obaj gracze muszą być przy pojeździe.")
				return
			end
		end

		destroyElement(marker)
		group.stage = group.stage + 1
		createCoopCheckpoint(group)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "startJob" then
		if not checkRateLimit(player, "job", 1500) then
			return
		end

		local key = tostring(value or "")
		local job = RPG_CONFIG.jobs[key]
		local account = getAccountForPlayer(player)
		if not job or account.level < job.level then
			notifyPlayer(player, "Nie spełniasz wymagań tej pracy.", "error")
			return
		end
		if activeJobs[player] then
			notifyPlayer(player, "Najpierw zakończ obecną pracę.", "error")
			return
		end
		if distanceFromPoint(player, job.start) > 18 then
			notifyPlayer(player, "Podejdź do punktu rozpoczęcia pracy.", "error")
			return
		end

		if key == "coop" then
			if
				cooperativeWaiter
				and isElement(cooperativeWaiter)
				and cooperativeWaiter ~= player
			then
				local partner = cooperativeWaiter
				cooperativeWaiter = nil
				local group = {
					players = { [partner] = true, [player] = true },
					driver = partner,
					stage = 1,
				}
				activeJobs[partner] = { key = key, group = group }
				activeJobs[player] = { key = key, group = group }
				group.vehicle =
					createVehicle(498, job.start[1] + 4, job.start[2], job.start[3], 0, 0, 0)
				if group.vehicle then
					warpPedIntoVehicle(partner, group.vehicle)
					warpPedIntoVehicle(player, group.vehicle)
				end
				createCoopCheckpoint(group)
				for member in pairs(group.players) do
					notifyPlayer(member, "Ekipa zebrana. Dostarczcie ładunek wspólnie.")
					sendPlayerProfile(member)
				end
			else
				cooperativeWaiter = player
				activeJobs[player] = { key = key, waiting = true }
				notifyPlayer(player, "Oczekiwanie na drugiego gracza.")
				sendPlayerProfile(player)
			end
			return
		end

		local run = { key = key, stage = 1 }
		activeJobs[player] = run
		local model = jobVehicles[key]
		if model then
			run.vehicle =
				createVehicle(model, job.start[1] + 4, job.start[2], job.start[3], 0, 0, 0)
			if run.vehicle then
				warpPedIntoVehicle(player, run.vehicle)
			end
		end
		createJobCheckpoint(player, job)
		sendPlayerProfile(player)
		notifyPlayer(player, "Rozpoczęto pracę: " .. job.label .. ".")
		return
	end

	if action == "stopJob" then
		local run = activeJobs[player]
		if not run then
			return
		end

		if run.group then
			local group = run.group
			if group.marker and isElement(group.marker) then
				destroyElement(group.marker)
			end
			if isElement(group.vehicle) then
				destroyElement(group.vehicle)
			end
			for member in pairs(group.players) do
				if isElement(member) then
					activeJobs[member] = nil
					notifyPlayer(member, "Praca zespołowa przerwana.")
					sendPlayerProfile(member)
				end
			end
		else
			if cooperativeWaiter == player then
				cooperativeWaiter = nil
			end
			if isElement(run.marker) then
				destroyElement(run.marker)
			end
			if isElement(run.vehicle) then
				destroyElement(run.vehicle)
			end
			activeJobs[player] = nil
			sendPlayerProfile(player)
			notifyPlayer(player, "Zakończono pracę.")
		end
	end
end)

function cleanPlayerJob(player)
	local run = activeJobs[player]
	if not run then
		return
	end

	if run.group then
		local group = run.group
		if group.marker and isElement(group.marker) then
			destroyElement(group.marker)
		end
		if isElement(group.vehicle) then
			destroyElement(group.vehicle)
		end
		for member in pairs(group.players) do
			if member ~= player and isElement(member) then
				activeJobs[member] = nil
				notifyPlayer(member, "Partner opuścił ekipę.")
			end
		end
	else
		if isElement(run.marker) then
			destroyElement(run.marker)
		end
		if isElement(run.vehicle) then
			destroyElement(run.vehicle)
		end
	end

	if cooperativeWaiter == player then
		cooperativeWaiter = nil
	end
	activeJobs[player] = nil
end
