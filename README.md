<div align="center">

<br />
<br />

# Substance

<img src="https://img.shields.io/badge/Substance-v0.1.0-6C3EF4?style=for-the-badge&logoColor=white" alt="version" />
<img src="https://img.shields.io/badge/Luau-Roblox-00A2FF?style=for-the-badge&logoColor=white" alt="luau" />
<img src="https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge" alt="license" />
<img src="https://img.shields.io/badge/Status-In%20Development-f59e0b?style=for-the-badge" alt="status" />
<img src="https://img.shields.io/badge/Plinko%20Labs-Built%20By-e11d48?style=for-the-badge" alt="plinko labs" />

<br />
<br />

**A typed, physics-inspired networking library for Roblox -- schema-first, Reaction-driven, validated in dev, stripped in prod.**
**Part of the [Material Develop](https://github.com/mkl48/Material-Develop) suite by Plinko Labs.**

</div>

---

## Table of Contents

- [Why Substance](#why-substance)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Core Concepts](#core-concepts)
  - [Quark, Gluon, Atom](#quark-gluon-atom)
  - [Type System](#type-system)
  - [Isotopes](#isotopes)
  - [Molecules](#molecules)
  - [Reactions](#reactions)
  - [River, Entangle, Flux](#river-entangle-flux)
  - [Pre / Hook Middleware](#pre--hook-middleware)
  - [LandLine, Batch, Fission](#landline-batch-fission)
  - [Fossil](#fossil)
- [API Reference](#api-reference)
- [Patterns](#patterns)
- [Tips & Gotchas](#tips--gotchas)
- [Roadmap](#roadmap)
- [License](#license)

---

## Why Substance

Raw `RemoteEvent` / `RemoteFunction` usage doesn't scale. There's no shape to the payload, no shared vocabulary between client and server, and no structure once a project crosses more than a handful of channels.

Substance is the layer on top. Every packet is typed against a registered shape, validated automatically while you're in Studio, and stripped of that overhead the moment you publish. Built around four principles:

- **Physics vocabulary, not networking jargon** -- Quarks, Gluons, Atoms, and Molecules compose the same way matter does: small typed pieces building into something you can send
- **Reaction-first interaction** -- every `Post` returns a chainable, Promise-backed `Reaction` you can retry, decay, time out, or branch on
- **Schema-first, dev-validated** -- shapes are declared once and checked automatically in Studio; production builds skip the overhead entirely
- **Real Roblox primitives underneath** -- `Lazy` Atoms ride `UnreliableRemoteEvent`, `Strict` ride `RemoteEvent`, `Solve` rides `RemoteFunction`. No custom transport, no magic

---

## Installation

### Wally (recommended)

Add to your `wally.toml`:

```toml
[dependencies]
Substance = "ker/substance@0.1.0"
```

Then run:

```sh
wally install
```

Require from any script:

```lua
local Substance = require(game.ReplicatedStorage.Packages.Substance)
```

### Manual

Drop the `Substance` ModuleScript into `ReplicatedStorage` and require it directly:

```lua
local Substance = require(game.ReplicatedStorage.Substance)
```

> **Note:** Require it the same way from both the server and the client -- the API surface is identical on both sides, and Substance figures out direction for you.

---

## Quick Start

```lua
local Substance = require(game.ReplicatedStorage.Substance)

local PlayerData = Substance.Define("PlayerData", {
    userId = "number",
    coins  = "number",
})

PlayerData:Compose("PlayerDataChannel", "Strict")

-- server
PlayerData:Subscribe(function(payload, player)
    print(player.Name, "has", payload.coins, "coins")
end)

-- client
PlayerData:Post({ userId = 1, coins = 100 })
```

Define a shape, give it a network identity with `:Compose`, then `:Post` and `:Subscribe` on either side of the boundary.

---

## Core Concepts

### Quark, Gluon, Atom

A **Quark** is a named primitive alias:

```lua
Substance.Quark("Coins", "number")
```

A **Gluon** is a reusable named shape built from Quarks and primitives:

```lua
Substance.Gluon("Vector2Like", { x = "number", y = "number" })
```

An **Atom** is a typed network packet, built from Quarks, Gluons, and primitives:

```lua
local Position = Substance.Define("Position", {
    coords = "Vector2Like",
    coins  = "Coins",
})
```

`Substance.Define` returns an Atom handle. It doesn't have a network identity yet -- that comes from `:Compose`.

Shape values can be plain strings (as above), the name of a registered Quark/Gluon, or a `Substance.Type` constructor (see below) -- all three are interchangeable in the same shape.

### Type System

`Substance.Type` is a fluent, chainable type builder, independent of the Quark/Gluon string-name system but fully interoperable with it. Every constructor returns a `TypeDef` that you can layer constraints onto:

```lua
local Type = Substance.Type

local PlayerData = Substance.Define("PlayerData", {
    userId = Type.uint32(),
    coins  = Type.uint32():min(0):default(0),
    name   = Type.string():minLength(1):maxLength(20),
    tags   = Type.array(Type.string()):nullable(),
})
```

#### Primitives

```lua
Type.string()    Type.number()    Type.bool()      Type.buff()      Type.table()
Type.float32()   Type.float64()   Type.uint8()     Type.uint16()
Type.uint32()    Type.int8()      Type.int16()     Type.int32()
Type.any()       Type.never()     Type.unknown()   Type.nil_()
Type.none        -- zero-payload sentinel, assign directly: Parses = Type.none
```

#### Roblox Types

```lua
Type.vec2()         Type.vec3()            Type.vec2int16()
Type.cframe()       Type.color3()          Type.udim()
Type.udim2()        Type.rect()            Type.region3()
Type.numberRange()  Type.numberSequence()  Type.colorSequence()
Type.tweenInfo()    Type.enumItem()
Type.inst()         Type.inst("BasePart")  -- optional ClassName filter
```

#### Composites

```lua
Type.struct({ Name = Type.string(), Health = Type.uint8() })
Type.array(Type.string())
Type.tuple(Type.string(), Type.uint8())
Type.map(Type.string(), Type.float32())
Type.record(Type.float32())              -- string-keyed map
Type.lazy(function() return Type.struct({ ... }) end)
Type.shape({ ... })                       -- alias of Type.struct
Type.partial(s)        Type.pick(s, { "Name" })
Type.omit(s, { "Health" })   Type.merge(sA, sB)
```

#### Modifiers

Every modifier returns the same `TypeDef`, so they chain in any order:

| Modifier | Description |
| --- | --- |
| `:Or(t)` | union -- value must satisfy this type or `t` |
| `:also(t)` | intersection -- value must satisfy this type and `t` |
| `:Not(t)` | negation -- value must not satisfy `t` |
| `:nullable()` | value may be `nil` |
| `:default(v)` | substitute `v` if the field is `nil` (written back into the payload) |
| `:where(fn)` | custom predicate, `(value) -> boolean` |
| `:literal(v)` | value must equal `v` exactly |
| `:enum({ ... })` | value must be one of the listed values |
| `:min(n)` / `:max(n)` | numeric bounds |
| `:bet(min, max)` | shorthand for `:min(min):max(max)` |
| `:step(n)` | value must be a multiple of `n` |
| `:minLength(n)` / `:maxLength(n)` | string length bounds |
| `:pattern(str)` | value must match a Lua pattern |
| `:minSize(n)` / `:maxSize(n)` | collection size bounds |
| `:tag(str)` | nominal label, surfaced in error messages |
| `:describe(str)` | custom error label, overrides the default type name in errors |

> **Why `:Or` and `:Not` are capitalized:** `or` and `not` are reserved words in Luau and can't follow a `:` in a method call. Every other modifier follows the lowercase convention; these two are the only exceptions, forced by the language.

#### Custom Types

```lua
local UserId = Type.defineType({
    Mask = Type.uint32,
    Validate = function(value)
        return value > 0
    end,
})

local Id = UserId():bet(1, 999999)
```

`defineType` returns a constructor function (call it to get a fresh `TypeDef` each time), built from a base `Mask` constructor plus an extra `Validate` predicate layered on with `:where`.

#### How it plugs into Quark / Gluon / Atom

`Substance.Quark` and `Substance.Gluon` accept a `TypeDef` anywhere they used to accept a primitive string:

```lua
Substance.Quark("Coins", Type.uint32():min(0))
Substance.Gluon("Vector2Like", { x = Type.float32(), y = Type.float32() })
```

Internally, every shape -- whether it uses legacy primitive strings, Quark/Gluon names, or `TypeDef` objects -- resolves to the same `TypeDef` tree before validation, so you can freely mix styles in one shape. Validation still only runs while `RunService:IsStudio()` is true, matching the rest of Substance's dev/prod split. The one exception is `:default(v)`, which is applied (and written back into the payload table) as part of validation -- so defaults only fill in while in Studio.

### Isotopes

An **Isotope** is a constrained variant of an Atom -- same shape, with per-field validators layered on top. It's a full Atom: it supports `:Compose`, `:Post`, and `:Subscribe` independently of its parent.

```lua
local PositiveCoins = Position:Isotope({
    coins = function(value) return value >= 0 end,
})

PositiveCoins:Compose("PositiveCoinsChannel", "Strict")
```

### Molecules

A **Molecule** is a composed network request built from multiple Atoms:

```lua
local PlayerJoin = Substance.Compose("PlayerJoin", { Position, "PlayerData" }, "Solve")
```

Atom handles and registered name strings are interchangeable here. Molecules support the same three event types as standalone Atoms:

| Type | Roblox primitive | Shape |
| --- | --- | --- |
| `Lazy` | `UnreliableRemoteEvent` | Fire and forget |
| `Strict` | `RemoteEvent` | Reliable, no response |
| `Solve` | `RemoteFunction` | Two-way, expects a return |

### Reactions

Every `Post` -- whether on an Atom or through `Substance.Post` -- returns a **Reaction**: a chainable, Promise-backed handle.

```lua
Substance.Post("PlayerJoin", payload)
    :Timeout(5)
    :Retry(2)
    :Next(function(response)
        print("joined:", response)
    end)
    :Throw(function(err)
        warn("join failed:", err) -- "timeout" | "decayed" | "cancelled" | "validation_failed"
    end)
    :Conclusion(function()
        print("done, one way or another")
    end)
```

All Reaction methods return the same Reaction, so they chain in any order. `:Await()` yields the current thread and returns the response directly, erroring if the Reaction rejects.

`:Branch(table)` routes a resolved value to a named handler -- useful when a `Solve` subscriber answers with a Branch name as its first return value:

```lua
Substance.Post("PlayerJoin", payload):Branch({
    Accepted = function(value) print("welcome", value) end,
    Rejected = function(value) warn("denied:", value) end,
    Default  = function(value) print("unhandled:", value) end,
})
```

### River, Entangle, Flux

A **River** is a long-lived, multi-emit, server-to-client push channel:

```lua
-- server
local Notices = Substance.River("Notices")
Notices:Push(player, { text = "Welcome back!" })

-- client
Substance.River("Notices"):Next(function(payload)
    print(payload.text)
end)
```

**Entangle** permanently syncs an Atom across the client/server boundary with declared ownership. The owner side writes with `:Set`, both sides read with `:Get`:

```lua
local Health = Substance.Define("Health", { value = "number" })
Health:Entangle("Server")

-- server (owner)
Health:Set({ value = 100 })

-- client (observer)
print(Health:Get().value) -- synced automatically, including on join
```

`:Set` is a no-op on the non-owner side.

**Flux** is global observable state with declared authority:

```lua
-- server (authority)
local GameState = Substance.Flux("GameState", { round = "number" }, "Server")
GameState:Patch({ round = 2 })

-- client (observer)
local GameState = Substance.Flux("GameState")
GameState:Subscribe(function(state)
    print("round is now", state.round)
end)
```

`:Patch` is always a partial merge, never a full replacement, and is a no-op when called from the non-authority side.

### Pre / Hook Middleware

`Pre` intercepts before send, `Hook` intercepts after receive -- both keyed by channel name:

```lua
Substance.Pre("PlayerData", function(payload)
    payload.coins = math.max(payload.coins, 0)
    return payload
end)

Substance.Hook("PlayerData", function(payload)
    payload.receivedAt = os.clock()
    return payload
end)
```

Return a value to replace the payload, or `nil` to leave it untouched.

### LandLine, Batch, Fission

**LandLine** runs a sequential pipeline of Molecules, feeding each step's result into the next, and returns a single Reaction for the whole chain:

```lua
Substance.LandLine("OnboardPlayer", {
    { Name = "FetchProfile", Payload = { userId = 1 } },
    { Name = "ApplyDefaults" },
    { Name = "Persist", Map = function(profile) return { profile = profile } end },
}):Next(function(finalResult)
    print("onboarded:", finalResult)
end)
```

**Batch** coalesces multiple Posts into a single Reaction that resolves once every request has answered:

```lua
Substance.Batch({
    { Name = "FetchInventory", Payload = { userId = 1 } },
    { Name = "FetchFriends", Payload = { userId = 1 } },
}):Next(function(results)
    local inventory, friends = results[1], results[2]
end)
```

**Fission** fans a single trigger Molecule out to multiple sub-Molecules automatically:

```lua
Substance.Fission("PlayerDied", {
    "DropLoot",
    { Name = "UpdateLeaderboard", Map = function(payload) return { userId = payload.userId } end },
})
```

### Fossil

A session recorder, replayer, and exporter for everything passing through Substance:

```lua
Substance.Fossil.Start()
-- ... gameplay happens ...
Substance.Fossil.Stop()

Substance.Fossil.Replay(function(entry)
    print(entry.Name, entry.Direction, entry.Payload)
end)

local history = Substance.Fossil.Export()
Substance.Fossil.Clear()
```

---

## API Reference

### Substance

| Method | Description |
| --- | --- |
| `Substance.Quark(name, type)` | Register a named primitive type |
| `Substance.Gluon(name, schema)` | Register a named schema shape |
| `Substance.Define(name, schema)` | Register an Atom, returns Atom handle |
| `Substance.Compose(name, atoms, eventType)` | Register a Molecule |
| `Substance.Post(name, payload)` | Fire a Molecule or standalone Atom channel, returns Reaction |
| `Substance.Subscribe(name, handler)` | Listen for an incoming Molecule or standalone Atom, returns Subscription |
| `Substance.Broadcast(name, payload, filter?)` | Fire a Molecule to all clients, optional filter fn |
| `Substance.Pre(name, hook)` | Register pre-send middleware |
| `Substance.Hook(name, hook)` | Register post-receive middleware |
| `Substance.LandLine(name, steps)` | Run a sequential Molecule pipeline, returns Reaction |
| `Substance.Batch(requests)` | Coalesce multiple Posts into one Reaction |
| `Substance.Fission(trigger, targets)` | Register a fan-out rule from one trigger to many Molecules |
| `Substance.River(name)` | Returns a River handle |
| `Substance.Flux(name, schema?, authority?)` | Register or retrieve a Flux instance |
| `Substance.Fossil.Start()` | Begin recording |
| `Substance.Fossil.Stop()` | Stop recording |
| `Substance.Fossil.Replay(handler)` | Replay recorded history in order |
| `Substance.Fossil.Export()` | Return full history as a table |
| `Substance.Fossil.Clear()` | Clear recorded history |
| `Substance.Type` | The fluent type-builder namespace -- see [Type System](#type-system) |

### Atom

| Method | Description |
| --- | --- |
| `atom:Isotope(constraints)` | Returns a constrained variant Atom handle |
| `atom:Compose(channelName, eventType)` | Give the Atom a standalone network identity |
| `atom:Post(payload)` | Fire the Atom's channel, returns Reaction |
| `atom:Subscribe(handler)` | Listen on the Atom's channel, returns Subscription |
| `atom:Entangle(owner)` | Permanently sync the Atom across the boundary |
| `atom:Set(value)` | Write to an Entangled Atom (owner side only) |
| `atom:Get()` | Read an Entangled Atom's current value (either side) |

### Reaction

| Method | Description |
| --- | --- |
| `reaction:Next(fn)` | Success handler, returns self |
| `reaction:Throw(fn)` | Failure handler, returns self |
| `reaction:Conclusion(fn)` | Finally handler, always fires, returns self |
| `reaction:Await()` | Yields the thread, returns the response directly |
| `reaction:Timeout(seconds)` | Auto-throw after N seconds |
| `reaction:Retry(attempts)` | Auto-retry N times before throwing |
| `reaction:Decay(seconds)` | Dissolve the payload if not handled within N seconds |
| `reaction:Cancel()` | Abort mid-flight |
| `reaction:Branch(table)` | Named or conditional routing |

### River

| Method | Description |
| --- | --- |
| `river:Push(player, payload)` | Server pushes into the River (server-only, no-op on client) |
| `river:Next(handler)` | Client listens for emissions |
| `river:Cancel()` | Stop listening |

### Flux

| Method | Description |
| --- | --- |
| `flux:Patch(partial)` | Partial state update (authority side only) |
| `flux:Get()` | Read current state (either side) |
| `flux:Subscribe(handler)` | React to state changes (either side) |

---

## Patterns

### Solve with Branch routing

```lua
local Trade = Substance.Define("Trade", { itemId = "number" })
Trade:Compose("TradeChannel", "Solve")

-- server
Trade:Subscribe(function(payload, player)
    if not canAfford(player, payload.itemId) then
        return "Rejected"
    end
    return "Accepted"
end)

-- client
Trade:Post({ itemId = 42 }):Branch({
    Accepted = function() print("trade went through") end,
    Rejected = function() print("not enough coins") end,
})
```

### Resilient requests

```lua
Substance.Post("FetchLeaderboard", {})
    :Timeout(8)
    :Retry(3)
    :Decay(15)
    :Next(render)
    :Throw(function(err)
        if err == "decayed" then
            useCachedLeaderboard()
        end
    end)
```

### Recording a reproduction case

```lua
Substance.Fossil.Start()
-- player reports a bug, reproduce it
Substance.Fossil.Stop()

local repro = Substance.Fossil.Export()
-- attach `repro` to a bug report, or replay it locally
```

---

## Tips & Gotchas

- **`:Compose()` before `:Post()`.** An Atom has no network identity until you give it one. Calling `:Post` on an uncomposed standalone Atom errors.
- **Validation only runs in Studio.** `RunService:IsStudio()` gates schema and constraint checks -- published servers skip the overhead entirely. Test edge cases in Studio.
- **`Solve` Posts from the server need a target.** Unlike the client (which always targets the server), the server must know which player to invoke. Pass it as the optional third argument to `Post`.
- **`:Patch()` is always partial.** Flux never replaces state wholesale -- merge in only the fields that changed.
- **Isotopes are independent.** An Isotope doesn't inherit its parent's network identity. Give it its own `:Compose()` call.
- **Entangle syncs late joiners automatically.** A `Server`-owned Entangled Atom pushes its current value to new players as they join -- you don't need to handle that yourself.

---

## Roadmap

- Compile-time shape checking via a Luau type generator
- Visual Fossil replay timeline
- Built-in rate limiting per channel
- Automatic Isotope constraint composition (combine multiple Isotopes)

---

## License

MIT -- built by [Plinko Labs](https://github.com/mkl48)
