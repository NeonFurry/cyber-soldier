-- Общая конфигурация аддона Cyber OS (сервер + клиент)

Cyber = Cyber or {}

-- Переводы вынесены в отдельный файл, чтобы не раздувать конфиг.
include("cyber/core/localization.lua")

Cyber.Version = "5.0"

-- Модели, при выборе которых включается режим. Пути — в нижнем регистре.
Cyber.Models = {
	["models/graymore/inhv3wartype_pm.mdl"] = true,
}

Cyber.Health = 500

-- Шаги: звук играется по фазам анимации ходьбы (0..1 внутри цикла).
-- Если звук приходит на полшага раньше/позже касания стопы — сдвинуть оба
-- значения на эту разницу (например { 0.5, 1.0 }).
Cyber.StepPhases = { 0.25, 0.75 }
-- Запасной вариант: шаг по пройденной дистанции, если цикл анимации замер.
Cyber.StepLength = 90

-- Ночное видение: яркость пятна. 1 — как штатный фонарь, выше — засвечивает
-- стены в упор, ниже — становится тускло. Подбирается конваром
-- cyber_nv_brightness прямо в игре.
-- Ambient — слабая подсветка всего кадра: поднимает чёрный, чтобы в темноте
-- читались контуры и детали, не делая пятно фонаря ярким.
-- Tint — сила зелёной тонировки. Конвары: cyber_nv_brightness, cyber_nv_fov,
-- cyber_nv_range, cyber_nv_ambient, cyber_nv_tint; сброс — cyber_nv_reset.
Cyber.NV = { Brightness = 0.1, Ambient = 10, Tint = 22, FarZ = 8000, FOV = 120 }

-- Способности: включаются и выключаются клавишей.
-- Cooldown — пауза после выключения; Range — дальность скана в юнитах.
Cyber.Abilities = {
	Shield = { Cooldown = 25 },
	Scan = { Cooldown = 0, Range = 2000, ToggleDelay = 0.2 },
	Stealth = { Cooldown = 15, DetectionMul = 0.35, SpeedMul = 0.8 },
	Dash = { Cooldown = 1.5, Power =150, Length=0.16, IFrames = 0.35, Up = 80, MaxDist = 1270 },
	-- Рост силы с уровнем ветки (lvl 1 = множитель 1). Бонус тёмен level-1 на шаг.
	DashPowerPerLevel = 0.10,    -- +10% мощности рывка за уровень
	DashIFramesPerLevel = 0.03,  -- +0.03 с неуязвимости за уровень
	EmpRangePerLevel = 0.10,     -- +10% радиуса за уровень
	EmpDamagePerLevel = 10,      -- +10 базового урона технике за уровень
	StealthPerLevel = 0.12,      -- -12% дальности обнаружения вас сканером за уровень
	EMP = { Cooldown = 20, Range = 800, Duration = 4 },
}

-- Клавиши способностей задаются в lua/autorun/client/cyber_client.lua: F — скан, M — щит.

-- Прокачка кибер-солдата.
Cyber.Upgrades = {
	MaxLevel = 9,
	-- Максимум уровней для каждой ветки (иначе MaxLevel).
	MaxLevels = {
		health = 8, cooldown = 6, damage = 4, armor = 8,
		shield = 6, scan = 3, emp = 2, resist = 8, regen = 8,
		speed = 7, crit = 5, lifesteal = 5, crates = 4, stealth = 5, battery = 8, shock = 3,
	},
	-- Цена покупки уровня: UpgradeCosts[n] = стоимость перехода на уровень n (с n-1 на n).
	UpgradeCosts = { 1, 2, 3, 5, 7, 10, 14, 20 },
	PointsPerKill = 1,
	Order = { "health", "cooldown", "damage", "armor", "shield", "scan", "emp", "resist", "regen", "speed", "crit", "lifesteal", "crates", "stealth", "battery", "shock" },
	-- Порядок покупки «Купить всё»: сначала самые полезные ветки (не совпадает с колонками дерева).
	BuyPriority = { "damage", "crit", "health", "resist", "armor", "regen", "lifesteal", "cooldown", "battery", "speed", "stealth", "shield", "scan", "emp", "crates", "shock" },
	Info = {
		health = { Name = { ru = "ЗДОРОВЬЕ", en = "HEALTH" }, Desc = { ru = "Максимальный запас здоровья", en = "Maximum health" } },
		cooldown = { Name = { ru = "ОТКАТ СПОСОБНОСТЕЙ", en = "ABILITY COOLDOWN" }, Desc = { ru = "Способности быстрее восстанавливаются", en = "Abilities recover faster" } },
		damage = { Name = { ru = "УРОН", en = "DAMAGE" }, Desc = { ru = "Сила вашего оружия", en = "Your weapon damage" } },
		armor = { Name = { ru = "БРОНЯ", en = "ARMOR" }, Desc = { ru = "Максимальный запас брони", en = "Maximum armor" } },
		shield = { Name = { ru = "ЩИТ", en = "SHIELD" }, Desc = { ru = "Открывает щит и усиливает его блок", en = "Unlocks the shield and boosts its block" } },
		scan = { Name = { ru = "СКАНЕР", en = "SCANNER" }, Desc = { ru = "Увеличивает дальность обнаружения целей", en = "Increases target detection range" } },
		emp = { Name = { ru = "ЭМИ", en = "EMP" }, Desc = { ru = "Открывает импульс, глушащий киборгов и технику", en = "Unlocks the pulse that jams cyborgs and tech" } },
		resist = { Name = { ru = "ЗАЩИТА", en = "DEFENSE" }, Desc = { ru = "Снижение урона; макс. уровень — щит блокирует всё", en = "Damage reduction; max level shield blocks all" } },
		regen = { Name = { ru = "РЕГЕНЕРАЦИЯ", en = "REGENERATION" }, Desc = { ru = "Восстановление здоровья со временем", en = "Health recovery over time" } },
		speed = { Name = { ru = "СКОРОСТЬ", en = "SPEED" }, Desc = { ru = "Скорость передвижения в кибер-режиме", en = "Movement speed in cyber mode" } },
		crit = { Name = { ru = "КРИТ", en = "CRIT" }, Desc = { ru = "Шанс удвоить урон", en = "Chance to double damage" } },
		lifesteal = { Name = { ru = "ВАМПИРИЗМ", en = "LIFESTEAL" }, Desc = { ru = "Лечит долю нанесённого урона", en = "Heals a share of damage dealt" } },
		crates = { Name = { ru = "СБОРЩИК", en = "SCAVENGER" }, Desc = { ru = "Больше чипов из энергоящика", en = "More chips per energy crate" } },
		stealth = { Name = { ru = "СТЕЛС", en = "STEALTH" }, Desc = { ru = "Тише шаги и хуже обнаружение сканерами; открывает режим скрытности", en = "Quieter steps and lower scanner detection; unlocks stealth mode" } },
		battery = { Name = { ru = "БАТАРЕЯ", en = "BATTERY" }, Desc = { ru = "Больше ёмкости и меньше расход заряда", en = "More capacity and lower charge drain" } },
		shock = { Name = { ru = "АМОРТИЗАТОРЫ", en = "SHOCK ABSORBERS" }, Desc = { ru = "Снижает урон от падения; макс. уровень — без урона", en = "Reduces fall damage; max level takes none" } },
	},
}

-- Скорость кибер-солдата относительно обычной
Cyber.Speed = { Run = 1.35, Walk = 1.25, Jump = 1.15 }

-- Неуязвимость после респавна (секунды). 0 — выключено.
Cyber.SpawnProtectTime = 2

-- Заряд батареи: способности тратят энергию; на низком заряде — сильное замедление.
Cyber.Battery = {
	Max = 100,
	Regen = 0,            -- авто-регена нет: заряжаться можно только на станции
	ShieldDrain = 8,      -- щит, в секунду
	ScanDrain = 1,        -- сканер, в секунду
	StealthDrain = 5,     -- скрытность, в секунду
	ShieldCost = 10,      -- разовая цена включения щита
	ScanCost = 2,         -- разовая цена включения сканера
	StealthCost = 8,      -- разовая цена включения скрытности
	MoveDrain = 1,        -- расход при движении, в секунду
	RunSpeed = 300,       -- порог скорости «бег»
	RunDrain = 2.5,       -- дополнительный расход при беге, в секунду
	ActionDrain = 0.4,    -- расход за нанесённый удар
	DashCost = 1,        -- рывок
	EmpCost = 30,         -- ЭМИ
	MinToStart = 15,      -- минимум для включения щита/скана/стелса
	LowPower = 10,        -- ниже этого заряда включается замедление
	LowPowerSpeed = 0.4,  -- множитель скорости при разряде
	GeneratorRegen = 0.25, -- на максимуме БАТАРЕИ: подзарядка при ходьбе (слабее расхода), в секунду
	StationRate = 25,     -- заряд станции (ent_cyber_charger) в секунду, пока держишь E
	StationRange = 120,   -- на какой дистанции станция даёт заряд
	ScanChargeThreshold = 0.3, -- ниже этого процента заряда станции видны на скане
	StationCapacity = 500, -- запас заряда на станции: тратится и не восстанавливается
	CapacityPerLevel = 0.20, -- +20% ёмкости за уровень ветки БАТАРЕЯ
	DrainPerLevel = 0.10,    -- -10% расхода заряда за уровень ветки БАТАРЕЯ
}

-- Источники чипов: чипы НЕ даются за убийства или урон — только за переработку
-- энергетических пропов, спавнящихся по карте.
-- Система боссов: один случайный враждебный NPC становится боссом.
-- По умолчанию выключена, включается в F3 -> АДМИН.
Cyber.Boss = {
	HealthMul = 9,         -- множитель здоровья босса
	DamageMul = 2.2,       -- множитель урона босса
	Scale = 1.0,           -- размер модели босса (1.35 ломает хитбоксы нек. NPC, напр. poison zombie)
	DamageResist = 0.15,   -- босс получает на 15% меньше урона
	Reward = 40,           -- чипов за убийство босса
	RespawnDelay = 45,     -- секунд до появления следующего босса
	MaxHealthCap = 18000,  -- потолок здоровья
	AbilityInterval = 6,   -- пауза между способностями
	SuppressTime = 8,      -- сколько блокируются способности игрока
	GlitchTime = 6,        -- длительность визуальных помех
	DrainAmount = 50,      -- сколько заряда высасывает
	ScanShow = true,       -- подсвечивать босса сканером
}

Cyber.ChipSources = {
	ChipsPerCrate = 2,
	CrateDespawn = 20,        -- секунд до исчезновения пропа
	CrateCooldown = 5,        -- секунд между переработками
	CrateMax = 4,             -- максимум одновременно на сервере
	CrateRespawn = 30,        -- секунд до нового спавна, если максимум не достигнут
	CrateMinSpawnDist = 500,  -- ящик не должен спавниться ближе этой дистанции к точке спавна
	CrateMinDist = 800,       -- ближняя граница спавна ящика от случайного игрока
	CrateMaxDist = 2500,      -- дальняя граница спавна ящика от случайного игрока
	SearchRadius = 150,       -- радиус взаимодействия с пропом
	RareChance = 0.2,         -- шанс, что ящик будет редким
	RareMult = 3,             -- множитель чипов у редкого ящика
	RareModel = "models/props_c17/consolebox01a.mdl",
}

-- Как часто обновлять метки скана (секунды); чем выше — тем меньше сетевой трафик
Cyber.ScanTickInterval = 1

-- Взлом техники: устройство считает взломщика другом и атакует Combine.
Cyber.Hack = {
	Cost = 10,
	Range = 4000,
	Classes = {
		npc_cscanner = true, npc_clawscanner = true, npc_manhack = true,
		npc_rollermine = true, npc_turret_floor = true, npc_turret_ceiling = true,
		npc_turret_ground = true, npc_sentry = true, npc_hunter = true,
	},
	-- классы с этими подстроками (Hunter Elite, Hunter Golden и т.п.)
	Patterns = { "hunter" },
}

function Cyber.CanHackClass(cls)
	cls = tostring(cls or "")
	local h = Cyber.Hack
	if h.Classes and h.Classes[cls] then return true end
	for _, p in ipairs(h.Patterns or {}) do
		if string.find(cls, p, 1, true) then return true end
	end
	return false
end

-- Подключение к JMod-устройствам (powerbank, генераторы): заряд в кибер-батарею
Cyber.JMod = {
	Transfer = 100,   -- сколько единиц забирать за одно подключение
	Range = 400,      -- максимальная дистанция до устройства
}

-- Блокировка урона в процентах: база 1%, +9% за уровень resistance (5 ур = 46%)
Cyber.DamageBlock = { Base = 1, PerLevel = 9 }

-- Показывать в скане пропы, созданные картой (декор). По умолчанию скрыты.
Cyber.ScanWorldProps = false

-- Щит блокирует процент урона, пока активен: 40% + 10% за уровень, на 5 ур — 100%
Cyber.ShieldBlock = { Base = 40, PerLevel = 10 }

-- Отражение урона на макс. уровне ЗАЩИТЫ, пока щит активен: доля врагу обратно
Cyber.ShieldReflect = 0.5

-- Перегрев: мгновенно сбрасывает кулдауны щита и скана за чипы
Cyber.Overload = { Cost = 3, MaxFreq = 5 }

-- Порог HP для аварийного оверлея
Cyber.LowHPThreshold = 0.15

-- Типы урона, которые частично блокируются (щит блокирует всё на 100%)
Cyber.BlockedDamage = {
	DMG_BULLET,
	DMG_BUCKSHOT,
	DMG_BLAST,
	DMG_CLUB,
	DMG_SLASH,
	DMG_CRUSH,
	DMG_SHOCK,
	DMG_SONIC,
	DMG_ENERGYBEAM,
	DMG_PLASMA,
	DMG_ACID,
	DMG_POISON,
	DMG_NERVEGAS,
	DMG_RADIATION,
	DMG_BURN,
	DMG_SLOWBURN,
	DMG_DROWN,
	DMG_PARALYZE,
	DMG_VEHICLE,
	DMG_DISSOLVE,
	DMG_PHYSGUN,
	DMG_DIRECT,
	DMG_AIRBOAT,
	-- DMG_FALL намеренно не заблокирован, чтобы игрок не застревал в ямах.
}

local gameLang = GetConVar and GetConVar("gmod_language")
Cyber.DefaultLang = (gameLang and string.sub(gameLang:GetString(), 1, 2) == "ru") and "ru" or "en"

function Cyber.L(key, lang)
	local pack = Cyber.Loc[lang or Cyber.DefaultLang or "en"] or Cyber.Loc.en
	local s = pack[key]
	if s == nil then s = Cyber.Loc.en[key] end
	return s or tostring(key)
end