if {[catch {
    setws [file normalize ws]
    createhw -name smoke_hw -hwspec {C:/Xilinx/SDK/2018.3/data/embeddedsw/lib/hwplatform_templates/zed_hw_platform/system.hdf}
    createbsp -name smoke_bsp -hwproject smoke_hw -proc ps7_cortexa9_0 -os standalone
    createapp -name smoke_app -hwproject smoke_hw -proc ps7_cortexa9_0 -bsp smoke_bsp -os standalone -lang C -app {Hello World}
    projects -build
    set elfs [glob -nocomplain -directory [file normalize ws/smoke_app] */*.elf]
    if {[llength $elfs] == 0} {error {No smoke ELF generated}}
    puts "SDK_SMOKE_ELF=$elfs"
} msg]} {puts stderr $msg; exit 2}
exit 0
