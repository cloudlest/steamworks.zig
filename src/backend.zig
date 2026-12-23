const std = @import("std");
const builtin = @import("builtin");
const raw = @import("raw");
const errors = @import("errors.zig");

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
    dynlib: ?LibraryHandle = null,

    const LibraryHandle = if (builtin.os.tag == .windows)
        *anyopaque
    else
        std.DynLib;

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
        if (builtin.os.tag == .windows) {
            return error.SteamNotFound;
        }

        const lib_path = path_override orelse defaultLibraryName();
        var lib = std.DynLib.open(lib_path) catch return error.SteamNotFound;
        errdefer lib.close();

        var vtable: raw.VTable = .{};
        try populateVTableFromDynLib(&lib, &vtable);

        return .{
            .vtable = vtable,
            .dynlib = lib,
        };
    }

    pub fn deinit(self: *Backend) void {
        if (builtin.os.tag != .windows) {
            if (self.dynlib) |*lib| {
                lib.close();
                self.dynlib = null;
            }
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
    @setEvalBranchQuota(100_000);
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
        .macos => "libsteam_api.dylib",
        .windows => "steam_api64.dll",
        else => "libsteam_api.so",
    };
}

fn populateVTableFromDynLib(lib: *std.DynLib, vtable: *raw.VTable) DynLibError!void {
    @setEvalBranchQuota(100_000);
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
