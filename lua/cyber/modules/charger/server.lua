-- Charge station registered from autorun: the entities/ folder was not picked
-- up by the game, so the class is registered explicitly here.

local ENT = {}
ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Cyber Charge Station"
ENT.Category = "Cyber"
ENT.Spawnable = true
ENT.AdminOnly = false

local MODEL = "models/props_combine/suit_charger001.mdl"

local function battCfg()
	return (Cyber and Cyber.Battery) or {}
end

function ENT:Initialize()
	self:SetModel(MODEL)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetCollisionGroup(COLLISION_GROUP_NONE)
	self:SetUseType(SIMPLE_USE)

	local phys = self:GetPhysicsObject()
	if IsValid(phys) then phys:Wake() end

	self.NextFx = 0
	self:SetNW2Bool("cyber_charging", false)

	-- запас станции: тратится на заряд и не восстанавливается
	self.ChargeLeft = battCfg().StationCapacity or 500
	self:SetNW2Float("cyber_charge_left", self.ChargeLeft)
	self:PlaySequence({ "idle", "Idle" })

	-- ставим на поверхность и фиксируем: станция не должна падать
	timer.Simple(0, function()
		if IsValid(self) then self:SnapToSurface() end
	end)
end

-- Ванильная анимация модели: первая найденная последовательность из списка.
function ENT:PlaySequence(names)
	for _, nm in ipairs(names) do
		local seq = self:LookupSequence(nm)
		if seq and seq ~= -1 then
			self:ResetSequence(seq)
			self:SetCycle(0)
			self:SetPlaybackRate(1)
			return true
		end
	end
	return false
end

-- Прилипает к полу или стене под собой и замирает. Углы берём только по yaw,
-- чтобы модель не ложилась набок, когда её вешают на вертикальную поверхность.
function ENT:SnapToSurface()
	local pos = self:GetPos()
	local ang = self:GetAngles()
	local fwd = ang:Forward()

	local function floor()
		local tr = util.TraceLine({
			start = pos + Vector(0, 0, 8),
			endpos = pos - Vector(0, 0, 160),
			filter = self,
			mask = MASK_SOLID,
		})
		if tr.Hit and not tr.HitSky then
			self:SetPos(tr.HitPos + Vector(0, 0, 2))
			self:SetAngles(Angle(0, ang.y, 0))
			self:Pin()
			return true
		end
	end

	local function wall()
		local tr = util.TraceLine({
			start = pos,
			endpos = pos - fwd * 96,
			filter = self,
			mask = MASK_SOLID,
		})
		if tr.Hit and not tr.HitSky then
			local n = tr.HitNormal
			-- лицом от стены, спиной к ней; модель остаётся вертикальной
			self:SetPos(tr.HitPos + n * 2)
			self:SetAngles(Angle(0, (-n):Angle().y + 180, 0))
			self:Pin()
			return true
		end
	end

	-- sandbox ставит SENT углами по нормали поверхности: горизонт — пол,
	-- иначе это стена и прилипать надо к ней, а не к полу внизу
	if math.abs(fwd.z) > 0.55 then
		if floor() then return end
		wall()
	else
		if wall() then return end
		floor()
	end
end

-- Фиксируем, но не убираем коллизию: сквозь станцию нельзя пройти.
function ENT:Pin()
	self:SetVelocity(vector_origin)
	local phys = self:GetPhysicsObject()
	if IsValid(phys) then
		phys:EnableGravity(false)
		phys:EnableMotion(false)
		phys:Sleep()
	end
end

-- Кто сейчас пользуется станцией: смотрит на неё и держит E вплотную.
function ENT:FindUser()
	local range = battCfg().StationRange or 120
	local rangeSqr = range * range
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:KeyDown(IN_USE) then
			local tr = ply:GetEyeTrace()
			if tr and tr.Entity == self and ply:GetPos():DistToSqr(self:GetPos()) <= rangeSqr then
				return ply
			end
		end
	end
end

function ENT:Charge(ply)
	local cfg = battCfg()

	-- запас станции кончился: заряжать нечем
	if (self.ChargeLeft or 0) <= 0 then
		local now = CurTime()
		if now >= (self.NextEmptyFx or 0) then
			self.NextEmptyFx = now + math.max(SoundDuration("items/suitchargeno1.wav") or 1, 1)
			self:EmitSound("items/suitchargeno1.wav", 64, 100, 0.6)
			self:PlaySequence({ "empty", "Empty", "close", "Close" })
		end
		return false
	end

	local maxB = math.max(tonumber(ply:GetNW2Float("cyber_battery_max", cfg.Max or 100)) or (cfg.Max or 100), 1)
	local cur = tonumber(ply.CyberBat) or tonumber(ply:GetNW2Float("cyber_battery", 0)) or 0
	cur = math.Clamp(cur, 0, maxB)
	if cur >= maxB - 0.01 then
		self.PlayedOk = self.PlayedOk or false
		if not self.PlayedOk then
			self.PlayedOk = true
			self:EmitSound("items/suitchargeok1.wav", 68, 100, 0.7)
			self:PlaySequence({ "close", "Close", "idle", "Idle" })
		end
		return false
	end
	self.PlayedOk = false

	local rate = cfg.StationRate or 25
	-- заряд ограничен и батареей игрока, и остатком на станции
	local add = math.min(rate * FrameTime(), maxB - cur, self.ChargeLeft)
	if add <= 0 then return false end

	self.ChargeLeft = math.max(0, self.ChargeLeft - add)
	self:SetNW2Float("cyber_charge_left", self.ChargeLeft)

	ply.CyberBat = cur + add
	ply:SetNW2Float("cyber_battery", ply.CyberBat)
	ply:SetNW2Float("cyber_battery_max", maxB)

	return true
end

-- Один управляемый звук заряда: перезапускается по окончании и глушится,
-- как только игрок отпустил E. EmitSound тут копил бы копии.
function ENT:StartChargeSound()
	if not self.ChargeSound then
		self.ChargeSound = CreateSound(self, "items/suitcharge1.wav")
		self.ChargeSound:SetSoundLevel(64)
	end
	self.ChargeSound:PlayEx(0.55, math.random(96, 108))
	local dur = SoundDuration("items/suitcharge1.wav") or 1
	self.ChargeSoundUntil = CurTime() + math.max(dur, 0.2)
end

function ENT:StopChargeSound()
	if self.ChargeSound then self.ChargeSound:Stop() end
	self.ChargeSoundUntil = nil
end

function ENT:OnRemove()
	self:StopChargeSound()
end


function ENT:Think()
	local ply = self:FindUser()
	local charging = false

	if IsValid(ply) and ply:GetNW2Bool("cyber_active", false) then
		-- светится и открывается только когда реально льётся заряд
		charging = self:Charge(ply) == true
	end

	-- открытая створка на время заряда, закрытая — когда рядом никого
	if charging and not self.Animating then
		self.Animating = true
		self:PlaySequence({ "open", "Open", "charge", "Charge", "active" })
	elseif not charging and self.Animating then
		self.Animating = false
		self:PlaySequence({ "close", "Close", "idle", "Idle" })
	end

	-- звук живёт ровно столько, сколько идёт заряд
	if charging then
		if not self.ChargeSoundUntil or CurTime() >= self.ChargeSoundUntil then
			self:StartChargeSound()
		end
	elseif self.ChargeSoundUntil then
		self:StopChargeSound()
	end

	if self:GetNW2Bool("cyber_charging", false) ~= charging then
		self:SetNW2Bool("cyber_charging", charging)
	end

	self:NextThink(CurTime() + 0.05)
	return true
end

function ENT:Use(activator)
	if not IsValid(activator) or not activator:IsPlayer() then return end
	if not activator:GetNW2Bool("cyber_active", false) then return end
	-- короткий отклик на нажатие; сама зарядка идёт в Think, пока держат E
	self:EmitSound("buttons/button17.wav", 60, 110, 0.5)
end

scripted_ents.Register(ENT, "cyber_charger")
