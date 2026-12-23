const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const UGC = struct {
    raw: *raw.ISteamUGC,
    backend: *const Backend,

    pub fn createQueryAllRequestPage(
        self: UGC,
        query_type: raw.EUGCQuery,
        matching_type: raw.EUGCMatchingUGCType,
        creator_app_id: handles.AppId,
        consumer_app_id: handles.AppId,
        page: u32,
    ) handles.UgcQueryHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage orelse return .invalid;
        return handles.UgcQueryHandle.fromInt(func(
            self.raw,
            query_type,
            matching_type,
            creator_app_id.toInt(),
            consumer_app_id.toInt(),
            page,
        ));
    }

    pub fn sendQueryRequest(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
    ) handles.ApiCall(raw.SteamUGCQueryCompleted_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SendQueryUGCRequest orelse return .invalid;
        return handles.ApiCall(raw.SteamUGCQueryCompleted_t).fromInt(func(self.raw, query_handle.toInt()));
    }

    pub fn releaseQueryRequest(self: UGC, query_handle: handles.UgcQueryHandle) bool {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_ReleaseQueryUGCRequest orelse return false;
        return func(self.raw, query_handle.toInt());
    }

    pub fn getNumSubscribedItems(self: UGC) usize {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetNumSubscribedItems orelse return 0;
        return @intCast(func(self.raw));
    }

    /// Writes subscribed item IDs into caller-owned buf and returns the populated slice.
    pub fn getSubscribedItems(
        self: UGC,
        buf: []handles.PublishedFileId,
    ) errors.SteamError![]handles.PublishedFileId {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetSubscribedItems orelse return error.NotAvailable;
        if (buf.len == 0) return buf[0..0];

        const count = func(self.raw, @ptrCast(buf.ptr), @intCast(buf.len));
        return buf[0..@min(@as(usize, @intCast(count)), buf.len)];
    }

    /// Allocates and returns all subscribed item IDs. Caller owns the returned slice.
    pub fn getSubscribedItemsAlloc(
        self: UGC,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]handles.PublishedFileId {
        const total = self.getNumSubscribedItems();
        if (total == 0) return allocator.alloc(handles.PublishedFileId, 0);

        const buf = try allocator.alloc(handles.PublishedFileId, total);
        errdefer allocator.free(buf);

        const populated = try self.getSubscribedItems(buf);
        if (populated.len < buf.len) {
            return allocator.realloc(buf, populated.len) catch populated;
        }
        return populated;
    }
};
