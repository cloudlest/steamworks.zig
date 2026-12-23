const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const DlcInfo = struct {
    app_id: handles.AppId,
    available: bool,
    name_buf: [128]u8,
    name_len: usize,

    pub fn name(self: *const DlcInfo) []const u8 {
        return self.name_buf[0..self.name_len];
    }
};

pub const DlcIterator = struct {
    apps: Apps,
    index: usize,
    total: usize,

    pub fn next(self: *DlcIterator) ?DlcInfo {
        if (self.index >= self.total) return null;

        const func = self.apps.backend.vtable.SteamAPI_ISteamApps_BGetDLCDataByIndex orelse return null;

        var info: DlcInfo = .{
            .app_id = .invalid,
            .available = false,
            .name_buf = @splat(0),
            .name_len = 0,
        };
        var raw_app_id: raw.AppId_t = 0;

        const ok = func(
            self.apps.raw,
            @intCast(self.index),
            &raw_app_id,
            &info.available,
            @ptrCast(&info.name_buf),
            @intCast(info.name_buf.len),
        );
        self.index += 1;

        if (!ok) return null;

        info.app_id = handles.AppId.fromInt(raw_app_id);
        info.name_len = std.mem.sliceTo(&info.name_buf, 0).len;
        return info;
    }

    pub fn len(self: DlcIterator) usize {
        return self.total;
    }

    pub fn reset(self: *DlcIterator) void {
        self.index = 0;
    }
};

pub const Apps = struct {
    raw: *raw.ISteamApps,
    backend: *const Backend,

    pub fn isSubscribed(self: Apps) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsSubscribed orelse return false;
        return func(self.raw);
    }

    pub fn isDlcInstalled(self: Apps, dlc_app_id: handles.AppId) bool {
        const func = self.backend.vtable.SteamAPI_ISteamApps_BIsDlcInstalled orelse return false;
        return func(self.raw, dlc_app_id.toInt());
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getCurrentGameLanguage(self: Apps) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetCurrentGameLanguage orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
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

    pub fn getAppBuildId(self: Apps) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamApps_GetAppBuildId orelse return 0;
        return @intCast(func(self.raw));
    }
};
