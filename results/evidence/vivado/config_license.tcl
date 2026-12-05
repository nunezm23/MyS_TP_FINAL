if {[catch {
    puts "LICENSE_VARS:"
    foreach name {XILINXD_LICENSE_FILE LM_LICENSE_FILE} {
        puts "$name present=[info exists ::env($name)]"
    }
    create_project -in_memory -part xc7z010clg400-1
    create_bd_design config_probe
    create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps
    set ps [get_bd_cells ps]
    set_property -dict {CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100 CONFIG.PCW_FPGA_FCLK0_ENABLE 1 CONFIG.PCW_USE_M_AXI_GP0 1 CONFIG.PCW_UART0_PERIPHERAL_ENABLE 1 CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15}} $ps
    foreach key {PCW_FPGA0_PERIPHERAL_FREQMHZ PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ PCW_UART0_PERIPHERAL_ENABLE PCW_UART0_UART0_IO PCW_UART0_BAUD_RATE} { puts "PS $key=[get_property CONFIG.$key $ps]" }
    create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst
    set_property CONFIG.C_EXT_RESET_HIGH 0 [get_bd_cells rst]
    puts "RESET_EXT_HIGH=[get_property CONFIG.C_EXT_RESET_HIGH [get_bd_cells rst]]"
    create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 ic
    set_property -dict {CONFIG.NUM_SI 1 CONFIG.NUM_MI 1} [get_bd_cells ic]
    puts "IC_INTERFACES=[get_bd_intf_pins ic/*]"
    create_bd_cell -type ip -vlnv xilinx.com:ip:ila:6.2 ila
    set ila [get_bd_cells ila]
    foreach key [lsort [list_property $ila]] {
        if {[regexp -nocase {MONITOR_TYPE|INTERFACE_TYPE|DATA_DEPTH|NUM_OF_PROBES} $key]} { puts "ILA $key=[get_property $key $ila]" }
    }
    set_property -dict {CONFIG.C_MONITOR_TYPE Native CONFIG.C_NUM_OF_PROBES 9 CONFIG.C_PROBE0_WIDTH 32 CONFIG.C_DATA_DEPTH 8192} $ila
    puts "ILA_PINS=[get_bd_pins ila/*]"
    puts "ILA_8192=[get_property CONFIG.C_DATA_DEPTH $ila]"
    set_property CONFIG.C_DATA_DEPTH 4096 $ila
    puts "ILA_4096=[get_property CONFIG.C_DATA_DEPTH $ila]"
    close_project
    read_verilog smoke_ff.v
    synth_design -top smoke_ff -part xc7z010clg400-1 -mode out_of_context
    puts "LICENSE_SMOKE_COMPLETED"
} error]} { puts stderr $error; puts stderr $::errorInfo; exit 2 }
exit 0
