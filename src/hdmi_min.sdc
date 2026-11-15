create_clock -name pix_clk -period 13.468 -waveform {0 6.734} [get_pins {u_clkdiv/CLKOUT}]
create_clock -name sys_clk -period 37.04 -waveform {0 18.52} [get_ports {sys_clk}] -add
