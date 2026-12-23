const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Inventory = struct {
    raw: *raw.ISteamInventory,
    backend: *const Backend,

    pub fn getResultStatus(self: Inventory, result_handle: handles.InventoryResult) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultStatus orelse return error.NotAvailable;
        try errors.resultToError(func(self.raw, result_handle.toInt()));
    }

    pub fn getAllItems(self: Inventory) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetAllItems orelse return error.NotAvailable;

        var raw_handle: raw.SteamInventoryResult_t = handles.InventoryResult.invalid.toInt();
        if (!func(self.raw, &raw_handle)) {
            return error.Fail;
        }

        const handle = handles.InventoryResult.fromInt(raw_handle);
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn destroyResult(self: Inventory, result_handle: handles.InventoryResult) void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_DestroyResult orelse return;
        func(self.raw, result_handle.toInt());
    }

    pub fn loadItemDefinitions(self: Inventory) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_LoadItemDefinitions orelse return error.NotAvailable;
        if (!func(self.raw)) {
            return error.Fail;
        }
    }

    /// Populates caller-owned buf with Steam item definition IDs. Returns error.BufferTooSmall if buf is too short.
    pub fn getItemDefinitionIds(
        self: Inventory,
        buf: []handles.ItemDefId,
    ) errors.SteamError![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionIDs orelse return error.NotAvailable;

        var count: u32 = @intCast(buf.len);
        const ptr: ?*raw.SteamItemDef_t = if (buf.len > 0) @ptrCast(buf.ptr) else null;

        if (!func(self.raw, ptr, &count)) {
            if (count > buf.len) return error.BufferTooSmall;
            return error.Fail;
        }

        return buf[0..@min(@as(usize, @intCast(count)), buf.len)];
    }

    /// Allocates and returns all item definition IDs. Caller owns the returned slice.
    pub fn getItemDefinitionIdsAlloc(
        self: Inventory,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionIDs orelse return error.NotAvailable;

        var count: u32 = 0;
        _ = func(self.raw, null, &count);
        if (count == 0) return allocator.alloc(handles.ItemDefId, 0);

        const buf = try allocator.alloc(handles.ItemDefId, count);
        errdefer allocator.free(buf);

        return self.getItemDefinitionIds(buf);
    }
};
