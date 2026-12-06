//create_clock -name clk -period 37.037 [get_ports {clk}]
create_clock -name clk_27m -period 37.037 -waveform {0 18.518} [get_ports {clk_27m}]
create_generated_clock -name clk_serial -source [get_ports {clk_27m}] -master_clock clk_27m -multiply_by 55 -divide_by 4 [get_nets {clk_serial}]
create_generated_clock -name clk_pixel -source [get_nets {clk_serial}] -master_clock clk_serial -divide_by 5 [get_nets {clk_pixel}]