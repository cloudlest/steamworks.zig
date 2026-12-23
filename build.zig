const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const sdk_path = b.option(
        []const u8,
        "steamworks_sdk",
        "Path to the local Steamworks SDK root directory",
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

    const raw_zig = addGenStep(b, gen_exe, sdk_path, if (dynamic_load) "vtable" else "extern");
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
    if (!dynamic_load) {
        if (sdk_path) |sdk_root| {
            linkSteamRedistModule(b, steamworks_mod, sdk_root, target.result);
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

        if (dynamic_load or sdk_path != null) {
            const ex_exe = b.addExecutable(.{
                .name = example.name,
                .root_module = ex_mod,
                .use_llvm = use_llvm,
            });
            examples_step.dependOn(&ex_exe.step);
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
    const test_raw_zig = if (dynamic_load)
        raw_zig
    else
        addGenStep(b, gen_exe, sdk_path, "vtable");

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
    const abi_options = b.addOptions();
    abi_options.addOption(?[]const u8, "steamworks_sdk", sdk_path);

    const abi_mod = b.createModule(.{
        .root_source_file = b.path("tests/abi_check.zig"),
        .target = b.graph.host,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "raw", .module = test_raw_mod },
            .{ .name = "abi_options", .module = abi_options.createModule() },
        },
    });
    const abi_exe = b.addExecutable(.{
        .name = "steamworks-abi-check",
        .root_module = abi_mod,
    });
    const run_abi = b.addRunArtifact(abi_exe);
    abi_step.dependOn(&run_abi.step);
}

fn addGenStep(
    b: *std.Build,
    gen_exe: *std.Build.Step.Compile,
    sdk_path: ?[]const u8,
    mode: []const u8,
) std.Build.LazyPath {
    const gen_run = b.addRunArtifact(gen_exe);
    gen_run.addArg("--input");
    if (sdk_path) |sdk_root| {
        const json_path = b.pathJoin(&.{ sdk_root, "public", "steam", "steam_api.json" });
        gen_run.addFileArg(.{ .cwd_relative = json_path });

        const headers_dir = b.pathJoin(&.{ sdk_root, "public", "steam" });
        gen_run.addArgs(&.{ "--headers-dir", headers_dir });
    } else {
        gen_run.addFileArg(b.path("tests/fixtures/mini_steam_api.json"));
    }

    gen_run.addArgs(&.{ "--mode", mode });
    gen_run.addArg("--output");
    return gen_run.addOutputFileArg("raw.zig");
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
    sdk_root: []const u8,
    target: std.Target,
) void {
    linkSteamRedistModule(b, compile.root_module, sdk_root, target);
}

pub fn linkSteamRedistModule(
    b: *std.Build,
    mod: *std.Build.Module,
    sdk_root: []const u8,
    target: std.Target,
) void {
    switch (target.os.tag) {
        .linux => {
            const lib_dir = b.pathJoin(&.{ sdk_root, "redistributable_bin", "linux64" });
            mod.addLibraryPath(.{ .cwd_relative = lib_dir });
            mod.addRPath(.{ .cwd_relative = lib_dir });
            mod.linkSystemLibrary("steam_api", .{});
        },
        .macos => {
            const lib_dir = b.pathJoin(&.{ sdk_root, "redistributable_bin", "osx" });
            mod.addLibraryPath(.{ .cwd_relative = lib_dir });
            mod.addRPath(.{ .cwd_relative = lib_dir });
            mod.linkSystemLibrary("steam_api", .{});
        },
        .windows => {
            const lib_dir = b.pathJoin(&.{ sdk_root, "redistributable_bin", "win64" });
            mod.addLibraryPath(.{ .cwd_relative = lib_dir });
            mod.linkSystemLibrary("steam_api64", .{});
        },
        else => {},
    }
}
