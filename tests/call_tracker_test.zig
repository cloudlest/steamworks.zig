const std = @import("std");
const steam = @import("steamworks");
const raw = @import("raw");

const MockResultSlot = struct {
    call_handle: raw.SteamAPICall_t,
    callback_id: c_int,
    failed: bool,
    payload: [64]u8,
    payload_len: usize,
};

const CallMock = struct {
    var slots: [8]MockResultSlot = undefined;
    var slot_count: usize = 0;

    fn reset() void {
        slot_count = 0;
    }

    fn setResult(comptime T: type, handle: raw.SteamAPICall_t, value: T, failed: bool) void {
        var slot: MockResultSlot = .{
            .call_handle = handle,
            .callback_id = T.callback_id,
            .failed = failed,
            .payload = @splat(0),
            .payload_len = @sizeOf(T),
        };
        if (@sizeOf(T) > 0) {
            @memcpy(slot.payload[0..@sizeOf(T)], std.mem.asBytes(&value));
        }
        slots[slot_count] = slot;
        slot_count += 1;
    }

    fn getApiCallResult(
        _: raw.HSteamPipe,
        call_handle: raw.SteamAPICall_t,
        out_ptr: *anyopaque,
        cub_callback: c_int,
        expected_cb: c_int,
        pb_failed: *bool,
    ) callconv(.c) bool {
        for (slots[0..slot_count]) |slot| {
            if (slot.call_handle == call_handle) {
                if (slot.callback_id != expected_cb) return false;
                if (@as(usize, @intCast(cub_callback)) < slot.payload_len) return false;

                pb_failed.* = slot.failed;
                if (!slot.failed and slot.payload_len > 0) {
                    const dst: [*]u8 = @ptrCast(out_ptr);
                    @memcpy(dst[0..slot.payload_len], slot.payload[0..slot.payload_len]);
                }
                return true;
            }
        }
        return false;
    }

    fn backend() steam.Backend {
        return steam.Backend.fromVTable(.{
            .SteamAPI_ManualDispatch_GetAPICallResult = &getApiCallResult,
        });
    }
};

test "FixedCallTracker resolves out-of-order calls, I/O failures, mismatches, and capacity limits" {
    CallMock.reset();

    const backend = CallMock.backend();
    const pipe = steam.SteamPipe.fromInt(1);

    var tracker = steam.FixedCallTracker(2).init();

    const Receiver = struct {
        lobby_id: u64 = 0,
        last_err: ?steam.SteamError = null,
        calls: usize = 0,

        fn onLobby(self: *@This(), result: steam.SteamError!raw.LobbyCreated_t) void {
            self.calls += 1;
            const val = result catch |err| {
                self.last_err = err;
                return;
            };
            self.lobby_id = val.m_ulSteamIDLobby;
        }
    };

    var recv_a: Receiver = .{};
    var recv_b: Receiver = .{};

    const call_a = steam.ApiCall(raw.LobbyCreated_t).fromInt(100);
    const call_b = steam.ApiCall(raw.LobbyCreated_t).fromInt(200);
    const call_c = steam.ApiCall(raw.LobbyCreated_t).fromInt(300);

    try std.testing.expectError(
        error.InvalidHandle,
        tracker.register(raw.LobbyCreated_t, .invalid, &recv_a, Receiver.onLobby),
    );

    try tracker.register(raw.LobbyCreated_t, call_a, &recv_a, Receiver.onLobby);
    try std.testing.expectError(
        error.DuplicateHandle,
        tracker.register(raw.LobbyCreated_t, call_a, &recv_a, Receiver.onLobby),
    );
    try tracker.register(raw.LobbyCreated_t, call_b, &recv_b, Receiver.onLobby);
    try std.testing.expectEqual(@as(usize, 2), tracker.pendingCount());

    try std.testing.expectError(
        error.TrackerFull,
        tracker.register(raw.LobbyCreated_t, call_c, &recv_a, Receiver.onLobby),
    );

    CallMock.setResult(raw.LobbyCreated_t, 200, .{
        .m_eResult = .k_EResultOK,
        .m_ulSteamIDLobby = 424242,
    }, false);
    CallMock.setResult(raw.LobbyCreated_t, 100, .{
        .m_eResult = .k_EResultFail,
        .m_ulSteamIDLobby = 0,
    }, true);

    // Complete call_b before call_a (out-of-order).
    const handled_b = tracker.handleCompleted(&backend, pipe, .{
        .m_hAsyncCall = 200,
        .m_iCallback = raw.LobbyCreated_t.callback_id,
        .m_cubParam = @sizeOf(raw.LobbyCreated_t),
    });
    try std.testing.expect(handled_b);
    try std.testing.expectEqual(@as(u64, 424242), recv_b.lobby_id);
    try std.testing.expectEqual(@as(usize, 1), tracker.pendingCount());

    // Complete call_a with pbFailed = true.
    const handled_a = tracker.handleCompleted(&backend, pipe, .{
        .m_hAsyncCall = 100,
        .m_iCallback = raw.LobbyCreated_t.callback_id,
        .m_cubParam = @sizeOf(raw.LobbyCreated_t),
    });
    try std.testing.expect(handled_a);
    try std.testing.expectEqual(error.CallFailed, recv_a.last_err.?);
    try std.testing.expectEqual(@as(usize, 0), tracker.pendingCount());

    // Register call_c and complete with mismatched callback ID.
    var recv_c: Receiver = .{};
    try tracker.register(raw.LobbyCreated_t, call_c, &recv_c, Receiver.onLobby);
    const handled_c = tracker.handleCompleted(&backend, pipe, .{
        .m_hAsyncCall = 300,
        .m_iCallback = raw.UserStatsReceived_t.callback_id,
        .m_cubParam = @sizeOf(raw.UserStatsReceived_t),
    });
    try std.testing.expect(handled_c);
    try std.testing.expectEqual(error.CallbackMismatch, recv_c.last_err.?);
}

test "allocator-backed CallTracker supports cancel, clear, and zero leaks" {
    CallMock.reset();

    const allocator = std.testing.allocator;
    const backend = CallMock.backend();
    const pipe = steam.SteamPipe.fromInt(2);

    var tracker = steam.CallTracker.init();
    defer tracker.deinit(allocator);

    const StatsReceiver = struct {
        game_id: u64 = 0,

        fn onStats(self: *@This(), result: steam.SteamError!raw.UserStatsReceived_t) void {
            const val = result catch return;
            self.game_id = val.m_nGameID;
        }
    };

    var recv: StatsReceiver = .{};
    const call_1 = steam.ApiCall(raw.UserStatsReceived_t).fromInt(501);
    const call_2 = steam.ApiCall(raw.UserStatsReceived_t).fromInt(502);
    const call_3 = steam.ApiCall(raw.UserStatsReceived_t).fromInt(503);

    try tracker.register(allocator, raw.UserStatsReceived_t, call_1, &recv, StatsReceiver.onStats);
    try std.testing.expectError(
        error.DuplicateHandle,
        tracker.register(allocator, raw.UserStatsReceived_t, call_1, &recv, StatsReceiver.onStats),
    );
    try tracker.register(allocator, raw.UserStatsReceived_t, call_2, &recv, StatsReceiver.onStats);
    try tracker.register(allocator, raw.UserStatsReceived_t, call_3, &recv, StatsReceiver.onStats);
    try std.testing.expectEqual(@as(usize, 3), tracker.pendingCount());

    try std.testing.expect(tracker.cancel(502));
    try std.testing.expect(!tracker.cancel(999));
    try std.testing.expectEqual(@as(usize, 2), tracker.pendingCount());

    CallMock.setResult(raw.UserStatsReceived_t, 501, .{
        .m_nGameID = 480,
        .m_eResult = .k_EResultOK,
        .m_steamIDUser = 76561197960265729,
    }, false);

    try std.testing.expect(tracker.handleCompleted(&backend, pipe, .{
        .m_hAsyncCall = 501,
        .m_iCallback = raw.UserStatsReceived_t.callback_id,
        .m_cubParam = @sizeOf(raw.UserStatsReceived_t),
    }));
    try std.testing.expectEqual(@as(u64, 480), recv.game_id);
    try std.testing.expectEqual(@as(usize, 1), tracker.pendingCount());

    tracker.clear();
    try std.testing.expectEqual(@as(usize, 0), tracker.pendingCount());
}
