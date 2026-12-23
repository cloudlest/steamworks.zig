const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const sdk_root = b.option(
        std.Build.LazyPath,
        "steamworks_sdk",
        "Steamworks SDK root containing public/steam and redistributable_bin",
    );
    const dynamic_load = b.option(
        bool,
        "dynamic_load",
        "Emit runtime VTable bindings without link-time extern declarations",
    ) orelse false;

    const use_llvm = selectUseLlvm(target.result, optimize);
    const link_libc = target.result.os.tag != .windows or !dynamic_load;

    const gen_mod = b.createModule(.{
        .root_source_file = b.path("tools/gen.zig"),
        .target = b.graph.host,
        .optimize = .fast,
    });
    const gen_exe = b.addExecutable(.{
        .name = "steamworks-gen",
        .root_module = gen_mod,
    });

    const sdk_headers = if (sdk_root) |root| b.addWriteFiles().addCopyDirectory(
        root.path(b, "public/steam"),
        "steam",
        .{ .include_extensions = &.{ ".h", ".json" } },
    ) else null;
    const raw_zig = if (sdk_headers) |headers|
        addGenStep(b, gen_exe, headers, if (dynamic_load) "vtable" else "extern")
    else blk: {
        const fail_step = b.addFail("steamworks_sdk is required (pass -Dsteamworks_sdk=/path/to/sdk or .steamworks_sdk in b.dependency)");
        const missing_raw = b.addWriteFiles();
        missing_raw.step.dependOn(&fail_step.step);
        break :blk missing_raw.add("raw.zig", "");
    };
    const raw_mod = b.createModule(.{
        .root_source_file = raw_zig,
        .target = target,
        .optimize = optimize,
        .link_libc = link_libc,
    });

    const steamworks_mod = b.addModule("steamworks", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = link_libc,
        .imports = &.{
            .{ .name = "raw", .module = raw_mod },
        },
    });
    if (sdk_root) |root| {
        if (SteamRedist.find(b, root, target.result)) |redist| {
            redist.configure(b, steamworks_mod, dynamic_load);

            const files = b.addWriteFiles();
            _ = files.addCopyFile(redist.directory.path(b, redist.filename), redist.filename);
            b.addNamedLazyPath("steamworks_runtime", files.getDirectory());
            b.installDirectory(.{
                .source_dir = files.getDirectory(),
                .install_dir = .bin,
                .install_subdir = "",
            });
        }
    }

    const lib = b.addLibrary(.{
        .linkage = .static,
        .name = "steamworks",
        .root_module = steamworks_mod,
        .use_llvm = use_llvm,
    });
    b.installArtifact(lib);

    const example_files = [_]struct { name: []const u8, path: []const u8 }{
        .{ .name = "basic_client", .path = "examples/basic_client.zig" },
        .{ .name = "manual_dispatch", .path = "examples/manual_dispatch.zig" },
        .{ .name = "matchmaking_lobby", .path = "examples/matchmaking_lobby.zig" },
    };

    const examples_step = b.step("examples", "Compile all example programs");
    for (example_files) |example| {
        const ex_mod = b.createModule(.{
            .root_source_file = b.path(example.path),
            .target = target,
            .optimize = optimize,
            .link_libc = link_libc,
            .imports = &.{
                .{ .name = "steamworks", .module = steamworks_mod },
            },
        });

        if (dynamic_load or sdk_root != null) {
            const ex_exe = b.addExecutable(.{
                .name = example.name,
                .root_module = ex_mod,
                .use_llvm = use_llvm,
            });
            examples_step.dependOn(&ex_exe.step);
            if (sdk_root != null) b.installArtifact(ex_exe);
        } else {
            const ex_obj = b.addObject(.{
                .name = example.name,
                .root_module = ex_mod,
                .use_llvm = use_llvm,
            });
            examples_step.dependOn(&ex_obj.step);
        }
    }
    b.getInstallStep().dependOn(examples_step);

    // Unit tests run against MockBackend and std.DynLib without requiring a local Steamworks redistributable.
    const test_raw_zig = if (dynamic_load and sdk_headers != null)
        raw_zig
    else if (sdk_headers) |headers|
        addGenStep(b, gen_exe, headers, "vtable")
    else
        addFixtureGenStep(b, gen_exe, "vtable");

    const test_raw_mod = b.createModule(.{
        .root_source_file = test_raw_zig,
        .target = target,
        .optimize = optimize,
    });
    const test_steamworks_mod = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "raw", .module = test_raw_mod },
        },
    });
    const gen_test_mod = b.createModule(.{
        .root_source_file = b.path("tools/gen.zig"),
        .target = target,
        .optimize = optimize,
    });

    const tests_mod = b.createModule(.{
        .root_source_file = b.path("tests/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "steamworks", .module = test_steamworks_mod },
            .{ .name = "raw", .module = test_raw_mod },
            .{ .name = "gen", .module = gen_test_mod },
        },
    });

    const unit_tests = b.addTest(.{
        .name = "steamworks-tests",
        .root_module = tests_mod,
        .use_llvm = use_llvm,
    });
    const run_unit_tests = b.addRunArtifact(unit_tests);

    const test_step = b.step("test", "Run all unit, layout, dispatch, and mock-backend tests");
    test_step.dependOn(&run_unit_tests.step);

    const abi_step = b.step("test-abi", "Run opt-in C++ static_assert ABI verification across Linux, macOS, and Windows");
    const abi_mod = b.createModule(.{
        .root_source_file = b.path("tests/abi_check.zig"),
        .target = b.graph.host,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "raw", .module = test_raw_mod },
        },
    });
    const abi_exe = b.addExecutable(.{
        .name = "steamworks-abi-check",
        .root_module = abi_mod,
    });
    const run_abi = b.addRunArtifact(abi_exe);
    if (sdk_root) |root| run_abi.addDirectoryArg2(root, .{});
    abi_step.dependOn(&run_abi.step);
}

fn addGenStep(
    b: *std.Build,
    gen_exe: *std.Build.Step.Compile,
    sdk_headers: std.Build.LazyPath,
    mode: []const u8,
) std.Build.LazyPath {
    const gen_run = b.addRunArtifact(gen_exe);
    gen_run.addArg("--input");
    gen_run.addFileArg2(sdk_headers.path(b, "steam_api.json"), .{});
    gen_run.addArg("--headers-dir");
    gen_run.addDirectoryArg2(sdk_headers, .{});

    gen_run.addArgs(&.{ "--mode", mode });
    gen_run.addArg("--output");
    return gen_run.addOutputFileArg2("raw.zig", .{});
}

fn addFixtureGenStep(
    b: *std.Build,
    gen_exe: *std.Build.Step.Compile,
    mode: []const u8,
) std.Build.LazyPath {
    const gen_run = b.addRunArtifact(gen_exe);
    gen_run.addArg("--input");
    gen_run.addFileArg2(b.path("tests/fixtures/mini_steam_api.json"), .{});
    gen_run.addArgs(&.{ "--mode", mode });
    gen_run.addArg("--output");
    return gen_run.addOutputFileArg2("raw.zig", .{});
}

fn selectUseLlvm(target: std.Target, optimize: std.lang.Optimize) ?bool {
    if (optimize != .debug) return null;
    if (target.cpu.arch == .x86_64 and target.os.tag == .linux) {
        return false;
    }
    return null;
}

pub fn linkSteamRedist(
    b: *std.Build,
    compile: *std.Build.Step.Compile,
    sdk_root: std.Build.LazyPath,
    target: std.Target,
) void {
    linkSteamRedistModule(b, compile.root_module, sdk_root, target);
}

pub fn linkSteamRedistModule(
    b: *std.Build,
    mod: *std.Build.Module,
    sdk_root: std.Build.LazyPath,
    target: std.Target,
) void {
    if (SteamRedist.find(b, sdk_root, target)) |redist| redist.configure(b, mod, false);
}

const SteamRedist = struct {
    directory: std.Build.LazyPath,
    filename: []const u8,
    import_library: ?[]const u8 = null,
    rpath: ?[]const u8 = null,

    fn find(b: *std.Build, sdk_root: std.Build.LazyPath, target: std.Target) ?SteamRedist {
        const bin = sdk_root.path(b, "redistributable_bin");
        return switch (target.os.tag) {
            .linux => .{
                .directory = bin.path(b, switch (target.cpu.arch) {
                    .x86_64 => "linux64",
                    .aarch64 => "linuxarm64",
                    .x86 => "linux32",
                    else => return null,
                }),
                .filename = "libsteam_api.so",
                .rpath = "$ORIGIN",
            },
            .macos => .{
                .directory = bin.path(b, "osx"),
                .filename = "libsteam_api.dylib",
                .rpath = "@loader_path",
            },
            .windows => if (target.cpu.arch == .x86_64) .{
                .directory = bin.path(b, "win64"),
                .filename = "steam_api64.dll",
                .import_library = "steam_api64.lib",
            } else null,
            else => null,
        };
    }

    fn configure(self: SteamRedist, b: *std.Build, mod: *std.Build.Module, dynamic_load: bool) void {
        if (!dynamic_load) mod.addObjectFile(self.directory.path(b, self.import_library orelse self.filename));
        if (self.rpath) |rpath| mod.addRPathSpecial(rpath);
    }
};
