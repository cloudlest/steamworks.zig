const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Screenshots = struct {
    raw: *raw.ISteamScreenshots,
    backend: *const Backend,

    pub fn triggerScreenshot(self: Screenshots) void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_TriggerScreenshot orelse return;
        func(self.raw);
    }

    pub fn hookScreenshots(self: Screenshots, hook: bool) void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_HookScreenshots orelse return;
        func(self.raw, hook);
    }

    pub fn isScreenshotsHooked(self: Screenshots) bool {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_IsScreenshotsHooked orelse return false;
        return func(self.raw);
    }

    pub fn writeScreenshot(
        self: Screenshots,
        rgb_pixels: []const u8,
        width: i32,
        height: i32,
    ) errors.SteamError!handles.ScreenshotHandle {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_WriteScreenshot orelse return error.NotAvailable;

        const handle = handles.ScreenshotHandle.fromInt(func(
            self.raw,
            @ptrCast(@constCast(rgb_pixels.ptr)),
            @intCast(rgb_pixels.len),
            @intCast(width),
            @intCast(height),
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn setLocation(
        self: Screenshots,
        screenshot: handles.ScreenshotHandle,
        location: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_SetLocation orelse return error.NotAvailable;
        if (!func(self.raw, screenshot.toInt(), location.ptr)) {
            return error.Fail;
        }
    }
};
