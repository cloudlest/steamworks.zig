const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const AuthTicketResult = struct {
    handle: handles.AuthTicket,
    bytes: []u8,
};

pub const User = struct {
    raw: *raw.ISteamUser,
    backend: *const Backend,

    pub fn isLoggedOn(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BLoggedOn orelse return false;
        return func(self.raw);
    }

    pub fn getSteamId(self: User) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetSteamID orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw));
    }

    pub fn getPlayerSteamLevel(self: User) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetPlayerSteamLevel orelse return 0;
        return @intCast(func(self.raw));
    }

    /// Writes an auth session ticket into caller-owned buf and returns the handle plus populated slice.
    /// Returns error.BufferTooSmall when the required ticket size exceeds buf.len.
    pub fn getAuthSessionTicket(
        self: User,
        buf: []u8,
        remote_identity: ?*const raw.SteamNetworkingIdentity,
    ) errors.SteamError!AuthTicketResult {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetAuthSessionTicket orelse return error.NotAvailable;

        var written: u32 = 0;
        const raw_handle = func(
            self.raw,
            @ptrCast(buf.ptr),
            @intCast(buf.len),
            &written,
            remote_identity,
        );

        const handle = handles.AuthTicket.fromInt(raw_handle);
        if (!handle.isValid()) {
            if (written > buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (written > buf.len) {
            return error.BufferTooSmall;
        }

        return .{
            .handle = handle,
            .bytes = buf[0..written],
        };
    }

    /// Allocates a buffer for the auth session ticket. Caller owns the returned bytes slice.
    pub fn getAuthSessionTicketAlloc(
        self: User,
        allocator: Allocator,
        max_len: usize,
        remote_identity: ?*const raw.SteamNetworkingIdentity,
    ) (errors.SteamError || Allocator.Error)!AuthTicketResult {
        const buf = try allocator.alloc(u8, max_len);
        errdefer allocator.free(buf);

        const result = try self.getAuthSessionTicket(buf, remote_identity);
        const shrunk = allocator.realloc(buf, result.bytes.len) catch result.bytes;
        return .{
            .handle = result.handle,
            .bytes = shrunk,
        };
    }

    pub fn cancelAuthTicket(self: User, ticket: handles.AuthTicket) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_CancelAuthTicket orelse return;
        func(self.raw, ticket.toInt());
    }
};
