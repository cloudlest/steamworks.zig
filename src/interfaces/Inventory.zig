const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const ItemPrice = struct {
    current_price: u64,
    base_price: u64,
};

pub const Inventory = struct {
    raw: *raw.ISteamInventory,
    backend: *const Backend,

    pub fn getResultStatus(self: Inventory, result: handles.InventoryResult) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultStatus orelse return error.NotAvailable;
        try errors.resultToError(func(self.raw, result.toInt()));
    }

    /// Writes item details for result into caller-owned out_buf and returns the populated slice.
    pub fn getResultItems(
        self: Inventory,
        result: handles.InventoryResult,
        out_buf: []raw.SteamItemDetails_t,
    ) errors.SteamError![]raw.SteamItemDetails_t {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultItems orelse return error.NotAvailable;
        var count: u32 = try errors.usizeToU32(out_buf.len);
        const ptr: ?*raw.SteamItemDetails_t = if (out_buf.len > 0) @ptrCast(out_buf.ptr) else null;
        if (!func(self.raw, result.toInt(), ptr, &count)) {
            if (count > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (count > out_buf.len) return error.BufferTooSmall;
        return out_buf[0..count];
    }

    /// Allocates and returns item details for result. Caller owns the returned slice.
    pub fn getResultItemsAlloc(
        self: Inventory,
        allocator: Allocator,
        result: handles.InventoryResult,
    ) (errors.SteamError || Allocator.Error)![]raw.SteamItemDetails_t {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultItems orelse return error.NotAvailable;
        var count: u32 = 0;
        if (!func(self.raw, result.toInt(), null, &count)) return error.Fail;
        if (count == 0) return allocator.alloc(raw.SteamItemDetails_t, 0);
        const buf = try allocator.alloc(raw.SteamItemDetails_t, count);
        errdefer allocator.free(buf);
        const items = try self.getResultItems(result, buf);
        return allocator.realloc(buf, items.len) catch items;
    }

    /// Writes a dynamic property value for an item in result into caller-owned out_buf.
    pub fn getResultItemProperty(
        self: Inventory,
        result: handles.InventoryResult,
        item_index: u32,
        property_name: ?[:0]const u8,
        out_buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultItemProperty orelse return error.NotAvailable;
        if (out_buf.len == 0) return error.BufferTooSmall;
        var size: u32 = try errors.usizeToU32(out_buf.len);
        const prop_ptr: ?[*:0]const u8 = if (property_name) |s| s.ptr else null;
        if (!func(self.raw, result.toInt(), item_index, prop_ptr, @ptrCast(out_buf.ptr), &size)) {
            if (size > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (size > out_buf.len) return error.TruncatedPayload;
        return std.mem.sliceTo(out_buf[0..size], 0);
    }

    /// Allocates and reads an inventory item property. Caller owns the returned slice.
    pub fn getResultItemPropertyAlloc(
        self: Inventory,
        allocator: Allocator,
        result: handles.InventoryResult,
        item_index: u32,
        property_name: ?[:0]const u8,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultItemProperty orelse return error.NotAvailable;
        const prop_ptr: ?[*:0]const u8 = if (property_name) |s| s.ptr else null;
        var size: u32 = 0;
        if (!func(self.raw, result.toInt(), item_index, prop_ptr, null, &size)) return error.Fail;
        if (size == 0) return allocator.alloc(u8, 0);

        const buf = try allocator.alloc(u8, size);
        errdefer allocator.free(buf);
        const value = try self.getResultItemProperty(result, item_index, property_name, buf);
        return allocator.realloc(buf, value.len) catch value;
    }

    pub fn getResultTimestamp(self: Inventory, result: handles.InventoryResult) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetResultTimestamp orelse return 0;
        return func(self.raw, result.toInt());
    }

    pub fn checkResultSteamId(
        self: Inventory,
        result: handles.InventoryResult,
        expected_steam_id: handles.SteamId,
    ) bool {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_CheckResultSteamID orelse return false;
        return func(self.raw, result.toInt(), expected_steam_id.toInt());
    }

    pub fn destroyResult(self: Inventory, result: handles.InventoryResult) void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_DestroyResult orelse return;
        func(self.raw, result.toInt());
    }

    pub fn getAllItems(self: Inventory) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetAllItems orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn getItemsById(
        self: Inventory,
        instance_ids: []const handles.ItemInstanceId,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemsByID orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        const ptr: ?*const raw.SteamItemInstanceID_t = if (instance_ids.len > 0) @ptrCast(instance_ids.ptr) else null;
        if (!func(self.raw, &raw_handle, ptr, try errors.usizeToU32(instance_ids.len))) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    /// Serializes an inventory result into caller-owned out_buf and returns the populated slice.
    pub fn serializeResult(
        self: Inventory,
        result: handles.InventoryResult,
        out_buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SerializeResult orelse return error.NotAvailable;
        var size: u32 = try errors.usizeToU32(out_buf.len);
        const ptr: ?*anyopaque = if (out_buf.len > 0) @ptrCast(out_buf.ptr) else null;
        if (!func(self.raw, result.toInt(), ptr, &size)) {
            if (size > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (size > out_buf.len) return error.BufferTooSmall;
        return out_buf[0..size];
    }

    /// Allocates and serializes an inventory result. Caller owns the returned slice.
    pub fn serializeResultAlloc(
        self: Inventory,
        allocator: Allocator,
        result: handles.InventoryResult,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SerializeResult orelse return error.NotAvailable;
        var size: u32 = 0;
        if (!func(self.raw, result.toInt(), null, &size)) return error.Fail;
        if (size == 0) return allocator.alloc(u8, 0);

        const buf = try allocator.alloc(u8, size);
        errdefer allocator.free(buf);
        const serialized = try self.serializeResult(result, buf);
        return allocator.realloc(buf, serialized.len) catch serialized;
    }

    pub fn deserializeResult(self: Inventory, buffer: []const u8) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_DeserializeResult orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        const buffer_ptr: ?*const anyopaque = if (buffer.len > 0) @ptrCast(buffer.ptr) else null;
        if (!func(self.raw, &raw_handle, buffer_ptr, try errors.usizeToU32(buffer.len), false)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn generateItems(
        self: Inventory,
        item_defs: []const handles.ItemDefId,
        quantities: ?[]const u32,
    ) errors.SteamError!handles.InventoryResult {
        if (quantities) |q| {
            if (q.len != item_defs.len) return error.InvalidParam;
        }
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GenerateItems orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        const defs_ptr: ?*const raw.SteamItemDef_t = if (item_defs.len > 0) @ptrCast(item_defs.ptr) else null;
        const qty_ptr: ?*const u32 = if (quantities) |q| (if (q.len > 0) @ptrCast(q.ptr) else null) else null;
        if (!func(self.raw, &raw_handle, defs_ptr, qty_ptr, try errors.usizeToU32(item_defs.len))) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn grantPromoItems(self: Inventory) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GrantPromoItems orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn addPromoItem(self: Inventory, item_def: handles.ItemDefId) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_AddPromoItem orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, item_def.toInt())) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn addPromoItems(
        self: Inventory,
        item_defs: []const handles.ItemDefId,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_AddPromoItems orelse return error.NotAvailable;
        const defs_ptr: ?*const raw.SteamItemDef_t = if (item_defs.len > 0) @ptrCast(item_defs.ptr) else null;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, defs_ptr, try errors.usizeToU32(item_defs.len))) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn consumeItem(
        self: Inventory,
        item_instance: handles.ItemInstanceId,
        quantity: u32,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_ConsumeItem orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, item_instance.toInt(), quantity)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn exchangeItems(
        self: Inventory,
        generate_defs: []const handles.ItemDefId,
        generate_quantities: []const u32,
        destroy_instances: []const handles.ItemInstanceId,
        destroy_quantities: []const u32,
    ) errors.SteamError!handles.InventoryResult {
        if (generate_defs.len != generate_quantities.len or destroy_instances.len != destroy_quantities.len) {
            return error.InvalidParam;
        }
        const func = self.backend.vtable.SteamAPI_ISteamInventory_ExchangeItems orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        const gen_defs_ptr: ?*const raw.SteamItemDef_t = if (generate_defs.len > 0) @ptrCast(generate_defs.ptr) else null;
        const gen_qty_ptr: ?*const u32 = if (generate_quantities.len > 0) @ptrCast(generate_quantities.ptr) else null;
        const des_inst_ptr: ?*const raw.SteamItemInstanceID_t = if (destroy_instances.len > 0) @ptrCast(destroy_instances.ptr) else null;
        const des_qty_ptr: ?*const u32 = if (destroy_quantities.len > 0) @ptrCast(destroy_quantities.ptr) else null;
        if (!func(
            self.raw,
            &raw_handle,
            gen_defs_ptr,
            gen_qty_ptr,
            try errors.usizeToU32(generate_defs.len),
            des_inst_ptr,
            des_qty_ptr,
            try errors.usizeToU32(destroy_instances.len),
        )) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn tradeItems(
        self: Inventory,
        trade_partner: handles.SteamId,
        give_instances: []const handles.ItemInstanceId,
        give_quantities: []const u32,
        get_instances: []const handles.ItemInstanceId,
        get_quantities: []const u32,
    ) errors.SteamError!handles.InventoryResult {
        if (give_instances.len != give_quantities.len or get_instances.len != get_quantities.len) {
            return error.InvalidParam;
        }
        const func = self.backend.vtable.SteamAPI_ISteamInventory_TradeItems orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        const give_ptr: ?*const raw.SteamItemInstanceID_t = if (give_instances.len > 0) @ptrCast(give_instances.ptr) else null;
        const give_quantity_ptr: ?*const u32 = if (give_quantities.len > 0) @ptrCast(give_quantities.ptr) else null;
        const get_ptr: ?*const raw.SteamItemInstanceID_t = if (get_instances.len > 0) @ptrCast(get_instances.ptr) else null;
        const get_quantity_ptr: ?*const u32 = if (get_quantities.len > 0) @ptrCast(get_quantities.ptr) else null;
        if (!func(
            self.raw,
            &raw_handle,
            trade_partner.toInt(),
            give_ptr,
            give_quantity_ptr,
            try errors.usizeToU32(give_instances.len),
            get_ptr,
            get_quantity_ptr,
            try errors.usizeToU32(get_instances.len),
        )) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn transferItemQuantity(
        self: Inventory,
        source_instance: handles.ItemInstanceId,
        quantity: u32,
        dest_instance: handles.ItemInstanceId,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_TransferItemQuantity orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, source_instance.toInt(), quantity, dest_instance.toInt())) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn sendItemDropHeartbeat(self: Inventory) void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SendItemDropHeartbeat orelse return;
        func(self.raw);
    }

    pub fn triggerItemDrop(
        self: Inventory,
        drop_list_def: handles.ItemDefId,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_TriggerItemDrop orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, drop_list_def.toInt())) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn loadItemDefinitions(self: Inventory) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_LoadItemDefinitions orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    /// Writes available item definition IDs into caller-owned out_buf and returns the populated slice.
    pub fn getItemDefinitionIds(
        self: Inventory,
        out_buf: []handles.ItemDefId,
    ) errors.SteamError![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionIDs orelse return error.NotAvailable;
        var count: u32 = try errors.usizeToU32(out_buf.len);
        const raw_ptr: ?*raw.SteamItemDef_t = if (out_buf.len > 0) @ptrCast(out_buf.ptr) else null;
        if (!func(self.raw, raw_ptr, &count)) {
            if (count > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (count > out_buf.len) return error.BufferTooSmall;
        return out_buf[0..count];
    }

    /// Allocates and returns all item definition IDs. Caller owns the returned slice.
    pub fn getItemDefinitionIdsAlloc(
        self: Inventory,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionIDs orelse return error.NotAvailable;
        var count: u32 = 0;
        if (!func(self.raw, null, &count)) return error.Fail;
        if (count == 0) return allocator.alloc(handles.ItemDefId, 0);
        const buf = try allocator.alloc(handles.ItemDefId, count);
        errdefer allocator.free(buf);
        const used = try self.getItemDefinitionIds(buf);
        return allocator.realloc(buf, used.len) catch used;
    }

    /// Writes a property of an item definition into caller-owned out_buf.
    pub fn getItemDefinitionProperty(
        self: Inventory,
        item_def: handles.ItemDefId,
        property_name: ?[:0]const u8,
        out_buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionProperty orelse return error.NotAvailable;
        if (out_buf.len == 0) return error.BufferTooSmall;
        var size: u32 = try errors.usizeToU32(out_buf.len);
        const prop_ptr: ?[*:0]const u8 = if (property_name) |s| s.ptr else null;
        if (!func(self.raw, item_def.toInt(), prop_ptr, @ptrCast(out_buf.ptr), &size)) {
            if (size > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (size > out_buf.len) return error.TruncatedPayload;
        return std.mem.sliceTo(out_buf[0..size], 0);
    }

    /// Allocates and reads an item definition property. Caller owns the returned slice.
    pub fn getItemDefinitionPropertyAlloc(
        self: Inventory,
        allocator: Allocator,
        item_def: handles.ItemDefId,
        property_name: ?[:0]const u8,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemDefinitionProperty orelse return error.NotAvailable;
        const prop_ptr: ?[*:0]const u8 = if (property_name) |s| s.ptr else null;
        var size: u32 = 0;
        if (!func(self.raw, item_def.toInt(), prop_ptr, null, &size)) return error.Fail;
        if (size == 0) return allocator.alloc(u8, 0);

        const buf = try allocator.alloc(u8, size);
        errdefer allocator.free(buf);
        const value = try self.getItemDefinitionProperty(item_def, property_name, buf);
        return allocator.realloc(buf, value.len) catch value;
    }

    pub fn requestEligiblePromoItemDefinitionIds(
        self: Inventory,
        steam_id: handles.SteamId,
    ) errors.SteamError!handles.ApiCall(raw.SteamInventoryEligiblePromoItemDefIDs_t) {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_RequestEligiblePromoItemDefinitionsIDs orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.SteamInventoryEligiblePromoItemDefIDs_t).fromInt(func(self.raw, steam_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    /// Writes eligible promotional item definition IDs into caller-owned out_buf.
    pub fn getEligiblePromoItemDefinitionIds(
        self: Inventory,
        steam_id: handles.SteamId,
        out_buf: []handles.ItemDefId,
    ) errors.SteamError![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetEligiblePromoItemDefinitionIDs orelse return error.NotAvailable;
        var count: u32 = try errors.usizeToU32(out_buf.len);
        const raw_ptr: ?*raw.SteamItemDef_t = if (out_buf.len > 0) @ptrCast(out_buf.ptr) else null;
        if (!func(self.raw, steam_id.toInt(), raw_ptr, &count)) {
            if (count > out_buf.len) return error.BufferTooSmall;
            return error.Fail;
        }
        if (count > out_buf.len) return error.BufferTooSmall;
        return out_buf[0..count];
    }

    /// Allocates all eligible promotional item definition IDs. Caller owns the returned slice.
    pub fn getEligiblePromoItemDefinitionIdsAlloc(
        self: Inventory,
        allocator: Allocator,
        steam_id: handles.SteamId,
    ) (errors.SteamError || Allocator.Error)![]handles.ItemDefId {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetEligiblePromoItemDefinitionIDs orelse return error.NotAvailable;
        var count: u32 = 0;
        if (!func(self.raw, steam_id.toInt(), null, &count)) return error.Fail;
        if (count == 0) return allocator.alloc(handles.ItemDefId, 0);
        const buf = try allocator.alloc(handles.ItemDefId, count);
        errdefer allocator.free(buf);
        const used = try self.getEligiblePromoItemDefinitionIds(steam_id, buf);
        return allocator.realloc(buf, used.len) catch used;
    }

    pub fn requestPrices(self: Inventory) errors.SteamError!handles.ApiCall(raw.SteamInventoryRequestPricesResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_RequestPrices orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.SteamInventoryRequestPricesResult_t).fromInt(func(self.raw));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getNumItemsWithPrices(self: Inventory) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetNumItemsWithPrices orelse return 0;
        return func(self.raw);
    }

    pub fn getItemsWithPrices(
        self: Inventory,
        item_defs: []handles.ItemDefId,
        current_prices: []u64,
        base_prices: []u64,
    ) errors.SteamError!void {
        if (item_defs.len != current_prices.len or item_defs.len != base_prices.len) return error.InvalidParam;
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemsWithPrices orelse return error.NotAvailable;
        const defs_ptr: ?*raw.SteamItemDef_t = if (item_defs.len > 0) @ptrCast(item_defs.ptr) else null;
        const current_ptr: ?*u64 = if (current_prices.len > 0) @ptrCast(current_prices.ptr) else null;
        const base_ptr: ?*u64 = if (base_prices.len > 0) @ptrCast(base_prices.ptr) else null;
        if (!func(self.raw, defs_ptr, current_ptr, base_ptr, try errors.usizeToU32(item_defs.len))) return error.Fail;
    }

    pub fn getItemPrice(self: Inventory, item_def: handles.ItemDefId) errors.SteamError!ItemPrice {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_GetItemPrice orelse return error.NotAvailable;
        var current: u64 = 0;
        var base: u64 = 0;
        if (!func(self.raw, item_def.toInt(), &current, &base)) return error.Fail;
        return .{
            .current_price = current,
            .base_price = base,
        };
    }

    pub fn startUpdateProperties(self: Inventory) errors.SteamError!handles.InventoryUpdateHandle {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_StartUpdateProperties orelse return error.NotAvailable;
        const handle = handles.InventoryUpdateHandle.fromInt(func(self.raw));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn removeProperty(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
        item_instance: handles.ItemInstanceId,
        property_name: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_RemoveProperty orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        if (!func(self.raw, update_handle.toInt(), item_instance.toInt(), property_name.ptr)) return error.Fail;
    }

    pub fn setPropertyString(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
        item_instance: handles.ItemInstanceId,
        property_name: [:0]const u8,
        property_value: [:0]const u8,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SetPropertyString orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        if (!func(self.raw, update_handle.toInt(), item_instance.toInt(), property_name.ptr, property_value.ptr)) return error.Fail;
    }

    pub fn setPropertyBool(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
        item_instance: handles.ItemInstanceId,
        property_name: [:0]const u8,
        value: bool,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SetPropertyBool orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        if (!func(self.raw, update_handle.toInt(), item_instance.toInt(), property_name.ptr, value)) return error.Fail;
    }

    pub fn setPropertyInt64(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
        item_instance: handles.ItemInstanceId,
        property_name: [:0]const u8,
        value: i64,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SetPropertyInt64 orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        if (!func(self.raw, update_handle.toInt(), item_instance.toInt(), property_name.ptr, value)) return error.Fail;
    }

    pub fn setPropertyFloat(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
        item_instance: handles.ItemInstanceId,
        property_name: [:0]const u8,
        value: f32,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SetPropertyFloat orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        if (!func(self.raw, update_handle.toInt(), item_instance.toInt(), property_name.ptr, value)) return error.Fail;
    }

    pub fn submitUpdateProperties(
        self: Inventory,
        update_handle: handles.InventoryUpdateHandle,
    ) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_SubmitUpdateProperties orelse return error.NotAvailable;
        if (!update_handle.isValid()) return error.InvalidParam;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, update_handle.toInt(), &raw_handle)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn inspectItem(self: Inventory, item_token: [:0]const u8) errors.SteamError!handles.InventoryResult {
        const func = self.backend.vtable.SteamAPI_ISteamInventory_InspectItem orelse return error.NotAvailable;
        var raw_handle: raw.SteamInventoryResult_t = -1;
        if (!func(self.raw, &raw_handle, item_token.ptr)) return error.Fail;
        const result = handles.InventoryResult.fromInt(raw_handle);
        if (!result.isValid()) return error.Fail;
        return result;
    }

    pub fn startPurchase(
        self: Inventory,
        item_defs: []const handles.ItemDefId,
        quantities: []const u32,
    ) errors.SteamError!handles.ApiCall(raw.SteamInventoryStartPurchaseResult_t) {
        if (item_defs.len != quantities.len) return error.InvalidParam;
        const func = self.backend.vtable.SteamAPI_ISteamInventory_StartPurchase orelse return error.NotAvailable;
        const defs_ptr: ?*const raw.SteamItemDef_t = if (item_defs.len > 0) @ptrCast(item_defs.ptr) else null;
        const qty_ptr: ?*const u32 = if (quantities.len > 0) @ptrCast(quantities.ptr) else null;
        const call = handles.ApiCall(raw.SteamInventoryStartPurchaseResult_t).fromInt(
            func(self.raw, defs_ptr, qty_ptr, try errors.usizeToU32(item_defs.len)),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }
};
