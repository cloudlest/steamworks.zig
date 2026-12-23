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

pub const AvailableVoice = struct {
    result: raw.EVoiceResult,
    compressed_bytes: u32,
};

pub const VoiceDataResult = struct {
    result: raw.EVoiceResult,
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
        if (buf.len == 0) return error.BufferTooSmall;

        var written: u32 = 0;
        const raw_handle = func(
            self.raw,
            @ptrCast(buf.ptr),
            try errors.usizeToCInt(buf.len),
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

    pub fn getAuthTicketForWebApi(self: User, identity: ?[:0]const u8) errors.SteamError!handles.AuthTicket {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetAuthTicketForWebApi orelse return error.NotAvailable;
        const id_ptr: ?[*:0]const u8 = if (identity) |s| s.ptr else null;
        const handle = handles.AuthTicket.fromInt(func(self.raw, id_ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn beginAuthSession(
        self: User,
        ticket: []const u8,
        steam_id: handles.SteamId,
    ) errors.SteamError!raw.EBeginAuthSessionResult {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BeginAuthSession orelse return error.NotAvailable;
        const ticket_ptr: ?*const anyopaque = if (ticket.len > 0) @ptrCast(ticket.ptr) else null;
        return func(self.raw, ticket_ptr, try errors.usizeToCInt(ticket.len), steam_id.toInt());
    }

    pub fn endAuthSession(self: User, steam_id: handles.SteamId) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_EndAuthSession orelse return;
        func(self.raw, steam_id.toInt());
    }

    pub fn cancelAuthTicket(self: User, ticket: handles.AuthTicket) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_CancelAuthTicket orelse return;
        func(self.raw, ticket.toInt());
    }

    pub fn userHasLicenseForApp(
        self: User,
        steam_id: handles.SteamId,
        app_id: handles.AppId,
    ) errors.SteamError!raw.EUserHasLicenseForAppResult {
        const func = self.backend.vtable.SteamAPI_ISteamUser_UserHasLicenseForApp orelse return error.NotAvailable;
        return func(self.raw, steam_id.toInt(), app_id.toInt());
    }

    pub fn isBehindNat(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BIsBehindNAT orelse return false;
        return func(self.raw);
    }

    pub fn isPhoneVerified(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BIsPhoneVerified orelse return false;
        return func(self.raw);
    }

    pub fn isTwoFactorEnabled(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BIsTwoFactorEnabled orelse return false;
        return func(self.raw);
    }

    pub fn isPhoneIdentifying(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BIsPhoneIdentifying orelse return false;
        return func(self.raw);
    }

    pub fn isPhoneRequiringVerification(self: User) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUser_BIsPhoneRequiringVerification orelse return false;
        return func(self.raw);
    }

    pub fn getGameBadgeLevel(self: User, series: i32, foil: bool) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetGameBadgeLevel orelse return 0;
        return @intCast(func(self.raw, @intCast(series), foil));
    }

    pub fn advertiseGame(self: User, game_server_id: handles.SteamId, server_ip: u32, server_port: u16) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_AdvertiseGame orelse return;
        func(self.raw, game_server_id.toInt(), server_ip, server_port);
    }

    pub fn requestEncryptedAppTicket(
        self: User,
        data_to_include: ?[]const u8,
    ) errors.SteamError!handles.ApiCall(raw.EncryptedAppTicketResponse_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUser_RequestEncryptedAppTicket orelse return error.NotAvailable;
        const ptr: ?*anyopaque = if (data_to_include) |d| @ptrCast(@constCast(d.ptr)) else null;
        const len: c_int = if (data_to_include) |d| try errors.usizeToCInt(d.len) else 0;
        const call = handles.ApiCall(raw.EncryptedAppTicketResponse_t).fromInt(func(self.raw, ptr, len));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    /// Writes the encrypted app ticket into caller-owned buf and returns the populated slice.
    pub fn getEncryptedAppTicket(self: User, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetEncryptedAppTicket orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        var written: u32 = 0;
        if (!func(self.raw, @ptrCast(buf.ptr), try errors.usizeToCInt(buf.len), &written)) {
            if (written > buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (written > buf.len) return error.BufferTooSmall;
        return buf[0..written];
    }

    /// Allocates and returns the encrypted app ticket. Caller owns the returned slice.
    pub fn getEncryptedAppTicketAlloc(
        self: User,
        allocator: Allocator,
        max_len: usize,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const buf = try allocator.alloc(u8, max_len);
        errdefer allocator.free(buf);
        const used = try self.getEncryptedAppTicket(buf);
        return allocator.realloc(buf, used.len) catch used;
    }

    pub fn startVoiceRecording(self: User) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_StartVoiceRecording orelse return;
        func(self.raw);
    }

    pub fn stopVoiceRecording(self: User) void {
        const func = self.backend.vtable.SteamAPI_ISteamUser_StopVoiceRecording orelse return;
        func(self.raw);
    }

    pub fn getAvailableVoice(self: User) errors.SteamError!AvailableVoice {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetAvailableVoice orelse return error.NotAvailable;
        var compressed: u32 = 0;
        const res = func(self.raw, &compressed, null, 0);
        return .{
            .result = res,
            .compressed_bytes = compressed,
        };
    }

    /// Reads compressed voice data into caller-owned buf and returns the result plus populated slice.
    pub fn getVoice(self: User, buf: []u8) errors.SteamError!VoiceDataResult {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetVoice orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        var written: u32 = 0;
        const res = func(
            self.raw,
            true,
            @ptrCast(buf.ptr),
            try errors.usizeToU32(buf.len),
            &written,
            false,
            null,
            0,
            null,
            0,
        );
        if (written > buf.len) return error.BufferTooSmall;
        return .{
            .result = res,
            .bytes = buf[0..written],
        };
    }

    /// Decompresses Steam voice audio into caller-owned PCM buf and returns the result plus populated slice.
    pub fn decompressVoice(
        self: User,
        compressed: []const u8,
        buf: []u8,
        desired_sample_rate: u32,
    ) errors.SteamError!VoiceDataResult {
        const func = self.backend.vtable.SteamAPI_ISteamUser_DecompressVoice orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        var written: u32 = 0;
        const compressed_ptr: ?*const anyopaque = if (compressed.len > 0) @ptrCast(compressed.ptr) else null;
        const res = func(
            self.raw,
            compressed_ptr,
            try errors.usizeToU32(compressed.len),
            @ptrCast(buf.ptr),
            try errors.usizeToU32(buf.len),
            &written,
            desired_sample_rate,
        );
        if (written > buf.len) return error.BufferTooSmall;
        return .{
            .result = res,
            .bytes = buf[0..written],
        };
    }

    pub fn getVoiceOptimalSampleRate(self: User) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUser_GetVoiceOptimalSampleRate orelse return 0;
        return func(self.raw);
    }

    pub fn requestStoreAuthUrl(
        self: User,
        redirect_url: [:0]const u8,
    ) errors.SteamError!handles.ApiCall(raw.StoreAuthURLResponse_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUser_RequestStoreAuthURL orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.StoreAuthURLResponse_t).fromInt(func(self.raw, redirect_url.ptr));
        if (!call.isValid()) return error.Fail;
        return call;
    }
};
