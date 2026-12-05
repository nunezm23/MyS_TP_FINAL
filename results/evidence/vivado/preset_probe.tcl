if {[catch {
    set board_repo [file normalize boards]
    set_param board.repoPaths [list $board_repo]
    set board [get_board_parts -quiet digilentinc.com:arty-z7-10:part0:1.1]
    puts "PUBLISHED_BOARD=$board"
    if {[llength $board] != 1} { error "Expected Arty Z7-10 board was not found" }
    create_project -in_memory -part xc7z010clg400-1
    set_property board_part $board [current_project]
    create_bd_design preset_probe
    create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps
    apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} [get_bd_cells ps]
    set ps [get_bd_cells ps]
    set_property -dict {CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100 CONFIG.PCW_FPGA_FCLK0_ENABLE 1 CONFIG.PCW_USE_M_AXI_GP0 1} $ps
    foreach key {PCW_FPGA0_PERIPHERAL_FREQMHZ PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ PCW_USE_M_AXI_GP0 PCW_UART0_PERIPHERAL_ENABLE PCW_UART0_UART0_IO PCW_UART0_BAUD_RATE PCW_UART1_PERIPHERAL_ENABLE PCW_UIPARAM_DDR_PARTNO PCW_UIPARAM_DDR_FREQ_MHZ PCW_UIPARAM_DDR_BUS_WIDTH PCW_DDR_RAM_HIGHADDR} { puts "PRESET $key=[get_property CONFIG.$key $ps]" }
    puts "BOARD_PORTS=[get_bd_intf_ports]"
    create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst
    connect_bd_net [get_bd_pins ps/FCLK_RESET0_N] [get_bd_pins rst/ext_reset_in]
    connect_bd_net [get_bd_pins ps/FCLK_CLK0] [get_bd_pins rst/slowest_sync_clk] [get_bd_pins ps/M_AXI_GP0_ACLK]
    puts "SOURCE_POLARITY=[get_property CONFIG.POLARITY [get_bd_pins ps/FCLK_RESET0_N]]"
    puts "EXT_RESET_HIGH_PRE_VALIDATE=[get_property CONFIG.C_EXT_RESET_HIGH [get_bd_cells rst]]"
    validate_bd_design
    puts "EXT_RESET_HIGH_POST_VALIDATE=[get_property CONFIG.C_EXT_RESET_HIGH [get_bd_cells rst]]"
    puts "LOCKED_PIN_PROPERTIES"
    report_property [get_bd_pins rst/dcm_locked]
    puts "BOARD_PROBE_COMPLETED"
} error]} { puts stderr $error; puts stderr $::errorInfo; exit 2 }
exit 0
