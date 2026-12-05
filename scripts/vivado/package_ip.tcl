# Empaqueta el HDL propio y verifica los mapas de la interfaz AXIS.
proc package_axis_to_spi {source_root run_directory part} {
    set ip_directory [file join $run_directory ip_repo axis_to_spi]
    create_project package_spi [file join $run_directory pkg] -part $part
    foreach source {spi_master.vhd axis_adapter.vhd axis_to_spi.vhd} {
        add_files -norecurse [file join $source_root rtl $source]
    }
    set_property top axis_to_spi [current_fileset]
    update_compile_order -fileset sources_1
    ipx::package_project -root_dir $ip_directory -vendor mys.local -library user -taxonomy /UserIP -import_files -set_current true
    set core [ipx::current_core]
    set_property name axis_to_spi $core
    set_property version 1.0 $core
    set_property display_name {AXI4-Stream a SPI} $core
    set_property description {Un byte SPI por beat AXIS de 32 bits} $core

    set interface {}
    foreach candidate [ipx::get_bus_interfaces -of_objects $core] {
        if {[string equal -nocase [get_property name $candidate] S_AXIS]} {
            set interface $candidate
        }
    }
    if {$interface eq {}} {
        set interface [ipx::add_bus_interface S_AXIS $core]
        set_property interface_mode slave $interface
        set_property bus_type_vlnv xilinx.com:interface:axis:1.0 $interface
        set_property abstraction_type_vlnv xilinx.com:interface:axis_rtl:1.0 $interface
        foreach logical {TDATA TVALID TREADY TLAST} {
            set map [ipx::add_port_map $logical $interface]
            set_property physical_name s_axis_[string tolower $logical] $map
        }
    } else {
        set_property name S_AXIS $interface
    }
    foreach logical {TDATA TVALID TREADY TLAST} {
        set map [ipx::get_port_maps $logical -of_objects $interface]
        if {[get_property PHYSICAL_NAME $map] ne "s_axis_[string tolower $logical]"} {
            error "Mapa incorrecto en S_AXIS para $logical"
        }
    }
    if {[get_property INTERFACE_MODE $interface] ne "slave"} {
        error "S_AXIS debe ser esclava"
    }
    ipx::associate_bus_interfaces -busif S_AXIS -clock s_axis_aclk -reset s_axis_aresetn $core
    set reset_interface [ipx::get_bus_interfaces s_axis_aresetn -of_objects $core]
    set polarity [ipx::get_bus_parameters POLARITY -of_objects $reset_interface]
    if {$polarity eq {}} {
        set polarity [ipx::add_bus_parameter POLARITY $reset_interface]
    }
    set_property value ACTIVE_LOW $polarity
    ipx::create_xgui_files $core
    ipx::update_checksums $core
    ipx::save_core $core
    ipx::check_integrity $core
    puts "IP_PACKAGE_COMPLETE [get_property VLNV $core]"
    close_project
    return [file dirname $ip_directory]
}
