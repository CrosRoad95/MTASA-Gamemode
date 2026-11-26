local activeTrials = {}

local function createTrialMarker(player, trial, account)
	local config = RPG_CONFIG.drivingLicense
	local point = config.route[trial.stage]
	if not point then
		async(function()
			awaitQuery(
				"INSERT INTO licenses (account_id, license_type) VALUES (?, 'B')",
				account.id
			)
			account.licenses.B = true
			trackAchievementProgress(player, "license", 1)
			savePlayerAccount(player)
			sendPlayerProfile(player)
			notifyPlayer(player, "Egzamin zdany. Otrzymujesz prawo jazdy kategorii B.", "success")
		end)

		for _, marker in ipairs(trial.markers) do
			if isElement(marker) then
				destroyElement(marker)
			end
		end
		if isElement(trial.vehicle) then
			destroyElement(trial.vehicle)
		end
		activeTrials[player] = nil
		return
	end

	local markerStyle = RPG_CONFIG.presentation.markers.licenseCheckpoint
	local marker = createMarker(
		point[1], point[2], point[3] - 1,
		"checkpoint", markerStyle.radius,
		markerStyle.color[1], markerStyle.color[2], markerStyle.color[3], markerStyle.alpha
	)
	trial.markers[#trial.markers + 1] = marker
	setElementDimension(marker, getElementDimension(player))
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if hit ~= player or not matchingDimension or activeTrials[player] ~= trial then
			return
		end
		if getPedOccupiedVehicle(player) ~= trial.vehicle then
			return
		end

		local vx, vy, vz = getElementVelocity(trial.vehicle)
		local speed = math.sqrt(vx * vx + vy * vy + vz * vz) * RPG_CONFIG.gameplay.vehicle.speedConversion
		if getElementHealth(trial.vehicle) < config.minimumVehicleHealth or speed > config.maximumSpeed then
			for _, trialMarker in ipairs(trial.markers) do
				if isElement(trialMarker) then
					destroyElement(trialMarker)
				end
			end
			if isElement(trial.vehicle) then
				destroyElement(trial.vehicle)
			end
			activeTrials[player] = nil
			accountForfeitTrial(player)
			return
		end

		destroyElement(marker)
		trial.stage = trial.stage + 1
		createTrialMarker(player, trial, account)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action)
	if action ~= "license" then
		return
	end

	local account = getAccountForPlayer(player)
	local config = RPG_CONFIG.drivingLicense
	if not checkRateLimit(player, "license", RPG_CONFIG.gameplay.cooldownsMs.license) then
		return
	end
	local school = { config.school.x, config.school.y, config.school.z }
	if account.licenses.B then
		notifyPlayer(player, "Masz już prawo jazdy kategorii B.")
		return
	end
	if distanceFromPoint(player, school) > config.interactionDistance then
		notifyPlayer(player, "Podejdź do ośrodka egzaminacyjnego.", "error")
		return
	end
	if account.moneyCents < config.fee * 100 then
		notifyPlayer(player, "Egzamin kosztuje 500,00 zł.", "error")
		return
	end

	account.moneyCents = account.moneyCents - config.fee * 100
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	local offset = config.schoolVehicleOffset
	local vehicle = createVehicle(
		config.model,
		config.school.x + offset[1],
		config.school.y + offset[2],
		config.school.z + offset[3],
		0, 0, config.schoolVehicleRotation
	)
	if not vehicle then
		account.moneyCents = account.moneyCents + config.fee * 100
		setPlayerMoney(player, math.floor(account.moneyCents / 100))
		return
	end

	local trial = { vehicle = vehicle, stage = 1, markers = {} }
	activeTrials[player] = trial
	warpPedIntoVehicle(player, vehicle)
	createTrialMarker(player, trial, account)
	savePlayerAccount(player)
	triggerClientEvent(
		player,
		"rpg:moneyUpdated",
		resourceRoot,
		account.moneyCents,
		-config.fee * 100,
		"egzamin"
	)
	notifyPlayer(player, "Egzamin rozpoczęty. Przejedź przez wszystkie punkty.")
end)

function accountForfeitTrial(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	local refund = math.floor(
		RPG_CONFIG.drivingLicense.fee * RPG_CONFIG.drivingLicense.refundPercentOnFailure
	)
	account.moneyCents = account.moneyCents + refund
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	savePlayerAccount(player)
	triggerClientEvent(
		player,
		"rpg:moneyUpdated",
		resourceRoot,
		account.moneyCents,
		refund,
		"zwrot połowy opłaty"
	)
	notifyPlayer(player, "Egzamin niezaliczony. Zwrócono połowę opłaty.", "error")
end

function cleanPlayerLicenseTrial(player)
	local trial = activeTrials[player]
	if not trial then
		return
	end
	for _, marker in ipairs(trial.markers) do
		if isElement(marker) then
			destroyElement(marker)
		end
	end
	if isElement(trial.vehicle) then
		destroyElement(trial.vehicle)
	end
	activeTrials[player] = nil
end
