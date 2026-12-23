const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const ItemUpdateProgress = struct {
    status: raw.EItemUpdateStatus,
    bytes_processed: u64,
    bytes_total: u64,
};

pub const ItemInstallInfo = struct {
    size_on_disk: u64,
    folder: []u8,
    timestamp: u32,
};

pub const ItemDownloadInfo = struct {
    bytes_downloaded: u64,
    bytes_total: u64,
};

pub const UGC = struct {
    raw: *raw.ISteamUGC,
    backend: *const Backend,

    pub fn createQueryUserUgcRequest(
        self: UGC,
        account_id: u32,
        list_type: raw.EUserUGCList,
        matching_type: raw.EUGCMatchingUGCType,
        sort_order: raw.EUserUGCListSortOrder,
        creator_app_id: handles.AppId,
        consumer_app_id: handles.AppId,
        page: u32,
    ) errors.SteamError!handles.UgcQueryHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_CreateQueryUserUGCRequest orelse return error.NotAvailable;
        const handle = handles.UgcQueryHandle.fromInt(func(
            self.raw,
            account_id,
            list_type,
            matching_type,
            sort_order,
            creator_app_id.toInt(),
            consumer_app_id.toInt(),
            page,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn createQueryAllUgcRequestPage(
        self: UGC,
        query_type: raw.EUGCQuery,
        matching_type: raw.EUGCMatchingUGCType,
        creator_app_id: handles.AppId,
        consumer_app_id: handles.AppId,
        page: u32,
    ) errors.SteamError!handles.UgcQueryHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_CreateQueryAllUGCRequestPage orelse return error.NotAvailable;
        const handle = handles.UgcQueryHandle.fromInt(func(
            self.raw,
            query_type,
            matching_type,
            creator_app_id.toInt(),
            consumer_app_id.toInt(),
            page,
        ));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn createQueryUgcDetailsRequest(
        self: UGC,
        file_ids: []handles.PublishedFileId,
    ) errors.SteamError!handles.UgcQueryHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest orelse return error.NotAvailable;
        const ptr: ?*raw.PublishedFileId_t = if (file_ids.len > 0) @ptrCast(file_ids.ptr) else null;
        const handle = handles.UgcQueryHandle.fromInt(func(self.raw, ptr, try errors.usizeToU32(file_ids.len)));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn sendQueryUgcRequest(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
    ) errors.SteamError!handles.ApiCall(raw.SteamUGCQueryCompleted_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SendQueryUGCRequest orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.SteamUGCQueryCompleted_t).fromInt(func(self.raw, query_handle.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getQueryUgcResult(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
        index: u32,
    ) errors.SteamError!raw.SteamUGCDetails_t {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetQueryUGCResult orelse return error.NotAvailable;
        var details: raw.SteamUGCDetails_t = std.mem.zeroes(raw.SteamUGCDetails_t);
        if (!func(self.raw, query_handle.toInt(), index, &details)) return error.Fail;
        return details;
    }

    /// Writes the preview URL for a query result into caller-owned buf.
    pub fn getQueryUgcPreviewUrl(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
        index: u32,
        buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetQueryUGCPreviewURL orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        if (!func(self.raw, query_handle.toInt(), index, @ptrCast(buf.ptr), try errors.usizeToU32(buf.len))) return error.Fail;
        return std.mem.sliceTo(buf, 0);
    }

    /// Writes metadata for a query result into caller-owned buf.
    pub fn getQueryUgcMetadata(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
        index: u32,
        buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetQueryUGCMetadata orelse return error.NotAvailable;
        if (buf.len == 0) return error.BufferTooSmall;
        if (!func(self.raw, query_handle.toInt(), index, @ptrCast(buf.ptr), try errors.usizeToU32(buf.len))) return error.Fail;
        return std.mem.sliceTo(buf, 0);
    }

    pub fn getQueryUgcStatistic(
        self: UGC,
        query_handle: handles.UgcQueryHandle,
        index: u32,
        stat_type: raw.EItemStatistic,
    ) errors.SteamError!u64 {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetQueryUGCStatistic orelse return error.NotAvailable;
        var value: u64 = 0;
        if (!func(self.raw, query_handle.toInt(), index, stat_type, &value)) return error.Fail;
        return value;
    }

    pub fn releaseQueryUgcRequest(self: UGC, query_handle: handles.UgcQueryHandle) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_ReleaseQueryUGCRequest orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt())) return error.Fail;
    }

    pub fn addRequiredTag(self: UGC, query_handle: handles.UgcQueryHandle, tag: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_AddRequiredTag orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), tag.ptr)) return error.Fail;
    }

    pub fn addExcludedTag(self: UGC, query_handle: handles.UgcQueryHandle, tag: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_AddExcludedTag orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), tag.ptr)) return error.Fail;
    }

    pub fn setSearchText(self: UGC, query_handle: handles.UgcQueryHandle, search_text: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetSearchText orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), search_text.ptr)) return error.Fail;
    }

    pub fn setReturnLongDescription(self: UGC, query_handle: handles.UgcQueryHandle, enabled: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetReturnLongDescription orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), enabled)) return error.Fail;
    }

    pub fn setReturnMetadata(self: UGC, query_handle: handles.UgcQueryHandle, enabled: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetReturnMetadata orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), enabled)) return error.Fail;
    }

    pub fn setReturnTotalOnly(self: UGC, query_handle: handles.UgcQueryHandle, enabled: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetReturnTotalOnly orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), enabled)) return error.Fail;
    }

    pub fn setAllowCachedResponse(self: UGC, query_handle: handles.UgcQueryHandle, max_age_seconds: u32) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetAllowCachedResponse orelse return error.NotAvailable;
        if (!func(self.raw, query_handle.toInt(), max_age_seconds)) return error.Fail;
    }

    pub fn createItem(
        self: UGC,
        consumer_app_id: handles.AppId,
        file_type: raw.EWorkshopFileType,
    ) errors.SteamError!handles.ApiCall(raw.CreateItemResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_CreateItem orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.CreateItemResult_t).fromInt(func(self.raw, consumer_app_id.toInt(), file_type));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn startItemUpdate(
        self: UGC,
        consumer_app_id: handles.AppId,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!handles.UgcUpdateHandle {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_StartItemUpdate orelse return error.NotAvailable;
        const handle = handles.UgcUpdateHandle.fromInt(func(self.raw, consumer_app_id.toInt(), file_id.toInt()));
        if (!handle.isValid()) return error.Fail;
        return handle;
    }

    pub fn setItemTitle(self: UGC, update_handle: handles.UgcUpdateHandle, title: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemTitle orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), title.ptr)) return error.Fail;
    }

    pub fn setItemDescription(self: UGC, update_handle: handles.UgcUpdateHandle, description: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemDescription orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), description.ptr)) return error.Fail;
    }

    pub fn setItemVisibility(
        self: UGC,
        update_handle: handles.UgcUpdateHandle,
        visibility: raw.ERemoteStoragePublishedFileVisibility,
    ) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemVisibility orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), visibility)) return error.Fail;
    }

    pub fn setItemContent(self: UGC, update_handle: handles.UgcUpdateHandle, content_folder: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemContent orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), content_folder.ptr)) return error.Fail;
    }

    pub fn setItemPreview(self: UGC, update_handle: handles.UgcUpdateHandle, preview_file: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemPreview orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), preview_file.ptr)) return error.Fail;
    }

    pub fn setItemMetadata(self: UGC, update_handle: handles.UgcUpdateHandle, metadata: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetItemMetadata orelse return error.NotAvailable;
        if (!func(self.raw, update_handle.toInt(), metadata.ptr)) return error.Fail;
    }

    pub fn submitItemUpdate(
        self: UGC,
        update_handle: handles.UgcUpdateHandle,
        change_note: ?[:0]const u8,
    ) errors.SteamError!handles.ApiCall(raw.SubmitItemUpdateResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SubmitItemUpdate orelse return error.NotAvailable;
        const note_ptr: ?[*:0]const u8 = if (change_note) |s| s.ptr else null;
        const call = handles.ApiCall(raw.SubmitItemUpdateResult_t).fromInt(func(self.raw, update_handle.toInt(), note_ptr));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getItemUpdateProgress(self: UGC, update_handle: handles.UgcUpdateHandle) errors.SteamError!ItemUpdateProgress {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetItemUpdateProgress orelse return error.NotAvailable;
        var processed: u64 = 0;
        var total: u64 = 0;
        const status = func(self.raw, update_handle.toInt(), &processed, &total);
        return .{
            .status = status,
            .bytes_processed = processed,
            .bytes_total = total,
        };
    }

    pub fn setUserItemVote(
        self: UGC,
        file_id: handles.PublishedFileId,
        vote_up: bool,
    ) errors.SteamError!handles.ApiCall(raw.SetUserItemVoteResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SetUserItemVote orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.SetUserItemVoteResult_t).fromInt(func(self.raw, file_id.toInt(), vote_up));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getUserItemVote(
        self: UGC,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!handles.ApiCall(raw.GetUserItemVoteResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetUserItemVote orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.GetUserItemVoteResult_t).fromInt(func(self.raw, file_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn subscribeItem(
        self: UGC,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!handles.ApiCall(raw.RemoteStorageSubscribePublishedFileResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_SubscribeItem orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.RemoteStorageSubscribePublishedFileResult_t).fromInt(func(self.raw, file_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn unsubscribeItem(
        self: UGC,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!handles.ApiCall(raw.RemoteStorageUnsubscribePublishedFileResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_UnsubscribeItem orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.RemoteStorageUnsubscribePublishedFileResult_t).fromInt(func(self.raw, file_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn getNumSubscribedItems(self: UGC) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetNumSubscribedItems orelse return 0;
        return func(self.raw, false);
    }

    /// Writes subscribed Workshop item IDs into caller-owned out_buf and returns the populated slice.
    pub fn getSubscribedItems(self: UGC, out_buf: []handles.PublishedFileId) errors.SteamError![]handles.PublishedFileId {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetSubscribedItems orelse return error.NotAvailable;
        if (out_buf.len == 0) {
            if (self.getNumSubscribedItems() > 0) return error.BufferTooSmall;
            return out_buf[0..0];
        }
        const raw_ptr: *raw.PublishedFileId_t = @ptrCast(out_buf.ptr);
        const count = func(self.raw, raw_ptr, try errors.usizeToU32(out_buf.len), false);
        const n: usize = @intCast(count);
        if (n > out_buf.len) return error.BufferTooSmall;
        return out_buf[0..n];
    }

    /// Allocates and returns all subscribed Workshop item IDs. Caller owns the returned slice.
    pub fn getSubscribedItemsAlloc(
        self: UGC,
        allocator: Allocator,
    ) (errors.SteamError || Allocator.Error)![]handles.PublishedFileId {
        const total = self.getNumSubscribedItems();
        if (total == 0) return allocator.alloc(handles.PublishedFileId, 0);
        const buf = try allocator.alloc(handles.PublishedFileId, total);
        errdefer allocator.free(buf);
        const used = try self.getSubscribedItems(buf);
        return allocator.realloc(buf, used.len) catch used;
    }

    pub fn getItemState(self: UGC, file_id: handles.PublishedFileId) u32 {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetItemState orelse return 0;
        return func(self.raw, file_id.toInt());
    }

    /// Writes the Workshop item install directory into caller-owned folder_buf and returns install metadata.
    pub fn getItemInstallInfo(
        self: UGC,
        file_id: handles.PublishedFileId,
        folder_buf: []u8,
    ) errors.SteamError!ItemInstallInfo {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetItemInstallInfo orelse return error.NotAvailable;
        if (folder_buf.len == 0) return error.BufferTooSmall;
        var size_on_disk: u64 = 0;
        var timestamp: u32 = 0;
        if (!func(
            self.raw,
            file_id.toInt(),
            &size_on_disk,
            @ptrCast(folder_buf.ptr),
            try errors.usizeToU32(folder_buf.len),
            &timestamp,
        )) {
            return error.Fail;
        }
        return .{
            .size_on_disk = size_on_disk,
            .folder = std.mem.sliceTo(folder_buf, 0),
            .timestamp = timestamp,
        };
    }

    pub fn getItemDownloadInfo(self: UGC, file_id: handles.PublishedFileId) ?ItemDownloadInfo {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_GetItemDownloadInfo orelse return null;
        var downloaded: u64 = 0;
        var total: u64 = 0;
        if (!func(self.raw, file_id.toInt(), &downloaded, &total)) return null;
        return .{
            .bytes_downloaded = downloaded,
            .bytes_total = total,
        };
    }

    pub fn downloadItem(self: UGC, file_id: handles.PublishedFileId, high_priority: bool) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_DownloadItem orelse return error.NotAvailable;
        if (!func(self.raw, file_id.toInt(), high_priority)) return error.Fail;
    }

    pub fn deleteItem(
        self: UGC,
        file_id: handles.PublishedFileId,
    ) errors.SteamError!handles.ApiCall(raw.DeleteItemResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamUGC_DeleteItem orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.DeleteItemResult_t).fromInt(func(self.raw, file_id.toInt()));
        if (!call.isValid()) return error.Fail;
        return call;
    }
};
