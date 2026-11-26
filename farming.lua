local farmRegions = {
	{ key = "blueberry_acres", name = "Blueberry Acres", center = { -132.98, -93.71, 2.11 } },
}
local farmCrops = {
	{ key = "wheat", name = "Pszenica", seed = "seed_wheat", item = "wheat", seedPrice = 18000, price = 8500, growth = 1800, yield = 5 },
	{ key = "corn", name = "Kukurydza", seed = "seed_corn", item = "corn", seedPrice = 24000, price = 12500, growth = 2700, yield = 6 },
	{ key = "tomato", name = "Pomidory", seed = "seed_tomato", item = "tomato", seedPrice = 31000, price = 19000, growth = 3600, yield = 7 },
	{ key = "potato", name = "Ziemniaki", seed = "seed_potato", item = "potato", seedPrice = 22000, price = 10500, growth = 2100, yield = 6 },
	{ key = "strawberry", name = "Truskawki", seed = "seed_strawberry", item = "strawberry", seedPrice = 36000, price = 22000, growth = 3000, yield = 8 },
	{ key = "pumpkin", name = "Dynia", seed = "seed_pumpkin", item = "pumpkin", seedPrice = 40000, price = 27000, growth = 4200, yield = 9 },
	{ key = "carrot", name = "Marchew", seed = "seed_carrot", item = "carrot", seedPrice = 14000, price = 9000, growth = 1800, yield = 5 },
	{ key = "onion", name = "Cebula", seed = "seed_onion", item = "onion", seedPrice = 17000, price = 11000, growth = 2400, yield = 6 },
	{ key = "grape", name = "Winogrona", seed = "seed_grape", item = "grape", seedPrice = 26000, price = 18500, growth = 3300, yield = 7 },
	{ key = "sunflower", name = "Slonecznik", seed = "seed_sunflower", item = "sunflower", seedPrice = 22000, price = 14500, growth = 2700, yield = 7 },
	{ key = "cotton", name = "Bawelna", seed = "seed_cotton", item = "cotton", seedPrice = 29000, price = 17500, growth = 3300, yield = 6 },
}
local farmBuildings = {
	{ key = "mill", name = "Młyn", price = 1250000, level = 1, slots = 2, upgrade = 450000 },
	{ key = "juice_press", name = "Prasa do soków", price = 2200000, level = 3, slots = 2, upgrade = 700000 },
	{ key = "bakery", name = "Piekarnia", price = 3500000, level = 5, slots = 2, upgrade = 1000000 },
}
farmBuildings[#farmBuildings + 1] = { key = "dairy", name = "Mleczarnia", price = 4200000, level = 7, slots = 2, upgrade = 1100000 }
farmBuildings[#farmBuildings + 1] = { key = "loom", name = "Tkalnia", price = 3800000, level = 9, slots = 2, upgrade = 950000 }
farmBuildings[#farmBuildings + 1] = { key = "composter", name = "Kompostownia", price = 1650000, level = 3, slots = 2, upgrade = 520000 }
farmBuildings[#farmBuildings + 1] = { key = "greenhouse", name = "Szklarnia", description = "Umozliwia sadzenie poza sezonem; ulepszenia zwiekszaja plon do 83%.", price = 2650000, level = 4, slots = 2, upgrade = 680000 }
local farmVehicleTypes = {
	tractor = { name = "Traktor", model = 531, price = 1500000, level = 1, description = "Premia 15% do zbioru przy polu; kazdy poziom dodaje 3 pp i ogranicza zuzycie." },
	combine = { name = "Kombajn", model = 532, price = 4500000, level = 8, description = "Premia 35% do zbioru przy polu; kazdy poziom dodaje 3,5 pp i ogranicza zuzycie." },
	farm_truck = { name = "Ciezarowka gospodarstwa", model = 414, price = 2800000, level = 5, description = "Kazdy poziom zwieksza wyplate dostaw o 2,5% i ogranicza zuzycie." },
}
local farmVehicleOrder = { "tractor", "combine", "farm_truck" }
local farmOrderDestinations = {
	{ key = "fort_carson", name = "24/7 Fort Carson", x = -181.00, y = 1034.83, z = 18.83, reward = 1.25 },
	{ key = "commerce", name = "24/7 Commerce", x = 1352.31, y = -1758.30, z = 12.51, reward = 1.40 },
	{ key = "idlewood", name = "24/7 Idlewood", x = 1833.54, y = -1843.38, z = 12.56, reward = 1.40 },
	{ key = "redsands_east", name = "24/7 Redsands East", x = 1937.25, y = 2307.17, z = 9.82, reward = 1.55 },
}
local farmRecipes = {
	{ key = "flour", name = "Mąka", building = "mill", input = "wheat", crop = "wheat", inputQty = 3, output = "farm_flour", outputQty = 2, seconds = 60, price = 19000, level = 1 },
	{ key = "cornmeal", name = "Mąka kukurydziana", building = "mill", input = "corn", crop = "corn", inputQty = 2, output = "farm_cornmeal", outputQty = 2, seconds = 75, price = 23000, level = 1 },
	{ key = "tomato_juice", name = "Sok pomidorowy", building = "juice_press", input = "tomato", crop = "tomato", inputQty = 3, output = "farm_tomato_juice", outputQty = 2, seconds = 120, price = 42000, level = 3 },
	{ key = "apple_juice", name = "Sok jablkowy", building = "juice_press", input = "farm_apple", inputQty = 4, output = "farm_apple_juice", outputQty = 2, seconds = 180, price = 48000, level = 3 },
	{ key = "orange_juice", name = "Sok pomaranczowy", building = "juice_press", input = "farm_orange", inputQty = 4, output = "farm_orange_juice", outputQty = 2, seconds = 210, price = 64000, level = 6 },
	{ key = "bread", name = "Chleb", building = "bakery", input = "farm_flour", inputQty = 2,
		ingredients = { { item = "farm_egg", quantity = 1 } }, output = "farm_bread", outputQty = 3, seconds = 150, price = 52000, level = 5 },
	{ key = "apple_pie", name = "Szarlotka", building = "bakery", input = "farm_apple", inputQty = 2,
		ingredients = { { item = "farm_flour", quantity = 1 }, { item = "farm_egg", quantity = 1 } },
		output = "farm_apple_pie", outputQty = 2, seconds = 240, price = 72000, level = 5 },
	{ key = "orange_jam", name = "Konfitura pomaranczowa", building = "bakery", input = "farm_orange", inputQty = 3, output = "farm_orange_jam", outputQty = 2, seconds = 270, price = 78000, level = 8 },
	{ key = "strawberry_juice", name = "Sok truskawkowy", building = "juice_press", input = "strawberry", crop = "strawberry", inputQty = 3, output = "farm_strawberry_juice", outputQty = 2, seconds = 150, price = 59000, level = 4 },
	{ key = "potato_crisps", name = "Chipsy ziemniaczane", building = "bakery", input = "potato", crop = "potato", inputQty = 4, output = "farm_potato_crisps", outputQty = 3, seconds = 180, price = 54000, level = 5 },
	{ key = "pumpkin_pie", name = "Ciasto dyniowe", building = "bakery", input = "pumpkin", crop = "pumpkin", inputQty = 1,
		ingredients = { { item = "farm_flour", quantity = 1 }, { item = "farm_egg", quantity = 1 } },
		output = "farm_pumpkin_pie", outputQty = 2, seconds = 240, price = 82000, level = 7 },
	{ key = "cheesecake", name = "Sernik", building = "bakery", input = "farm_cheese", inputQty = 1,
		ingredients = { { item = "farm_egg", quantity = 2 }, { item = "farm_flour", quantity = 1 } },
		output = "farm_cheesecake", outputQty = 2, seconds = 270, price = 85000, level = 7 },
	{ key = "chicken_feed", name = "Pasza dla drobiu", building = "mill", input = "corn", crop = "corn", inputQty = 2, output = "farm_chicken_feed", outputQty = 1, seconds = 90, price = 15000, level = 1 },
	{ key = "cow_feed", name = "Pasza dla bydla", building = "mill", input = "wheat", crop = "wheat", inputQty = 3, output = "farm_cow_feed", outputQty = 1, seconds = 110, price = 21000, level = 5 },
	{ key = "pig_feed", name = "Pasza dla swin", building = "mill", input = "corn", crop = "corn", inputQty = 1, output = "farm_pig_feed", outputQty = 1, seconds = 100, price = 15000, level = 7 },
	{ key = "goat_feed", name = "Pasza dla koz", building = "mill", input = "wheat", crop = "wheat", inputQty = 1, output = "farm_goat_feed", outputQty = 1, seconds = 100, price = 14000, level = 6 },
	{ key = "sheep_feed", name = "Pasza dla owiec", building = "mill", input = "corn", crop = "corn", inputQty = 1,
		ingredients = { { item = "wheat", crop = "wheat", quantity = 1 } }, output = "farm_sheep_feed", outputQty = 1, seconds = 120, price = 22000, level = 8 },
}
farmRecipes[#farmRecipes + 1] = { key = "cheese", name = "Ser", building = "dairy", input = "farm_milk", inputQty = 3,
	output = "farm_cheese", outputQty = 2, seconds = 240, price = 62000, level = 7 }
farmRecipes[#farmRecipes + 1] = { key = "butter", name = "Maslo", building = "dairy", input = "farm_milk", inputQty = 2,
	output = "farm_butter", outputQty = 2, seconds = 180, price = 54000, level = 7 }
farmRecipes[#farmRecipes + 1] = { key = "cake", name = "Ciasto z maslem", building = "bakery", input = "farm_flour", inputQty = 1,
	ingredients = { { item = "farm_egg", quantity = 1 }, { item = "farm_butter", quantity = 1 } },
	output = "farm_cake", outputQty = 2, seconds = 300, price = 96000, level = 9 }
farmRecipes[#farmRecipes + 1] = { key = "wool_cloth", name = "Tkanina welniana", building = "loom", input = "farm_wool", inputQty = 3,
	output = "farm_cloth", outputQty = 2, seconds = 300, price = 78000, level = 9 }
farmRecipes[#farmRecipes + 1] = { key = "wool_blanket", name = "Koc welniany", building = "loom", input = "farm_cloth", inputQty = 2,
	ingredients = { { item = "farm_wool", quantity = 2 } },
	output = "farm_blanket", outputQty = 1, seconds = 420, price = 115000, level = 11 }
farmRecipes[#farmRecipes + 1] = { key = "farm_compost", name = "Kompost", building = "composter", input = "farm_manure", inputQty = 3,
	output = "farm_compost", outputQty = 2, seconds = 180, price = 18000, level = 3 }
farmRecipes[#farmRecipes + 1] = { key = "organic_spray", name = "Oprysk biologiczny", building = "composter", input = "farm_compost", inputQty = 2,
	output = "farm_organic_spray", outputQty = 1, seconds = 240, price = 36000, level = 5 }
farmRecipes[#farmRecipes + 1] = { key = "grape_juice", name = "Sok winogronowy", building = "juice_press", input = "grape", crop = "grape", inputQty = 3,
	output = "farm_grape_juice", outputQty = 2, seconds = 180, price = 68000, level = 5 }
farmRecipes[#farmRecipes + 1] = { key = "carrot_cake", name = "Ciasto marchewkowe", building = "bakery", input = "carrot", crop = "carrot", inputQty = 3,
	ingredients = { { item = "farm_flour", quantity = 1 }, { item = "farm_egg", quantity = 1 } },
	output = "farm_carrot_cake", outputQty = 2, seconds = 240, price = 76000, level = 5 }
farmRecipes[#farmRecipes + 1] = { key = "onion_bread", name = "Chleb cebulowy", building = "bakery", input = "onion", crop = "onion", inputQty = 2,
	ingredients = { { item = "farm_flour", quantity = 1 } }, output = "farm_onion_bread", outputQty = 2, seconds = 210, price = 61000, level = 5 }
farmRecipes[#farmRecipes + 1] = { key = "rabbit_feed", name = "Pasza dla krolikow", building = "mill", input = "carrot", crop = "carrot", inputQty = 2,
	ingredients = { { item = "wheat", crop = "wheat", quantity = 1 } }, output = "farm_rabbit_feed", outputQty = 2, seconds = 150, price = 26000, level = 9 }
farmRecipes[#farmRecipes + 1] = { key = "rabbit_felt_hat", name = "Czapka filcowa", building = "loom", input = "farm_rabbit_fur", inputQty = 2,
	ingredients = { { item = "farm_cloth", quantity = 1 } }, output = "farm_felt_hat", outputQty = 1, seconds = 360, price = 145000, level = 12 }
farmRecipes[#farmRecipes + 1] = { key = "sunflower_oil", name = "Olej slonecznikowy", building = "juice_press", input = "sunflower", crop = "sunflower", inputQty = 3,
	output = "farm_sunflower_oil", outputQty = 2, seconds = 210, price = 64000, level = 5 }
farmRecipes[#farmRecipes + 1] = { key = "sunflower_bread", name = "Chleb slonecznikowy", building = "bakery", input = "farm_sunflower_oil", inputQty = 1,
	ingredients = { { item = "farm_flour", quantity = 2 } }, output = "farm_sunflower_bread", outputQty = 2, seconds = 240, price = 88000, level = 7 }
farmRecipes[#farmRecipes + 1] = { key = "cotton_cloth", name = "Tkanina bawelniana", building = "loom", input = "cotton", crop = "cotton", inputQty = 3,
	output = "farm_cotton_cloth", outputQty = 2, seconds = 330, price = 84000, level = 9 }
farmRecipes[#farmRecipes + 1] = { key = "cotton_blanket", name = "Koc bawelniany", building = "loom", input = "farm_cotton_cloth", inputQty = 2,
	ingredients = { { item = "farm_cloth", quantity = 1 } }, output = "farm_cotton_blanket", outputQty = 1, seconds = 480, price = 138000, level = 11 }
local farmAnimalBuildingKeys = { hen_house = true, cow_barn = true, sheep_pen = true, pig_sty = true, goat_barn = true, rabbit_hutch = true }
local function farmProductionSkill(buildingKey)
	if buildingKey == "loom" then return "farm_textiles" end
	if buildingKey == "orchard" then return "farm_orchards" end
	if buildingKey == "composter" then return "animal_husbandry" end
	if buildingKey == "greenhouse" then return "farming" end
	if farmAnimalBuildingKeys[buildingKey] then return "animal_husbandry" end
	return "food_processing"
end
local function farmMarketFeePercent(skillLevel)
	return math.max(3, 5 - math.floor(math.max(0, (tonumber(skillLevel) or 1) - 1) / 10) * 0.5)
end
local function farmMarketSkillLevelForAccount(accountId)
	local player = getOnlinePlayerByAccountId(accountId)
	if player then return getPlayerSkillLevel(player, "farm_market") end
	local rows = awaitReadQuery("SELECT level FROM account_skill_progress WHERE account_id=? AND skill_key='farm_market' LIMIT 1", accountId)
	return tonumber(rows and rows[1] and rows[1].level) or 1
end
local farmAnimalTypes = {
	chicken = { name = "Kura", building = "hen_house", feedItem = "farm_chicken_feed", feedQuantity = 1,
		productionSeconds = 600, productKey = "eggs", productName = "Jajka", productItem = "farm_egg", productPrice = 5200,
		purchasePrice = 12000, minimumLevel = 1, breeding = { feedItem = "farm_chicken_feed", feedQuantity = 2, cost = 9000, gestation = 900, maturity = 1800 } },
	cow = { name = "Krowa", building = "cow_barn", feedItem = "farm_cow_feed", feedQuantity = 1,
		productionSeconds = 900, productKey = "milk", productName = "Mleko", productItem = "farm_milk", productPrice = 11500,
		purchasePrice = 85000, minimumLevel = 5, breeding = { feedItem = "farm_cow_feed", feedQuantity = 2, cost = 42000, gestation = 5400, maturity = 7200 } },
	sheep = { name = "Owca", building = "sheep_pen", feedItem = "farm_sheep_feed", feedQuantity = 1,
		productionSeconds = 1500, productKey = "wool", productName = "Welna", productItem = "farm_wool", productPrice = 14500,
		purchasePrice = 65000, minimumLevel = 8, breeding = { feedItem = "farm_sheep_feed", feedQuantity = 2, cost = 28000, gestation = 3600, maturity = 5400 } },
	pig = { name = "Swinka", building = "pig_sty", feedItem = "farm_pig_feed", feedQuantity = 1,
		productionSeconds = 1200, productKey = "bacon", productName = "Boczek", productItem = "farm_bacon", productPrice = 25000,
		purchasePrice = 120000, minimumLevel = 7, breeding = { feedItem = "farm_pig_feed", feedQuantity = 2, cost = 48000, gestation = 2700, maturity = 3600 } },
	goat = { name = "Koza", building = "goat_barn", feedItem = "farm_goat_feed", feedQuantity = 1,
		productionSeconds = 900, productKey = "goat_milk", productName = "Mleko kozie", productItem = "farm_goat_milk", productPrice = 16000,
		purchasePrice = 70000, minimumLevel = 6, breeding = { feedItem = "farm_goat_feed", feedQuantity = 2, cost = 32000, gestation = 3600, maturity = 5400 } },
	rabbit = { name = "Krolik", building = "rabbit_hutch", feedItem = "farm_rabbit_feed", feedQuantity = 1,
		productionSeconds = 1800, productKey = "rabbit_fur", productName = "Futro krolika", productItem = "farm_rabbit_fur", productPrice = 21000,
		purchasePrice = 45000, minimumLevel = 9, cityProject = "city_crafts",
		breeding = { feedItem = "carrot", feedCrop = "carrot", feedQuantity = 3, cost = 12500, gestation = 2700, maturity = 900 } },
}
local farmLivestockBuildings = {
	hen_house = { name = "Kurnik", animal = "chicken", price = 950000, capacity = 4, minimumLevel = 1, upgradePrice = 300000 },
	cow_barn = { name = "Obora", animal = "cow", price = 2200000, capacity = 3, minimumLevel = 5, upgradePrice = 650000 },
	sheep_pen = { name = "Owczarnia", animal = "sheep", price = 1750000, capacity = 3, minimumLevel = 8, upgradePrice = 550000 },
	pig_sty = { name = "Chlew", animal = "pig", price = 3000000, capacity = 3, minimumLevel = 7, upgradePrice = 800000 },
	goat_barn = { name = "Koziarnia", animal = "goat", price = 2600000, capacity = 3, minimumLevel = 6, upgradePrice = 700000 },
	rabbit_hutch = { name = "Krolikarnia", animal = "rabbit", price = 1850000, capacity = 5, minimumLevel = 9, upgradePrice = 480000 },
}
local farmLivestockOrder = { "hen_house", "cow_barn", "sheep_pen", "goat_barn", "pig_sty", "rabbit_hutch" }
local farmTreeTypes = {
	apple = { name = "Jablon", saplingItem = "farm_sapling_apple", saplingPrice = 45000, minimumLevel = 3,
		fruitKey = "apples", fruitName = "Jablka", fruitItem = "farm_apple", fruitPrice = 9500,
		growthSeconds = 2400, regrowSeconds = 1200, harvestCycles = 3, yield = 6 },
	orange = { name = "Drzewo pomaranczowe", saplingItem = "farm_sapling_orange", saplingPrice = 80000, minimumLevel = 6,
		fruitKey = "oranges", fruitName = "Pomarancze", fruitItem = "farm_orange", fruitPrice = 13500,
		growthSeconds = 3000, regrowSeconds = 1500, harvestCycles = 3, yield = 7 },
}
local farmTreeOrder = { "apple", "orange" }
local farmSeasonalYields = {
	wheat = { spring = 100, summer = 115, autumn = 100, winter = 70 },
	corn = { spring = 90, summer = 115, autumn = 70, winter = 0 },
	tomato = { spring = 100, summer = 115, autumn = 80, winter = 0 },
	potato = { spring = 115, summer = 100, autumn = 110, winter = 0 },
	strawberry = { spring = 110, summer = 115, autumn = 70, winter = 0 },
	pumpkin = { spring = 0, summer = 90, autumn = 120, winter = 0 },
	carrot = { spring = 120, summer = 100, autumn = 90, winter = 40 },
	onion = { spring = 100, summer = 110, autumn = 120, winter = 40 },
	grape = { spring = 80, summer = 120, autumn = 110, winter = 0 },
	sunflower = { spring = 95, summer = 125, autumn = 100, winter = 0 },
	cotton = { spring = 105, summer = 115, autumn = 85, winter = 0 },
}
local farmPlots = {
	{ "blueberry_01", "Pole przy stodole", -161.2, -128.4, 3.1 },
	{ "blueberry_02", "Zachodnia parcela", -181.7, -106.2, 2.8 },
	{ "blueberry_03", "Południowa parcela", -159.5, -82.6, 2.4 },
	{ "blueberry_04", "Wschodnia parcela", -120.5, -118.9, 2.3 },
	{ "blueberry_05", "Pole przy drodze", -104.3, -89.8, 2.3 },
	{ "blueberry_06", "Północna parcela", -137.1, -56.4, 2.8 },
}
for index = 0, 17 do
	local column, row = index % 6, math.floor(index / 6)
	farmPlots[#farmPlots + 1] = {
		("blueberry_%02d"):format(index + 7), ("Parcela %02d"):format(index + 7),
		-215 + column * 18, -196 + row * 24, 3.0,
	}
end
local farmWeatherNames = { sunny = "Słonecznie", cloudy = "Pochmurno", rain = "Deszcz", storm = "Burza" }
local farmCropThreatNames = {
	aphids = { name = "Mszyce", risk = "Sloneczna, sucha pogoda" },
	fungus = { name = "Choroba grzybowa", risk = "Dlugie opady i burze" },
	weeds = { name = "Zachwaszczenie", risk = "Pochmurna, wilgotna pogoda" },
}
-- Additional leaseable acreage keeps farming viable when many players choose the same activity.
for index = 0, 99 do
	local column, row = index % 10, math.floor(index / 10)
	farmPlots[#farmPlots + 1] = {
		("blueberry_expansion_%03d"):format(index + 1), ("Nowa parcela %02d"):format(index + 1),
		-350 + column * 18, -390 + row * 18, 3.0,
	}
end
local farmBusy, farmMarkers, farmPlotBusy, farmVehicleElements, farmMarketPageByPlayer, farmWorkerPageByPlayer, farmAnimalMarketPageByPlayer = {}, {}, {}, {}, {}, {}, {}
local currentFarmSeason
local maximumLeasedPlotsPerAccount = math.max(1, math.floor(tonumber(RPG_CONFIG.farm and RPG_CONFIG.farm.maximumLeasedPlotsPerAccount) or 2))
local maximumPendingFarmWorkerApplications = math.max(1, math.floor(tonumber(RPG_CONFIG.farm and RPG_CONFIG.farm.maximumPendingWorkerApplications) or 5))

local function farmAsync(callback)
	async(callback)
end

local farmStorageFoodCrops = { tomato = "tomato", potato = "potato", strawberry = "strawberry", pumpkin = "pumpkin", carrot = "carrot", onion = "onion", grape = "grape", sunflower = "sunflower" }

function consumeProducedFood(player, itemName)
	local account = isElement(player) and getAccountForPlayer(player)
	local item = RPG_CONFIG.itemCatalog[tostring(itemName or "")]
	local effects = item and item.consumption
	if not account or type(effects) ~= "table" then return false end
	local hungerGain = math.max(0, math.min(100, math.floor(tonumber(effects.hunger) or 0)))
	local thirstGain = math.max(0, math.min(100, math.floor(tonumber(effects.thirst) or 0)))
	local needs = account.needs or {}
	if (tonumber(needs.hunger) or 0) >= RPG_CONFIG.survival.maximum and (tonumber(needs.thirst) or 0) >= RPG_CONFIG.survival.maximum then
		notifyPlayer(player, "Nie masz teraz glodu ani pragnienia.", "info")
		return false
	end
	if hungerGain == 0 and thirstGain == 0 then return false end
	local accountId, cropKey = tonumber(account.id), farmStorageFoodCrops[tostring(itemName)]
	async(function()
		local _, affected
		if cropKey then
			_, affected = awaitQuery([[UPDATE inventory_items i
				JOIN farm_storage s ON s.account_id=i.account_id AND s.crop_key=? AND s.region_key='blueberry_acres'
				SET i.amount=i.amount-1,s.quantity=s.quantity-1
				WHERE i.account_id=? AND i.item_name=? AND i.amount>0 AND s.quantity>0]], cropKey, accountId, itemName)
			if tonumber(affected or 0) >= 2 then
				awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity=0", accountId, cropKey)
				awaitQuery([[INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity)
					VALUES (?,'blueberry_acres',?,'consumed',1)]], accountId, cropKey)
			end
		else
			_, affected = awaitQuery("UPDATE inventory_items SET amount=amount-1 WHERE account_id=? AND item_name=? AND amount>0", accountId, itemName)
		end
		local requiredAffected = cropKey and 2 or 1
		if tonumber(affected or 0) < requiredAffected then
			if isElement(player) then notifyPlayer(player, "Nie masz juz tego produktu w ekwipunku i magazynie.", "error") end
			return
		end
		awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", accountId, itemName)
		account.inventory = account.inventory or {}
		local cachedRemaining = math.max(0, (tonumber(account.inventory[itemName]) or 1) - 1)
		account.inventory[itemName] = cachedRemaining > 0 and cachedRemaining or nil
		if isElement(player) and getAccountForPlayer(player) == account then
			if hungerGain > 0 then adjustPlayerNeed(player, "hunger", hungerGain) end
			if thirstGain > 0 then adjustPlayerNeed(player, "thirst", thirstGain) end
		end
		if isElement(player) and getAccountForPlayer(player) == account then
			trackAchievementProgress(player, "survival_item", 1)
			triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
			notifyPlayer(player, "Wykorzystano produkt farmy i uzupelniono potrzeby postaci.", "success")
		end
	end)
	return true
end

local function farmMoneyLabel(cents)
	cents = math.max(0, math.floor(tonumber(cents) or 0))
	return ("$%d.%02d"):format(math.floor(cents / 100), cents % 100)
end

-- Weather in Blueberry affects both field conditions and the risk premium paid
-- for moving farm goods. Keep this small and capped so a storm is a choice,
-- not an unlimited source of money.
local function farmDeliveryWeatherBonus(conditionKey, precipitation)
	precipitation = tonumber(precipitation) or 0
	if conditionKey == "storm" then return precipitation >= 85 and 0.10 or 0.08 end
	if conditionKey == "rain" then return precipitation >= 60 and 0.06 or 0.04 end
	if conditionKey == "cloudy" then return 0.02 end
	return 0
end

local function nearbyFarmPlot(player, plotId)
	local x, y, z = getElementPosition(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	for _, plot in pairs(farmMarkers) do
		if (not plotId or tonumber(plot.id) == tonumber(plotId)) and plot.interior == interior and plot.dimension == dimension
			and getDistanceBetweenPoints3D(x, y, z, plot.x, plot.y, plot.z) <= 7 then return plot end
	end
	return false
end

local function farmVehicleSlot(accountId, vehicleKey)
	return tostring(accountId) .. ":" .. tostring(vehicleKey)
end

function getFarmVehicleForPlayer(player, vehicle)
	if not isElement(player) or not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" then return false end
	local account = getAccountForPlayer(player)
	if not account then return false end
	for _, entry in pairs(farmVehicleElements) do
		if entry.element == vehicle and tonumber(entry.accountId) == tonumber(account.id) then return entry end
	end
	return false
end

function isFarmVehicleForPlayer(player, vehicle)
	return getFarmVehicleForPlayer(player, vehicle) ~= false
end

function getFarmVehicleFuelForPlayer(player, vehicle)
	if not getFarmVehicleForPlayer(player, vehicle) then return false end
	return math.max(0, math.min(RPG_CONFIG.fuel.capacity, tonumber(getElementData(vehicle, "farm:fuel")) or RPG_CONFIG.fuel.capacity))
end

local function getFarmVehicleAtPlot(accountId, vehicleKey, plot)
	local entry = farmVehicleElements[farmVehicleSlot(accountId, vehicleKey)]
	if not entry or not isElement(entry.element) or not plot then return false end
	if getElementInterior(entry.element) ~= plot.interior or getElementDimension(entry.element) ~= plot.dimension then return false end
	local x, y, z = getElementPosition(entry.element)
	return getDistanceBetweenPoints3D(x, y, z, plot.x, plot.y, plot.z) <= 40 and entry.element or false
end

local function savedFarmVehicleState(vehicle)
	local x, y, z = getElementPosition(vehicle)
	local rx, ry, rz = getElementRotation(vehicle)
	return toJSON({ position = { x, y, z }, rotation = { rx, ry, rz }, health = getElementHealth(vehicle),
		interior = getElementInterior(vehicle), dimension = getElementDimension(vehicle),
		fuel = math.max(0, math.min(RPG_CONFIG.fuel.capacity, tonumber(getElementData(vehicle, "farm:fuel")) or RPG_CONFIG.fuel.capacity)) })
end

local function findFarmVehicleEntry(vehicle)
	for slot, entry in pairs(farmVehicleElements) do
		if entry.element == vehicle then return slot, entry end
	end
	return false
end

local function canWorkFarmPlot(accountId, plotId)
	local rows = awaitReadQuery([[SELECT p.owner_account_id,
		(p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers w
			WHERE w.plot_id=p.id AND w.account_id=?)) AS can_work
		FROM farm_plots p WHERE p.id=? AND p.status='leased' LIMIT 1]], accountId, accountId, plotId)
	local row = rows and rows[1]
	return row and tonumber(row.can_work) == 1 or false, row and tonumber(row.owner_account_id) == tonumber(accountId) or false
end

local function recordFarmEvent(cropId, plotId, accountId, eventType, details)
	return awaitQuery("INSERT INTO farm_crop_events (crop_id,plot_id,account_id,event_type,details) VALUES (?,?,?,?,?)",
		cropId, plotId, accountId, eventType, tostring(details or ""))
end

local function seedFarmWorld()
	awaitQuery([[INSERT IGNORE INTO farm_storage_capacity (account_id)
		SELECT a.id FROM accounts a]])
	awaitQuery([[UPDATE farm_animal_breeding_orders SET status='cancelled',completed_at=NOW()
		WHERE status='pending']])
	awaitQuery([[UPDATE farm_animal_breeding_orders order_row JOIN farm_animals child
		ON child.birth_order_id=order_row.id
	SET order_row.status='completed',order_row.produced_animal_id=child.id,
		order_row.completed_at=COALESCE(order_row.completed_at,NOW())
	WHERE order_row.status='collecting']])
	awaitQuery([[UPDATE farm_animal_breeding_orders order_row LEFT JOIN farm_animals child
		ON child.birth_order_id=order_row.id
	SET order_row.status='ready' WHERE order_row.status='collecting' AND child.id IS NULL]])
	awaitQuery([[UPDATE farm_animals animal LEFT JOIN farm_animal_breeding_orders active
		ON active.status IN ('pending','gestating','ready','collecting')
		AND (active.parent_one_animal_id=animal.id OR active.parent_two_animal_id=animal.id)
	SET animal.status='hungry' WHERE animal.status='breeding' AND active.id IS NULL]])
	local seasons = {
		{ "spring", "Wiosna", 3, 5 }, { "summer", "Lato", 6, 8 },
		{ "autumn", "Jesień", 9, 11 }, { "winter", "Zima", 12, 2 },
	}
	for _, region in ipairs(farmRegions) do
		awaitQuery("INSERT IGNORE INTO farm_regions (region_key,name,center_x,center_y,center_z) VALUES (?,?,?,?,?)",
			region.key, region.name, region.center[1], region.center[2], region.center[3])
		awaitQuery([[INSERT IGNORE INTO farm_weather (region_key,condition_key,precipitation_percent,forecast_key)
			VALUES (?,'sunny',0,'cloudy')]], region.key)
	end
	local seasonSlots, seasonParams = {}, {}
	for _, season in ipairs(seasons) do
		seasonSlots[#seasonSlots + 1] = "(?,?,?,?)"
		for _, value in ipairs(season) do seasonParams[#seasonParams + 1] = value end
	end
	awaitQuery("INSERT IGNORE INTO farm_seasons (season_key,name,start_month,end_month) VALUES " .. table.concat(seasonSlots, ","), unpack(seasonParams))
	local ruleSlots, ruleParams, marketSlots, marketParams = {}, {}, {}, {}
	for _, crop in ipairs(farmCrops) do
		awaitQuery([[INSERT INTO farm_crop_catalog (crop_key,name,seed_item,harvest_item,seed_price_cents,base_price_cents,growth_seconds,base_yield)
			VALUES (?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),seed_item=VALUES(seed_item),harvest_item=VALUES(harvest_item),
			seed_price_cents=VALUES(seed_price_cents),base_price_cents=VALUES(base_price_cents),growth_seconds=VALUES(growth_seconds),base_yield=VALUES(base_yield),enabled=1]],
			crop.key, crop.name, crop.seed, crop.item, crop.seedPrice, crop.price, crop.growth, crop.yield)
		for _, region in ipairs(farmRegions) do
			for _, season in ipairs(seasons) do
				local seasonalYields = farmSeasonalYields[crop.key] or {}
				local yieldPercent = tonumber(seasonalYields[season[1]]) or 100
				ruleSlots[#ruleSlots + 1] = "(?,?,?,?,?)"
				for _, value in ipairs({ region.key, season[1], crop.key, yieldPercent, yieldPercent > 0 and 1 or 0 }) do
					ruleParams[#ruleParams + 1] = value
				end
			end
			marketSlots[#marketSlots + 1] = "(?,?,?)"
			marketParams[#marketParams + 1] = region.key
			marketParams[#marketParams + 1] = crop.key
			marketParams[#marketParams + 1] = crop.price
		end
	end
	for _, recipe in ipairs(farmRecipes) do
		awaitQuery([[INSERT INTO farm_products (product_key,name,building_key,output_item,input_item,input_crop_key,input_quantity,output_quantity,production_seconds,market_price_cents,minimum_level)
			VALUES (?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),building_key=VALUES(building_key),
			output_item=VALUES(output_item),input_item=VALUES(input_item),input_crop_key=VALUES(input_crop_key),
			input_quantity=VALUES(input_quantity),output_quantity=VALUES(output_quantity),production_seconds=VALUES(production_seconds),
			market_price_cents=VALUES(market_price_cents),minimum_level=VALUES(minimum_level),enabled=1]],
			recipe.key, recipe.name, recipe.building, recipe.output, recipe.input, recipe.crop, recipe.inputQty, recipe.outputQty, recipe.seconds, recipe.price, recipe.level)
		local ingredients = { { item = recipe.input, crop = recipe.crop, quantity = recipe.inputQty } }
		for _, ingredient in ipairs(recipe.ingredients or {}) do ingredients[#ingredients + 1] = ingredient end
		for sortOrder, ingredient in ipairs(ingredients) do
			awaitQuery([[INSERT INTO farm_product_ingredients (product_key,item_name,crop_key,quantity,sort_order) VALUES (?,?,?,?,?)
				ON DUPLICATE KEY UPDATE crop_key=VALUES(crop_key),quantity=VALUES(quantity),sort_order=VALUES(sort_order)]],
				recipe.key, ingredient.item, ingredient.crop, ingredient.quantity, sortOrder)
		end
	end
	awaitQuery([[INSERT IGNORE INTO farm_building_queue_ingredients (queue_id,item_name,crop_key,quantity)
		SELECT id,input_item,input_crop_key,input_quantity FROM farm_building_queues]])
	for animalKey, animal in pairs(farmAnimalTypes) do
		awaitQuery([[INSERT INTO farm_products (product_key,name,building_key,output_item,input_item,input_crop_key,input_quantity,output_quantity,production_seconds,market_price_cents,minimum_level)
			VALUES (?,?,?,?,?,NULL,?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),market_price_cents=VALUES(market_price_cents),enabled=1]],
			animal.productKey, animal.productName, animal.building, animal.productItem, animal.feedItem,
			animal.feedQuantity, 1, animal.productionSeconds, animal.productPrice, animal.minimumLevel)
	end
	for _, treeKey in ipairs(farmTreeOrder) do
		local tree = farmTreeTypes[treeKey]
		awaitQuery([[INSERT INTO farm_products (product_key,name,building_key,output_item,input_item,input_crop_key,input_quantity,output_quantity,production_seconds,market_price_cents,minimum_level)
			VALUES (?,?, 'orchard',?,?,NULL,1,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),market_price_cents=VALUES(market_price_cents),enabled=1]],
			tree.fruitKey, tree.fruitName, tree.fruitItem, tree.saplingItem, tree.yield, tree.growthSeconds, tree.fruitPrice, tree.minimumLevel)
	end
	awaitQuery([[INSERT IGNORE INTO farm_vehicle_fleet (account_id,vehicle_key,model,name)
		SELECT account_id,'tractor',531,name FROM farm_machinery WHERE machine_key='tractor']])
	if #ruleSlots > 0 then
		awaitQuery([[INSERT INTO farm_season_rules (region_key,season_key,crop_key,yield_percent,plantable) VALUES ]] .. table.concat(ruleSlots, ",") ..
			" ON DUPLICATE KEY UPDATE yield_percent=VALUES(yield_percent),plantable=VALUES(plantable)", unpack(ruleParams))
	end
	if #marketSlots > 0 then
		awaitQuery("INSERT IGNORE INTO farm_market_prices (region_key,crop_key,price_cents) VALUES " .. table.concat(marketSlots, ","), unpack(marketParams))
	end
	local plotSlots, plotParams = {}, {}
	for _, plot in ipairs(farmPlots) do
		plotSlots[#plotSlots + 1] = "(?,?,?,?,?,?,25000)"
		for _, value in ipairs({ "blueberry_acres", plot[1], plot[2], plot[3], plot[4], plot[5] }) do plotParams[#plotParams + 1] = value end
	end
	if #plotSlots > 0 then
		awaitQuery("INSERT IGNORE INTO farm_plots (region_key,plot_key,name,x,y,z,lease_price_cents) VALUES " .. table.concat(plotSlots, ","), unpack(plotParams))
	end
	awaitQuery([[INSERT IGNORE INTO farm_soil (plot_id,fertility,moisture)
		SELECT id,70,55 FROM farm_plots WHERE region_key='blueberry_acres']])
	local plotRows = awaitQuery("SELECT id,plot_key,x,y,z,owner_account_id FROM farm_plots WHERE region_key=? AND status<>'closed'", "blueberry_acres")
	for _, row in ipairs(plotRows or {}) do
		local id, x, y, z = tonumber(row.id), tonumber(row.x), tonumber(row.y), tonumber(row.z)
		if id and x and y and z and not farmMarkers[id] then
			local marker = createMarker(x, y, z - 0.85, "cylinder", 2.0, 113, 183, 91, 175)
			if marker then
				farmMarkers[id] = { id = id, key = row.plot_key, x = x, y = y, z = z, interior = 0, dimension = 0, element = marker }
				setElementData(marker, "farm:plotId", id, false)
				addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
					if matchingDimension and isElement(hit) and getElementType(hit) == "player" and getAccountForPlayer(hit)
						and getElementInterior(hit) == 0 and getElementDimension(hit) == 0 then
						triggerClientEvent(hit, "rpg:farmingPlotOpen", resourceRoot)
					end
				end)
			end
		end
	end
	local contractRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_contracts WHERE status='open' AND expires_at>NOW()")
	if tonumber(contractRows and contractRows[1] and contractRows[1].total or 0) < 3 then
		for index = 1, 3 do
			local crop = farmCrops[(index - 1) % #farmCrops + 1]
			awaitQuery([[INSERT INTO farm_contracts (region_key,crop_key,quantity,reward_cents,expires_at)
				SELECT 'blueberry_acres',m.crop_key,?,ROUND(m.price_cents*?*1.25),NOW()+INTERVAL 2 DAY
				FROM farm_market_prices m WHERE m.region_key='blueberry_acres' AND m.crop_key=?
				AND NOT EXISTS (SELECT 1 FROM farm_contracts WHERE region_key='blueberry_acres' AND crop_key=? AND status='open' AND expires_at>NOW())]],
				10 + index * 5, 10 + index * 5, crop.key, crop.key)
		end
	end
end

local function updateFarmWeather()
	local rows = awaitQuery("SELECT region_key,condition_key FROM farm_weather")
	local function rollWeather()
		local roll = math.random(100)
		if roll <= 45 then return "sunny" end
		if roll <= 75 then return "cloudy" end
		if roll <= 95 then return "rain" end
		return "storm"
	end
	for _, row in ipairs(rows or {}) do
		local condition = rollWeather()
		local forecast = rollWeather()
		local precipitation = condition == "storm" and math.random(75, 100) or condition == "rain" and math.random(35, 74) or 0
		awaitQuery("UPDATE farm_weather SET condition_key=?,precipitation_percent=?,forecast_key=?,forecast_at=NOW() WHERE region_key=?",
			condition, precipitation, forecast, row.region_key)
		local moistureChange = condition == "storm" and 22 or condition == "rain" and 13 or condition == "sunny" and -7 or -2
		awaitQuery([[UPDATE farm_soil s JOIN farm_plots p ON p.id=s.plot_id SET s.moisture=GREATEST(0,LEAST(100,s.moisture+?)),
			last_tended_at=IF(? > 0,NOW(),s.last_tended_at) WHERE p.region_key=?]], moistureChange, moistureChange, row.region_key)
		local season = currentFarmSeason()
		for _, crop in ipairs(farmCrops) do
			local drift = math.random(94, 106) / 100
			local weatherFactor = condition == "storm" and 0.94 or condition == "sunny" and 1.03 or 1
			local seasonFactor = season == "winter" and 1.08 or season == "summer" and 0.97 or 1
			awaitQuery([[UPDATE farm_market_prices m JOIN farm_crop_catalog c ON c.crop_key=m.crop_key
				SET m.price_cents=GREATEST(FLOOR(c.base_price_cents*0.70),LEAST(FLOOR(c.base_price_cents*1.50),
					ROUND(m.price_cents*?*0.85+c.base_price_cents*0.15)))
				WHERE m.region_key=? AND m.crop_key=?]], drift * weatherFactor * seasonFactor, row.region_key, crop.key)
			awaitQuery([[INSERT INTO farm_market_price_history (region_key,crop_key,price_cents,price_source)
				SELECT region_key,crop_key,price_cents,? FROM farm_market_prices WHERE region_key=? AND crop_key=?]],
				(condition == "sunny" or condition == "storm" or condition == "rain") and "weather" or "season", row.region_key, crop.key)
		end
	end
end

local function maintainFarmCropThreats()
	awaitQuery([[UPDATE farm_crop_threats threat JOIN farm_crops crop ON crop.id=threat.crop_id
		SET threat.status='resolved',threat.resolved_at=COALESCE(threat.resolved_at,NOW())
		WHERE threat.status='active' AND crop.status<>'growing']])
	awaitQuery([[UPDATE farm_crop_threats threat JOIN farm_crops crop ON crop.id=threat.crop_id
		SET threat.severity=LEAST(3,threat.severity+1),threat.last_escalated_at=NOW()
		WHERE threat.status='active' AND crop.status='growing' AND threat.severity<3
		AND threat.last_escalated_at<=NOW()-INTERVAL 20 MINUTE]])
	awaitQuery([[INSERT IGNORE INTO farm_crop_threats (crop_id,threat_key,severity)
		SELECT crop.id,
			CASE WHEN weather.condition_key IN ('rain','storm') THEN 'fungus'
				WHEN weather.condition_key='sunny' THEN 'aphids' ELSE 'weeds' END,1
		FROM farm_crops crop JOIN farm_plots plot ON plot.id=crop.plot_id
		LEFT JOIN farm_weather weather ON weather.region_key=plot.region_key
		WHERE crop.status='growing'
		AND RAND()<CASE COALESCE(weather.condition_key,'sunny')
			WHEN 'storm' THEN 0.012 WHEN 'rain' THEN 0.009 WHEN 'sunny' THEN 0.006 ELSE 0.004 END
		AND NOT EXISTS (SELECT 1 FROM farm_crop_threats existing
			WHERE existing.crop_id=crop.id)]])
end

local function applyFarmMarketSupply(regionKey, cropKey, quantity)
	quantity = math.max(0, tonumber(quantity) or 0)
	if quantity < 1 then return false end
	local priceFactor = math.max(0.92, 1 - math.min(0.08, quantity / 50000))
	local updated = awaitQuery([[UPDATE farm_market_prices m JOIN farm_crop_catalog c ON c.crop_key=m.crop_key
		SET m.price_cents=GREATEST(FLOOR(c.base_price_cents*0.70),ROUND(m.price_cents*?))
		WHERE m.region_key=? AND m.crop_key=?]], priceFactor, regionKey, cropKey)
	if updated == false then return false end
	local rows = awaitQuery("SELECT price_cents FROM farm_market_prices WHERE region_key=? AND crop_key=? LIMIT 1", regionKey, cropKey)
	local price = tonumber(rows and rows[1] and rows[1].price_cents)
	if not price then return false end
	awaitQuery("INSERT INTO farm_market_price_history (region_key,crop_key,price_cents,price_source) VALUES (?,?,?,'trade')",
		regionKey, cropKey, price)
	return price
end

local function farmMarketCropInputs(itemName)
	itemName = tostring(itemName or "")
	local crops = awaitQuery([[WITH RECURSIVE product_edges AS (
			SELECT product.output_item,product.input_item AS ingredient_item,product.input_crop_key AS crop_key,
				CAST(product.input_quantity AS DECIMAL(18,8))/GREATEST(product.output_quantity,1) AS quantity
			FROM farm_products product WHERE product.enabled=1
			UNION ALL
			SELECT product.output_item,ingredient.item_name,ingredient.crop_key,
				CAST(ingredient.quantity AS DECIMAL(18,8))/GREATEST(product.output_quantity,1)
			FROM farm_products product JOIN farm_product_ingredients ingredient ON ingredient.product_key=product.product_key
			WHERE product.enabled=1
		), demand_tree (item_name,crop_key,demand_quantity,depth,item_path) AS (
			SELECT CAST(? AS CHAR(32)),CAST(NULL AS CHAR(24)),CAST(1 AS DECIMAL(38,8)),0,
				CAST(CONCAT('|',?,'|') AS CHAR(512))
			UNION ALL
			SELECT edge.ingredient_item,edge.crop_key,tree.demand_quantity*edge.quantity,tree.depth+1,
				CONCAT(tree.item_path,edge.ingredient_item,'|')
			FROM demand_tree tree JOIN product_edges edge ON edge.output_item=tree.item_name
			WHERE tree.crop_key IS NULL AND tree.depth<6
				AND LOCATE(CONCAT('|',edge.ingredient_item,'|'),tree.item_path)=0
		)
		SELECT COALESCE(tree.crop_key,crop.crop_key) AS crop_key,SUM(tree.demand_quantity) AS input_quantity
		FROM demand_tree tree LEFT JOIN farm_crop_catalog crop ON crop.harvest_item=tree.item_name
		WHERE COALESCE(tree.crop_key,crop.crop_key) IS NOT NULL
		GROUP BY COALESCE(tree.crop_key,crop.crop_key)]], itemName, itemName)
	return crops
end

local function adjustFarmMarketPricesForItem(itemName, quantity, isDemand)
	quantity = math.max(1, math.floor(tonumber(quantity) or 0))
	local crops = farmMarketCropInputs(itemName)
	if not crops or not crops[1] then return false end
	local changed = false
	for _, input in ipairs(crops) do
		local cropKey = tostring(input.crop_key or "")
		local pressure = math.min(0.08, quantity * (tonumber(input.input_quantity) or 1) / 50000)
		local priceFactor = isDemand and 1 + pressure or 1 - pressure
		for _, region in ipairs(farmRegions) do
			local priceExpression = isDemand
				and "LEAST(FLOOR(catalog.base_price_cents*1.50),ROUND(market.price_cents*?))"
				or "GREATEST(FLOOR(catalog.base_price_cents*0.70),ROUND(market.price_cents*?))"
			local updated, affected = awaitQuery([[UPDATE farm_market_prices market
				JOIN farm_crop_catalog catalog ON catalog.crop_key=market.crop_key
				SET market.price_cents=]] .. priceExpression .. [[
				WHERE market.region_key=? AND market.crop_key=?]], priceFactor, region.key, cropKey)
			if updated == false then return false end
			if tonumber(affected or 0) > 0 then
				local rows = awaitQuery("SELECT price_cents FROM farm_market_prices WHERE region_key=? AND crop_key=? LIMIT 1", region.key, cropKey)
				local price = tonumber(rows and rows[1] and rows[1].price_cents)
				if price then
					awaitQuery("INSERT INTO farm_market_price_history (region_key,crop_key,price_cents,price_source) VALUES (?,?,?,'trade')",
						region.key, cropKey, price)
					changed = true
				end
			end
		end
	end
	return changed
end

function recordFarmMarketDemand(itemName, quantity)
	return adjustFarmMarketPricesForItem(itemName, quantity, true)
end

local function recordFarmMarketSupply(itemName, quantity)
	return adjustFarmMarketPricesForItem(itemName, quantity, false)
end

local function maintainFarmContracts()
	awaitQuery("UPDATE farm_contracts SET status='expired' WHERE status IN ('open','accepted') AND expires_at<=NOW()")
	for index, crop in ipairs(farmCrops) do
		local countRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_contracts WHERE region_key='blueberry_acres' AND status='open' AND expires_at>NOW()")
		if tonumber(countRows and countRows[1] and countRows[1].total or 0) >= 3 then break end
		local quantity = math.random(10, 20)
		awaitQuery([[INSERT INTO farm_contracts (region_key,crop_key,quantity,reward_cents,expires_at)
			SELECT 'blueberry_acres',m.crop_key,?,ROUND(m.price_cents*?*1.25),NOW()+INTERVAL 2 DAY
			FROM farm_market_prices m WHERE m.region_key='blueberry_acres' AND m.crop_key=?
			AND NOT EXISTS (SELECT 1 FROM farm_contracts WHERE region_key='blueberry_acres' AND crop_key=? AND status='open' AND expires_at>NOW())]],
			quantity, quantity, crop.key, crop.key)
	end
	awaitQuery("DELETE FROM farm_contracts WHERE status IN ('expired','cancelled') AND expires_at<NOW()-INTERVAL 60 DAY")
end

local function maintainFarmCooperativeOrders()
	awaitQuery("UPDATE farm_cooperative_orders SET status='expired' WHERE status='open' AND expires_at<=NOW()")
	local activeRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_cooperative_orders WHERE region_key='blueberry_acres' AND status='open' AND expires_at>NOW()")
	local active = tonumber(activeRows and activeRows[1] and activeRows[1].total) or 0
	local attempts = 0
	while active < 4 and attempts < #farmCrops do
		attempts = attempts + 1
		local crop = farmCrops[math.random(#farmCrops)]
		local target = math.random(60, 120) + math.min(1000, math.max(0, tonumber(getPlayerCount()) or 0) * 2)
		local inserted = awaitQuery([[INSERT INTO farm_cooperative_orders
			(region_key,crop_key,target_quantity,reward_cents,expires_at)
			SELECT 'blueberry_acres',m.crop_key,?,ROUND(m.price_cents*?*1.4),NOW()+INTERVAL 36 HOUR
			FROM farm_market_prices m WHERE m.region_key='blueberry_acres' AND m.crop_key=?
			AND NOT EXISTS (SELECT 1 FROM farm_cooperative_orders o WHERE o.region_key='blueberry_acres'
				AND o.crop_key=m.crop_key AND o.status='open' AND o.expires_at>NOW())]], target, target, crop.key)
		if inserted ~= false then
			local countRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_cooperative_orders WHERE region_key='blueberry_acres' AND status='open' AND expires_at>NOW()")
			active = tonumber(countRows and countRows[1] and countRows[1].total) or active
		end
	end
	awaitQuery("DELETE FROM farm_cooperative_orders WHERE status IN ('expired','cancelled') AND expires_at<NOW()-INTERVAL 60 DAY")
end

local function maintainFarmCooperativeProductOrders()
	awaitQuery([[UPDATE farm_cooperative_product_orders SET status='completed',completed_at=COALESCE(completed_at,NOW())
		WHERE status='open' AND delivered_quantity>=target_quantity]])
	awaitQuery("UPDATE farm_cooperative_product_orders SET status='expired' WHERE status='open' AND expires_at<=NOW()")
	local function activeCount()
		local rows = awaitQuery([[SELECT COUNT(*) AS total FROM farm_cooperative_product_orders
			WHERE region_key='blueberry_acres' AND status='open' AND expires_at>NOW()]])
		return tonumber(rows and rows[1] and rows[1].total) or 0
	end
	local products = awaitQuery("SELECT product_key,market_price_cents FROM farm_products WHERE enabled=1 ORDER BY product_key")
	local active = activeCount()
	local attempts = 0
	local maximumAttempts = math.min(#(products or {}), 40)
	while active < 4 and attempts < maximumAttempts do
		attempts = attempts + 1
		local product = products[math.random(#products)]
		local target = 8 + math.min(32, math.floor((tonumber(getPlayerCount()) or 0) / 20))
		local inserted = awaitQuery([[INSERT INTO farm_cooperative_product_orders
			(region_key,product_key,target_quantity,reward_cents,expires_at)
			SELECT 'blueberry_acres',p.product_key,?,ROUND(p.market_price_cents*?*1.55),NOW()+INTERVAL 48 HOUR
			FROM farm_products p WHERE p.product_key=? AND p.enabled=1
			AND NOT EXISTS (SELECT 1 FROM farm_cooperative_product_orders o
				WHERE o.region_key='blueberry_acres' AND o.product_key=p.product_key
				AND o.status='open' AND o.expires_at>NOW())]], target, target, product.product_key)
		if inserted ~= false then active = activeCount() end
	end
	awaitQuery("DELETE FROM farm_cooperative_product_orders WHERE status IN ('expired','cancelled') AND expires_at<NOW()-INTERVAL 60 DAY")
end

local function maintainFarmProductOrders()
	awaitQuery("UPDATE farm_product_orders SET status='expired' WHERE status IN ('open','accepted') AND expires_at<=NOW()")
	local orderProducts = {}
	for _, recipe in ipairs(farmRecipes) do orderProducts[#orderProducts + 1] = recipe end
	for _, animal in pairs(farmAnimalTypes) do orderProducts[#orderProducts + 1] = { key = animal.productKey } end
	for _, treeKey in ipairs(farmTreeOrder) do orderProducts[#orderProducts + 1] = { key = farmTreeTypes[treeKey].fruitKey } end
	for _, recipe in ipairs(orderProducts) do
		local counts = awaitQuery("SELECT COUNT(*) AS total FROM farm_product_orders WHERE region_key='blueberry_acres' AND product_key=? AND status='open' AND expires_at>NOW()", recipe.key)
		if tonumber(counts and counts[1] and counts[1].total or 0) < 2 then
			local quantity = math.random(4, 10)
			local destination = farmOrderDestinations[math.random(#farmOrderDestinations)]
			awaitQuery([[INSERT INTO farm_product_orders
				(region_key,product_key,quantity,reward_cents,destination_key,destination_name,destination_x,destination_y,destination_z,status,expires_at)
				SELECT 'blueberry_acres',product_key,?,ROUND(market_price_cents*?*?),?,?,?,?,?,'open',NOW()+INTERVAL 2 DAY
				FROM farm_products WHERE product_key=? AND enabled=1
				AND (SELECT COUNT(*) FROM farm_product_orders WHERE region_key='blueberry_acres' AND product_key=? AND status='open' AND expires_at>NOW())<2]],
				quantity, quantity, destination.reward, destination.key, destination.name, destination.x, destination.y, destination.z, recipe.key, recipe.key)
		end
	end
	awaitQuery("DELETE FROM farm_product_orders WHERE status IN ('expired','cancelled') AND expires_at<NOW()-INTERVAL 60 DAY")
end

local function expireFarmLeases()
	local dryCrops = awaitQuery([[SELECT c.id,c.plot_id,c.planted_by FROM farm_crops c
		JOIN farm_soil s ON s.plot_id=c.plot_id WHERE c.status='growing' AND s.moisture=0
		AND s.last_tended_at<NOW()-INTERVAL 4 HOUR LIMIT 100]])
	awaitQuery([[UPDATE farm_crops c JOIN farm_soil s ON s.plot_id=c.plot_id
		SET c.status='withered' WHERE c.status='growing' AND s.moisture=0
		AND s.last_tended_at<NOW()-INTERVAL 4 HOUR]])
	for _, crop in ipairs(dryCrops or {}) do
		recordFarmEvent(crop.id, crop.plot_id, crop.planted_by, "withered", "Crop died after prolonged dry soil")
	end
	awaitQuery([[UPDATE farm_leases l SET l.expires_at=NOW()+INTERVAL 1 DAY
		WHERE l.status='active' AND l.expires_at<=NOW() AND (
			EXISTS (SELECT 1 FROM farm_crops c WHERE c.plot_id=l.plot_id AND c.status='growing') OR
			EXISTS (SELECT 1 FROM farm_orchard_trees t WHERE t.plot_id=l.plot_id AND t.status<>'removed'))]])
	awaitQuery("UPDATE farm_leases SET status='expired' WHERE status='active' AND expires_at<=NOW()")
	awaitQuery([[UPDATE farm_plots p LEFT JOIN farm_leases l ON l.plot_id=p.id AND l.status='active'
		SET p.owner_account_id=NULL,p.status='available'
		WHERE p.status='leased' AND l.id IS NULL
		AND NOT EXISTS (SELECT 1 FROM farm_crops c WHERE c.plot_id=p.id AND c.status='growing')
		AND NOT EXISTS (SELECT 1 FROM farm_orchard_trees t WHERE t.plot_id=p.id AND t.status<>'removed')]])
	awaitQuery([[UPDATE farm_worker_postings post LEFT JOIN farm_plots plot ON plot.id=post.plot_id
		SET post.status='closed' WHERE post.status='open'
		AND (plot.id IS NULL OR plot.status<>'leased' OR plot.owner_account_id<>post.owner_account_id)]])
	awaitQuery([[UPDATE farm_worker_applications application JOIN farm_worker_postings post ON post.plot_id=application.plot_id
		SET application.status='declined',application.reviewed_at=NOW()
		WHERE application.status='pending' AND post.status='closed']])
	awaitQuery([[DELETE w FROM farm_plot_workers w JOIN farm_plots p ON p.id=w.plot_id
		WHERE p.owner_account_id IS NULL OR p.status<>'leased']])
	awaitQuery("DELETE FROM farm_market_price_history WHERE recorded_at<NOW()-INTERVAL 90 DAY")
	awaitQuery("DELETE FROM farm_crop_events WHERE created_at<NOW()-INTERVAL 180 DAY")
end

local advanceFarmProduction, advanceFarmAnimals, advanceFarmBreeding
currentFarmSeason = function()
	local rows = awaitQuery([[SELECT season_key FROM farm_seasons WHERE
		(start_month<=end_month AND MONTH(NOW()) BETWEEN start_month AND end_month) OR
		(start_month>end_month AND (MONTH(NOW())>=start_month OR MONTH(NOW())<=end_month)) LIMIT 1]])
	return rows and rows[1] and rows[1].season_key or "summer"
end

advanceFarmAnimals = function(accountId)
	awaitQuery([[UPDATE farm_animals a JOIN farm_livestock_buildings b ON b.id=a.building_id
		SET a.status='ready' WHERE b.account_id=? AND a.status='producing' AND a.ready_at<=NOW()]], accountId)
end

local function advanceFarmBreeding(accountId)
	awaitQuery([[UPDATE farm_animal_breeding_orders SET status='ready'
		WHERE account_id=? AND status='gestating' AND ready_at<=NOW()]], accountId)
end

local function advanceFarmOrchards()
	awaitQuery("UPDATE farm_orchard_trees SET status='ready' WHERE status IN ('growing','regrowing') AND ready_at<=NOW()")
end

local function sendFarmingData(player, requestedMarketPage, requestedWorkerPage, requestedAnimalMarketPage)
	local account = getAccountForPlayer(player)
	if not account then return end
	account.inventory = account.inventory or {}
	awaitQuery("INSERT IGNORE INTO farm_storage_capacity (account_id) VALUES (?)", account.id)
	advanceFarmProduction(account.id)
	advanceFarmAnimals(account.id)
	advanceFarmBreeding(account.id)
	advanceFarmOrchards()
	local marketPageSize = 20
	local marketCountRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_market_listings WHERE status='open' AND remaining_quantity>0")
	local marketTotal = tonumber(marketCountRows and marketCountRows[1] and marketCountRows[1].total) or 0
	local marketPageCount = math.max(1, math.ceil(marketTotal / marketPageSize))
	local marketPage = requestedMarketPage ~= nil and math.floor(tonumber(requestedMarketPage) or 0) or tonumber(farmMarketPageByPlayer[player]) or 0
	marketPage = math.max(0, math.min(marketPageCount - 1, marketPage))
	farmMarketPageByPlayer[player] = marketPage
	local farmWorkerPageSize = 12
	local workerCountRows = awaitReadQuery([[SELECT COUNT(*) AS total FROM farm_worker_postings post
		JOIN farm_plots plot ON plot.id=post.plot_id AND plot.status='leased' AND plot.owner_account_id=post.owner_account_id
		WHERE post.status='open']])
	local workerPostingTotal = tonumber(workerCountRows and workerCountRows[1] and workerCountRows[1].total) or 0
	local workerPostingPageCount = math.max(1, math.ceil(workerPostingTotal / farmWorkerPageSize))
	local workerPostingPage = requestedWorkerPage ~= nil and math.floor(tonumber(requestedWorkerPage) or 0)
		or tonumber(farmWorkerPageByPlayer[player]) or 0
	workerPostingPage = math.max(0, math.min(workerPostingPageCount - 1, workerPostingPage))
	farmWorkerPageByPlayer[player] = workerPostingPage
	local farmAnimalMarketPageSize = 20
	local farmAnimalMarketCountRows = awaitReadQuery("SELECT COUNT(*) AS total FROM farm_animal_market_listings WHERE status='open'")
	local farmAnimalMarketTotal = tonumber(farmAnimalMarketCountRows and farmAnimalMarketCountRows[1] and farmAnimalMarketCountRows[1].total) or 0
	local farmAnimalMarketPageCount = math.max(1, math.ceil(farmAnimalMarketTotal / farmAnimalMarketPageSize))
	local farmAnimalMarketPage = requestedAnimalMarketPage ~= nil and math.floor(tonumber(requestedAnimalMarketPage) or 0)
		or tonumber(farmAnimalMarketPageByPlayer[player]) or 0
	farmAnimalMarketPage = math.max(0, math.min(farmAnimalMarketPageCount - 1, farmAnimalMarketPage))
	farmAnimalMarketPageByPlayer[player] = farmAnimalMarketPage
	local season = currentFarmSeason()
	local results = awaitReadQueries({
		{ sql = [[SELECT p.id,p.plot_key,p.name,p.x,p.y,p.z,p.lease_price_cents,p.owner_account_id,p.status AS plot_status,
			EXISTS(SELECT 1 FROM farm_plot_workers mine WHERE mine.plot_id=p.id AND mine.account_id=? AND p.status='leased') AS is_worker,
			EXISTS(SELECT 1 FROM farm_worker_postings own_post WHERE own_post.plot_id=p.id
				AND own_post.owner_account_id=p.owner_account_id AND own_post.status='open') AS recruiting,
			(SELECT own_post.message FROM farm_worker_postings own_post WHERE own_post.plot_id=p.id
				AND own_post.owner_account_id=p.owner_account_id AND own_post.status='open' LIMIT 1) AS recruitment_message,
			owner.username AS owner_name,s.fertility,s.moisture,c.id AS crop_id,c.crop_key,c.status AS crop_status,
			ot.id AS orchard_tree_id,ot.tree_key,ot.status AS tree_status,ot.harvests_remaining,
			GREATEST(0,TIMESTAMPDIFF(SECOND,NOW(),ot.ready_at)) AS tree_remaining_seconds,
			c.expected_yield,c.seed_mastery_level,c.quality_percent,c.planted_at,cc.name AS crop_name,cc.growth_seconds,
			threat.id AS threat_id,threat.threat_key,threat.severity AS threat_severity,
			GREATEST(0,cc.growth_seconds*(1.35-s.moisture/200-s.fertility/700)) AS adjusted_growth_seconds,
			TIMESTAMPDIFF(SECOND,c.planted_at,NOW()) AS age_seconds,
			COALESCE(rule.yield_percent,0) AS season_yield_percent,COALESCE(greenhouse.level,0) AS greenhouse_level,
			rotation.last_crop_key,previous_crop.name AS last_crop_name,COALESCE(rotation.consecutive_crops,0) AS consecutive_crops
			FROM farm_plots p LEFT JOIN accounts owner ON owner.id=p.owner_account_id
			LEFT JOIN farm_soil s ON s.plot_id=p.id
			LEFT JOIN farm_production_buildings greenhouse ON greenhouse.account_id=p.owner_account_id AND greenhouse.building_key='greenhouse'
			LEFT JOIN farm_crop_rotation rotation ON rotation.plot_id=p.id
			LEFT JOIN farm_crop_catalog previous_crop ON previous_crop.crop_key=rotation.last_crop_key
			LEFT JOIN farm_crops c ON c.plot_id=p.id AND c.status='growing'
			LEFT JOIN farm_crop_threats threat ON threat.crop_id=c.id AND threat.status='active'
			LEFT JOIN farm_orchard_trees ot ON ot.plot_id=p.id AND ot.status<>'removed'
			LEFT JOIN farm_crop_catalog cc ON cc.crop_key=c.crop_key
			LEFT JOIN farm_season_rules rule ON rule.region_key=p.region_key AND rule.season_key=? AND rule.crop_key=c.crop_key
			WHERE p.region_key='blueberry_acres' ORDER BY p.id]], params = { account.id, season } },
		{ sql = [[SELECT c.crop_key,c.name,c.seed_item,c.harvest_item,c.seed_price_cents,c.base_price_cents,c.growth_seconds,c.base_yield,
			COALESCE(cm.experience,0) AS mastery_experience,COALESCE(cm.harvest_count,0) AS mastery_harvest_count,COALESCE(cm.quality_total,0) AS mastery_quality_total,
			COALESCE(s.quantity,0) AS seed_quantity,COALESCE(st.quantity,0) AS stored_quantity,COALESCE(inv.amount,0) AS inventory_quantity,COALESCE(m.price_cents,c.base_price_cents) AS market_price_cents,
			COALESCE(rule.yield_percent,100) AS season_yield_percent,COALESCE(rule.plantable,1) AS plantable
			FROM farm_crop_catalog c CROSS JOIN farm_regions r LEFT JOIN farm_seed_inventory s ON s.crop_key=c.crop_key AND s.account_id=?
			LEFT JOIN (SELECT crop_key,SUM(experience_awarded) AS experience,COUNT(*) AS harvest_count,
				SUM(quality_percent) AS quality_total FROM farm_crop_mastery WHERE account_id=? GROUP BY crop_key) cm ON cm.crop_key=c.crop_key
			LEFT JOIN farm_storage st ON st.crop_key=c.crop_key AND st.account_id=? AND st.region_key=r.region_key
			LEFT JOIN inventory_items inv ON inv.account_id=? AND inv.item_name=c.harvest_item
			LEFT JOIN farm_market_prices m ON m.crop_key=c.crop_key AND m.region_key=r.region_key
			LEFT JOIN farm_season_rules rule ON rule.crop_key=c.crop_key AND rule.region_key=r.region_key AND rule.season_key=?
			WHERE r.region_key='blueberry_acres' AND c.enabled=1 ORDER BY c.name]], params = { account.id, account.id, account.id, account.id, season } },
		{ sql = [[SELECT c.id,c.crop_key,c.quantity,c.reward_cents,c.expires_at,c.status,c.accepted_by,cc.name AS crop_name,cc.base_price_cents
			FROM farm_contracts c JOIN farm_crop_catalog cc ON cc.crop_key=c.crop_key
			WHERE c.region_key='blueberry_acres' AND c.expires_at>NOW()
			AND (c.status='open' OR (c.status='accepted' AND c.accepted_by=?)) ORDER BY c.reward_cents DESC LIMIT 10]], params = { account.id } },
		{ sql = "SELECT condition_key,precipitation_percent,forecast_key,forecast_at FROM farm_weather WHERE region_key='blueberry_acres' LIMIT 1" },
		{ sql = "SELECT machine_key,name,condition_percent,upgrade_level FROM farm_machinery WHERE account_id=? ORDER BY id", params = { account.id } },
		{ sql = [[SELECT w.plot_id,w.account_id,a.username FROM farm_plot_workers w
			JOIN farm_plots p ON p.id=w.plot_id JOIN accounts a ON a.id=w.account_id
			WHERE p.owner_account_id=? ORDER BY w.plot_id,w.created_at LIMIT 200]], params = { account.id } },
		{ sql = [[SELECT b.building_key,b.level,b.queue_slots,COUNT(q.id) AS active_jobs,
			MAX(COALESCE(m.mastery_level,0)) AS mastery_level,MAX(COALESCE(m.production_seconds,0)) AS mastery_seconds,MAX(COALESCE(m.completed_jobs,0)) AS completed_jobs
			FROM farm_production_buildings b
			LEFT JOIN farm_building_queues q ON q.account_id=b.account_id AND q.building_key=b.building_key AND q.status IN ('queued','processing')
			LEFT JOIN farm_building_mastery m ON m.account_id=b.account_id AND m.building_key=b.building_key
			WHERE b.account_id=? GROUP BY b.id]], params = { account.id } },
		{ sql = [[SELECT q.id,q.building_key,q.product_key,p.name,q.output_item,q.output_quantity,q.status,q.started_at,q.completes_at,
			GREATEST(0,TIMESTAMPDIFF(SECOND,NOW(),q.completes_at)) AS remaining_seconds
			FROM farm_building_queues q JOIN farm_products p ON p.product_key=q.product_key
			WHERE q.account_id=? AND q.status IN ('queued','processing','ready') ORDER BY q.id LIMIT 100]], params = { account.id } },
		{ sql = [[SELECT p.product_key,p.name,p.building_key,p.input_item,p.input_crop_key,p.input_quantity,p.output_item,p.output_quantity,
			p.production_seconds,p.market_price_cents,p.minimum_level,COALESCE(i.amount,0) AS inventory_amount
			FROM farm_products p LEFT JOIN inventory_items i ON i.account_id=? AND i.item_name=p.output_item
			WHERE p.enabled=1 ORDER BY p.building_key,p.minimum_level]], params = { account.id } },
		{ sql = [[SELECT f.vehicle_key,f.model,f.name,f.last_state,m.condition_percent FROM farm_vehicle_fleet f
			JOIN farm_machinery m ON m.account_id=f.account_id AND m.machine_key=f.vehicle_key
			WHERE f.account_id=? ORDER BY f.created_at,f.id]], params = { account.id } },
		{ sql = [[SELECT o.id,o.product_key,o.quantity,o.reward_cents,o.status,o.accepted_by,o.expires_at,
			o.destination_name,o.destination_x,o.destination_y,o.destination_z,p.name
			FROM farm_product_orders o JOIN farm_products p ON p.product_key=o.product_key
			WHERE o.region_key='blueberry_acres' AND o.expires_at>NOW()
			AND (o.status='open' OR (o.status='accepted' AND o.accepted_by=?))
			ORDER BY (o.status='accepted') DESC,o.reward_cents DESC LIMIT 20]], params = { account.id } },
		{ sql = [[SELECT b.id,b.building_key,b.level,b.capacity,COUNT(a.id) AS animal_count,
			(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=b.id AND active.status IN ('pending','gestating','ready','collecting')) AS reserved_animal_slots,
			SUM(CASE WHEN a.status='hungry' THEN 1 ELSE 0 END) AS hungry_count,
			SUM(CASE WHEN a.status='producing' THEN 1 ELSE 0 END) AS producing_count,
			SUM(CASE WHEN a.status='ready' THEN 1 ELSE 0 END) AS ready_count,
			SUM(CASE WHEN a.status='breeding' THEN 1 ELSE 0 END) AS breeding_count,
			MIN(CASE WHEN a.status='producing' THEN a.ready_at ELSE NULL END) AS next_ready_at,
			GREATEST(0,TIMESTAMPDIFF(SECOND,NOW(),MIN(CASE WHEN a.status='producing' THEN a.ready_at ELSE NULL END))) AS next_ready_seconds
			FROM farm_livestock_buildings b LEFT JOIN farm_animals a ON a.building_id=b.id
			WHERE b.account_id=? GROUP BY b.id]], params = { account.id } },
		{ sql = [[SELECT l.id,l.seller_account_id,seller.username AS seller_name,l.item_name,
			COALESCE(c.name,p.name,l.item_name) AS item_label,l.remaining_quantity,l.unit_price_cents,l.created_at
			FROM farm_market_listings l JOIN accounts seller ON seller.id=l.seller_account_id
			LEFT JOIN farm_crop_catalog c ON c.harvest_item=l.item_name AND c.enabled=1
			LEFT JOIN farm_products p ON p.output_item=l.item_name AND p.enabled=1
			WHERE l.status='open' AND l.remaining_quantity>0
			ORDER BY (l.seller_account_id=?) DESC,l.created_at DESC,l.id DESC LIMIT ? OFFSET ?]], params = { account.id, marketPageSize, marketPage * marketPageSize } },
		{ sql = [[SELECT i.product_key,i.item_name,i.crop_key,i.quantity,
			COALESCE(c.name,source.name,i.item_name) AS item_label
			FROM farm_product_ingredients i
			LEFT JOIN farm_crop_catalog c ON c.crop_key=i.crop_key
			LEFT JOIN farm_products source ON source.output_item=i.item_name AND source.enabled=1
			ORDER BY i.product_key,i.sort_order,i.id]] },
		{ sql = [[SELECT cap.capacity,cap.level,COALESCE(SUM(st.quantity),0) AS used
			FROM farm_storage_capacity cap LEFT JOIN farm_storage st ON st.account_id=cap.account_id AND st.region_key='blueberry_acres'
			WHERE cap.account_id=? GROUP BY cap.account_id]], params = { account.id } },
		{ sql = [[SELECT h.crop_key,MIN(h.price_cents) AS low_24h,MAX(h.price_cents) AS high_24h,
			(SELECT first_row.price_cents FROM farm_market_price_history first_row WHERE first_row.region_key=h.region_key AND first_row.crop_key=h.crop_key
				AND first_row.recorded_at>=NOW()-INTERVAL 24 HOUR ORDER BY first_row.recorded_at ASC,first_row.id ASC LIMIT 1) AS open_24h,
			(SELECT latest_row.price_cents FROM farm_market_price_history latest_row WHERE latest_row.region_key=h.region_key AND latest_row.crop_key=h.crop_key
				AND latest_row.recorded_at>=NOW()-INTERVAL 24 HOUR ORDER BY latest_row.recorded_at DESC,latest_row.id DESC LIMIT 1) AS latest_24h
			FROM farm_market_price_history h WHERE h.region_key='blueberry_acres' AND h.recorded_at>=NOW()-INTERVAL 24 HOUR
			GROUP BY h.crop_key,h.region_key]] },
		{ sql = [[SELECT post.plot_id,post.owner_account_id,post.message,plot.name AS plot_name,owner.username AS owner_name,
			(SELECT COUNT(*) FROM farm_plot_workers workers WHERE workers.plot_id=post.plot_id) AS worker_count,
			EXISTS(SELECT 1 FROM farm_plot_workers mine WHERE mine.plot_id=post.plot_id AND mine.account_id=?) AS is_worker,
			(SELECT mine_app.id FROM farm_worker_applications mine_app WHERE mine_app.plot_id=post.plot_id
				AND mine_app.applicant_account_id=? AND mine_app.status='pending'
				ORDER BY mine_app.id DESC LIMIT 1) AS application_id
			FROM farm_worker_postings post JOIN farm_plots plot ON plot.id=post.plot_id AND plot.status='leased' AND plot.owner_account_id=post.owner_account_id
			JOIN accounts owner ON owner.id=post.owner_account_id
			WHERE post.status='open' ORDER BY post.updated_at DESC,post.plot_id DESC LIMIT ? OFFSET ?]],
			params = { account.id, account.id, farmWorkerPageSize, workerPostingPage * farmWorkerPageSize } },
		{ sql = [[SELECT application.id,application.plot_id,application.message,application.created_at,
			applicant.username AS applicant_name,plot.name AS plot_name
			FROM farm_worker_applications application JOIN farm_plots plot ON plot.id=application.plot_id
			JOIN farm_worker_postings post ON post.plot_id=plot.id AND post.owner_account_id=plot.owner_account_id AND post.status='open'
			JOIN accounts applicant ON applicant.id=application.applicant_account_id
			WHERE application.owner_account_id=? AND plot.owner_account_id=? AND application.status='pending'
			ORDER BY application.created_at ASC,application.id ASC LIMIT 50]], params = { account.id, account.id } },
		{ sql = [[SELECT o.id,o.crop_key,cc.name AS crop_name,cc.harvest_item,o.target_quantity,o.delivered_quantity,o.reward_cents,o.expires_at,
			COALESCE(mine.quantity,0) AS mine_quantity,COALESCE(mine.reward_cents,0) AS mine_reward_cents,
			(SELECT COUNT(*) FROM farm_cooperative_contributions contributors WHERE contributors.order_id=o.id AND contributors.quantity>0) AS contributor_count,
			COALESCE(inv.amount,0) AS inventory_quantity,COALESCE(storage.quantity,0) AS storage_quantity
			FROM farm_cooperative_orders o JOIN farm_crop_catalog cc ON cc.crop_key=o.crop_key
			LEFT JOIN farm_cooperative_contributions mine ON mine.order_id=o.id AND mine.account_id=?
			LEFT JOIN inventory_items inv ON inv.account_id=? AND inv.item_name=cc.harvest_item
			LEFT JOIN farm_storage storage ON storage.account_id=? AND storage.region_key=o.region_key AND storage.crop_key=o.crop_key
			WHERE o.region_key='blueberry_acres' AND o.status='open' AND o.expires_at>NOW()
			ORDER BY (o.delivered_quantity*1.0/o.target_quantity) DESC,o.expires_at ASC,o.id LIMIT 12]], params = { account.id, account.id, account.id } },
		{ sql = [[SELECT building.building_key,order_row.id,order_row.status,order_row.feed_item_name,
			order_row.feed_crop_key,order_row.feed_quantity,order_row.cost_cents,
			GREATEST(0,TIMESTAMPDIFF(SECOND,NOW(),order_row.ready_at)) AS remaining_seconds
			FROM farm_animal_breeding_orders order_row
			JOIN farm_livestock_buildings building ON building.id=order_row.building_id
			WHERE order_row.account_id=? AND order_row.status IN ('pending','gestating','ready','collecting') ORDER BY order_row.id DESC LIMIT 12]], params = { account.id } },
		{ sql = [[SELECT building.building_key,animal.id,animal.animal_key,animal.sex,animal.status,
			GREATEST(0,TIMESTAMPDIFF(HOUR,animal.created_at,NOW())) AS age_hours,
			GREATEST(0,TIMESTAMPDIFF(SECOND,animal.created_at,NOW())) AS age_seconds,
			EXISTS(SELECT 1 FROM farm_animal_breeding_orders active WHERE active.status IN ('pending','gestating','ready','collecting')
				AND (active.parent_one_animal_id=animal.id OR active.parent_two_animal_id=animal.id)) AS breeding_locked
			FROM farm_animals animal JOIN farm_livestock_buildings building ON building.id=animal.building_id
			WHERE building.account_id=? ORDER BY building.building_key,animal.created_at,animal.id LIMIT 120]], params = { account.id } },
		{ sql = [[SELECT listing.id,listing.seller_account_id,seller.username AS seller_name,listing.animal_key,listing.animal_sex,listing.asking_price_cents,listing.created_at,
			EXISTS(SELECT 1 FROM farm_livestock_buildings buyer
				WHERE buyer.account_id=? AND buyer.building_key=CASE listing.animal_key
					WHEN 'chicken' THEN 'hen_house' WHEN 'cow' THEN 'cow_barn' WHEN 'sheep' THEN 'sheep_pen'
					WHEN 'pig' THEN 'pig_sty' WHEN 'goat' THEN 'goat_barn' WHEN 'rabbit' THEN 'rabbit_hutch' ELSE '' END
				AND buyer.capacity>(SELECT COUNT(*) FROM farm_animals owned WHERE owned.building_id=buyer.id)+
					(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=buyer.id AND active.status IN ('pending','gestating','ready','collecting'))
			) AS can_buy
			FROM farm_animal_market_listings listing JOIN accounts seller ON seller.id=listing.seller_account_id
			WHERE listing.status='open' ORDER BY listing.created_at DESC,listing.id DESC LIMIT ? OFFSET ?]],
			params = { account.id, farmAnimalMarketPageSize, farmAnimalMarketPage * farmAnimalMarketPageSize } },
		{ sql = [[SELECT o.id,o.product_key,p.name AS product_name,p.output_item,p.building_key,
			o.target_quantity,o.delivered_quantity,o.reward_cents,o.expires_at,
			COALESCE(mine.quantity,0) AS mine_quantity,COALESCE(mine.reward_cents,0) AS mine_reward_cents,
			(SELECT COUNT(*) FROM farm_cooperative_product_contributions contributors
				WHERE contributors.order_id=o.id AND contributors.quantity>0) AS contributor_count,
			COALESCE(inv.amount,0) AS inventory_quantity
			FROM farm_cooperative_product_orders o JOIN farm_products p ON p.product_key=o.product_key
			LEFT JOIN farm_cooperative_product_contributions mine ON mine.order_id=o.id AND mine.account_id=?
			LEFT JOIN inventory_items inv ON inv.account_id=? AND inv.item_name=p.output_item
			WHERE o.region_key='blueberry_acres' AND o.status='open' AND o.expires_at>NOW() AND p.enabled=1
			ORDER BY (o.delivered_quantity*1.0/o.target_quantity) DESC,o.expires_at ASC,o.id LIMIT 12]],
			params = { account.id, account.id } },
	})
	if results == false then
		log("Farm panel read batch failed for account " .. tostring(account.id), 2)
		if isElement(player) then triggerClientEvent(player, "rpg:farmingData", resourceRoot, { plots = {}, crops = {}, contracts = {}, machines = {} }) end
		return
	end
	local plotResult, cropResult, contractResult, weatherResult, machineResult, workerResult = results[1] and results[1].rows or {}, results[2] and results[2].rows or {}, results[3] and results[3].rows or {}, results[4] and results[4].rows or {}, results[5] and results[5].rows or {}, results[6] and results[6].rows or {}
	local weather = weatherResult[1] or {}
	local buildingResult, queueResult, productResult, fleetResult, productOrderResult, livestockResult, marketResult = results[7] and results[7].rows or {}, results[8] and results[8].rows or {}, results[9] and results[9].rows or {}, results[10] and results[10].rows or {}, results[11] and results[11].rows or {}, results[12] and results[12].rows or {}, results[13] and results[13].rows or {}
	local ingredientResult = results[14] and results[14].rows or {}
	local storageStateRows = results[15] and results[15].rows or {}
	local marketHistoryResult = results[16] and results[16].rows or {}
	local workerPostingResult = results[17] and results[17].rows or {}
	local workerApplicationResult = results[18] and results[18].rows or {}
	local cooperativeProductResult = results[23] and results[23].rows or {}
	local plots, crops, contracts, machines, buildings, productionQueue, products, productOrders, livestock, marketListings = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
	local workerPostings, workerApplications = {}, {}
	local cooperativeOrders, cooperativeProductOrders = {}, {}
	local ownedPlotCount = 0
	local marketHistoryByCrop = {}
	for _, row in ipairs(marketHistoryResult) do marketHistoryByCrop[row.crop_key] = row end
	local recipeIngredientsByProduct = {}
	for _, row in ipairs(ingredientResult) do
		local key = tostring(row.product_key)
		recipeIngredientsByProduct[key] = recipeIngredientsByProduct[key] or {}
		recipeIngredientsByProduct[key][#recipeIngredientsByProduct[key] + 1] = {
			itemName = row.item_name, cropKey = row.crop_key, quantity = tonumber(row.quantity) or 0, label = row.item_label or row.item_name }
	end
	local workersByPlot = {}
	for _, row in ipairs(workerResult) do
		local plotId = tonumber(row.plot_id)
		workersByPlot[plotId] = workersByPlot[plotId] or {}
		workersByPlot[plotId][#workersByPlot[plotId] + 1] = { id = tonumber(row.account_id), name = row.username }
	end
	for _, row in ipairs(plotResult) do
		local owner = tonumber(row.owner_account_id)
		if owner == tonumber(account.id) and row.plot_status == "leased" then ownedPlotCount = ownedPlotCount + 1 end
		local growth = tonumber(row.adjusted_growth_seconds) or tonumber(row.growth_seconds) or 0
		local age = tonumber(row.age_seconds) or 0
		plots[#plots + 1] = {
			id = tonumber(row.id), key = row.plot_key, name = row.name, x = tonumber(row.x), y = tonumber(row.y), z = tonumber(row.z),
			leasePriceCents = tonumber(row.lease_price_cents) or 0, ownerId = owner, ownerName = row.owner_name,
			isMine = owner == tonumber(account.id), isWorker = tonumber(row.is_worker) == 1,
			recruiting = tonumber(row.recruiting) == 1,
			recruitmentMessage = row.recruitment_message,
			greenhouseLevel = tonumber(row.greenhouse_level) or 0,
			lastCropKey = row.last_crop_key, lastCropName = row.last_crop_name,
			consecutiveCrops = tonumber(row.consecutive_crops) or 0,
			fertility = tonumber(row.fertility) or 0, moisture = tonumber(row.moisture) or 0,
			workers = workersByPlot[tonumber(row.id)] or {},
			tree = row.orchard_tree_id and farmTreeTypes[row.tree_key] and { key = row.tree_key, name = farmTreeTypes[row.tree_key].name,
				fruitName = farmTreeTypes[row.tree_key].fruitName, status = row.tree_status, harvestsRemaining = tonumber(row.harvests_remaining) or 0,
				remainingSeconds = tonumber(row.tree_remaining_seconds) or 0 } or false,
			crop = row.crop_id and { id = tonumber(row.crop_id), key = row.crop_key, name = row.crop_name, ageSeconds = age,
				growthSeconds = growth, remainingSeconds = math.max(0, growth - age), expectedYield = tonumber(row.expected_yield) or 0,
				qualityPercent = tonumber(row.quality_percent) or 50, seedMasteryLevel = tonumber(row.seed_mastery_level) or 1,
				threat = row.threat_id and { key = row.threat_key, name = farmCropThreatNames[row.threat_key] and farmCropThreatNames[row.threat_key].name or row.threat_key,
					risk = farmCropThreatNames[row.threat_key] and farmCropThreatNames[row.threat_key].risk or "",
					severity = tonumber(row.threat_severity) or 1, yieldPenaltyPercent = (tonumber(row.threat_severity) or 1) * 6 } or false,
				ready = age >= growth } or false,
		}
	end
	for _, row in ipairs(workerPostingResult) do
		workerPostings[#workerPostings + 1] = {
			plotId = tonumber(row.plot_id), ownerId = tonumber(row.owner_account_id), ownerName = row.owner_name,
			plotName = row.plot_name, message = row.message, workerCount = tonumber(row.worker_count) or 0,
			isWorker = tonumber(row.is_worker) == 1, applicationId = tonumber(row.application_id),
			hasApplication = tonumber(row.application_id) ~= nil,
			isMine = tonumber(row.owner_account_id) == tonumber(account.id),
		}
	end
	for _, row in ipairs(workerApplicationResult) do
		workerApplications[#workerApplications + 1] = {
			id = tonumber(row.id), plotId = tonumber(row.plot_id), plotName = row.plot_name,
			applicantName = row.applicant_name, message = row.message, createdAt = row.created_at,
		}
	end
	local treeTypes = {}
	for _, key in ipairs(farmTreeOrder) do
		local definition = farmTreeTypes[key]
		treeTypes[#treeTypes + 1] = { key = key, name = definition.name, fruitName = definition.fruitName,
			saplingItem = definition.saplingItem, saplingPriceCents = definition.saplingPrice, minimumLevel = definition.minimumLevel,
			saplingQuantity = tonumber(account.inventory[definition.saplingItem]) or 0, growthSeconds = definition.growthSeconds,
			regrowSeconds = definition.regrowSeconds, harvestCycles = definition.harvestCycles, yield = definition.yield }
	end
	for _, row in ipairs(cropResult) do
		local history = marketHistoryByCrop[row.crop_key]
		local marketPrice = tonumber(row.market_price_cents) or 0
		local dayOpen = tonumber(history and history.open_24h) or marketPrice
		local dayLatest = tonumber(history and history.latest_24h) or marketPrice
		crops[#crops + 1] = {
		key = row.crop_key, name = row.name, seedItem = row.seed_item, harvestItem = row.harvest_item, seedPriceCents = tonumber(row.seed_price_cents) or 0,
		basePriceCents = tonumber(row.base_price_cents) or 0, marketPriceCents = marketPrice,
		marketLow24hCents = tonumber(history and history.low_24h) or marketPrice, marketHigh24hCents = tonumber(history and history.high_24h) or marketPrice,
		marketChange24hPercent = dayOpen > 0 and math.floor((dayLatest - dayOpen) * 100 / dayOpen + 0.5) or 0,
		growthSeconds = tonumber(row.growth_seconds) or 0, baseYield = tonumber(row.base_yield) or 0,
		masteryExperience = tonumber(row.mastery_experience) or 0,
		masteryLevel = math.min(20, math.floor((tonumber(row.mastery_experience) or 0) / 250) + 1),
		masteryHarvestCount = tonumber(row.mastery_harvest_count) or 0,
		masteryAverageQuality = (tonumber(row.mastery_harvest_count) or 0) > 0
			and math.floor((tonumber(row.mastery_quality_total) or 0) / tonumber(row.mastery_harvest_count)) or 0,
		seedQuantity = tonumber(row.seed_quantity) or 0, storedQuantity = tonumber(row.stored_quantity) or 0,
		inventoryQuantity = tonumber(row.inventory_quantity) or 0,
		seasonYieldPercent = tonumber(row.season_yield_percent) or 0, plantable = tonumber(row.plantable) == 1,
	} end
	for _, row in ipairs(contractResult) do contracts[#contracts + 1] = {
		id = tonumber(row.id), cropKey = row.crop_key, cropName = row.crop_name, quantity = tonumber(row.quantity) or 0,
		rewardCents = tonumber(row.reward_cents) or 0, expiresAt = row.expires_at,
		status = row.status, isMine = tonumber(row.accepted_by) == tonumber(account.id),
	} end
	local ownedMachines, fleetByKey = {}, {}
	for _, row in ipairs(machineResult) do ownedMachines[row.machine_key] = row end
	for _, row in ipairs(fleetResult) do fleetByKey[row.vehicle_key] = row end
	for _, key in ipairs(farmVehicleOrder) do
		local definition = farmVehicleTypes[key]
		local row = ownedMachines[key]
		local fleet = fleetByKey[key]
		local entry = farmVehicleElements[farmVehicleSlot(account.id, key)]
		local savedState = fleet and fleet.last_state and fromJSON(fleet.last_state) or {}
		local fuel = entry and isElement(entry.element) and tonumber(getElementData(entry.element, "farm:fuel"))
			or tonumber(savedState and savedState.fuel) or RPG_CONFIG.fuel.capacity
		machines[#machines + 1] = { key = key, name = definition.name, description = definition.description,
			model = definition.model, priceCents = definition.price, minimumLevel = definition.level, owned = row ~= nil and fleet ~= nil,
			condition = tonumber(row and row.condition_percent) or 0,
			upgradeLevel = tonumber(row and row.upgrade_level) or 1,
			maximumUpgradeLevel = 5,
			upgradeSkillLevel = getPlayerSkillLevel(player, key == "farm_truck" and "farm_logistics" or "farming"),
			upgradePriceCents = row and math.floor(definition.price * (0.18 + (tonumber(row.upgrade_level) or 1) * 0.06)) or 0,
			fuelLiters = fuel, fuelCapacity = RPG_CONFIG.fuel.capacity,
			spawned = entry ~= nil and isElement(entry.element) or false }
	end
	for _, definition in ipairs(farmBuildings) do
		local owned
		for _, row in ipairs(buildingResult) do if row.building_key == definition.key then owned = row break end end
		buildings[#buildings + 1] = { key = definition.key, name = definition.name, priceCents = definition.price, minimumLevel = definition.level,
			description = definition.description or "",
			upgradePriceCents = definition.upgrade * math.max(1, (tonumber(owned and owned.queue_slots) or definition.slots) - 1),
			owned = owned ~= nil, level = tonumber(owned and owned.level) or 0, slots = tonumber(owned and owned.queue_slots) or definition.slots,
			activeJobs = tonumber(owned and owned.active_jobs) or 0, masteryLevel = tonumber(owned and owned.mastery_level) or 0,
			skillLevel = getPlayerSkillLevel(player, farmProductionSkill(definition.key)),
			masterySeconds = tonumber(owned and owned.mastery_seconds) or 0, completedJobs = tonumber(owned and owned.completed_jobs) or 0 }
	end
	for _, row in ipairs(queueResult) do productionQueue[#productionQueue + 1] = { id = tonumber(row.id), buildingKey = row.building_key,
		productKey = row.product_key, name = row.name, outputItem = row.output_item, outputQuantity = tonumber(row.output_quantity) or 0,
		status = row.status, remainingSeconds = tonumber(row.remaining_seconds) or 0 } end
	for _, row in ipairs(productResult) do products[#products + 1] = { key = row.product_key, name = row.name, buildingKey = row.building_key,
		inputItem = row.input_item, inputCropKey = row.input_crop_key, inputQuantity = tonumber(row.input_quantity) or 0,
		outputItem = row.output_item, outputQuantity = tonumber(row.output_quantity) or 0, productionSeconds = tonumber(row.production_seconds) or 0,
		skillLevel = getPlayerSkillLevel(player, farmProductionSkill(row.building_key)),
		rewardMultiplier = getPlayerSkillRewardMultiplier(player, farmProductionSkill(row.building_key)),
		ingredients = recipeIngredientsByProduct[tostring(row.product_key)] or {},
		marketPriceCents = tonumber(row.market_price_cents) or 0, minimumLevel = tonumber(row.minimum_level) or 1, inventoryAmount = tonumber(row.inventory_amount) or 0 } end
	local deliveryWeatherBonus = farmDeliveryWeatherBonus(weather.condition_key, weather.precipitation_percent)
	for _, row in ipairs(productOrderResult) do productOrders[#productOrders + 1] = { id = tonumber(row.id), productKey = row.product_key,
		name = row.name, quantity = tonumber(row.quantity) or 0, rewardCents = tonumber(row.reward_cents) or 0,
		status = row.status, isMine = tonumber(row.accepted_by) == tonumber(account.id), expiresAt = row.expires_at,
		destination = row.destination_name, x = tonumber(row.destination_x), y = tonumber(row.destination_y), z = tonumber(row.destination_z),
		weatherBonusPercent = math.floor(deliveryWeatherBonus * 100 + 0.5) } end
	local cooperativeResult = results[19] and results[19].rows or {}
	for _, row in ipairs(cooperativeResult) do
		cooperativeOrders[#cooperativeOrders + 1] = { id = tonumber(row.id), cropKey = row.crop_key, cropName = row.crop_name,
			itemName = row.harvest_item, target = tonumber(row.target_quantity) or 0, delivered = tonumber(row.delivered_quantity) or 0,
			rewardCents = tonumber(row.reward_cents) or 0, expiresAt = row.expires_at,
			contributorCount = tonumber(row.contributor_count) or 0,
			mineQuantity = tonumber(row.mine_quantity) or 0, mineRewardCents = tonumber(row.mine_reward_cents) or 0,
			available = math.min(tonumber(row.inventory_quantity) or 0, tonumber(row.storage_quantity) or 0) }
	end
	for _, row in ipairs(cooperativeProductResult) do
		cooperativeProductOrders[#cooperativeProductOrders + 1] = { id = tonumber(row.id), productKey = row.product_key,
			productName = row.product_name, itemName = row.output_item, buildingKey = row.building_key,
			target = tonumber(row.target_quantity) or 0, delivered = tonumber(row.delivered_quantity) or 0,
			rewardCents = tonumber(row.reward_cents) or 0, expiresAt = row.expires_at,
			contributorCount = tonumber(row.contributor_count) or 0,
			mineQuantity = tonumber(row.mine_quantity) or 0, mineRewardCents = tonumber(row.mine_reward_cents) or 0,
			available = tonumber(row.inventory_quantity) or 0 }
	end
	local breedingByBuilding = {}
	for _, row in ipairs(results[20] and results[20].rows or {}) do
		breedingByBuilding[tostring(row.building_key)] = { status = tostring(row.status), orderId = tonumber(row.id),
			feedItem = tostring(row.feed_item_name), feedCrop = row.feed_crop_key ~= "" and tostring(row.feed_crop_key) or false,
			feedQuantity = tonumber(row.feed_quantity) or 0, costCents = tonumber(row.cost_cents) or 0,
			remainingSeconds = tonumber(row.remaining_seconds) or 0 }
	end
	local farmAnimalResult = results[21] and results[21].rows or {}
	local farmAnimalsByBuilding = {}
	for _, row in ipairs(farmAnimalResult) do
		local key = tostring(row.building_key)
		farmAnimalsByBuilding[key] = farmAnimalsByBuilding[key] or {}
		local animalType = farmAnimalTypes[tostring(row.animal_key)]
		farmAnimalsByBuilding[key][#farmAnimalsByBuilding[key] + 1] = {
			id = tonumber(row.id), key = tostring(row.animal_key), name = animalType and animalType.name or tostring(row.animal_key),
			status = tostring(row.status), sex = tostring(row.sex), ageHours = tonumber(row.age_hours) or 0,
			ageSeconds = tonumber(row.age_seconds) or 0, breedingLocked = tonumber(row.breeding_locked) == 1,
			refundCents = animalType and math.floor((tonumber(animalType.purchasePrice) or 0) * 0.4) or 0,
			marketMinCents = animalType and math.floor((tonumber(animalType.purchasePrice) or 0) * 0.5) or 0,
			marketMaxCents = animalType and math.floor((tonumber(animalType.purchasePrice) or 0) * 5) or 0,
			marketSuggestedCents = animalType and math.floor((tonumber(animalType.purchasePrice) or 0) * 1.2) or 0,
			breedingEligible = animalType and animalType.breeding ~= nil and tostring(row.status) == "hungry"
				and not (tonumber(row.breeding_locked) == 1) and (tonumber(row.age_seconds) or 0) >= animalType.breeding.maturity or false,
		}
	end
	local farmAnimalMarketListings = {}
	for _, row in ipairs(results[22] and results[22].rows or {}) do
		local animalType = farmAnimalTypes[tostring(row.animal_key)]
		farmAnimalMarketListings[#farmAnimalMarketListings + 1] = { id = tonumber(row.id),
			sellerAccountId = tonumber(row.seller_account_id), sellerName = row.seller_name,
			animalKey = tostring(row.animal_key), animalSex = tostring(row.animal_sex), animalName = animalType and animalType.name or tostring(row.animal_key),
			priceCents = tonumber(row.asking_price_cents) or 0, canBuy = tonumber(row.can_buy) == 1,
			isMine = tonumber(row.seller_account_id) == tonumber(account.id) }
	end
	local function animalBreedingPayload(buildingKey, animal)
		local parameters = animal and animal.breeding
		if not parameters then return nil end
		local active = breedingByBuilding[buildingKey]
		return { status = active and active.status or "idle", orderId = active and active.orderId or nil,
			feedItem = parameters.feedItem, feedCrop = parameters.feedCrop or false,
			feedQuantity = parameters.feedQuantity, costCents = parameters.cost,
			gestationSeconds = parameters.gestation, maturitySeconds = parameters.maturity,
			remainingSeconds = active and active.remainingSeconds or 0 }
	end
	for _, row in ipairs(livestockResult) do
		local definition = farmLivestockBuildings[row.building_key]
		local animal = definition and farmAnimalTypes[definition.animal]
		if definition and animal then livestock[#livestock + 1] = { id = tonumber(row.id), key = row.building_key, name = definition.name,
			animalKey = definition.animal, animalName = animal.name, feedItem = animal.feedItem, feedCrop = animal.feedCrop,
			feedQuantity = animal.feedQuantity, productName = animal.productName, productionSeconds = animal.productionSeconds,
			priceCents = definition.price, upgradePriceCents = definition.upgradePrice * math.max(1, (tonumber(row.level) or 1)),
			minimumLevel = definition.minimumLevel, level = tonumber(row.level) or 1, capacity = tonumber(row.capacity) or definition.capacity,
			animalCount = tonumber(row.animal_count) or 0, hungryCount = tonumber(row.hungry_count) or 0,
			producingCount = tonumber(row.producing_count) or 0, readyCount = tonumber(row.ready_count) or 0,
			breedingCount = tonumber(row.breeding_count) or 0,
			reservedAnimalSlots = tonumber(row.reserved_animal_slots) or 0, animals = farmAnimalsByBuilding[row.building_key] or {},
		nextReadySeconds = tonumber(row.next_ready_seconds) or 0,
				breeding = animalBreedingPayload(row.building_key, animal), owned = true } end
	end
	for _, row in ipairs(marketResult) do marketListings[#marketListings + 1] = { id = tonumber(row.id), sellerId = tonumber(row.seller_account_id),
		sellerName = row.seller_name, itemName = row.item_name, itemLabel = row.item_label, quantity = tonumber(row.remaining_quantity) or 0,
		unitPriceCents = tonumber(row.unit_price_cents) or 0, isMine = tonumber(row.seller_account_id) == tonumber(account.id) } end
	for _, key in ipairs(farmLivestockOrder) do
		local found = false
		for _, building in ipairs(livestock) do if building.key == key then found = true break end end
		if not found then local definition = farmLivestockBuildings[key]; local animal = farmAnimalTypes[definition.animal]
			livestock[#livestock + 1] = { key = key, name = definition.name, animalKey = definition.animal, animalName = animal.name,
				feedItem = animal.feedItem, feedCrop = animal.feedCrop, feedQuantity = animal.feedQuantity, productName = animal.productName,
				productionSeconds = animal.productionSeconds, priceCents = definition.price, upgradePriceCents = definition.upgradePrice,
				minimumLevel = definition.minimumLevel, capacity = definition.capacity, reservedAnimalSlots = 0, animals = {},
				breeding = animalBreedingPayload(key, animal), owned = false }
		end
	end
	local storageState = storageStateRows[1] or { capacity = 600, level = 1, used = 0 }
	triggerClientEvent(player, "rpg:farmingData", resourceRoot, {
		region = "Blueberry Acres", season = season, plots = plots, crops = crops, treeTypes = treeTypes, contracts = contracts, machines = machines,
		buildings = buildings, productionQueue = productionQueue, products = products, productOrders = productOrders,
		workerPostings = workerPostings, workerApplications = workerApplications,
		workerPostingPage = workerPostingPage, workerPostingPageCount = workerPostingPageCount, workerPostingTotal = workerPostingTotal,
		cooperativeOrders = cooperativeOrders,
		cooperativeProductOrders = cooperativeProductOrders,
		cooperativeContributionLimit = 250 + math.max(0, getPlayerSkillLevel(player, "farm_cooperation") - 1) * 25,
		livestock = livestock, marketListings = marketListings, marketPage = marketPage, marketPageCount = marketPageCount, marketTotal = marketTotal,
		animalMarketListings = farmAnimalMarketListings, animalMarketPage = farmAnimalMarketPage,
		animalMarketPageCount = farmAnimalMarketPageCount, animalMarketTotal = farmAnimalMarketTotal,
		storage = { capacity = tonumber(storageState.capacity) or 600, level = tonumber(storageState.level) or 1, used = tonumber(storageState.used) or 0 },
		cropRewardMultiplier = getPlayerSkillRewardMultiplier(player, "farming"),
		cooperationSkillLevel = getPlayerSkillLevel(player, "farm_cooperation"),
		logisticsRewardMultiplier = getPlayerSkillRewardMultiplier(player, "farm_logistics"),
		marketFeePercent = farmMarketFeePercent(getPlayerSkillLevel(player, "farm_market")),
		playerLevel = tonumber(account.level) or 1,
		ownedPlotCount = ownedPlotCount, maximumLeasedPlotsPerAccount = maximumLeasedPlotsPerAccount,
		farmhandPay = tonumber(RPG_CONFIG.jobs.farmhand.pay) or 420,
		farmhandTasks = tonumber(RPG_CONFIG.jobs.farmhand.tasksPerShift) or 5,
		cropTreatmentSupplies = tonumber(account.inventory.farm_organic_spray) or 0,
		weather = farmWeatherNames[weather.condition_key] or "Nieznana", precipitation = tonumber(weather.precipitation_percent) or 0,
		forecast = farmWeatherNames[weather.forecast_key] or "Nieznana",
	})
end

local function leaseFarmPlot(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdź do wybranej działki.", "error") return end
	local ownedRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_plots WHERE owner_account_id=? AND status='leased'", account.id)
	local ownedCount = tonumber(ownedRows and ownedRows[1] and ownedRows[1].total) or 0
	if ownedCount >= maximumLeasedPlotsPerAccount then
		notifyPlayer(player, ("Mozesz dzierzawic maksymalnie %d dzialki naraz. Zwolnij jedna, aby przejac kolejna."):format(maximumLeasedPlotsPerAccount), "error")
		return
	end
	local plotRows = awaitQuery("SELECT id,lease_price_cents FROM farm_plots WHERE id=? AND status='available' AND owner_account_id IS NULL LIMIT 1", plot.id)
	local row = plotRows and plotRows[1]
	if not row then notifyPlayer(player, "Ta działka nie jest już wolna.", "error") return end
	local price = tonumber(row.lease_price_cents) or 25000
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_plots p ON p.id=? AND p.status='available' AND p.owner_account_id IS NULL
		SET a.money=a.money-?,p.owner_account_id=a.id,p.status='leased' WHERE a.id=? AND a.money>=?]],
		plot.id, moneyToDatabase(price), account.id, moneyToDatabase(price))
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotówki albo ktoś przejął działkę.", "error") return end
	local inserted, _, leaseId = awaitQuery([[INSERT INTO farm_leases (plot_id,account_id,weekly_price_cents,expires_at)
		VALUES (?,?,?,NOW()+INTERVAL 7 DAY)]], plot.id, account.id, price, plot.id)
	if inserted == false or not tonumber(leaseId) then
		awaitQuery("UPDATE farm_plots SET owner_account_id=NULL,status='available' WHERE id=? AND owner_account_id=?", plot.id, account.id)
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(price), account.id)
		notifyPlayer(player, "Nie udało się zapisać dzierżawy. Opłata została zwrócona.", "error") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "dzierżawa działki")
	notifyPlayer(player, "Działka jest Twoja przez 7 dni. Rozpocznij od zakupu nasion.", "success")
end

local function manageFarmWorker(player, account, data, remove)
	local plot = nearbyFarmPlot(player, data.plotId)
	local username = tostring(data.username or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if not plot or #username < RPG_CONFIG.account.minUsername or #username > RPG_CONFIG.account.maxUsername
		or not username:match(RPG_CONFIG.account.usernamePattern) then
		notifyPlayer(player, "PodejdĹş do swojej dziaĹ‚ki i wpisz poprawny login gracza.", "error") return
	end
	local owned = awaitQuery("SELECT id FROM farm_plots WHERE id=? AND owner_account_id=? AND status='leased' LIMIT 1", plot.id, account.id)
	if not owned or not owned[1] then notifyPlayer(player, "Tylko dzierĹĽawca moĹĽe zarzÄ…dzaÄ‡ ekipÄ… dziaĹ‚ki.", "error") return end
	if remove then
		local _, affected = awaitQuery([[DELETE w FROM farm_plot_workers w JOIN accounts a ON a.id=w.account_id
			WHERE w.plot_id=? AND w.granted_by=? AND a.username=?]], plot.id, account.id, username)
		if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Nie znaleziono pracownika tej dziaĹ‚ki.", "error") return end
		notifyPlayer(player, "Gracz utraciĹ‚ dostÄ™p do wspĂłlnej dziaĹ‚ki.", "success")
	else
		local _, affected = awaitQuery([[INSERT IGNORE INTO farm_plot_workers (plot_id,account_id,granted_by)
			SELECT p.id,target.id,p.owner_account_id FROM farm_plots p JOIN accounts target ON target.username=?
			WHERE p.id=? AND p.owner_account_id=? AND p.status='leased' AND target.id<>p.owner_account_id
			AND (SELECT COUNT(*) FROM farm_plot_workers existing WHERE existing.plot_id=p.id)<5]], username, plot.id, account.id)
		if tonumber(affected or 0) ~= 1 then
			local countRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_plot_workers WHERE plot_id=?", plot.id)
			if tonumber(countRows and countRows[1] and countRows[1].total or 0) >= 5 then
				notifyPlayer(player, "Na jednej dziaĹ‚ce moĹĽe pracowaÄ‡ maksymalnie 5 zaproszonych osĂłb.", "error")
			else
				notifyPlayer(player, "Nie znaleziono gracza albo jest juĹĽ przypisany do tej dziaĹ‚ki.", "error")
			end
			return
		end
		notifyPlayer(player, "Gracz otrzymaĹ‚ dostÄ™p do wspĂłlnej dziaĹ‚ki.", "success")
	end
	local worker = awaitQuery("SELECT id FROM accounts WHERE username=? LIMIT 1", username)
	local workerPlayer = worker and worker[1] and getOnlinePlayerByAccountId(worker[1].id)
	if workerPlayer then
		notifyPlayer(workerPlayer, remove and "DzierĹĽawca odebraĹ‚ Ci dostÄ™p do farmy." or "DzierĹĽawca zaprosiĹ‚ CiÄ™ do wspĂłlnej pracy na farmie.", remove and "info" or "success")
		sendFarmingData(workerPlayer)
	end
end


local function setFarmWorkerRecruitment(player, account, data)
	local plot = nearbyFarmPlot(player, data.plotId)
	if not plot then notifyPlayer(player, "Podejdz do swojej dzialki, aby zarzadzac naborem.", "error") return end
	local owned = awaitQuery("SELECT id FROM farm_plots WHERE id=? AND owner_account_id=? AND status='leased' LIMIT 1", plot.id, account.id)
	if not owned or not owned[1] then notifyPlayer(player, "Tylko dzierzawca moze publikowac nabor do ekipy.", "error") return end
	local open = data.open == true or data.open == 1 or data.open == "1"
	if open then
		local message = tostring(data.message or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if #message < 10 or #message > 240 or message:find("[%c<>]") then
			notifyPlayer(player, "Opis naboru musi miec od 10 do 240 znakow.", "error") return
		end
		local workerCount = awaitQuery("SELECT COUNT(*) AS total FROM farm_plot_workers WHERE plot_id=?", plot.id)
		if tonumber(workerCount and workerCount[1] and workerCount[1].total or 0) >= 5 then
			notifyPlayer(player, "Ekipa tej dzialki ma juz komplet 5 pracownikow.", "error") return
		end
		local result = awaitQuery([[INSERT INTO farm_worker_postings (plot_id,owner_account_id,message,status)
			VALUES (?,?,?,'open') ON DUPLICATE KEY UPDATE owner_account_id=VALUES(owner_account_id),message=VALUES(message),status='open',updated_at=NOW()]],
			plot.id, account.id, message)
		if result == false then notifyPlayer(player, "Nie udalo sie opublikowac naboru.", "error") return end
		notifyPlayer(player, "Nabor na pracownikow farmy jest widoczny w tablicy ekip.", "success")
	else
		local result = awaitQuery("UPDATE farm_worker_postings SET status='closed' WHERE plot_id=? AND owner_account_id=? AND status='open'", plot.id, account.id)
		if result == false then notifyPlayer(player, "Nie udalo sie zamknac naboru.", "error") return end
		awaitQuery("UPDATE farm_worker_applications SET status='declined',reviewed_at=NOW() WHERE plot_id=? AND status='pending'", plot.id)
		notifyPlayer(player, "Nabor zamkniety. Oczekujace podania odrzucono.", "success")
	end
end

local function applyForFarmWorker(player, account, data)
	local plotId = math.floor(tonumber(data.plotId) or 0)
	local message = tostring(data.message or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if plotId < 1 or #message < 10 or #message > 240 or message:find("[%c<>]") then
		notifyPlayer(player, "Podanie musi zawierac od 10 do 240 znakow.", "error") return
	end
	local postingRows = awaitQuery([[SELECT post.owner_account_id,plot.name,
		(SELECT COUNT(*) FROM farm_plot_workers workers WHERE workers.plot_id=post.plot_id) AS worker_count,
		EXISTS(SELECT 1 FROM farm_plot_workers existing WHERE existing.plot_id=post.plot_id AND existing.account_id=?) AS is_worker
		FROM farm_worker_postings post JOIN farm_plots plot ON plot.id=post.plot_id
		AND plot.owner_account_id=post.owner_account_id AND plot.status='leased'
		WHERE post.plot_id=? AND post.status='open' LIMIT 1]], account.id, plotId)
	local posting = postingRows and postingRows[1]
	if not posting then notifyPlayer(player, "Ten nabor nie jest juz dostepny.", "error") return end
	if tonumber(posting.owner_account_id) == tonumber(account.id) or tonumber(posting.is_worker) == 1 then
		notifyPlayer(player, "Jestes juz wlascicielem lub pracownikiem tej dzialki.", "info") return
	end
	if tonumber(posting.worker_count) >= 5 then notifyPlayer(player, "Ta ekipa ma juz komplet pracownikow.", "info") return end
	local existing = awaitQuery([[SELECT id FROM farm_worker_applications
		WHERE plot_id=? AND applicant_account_id=? AND status='pending' LIMIT 1]], plotId, account.id)
	if existing and existing[1] then notifyPlayer(player, "Twoje podanie juz czeka na decyzje wlasciciela.", "info") return end
	local pendingRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_worker_applications WHERE applicant_account_id=? AND status='pending'", account.id)
	if tonumber(pendingRows and pendingRows[1] and pendingRows[1].total or 0) >= maximumPendingFarmWorkerApplications then
		notifyPlayer(player, ("Mozesz miec najwyzej %d aktywnych podan do ekip farmy."):format(maximumPendingFarmWorkerApplications), "info") return
	end
	local result, _, applicationId = awaitQuery([[INSERT INTO farm_worker_applications (plot_id,owner_account_id,applicant_account_id,message)
		SELECT post.plot_id,post.owner_account_id,?,? FROM farm_worker_postings post JOIN farm_plots plot ON plot.id=post.plot_id
		WHERE post.plot_id=? AND post.status='open' AND plot.owner_account_id=post.owner_account_id AND plot.status='leased'
		AND (SELECT COUNT(*) FROM farm_plot_workers workers WHERE workers.plot_id=post.plot_id)<5]],
		account.id, message, plotId)
	if result == false or not tonumber(applicationId) then notifyPlayer(player, "Nabor zakonczyl sie podczas wysylania podania.", "error") return end
	local owner = getOnlinePlayerByAccountId(posting.owner_account_id)
	if owner then notifyPlayer(owner, "Nowe podanie do ekipy farmy: " .. getPlayerName(player) .. ".", "info"); sendFarmingData(owner) end
	notifyPlayer(player, "Podanie do ekipy farmy zostalo wyslane.", "success")
end

local function reviewFarmWorkerApplication(player, account, data)
	local applicationId = math.floor(tonumber(data.applicationId) or 0)
	local accept = data.accept == true or data.accept == 1 or data.accept == "1"
	local rows = awaitQuery([[SELECT application.plot_id,application.applicant_account_id,plot.name
		FROM farm_worker_applications application JOIN farm_plots plot ON plot.id=application.plot_id
		WHERE application.id=? AND application.owner_account_id=? AND plot.owner_account_id=? AND application.status='pending' LIMIT 1]], applicationId, account.id, account.id)
	local application = rows and rows[1]
	if not application then notifyPlayer(player, "To podanie nie jest juz dostepne.", "error") return end
	if accept then
		local _, affected = awaitQuery([[INSERT IGNORE INTO farm_plot_workers (plot_id,account_id,granted_by)
			SELECT plot.id,application.applicant_account_id,plot.owner_account_id
			FROM farm_worker_applications application JOIN farm_plots plot ON plot.id=application.plot_id
			JOIN farm_worker_postings post ON post.plot_id=plot.id AND post.owner_account_id=plot.owner_account_id AND post.status='open'
			WHERE application.id=? AND application.owner_account_id=? AND plot.owner_account_id=? AND plot.status='leased' AND application.status='pending'
			AND NOT EXISTS (SELECT 1 FROM farm_plot_workers existing WHERE existing.plot_id=plot.id AND existing.account_id=application.applicant_account_id)
			AND (SELECT COUNT(*) FROM farm_plot_workers existing WHERE existing.plot_id=plot.id)<5]], applicationId, account.id, account.id)
		if tonumber(affected or 0) ~= 1 then
			notifyPlayer(player, "Nie mozna przyjac podania: nabor jest zamkniety, ekipa pelna lub gracz juz pracuje.", "error") return
		end
		local _, reviewed = awaitQuery("UPDATE farm_worker_applications SET status='accepted',reviewed_at=NOW() WHERE id=? AND status='pending'", applicationId)
		if tonumber(reviewed or 0) ~= 1 then
			awaitQuery("DELETE FROM farm_plot_workers WHERE plot_id=? AND account_id=? AND granted_by=?", application.plot_id, application.applicant_account_id, account.id)
			notifyPlayer(player, "Nie udalo sie zapisac decyzji. Dostep do farmy zostal cofniety.", "error") return
		end
		notifyPlayer(player, "Przyjeto pracownika do ekipy dzialki.", "success")
		local worker = getOnlinePlayerByAccountId(application.applicant_account_id)
		if worker then
			notifyPlayer(worker, "Przyjeto Twoje podanie do ekipy farmy. Dzialka: " .. tostring(application.name) .. ".", "success")
			sendFarmingData(worker)
		end
	else
		local _, affected = awaitQuery("UPDATE farm_worker_applications SET status='declined',reviewed_at=NOW() WHERE id=? AND status='pending'", applicationId)
		if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Podanie zostalo juz rozpatrzone.", "info") return end
		notifyPlayer(player, "Odrzucono podanie do ekipy.", "success")
		local worker = getOnlinePlayerByAccountId(application.applicant_account_id)
		if worker then notifyPlayer(worker, "Odrzucono Twoje podanie do ekipy farmy.", "info"); sendFarmingData(worker) end
	end
end

local function cancelFarmWorkerApplication(player, account, data)
	local applicationId = math.floor(tonumber(data.applicationId) or 0)
	local plotId = math.floor(tonumber(data.plotId) or 0)
	local rows = awaitQuery([[SELECT owner_account_id FROM farm_worker_applications
		WHERE id=? AND plot_id=? AND applicant_account_id=? AND status='pending' LIMIT 1]], applicationId, plotId, account.id)
	local application = rows and rows[1]
	if not application then notifyPlayer(player, "To podanie nie jest juz aktywne.", "error") return end
	local _, affected = awaitQuery([[UPDATE farm_worker_applications SET status='cancelled',reviewed_at=NOW()
		WHERE id=? AND plot_id=? AND applicant_account_id=? AND status='pending']], applicationId, plotId, account.id)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Podanie zostalo juz rozpatrzone.", "info") return end
	notifyPlayer(player, "Wycofano podanie do ekipy farmy.", "success")
	local owner = getOnlinePlayerByAccountId(application.owner_account_id)
	if owner then sendFarmingData(owner) end
end

local function renewFarmLease(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdź do swojej działki.", "error") return end
	local rows = awaitQuery("SELECT lease_price_cents FROM farm_plots WHERE id=? AND owner_account_id=? AND status='leased' LIMIT 1", plot.id, account.id)
	if not rows or not rows[1] then notifyPlayer(player, "Ta działka nie należy do Ciebie.", "error") return end
	local price = tonumber(rows[1].lease_price_cents) or 25000
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_plots p ON p.id=? AND p.owner_account_id=a.id
		JOIN farm_leases l ON l.plot_id=p.id AND l.account_id=a.id AND l.status='active'
		SET a.money=a.money-?,l.expires_at=GREATEST(l.expires_at,NOW())+INTERVAL 7 DAY
		WHERE a.id=? AND a.money>=?]], plot.id, moneyToDatabase(price), account.id, moneyToDatabase(price))
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotówki albo dzierżawa wygasła. Zawrzyj nową umowę po zwolnieniu pola.", "error") return end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "przedłużenie dzierżawy")
	notifyPlayer(player, "Przedłużono dzierżawę działki o tydzień.", "success")
end

local function buyFarmSeeds(player, account, data)
	local plot = nearbyFarmPlot(player, data.plotId)
	local key = tostring(data.cropKey or "")
	if not plot then notifyPlayer(player, "Podejdź do punktu sprzedaży nasion na farmie.", "error") return end
	local crop
	for _, entry in ipairs(farmCrops) do if entry.key == key then crop = entry break end end
	local quantity = math.max(1, math.min(50, math.floor(tonumber(data.quantity) or 1)))
	if not crop then return end
	local total = crop.seedPrice * quantity
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(total), account.id, moneyToDatabase(total))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Nie masz wystarczającej gotówki na nasiona.", "error") return end
	local result = awaitQuery([[INSERT INTO farm_seed_inventory (account_id,crop_key,quantity) VALUES (?,?,?)
		ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], account.id, key, quantity)
	if result == false then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(total), account.id)
		notifyPlayer(player, "Zakup nie zapisał się. Pieniądze zwrócono.", "error") return
	end
	local itemResult = awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?)
		ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, crop.seed, quantity)
	if itemResult == false then
		awaitQuery("UPDATE farm_seed_inventory SET quantity=GREATEST(0,quantity-?) WHERE account_id=? AND crop_key=?", quantity, account.id, key)
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(total), account.id)
		notifyPlayer(player, "Zakup nie zapisał się w ekwipunku. Pieniądze zwrócono.", "error") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - total)
	account.inventory[crop.seed] = (tonumber(account.inventory[crop.seed]) or 0) + quantity
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -total, "zakup nasion")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	notifyPlayer(player, ("Kupiono %d paczek nasion: %s."):format(quantity, crop.name), "success")
end

local function buyFarmSapling(player, account, treeKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Sadzonki kupisz przy farmie.", "error") return end
	local tree = farmTreeTypes[treeKey]
	if not tree then return end
	if (tonumber(account.level) or 1) < tree.minimumLevel then notifyPlayer(player, ("Ta odmiana wymaga poziomu %d."):format(tree.minimumLevel), "info") return end
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(tree.saplingPrice), account.id, moneyToDatabase(tree.saplingPrice))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje gotowki na sadzonke.", "error") return end
	local result = awaitQuery("INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,1) ON DUPLICATE KEY UPDATE amount=amount+1", account.id, tree.saplingItem)
	if result == false then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(tree.saplingPrice), account.id)
		notifyPlayer(player, "Nie udalo sie zapisac sadzonki. Oplata zostala zwrocona.", "error") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - tree.saplingPrice)
	account.inventory[tree.saplingItem] = (tonumber(account.inventory[tree.saplingItem]) or 0) + 1
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -tree.saplingPrice, "zakup sadzonki")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	notifyPlayer(player, "Kupiono sadzonke: " .. tree.name .. ". Posadz ja na swojej dzialce.", "success")
end

local function plantFarmTree(player, account, data)
	local plot = nearbyFarmPlot(player, data.plotId)
	local treeKey = tostring(data.treeKey or "")
	local tree = farmTreeTypes[treeKey]
	if not plot or not tree then notifyPlayer(player, "Wybierz swoja dzialke i odmiane drzewa.", "error") return end
	if (tonumber(account.level) or 1) < tree.minimumLevel then notifyPlayer(player, "Nie masz jeszcze poziomu wymaganego dla tej odmiany.", "error") return end
	local plotRows = awaitQuery("SELECT owner_account_id,status FROM farm_plots WHERE id=? LIMIT 1", plot.id)
	local plotRow = plotRows and plotRows[1]
	if not plotRow or plotRow.status ~= "leased" or tonumber(plotRow.owner_account_id) ~= tonumber(account.id) then
		notifyPlayer(player, "Drzewa mozesz sadzic tylko na wlasnej dzierzawionej dzialce.", "error") return
	end
	local cropRows = awaitQuery("SELECT id FROM farm_crops WHERE plot_id=? AND status='growing' LIMIT 1", plot.id)
	if cropRows and cropRows[1] then notifyPlayer(player, "Najpierw zbierz lub usun uprawe z tej dzialki.", "info") return end
	local existingRows = awaitQuery("SELECT id,status FROM farm_orchard_trees WHERE plot_id=? LIMIT 1", plot.id)
	local existing = existingRows and existingRows[1]
	if existing and existing.status ~= "removed" then notifyPlayer(player, "Na tej dzialce rosnie juz drzewo.", "info") return end
	if (tonumber(account.inventory[tree.saplingItem]) or 0) < 1 then notifyPlayer(player, "Brakuje sadzonki w ekwipunku.", "error") return end
	local _, consumed = awaitQuery("UPDATE inventory_items SET amount=amount-1 WHERE account_id=? AND item_name=? AND amount>0", account.id, tree.saplingItem)
	if tonumber(consumed or 0) ~= 1 then notifyPlayer(player, "Sadzonka zostala juz zuzyta.", "error") return end
	local treeId, saved
	if existing then
		local _, affected = awaitQuery([[UPDATE farm_orchard_trees t JOIN farm_plots p ON p.id=t.plot_id
			SET t.tree_key=?,t.planted_by=?,t.status='growing',t.harvests_remaining=?,t.planted_at=NOW(),t.ready_at=NOW()+INTERVAL ? SECOND
			WHERE t.id=? AND t.plot_id=? AND t.status='removed' AND p.status='leased' AND p.owner_account_id=?
			AND NOT EXISTS (SELECT 1 FROM farm_crops c WHERE c.plot_id=p.id AND c.status='growing')]],
			treeKey, account.id, tree.harvestCycles, tree.growthSeconds, existing.id, plot.id, account.id)
		saved, treeId = tonumber(affected or 0) == 1, tonumber(existing.id)
	else
		local result, _, id = awaitQuery([[INSERT INTO farm_orchard_trees (plot_id,tree_key,planted_by,status,harvests_remaining,ready_at)
			SELECT p.id,?,?,'growing',?,NOW()+INTERVAL ? SECOND FROM farm_plots p
			WHERE p.id=? AND p.status='leased' AND p.owner_account_id=?
			AND NOT EXISTS (SELECT 1 FROM farm_orchard_trees existingTree WHERE existingTree.plot_id=p.id AND existingTree.status<>'removed')
			AND NOT EXISTS (SELECT 1 FROM farm_crops c WHERE c.plot_id=p.id AND c.status='growing')]],
			treeKey, account.id, tree.harvestCycles, tree.growthSeconds, plot.id, account.id)
		saved, treeId = result ~= false and tonumber(id) ~= nil, tonumber(id)
	end
	if not saved then
		awaitQuery("UPDATE inventory_items SET amount=amount+1 WHERE account_id=? AND item_name=?", account.id, tree.saplingItem)
		notifyPlayer(player, "Nie udalo sie posadzic drzewa. Sadzonka zostala zwrocona.", "error") return
	end
	awaitQuery("INSERT INTO farm_orchard_transactions (tree_id,plot_id,account_id,tree_key,action,item_name,quantity) VALUES (?,?,?,?,'planted',?,1)",
		treeId, plot.id, account.id, treeKey, tree.saplingItem)
	account.inventory[tree.saplingItem] = math.max(0, (tonumber(account.inventory[tree.saplingItem]) or 0) - 1)
	if account.inventory[tree.saplingItem] == 0 then account.inventory[tree.saplingItem] = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "farm_orchards", 5)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	notifyPlayer(player, tree.name .. " posadzone. Pierwsze owoce dojrzewa za " .. math.ceil(tree.growthSeconds / 60) .. " min.", "success")
end

local function plantFarmCrop(player, account, data)
	local plot = nearbyFarmPlot(player, data.plotId)
	local key = tostring(data.cropKey or "")
	if not plot then notifyPlayer(player, "Podejdź do swojej działki.", "error") return end
	local rules = awaitQuery([[SELECT p.owner_account_id,p.region_key,s.fertility,s.moisture,r.plantable,r.yield_percent,
		COALESCE(greenhouse.level,0) AS greenhouse_level,
		c.growth_seconds,c.base_yield,c.seed_item FROM farm_plots p JOIN farm_soil s ON s.plot_id=p.id
		LEFT JOIN farm_production_buildings greenhouse ON greenhouse.account_id=p.owner_account_id AND greenhouse.building_key='greenhouse'
		JOIN farm_season_rules r ON r.region_key=p.region_key AND r.season_key=? AND r.crop_key=?
		JOIN farm_crop_catalog c ON c.crop_key=r.crop_key AND c.enabled=1
		WHERE p.id=? AND p.status='leased' AND (p.owner_account_id=? OR EXISTS (
			SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=?))
		AND NOT EXISTS (SELECT 1 FROM farm_crops existing WHERE existing.plot_id=p.id AND existing.status='growing')
		AND NOT EXISTS (SELECT 1 FROM farm_orchard_trees tree WHERE tree.plot_id=p.id AND tree.status<>'removed') LIMIT 1]],
		currentFarmSeason(), key, plot.id, account.id, account.id)
	local row = rules and rules[1]
	if row and tonumber(row.plantable) ~= 1 and (tonumber(row.greenhouse_level) or 0) > 0 then
		row.plantable = 1
		row.yield_percent = math.min(83, 15 + tonumber(row.greenhouse_level) * 17)
	end
	if not row or tonumber(row.plantable) ~= 1 then notifyPlayer(player, "Zbiór jest poza sezonem albo działka jest zajęta.", "error") return end
	local masteryRows = awaitQuery("SELECT COALESCE(SUM(experience_awarded),0) AS experience FROM farm_crop_mastery WHERE account_id=? AND crop_key=?", account.id, key)
	if masteryRows == false then notifyPlayer(player, "Nie udalo sie odczytac mistrzostwa tej uprawy. Sprobuj ponownie.", "error") return end
	local masteryExperience = tonumber(masteryRows and masteryRows[1] and masteryRows[1].experience) or 0
	local masteryLevel = math.min(20, math.floor(masteryExperience / 250) + 1)
	local _, seedAffected = awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity-1 WHERE account_id=? AND crop_key=? AND quantity>0", account.id, key)
	if tonumber(seedAffected or 0) ~= 1 then notifyPlayer(player, "Brakuje paczki tych nasion.", "error") return end
	local _, inventorySeedAffected = awaitQuery("UPDATE inventory_items SET amount=amount-1 WHERE account_id=? AND item_name=? AND amount>0", account.id, row.seed_item)
	if tonumber(inventorySeedAffected or 0) ~= 1 then
		awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity+1 WHERE account_id=? AND crop_key=?", account.id, key)
		notifyPlayer(player, "Nasiona z ekwipunku zostały zużyte wcześniej.", "error") return
	end
	local fertility = tonumber(row.fertility) or 70
	local moisture = tonumber(row.moisture) or 55
	local seasonYield = tonumber(row.yield_percent) or 100
	local rotationRows = awaitQuery("SELECT last_crop_key,consecutive_crops FROM farm_crop_rotation WHERE plot_id=? LIMIT 1", plot.id)
	if rotationRows == false then
		awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity+1 WHERE account_id=? AND crop_key=?", account.id, key)
		awaitQuery("UPDATE inventory_items SET amount=amount+1 WHERE account_id=? AND item_name=?", account.id, row.seed_item)
		notifyPlayer(player, "Nie udalo sie odczytac historii plodozmianu. Nasiona zostaly zwrocone.", "error") return
	end
	local previousRotation = rotationRows and rotationRows[1]
	local sameCrop = previousRotation and previousRotation.last_crop_key == key
	local rotationCount = tonumber(previousRotation and previousRotation.consecutive_crops) or 0
	local rotationFactor = sameCrop and math.max(0.70, 1 - 0.10 * math.min(3, rotationCount))
		or (previousRotation and 1.08 or 1)
	local rotationEvent = sameCrop and ("Monoculture -" .. math.floor((1 - rotationFactor) * 100) .. "%")
		or (previousRotation and "Crop rotation +8%" or "First crop")
	local masteryYieldBonus = 1 + (masteryLevel - 1) * 0.01
	local expectedYield = math.max(1, math.floor((tonumber(row.base_yield) or 3) * seasonYield / 100 *
		(0.65 + fertility / 250 + moisture / 400) * rotationFactor * masteryYieldBonus))
	local initialQuality = math.max(20, math.min(90, math.floor(35 + fertility * 0.45 + moisture * 0.15)))
	local result, _, cropId = awaitQuery([[INSERT INTO farm_crops (plot_id,crop_key,planted_by,expected_yield,seed_mastery_level,quality_percent)
		SELECT ?,?,?,?,?,? FROM farm_plots p WHERE p.id=? AND p.status='leased'
		AND (p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=?))
		AND NOT EXISTS (SELECT 1 FROM farm_crops existing WHERE existing.plot_id=p.id AND existing.status='growing')
		AND NOT EXISTS (SELECT 1 FROM farm_orchard_trees tree WHERE tree.plot_id=p.id AND tree.status<>'removed')]],
		plot.id, key, account.id, expectedYield, masteryLevel, initialQuality, plot.id, account.id, account.id)
	if result == false or (tonumber(cropId) or 0) < 1 then
		awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity+1 WHERE account_id=? AND crop_key=?", account.id, key)
		awaitQuery("UPDATE inventory_items SET amount=amount+1 WHERE account_id=? AND item_name=?", account.id, row.seed_item)
		notifyPlayer(player, "Nie udało się rozpocząć uprawy. Nasiono zwrócono.", "error") return
	end
	local rotationSaved = awaitQuery([[INSERT INTO farm_crop_rotation (plot_id,last_crop_key,consecutive_crops)
		VALUES (?,?,1) ON DUPLICATE KEY UPDATE consecutive_crops=IF(last_crop_key=VALUES(last_crop_key),
		LEAST(4,consecutive_crops+1),1),last_crop_key=VALUES(last_crop_key)]], plot.id, key)
	if rotationSaved == false then
		awaitQuery("DELETE FROM farm_crops WHERE id=? AND status='growing'", cropId)
		awaitQuery("UPDATE farm_seed_inventory SET quantity=quantity+1 WHERE account_id=? AND crop_key=?", account.id, key)
		awaitQuery("UPDATE inventory_items SET amount=amount+1 WHERE account_id=? AND item_name=?", account.id, row.seed_item)
		notifyPlayer(player, "Nie udalo sie zapisac plodozmianu. Nasiona zostaly zwrocone.", "error") return
	end
	account.inventory[row.seed_item] = math.max(0, (tonumber(account.inventory[row.seed_item]) or 1) - 1)
	if account.inventory[row.seed_item] == 0 then account.inventory[row.seed_item] = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	awaitQuery("UPDATE farm_soil SET fertility=GREATEST(5,fertility-5),last_tended_at=NOW() WHERE plot_id=?", plot.id)
	recordFarmEvent(cropId, plot.id, account.id, "planted", "Sowing in season " .. currentFarmSeason() .. "; " .. rotationEvent)
	grantPlayerSkillExperience(player, "farming", 12)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	notifyPlayer(player, "Posadzono plon. Pogoda i wilgotność gleby wpływają na czas wzrostu.", "success")
end

local function irrigateFarmPlot(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdź do swojej działki.", "error") return end
	local rows = awaitQuery([[SELECT p.owner_account_id,p.region_key,c.id AS crop_id,s.moisture,c.quality_percent FROM farm_plots p
		JOIN farm_soil s ON s.plot_id=p.id LEFT JOIN farm_crops c ON c.plot_id=p.id AND c.status='growing' WHERE p.id=? LIMIT 1]], plot.id)
	local row = rows and rows[1]
	local canWork = row and canWorkFarmPlot(account.id, plot.id)
	if not row or not canWork or not row.crop_id then
		notifyPlayer(player, "Możesz podlać tylko własną działkę z aktywną uprawą.", "error") return
	end
	if (tonumber(row.moisture) or 0) >= 100 then return notifyPlayer(player, "Gleba ma juz maksymalna wilgotnosc.", "info") end
	if (tonumber(row.quality_percent) or 50) >= 100 then return notifyPlayer(player, "Ta uprawa osiagnela juz maksymalna jakosc.", "info") end
	local cost = 2500
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(cost), account.id, moneyToDatabase(cost))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje 25 zł na wodę do nawadniania.", "error") return end
	local _, soilAffected = awaitQuery([[UPDATE farm_soil s JOIN farm_crops c ON c.plot_id=s.plot_id AND c.status='growing'
		SET s.moisture=LEAST(100,s.moisture+35),s.last_tended_at=NOW(),c.quality_percent=LEAST(100,c.quality_percent+8)
		WHERE s.plot_id=? AND s.moisture<100 AND c.quality_percent<100]], plot.id)
	if tonumber(soilAffected or 0) < 2 then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
		return notifyPlayer(player, "Wilgotnosc zmienila sie. Odswiez farme; oplata zostala zwrocona.", "info")
	end
	awaitQuery("INSERT INTO farm_crop_events (crop_id,plot_id,account_id,event_type,details) VALUES (?,?,?,'watered','Water purchased from the farm well')",
		row.crop_id, plot.id, account.id)
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - cost)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "nawadnianie")
	grantPlayerSkillExperience(player, "farming", 8)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end

	notifyPlayer(player, "Podlano uprawę. Wilgotna gleba przyspiesza wzrost.", "success")
end

local function fertilizeFarmPlot(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdz do swojej dzialki.", "error") return end
	local fertilizerRows = awaitQuery([[SELECT item_name FROM inventory_items WHERE account_id=?
		AND item_name IN ('farm_compost','fertilizer') AND amount>0
		ORDER BY CASE item_name WHEN 'farm_compost' THEN 0 ELSE 1 END LIMIT 1]], account.id)
	local fertilizerItem = fertilizerRows and fertilizerRows[1] and tostring(fertilizerRows[1].item_name)
	if not fertilizerItem then notifyPlayer(player, "Potrzebujesz nawozu albo kompostu w ekwipunku.", "error") return end
	local _, affected = awaitQuery([[UPDATE inventory_items i
		JOIN farm_crops c ON c.plot_id=? AND c.status='growing'
		JOIN farm_plots p ON p.id=c.plot_id
		JOIN farm_soil s ON s.plot_id=p.id
		SET i.amount=i.amount-1,s.fertility=LEAST(100,s.fertility+20),s.last_tended_at=NOW(),c.quality_percent=LEAST(100,c.quality_percent+15)
		WHERE i.account_id=? AND i.item_name=? AND i.amount>0 AND s.fertility<100 AND c.quality_percent<100 AND p.status='leased'
		AND (p.owner_account_id=i.account_id OR EXISTS (SELECT 1 FROM farm_plot_workers w
			WHERE w.plot_id=p.id AND w.account_id=i.account_id))]], plot.id, account.id, fertilizerItem)
	if tonumber(affected or 0) < 3 then notifyPlayer(player, "Potrzebujesz aktywnej uprawy, gleby wymagajacej nawozu i nawozu w ekwipunku.", "error") return end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, fertilizerItem)
	local crops = awaitQuery("SELECT id FROM farm_crops WHERE plot_id=? AND status='growing' ORDER BY id DESC LIMIT 1", plot.id)
	if crops and crops[1] then recordFarmEvent(crops[1].id, plot.id, account.id, "fertilized", "Soil fertility increased by 20") end
	account.inventory[fertilizerItem] = math.max(0, (tonumber(account.inventory[fertilizerItem]) or 1) - 1)
	if account.inventory[fertilizerItem] == 0 then account.inventory[fertilizerItem] = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "farming", 8)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	notifyPlayer(player, "Pole zostalo nawiezione; zyzniejsza gleba poprawia plon.", "success")
end

local function treatFarmCropThreat(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdz do zagrozonej uprawy.", "error") return end
	local rows = awaitQuery([[SELECT t.threat_key,t.severity,c.id AS crop_id
		FROM farm_crop_threats t JOIN farm_crops c ON c.id=t.crop_id AND c.status='growing'
		JOIN farm_plots p ON p.id=c.plot_id AND p.status='leased'
		WHERE p.id=? AND t.status='active' AND (p.owner_account_id=? OR EXISTS (
			SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=?)) LIMIT 1]], plot.id, account.id, account.id)
	local threat = rows and rows[1]
	if not threat then notifyPlayer(player, "Na tej dzialce nie ma aktywnego zagrozenia.", "info") return end
	local _, affected = awaitQuery([[UPDATE inventory_items i
		JOIN farm_crop_threats t ON t.status='active'
		JOIN farm_crops c ON c.id=t.crop_id AND c.status='growing'
		JOIN farm_plots p ON p.id=c.plot_id AND p.status='leased'
		SET i.amount=i.amount-1,t.status='resolved',t.treated_by=?,t.treated_at=NOW(),t.resolved_at=NOW()
		WHERE i.account_id=? AND i.item_name='farm_organic_spray' AND i.amount>0 AND t.crop_id=? AND p.id=?
		AND (p.owner_account_id=i.account_id OR EXISTS (
			SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=i.account_id))]],
		account.id, account.id, threat.crop_id, plot.id)
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Potrzebujesz oprysku, a zagrozenie musi nadal byc aktywne.", "info") return end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name='farm_organic_spray' AND amount=0", account.id)
	account.inventory.farm_organic_spray = math.max(0, (tonumber(account.inventory.farm_organic_spray) or 1) - 1)
	if account.inventory.farm_organic_spray == 0 then account.inventory.farm_organic_spray = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	local severity = math.max(1, math.min(3, tonumber(threat.severity) or 1))
	grantPlayerSkillExperience(player, "farming", 10 + severity * 5)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackAchievementProgress(player, "farm", 1)
	trackCityProjectProgress(player, "city_food", 1)
	local definition = farmCropThreatNames[threat.threat_key]
	notifyPlayer(player, ("Zwalczono zagrozenie: %s. Oprysk ocalil do %d%% plonu."):format(
		definition and definition.name or tostring(threat.threat_key), severity * 6), "success")
end

local function harvestFarmTree(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdz do dzialki z sadem.", "error") return end
	advanceFarmOrchards()
	local rows = awaitQuery([[SELECT t.id,t.tree_key,t.planted_by,t.harvests_remaining,p.owner_account_id,
		(p.status='leased' AND (p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=?))) AS can_work
		FROM farm_orchard_trees t JOIN farm_plots p ON p.id=t.plot_id WHERE t.plot_id=? AND t.status='ready' LIMIT 1]], account.id, account.id, plot.id)
	local row = rows and rows[1]
	local tree = row and farmTreeTypes[row.tree_key]
	local beneficiaryId = tonumber(row and row.planted_by) or tonumber(account.id)
	if not row or not tree or tonumber(row.can_work) ~= 1 then notifyPlayer(player, "Owoce nie sa jeszcze gotowe albo nie masz dostepu do sadu.", "info") return end
	local _, affected = awaitQuery([[UPDATE farm_orchard_trees t JOIN farm_plots p ON p.id=t.plot_id
		SET t.status=IF(t.harvests_remaining<=1,'stump','regrowing'),
			t.ready_at=IF(t.harvests_remaining<=1,NULL,NOW()+INTERVAL ? SECOND),
			t.harvests_remaining=GREATEST(0,t.harvests_remaining-1)
		WHERE t.id=? AND t.status='ready' AND p.status='leased'
		AND (p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers w WHERE w.plot_id=p.id AND w.account_id=?))]],
		tree.regrowSeconds, row.id, account.id, account.id)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Drzewo zmienilo stan. Odswiez panel sadu.", "info") return end
	local result = awaitQuery("INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)", beneficiaryId, tree.fruitItem, tree.yield)
	if result == false then
		awaitQuery("UPDATE farm_orchard_trees SET status='ready',harvests_remaining=harvests_remaining+1,ready_at=NOW() WHERE id=? AND status IN ('regrowing','stump')", row.id)
		notifyPlayer(player, "Nie udalo sie zapisac owocow. Zbior zostal przywrocony.", "error") return
	end
	awaitQuery("INSERT INTO farm_orchard_transactions (tree_id,plot_id,account_id,tree_key,action,item_name,quantity) VALUES (?,?,?,?,'harvested',?,?)",
		row.id, plot.id, account.id, row.tree_key, tree.fruitItem, tree.yield)
	local beneficiaryPlayer = getOnlinePlayerByAccountId(beneficiaryId)
	local beneficiaryAccount = beneficiaryId == tonumber(account.id) and account
		or (beneficiaryPlayer and getAccountForPlayer(beneficiaryPlayer))
	if beneficiaryAccount then
		beneficiaryAccount.inventory = beneficiaryAccount.inventory or {}
		beneficiaryAccount.inventory[tree.fruitItem] = (tonumber(beneficiaryAccount.inventory[tree.fruitItem]) or 0) + tree.yield
	end
	if beneficiaryPlayer and beneficiaryAccount then triggerClientEvent(beneficiaryPlayer, "rpg:inventoryUpdated", resourceRoot, beneficiaryAccount.inventory) end
	grantPlayerSkillExperience(player, "farm_orchards", tree.yield * 2)
	grantPlayerSkillExperience(player, "farming", tree.yield)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackAchievementProgress(player, "farm", tree.yield)
	trackCityProjectProgress(player, "city_food", tree.yield)
	if beneficiaryId == tonumber(account.id) then
		notifyPlayer(player, ("Zebrano %d szt. %s. Owoce trafily do Twojego ekwipunku."):format(tree.yield, tree.fruitName), "success")
	else
		notifyPlayer(player, ("Zebrano %d szt. %s. Owoce trafily do osoby, ktora posadzila drzewo."):format(tree.yield, tree.fruitName), "success")
		if beneficiaryPlayer and beneficiaryAccount then notifyPlayer(beneficiaryPlayer, ("Pracownik zebral %d szt. %s. Owoce trafily do Twojego ekwipunku."):format(tree.yield, tree.fruitName), "success") end
	end
end

local function clearFarmTreeStump(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Usuwanie pni jest dostepne przy dzialce.", "error") return end
	local rows = awaitQuery([[SELECT t.id,t.tree_key FROM farm_orchard_trees t JOIN farm_plots p ON p.id=t.plot_id
		WHERE t.plot_id=? AND t.status='stump' AND p.owner_account_id=? AND p.status='leased' LIMIT 1]], plot.id, account.id)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "Pien mozna usunac tylko na wlasnej dzialce po ostatnim zbiorze.", "info") return end
	local cost = 10000
	local _, debited = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(cost), account.id, moneyToDatabase(cost))
	if tonumber(debited or 0) ~= 1 then notifyPlayer(player, "Brakuje gotowki na usuniecie pnia.", "error") return end
	local _, affected = awaitQuery("UPDATE farm_orchard_trees SET status='removed',ready_at=NULL WHERE id=? AND status='stump'", row.id)
	if tonumber(affected or 0) ~= 1 then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cost), account.id)
		notifyPlayer(player, "Pien zmienil stan. Oplata zostala zwrocona.", "info") return
	end
	awaitQuery("INSERT INTO farm_orchard_transactions (tree_id,plot_id,account_id,tree_key,action,quantity) VALUES (?,?,?,?,'stump_cleared',0)", row.id, plot.id, account.id, row.tree_key)
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - cost)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "usuniecie pnia")
	notifyPlayer(player, "Pien usuniety. Dzialka jest gotowa pod nastepna uprawe lub sad.", "success")
end

local function harvestFarmCrop(player, account, plotId)
	local plot = nearbyFarmPlot(player, plotId)
	if not plot then notifyPlayer(player, "Podejdź do swojej działki.", "error") return end
	local rows = awaitQuery([[SELECT c.id,c.crop_key,c.planted_by,c.expected_yield,c.seed_mastery_level,c.quality_percent,c.planted_at,cc.name,cc.growth_seconds,cc.harvest_item,
		COALESCE(threat.severity,0) AS threat_severity,threat.threat_key,
		p.owner_account_id,p.region_key,s.fertility,s.moisture,COALESCE(w.condition_key,'sunny') AS weather,
		(p.status='leased' AND (p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers fw WHERE fw.plot_id=p.id AND fw.account_id=?))) AS can_work
		FROM farm_crops c JOIN farm_plots p ON p.id=c.plot_id JOIN farm_soil s ON s.plot_id=p.id
		JOIN farm_crop_catalog cc ON cc.crop_key=c.crop_key LEFT JOIN farm_weather w ON w.region_key=p.region_key
		LEFT JOIN farm_crop_threats threat ON threat.crop_id=c.id AND threat.status='active'
		WHERE c.plot_id=? AND c.status='growing' LIMIT 1]], account.id, account.id, plot.id)
	local row = rows and rows[1]
	local beneficiaryId = tonumber(row and row.planted_by) or tonumber(account.id)
	if not row or tonumber(row.can_work) ~= 1 then notifyPlayer(player, "Nie ma tu Twojej rosnącej uprawy.", "error") return end
	local growth = (tonumber(row.growth_seconds) or 0) * (1.35 - (tonumber(row.moisture) or 0) / 200 - (tonumber(row.fertility) or 0) / 700)
	local ageRows = awaitQuery("SELECT TIMESTAMPDIFF(SECOND,?,NOW()) AS age", row.planted_at)
	if tonumber(ageRows and ageRows[1] and ageRows[1].age or 0) < growth then
		notifyPlayer(player, "Plon jeszcze rośnie. Wróć po upływie czasu podanego w panelu.", "info") return
	end
	local tractorRows = awaitQuery("SELECT id,condition_percent,upgrade_level FROM farm_machinery WHERE account_id=? AND machine_key='tractor' AND condition_percent>0 LIMIT 1", account.id)
	local combineRows = awaitQuery("SELECT id,condition_percent,upgrade_level FROM farm_machinery WHERE account_id=? AND machine_key='combine' AND condition_percent>0 LIMIT 1", account.id)
	local tractor = tractorRows and tractorRows[1] and getFarmVehicleAtPlot(account.id, "tractor", plot) and tractorRows[1] or false
	local combine = combineRows and combineRows[1] and getFarmVehicleAtPlot(account.id, "combine", plot) and combineRows[1] or false
	local moistureBonus = (row.weather == "rain" or row.weather == "storm") and 10 or 0
	local machineBonus = combine and (1.35 + math.max(0, (tonumber(combine.upgrade_level) or 1) - 1) * 0.035)
		or tractor and (1.15 + math.max(0, (tonumber(tractor.upgrade_level) or 1) - 1) * 0.03) or 1
	local cropQuality = math.max(0, math.min(100, tonumber(row.quality_percent) or 50))
	local qualityMultiplier = 0.75 + cropQuality / 200
	local threatSeverity = math.max(0, math.min(3, tonumber(row.threat_severity) or 0))
	local threatMultiplier = 1 - threatSeverity * 0.06
	local yield = math.max(1, math.floor((tonumber(row.expected_yield) or 1) * qualityMultiplier * (1 + moistureBonus / 100) * machineBonus * threatMultiplier))
	local storageRows = awaitQuery([[SELECT cap.capacity,COALESCE(SUM(st.quantity),0) AS used
		FROM farm_storage_capacity cap LEFT JOIN farm_storage st ON st.account_id=cap.account_id AND st.region_key=?
		WHERE cap.account_id=? GROUP BY cap.account_id]], row.region_key, beneficiaryId)
	local storageState = storageRows and storageRows[1]
	if not storageState or (tonumber(storageState.used) or 0) + yield > (tonumber(storageState.capacity) or 0) then
		notifyPlayer(player, "Silos sa pelne albo nie sa jeszcze dostepne. Sprzedaj plony lub ulepsz magazyn przed zbiorem.", "error") return
	end
	local _, affected = awaitQuery([[UPDATE farm_crops SET status='harvested',harvested_at=NOW()
		WHERE id=? AND status='growing' AND TIMESTAMPDIFF(SECOND,planted_at,NOW())>=?
		AND EXISTS (SELECT 1 FROM farm_plots p WHERE p.id=farm_crops.plot_id AND
			(p.status='leased' AND (p.owner_account_id=? OR EXISTS (SELECT 1 FROM farm_plot_workers fw WHERE fw.plot_id=p.id AND fw.account_id=?))))]],
		row.id, math.floor(growth), account.id, account.id)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Uprawa zmieniła się. Odśwież panel farmy.", "error") return end
	local inventoryResult = awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?)
		ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], beneficiaryId, row.harvest_item, yield)
	if inventoryResult == false then
		awaitQuery("UPDATE farm_crops SET status='growing',harvested_at=NULL WHERE id=? AND status='harvested'", row.id)
		notifyPlayer(player, "Nie udało się zapisać zbioru w ekwipunku. Uprawa wróciła do pola.", "error") return
	end
	local storageResult = awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity) VALUES (?,?,?,?)
		ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], beneficiaryId, row.region_key, row.crop_key, yield)
	if storageResult == false then
		awaitQuery("UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=?", yield, beneficiaryId, row.harvest_item)
		awaitQuery("UPDATE farm_crops SET status='growing',harvested_at=NULL WHERE id=? AND status='harvested'", row.id)
		notifyPlayer(player, "Nie udało się zapisać zbioru w magazynie. Uprawa wróciła do pola.", "error") return
	end
	awaitQuery("UPDATE farm_crop_threats SET status='resolved',resolved_at=NOW() WHERE crop_id=? AND status='active'", row.id)
	local priorMasteryRows = awaitQuery("SELECT COALESCE(SUM(experience_awarded),0) AS experience FROM farm_crop_mastery WHERE account_id=? AND crop_key=?",
		beneficiaryId, row.crop_key)
	local priorMasteryKnown = priorMasteryRows ~= false
	local priorMasteryExperience = tonumber(priorMasteryRows and priorMasteryRows[1] and priorMasteryRows[1].experience) or 0
	local masteryExperienceAward = math.min(65535, 25 + yield * 3 + math.floor(cropQuality / 5))
	local masteryInsert, masteryAffected = awaitQuery([[INSERT IGNORE INTO farm_crop_mastery
		(crop_id,account_id,crop_key,experience_awarded,quality_percent,harvest_quantity) VALUES (?,?,?,?,?,?)]],
		row.id, beneficiaryId, row.crop_key, masteryExperienceAward, cropQuality, yield)
	if masteryInsert == false then
		log("Could not record crop mastery harvest for crop " .. tostring(row.id), 2)
	elseif tonumber(masteryAffected or 0) == 1 and priorMasteryKnown then
		local nextMasteryLevel = math.min(20, math.floor((priorMasteryExperience + masteryExperienceAward) / 250) + 1)
		local previousMasteryLevel = math.min(20, math.floor(priorMasteryExperience / 250) + 1)
		if nextMasteryLevel > previousMasteryLevel then
			local masteryPlayer = getOnlinePlayerByAccountId(beneficiaryId)
			if masteryPlayer then notifyPlayer(masteryPlayer, ("Mistrzostwo uprawy %s wzroslo do poziomu %d (+%d%% plonu przy nowych zasiewach).")
				:format(row.name, nextMasteryLevel, (nextMasteryLevel - 1)), "success") end
		end
	end
	awaitQuery([[INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity)
		VALUES (?,?,?,'harvest',?)]], beneficiaryId, row.region_key, row.crop_key, yield)
	awaitQuery("UPDATE farm_soil SET fertility=GREATEST(5,fertility-8),moisture=GREATEST(0,moisture-12),last_tended_at=NOW() WHERE plot_id=?", plot.id)
	if combine then awaitQuery("UPDATE farm_machinery SET condition_percent=GREATEST(0,condition_percent-GREATEST(3,8-(upgrade_level-1))) WHERE id=?", combine.id)
	elseif tractor then awaitQuery("UPDATE farm_machinery SET condition_percent=GREATEST(0,condition_percent-GREATEST(2,4-(upgrade_level-1))) WHERE id=?", tractor.id) end
	local beneficiaryPlayer = getOnlinePlayerByAccountId(beneficiaryId)
	local beneficiaryAccount = beneficiaryId == tonumber(account.id) and account
		or (beneficiaryPlayer and getAccountForPlayer(beneficiaryPlayer))
	if beneficiaryAccount then
		beneficiaryAccount.inventory = beneficiaryAccount.inventory or {}
		beneficiaryAccount.inventory[row.harvest_item] = (tonumber(beneficiaryAccount.inventory[row.harvest_item]) or 0) + yield
	end
	if beneficiaryPlayer and beneficiaryAccount then triggerClientEvent(beneficiaryPlayer, "rpg:inventoryUpdated", resourceRoot, beneficiaryAccount.inventory) end
	local threatDetails = threatSeverity > 0 and ("; threat penalty: %d%%"):format(threatSeverity * 6) or ""
	recordFarmEvent(row.id, plot.id, account.id, "harvested", ("Yield: %d; crop quality: %d%%%s"):format(yield, cropQuality, threatDetails))
	grantPlayerSkillExperience(player, "farming", yield * 5 + math.floor(cropQuality / 10))
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackAchievementProgress(player, "farm", yield)
	trackCityProjectProgress(player, "city_food", yield)
	if beneficiaryId == tonumber(account.id) then
		notifyPlayer(player, ("Zebrano %d: %s. Plon trafil do Twojego magazynu farmy."):format(yield, row.name), "success")
	else
		notifyPlayer(player, ("Zebrano %d: %s. Plon trafil do magazynu osoby, ktora zasadzila uprawe."):format(yield, row.name), "success")
		if beneficiaryPlayer then notifyPlayer(beneficiaryPlayer, ("Pracownik zebral %d: %s. Plon trafil do Twojego magazynu."):format(yield, row.name), "success") end
	end
end

local function sellFarmStorage(player, account, data)
	local plot = nearbyFarmPlot(player, data.plotId)
	local key = tostring(data.cropKey or "")
	local quantity = math.max(1, math.min(10000, math.floor(tonumber(data.quantity) or 0)))
	if not plot then notifyPlayer(player, "Sprzedaż działa w punkcie skupu na farmie.", "error") return end
	local rows = awaitQuery([[SELECT p.region_key,m.price_cents,c.name,c.harvest_item FROM farm_plots p JOIN farm_market_prices m ON m.region_key=p.region_key
		JOIN farm_crop_catalog c ON c.crop_key=m.crop_key WHERE p.id=? AND m.crop_key=? LIMIT 1]], plot.id, key)
	local row = rows and rows[1]
	if not row then return end
	local total = math.floor((tonumber(row.price_cents) or 0) * quantity * getPlayerSkillRewardMultiplier(player, "farming"))
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_storage s ON s.account_id=a.id AND s.region_key=? AND s.crop_key=?
		JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		SET a.money=a.money+?,s.quantity=s.quantity-?,i.amount=i.amount-?
		WHERE a.id=? AND s.quantity>=? AND i.amount>=?]],
		row.region_key, key, row.harvest_item, moneyToDatabase(total), quantity, quantity, account.id, quantity, quantity)
	if tonumber(affected or 0) < 3 then notifyPlayer(player, "W magazynie lub ekwipunku nie ma takiej ilości plonu.", "error") return end
	awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key=? AND crop_key=? AND quantity=0", account.id, row.region_key, key)
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, row.harvest_item)
	awaitQuery("INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity,unit_price_cents) VALUES (?,?,?,'market_sale',?,?)",
		account.id, row.region_key, key, quantity, row.price_cents)
	applyFarmMarketSupply(row.region_key, key, quantity)
	local moneyRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", account.id)
	account.moneyCents = moneyRows and moneyRows[1] and math.floor((tonumber(moneyRows[1].money) or 0) * 100 + 0.5) or (tonumber(account.moneyCents) or 0) + total
	account.inventory[row.harvest_item] = math.max(0, (tonumber(account.inventory[row.harvest_item]) or 0) - quantity)
	if account.inventory[row.harvest_item] == 0 then account.inventory[row.harvest_item] = nil end
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, total, "sprzedaż plonów")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "farming", math.floor(quantity / 2))
	notifyPlayer(player, ("Sprzedano %d: %s za %s zł."):format(quantity, row.name, moneyToDatabase(total)), "success")
end

local function buyFarmVehicle(player, account, vehicleKey)
    if not nearbyFarmPlot(player) then notifyPlayer(player, "Pojazdy gospodarstwa kupisz na farmie.", "error") return end
    local definition = farmVehicleTypes[vehicleKey]
    if not definition then return end
	if (tonumber(account.level) or 1) < definition.level then notifyPlayer(player, ("Ten pojazd wymaga poziomu %d."):format(definition.level), "info") return end
    local existing = awaitQuery("SELECT id FROM farm_machinery WHERE account_id=? AND machine_key=? LIMIT 1", account.id, vehicleKey)
    if existing and existing[1] then notifyPlayer(player, "Masz juz ten pojazd. Mozesz go wyciagnac lub naprawic.", "info") return end
    local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(definition.price), account.id, moneyToDatabase(definition.price))
    if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje gotowki na ten pojazd gospodarstwa.", "error") return end
    local result = awaitQuery("INSERT INTO farm_machinery (account_id,machine_key,name) VALUES (?,?,?)", account.id, vehicleKey, definition.name)
    if result == false then
        awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(definition.price), account.id)
        notifyPlayer(player, "Nie udalo sie zapisac pojazdu. Pieniadze zwrocono.", "error") return
    end
    local fleetResult, fleetAffected = awaitQuery("INSERT IGNORE INTO farm_vehicle_fleet (account_id,vehicle_key,model,name) VALUES (?,?,?,?)",
        account.id, vehicleKey, definition.model, definition.name)
    if fleetResult == false or tonumber(fleetAffected or 0) ~= 1 then
        awaitQuery("DELETE FROM farm_machinery WHERE account_id=? AND machine_key=?", account.id, vehicleKey)
        awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(definition.price), account.id)
        notifyPlayer(player, "Nie udalo sie zapisac pojazdu. Pieniadze zwrocono.", "error") return
    end
    account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - definition.price)
    setPlayerMoney(player, math.floor(account.moneyCents / 100))
    triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -definition.price, "zakup pojazdu gospodarstwa")
    notifyPlayer(player, ("Kupiono %s. Wyciagnij pojazd przy polu w panelu farmy."):format(definition.name), "success")
end

local function buyFarmMachine(player, account)
    buyFarmVehicle(player, account, "tractor")
end

local function spawnFarmVehicle(player, account, vehicleKey)
    if not nearbyFarmPlot(player) then notifyPlayer(player, "Pojazdy gospodarstwa wyciaga sie przy polu.", "error") return end
    local definition = farmVehicleTypes[vehicleKey]
    if not definition then return end
    local rows = awaitQuery([[SELECT f.id,f.model,f.name,f.last_state,m.condition_percent FROM farm_vehicle_fleet f
        JOIN farm_machinery m ON m.account_id=f.account_id AND m.machine_key=f.vehicle_key
        WHERE f.account_id=? AND f.vehicle_key=? LIMIT 1]], account.id, vehicleKey)
    local row = rows and rows[1]
    if not row then notifyPlayer(player, "Nie posiadasz tego pojazdu gospodarstwa.", "error") return end
    local slot = farmVehicleSlot(account.id, vehicleKey)
    local existing = farmVehicleElements[slot]
    if existing and isElement(existing.element) then warpPedIntoVehicle(player, existing.element); return end
    local x, y, z = getElementPosition(player)
    local _, _, rz = getElementRotation(player)
    local angle = math.rad(rz)
    local vehicle = createVehicle(tonumber(row.model) or definition.model,
        x + math.cos(angle) * 4, y + math.sin(angle) * 4, z + 0.5, 0, 0, rz)
    if not vehicle then notifyPlayer(player, "Nie udalo sie wyciagnac pojazdu. Odsun sie od przeszkod.", "error") return end
    local savedState = row.last_state and fromJSON(row.last_state) or {}
    local fuel = math.max(0, math.min(RPG_CONFIG.fuel.capacity, tonumber(savedState and savedState.fuel) or RPG_CONFIG.fuel.capacity))
    setElementInterior(vehicle, getElementInterior(player))
    setElementDimension(vehicle, getElementDimension(player))
    setElementHealth(vehicle, tonumber(row.condition_percent) and math.max(350, tonumber(row.condition_percent) * 10) or 1000)
    setElementData(vehicle, "farm:fuel", fuel, false)
    setVehiclePlateText(vehicle, ("FARM%04d"):format(tonumber(row.id) % 10000))
    setVehicleLocked(vehicle, false)
    setElementData(vehicle, "farm:vehicleId", tonumber(row.id), false)
    farmVehicleElements[slot] = { element = vehicle, accountId = tonumber(account.id), vehicleKey = vehicleKey }
    warpPedIntoVehicle(player, vehicle)
    setVehicleEngineState(vehicle, fuel > 0)
    notifyPlayer(player, row.name .. " is ready. Park it beside the field to get its harvest bonus.", "success")
end

local function storeFarmVehicle(player, account, vehicleKey)
    if not nearbyFarmPlot(player) then notifyPlayer(player, "Odstaw pojazd gospodarstwa przy polu.", "error") return end
    local slot = farmVehicleSlot(account.id, vehicleKey)
    local entry = farmVehicleElements[slot]
    if not entry or not isElement(entry.element) then notifyPlayer(player, "Ten pojazd nie jest wyciagniety.", "info") return end
    local occupied = getVehicleOccupant(entry.element, 0)
    if occupied and occupied ~= player then notifyPlayer(player, "Kierowca musi wysiasc przed odstawieniem pojazdu.", "error") return end
    local state = savedFarmVehicleState(entry.element)
    local result = awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, account.id, vehicleKey)
    if result == false then notifyPlayer(player, "Nie udalo sie zapisac pojazdu. Sprobuj ponownie.", "error") return end
    farmVehicleElements[slot] = nil
    destroyElement(entry.element)
    notifyPlayer(player, "Pojazd odstawiony do garazu gospodarstwa.", "success")
end

function refuelFarmVehicleFromStation(player, vehicle, liters, businessFuelStation, pricePerLiter)
	local entry = getFarmVehicleForPlayer(player, vehicle)
	local account = getAccountForPlayer(player)
	if not entry or not account or getPedOccupiedVehicle(player) ~= vehicle or getVehicleOccupant(vehicle, 0) ~= player then
		notifyPlayer(player, "Tankowac mozesz tylko prowadzony pojazd swojego gospodarstwa.", "error") return false
	end
	local currentFuel = math.max(0, math.min(RPG_CONFIG.fuel.capacity, tonumber(getElementData(vehicle, "farm:fuel")) or RPG_CONFIG.fuel.capacity))
	local precision = RPG_CONFIG.gameplay.vehicle.fuelPrecisionTenths
	liters = math.floor((tonumber(liters) or 0) * precision + 0.5) / precision
	liters = math.min(liters, RPG_CONFIG.fuel.capacity - currentFuel)
	if liters <= 0 then notifyPlayer(player, "Zbiornik jest juz pelny albo podano nieprawidlowa ilosc paliwa.", "info") return false end
	local unitPrice = tonumber(pricePerLiter) or RPG_CONFIG.fuel.pricePerLiter
	local total = math.ceil(liters * unitPrice)
	local newFuel = currentFuel + liters
	local state = fromJSON(savedFarmVehicleState(vehicle)) or {}
	state.fuel = newFuel
	local _, affected
	if businessFuelStation then
		local nearbyStation = type(getNearbyBusinessFuelStation) == "function" and getNearbyBusinessFuelStation(player)
		if not nearbyStation or tonumber(nearbyStation.id) ~= tonumber(businessFuelStation.id) then
			notifyPlayer(player, "Podejdz do dystrybutora tej stacji paliw.", "error") return false
		end
		_, affected = awaitQuery([[UPDATE accounts a
			JOIN farm_vehicle_fleet v ON v.account_id=a.id AND v.vehicle_key=?
			JOIN player_business_fuel_stations fs ON fs.location_id=?
			JOIN player_business_locations l ON l.id=fs.location_id AND l.status='open'
			JOIN player_businesses b ON b.id=fs.business_id AND b.status='active'
			JOIN player_business_finances f ON f.business_id=b.id
			SET a.money=a.money-?,fs.stock_liters=fs.stock_liters-?,f.balance_cents=f.balance_cents+?,v.last_state=?
			WHERE a.id=? AND a.money>=? AND fs.stock_liters>=?]], entry.vehicleKey, businessFuelStation.id,
			moneyToDatabase(total), liters, total, toJSON(state), account.id, moneyToDatabase(total), liters)
	else
		_, affected = awaitQuery([[UPDATE accounts a JOIN farm_vehicle_fleet v ON v.account_id=a.id AND v.vehicle_key=?
			SET a.money=a.money-?,v.last_state=? WHERE a.id=? AND a.money>=?]], entry.vehicleKey,
			moneyToDatabase(total), toJSON(state), account.id, moneyToDatabase(total))
	end
	if tonumber(affected or 0) < 1 then
		if businessFuelStation then
			local stockRows = awaitQuery("SELECT stock_liters FROM player_business_fuel_stations WHERE location_id=? LIMIT 1", businessFuelStation.id)
			if tonumber(stockRows and stockRows[1] and stockRows[1].stock_liters or 0) < liters then
				notifyPlayer(player, "Stacja nie ma wystarczajacej ilosci paliwa.", "error")
			else notifyPlayer(player, "Brakuje gotowki albo pojazd zmienil wlasciciela.", "error") end
		else notifyPlayer(player, "Brakuje gotowki albo pojazd zmienil wlasciciela.", "error") end
		return false
	end
	setElementData(vehicle, "farm:fuel", newFuel, false)
	if businessFuelStation then
		local _, _, transactionId = awaitQuery([[INSERT INTO player_business_fuel_transactions
			(location_id,business_id,customer_account_id,vehicle_id,liters,unit_price_cents,total_cents)
			VALUES (?,?,?,NULL,?,?,?)]], businessFuelStation.id, businessFuelStation.businessId, account.id, liters, unitPrice, total)
		if tonumber(transactionId) and type(recordBusinessShiftTask) == "function" then
			recordBusinessShiftTask(account.id, businessFuelStation.businessId, "fuel_sale", transactionId, businessFuelStation.id)
		end
		awaitQuery([[INSERT INTO player_business_finance_transactions
			(business_id,account_id,counterparty_account_id,transaction_type,amount_cents,memo)
			VALUES (?,NULL,?,'sale',?,'Farm vehicle fuel sale')]], businessFuelStation.businessId, account.id, total)
		businessFuelStation.fuelStockLiters = math.max(0, (tonumber(businessFuelStation.fuelStockLiters) or 0) - liters)
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - total)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -total, "tankowanie pojazdu gospodarstwa")
	triggerClientEvent(player, "rpg:vehicleFuel", resourceRoot, newFuel, RPG_CONFIG.fuel.capacity, unitPrice)
	trackAchievementProgress(player, "refuel", 1)
	notifyPlayer(player, ("Zatankowano %.1f l za %s zl."):format(liters, moneyToDatabase(total)), "success")
	return true
end

local function repairFarmMachine(player, account, vehicleKey)
    if not nearbyFarmPlot(player) then notifyPlayer(player, "Naprawa sprzetu jest dostepna na farmie.", "error") return end
    local definition = farmVehicleTypes[vehicleKey] or farmVehicleTypes.tractor
    vehicleKey = farmVehicleTypes[vehicleKey] and vehicleKey or "tractor"
    local price = vehicleKey == "combine" and 75000 or vehicleKey == "farm_truck" and 50000 or 25000
    local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_machinery m ON m.account_id=a.id AND m.machine_key=?
        SET a.money=a.money-?,m.condition_percent=100 WHERE a.id=? AND a.money>=? AND m.condition_percent<100]],
        vehicleKey, moneyToDatabase(price), account.id, moneyToDatabase(price))
    if tonumber(affected or 0) < 2 then notifyPlayer(player, "Maszyna nie wymaga naprawy albo brakuje srodkow.", "error") return end
    account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
    setPlayerMoney(player, math.floor(account.moneyCents / 100))
    triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "naprawa pojazdu gospodarstwa")
    local entry = farmVehicleElements[farmVehicleSlot(account.id, vehicleKey)]
    if entry and isElement(entry.element) then setElementHealth(entry.element, 1000) end
    notifyPlayer(player, definition.name .. " naprawiony.", "success")
end

local function upgradeFarmVehicle(player, account, vehicleKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Ulepszenia maszyn wykonasz przy swojej farmie.", "error") return end
	local definition = farmVehicleTypes[vehicleKey]
	if not definition then return end
	local rows = awaitQuery([[SELECT m.upgrade_level FROM farm_machinery m
		JOIN farm_vehicle_fleet f ON f.account_id=m.account_id AND f.vehicle_key=m.machine_key
		WHERE m.account_id=? AND m.machine_key=? LIMIT 1]], account.id, vehicleKey)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "Najpierw kup te maszyne.", "info") return end
	local currentLevel = math.max(1, tonumber(row.upgrade_level) or 1)
	if currentLevel >= 5 then notifyPlayer(player, "Ta maszyna ma juz maksymalny 5. poziom.", "info") return end
	local skillKey = vehicleKey == "farm_truck" and "farm_logistics" or "farming"
	if getPlayerSkillLevel(player, skillKey) < currentLevel then
		notifyPlayer(player, ("Rozwin umiejetnosc %s do poziomu %d, aby kupic ulepszenie.")
			:format(skillKey == "farm_logistics" and "logistyka rolna" or "rolnictwo", currentLevel), "info")
		return
	end
	local price = math.floor(definition.price * (0.18 + currentLevel * 0.06))
	local _, affected = awaitQuery([[UPDATE accounts a
		JOIN farm_machinery m ON m.account_id=a.id AND m.machine_key=?
		JOIN farm_vehicle_fleet f ON f.account_id=m.account_id AND f.vehicle_key=m.machine_key
		SET a.money=a.money-?,m.upgrade_level=m.upgrade_level+1
		WHERE a.id=? AND a.money>=? AND m.upgrade_level=? AND m.upgrade_level<5]],
		vehicleKey, moneyToDatabase(price), account.id, moneyToDatabase(price), currentLevel)
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotowki albo poziom maszyny wlasnie sie zmienil.", "error") return end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "ulepszenie maszyny farmy")
	grantPlayerSkillExperience(player, skillKey, 18)
	grantPlayerSkillExperience(player, "vehicle_maintenance", 8)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	notifyPlayer(player, ("Ulepszono %s do poziomu %d. Efekt jest aktywny przy kolejnej pracy maszyny.")
		:format(definition.name, currentLevel + 1), "success")
end

advanceFarmProduction = function(accountId)
	awaitQuery("UPDATE farm_building_queues SET status='ready' WHERE account_id=? AND status='processing' AND completes_at<=NOW()", accountId)
	for _, building in ipairs(farmBuildings) do
		local active = awaitQuery("SELECT id FROM farm_building_queues WHERE account_id=? AND building_key=? AND status='processing' LIMIT 1", accountId, building.key)
		if not active or not active[1] then
			awaitQuery([[UPDATE farm_building_queues SET status='processing',started_at=NOW(),completes_at=NOW()+INTERVAL duration_seconds SECOND
				WHERE account_id=? AND building_key=? AND status='queued' ORDER BY id LIMIT 1]], accountId, building.key)
		end
	end
end

local function buyFarmBuilding(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Podejdź do farmy, aby kupić budynek.", "error") return end
	local building
	for _, entry in ipairs(farmBuildings) do if entry.key == key then building = entry break end end
	if not building then return end
	if (tonumber(account.level) or 1) < building.level then notifyPlayer(player, ("Ten budynek wymaga poziomu %d."):format(building.level), "info") return end
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(building.price), account.id, moneyToDatabase(building.price))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje gotówki na budynek.", "error") return end
	local result, buildingAffected = awaitQuery("INSERT IGNORE INTO farm_production_buildings (account_id,building_key,queue_slots) VALUES (?,?,?)", account.id, building.key, building.slots)
	if result == false or tonumber(buildingAffected or 0) ~= 1 then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(building.price), account.id)
		notifyPlayer(player, "Masz już ten budynek; zwrócono opłatę.", "info")
		return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - building.price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -building.price, "budynek farmy")
	if building.key == "greenhouse" then
		notifyPlayer(player, "Kupiono szklarnie. Mozesz teraz sadzic rosliny poza sezonem; ulepszenia zwiekszaja plon.", "success")
		return
	end
	notifyPlayer(player, "Kupiono: " .. building.name .. ". Możesz uruchamiać receptury w panelu farmy.", "success")
end

local function upgradeFarmBuilding(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Ulepszanie jest dostępne na farmie.", "error") return end
	local building
	for _, entry in ipairs(farmBuildings) do if entry.key == key then building = entry break end end
	if not building then return end
	local rows = awaitQuery("SELECT level,queue_slots FROM farm_production_buildings WHERE account_id=? AND building_key=? LIMIT 1", account.id, key)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "Najpierw kup ten budynek.", "error") return end
	local slots = tonumber(row.queue_slots) or 2
	if slots >= 5 then notifyPlayer(player, "Budynek ma już maksymalnie 5 miejsc w kolejce.", "info") return end
	local price = building.upgrade * math.max(1, slots - 1)
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_production_buildings b ON b.account_id=a.id AND b.building_key=?
		SET a.money=a.money-?,b.queue_slots=b.queue_slots+1,b.level=b.level+1
		WHERE a.id=? AND a.money>=? AND b.queue_slots<5]], key, moneyToDatabase(price), account.id, moneyToDatabase(price))
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotówki albo budynek zmienił się. Odśwież panel.", "error") return end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "rozbudowa budynku farmy")
	notifyPlayer(player, "Dodano miejsce w kolejce produkcyjnej.", "success")
end

local function startFarmProduction(player, account, productKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Produkcje uruchomisz przy budynkach farmy.", "error") return end
	local rows = awaitQuery([[SELECT p.*,b.queue_slots,b.level AS building_level,a.level AS account_level,
		COALESCE(m.mastery_level,0) AS mastery_level
		FROM farm_products p JOIN farm_production_buildings b ON b.account_id=? AND b.building_key=p.building_key
		LEFT JOIN farm_building_mastery m ON m.account_id=b.account_id AND m.building_key=b.building_key
		JOIN accounts a ON a.id=b.account_id WHERE p.product_key=? AND p.enabled=1 LIMIT 1]], account.id, productKey)
	local recipe = rows and rows[1]
	if not recipe or (tonumber(account.level) or 1) < tonumber(recipe.minimum_level) then notifyPlayer(player, "Brak budynku lub poziomu wymaganego przez recepture.", "error") return end
	local count = awaitQuery([[SELECT COUNT(*) AS total FROM farm_building_queues WHERE account_id=? AND building_key=? AND status IN ('queued','processing')]], account.id, recipe.building_key)
	if tonumber(count and count[1] and count[1].total or 0) >= tonumber(recipe.queue_slots) then notifyPlayer(player, "Kolejka tego budynku jest pelna.", "error") return end
	local ingredientRows = awaitQuery([[SELECT item_name,crop_key,quantity FROM farm_product_ingredients WHERE product_key=? ORDER BY sort_order,id]], recipe.product_key)
	if ingredientRows == false then notifyPlayer(player, "Nie udalo sie odczytac skladu receptury. Sprobuj ponownie.", "error") return end
	if not ingredientRows or #ingredientRows == 0 then
		ingredientRows = { { item_name = recipe.input_item, crop_key = recipe.input_crop_key, quantity = recipe.input_quantity } }
	end
	local reservedIngredients = {}
	local function restoreIngredients(ingredients)
		for _, ingredient in ipairs(ingredients) do
			awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?)
				ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, ingredient.item_name, ingredient.quantity)
			if ingredient.crop_key then
				local _, restored = awaitQuery([[UPDATE farm_storage SET quantity=quantity+?
					WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=?]], ingredient.quantity, account.id, ingredient.crop_key)
				if tonumber(restored or 0) ~= 1 then
					awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity)
						VALUES (?,'blueberry_acres',?,?) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]],
						account.id, ingredient.crop_key, ingredient.quantity)
				end
			end
		end
	end
	for _, ingredient in ipairs(ingredientRows) do
		local quantity = math.max(1, math.floor(tonumber(ingredient.quantity) or 0))
		local item = { item_name = tostring(ingredient.item_name or ""), crop_key = ingredient.crop_key, quantity = quantity }
		if item.crop_key then
			local _, inventoryAffected = awaitQuery([[UPDATE inventory_items SET amount=amount-?
				WHERE account_id=? AND item_name=? AND amount>=?]], quantity, account.id, item.item_name, quantity)
			if tonumber(inventoryAffected or 0) ~= 1 then
				restoreIngredients(reservedIngredients)
				notifyPlayer(player, "Brakuje skladnikow w ekwipunku lub magazynie farmy.", "error") return
			end
			local _, storageAffected = awaitQuery([[UPDATE farm_storage SET quantity=quantity-?
				WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity>=?]], quantity, account.id, item.crop_key, quantity)
			if tonumber(storageAffected or 0) ~= 1 then
				awaitQuery([[UPDATE inventory_items SET amount=amount+? WHERE account_id=? AND item_name=?]], quantity, account.id, item.item_name)
				restoreIngredients(reservedIngredients)
				notifyPlayer(player, "Brakuje skladnikow w ekwipunku lub magazynie farmy.", "error") return
			end
		else
			local _, affected = awaitQuery([[UPDATE inventory_items SET amount=amount-?
				WHERE account_id=? AND item_name=? AND amount>=?]], quantity, account.id, item.item_name, quantity)
			if tonumber(affected or 0) ~= 1 then
				restoreIngredients(reservedIngredients)
				notifyPlayer(player, "Brakuje skladnikow w ekwipunku lub magazynie farmy.", "error") return
			end
		end
		reservedIngredients[#reservedIngredients + 1] = item
	end
	local inputQty, inputItem = tonumber(recipe.input_quantity), recipe.input_item
	local masteryLevel = math.min(3, tonumber(recipe.mastery_level) or 0)
	local skillLevel = getPlayerSkillLevel(player, farmProductionSkill(recipe.building_key))
	local skillSpeedBonus = math.min(9, math.floor(math.max(0, skillLevel - 1) / 5))
	local productionBonus = masteryLevel * 3 + skillSpeedBonus
	local productionSeconds = math.max(15, math.floor((tonumber(recipe.production_seconds) or 15) * (1 - productionBonus / 100)))
	local inserted, _, queueId = awaitQuery([[INSERT INTO farm_building_queues
		(account_id,building_key,product_key,input_item,input_crop_key,input_quantity,output_item,output_quantity,duration_seconds,status)
		VALUES (?,?,?,?,?,?,?,?,?,'queued')]], account.id, recipe.building_key, recipe.product_key, inputItem,
		recipe.input_crop_key, inputQty, recipe.output_item, recipe.output_quantity, productionSeconds)
	if inserted == false or not tonumber(queueId) then
		restoreIngredients(reservedIngredients)
		notifyPlayer(player, "Nie udalo sie dodac zlecenia; skladniki zwrocono.", "error") return
	end
	local ingredientsSaved = true
	for _, ingredient in ipairs(reservedIngredients) do
		local result = awaitQuery([[INSERT INTO farm_building_queue_ingredients (queue_id,item_name,crop_key,quantity) VALUES (?,?,?,?)]],
			queueId, ingredient.item_name, ingredient.crop_key, ingredient.quantity)
		if result == false then ingredientsSaved = false break end
	end
	if not ingredientsSaved then
		awaitQuery("UPDATE farm_building_queues SET status='cancelled' WHERE id=? AND account_id=? AND status='queued'", queueId, account.id)
		awaitQuery("DELETE FROM farm_building_queue_ingredients WHERE queue_id=?", queueId)
		restoreIngredients(reservedIngredients)
		notifyPlayer(player, "Nie udalo sie zapisac skladu zlecenia; wszystkie skladniki zwrocono.", "error") return
	end
	for _, ingredient in ipairs(reservedIngredients) do
		account.inventory[ingredient.item_name] = math.max(0, (tonumber(account.inventory[ingredient.item_name]) or 0) - ingredient.quantity)
		if account.inventory[ingredient.item_name] == 0 then account.inventory[ingredient.item_name] = nil end
		if ingredient.crop_key then
			awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity=0", account.id, ingredient.crop_key)
		end
	end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	advanceFarmProduction(account.id)
	grantPlayerSkillExperience(player, farmProductionSkill(recipe.building_key), 5)
	notifyPlayer(player, "Dodano recepture do kolejki produkcyjnej.", "success")
end
local function collectFarmProduction(player, account, queueId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Produkty odbierzesz na farmie.", "error") return end
	local rows = awaitQuery("SELECT product_key,building_key,duration_seconds,output_item,output_quantity FROM farm_building_queues WHERE id=? AND account_id=? AND status='ready' LIMIT 1", queueId, account.id)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "Zlecenie nie jest gotowe do odbioru.", "info") return end
	local _, affected = awaitQuery("UPDATE farm_building_queues SET status='collected' WHERE id=? AND account_id=? AND status='ready'", queueId, account.id)
	if tonumber(affected or 0) ~= 1 then return end
	local result = awaitQuery("INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)", account.id, row.output_item, row.output_quantity)
	if result == false then
		awaitQuery("UPDATE farm_building_queues SET status='ready' WHERE id=? AND account_id=? AND status='collected'", queueId, account.id)
		notifyPlayer(player, "Nie udało się zapisać produktu. Zlecenie przywrócono.", "error") return
	end
	awaitQuery("INSERT INTO farm_processed_transactions (account_id,queue_id,product_key,action,quantity) VALUES (?,?,?,'collected',?)", account.id, queueId, row.product_key, row.output_quantity)
	local masteryRows = awaitQuery("SELECT production_seconds,mastery_level FROM farm_building_mastery WHERE account_id=? AND building_key=? LIMIT 1", account.id, row.building_key)
	local previousSeconds = tonumber(masteryRows and masteryRows[1] and masteryRows[1].production_seconds) or 0
	local addedSeconds = tonumber(row.duration_seconds) or 0
	local masteryLevel = previousSeconds + addedSeconds >= 72000 and 3 or previousSeconds + addedSeconds >= 18000 and 2 or previousSeconds + addedSeconds >= 3600 and 1 or 0
	local previousLevel = tonumber(masteryRows and masteryRows[1] and masteryRows[1].mastery_level) or 0
	local masteryBuildingName = row.building_key
	for _, building in ipairs(farmBuildings) do if building.key == row.building_key then masteryBuildingName = building.name break end end
	awaitQuery([[INSERT INTO farm_building_mastery (account_id,building_key,production_seconds,completed_jobs,mastery_level)
		VALUES (?,?,?,1,?) ON DUPLICATE KEY UPDATE production_seconds=production_seconds+VALUES(production_seconds),
		completed_jobs=completed_jobs+1,mastery_level=GREATEST(mastery_level,VALUES(mastery_level))]],
		account.id, row.building_key, addedSeconds, masteryLevel)
	account.inventory[row.output_item] = (tonumber(account.inventory[row.output_item]) or 0) + tonumber(row.output_quantity)
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	advanceFarmProduction(account.id)
	local productionSkill = farmProductionSkill(row.building_key)
	grantPlayerSkillExperience(player, productionSkill, tonumber(row.output_quantity) * 3)
	if productionSkill ~= "food_processing" then
		grantPlayerSkillExperience(player, "food_processing", math.max(1, tonumber(row.output_quantity) or 1) * 2)
	end
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	if recordWorkJobProgress then recordWorkJobProgress(player, "farm_processor", 1) end
	trackAchievementProgress(player, "farm", tonumber(row.output_quantity))
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_production", 1) end
	if masteryLevel > previousLevel then
		notifyPlayer(player, ("Odebrano produkt. %s zdobywa %d. poziom mistrzostwa (%d%% szybsza produkcja)."):format(masteryBuildingName, masteryLevel, masteryLevel * 3), "success")
	else
		notifyPlayer(player, "Odebrano gotowy produkt do ekwipunku.", "success")
	end
end

local function sellFarmProduct(player, account, productKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Przetworzone produkty sprzedasz na farmie.", "error") return end
	local rows = awaitQuery("SELECT name,building_key,output_item,market_price_cents FROM farm_products WHERE product_key=? AND enabled=1 LIMIT 1", productKey)
	local recipe = rows and rows[1]
	if not recipe then return end
	local quantity = math.min(1000, math.max(0, tonumber(account.inventory[recipe.output_item]) or 0))
	if quantity < 1 then notifyPlayer(player, "Nie masz tego produktu w ekwipunku.", "error") return end
	local total = math.floor(quantity * tonumber(recipe.market_price_cents) * getPlayerSkillRewardMultiplier(player, farmProductionSkill(recipe.building_key)))
	local _, affected = awaitQuery([[UPDATE accounts a JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		SET a.money=a.money+?,i.amount=i.amount-? WHERE a.id=? AND i.amount>=?]], recipe.output_item, moneyToDatabase(total), quantity, account.id, quantity)
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Produkt został już sprzedany lub zmienił się stan ekwipunku.", "error") return end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, recipe.output_item)
	awaitQuery("INSERT INTO farm_processed_transactions (account_id,product_key,action,quantity,amount_cents) VALUES (?,?,'market_sale',?,?)", account.id, productKey, quantity, total)
	account.moneyCents = (tonumber(account.moneyCents) or 0) + total
	account.inventory[recipe.output_item] = nil
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, total, "sprzedaż produktów farmy")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	notifyPlayer(player, ("Sprzedano %d × %s."):format(quantity, recipe.name), "success")
end

local function buyLivestockBuilding(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Podejdz do farmy, aby kupic budynek hodowlany.", "error") return end
	local definition = farmLivestockBuildings[key]
	if not definition then return end
	if (tonumber(account.level) or 1) < definition.minimumLevel then notifyPlayer(player, ("Ten budynek wymaga poziomu %d."):format(definition.minimumLevel), "info") return end
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(definition.price), account.id, moneyToDatabase(definition.price))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje gotowki na budynek hodowlany.", "error") return end
	local result, inserted = awaitQuery("INSERT IGNORE INTO farm_livestock_buildings (account_id,building_key,capacity) VALUES (?,?,?)", account.id, key, definition.capacity)
	if result == false or tonumber(inserted or 0) ~= 1 then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(definition.price), account.id)
		notifyPlayer(player, "Budynek juz istnieje albo zapis sie nie powiodl. Oplata zostala zwrocona.", "info") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - definition.price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -definition.price, "budynek hodowlany")
	notifyPlayer(player, "Kupiono budynek hodowlany. Mozesz teraz kupic zwierzeta.", "success")
end

local function upgradeLivestockBuilding(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Rozbudowa hodowli jest dostepna na farmie.", "error") return end
	local definition = farmLivestockBuildings[key]
	if not definition then return end
	local rows = awaitQuery("SELECT level,capacity FROM farm_livestock_buildings WHERE account_id=? AND building_key=? LIMIT 1", account.id, key)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "Najpierw kup ten budynek.", "error") return end
	local capacity, price = tonumber(row.capacity) or definition.capacity, definition.upgradePrice * math.max(1, tonumber(row.level) or 1)
	if capacity >= 12 then notifyPlayer(player, "Budynek ma juz maksymalna pojemnosc 12 zwierzat.", "info") return end
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_livestock_buildings b ON b.account_id=a.id AND b.building_key=?
		SET a.money=a.money-?,b.capacity=LEAST(12,b.capacity+2),b.level=b.level+1 WHERE a.id=? AND a.money>=? AND b.capacity<12]],
		key, moneyToDatabase(price), account.id, moneyToDatabase(price))
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotowki albo budynek zmienil sie.", "error") return end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "rozbudowa hodowli")
	notifyPlayer(player, "Pojemnosc budynku zwiekszona o dwa miejsca.", "success")
end

local function buyFarmAnimal(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Podejdz do farmy, aby kupic zwierze.", "error") return end
	local definition = farmAnimalTypes[key]
	if not definition or (tonumber(account.level) or 1) < definition.minimumLevel then notifyPlayer(player, "Brak wymaganego poziomu dla tego zwierzecia.", "info") return end
	local rows = awaitQuery([[SELECT b.id,b.capacity,COUNT(a.id) AS animal_count,
		(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=b.id AND active.status IN ('pending','gestating','ready','collecting')) AS reserved_animal_slots
		FROM farm_livestock_buildings b
		LEFT JOIN farm_animals a ON a.building_id=b.id WHERE b.account_id=? AND b.building_key=? GROUP BY b.id]], account.id, definition.building)
	local building = rows and rows[1]
	if not building then notifyPlayer(player, "Najpierw kup odpowiedni budynek hodowlany.", "info") return end
	if (tonumber(building.animal_count) or 0) + (tonumber(building.reserved_animal_slots) or 0) >= (tonumber(building.capacity) or 0) then
		notifyPlayer(player, "Budynek jest pelny albo ma zarezerwowane miejsce na mlode. Rozbuduj go przed zakupem kolejnego zwierzecia.", "info") return
	end
	local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(definition.purchasePrice), account.id, moneyToDatabase(definition.purchasePrice))
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Brakuje gotowki na zakup zwierzecia.", "error") return end
	local result, _, animalId = awaitQuery([[INSERT INTO farm_animals (building_id,animal_key,sex,status)
		VALUES (?,?,IF(RAND()<0.5,'male','female'),'hungry')]], building.id, key)
	if result == false or not tonumber(animalId) then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(definition.purchasePrice), account.id)
		notifyPlayer(player, "Nie udalo sie kupic zwierzecia. Oplata zostala zwrocona.", "error") return
	end
	awaitQuery("INSERT INTO farm_livestock_transactions (account_id,building_id,animal_key,action,quantity) VALUES (?,?,?,'purchased',1)", account.id, building.id, key)
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - definition.purchasePrice)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -definition.purchasePrice, "zakup zwierzecia")
	notifyPlayer(player, "Zwierze kupione. Nakarm je plonami, aby rozpoczac produkcje.", "success")
end

local function sellFarmAnimal(player, account, animalId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Sprzedaz zwierzat jest dostepna na farmie.", "error") return end
	animalId = math.floor(tonumber(animalId) or 0)
	if animalId < 1 then return end
	local rows = awaitQuery([[SELECT animal.id,animal.animal_key,animal.sex,animal.status,building.id AS building_id
		FROM farm_animals animal JOIN farm_livestock_buildings building ON building.id=animal.building_id
		WHERE animal.id=? AND building.account_id=? LIMIT 1]], animalId, account.id)
	local row = rows and rows[1]
	if not row then notifyPlayer(player, "To zwierze nie nalezy do Twojej hodowli.", "error") return end
	if row.status ~= "hungry" then notifyPlayer(player, "Sprzedac mozna tylko glodne zwierze. Najpierw odbierz gotowy produkt albo poczekaj na zakonczenie produkcji.", "info") return end
	local animal = farmAnimalTypes[tostring(row.animal_key)]
	if not animal then return end
	if row.status == "breeding" then notifyPlayer(player, "Zwierze bierze udzial w rozrodzie i nie moze byc sprzedane.", "info") return end
	if row.animal_key == "rabbit" then
		local legacyRows = awaitQuery([[SELECT id FROM farm_animal_breeding_orders
			WHERE building_id=? AND status IN ('pending','gestating','ready','collecting') AND parent_one_animal_id IS NULL LIMIT 1]], row.building_id)
		if legacyRows == false then notifyPlayer(player, "Nie udalo sie sprawdzic rozrodu krolikow.", "error") return end
		if legacyRows and legacyRows[1] then notifyPlayer(player, "Odbierz mlodego krolika przed sprzedaza pozostalych zwierzat.", "info") return end
	end
	local refundCents = math.max(1, math.floor((tonumber(animal.purchasePrice) or 0) * 0.4))
	local saleResult, _, saleId = awaitQuery([[INSERT INTO farm_animal_sales (account_id,building_id,animal_key,refund_cents)
		VALUES (?,?,?,?)]], account.id, row.building_id, row.animal_key, refundCents)
	if saleResult == false or not tonumber(saleId) then notifyPlayer(player, "Nie udalo sie zapisac sprzedazy zwierzecia.", "error") return end
	local _, credited = awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(refundCents), account.id)
	if tonumber(credited or 0) ~= 1 then
		awaitQuery("DELETE FROM farm_animal_sales WHERE id=? AND account_id=?", saleId, account.id)
		notifyPlayer(player, "Nie udalo sie wyplacic wartosci zwierzecia.", "error")
		return
	end
	local _, removed = awaitQuery([[DELETE animal FROM farm_animals animal
		JOIN farm_livestock_buildings building ON building.id=animal.building_id
		WHERE animal.id=? AND animal.status='hungry' AND building.account_id=?
		AND (animal.animal_key<>'rabbit' OR NOT EXISTS (
			SELECT 1 FROM farm_animal_breeding_orders active
			WHERE active.building_id=building.id AND active.status IN ('pending','gestating','ready','collecting') AND active.parent_one_animal_id IS NULL))]], animalId, account.id)
	if tonumber(removed or 0) ~= 1 then
		awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(refundCents), account.id, moneyToDatabase(refundCents))
		awaitQuery("DELETE FROM farm_animal_sales WHERE id=? AND account_id=?", saleId, account.id)
		notifyPlayer(player, "Stan zwierzecia zmienil sie. Sprzedaz anulowano.", "error")
		return
	end
	account.moneyCents = (tonumber(account.moneyCents) or 0) + refundCents
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, refundCents, "sprzedaz zwierzecia")
	grantPlayerSkillExperience(player, "animal_husbandry", 2)
	notifyPlayer(player, ("Sprzedano %s za %s zl. Zwolniono miejsce w budynku."):format(animal.name, moneyToDatabase(refundCents)), "success")
end

local function listFarmAnimalOnMarket(player, account, data)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Zwierze wystawisz na gieldzie farmy.", "error") return end
	local animalId = math.floor(tonumber(data.animalId) or 0)
	local priceCents = math.floor(tonumber(data.priceCents) or 0)
	if animalId < 1 then return end
	local rows = awaitQuery([[SELECT animal.id,animal.animal_key,animal.sex,animal.status,building.id AS building_id
		FROM farm_animals animal JOIN farm_livestock_buildings building ON building.id=animal.building_id
		WHERE animal.id=? AND building.account_id=? LIMIT 1]], animalId, account.id)
	local row = rows and rows[1]
	if not row or row.status ~= "hungry" then notifyPlayer(player, "Na gielde wystawisz tylko glodne zwierze ze swojej hodowli.", "error") return end
	local animal = farmAnimalTypes[tostring(row.animal_key)]
	if not animal then return end
	local minimumPrice = math.max(1, math.floor((tonumber(animal.purchasePrice) or 0) * 0.5))
	local maximumPrice = math.max(minimumPrice, math.floor((tonumber(animal.purchasePrice) or 0) * 5))
	if priceCents < minimumPrice or priceCents > maximumPrice then
		notifyPlayer(player, ("Cena zwierzecia musi wynosic od %s do %s zl."):format(moneyToDatabase(minimumPrice), moneyToDatabase(maximumPrice)), "error")
		return
	end
	local activeRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_animal_market_listings WHERE seller_account_id=? AND status IN ('pending','open')", account.id)
	if tonumber(activeRows and activeRows[1] and activeRows[1].total or 0) >= 5 then notifyPlayer(player, "Mozesz miec maksymalnie 5 aktywnych ofert zwierzat.", "info") return end
	if row.animal_key == "rabbit" then
		local breedingRows = awaitQuery("SELECT id FROM farm_animal_breeding_orders WHERE building_id=? AND status IN ('pending','gestating','ready','collecting') LIMIT 1", row.building_id)
		if breedingRows == false then notifyPlayer(player, "Nie udalo sie sprawdzic rozrodu krolikow.", "error") return end
		if breedingRows and breedingRows[1] then notifyPlayer(player, "Nie wystawisz krolika podczas aktywnego rozrodu.", "info") return end
	end
	local inserted, _, listingId = awaitQuery([[INSERT INTO farm_animal_market_listings
		(seller_account_id,source_building_id,animal_key,animal_sex,asking_price_cents,status) VALUES (?,?,?,?,?,'pending')]],
		account.id, row.building_id, row.animal_key, row.sex, priceCents)
	if inserted == false or not tonumber(listingId) then notifyPlayer(player, "Nie udalo sie zapisac oferty.", "error") return end
	local _, removed = awaitQuery([[DELETE animal FROM farm_animals animal
		JOIN farm_livestock_buildings building ON building.id=animal.building_id
		WHERE animal.id=? AND animal.status='hungry' AND building.account_id=?
		AND (animal.animal_key<>'rabbit' OR NOT EXISTS (
			SELECT 1 FROM farm_animal_breeding_orders active
			WHERE active.building_id=building.id AND active.status IN ('pending','gestating','ready','collecting') AND active.parent_one_animal_id IS NULL))]], animalId, account.id)
	if tonumber(removed or 0) ~= 1 then
		awaitQuery("UPDATE farm_animal_market_listings SET status='cancelled',completed_at=NOW() WHERE id=? AND seller_account_id=? AND status='pending'", listingId, account.id)
		notifyPlayer(player, "Stan zwierzecia zmienil sie. Oferta nie zostala wystawiona.", "error")
		return
	end
	local _, published = awaitQuery("UPDATE farm_animal_market_listings SET status='open' WHERE id=? AND seller_account_id=? AND status='pending'", listingId, account.id)
	if tonumber(published or 0) ~= 1 then
		awaitQuery("INSERT INTO farm_animals (building_id,animal_key,sex,status) VALUES (?,?,?, 'hungry')",
			row.building_id, row.animal_key, row.sex)
		awaitQuery("UPDATE farm_animal_market_listings SET status='cancelled',completed_at=NOW() WHERE id=? AND seller_account_id=? AND status='pending'", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie opublikowac oferty. Zwierze wrocilo do hodowli.", "error")
		return
	end
	notifyPlayer(player, ("Wystawiono %s na gieldzie za %s zl."):format(animal.name, moneyToDatabase(priceCents)), "success")
end

local function buyFarmAnimalMarketListing(player, account, listingId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Zwierze kupisz na gieldzie farmy.", "error") return end
	listingId = math.floor(tonumber(listingId) or 0)
	if listingId < 1 then return end
	local rows = awaitQuery([[SELECT id,seller_account_id,source_building_id,animal_key,animal_sex,asking_price_cents
		FROM farm_animal_market_listings WHERE id=? AND status='open' LIMIT 1]], listingId)
	local listing = rows and rows[1]
	if not listing then notifyPlayer(player, "Ta oferta nie jest juz dostepna.", "info") return end
	if tonumber(listing.seller_account_id) == tonumber(account.id) then notifyPlayer(player, "Nie mozesz kupic wlasnej oferty.", "info") return end
	local animal = farmAnimalTypes[tostring(listing.animal_key)]
	if not animal then return end
	local buildingRows = awaitQuery([[SELECT b.id,b.capacity,COUNT(a.id) AS animal_count,
		(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=b.id AND active.status IN ('pending','gestating','ready','collecting')) AS reserved_animal_slots
		FROM farm_livestock_buildings b LEFT JOIN farm_animals a ON a.building_id=b.id
		WHERE b.account_id=? AND b.building_key=? GROUP BY b.id LIMIT 1]], account.id, animal.building)
	local building = buildingRows and buildingRows[1]
	if not building then notifyPlayer(player, "Najpierw kup odpowiedni budynek hodowlany.", "info") return end
	if (tonumber(building.animal_count) or 0) + (tonumber(building.reserved_animal_slots) or 0) >= (tonumber(building.capacity) or 0) then
		notifyPlayer(player, "Nie ma miejsca na zwierze. Rozbuduj budynek hodowlany.", "info") return
	end
	local _, claimed = awaitQuery([[UPDATE farm_animal_market_listings SET status='sold',buyer_account_id=?,completed_at=NOW()
		WHERE id=? AND status='open' AND seller_account_id<>?]], account.id, listingId, account.id)
	if tonumber(claimed or 0) ~= 1 then notifyPlayer(player, "Ktos kupil lub zmienil te oferte przed Toba.", "info") return end
	local price = tonumber(listing.asking_price_cents) or 0
	local _, charged = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(price), account.id, moneyToDatabase(price))
	if tonumber(charged or 0) ~= 1 then
		awaitQuery("UPDATE farm_animal_market_listings SET status='open',buyer_account_id=NULL,completed_at=NULL WHERE id=? AND status='sold' AND buyer_account_id=?", listingId, account.id)
		notifyPlayer(player, "Brakuje gotowki na zakup zwierzecia.", "error") return
	end
	local inserted, _, animalId = awaitQuery([[INSERT INTO farm_animals (building_id,animal_key,sex,status)
		VALUES (?,?,?,'hungry')]], building.id, listing.animal_key, listing.animal_sex)
	if inserted == false or not tonumber(animalId) then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(price), account.id)
		awaitQuery("UPDATE farm_animal_market_listings SET status='open',buyer_account_id=NULL,completed_at=NULL WHERE id=? AND status='sold' AND buyer_account_id=?", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie dodac zwierzecia. Oplata zostala zwrocona.", "error") return
	end
	local _, credited = awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(price), listing.seller_account_id)
	if tonumber(credited or 0) ~= 1 then
		awaitQuery("DELETE FROM farm_animals WHERE id=? AND building_id=?", animalId, building.id)
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(price), account.id)
		awaitQuery("UPDATE farm_animal_market_listings SET status='open',buyer_account_id=NULL,completed_at=NULL WHERE id=? AND status='sold' AND buyer_account_id=?", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie wyplacic sprzedawcy. Zakup cofnieto.", "error") return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "zakup zwierzecia od gracza")
	grantPlayerSkillExperience(player, "animal_husbandry", 5)
	local seller = getOnlinePlayerByAccountId(listing.seller_account_id)
	local sellerAccount = seller and getAccountForPlayer(seller)
	if seller and sellerAccount then
		sellerAccount.moneyCents = (tonumber(sellerAccount.moneyCents) or 0) + price
		setPlayerMoney(seller, math.floor(sellerAccount.moneyCents / 100))
		triggerClientEvent(seller, "rpg:moneyUpdated", resourceRoot, sellerAccount.moneyCents, price, "sprzedaz zwierzecia na gieldzie")
		notifyPlayer(seller, ("Sprzedano Twoje zwierze za %s zl."):format(moneyToDatabase(price)), "success")
	end
	notifyPlayer(player, ("Kupiono %s od gracza za %s zl."):format(animal.name, moneyToDatabase(price)), "success")
end

local function cancelFarmAnimalMarketListing(player, account, listingId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Oferte zwierzecia anulujesz na farmie.", "error") return end
	listingId = math.floor(tonumber(listingId) or 0)
	local rows = awaitQuery([[SELECT listing.id,listing.source_building_id,listing.animal_key,listing.animal_sex,building.capacity,
		COUNT(animal.id) AS animal_count,
		(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=building.id AND active.status IN ('pending','gestating','ready','collecting')) AS reserved_animal_slots
		FROM farm_animal_market_listings listing
		JOIN farm_livestock_buildings building ON building.id=listing.source_building_id AND building.account_id=listing.seller_account_id
		LEFT JOIN farm_animals animal ON animal.building_id=building.id
		WHERE listing.id=? AND listing.seller_account_id=? AND listing.status='open'
		GROUP BY listing.id,listing.source_building_id,listing.animal_key,listing.animal_sex,building.capacity,building.id LIMIT 1]], listingId, account.id)
	local listing = rows and rows[1]
	if not listing then notifyPlayer(player, "Nie znaleziono Twojej aktywnej oferty.", "info") return end
	if (tonumber(listing.animal_count) or 0) + (tonumber(listing.reserved_animal_slots) or 0) >= (tonumber(listing.capacity) or 0) then
		notifyPlayer(player, "W budynku nie ma miejsca na zwrot zwierzecia. Rozbuduj go przed anulowaniem oferty.", "info") return
	end
	local _, cancelled = awaitQuery("UPDATE farm_animal_market_listings SET status='cancelled',completed_at=NOW() WHERE id=? AND seller_account_id=? AND status='open'", listingId, account.id)
	if tonumber(cancelled or 0) ~= 1 then notifyPlayer(player, "Oferta zostala juz kupiona lub anulowana.", "info") return end
	local inserted = awaitQuery("INSERT INTO farm_animals (building_id,animal_key,sex,status) VALUES (?,?,?, 'hungry')",
		listing.source_building_id, listing.animal_key, listing.animal_sex)
	if inserted == false then
		awaitQuery("UPDATE farm_animal_market_listings SET status='open',completed_at=NULL WHERE id=? AND seller_account_id=? AND status='cancelled'", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie zwrocic zwierzecia. Oferta pozostaje aktywna.", "error") return
	end
	notifyPlayer(player, "Oferta anulowana. Zwierze wrocilo do budynku hodowlanego.", "success")
end

local function startFarmAnimalBreeding(player, account, buildingKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Rozrod jest dostepny na farmie.", "error") return end
	local buildingDefinition = farmLivestockBuildings[tostring(buildingKey or "")]
	local animal = buildingDefinition and farmAnimalTypes[buildingDefinition.animal]
	local breeding = animal and animal.breeding
	if not buildingDefinition or not animal or not breeding then return end
	local buildingRows = awaitQuery([[SELECT b.id,b.capacity,COUNT(a.id) AS animal_count,
		(SELECT COUNT(*) FROM farm_animal_breeding_orders active WHERE active.building_id=b.id AND active.status IN ('pending','gestating','ready','collecting')) AS reserved_slots
		FROM farm_livestock_buildings b LEFT JOIN farm_animals a ON a.building_id=b.id
		WHERE b.account_id=? AND b.building_key=? GROUP BY b.id LIMIT 1]], account.id, buildingKey)
	local building = buildingRows and buildingRows[1]
	if not building then notifyPlayer(player, "Najpierw kup odpowiedni budynek hodowlany.", "info") return end
	if (tonumber(building.animal_count) or 0) + (tonumber(building.reserved_slots) or 0) >= (tonumber(building.capacity) or 0) then
		notifyPlayer(player, "Zostaw wolne miejsce na mlode zwierze.", "info") return
	end
	local activeRows = awaitQuery("SELECT id FROM farm_animal_breeding_orders WHERE building_id=? AND status IN ('pending','gestating','ready','collecting') LIMIT 1", building.id)
	if activeRows == false then notifyPlayer(player, "Nie udalo sie sprawdzic kolejki rozrodu.", "error") return end
	if activeRows and activeRows[1] then notifyPlayer(player, "W tym budynku trwa juz rozrod. Odbierz mlode przed kolejnym.", "info") return end
	local parentRows = awaitQuery([[SELECT id,sex FROM farm_animals
		WHERE building_id=? AND animal_key=? AND status='hungry' AND TIMESTAMPDIFF(SECOND,created_at,NOW())>=?
		ORDER BY sex,id LIMIT 12]], building.id, buildingDefinition.animal, breeding.maturity)
	local female, male
	for _, row in ipairs(parentRows or {}) do
		if row.sex == "female" and not female then female = row.id end
		if row.sex == "male" and not male then male = row.id end
	end
	if not female or not male then
		notifyPlayer(player, ("Do rozrodu potrzebujesz dojrzalej samicy i samca (dojrzewanie: %d min). Zwierzeta w produkcji nie moga sie rozmnazac.")
			:format(math.ceil(breeding.maturity / 60)), "info")
		return
	end
	local _, locked = awaitQuery([[UPDATE farm_animals SET status='breeding'
		WHERE id IN (?,?) AND building_id=? AND animal_key=? AND status='hungry']], female, male, building.id, buildingDefinition.animal)
	if tonumber(locked or 0) ~= 2 then notifyPlayer(player, "Rodzice zmienili stan. Odswiez panel hodowli.", "info") return end
	local feedItem = tostring(breeding.feedItem)
	local feedCrop = tostring(breeding.feedCrop or "")
	local feedQuantity = math.max(1, math.floor(tonumber(breeding.feedQuantity) or 1))
	local cost = math.max(0, math.floor(tonumber(breeding.cost) or 0))
	-- Persist an unpaid reservation first. The debit and the pending -> gestating
	-- transition then happen in one SQL statement, so a resource restart cannot
	-- leave the player charged without a breeding order (or vice versa).
	local inserted, _, orderId = awaitQuery([[INSERT INTO farm_animal_breeding_orders
		(account_id,building_id,parent_one_animal_id,parent_two_animal_id,feed_item_name,feed_crop_key,feed_quantity,cost_cents,status,ready_at)
		SELECT ?,?,?,?,?,?,?,?,'pending',DATE_ADD(NOW(),INTERVAL ? SECOND)
		WHERE EXISTS (SELECT 1 FROM farm_animals f WHERE f.id=? AND f.status='breeding' AND f.building_id=?)
		AND EXISTS (SELECT 1 FROM farm_animals m WHERE m.id=? AND m.status='breeding' AND m.building_id=?)
		AND NOT EXISTS (SELECT 1 FROM farm_animal_breeding_orders active WHERE active.building_id=? AND active.status IN ('pending','gestating','ready','collecting'))]],
		account.id, building.id, female, male, feedItem, feedCrop, feedQuantity, cost, breeding.gestation,
		female, building.id, male, building.id, building.id)
	if inserted == false or not tonumber(orderId) then
		-- INSERT may have reached MySQL even if its response was lost. It is
		-- harmless to cancel a still-unpaid reservation found by its parent pair.
		local pendingRows = awaitQuery([[SELECT id FROM farm_animal_breeding_orders
			WHERE account_id=? AND building_id=? AND parent_one_animal_id=? AND parent_two_animal_id=? AND status='pending'
			ORDER BY id DESC LIMIT 1]], account.id, building.id, female, male)
		if pendingRows and pendingRows[1] then
			awaitQuery("UPDATE farm_animal_breeding_orders SET status='cancelled' WHERE id=? AND status='pending'", pendingRows[1].id)
		end
		awaitQuery("UPDATE farm_animals SET status='hungry' WHERE id IN (?,?) AND status='breeding'", female, male)
		notifyPlayer(player, "Nie udalo sie zarezerwowac rozrodu. Nie pobrano oplaty ani paszy.", "error")
		return
	end
	local debitResult, affected
	if feedCrop ~= "" then
		debitResult, affected = awaitQuery([[UPDATE accounts a
			JOIN farm_animal_breeding_orders o ON o.account_id=a.id AND o.id=? AND o.status='pending'
			JOIN farm_storage s ON s.account_id=a.id AND s.region_key='blueberry_acres' AND s.crop_key=?
			JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
			SET a.money=a.money-?,s.quantity=s.quantity-?,i.amount=i.amount-?,o.status='gestating'
			WHERE a.id=? AND a.money>=? AND s.quantity>=? AND i.amount>=?
			AND EXISTS (SELECT 1 FROM farm_animals f WHERE f.id=o.parent_one_animal_id AND f.status='breeding' AND f.building_id=o.building_id)
			AND EXISTS (SELECT 1 FROM farm_animals m WHERE m.id=o.parent_two_animal_id AND m.status='breeding' AND m.building_id=o.building_id)]],
			orderId, feedCrop, feedItem, moneyToDatabase(cost), feedQuantity, feedQuantity, account.id,
			moneyToDatabase(cost), feedQuantity, feedQuantity)
	else
		debitResult, affected = awaitQuery([[UPDATE accounts a
			JOIN farm_animal_breeding_orders o ON o.account_id=a.id AND o.id=? AND o.status='pending'
			JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
			SET a.money=a.money-?,i.amount=i.amount-?,o.status='gestating'
			WHERE a.id=? AND a.money>=? AND i.amount>=?
			AND EXISTS (SELECT 1 FROM farm_animals f WHERE f.id=o.parent_one_animal_id AND f.status='breeding' AND f.building_id=o.building_id)
			AND EXISTS (SELECT 1 FROM farm_animals m WHERE m.id=o.parent_two_animal_id AND m.status='breeding' AND m.building_id=o.building_id)]],
			orderId, feedItem, moneyToDatabase(cost), feedQuantity, account.id, moneyToDatabase(cost), feedQuantity)
	end
	local settled = debitResult ~= false and tonumber(affected or 0) >= (feedCrop ~= "" and 4 or 3)
	if not settled and debitResult == false then
		-- A lost DB response is ambiguous: inspect the durable state before deciding
		-- whether resources were consumed. Never issue a speculative refund.
		local stateRows = awaitQuery("SELECT status FROM farm_animal_breeding_orders WHERE id=? AND account_id=? LIMIT 1", orderId, account.id)
		if stateRows and stateRows[1] and stateRows[1].status == "gestating" then
			settled = true
		elseif stateRows and stateRows[1] and stateRows[1].status == "pending" then
			awaitQuery("UPDATE farm_animal_breeding_orders SET status='cancelled' WHERE id=? AND account_id=? AND status='pending'", orderId, account.id)
			awaitQuery("UPDATE farm_animals SET status='hungry' WHERE id IN (?,?) AND status='breeding'", female, male)
			notifyPlayer(player, "Nie potwierdzono pobrania zasobow. Rezerwacja zostala anulowana bez oplaty.", "error")
			return
		else
			notifyPlayer(player, "Serwer sprawdza rozliczenie rozrodu. Odswiez panel za chwile.", "info")
			return
		end
	end
	if not settled then
		awaitQuery("UPDATE farm_animal_breeding_orders SET status='cancelled' WHERE id=? AND account_id=? AND status='pending'", orderId, account.id)
		awaitQuery("UPDATE farm_animals SET status='hungry' WHERE id IN (?,?) AND status='breeding'", female, male)
		notifyPlayer(player, ("Brakuje %d szt. paszy (%s) w ekwipunku%s oraz %s zl."):format(
			feedQuantity, feedItem, feedCrop ~= "" and " i silosie" or "", moneyToDatabase(cost)), "error")
		return
	end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - cost)
	account.inventory[feedItem] = math.max(0, (tonumber(account.inventory[feedItem]) or feedQuantity) - feedQuantity)
	if account.inventory[feedItem] == 0 then account.inventory[feedItem] = nil end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, feedItem)
	if feedCrop ~= "" then
		awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity=0", account.id, feedCrop)
		awaitQuery([[INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity)
			VALUES (?,'blueberry_acres',?,'consumed',?)]], account.id, feedCrop, feedQuantity)
	end
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -cost, "rozrod zwierzat")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "animal_husbandry", 4)
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_livestock", 1) end
	notifyPlayer(player, ("Rozpoczeto rozrod: %s. Odbierz mlode po %d min."):format(animal.name, math.ceil(breeding.gestation / 60)), "success")
end

local function collectFarmAnimalBreeding(player, account, buildingKey)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Mlode zwierze odbierzesz na farmie.", "error") return end
	local definition = farmLivestockBuildings[tostring(buildingKey or "")]
	local animal = definition and farmAnimalTypes[definition.animal]
	if not definition or not animal then return end
	advanceFarmBreeding(account.id)
	local rows = awaitQuery([[SELECT order_row.id,order_row.building_id,order_row.parent_one_animal_id,order_row.parent_two_animal_id,
		building.capacity,COUNT(owned.id) AS animal_count
		FROM farm_animal_breeding_orders order_row JOIN farm_livestock_buildings building ON building.id=order_row.building_id
		LEFT JOIN farm_animals owned ON owned.building_id=building.id
		WHERE order_row.account_id=? AND building.building_key=? AND order_row.status='ready'
		GROUP BY order_row.id,order_row.building_id,order_row.parent_one_animal_id,order_row.parent_two_animal_id,building.capacity
		ORDER BY order_row.id DESC LIMIT 1]], account.id, buildingKey)
	local order = rows and rows[1]
	if not order then notifyPlayer(player, "Mlode zwierze nie jest jeszcze gotowe.", "info") return end
	if tonumber(order.animal_count) >= tonumber(order.capacity) then
		notifyPlayer(player, "Budynek hodowlany jest pelny. Zrob miejsce przed odbiorem mlodego.", "info") return
	end
	local _, claimed = awaitQuery([[UPDATE farm_animal_breeding_orders SET status='collecting'
		WHERE id=? AND account_id=? AND status='ready']], order.id, account.id)
	if tonumber(claimed or 0) ~= 1 then notifyPlayer(player, "Odbior zostal juz rozpoczety. Odswiez panel za chwile.", "info") return end
	local inserted, _, animalId = awaitQuery([[INSERT INTO farm_animals (building_id,animal_key,sex,status,birth_order_id)
		SELECT ?,?,IF(RAND()<0.5,'male','female'),'hungry',?
		FROM farm_animal_breeding_orders order_row
		WHERE order_row.id=? AND order_row.account_id=? AND order_row.status='collecting'
		ON DUPLICATE KEY UPDATE birth_order_id=VALUES(birth_order_id)]],
		order.building_id, definition.animal, order.id, order.id, account.id)
	if inserted == false then log("Farm offspring insert returned an error for breeding order " .. tostring(order.id), 2) end
	local childRows = awaitQuery("SELECT id,sex FROM farm_animals WHERE birth_order_id=? AND building_id=? LIMIT 1", order.id, order.building_id)
	if childRows == false then
		log("Farm offspring lookup failed after insert for breeding order " .. tostring(order.id), 2)
		notifyPlayer(player, "Potomstwo zapisano. Serwer dokonczy rozliczenie odbioru przy nastepnym odswiezeniu.", "info")
		return
	end
	local child = childRows and childRows[1]
	if not child then
		awaitQuery("UPDATE farm_animal_breeding_orders SET status='ready' WHERE id=? AND account_id=? AND status='collecting'", order.id, account.id)
		notifyPlayer(player, "Nie udalo sie potwierdzic potomstwa. Zlecenie pozostaje gotowe do odbioru.", "error")
		return
	end
	animalId = tonumber(child.id)
	local _, affected = awaitQuery([[UPDATE farm_animal_breeding_orders SET status='completed',produced_animal_id=?,completed_at=NOW()
		WHERE id=? AND account_id=? AND status='collecting']], animalId, order.id, account.id)
	if tonumber(affected or 0) ~= 1 then
		log("Farm offspring saved but breeding settlement is pending for order " .. tostring(order.id), 2)
		notifyPlayer(player, "Potomstwo zapisano; rozliczenie dokonczy sie przy odswiezeniu hodowli.", "info")
		return
	end
	if order.parent_one_animal_id and order.parent_two_animal_id then
		awaitQuery("UPDATE farm_animals SET status='hungry' WHERE id IN (?,?) AND building_id=? AND status='breeding'",
			order.parent_one_animal_id, order.parent_two_animal_id, order.building_id)
	end
	grantPlayerSkillExperience(player, "animal_husbandry", 18)
	trackAchievementProgress(player, "farm", 1)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_livestock", 1) end
	notifyPlayer(player, ("Odebrano mlode zwierze: %s (%s). Nakarm je, gdy dojrzeje."):format(animal.name,
		child.sex == "male" and "samiec" or "samica"), "success")
end

local function feedFarmAnimals(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Karmienie jest dostepne na farmie.", "error") return end
	local definition = farmLivestockBuildings[key]
	local animal = definition and farmAnimalTypes[definition.animal]
	if not animal then return end
	local rows = awaitQuery([[SELECT b.id,a.id AS animal_id FROM farm_livestock_buildings b JOIN farm_animals a ON a.building_id=b.id
		WHERE b.account_id=? AND b.building_key=? AND a.status='hungry' ORDER BY a.id LIMIT 12]], account.id, key)
	if not rows or #rows == 0 then notifyPlayer(player, "Nie ma glodnych zwierzat do nakarmienia.", "info") return end
	local ids, idValues = {}, {}
	for _, row in ipairs(rows) do ids[#ids + 1] = tostring(math.floor(tonumber(row.animal_id))); idValues[#idValues + 1] = tonumber(row.animal_id) end
	local quantity = #ids * animal.feedQuantity
	local deducted
	if animal.feedCrop then
		local _, affected = awaitQuery([[UPDATE inventory_items i JOIN farm_storage s ON s.account_id=i.account_id AND s.crop_key=? AND s.region_key='blueberry_acres'
			SET i.amount=i.amount-?,s.quantity=s.quantity-? WHERE i.account_id=? AND i.item_name=? AND i.amount>=? AND s.quantity>=?]],
			animal.feedCrop, quantity, quantity, account.id, animal.feedItem, quantity, quantity)
		deducted = tonumber(affected or 0) >= 2
	else
		local _, affected = awaitQuery("UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=? AND amount>=?", quantity, account.id, animal.feedItem, quantity)
		deducted = tonumber(affected or 0) == 1
	end
	if not deducted then notifyPlayer(player, ("Potrzeba %d szt. przygotowanej paszy: %s."):format(quantity, animal.feedItem), "error") return end
	local _, changed = awaitQuery("UPDATE farm_animals SET status='producing',fed_at=NOW(),ready_at=NOW()+INTERVAL ? SECOND WHERE id IN (" .. table.concat(ids, ",") .. ") AND status='hungry'", animal.productionSeconds)
	if tonumber(changed or 0) ~= #idValues then
		awaitQuery("UPDATE inventory_items SET amount=amount+? WHERE account_id=? AND item_name=?", quantity, account.id, animal.feedItem)
		if animal.feedCrop then awaitQuery("UPDATE farm_storage SET quantity=quantity+? WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=?", quantity, account.id, animal.feedCrop) end
		notifyPlayer(player, "Nie udalo sie nakarmic zwierzat. Pasza zostala zwrocona.", "error") return
	end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, animal.feedItem)
	if animal.feedCrop then awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=? AND quantity=0", account.id, animal.feedCrop) end
	awaitQuery("INSERT INTO farm_livestock_transactions (account_id,building_id,animal_key,action,item_name,quantity) VALUES (?,?,?,'fed',?,?)", account.id, rows[1].id, definition.animal, animal.feedItem, quantity)
	account.inventory[animal.feedItem] = math.max(0, (tonumber(account.inventory[animal.feedItem]) or 0) - quantity)
	if account.inventory[animal.feedItem] == 0 then account.inventory[animal.feedItem] = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "animal_husbandry", #idValues * 2)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_livestock", #idValues) end
	notifyPlayer(player, ("Nakarmiono %d: %s. Produkcja zakonczy sie za %d min."):format(#idValues, animal.name, math.ceil(animal.productionSeconds / 60)), "success")
end

local function collectFarmAnimals(player, account, key)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Produkty zwierzat odbierzesz na farmie.", "error") return end
	local definition = farmLivestockBuildings[key]
	local animal = definition and farmAnimalTypes[definition.animal]
	if not animal then return end
	advanceFarmAnimals(account.id)
	local rows = awaitQuery([[SELECT b.id,a.id AS animal_id FROM farm_livestock_buildings b JOIN farm_animals a ON a.building_id=b.id
		WHERE b.account_id=? AND b.building_key=? AND a.status='ready' ORDER BY a.id LIMIT 12]], account.id, key)
	local row = rows and rows[1]
	local quantity = rows and #rows or 0
	if quantity < 1 then notifyPlayer(player, "Nie ma jeszcze gotowych produktow.", "info") return end
	local animalIds = {}
	for _, readyRow in ipairs(rows) do animalIds[#animalIds + 1] = tostring(math.floor(tonumber(readyRow.animal_id))) end
	local idList = table.concat(animalIds, ",")
	local _, changed = awaitQuery("UPDATE farm_animals SET status='hungry',fed_at=NULL,ready_at=NULL WHERE id IN (" .. idList .. ") AND status='ready'")
	if tonumber(changed or 0) ~= quantity then notifyPlayer(player, "Stany zwierzat zmienily sie. Odswiez panel.", "error") return end
	local result = awaitQuery("INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)", account.id, animal.productItem, quantity)
	if result == false then
		awaitQuery("UPDATE farm_animals SET status='ready',ready_at=NOW() WHERE id IN (" .. idList .. ") AND status='hungry'")
		notifyPlayer(player, "Nie udalo sie zapisac produktu. Odbior przywrocono.", "error") return
	end
	local manureQuantity = math.max(1, math.floor(quantity / 2))
	local manureResult = awaitQuery([[INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,'farm_manure',?)
		ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)]], account.id, manureQuantity)
	if manureResult == false then
		awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-?) WHERE account_id=? AND item_name=?", quantity, account.id, animal.productItem)
		awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, animal.productItem)
		awaitQuery("UPDATE farm_animals SET status='ready',ready_at=NOW() WHERE id IN (" .. idList .. ") AND status='hungry'")
		notifyPlayer(player, "Nie udalo sie zapisac obornika. Odbior produktow przywrocono.", "error") return
	end
	awaitQuery("INSERT INTO farm_livestock_transactions (account_id,building_id,animal_key,action,item_name,quantity) VALUES (?,?,?,'collected',?,?)", account.id, row.id, definition.animal, animal.productItem, quantity)
	account.inventory[animal.productItem] = (tonumber(account.inventory[animal.productItem]) or 0) + quantity
	account.inventory.farm_manure = (tonumber(account.inventory.farm_manure) or 0) + manureQuantity
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "animal_husbandry", quantity * 4)
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackCityProjectProgress(player, animal.cityProject or "city_food", quantity)
	notifyPlayer(player, ("Odebrano %d szt.: %s oraz %d obornika. Zwierzeta wymagaja kolejnego karmienia."):format(quantity, animal.productName, manureQuantity), "success")
end

local function getFarmMarketItem(itemName)
	if itemName == "farm_manure" then
		return { itemName = itemName, label = "Obornik", price = 7000 }
	end
	local cropRows = awaitQuery("SELECT crop_key,name,harvest_item AS item_name,base_price_cents AS price_cents FROM farm_crop_catalog WHERE harvest_item=? AND enabled=1 LIMIT 1", itemName)
	if cropRows and cropRows[1] then
		return { itemName = cropRows[1].item_name, label = cropRows[1].name, price = tonumber(cropRows[1].price_cents) or 0, cropKey = cropRows[1].crop_key }
	end
	local productRows = awaitQuery("SELECT output_item AS item_name,name AS label,market_price_cents AS price_cents FROM farm_products WHERE output_item=? AND enabled=1 LIMIT 1", itemName)
	if productRows and productRows[1] then
		return { itemName = productRows[1].item_name, label = productRows[1].label, price = tonumber(productRows[1].price_cents) or 0 }
	end
	return false
end

local function addFarmItemToInventory(accountId, itemName, quantity)
	local result = awaitQuery("INSERT INTO inventory_items (account_id,item_name,amount) VALUES (?,?,?) ON DUPLICATE KEY UPDATE amount=amount+VALUES(amount)", accountId, itemName, quantity)
	return result ~= false
end

local function addFarmCropToStorage(accountId, cropKey, quantity)
	local rows = awaitQuery([[SELECT cap.capacity,COALESCE(SUM(st.quantity),0) AS used
		FROM farm_storage_capacity cap LEFT JOIN farm_storage st ON st.account_id=cap.account_id AND st.region_key='blueberry_acres'
		WHERE cap.account_id=? GROUP BY cap.account_id]], accountId)
	local state = rows and rows[1]
	if not state or (tonumber(state.used) or 0) + quantity > (tonumber(state.capacity) or 0) then return false end
	local result = awaitQuery([[INSERT INTO farm_storage (account_id,region_key,crop_key,quantity) VALUES (?,'blueberry_acres',?,?)
		ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity)]], accountId, cropKey, quantity)
	return result ~= false
end

local function upgradeFarmStorage(player, account)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Silos ulepszysz przy gospodarstwie.", "error") return end
	local rows = awaitQuery("SELECT level FROM farm_storage_capacity WHERE account_id=? LIMIT 1", account.id)
	local level = tonumber(rows and rows[1] and rows[1].level)
	if not level then
		awaitQuery("INSERT IGNORE INTO farm_storage_capacity (account_id) VALUES (?)", account.id)
		level = 1
	end
	if level >= 10 then notifyPlayer(player, "Silosy sa juz rozbudowane do maksymalnego poziomu.", "info") return end
	local price = 75000 * level
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_storage_capacity c ON c.account_id=a.id
		SET a.money=a.money-?,c.capacity=c.capacity+150,c.level=c.level+1
		WHERE a.id=? AND a.money>=? AND c.level=? AND c.level<10]],
		moneyToDatabase(price), account.id, moneyToDatabase(price), level)
	if tonumber(affected or 0) < 2 then notifyPlayer(player, "Brakuje gotowki albo poziom silosu zmienil sie. Odswiez panel.", "error") return end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - price)
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -price, "rozbudowa silosu")
	notifyPlayer(player, "Silosy zyskaly 150 miejsc pojemnosci.", "success")
end

local function listFarmMarketItem(player, account, data)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Wystawianie plonow jest dostepne na farmie.", "error") return end
	local item = getFarmMarketItem(tostring(data.itemName or ""))
	if not item then notifyPlayer(player, "Na gieldzie farmy mozna wystawiac tylko plony i produkty gospodarstwa.", "error") return end
	local quantity = math.floor(tonumber(data.quantity) or 0)
	if quantity < 1 or quantity > 500 then notifyPlayer(player, "Oferta musi zawierac od 1 do 500 sztuk.", "error") return end
	local unitPrice = math.floor(tonumber(data.unitPriceCents) or 0)
	local basePrice = math.max(1, tonumber(item.price) or 0)
	if unitPrice < math.max(1, math.floor(basePrice * 0.5)) or unitPrice > basePrice * 5 then
		notifyPlayer(player, "Cena musi wynosic od 50% do 500% aktualnej ceny skupu.", "error") return
	end
	local activeRows = awaitQuery("SELECT COUNT(*) AS total FROM farm_market_listings WHERE seller_account_id=? AND status='open'", account.id)
	local marketSkillLevel = getPlayerSkillLevel(player, "farm_market")
	local activeListingLimit = 5 + math.min(4, math.floor(math.max(0, marketSkillLevel - 1) / 10))
	if tonumber(activeRows and activeRows[1] and activeRows[1].total or 0) >= activeListingLimit then
		notifyPlayer(player, ("Mozesz miec maksymalnie %d aktywnych ofert na obecnym poziomie handlu."):format(activeListingLimit), "info") return
	end
	if (tonumber(account.inventory[item.itemName]) or 0) < quantity then notifyPlayer(player, "Nie masz tylu przedmiotow w ekwipunku.", "error") return end
	local deducted
	if item.cropKey then
		local _, affected = awaitQuery([[UPDATE inventory_items i JOIN farm_storage s ON s.account_id=i.account_id AND s.region_key='blueberry_acres' AND s.crop_key=?
			SET i.amount=i.amount-?,s.quantity=s.quantity-? WHERE i.account_id=? AND i.item_name=? AND i.amount>=? AND s.quantity>=?]],
			item.cropKey, quantity, quantity, account.id, item.itemName, quantity, quantity)
		deducted = tonumber(affected or 0) >= 2
	else
		local _, affected = awaitQuery("UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=? AND amount>=?", quantity, account.id, item.itemName, quantity)
		deducted = tonumber(affected or 0) == 1
	end
	if not deducted then notifyPlayer(player, "Ilosc plonu w ekwipunku i magazynie ulegla zmianie.", "error") return end
	local inserted, _, listingId = awaitQuery([[INSERT INTO farm_market_listings
		(seller_account_id,item_name,listed_quantity,remaining_quantity,unit_price_cents,status) VALUES (?,?,?,?,?,'open')]],
		account.id, item.itemName, quantity, quantity, unitPrice)
	if inserted == false or not tonumber(listingId) then
		addFarmItemToInventory(account.id, item.itemName, quantity)
		if item.cropKey then addFarmCropToStorage(account.id, item.cropKey, quantity) end
		notifyPlayer(player, "Nie udalo sie utworzyc oferty. Towar zostal zwrocony.", "error") return
	end
	awaitQuery([[INSERT INTO farm_market_transactions (listing_id,action,seller_account_id,item_name,quantity,unit_price_cents)
		VALUES (?,'listed',?,?,?,?)]], listingId, account.id, item.itemName, quantity, unitPrice)
	recordFarmMarketSupply(item.itemName, quantity)
	account.inventory[item.itemName] = math.max(0, (tonumber(account.inventory[item.itemName]) or 0) - quantity)
	if account.inventory[item.itemName] == 0 then account.inventory[item.itemName] = nil end
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "farm_market", math.max(2, math.floor(quantity / 2)))
	notifyPlayer(player, ("Wystawiono %d szt. %s po %s za sztuke."):format(quantity, item.label, farmMoneyLabel(unitPrice)), "success")
end

local function buyFarmMarketItem(player, account, data)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Zakupy na gieldzie farmy sa dostepne przy farmie.", "error") return end
	local listingId = math.floor(tonumber(data.listingId) or 0)
	local rows = awaitQuery([[SELECT id,seller_account_id,item_name,remaining_quantity,unit_price_cents FROM farm_market_listings
		WHERE id=? AND status='open' AND remaining_quantity>0 LIMIT 1]], listingId)
	local listing = rows and rows[1]
	if not listing then notifyPlayer(player, "Ta oferta jest juz nieaktualna.", "info") return end
	local sellerId, quantityAvailable = tonumber(listing.seller_account_id), tonumber(listing.remaining_quantity) or 0
	if sellerId == tonumber(account.id) then notifyPlayer(player, "Nie mozesz kupic wlasnej oferty. Mozesz ja anulowac.", "info") return end
	local quantity = math.floor(tonumber(data.quantity) or 0)
	if quantity < 1 or quantity > quantityAvailable or quantity > 500 then notifyPlayer(player, "Podana ilosc nie jest juz dostepna w tej ofercie.", "error") return end
	local unitPrice = tonumber(listing.unit_price_cents) or 0
	local gross = unitPrice * quantity
	local feePercent = farmMarketFeePercent(farmMarketSkillLevelForAccount(sellerId))
	local fee = math.floor(gross * feePercent / 100)
	local net = gross - fee
	local item = getFarmMarketItem(listing.item_name)
	if not item then notifyPlayer(player, "Ten towar nie jest juz aktywnym produktem farmy.", "error") return end
	local _, reserved = awaitQuery([[UPDATE farm_market_listings SET status=IF(remaining_quantity=?,'sold','open'),remaining_quantity=remaining_quantity-?
		WHERE id=? AND status='open' AND remaining_quantity>=?]], quantity, quantity, listingId, quantity)
	if tonumber(reserved or 0) ~= 1 then notifyPlayer(player, "Ktos wlasnie kupil te sztuki. Odswiez gielde.", "info") return end
	local _, debited = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?", moneyToDatabase(gross), account.id, moneyToDatabase(gross))
	if tonumber(debited or 0) ~= 1 then
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		notifyPlayer(player, "Nie masz wystarczajaco gotowki.", "error") return
	end
	if not addFarmItemToInventory(account.id, listing.item_name, quantity) then
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(gross), account.id)
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		notifyPlayer(player, "Nie udalo sie zapisac towaru. Zakup anulowano.", "error") return
	end
	if item and item.cropKey and not addFarmCropToStorage(account.id, item.cropKey, quantity) then
		awaitQuery("UPDATE inventory_items SET amount=amount-? WHERE account_id=? AND item_name=?", quantity, account.id, listing.item_name)
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(gross), account.id)
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		notifyPlayer(player, "Nie udalo sie zapisac plonu w magazynie. Zakup anulowano.", "error") return
	end
	local _, credited = awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(net), sellerId)
	if tonumber(credited or 0) ~= 1 then
		awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-?) WHERE account_id=? AND item_name=?", quantity, account.id, listing.item_name)
		if item and item.cropKey then awaitQuery("UPDATE farm_storage SET quantity=GREATEST(0,quantity-?) WHERE account_id=? AND region_key='blueberry_acres' AND crop_key=?", quantity, account.id, item.cropKey) end
		awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(gross), account.id)
		awaitQuery("UPDATE farm_market_listings SET status='open',remaining_quantity=remaining_quantity+? WHERE id=? AND status IN ('open','sold')", quantity, listingId)
		notifyPlayer(player, "Nie udalo sie rozliczyc sprzedawcy. Zakup anulowano.", "error") return
	end
	awaitQuery([[INSERT INTO farm_market_transactions (listing_id,action,seller_account_id,buyer_account_id,item_name,quantity,unit_price_cents,gross_cents,fee_cents)
		VALUES (?,'purchased',?,?,?,?,?,?,?)]], listingId, sellerId, account.id, listing.item_name, quantity, unitPrice, gross, fee)
	if type(recordFarmMarketDemand) == "function" then recordFarmMarketDemand(listing.item_name, quantity) end
	account.moneyCents = math.max(0, (tonumber(account.moneyCents) or 0) - gross)
	account.inventory[listing.item_name] = (tonumber(account.inventory[listing.item_name]) or 0) + quantity
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, -gross, "zakup na gieldzie farmy")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	for _, onlinePlayer in ipairs(getElementsByType("player")) do
		local sellerAccount = getAccountForPlayer(onlinePlayer)
		if sellerAccount and tonumber(sellerAccount.id) == sellerId then
			sellerAccount.moneyCents = (tonumber(sellerAccount.moneyCents) or 0) + net
			setPlayerMoney(onlinePlayer, math.floor(sellerAccount.moneyCents / 100))
			triggerClientEvent(onlinePlayer, "rpg:moneyUpdated", resourceRoot, sellerAccount.moneyCents, net, "sprzedaz na gieldzie farmy")
			break
		end
	end
	local sellerPlayer = type(getOnlinePlayerByAccountId) == "function" and getOnlinePlayerByAccountId(sellerId) or false
	if type(grantSkillExperienceToAccount) == "function" then
		grantSkillExperienceToAccount(sellerId, "farm_market", math.max(2, math.floor(quantity / 2)))
	elseif sellerPlayer then
		grantPlayerSkillExperience(sellerPlayer, "farm_market", math.max(2, math.floor(quantity / 2)))
	end
	if type(trackDailyContractProgressForAccount) == "function" then
		trackDailyContractProgressForAccount(sellerId, "farm_trade", 1, sellerPlayer)
	end
	grantPlayerSkillExperience(player, "farm_market", math.max(2, math.floor(quantity / 2)))
	trackCityProjectProgress(player, "city_trade", quantity)
	notifyPlayer(player, ("Kupiono %d szt. %s za %s. Sprzedawca otrzyma %s po %.1f%% oplaty."):format(quantity, item and item.label or listing.item_name, farmMoneyLabel(gross), farmMoneyLabel(net), feePercent), "success")
end

local function cancelFarmMarketListing(player, account, listingId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Oferty mozesz anulowac na farmie.", "error") return end
	local rows = awaitQuery("SELECT id,item_name,remaining_quantity FROM farm_market_listings WHERE id=? AND seller_account_id=? AND status='open' AND remaining_quantity>0 LIMIT 1", listingId, account.id)
	local listing = rows and rows[1]
	if not listing then notifyPlayer(player, "Nie masz juz aktywnej oferty o tym numerze.", "info") return end
	local quantity = tonumber(listing.remaining_quantity) or 0
	local item = getFarmMarketItem(listing.item_name)
	local _, affected = awaitQuery([[UPDATE farm_market_listings SET status='cancelled' WHERE id=? AND seller_account_id=?
		AND status='open' AND remaining_quantity=?]], listingId, account.id, quantity)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Oferta zmienila sie podczas anulowania. Odswiez gielde.", "info") return end
	if not addFarmItemToInventory(account.id, listing.item_name, quantity) then
		awaitQuery("UPDATE farm_market_listings SET status='open' WHERE id=? AND seller_account_id=? AND status='cancelled'", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie zwrocic towaru. Oferta pozostala aktywna.", "error") return
	end
	if item and item.cropKey and not addFarmCropToStorage(account.id, item.cropKey, quantity) then
		awaitQuery("UPDATE inventory_items SET amount=GREATEST(0,amount-?) WHERE account_id=? AND item_name=?", quantity, account.id, listing.item_name)
		awaitQuery("UPDATE farm_market_listings SET status='open' WHERE id=? AND seller_account_id=? AND status='cancelled'", listingId, account.id)
		notifyPlayer(player, "Nie udalo sie zwrocic plonu do magazynu. Oferta pozostala aktywna.", "error") return
	end
	awaitQuery([[INSERT INTO farm_market_transactions (listing_id,action,seller_account_id,item_name,quantity,unit_price_cents)
		SELECT id,'cancelled',seller_account_id,item_name,?,unit_price_cents FROM farm_market_listings WHERE id=?]], quantity, listingId)
	if type(recordFarmMarketDemand) == "function" then recordFarmMarketDemand(listing.item_name, quantity) end
	account.inventory[listing.item_name] = (tonumber(account.inventory[listing.item_name]) or 0) + quantity
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	notifyPlayer(player, ("Anulowano oferte. Zwrocono %d szt. %s."):format(quantity, item and item.label or listing.item_name), "success")
end

local function acceptFarmProductOrder(player, account, orderId)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Zamówienia przetwórcze przyjmuje się na farmie.", "error") return end
	local active = awaitQuery("SELECT COUNT(*) AS total FROM farm_product_orders WHERE accepted_by=? AND status='accepted' AND expires_at>NOW()", account.id)
	if tonumber(active and active[1] and active[1].total or 0) >= 2 then notifyPlayer(player, "Możesz mieć maksymalnie dwa aktywne zamówienia.", "info") return end
	local _, affected = awaitQuery([[UPDATE farm_product_orders SET status='accepted',accepted_by=?,accepted_at=NOW()
		WHERE id=? AND region_key='blueberry_acres' AND status='open' AND expires_at>NOW()]], account.id, orderId)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Zamówienie wygasło albo inny gracz już je podjął.", "error") return end
	notifyPlayer(player, "Zamówienie przyjęte. Przywieź wymagane produkty do punktu skupu.", "success")
end

local function setFarmProductOrderWaypoint(player, account, orderId)
    local rows = awaitQuery([[SELECT destination_name,destination_x,destination_y,destination_z
        FROM farm_product_orders WHERE id=? AND accepted_by=? AND status='accepted' AND expires_at>NOW() LIMIT 1]], orderId, account.id)
    local order = rows and rows[1]
    if not order then notifyPlayer(player, "Nie masz aktywnego zlecenia z tras?.", "error") return end
    triggerClientEvent(player, "rpg:farmProductOrderWaypoint", resourceRoot,
        tonumber(order.destination_x), tonumber(order.destination_y), tonumber(order.destination_z), order.destination_name)
end

local function deliverFarmProductOrder(player, account, orderId)
    local rows = awaitQuery([[SELECT id,product_key,quantity,reward_cents,destination_name,destination_x,destination_y,destination_z
        FROM farm_product_orders WHERE id=? AND accepted_by=? AND status='accepted' AND expires_at>NOW() LIMIT 1]], orderId, account.id)
    local order = rows and rows[1]
    if not order then notifyPlayer(player, "Nie masz tego aktywnego zamowienia.", "error") return end
    local vehicleEntry = farmVehicleElements[farmVehicleSlot(account.id, "farm_truck")]
    local truck = vehicleEntry and vehicleEntry.element
    if not truck or not isElement(truck) or getPedOccupiedVehicle(player) ~= truck or getVehicleOccupant(truck, 0) ~= player then
        notifyPlayer(player, "Dostawe musisz wykonac, prowadzac ciezarowke gospodarstwa.", "error") return
    end
	local truckX, truckY, truckZ = getElementPosition(truck)
    if getElementInterior(truck) ~= 0 or getElementDimension(truck) ~= 0
		or getDistanceBetweenPoints3D(truckX, truckY, truckZ, tonumber(order.destination_x), tonumber(order.destination_y), tonumber(order.destination_z)) > 14 then
        notifyPlayer(player, "Podjedz ciezarowka do wskazanego punktu odbioru.", "error") return
    end
    local quantity = tonumber(order.quantity) or 0
    local productRows = awaitQuery("SELECT output_item,building_key FROM farm_products WHERE product_key=? LIMIT 1", order.product_key)
    local product = productRows and productRows[1]
    local item = product and product.output_item
    if not item then return end
    local truckRows = awaitQuery("SELECT upgrade_level FROM farm_machinery WHERE account_id=? AND machine_key='farm_truck' AND condition_percent>0 LIMIT 1", account.id)
    local truckLevel = tonumber(truckRows and truckRows[1] and truckRows[1].upgrade_level) or 1
    local weatherRows = awaitQuery("SELECT condition_key,precipitation_percent FROM farm_weather WHERE region_key='blueberry_acres' LIMIT 1")
    local weather = weatherRows and weatherRows[1] or {}
    local weatherBonus = farmDeliveryWeatherBonus(weather.condition_key, weather.precipitation_percent)
    local reward = math.floor((tonumber(order.reward_cents) or 0) * 1.15 * getPlayerSkillRewardMultiplier(player, "farm_logistics") *
        (1 + math.max(0, truckLevel - 1) * 0.025) * (1 + weatherBonus))
    local _, affected = awaitQuery([[UPDATE accounts a JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
        JOIN farm_product_orders o ON o.id=? AND o.accepted_by=a.id AND o.status='accepted' AND o.expires_at>NOW()
        JOIN farm_machinery m ON m.account_id=a.id AND m.machine_key='farm_truck' AND m.condition_percent>0
        SET a.money=a.money+?,i.amount=i.amount-?,o.status='completed',o.completed_at=NOW(),
            m.condition_percent=GREATEST(0,m.condition_percent-GREATEST(2,5-(m.upgrade_level-1)))
        WHERE a.id=? AND i.amount>=?]], item, order.id, moneyToDatabase(reward), quantity, account.id, quantity)
    if tonumber(affected or 0) < 4 then notifyPlayer(player, "Brakuje produktu albo ciezarowka wymaga naprawy.", "error") return end
    awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, item)
    awaitQuery("INSERT INTO farm_product_order_deliveries (order_id,account_id,product_key,quantity,reward_cents) VALUES (?,?,?,?,?)",
        order.id, account.id, order.product_key, quantity, reward)
    account.moneyCents = (tonumber(account.moneyCents) or 0) + reward
    account.inventory[item] = math.max(0, (tonumber(account.inventory[item]) or quantity) - quantity)
    if account.inventory[item] == 0 then account.inventory[item] = nil end
    setPlayerMoney(player, math.floor(account.moneyCents / 100))
    triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, reward, "dostawa produktow farmy")
    triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
    triggerClientEvent(player, "rpg:clearFarmProductOrderWaypoint", resourceRoot)
    grantPlayerSkillExperience(player, "farm_logistics", math.max(10, math.floor(getDistanceBetweenPoints3D(
        farmRegions[1].center[1], farmRegions[1].center[2], farmRegions[1].center[3],
        tonumber(order.destination_x), tonumber(order.destination_y), tonumber(order.destination_z)) / 25)))
    grantPlayerSkillExperience(player, farmProductionSkill(product.building_key), math.max(10, math.floor(quantity * 5)))
    if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
    trackAchievementProgress(player, "farm", quantity)
    if product.building_key == "loom" then trackCityProjectProgress(player, "city_crafts", quantity)
    elseif product.building_key == "composter" then trackCityProjectProgress(player, "city_trade", quantity)
    else trackCityProjectProgress(player, "city_food", quantity) end
    if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_delivery", 1) end
    local weatherLabel = weatherBonus > 0 and (" (premia pogodowa +%d%%)"):format(math.floor(weatherBonus * 100 + 0.5)) or ""
    notifyPlayer(player, ("Dostawa do %s rozliczona: %d szt. za %s zl.%s"):format(order.destination_name, quantity, moneyToDatabase(reward), weatherLabel), "success")
end

local function acceptFarmContract(player, account, contractId)
	local plot = nearbyFarmPlot(player)
	if not plot then notifyPlayer(player, "Kontrakty przyjmuje się w punkcie skupu na farmie.", "error") return end
	local active = awaitQuery("SELECT id FROM farm_contracts WHERE accepted_by=? AND status='accepted' AND expires_at>NOW() LIMIT 1", account.id)
	if active and active[1] then notifyPlayer(player, "Rozlicz najpierw swój aktywny kontrakt.", "error") return end
	local _, affected = awaitQuery([[UPDATE farm_contracts SET status='accepted',accepted_by=?
		WHERE id=? AND region_key='blueberry_acres' AND status='open' AND expires_at>NOW()]], account.id, contractId)
	if tonumber(affected or 0) ~= 1 then notifyPlayer(player, "Kontrakt wygasł, ktoś go przyjął albo masz już aktywny kontrakt.", "error") return end
	notifyPlayer(player, "Przyjęto kontrakt. Dostarcz wymagany zbiór z magazynu farmy.", "success")
end

local function contributeFarmCooperativeOrder(player, account, orderId, requestedQuantity)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Wspolne dostawy rozlicza sie na farmie.", "error") return end
	orderId = math.floor(tonumber(orderId) or 0)
	local cooperationSkillLevel = getPlayerSkillLevel(player, "farm_cooperation")
	local maximumContribution = 250 + math.max(0, cooperationSkillLevel - 1) * 25
	requestedQuantity = math.max(1, math.min(maximumContribution, math.floor(tonumber(requestedQuantity) or 1)))
	local rows = awaitQuery([[SELECT o.crop_key,o.region_key,o.target_quantity,o.delivered_quantity,o.reward_cents,cc.harvest_item
		FROM farm_cooperative_orders o JOIN farm_crop_catalog cc ON cc.crop_key=o.crop_key
		WHERE o.id=? AND o.status='open' AND o.expires_at>NOW() LIMIT 1]], orderId)
	local order = rows and rows[1]
	if not order then notifyPlayer(player, "To zamowienie wspolnotowe jest juz zamkniete.", "info") return end
	local remaining = math.max(0, (tonumber(order.target_quantity) or 0) - (tonumber(order.delivered_quantity) or 0))
	local stockRows = awaitQuery([[SELECT LEAST(COALESCE(i.amount,0),COALESCE(s.quantity,0)) AS available
		FROM accounts a LEFT JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		LEFT JOIN farm_storage s ON s.account_id=a.id AND s.region_key=? AND s.crop_key=?
		WHERE a.id=? LIMIT 1]], order.harvest_item, order.region_key, order.crop_key, account.id)
	local available = math.max(0, tonumber(stockRows and stockRows[1] and stockRows[1].available) or 0)
	local quantity = math.min(requestedQuantity, remaining, available)
	if quantity < 1 then notifyPlayer(player, "Brakuje zgodnego plonu w ekwipunku i silosie albo zamowienie jest juz pelne.", "info") return end
	local rewardCents = math.floor((tonumber(order.reward_cents) or 0) * quantity / math.max(1, tonumber(order.target_quantity) or 1))
	awaitQuery([[INSERT IGNORE INTO farm_cooperative_contributions (order_id,account_id) VALUES (?,?)]], orderId, account.id)
	local _, affected = awaitQuery([[UPDATE farm_cooperative_orders o
		JOIN accounts a ON a.id=?
		JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		JOIN farm_storage s ON s.account_id=a.id AND s.region_key=o.region_key AND s.crop_key=o.crop_key
		JOIN farm_cooperative_contributions d ON d.order_id=o.id AND d.account_id=a.id
		SET o.delivered_quantity=o.delivered_quantity+?,
			o.status=IF(o.delivered_quantity+?>=o.target_quantity,'completed','open'),
			o.completed_at=IF(o.delivered_quantity+?>=o.target_quantity,NOW(),o.completed_at),
			a.money=a.money+?,i.amount=i.amount-?,s.quantity=s.quantity-?,
			d.quantity=d.quantity+?,d.reward_cents=d.reward_cents+?,
			d.first_delivery_at=COALESCE(d.first_delivery_at,NOW()),d.last_delivery_at=NOW()
		WHERE o.id=? AND o.status='open' AND o.expires_at>NOW()
			AND o.target_quantity-o.delivered_quantity>=? AND i.amount>=? AND s.quantity>=?]],
		account.id, order.harvest_item, quantity, quantity, quantity, moneyToDatabase(rewardCents),
		quantity, quantity, quantity, rewardCents, orderId, quantity, quantity, quantity)
	if tonumber(affected or 0) < 5 then
		awaitQuery("DELETE FROM farm_cooperative_contributions WHERE order_id=? AND account_id=? AND quantity=0", orderId, account.id)
		notifyPlayer(player, "Stan zapasu lub zamowienia zmienil sie w trakcie dostawy. Odwiez panel i sprobuj ponownie.", "info")
		return
	end
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, order.harvest_item)
	awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key=? AND crop_key=? AND quantity=0", account.id, order.region_key, order.crop_key)
	awaitQuery([[INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity,unit_price_cents)
		VALUES (?, ?, ?, 'contract_delivery', ?, ?)]], account.id, order.region_key, order.crop_key, quantity, rewardCents)
	local moneyRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", account.id)
	account.moneyCents = moneyRows and moneyRows[1] and math.floor((tonumber(moneyRows[1].money) or 0) * 100 + 0.5)
		or (tonumber(account.moneyCents) or 0) + rewardCents
	account.inventory[order.harvest_item] = math.max(0, (tonumber(account.inventory[order.harvest_item]) or quantity) - quantity)
	if account.inventory[order.harvest_item] == 0 then account.inventory[order.harvest_item] = nil end
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, rewardCents, "wspolna dostawa farmy")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	recordFarmMarketDemand(order.harvest_item, quantity)
	grantPlayerSkillExperience(player, "farming", math.max(2, quantity))
	grantPlayerSkillExperience(player, "farm_market", math.max(1, math.floor(quantity / 2)))
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackAchievementProgress(player, "farm", quantity)
	trackCityProjectProgress(player, "city_food", quantity)
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_delivery", 1) end
	local totalRows = awaitQuery("SELECT target_quantity,delivered_quantity FROM farm_cooperative_orders WHERE id=? LIMIT 1", orderId)
	local total = totalRows and totalRows[1]
	local remainingAfter = total and math.max(0, (tonumber(total.target_quantity) or 0) - (tonumber(total.delivered_quantity) or 0)) or remaining - quantity
	local cooperationExperience = math.max(5, math.floor(quantity / 2)) + (remainingAfter == 0 and 75 or 0)
	grantPlayerSkillExperience(player, "farm_cooperation", cooperationExperience)
	if remainingAfter == 0 then
		notifyPlayer(player, ("Twoj udzial: %d szt. za %s. Wspolnota zamknela cale zamowienie!"):format(quantity, farmMoneyLabel(rewardCents)), "success")
	else
		notifyPlayer(player, ("Wspolna dostawa przyjeta: %d szt. za %s. Pozostalo %d szt."):format(quantity, farmMoneyLabel(rewardCents), remainingAfter), "success")
	end
	sendFarmingData(player)
end

local function contributeFarmCooperativeProductOrder(player, account, orderId, requestedQuantity)
	if not nearbyFarmPlot(player) then notifyPlayer(player, "Wspolne zamowienia produktow rozlicza sie na farmie.", "error") return end
	orderId = math.floor(tonumber(orderId) or 0)
	local skillLevel = getPlayerSkillLevel(player, "farm_cooperation")
	local maximumContribution = 250 + math.max(0, skillLevel - 1) * 25
	requestedQuantity = math.max(1, math.min(maximumContribution, math.floor(tonumber(requestedQuantity) or 1)))
	local rows = awaitQuery([[SELECT o.product_key,o.target_quantity,o.delivered_quantity,o.reward_cents,
		p.name AS product_name,p.output_item,p.building_key
		FROM farm_cooperative_product_orders o JOIN farm_products p ON p.product_key=o.product_key
		WHERE o.id=? AND o.region_key='blueberry_acres' AND o.status='open'
		AND o.expires_at>NOW() AND p.enabled=1 LIMIT 1]], orderId)
	local order = rows and rows[1]
	if not order then notifyPlayer(player, "To wspolne zamowienie wygaslo albo zostalo zamkniete.", "info") return end
	local target = math.max(1, tonumber(order.target_quantity) or 1)
	local remaining = math.max(0, target - (tonumber(order.delivered_quantity) or 0))
	local stockRows = awaitQuery("SELECT amount FROM inventory_items WHERE account_id=? AND item_name=? LIMIT 1", account.id, order.output_item)
	local available = math.max(0, tonumber(stockRows and stockRows[1] and stockRows[1].amount) or 0)
	local quantity = math.min(requestedQuantity, remaining, available)
	if quantity < 1 then notifyPlayer(player, "Brakuje gotowego produktu w ekwipunku albo zamowienie jest juz pelne.", "info") return end
	local rewardCents = math.max(1, math.floor((tonumber(order.reward_cents) or 0) * quantity / target))
	awaitQuery("INSERT IGNORE INTO farm_cooperative_product_contributions (order_id,account_id) VALUES (?,?)", orderId, account.id)
	local _, affected = awaitQuery([[UPDATE accounts a
		JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		JOIN farm_cooperative_product_orders o ON o.id=? AND o.status='open' AND o.expires_at>NOW()
		JOIN farm_products p ON p.product_key=o.product_key AND p.output_item=i.item_name AND p.enabled=1
		JOIN farm_cooperative_product_contributions d ON d.order_id=o.id AND d.account_id=a.id
		SET o.delivered_quantity=o.delivered_quantity+?,
			a.money=a.money+?,i.amount=i.amount-?,d.quantity=d.quantity+?,
			d.reward_cents=d.reward_cents+?,d.first_delivery_at=COALESCE(d.first_delivery_at,NOW()),d.last_delivery_at=NOW()
		WHERE a.id=? AND o.target_quantity-o.delivered_quantity>=? AND i.amount>=?]],
		order.output_item, orderId, quantity, moneyToDatabase(rewardCents), quantity,
		quantity, rewardCents, account.id, quantity, quantity)
	if tonumber(affected or 0) < 4 then
		awaitQuery("DELETE FROM farm_cooperative_product_contributions WHERE order_id=? AND account_id=? AND quantity=0", orderId, account.id)
		notifyPlayer(player, "Zmienil sie stan produktu lub zamowienia. Odswiez panel i sprobuj ponownie.", "info")
		return
	end
	awaitQuery([[UPDATE farm_cooperative_product_orders SET status='completed',completed_at=NOW()
		WHERE id=? AND status='open' AND delivered_quantity>=target_quantity]], orderId)
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, order.output_item)
	local moneyRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", account.id)
	account.moneyCents = moneyRows and moneyRows[1] and math.floor((tonumber(moneyRows[1].money) or 0) * 100 + 0.5)
		or (tonumber(account.moneyCents) or 0) + rewardCents
	account.inventory[order.output_item] = math.max(0, (tonumber(account.inventory[order.output_item]) or quantity) - quantity)
	if account.inventory[order.output_item] == 0 then account.inventory[order.output_item] = nil end
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, rewardCents, "wspolne zamowienie produktow")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	recordFarmMarketDemand(order.output_item, quantity)
	grantPlayerSkillExperience(player, farmProductionSkill(order.building_key), math.max(5, quantity * 3))
	grantPlayerSkillExperience(player, "farm_cooperation", math.max(5, math.floor(quantity / 2)))
	if recordWorkJobProgress then recordWorkJobProgress(player, "farmhand", 1) end
	trackAchievementProgress(player, "farm", quantity)
	if order.building_key == "loom" then trackCityProjectProgress(player, "city_crafts", quantity)
	elseif order.building_key == "composter" then trackCityProjectProgress(player, "city_trade", quantity)
	else trackCityProjectProgress(player, "city_food", quantity) end
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_delivery", 1) end
	local totalRows = awaitQuery("SELECT target_quantity,delivered_quantity FROM farm_cooperative_product_orders WHERE id=? LIMIT 1", orderId)
	local total = totalRows and totalRows[1]
	local remainingAfter = total and math.max(0, (tonumber(total.target_quantity) or 0) - (tonumber(total.delivered_quantity) or 0)) or remaining - quantity
	if remainingAfter == 0 then grantPlayerSkillExperience(player, "farm_cooperation", 75) end
	notifyPlayer(player, ("Wspolne zamowienie: %d szt. %s za %s zl. Pozostalo %d szt."):format(
		quantity, order.product_name, moneyToDatabase(rewardCents), remainingAfter), "success")
	sendFarmingData(player)
end

local function deliverFarmContract(player, account, contractId)
	local plot = nearbyFarmPlot(player)
	if not plot then notifyPlayer(player, "Kontrakty rozlicza się przy punkcie skupu na farmie.", "error") return end
	local rows = awaitQuery([[SELECT c.id,c.region_key,c.crop_key,c.quantity,c.reward_cents,cc.harvest_item FROM farm_contracts c
		JOIN farm_crop_catalog cc ON cc.crop_key=c.crop_key WHERE c.id=? AND c.accepted_by=? AND c.status='accepted' AND c.expires_at>NOW() LIMIT 1]], contractId, account.id)
	local contract = rows and rows[1]
	if not contract then notifyPlayer(player, "Nie masz tego aktywnego kontraktu.", "error") return end
	local rewardCents = math.floor((tonumber(contract.reward_cents) or 0) * getPlayerSkillRewardMultiplier(player, "farming"))
	local _, affected = awaitQuery([[UPDATE accounts a JOIN farm_storage s ON s.account_id=a.id AND s.region_key=? AND s.crop_key=?
		JOIN inventory_items i ON i.account_id=a.id AND i.item_name=?
		JOIN farm_contracts c ON c.id=? AND c.accepted_by=a.id AND c.status='accepted' AND c.expires_at>NOW()
		SET a.money=a.money+?,s.quantity=s.quantity-c.quantity,i.amount=i.amount-c.quantity,c.status='completed'
		WHERE a.id=? AND s.quantity>=c.quantity AND i.amount>=c.quantity]], contract.region_key, contract.crop_key,
		contract.harvest_item, contract.id, moneyToDatabase(rewardCents), account.id)
	if tonumber(affected or 0) < 4 then notifyPlayer(player, "Brakuje plonów w magazynie/ekwipunku albo kontrakt został już rozliczony.", "error") return end
	awaitQuery("DELETE FROM farm_storage WHERE account_id=? AND region_key=? AND crop_key=? AND quantity=0", account.id, contract.region_key, contract.crop_key)
	awaitQuery("DELETE FROM inventory_items WHERE account_id=? AND item_name=? AND amount=0", account.id, contract.harvest_item)
	awaitQuery("INSERT INTO farm_contract_deliveries (contract_id,account_id,quantity,reward_cents) VALUES (?,?,?,?)",
		contract.id, account.id, contract.quantity, rewardCents)
	awaitQuery("INSERT INTO farm_storage_transactions (account_id,region_key,crop_key,action,quantity,unit_price_cents) VALUES (?,?,?,'contract_delivery',?,?)",
		account.id, contract.region_key, contract.crop_key, contract.quantity, math.floor(rewardCents / contract.quantity))
	applyFarmMarketSupply(contract.region_key, contract.crop_key, contract.quantity)
	local moneyRows = awaitQuery("SELECT money FROM accounts WHERE id=? LIMIT 1", account.id)
	account.moneyCents = moneyRows and moneyRows[1] and math.floor((tonumber(moneyRows[1].money) or 0) * 100 + 0.5) or (tonumber(account.moneyCents) or 0) + rewardCents
	account.inventory[contract.harvest_item] = math.max(0, (tonumber(account.inventory[contract.harvest_item]) or 0) - tonumber(contract.quantity))
	if account.inventory[contract.harvest_item] == 0 then account.inventory[contract.harvest_item] = nil end
	setPlayerMoney(player, math.floor(account.moneyCents / 100))
	triggerClientEvent(player, "rpg:moneyUpdated", resourceRoot, account.moneyCents, rewardCents, "kontrakt rolniczy")
	triggerClientEvent(player, "rpg:inventoryUpdated", resourceRoot, account.inventory)
	grantPlayerSkillExperience(player, "farming", math.floor(contract.quantity * 2))
	trackAchievementProgress(player, "farm", contract.quantity)
	trackCityProjectProgress(player, "city_food", contract.quantity)
	if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "farm_delivery", 1) end
	notifyPlayer(player, "Dostawa przyjęta. Kontrakt rozliczono.", "success")
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	local account = getAccountForPlayer(player)
	if not account then return end
	account.inventory = account.inventory or {}
	if action ~= "refreshFarming" and action ~= "leaseFarmPlot" and action ~= "renewFarmLease" and action ~= "manageFarmWorker"
		and action ~= "removeFarmWorker" and action ~= "setFarmWorkerRecruitment"
		and action ~= "applyForFarmWorker" and action ~= "reviewFarmWorkerApplication" and action ~= "cancelFarmWorkerApplication" and action ~= "buyFarmSeeds" and action ~= "plantFarmCrop"
		and action ~= "irrigateFarmPlot" and action ~= "fertilizeFarmPlot" and action ~= "treatFarmCropThreat" and action ~= "harvestFarmCrop" and action ~= "sellFarmStorage"
		and action ~= "buyFarmMachine" and action ~= "repairFarmMachine" and action ~= "acceptFarmContract" and action ~= "deliverFarmContract" and action ~= "contributeFarmCooperativeOrder" and action ~= "contributeFarmCooperativeProductOrder"
		and action ~= "buyFarmBuilding" and action ~= "upgradeFarmBuilding" and action ~= "startFarmProduction"
		and action ~= "upgradeFarmStorage"
		and action ~= "collectFarmProduction" and action ~= "sellFarmProduct"
		and action ~= "acceptFarmProductOrder" and action ~= "deliverFarmProductOrder"
		and action ~= "setFarmProductOrderWaypoint"
		and action ~= "buyLivestockBuilding" and action ~= "upgradeLivestockBuilding" and action ~= "buyFarmAnimal"
		and action ~= "feedFarmAnimals" and action ~= "collectFarmAnimals" and action ~= "sellFarmAnimal"
		and action ~= "startFarmAnimalBreeding" and action ~= "collectFarmAnimalBreeding"
		and action ~= "listFarmMarketItem" and action ~= "buyFarmMarketItem" and action ~= "cancelFarmMarketListing"
		and action ~= "listFarmAnimalOnMarket" and action ~= "buyFarmAnimalMarketListing" and action ~= "cancelFarmAnimalMarketListing"
		and action ~= "buyFarmSapling" and action ~= "plantFarmTree" and action ~= "harvestFarmTree" and action ~= "clearFarmTreeStump"
		and action ~= "buyFarmVehicle" and action ~= "spawnFarmVehicle" and action ~= "storeFarmVehicle" and action ~= "upgradeFarmVehicle" then return end
	if action == "buyFarmVehicle" or action == "spawnFarmVehicle" or action == "storeFarmVehicle" or action == "upgradeFarmVehicle" then
		if not checkRateLimit(player, "farm:" .. action, 1000) or farmBusy[player] then return end
		farmBusy[player] = true
		farmAsync(function()
			local data = type(value) == "string" and fromJSON(value) or value
			data = type(data) == "table" and data or {}
			local key = tostring(data.vehicleKey or "")
			if action == "buyFarmVehicle" then buyFarmVehicle(player, account, key)
			elseif action == "spawnFarmVehicle" then spawnFarmVehicle(player, account, key)
			elseif action == "upgradeFarmVehicle" then upgradeFarmVehicle(player, account, key)
			else storeFarmVehicle(player, account, key) end
			farmBusy[player] = nil
			if isElement(player) then sendFarmingData(player) end
		end)
		return
	end
	if not checkRateLimit(player, "farm:" .. action, action == "refreshFarming" and 1200 or 600) then return end
	if farmBusy[player] then return end
	farmBusy[player] = true
	farmAsync(function()
		local data = type(value) == "string" and fromJSON(value) or value
		if action == "refreshFarming" then
			-- The common completion path sends the panel once, preserving the requested market page.
		else
			data = type(data) == "table" and data or {}
			local plotId = math.floor(tonumber(data.plotId or value) or 0)
			local lockPlot = action == "plantFarmCrop" or action == "irrigateFarmPlot" or action == "treatFarmCropThreat"
				or action == "fertilizeFarmPlot" or action == "harvestFarmCrop"
				or action == "plantFarmTree" or action == "harvestFarmTree" or action == "clearFarmTreeStump"
				or action == "manageFarmWorker" or action == "removeFarmWorker"
				or action == "setFarmWorkerRecruitment" or action == "applyForFarmWorker" or action == "reviewFarmWorkerApplication" or action == "cancelFarmWorkerApplication"
			if lockPlot and farmPlotBusy[plotId] then
				notifyPlayer(player, "KtoĹ› w tej chwili pracuje na tej dziaĹ‚ce. SprĂłbuj za moment.", "info")
				farmBusy[player] = nil
				return
			end
			if lockPlot then farmPlotBusy[plotId] = true end
			if action == "leaseFarmPlot" then leaseFarmPlot(player, account, plotId)
			elseif action == "manageFarmWorker" then manageFarmWorker(player, account, data, false)
			elseif action == "removeFarmWorker" then manageFarmWorker(player, account, data, true)
			elseif action == "setFarmWorkerRecruitment" then setFarmWorkerRecruitment(player, account, data)
			elseif action == "applyForFarmWorker" then applyForFarmWorker(player, account, data)
			elseif action == "reviewFarmWorkerApplication" then reviewFarmWorkerApplication(player, account, data)
			elseif action == "cancelFarmWorkerApplication" then cancelFarmWorkerApplication(player, account, data)
			elseif action == "renewFarmLease" then renewFarmLease(player, account, plotId)
			elseif action == "buyFarmSeeds" then buyFarmSeeds(player, account, data)
			elseif action == "plantFarmCrop" then plantFarmCrop(player, account, data)
			elseif action == "irrigateFarmPlot" then irrigateFarmPlot(player, account, plotId)
			elseif action == "fertilizeFarmPlot" then fertilizeFarmPlot(player, account, plotId)
			elseif action == "treatFarmCropThreat" then treatFarmCropThreat(player, account, plotId)
			elseif action == "harvestFarmCrop" then harvestFarmCrop(player, account, plotId)
			elseif action == "sellFarmStorage" then sellFarmStorage(player, account, data)
			elseif action == "upgradeFarmStorage" then upgradeFarmStorage(player, account)
			elseif action == "buyFarmMachine" then buyFarmMachine(player, account)
			elseif action == "repairFarmMachine" then repairFarmMachine(player, account, tostring(data.vehicleKey or "tractor"))
			elseif action == "acceptFarmContract" then acceptFarmContract(player, account, plotId)
			elseif action == "deliverFarmContract" then deliverFarmContract(player, account, plotId)
			elseif action == "contributeFarmCooperativeOrder" then contributeFarmCooperativeOrder(player, account, data.orderId, data.quantity)
			elseif action == "contributeFarmCooperativeProductOrder" then contributeFarmCooperativeProductOrder(player, account, data.orderId, data.quantity)
			elseif action == "buyFarmBuilding" then buyFarmBuilding(player, account, tostring(data.buildingKey or ""))
			elseif action == "upgradeFarmBuilding" then upgradeFarmBuilding(player, account, tostring(data.buildingKey or ""))
			elseif action == "startFarmProduction" then startFarmProduction(player, account, tostring(data.productKey or ""))
			elseif action == "collectFarmProduction" then collectFarmProduction(player, account, math.floor(tonumber(data.queueId) or 0))
			elseif action == "sellFarmProduct" then sellFarmProduct(player, account, tostring(data.productKey or ""))
			elseif action == "acceptFarmProductOrder" then acceptFarmProductOrder(player, account, math.floor(tonumber(data.orderId) or 0))
			elseif action == "deliverFarmProductOrder" then deliverFarmProductOrder(player, account, math.floor(tonumber(data.orderId) or 0))
			elseif action == "setFarmProductOrderWaypoint" then setFarmProductOrderWaypoint(player, account, math.floor(tonumber(data.orderId) or 0)) end
			if action == "listFarmMarketItem" then listFarmMarketItem(player, account, data)
			elseif action == "buyFarmMarketItem" then buyFarmMarketItem(player, account, data)
			elseif action == "cancelFarmMarketListing" then cancelFarmMarketListing(player, account, math.floor(tonumber(data.listingId) or 0)) end
			if action == "buyFarmSapling" then buyFarmSapling(player, account, tostring(data.treeKey or ""))
			elseif action == "plantFarmTree" then plantFarmTree(player, account, data)
			elseif action == "harvestFarmTree" then harvestFarmTree(player, account, math.floor(tonumber(data.plotId) or 0))
			elseif action == "clearFarmTreeStump" then clearFarmTreeStump(player, account, math.floor(tonumber(data.plotId) or 0)) end
			if action == "buyLivestockBuilding" then buyLivestockBuilding(player, account, tostring(data.buildingKey or ""))
			elseif action == "upgradeLivestockBuilding" then upgradeLivestockBuilding(player, account, tostring(data.buildingKey or ""))
			elseif action == "buyFarmAnimal" then buyFarmAnimal(player, account, tostring(data.animalKey or ""))
			elseif action == "sellFarmAnimal" then sellFarmAnimal(player, account, math.floor(tonumber(data.animalId) or 0))
			elseif action == "listFarmAnimalOnMarket" then listFarmAnimalOnMarket(player, account, data)
			elseif action == "buyFarmAnimalMarketListing" then buyFarmAnimalMarketListing(player, account, math.floor(tonumber(data.listingId) or 0))
			elseif action == "cancelFarmAnimalMarketListing" then cancelFarmAnimalMarketListing(player, account, math.floor(tonumber(data.listingId) or 0))
			elseif action == "feedFarmAnimals" then feedFarmAnimals(player, account, tostring(data.buildingKey or ""))
			elseif action == "collectFarmAnimals" then collectFarmAnimals(player, account, tostring(data.buildingKey or ""))
			elseif action == "startFarmAnimalBreeding" then startFarmAnimalBreeding(player, account, tostring(data.buildingKey or ""))
			elseif action == "collectFarmAnimalBreeding" then collectFarmAnimalBreeding(player, account, tostring(data.buildingKey or "")) end
			if lockPlot then farmPlotBusy[plotId] = nil end
		end
		farmBusy[player] = nil
		if isElement(player) then sendFarmingData(player,
			action == "refreshFarming" and type(data) == "table" and tonumber(data.marketPage) or nil,
			action == "refreshFarming" and type(data) == "table" and tonumber(data.workerPage) or nil,
			action == "refreshFarming" and type(data) == "table" and tonumber(data.animalMarketPage) or nil) end
	end)
end)

addEventHandler("onPlayerQuit", root, function()
	local player = source
	farmBusy[player] = nil
	farmMarketPageByPlayer[player] = nil
	farmWorkerPageByPlayer[player] = nil
	farmAnimalMarketPageByPlayer[player] = nil
	local account = getAccountForPlayer(player)
	if not account then return end
	for slot, entry in pairs(farmVehicleElements) do
		if entry.accountId == tonumber(account.id) and isElement(entry.element) then
			local state, key, accountId, vehicle = savedFarmVehicleState(entry.element), entry.vehicleKey, entry.accountId, entry.element
			farmVehicleElements[slot] = nil
			async(function()
				awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, accountId, key)
			end)
			destroyElement(vehicle)
		end
	end
end)

addEventHandler("onVehicleStartEnter", root, function(player, seat)
	if seat ~= 0 then return end
	local _, entry = findFarmVehicleEntry(source)
	if not entry then return end
	local account = isElement(player) and getAccountForPlayer(player)
	if not account or tonumber(account.id) ~= entry.accountId then
		cancelEvent()
		if isElement(player) then notifyPlayer(player, "Ten pojazd nalezy do innego gospodarstwa.", "error") end
	end
end)

addEventHandler("onVehicleExplode", root, function()
	local slot, entry = findFarmVehicleEntry(source)
	if not entry then return end
	local accountId, key, state = entry.accountId, entry.vehicleKey, savedFarmVehicleState(source)
	farmVehicleElements[slot] = nil
	async(function()
		awaitQuery("UPDATE farm_machinery SET condition_percent=0 WHERE account_id=? AND machine_key=?", accountId, key)
		awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, accountId, key)
		local player = getOnlinePlayerByAccountId(accountId)
		if player then notifyPlayer(player, "Pojazd gospodarstwa ulegl zniszczeniu. Napraw go w panelu farmy.", "error"); sendFarmingData(player) end
	end)
end)

-- Farm tractors, harvesters and delivery trucks share the server's fuel economy.
-- Keep only actively driven farm vehicles in this tick loop.
local farmFuelVehicles, farmFuelTick = {}, 0
addEventHandler("onVehicleEnter", root, function(player, seat)
	if seat == 0 and findFarmVehicleEntry(source) then farmFuelVehicles[source] = true end
end)
addEventHandler("onVehicleExit", root, function(_, seat)
	if seat == 0 then
		farmFuelVehicles[source] = nil
		local _, entry = findFarmVehicleEntry(source)
		if entry then
			local vehicle, accountId, key = source, entry.accountId, entry.vehicleKey
			local state = savedFarmVehicleState(vehicle)
			async(function() awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, accountId, key) end)
		end
	end
end)

setTimer(function()
	farmFuelTick = farmFuelTick + 1
	local saveFuel = farmFuelTick % RPG_CONFIG.gameplay.vehicle.fuelSaveEveryTicks == 0
	for vehicle in pairs(farmFuelVehicles) do
		local entry
		if isElement(vehicle) then local _, found = findFarmVehicleEntry(vehicle); entry = found end
		local driver = isElement(vehicle) and getVehicleOccupant(vehicle, 0)
		if not entry or not driver then
			farmFuelVehicles[vehicle] = nil
		elseif getVehicleEngineState(vehicle) then
			local fuel = math.max(0, tonumber(getElementData(vehicle, "farm:fuel")) or RPG_CONFIG.fuel.capacity)
			local vx, vy, vz = getElementVelocity(vehicle)
			local speed = math.sqrt(vx * vx + vy * vy + vz * vz) * RPG_CONFIG.gameplay.vehicle.speedConversion
			local consumed = speed / RPG_CONFIG.gameplay.vehicle.secondsPerHour
				* (RPG_CONFIG.gameplay.vehicle.fuelTickMs / 1000)
				* RPG_CONFIG.fuel.consumptionLitersPer100Km / RPG_CONFIG.gameplay.vehicle.distancePerHundredKm
			fuel = math.max(0, fuel - consumed)
			setElementData(vehicle, "farm:fuel", fuel, false)
			triggerClientEvent(driver, "rpg:vehicleFuel", resourceRoot, fuel, RPG_CONFIG.fuel.capacity, RPG_CONFIG.fuel.pricePerLiter)
			if fuel <= 0 then
				setVehicleEngineState(vehicle, false)
				saveFuel = true
				notifyPlayer(driver, "Pojazd gospodarstwa nie ma paliwa. Podjedz do stacji i zatankuj.", "error")
			end
			if saveFuel then
				local accountId, key, state = entry.accountId, entry.vehicleKey, savedFarmVehicleState(vehicle)
				async(function() awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, accountId, key) end)
			end
		end
	end
end, RPG_CONFIG.gameplay.vehicle.fuelTickMs, 0)

whenDatabaseReady(function()
	async(function()
		seedFarmWorld()
		maintainFarmCropThreats()
		expireFarmLeases()
		maintainFarmContracts()
		maintainFarmCooperativeOrders()
		maintainFarmCooperativeProductOrders()
		maintainFarmProductOrders()
		setTimer(function()
			async(function()
				local due = awaitQuery("SELECT DISTINCT account_id FROM farm_building_queues WHERE status='processing' AND completes_at<=NOW() LIMIT 500")
				for _, row in ipairs(due or {}) do
					local accountId = tonumber(row.account_id)
					advanceFarmProduction(accountId)
					local player = getOnlinePlayerByAccountId(accountId)
					if player then sendFarmingData(player) end
				end
			end)
		end, 30 * 1000, 0)
		setTimer(function()
			async(function() updateFarmWeather(); maintainFarmCropThreats(); expireFarmLeases(); maintainFarmContracts(); maintainFarmCooperativeOrders(); maintainFarmCooperativeProductOrders(); maintainFarmProductOrders() end)
		end, 20 * 60 * 1000, 0)
	end)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, plot in pairs(farmMarkers) do if isElement(plot.element) then destroyElement(plot.element) end end
	for slot, entry in pairs(farmVehicleElements) do
		if isElement(entry.element) then
			local state, accountId, key = savedFarmVehicleState(entry.element), entry.accountId, entry.vehicleKey
			async(function() awaitQuery("UPDATE farm_vehicle_fleet SET last_state=? WHERE account_id=? AND vehicle_key=?", state, accountId, key) end)
			destroyElement(entry.element)
		end
		farmVehicleElements[slot] = nil
	end
end)
