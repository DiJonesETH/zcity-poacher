--; Loaded after sh_poacher_gas.lua, "cl_" files are loaded before all others
if SERVER then return end
local Poacher = hg.Poacher

local SIZE, OFFSET = Poacher.GasCell, 512
local LIFE = 5
local MAX_CELLS = 260 -- the closest ones
local MAX_DIST = 3000 ^ 2

-- sprites of the usual smoke, "particle_smokegrenade" is almost transparent in Z-City
local materials = {}
for i = 1, 16 do materials[i] = string.format("particle/smokesprites_%04d", i) end

-- white, but not glowing in dark rooms
local function getColor(pos)
	local light = render.GetLightColor(pos)
	local white = 245 * math.Clamp(math.max(light.x, light.y, light.z) ^ 0.45, 0.3, 1)

	return white, white, white
end
Poacher.GetGasColor = getColor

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
	local particle = emitter:Add(materials[math.random(#materials)], cell.pos + VectorRand(-SIZE * 0.5, SIZE * 0.5))
	if not particle then return end

	particle:SetVelocity(VectorRand(-6, 6))
	particle:SetAirResistance(20)
	particle:SetDieTime(math.Rand(0.8, 1.2) * LIFE)
	particle:SetStartAlpha(Lerp(cell.amount, 45, 190))
	particle:SetEndAlpha(0)
	particle:SetStartSize(SIZE * 0.5)
	particle:SetEndSize(SIZE * 1.6)
	particle:SetRoll(math.Rand(0, 360))
	particle:SetRollDelta(math.Rand(-0.15, 0.15))
	particle:SetColor(getColor(cell.pos))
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
		blur = math.Approach(blur, target, FrameTime() * (ply:Alive() and 0.5 or 5))
		if blur <= 0.01 then return end

		-- sometimes it gets better for a moment, like after blinking
		local amount = blur * (0.85 + math.sin(CurTime() * 1.3) * 0.15) * Poacher.GasBlurPower

		render.SetMaterial(blurMat)

		for i = 1, 5 do
			blurMat:SetFloat("$blur", amount * i / 5)
			blurMat:Recompute()
			render.UpdateScreenEffectTexture()
			render.DrawScreenQuad()
		end

		-- tears
		cam.Start2D()
			surface.SetDrawColor(225, 225, 225, 70 * blur)
			surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
	end)
--//
