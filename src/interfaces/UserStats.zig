const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const AchievementUnlockInfo = struct {
    achieved: bool,
    unlock_time: u32,
};

pub const AchievementIterator = struct {
    stats: UserStats,
    index: u32,
    total: u32,

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn next(self: *AchievementIterator) ?[]const u8 {
        if (self.index >= self.total) return null;
        const name = self.stats.getAchievementName(self.index);
        self.index += 1;
        return name;
    }

    pub fn len(self: AchievementIterator) u32 {
        return self.total;
    }

    pub fn reset(self: *AchievementIterator) void {
        self.index = 0;
    }
};

pub const UserStats = struct {
    raw: *raw.ISteamUserStats,
    backend: *const Backend,

    pub fn getStatInt32(self: UserStats, name: [:0]const u8) errors.SteamError!i32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetStatInt32 orelse return error.NotAvailable;
        var value: i32 = 0;
        if (!func(self.raw, name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn getStatFloat(self: UserStats, name: [:0]const u8) errors.SteamError!f32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetStatFloat orelse return error.NotAvailable;
        var value: f32 = 0;
        if (!func(self.raw, name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn setStatInt32(self: UserStats, name: [:0]const u8, value: i32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_SetStatInt32 orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr, value)) return error.Fail;
    }

    pub fn setStatFloat(self: UserStats, name: [:0]const u8, value: f32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_SetStatFloat orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr, value)) return error.Fail;
    }

    pub fn updateAvgRateStat(
        self: UserStats,
        name: [:0]const u8,
        count_this_session: f32,
        session_length: f64,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_UpdateAvgRateStat orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr, count_this_session, session_length)) return error.Fail;
    }

    pub fn getAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievement orelse return error.NotAvailable;
        var achieved = false;
        if (!func(self.raw, name.ptr, &achieved)) return error.Fail;
        return achieved;
    }

    pub fn setAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_SetAchievement orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr)) return error.Fail;
    }

    pub fn clearAchievement(self: UserStats, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_ClearAchievement orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr)) return error.Fail;
    }

    pub fn getAchievementAndUnlockTime(self: UserStats, name: [:0]const u8) errors.SteamError!AchievementUnlockInfo {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievementAndUnlockTime orelse return error.NotAvailable;
        var achieved = false;
        var unlock_time: u32 = 0;
        if (!func(self.raw, name.ptr, &achieved, &unlock_time)) return error.Fail;
        return .{
            .achieved = achieved,
            .unlock_time = unlock_time,
        };
    }

    pub fn storeStats(self: UserStats) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_StoreStats orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    pub fn getAchievementIcon(self: UserStats, name: [:0]const u8) handles.ImageHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievementIcon orelse return .invalid;
        return handles.ImageHandle.fromInt(@intCast(func(self.raw, name.ptr)));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getAchievementDisplayAttribute(self: UserStats, name: [:0]const u8, key: [:0]const u8) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievementDisplayAttribute orelse return "";
        const ptr = func(self.raw, name.ptr, key.ptr) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn indicateAchievementProgress(
        self: UserStats,
        name: [:0]const u8,
        cur_progress: u32,
        max_progress: u32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_IndicateAchievementProgress orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr, cur_progress, max_progress)) return error.Fail;
    }

    pub fn getNumAchievements(self: UserStats) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetNumAchievements orelse return 0;
        return func(self.raw);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getAchievementName(self: UserStats, index: u32) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievementName orelse return "";
        const ptr = func(self.raw, index) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn achievements(self: UserStats) AchievementIterator {
        return .{
            .stats = self,
            .index = 0,
            .total = self.getNumAchievements(),
        };
    }

    pub fn requestUserStats(self: UserStats, user_id: handles.SteamId) errors.SteamError!handles.ApiCall(raw.UserStatsReceived_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_RequestUserStats orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.UserStatsReceived_t).fromInt(func(self.raw, user_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getUserStatInt32(self: UserStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!i32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetUserStatInt32 orelse return error.NotAvailable;
        var value: i32 = 0;
        if (!func(self.raw, user_id.toInt(), name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn getUserStatFloat(self: UserStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!f32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetUserStatFloat orelse return error.NotAvailable;
        var value: f32 = 0;
        if (!func(self.raw, user_id.toInt(), name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn getUserAchievement(self: UserStats, user_id: handles.SteamId, name: [:0]const u8) errors.SteamError!bool {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetUserAchievement orelse return error.NotAvailable;
        var achieved = false;
        if (!func(self.raw, user_id.toInt(), name.ptr, &achieved)) return error.Fail;
        return achieved;
    }

    pub fn resetAllStats(self: UserStats, achievements_too: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_ResetAllStats orelse return error.NotAvailable;
        if (!func(self.raw, achievements_too)) return error.Fail;
    }

    pub fn findOrCreateLeaderboard(
        self: UserStats,
        name: [:0]const u8,
        sort_method: raw.ELeaderboardSortMethod,
        display_type: raw.ELeaderboardDisplayType,
    ) errors.SteamError!handles.ApiCall(raw.LeaderboardFindResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_FindOrCreateLeaderboard orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LeaderboardFindResult_t).fromInt(
            func(self.raw, name.ptr, sort_method, display_type),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn findLeaderboard(self: UserStats, name: [:0]const u8) errors.SteamError!handles.ApiCall(raw.LeaderboardFindResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_FindLeaderboard orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LeaderboardFindResult_t).fromInt(func(self.raw, name.ptr));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getLeaderboardName(self: UserStats, leaderboard: handles.LeaderboardHandle) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetLeaderboardName orelse return "";
        const ptr = func(self.raw, leaderboard.toInt()) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getLeaderboardEntryCount(self: UserStats, leaderboard: handles.LeaderboardHandle) usize {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetLeaderboardEntryCount orelse return 0;
        const count = func(self.raw, leaderboard.toInt());
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn getLeaderboardSortMethod(self: UserStats, leaderboard: handles.LeaderboardHandle) raw.ELeaderboardSortMethod {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetLeaderboardSortMethod orelse return .k_ELeaderboardSortMethodNone;
        return func(self.raw, leaderboard.toInt());
    }

    pub fn getLeaderboardDisplayType(self: UserStats, leaderboard: handles.LeaderboardHandle) raw.ELeaderboardDisplayType {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetLeaderboardDisplayType orelse return .k_ELeaderboardDisplayTypeNone;
        return func(self.raw, leaderboard.toInt());
    }

    pub fn downloadLeaderboardEntries(
        self: UserStats,
        leaderboard: handles.LeaderboardHandle,
        data_request: raw.ELeaderboardDataRequest,
        range_start: i32,
        range_end: i32,
    ) errors.SteamError!handles.ApiCall(raw.LeaderboardScoresDownloaded_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_DownloadLeaderboardEntries orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LeaderboardScoresDownloaded_t).fromInt(
            func(self.raw, leaderboard.toInt(), data_request, @intCast(range_start), @intCast(range_end)),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn downloadLeaderboardEntriesForUsers(
        self: UserStats,
        leaderboard: handles.LeaderboardHandle,
        users: []handles.SteamId,
    ) errors.SteamError!handles.ApiCall(raw.LeaderboardScoresDownloaded_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_DownloadLeaderboardEntriesForUsers orelse return error.NotAvailable;
        const ptr: ?*raw.CSteamID = if (users.len > 0) @ptrCast(users.ptr) else null;
        const call = handles.ApiCall(raw.LeaderboardScoresDownloaded_t).fromInt(
            func(self.raw, leaderboard.toInt(), ptr, try errors.usizeToCInt(users.len)),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getDownloadedLeaderboardEntry(
        self: UserStats,
        entries: handles.LeaderboardEntriesHandle,
        index: usize,
        details_buf: ?[]i32,
    ) errors.SteamError!raw.LeaderboardEntry_t {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry orelse return error.NotAvailable;
        var entry: raw.LeaderboardEntry_t = std.mem.zeroes(raw.LeaderboardEntry_t);
        const det_ptr: ?*i32 = if (details_buf) |b| (if (b.len > 0) @ptrCast(b.ptr) else null) else null;
        const det_len: c_int = if (details_buf) |b| try errors.usizeToCInt(b.len) else 0;
        if (!func(self.raw, entries.toInt(), try errors.usizeToCInt(index), &entry, det_ptr, det_len)) {
            return error.Fail;
        }
        return entry;
    }

    pub fn uploadLeaderboardScore(
        self: UserStats,
        leaderboard: handles.LeaderboardHandle,
        method: raw.ELeaderboardUploadScoreMethod,
        score: i32,
        score_details: ?[]const i32,
    ) errors.SteamError!handles.ApiCall(raw.LeaderboardScoreUploaded_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_UploadLeaderboardScore orelse return error.NotAvailable;
        const det_ptr: ?*const i32 = if (score_details) |d| (if (d.len > 0) @ptrCast(d.ptr) else null) else null;
        const det_len: c_int = if (score_details) |d| try errors.usizeToCInt(d.len) else 0;
        const call = handles.ApiCall(raw.LeaderboardScoreUploaded_t).fromInt(
            func(self.raw, leaderboard.toInt(), method, score, det_ptr, det_len),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn attachLeaderboardUgc(
        self: UserStats,
        leaderboard: handles.LeaderboardHandle,
        ugc_handle: handles.UgcHandle,
    ) errors.SteamError!handles.ApiCall(raw.LeaderboardUGCSet_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_AttachLeaderboardUGC orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.LeaderboardUGCSet_t).fromInt(
            func(self.raw, leaderboard.toInt(), ugc_handle.toInt()),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getNumberOfCurrentPlayers(self: UserStats) errors.SteamError!handles.ApiCall(raw.NumberOfCurrentPlayers_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetNumberOfCurrentPlayers orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.NumberOfCurrentPlayers_t).fromInt(func(self.raw));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn requestGlobalAchievementPercentages(
        self: UserStats,
    ) errors.SteamError!handles.ApiCall(raw.GlobalAchievementPercentagesReady_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_RequestGlobalAchievementPercentages orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GlobalAchievementPercentagesReady_t).fromInt(func(self.raw));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getAchievementAchievedPercent(self: UserStats, name: [:0]const u8) errors.SteamError!f32 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetAchievementAchievedPercent orelse return error.NotAvailable;
        var percent: f32 = 0;
        if (!func(self.raw, name.ptr, &percent)) return error.Fail;
        return percent;
    }

    pub fn requestGlobalStats(
        self: UserStats,
        history_days: i32,
    ) errors.SteamError!handles.ApiCall(raw.GlobalStatsReceived_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_RequestGlobalStats orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GlobalStatsReceived_t).fromInt(func(self.raw, @intCast(history_days)));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getGlobalStatInt64(self: UserStats, name: [:0]const u8) errors.SteamError!i64 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetGlobalStatInt64 orelse return error.NotAvailable;
        var value: i64 = 0;
        if (!func(self.raw, name.ptr, &value)) return error.Fail;
        return value;
    }

    pub fn getGlobalStatDouble(self: UserStats, name: [:0]const u8) errors.SteamError!f64 {
        const func = self.backend.vtable.SteamAPI_ISteamUserStats_GetGlobalStatDouble orelse return error.NotAvailable;
        var value: f64 = 0;
        if (!func(self.raw, name.ptr, &value)) return error.Fail;
        return value;
    }
};
