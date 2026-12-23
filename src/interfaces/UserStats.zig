const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const UserStats = struct {
    raw: *raw.ISteamUserStats,
    backend: *const Backend,

    pub fn getStatInt32(self: UserStats, name: [:0]const u8) errors.SteamError!i32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetStatInt32 orelse return error.NotAvailable;

        var value: raw.int32 = 0;
        if (!func(self.raw, name.ptr, &value)) {
            return error.Fail;
        }

        return @intCast(value);
    }

    pub fn setStatInt32(self: UserStats, name: [:0]const u8, value: i32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_SetStatInt32 orelse return error.NotAvailable;

        if (!func(self.raw, name.ptr, @intCast(value))) {
            return error.Fail;
        }
    }

    pub fn getAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievement orelse return error.NotAvailable;

        var achieved: bool = false;
        if (!func(self.raw, name.ptr, &achieved)) {
            return error.Fail;
        }

        return achieved;
    }

    pub fn setAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_SetAchievement orelse return error.NotAvailable;

        if (!func(self.raw, name.ptr)) {
            return error.Fail;
        }
    }

    pub fn clearAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_ClearAchievement orelse return error.NotAvailable;

        if (!func(self.raw, name.ptr)) {
            return error.Fail;
        }
    }

    pub fn storeStats(self: UserStats) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_StoreStats orelse return error.NotAvailable;

        if (!func(self.raw)) {
            return error.Fail;
        }
    }

    pub fn requestUserStats(
        self: UserStats,
        steam_id: handles.SteamId,
    ) handles.ApiCall(raw.UserStatsReceived_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_RequestUserStats orelse return .invalid;
        return handles.ApiCall(raw.UserStatsReceived_t).fromInt(func(self.raw, steam_id.toInt()));
    }
};
