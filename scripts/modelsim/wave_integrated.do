# Abrir Integrated.wlf con vsim -view, luego ejecutar este DO.
add wave -divider AXIS
add wave sim:/tb_axis_to_spi/clk sim:/tb_axis_to_spi/reset_n
add wave -radix hexadecimal sim:/tb_axis_to_spi/tdata
add wave sim:/tb_axis_to_spi/tvalid sim:/tb_axis_to_spi/tready sim:/tb_axis_to_spi/tlast
add wave -divider SPI
add wave sim:/tb_axis_to_spi/start sim:/tb_axis_to_spi/busy sim:/tb_axis_to_spi/done
add wave sim:/tb_axis_to_spi/cs_n sim:/tb_axis_to_spi/sclk sim:/tb_axis_to_spi/mosi
wave zoom range 0ns 18us
