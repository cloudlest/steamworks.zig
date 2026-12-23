const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const FriendMessage = struct {
    text: []u8,
    chat_entry_type: raw.EChatEntryType,
};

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

pub const CoplayFriendIterator = struct {
    friends: Friends,
    index: usize,
    total: usize,

    pub fn next(self: *CoplayFriendIterator) ?handles.SteamId {
        if (self.index >= self.total) return null;

        const func = self.friends.backend.vtable.SteamAPI_ISteamFriends_GetCoplayFriend orelse return null;
        const id = func(self.friends.raw, @intCast(self.index));
        self.index += 1;

        return handles.SteamId.fromInt(id);
    }

    pub fn len(self: CoplayFriendIterator) usize {
        return self.total;
    }

    pub fn reset(self: *CoplayFriendIterator) void {
        self.index = 0;
    }
};

pub const ClanIterator = struct {
    friends: Friends,
    index: usize,
    total: usize,

    pub fn next(self: *ClanIterator) ?handles.SteamId {
        if (self.index >= self.total) return null;

        const func = self.friends.backend.vtable.SteamAPI_ISteamFriends_GetClanByIndex orelse return null;
        const id = func(self.friends.raw, @intCast(self.index));
        self.index += 1;

        return handles.SteamId.fromInt(id);
    }

    pub fn len(self: ClanIterator) usize {
        return self.total;
    }

    pub fn reset(self: *ClanIterator) void {
        self.index = 0;
    }
};

pub const RichPresenceKeyIterator = struct {
    friends: Friends,
    friend_id: handles.SteamId,
    index: usize,
    total: usize,

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn next(self: *RichPresenceKeyIterator) ?[]const u8 {
        if (self.index >= self.total) return null;

        const func = self.friends.backend.vtable.SteamAPI_ISteamFriends_GetFriendRichPresenceKeyByIndex orelse return null;
        const ptr = func(self.friends.raw, self.friend_id.toInt(), @intCast(self.index));
        self.index += 1;
        if (ptr) |p| return std.mem.span(p);
        return "";
    }

    pub fn len(self: RichPresenceKeyIterator) usize {
        return self.total;
    }

    pub fn reset(self: *RichPresenceKeyIterator) void {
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

    pub fn getFriendByIndex(self: Friends, index: usize, flags: raw.EFriendFlags) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendByIndex orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, index_i32, @backingInt(flags)));
    }

    pub fn friends(self: Friends, flags: raw.EFriendFlags) FriendIterator {
        return .{
            .friends = self,
            .flags = flags,
            .index = 0,
            .total = self.getFriendCount(flags),
        };
    }

    pub fn getFriendRelationship(self: Friends, friend_id: handles.SteamId) raw.EFriendRelationship {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendRelationship orelse return .k_EFriendRelationshipNone;
        return func(self.raw, friend_id.toInt());
    }

    pub fn getFriendPersonaState(self: Friends, friend_id: handles.SteamId) raw.EPersonaState {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendPersonaState orelse return .k_EPersonaStateOffline;
        return func(self.raw, friend_id.toInt());
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFriendPersonaName(self: Friends, friend_id: handles.SteamId) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendPersonaName orelse return "";
        const ptr = func(self.raw, friend_id.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFriendPersonaNameHistory(self: Friends, friend_id: handles.SteamId, index: usize) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendPersonaNameHistory orelse return "";
        const index_i32 = std.math.cast(c_int, index) orelse return "";
        const ptr = func(self.raw, friend_id.toInt(), index_i32) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getFriendSteamLevel(self: Friends, friend_id: handles.SteamId) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendSteamLevel orelse return 0;
        return @intCast(func(self.raw, friend_id.toInt()));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getPlayerNickname(self: Friends, player_id: handles.SteamId) ?[]const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetPlayerNickname orelse return null;
        const ptr = func(self.raw, player_id.toInt()) orelse return null;
        return std.mem.span(ptr);
    }

    pub fn hasFriend(self: Friends, friend_id: handles.SteamId, flags: raw.EFriendFlags) bool {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_HasFriend orelse return false;
        return func(self.raw, friend_id.toInt(), @backingInt(flags));
    }

    pub fn getFriendGamePlayed(self: Friends, friend_id: handles.SteamId) ?raw.FriendGameInfo_t {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendGamePlayed orelse return null;
        var info: raw.FriendGameInfo_t = std.mem.zeroes(raw.FriendGameInfo_t);
        if (!func(self.raw, friend_id.toInt(), &info)) return null;
        return info;
    }

    pub fn getSmallFriendAvatar(self: Friends, friend_id: handles.SteamId) handles.ImageHandle {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetSmallFriendAvatar orelse return .invalid;
        return handles.ImageHandle.fromInt(@intCast(func(self.raw, friend_id.toInt())));
    }

    pub fn getMediumFriendAvatar(self: Friends, friend_id: handles.SteamId) handles.ImageHandle {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetMediumFriendAvatar orelse return .invalid;
        return handles.ImageHandle.fromInt(@intCast(func(self.raw, friend_id.toInt())));
    }

    pub fn getLargeFriendAvatar(self: Friends, friend_id: handles.SteamId) handles.ImageHandle {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetLargeFriendAvatar orelse return .invalid;
        return handles.ImageHandle.fromInt(@intCast(func(self.raw, friend_id.toInt())));
    }

    pub fn requestUserInformation(self: Friends, user_id: handles.SteamId, require_name_only: bool) bool {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_RequestUserInformation orelse return false;
        return func(self.raw, user_id.toInt(), require_name_only);
    }

    pub fn activateGameOverlay(self: Friends, dialog: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlay orelse return;
        func(self.raw, dialog.ptr);
    }

    pub fn activateGameOverlayToUser(self: Friends, dialog: [:0]const u8, steam_id: handles.SteamId) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlayToUser orelse return;
        func(self.raw, dialog.ptr, steam_id.toInt());
    }

    pub fn activateGameOverlayToWebPage(
        self: Friends,
        url: [:0]const u8,
        mode: raw.EActivateGameOverlayToWebPageMode,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlayToWebPage orelse return;
        func(self.raw, url.ptr, mode);
    }

    pub fn activateGameOverlayToStore(
        self: Friends,
        app_id: handles.AppId,
        flag: raw.EOverlayToStoreFlag,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlayToStore orelse return;
        func(self.raw, app_id.toInt(), flag);
    }

    pub fn activateGameOverlayInviteDialog(self: Friends, lobby_id: handles.LobbyId) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlayInviteDialog orelse return;
        func(self.raw, lobby_id.toInt());
    }

    pub fn activateGameOverlayInviteDialogConnectString(self: Friends, connect_string: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ActivateGameOverlayInviteDialogConnectString orelse return;
        func(self.raw, connect_string.ptr);
    }

    pub fn setPlayedWith(self: Friends, user_id: handles.SteamId) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_SetPlayedWith orelse return;
        func(self.raw, user_id.toInt());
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

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFriendRichPresence(self: Friends, friend_id: handles.SteamId, key: [:0]const u8) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendRichPresence orelse return "";
        const ptr = func(self.raw, friend_id.toInt(), key.ptr) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getFriendRichPresenceKeyCount(self: Friends, friend_id: handles.SteamId) usize {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendRichPresenceKeyCount orelse return 0;
        const count = func(self.raw, friend_id.toInt());
        if (count <= 0) return 0;
        return @intCast(count);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFriendRichPresenceKeyByIndex(self: Friends, friend_id: handles.SteamId, index: usize) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendRichPresenceKeyByIndex orelse return "";
        const index_i32 = std.math.cast(c_int, index) orelse return "";
        const ptr = func(self.raw, friend_id.toInt(), index_i32) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn friendRichPresenceKeys(self: Friends, friend_id: handles.SteamId) RichPresenceKeyIterator {
        return .{
            .friends = self,
            .friend_id = friend_id,
            .index = 0,
            .total = self.getFriendRichPresenceKeyCount(friend_id),
        };
    }

    pub fn requestFriendRichPresence(self: Friends, friend_id: handles.SteamId) void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_RequestFriendRichPresence orelse return;
        func(self.raw, friend_id.toInt());
    }

    pub fn inviteUserToGame(self: Friends, friend_id: handles.SteamId, connect_string: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_InviteUserToGame orelse return error.NotAvailable;
        if (!func(self.raw, friend_id.toInt(), connect_string.ptr)) return error.Fail;
    }

    pub fn getCoplayFriendCount(self: Friends) usize {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetCoplayFriendCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn getCoplayFriend(self: Friends, index: usize) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetCoplayFriend orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, index_i32));
    }

    pub fn coplayFriends(self: Friends) CoplayFriendIterator {
        return .{
            .friends = self,
            .index = 0,
            .total = self.getCoplayFriendCount(),
        };
    }

    pub fn getFriendCoplayTime(self: Friends, friend_id: handles.SteamId) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendCoplayTime orelse return 0;
        return @intCast(func(self.raw, friend_id.toInt()));
    }

    pub fn getFriendCoplayGame(self: Friends, friend_id: handles.SteamId) handles.AppId {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendCoplayGame orelse return .invalid;
        return handles.AppId.fromInt(func(self.raw, friend_id.toInt()));
    }

    pub fn getClanCount(self: Friends) usize {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetClanCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn getClanByIndex(self: Friends, index: usize) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetClanByIndex orelse return .invalid;
        const index_i32 = std.math.cast(c_int, index) orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw, index_i32));
    }

    pub fn clans(self: Friends) ClanIterator {
        return .{
            .friends = self,
            .index = 0,
            .total = self.getClanCount(),
        };
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getClanName(self: Friends, clan_id: handles.SteamId) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetClanName orelse return "";
        const ptr = func(self.raw, clan_id.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getClanTag(self: Friends, clan_id: handles.SteamId) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetClanTag orelse return "";
        const ptr = func(self.raw, clan_id.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn setListenForFriendsMessages(self: Friends, intercept_enabled: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_SetListenForFriendsMessages orelse return error.NotAvailable;
        if (!func(self.raw, intercept_enabled)) return error.Fail;
    }

    pub fn replyToFriendMessage(self: Friends, friend_id: handles.SteamId, msg: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_ReplyToFriendMessage orelse return error.NotAvailable;
        if (!func(self.raw, friend_id.toInt(), msg.ptr)) return error.Fail;
    }

    /// Reads a friend chat message into caller-owned buf and returns the populated slice plus entry type.
    pub fn getFriendMessage(
        self: Friends,
        friend_id: handles.SteamId,
        message_id: i32,
        buf: []u8,
    ) errors.SteamError!FriendMessage {
        const func = self.backend.vtable.SteamAPI_ISteamFriends_GetFriendMessage orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        var entry_type: raw.EChatEntryType = .k_EChatEntryTypeInvalid;
        const written = func(
            self.raw,
            friend_id.toInt(),
            @intCast(message_id),
            @ptrCast(buf.ptr),
            try errors.usizeToCInt(buf.len),
            &entry_type,
        );
        if (written <= 0) return error.Fail;
        const n: usize = @intCast(written);
        if (n > buf.len) return error.TruncatedPayload;
        const trimmed = std.mem.sliceTo(buf[0..n], 0);
        return .{
            .text = trimmed,
            .chat_entry_type = entry_type,
        };
    }
};
