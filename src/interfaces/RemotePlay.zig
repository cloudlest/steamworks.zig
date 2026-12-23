const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const ClientResolution = struct {
    width: i32,
    height: i32,
};

pub const SessionIterator = struct {
    remote_play: RemotePlay,
    index: usize,
    total: usize,

    pub fn next(self: *SessionIterator) ?handles.RemotePlaySessionId {
        if (self.index >= self.total) return null;

        const func = self.remote_play.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionID orelse return null;
        const index = std.math.cast(c_int, self.index) orelse return null;
        const id = func(self.remote_play.raw, index);
        self.index += 1;
        return handles.RemotePlaySessionId.fromInt(id);
    }

    pub fn len(self: SessionIterator) usize {
        return self.total;
    }

    pub fn reset(self: *SessionIterator) void {
        self.index = 0;
    }
};

pub const RemotePlay = struct {
    raw: *raw.ISteamRemotePlay,
    backend: *const Backend,

    pub fn getSessionCount(self: RemotePlay) usize {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionCount orelse return 0;
        return @intCast(func(self.raw));
    }

    pub fn getSessionId(self: RemotePlay, index: usize) handles.RemotePlaySessionId {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionID orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.RemotePlaySessionId.fromInt(func(self.raw, index_i32));
    }

    pub fn sessions(self: RemotePlay) SessionIterator {
        return .{
            .remote_play = self,
            .index = 0,
            .total = self.getSessionCount(),
        };
    }

    pub fn getSessionSteamId(self: RemotePlay, session_id: handles.RemotePlaySessionId) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionSteamID orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, session_id.toInt()));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getSessionClientName(self: RemotePlay, session_id: handles.RemotePlaySessionId) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionClientName orelse return "";
        const ptr = func(self.raw, session_id.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getSessionClientFormFactor(
        self: RemotePlay,
        session_id: handles.RemotePlaySessionId,
    ) raw.ESteamDeviceFormFactor {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionClientFormFactor orelse return .k_ESteamDeviceFormFactorUnknown;
        return func(self.raw, session_id.toInt());
    }

    pub fn getSessionClientResolution(
        self: RemotePlay,
        session_id: handles.RemotePlaySessionId,
    ) ?ClientResolution {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_BGetSessionClientResolution orelse return null;
        var res_x: c_int = 0;
        var res_y: c_int = 0;
        if (!func(self.raw, session_id.toInt(), &res_x, &res_y)) return null;
        return .{
            .width = @intCast(res_x),
            .height = @intCast(res_y),
        };
    }

    pub fn showRemotePlayTogetherUi(self: RemotePlay) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_ShowRemotePlayTogetherUI orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    pub fn sendRemotePlayTogetherInvite(self: RemotePlay, friend_id: handles.SteamId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_BSendRemotePlayTogetherInvite orelse return error.NotAvailable;
        if (!func(self.raw, friend_id.toInt())) return error.Fail;
    }

    pub fn enableRemotePlayTogetherDirectInput(self: RemotePlay) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_BEnableRemotePlayTogetherDirectInput orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    pub fn disableRemotePlayTogetherDirectInput(self: RemotePlay) void {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_DisableRemotePlayTogetherDirectInput orelse return;
        func(self.raw);
    }
};
