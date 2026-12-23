const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const LobbyDataEntry = struct {
    key: []u8,
    value: []u8,
};

pub const LobbyChatEntry = struct {
    sender: handles.SteamId,
    data: []u8,
    chat_entry_type: raw.EChatEntryType,
};

pub const LobbyGameServer = struct {
    ip: u32,
    port: u16,
    steam_id: handles.SteamId,
};

pub const LobbyMemberIterator = struct {
    matchmaking: Matchmaking,
    lobby_id: handles.LobbyId,
    index: usize,
    total: usize,

    pub fn next(self: *LobbyMemberIterator) ?handles.SteamId {
        if (self.index >= self.total) return null;

        const func = self.matchmaking.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex orelse return null;
        const member_id = func(self.matchmaking.raw, self.lobby_id.toInt(), @intCast(self.index));
        self.index += 1;

        return handles.SteamId.fromInt(member_id);
    }

    pub fn len(self: LobbyMemberIterator) usize {
        return self.total;
    }

    pub fn reset(self: *LobbyMemberIterator) void {
        self.index = 0;
    }
};

pub const Matchmaking = struct {
    raw: *raw.ISteamMatchmaking,
    backend: *const Backend,

    pub fn requestLobbyList(self: Matchmaking) errors.SteamError!handles.ApiCall(raw.LobbyMatchList_t) {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_RequestLobbyList orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LobbyMatchList_t).fromInt(func(self.raw));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn addRequestLobbyListStringFilter(
        self: Matchmaking,
        key: [:0]const u8,
        value: [:0]const u8,
        comparison: raw.ELobbyComparison,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter orelse return;
        func(self.raw, key.ptr, value.ptr, comparison);
    }

    pub fn addRequestLobbyListNumericalFilter(
        self: Matchmaking,
        key: [:0]const u8,
        value: i32,
        comparison: raw.ELobbyComparison,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListNumericalFilter orelse return;
        func(self.raw, key.ptr, @intCast(value), comparison);
    }

    pub fn addRequestLobbyListNearValueFilter(self: Matchmaking, key: [:0]const u8, value: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListNearValueFilter orelse return;
        func(self.raw, key.ptr, @intCast(value));
    }

    pub fn addRequestLobbyListFilterSlotsAvailable(self: Matchmaking, slots_available: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListFilterSlotsAvailable orelse return;
        func(self.raw, @intCast(slots_available));
    }

    pub fn addRequestLobbyListDistanceFilter(self: Matchmaking, distance_filter: raw.ELobbyDistanceFilter) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListDistanceFilter orelse return;
        func(self.raw, distance_filter);
    }

    pub fn addRequestLobbyListResultCountFilter(self: Matchmaking, max_results: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListResultCountFilter orelse return;
        func(self.raw, @intCast(max_results));
    }

    pub fn addRequestLobbyListCompatibleMembersFilter(self: Matchmaking, lobby_id: handles.LobbyId) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_AddRequestLobbyListCompatibleMembersFilter orelse return;
        func(self.raw, lobby_id.toInt());
    }

    pub fn getLobbyByIndex(self: Matchmaking, index: usize) handles.LobbyId {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyByIndex orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.LobbyId.fromInt(func(self.raw, index_i32));
    }

    pub fn createLobby(
        self: Matchmaking,
        lobby_type: raw.ELobbyType,
        max_members: u32,
    ) errors.SteamError!handles.ApiCall(raw.LobbyCreated_t) {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_CreateLobby orelse return error.NotAvailable;
        const max_members_i32 = try errors.u32ToCInt(max_members);
        const call = handles.ApiCall(raw.LobbyCreated_t).fromInt(
            func(self.raw, lobby_type, max_members_i32),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn joinLobby(self: Matchmaking, lobby_id: handles.LobbyId) errors.SteamError!handles.ApiCall(raw.LobbyEnter_t) {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_JoinLobby orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LobbyEnter_t).fromInt(func(self.raw, lobby_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn leaveLobby(self: Matchmaking, lobby_id: handles.LobbyId) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_LeaveLobby orelse return;
        func(self.raw, lobby_id.toInt());
    }

    pub fn inviteUserToLobby(self: Matchmaking, lobby_id: handles.LobbyId, invitee: handles.SteamId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_InviteUserToLobby orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), invitee.toInt())) return error.Fail;
    }

    pub fn getNumLobbyMembers(self: Matchmaking, lobby_id: handles.LobbyId) usize {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetNumLobbyMembers orelse return 0;
        const count = func(self.raw, lobby_id.toInt());
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn getLobbyMemberByIndex(self: Matchmaking, lobby_id: handles.LobbyId, index: usize) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, lobby_id.toInt(), index_i32));
    }

    pub fn lobbyMembers(self: Matchmaking, lobby_id: handles.LobbyId) LobbyMemberIterator {
        return .{
            .matchmaking = self,
            .lobby_id = lobby_id,
            .index = 0,
            .total = self.getNumLobbyMembers(lobby_id),
        };
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getLobbyData(self: Matchmaking, lobby_id: handles.LobbyId, key: [:0]const u8) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyData orelse return "";
        const ptr = func(self.raw, lobby_id.toInt(), key.ptr) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn setLobbyData(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        key: [:0]const u8,
        value: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyData orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), key.ptr, value.ptr)) return error.Fail;
    }

    pub fn getLobbyDataCount(self: Matchmaking, lobby_id: handles.LobbyId) usize {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyDataCount orelse return 0;
        const count = func(self.raw, lobby_id.toInt());
        if (count <= 0) return 0;
        return @intCast(count);
    }

    /// Writes the lobby metadata key and value at index into caller-owned key_buf and value_buf.
    pub fn getLobbyDataByIndex(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        index: usize,
        key_buf: []u8,
        value_buf: []u8,
    ) errors.SteamError!LobbyDataEntry {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyDataByIndex orelse return error.NotAvailable;
        if (key_buf.len == 0 or value_buf.len == 0) return error.BufferTooSmall;
        const index_i32 = try errors.usizeToCInt(index);
        if (!func(
            self.raw,
            lobby_id.toInt(),
            index_i32,
            @ptrCast(key_buf.ptr),
            try errors.usizeToCInt(key_buf.len),
            @ptrCast(value_buf.ptr),
            try errors.usizeToCInt(value_buf.len),
        )) return error.Fail;
        return .{
            .key = std.mem.sliceTo(key_buf, 0),
            .value = std.mem.sliceTo(value_buf, 0),
        };
    }

    pub fn deleteLobbyData(self: Matchmaking, lobby_id: handles.LobbyId, key: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_DeleteLobbyData orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), key.ptr)) return error.Fail;
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getLobbyMemberData(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        user_id: handles.SteamId,
        key: [:0]const u8,
    ) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyMemberData orelse return "";
        const ptr = func(self.raw, lobby_id.toInt(), user_id.toInt(), key.ptr) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn setLobbyMemberData(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        key: [:0]const u8,
        value: [:0]const u8,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyMemberData orelse return;
        func(self.raw, lobby_id.toInt(), key.ptr, value.ptr);
    }

    pub fn sendLobbyChatMsg(self: Matchmaking, lobby_id: handles.LobbyId, msg: []const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SendLobbyChatMsg orelse return error.NotAvailable;
        const msg_ptr: ?*const anyopaque = if (msg.len > 0) @ptrCast(msg.ptr) else null;
        if (!func(self.raw, lobby_id.toInt(), msg_ptr, try errors.usizeToCInt(msg.len))) return error.Fail;
    }

    /// Reads a lobby chat message into caller-owned buf and returns the sender, raw byte slice (binary-safe, not NUL-trimmed), and entry type.
    pub fn getLobbyChatEntry(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        chat_id: u32,
        buf: []u8,
    ) errors.SteamError!LobbyChatEntry {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyChatEntry orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        var sender_raw: raw.CSteamID = 0;
        var entry_type: raw.EChatEntryType = .k_EChatEntryTypeInvalid;
        const written = func(
            self.raw,
            lobby_id.toInt(),
            @bitCast(chat_id),
            &sender_raw,
            @ptrCast(buf.ptr),
            try errors.usizeToCInt(buf.len),
            &entry_type,
        );
        if (written <= 0) return error.Fail;
        const n: usize = @intCast(written);
        if (n > buf.len) return error.TruncatedPayload;
        return .{
            .sender = handles.SteamId.fromInt(sender_raw),
            .data = buf[0..n],
            .chat_entry_type = entry_type,
        };
    }

    pub fn requestLobbyData(self: Matchmaking, lobby_id: handles.LobbyId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_RequestLobbyData orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt())) return error.Fail;
    }

    pub fn setLobbyGameServer(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        server_ip: u32,
        server_port: u16,
        server_id: handles.SteamId,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyGameServer orelse return;
        func(self.raw, lobby_id.toInt(), server_ip, server_port, server_id.toInt());
    }

    pub fn getLobbyGameServer(self: Matchmaking, lobby_id: handles.LobbyId) ?LobbyGameServer {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyGameServer orelse return null;
        var ip: u32 = 0;
        var port: u16 = 0;
        var server_id: raw.CSteamID = 0;
        if (!func(self.raw, lobby_id.toInt(), &ip, &port, &server_id)) return null;
        return .{
            .ip = ip,
            .port = port,
            .steam_id = handles.SteamId.fromInt(server_id),
        };
    }

    pub fn setLobbyMemberLimit(self: Matchmaking, lobby_id: handles.LobbyId, max_members: u32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyMemberLimit orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), try errors.u32ToCInt(max_members))) return error.Fail;
    }

    pub fn getLobbyMemberLimit(self: Matchmaking, lobby_id: handles.LobbyId) usize {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyMemberLimit orelse return 0;
        const limit = func(self.raw, lobby_id.toInt());
        if (limit <= 0) return 0;
        return @intCast(limit);
    }

    pub fn setLobbyType(self: Matchmaking, lobby_id: handles.LobbyId, lobby_type: raw.ELobbyType) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyType orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), lobby_type)) return error.Fail;
    }

    pub fn setLobbyJoinable(self: Matchmaking, lobby_id: handles.LobbyId, joinable: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyJoinable orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), joinable)) return error.Fail;
    }

    pub fn getLobbyOwner(self: Matchmaking, lobby_id: handles.LobbyId) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyOwner orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, lobby_id.toInt()));
    }

    pub fn setLobbyOwner(self: Matchmaking, lobby_id: handles.LobbyId, new_owner: handles.SteamId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLobbyOwner orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), new_owner.toInt())) return error.Fail;
    }

    pub fn setLinkedLobby(
        self: Matchmaking,
        lobby_id: handles.LobbyId,
        dependent_lobby_id: handles.LobbyId,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_SetLinkedLobby orelse return error.NotAvailable;
        if (!func(self.raw, lobby_id.toInt(), dependent_lobby_id.toInt())) return error.Fail;
    }
};
