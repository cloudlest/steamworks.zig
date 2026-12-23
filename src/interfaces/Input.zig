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
        if (!func(self.raw, explicitly_call_run_frame)) {
            return error.Fail;
        }
    }

    pub fn shutdown(self: Input) bool {
        const func = self.backend.vtable.SteamAPI_ISteamInput_Shutdown orelse return false;
        return func(self.raw);
    }

    pub fn runFrame(self: Input) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_RunFrame orelse return;
        func(self.raw, false);
    }

    /// Populates caller-provided buffer (at least max_controllers entries recommended) with connected handles.
    pub fn getConnectedControllers(
        self: Input,
        buf: []handles.InputHandle,
    ) errors.SteamError![]handles.InputHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetConnectedControllers orelse return error.NotAvailable;
        if (buf.len < max_controllers) return error.BufferTooSmall;

        var raw_handles: [max_controllers]raw.InputHandle_t = @splat(0);
        const count_raw = func(self.raw, &raw_handles[0]);
        if (count_raw <= 0) return buf[0..0];

        const count: usize = @min(@as(usize, @intCast(count_raw)), max_controllers);
        for (0..count) |i| {
            buf[i] = handles.InputHandle.fromInt(raw_handles[i]);
        }
        return buf[0..count];
    }

    pub fn getActionSetHandle(self: Input, name: [:0]const u8) handles.ActionSetHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetActionSetHandle orelse return .invalid;
        return handles.ActionSetHandle.fromInt(func(self.raw, name.ptr));
    }

    pub fn activateActionSet(
        self: Input,
        controller: handles.InputHandle,
        action_set: handles.ActionSetHandle,
    ) void {
        const func = self.backend.vtable.SteamAPI_ISteamInput_ActivateActionSet orelse return;
        func(self.raw, controller.toInt(), action_set.toInt());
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
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetDigitalActionData orelse {
            return .{ .bState = false, .bActive = false };
        };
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
        const func = self.backend.vtable.SteamAPI_ISteamInput_GetAnalogActionData orelse {
            return .{ .eMode = 0, .x = 0, .y = 0, .bActive = false };
        };
        return func(self.raw, controller.toInt(), action.toInt());
    }
};
