const std = @import("std");
const raw = @import("raw");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");
const sockets = @import("NetworkingSockets.zig");

pub const Backend = backend_mod.Backend;
pub const NetMessage = sockets.NetMessage;
pub const SendFlags = sockets.SendFlags;

pub const SessionConnectionInfo = struct {
    state: raw.ESteamNetworkingConnectionState,
    info: raw.SteamNetConnectionInfo_t,
    quick_status: raw.SteamNetConnectionRealTimeStatus_t,
};

pub const NetworkingMessages = struct {
    raw: *raw.ISteamNetworkingMessages,
    backend: *const Backend,

    pub fn sendMessageToUser(
        self: NetworkingMessages,
        identity_remote: *const raw.SteamNetworkingIdentity,
        payload: []const u8,
        send_flags: i32,
        remote_channel: i32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_SendMessageToUser orelse return error.NotAvailable;
        const data_ptr: ?*const anyopaque = if (payload.len > 0) @ptrCast(payload.ptr) else null;
        try errors.resultToError(func(
            self.raw,
            identity_remote,
            data_ptr,
            try errors.usizeToU32(payload.len),
            @intCast(send_flags),
            @intCast(remote_channel),
        ));
    }

    /// Receives up to out_messages.len queued messages on local_channel and returns the populated slice.
    /// Caller must release each received message when finished.
    pub fn receiveMessagesOnChannel(
        self: NetworkingMessages,
        local_channel: i32,
        out_messages: []?*raw.SteamNetworkingMessage_t,
    ) errors.SteamError![]?*raw.SteamNetworkingMessage_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel orelse return error.NotAvailable;
        const messages_ptr: ?[*]?*raw.SteamNetworkingMessage_t = if (out_messages.len > 0) @ptrCast(out_messages.ptr) else null;
        const count = func(self.raw, local_channel, messages_ptr, try errors.usizeToCInt(out_messages.len));
        if (count < 0) return error.Fail;
        const n: usize = @intCast(count);
        if (n > out_messages.len) return error.TruncatedPayload;
        return out_messages[0..n];
    }

    /// Accepts a pending session request. Returns false if no session is pending or active.
    pub fn acceptSessionWithUser(
        self: NetworkingMessages,
        identity_remote: *const raw.SteamNetworkingIdentity,
    ) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser orelse return error.NotAvailable;
        return func(self.raw, identity_remote);
    }

    /// Closes an active session with identity_remote. Returns false if no session was open.
    pub fn closeSessionWithUser(
        self: NetworkingMessages,
        identity_remote: *const raw.SteamNetworkingIdentity,
    ) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_CloseSessionWithUser orelse return error.NotAvailable;
        return func(self.raw, identity_remote);
    }

    /// Closes a single channel with identity_remote. Returns false if the channel was not open.
    pub fn closeChannelWithUser(
        self: NetworkingMessages,
        identity_remote: *const raw.SteamNetworkingIdentity,
        local_channel: i32,
    ) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_CloseChannelWithUser orelse return error.NotAvailable;
        return func(self.raw, identity_remote, @intCast(local_channel));
    }

    pub fn getSessionConnectionInfo(
        self: NetworkingMessages,
        identity_remote: *const raw.SteamNetworkingIdentity,
    ) errors.SteamError!SessionConnectionInfo {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingMessages_GetSessionConnectionInfo orelse return error.NotAvailable;
        var info: raw.SteamNetConnectionInfo_t = std.mem.zeroes(raw.SteamNetConnectionInfo_t);
        var quick_status: raw.SteamNetConnectionRealTimeStatus_t = std.mem.zeroes(raw.SteamNetConnectionRealTimeStatus_t);
        const state = func(self.raw, identity_remote, &info, &quick_status);
        return .{
            .state = state,
            .info = info,
            .quick_status = quick_status,
        };
    }

    pub fn releaseMessage(self: NetworkingMessages, msg: *raw.SteamNetworkingMessage_t) void {
        NetMessage.wrap(msg).release(self.backend);
    }
};
