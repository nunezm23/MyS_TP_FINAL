# Integra el PS, puente MM a AXIS, IP propio e ILA en un solo dominio.
proc create_system_bd {ila_depth} {
    create_bd_design system
    create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps7
    apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} [get_bd_cells ps7]
    set_property -dict {CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100 CONFIG.PCW_FPGA_FCLK0_ENABLE 1 CONFIG.PCW_USE_M_AXI_GP0 1} [get_bd_cells ps7]

    create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 axi_ic
    set_property -dict {CONFIG.NUM_SI 1 CONFIG.NUM_MI 1} [get_bd_cells axi_ic]
    create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 reset
    create_bd_cell -type ip -vlnv xilinx.com:ip:axi_fifo_mm_s:4.2 axis_fifo
    set_property -dict {
        CONFIG.C_USE_RX_DATA 0 CONFIG.C_USE_TX_CTRL 0 CONFIG.C_USE_TX_DATA 1
        CONFIG.C_DATA_INTERFACE_TYPE 0 CONFIG.C_USE_TX_CUT_THROUGH 0
        CONFIG.C_TX_FIFO_DEPTH 512 CONFIG.C_HAS_AXIS_TKEEP false CONFIG.C_HAS_AXIS_TSTRB false
    } [get_bd_cells axis_fifo]
    create_bd_cell -type ip -vlnv mys.local:user:axis_to_spi:1.0 axis_spi
    set_property CONFIG.HALF_PERIOD_CYCLES 100 [get_bd_cells axis_spi]

    create_bd_cell -type ip -vlnv xilinx.com:ip:ila:6.2 ila
    set_property -dict [list CONFIG.C_MONITOR_TYPE Native CONFIG.C_NUM_OF_PROBES 10 \
        CONFIG.C_PROBE0_WIDTH 32 CONFIG.C_DATA_DEPTH $ila_depth] [get_bd_cells ila]

    connect_bd_net [get_bd_pins {
        ps7/FCLK_CLK0 ps7/M_AXI_GP0_ACLK reset/slowest_sync_clk
        axi_ic/ACLK axi_ic/S00_ACLK axi_ic/M00_ACLK axis_fifo/s_axi_aclk
        axis_spi/s_axis_aclk ila/clk
    }]
    connect_bd_net [get_bd_pins {ps7/FCLK_RESET0_N reset/ext_reset_in}]
    connect_bd_net [get_bd_pins {reset/interconnect_aresetn axi_ic/ARESETN}]
    connect_bd_net [get_bd_pins {
        reset/peripheral_aresetn axi_ic/S00_ARESETN axi_ic/M00_ARESETN
        axis_fifo/s_axi_aresetn axis_spi/s_axis_aresetn
    }]
    connect_bd_intf_net [get_bd_intf_pins ps7/M_AXI_GP0] [get_bd_intf_pins axi_ic/S00_AXI]
    connect_bd_intf_net [get_bd_intf_pins axi_ic/M00_AXI] [get_bd_intf_pins axis_fifo/S_AXI]
    connect_bd_intf_net [get_bd_intf_pins axis_fifo/AXI_STR_TXD] [get_bd_intf_pins axis_spi/S_AXIS]

    # Los indices de probe se conservan tambien en el LTX.
    set index 0
    foreach {net pins} {
        axis_tdata  {axis_fifo/axi_str_txd_tdata axis_spi/s_axis_tdata}
        axis_tvalid {axis_fifo/axi_str_txd_tvalid axis_spi/s_axis_tvalid}
        axis_tready {axis_fifo/axi_str_txd_tready axis_spi/s_axis_tready}
        axis_tlast  {axis_fifo/axi_str_txd_tlast axis_spi/s_axis_tlast}
        spi_mosi    {axis_spi/spi_mosi}
        spi_sclk    {axis_spi/spi_sclk}
        spi_cs_n    {axis_spi/spi_cs_n}
        spi_start   {axis_spi/dbg_start}
        spi_busy    {axis_spi/dbg_busy}
        spi_done    {axis_spi/dbg_done}
    } {
        # Vivado reemplaza las conexiones escalares del bus al agregar una sonda.
        # Conectar en la misma red los dos extremos de AXIS y la entrada de ILA.
        set probe_pins [get_bd_pins [concat $pins ila/probe$index]]
        connect_bd_net -net $net $probe_pins
        set endpoints [get_bd_pins -of_objects [get_bd_nets $net]]
        if {[llength $endpoints] != [llength $pins] + 1} {
            error "Conexion de sonda incompleta: $net -> $endpoints"
        }
        puts "ILA_PROBE $index $net $endpoints"
        incr index
    }
    assign_bd_address
    validate_bd_design
    save_bd_design

    foreach {object property expected} {
        ps7 CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ 100.000000
        ps7 CONFIG.PCW_UART0_PERIPHERAL_ENABLE 1
        ps7 CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15}
        ps7 CONFIG.PCW_UART0_BAUD_RATE 115200
        reset CONFIG.C_EXT_RESET_HIGH 0
        axis_spi CONFIG.HALF_PERIOD_CYCLES 100
    } {
        set value [get_property $property [get_bd_cells $object]]
        if {$value ne $expected} { error "$object $property = $value; esperado $expected" }
        puts "BD_CONFIG $object $property=$value"
    }
    foreach path {axis_fifo/AXI_STR_TXD axis_spi/S_AXIS} {
        set interface [get_bd_intf_pins $path]
        foreach {property expected} {
            CONFIG.TDATA_NUM_BYTES 4 CONFIG.FREQ_HZ 100000000 CONFIG.HAS_TLAST 1
            CONFIG.HAS_TREADY 1 CONFIG.HAS_TKEEP 0 CONFIG.HAS_TSTRB 0
        } {
            set value [get_property $property $interface]
            if {$value ne $expected} { error "$path $property = $value; esperado $expected" }
            puts "BD_AXIS $path $property=$value"
        }
    }
    set segment [get_bd_addr_segs -of_objects [get_bd_addr_spaces ps7/Data] -filter {NAME =~ *axis_fifo*}]
    if {[llength $segment] != 1} { error "El segmento AXI del FIFO no es unico: $segment" }
    puts "BD_ADDRESS $segment OFFSET=[get_property OFFSET $segment] RANGE=[get_property RANGE $segment]"
    puts "BD_VALIDATION_COMPLETE"
}
