const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const RelayNetworkStatus = struct {
    availability: raw.ESteamNetworkingAvailability,
    details: raw.SteamRelayNetworkStatus_t,

    pub fn debugMsg(self: *const RelayNetworkStatus) []const u8 {
        return std.mem.sliceTo(&self.details.m_debugMsg, 0);
    }
};

pub const LocalPingLocation = struct {
    age_seconds: f32,
    location: raw.SteamNetworkPingLocation_t,
};

pub const PingToDataCenter = struct {
    ping_ms: i32,
    via_relay_pop: raw.SteamNetworkingPOPID,
};

pub const NetworkingUtils = struct {
    raw: *raw.ISteamNetworkingUtils,
    backend: *const Backend,

    pub fn initRelayNetworkAccess(self: NetworkingUtils) void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess orelse return;
        func(self.raw);
    }

    pub fn getRelayNetworkStatus(self: NetworkingUtils) errors.SteamError!RelayNetworkStatus {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetRelayNetworkStatus orelse return error.NotAvailable;
        var details: raw.SteamRelayNetworkStatus_t = std.mem.zeroes(raw.SteamRelayNetworkStatus_t);
        const availability = func(self.raw, &details);
        return .{
            .availability = availability,
            .details = details,
        };
    }

    pub fn getLocalPingLocation(self: NetworkingUtils) errors.SteamError!LocalPingLocation {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetLocalPingLocation orelse return error.NotAvailable;
        var loc: raw.SteamNetworkPingLocation_t = std.mem.zeroes(raw.SteamNetworkPingLocation_t);
        const age = func(self.raw, &loc);
        if (age < 0) return error.Fail;
        return .{
            .age_seconds = age,
            .location = loc,
        };
    }

    pub fn estimatePingTimeBetweenTwoLocations(
        self: NetworkingUtils,
        loc1: *const raw.SteamNetworkPingLocation_t,
        loc2: *const raw.SteamNetworkPingLocation_t,
    ) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_EstimatePingTimeBetweenTwoLocations orelse return -1;
        return @intCast(func(self.raw, loc1, loc2));
    }

    pub fn estimatePingTimeFromLocalHost(
        self: NetworkingUtils,
        remote_location: *const raw.SteamNetworkPingLocation_t,
    ) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_EstimatePingTimeFromLocalHost orelse return -1;
        return @intCast(func(self.raw, remote_location));
    }

    pub fn checkPingDataUpToDate(self: NetworkingUtils, max_age_seconds: f32) bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_CheckPingDataUpToDate orelse return false;
        return func(self.raw, max_age_seconds);
    }

    pub fn getPingToDataCenter(self: NetworkingUtils, pop_id: raw.SteamNetworkingPOPID) errors.SteamError!PingToDataCenter {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetPingToDataCenter orelse return error.NotAvailable;
        var via_pop: raw.SteamNetworkingPOPID = 0;
        const ping = func(self.raw, pop_id, &via_pop);
        return .{
            .ping_ms = @intCast(ping),
            .via_relay_pop = via_pop,
        };
    }

    pub fn getDirectPingToPop(self: NetworkingUtils, pop_id: raw.SteamNetworkingPOPID) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetDirectPingToPOP orelse return -1;
        return @intCast(func(self.raw, pop_id));
    }

    pub fn getPopCount(self: NetworkingUtils) usize {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetPOPCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    /// Writes available POP IDs into caller-owned buf and returns the populated slice.
    pub fn getPopList(self: NetworkingUtils, buf: []raw.SteamNetworkingPOPID) errors.SteamError![]raw.SteamNetworkingPOPID {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetPOPList orelse return error.NotAvailable;
        const count = func(self.raw, if (buf.len > 0) @ptrCast(buf.ptr) else null, try errors.usizeToCInt(buf.len));
        if (count <= 0) return buf[0..0];
        const n: usize = @intCast(count);
        if (n > buf.len) return error.BufferTooSmall;
        return buf[0..n];
    }

    pub fn getLocalTimestamp(self: NetworkingUtils) raw.SteamNetworkingMicroseconds {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetLocalTimestamp orelse return 0;
        return func(self.raw);
    }

    pub fn setGlobalConfigValueInt32(
        self: NetworkingUtils,
        option: raw.ESteamNetworkingConfigValue,
        value: i32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetGlobalConfigValueInt32 orelse return error.NotAvailable;
        if (!func(self.raw, option, value)) return error.Fail;
    }

    pub fn setGlobalConfigValueFloat(
        self: NetworkingUtils,
        option: raw.ESteamNetworkingConfigValue,
        value: f32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetGlobalConfigValueFloat orelse return error.NotAvailable;
        if (!func(self.raw, option, value)) return error.Fail;
    }

    pub fn setGlobalConfigValueString(
        self: NetworkingUtils,
        option: raw.ESteamNetworkingConfigValue,
        value: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetGlobalConfigValueString orelse return error.NotAvailable;
        if (!func(self.raw, option, value.ptr)) return error.Fail;
    }

    pub fn setConnectionConfigValueInt32(
        self: NetworkingUtils,
        conn: handles.NetConnection,
        option: raw.ESteamNetworkingConfigValue,
        value: i32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetConnectionConfigValueInt32 orelse return error.NotAvailable;
        if (!func(self.raw, conn.toInt(), option, value)) return error.Fail;
    }

    pub fn setConnectionConfigValueFloat(
        self: NetworkingUtils,
        conn: handles.NetConnection,
        option: raw.ESteamNetworkingConfigValue,
        value: f32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetConnectionConfigValueFloat orelse return error.NotAvailable;
        if (!func(self.raw, conn.toInt(), option, value)) return error.Fail;
    }

    pub fn setConnectionConfigValueString(
        self: NetworkingUtils,
        conn: handles.NetConnection,
        option: raw.ESteamNetworkingConfigValue,
        value: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_SetConnectionConfigValueString orelse return error.NotAvailable;
        if (!func(self.raw, conn.toInt(), option, value.ptr)) return error.Fail;
    }

    pub fn isFakeIpv4(self: NetworkingUtils, ipv4: u32) bool {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_IsFakeIPv4 orelse return false;
        return func(self.raw, ipv4);
    }
};
