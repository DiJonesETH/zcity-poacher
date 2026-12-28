--; Thermal goggles, a part of the suit. Same model as the usual NVG and can work as them too.
--; Toggled like NVG in the radial menu, the vision mode is changed there as well
local Poacher = hg.Poacher
local name = "thermal1"
local nvg = hg.armor and hg.armor.face and hg.armor.face["nightvision1"]

if not nvg then
	Poacher.SuitArmor["face"] = nil
	ErrorNoHalt("[Poacher] Can't find nightvision1, is Z-City updated? Thermal goggles will not work.\n")

	return
end

-- entity ent_armor_thermal1 is created by Z-City on Initialize
local data = table.Copy(nvg)
data.NVGRender = function() end -- server only checks that it exists
hg.armor.face[name] = data
hg.armorNames[name] = "Thermal Goggles"
hg.armorIcons[name] = hg.armorIcons["nightvision1"]

if SERVER then return end

-- vision mode, the other one is night vision
if Poacher.ThermalMode == nil then Poacher.ThermalMode = true end

local function hasGoggles(ply)
	return ply.armors and ply.armors["face"] == name
end

local function thermalActive(ply)
	return Poacher.ThermalMode and ply.NVGEnabled and hasGoggles(ply) and ply:Alive() and GetViewEntity() == ply
end

--\\ Heat
	local STENCIL_DEAD, STENCIL_ALIVE = 1, 2
	local colorDead = Color(130, 120, 160, 130)
	local colorAlive = Color(255, 246, 225, 200)

	local coldWorld = {
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0.01,
		["$pp_colour_addb"] = 0.04,
		["$pp_colour_brightness"] = -0.02,
		["$pp_colour_contrast"] = 0.45,
		["$pp_colour_colour"] = 0,
		["$pp_colour_mulr"] = 0,
		["$pp_colour_mulg"] = 0,
		["$pp_colour_mulb"] = 0
	}

	local function isVisible(ent)
		return IsValid(ent) and not ent:IsDormant() and not ent:GetNoDraw() and ent:GetMaterial() ~= "NULL"
	end

	-- only the body: without armor, weapons and camouflage, they are drawn by RenderOverride
	local function drawBody(ent)
		local override = ent.RenderOverride
		ent.RenderOverride = nil
		ent:DrawModel(STUDIO_RENDER)
		ent.RenderOverride = override
	end

	local bodies, npcs, nextUpdate = {}, {}, 0

	local function updateLists()
		if nextUpdate > RealTime() then return end
		nextUpdate = RealTime() + 0.25

		bodies = ents.FindByClass("prop_ragdoll")
		npcs = ents.FindByClass("npc_*")
	end

	-- ragdoll of a living player is not a dead body
	local function isDead(rag)
		local owner = hg.RagdollOwner(rag)

		return not (IsValid(owner) and owner:Alive())
	end

	local function drawAlive(viewer)
		for _, ply in player.Iterator() do
			if ply == viewer or not ply:Alive() then continue end

			local ent = hg.GetCurrentCharacter(ply)
			if isVisible(ent) then drawBody(ent) end
		end

		for _, npc in ipairs(npcs) do
			if isVisible(npc) and npc:IsNPC() then drawBody(npc) end
		end
	end

	local function drawDead()
		for _, rag in ipairs(bodies) do
			if isVisible(rag) and isDead(rag) then drawBody(rag) end
		end
	end

	local function fill(reference, color)
		render.SetStencilReferenceValue(reference)

		cam.Start2D()
			surface.SetDrawColor(color)
			surface.DrawRect(0, 0, ScrW(), ScrH())
		cam.End2D()
	end

	-- the view and the depth buffer of the scene are still here, so walls hide the heat
	hook.Add("PreDrawEffects", "Poacher_Thermal", function()
		local viewer = LocalPlayer()
		if not IsValid(viewer) or not thermalActive(viewer) then return end

		updateLists()
		DrawColorModify(coldWorld)

		render.ClearStencil()
		render.SetStencilEnable(true)
		render.SetStencilWriteMask(255)
		render.SetStencilTestMask(255)
		render.SetStencilCompareFunction(STENCIL_ALWAYS)
		render.SetStencilPassOperation(STENCIL_REPLACE)
		render.SetStencilFailOperation(STENCIL_KEEP)
		render.SetStencilZFailOperation(STENCIL_KEEP)
		render.SuppressEngineLighting(true)

		-- an error here must not leave the stencil enabled
		ProtectedCall(function()
			render.SetStencilReferenceValue(STENCIL_DEAD)
			drawDead()
			render.SetStencilReferenceValue(STENCIL_ALIVE)
			drawAlive(viewer)
		end)

		render.SuppressEngineLighting(false)
		render.SetStencilCompareFunction(STENCIL_EQUAL)
		render.SetStencilPassOperation(STENCIL_KEEP)

		fill(STENCIL_DEAD, colorDead)
		fill(STENCIL_ALIVE, colorAlive)

		render.SetStencilEnable(false)
		render.SetStencilWriteMask(0)
		render.SetStencilTestMask(0)
		render.SetStencilReferenceValue(0)
	end)
--//

--\\ Goggles
	-- Z-City turns the goggles off by this lamp, so it is needed in both modes
	local function updateLamp(ply)
		local lamp = ply.EZNVGlamp

		if not IsValid(lamp) then
			lamp = ProjectedTexture()
			lamp:SetTexture("effects/flashlight001")
			lamp:SetBrightness(0.06)
			lamp:SetEnableShadows(false)
			lamp:SetFOV(ply:GetFOV() + 45)
			lamp:SetFarZ(500000 / ply:GetFOV())
			lamp:SetConstantAttenuation(0.1)
			ply.EZNVGlamp = lamp
		end

		lamp:SetPos(ply:EyePos())
		lamp:SetAngles(EyeAngles())
		lamp:Update()
	end

	local function drawNoise()
		local w, h = ScrW(), ScrH()

		for _ = 1, 250 do
			local bright = math.random(0, 255)
			surface.SetDrawColor(bright, bright, bright, 18)
			surface.DrawRect(math.random(0, w), math.random(0, h), 1, 1)
		end
	end

	local function drawOverlay()
		local w, h = ScrW(), ScrH()
		local punch = GetViewPunchAngles()
		local x, y = -w * 0.25, -punch.x * 6

		surface.SetDrawColor(255, 255, 255, 255)
		surface.SetMaterial(data.custommat)
		surface.DrawTexturedRect(x - punch.r * 6, y - 20, w * 1.5, h + 40)
		surface.SetDrawColor(0, 0, 0, 255)
		surface.DrawRect(x, h + 20 + y, w * 1.5, h + 40)
		surface.DrawRect(x, y - h - 40, w * 1.5, h + 40)
	end

	data.NVGRender = function()
		if not Poacher.ThermalMode then return nvg.NVGRender() end

		updateLamp(LocalPlayer())
		DrawBloom(0.7, 0.6, 6, 6, 1, 1, 1, 1, 1)
		drawNoise()
		drawOverlay()
	end

	-- next to "Enable NVG"
	hook.Add("radialOptions", "9NVG_Poacher", function()
		local ply = LocalPlayer()
		if not hasGoggles(ply) or not ply:Alive() or (ply.organism and ply.organism.otrub) then return end

		hg.radialOptions[#hg.radialOptions + 1] = {function()
			Poacher.ThermalMode = not Poacher.ThermalMode
			surface.PlaySound("snds_jack_gmod/tinycapcharge.wav")
		end, Poacher.ThermalMode and "Switch to NVG" or "Switch to Thermal"}
	end)
--//
