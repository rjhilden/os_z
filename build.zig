const std = @import("std");

const Allocator = std.mem.Allocator;
const ResolvedTarget = std.Build.ResolvedTarget;
const OptimizeMode = std.builtin.OptimizeMode;
const Import = std.Build.Module.Import;

// zig fmt: off
const build_iso_command: []const []const u8 = &.{
    "genisoimage",
    "-R",
    "-b", "boot/grub/stage2_eltorito",
    "-no-emul-boot",
    "-boot-load-size", "4",
    "-A", "os",
    "-input-charset", "utf8",
    "-quiet",
    "-boot-info-table",
};

const run_vm_command: []const []const u8 = &.{
    "qemu-system-i386",
    "-cpu", "qemu32",
    "-m", "32",
    "-boot", "order=d",
    "-rtc", "base=localtime,clock=host",
    "-chardev", "file,id=log,path=qemulog.txt",
    "-serial", "stdio",
    "-cdrom", // iso file arg
};
// zig fmt: on

pub fn build(b: *std.Build) void {
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .x86,
        .os_tag = .freestanding,
        .abi = .none,
        .ofmt = .elf,
    });
    const optimize = b.standardOptimizeOption(.{});

    const nasm = b.addSystemCommand(&.{ "nasm", "-f", "elf32" });
    nasm.addFileArg(b.path("src/loader.s"));
    const loader_obj = nasm.addPrefixedOutputFileArg("-o", "loader.o");

    const kernel = b.addExecutable(.{
        .name = "kernel.elf",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/kmain.zig"),
            .target = target,
            .optimize = optimize,
            .stack_check = false,
            .stack_protector = false,
            .imports = buildKernelModules(b, b.allocator, target, optimize),
        }),
    });
    kernel.entry = .disabled;
    kernel.root_module.addObjectFile(loader_obj);
    kernel.linker_script = b.path("src/link.ld");

    const gen_iso_dir = b.addWriteFiles();
    _ = gen_iso_dir.addCopyDirectory(b.path("src/grub"), "iso/boot/grub", .{});
    _ = gen_iso_dir.addCopyFile(kernel.getEmittedBin(), "iso/boot/kernel.elf");

    const build_kernel = b.step("kernel", "Builds and installs the kernel into the iso dir");
    build_kernel.dependOn(&gen_iso_dir.step);

    const iso_path = b.pathJoin(&.{b.getInstallPath(.prefix, "os.iso")});
    const build_iso = b.addSystemCommand(build_iso_command);
    build_iso.addArgs(&.{ "-o", iso_path });
    build_iso.addDirectoryArg(gen_iso_dir.getDirectory().path(b, "iso"));

    build_iso.step.dependOn(build_kernel);

    const build_iso_step = b.step("iso", "Build the OS ISO");
    build_iso_step.dependOn(&build_iso.step);
    b.default_step = build_iso_step;

    const run_vm = b.addSystemCommand(run_vm_command);
    run_vm.addArg(iso_path);

    const run_vm_step = b.step("runvm", "Run the ISO in qemu (does not build the ISO)");
    run_vm_step.dependOn(&run_vm.step);

    if (b.args) |args| run_vm.addArgs(args);
}

fn buildKernelModules(b: *std.Build, gpa: Allocator, target: ResolvedTarget, optimize: OptimizeMode) []const Import {
    const imports: []const Import = &.{
        .{
            .name = "io",
            .module = b.addModule("io", .{
                .root_source_file = b.path("src/io/io.zig"),
                .target = target,
                .optimize = optimize,
                .stack_check = false,
                .stack_protector = false,
            }),
        },
    };

    return gpa.dupe(Import, imports) catch @panic("OOM");
}
