if {[catch {
    set part xc7z010clg400-1
    report_property [get_parts $part]
    create_project -in_memory -part $part
    create_bd_design gp0_probe
    create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps
    create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 ic
    create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 reset
    create_bd_cell -type ip -vlnv xilinx.com:ip:axi_fifo_mm_s:4.2 fifo
    set_property -dict {CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100 CONFIG.PCW_FPGA_FCLK0_ENABLE 1 CONFIG.PCW_USE_M_AXI_GP0 1 CONFIG.PCW_M_AXI_GP0_FREQMHZ 100} [get_bd_cells ps]
    set_property -dict {CONFIG.NUM_SI 1 CONFIG.NUM_MI 1} [get_bd_cells ic]
    set_property -dict {CONFIG.C_USE_RX_DATA 0 CONFIG.C_USE_TX_CTRL 0 CONFIG.C_USE_TX_DATA 1 CONFIG.C_DATA_INTERFACE_TYPE 0 CONFIG.C_USE_TX_CUT_THROUGH 0 CONFIG.C_TX_FIFO_DEPTH 512 CONFIG.C_HAS_AXIS_TKEEP false CONFIG.C_HAS_AXIS_TSTRB false} [get_bd_cells fifo]
    connect_bd_net [get_bd_pins ps/FCLK_CLK0] [get_bd_pins ps/M_AXI_GP0_ACLK] [get_bd_pins reset/slowest_sync_clk] [get_bd_pins ic/ACLK] [get_bd_pins ic/S00_ACLK] [get_bd_pins ic/M00_ACLK] [get_bd_pins fifo/s_axi_aclk]
    connect_bd_net [get_bd_pins ps/FCLK_RESET0_N] [get_bd_pins reset/ext_reset_in]
    connect_bd_net [get_bd_pins reset/interconnect_aresetn] [get_bd_pins ic/ARESETN]
    connect_bd_net [get_bd_pins reset/peripheral_aresetn] [get_bd_pins ic/S00_ARESETN] [get_bd_pins ic/M00_ARESETN] [get_bd_pins fifo/s_axi_aresetn]
    connect_bd_intf_net [get_bd_intf_pins ps/M_AXI_GP0] [get_bd_intf_pins ic/S00_AXI]
    connect_bd_intf_net [get_bd_intf_pins ic/M00_AXI] [get_bd_intf_pins fifo/S_AXI]
    make_bd_intf_pins_external [get_bd_intf_pins ps/DDR]
    make_bd_intf_pins_external [get_bd_intf_pins ps/FIXED_IO]
    make_bd_intf_pins_external [get_bd_intf_pins fifo/AXI_STR_TXD]
    assign_bd_address
    validate_bd_design
    puts "GP0_FREQMHZ=[get_property CONFIG.PCW_M_AXI_GP0_FREQMHZ [get_bd_cells ps]]"
    puts "RESET_EXT_HIGH=[get_property CONFIG.C_EXT_RESET_HIGH [get_bd_cells reset]]"
    puts "S_AXI=[get_bd_intf_pins -quiet fifo/S_AXI]"
    puts "AXIS_METADATA"
    report_property [get_bd_intf_pins fifo/AXI_STR_TXD]
    puts "ASSIGNED_ADDR=[get_bd_addr_segs -of_objects [get_bd_addr_spaces ps/Data]]"
    puts "GP0_BRIDGE_PROBE_COMPLETED"
} error]} { puts stderr $error; puts stderr $::errorInfo; exit 2 }
exit 0
