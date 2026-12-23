const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const FriendIterator = struct {
    friends: Friends,
    flags: raw.EFriendFlags,
    index: usize,
    total: usize,

    pub fn next(self: *FriendIterator) ?handles.SteamId {
        if (self.index >= self.total) return null;

        const func = self.friends.backend.vtable.SteamAPI_ISteamFriends_GetFriendByIndex orelse return null;
        const id = func(self.friends.raw, @intCast(self.index), @backingInt(self.flags));
        self.index += 1;

        return handles.SteamId.fromInt(id);
    }

    pub fn len(self: FriendIterator) usize {
        return self.total;
    }

    pub fn reset(self: *FriendIterator) void {
        self.index = 0;
    }
};

pub const Friends = struct {
    raw: *raw.ISteamFriends,
    backend: *const Backend,

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getPersonaName(self: Friends) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetPersonaName orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getPersonaState(self: Friends) raw.EPersonaState {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetPersonaState orelse return .k_EPersonaStateOffline;
        return func(self.raw);
    }

    pub fn getFriendCount(self: Friends, flags: raw.EFriendFlags) usize {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendCount orelse return 0;
        const count = func(self.raw, @backingInt(flags));
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn friends(self: Friends, flags: raw.EFriendFlags) FriendIterator {
        return .{
            .friends = self,
            .flags = flags,
            .index = 0,
            .total = self.getFriendCount(flags),
        };
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFriendPersonaName(self: Friends, friend_id: handles.SteamId) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendPersonaName orelse return "";
        const ptr = func(self.raw, friend_id.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn setRichPresence(self: Friends, key: [:0]const u8, value: ?[:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_SetRichPresence orelse return error.NotAvailable;
        const val_ptr: ?[*:0]const u8 = if (value) |v| v.ptr else null;
        if (!func(self.raw, key.ptr, val_ptr)) {
            return error.Fail;
        }
    }

    pub fn clearRichPresence(self: Friends) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ClearRichPresence orelse return;
        func(self.raw);
    }
};
