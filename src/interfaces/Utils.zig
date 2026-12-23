const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const ImageSize = struct {
    width: u32,
    height: u32,
};

pub const ApiCallCompletion = struct {
    completed: bool,
    failed: bool,
};

pub const Utils = struct {
    raw: *raw.ISteamUtils,
    backend: *const Backend,

    fn imageByteCount(size: ImageSize) errors.SteamError!usize {
        const pixels = std.math.mul(usize, size.width, size.height) catch return error.ValueOutOfRange;
        return std.math.mul(usize, pixels, 4) catch return error.ValueOutOfRange;
    }

    pub fn getSecondsSinceAppActive(self: Utils) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetSecondsSinceAppActive orelse return 0;
        return func(self.raw);
    }

    pub fn getSecondsSinceComputerActive(self: Utils) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetSecondsSinceComputerActive orelse return 0;
        return func(self.raw);
    }

    pub fn getConnectedUniverse(self: Utils) raw.EUniverse {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetConnectedUniverse orelse return .k_EUniverseInvalid;
        return func(self.raw);
    }

    pub fn getServerRealTime(self: Utils) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetServerRealTime orelse return 0;
        return func(self.raw);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getIpCountry(self: Utils) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetIPCountry orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn getImageSize(self: Utils, image: handles.ImageHandle) errors.SteamError!ImageSize {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetImageSize orelse return error.NotAvailable;
        var width: u32 = 0;
        var height: u32 = 0;
        if (!func(self.raw, image.toInt(), &width, &height)) return error.Fail;
        return .{
            .width = width,
            .height = height,
        };
    }

    /// Copies RGBA pixel bytes (4 * width * height) for image into caller-owned buf.
    pub fn getImageRgba(self: Utils, image: handles.ImageHandle, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetImageRGBA orelse return error.NotAvailable;
        const size = try self.getImageSize(image);
        const needed = try imageByteCount(size);
        if (buf.len < needed) return error.BufferTooSmall;
        const pixels_ptr: ?[*]u8 = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        if (!func(self.raw, image.toInt(), pixels_ptr, try errors.usizeToCInt(needed))) return error.Fail;
        return buf[0..needed];
    }

    /// Allocates and returns RGBA pixel bytes for image. Caller owns the returned slice.
    pub fn getImageRgbaAlloc(
        self: Utils,
        allocator: Allocator,
        image: handles.ImageHandle,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const size = try self.getImageSize(image);
        const needed = try imageByteCount(size);
        const buffer_size = try errors.usizeToCInt(needed);
        const buf = try allocator.alloc(u8, needed);
        errdefer allocator.free(buf);
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetImageRGBA orelse return error.NotAvailable;
        const pixels_ptr: ?[*]u8 = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        if (!func(self.raw, image.toInt(), pixels_ptr, buffer_size)) return error.Fail;
        return buf;
    }

    pub fn getCurrentBatteryPower(self: Utils) u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetCurrentBatteryPower orelse return 255;
        return func(self.raw);
    }

    pub fn getAppId(self: Utils) handles.AppId {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetAppID orelse return .invalid;
        return handles.AppId.fromInt(func(self.raw));
    }

    pub fn setOverlayNotificationPosition(self: Utils, position: raw.ENotificationPosition) void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_SetOverlayNotificationPosition orelse return;
        func(self.raw, position);
    }

    pub fn setOverlayNotificationInset(self: Utils, horizontal_inset: i32, vertical_inset: i32) void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_SetOverlayNotificationInset orelse return;
        func(self.raw, @intCast(horizontal_inset), @intCast(vertical_inset));
    }

    pub fn isOverlayEnabled(self: Utils) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsOverlayEnabled orelse return false;
        return func(self.raw);
    }

    pub fn overlayNeedsPresent(self: Utils) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_BOverlayNeedsPresent orelse return false;
        return func(self.raw);
    }

    pub fn isSteamInBigPictureMode(self: Utils) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsSteamInBigPictureMode orelse return false;
        return func(self.raw);
    }

    pub fn isRunningOnSteamHardware(self: Utils) raw.ESteamHardwareType {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsRunningOnSteamHardware orelse return .k_ESteamHardwareTypeNone;
        return func(self.raw);
    }

    pub fn showGamepadTextInput(
        self: Utils,
        input_mode: raw.EGamepadTextInputMode,
        line_mode: raw.EGamepadTextInputLineMode,
        description: [:0]const u8,
        max_chars: u32,
        existing_text: ?[:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_ShowGamepadTextInput orelse return error.NotAvailable;
        const existing_ptr: ?[*:0]const u8 = if (existing_text) |s| s.ptr else null;
        if (!func(self.raw, input_mode, line_mode, description.ptr, max_chars, existing_ptr)) {
            return error.Fail;
        }
    }

    pub fn getEnteredGamepadTextLength(self: Utils) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetEnteredGamepadTextLength orelse return 0;
        return func(self.raw);
    }

    /// Writes the entered gamepad text into caller-owned buf and returns the populated slice.
    pub fn getEnteredGamepadTextInput(self: Utils, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetEnteredGamepadTextInput orelse return error.NotAvailable;
        const needed = self.getEnteredGamepadTextLength();
        if (needed == 0) return buf[0..0];
        if (buf.len < needed) return error.BufferTooSmall;
        const text_ptr: ?[*:0]u8 = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        if (!func(self.raw, text_ptr, try errors.usizeToU32(buf.len))) return error.Fail;
        return std.mem.sliceTo(buf, 0);
    }

    /// Allocates and returns the entered gamepad text. Caller owns the returned slice.
    pub fn getEnteredGamepadTextInputAlloc(
        self: Utils,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const len = self.getEnteredGamepadTextLength();
        if (len == 0) return allocator.alloc(u8, 0);
        const buf = try allocator.alloc(u8, len);
        errdefer allocator.free(buf);
        const text = try self.getEnteredGamepadTextInput(buf);
        return allocator.realloc(buf, text.len) catch text;
    }

    pub fn showFloatingGamepadTextInput(
        self: Utils,
        keyboard_mode: raw.EFloatingGamepadTextInputMode,
        x: i32,
        y: i32,
        width: i32,
        height: i32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_ShowFloatingGamepadTextInput orelse return error.NotAvailable;
        if (!func(self.raw, keyboard_mode, @intCast(x), @intCast(y), @intCast(width), @intCast(height))) {
            return error.Fail;
        }
    }

    pub fn dismissFloatingGamepadTextInput(self: Utils) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_DismissFloatingGamepadTextInput orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getSteamUiLanguage(self: Utils) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetSteamUILanguage orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn isSteamRunningInVr(self: Utils) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsSteamRunningInVR orelse return false;
        return func(self.raw);
    }

    pub fn isApiCallCompleted(self: Utils, api_call: raw.SteamAPICall_t) errors.SteamError!ApiCallCompletion {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsAPICallCompleted orelse return error.NotAvailable;
        var failed = false;
        const completed = func(self.raw, api_call, &failed);
        return .{
            .completed = completed,
            .failed = failed,
        };
    }

    pub fn getApiCallFailureReason(self: Utils, api_call: raw.SteamAPICall_t) raw.ESteamAPICallFailure {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetAPICallFailureReason orelse return .k_ESteamAPICallFailureNone;
        return func(self.raw, api_call);
    }

    pub fn initFilterText(self: Utils, filter_options: u32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_InitFilterText orelse return error.NotAvailable;
        if (!func(self.raw, filter_options)) return error.Fail;
    }

    /// Filters profanity in message and writes the result into caller-owned out_buf.
    pub fn filterText(
        self: Utils,
        context: raw.ETextFilteringContext,
        source_steam_id: handles.SteamId,
        message: [:0]const u8,
        out_buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_FilterText orelse return error.NotAvailable;
        if (out_buf.len <= message.len) return error.BufferTooSmall;
        const changes = func(self.raw, context, source_steam_id.toInt(), message.ptr, @ptrCast(out_buf.ptr), try errors.usizeToU32(out_buf.len));
        if (changes < 0) return error.Fail;
        return std.mem.sliceTo(out_buf, 0);
    }

    pub fn getIpv6ConnectivityState(
        self: Utils,
        protocol: raw.ESteamIPv6ConnectivityProtocol,
    ) raw.ESteamIPv6ConnectivityState {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetIPv6ConnectivityState orelse return .k_ESteamIPv6ConnectivityState_Unknown;
        return func(self.raw, protocol);
    }
};
