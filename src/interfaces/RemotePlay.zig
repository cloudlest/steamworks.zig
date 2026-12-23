const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const SessionIterator = struct {
    remote_play: RemotePlay,
    index: usize,
    total: usize,

    pub fn next(self: *SessionIterator) ?handles.RemotePlaySessionId {
        if (self.index >= self.total) return null;

        const func = self.remote_play.backend.vtable.SteamAPI_ISteamRemotePlay_GetSessionID orelse return null;
        const id = func(self.remote_play.raw, @intCast(self.index));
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

    pub fn sendRemotePlayTogetherInvite(self: RemotePlay, friend_id: handles.SteamId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemotePlay_BSendRemotePlayTogetherInvite orelse return error.NotAvailable;
        if (!func(self.raw, friend_id.toInt())) {
            return error.Fail;
        }
    }
};
