const std = @import("std");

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

    const io_module = b.addModule("io", .{
        .root_source_file = b.path("src/io/io.zig"),
        .target = target,
        .optimize = optimize,
        .stack_check = false,
        .stack_protector = false,
    });

    const kernel = b.addExecutable(.{
        .name = "kernel.elf",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/kmain.zig"),
            .target = target,
            .optimize = optimize,
            .stack_check = false,
            .stack_protector = false,
            .imports = &.{
                .{ .name = "io", .module = io_module },
            },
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

    const build_iso = b.addSystemCommand(&.{
        "genisoimage",
        "-R",
        "-b",
        "boot/grub/stage2_eltorito",
        "-no-emul-boot",
        "-boot-load-size",
        "4",
        "-A",
        "os",
        "-input-charset",
        "utf8",
        "-quiet",
        "-boot-info-table",
        "-o",
        "out/os.iso",
    });
    build_iso.addDirectoryArg(gen_iso_dir.getDirectory().path(b, "iso"));
    build_iso.step.dependOn(build_kernel);
    build_iso.has_side_effects = true;

    const build_iso_step = b.step("iso", "Build the OS ISO");
    build_iso_step.dependOn(&build_iso.step);

    const run_vm = b.addSystemCommand(&.{ "qemu-system-i386", "-readconfig", "qemurc.cfg", "-cpu", "qemu32" });
    const run_vm_step = b.step("runvm", "Run the OS in qemu");
    run_vm_step.dependOn(&run_vm.step);

    if (b.args) |args| run_vm.addArgs(args);
}
