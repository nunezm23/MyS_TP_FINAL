if {[catch {
    puts "VERSION=[version]"
    puts "BPATH=[get_param board.repoPaths]"
    puts "BOARDS=[get_board_parts -quiet *arty*]"
    puts "PART=[get_parts -quiet xc7z010clg400-1]"
    puts "ZYNQ_PARTS=[llength [get_parts -filter {FAMILY == zynq}]]"
    puts "ACTIVE_PROJECT=[current_project -quiet]"
    create_project -in_memory -part xc7z010clg400-1
    foreach stem {processing_system7 axi_interconnect proc_sys_reset axi_fifo_mm_s ila} {
        puts "DEFS $stem = [get_ipdefs -all xilinx.com:ip:${stem}:*]"
        puts "CURRENT $stem = [get_ipdefs xilinx.com:ip:${stem}:*]"
    }
    foreach c {create_project apply_bd_automation generate_target make_wrapper write_hwdef write_sysdef write_debug_probes write_bitstream ipx::package_project ipx::add_bus_interface ipx::add_port_map ipx::associate_bus_interfaces ipx::save_core get_board_parts open_hw connect_hw_server get_hw_targets run_hw_ila wait_on_hw_ila upload_hw_ila write_hw_ila_data} {
        puts "COMMAND $c = [info commands $c]"
    }
    foreach c {write_hwdef write_sysdef write_debug_probes ipx::package_project ipx::associate_bus_interfaces write_hw_ila_data} {
        puts "HELP $c"; $c -help
    }
    create_bd_design catalog_probe
    foreach {cell def} {ps processing_system7:5.5 ic axi_interconnect:2.1 rst proc_sys_reset:5.0 fifo axi_fifo_mm_s:4.2 ila ila:6.2} {
        create_bd_cell -type ip -vlnv xilinx.com:ip:$def $cell
        set obj [get_bd_cells $cell]
        puts "INITIAL_CONFIG $cell"
        foreach key [lsort [list_property $obj]] {
            if {[string match CONFIG.* $key] && ($cell ni {ps ila} || [regexp -nocase {UART1|UART0|FPGA0|GP0|FCLK0|PROBE[0-9]_WIDTH|DATA_DEPTH|NUM_OF_PROBES|INPUT_PIPE_STAGES|EXT_RESET_HIGH} $key])} {
                puts "$key=[get_property $key $obj]"
            }
        }
    }
    set fifo [get_bd_cells fifo]
    set_property -dict {CONFIG.C_USE_RX_DATA 0 CONFIG.C_USE_TX_CTRL 0 CONFIG.C_USE_TX_DATA 1} $fifo
    set_property CONFIG.C_TX_FIFO_DEPTH 512 $fifo
    foreach cell {ps ic rst fifo ila} {
        puts "INTERFACES $cell=[get_bd_intf_pins /$cell/*]"
        puts "PINS $cell=[get_bd_pins /$cell/*]"
    }
    foreach obj [get_bd_intf_pins fifo/*] {
        puts "FIFO_PROPERTY $obj"
        report_property $obj
    }
    foreach pin [get_bd_pins fifo/*] {
        puts "FIFO_PIN $pin [get_property DIR $pin] [get_property LEFT $pin]:[get_property RIGHT $pin]"
    }
    foreach b [get_board_parts -quiet *arty*] {
        puts "BOARD $b"; report_property $b
    }
    puts "PROBE_COMPLETED"
} error]} { puts stderr $error; puts stderr $::errorInfo; exit 2 }
exit 0
