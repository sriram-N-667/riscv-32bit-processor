// Timing constraint: the 27 MHz on-board clock (period 37.037 ns),
// same as Sipeed's led/blink_leds example. Lets Gowin report whether
// the design meets timing at 27 MHz.
create_clock -name clk_27M -period 37.037 -waveform {0 18.518} [get_ports {clk}]
