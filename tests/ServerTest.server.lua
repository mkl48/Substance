-- Substance
-- tests/ServerTest.server.lua
-- Plinko Labs
--
-- Manual smoke test for the server side of Substance.
-- Drop into ServerScriptService alongside tests/ClientTest.client.lua in
-- StarterPlayerScripts, with ReplicatedStorage.Substance present
-- (e.g. via scaffold/CreateSubstance.lua), then play-test in Studio
-- and watch the output window.

local Players = game:GetService("Players")
local Substance = require(game:GetService("ReplicatedStorage"):WaitForChild("Substance"))
local Type = Substance.Type

print("[ServerTest] starting")

-- Quark / Gluon ---------------------------------------------------------

Substance.Quark("Coins", Type.uint32():min(0))
Substance.Gluon("Vector2Like", { x = Type.float32(), y = Type.float32() })

-- Atom: PlayerData (Strict) ----------------------------------------------

local PlayerData = Substance.Define("PlayerData", {
	userId = Type.uint32(),
	coins = "Coins",
})
PlayerData:Compose("PlayerDataChannel", "Strict")

Substance.Pre("PlayerDataChannel", function(payload)
	payload.coins = math.max(payload.coins, 0)
	return payload
end)

Substance.Hook("PlayerDataChannel", function(payload)
	payload.receivedAt = os.clock()
	return payload
end)

PlayerData:Subscribe(function(payload, player)
	print(string.format("[ServerTest] PlayerData from %s: coins=%d receivedAt=%s", player.Name, payload.coins, tostring(payload.receivedAt)))
end)

-- Atom: Trade (Solve, Branch routing) ------------------------------------

local Trade = Substance.Define("Trade", { itemId = Type.uint32() })
Trade:Compose("TradeChannel", "Solve")

Trade:Subscribe(function(payload, player)
	print(string.format("[ServerTest] Trade request from %s for item %d", player.Name, payload.itemId))
	if payload.itemId == 0 then
		return "Rejected"
	end
	return "Accepted"
end)

-- Isotope -----------------------------------------------------------------

local PositiveCoins = PlayerData:Isotope({
	coins = function(value) return value >= 0 end,
})
PositiveCoins:Compose("PositiveCoinsChannel", "Strict")
PositiveCoins:Subscribe(function(payload, player)
	print(string.format("[ServerTest] PositiveCoins from %s: %d", player.Name, payload.coins))
end)

-- Molecule ------------------------------------------------------------------

local Position = Substance.Define("Position", { coords = "Vector2Like" })
local PlayerJoin = Substance.Compose("PlayerJoin", { Position, PlayerData }, "Solve")
Substance.Subscribe("PlayerJoin", function(payload, player)
	print(string.format("[ServerTest] PlayerJoin from %s", player.Name))
	return "Accepted"
end)

-- River -----------------------------------------------------------------

local Notices = Substance.River("Notices")

-- Entangle ----------------------------------------------------------------

local Health = Substance.Define("Health", { value = Type.uint32() })
Health:Entangle("Server")
Health:Set({ value = 100 })

-- Flux ----------------------------------------------------------------------

local GameState = Substance.Flux("GameState", { round = Type.uint32() }, "Server")
GameState:Patch({ round = 1 })

-- Fission ---------------------------------------------------------------

Substance.Define("PlayerDied", { userId = Type.uint32() }):Compose("PlayerDiedChannel", "Strict")
Substance.Define("DropLoot", { userId = Type.uint32() }):Compose("DropLootChannel", "Strict")
Substance.Subscribe("DropLootChannel", function(payload)
	print("[ServerTest] DropLoot for", payload.userId)
end)
Substance.Fission("PlayerDiedChannel", { "DropLootChannel" })

-- Fossil --------------------------------------------------------------------

Substance.Fossil.Start()

Players.PlayerAdded:Connect(function(player)
	Notices:Push(player, { text = "Welcome back!" })

	task.delay(2, function()
		GameState:Patch({ round = GameState:Get().round + 1 })
	end)

	task.delay(5, function()
		local history = Substance.Fossil.Export()
		print(string.format("[ServerTest] Fossil recorded %d entries", #history))
	end)
end)

print("[ServerTest] ready")
