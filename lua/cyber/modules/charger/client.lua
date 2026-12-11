-- Client side of the charge station: glow while charging.

local glow

local ENT = {}
ENT.Type = "anim"
ENT.Base = "base_gmodentity"

function ENT:Draw()
	self:DrawModel()

	if not self:GetNW2Bool("cyber_charging", false) then return end

	glow = glow or Material("sprites/light_glow02_add")
	if not glow then return end

	local pos = self:GetPos() + self:GetUp() * 34 + self:GetForward() * 6
	local pulse = 0.75 + math.abs(math.sin(CurTime() * 6)) * 0.25
	render.SetMaterial(glow)
	render.DrawSprite(pos, 70 * pulse, 70 * pulse, Color(60, 255, 220, 130))
	render.DrawSprite(pos, 150 * pulse, 150 * pulse, Color(40, 200, 190, 45))
end

scripted_ents.Register(ENT, "cyber_charger")
