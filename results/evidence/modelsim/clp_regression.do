onerror {quit -f -code 3}
onbreak {quit -f -code 2}
set BreakOnAssertion 2
log -r /tb_spi_master/*
run 2 ms
if {[examine /tb_spi_master/finished] ne "TRUE"} {quit -f -code 4}
puts BATCH_COMPLETE
quit -f -code 0
