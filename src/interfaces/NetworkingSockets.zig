const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const NetworkingSockets = struct {
    raw: *raw.ISteamNetworkingSockets,
    backend: *const Backend,

    pub fn createListenSocketIp(
        self: NetworkingSockets,
        local_address: *const raw.SteamNetworkingIPAddr,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.ListenSocket {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreateListenSocketIP orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) &options[0] else null;

        const handle = handles.ListenSocket.fromInt(func(
            self.raw,
            local_address,
            @intCast(options.len),
            opt_ptr,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn connectByIpAddress(
        self: NetworkingSockets,
        address: *const raw.SteamNetworkingIPAddr,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.NetConnection {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ConnectByIPAddress orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) &options[0] else null;

        const handle = handles.NetConnection.fromInt(func(
            self.raw,
            address,
            @intCast(options.len),
            opt_ptr,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn acceptConnection(self: NetworkingSockets, conn: handles.NetConnection) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_AcceptConnection orelse return error.NotAvailable;
        try errors.resultToError(func(self.raw, conn.toInt()));
    }

    pub fn closeConnection(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        reason: i32,
        debug_msg: ?[:0]const u8,
        enable_linger: bool,
    ) bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CloseConnection orelse return false;
        const debug_ptr: ?[*:0]const u8 = if (debug_msg) |msg| msg.ptr else null;
        return func(self.raw, conn.toInt(), @intCast(reason), debug_ptr, enable_linger);
    }

    pub fn closeListenSocket(self: NetworkingSockets, socket: handles.ListenSocket) bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CloseListenSocket orelse return false;
        return func(self.raw, socket.toInt());
    }

    pub fn sendMessageToConnection(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        payload: []const u8,
        send_flags: i32,
    ) errors.SteamError!i64 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_SendMessageToConnection orelse return error.NotAvailable;

        var message_number: i64 = 0;
        const res = func(
            self.raw,
            conn.toInt(),
            @ptrCast(payload.ptr),
            @intCast(payload.len),
            @intCast(send_flags),
            &message_number,
        );
        try errors.resultToError(res);

        return message_number;
    }

    pub fn getConnectionInfo(
        self: NetworkingSockets,
        conn: handles.NetConnection,
    ) ?raw.SteamNetConnectionInfo_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetConnectionInfo orelse return null;

        var info: raw.SteamNetConnectionInfo_t = undefined;
        if (!func(self.raw, conn.toInt(), &info)) return null;
        return info;
    }
};
