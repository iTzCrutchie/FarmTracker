-- #region | Locals
local _, ns = ...
-- #endregion | Locals

-- #region | Functions
-- Dungeon and loot IDs are from ForeverDungeonJournal's WoW Forever data.
-- The journal lists sources and quality, with bind text for some items, but no numeric rates
-- for these drops. Boss gear uses a conservative share of its equipment pool. Blueprint,
-- recipe, rare-spawn, and trash rates are estimated per run. Coin, clear pace, and
-- ordinary cloth and potion yields are planning estimates for geared characters.

-- Lower-Level Dungeons

ns:RegisterBuiltInFarm({
    minLevel = 13, maxLevel = 18,
    name = "Ragefire Chasm",
    zone = "Ragefire Chasm",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 4500,
    weightedDrops = {
        { id = 272999, chance = 0.33, qty = 1, vendorOnly = true }, -- Barbaric Crossbow
        { id = 14145, chance = 0.33, qty = 1, vendorOnly = true }, -- Cursed Felblade
        { id = 14150, chance = 0.33, qty = 1, vendorOnly = true }, -- Robe of Evocation
        { id = 273003, chance = 0.33, qty = 1, vendorOnly = true }, -- Searing Dagger
        { id = 253906, chance = 0.05, qty = 1 }, -- Pattern: Filigreed Flame Gown (Jergosh the Invoker)
        { id = 2589, chance = 0.65, qty = 2 }, -- Linen Cloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 15, maxLevel = 24,
    name = "Wailing Caverns",
    zone = "Wailing Caverns",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 8500,
    weightedDrops = {
        { id = 10410, chance = 0.33, qty = 1, vendorOnly = true }, -- Leggings of the Fang
        { id = 13245, chance = 0.33, qty = 1, vendorOnly = true }, -- Kresh's Back
        { id = 10411, chance = 0.25, qty = 1, vendorOnly = true }, -- Footpads of the Fang
        { id = 6469, chance = 0.25, qty = 1, vendorOnly = true }, -- Venomstrike
        { id = 6463, chance = 0.33, qty = 1, vendorOnly = true }, -- Deep Fathom Ring
        { id = 273098, chance = 0.10, qty = 1 }, -- Blueprint: Field Guide (Lady Anacondra)
        { id = 273087, chance = 0.10, qty = 1 }, -- Blueprint: Journeyman Campfire (Lord Serpentis)
        { id = 10413, chance = 0.03, qty = 1 }, -- Gloves of the Fang
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 17, maxLevel = 26,
    name = "The Deadmines",
    zone = "The Deadmines",
    category = "Dungeon",
    runsPerHour = 4,
    rawPerRunCopper = 7000,
    weightedDrops = {
        { id = 7230, chance = 0.25, qty = 1, vendorOnly = true }, -- Smite's Mighty Hammer
        { id = 10399, chance = 0.25, qty = 1, vendorOnly = true }, -- Blackened Defias Armor
        { id = 5191, chance = 0.25, qty = 1, vendorOnly = true }, -- Cruel Barb
        { id = 273298, chance = 0.33, qty = 1, vendorOnly = true }, -- Lookie's Spyglass
        { id = 273092, chance = 0.05, qty = 1 }, -- Blueprint: Repair Bot (Sneed)
        { id = 273086, chance = 0.10, qty = 1 }, -- Blueprint: Anvil (Gilnid)
        { id = 273102, chance = 0.10, qty = 1 }, -- Blueprint: Cookie's Feast (Cookie)
        { id = 10401, chance = 0.05, qty = 1 }, -- Blackened Defias Gloves
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 20, maxLevel = 30,
    name = "Shadowfang Keep",
    zone = "Shadowfang Keep",
    category = "Dungeon",
    runsPerHour = 4,
    rawPerRunCopper = 8000,
    weightedDrops = {
        { id = 1292, chance = 0.33, qty = 1, vendorOnly = true }, -- Butcher's Cleaver
        { id = 6320, chance = 0.25, qty = 1, vendorOnly = true }, -- Commander's Crest
        { id = 6324, chance = 0.33, qty = 1, vendorOnly = true }, -- Robes of Arugal
        { id = 6220, chance = 0.33, qty = 1, vendorOnly = true }, -- Meteor Shard
        { id = 273096, chance = 0.10, qty = 1 }, -- Blueprint: Tanning Rack (Razorclaw the Butcher)
        { id = 273105, chance = 0.05, qty = 1 }, -- Blueprint: Toxin Study (Commander Springvale)
        { id = 2292, chance = 0.02, qty = 1 }, -- Necrology Robes
        { id = 1482, chance = 0.01, qty = 1 }, -- Shadowfang
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 24, maxLevel = 32,
    name = "Blackfathom Deeps",
    zone = "Blackfathom Deeps",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 10000,
    weightedDrops = {
        { id = 6905, chance = 0.33, qty = 1, vendorOnly = true }, -- Reef Axe
        { id = 273840, chance = 0.33, qty = 1, vendorOnly = true }, -- Cursed Murloc Eye
        { id = 1155, chance = 0.33, qty = 1, vendorOnly = true }, -- Rod of the Sleepwalker
        { id = 6909, chance = 0.33, qty = 1, vendorOnly = true }, -- Strike of the Hydra
        { id = 273141, chance = 0.10, qty = 1 }, -- Blueprint: Fishing Rack (Gelihast)
        { id = 251375, chance = 0.05, qty = 1 }, -- Plans: Veteran's Silvered Chain Leggings (Gelihast)
        { id = 3417, chance = 0.02, qty = 1 }, -- Onyx Claymore
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 24, maxLevel = 32,
    name = "The Stockade",
    zone = "The Stockade",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 6500,
    weightedDrops = {
        { id = 273805, chance = 0.33, qty = 1, vendorOnly = true }, -- Blackrock Harness
        { id = 273809, chance = 0.33, qty = 1, vendorOnly = true }, -- Hamhock's Cleaver
        { id = 273819, chance = 0.33, qty = 1, vendorOnly = true }, -- Boneslicer
        { id = 273827, chance = 0.25, qty = 1, vendorOnly = true }, -- Debt Collector
        { id = 251380, chance = 0.05, qty = 1 }, -- Plans: Veteran's Silvered Chain Helm (Targorr the Dread)
        { id = 4306, chance = 0.90, qty = 6 }, -- Silk Cloth
    },
})

-- Mid-Level Dungeons

ns:RegisterBuiltInFarm({
    minLevel = 29, maxLevel = 38,
    name = "Gnomeregan",
    zone = "Gnomeregan",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 12500,
    weightedDrops = {
        { id = 9453, chance = 0.33, qty = 1, vendorOnly = true }, -- Toxic Revenger
        { id = 9449, chance = 0.33, qty = 1, vendorOnly = true }, -- Manual Crowd Pummeler
        { id = 9459, chance = 0.25, qty = 1, vendorOnly = true }, -- Thermaplugg's Left Arm
        { id = 9492, chance = 0.25, qty = 1, vendorOnly = true }, -- Electromagnetic Gigaflux Reactivator
        { id = 274049, chance = 0.05, qty = 1 }, -- Schematic: 9-60 Battery Pack (Crowd Pummeler 9-60)
        { id = 9485, chance = 0.02, qty = 1 }, -- Vibroblade
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 29, maxLevel = 38,
    name = "Razorfen Kraul",
    zone = "Razorfen Kraul",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 11000,
    weightedDrops = {
        { id = 6687, chance = 0.33, qty = 1, vendorOnly = true }, -- Corpsemaker
        { id = 274161, chance = 0.33, qty = 1, vendorOnly = true }, -- Quillord Mail Leggings
        { id = 6694, chance = 0.33, qty = 1, vendorOnly = true }, -- Heart of Agamaggan
        { id = 6692, chance = 0.33, qty = 1, vendorOnly = true }, -- Pronged Reaver
        { id = 273103, chance = 0.05, qty = 1 }, -- Blueprint: Arcane Salvager (Charlga Razorflank)
        { id = 1488, chance = 0.02, qty = 1 }, -- Avenger's Armor
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 33, maxLevel = 41,
    name = "Scarlet Monastery (Library)",
    zone = "Scarlet Monastery",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 10000,
    weightedDrops = {
        { id = 7710, chance = 0.25, qty = 1, vendorOnly = true }, -- Loksey's Training Stick
        { id = 7714, chance = 0.16, qty = 1, vendorOnly = true }, -- Hypnotic Blade
        { id = 7713, chance = 0.16, qty = 1, vendorOnly = true }, -- Illusionary Rod
        { id = 274293, chance = 0.16, qty = 1, vendorOnly = true }, -- Spellsever Crossbow
        { id = 273109, chance = 0.10, qty = 1 }, -- Blueprint: Trapper's Workbench (Houndmaster Loksey)
        { id = 7730, chance = 0.02, qty = 1 }, -- Cobalt Crusher
        { id = 4306, chance = 0.90, qty = 8 }, -- Silk Cloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 36, maxLevel = 44,
    name = "Scarlet Monastery (Armory)",
    zone = "Scarlet Monastery",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 12000,
    weightedDrops = {
        { id = 7717, chance = 0.20, qty = 1, vendorOnly = true }, -- Ravager
        { id = 7718, chance = 0.20, qty = 1, vendorOnly = true }, -- Herod's Shoulder
        { id = 7719, chance = 0.20, qty = 1, vendorOnly = true }, -- Raging Berserker's Helm
        { id = 274295, chance = 0.20, qty = 1, vendorOnly = true }, -- Band of Crimson Light
        { id = 10332, chance = 0.05, qty = 1 }, -- Scarlet Boots
        { id = 4306, chance = 0.95, qty = 10 }, -- Silk Cloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 38, maxLevel = 46,
    name = "Scarlet Monastery (Cathedral)",
    zone = "Scarlet Monastery",
    category = "Dungeon",
    runsPerHour = 4,
    rawPerRunCopper = 14000,
    weightedDrops = {
        { id = 7726, chance = 0.25, qty = 1, vendorOnly = true }, -- Aegis of the Scarlet Commander
        { id = 7723, chance = 0.25, qty = 1, vendorOnly = true }, -- Mograine's Might
        { id = 7720, chance = 0.33, qty = 1, vendorOnly = true }, -- Whitemane's Chapeau
        { id = 7721, chance = 0.33, qty = 1, vendorOnly = true }, -- Hand of Righteousness
        { id = 10328, chance = 0.04, qty = 1 }, -- Scarlet Chestpiece
        { id = 4306, chance = 0.95, qty = 12 }, -- Silk Cloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 37, maxLevel = 46,
    name = "Razorfen Downs",
    zone = "Razorfen Downs",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 15000,
    weightedDrops = {
        { id = 10775, chance = 0.33, qty = 1, vendorOnly = true }, -- Carapace of Tuten'kash
        { id = 10769, chance = 0.33, qty = 1, vendorOnly = true }, -- Glowing Eye of Mordresh
        { id = 10762, chance = 0.16, qty = 1, vendorOnly = true }, -- Robes of the Lich
        { id = 274381, chance = 0.16, qty = 1, vendorOnly = true }, -- Coldbringer Spine
        { id = 254042, chance = 0.05, qty = 1 }, -- Pattern: Fiery Cord (Plaguemaw the Rotting)
        { id = 4338, chance = 0.80, qty = 8 }, -- Mageweave Cloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 41, maxLevel = 51,
    name = "Uldaman",
    zone = "Uldaman",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 19000,
    weightedDrops = {
        { id = 274430, chance = 0.25, qty = 1, vendorOnly = true }, -- Rock Sentinel Slicer
        { id = 9416, chance = 0.33, qty = 1, vendorOnly = true }, -- Grimlok's Charge
        { id = 9413, chance = 0.25, qty = 1, vendorOnly = true }, -- The Rockpounder
        { id = 9418, chance = 0.25, qty = 1, vendorOnly = true }, -- Stoneslayer
        { id = 252868, chance = 0.05, qty = 1 }, -- Pattern: Skulker's Leather Gauntlets (Archaedas)
        { id = 9425, chance = 0.005, qty = 1 }, -- Pendulum of Doom
        { id = 9429, chance = 0.005, qty = 1 }, -- Miner's Hat of the Deep
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 44, maxLevel = 54,
    name = "Zul'Farrak (Graveyard Solo)",
    zone = "Zul'Farrak",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 42000,
    weightedDrops = {
        { id = 4338, chance = 1.00, qty = 18 }, -- Mageweave Cloth
        { id = 4306, chance = 0.80, qty = 6 }, -- Silk Cloth
        { id = 18082, chance = 0.33, qty = 1, vendorOnly = true }, -- Zum'rah's Vexing Cane
        { id = 274642, chance = 0.33, qty = 1, vendorOnly = true }, -- Blood Ritual Ring
        { id = 252868, chance = 0.05, qty = 1 }, -- Pattern: Skulker's Leather Gauntlets (Witch Doctor Zum'rah)
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 46, maxLevel = 55,
    name = "Maraudon (Princess + Rotgrip + Gizlock)",
    zone = "Maraudon",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 22000,
    weightedDrops = {
        -- Princess estimates allow for all eight recorded gear outcomes.
        { id = 17713, chance = 0.125, qty = 1, vendorOnly = true }, -- Blackstone Ring
        { id = 17714, chance = 0.125, qty = 1, vendorOnly = true }, -- Bracers of the Stone Princess
        { id = 17715, chance = 0.125, qty = 1, vendorOnly = true }, -- Eye of Theradras
        { id = 17710, chance = 0.125, qty = 1, vendorOnly = true }, -- Charstone Dirk
        { id = 17711, chance = 0.125, qty = 1, vendorOnly = true }, -- Elemental Rockridge Leggings
        { id = 17732, chance = 0.33, qty = 1, vendorOnly = true }, -- Rotgrip Mantle
        { id = 17730, chance = 0.33, qty = 1, vendorOnly = true }, -- Gatorbite Axe
        { id = 17728, chance = 0.33, qty = 1, vendorOnly = true }, -- Albino Crocscale Boots
        { id = 17718, chance = 0.33, qty = 1, vendorOnly = true }, -- Gizlock's Hypertech Buckler
        { id = 17719, chance = 0.33, qty = 1, vendorOnly = true }, -- Inventor's Focal Sword
        { id = 17717, chance = 0.33, qty = 1, vendorOnly = true }, -- Megashot Rifle
        { id = 254098, chance = 0.05, qty = 1 }, -- Pattern: Frothing Gloves (Tinkerer Gizlock)
    },
})

-- High-Level Dungeons

ns:RegisterBuiltInFarm({
    minLevel = 54, maxLevel = 60,
    name = "DM East (Lashers — No Profs)",
    zone = "Dire Maul",
    category = "Dungeon",
    runsPerHour = 5,
    rawPerRunCopper = 35000,
    weightedDrops = {
        -- Lasher-route assumptions retained from the existing farm. No boss kills are required.
        { id = 13444, chance = 0.35, qty = 1 }, -- Major Mana Potion
        { id = 13446, chance = 0.35, qty = 1 }, -- Major Healing Potion
        { id = 14047, chance = 0.80, qty = 3 }, -- Runecloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 50, maxLevel = 60,
    name = "Sunken Temple",
    zone = "Sunken Temple",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 21000,
    weightedDrops = {
        { id = 10806, chance = 0.33, qty = 1, vendorOnly = true }, -- Vestments of the Atal'ai Prophet
        { id = 10808, chance = 0.33, qty = 1, vendorOnly = true }, -- Gloves of the Atal'ai Prophet
        { id = 10804, chance = 0.33, qty = 1, vendorOnly = true }, -- Fist of the Damned
        { id = 10835, chance = 0.14, qty = 1, vendorOnly = true }, -- Crest of Supremacy
        { id = 273119, chance = 0.05, qty = 1 }, -- Blueprint: Fishing Hut (Jammal'an the Prophet)
        { id = 15733, chance = 0.05, qty = 1 }, -- Pattern: Green Dragonscale Leggings
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 52, maxLevel = 60,
    name = "Blackrock Depths (Workshop & Flamelash)",
    zone = "Blackrock Depths",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 25000,
    weightedDrops = {
        { id = 11816, chance = 0.20, qty = 1, vendorOnly = true }, -- Angerforge's Battle Axe
        { id = 11822, chance = 0.25, qty = 1, vendorOnly = true }, -- Omnicast Boots
        { id = 11819, chance = 0.25, qty = 1, vendorOnly = true }, -- Second Wind
        { id = 11809, chance = 0.20, qty = 1, vendorOnly = true }, -- Flame Wrath
        { id = 273113, chance = 0.05, qty = 1 }, -- Blueprint: Master Forge (Golem Lord Argelmach)
        { id = 273122, chance = 0.05, qty = 1 }, -- Blueprint: Molten Foundry (Ambassador Flamelash)
        { id = 273127, chance = 0.10, qty = 1 }, -- Golem Heart (Golem Lord Argelmach)
        { id = 14047, chance = 0.85, qty = 10 }, -- Runecloth
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 58, maxLevel = 60,
    name = "Stratholme Live (Orb Run — 5-Man Split)",
    zone = "Stratholme",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 25000,
    weightedDrops = {
        -- Orb and cloth yields are per player. Named boss loot is split five ways.
        { id = 12811, chance = 0.60, qty = 1 }, -- Righteous Orb
        { id = 14047, chance = 1.00, qty = 14 }, -- Runecloth
        { id = 13348, chance = 0.09, qty = 0.2, vendorOnly = true }, -- Demonshear
        { id = 18718, chance = 0.09, qty = 0.2, vendorOnly = true }, -- Grand Crusader's Helm
        { id = 273117, chance = 0.05, qty = 0.2 }, -- Blueprint: Anarchist's Workbench (Ezra Grimm)
        { id = 273129, chance = 0.10, qty = 0.2 }, -- Essence of Anarchy (Ezra Grimm)
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 58, maxLevel = 60,
    name = "Scholomance",
    zone = "Scholomance",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 23000,
    weightedDrops = {
        { id = 276073, chance = 0.25, qty = 1, vendorOnly = true }, -- Band of the Damned
        { id = 14531, chance = 0.14, qty = 1, vendorOnly = true }, -- Frightskull Shaft
        { id = 18696, chance = 0.075, qty = 1, vendorOnly = true }, -- Intricately Runed Shield
        { id = 16731, chance = 0.055, qty = 1, vendorOnly = true }, -- Helm of Valor
        { id = 273121, chance = 0.05, qty = 1 }, -- Blueprint: Sewing Machine (Vectus)
        { id = 273112, chance = 0.05, qty = 1 }, -- Blueprint: Alchemy Laboratory (Ras Frostwhisper)
        { id = 273118, chance = 0.05, qty = 1 }, -- Blueprint: Plague Doctor's Laboratory (Doctor Theolen Krastinov)
        { id = 14047, chance = 0.85, qty = 10 }, -- Runecloth
    },
})

-- WoW Forever Exclusive Dungeons

ns:RegisterBuiltInFarm({
    minLevel = 13, maxLevel = 20,
    name = "Hall of Thanes",
    zone = "Hall of Thanes",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 4,
    rawPerRunCopper = 5000,
    weightedDrops = {
        { id = 271096, chance = 0.33, qty = 1, vendorOnly = true }, -- Aetherwisp Bracers
        { id = 271095, chance = 0.33, qty = 1, vendorOnly = true }, -- Fang of Magmatus
        { id = 270228, chance = 0.33, qty = 1, vendorOnly = true }, -- Golemheart Stave
        { id = 270256, chance = 0.33, qty = 1, vendorOnly = true }, -- Durgen's Crescent Axe
        { id = 270260, chance = 0.33, qty = 1, vendorOnly = true }, -- Direhammer Leggings
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 15, maxLevel = 22,
    name = "Ruins of Lordaeron",
    zone = "Ruins of Lordaeron",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 7000,
    weightedDrops = {
        { id = 271204, chance = 0.33, qty = 1, vendorOnly = true }, -- Meathook Slicer
        { id = 271203, chance = 0.33, qty = 1, vendorOnly = true }, -- Segmented Spider Leg
        { id = 271207, chance = 0.33, qty = 1, vendorOnly = true }, -- Rotmender's Leggings
        { id = 271215, chance = 0.33, qty = 1, vendorOnly = true }, -- Coldspire Staff
        { id = 273085, chance = 0.10, qty = 1 }, -- Blueprint: Fermenter (Rath'mael)
        { id = 286978, chance = 0.03, qty = 1 }, -- Rotmender's Garb
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 26, maxLevel = 33,
    name = "Excavation Site: Wetlands",
    zone = "Excavation Site: Wetlands",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 4,
    rawPerRunCopper = 11000,
    weightedDrops = {
        { id = 273024, chance = 0.33, qty = 1, vendorOnly = true }, -- Glinteye Slippers
        { id = 273027, chance = 0.33, qty = 1, vendorOnly = true }, -- Raptor's Gaze
        { id = 273029, chance = 0.33, qty = 1, vendorOnly = true }, -- Golemsight Long Gun
        { id = 273030, chance = 0.33, qty = 1, vendorOnly = true }, -- Ring of Power Regulation
        { id = 273106, chance = 0.10, qty = 1 }, -- Blueprint: Greenhouse (Shadetooth)
        { id = 273097, chance = 0.10, qty = 1 }, -- Blueprint: Rock Garden (Relic Guardian)
        { id = 287068, chance = 0.03, qty = 1 }, -- Excavated Dagger
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 28, maxLevel = 35,
    name = "City of Dalaran",
    zone = "City of Dalaran",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 13000,
    weightedDrops = {
        { id = 273033, chance = 0.33, qty = 1, vendorOnly = true }, -- Gravespike Repeater
        { id = 273046, chance = 0.33, qty = 1, vendorOnly = true }, -- Guardian's Dualblade
        { id = 273043, chance = 0.33, qty = 1, vendorOnly = true }, -- Wand of Mana Concentration
        { id = 273051, chance = 0.33, qty = 1, vendorOnly = true }, -- Violet Sorcerer's Mantle
        { id = 273099, chance = 0.10, qty = 1 }, -- Blueprint: Spinning Wheel (Unstable Sentinel)
        { id = 273103, chance = 0.05, qty = 1 }, -- Blueprint: Arcane Salvager (Shade of the Archmage)
        { id = 286989, chance = 0.03, qty = 1 }, -- Violet Sorcerer's Wraps
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 35, maxLevel = 42,
    name = "The Drowned City",
    zone = "The Drowned City",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 15000,
    weightedDrops = {
        -- Rare-boss estimates include both spawn and loot odds.
        { id = 286649, chance = 0.10, qty = 1, vendorOnly = true }, -- Tidebound Dagger
        { id = 286662, chance = 0.10, qty = 1, vendorOnly = true }, -- Deep-Dweller's Grips
        { id = 286650, chance = 0.10, qty = 1, vendorOnly = true }, -- Pyromancer's Baton
        { id = 271718, chance = 0.05, qty = 1 }, -- Linken's Boots of Iron (Captain Dreadrise)
        { id = 287005, chance = 0.03, qty = 1 }, -- Sword of Dismemberment
        { id = 286999, chance = 0.03, qty = 1 }, -- Deathcrawler's Chest
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 40, maxLevel = 47,
    name = "Krol'dok Stronghold",
    zone = "Krol'dok Stronghold",
    continent = "Eastern Kingdoms",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 18000,
    weightedDrops = {
        { id = 274995, chance = 0.33, qty = 1, vendorOnly = true }, -- Slavecrusher Scepter
        { id = 274998, chance = 0.33, qty = 1, vendorOnly = true }, -- Shadowlight Athame
        { id = 275005, chance = 0.33, qty = 1, vendorOnly = true }, -- Krol'dok Warplate Chest
        { id = 275007, chance = 0.25, qty = 1, vendorOnly = true }, -- Mugg's Jabber
        { id = 273101, chance = 0.10, qty = 1 }, -- Blueprint: Expert Campfire (Slavecrusher Grox)
        { id = 287014, chance = 0.03, qty = 1 }, -- Krol'dok Warplate Pauldrons
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 48, maxLevel = 55,
    name = "Alcaz Prison",
    zone = "Alcaz Prison",
    continent = "Kalimdor",
    category = "Dungeon",
    runsPerHour = 3,
    rawPerRunCopper = 19000,
    weightedDrops = {
        { id = 276733, chance = 0.33, qty = 1, vendorOnly = true }, -- Grips of Control
        { id = 276735, chance = 0.33, qty = 1, vendorOnly = true }, -- Tidesong Wand
        { id = 276739, chance = 0.33, qty = 1, vendorOnly = true }, -- Cutthroat Chestguard
        { id = 276742, chance = 0.33, qty = 1, vendorOnly = true }, -- Girdle of Extracted Answers
        { id = 276746, chance = 0.33, qty = 1, vendorOnly = true }, -- Defias Enforcer's Legguards
        { id = 287019, chance = 0.03, qty = 1 }, -- Defias Enforcer's Mask
        { id = 287020, chance = 0.03, qty = 1 }, -- Defias Enforcer's Chest
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 55, maxLevel = 60,
    name = "Blackmaw Hold",
    zone = "Blackmaw Hold",
    continent = "Kalimdor",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 22000,
    weightedDrops = {
        { id = 280056, chance = 0.33, qty = 1, vendorOnly = true }, -- Flameslash Crescent
        { id = 280059, chance = 0.33, qty = 1, vendorOnly = true }, -- Tuskblade Halberd
        { id = 280063, chance = 0.33, qty = 1, vendorOnly = true }, -- Bloodfur Bulwark
        { id = 280065, chance = 0.33, qty = 1, vendorOnly = true }, -- Behemoth Bones
        { id = 280075, chance = 0.33, qty = 1, vendorOnly = true }, -- Bleak Eye Shoulderplates
        { id = 287034, chance = 0.03, qty = 1 }, -- Grove Subjugator's Blade
        { id = 252893, chance = 0.05, qty = 1 }, -- Pattern: Timbermaw Tunic
    },
})

ns:RegisterBuiltInFarm({
    minLevel = 58, maxLevel = 60,
    name = "Shaper's Terrace",
    zone = "Shaper's Terrace",
    continent = "Kalimdor",
    category = "Dungeon",
    runsPerHour = 2,
    rawPerRunCopper = 25000,
    weightedDrops = {
        { id = 280010, chance = 0.33, qty = 1, vendorOnly = true }, -- Gargantuan Wristguards
        { id = 280018, chance = 0.33, qty = 1, vendorOnly = true }, -- Hammer of Thundering Hooves
        { id = 280022, chance = 0.33, qty = 1, vendorOnly = true }, -- Scaleguard Scimitar
        { id = 280023, chance = 0.33, qty = 1, vendorOnly = true }, -- Nanaya's Control Spire
        { id = 273116, chance = 0.05, qty = 1 }, -- Blueprint: Arcane Forge (Nanaya)
        { id = 273128, chance = 0.10, qty = 1 }, -- Maker's Spark (Nanaya)
        { id = 287037, chance = 0.03, qty = 1 }, -- Shaper's Robe
        { id = 252938, chance = 0.05, qty = 1 }, -- Pattern: Blue Dragonscale Helm
    },
})
-- #endregion | Functions
