if {$argc != 3} {
    puts stderr "Uso: build_software.tcl HDF WORKSPACE FUENTES"
    exit 2
}
lassign $argv hdf workspace sources
if {[catch {
    if {[file exists $workspace]} {error "El workspace debe ser nuevo: $workspace"}
    setws $workspace
    createhw -name mys_hw -hwspec $hdf
    createbsp -name mys_bsp -hwproject mys_hw -proc ps7_cortexa9_0 -os standalone
    configbsp -bsp mys_bsp stdin ps7_uart_0
    configbsp -bsp mys_bsp stdout ps7_uart_0
    regenbsp -bsp mys_bsp
    createapp -name mys_app -hwproject mys_hw -proc ps7_cortexa9_0 -bsp mys_bsp -os standalone -lang C -app {Empty Application}
    importsources -name mys_app -path $sources
    projects -build
    set bsp [file join $workspace mys_bsp ps7_cortexa9_0 include]
    set elf [file join $workspace mys_app Debug mys_app.elf]
    foreach file [list [file join $bsp xparameters.h] [file join $bsp xllfifo.h] [file join $bsp xuartps.h] $elf] {
        if {![file isfile $file] || [file size $file] == 0} {error "Falta artefacto de esta ejecución: $file"}
    }
    puts "MYS_SDK_BUILD_OK=$elf"
} details]} {
    puts stderr $details
    puts stderr $::errorInfo
    exit 2
}
exit 0
