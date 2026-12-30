--; Settings of the CS gas. The gas itself is simulated in sv_poacher_gas.lua, drawn in sh_poacher_gas_draw.lua
hg.Poacher = hg.Poacher or {}
local Poacher = hg.Poacher

Poacher.GasCell = 48 -- size of one cube of the gas, not bigger than a doorway
Poacher.GasEmitTime = 45
Poacher.GasEmitRate = 8 -- full cells per second
Poacher.GasHalfLife = 75 -- how fast it disappears indoors
Poacher.GasHalfLifeOutdoors = 8
Poacher.GasMaxCells = 1500

Poacher.GasMin = 0.08 -- weaker gas doesn't affect players
Poacher.GasBlurPower = 18 -- strength of the strongest blur
Poacher.GasBlurStart = 0.4 -- this part of the blur comes in the first seconds
Poacher.GasBlurTime = 30 -- time to the strongest blur
Poacher.GasBlurFadeTime = 45
Poacher.GasChokeTime = 120 -- after that the player can't get oxygen
Poacher.GasOxygenLoss = 0.5 -- per second, added to the usual loss when he can't breathe

Poacher.GasMasks = { -- armor on the face
	["mask2"] = true,
}
Poacher.GasImmuneClasses = {
	["Combine"] = true,
}
