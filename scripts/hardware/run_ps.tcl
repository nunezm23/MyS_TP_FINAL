if {$argc != 4} {
    puts stderr "Uso: run_ps.tcl prepare|run URL HDF ELF"
    exit 2
}
lassign $argv action url hdf elf
if {[catch {
    connect -url $url
    puts [targets]
    targets -set -filter {name =~ "ARM*#0"}
    switch -- $action {
        prepare {
            # En esta plataforma rst -processor deja el Cortex-A9 detenido.
            rst -processor
            loadhw -hw $hdf
            set init [file join [file dirname $hdf] ps7_init.tcl]
            namespace eval xsdb [list source $init]
            namespace eval xsdb {ps7_init; ps7_post_config}
            dow $elf
        }
        run { con }
        default { error "Operacion desconocida: $action" }
    }
    puts "MYS_PS_OK=$action"
    disconnect
} details]} {
    puts stderr $details
    puts stderr $::errorInfo
    exit 2
}
exit 0
