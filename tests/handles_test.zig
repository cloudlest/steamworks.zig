const std = @import("std");
const steam = @import("steamworks");
const raw = @import("raw");

test "SteamId bit packing round-trips all fields" {
    const id = steam.SteamId.init(12345678, 1, .individual, .public);

    try std.testing.expectEqual(@as(u32, 12345678), id.accountId());
    try std.testing.expectEqual(@as(u20, 1), id.instance());
    try std.testing.expectEqual(steam.handles.AccountType.individual, id.accountType());
    try std.testing.expectEqual(steam.handles.Universe.public, id.universe());
    try std.testing.expect(id.isValid());
    try std.testing.expect(id.isIndividual());
    try std.testing.expect(!id.isLobby());

    // Public individual SteamID64 = 76561197960265728 + account_id.
    try std.testing.expectEqual(@as(u64, 76561197960265728 + 12345678), id.toInt());
}

test "SteamId detects lobby and invalid sentinels" {
    const invalid: steam.SteamId = .invalid;
    try std.testing.expect(!invalid.isValid());
    try std.testing.expect(!invalid.isIndividual());
    try std.testing.expect(!invalid.isLobby());

    const bad_individual = steam.SteamId.init(0, 1, .individual, .public);
    try std.testing.expect(!bad_individual.isValid());

    const lobby = steam.SteamId.init(999, steam.handles.chat_instance_flag_lobby, .chat, .public);
    try std.testing.expect(lobby.isValid());
    try std.testing.expect(lobby.isLobby());
    try std.testing.expect(!lobby.isIndividual());
}

test "SteamId formatting uses std.Io.Writer via Allocator.print" {
    const allocator = std.testing.allocator;

    const user_id = steam.SteamId.init(42, 1, .individual, .public);
    const formatted_user = try allocator.print("{f}", .{user_id});
    defer allocator.free(formatted_user);
    try std.testing.expectEqualStrings("[U:1:42]", formatted_user);

    const lobby_id = steam.SteamId.init(777, steam.handles.chat_instance_flag_lobby, .chat, .public);
    const formatted_lobby = try allocator.print("{f}", .{lobby_id});
    defer allocator.free(formatted_lobby);
    try std.testing.expectEqualStrings("[L:1:777]", formatted_lobby);

    const invalid_str = try allocator.print("{f}", .{steam.SteamId.invalid});
    defer allocator.free(invalid_str);
    try std.testing.expectEqualStrings("SteamId(invalid)", invalid_str);
}

test "GameId matches Steamworks type-specific validity rules" {
    const app = steam.GameId.fromInt(480);
    try std.testing.expect(app.isValid());
    try std.testing.expect(app.isSteamApp());
    try std.testing.expectEqual(@as(u32, 480), app.appId().toInt());
    try std.testing.expectEqual(@as(u32, 0), app.modId());

    const mod_id: u32 = 0x8000_1234;
    const mod = steam.GameId.fromInt(
        @as(u64, 480) |
            (@as(u64, mod_id) << 32) |
            (@as(u64, 1) << 24),
    );
    try std.testing.expect(mod.isValid());
    try std.testing.expect(mod.isMod());
    try std.testing.expectEqual(@as(u32, 480), mod.appId().toInt());
    try std.testing.expectEqual(mod_id, mod.modId());

    const shortcut_mod_id: u32 = 0x8000_1388;
    const shortcut = steam.GameId.fromInt(
        (@as(u64, shortcut_mod_id) << 32) |
            (@as(u64, 2) << 24),
    );
    try std.testing.expect(shortcut.isValid());
    try std.testing.expect(shortcut.isShortcut());
    try std.testing.expectEqual(shortcut_mod_id, shortcut.appId().toInt());
    try std.testing.expectEqual(@as(u32, 0), shortcut.modId());

    try std.testing.expect(!steam.GameId.invalid.isValid());
    try std.testing.expect(!steam.GameId.fromInt(481 | (@as(u64, 1) << 24)).isValid());
}

test "ApiCall preserves Result type and callback_id at comptime" {
    const LobbyCall = steam.ApiCall(raw.LobbyCreated_t);
    const StatsCall = steam.ApiCall(raw.UserStatsReceived_t);

    try std.testing.expect(LobbyCall != StatsCall);
    try std.testing.expectEqual(raw.LobbyCreated_t, LobbyCall.Result);
    try std.testing.expectEqual(raw.LobbyCreated_t.callback_id, LobbyCall.callback_id);
    try std.testing.expectEqual(raw.UserStatsReceived_t.callback_id, StatsCall.callback_id);

    const invalid: LobbyCall = .invalid;
    try std.testing.expect(!invalid.isValid());

    const active = LobbyCall.fromInt(9001);
    try std.testing.expect(active.isValid());
    try std.testing.expectEqual(@as(u64, 9001), active.toInt());
}

test "distinct handle enum types do not alias each other" {
    try std.testing.expect(steam.SteamId != steam.LobbyId);
    try std.testing.expect(steam.AppId != steam.DepotId);
    try std.testing.expect(steam.NetConnection != steam.ListenSocket);
    try std.testing.expect(steam.SteamPipe != steam.SteamUserHandle);
}
