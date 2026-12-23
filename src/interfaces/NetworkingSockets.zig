const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const AuthenticationStatus = struct {
    availability: raw.ESteamNetworkingAvailability,
    details: raw.SteamNetAuthenticationStatus_t,
};

pub const SocketPair = struct {
    conn1: handles.NetConnection,
    conn2: handles.NetConnection,
};

pub const NetworkingSockets = struct {
    raw: *raw.ISteamNetworkingSockets,
    backend: *const Backend,

    pub fn createListenSocketIp(
        self: NetworkingSockets,
        local_address: *const raw.SteamNetworkingIPAddr,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.ListenSocket {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreateListenSocketIP orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) @ptrCast(options.ptr) else null;
        const handle = handles.ListenSocket.fromInt(func(self.raw, local_address, @intCast(options.len), opt_ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn connectByIpAddress(
        self: NetworkingSockets,
        address: *const raw.SteamNetworkingIPAddr,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.NetConnection {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ConnectByIPAddress orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) @ptrCast(options.ptr) else null;
        const handle = handles.NetConnection.fromInt(func(self.raw, address, @intCast(options.len), opt_ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn createListenSocketP2p(
        self: NetworkingSockets,
        local_virtual_port: i32,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.ListenSocket {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreateListenSocketP2P orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) @ptrCast(options.ptr) else null;
        const handle = handles.ListenSocket.fromInt(func(self.raw, @intCast(local_virtual_port), @intCast(options.len), opt_ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn connectP2p(
        self: NetworkingSockets,
        remote_identity: *const raw.SteamNetworkingIdentity,
        remote_virtual_port: i32,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.NetConnection {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ConnectP2P orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) @ptrCast(options.ptr) else null;
        const handle = handles.NetConnection.fromInt(
            func(self.raw, remote_identity, @intCast(remote_virtual_port), @intCast(options.len), opt_ptr),
        );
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
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CloseConnection orelse return error.NotAvailable;
        const msg_ptr: ?[*:0]const u8 = if (debug_msg) |s| s.ptr else null;
        if (!func(self.raw, conn.toInt(), @intCast(reason), msg_ptr, enable_linger)) return error.Fail;
    }

    pub fn closeListenSocket(self: NetworkingSockets, socket: handles.ListenSocket) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CloseListenSocket orelse return error.NotAvailable;
        if (!func(self.raw, socket.toInt())) return error.Fail;
    }

    pub fn setConnectionUserData(self: NetworkingSockets, conn: handles.NetConnection, user_data: i64) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_SetConnectionUserData orelse return error.NotAvailable;
        if (!func(self.raw, conn.toInt(), user_data)) return error.Fail;
    }

    pub fn getConnectionUserData(self: NetworkingSockets, conn: handles.NetConnection) i64 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetConnectionUserData orelse return -1;
        return func(self.raw, conn.toInt());
    }

    pub fn setConnectionName(self: NetworkingSockets, conn: handles.NetConnection, name: [:0]const u8) void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_SetConnectionName orelse return;
        func(self.raw, conn.toInt(), name.ptr);
    }

    /// Writes the connection debug name into caller-owned buf and returns the populated slice.
    pub fn getConnectionName(self: NetworkingSockets, conn: handles.NetConnection, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetConnectionName orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        if (!func(self.raw, conn.toInt(), @ptrCast(buf.ptr), @intCast(buf.len))) return error.Fail;
        return std.mem.sliceTo(buf, 0);
    }

    pub fn sendMessageToConnection(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        payload: []const u8,
        send_flags: i32,
    ) errors.SteamError!i64 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_SendMessageToConnection orelse return error.NotAvailable;
        var msg_num: i64 = 0;
        const result = func(
            self.raw,
            conn.toInt(),
            @ptrCast(payload.ptr),
            @intCast(payload.len),
            @intCast(send_flags),
            &msg_num,
        );
        try errors.resultToError(result);
        return msg_num;
    }

    pub fn flushMessagesOnConnection(self: NetworkingSockets, conn: handles.NetConnection) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_FlushMessagesOnConnection orelse return error.NotAvailable;
        try errors.resultToError(func(self.raw, conn.toInt()));
    }

    /// Receives up to out_messages.len queued messages on conn and returns the populated slice.
    /// Caller must release each received message when finished.
    pub fn receiveMessagesOnConnection(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        out_messages: []?*raw.SteamNetworkingMessage_t,
    ) errors.SteamError![]?*raw.SteamNetworkingMessage_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ReceiveMessagesOnConnection orelse return error.NotAvailable;
        const count = func(self.raw, conn.toInt(), out_messages.ptr, @intCast(out_messages.len));
        if (count < 0) return error.Fail;
        const n: usize = @min(@as(usize, @intCast(count)), out_messages.len);
        return out_messages[0..n];
    }

    pub fn createPollGroup(self: NetworkingSockets) errors.SteamError!handles.PollGroup {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreatePollGroup orelse return error.NotAvailable;
        const group = handles.PollGroup.fromInt(func(self.raw));
        if (!group.isValid()) return error.Fail;
        return group;
    }

    pub fn destroyPollGroup(self: NetworkingSockets, poll_group: handles.PollGroup) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_DestroyPollGroup orelse return error.NotAvailable;
        if (!func(self.raw, poll_group.toInt())) return error.Fail;
    }

    pub fn setConnectionPollGroup(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        poll_group: handles.PollGroup,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_SetConnectionPollGroup orelse return error.NotAvailable;
        if (!func(self.raw, conn.toInt(), poll_group.toInt())) return error.Fail;
    }

    /// Receives up to out_messages.len queued messages across poll_group and returns the populated slice.
    /// Caller must release each received message when finished.
    pub fn receiveMessagesOnPollGroup(
        self: NetworkingSockets,
        poll_group: handles.PollGroup,
        out_messages: []?*raw.SteamNetworkingMessage_t,
    ) errors.SteamError![]?*raw.SteamNetworkingMessage_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ReceiveMessagesOnPollGroup orelse return error.NotAvailable;
        const count = func(self.raw, poll_group.toInt(), out_messages.ptr, @intCast(out_messages.len));
        if (count < 0) return error.Fail;
        const n: usize = @min(@as(usize, @intCast(count)), out_messages.len);
        return out_messages[0..n];
    }

    pub fn getConnectionInfo(
        self: NetworkingSockets,
        conn: handles.NetConnection,
    ) errors.SteamError!raw.SteamNetConnectionInfo_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetConnectionInfo orelse return error.NotAvailable;
        var info: raw.SteamNetConnectionInfo_t = std.mem.zeroes(raw.SteamNetConnectionInfo_t);
        if (!func(self.raw, conn.toInt(), &info)) return error.Fail;
        return info;
    }

    pub fn getConnectionRealTimeStatus(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        lanes: ?[]raw.SteamNetConnectionRealTimeLaneStatus_t,
    ) errors.SteamError!raw.SteamNetConnectionRealTimeStatus_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetConnectionRealTimeStatus orelse return error.NotAvailable;
        var status: raw.SteamNetConnectionRealTimeStatus_t = std.mem.zeroes(raw.SteamNetConnectionRealTimeStatus_t);
        const lanes_ptr: ?*raw.SteamNetConnectionRealTimeLaneStatus_t = if (lanes) |l| (if (l.len > 0) @ptrCast(l.ptr) else null) else null;
        const lanes_len: c_int = if (lanes) |l| @intCast(l.len) else 0;
        try errors.resultToError(func(self.raw, conn.toInt(), &status, lanes_len, lanes_ptr));
        return status;
    }

    pub fn getListenSocketAddress(
        self: NetworkingSockets,
        socket: handles.ListenSocket,
    ) errors.SteamError!raw.SteamNetworkingIPAddr {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetListenSocketAddress orelse return error.NotAvailable;
        var addr: raw.SteamNetworkingIPAddr = std.mem.zeroes(raw.SteamNetworkingIPAddr);
        if (!func(self.raw, socket.toInt(), &addr)) return error.Fail;
        return addr;
    }

    pub fn createSocketPair(
        self: NetworkingSockets,
        use_network_loopback: bool,
        identity1: ?*const raw.SteamNetworkingIdentity,
        identity2: ?*const raw.SteamNetworkingIdentity,
    ) errors.SteamError!SocketPair {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreateSocketPair orelse return error.NotAvailable;
        var c1: raw.HSteamNetConnection = 0;
        var c2: raw.HSteamNetConnection = 0;
        if (!func(self.raw, &c1, &c2, use_network_loopback, identity1, identity2)) return error.Fail;
        return .{
            .conn1 = handles.NetConnection.fromInt(c1),
            .conn2 = handles.NetConnection.fromInt(c2),
        };
    }

    pub fn configureConnectionLanes(
        self: NetworkingSockets,
        conn: handles.NetConnection,
        priorities: []const c_int,
        weights: []const u16,
    ) errors.SteamError!void {
        if (priorities.len != weights.len) return error.InvalidParam;
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_ConfigureConnectionLanes orelse return error.NotAvailable;
        const p_ptr: ?*const c_int = if (priorities.len > 0) @ptrCast(priorities.ptr) else null;
        const w_ptr: ?*const u16 = if (weights.len > 0) @ptrCast(weights.ptr) else null;
        try errors.resultToError(func(self.raw, conn.toInt(), @intCast(priorities.len), p_ptr, w_ptr));
    }

    pub fn getIdentity(self: NetworkingSockets) errors.SteamError!raw.SteamNetworkingIdentity {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetIdentity orelse return error.NotAvailable;
        var identity: raw.SteamNetworkingIdentity = std.mem.zeroes(raw.SteamNetworkingIdentity);
        if (!func(self.raw, &identity)) return error.Fail;
        return identity;
    }

    pub fn initAuthentication(self: NetworkingSockets) errors.SteamError!raw.ESteamNetworkingAvailability {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_InitAuthentication orelse return error.NotAvailable;
        return func(self.raw);
    }

    pub fn getAuthenticationStatus(self: NetworkingSockets) errors.SteamError!AuthenticationStatus {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetAuthenticationStatus orelse return error.NotAvailable;
        var details: raw.SteamNetAuthenticationStatus_t = std.mem.zeroes(raw.SteamNetAuthenticationStatus_t);
        const availability = func(self.raw, &details);
        return .{
            .availability = availability,
            .details = details,
        };
    }

    pub fn beginAsyncRequestFakeIp(self: NetworkingSockets, num_ports: i32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_BeginAsyncRequestFakeIP orelse return error.NotAvailable;
        if (!func(self.raw, @intCast(num_ports))) return error.Fail;
    }

    pub fn getFakeIp(
        self: NetworkingSockets,
        first_port_index: i32,
    ) errors.SteamError!raw.SteamNetworkingFakeIPResult_t {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetFakeIP orelse return error.NotAvailable;
        var info: raw.SteamNetworkingFakeIPResult_t = std.mem.zeroes(raw.SteamNetworkingFakeIPResult_t);
        func(self.raw, @intCast(first_port_index), &info);
        return info;
    }

    pub fn createListenSocketP2pFakeIp(
        self: NetworkingSockets,
        fake_port_index: i32,
        options: []const raw.SteamNetworkingConfigValue_t,
    ) errors.SteamError!handles.ListenSocket {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_CreateListenSocketP2PFakeIP orelse return error.NotAvailable;
        const opt_ptr: ?*const raw.SteamNetworkingConfigValue_t = if (options.len > 0) @ptrCast(options.ptr) else null;
        const handle = handles.ListenSocket.fromInt(func(self.raw, @intCast(fake_port_index), @intCast(options.len), opt_ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn getRemoteFakeIpForConnection(
        self: NetworkingSockets,
        conn: handles.NetConnection,
    ) errors.SteamError!raw.SteamNetworkingIPAddr {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingSockets_GetRemoteFakeIPForConnection orelse return error.NotAvailable;
        var addr: raw.SteamNetworkingIPAddr = std.mem.zeroes(raw.SteamNetworkingIPAddr);
        try errors.resultToError(func(self.raw, conn.toInt(), &addr));
        return addr;
    }

    pub fn identityEql(
        a: *const raw.SteamNetworkingIdentity,
        b: *const raw.SteamNetworkingIdentity,
    ) bool {
        return std.mem.eql(u8, std.mem.asBytes(a), std.mem.asBytes(b));
    }
};
