--; The gas is a grid of cells. It flows between cells that are not separated by walls or closed doors,
--; so it fills rooms, goes through doorways and is gone quickly outside
local Poacher = hg.Poacher
util.AddNetworkString("Poacher_Gas")

local SIZE = Poacher.GasCell
local STEP = 0.125
local FLOW = 0.15 -- part of the difference that goes to the neighbour in one step, has to be less than 1/6
local SPREAD = 0.05 -- weaker gas doesn't take new cells
local GONE = 0.015
local TRACES = 90 -- per step
local RECHECK = 15 -- cells per step, doors can be opened and closed

local gas = {cells = {}, list = {}, sources = {}, checked = 0}
Poacher.Gas = gas

local MASK = bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_WINDOW)
local MULX, MULY, OFFSET = 1048576, 1024, 512

-- opposite directions go in pairs
local dirs = {
	{1, 0, 0}, {-1, 0, 0},
	{0, 1, 0}, {0, -1, 0},
	{0, 0, 1}, {0, 0, -1},
}
for _, dir in ipairs(dirs) do dir.key = dir[1] * MULX + dir[2] * MULY + dir[3] end

local function opposite(i)
	return i % 2 == 1 and i + 1 or i - 1
end

local around = {}
for x = -1, 1 do
	for y = -1, 1 do
		for z = -1, 1 do around[#around + 1] = {x, y, z} end
	end
end
table.sort(around, function(a, b)
	return a[1] ^ 2 + a[2] ^ 2 + a[3] ^ 2 < b[1] ^ 2 + b[2] ^ 2 + b[3] ^ 2
end)

local function getKey(x, y, z)
	return (x + OFFSET) * MULX + (y + OFFSET) * MULY + z + OFFSET
end

local function getCoords(pos)
	return math.floor(pos.x / SIZE), math.floor(pos.y / SIZE), math.floor(pos.z / SIZE)
end

local function getCenter(x, y, z)
	return Vector((x + 0.5) * SIZE, (y + 0.5) * SIZE, (z + 0.5) * SIZE)
end

-- only walls, doors and other brushes stop the gas
local function blocks(ent)
	if ent:IsWorld() then return true end

	return hgIsDoor(ent) or string.sub(ent:GetModel() or "", 1, 1) == "*"
end

local function isClear(from, to)
	local tr = util.TraceLine({start = from, endpos = to, mask = MASK, filter = blocks})

	return not tr.Hit and not tr.StartSolid
end

local function addCell(x, y, z)
	if #gas.list >= Poacher.GasMaxCells or math.max(math.abs(x), math.abs(y), math.abs(z)) >= OFFSET - 1 then return end

	local pos = getCenter(x, y, z)
	local cell = {
		x = x, y = y, z = z,
		pos = pos,
		key = getKey(x, y, z),
		c = 0,
		add = 0,
		open = {},
		born = CurTime(),
		outdoors = util.TraceLine({start = pos, endpos = pos + Vector(0, 0, 8000), mask = MASK_SOLID_BRUSHONLY}).HitSky,
	}

	gas.cells[cell.key] = cell
	gas.list[#gas.list + 1] = cell

	return cell
end

-- the closest cell that is not behind the wall
local function findCell(pos, create)
	local x, y, z = getCoords(pos)

	for _, off in ipairs(around) do
		local cx, cy, cz = x + off[1], y + off[2], z + off[3]
		local cell = gas.cells[getKey(cx, cy, cz)]

		if (cell or create) and isClear(pos, cell and cell.pos or getCenter(cx, cy, cz)) then
			return cell or addCell(cx, cy, cz)
		end
	end
end

function Poacher.GetGas(pos)
	if #gas.list == 0 then return 0 end

	local cell = findCell(pos)

	return cell and math.min(cell.c, 1) or 0
end

function Poacher.AddGasSource(ent, owner)
	gas.owner = IsValid(owner) and owner:IsPlayer() and owner or nil
	gas.grenade = ent
	gas.sources[#gas.sources + 1] = {ent = ent, stop = CurTime() + Poacher.GasEmitTime}
end

function Poacher.ClearGas()
	gas.cells, gas.list, gas.sources = {}, {}, {}
	gas.checked = 0
end

hook.Add("PostCleanupMap", "Poacher_Gas", Poacher.ClearGas)

--\\ Simulation
	local function checkEdge(cell, i)
		local dir = dirs[i]
		local open = isClear(cell.pos, getCenter(cell.x + dir[1], cell.y + dir[2], cell.z + dir[3]))
		local other = gas.cells[cell.key + dir.key]

		cell.open[i] = open
		if other then other.open[opposite(i)] = open end
	end

	local function emit()
		for i = #gas.sources, 1, -1 do
			local source = gas.sources[i]

			if not IsValid(source.ent) or source.stop < CurTime() then
				table.remove(gas.sources, i)

				continue
			end

			local pos = source.ent:WorldSpaceCenter() + Vector(0, 0, 6)

			if not source.cell or gas.cells[source.cell.key] ~= source.cell or source.pos:DistToSqr(pos) > 256 then
				source.cell = findCell(pos, true) or source.cell
				source.pos = pos
			end

			if source.cell and gas.cells[source.cell.key] == source.cell then source.cell.c = source.cell.c + Poacher.GasEmitRate * STEP end
		end
	end

	local function recheck()
		for _ = 1, math.min(RECHECK, #gas.list) do
			gas.checked = gas.checked % #gas.list + 1
			local cell = gas.list[gas.checked]

			for i = 1, 6, 2 do
				if cell.open[i] ~= nil then checkEdge(cell, i) end
			end
		end
	end

	local function spread()
		local cells, list = gas.cells, gas.list
		local traces = TRACES

		for n = 1, #list do
			local cell = list[n]

			for i = 1, 6 do
				local dir = dirs[i]

				if cell.open[i] == nil and cell.c > SPREAD and traces > 0 then
					traces = traces - 1
					checkEdge(cell, i)
				end

				if not cell.open[i] then continue end

				local other = cells[cell.key + dir.key]

				if not other then
					if cell.c <= SPREAD then continue end

					other = addCell(cell.x + dir[1], cell.y + dir[2], cell.z + dir[3])
					if not other then continue end

					other.open[opposite(i)] = true
				end

				-- every pair is counted once
				if i % 2 == 1 then
					local flow = (cell.c - other.c) * FLOW
					cell.add = cell.add - flow
					other.add = other.add + flow
				end
			end
		end
	end

	local function decay()
		local cells, list = gas.cells, gas.list
		local indoors = 0.5 ^ (STEP / Poacher.GasHalfLife)
		local outdoors = 0.5 ^ (STEP / Poacher.GasHalfLifeOutdoors)
		local time = CurTime()

		for n = #list, 1, -1 do
			local cell = list[n]
			cell.c = (cell.c + cell.add) * (cell.outdoors and outdoors or indoors)
			cell.add = 0

			if cell.c < GONE and time - cell.born > 3 then
				cells[cell.key] = nil
				list[n] = list[#list]
				list[#list] = nil
			end
		end
	end

	function Poacher.GasStep()
		emit()
		if #gas.list == 0 then return end

		recheck()
		spread()
		decay()
	end
--//

--\\ Sending to clients
	-- half of the cells is enough to draw the gas
	local function send()
		local visible = {}

		for _, cell in ipairs(gas.list) do
			if (cell.x + cell.y + cell.z) % 2 == 0 and cell.c >= 0.03 then visible[#visible + 1] = cell end
		end

		net.Start("Poacher_Gas", #visible > 0)
		net.WriteUInt(#visible, 11)

		for _, cell in ipairs(visible) do
			net.WriteUInt(cell.x + OFFSET, 10)
			net.WriteUInt(cell.y + OFFSET, 10)
			net.WriteUInt(cell.z + OFFSET, 10)
			net.WriteUInt(math.Clamp(math.ceil(cell.c * 12), 1, 15), 4)
		end

		net.Broadcast()
	end
--//

--\\ Effects on players
	local function isProtected(ply)
		if ply.PoacherPerks then return true end

		return Poacher.GasMasks[ply.armors and ply.armors["face"] or ""] or Poacher.GasImmuneClasses[ply.PlayerClassName or ""] or false
	end

	local function getHead(ply)
		local char = hg.GetCurrentCharacter(ply)
		local bone = char:LookupBone("ValveBiped.Bip01_Head1")

		return bone and char:GetBonePosition(bone) or char:WorldSpaceCenter()
	end

	local function setBlur(ply, blur)
		ply.PoacherGasBlur = blur

		local sent = ply:GetNWFloat("Poacher_Gas", 0)
		if math.abs(sent - blur) > 0.02 or (blur == 0 and sent ~= 0) then ply:SetNWFloat("Poacher_Gas", blur) end
	end

	function Poacher.ResetGas(ply)
		ply.PoacherGasTime = nil
		ply.PoacherGasChoke = nil
		ply.PoacherNextCough = nil
		setBlur(ply, 0)
	end

	function Poacher.GasEffects(ply, dt)
		local org = ply.organism
		if not ply:Alive() or not org then return end

		local time, blur = ply.PoacherGasTime or 0, ply.PoacherGasBlur or 0
		local amount = Poacher.GetGas(getHead(ply))
		local inGas = amount >= Poacher.GasMin and not isProtected(ply)
		if not inGas and time == 0 and blur == 0 then return end

		local inhales = inGas and not org.holdingbreath

		if inhales then
			time = time + dt
		elseif not inGas then
			time = math.max(time - dt * 2, 0)
		end

		if inGas then
			local time = blur < Poacher.GasBlurStart and 8 or Poacher.GasBlurTime
			blur = math.min(blur + dt / time * math.Clamp(amount * 2, 0.5, 1.5), 1)
		else
			blur = math.max(blur - dt / Poacher.GasBlurFadeTime, 0)
		end

		ply.PoacherGasTime = time
		setBlur(ply, blur)

		if (inhales or time > 15) and not org.otrub and not org.holdingbreath then
			ply.PoacherNextCough = ply.PoacherNextCough or CurTime() + math.Rand(0.5, 2)

			if ply.PoacherNextCough < CurTime() then
				ply.PoacherNextCough = CurTime() + Lerp(blur, 7, 2.5) * math.Rand(0.8, 1.2)
				hg.organism.module.random_events.TriggerRandomEvent(ply, "Cough")
			end
		else
			ply.PoacherNextCough = nil
		end

		if inGas and blur > 0.1 and not org.otrub then ply:Notify("My eyes are burning... I need to get out of here!", 60, "poacher_gas", 0) end

		local choke = inhales and time >= Poacher.GasChokeTime
		ply.PoacherGasChoke = choke or nil
		if not choke then return end

		if not org.otrub then ply:Notify("I can't breathe... this gas...", 30, "poacher_gas_choke", 0) end

		local owner = gas.owner

		if zb and IsValid(owner) and owner ~= ply then
			local dmgInfo = DamageInfo()
			dmgInfo:SetAttacker(owner)
			dmgInfo:SetInflictor(IsValid(gas.grenade) and gas.grenade or owner)
			hook.Run("HomigradDamage", ply, dmgInfo, HITGROUP_CHEST, hg.GetCurrentCharacter(ply), dt * (zb.MaximumHarm or 10) / 60)
		end
	end

	-- lungs of Z-City don't get oxygen in that tick, the rest is done by its organism
	hook.Add("Org Think", "Poacher_Gas", function(ply, org, dt)
		if not ply.PoacherGasChoke or not org.o2 then return end

		org.is_sprayed_at = true
		org.o2[1] = math.max(org.o2[1] - Poacher.GasOxygenLoss * dt, 0)
	end)

	hook.Add("PlayerSpawn", "Poacher_Gas", function(ply)
		if not OverrideSpawn then Poacher.ResetGas(ply) end
	end)
	hook.Add("DoPlayerDeath", "Poacher_Gas", Poacher.ResetGas)
--//

local nextStep, nextEffects, nextSend = 0, 0, 0
local active = false

hook.Add("Think", "Poacher_Gas", function()
	local time = CurTime()

	if nextStep <= time then
		nextStep = time + STEP
		if #gas.list > 0 or #gas.sources > 0 then Poacher.GasStep() end
	end

	if nextEffects <= time then
		nextEffects = time + 0.25

		for _, ply in player.Iterator() do Poacher.GasEffects(ply, 0.25) end
	end

	if nextSend <= time then
		nextSend = time + 1

		if #gas.list > 0 or active then
			active = #gas.list > 0
			send()
		end
	end
end)
