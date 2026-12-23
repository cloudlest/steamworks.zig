const raw = @import("raw");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const NetworkingUtils = struct {
    raw: *raw.ISteamNetworkingUtils,
    backend: *const Backend,

    pub fn initRelayNetworkAccess(self: NetworkingUtils) void {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess orelse return;
        func(self.raw);
    }

    pub fn getLocalTimestamp(self: NetworkingUtils) i64 {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetLocalTimestamp orelse return 0;
        return func(self.raw);
    }

    pub fn getPopCount(self: NetworkingUtils) usize {
        const func = self.backend.vtable.SteamAPI_ISteamNetworkingUtils_GetPOPCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }
};
