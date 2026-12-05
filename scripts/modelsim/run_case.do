# Este DO se ejecuta despues de elaborar el banco indicado por el lanzador.
onerror {quit -f -code 3}
onbreak {quit -f -code 2}
set BreakOnAssertion 2
log -r /$top/*
if {$top eq "tb_axis_to_spi"} {
    vcd file Integrated.vcd
    foreach signal {clk reset_n tdata tvalid tready tlast start busy done cs_n sclk mosi} {
        vcd add /$top/$signal
    }
}
run $budget
if {[examine /$top/finished] ne "TRUE"} {
    puts BATCH_INCOMPLETE
    quit -f -code 4
}
puts BATCH_COMPLETE
quit -f -code 0
