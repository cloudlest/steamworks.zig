const std = @import("std");
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Input = struct {
    pub const max_controllers: usize = 16;
    raw: *raw.ISteamInput,
    backend: *const Backend,

    pub fn init(self: Input, explicitly_call_run_frame: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_Init orelse return error.NotAvailable;
        if (!func(self.raw, explicitly_call_run_frame)) return error.Fail;
    }

    pub fn shutdown(self: Input) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_Shutdown orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    pub fn setInputActionManifestFilePath(self: Input, manifest_path: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_SetInputActionManifestFilePath orelse return error.NotAvailable;
        if (!func(self.raw, manifest_path.ptr)) return error.Fail;
    }

    pub fn runFrame(self: Input) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_RunFrame orelse return;
        func(self.raw, false);
    }

    /// Writes connected controller handles into caller-owned out_buf (at least max_controllers entries).
    pub fn getConnectedControllers(self: Input, out_buf: []handles.InputHandle) errors.SteamError![]handles.InputHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetConnectedControllers orelse return error.NotAvailable;
        if (out_buf.len < max_controllers) return error.BufferTooSmall;
        var raw_handles: [max_controllers]raw.InputHandle_t = @splat(0);
        const count = func(self.raw, @ptrCast(&raw_handles));
        if (count <= 0) return out_buf[0..0];
        const n: usize = @min(@as(usize, @intCast(count)), max_controllers);
        for (0..n) |i| {
            out_buf[i] = handles.InputHandle.fromInt(raw_handles[i]);
        }
        return out_buf[0..n];
    }

    pub fn getActionSetHandle(self: Input, name: [:0]const u8) handles.ActionSetHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetActionSetHandle orelse return .invalid;
        return handles.ActionSetHandle.fromInt(func(self.raw, name.ptr));
    }

    pub fn activateActionSet(self: Input, controller: handles.InputHandle, action_set: handles.ActionSetHandle) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_ActivateActionSet orelse return;
        func(self.raw, controller.toInt(), action_set.toInt());
    }

    pub fn getCurrentActionSet(self: Input, controller: handles.InputHandle) handles.ActionSetHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetCurrentActionSet orelse return .invalid;
        return handles.ActionSetHandle.fromInt(func(self.raw, controller.toInt()));
    }

    pub fn activateActionSetLayer(
        self: Input,
        controller: handles.InputHandle,
        action_set_layer: handles.ActionSetHandle,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_ActivateActionSetLayer orelse return;
        func(self.raw, controller.toInt(), action_set_layer.toInt());
    }

    pub fn deactivateActionSetLayer(
        self: Input,
        controller: handles.InputHandle,
        action_set_layer: handles.ActionSetHandle,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_DeactivateActionSetLayer orelse return;
        func(self.raw, controller.toInt(), action_set_layer.toInt());
    }

    pub fn deactivateAllActionSetLayers(self: Input, controller: handles.InputHandle) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_DeactivateAllActionSetLayers orelse return;
        func(self.raw, controller.toInt());
    }

    pub fn getDigitalActionHandle(self: Input, name: [:0]const u8) handles.DigitalActionHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetDigitalActionHandle orelse return .invalid;
        return handles.DigitalActionHandle.fromInt(func(self.raw, name.ptr));
    }

    pub fn getDigitalActionData(
        self: Input,
        controller: handles.InputHandle,
        action: handles.DigitalActionHandle,
    ) raw.InputDigitalActionData_t {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetDigitalActionData orelse return std.mem.zeroes(raw.InputDigitalActionData_t);
        return func(self.raw, controller.toInt(), action.toInt());
    }

    pub fn getAnalogActionHandle(self: Input, name: [:0]const u8) handles.AnalogActionHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetAnalogActionHandle orelse return .invalid;
        return handles.AnalogActionHandle.fromInt(func(self.raw, name.ptr));
    }

    pub fn getAnalogActionData(
        self: Input,
        controller: handles.InputHandle,
        action: handles.AnalogActionHandle,
    ) raw.InputAnalogActionData_t {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetAnalogActionData orelse return std.mem.zeroes(raw.InputAnalogActionData_t);
        return func(self.raw, controller.toInt(), action.toInt());
    }

    pub fn stopAnalogActionMomentum(
        self: Input,
        controller: handles.InputHandle,
        action: handles.AnalogActionHandle,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_StopAnalogActionMomentum orelse return;
        func(self.raw, controller.toInt(), action.toInt());
    }

    pub fn getMotionData(self: Input, controller: handles.InputHandle) raw.InputMotionData_t {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetMotionData orelse return std.mem.zeroes(raw.InputMotionData_t);
        return func(self.raw, controller.toInt());
    }

    pub fn triggerVibration(self: Input, controller: handles.InputHandle, left_speed: u16, right_speed: u16) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_TriggerVibration orelse return;
        func(self.raw, controller.toInt(), left_speed, right_speed);
    }

    pub fn triggerVibrationExtended(
        self: Input,
        controller: handles.InputHandle,
        left_speed: u16,
        right_speed: u16,
        left_trigger_speed: u16,
        right_trigger_speed: u16,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_TriggerVibrationExtended orelse return;
        func(self.raw, controller.toInt(), left_speed, right_speed, left_trigger_speed, right_trigger_speed);
    }

    pub fn triggerSimpleHapticEvent(
        self: Input,
        controller: handles.InputHandle,
        location: raw.EControllerHapticLocation,
        intensity: u8,
        gain_db: i8,
        other_intensity: u8,
        other_gain_db: i8,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_TriggerSimpleHapticEvent orelse return;
        // Steamworks declares nGainDB/nOtherGainDB as C `char` (two's-complement dB delta).
        func(self.raw, controller.toInt(), location, intensity, @bitCast(gain_db), other_intensity, @bitCast(other_gain_db));
    }

    pub fn setLedColor(
        self: Input,
        controller: handles.InputHandle,
        r: u8,
        g: u8,
        b: u8,
        flags: u32,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_SetLEDColor orelse return;
        func(self.raw, controller.toInt(), r, g, b, flags);
    }

    pub fn showBindingPanel(self: Input, controller: handles.InputHandle) bool {
        const func = self.backend.vtable.SteamAPI_ISteamInput_ShowBindingPanel orelse return false;
        return func(self.raw, controller.toInt());
    }

    pub fn getInputTypeForHandle(self: Input, controller: handles.InputHandle) raw.ESteamInputType {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetInputTypeForHandle orelse return .k_ESteamInputType_Unknown;
        return func(self.raw, controller.toInt());
    }

    pub fn getControllerForGamepadIndex(self: Input, index: i32) handles.InputHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetControllerForGamepadIndex orelse return .invalid;
        return handles.InputHandle.fromInt(func(self.raw, @intCast(index)));
    }

    pub fn getGamepadIndexForController(self: Input, controller: handles.InputHandle) i32 {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetGamepadIndexForController orelse return -1;
        return @intCast(func(self.raw, controller.toInt()));
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getGlyphPngForActionOrigin(
        self: Input,
        origin: raw.EInputActionOrigin,
        size: raw.ESteamInputGlyphSize,
        flags: u32,
    ) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetGlyphPNGForActionOrigin orelse return "";
        const ptr = func(self.raw, origin, size, flags) orelse return "";
        return std.mem.span(ptr);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getGlyphSvgForActionOrigin(
        self: Input,
        origin: raw.EInputActionOrigin,
        flags: u32,
    ) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetGlyphSVGForActionOrigin orelse return "";
        const ptr = func(self.raw, origin, flags) orelse return "";
        return std.mem.span(ptr);
    }

    /// Returned slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getStringForActionOrigin(self: Input, origin: raw.EInputActionOrigin) []const u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetStringForActionOrigin orelse return "";
        const ptr = func(self.raw, origin) orelse return "";
        return std.mem.span(ptr);
    }
};
