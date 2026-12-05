# Vivado 2018.3: identificacion, programacion volatil y captura ILA.
if {$argc < 2} {
    puts stderr {Uso: hardware.tcl descubrir|programar|capturar SERIAL [argumentos]}
    exit 2
}
lassign $argv action serial bit ltx output depth position trigger

proc find_probe {ila name} {
    set probe [get_hw_probes -quiet -of_objects $ila -filter "NAME == system_i/$name"]
    if {[llength $probe] != 1} {error "Sonda ILA no identificada: $name"}
    return $probe
}

if {[catch {
    open_hw
    connect_hw_server -url localhost:3121
    set targets [get_hw_targets -quiet]
    puts "JTAG_TARGETS=$targets"
    set target [lsearch -all -inline -nocase -glob $targets "*/Digilent/$serial"]
    if {[llength $target] != 1} {error "No se encontro un unico objetivo Arty Z7-10 con serial $serial"}
    current_hw_target $target
    open_hw_target
    set devices [get_hw_devices]
    puts "JTAG_DEVICES=$devices"
    set device [get_hw_devices -quiet xc7z010_1]
    if {[llength $device] != 1 || [get_property PART $device] ne {xc7z010} ||
        [string tolower [get_property IDCODE_HEX $device]] ne {13722093}} {
        error "Identidad FPGA inesperada: $devices"
    }
    puts "JTAG_VERIFIED=$target [get_property PART $device] [get_property IDCODE_HEX $device]"
    switch -- $action {
        descubrir {}
        programar {
            set_property PROGRAM.FILE $bit $device
            set_property PROBES.FILE $ltx $device
            program_hw_devices $device
        }
        capturar {
            set_property PROBES.FILE $ltx $device
            refresh_hw_device $device
            set ila [get_hw_ilas -of_objects $device]
            if {[llength $ila] != 1} {error "Se esperaba una ILA: $ila"}
            puts "ILA_PROBES=[get_hw_probes -of_objects $ila]"
            set_property CONTROL.DATA_DEPTH $depth $ila
            set_property CONTROL.TRIGGER_POSITION $position $ila
            set_property CONTROL.TRIGGER_CONDITION AND $ila
            if {$trigger eq {cs}} {
                set_property TRIGGER_COMPARE_VALUE {eq1'bF} [find_probe $ila spi_cs_n]
            } else {
                set_property TRIGGER_COMPARE_VALUE "eq32'h$trigger" [find_probe $ila axis_tdata]
                set_property TRIGGER_COMPARE_VALUE {eq1'b1} [find_probe $ila axis_tvalid]
                set_property TRIGGER_COMPARE_VALUE {eq1'b1} [find_probe $ila axis_tready]
            }
            run_hw_ila $ila
            set marker [open "$output.armed" w]
            puts $marker "ILA_ARMED=$output"
            close $marker
            wait_on_hw_ila -timeout 1 $ila
            set data [upload_hw_ila_data $ila]
            write_hw_ila_data -force "$output.ila" $data
            write_hw_ila_data -force -csv_file "$output.csv" $data
        }
        default {error "Operacion desconocida: $action"}
    }
    puts "MYS_HW_OK=$action"
} details]} {
    puts stderr $details
    puts stderr $::errorInfo
    catch {close_hw}
    exit 2
}
close_hw_target
disconnect_hw_server
close_hw
exit 0
