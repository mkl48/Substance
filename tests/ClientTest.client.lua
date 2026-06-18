-- Substance
-- tests/ClientTest.client.lua
-- Plinko Labs
--
-- Manual smoke test for the client side of Substance.
-- Drop into StarterPlayerScripts alongside tests/ServerTest.server.lua in
-- ServerScriptService, with ReplicatedStorage.Substance present
-- (e.g. via scaffold/CreateSubstance.lua), then play-test in Studio
-- and watch the output window.

local Substance = require(game:GetService("ReplicatedStorage"):WaitForChild("Substance"))
local Type = Substance.Type

print("[ClientTest] starting")

-- Quark / Gluon (must match the server's registrations) -----------------

Substance.Quark("Coins", Type.uint32():min(0))
Substance.Gluon("Vector2Like", { x = Type.float32(), y = Type.float32() })

-- Atom: PlayerData (Strict) ----------------------------------------------

local PlayerData = Substance.Define("PlayerData", {
	userId = Type.uint32(),
	coins = "Coins",
})
PlayerData:Compose("PlayerDataChannel", "Strict")

PlayerData:Post({ userId = 1, coins = 100 })

-- Atom: Trade (Solve, Branch routing) ------------------------------------

local Trade = Substance.Define("Trade", { itemId = Type.uint32() })
Trade:Compose("TradeChannel", "Solve")

Trade:Post({ itemId = 42 })
	:Timeout(8)
	:Branch({
		Accepted = function() print("[ClientTest] trade accepted") end,
		Rejected = function() print("[ClientTest] trade rejected") end,
		Default = function(value) print("[ClientTest] trade unhandled:", value) end,
	})
	:Throw(function(err)
		warn("[ClientTest] trade failed:", err)
	end)

-- Isotope -----------------------------------------------------------------

local PositiveCoins = PlayerData:Isotope({
	coins = function(value) return value >= 0 end,
})
PositiveCoins:Compose("PositiveCoinsChannel", "Strict")
PositiveCoins:Post({ userId = 1, coins = 50 })

-- Molecule (Solve) ------------------------------------------------------

local Position = Substance.Define("Position", { coords = "Vector2Like" })
Substance.Compose("PlayerJoin", { Position, PlayerData }, "Solve")

Substance.Post("PlayerJoin", { coords = { x = 0, y = 0 }, userId = 1, coins = 100 })
	:Retry(2)
	:Next(function(response)
		print("[ClientTest] PlayerJoin resolved:", response)
	end)
	:Throw(function(err)
		warn("[ClientTest] PlayerJoin failed:", err)
	end)

-- River -----------------------------------------------------------------

Substance.River("Notices"):Next(function(payload)
	print("[ClientTest] Notice:", payload.text)
end)

-- Entangle ----------------------------------------------------------------

local Health = Substance.Define("Health", { value = Type.uint32() })
Health:Entangle("Server")

task.delay(3, function()
	local current = Health:Get()
	print("[ClientTest] Health synced from server:", current and current.value)
end)

-- Flux ----------------------------------------------------------------------

local GameState = Substance.Flux("GameState")
GameState:Subscribe(function(state)
	print("[ClientTest] GameState round is now", state.round)
end)

print("[ClientTest] ready")
