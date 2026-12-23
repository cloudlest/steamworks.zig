const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const GameServerStats = struct {
    raw: *raw.ISteamGameServerStats,
    backend: *const Backend,

    pub fn requestUserStats(self: GameServerStats, user_id: handles.SteamId) errors.SteamError!handles.ApiCall(raw.GSStatsReceived_t) {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_RequestUserStats orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GSStatsReceived_t).fromInt(func(self.raw, user_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getUserStatInt32(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!i32 {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_GetUserStatInt32 orelse return error.NotAvailable;
        var value: raw.int32 = 0;
        if (!func(self.raw, user_id.toInt(), name.ptr, &value)) return error.Fail;
        return @intCast(value);
    }

    pub fn getUserStatFloat(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!f32 {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_GetUserStatFloat orelse return error.NotAvailable;
        var value: f32 = 0;
        if (!func(self.raw, user_id.toInt(), name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn getUserAchievement(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_GetUserAchievement orelse return error.NotAvailable;
        var achieved: bool = false;
        if (!func(self.raw, user_id.toInt(), name.ptr, &achieved)) return error.Fail;
        return achieved;
    }

    pub fn setUserStatInt32(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8, value: i32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_SetUserStatInt32 orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), name.ptr, @intCast(value))) return error.Fail;
    }

    pub fn setUserStatFloat(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8, value: f32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_SetUserStatFloat orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), name.ptr, value)) return error.Fail;
    }

    pub fn updateUserAvgRateStat(
        self: GameServerStats,
        user_id: handles.SteamId,
        name: [:0]const u8,
        count_this_session: f32,
        session_length: f64,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_UpdateUserAvgRateStat orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), name.ptr, count_this_session, session_length)) return error.Fail;
    }

    pub fn setUserAchievement(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_SetUserAchievement orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), name.ptr)) return error.Fail;
    }

    pub fn clearUserAchievement(self: GameServerStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_ClearUserAchievement orelse return error.NotAvailable;
        if (!func(self.raw, user_id.toInt(), name.ptr)) return error.Fail;
    }

    pub fn storeUserStats(self: GameServerStats, user_id: handles.SteamId) errors.SteamError!handles.ApiCall(raw.GSStatsStored_t) {
        const func = self.backend.vtable.SteamAPI_ISteamGameServerStats_StoreUserStats orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GSStatsStored_t).fromInt(func(self.raw, user_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }
};
