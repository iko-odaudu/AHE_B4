# Questa script: run from the sim folder:  do run_tb_framebuffer_ram.do
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -2008 ../src/framebuffer_ram.vhd
vcom -2008 tb_framebuffer_ram.vhd
vsim -voptargs=+acc tb_framebuffer_ram
add wave /tb_framebuffer_ram/clk_a /tb_framebuffer_ram/en_a /tb_framebuffer_ram/we_a
add wave -radix unsigned /tb_framebuffer_ram/addr_a
add wave -radix hex /tb_framebuffer_ram/din_a /tb_framebuffer_ram/dout_a
add wave /tb_framebuffer_ram/clk_b /tb_framebuffer_ram/en_b
add wave -radix unsigned /tb_framebuffer_ram/addr_b
add wave -radix hex /tb_framebuffer_ram/dout_b
run -all
wave zoom range 0ns 3us
