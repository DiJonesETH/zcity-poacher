--; Loaded after sh_poacher_gas.lua, "cl_" files are loaded before all others
if SERVER then return end
local Poacher = hg.Poacher

local SIZE, OFFSET = Poacher.GasCell, 512
local LIFE = 5
local MAX_CELLS = 260 -- the closest ones
local MAX_DIST = 3000 ^ 2
local material = "particle/particle_smokegrenade"

local cells, nextCell, received, budget = {}, 0, 0, 0
local emitter

net.Receive("Poacher_Gas", function()
	local list, eye = {}, EyePos()

	for i = 1, net.ReadUInt(11) do
		local x, y, z = net.ReadUInt(10) - OFFSET, net.ReadUInt(10) - OFFSET, net.ReadUInt(10) - OFFSET
		local pos = Vector((x + 0.5) * SIZE, (y + 0.5) * SIZE, (z + 0.5) * SIZE)
		local cell = {pos = pos, amount = net.ReadUInt(4) / 15, dist = pos:DistToSqr(eye)}

		if cell.dist < MAX_DIST then list[#list + 1] = cell end
	end

	if #list > MAX_CELLS then
		table.sort(list, function(a, b) return a.dist < b.dist end)
		for i = #list, MAX_CELLS + 1, -1 do list[i] = nil end
	end

	table.Shuffle(list)
	cells, received, nextCell = list, CurTime(), 0
end)

local function addParticle(cell)
	local particle = emitter:Add(material, cell.pos + VectorRand(-SIZE * 0.5, SIZE * 0.5))
	if not particle then return end

	particle:SetVelocity(VectorRand(-6, 6))
	particle:SetAirResistance(20)
	particle:SetDieTime(LIFE)
	particle:SetStartAlpha(0)
	particle:SetEndAlpha(0)
	particle:SetStartSize(SIZE * 0.9)
	particle:SetEndSize(SIZE * 1.3)
	particle:SetRoll(math.Rand(0, 360))
	particle:SetRollDelta(math.Rand(-0.15, 0.15))
	particle:SetColor(222, 224, 210)
	particle:SetLighting(true)

	-- appears and disappears smoothly
	local start, alpha = CurTime(), Lerp(cell.amount, 12, 75)

	particle:SetNextThink(CurTime())
	particle:SetThinkFunction(function(p)
		local frac = math.Clamp((CurTime() - start) / LIFE, 0, 1)
		local a = alpha * math.min(frac * 4, (1 - frac) * 2, 1)
		p:SetStartAlpha(a)
		p:SetEndAlpha(a)
		p:SetNextThink(CurTime() + 0.05)
	end)
end

hook.Add("Think", "Poacher_Gas", function()
	if #cells > 0 and received + 3 < CurTime() then cells = {} end

	if #cells == 0 then
		if IsValid(emitter) then emitter:Finish() end
		emitter = nil

		return
	end

	if not IsValid(emitter) then emitter = ParticleEmitter(EyePos()) end
	if not IsValid(emitter) then return end

	-- every cell gets a particle once in 1.5 seconds
	local potato = hg.ConVars and hg.ConVars.potatopc and hg.ConVars.potatopc:GetBool()
	budget = math.min(budget + #cells / (potato and 3 or 1.5) * FrameTime(), 30)

	while budget >= 1 do
		budget = budget - 1
		nextCell = nextCell % #cells + 1
		addParticle(cells[nextCell])
	end
end)

--\\ Burning eyes
	local blurMat = Material("pp/blurscreen")
	local blur = 0

	hook.Add("RenderScreenspaceEffects", "Poacher_Gas", function()
		local ply = LocalPlayer()
		if not IsValid(ply) then return end

		local target = ply:Alive() and ply:GetNWFloat("Poacher_Gas", 0) or 0
		blur = math.Approach(blur, target, FrameTime() * (ply:Alive() and 0.25 or 5))
		if blur <= 0.01 then return end

		-- sometimes it gets better for a moment, like after blinking
		local amount = blur * (0.85 + math.sin(CurTime() * 1.3) * 0.15) * 7

		render.SetMaterial(blurMat)

		for i = 1, 3 do
			blurMat:SetFloat("$blur", amount * i / 3)
			blurMat:Recompute()
			render.UpdateScreenEffectTexture()
			render.DrawScreenQuad()
		end
	end)
--//
