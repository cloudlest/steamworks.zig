<div align="center">

# steamworks.zig

**A Zig wrapper for the Steamworks SDK.**

[![Zig 0.17.1+](https://img.shields.io/badge/Zig-0.17.1%2B-f7a41d?style=flat-square&logo=zig&logoColor=white)](https://ziglang.org/)
[![Bindings](https://img.shields.io/badge/bindings-generated-f7a41d?style=flat-square)](#build-this-repository)
[![License](https://img.shields.io/badge/license-MIT-f7a41d?style=flat-square)](LICENSE)

steamworks.zig wraps the Steamworks SDK with Zig interfaces, typed handles, callback dispatch, and API call tracking. The SDK declarations are generated from your local Steamworks SDK, so the bindings follow the SDK version you build against.

</div>

## Requirements

- Zig 0.17.1 or newer
- A local Steamworks SDK when generating bindings
- Steamworks redistributable libraries for linked builds
- A running Steam client for client examples

## Add the package

Add the package to `build.zig.zon`:

```zig
.dependencies = .{
    .steamworks = .{
        .url = "https://github.com/cloudlest/steamworks.zig/archive/refs/tags/v0.1.0.tar.gz",
        .hash = "...",
    },
},
```

Use the package hash reported by `zig fetch`. Then import the module in your build:

```zig
const steamworks = b.dependency("steamworks", .{
    .steamworks_sdk = "/path/to/steamworks_sdk",
});

exe.root_module.addImport("steamworks", steamworks.module("steamworks"));
```

The SDK path points to the SDK root containing `public/steam/steam_api.json` and the redistributable libraries. The package generator reads the API JSON and emits Zig bindings during the build.

## Start a client

```zig
const std = @import("std");
const steam = @import("steamworks");

pub fn main() !void {
    var client = try steam.Client.init(.{
        .app_id = .fromInt(480),
        .restart_if_necessary = true,
        .hook_warnings_to_log = true,
    });
    defer client.deinit();

    const user = client.user();
    const friends = client.friends();
    std.log.info("Signed in as {s} ({f})", .{
        friends.getPersonaName(),
        user.getSteamId(),
    });
}
```

App ID `480` is Spacewar, commonly used for Steamworks development. Use your own app ID for your game. Steam initialization can fail, so production applications should handle the error and, when useful, provide an `err_msg_buf` in the init options for a readable message.

## Callbacks and async calls

Use `pollCallbacks()` when you want to process events yourself. Decode the event payload using its generated SDK type:

```zig
var events = client.pollCallbacks();
defer events.deinit();

while (events.next()) |event| {
    if (event.id == .game_overlay_activated) {
        const overlay = try event.decode(steam.raw.GameOverlayActivated_t);
        const active = overlay.m_bActive != 0;
        std.log.info("Overlay active: {}", .{active});
    }
}
```

For asynchronous API calls, register a callback with `steam.FixedCallTracker(N).init()`, then pass completed call events to `handleCompleted`. See [`examples/matchmaking_lobby.zig`](examples/matchmaking_lobby.zig) for a complete lobby flow.

## API surface

The wrapper currently focuses on client and game server setup, callback dispatch, and API call tracking. It includes higher-level interfaces for areas such as user details, matchmaking, and networking. The generated SDK declarations are also available through `steam.raw`, with typed handles such as `SteamId`, `LobbyId`, and `NetConnection`.

## Build this repository

With Zig on your `PATH` and a Steamworks SDK available:

```sh
zig build -Dsteamworks_sdk=/path/to/steamworks_sdk
```

To build with runtime VTable loading instead of link-time Steam API symbols:

```sh
zig build -Dsteamworks_sdk=/path/to/steamworks_sdk -Ddynamic_load=true
```

`dynamic_load` makes the generated bindings resolve through the runtime backend. It is useful when you want to load the Steam redistributable dynamically.

## Examples and checks

```sh
zig build examples -Dsteamworks_sdk=/path/to/steamworks_sdk
zig build test
```

The examples cover client initialization, callback dispatch, and matchmaking. Unit tests use a mock backend and do not require a Steam redistributable. ABI verification is available with `zig build test-abi`; it is an opt-in check that requires the SDK and a C++ toolchain.

## Project layout

```text
src/          Client, server, interfaces, dispatch, handles, backend
tools/gen.zig Steamworks API binding generator
examples/     Client, callback, and matchmaking examples
tests/        Unit, layout, dispatch, and ABI checks
```

## License

Licensed under the [MIT License](LICENSE).
