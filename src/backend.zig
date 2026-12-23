const std = @import("std");
const builtin = @import("builtin");
const raw = @import("raw");
const errors = @import("errors.zig");
const DynLib = if (builtin.os.tag == .windows) WindowsDynLib else std.DynLib;

pub const DynLibError = error{
    SteamNotFound,
    MissingSymbol,
};

pub const required_client_symbols = [_][:0]const u8{
    "SteamAPI_InitFlat",
    "SteamAPI_Shutdown",
    "SteamAPI_GetHSteamPipe",
    "SteamAPI_GetHSteamUser",
    "SteamAPI_ManualDispatch_Init",
    "SteamAPI_ManualDispatch_RunFrame",
    "SteamAPI_ManualDispatch_GetNextCallback",
    "SteamAPI_ManualDispatch_FreeLastCallback",
    "SteamAPI_ManualDispatch_GetAPICallResult",
    "SteamInternal_CreateInterface",
};

pub const Backend = struct {
    vtable: raw.VTable,
    dynlib: ?DynLib = null,

    pub fn linked() Backend {
        if (!raw.has_extern_links) {
            @compileError("Backend.linked() requires -Ddynamic_load=false");
        }
        return .{
            .vtable = raw.linkedVTable(),
            .dynlib = null,
        };
    }

    pub fn fromVTable(vtable: raw.VTable) Backend {
        return .{
            .vtable = vtable,
            .dynlib = null,
        };
    }

    /// Loads the Steamworks shared library at runtime and populates the VTable via symbol lookup.
    /// Caller must call deinit() when finished to close the dynamic library handle.
    pub fn openDynLib(path_override: ?[]const u8) DynLibError!Backend {
        const lib_path = path_override orelse defaultLibraryName();
        var lib = DynLib.open(lib_path) catch return error.SteamNotFound;
        errdefer lib.close();

        var vtable: raw.VTable = .{};
        try populateVTableFromDynLib(&lib, &vtable);

        return .{
            .vtable = vtable,
            .dynlib = lib,
        };
    }

    pub fn deinit(self: *Backend) void {
        if (self.dynlib) |*lib| {
            lib.close();
            self.dynlib = null;
        }
    }

    pub fn lookupFn(self: *const Backend, comptime name: []const u8) !FieldFnType(name) {
        return @field(self.vtable, name) orelse error.NotAvailable;
    }

    pub fn requireInitFn(self: *const Backend, comptime name: []const u8) errors.InitError!FieldFnType(name) {
        return @field(self.vtable, name) orelse error.MissingSymbol;
    }
};

fn FieldFnType(comptime field_name: []const u8) type {
    @setEvalBranchQuota(500_000);
    const info = @typeInfo(raw.VTable).@"struct";
    inline for (info.field_names, info.field_types) |name, field_type| {
        if (std.mem.eql(u8, name, field_name)) {
            return @typeInfo(field_type).optional.child;
        }
    }
    @compileError("Unknown Steamworks VTable symbol: " ++ field_name);
}

fn defaultLibraryName() []const u8 {
    return switch (builtin.os.tag) {
        .linux => "libsteam_api.so",
        .macos => "@loader_path/libsteam_api.dylib",
        .windows => "steam_api64.dll",
        else => "libsteam_api.so",
    };
}

fn populateVTableFromDynLib(lib: *DynLib, vtable: *raw.VTable) DynLibError!void {
    @setEvalBranchQuota(500_000);
    const info = @typeInfo(raw.VTable).@"struct";

    inline for (info.field_names, info.field_types) |field_name, field_type| {
        const fn_ptr_type = @typeInfo(field_type).optional.child;
        const resolved = lib.lookup(fn_ptr_type, field_name);
        @field(vtable, field_name) = resolved;

        if (comptime isRequiredClientSymbol(field_name)) {
            if (resolved == null) {
                return error.MissingSymbol;
            }
        }
    }
}

fn isRequiredClientSymbol(comptime name: []const u8) bool {
    inline for (required_client_symbols) |req| {
        if (std.mem.eql(u8, name, req)) return true;
    }
    return false;
}

const WindowsDynLib = struct {
    const windows = std.os.windows;
    const search_default_dirs = 0x00001000;
    const search_dll_load_dir = 0x00000100;

    handle: windows.HMODULE,

    extern "kernel32" fn LoadLibraryExW([*:0]const u16, ?windows.HANDLE, windows.DWORD) callconv(.winapi) ?windows.HMODULE;
    extern "kernel32" fn GetProcAddress(windows.HMODULE, [*:0]const u8) callconv(.winapi) ?windows.FARPROC;
    extern "kernel32" fn FreeLibrary(windows.HMODULE) callconv(.winapi) windows.BOOL;

    fn open(path: []const u8) !WindowsDynLib {
        if (std.mem.indexOfScalar(u8, path, 0) != null) return error.SteamNotFound;
        const allocator = std.heap.page_allocator;
        const wide_path = try std.unicode.wtf8ToWtf16LeAllocZ(allocator, path);
        defer allocator.free(wide_path);
        std.mem.replaceScalar(u16, wide_path, '/', '\\');

        const flags: windows.DWORD = if (std.fs.path.isAbsoluteWindows(path))
            search_default_dirs | search_dll_load_dir
        else
            search_default_dirs;
        return .{ .handle = LoadLibraryExW(wide_path.ptr, null, flags) orelse return error.SteamNotFound };
    }

    fn lookup(self: *const WindowsDynLib, comptime T: type, name: [:0]const u8) ?T {
        return @ptrCast(GetProcAddress(self.handle, name.ptr) orelse return null);
    }

    fn close(self: *const WindowsDynLib) void {
        _ = FreeLibrary(self.handle);
    }
};
