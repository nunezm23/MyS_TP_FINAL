load_features labtools
foreach cmd {open_hw close_hw refresh_hw_device run_hw_ila wait_on_hw_ila upload_hw_ila_data write_hw_ila_data display_hw_ila_data program_hw_devices} {puts [help $cmd]}
exit 0
