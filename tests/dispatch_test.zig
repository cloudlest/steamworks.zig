const std = @import("std");
const steam = @import("steamworks");
const raw = @import("raw");

const QueuedCallback = struct {
    callback_id: c_int,
    steam_user: raw.HSteamUser,
    payload: []const u8,
};

const DispatchMock = struct {
    var queue: [8]QueuedCallback = undefined;
    var queue_len: usize = 0;
    var cursor: usize = 0;
    var active_unfreed: bool = false;
    var free_calls: usize = 0;
    var run_frame_calls: usize = 0;
    var ordering_violation: bool = false;

    fn reset() void {
        queue_len = 0;
        cursor = 0;
        active_unfreed = false;
        free_calls = 0;
        run_frame_calls = 0;
        ordering_violation = false;
    }

    fn push(cb_id: c_int, payload: []const u8) void {
        queue[queue_len] = .{
            .callback_id = cb_id,
            .steam_user = 1,
            .payload = payload,
        };
        queue_len += 1;
    }

    fn runFrame(_: raw.HSteamPipe) callconv(.c) void {
        run_frame_calls += 1;
    }

    fn getNextCallback(_: raw.HSteamPipe, out_msg: *raw.CallbackMsg_t) callconv(.c) bool {
        if (active_unfreed) {
            ordering_violation = true;
        }
        if (cursor >= queue_len) return false;

        const item = queue[cursor];
        cursor += 1;
        active_unfreed = true;

        out_msg.* = .{
            .m_hSteamUser = item.steam_user,
            .m_iCallback = item.callback_id,
            .m_pubParam = if (item.payload.len > 0) @constCast(item.payload.ptr) else null,
            .m_cubParam = @intCast(item.payload.len),
        };
        return true;
    }

    fn freeLastCallback(_: raw.HSteamPipe) callconv(.c) void {
        if (!active_unfreed) {
            ordering_violation = true;
        }
        active_unfreed = false;
        free_calls += 1;
    }

    fn backend() steam.Backend {
        return steam.Backend.fromVTable(.{
            .SteamAPI_ManualDispatch_RunFrame = &runFrame,
            .SteamAPI_ManualDispatch_GetNextCallback = &getNextCallback,
            .SteamAPI_ManualDispatch_FreeLastCallback = &freeLastCallback,
        });
    }
};

test "decodeBytes handles unaligned offsets 1, 2, and 3 without alignment UB" {
    const expected: raw.LobbyCreated_t = .{
        .m_eResult = .k_EResultOK,
        .m_ulSteamIDLobby = 0x1122334455667788,
    };
    const raw_bytes = std.mem.asBytes(&expected);

    var backing: [64]u8 = @splat(0xAA);
    const offsets = [_]usize{ 1, 2, 3 };

    for (offsets) |offset| {
        @memcpy(backing[offset .. offset + raw_bytes.len], raw_bytes);
        const unaligned_ptr: [*]const u8 = backing[offset..].ptr;

        const decoded = try steam.dispatch.decodeBytes(raw.LobbyCreated_t, unaligned_ptr, raw_bytes.len);
        try std.testing.expectEqual(expected.m_eResult, decoded.m_eResult);
        try std.testing.expectEqual(expected.m_ulSteamIDLobby, decoded.m_ulSteamIDLobby);
    }
}

test "decodeBytes rejects truncated payloads and handles zero-sized callbacks" {
    var small_buf: [2]u8 = .{ 1, 2 };
    try std.testing.expectError(
        error.TruncatedPayload,
        steam.dispatch.decodeBytes(raw.LobbyCreated_t, &small_buf, small_buf.len),
    );
    try std.testing.expectError(
        error.TruncatedPayload,
        steam.dispatch.decodeBytes(raw.LobbyCreated_t, null, @sizeOf(raw.LobbyCreated_t)),
    );

    const connected = try steam.dispatch.decodeBytes(raw.SteamServersConnected_t, null, 0);
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(@TypeOf(connected)));
}

test "CallbackIterator enforces FreeLastCallback ordering on full drain and early break" {
    DispatchMock.reset();

    const overlay: raw.GameOverlayActivated_t = .{
        .m_bActive = 1,
        .m_bUserInitiated = true,
        .m_nAppID = 480,
        .m_dwOverlayPID = 1234,
    };
    const lobby: raw.LobbyCreated_t = .{
        .m_eResult = .k_EResultOK,
        .m_ulSteamIDLobby = 555,
    };

    DispatchMock.push(raw.GameOverlayActivated_t.callback_id, std.mem.asBytes(&overlay));
    DispatchMock.push(raw.LobbyCreated_t.callback_id, std.mem.asBytes(&lobby));
    DispatchMock.push(raw.SteamShutdown_t.callback_id, &.{});

    const backend = DispatchMock.backend();
    const pipe = steam.SteamPipe.fromInt(7);

    {
        var it = steam.CallbackIterator.init(&backend, pipe);
        defer it.deinit();

        var seen: usize = 0;
        while (it.next()) |event| {
            seen += 1;
            if (seen == 1) {
                const decoded = try event.decode(raw.GameOverlayActivated_t);
                try std.testing.expectEqual(@as(u8, 1), decoded.m_bActive);
                break;
            }
        }
        try std.testing.expectEqual(@as(usize, 1), seen);
    }

    try std.testing.expect(!DispatchMock.ordering_violation);
    try std.testing.expect(!DispatchMock.active_unfreed);
    try std.testing.expectEqual(@as(usize, 1), DispatchMock.free_calls);

    {
        var it = steam.CallbackIterator.init(&backend, pipe);
        defer it.deinit();

        var seen: usize = 0;
        while (it.next()) |_| {
            seen += 1;
        }
        try std.testing.expectEqual(@as(usize, 2), seen);
    }

    try std.testing.expect(!DispatchMock.ordering_violation);
    try std.testing.expect(!DispatchMock.active_unfreed);
    try std.testing.expectEqual(@as(usize, 3), DispatchMock.free_calls);
    try std.testing.expectEqual(@as(usize, 2), DispatchMock.run_frame_calls);
}

test "comptime-filtered pump dispatches only declared handlers and ignores unregistered callbacks" {
    DispatchMock.reset();

    const overlay: raw.GameOverlayActivated_t = .{
        .m_bActive = 1,
        .m_bUserInitiated = false,
        .m_nAppID = 480,
        .m_dwOverlayPID = 99,
    };
    const lobby: raw.LobbyCreated_t = .{
        .m_eResult = .k_EResultOK,
        .m_ulSteamIDLobby = 8888,
    };

    DispatchMock.push(raw.GameOverlayActivated_t.callback_id, std.mem.asBytes(&overlay));
    DispatchMock.push(raw.LobbyCreated_t.callback_id, std.mem.asBytes(&lobby));
    DispatchMock.push(99999, &.{ 1, 2, 3, 4 });
    DispatchMock.push(raw.SteamShutdown_t.callback_id, &.{});

    const Handler = struct {
        overlay_active: bool = false,
        shutdown_seen: bool = false,

        pub fn onOverlay(self: *@This(), msg: raw.GameOverlayActivated_t) void {
            self.overlay_active = msg.m_bActive != 0;
        }

        pub fn onShutdown(self: *@This(), _: raw.SteamShutdown_t) void {
            self.shutdown_seen = true;
        }

        pub fn helperNotACallback(self: *@This()) bool {
            return self.overlay_active;
        }
    };

    var handler: Handler = .{};
    const backend = DispatchMock.backend();
    const dispatched = try steam.dispatch.pump(&backend, steam.SteamPipe.fromInt(1), &handler);

    try std.testing.expectEqual(@as(usize, 2), dispatched);
    try std.testing.expect(handler.overlay_active);
    try std.testing.expect(handler.shutdown_seen);
    try std.testing.expect(handler.helperNotACallback());
    try std.testing.expect(!DispatchMock.ordering_violation);
    try std.testing.expect(!DispatchMock.active_unfreed);
}
