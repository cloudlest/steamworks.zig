const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Screenshots = struct {
    raw: *raw.ISteamScreenshots,
    backend: *const Backend,

    pub fn writeScreenshot(
        self: Screenshots,
        rgb_pixels: []const u8,
        width: u32,
        height: u32,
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

    pub fn addScreenshotToLibrary(
        self: Screenshots,
        filename: [:0]const u8,
        thumbnail_filename: ?[:0]const u8,
        width: u32,
        height: u32,
    ) errors.SteamError!handles.ScreenshotHandle {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_AddScreenshotToLibrary orelse return error.NotAvailable;
        const thumb_ptr: ?[*:0]const u8 = if (thumbnail_filename) |s| s.ptr else null;
        const handle = handles.ScreenshotHandle.fromInt(func(
            self.raw,
            filename.ptr,
            thumb_ptr,
            @intCast(width),
            @intCast(height),
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn addVrScreenshotToLibrary(
        self: Screenshots,
        vr_type: raw.EVRScreenshotType,
        filename: [:0]const u8,
        vr_filename: [:0]const u8,
    ) errors.SteamError!handles.ScreenshotHandle {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_AddVRScreenshotToLibrary orelse return error.NotAvailable;
        const handle = handles.ScreenshotHandle.fromInt(func(self.raw, vr_type, filename.ptr, vr_filename.ptr));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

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

    pub fn setLocation(
        self: Screenshots,
        screenshot: handles.ScreenshotHandle,
        location: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_SetLocation orelse return error.NotAvailable;
        if (!func(self.raw, screenshot.toInt(), location.ptr)) return error.Fail;
    }

    pub fn tagUser(
        self: Screenshots,
        screenshot: handles.ScreenshotHandle,
        user_id: handles.SteamId,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_TagUser orelse return error.NotAvailable;
        if (!func(self.raw, screenshot.toInt(), user_id.toInt())) return error.Fail;
    }

    pub fn tagPublishedFile(
        self: Screenshots,
        screenshot: handles.ScreenshotHandle,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamScreenshots_TagPublishedFile orelse return error.NotAvailable;
        if (!func(self.raw, screenshot.toInt(), file_id.toInt())) return error.Fail;
    }
};
