const std = @import("std");
const builtin = @import("builtin");
const steam = @import("steamworks");

test "openDynLib returns SteamNotFound for missing library path" {
    const result = steam.Backend.openDynLib("/nonexistent/path/to/libsteam_api_missing.so");
    try std.testing.expectError(error.SteamNotFound, result);
}

test "openDynLib returns MissingSymbol for shared library without Steam exports" {
    const candidates: []const []const u8 = switch (builtin.os.tag) {
        .linux => &.{
            "libc.so.6",
            "/lib/x86_64-linux-gnu/libc.so.6",
            "/usr/lib/x86_64-linux-gnu/libc.so.6",
        },
        .windows => &.{"kernel32.dll"},
        else => return error.SkipZigTest,
    };

    for (candidates) |path| {
        const res = steam.Backend.openDynLib(path);
        if (res) |*loaded| {
            var mutable = loaded.*;
            mutable.deinit();
            return error.UnexpectedSuccess;
        } else |err| switch (err) {
            error.MissingSymbol => return,
            error.SteamNotFound => continue,
        }
    }

    return error.SkipZigTest;
}

test "Backend.deinit is safe on non-DynLib VTable backends" {
    var backend = steam.Backend.fromVTable(.{});
    backend.deinit();
    backend.deinit();
}
