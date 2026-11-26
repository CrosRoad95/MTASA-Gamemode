local function plainPlayerName(player)
	return (getPlayerName(player) or "Gracz"):gsub("#%x%x%x%x%x%x", "")
end

local function sendLocalRoleplayMessage(player, action, message)
	local settings = RPG_CONFIG.roleplay
	local playerX, playerY, playerZ = getElementPosition(player)
	local playerInterior = getElementInterior(player)
	local playerDimension = getElementDimension(player)
	local radius = math.max(0, tonumber(settings.localRadius) or 0)
	local name = plainPlayerName(player)
	local text
	local color

	if action == "say" then
		text = ("[IC] %s: %s"):format(name, message)
		color = settings.sayColor
	elseif action == "me" then
		text = ("* %s %s"):format(name, message)
		color = settings.meColor
	elseif action == "do" then
		text = ("* %s (( %s ))"):format(message, name)
		color = settings.doColor
	elseif action == "try" then
		local successChance = math.floor(math.max(0, math.min(100, tonumber(settings.trySuccessChancePercent) or 0)))
		local succeeded = math.random(100) <= successChance
		text = ("* %s %s (%s)"):format(
			name,
			message,
			succeeded and "powiodło się" or "nie powiodło się"
		)
		color = succeeded and settings.trySuccessColor or settings.tryFailureColor
	else
		return false
	end

	local nearbyPlayers = getElementsWithinRange(playerX, playerY, playerZ, radius,
		"player", playerInterior, playerDimension)
	for _, target in ipairs(nearbyPlayers or {}) do
		local targetX, targetY, targetZ = getElementPosition(target)
		if getDistanceBetweenPoints3D(playerX, playerY, playerZ, targetX, targetY, targetZ) <= radius then
			outputChatBox(text, target, color[1], color[2], color[3], false)
		end
	end
	return true
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action ~= "roleplayInteraction" or not isElement(player) or not isPlayerLoggedIn(player) then
		return
	end

	local settings = RPG_CONFIG.roleplay
	if not settings.enabled then
		return
	end
	local interaction, message = tostring(value or ""):match("^([%a]+)|(.+)$")
	message = message and message:gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	local messageLength = message and utf8.len(message) or 0
	if
		(interaction ~= "say" and interaction ~= "me" and interaction ~= "do" and interaction ~= "try")
		or not messageLength
		or messageLength < 1
		or messageLength > settings.messageMaxLength
	then
		notifyPlayer(player, RPG_CONFIG.roleplay.messages.invalidText, "error")
		return
	end
	if not checkRateLimit(player, "roleplayInteraction", settings.cooldownMs) then
		return
	end

	sendLocalRoleplayMessage(player, interaction, message)
end)
