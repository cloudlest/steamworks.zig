const std = @import("std");
const Allocator = std.mem.Allocator;
const raw = @import("raw");
const errors = @import("../errors.zig");
const backend_mod = @import("../backend.zig");

pub const Backend = backend_mod.Backend;

pub const CloudFileInfo = struct {
    /// Points into Steam-owned memory and may be invalidated by subsequent Steam calls.
    name: []const u8,
    size_bytes: usize,
};

pub const FileIterator = struct {
    storage: RemoteStorage,
    index: usize,
    total: usize,

    pub fn next(self: *FileIterator) ?CloudFileInfo {
        if (self.index >= self.total) return null;

        const func = self.storage.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileNameAndSize orelse return null;

        var size: raw.int32 = 0;
        const name_ptr = func(self.storage.raw, @intCast(self.index), &size);
        self.index += 1;

        const ptr = name_ptr orelse return null;
        return .{
            .name = std.mem.span(ptr),
            .size_bytes = if (size > 0) @intCast(size) else 0,
        };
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

    pub fn fileWrite(self: RemoteStorage, name: [:0]const u8, data: []const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileWrite orelse return error.NotAvailable;

        if (!func(self.raw, name.ptr, @ptrCast(data.ptr), @intCast(data.len))) {
            return error.Fail;
        }
    }

    /// Reads file contents into caller-owned buf. Returns error.BufferTooSmall if buf cannot hold the entire file.
    pub fn fileRead(self: RemoteStorage, name: [:0]const u8, buf: []u8) errors.SteamError![]u8 {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileRead orelse return error.NotAvailable;

        const expected_size = self.getFileSize(name) orelse return error.FileNotFound;
        if (expected_size > buf.len) {
            return error.BufferTooSmall;
        }

        const bytes_read = func(self.raw, name.ptr, @ptrCast(buf.ptr), @intCast(buf.len));
        if (bytes_read < 0) {
            return error.Fail;
        }

        const count: usize = @intCast(bytes_read);
        return buf[0..@min(count, buf.len)];
    }

    /// Allocates an exact-sized buffer and reads the cloud file into it. Caller owns the returned slice.
    pub fn fileReadAlloc(
        self: RemoteStorage,
        allocator: Allocator,
        name: [:0]const u8,
    ) (errors.SteamError || Allocator.Error)![]u8 {
        const size = self.getFileSize(name) orelse return error.FileNotFound;
        const buf = try allocator.alloc(u8, size);
        errdefer allocator.free(buf);

        const slice = try self.fileRead(name, buf);
        if (slice.len < buf.len) {
            return allocator.realloc(buf, slice.len) catch slice;
        }
        return slice;
    }

    pub fn fileDelete(self: RemoteStorage, name: [:0]const u8) errors.SteamError!void {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileDelete orelse return error.NotAvailable;
        if (!func(self.raw, name.ptr)) {
            return error.Fail;
        }
    }

    pub fn fileExists(self: RemoteStorage, name: [:0]const u8) bool {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_FileExists orelse return false;
        return func(self.raw, name.ptr);
    }

    pub fn getFileSize(self: RemoteStorage, name: [:0]const u8) ?usize {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileSize orelse return null;
        const size = func(self.raw, name.ptr);
        if (size < 0) return null;
        return @intCast(size);
    }

    pub fn getFileCount(self: RemoteStorage) usize {
        const func = self.backend.vtable.SteamAPI_ISteamRemoteStorage_GetFileCount orelse return 0;
        const count = func(self.raw);
        if (count <= 0) return 0;
        return @intCast(count);
    }

    pub fn files(self: RemoteStorage) FileIterator {
        return .{
            .storage = self,
            .index = 0,
            .total = self.getFileCount(),
        };
    }
};
