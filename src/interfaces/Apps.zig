const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const DlcData = struct {
    app_id: handles.AppId,
    available: bool,
    name: []u8,
};

pub const DlcEntry = struct {
    app_id: handles.AppId,
    available: bool,
    name_buf: [128]u8 = @splat(0),
    name_len: usize = 0,

    pub fn name(self: *const DlcEntry) []const u8 {
        return self.name_buf[0..self.name_len];
    }
};

pub const DlcIterator = struct {
    apps: Apps,
    index: usize,
    total: usize,

    pub fn next(self: *DlcIterator) ?DlcEntry {
        if (self.index >= self.total) return null;

        const func = self.apps.backend.vtable.SteamAPI_ISteamApps_BGetDLCDataByIndex orelse return null;
        var entry: DlcEntry = .{
            .app_id = .invalid,
            .available = false,
        };
        var app_id: raw.AppId_t = 0;
        var available = false;
        const ok = func(
            self.apps.raw,
            @intCast(self.index),
            &app_id,
            &available,
            @ptrCast(&entry.name_buf),
            @intCast(entry.name_buf.len),
        );
        self.index += 1;
        if (!ok) return null;

        entry.app_id = handles.AppId.fromInt(app_id);
        entry.available = available;
        entry.name_len = std.mem.sliceTo(&entry.name_buf, 0).len;
        return entry;
    }

    pub fn len(self: DlcIterator) usize {
        return self.total;
    }

    pub fn reset(self: *DlcIterator) void {
        self.index = 0;
    }
};

pub const DlcDownloadProgress = struct {
    bytes_downloaded: u64,
    bytes_total: u64,
};

pub const TimedTrialInfo = struct {
    seconds_allowed: u32,
    seconds_played: u32,
};

pub const Apps = struct {
    raw: *raw.ISteamApps,
    backend: *const Backend,

    pub fn isSubscribed(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsSubscribed orelse return false;
        return func(self.raw);
    }

    pub fn isLowViolence(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsLowViolence orelse return false;
        return func(self.raw);
    }

    pub fn isCybercafe(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsCybercafe orelse return false;
        return func(self.raw);
    }

    pub fn isVacBanned(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsVACBanned orelse return false;
        return func(self.raw);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getCurrentGameLanguage(self: Apps) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetCurrentGameLanguage orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getAvailableGameLanguages(self: Apps) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetAvailableGameLanguages orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn isSubscribedApp(self: Apps, app_id: handles.AppId) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsSubscribedApp orelse return false;
        return func(self.raw, app_id.toInt());
    }

    pub fn isDlcInstalled(self: Apps, app_id: handles.AppId) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsDlcInstalled orelse return false;
        return func(self.raw, app_id.toInt());
    }

    pub fn getEarliestPurchaseUnixTime(self: Apps, app_id: handles.AppId) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetEarliestPurchaseUnixTime orelse return 0;
        return func(self.raw, app_id.toInt());
    }

    pub fn isSubscribedFromFreeWeekend(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsSubscribedFromFreeWeekend orelse return false;
        return func(self.raw);
    }

    pub fn isSubscribedFromFamilySharing(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsSubscribedFromFamilySharing orelse return false;
        return func(self.raw);
    }

    pub fn getDlcCount(self: Apps) usize {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetDLCCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn dlcs(self: Apps) DlcIterator {
        return .{
            .apps = self,
            .index = 0,
            .total = self.getDlcCount(),
        };
    }

    /// Reads DLC metadata by index into caller-owned name_buf.
    pub fn getDlcDataByIndex(self: Apps, index: usize, name_buf: []u8) errors.SteamError!DlcData {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BGetDLCDataByIndex orelse return error.NotAvailable;
        if (name_buf.len == 0) return error.BufferTooSmall;
        var app_id: raw.AppId_t = 0;
        var available = false;
        if (!func(
            self.raw,
            try errors.usizeToCInt(index),
            &app_id,
            &available,
            @ptrCast(name_buf.ptr),
            try errors.usizeToCInt(name_buf.len),
        )) {
            return error.Fail;
        }
        return .{
            .app_id = handles.AppId.fromInt(app_id),
            .available = available,
            .name = std.mem.sliceTo(name_buf, 0),
        };
    }

    pub fn installDlc(self: Apps, app_id: handles.AppId) void {
        const func = self.backend.vtable.SteamAPI_ISteamApps_InstallDLC orelse return;
        func(self.raw, app_id.toInt());
    }

    pub fn uninstallDlc(self: Apps, app_id: handles.AppId) void {
        const func = self.backend.vtable.SteamAPI_ISteamApps_UninstallDLC orelse return;
        func(self.raw, app_id.toInt());
    }

    pub fn getDlcDownloadProgress(self: Apps, app_id: handles.AppId) ?DlcDownloadProgress {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetDlcDownloadProgress orelse return null;
        var downloaded: u64 = 0;
        var total: u64 = 0;
        if (!func(self.raw, app_id.toInt(), &downloaded, &total)) return null;
        return .{
            .bytes_downloaded = downloaded,
            .bytes_total = total,
        };
    }

    /// Writes the active beta branch name into caller-owned buf. Returns null when not on a beta branch.
    pub fn getCurrentBetaName(self: Apps, buf: []u8) errors.SteamError!?[]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetCurrentBetaName orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        if (!func(self.raw, @ptrCast(buf.ptr), try errors.usizeToCInt(buf.len))) return null;
        return std.mem.sliceTo(buf, 0);
    }

    pub fn markContentCorrupt(self: Apps, missing_files_only: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamApps_MarkContentCorrupt orelse return error.NotAvailable;
        if (!func(self.raw, missing_files_only)) return error.Fail;
    }

    /// Writes installed depot IDs for app_id into caller-owned buf and returns the populated slice.
    pub fn getInstalledDepots(self: Apps, app_id: handles.AppId, buf: []handles.DepotId) errors.SteamError![]handles.DepotId {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetInstalledDepots orelse return error.NotAvailable;
        const ptr: ?*raw.DepotId_t = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        const count = func(self.raw, app_id.toInt(), ptr, try errors.usizeToU32(buf.len));
        const n: usize = @intCast(count);
        if (n > buf.len) return error.BufferTooSmall;
        return buf[0..n];
    }

    /// Writes the install directory path into caller-owned buf and returns the populated slice.
    pub fn getAppInstallDir(self: Apps, app_id: handles.AppId, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetAppInstallDir orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;

        const written = func(self.raw, app_id.toInt(), @ptrCast(buf.ptr), try errors.usizeToU32(buf.len));
        if (written == 0) return error.Fail;
        if (written > buf.len) return error.BufferTooSmall;

        const slice = std.mem.sliceTo(buf[0..written], 0);
        return buf[0..slice.len];
    }

    /// Allocates and returns the install directory path. Caller owns the returned slice.
    pub fn getAppInstallDirAlloc(
        self: Apps,
        allocator: Allocator,
        app_id: handles.AppId,
        max_len: usize,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const buf = try allocator.alloc(u8, max_len);
        errdefer allocator.free(buf);

        const path = try self.getAppInstallDir(app_id, buf);
        return allocator.realloc(buf, path.len) catch path;
    }

    pub fn isAppInstalled(self: Apps, app_id: handles.AppId) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsAppInstalled orelse return false;
        return func(self.raw, app_id.toInt());
    }

    pub fn getAppOwner(self: Apps) handles.SteamId {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetAppOwner orelse return .invalid;
        return handles.SteamId.fromInt(func(self.raw));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getLaunchQueryParam(self: Apps, key: [:0]const u8) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetLaunchQueryParam orelse return "";
        const ptr = func(self.raw, key.ptr) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getAppBuildId(self: Apps) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetAppBuildId orelse return 0;
        return @intCast(func(self.raw));
    }

    /// Writes the launch command line into caller-owned buf and returns the populated slice.
    pub fn getLaunchCommandLine(self: Apps, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetLaunchCommandLine orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        const written = func(self.raw, @ptrCast(buf.ptr), try errors.usizeToCInt(buf.len));
        if (written <= 0) return buf[0..0];
        const n: usize = @intCast(written);
        if (n > buf.len) return error.BufferTooSmall;
        return std.mem.sliceTo(buf[0..n], 0);
    }

    pub fn isTimedTrial(self: Apps) ?TimedTrialInfo {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsTimedTrial orelse return null;
        var allowed: u32 = 0;
        var played: u32 = 0;
        if (!func(self.raw, &allowed, &played)) return null;
        return .{
            .seconds_allowed = allowed,
            .seconds_played = played,
        };
    }

    pub fn setDlcContext(self: Apps, app_id: handles.AppId) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamApps_SetDlcContext orelse return error.NotAvailable;
        if (!func(self.raw, app_id.toInt())) return error.Fail;
    }
};
