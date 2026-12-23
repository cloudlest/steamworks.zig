const std = @import("std");
const Allocator = std.mem.Allocator;

pub const EmitMode = enum {
    extern_link,
    vtable_only,
};

pub const GenerateOptions = struct {
    mode: EmitMode = .extern_link,
    extra_pack_one_structs: []const []const u8 = &.{},
    extra_platform_packed_structs: []const []const u8 = &.{},
    steam_client_interface_version: ?[]const u8 = null,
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
    "SteamInputActionEvent_t_AnalogAction_t",
    "ScePadTriggerEffectParam",
};

const pack_one_typedefs = [_][]const u8{
    "CSteamID",
    "CGameID",
};

const supplemental_typedefs = [_]struct {
    name: []const u8,
    zig_type: []const u8,
}{
    .{ .name = "CSteamID", .zig_type = "u64" },
    .{ .name = "CGameID", .zig_type = "u64" },
    .{
        .name = "SteamAPIWarningMessageHook_t",
        .zig_type = "?*const fn (c_int, ?[*:0]const u8) callconv(.c) void",
    },
};

const SupplementalStructField = struct {
    name: []const u8,
    field_type: []const u8,
};

const supplemental_structs = [_]struct {
    name: []const u8,
    fields: []const SupplementalStructField,
}{
    .{
        .name = "CallbackMsg_t",
        .fields = &.{
            .{ .name = "m_hSteamUser", .field_type = "HSteamUser" },
            .{ .name = "m_iCallback", .field_type = "int" },
            .{ .name = "m_pubParam", .field_type = "uint8 *" },
            .{ .name = "m_cubParam", .field_type = "int" },
        },
    },
    .{
        .name = "ValvePackingSentinel_t",
        .fields = &.{
            .{ .name = "m_u32", .field_type = "uint32" },
            .{ .name = "m_u64", .field_type = "uint64" },
            .{ .name = "m_u16", .field_type = "uint16" },
            .{ .name = "m_d", .field_type = "double" },
        },
    },
    .{
        .name = "SteamInputActionEvent_t_AnalogAction_t",
        .fields = &.{
            .{ .name = "actionHandle", .field_type = "InputAnalogActionHandle_t" },
            .{ .name = "analogActionData", .field_type = "InputAnalogActionData_t" },
        },
    },
};

const supplemental_opaque_types = [_][]const u8{
    "ISteamNetworkingConnectionSignaling",
    "ISteamNetworkingSignalingRecvContext",
    "SteamDatagramRelayAuthTicket",
    "ScePadTriggerEffectParam",
};

const SupplementalEnumValue = struct {
    name: []const u8,
    value: i64,
};

const supplemental_enums = [_]struct {
    name: []const u8,
    values: []const SupplementalEnumValue,
}{
    .{
        .name = "ISteamHTMLSurface_EHTMLMouseButton",
        .values = &.{
            .{ .name = "eHTMLMouseButton_Left", .value = 0 },
            .{ .name = "eHTMLMouseButton_Right", .value = 1 },
            .{ .name = "eHTMLMouseButton_Middle", .value = 2 },
        },
    },
    .{
        .name = "ISteamHTMLSurface_EHTMLKeyModifiers",
        .values = &.{
            .{ .name = "k_eHTMLKeyModifier_None", .value = 0 },
            .{ .name = "k_eHTMLKeyModifier_AltDown", .value = 1 },
            .{ .name = "k_eHTMLKeyModifier_CtrlDown", .value = 2 },
            .{ .name = "k_eHTMLKeyModifier_ShiftDown", .value = 4 },
        },
    },
};

const platform_packed_structs = [_][]const u8{
    "ValvePackingSentinel_t",
    "CallbackMsg_t",
    "FriendGameInfo_t",
    "SteamItemDetails_t",
    "SteamPartyBeaconLocation_t",
    "P2PSessionState_t",
    "RemotePlayInputMouseMotion_t",
    "RemotePlayInputMouseWheel_t",
    "RemotePlayInputKey_t",
    "RemotePlayInput_t",
    "SteamParamStringArray_t",
    "SteamUGCDetails_t",
    "LeaderboardEntry_t",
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
        .params = "unIP: u32, usGamePort: u16, usQueryPort: u16, eServerMode: EServerMode, pchVersionString: [*:0]const u8, pszInternalCheckInterfaceVersions: ?[*:0]const u8, pOutErrMsg: ?*SteamErrMsg",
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

    var extra_platform_packed: std.ArrayList([]const u8) = .empty;
    defer {
        for (extra_platform_packed.items) |item| gpa.free(item);
        extra_platform_packed.deinit(gpa);
    }

    var steam_client_version: ?[]u8 = null;
    defer if (steam_client_version) |v| gpa.free(v);

    if (headers_dir) |dir_path| {
        try collectPackOneFromHeadersDir(gpa, io, dir_path, &extra_pack_one);
        try collectPlatformPackedFromHeadersDir(gpa, io, dir_path, &extra_platform_packed);
        steam_client_version = try scanClientInterfaceVersionFromHeadersDir(gpa, io, dir_path);
    }

    const gen_opts: GenerateOptions = .{
        .mode = mode,
        .extra_pack_one_structs = extra_pack_one.items,
        .extra_platform_packed_structs = extra_platform_packed.items,
        .steam_client_interface_version = steam_client_version,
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

fn collectPlatformPackedFromHeadersDir(
    gpa: Allocator,
    io: std.Io,
    dir_path: []const u8,
    out: *std.ArrayList([]const u8),
) !void {
    const cwd = std.Io.Dir.cwd();
    var dir = cwd.openDir(io, dir_path, .{ .iterate = true }) catch return;
    defer dir.close(io);

    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        if (entry.kind != .file) continue;
        if (!std.mem.endsWith(u8, entry.name, ".h")) continue;

        const full_path = try std.fs.path.join(gpa, &.{ dir_path, entry.name });
        defer gpa.free(full_path);

        const content = cwd.readFileAlloc(io, full_path, gpa, .limited(4 * 1024 * 1024)) catch continue;
        defer gpa.free(content);

        try scanPlatformPackedHeader(gpa, content, out);
    }
}

/// Scans C++ header text for struct declarations inside VALVE_CALLBACK_PACK regions.
pub fn scanPlatformPackedHeader(
    gpa: Allocator,
    header_text: []const u8,
    out: *std.ArrayList([]const u8),
) !void {
    var in_cb_pack = false;
    var lines = std.mem.splitScalar(u8, header_text, '\n');

    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");

        if (std.mem.startsWith(u8, line, "#if") and std.mem.indexOf(u8, line, "VALVE_CALLBACK_PACK_SMALL") != null) {
            in_cb_pack = true;
            continue;
        }
        if (in_cb_pack and std.mem.startsWith(u8, line, "#pragma pack") and std.mem.indexOf(u8, line, "pop") != null) {
            in_cb_pack = false;
            continue;
        }
        if (!in_cb_pack) continue;

        const after_kw = if (std.mem.startsWith(u8, line, "struct "))
            std.mem.trimStart(u8, line["struct ".len..], " \t")
        else if (std.mem.startsWith(u8, line, "typedef struct "))
            std.mem.trimStart(u8, line["typedef struct ".len..], " \t")
        else
            continue;

        if (std.mem.endsWith(u8, line, ";")) continue;

        var end: usize = 0;
        while (end < after_kw.len and isIdentChar(after_kw[end])) : (end += 1) {}
        if (end > 0) {
            try out.append(gpa, try gpa.dupe(u8, after_kw[0..end]));
        }
    }
}

fn scanClientInterfaceVersionFromHeadersDir(
    gpa: Allocator,
    io: std.Io,
    dir_path: []const u8,
) !?[]u8 {
    const full_path = try std.fs.path.join(gpa, &.{ dir_path, "isteamclient.h" });
    defer gpa.free(full_path);

    const cwd = std.Io.Dir.cwd();
    const content = cwd.readFileAlloc(io, full_path, gpa, .limited(4 * 1024 * 1024)) catch return null;
    defer gpa.free(content);

    var lines = std.mem.splitScalar(u8, content, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (!std.mem.startsWith(u8, line, "#define")) continue;
        const rest = std.mem.trimStart(u8, line["#define".len..], " \t");
        if (!std.mem.startsWith(u8, rest, "STEAMCLIENT_INTERFACE_VERSION")) continue;
        const after_name = rest["STEAMCLIENT_INTERFACE_VERSION".len..];
        if (after_name.len == 0 or (after_name[0] != ' ' and after_name[0] != '\t')) continue;

        const q1 = std.mem.indexOfScalar(u8, after_name, '"') orelse continue;
        const q2 = std.mem.indexOfScalarPos(u8, after_name, q1 + 1, '"') orelse continue;
        return try gpa.dupe(u8, after_name[q1 + 1 .. q2]);
    }
    return null;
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
    try emitConsts(gpa, w, root.object);
    try emitEnums(gpa, w, root.object);
    try emitInterfacesOpaque(w, root.object, options);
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

    for (supplemental_typedefs) |entry| {
        if (hasJsonEntry(root, "typedefs", "typedef", entry.name)) continue;
        try w.print("pub const {s} = {s};\n", .{ entry.name, entry.zig_type });
    }
    try w.writeByte('\n');
}

fn emitConsts(gpa: Allocator, w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    const consts = getArray(root, "consts") orelse return;

    var type_names = std.StringHashMap(void).init(gpa);
    defer type_names.deinit();
    if (getArray(root, "typedefs")) |typedefs| {
        for (typedefs) |item| {
            if (item != .object) continue;
            const name = getString(item.object, "typedef") orelse continue;
            try type_names.put(name, {});
        }
    }

    for (consts) |item| {
        if (item != .object) continue;
        const name = getString(item.object, "constname") orelse continue;
        const c_type = getString(item.object, "consttype") orelse continue;
        const val = getString(item.object, "constval") orelse continue;

        const zig_type = mapCType(c_type, .value);
        const zig_val = try translateConstVal(gpa, val, &type_names);
        defer gpa.free(zig_val);
        if (signedHexBitcastType(zig_type, zig_val)) |unsigned_type| {
            try w.print("pub const {s}: {s} = @bitCast(@as({s}, {s}));\n", .{ name, zig_type, unsigned_type, zig_val });
        } else {
            try w.print("pub const {s}: {s} = {s};\n", .{ name, zig_type, zig_val });
        }
    }
    try w.writeByte('\n');
}

fn signedHexBitcastType(zig_type: []const u8, zig_val: []const u8) ?[]const u8 {
    if (zig_val.len < 3 or zig_val[0] != '0' or (zig_val[1] != 'x' and zig_val[1] != 'X')) return null;
    const parsed = std.fmt.parseInt(u64, zig_val, 0) catch return null;
    if (std.mem.eql(u8, zig_type, "c_int") or std.mem.eql(u8, zig_type, "i32")) {
        if (parsed > std.math.maxInt(i32) and parsed <= std.math.maxInt(u32)) return "u32";
    } else if (std.mem.eql(u8, zig_type, "i64")) {
        if (parsed > std.math.maxInt(i64)) return "u64";
    } else if (std.mem.eql(u8, zig_type, "i16")) {
        if (parsed > std.math.maxInt(i16) and parsed <= std.math.maxInt(u16)) return "u16";
    } else if (std.mem.eql(u8, zig_type, "i8")) {
        if (parsed > std.math.maxInt(i8) and parsed <= std.math.maxInt(u8)) return "u8";
    }
    return null;
}

const ConstToken = struct {
    kind: enum { ident, number, char_lit, op },
    text: []const u8,
};

const ConstExpr = union(enum) {
    atom: []const u8,
    unary: struct { op: []const u8, operand: *ConstExpr },
    binary: struct { op: []const u8, lhs: *ConstExpr, rhs: *ConstExpr },
    cast: struct { type_name: []const u8, operand: *ConstExpr },
};

const ConstParseError = error{ InvalidConstExpression, OutOfMemory };

const ConstParser = struct {
    gpa: Allocator,
    tokens: []const ConstToken,
    pos: usize = 0,
    type_names: *const std.StringHashMap(void),

    fn peek(self: *const ConstParser) ?ConstToken {
        if (self.pos >= self.tokens.len) return null;
        return self.tokens[self.pos];
    }

    fn parseExpr(self: *ConstParser) ConstParseError!*ConstExpr {
        return self.parseBinary(0);
    }

    fn parseBinary(self: *ConstParser, min_prec: u8) ConstParseError!*ConstExpr {
        var lhs = try self.parseUnary();
        while (self.peek()) |tok| {
            if (tok.kind != .op) break;
            const prec = constBinPrec(tok.text) orelse break;
            if (prec < min_prec) break;
            self.pos += 1;
            const rhs = try self.parseBinary(prec + 1);
            const node = try self.gpa.create(ConstExpr);
            node.* = .{ .binary = .{ .op = tok.text, .lhs = lhs, .rhs = rhs } };
            lhs = node;
        }
        return lhs;
    }

    fn parseUnary(self: *ConstParser) ConstParseError!*ConstExpr {
        const tok = self.peek() orelse return error.InvalidConstExpression;

        if (std.mem.eql(u8, tok.text, "(")) {
            if (self.pos + 2 < self.tokens.len and
                self.tokens[self.pos + 1].kind == .ident and
                std.mem.eql(u8, self.tokens[self.pos + 2].text, ")") and
                self.type_names.contains(self.tokens[self.pos + 1].text))
            {
                const type_name = self.tokens[self.pos + 1].text;
                self.pos += 3;
                const operand = try self.parseUnary();
                const node = try self.gpa.create(ConstExpr);
                node.* = .{ .cast = .{ .type_name = type_name, .operand = operand } };
                return node;
            }
        }

        if (tok.kind == .op and (std.mem.eql(u8, tok.text, "-") or
            std.mem.eql(u8, tok.text, "+") or
            std.mem.eql(u8, tok.text, "~") or
            std.mem.eql(u8, tok.text, "!")))
        {
            self.pos += 1;
            const operand = try self.parseUnary();
            const node = try self.gpa.create(ConstExpr);
            node.* = .{ .unary = .{ .op = tok.text, .operand = operand } };
            return node;
        }

        return self.parsePrimary();
    }

    fn parsePrimary(self: *ConstParser) ConstParseError!*ConstExpr {
        const tok = self.peek() orelse return error.InvalidConstExpression;
        self.pos += 1;

        if (std.mem.eql(u8, tok.text, "(")) {
            const inner = try self.parseExpr();
            const close = self.peek() orelse return error.InvalidConstExpression;
            if (!std.mem.eql(u8, close.text, ")")) return error.InvalidConstExpression;
            self.pos += 1;
            return inner;
        }

        const node = try self.gpa.create(ConstExpr);
        node.* = .{ .atom = tok.text };
        return node;
    }
};

fn constBinPrec(op: []const u8) ?u8 {
    if (std.mem.eql(u8, op, "|")) return 1;
    if (std.mem.eql(u8, op, "^")) return 2;
    if (std.mem.eql(u8, op, "&")) return 3;
    if (std.mem.eql(u8, op, "<<") or std.mem.eql(u8, op, ">>")) return 4;
    if (std.mem.eql(u8, op, "+") or std.mem.eql(u8, op, "-")) return 5;
    if (std.mem.eql(u8, op, "*") or std.mem.eql(u8, op, "/") or std.mem.eql(u8, op, "%")) return 6;
    return null;
}

fn tokenizeConstExpr(gpa: Allocator, input: []const u8) ![]ConstToken {
    var tokens: std.ArrayList(ConstToken) = .empty;
    errdefer tokens.deinit(gpa);

    var i: usize = 0;
    while (i < input.len) {
        const ch = input[i];
        if (std.ascii.isWhitespace(ch)) {
            i += 1;
            continue;
        }
        if (std.ascii.isAlphabetic(ch) or ch == '_') {
            const start = i;
            i += 1;
            while (i < input.len and (std.ascii.isAlphanumeric(input[i]) or input[i] == '_')) : (i += 1) {}
            try tokens.append(gpa, .{ .kind = .ident, .text = input[start..i] });
            continue;
        }
        if (std.ascii.isDigit(ch)) {
            const start = i;
            i += 1;
            while (i < input.len and (std.ascii.isAlphanumeric(input[i]) or input[i] == '.')) : (i += 1) {}
            try tokens.append(gpa, .{ .kind = .number, .text = input[start..i] });
            continue;
        }
        if (ch == '\'') {
            const start = i;
            i += 1;
            while (i < input.len) {
                if (input[i] == '\\' and i + 1 < input.len) {
                    i += 2;
                    continue;
                }
                if (input[i] == '\'') {
                    i += 1;
                    break;
                }
                i += 1;
            }
            try tokens.append(gpa, .{ .kind = .char_lit, .text = input[start..i] });
            continue;
        }
        if (i + 1 < input.len) {
            const two = input[i .. i + 2];
            if (std.mem.eql(u8, two, "<<") or std.mem.eql(u8, two, ">>") or
                std.mem.eql(u8, two, "&&") or std.mem.eql(u8, two, "||"))
            {
                try tokens.append(gpa, .{ .kind = .op, .text = two });
                i += 2;
                continue;
            }
        }
        try tokens.append(gpa, .{ .kind = .op, .text = input[i .. i + 1] });
        i += 1;
    }
    return tokens.toOwnedSlice(gpa);
}

fn translateConstVal(
    gpa: Allocator,
    raw_val: []const u8,
    type_names: *const std.StringHashMap(void),
) ![]u8 {
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const tokens = try tokenizeConstExpr(arena, raw_val);
    var parser: ConstParser = .{
        .gpa = arena,
        .tokens = tokens,
        .type_names = type_names,
    };
    const expr = try parser.parseExpr();
    if (parser.pos != tokens.len) return error.InvalidConstExpression;

    var out: std.Io.Writer.Allocating = .init(gpa);
    errdefer out.deinit();
    try renderConstExpr(gpa, &out.writer, expr);
    return out.toOwnedSlice();
}

fn renderConstExpr(gpa: Allocator, w: *std.Io.Writer, expr: *const ConstExpr) !void {
    switch (expr.*) {
        .atom => |text| {
            if (text.len > 0 and std.ascii.isDigit(text[0])) {
                const normalized = try normalizeConstNumber(gpa, text);
                defer gpa.free(normalized);
                try w.writeAll(normalized);
            } else {
                try w.writeAll(text);
            }
        },
        .unary => |u| {
            try w.writeByte('(');
            try w.writeAll(u.op);
            try renderConstExpr(gpa, w, u.operand);
            try w.writeByte(')');
        },
        .binary => |b| {
            try w.writeByte('(');
            try renderConstExpr(gpa, w, b.lhs);
            try w.print(" {s} ", .{b.op});
            try renderConstExpr(gpa, w, b.rhs);
            try w.writeByte(')');
        },
        .cast => |c| {
            if (c.operand.* == .unary and std.mem.eql(u8, c.operand.unary.op, "~")) {
                try w.print("~@as({s}, ", .{c.type_name});
                try renderConstExpr(gpa, w, c.operand.unary.operand);
                try w.writeByte(')');
            } else {
                try w.print("@as({s}, ", .{c.type_name});
                try renderConstExpr(gpa, w, c.operand);
                try w.writeByte(')');
            }
        },
    }
}

fn normalizeConstNumber(gpa: Allocator, text: []const u8) ![]u8 {
    var end = text.len;
    const is_hex = text.len >= 2 and text[0] == '0' and (text[1] == 'x' or text[1] == 'X');

    if (!is_hex and std.mem.indexOfScalar(u8, text, '.') != null) {
        while (end > 0 and (text[end - 1] == 'f' or text[end - 1] == 'F' or
            text[end - 1] == 'l' or text[end - 1] == 'L')) : (end -= 1)
        {}
        var result: std.ArrayList(u8) = .empty;
        errdefer result.deinit(gpa);
        try result.appendSlice(gpa, text[0..end]);
        if (end > 0 and text[end - 1] == '.') try result.append(gpa, '0');
        return result.toOwnedSlice(gpa);
    }

    while (end > 0 and (text[end - 1] == 'u' or text[end - 1] == 'U' or
        text[end - 1] == 'l' or text[end - 1] == 'L')) : (end -= 1)
    {}
    return gpa.dupe(u8, text[0..end]);
}

fn emitEnums(gpa: Allocator, w: *std.Io.Writer, root: std.json.ObjectMap) !void {
    var emitted = std.StringHashMap(void).init(gpa);
    defer {
        var it = emitted.keyIterator();
        while (it.next()) |key| gpa.free(key.*);
        emitted.deinit();
    }

    if (getArray(root, "enums")) |enums| {
        for (enums) |item| {
            if (item != .object) continue;
            const raw_name = getString(item.object, "enumname") orelse continue;
            const values = getArray(item.object, "values") orelse continue;
            const enum_name = try sanitizeScopedName(gpa, raw_name);
            errdefer gpa.free(enum_name);
            if (emitted.contains(enum_name)) {
                gpa.free(enum_name);
                continue;
            }
            try emitted.put(enum_name, {});
            try emitEnumDef(gpa, w, enum_name, values);
        }
    }

    const nested_sections = [_]struct { section: []const u8, owner_key: []const u8 }{
        .{ .section = "interfaces", .owner_key = "classname" },
        .{ .section = "structs", .owner_key = "struct" },
        .{ .section = "callback_structs", .owner_key = "struct" },
    };
    for (nested_sections) |spec| {
        const owners = getArray(root, spec.section) orelse continue;
        for (owners) |owner| {
            if (owner != .object) continue;
            const owner_raw = getString(owner.object, spec.owner_key) orelse continue;
            const nested_enums = getArray(owner.object, "enums") orelse continue;
            const owner_clean = try sanitizeScopedName(gpa, owner_raw);
            defer gpa.free(owner_clean);

            for (nested_enums) |item| {
                if (item != .object) continue;
                const raw_name = getString(item.object, "enumname") orelse continue;
                const values = getArray(item.object, "values") orelse continue;
                const enum_name = if (std.mem.indexOf(u8, raw_name, "::") != null)
                    try sanitizeScopedName(gpa, raw_name)
                else
                    try gpa.print("{s}_{s}", .{ owner_clean, raw_name });
                errdefer gpa.free(enum_name);
                if (emitted.contains(enum_name)) {
                    gpa.free(enum_name);
                    continue;
                }
                try emitted.put(enum_name, {});
                try emitEnumDef(gpa, w, enum_name, values);
            }
        }
    }

    for (supplemental_enums) |entry| {
        if (emitted.contains(entry.name)) continue;
        try w.print("pub const {s} = enum(c_int) {{\n", .{entry.name});
        for (entry.values) |value| {
            try w.print("    {s} = {d},\n", .{ value.name, value.value });
        }
        try w.writeAll("    _,\n};\n\n");
    }
}

fn emitEnumDef(
    gpa: Allocator,
    w: *std.Io.Writer,
    enum_name: []const u8,
    values: []const std.json.Value,
) !void {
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

fn emitInterfacesOpaque(w: *std.Io.Writer, root: std.json.ObjectMap, options: GenerateOptions) !void {
    if (getArray(root, "interfaces")) |interfaces| {
        for (interfaces) |item| {
            if (item != .object) continue;
            const class_name = getString(item.object, "classname") orelse continue;
            const version = getString(item.object, "version_string") orelse
                if (std.mem.eql(u8, class_name, "ISteamClient"))
                    options.steam_client_interface_version orelse "SteamClient023"
                else
                    null;

            try w.print("pub const {s} = opaque {{\n", .{class_name});
            if (version) |ver| {
                try w.print("    pub const interface_version: [:0]const u8 = \"{s}\";\n", .{ver});
            }
            if (getArray(item.object, "accessors")) |accessors| {
                var emitted_user = false;
                var emitted_gameserver = false;
                var emitted_global = false;
                for (accessors) |acc| {
                    if (acc != .object) continue;
                    const kind = getString(acc.object, "kind") orelse continue;
                    const name_flat = getString(acc.object, "name_flat") orelse continue;
                    if (std.mem.eql(u8, kind, "user") and !emitted_user) {
                        emitted_user = true;
                        try w.print("    pub const user_accessor_name: [:0]const u8 = \"{s}\";\n", .{name_flat});
                    } else if (std.mem.eql(u8, kind, "gameserver") and !emitted_gameserver) {
                        emitted_gameserver = true;
                        try w.print("    pub const gameserver_accessor_name: [:0]const u8 = \"{s}\";\n", .{name_flat});
                    } else if (std.mem.eql(u8, kind, "global") and !emitted_global) {
                        emitted_global = true;
                        try w.print("    pub const global_accessor_name: [:0]const u8 = \"{s}\";\n", .{name_flat});
                    }
                }
            }
            try w.writeAll("};\n\n");
        }
    }

    for (supplemental_opaque_types) |name| {
        if (isTypeDefined(root, name)) continue;
        try w.print("pub const {s} = opaque {{}};\n\n", .{name});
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
        const consts = getArray(item.object, "consts") orelse &.{};

        const pack_expr = resolveStructPackExpr(raw_name, false, options);
        try emitExternStruct(gpa, w, root, raw_name, null, consts, fields, pack_expr);
    }

    for (supplemental_structs) |entry| {
        if (hasJsonEntry(root, "structs", "struct", entry.name) or
            hasJsonEntry(root, "callback_structs", "struct", entry.name)) continue;
        const pack_expr = resolveStructPackExpr(entry.name, false, options);
        try emitSupplementalStruct(gpa, w, entry.name, entry.fields, pack_expr);
    }
}

fn emitSupplementalStruct(
    gpa: Allocator,
    w: *std.Io.Writer,
    name: []const u8,
    fields: []const SupplementalStructField,
    pack_expr: []const u8,
) !void {
    try w.print("pub const {s} = extern struct {{\n", .{name});
    for (fields) |field| {
        const field_type = try mapCTypeAlloc(gpa, field.field_type, .struct_field);
        defer gpa.free(field_type);
        try w.print(
            "    {s}: {s} align(fieldAlign({s}, {s})),\n",
            .{ field.name, field_type, field_type, pack_expr },
        );
    }
    try w.writeAll("};\n\n");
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
        const consts = getArray(item.object, "consts") orelse &.{};
        const cb_id = getInt(item.object, "callback_id");

        const pack_expr = resolveStructPackExpr(raw_name, true, options);
        try emitExternStruct(gpa, w, root, raw_name, cb_id, consts, fields, pack_expr);
    }
}

fn emitExternStruct(
    gpa: Allocator,
    w: *std.Io.Writer,
    root: std.json.ObjectMap,
    raw_name: []const u8,
    callback_id: ?i64,
    consts: []const std.json.Value,
    fields: []const std.json.Value,
    pack_expr: []const u8,
) !void {
    const struct_name = try sanitizeScopedName(gpa, raw_name);
    defer gpa.free(struct_name);

    try w.print("pub const {s} = extern struct {{\n", .{struct_name});

    var emitted_decl = false;
    if (callback_id) |id| {
        try w.print("    pub const callback_id: c_int = {d};\n", .{id});
        emitted_decl = true;
    }

    if (consts.len > 0) {
        var type_names = std.StringHashMap(void).init(gpa);
        defer type_names.deinit();
        if (getArray(root, "typedefs")) |typedefs| {
            for (typedefs) |item| {
                if (item != .object) continue;
                const name = getString(item.object, "typedef") orelse continue;
                try type_names.put(name, {});
            }
        }
        for (consts) |item| {
            if (item != .object) continue;
            const name = getString(item.object, "constname") orelse continue;
            const c_type = getString(item.object, "consttype") orelse continue;
            const val = getString(item.object, "constval") orelse continue;

            const zig_type = mapCType(c_type, .value);
            const zig_val = try translateConstVal(gpa, val, &type_names);
            defer gpa.free(zig_val);
            if (signedHexBitcastType(zig_type, zig_val)) |unsigned_type| {
                try w.print("    pub const {s}: {s} = @bitCast(@as({s}, {s}));\n", .{ name, zig_type, unsigned_type, zig_val });
            } else {
                try w.print("    pub const {s}: {s} = {s};\n", .{ name, zig_type, zig_val });
            }
            emitted_decl = true;
        }
    }

    if (emitted_decl and fields.len > 0) {
        try w.writeByte('\n');
    }

    for (fields) |field| {
        if (field != .object) continue;
        const field_name = getString(field.object, "fieldname") orelse continue;
        const field_type_c = getString(field.object, "fieldtype") orelse continue;

        const field_type = try mapCTypeAlloc(gpa, field_type_c, .struct_field);
        defer gpa.free(field_type);

        if (isPackOneTypedef(field_type_c)) {
            try w.print("    {s}: {s} align(1),\n", .{ field_name, field_type });
        } else {
            try w.print(
                "    {s}: {s} align(fieldAlign({s}, {s})),\n",
                .{ field_name, field_type, field_type, pack_expr },
            );
        }
    }

    try w.writeAll("};\n\n");
}

const FlatFnEntry = struct {
    name: []const u8,
    params: []const u8,
    ret: []const u8,
};

fn appendFlatMethods(
    gpa: Allocator,
    self_type: []const u8,
    methods: []const std.json.Value,
    seen_names: *std.StringHashMap(void),
    flat_fns: *std.ArrayList(FlatFnEntry),
) !void {
    for (methods) |method| {
        if (method != .object) continue;
        const flat_name = getString(method.object, "methodname_flat") orelse continue;
        if (seen_names.contains(flat_name)) continue;

        const ret_c = getString(method.object, "returntype") orelse "void";
        const params = getArray(method.object, "params") orelse &.{};

        var param_buf: std.Io.Writer.Allocating = .init(gpa);
        defer param_buf.deinit();
        const pw = &param_buf.writer;

        try pw.print("self: *{s}", .{self_type});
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

fn emitFlatBindings(
    gpa: Allocator,
    w: *std.Io.Writer,
    root: std.json.ObjectMap,
    options: GenerateOptions,
) !void {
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
            if (getArray(iface.object, "accessors")) |accessors| {
                for (accessors) |acc| {
                    if (acc != .object) continue;
                    const name_flat = getString(acc.object, "name_flat") orelse continue;
                    if (seen_names.contains(name_flat)) continue;

                    const owned_name = try gpa.dupe(u8, name_flat);
                    try seen_names.put(owned_name, {});
                    try flat_fns.append(gpa, .{
                        .name = owned_name,
                        .params = try gpa.dupe(u8, ""),
                        .ret = try gpa.print("?*{s}", .{class_name}),
                    });
                }
            }
            const methods = getArray(iface.object, "methods") orelse continue;
            try appendFlatMethods(gpa, class_name, methods, &seen_names, &flat_fns);
        }
    }

    if (getArray(root, "structs")) |structs| {
        for (structs) |item| {
            if (item != .object) continue;
            const raw_struct_name = getString(item.object, "struct") orelse continue;
            const methods = getArray(item.object, "methods") orelse continue;
            const struct_name = try sanitizeScopedName(gpa, raw_struct_name);
            defer gpa.free(struct_name);
            try appendFlatMethods(gpa, struct_name, methods, &seen_names, &flat_fns);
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
    for (options.extra_platform_packed_structs) |name| {
        if (std.mem.eql(u8, struct_name, name)) return "platform_pack";
    }
    return "64";
}

fn isPackOneTypedef(c_type_raw: []const u8) bool {
    var c_type = std.mem.trim(u8, c_type_raw, " \t");
    if (std.mem.indexOfScalar(u8, c_type, '[')) |lbracket| {
        c_type = std.mem.trim(u8, c_type[0..lbracket], " \t");
    }
    for (pack_one_typedefs) |name| {
        if (std.mem.eql(u8, c_type, name)) return true;
    }
    return false;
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
    if (std.mem.eql(u8, c_type, "int8_t")) return "i8";
    if (std.mem.eql(u8, c_type, "uint8_t")) return "u8";
    if (std.mem.eql(u8, c_type, "int16_t")) return "i16";
    if (std.mem.eql(u8, c_type, "uint16_t")) return "u16";
    if (std.mem.eql(u8, c_type, "int32_t")) return "c_int";
    if (std.mem.eql(u8, c_type, "uint32_t")) return "u32";
    if (std.mem.eql(u8, c_type, "int64_t")) return "i64";
    if (std.mem.eql(u8, c_type, "uint64_t")) return "u64";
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

    if (std.mem.endsWith(u8, c_type, "&")) {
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

    if (std.mem.startsWith(u8, c_type, "const ")) {
        const inner = std.mem.trim(u8, c_type["const ".len..], " \t");
        return mapCTypeAlloc(gpa, inner, ctx);
    }

    return sanitizeScopedName(gpa, c_type);
}

fn sanitizeScopedName(gpa: Allocator, name: []const u8) ![]u8 {
    if (std.mem.indexOf(u8, name, "::") == null) {
        return gpa.dupe(u8, name);
    }
    return std.mem.replaceOwned(u8, gpa, name, "::", "_");
}

fn hasJsonEntry(
    root: std.json.ObjectMap,
    section: []const u8,
    key: []const u8,
    name: []const u8,
) bool {
    const list = getArray(root, section) orelse return false;
    for (list) |item| {
        if (item != .object) continue;
        const found = getString(item.object, key) orelse continue;
        if (std.mem.eql(u8, found, name)) return true;
    }
    return false;
}

fn isTypeDefined(root: std.json.ObjectMap, name: []const u8) bool {
    const checks = [_]struct { section: []const u8, key: []const u8 }{
        .{ .section = "typedefs", .key = "typedef" },
        .{ .section = "enums", .key = "enumname" },
        .{ .section = "structs", .key = "struct" },
        .{ .section = "callback_structs", .key = "struct" },
        .{ .section = "interfaces", .key = "classname" },
    };
    for (checks) |check| {
        if (hasJsonEntry(root, check.section, check.key, name)) return true;
    }
    for (supplemental_typedefs) |entry| {
        if (std.mem.eql(u8, entry.name, name)) return true;
    }
    for (supplemental_structs) |entry| {
        if (std.mem.eql(u8, entry.name, name)) return true;
    }
    for (supplemental_enums) |entry| {
        if (std.mem.eql(u8, entry.name, name)) return true;
    }
    return false;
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
