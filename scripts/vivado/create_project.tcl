# Punto de entrada Vivado 2018.3 para ejecutar las etapas de la fase 2.
if {[catch {
    if {$argc != 4} { error "Uso: create_project.tcl <fuentes> <build> <repo placa> <profundidad ILA>" }
    lassign $argv source_root run_directory board_repo ila_depth
    set script_dir [file dirname [file normalize [info script]]]
    set source_root [file normalize $source_root]
    set run_directory [file normalize $run_directory]
    set board_repo [file normalize $board_repo]
    set part xc7z010clg400-1
    set board_id digilentinc.com:arty-z7-10:part0:1.1
    puts [version]
    if {[version -short] ne "2018.3"} { error "Se requiere Vivado 2018.3" }
    if {$ila_depth ni {4096 8192}} { error "Profundidad ILA invalida: $ila_depth" }
    set_param general.maxThreads 4
    source [file join $script_dir package_ip.tcl]
    source [file join $script_dir create_bd.tcl]
    source [file join $script_dir build_bitstream.tcl]

    set_param board.repoPaths [list $board_repo]
    set board [get_board_parts $board_id]
    if {[llength $board] != 1 || [get_property PART_NAME $board] ne $part} {
        error "Preset de placa incompatible: $board"
    }
    set ip_repo [package_axis_to_spi $source_root $run_directory $part]
    create_project soc [file join $run_directory soc] -part $part
    set_property board_part $board [current_project]
    set_property ip_repo_paths [list $ip_repo] [current_project]
    update_ip_catalog
    create_system_bd $ila_depth
    set bd [get_files system.bd]
    generate_target all $bd
    set wrapper [make_wrapper -files $bd -top]
    add_files -norecurse $wrapper
    set_property top system_wrapper [current_fileset]
    update_compile_order -fileset sources_1

    set out [file join $run_directory export]
    file mkdir $out
    build_bitstream $out
} message options]} {
    puts stderr "VIVADO_BUILD_FAILED: $message"
    puts stderr [dict get $options -errorinfo]
    exit 1
}
exit 0
