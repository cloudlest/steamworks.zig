const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");
const user_mod = @import("User.zig");

pub const Backend = backend_mod.Backend;
pub const AuthTicketResult = user_mod.AuthTicketResult;

pub const OutgoingPacket = struct {
    data: []u8,
    ip: u32,
    port: u16,
};

pub const GameServerApi = struct {
    raw: *raw.ISteamGameServer,
    backend: *const Backend,

    pub fn setProduct(self: GameServerApi, product: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetProduct orelse return;
        func(self.raw, product.ptr);
    }

    pub fn setGameDescription(self: GameServerApi, description: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetGameDescription orelse return;
        func(self.raw, description.ptr);
    }

    pub fn setModDir(self: GameServerApi, mod_dir: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetModDir orelse return;
        func(self.raw, mod_dir.ptr);
    }

    pub fn setDedicatedServer(self: GameServerApi, dedicated: bool) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetDedicatedServer orelse return;
        func(self.raw, dedicated);
    }

    pub fn logOn(self: GameServerApi, token: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_LogOn orelse return;
        func(self.raw, token.ptr);
    }

    pub fn logOnAnonymous(self: GameServerApi) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_LogOnAnonymous orelse return;
        func(self.raw);
    }

    pub fn logOff(self: GameServerApi) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_LogOff orelse return;
        func(self.raw);
    }

    pub fn isLoggedOn(self: GameServerApi) bool {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_BLoggedOn orelse return false;
        return func(self.raw);
    }

    pub fn isSecure(self: GameServerApi) bool {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_BSecure orelse return false;
        return func(self.raw);
    }

    pub fn getSteamId(self: GameServerApi) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_GetSteamID orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw));
    }

    pub fn wasRestartRequested(self: GameServerApi) bool {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_WasRestartRequested orelse return false;
        return func(self.raw);
    }

    pub fn setMaxPlayerCount(self: GameServerApi, max_players: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetMaxPlayerCount orelse return;
        func(self.raw, @intCast(max_players));
    }

    pub fn setBotPlayerCount(self: GameServerApi, bot_players: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetBotPlayerCount orelse return;
        func(self.raw, @intCast(bot_players));
    }

    pub fn setServerName(self: GameServerApi, server_name: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetServerName orelse return;
        func(self.raw, server_name.ptr);
    }

    pub fn setMapName(self: GameServerApi, map_name: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetMapName orelse return;
        func(self.raw, map_name.ptr);
    }

    pub fn setPasswordProtected(self: GameServerApi, password_protected: bool) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetPasswordProtected orelse return;
        func(self.raw, password_protected);
    }

    pub fn setSpectatorPort(self: GameServerApi, port: u16) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetSpectatorPort orelse return;
        func(self.raw, port);
    }

    pub fn setSpectatorServerName(self: GameServerApi, name: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetSpectatorServerName orelse return;
        func(self.raw, name.ptr);
    }

    pub fn clearAllKeyValues(self: GameServerApi) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_ClearAllKeyValues orelse return;
        func(self.raw);
    }

    pub fn setKeyValue(self: GameServerApi, key: [:0]const u8, value: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetKeyValue orelse return;
        func(self.raw, key.ptr, value.ptr);
    }

    pub fn setGameTags(self: GameServerApi, tags: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetGameTags orelse return;
        func(self.raw, tags.ptr);
    }

    pub fn setGameData(self: GameServerApi, game_data: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetGameData orelse return;
        func(self.raw, game_data.ptr);
    }

    pub fn setRegion(self: GameServerApi, region: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetRegion orelse return;
        func(self.raw, region.ptr);
    }

    pub fn setAdvertiseServerActive(self: GameServerApi, active: bool) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_SetAdvertiseServerActive orelse return;
        func(self.raw, active);
    }

    pub fn getAuthSessionTicket(
        self: GameServerApi,
        buf: []u8,
        remote_identity: ?*const raw.SteamNetworkingIdentity,
    ) errors.SteamError!AuthTicketResult {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_GetAuthSessionTicket orelse return error.NotAvailable;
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
        if (written > buf.len) return error.BufferTooSmall;
        return .{
            .handle = handle,
            .bytes = buf[0..written],
        };
    }

    pub fn beginAuthSession(
        self: GameServerApi,
        ticket: []const u8,
        steam_id: handles.SteamId,
    ) errors.SteamError!raw.EBeginAuthSessionResult {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_BeginAuthSession orelse return error.NotAvailable;
        const ptr: ?*const anyopaque = if (ticket.len > 0) @ptrCast(ticket.ptr) else null;
        return func(self.raw, ptr, try errors.usizeToCInt(ticket.len), steam_id.toInt());
    }

    pub fn endAuthSession(self: GameServerApi, steam_id: handles.SteamId) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_EndAuthSession orelse return;
        func(self.raw, steam_id.toInt());
    }

    pub fn cancelAuthTicket(self: GameServerApi, ticket: handles.AuthTicket) void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_CancelAuthTicket orelse return;
        func(self.raw, ticket.toInt());
    }

    pub fn userHasLicenseForApp(
        self: GameServerApi,
        steam_id: handles.SteamId,
        app_id: handles.AppId,
    ) errors.SteamError!raw.EUserHasLicenseForAppResult {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_UserHasLicenseForApp orelse return error.NotAvailable;
        return func(self.raw, steam_id.toInt(), app_id.toInt());
    }

    pub fn requestUserGroupStatus(
        self: GameServerApi,
        user_id: handles.SteamId,
        group_id: handles.SteamId,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_RequestUserGroupStatus orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), group_id.toInt())) return error.Fail;
    }

    pub fn getPublicIp(self: GameServerApi) errors.SteamError!raw.SteamIPAddress_t {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_GetPublicIP orelse return error.NotAvailable;
        return func(self.raw);
    }

    pub fn handleIncomingPacket(
        self: GameServerApi,
        data: []const u8,
        src_ip: u32,
        src_port: u16,
    ) bool {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_HandleIncomingPacket orelse return false;
        const ptr: ?*const anyopaque = if (data.len > 0) @ptrCast(data.ptr) else null;
        const data_len = std.math.cast(c_int, data.len) orelse return false;
        return func(self.raw, ptr, data_len, src_ip, src_port);
    }

    pub fn getNextOutgoingPacket(self: GameServerApi, out_buf: []u8) errors.SteamError!?OutgoingPacket {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_GetNextOutgoingPacket orelse return error.NotAvailable;
        if (out_buf.len == 0) return error.BufferTooSmall;
        var ip: u32 = 0;
        var port: u16 = 0;
        const written = func(self.raw, @ptrCast(out_buf.ptr), try errors.usizeToCInt(out_buf.len), &ip, &port);
        if (written <= 0) return null;
        const n: usize = @intCast(written);
        if (n > out_buf.len) return error.TruncatedPayload;
        return .{
            .data = out_buf[0..n],
            .ip = ip,
            .port = port,
        };
    }

    pub fn getServerReputation(self: GameServerApi) errors.SteamError!handles.ApiCall(raw.GSReputation_t) {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_GetServerReputation orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GSReputation_t).fromInt(func(self.raw));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn associateWithClan(self: GameServerApi, clan_id: handles.SteamId) errors.SteamError!handles.ApiCall(raw.AssociateWithClanResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_AssociateWithClan orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.AssociateWithClanResult_t).fromInt(func(self.raw, clan_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn computeNewPlayerCompatibility(self: GameServerApi, new_player: handles.SteamId) errors.SteamError!handles.ApiCall(raw.ComputeNewPlayerCompatibilityResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_ComputeNewPlayerCompatibility orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.ComputeNewPlayerCompatibilityResult_t).fromInt(func(self.raw, new_player.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn createUnauthenticatedUserConnection(self: GameServerApi) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_CreateUnauthenticatedUserConnection orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw));
    }

    pub fn updateUserData(self: GameServerApi, user_id: handles.SteamId, player_name: [:0]const u8, score: u32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServer_BUpdateUserData orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), player_name.ptr, score)) return error.Fail;
    }
};
