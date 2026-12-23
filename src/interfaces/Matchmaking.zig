const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const LobbyMemberIterator = struct {
    matchmaking: Matchmaking,
    lobby_id: handles.LobbyId,
    index: usize,
    total: usize,

    pub fn next(self: *LobbyMemberIterator) ?handles.SteamId {
        if (self.index >= self.total) return null;

        const func = self.matchmaking.backend.vtable.SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex orelse return null;
        const member = func(self.matchmaking.raw, self.lobby_id.toInt(), @intCast(self.index));
        self.index += 1;

        return handles.SteamId.fromInt(member);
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

    pub fn createLobby(
        self: Matchmaking,
        lobby_type: raw.ELobbyType,
        max_members: i32,
    ) handles.ApiCall(raw.LobbyCreated_t) {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_CreateLobby orelse return .invalid;
        return handles.ApiCall(raw.LobbyCreated_t).fromInt(func(self.raw, lobby_type, @intCast(max_members)));
    }

    pub fn joinLobby(self: Matchmaking, lobby_id: handles.LobbyId) handles.ApiCall(raw.LobbyEnter_t) {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_JoinLobby orelse return .invalid;
        return handles.ApiCall(raw.LobbyEnter_t).fromInt(func(self.raw, lobby_id.toInt()));
    }

    pub fn leaveLobby(self: Matchmaking, lobby_id: handles.LobbyId) void {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_LeaveLobby orelse return;
        func(self.raw, lobby_id.toInt());
    }

    pub fn getNumLobbyMembers(self: Matchmaking, lobby_id: handles.LobbyId) usize {
        const func = self.backend.vtable.SteamAPI_ISteamMatchmaking_GetNumLobbyMembers orelse return 0;
        const count = func(self.raw, lobby_id.toInt());
        if (count <= 0) return 0;
        return @intCast(count);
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
        if (!func(self.raw, lobby_id.toInt(), key.ptr, value.ptr)) {
            return error.Fail;
        }
    }
};
