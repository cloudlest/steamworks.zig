const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const GamepadTextInputOptions = struct {
    mode: raw.EGamepadTextInputMode = .k_EGamepadTextInputModeNormal,
    line_mode: raw.EGamepadTextInputLineMode = .k_EGamepadTextInputLineModeSingleLine,
    description: [:0]const u8,
    max_chars: u32 = 256,
    existing_text: ?[:0]const u8 = null,
};

pub const Utils = struct {
    raw: *raw.ISteamUtils,
    backend: *const Backend,

    pub fn getAppId(self: Utils) handles.AppId {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetAppID orelse return .invalid;
        return handles.AppId.fromInt(func(self.raw));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getIpCountry(self: Utils) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetIPCountry orelse return "";
        const ptr = func(self.raw) orelse return "";
        return std.mem.span(ptr);
    }

    pub fn isRunningOnSteamDeck(self: Utils) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_IsSteamRunningOnSteamDeck orelse return false;
        return func(self.raw);
    }

    pub fn showGamepadTextInput(self: Utils, options: GamepadTextInputOptions) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_ShowGamepadTextInput orelse return false;
        const existing: ?[*:0]const u8 = if (options.existing_text) |txt| txt.ptr else null;
        return func(
            self.raw,
            options.mode,
            options.line_mode,
            options.description.ptr,
            options.max_chars,
            existing,
        );
    }

    pub fn getEnteredGamepadTextLength(self: Utils) usize {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetEnteredGamepadTextLength orelse return 0;
        return @intCast(func(self.raw));
    }

    /// Copies entered gamepad text into caller-owned buf. Returns error.BufferTooSmall if buf cannot hold text plus NUL.
    pub fn getEnteredGamepadTextInput(self: Utils, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUtils_GetEnteredGamepadTextInput orelse return error.NotAvailable;

        const required = self.getEnteredGamepadTextLength();
        if (required == 0) return buf[0..0];
        if (buf.len < required) return error.BufferTooSmall;

        if (!func(self.raw, @ptrCast(buf.ptr), @intCast(buf.len))) {
            return error.Fail;
        }

        const text_len = std.mem.sliceTo(buf[0..required], 0).len;
        return buf[0..text_len];
    }

    /// Allocates a buffer for the entered gamepad text. Caller owns the returned slice.
    pub fn getEnteredGamepadTextInputAlloc(
        self: Utils,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const required = self.getEnteredGamepadTextLength();
        if (required == 0) return allocator.alloc(u8, 0);

        const buf = try allocator.alloc(u8, required);
        errdefer allocator.free(buf);

        const slice = try self.getEnteredGamepadTextInput(buf);
        if (slice.len < buf.len) {
            return allocator.realloc(buf, slice.len) catch slice;
        }
        return slice;
    }
};
