# The two clocks only meet in pkv_afifo, dual-clock RAM and synchronisers.
# Replace the second name with the PLL output Quartus reports for the 12.288 MHz clocks.
set_clock_groups -asynchronous -group [get_clocks {clk_74a}] -group [get_clocks {*pll*}]
