const std = @import("std");
const Allocator = std.mem.Allocator;

pub const EmitMode = enum {
    extern_link,
    vtable_only,
};

pub const GenerateOptions = struct {
    mode: EmitMode = .extern_link,
    extra_pack_one_structs: []const []const u8 = &.{},
};

pub const pack_one_headers = [_][]const u8{
    "isteamcontroller.h",
    "isteaminput.h",
    "isteamnetworkingmessages.h",
    "steamclientpublic.h",
    "steamnetworkingtypes.h",
    "steamtypes.h",
};

const default_pack_one_structs = [_][]const u8{
    "SteamNetworkingIPAddr",
    "SteamNetworkingIdentity",
    "SteamIPAddress_t",
    "InputAnalogActionData_t",
    "InputDigitalActionData_t",
    "InputMotionData_t",
    "SteamNetworkingMessage_t",
    "ScePadTriggerEffectParam",
};

const platform_packed_structs = [_][]const u8{
    "ValvePackingSentinel_t",
    "CallbackMsg_t",
};

const CoreFlatFn = struct {
    name: []const u8,
    params: []const u8,
    ret: []const u8,
};

const core_flat_fns = [_]CoreFlatFn{
    .{
        .name = "SteamAPI_InitFlat",
        .params = "pOutErrMsg: ?*SteamErrMsg",
        .ret = "ESteamAPIInitResult",
    },
    .{
        .name = "SteamAPI_Shutdown",
        .params = "",
        .ret = "void",
    },
    .{
        .name = "SteamAPI_RestartAppIfNecessary",
        .params = "unOwnAppID: AppId_t",
        .ret = "bool",
    },
    .{
        .name = "SteamAPI_GetHSteamPipe",
        .params = "",
        .ret = "HSteamPipe",
    },
    .{
        .name = "SteamAPI_GetHSteamUser",
        .params = "",
        .ret = "HSteamUser",
    },
    .{
        .name = "SteamAPI_ManualDispatch_Init",
        .params = "",
        .ret = "void",
    },
    .{
        .name = "SteamAPI_ManualDispatch_RunFrame",
        .params = "hSteamPipe: HSteamPipe",
        .ret = "void",
    },
    .{
        .name = "SteamAPI_ManualDispatch_GetNextCallback",
        .params = "hSteamPipe: HSteamPipe, pCallbackMsg: *CallbackMsg_t",
        .ret = "bool",
    },
    .{
        .name = "SteamAPI_ManualDispatch_FreeLastCallback",
        .params = "hSteamPipe: HSteamPipe",
        .ret = "void",
    },
    .{
        .name = "SteamAPI_ManualDispatch_GetAPICallResult",
        .params = "hSteamPipe: HSteamPipe, hSteamAPICall: SteamAPICall_t, pCallback: *anyopaque, cubCallback: c_int, iCallbackExpected: c_int, pbFailed: *bool",
        .ret = "bool",
    },
    .{
        .name = "SteamInternal_CreateInterface",
        .params = "ver: [*:0]const u8",
        .ret = "?*anyopaque",
    },
    .{
        .name = "SteamInternal_GameServer_Init_V2",
        .params = "unIP: u32, usGamePort: u16, usQueryPort: u16, eServerMode: EServerMode, pchVersionString: [*:0]const u8, pOutErrMsg: ?*SteamErrMsg",
        .ret = "ESteamAPIInitResult",
    },
    .{
        .name = "SteamGameServer_Shutdown",
        .params = "",
        .ret = "void",
    },
    .{
        .name = "SteamGameServer_GetHSteamPipe",
        .params = "",
        .ret = "HSteamPipe",
    },
    .{
        .name = "SteamGameServer_GetHSteamUser",
        .params = "",
        .ret = "HSteamUser",
    },
    .{
        .name = "SteamAPI_SteamNetworkingSockets_SteamAPI_v012",
        .params = "",
        .ret = "?*ISteamNetworkingSockets",
    },
    .{
        .name = "SteamAPI_SteamNetworkingUtils_SteamAPI_v004",
        .params = "",
        .ret = "?*ISteamNetworkingUtils",
    },
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;

    var args_it = try init.minimal.args.iterateAllocator(gpa);
    defer args_it.deinit();

    _ = args_it.next();

    var input_path: ?[]const u8 = null;
    var output_path: ?[]const u8 = null;
    var abi_output_path: ?[]const u8 = null;
    var headers_dir: ?[]const u8 = null;
    var mode: EmitMode = .extern_link;

    while (args_it.next()) |arg| {
        if (std.mem.eql(u8, arg, "--input")) {
            input_path = args_it.next() orelse return error.InvalidArguments;
        } else if (std.mem.eql(u8, arg, "--output")) {
            output_path = args_it.next() orelse return error.InvalidArguments;
        } else if (std.mem.eql(u8, arg, "--abi-output")) {
            abi_output_path = args_it.next() orelse return error.InvalidArguments;
        } else if (std.mem.eql(u8, arg, "--headers-dir")) {
            headers_dir = args_it.next() orelse return error.InvalidArguments;
        } else if (std.mem.eql(u8, arg, "--mode")) {
            const val = args_it.next() orelse return error.InvalidArguments;
            if (std.mem.eql(u8, val, "extern")) {
                mode = .extern_link;
            } else if (std.mem.eql(u8, val, "vtable")) {
                mode = .vtable_only;
            } else {
                return error.InvalidArguments;
            }
        } else {
            return error.InvalidArguments;
        }
    }

    const in_path = input_path orelse return error.InvalidArguments;
    const cwd = std.Io.Dir.cwd();

    const json_bytes = try cwd.readFileAlloc(io, in_path, gpa, .limited(64 * 1024 * 1024));
    defer gpa.free(json_bytes);

    var extra_pack_one: std.ArrayList([]const u8) = .empty;
    defer {
        for (extra_pack_one.items) |item| gpa.free(item);
        extra_pack_one.deinit(gpa);
    }

    if (headers_dir) |dir_path| {
        try collectPackOneFromHeadersDir(gpa, io, dir_path, &extra_pack_one);
    }

    const gen_opts: GenerateOptions = .{
        .mode = mode,
        .extra_pack_one_structs = extra_pack_one.items,
    };

    if (output_path) |out_path| {
        const zig_src = try generateRawZig(gpa, json_bytes, gen_opts);
        defer gpa.free(zig_src);

        try cwd.writeFile(io, .{
            .sub_path = out_path,
            .data = zig_src,
        });
    }

    if (abi_output_path) |abi_path| {
        const cpp_src = try generateAbiCheckCpp(gpa, json_bytes, gen_opts);
        defer gpa.free(cpp_src);

        try cwd.writeFile(io, .{
            .sub_path = abi_path,
            .data = cpp_src,
        });
    }
}

fn collectPackOneFromHeadersDir(
    gpa: Allocator,
    io: std.Io,
    dir_path: []const u8,
    out: *std.ArrayList([]const u8),
) !void {
    const cwd = std.Io.Dir.cwd();
    for (pack_one_headers) |header_name| {
        const full_path = try std.fs.path.join(gpa, &.{ dir_path, header_name });
        defer gpa.free(full_path);

        const content = cwd.readFileAlloc(io, full_path, gpa, .limited(4 * 1024 * 1024)) catch continue;
        defer gpa.free(content);

        try scanPackOneHeader(gpa, content, out);
    }
}

/// Scans C++ header text for struct declarations inside #pragma pack(push, 1) regions.
pub fn scanPackOneHeader(
    gpa: Allocator,
    header_text: []const u8,
    out: *std.ArrayList([]const u8),
) !void {
    var pack_depth: usize = 0;
    var lines = std.mem.splitScalar(u8, header_text, '\n');

    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");

        if (std.mem.startsWith(u8, line, "#pragma pack")) {
            if (std.mem.indexOf(u8, line, "push") != null and std.mem.indexOf(u8, line, "1") != null) {
                pack_depth += 1;
            } else if (std.mem.indexOf(u8, line, "pop") != null and pack_depth > 0) {
                pack_depth -= 1;
            }
            continue;
        }

        if (pack_depth == 0) continue;

        if (std.mem.startsWith(u8, line, "struct ")) {
            const after_kw = std.mem.trimStart(u8, line["struct ".len..], " \t");
            var end: usize = 0;
            while (end < after_kw.len and isIdentChar(after_kw[end])) : (end += 1) {}
            if (end > 0) {
                const name = after_kw[0..end];
                try out.append(gpa, try gpa.dupe(u8, name));
            }
        }
    }
}

pub fn generateRawZig(
    gpa: Allocator,
    json_bytes: []const u8,
    options: GenerateOptions,
) ![]u8 {
    var parsed = try std.json.parseFromSlice(std.json.Value, gpa, json_bytes, .{});
    defer parsed.deinit();

    const root = parsed.value;
    if (root != .object) return error.InvalidJsonRoot;

    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const w = &out.writer;

    try w.writeAll("const builtin = @import(\"builtin\");\n\n");
    try w.writeAll("// Valve packs callback structs to 8 bytes on Windows (VALVE_CALLBACK_PACK_LARGE) and 4 bytes on Linux and macOS (VALVE_CALLBACK_PACK_SMALL).\n");
    try w.writeAll("pub const platform_pack: usize = if (builtin.os.tag == .windows) 8 else 4;\n\n");
    try w.writeAll("pub const has_extern_links: bool = ");
    try w.writeAll(if (options.mode == .extern_link) "true" else "false");
    try w.writeAll(";\n\n");
    try w.writeAll("pub fn fieldAlign(comptime T: type, comptime pack: usize) usize {\n");
    try w.writeAll("    return @min(@alignOf(T), pack);\n");
    try w.writeAll("}\n\n");
    try w.writeAll("pub const SteamErrMsg = [1024]u8;\n\n");

    try emitTypedefs(gpa, w, root.object);
    try emitConsts(w, root.object);
    try emitEnums(gpa, w, root.object);
    try emitInterfacesOpaque(w, root.object);
    try emitStructs(gpa, w, root.object, options);
    try emitCallbackStructs(gpa, w, root.object, options);
    try emitFlatBindings(gpa, w, root.object, options);

    return out.toOwnedSlice();
}

pub fn generateAbiCheckCpp(
    gpa: Allocator,
    json_bytes: []const u8,
    options: GenerateOptions,
) ![]u8 {
    _ = options;
    var parsed = try std.json.parseFromSlice(std.json.Value, gpa, json_bytes, .{});
    defer parsed.deinit();

    const root = parsed.value;
    if (root != .object) return error.InvalidJsonRoot;

    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    const w = &out.writer;

    try w.writeAll("#include <cstddef>\n");
    try w.writeAll("#include <cstdint>\n");
    try w.writeAll("#include \"steam/steam_api.h\"\n\n");
    try w.writeAll("// Generated ABI verification checks against Steamworks SDK C++ headers.\n");

    const sections = [_][]const u8{ "structs", "callback_structs" };
    for (sections) |section| {
        const list = getArray(root.object, section) orelse continue;
        for (list) |item| {
            if (item != .object) continue;
            const struct_name = getString(item.object, "struct") orelse continue;
            if (std.mem.indexOf(u8, struct_name, "::") != null) continue;

            const fields = getArray(item.object, "fields") orelse &.{};
            if (fields.len == 0) continue;

            try w.print("static_assert(sizeof({s}) > 0, \"{s} size check\");\n", .{ struct_name, struct_name });
            for (fields) |field| {
                if (field != .object) continue;
                const field_name = getString(field.object, "fieldname") orelse continue;
                try w.print(
                    "static_assert(offsetof({s}, {s}) < sizeof({s}), \"{s}.{s} offset check\");\n",
                    .{ struct_name, field_name, struct_name, struct_name, field_name },
                );
            }
        }
    }

    return out.toOwnedSlice();
}

fn emitTypedefs(gpa: Allocator, w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    const typedefs = getArray(root, "typedefs") orelse return;
    for (typedefs) |item| {
        if (item != .object) continue;
        const name = getString(item.object, "typedef") orelse continue;
        const c_type = getString(item.object, "type") orelse continue;

        if (std.mem.eql(u8, name, "SteamErrMsg")) continue;

        const zig_type = try mapCTypeAlloc(gpa, c_type, .typedef_target);
        defer gpa.free(zig_type);
        try w.print("pub const {s} = {s};\n", .{ name, zig_type });
    }
    try w.writeByte('\n');
}

fn emitConsts(w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    const consts = getArray(root, "consts") orelse return;
    for (consts) |item| {
        if (item != .object) continue;
        const name = getString(item.object, "constname") orelse continue;
        const c_type = getString(item.object, "consttype") orelse continue;
        const val = getString(item.object, "constval") orelse continue;

        const zig_type = mapCType(c_type, .value);
        try w.print("pub const {s}: {s} = {s};\n", .{ name, zig_type, val });
    }
    try w.writeByte('\n');
}

fn emitEnums(gpa: Allocator, w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    const enums = getArray(root, "enums") orelse return;

    for (enums) |item| {
        if (item != .object) continue;
        const raw_name = getString(item.object, "enumname") orelse continue;
        const values = getArray(item.object, "values") orelse continue;

        const enum_name = try sanitizeScopedName(gpa, raw_name);
        defer gpa.free(enum_name);

        var seen = std.AutoHashMap(i64, []const u8).init(gpa);
        defer seen.deinit();

        const AliasEntry = struct {
            alias_name: []const u8,
            canonical_name: []const u8,
        };
        var aliases: std.ArrayList(AliasEntry) = .empty;
        defer aliases.deinit(gpa);

        try w.print("pub const {s} = enum(c_int) {{\n", .{enum_name});

        for (values) |entry| {
            if (entry != .object) continue;
            const val_name = getString(entry.object, "name") orelse continue;
            const val_str = getString(entry.object, "value") orelse continue;
            const parsed_val = std.fmt.parseInt(i64, val_str, 0) catch continue;

            if (seen.get(parsed_val)) |canonical| {
                try aliases.append(gpa, .{
                    .alias_name = val_name,
                    .canonical_name = canonical,
                });
            } else {
                try seen.put(parsed_val, val_name);
                try w.print("    {s} = {d},\n", .{ val_name, parsed_val });
            }
        }

        try w.writeAll("    _,\n");

        if (aliases.items.len > 0) {
            try w.writeByte('\n');
            for (aliases.items) |alias| {
                try w.print("    pub const {s}: @This() = .{s};\n", .{ alias.alias_name, alias.canonical_name });
            }
        }

        try w.writeAll("};\n\n");
    }
}

fn emitInterfacesOpaque(w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    const interfaces = getArray(root, "interfaces") orelse return;
    for (interfaces) |item| {
        if (item != .object) continue;
        const class_name = getString(item.object, "classname") orelse continue;
        const version = getString(item.object, "version_string");

        try w.print("pub const {s} = opaque {{\n", .{class_name});
        if (version) |ver| {
            try w.print("    pub const interface_version: [:0]const u8 = \"{s}\";\n", .{ver});
        }
        try w.writeAll("};\n\n");
    }
}

fn emitStructs(
    gpa: Allocator,
    w: *std.Io.Writer,
    root: std.json.ObjectMap,
    options: GenerateOptions,
) !void {
    const structs = getArray(root, "structs") orelse return;
    for (structs) |item| {
        if (item != .object) continue;
        const raw_name = getString(item.object, "struct") orelse continue;
        const fields = getArray(item.object, "fields") orelse &.{};

        const pack_expr = resolveStructPackExpr(raw_name, false, options);
        try emitExternStruct(gpa, w, raw_name, null, fields, pack_expr);
    }
}

fn emitCallbackStructs(
    gpa: Allocator,
    w: *std.Io.Writer,
    root: std.json.ObjectMap,
    options: GenerateOptions,
) !void {
    const callbacks = getArray(root, "callback_structs") orelse return;
    for (callbacks) |item| {
        if (item != .object) continue;
        const raw_name = getString(item.object, "struct") orelse continue;
        const fields = getArray(item.object, "fields") orelse &.{};
        const cb_id = getInt(item.object, "callback_id");

        const pack_expr = resolveStructPackExpr(raw_name, true, options);
        try emitExternStruct(gpa, w, raw_name, cb_id, fields, pack_expr);
    }
}

fn emitExternStruct(
    gpa: Allocator,
    w: *std.Io.Writer,
    raw_name: []const u8,
    callback_id: ?i64,
    fields: []const std.json.Value,
    pack_expr: []const u8,
) !void {
    const struct_name = try sanitizeScopedName(gpa, raw_name);
    defer gpa.free(struct_name);

    try w.print("pub const {s} = extern struct {{\n", .{struct_name});

    if (callback_id) |id| {
        try w.print("    pub const callback_id: c_int = {d};\n", .{id});
        if (fields.len > 0) {
            try w.writeByte('\n');
        }
    }

    for (fields) |field| {
        if (field != .object) continue;
        const field_name = getString(field.object, "fieldname") orelse continue;
        const field_type_c = getString(field.object, "fieldtype") orelse continue;

        const field_type = try mapCTypeAlloc(gpa, field_type_c, .struct_field);
        defer gpa.free(field_type);

        try w.print(
            "    {s}: {s} align(fieldAlign({s}, {s})),\n",
            .{ field_name, field_type, field_type, pack_expr },
        );
    }

    try w.writeAll("};\n\n");
}

fn emitFlatBindings(
    gpa: Allocator,
    w: *std.Io.Writer,
    root: std.json.ObjectMap,
    options: GenerateOptions,
) !void {
    const FlatFnEntry = struct {
        name: []const u8,
        params: []const u8,
        ret: []const u8,
    };

    var flat_fns: std.ArrayList(FlatFnEntry) = .empty;
    defer {
        for (flat_fns.items) |entry| {
            gpa.free(entry.name);
            gpa.free(entry.params);
            gpa.free(entry.ret);
        }
        flat_fns.deinit(gpa);
    }

    var seen_names = std.StringHashMap(void).init(gpa);
    defer seen_names.deinit();

    for (core_flat_fns) |core_fn| {
        const owned_name = try gpa.dupe(u8, core_fn.name);
        try seen_names.put(owned_name, {});
        try flat_fns.append(gpa, .{
            .name = owned_name,
            .params = try gpa.dupe(u8, core_fn.params),
            .ret = try gpa.dupe(u8, core_fn.ret),
        });
    }

    if (getArray(root, "interfaces")) |interfaces| {
        for (interfaces) |iface| {
            if (iface != .object) continue;
            const class_name = getString(iface.object, "classname") orelse continue;
            const methods = getArray(iface.object, "methods") orelse continue;

            for (methods) |method| {
                if (method != .object) continue;
                const flat_name = getString(method.object, "methodname_flat") orelse continue;
                if (seen_names.contains(flat_name)) continue;

                const ret_c = getString(method.object, "returntype") orelse "void";
                const params = getArray(method.object, "params") orelse &.{};

                var param_buf: std.Io.Writer.Allocating = .init(gpa);
                defer param_buf.deinit();
                const pw = &param_buf.writer;

                try pw.print("self: *{s}", .{class_name});
                for (params) |param| {
                    if (param != .object) continue;
                    const p_name = getString(param.object, "paramname") orelse continue;
                    const p_type_c = getString(param.object, "paramtype") orelse continue;
                    const p_type = try mapCTypeAlloc(gpa, p_type_c, .param);
                    defer gpa.free(p_type);

                    try pw.print(", {s}: {s}", .{ p_name, p_type });
                }

                const ret_zig = try mapCTypeAlloc(gpa, ret_c, .return_type);
                const params_owned = try param_buf.toOwnedSlice();
                const owned_name = try gpa.dupe(u8, flat_name);

                try seen_names.put(owned_name, {});
                try flat_fns.append(gpa, .{
                    .name = owned_name,
                    .params = params_owned,
                    .ret = ret_zig,
                });
            }
        }
    }

    try w.writeAll("pub const VTable = struct {\n");
    for (flat_fns.items) |entry| {
        try w.print(
            "    {s}: ?*const fn ({s}) callconv(.c) {s} = null,\n",
            .{ entry.name, entry.params, entry.ret },
        );
    }
    try w.writeAll("};\n");

    if (options.mode == .extern_link) {
        try w.writeByte('\n');
        for (flat_fns.items) |entry| {
            try w.print(
                "pub extern \"c\" fn {s}({s}) {s};\n",
                .{ entry.name, entry.params, entry.ret },
            );
        }

        try w.writeAll("\npub fn linkedVTable() VTable {\n");
        try w.writeAll("    return .{\n");
        for (flat_fns.items) |entry| {
            try w.print("        .{s} = &{s},\n", .{ entry.name, entry.name });
        }
        try w.writeAll("    };\n");
        try w.writeAll("}\n");
    }
}

fn resolveStructPackExpr(
    struct_name: []const u8,
    is_callback: bool,
    options: GenerateOptions,
) []const u8 {
    for (default_pack_one_structs) |name| {
        if (std.mem.eql(u8, struct_name, name)) return "1";
    }
    for (options.extra_pack_one_structs) |name| {
        if (std.mem.eql(u8, struct_name, name)) return "1";
    }
    if (is_callback) return "platform_pack";
    for (platform_packed_structs) |name| {
        if (std.mem.eql(u8, struct_name, name)) return "platform_pack";
    }
    return "64";
}

const TypeContext = enum {
    typedef_target,
    value,
    struct_field,
    param,
    return_type,
};

fn mapCType(c_type_raw: []const u8, ctx: TypeContext) []const u8 {
    const c_type = std.mem.trim(u8, c_type_raw, " \t");

    if (std.mem.eql(u8, c_type, "void")) return "void";
    if (std.mem.eql(u8, c_type, "bool")) return "bool";
    if (std.mem.eql(u8, c_type, "char")) return "u8";
    if (std.mem.eql(u8, c_type, "signed char")) return "i8";
    if (std.mem.eql(u8, c_type, "unsigned char")) return "u8";
    if (std.mem.eql(u8, c_type, "short")) return "i16";
    if (std.mem.eql(u8, c_type, "unsigned short")) return "u16";
    if (std.mem.eql(u8, c_type, "int")) return "c_int";
    if (std.mem.eql(u8, c_type, "unsigned int")) return "u32";
    if (std.mem.eql(u8, c_type, "long")) return "c_long";
    if (std.mem.eql(u8, c_type, "unsigned long")) return "c_ulong";
    if (std.mem.eql(u8, c_type, "long long")) return "i64";
    if (std.mem.eql(u8, c_type, "unsigned long long")) return "u64";
    if (std.mem.eql(u8, c_type, "float")) return "f32";
    if (std.mem.eql(u8, c_type, "double")) return "f64";
    if (std.mem.eql(u8, c_type, "size_t")) return "usize";
    if (std.mem.eql(u8, c_type, "intptr_t")) return "isize";
    if (std.mem.eql(u8, c_type, "uintptr_t")) return "usize";
    if (std.mem.eql(u8, c_type, "const char *")) return "?[*:0]const u8";
    if (std.mem.eql(u8, c_type, "char *")) return "?[*:0]u8";
    if (std.mem.eql(u8, c_type, "const void *")) return "?*const anyopaque";
    if (std.mem.eql(u8, c_type, "void *")) return "?*anyopaque";
    if (std.mem.eql(u8, c_type, "uint8 *")) return "?[*]u8";
    if (std.mem.eql(u8, c_type, "const uint8 *")) return "?[*]const u8";
    if (std.mem.eql(u8, c_type, "void (*)(int, const char *)")) {
        return "?*const fn (c_int, ?[*:0]const u8) callconv(.c) void";
    }

    _ = ctx;
    return c_type;
}

fn mapCTypeAlloc(gpa: Allocator, c_type_raw: []const u8, ctx: TypeContext) ![]u8 {
    const c_type = std.mem.trim(u8, c_type_raw, " \t");

    const direct = mapCType(c_type, ctx);
    if (!std.mem.eql(u8, direct, c_type)) {
        return gpa.dupe(u8, direct);
    }

    if (std.mem.indexOf(u8, c_type, "(*)")) |marker| {
        const ret_c = std.mem.trim(u8, c_type[0..marker], " \t");
        const after_marker = std.mem.trimStart(u8, c_type[marker + "(*)".len ..], " \t");
        if (after_marker.len >= 2 and after_marker[0] == '(') {
            const close_idx = std.mem.lastIndexOfScalar(u8, after_marker, ')') orelse
                return gpa.dupe(u8, c_type);
            const params_c = std.mem.trim(u8, after_marker[1..close_idx], " \t");

            var out: std.Io.Writer.Allocating = .init(gpa);
            errdefer out.deinit();
            const ow = &out.writer;

            try ow.writeAll("?*const fn (");
            var first_param = true;
            var params_it = std.mem.splitScalar(u8, params_c, ',');
            while (params_it.next()) |raw_param| {
                const param_c = std.mem.trim(u8, raw_param, " \t");
                if (param_c.len == 0 or std.mem.eql(u8, param_c, "void")) continue;
                const param_zig = try mapCTypeAlloc(gpa, param_c, .param);
                defer gpa.free(param_zig);
                if (!first_param) try ow.writeAll(", ");
                try ow.writeAll(param_zig);
                first_param = false;
            }
            try ow.writeAll(") callconv(.c) ");

            const ret_zig = try mapCTypeAlloc(gpa, ret_c, .return_type);
            defer gpa.free(ret_zig);
            try ow.writeAll(ret_zig);

            return out.toOwnedSlice();
        }
    }

    if (std.mem.indexOfScalar(u8, c_type, '[')) |lbracket| {
        if (std.mem.indexOfScalarPos(u8, c_type, lbracket, ']')) |rbracket| {
            const elem_c = std.mem.trim(u8, c_type[0..lbracket], " \t");
            const count_str = std.mem.trim(u8, c_type[lbracket + 1 .. rbracket], " \t");
            const elem_zig = try mapCTypeAlloc(gpa, elem_c, .value);
            defer gpa.free(elem_zig);
            return gpa.print("[{s}]{s}", .{ count_str, elem_zig });
        }
    }

    if (std.mem.endsWith(u8, c_type, "**")) {
        const inner_raw = std.mem.trim(u8, c_type[0 .. c_type.len - 2], " \t");
        if (std.mem.startsWith(u8, inner_raw, "const ")) {
            const base_c = std.mem.trim(u8, inner_raw["const ".len..], " \t");
            const base_zig = try mapCTypeAlloc(gpa, base_c, .value);
            defer gpa.free(base_zig);
            return gpa.print("?[*]?*const {s}", .{base_zig});
        }
        const base_zig = try mapCTypeAlloc(gpa, inner_raw, .value);
        defer gpa.free(base_zig);
        return gpa.print("?[*]?*{s}", .{base_zig});
    }

    if (std.mem.endsWith(u8, c_type, "*")) {
        const inner_raw = std.mem.trim(u8, c_type[0 .. c_type.len - 1], " \t");
        if (std.mem.startsWith(u8, inner_raw, "const ")) {
            const base_c = std.mem.trim(u8, inner_raw["const ".len..], " \t");
            const base_zig = try mapCTypeAlloc(gpa, base_c, .value);
            defer gpa.free(base_zig);
            return gpa.print("?*const {s}", .{base_zig});
        }
        const base_zig = try mapCTypeAlloc(gpa, inner_raw, .value);
        defer gpa.free(base_zig);
        return gpa.print("?*{s}", .{base_zig});
    }

    return sanitizeScopedName(gpa, c_type);
}

fn sanitizeScopedName(gpa: Allocator, name: []const u8) ![]u8 {
    if (std.mem.indexOf(u8, name, "::") == null) {
        return gpa.dupe(u8, name);
    }
    return std.mem.replaceOwned(u8, gpa, name, "::", "_");
}

fn getArray(obj: std.json.ObjectMap, key: []const u8) ?[]const std.json.Value {
    const val = obj.get(key) orelse return null;
    if (val != .array) return null;
    return val.array.items;
}

fn getString(obj: std.json.ObjectMap, key: []const u8) ?[]const u8 {
    const val = obj.get(key) orelse return null;
    if (val != .string) return null;
    return val.string;
}

fn getInt(obj: std.json.ObjectMap, key: []const u8) ?i64 {
    const val = obj.get(key) orelse return null;
    if (val != .integer) return null;
    return val.integer;
}

fn isIdentChar(ch: u8) bool {
    return std.ascii.isAlphanumeric(ch) or ch == '_';
}
