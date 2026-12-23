const std = @import("std");
const builtin = @import("builtin");
const raw = @import("raw");

fn PackingSentinelModel(comptime pack: usize) type {
    return extern struct {
        m_u32: u32 align(raw.fieldAlign(u32, pack)),
        m_u64: u64 align(raw.fieldAlign(u64, pack)),
        m_u16: u16 align(raw.fieldAlign(u16, pack)),
        m_d: f64 align(raw.fieldAlign(f64, pack)),
    };
}

test "fieldAlign clamps natural alignment to active pack boundary" {
    try std.testing.expectEqual(@as(usize, 1), raw.fieldAlign(u8, 4));
    try std.testing.expectEqual(@as(usize, 2), raw.fieldAlign(u16, 4));
    try std.testing.expectEqual(@as(usize, 4), raw.fieldAlign(u32, 4));
    try std.testing.expectEqual(@as(usize, 4), raw.fieldAlign(u64, 4));
    try std.testing.expectEqual(@as(usize, 8), raw.fieldAlign(u64, 8));
    try std.testing.expectEqual(@as(usize, 1), raw.fieldAlign(u64, 1));
    try std.testing.expectEqual(@as(usize, 1), raw.fieldAlign(f64, 1));
}

test "ValvePackingSentinel_t matches 4-byte Unix and 8-byte Windows models" {
    const UnixSentinel = PackingSentinelModel(4);
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(UnixSentinel, "m_u32"));
    try std.testing.expectEqual(@as(usize, 4), @offsetOf(UnixSentinel, "m_u64"));
    try std.testing.expectEqual(@as(usize, 12), @offsetOf(UnixSentinel, "m_u16"));
    try std.testing.expectEqual(@as(usize, 16), @offsetOf(UnixSentinel, "m_d"));
    try std.testing.expectEqual(@as(usize, 24), @sizeOf(UnixSentinel));

    const WindowsSentinel = PackingSentinelModel(8);
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(WindowsSentinel, "m_u32"));
    try std.testing.expectEqual(@as(usize, 8), @offsetOf(WindowsSentinel, "m_u64"));
    try std.testing.expectEqual(@as(usize, 16), @offsetOf(WindowsSentinel, "m_u16"));
    try std.testing.expectEqual(@as(usize, 24), @offsetOf(WindowsSentinel, "m_d"));
    try std.testing.expectEqual(@as(usize, 32), @sizeOf(WindowsSentinel));

    if (builtin.os.tag == .windows) {
        try std.testing.expectEqual(@sizeOf(WindowsSentinel), @sizeOf(raw.ValvePackingSentinel_t));
        try std.testing.expectEqual(@offsetOf(WindowsSentinel, "m_u64"), @offsetOf(raw.ValvePackingSentinel_t, "m_u64"));
        try std.testing.expectEqual(@offsetOf(WindowsSentinel, "m_d"), @offsetOf(raw.ValvePackingSentinel_t, "m_d"));
    } else {
        try std.testing.expectEqual(@sizeOf(UnixSentinel), @sizeOf(raw.ValvePackingSentinel_t));
        try std.testing.expectEqual(@offsetOf(UnixSentinel, "m_u64"), @offsetOf(raw.ValvePackingSentinel_t, "m_u64"));
        try std.testing.expectEqual(@offsetOf(UnixSentinel, "m_d"), @offsetOf(raw.ValvePackingSentinel_t, "m_d"));
    }
}

test "pack(1) networking structs have tight 1-byte layout" {
    try std.testing.expectEqual(@as(usize, 18), @sizeOf(raw.SteamNetworkingIPAddr));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(raw.SteamNetworkingIPAddr, "m_ipv6"));
    try std.testing.expectEqual(@as(usize, 16), @offsetOf(raw.SteamNetworkingIPAddr, "m_port"));

    try std.testing.expectEqual(@as(usize, 136), @sizeOf(raw.SteamNetworkingIdentity));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(raw.SteamNetworkingIdentity, "m_eType"));
    try std.testing.expectEqual(@as(usize, 4), @offsetOf(raw.SteamNetworkingIdentity, "m_cbSize"));
    try std.testing.expectEqual(@as(usize, 8), @offsetOf(raw.SteamNetworkingIdentity, "m_szUnknownRawString"));

    try std.testing.expectEqual(@as(usize, 20), @sizeOf(raw.SteamIPAddress_t));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(raw.SteamIPAddress_t, "m_rgubIPv6"));
    try std.testing.expectEqual(@as(usize, 16), @offsetOf(raw.SteamIPAddress_t, "m_eType"));
}

test "zero-field callback structs compile with expected callback_id" {
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(raw.SteamServersConnected_t));
    try std.testing.expectEqual(@as(c_int, 101), raw.SteamServersConnected_t.callback_id);

    try std.testing.expectEqual(@as(usize, 0), @sizeOf(raw.SteamShutdown_t));
    try std.testing.expectEqual(@as(c_int, 704), raw.SteamShutdown_t.callback_id);
}

test "callback struct offsets follow platform_pack" {
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(raw.LobbyCreated_t, "m_eResult"));
    if (builtin.os.tag == .windows) {
        try std.testing.expectEqual(@as(usize, 8), @offsetOf(raw.LobbyCreated_t, "m_ulSteamIDLobby"));
        try std.testing.expectEqual(@as(usize, 16), @sizeOf(raw.LobbyCreated_t));
    } else {
        try std.testing.expectEqual(@as(usize, 4), @offsetOf(raw.LobbyCreated_t, "m_ulSteamIDLobby"));
        try std.testing.expectEqual(@as(usize, 12), @sizeOf(raw.LobbyCreated_t));
    }
}
