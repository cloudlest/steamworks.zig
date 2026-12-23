const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const handles = @import("../handles.zig");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const Quota = struct {
    total_bytes: u64,
    available_bytes: u64,
};

pub const FileEntry = struct {
    /// Name slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    name: []const u8,
    size_bytes: usize,
};

pub const FileIterator = struct {
    storage: RemoteStorage,
    index: usize,
    total: usize,

    pub fn next(self: *FileIterator) ?FileEntry {
        if (self.index >= self.total) return null;
        const entry = self.storage.getFileNameAndSize(self.index) orelse return null;
        self.index += 1;
        return entry;
    }

    pub fn len(self: FileIterator) usize {
        return self.total;
    }

    pub fn reset(self: *FileIterator) void {
        self.index = 0;
    }
};

pub const RemoteStorage = struct {
    raw: *raw.ISteamRemoteStorage,
    backend: *const Backend,

    pub fn fileWrite(self: RemoteStorage, file_name: [:0]const u8, data: []const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileWrite orelse return error.NotAvailable;
        const data_ptr: ?*const anyopaque = if (data.len > 0) @ptrCast(data.ptr) else null;
        if (!func(self.raw, file_name.ptr, data_ptr, try errors.usizeToCInt(data.len))) {
            return error.Fail;
        }
    }

    /// Reads up to buf.len bytes from Steam Cloud into caller-owned buf and returns the populated slice.
    pub fn fileRead(self: RemoteStorage, file_name: [:0]const u8, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileRead orelse return error.NotAvailable;
        const data_ptr: ?*anyopaque = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        const read_bytes = func(self.raw, file_name.ptr, data_ptr, try errors.usizeToCInt(buf.len));
        if (read_bytes < 0) return error.Fail;
        const count: usize = @intCast(read_bytes);
        if (count > buf.len) return error.BufferTooSmall;
        return buf[0..count];
    }

    /// Allocates and reads the entire Steam Cloud file. Caller owns the returned slice.
    pub fn fileReadAlloc(
        self: RemoteStorage,
        allocator: Allocator,
        file_name: [:0]const u8,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const size = self.getFileSize(file_name);
        if (size == 0) {
            if (!self.fileExists(file_name)) return error.FileNotFound;
            return allocator.alloc(u8, 0);
        }

        const buf = try allocator.alloc(u8, size);
        errdefer allocator.free(buf);

        const slice = try self.fileRead(file_name, buf);
        return allocator.realloc(buf, slice.len) catch slice;
    }

    pub fn fileWriteAsync(
        self: RemoteStorage,
        file_name: [:0]const u8,
        data: []const u8,
    ) errors.SteamError!handles.ApiCall(raw.RemoteStorageFileWriteAsyncComplete_t) {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileWriteAsync orelse return error.NotAvailable;
        const data_ptr: ?*const anyopaque = if (data.len > 0) @ptrCast(data.ptr) else null;
        const call = handles.ApiCall(raw.RemoteStorageFileWriteAsyncComplete_t).fromInt(
            func(self.raw, file_name.ptr, data_ptr, try errors.usizeToU32(data.len)),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn fileReadAsync(
        self: RemoteStorage,
        file_name: [:0]const u8,
        offset: u32,
        bytes_to_read: u32,
    ) errors.SteamError!handles.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t) {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileReadAsync orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t).fromInt(
            func(self.raw, file_name.ptr, offset, bytes_to_read),
        );
        if (!call.isValid()) return error.Fail;
        return call;
    }

    /// Copies the requested number of bytes from a completed async read into buf.
    pub fn fileReadAsyncComplete(
        self: RemoteStorage,
        read_call: handles.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t),
        buf: []u8,
    ) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileReadAsyncComplete orelse return error.NotAvailable;
        const bytes_to_read = try errors.usizeToU32(buf.len);
        const buffer_ptr: ?*anyopaque = if (buf.len > 0) @ptrCast(buf.ptr) else null;
        if (!func(self.raw, read_call.toInt(), buffer_ptr, bytes_to_read)) {
            return error.Fail;
        }
        return buf;
    }

    /// Copies the bytes reported by a completed async read into caller-owned buf.
    pub fn fileReadAsyncCompleteResult(
        self: RemoteStorage,
        read_call: handles.ApiCall(raw.RemoteStorageFileReadAsyncComplete_t),
        completion: raw.RemoteStorageFileReadAsyncComplete_t,
        buf: []u8,
    ) errors.SteamError![]u8 {
        if (completion.m_hFileReadAsync != read_call.toInt()) return error.InvalidParam;
        try errors.resultToError(completion.m_eResult);
        const read_len: usize = completion.m_cubRead;
        if (read_len > buf.len) return error.BufferTooSmall;

        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileReadAsyncComplete orelse return error.NotAvailable;
        const buffer_ptr: ?*anyopaque = if (read_len > 0) @ptrCast(buf.ptr) else null;
        if (!func(self.raw, read_call.toInt(), buffer_ptr, completion.m_cubRead)) return error.Fail;
        return buf[0..read_len];
    }

    pub fn fileForget(self: RemoteStorage, file_name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileForget orelse return error.NotAvailable;
        if (!func(self.raw, file_name.ptr)) return error.Fail;
    }

    pub fn fileDelete(self: RemoteStorage, file_name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileDelete orelse return error.NotAvailable;
        if (!func(self.raw, file_name.ptr)) return error.Fail;
    }

    pub fn fileShare(
        self: RemoteStorage,
        file_name: [:0]const u8,
    ) errors.SteamError!handles.ApiCall(raw.RemoteStorageFileShareResult_t) {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileShare orelse return error.NotAvailable;
        const call = handles.ApiCall(raw.RemoteStorageFileShareResult_t).fromInt(func(self.raw, file_name.ptr));
        if (!call.isValid()) return error.Fail;
        return call;
    }

    pub fn fileExists(self: RemoteStorage, file_name: [:0]const u8) bool {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileExists orelse return false;
        return func(self.raw, file_name.ptr);
    }

    pub fn filePersisted(self: RemoteStorage, file_name: [:0]const u8) bool {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FilePersisted orelse return false;
        return func(self.raw, file_name.ptr);
    }

    pub fn getFileSize(self: RemoteStorage, file_name: [:0]const u8) usize {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileSize orelse return 0;
        const size = func(self.raw, file_name.ptr);
        if (size <= 0) return 0;
        return @intCast(size);
    }

    pub fn getFileTimestamp(self: RemoteStorage, file_name: [:0]const u8) i64 {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileTimestamp orelse return 0;
        return func(self.raw, file_name.ptr);
    }

    pub fn getFileCount(self: RemoteStorage) usize {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    /// Returned name slice points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    pub fn getFileNameAndSize(self: RemoteStorage, index: usize) ?FileEntry {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileNameAndSize orelse return null;
        const index_i32 = std.math.cast(c_int, index) orelse return null;
        var size: i32 = 0;
        const ptr = func(self.raw, index_i32, &size) orelse return null;
        return .{
            .name = std.mem.span(ptr),
            .size_bytes = if (size > 0) @intCast(size) else 0,
        };
    }

    pub fn files(self: RemoteStorage) FileIterator {
        return .{
            .storage = self,
            .index = 0,
            .total = self.getFileCount(),
        };
    }

    pub fn getQuota(self: RemoteStorage) errors.SteamError!Quota {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetQuota orelse return error.NotAvailable;
        var total: u64 = 0;
        var available: u64 = 0;
        if (!func(self.raw, &total, &available)) return error.Fail;
        return .{
            .total_bytes = total,
            .available_bytes = available,
        };
    }

    pub fn isCloudEnabledForAccount(self: RemoteStorage) bool {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_IsCloudEnabledForAccount orelse return false;
        return func(self.raw);
    }

    pub fn isCloudEnabledForApp(self: RemoteStorage) bool {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_IsCloudEnabledForApp orelse return false;
        return func(self.raw);
    }

    pub fn setCloudEnabledForApp(self: RemoteStorage, enabled: bool) void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_SetCloudEnabledForApp orelse return;
        func(self.raw, enabled);
    }

    pub fn beginFileWriteBatch(self: RemoteStorage) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_BeginFileWriteBatch orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }

    pub fn endFileWriteBatch(self: RemoteStorage) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_EndFileWriteBatch orelse return error.NotAvailable;
        if (!func(self.raw)) return error.Fail;
    }
};
