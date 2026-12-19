# 50 ns clock (20 MHz); inputs arrive 5 ns after the clock, outputs are needed 5 ns before the next one
create_clock -name clk -period 50 [get_ports clk]
set_input_delay  5 -clock clk [get_ports {btn_left btn_right btn_fire rst_n}]
set_output_delay 5 -clock clk [get_ports {v_sync lcd_data clk_o}]
set_input_transition 0.5 [all_inputs]
set_load 0.05 [all_outputs]
