# Construye y verifica el diseño enrutado antes de exportar la entrega a SDK.
proc build_bitstream {out} {
    launch_runs synth_1 -jobs 4
    wait_on_run synth_1
    set synth [get_property STATUS [get_runs synth_1]]
    puts "SYNTH_STATUS=$synth"
    if {![string match {*Complete*} $synth]} { error "Sintesis fallida: $synth" }
    open_run synth_1
    report_utilization -file [file join $out utilization_synth.rpt]
    close_design

    launch_runs impl_1 -to_step write_bitstream -jobs 4
    wait_on_run impl_1
    set impl [get_property STATUS [get_runs impl_1]]
    puts "IMPL_STATUS=$impl"
    if {![string match {write_bitstream Complete*} $impl]} { error "Implementacion fallida: $impl" }

    open_run impl_1
    report_utilization -file [file join $out utilization_routed.rpt]
    report_utilization -hierarchical -file [file join $out utilization_hierarchical.rpt]
    check_timing -verbose -file [file join $out check_timing.rpt]
    report_clocks -file [file join $out clocks.rpt]
    report_clock_interaction -file [file join $out clock_interaction.rpt]
    report_drc -file [file join $out drc.rpt]
    report_route_status -file [file join $out route_status.rpt]
    set timing [report_timing_summary -delay_type min_max -check_timing_verbose -report_unconstrained -return_string]
    set timing_file [open [file join $out timing_summary.rpt] w]
    puts $timing_file $timing
    close $timing_file
    if {![regexp {\n\s+([-0-9.]+)\s+([-0-9.]+)\s+([0-9]+)\s+([0-9]+)\s+([-0-9.]+)\s+([-0-9.]+)\s+([0-9]+)\s+([0-9]+)\s+([-0-9.]+)\s+([-0-9.]+)\s+([0-9]+)\s+([0-9]+)\s*\n} $timing all wns tns sf st whs ths hf ht wpws tpws pf pt]} {
        error "No aparecen las metricas de temporizacion en timing_summary.rpt"
    }
    puts "TIMING WNS=$wns WHS=$whs WPWS=$wpws FAILED_SETUP=$sf FAILED_HOLD=$hf FAILED_PULSE=$pf"
    if {$wns < 0 || $whs < 0 || $wpws < 0 || $sf != 0 || $hf != 0 || $pf != 0} {
        error "No se cumplen las restricciones temporales"
    }
    set bad_drc [get_drc_violations -quiet -filter {SEVERITY == Error || SEVERITY == {Critical Warning}}]
    if {[llength $bad_drc]} { error "DRC critico: $bad_drc" }

    set impl_directory [get_property DIRECTORY [get_runs impl_1]]
    foreach stage {synth_1 impl_1} {
        set stage_dir [get_property DIRECTORY [get_runs $stage]]
        file copy [file join $stage_dir runme.log] [file join $out ${stage}.log]
    }
    set bit [file join $out system.bit]
    set ltx [file join $out system.ltx]
    set hwdef [file join $out system.hwdef]
    set hdf [file join $out system.hdf]
    file copy [file join $impl_directory system_wrapper.bit] $bit
    write_debug_probes -force $ltx
    write_hwdef -force $hwdef
    set mmi [file join $impl_directory system_wrapper.mmi]
    if {[file isfile $mmi]} {
        write_sysdef -force -hwdef $hwdef -bitfile $bit -meminfo $mmi $hdf
    } else {
        write_sysdef -force -hwdef $hwdef -bitfile $bit $hdf
    }
    foreach artifact [list $bit $ltx $hdf] {
        if {![file isfile $artifact] || [file size $artifact] == 0} {
            error "Artefacto ausente o vacio: $artifact"
        }
    }
    puts "VIVADO_BUILD_COMPLETE $out"
}
