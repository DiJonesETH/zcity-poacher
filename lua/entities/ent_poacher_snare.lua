AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Snare"
ENT.Spawnable = false
ENT.RenderGroup = RENDERGROUP_TRANSLUCENT

ENT.ArmTime = 1.5
ENT.LoopRadius = 18
ENT.NeckHeight = 62 -- height of the loop, standing eye level is 64
ENT.NeckRadius = 14
ENT.HangFeetHeight = 105 -- not higher than that, so others can reach the wire
ENT.HangNeckHeight = 92
ENT.HoistTime = 1.5
ENT.NeckDeathTime = 14
ENT.OxygenLossTime = 9
ENT.HoistTolerance = 40 -- body that is still further than that is stuck on something

local neckBones = {"ValveBiped.Bip01_Head1"}
local feetBones = {
	{"ValveBiped.Bip01_L_Foot", "llegamputated"},
	{"ValveBiped.Bip01_R_Foot", "rlegamputated"},
}

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Neck")
	self:NetworkVar("Bool", 1, "Sprung")
	self:NetworkVar("Vector", 0, "Floor")
	self:NetworkVar("Entity", 0, "Planter")
	self:NetworkVar("Entity", 1, "Victim")
end

function ENT:Initialize()
	if CLIENT then return end

	-- entity without a model is not sent to clients
	self:SetModel("models/hunter/plates/plate.mdl")
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:DrawShadow(false)

	self.ArmedAt = CurTime() + self.ArmTime
end

function ENT:GetHeldPos()
	local rag = self:GetVictim()
	if not IsValid(rag) then return end

	if SERVER then
		local held = self.Held and self.Held[1]
		local phys = held and rag:GetPhysicsObjectNum(held.num)

		return IsValid(phys) and phys:GetPos() or nil
	end

	local bone = rag:LookupBone(self:GetNeck() and "ValveBiped.Bip01_Head1" or "ValveBiped.Bip01_L_Foot")

	return bone and rag:GetBonePosition(bone)
end

function ENT:GetWire()
	local top = self:GetPos()

	if self:GetSprung() then return top, self:GetHeldPos() or top end

	return top, self:GetFloor() + Vector(0, 0, self:GetNeck() and self.NeckHeight or 1)
end

if CLIENT then
	local wire_color = Color(200, 200, 200)

	function ENT:Think()
		local top, floor = self:GetPos(), self:GetFloor()
		self:SetRenderBoundsWS(Vector(top.x, top.y, floor.z), top, Vector(40, 40, 10))
		self:SetNextClientThink(CurTime() + 1)

		return true
	end

	function ENT:Draw()
	end

	function ENT:DrawTranslucent()
		local from, to = self:GetWire()
		local sprung = self:GetSprung()

		wire_color.a = sprung and 170 or hg.Poacher.GetWireAlpha(self, from, to)
		if wire_color.a < 1 then return end

		render.SetColorMaterial()
		render.DrawBeam(from, to, sprung and 0.3 or 0.15, 0, 1, wire_color)

		if sprung then return end

		local radius = self:GetNeck() and 8 or self.LoopRadius * 0.6
		local last = to + Vector(radius, 0, 0)

		for i = 1, 16 do
			local rad = math.rad(i * 22.5)
			local pos = to + Vector(math.cos(rad) * radius, math.sin(rad) * radius, 0)
			render.DrawBeam(last, pos, 0.15, 0, 1, wire_color)
			last = pos
		end
	end

	return
end

function ENT:IsCaught(ply)
	if ply == self:GetPlanter() or not ply:Alive() or not ply.organism then return false end
	if ply:InVehicle() or IsValid(ply.FakeRagdoll) or ply:GetMoveType() ~= MOVETYPE_WALK then return false end

	local floor = self:GetFloor()

	if self:GetNeck() then
		local diff = ply:EyePos() - floor

		return math.abs(diff.z - self.NeckHeight) < 12 and diff:Length2DSqr() < self.NeckRadius ^ 2
	end

	local diff = ply:GetPos() - floor

	return math.abs(diff.z) < 20 and diff:Length2DSqr() < self.LoopRadius ^ 2
end

-- grabs the ragdoll and starts to lift it, returns false if there is nothing to hold
function ENT:Catch(rag, org)
	local names = {}

	if self:GetNeck() then
		names = neckBones
	else
		for _, info in ipairs(feetBones) do
			if not org or not org[info[2]] then names[#names + 1] = info[1] end
		end
	end

	self.Held = {}

	for _, name in ipairs(names) do
		local bone = rag:LookupBone(name)
		local num = bone and rag:TranslateBoneToPhysBone(bone) or -1
		local phys = num >= 0 and rag:GetPhysicsObjectNum(num)

		if IsValid(phys) then
			self.Held[#self.Held + 1] = {num = num, mass = phys:GetMass()}
			phys:SetMass(40) -- light foot can't hold the whole body
		end
	end

	if #self.Held == 0 then return false end

	rag.PoacherSnare = self
	self:SetVictim(rag)
	self:SetSprung(true)
	self.HoistEnd = CurTime() + self.HoistTime
	self.HangTime = 0
	self.LastThink = CurTime()

	rag:EmitSound("weapons/crossbow/reload1.wav", 65, 120)

	return true
end

function ENT:Spring(ply)
	local org = ply.organism
	if not self:GetNeck() and org.llegamputated and org.rlegamputated then return end

	hg.Fake(ply, nil, true)

	local rag = ply.FakeRagdoll
	if not IsValid(rag) or not self:Catch(rag, org) then return end

	if self:GetNeck() then
		ply:Notify("The wire... it's around my neck...", 10, "poacher_snare", 0)
	else
		ply:Notify("Something caught my legs! I can't free myself, I need help!", 10, "poacher_snare", 0)
	end
end

function ENT:GetHangPoint(index)
	local top, floor = self:GetPos(), self:GetFloor()
	local height = self:GetNeck() and self.HangNeckHeight or self.HangFeetHeight
	local side = #self.Held > 1 and (index == 1 and -3 or 3) or 0

	return Vector(top.x + side, top.y, math.min(top.z - 8, floor.z + height))
end

function ENT:Hoist(rag, dt)
	local done = true

	for num = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(num)
		if IsValid(phys) then
			phys:Wake()
			phys:ApplyForceCenter(-physenv.GetGravity() * phys:GetMass() * dt * 0.8)
		end
	end

	for i, held in ipairs(self.Held) do
		local phys = rag:GetPhysicsObjectNum(held.num)
		if not IsValid(phys) then continue end

		local target = self:GetHangPoint(i)

		phys:ComputeShadowControl({
			secondstoarrive = 0.25,
			pos = target,
			angle = phys:GetAngles(),
			maxangular = 0,
			maxangulardamp = 0,
			maxspeed = 1500,
			maxspeeddamp = 1500,
			dampfactor = 0.8,
			teleportdistance = 0,
			deltatime = dt,
		})

		if phys:GetPos():DistToSqr(target) > 144 then done = false end
	end

	return done
end

function ENT:IsStuck(rag)
	for i, held in ipairs(self.Held) do
		local phys = rag:GetPhysicsObjectNum(held.num)
		if IsValid(phys) and phys:GetPos():Distance(self:GetHangPoint(i)) > self.HoistTolerance then return true end
	end

	return false
end

function ENT:Tie(rag)
	local top = self:GetPos()

	for i, held in ipairs(self.Held) do
		if IsValid(held.rope) then continue end

		local phys = rag:GetPhysicsObjectNum(held.num)
		if not IsValid(phys) then continue end

		local length = math.max(phys:GetPos():Distance(top), 4)
		held.length = held.length and math.min(held.length, length) or length
		held.rope = constraint.Rope(rag, game.GetWorld(), held.num, 0, vector_origin, top, held.length, 0, 0, 0, "cable/cable2", false)
	end
end

function ENT:Dangle(rag, ply, dt)
	local org = ply.organism
	if not org or org.otrub or not org.canmove then return end

	local ang = Angle(0, ply:EyeAngles().y, 0)
	local dir = Vector()

	if ply:KeyDown(IN_FORWARD) then dir:Add(ang:Forward()) end
	if ply:KeyDown(IN_BACK) then dir:Sub(ang:Forward()) end
	if ply:KeyDown(IN_MOVERIGHT) then dir:Add(ang:Right()) end
	if ply:KeyDown(IN_MOVELEFT) then dir:Sub(ang:Right()) end
	if dir:IsZero() then return end

	dir:Normalize()

	local phys = rag:GetPhysicsObject()
	if IsValid(phys) then phys:ApplyForceCenter(dir * 75 * 200 * dt) end
end

function ENT:Strangle(ply, dt)
	local org = ply.organism
	if not org then return end

	self.HangTime = self.HangTime + dt

	org.choking = true
	org.o2[1] = math.max(org.o2[1] - org.o2.range / self.OxygenLossTime * dt, 0)

	local planter = self:GetPlanter()

	if zb and IsValid(planter) then
		local dmgInfo = DamageInfo()
		dmgInfo:SetAttacker(planter)
		dmgInfo:SetInflictor(self)
		hook.Run("HomigradDamage", ply, dmgInfo, HITGROUP_HEAD, hg.GetCurrentCharacter(ply), dt * (zb.MaximumHarm or 10) / self.NeckDeathTime)
	end

	if self.HangTime >= self.NeckDeathTime then ply:Kill() end
end

function ENT:Think()
	self:NextThink(CurTime())

	if not self:GetSprung() then
		if self.ArmedAt > CurTime() then return true end

		for _, ply in player.Iterator() do
			if self:IsCaught(ply) then
				self:Spring(ply)

				break
			end
		end

		return true
	end

	local rag = self:GetVictim()

	if not IsValid(rag) or (self:GetNeck() and rag.noHead) then
		self:Remove()

		return true
	end

	local dt = math.Clamp(CurTime() - self.LastThink, 0, 0.1)
	self.LastThink = CurTime()

	if self.HoistEnd then
		if self:Hoist(rag, dt) then
			self.HoistEnd = nil
		elseif self.HoistEnd < CurTime() then
			self.HoistEnd = nil

			-- skinned body just falls back on the ground
			if self.DropIfStuck and self:IsStuck(rag) then
				self:Remove()

				return true
			end
		end
	else
		self:Tie(rag)
	end

	local ply = hg.RagdollOwner(rag)

	if ply and ply:Alive() then
		self:Dangle(rag, ply, dt)

		if self:GetNeck() then self:Strangle(ply, dt) end
	end

	return true
end

function ENT:CanBeCut(ply)
	if not self:GetSprung() then return true end

	-- can't cut the wire you are hanging on
	return ply.FakeRagdoll ~= self:GetVictim()
end

function ENT:Cut()
	sound.Play("npc/roller/blade_cut.wav", self:GetHeldPos() or self:GetFloor(), 60, 110)
	self:Remove()
end

function ENT:OnRemove()
	local rag = self:GetVictim()

	for _, held in ipairs(self.Held or {}) do
		if IsValid(held.rope) then held.rope:Remove() end

		local phys = IsValid(rag) and rag:GetPhysicsObjectNum(held.num)
		if IsValid(phys) then
			phys:SetMass(held.mass)
			phys:Wake()
		end
	end

	if IsValid(rag) and rag.PoacherSnare == self then rag.PoacherSnare = nil end
end
