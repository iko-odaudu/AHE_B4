# Questa script: run from the sim folder:  do run_tb_display_ip_top.do
# Needs the real design files (see SRC below) (vga_timing, framebuffer_ram, display_ip_top).
# Order matters: display_ip_top uses the other two, so they are compiled first.
# Where are the design files? In the GitHub repo (Project/testbenches) they are in
# ../ip/display_ip/src, in the project folder they are in ../src. Use whichever exists.
if {[file exists ../ip/display_ip/src]} { set SRC ../ip/display_ip/src } else { set SRC ../src }
echo "Design files from: $SRC"
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -2008 $SRC/vga_timing.vhd
vcom -2008 $SRC/framebuffer_ram.vhd
vcom -2008 $SRC/display_ip_top.vhd
vcom -2008 tb_display_ip_top.vhd
vsim -voptargs=+acc tb_display_ip_top
add wave /tb_display_ip_top/aclk /tb_display_ip_top/aresetn
add wave -divider "AXI write"
add wave -radix hex /tb_display_ip_top/awaddr /tb_display_ip_top/wdata
add wave /tb_display_ip_top/wstrb /tb_display_ip_top/awvalid /tb_display_ip_top/wvalid
add wave /tb_display_ip_top/awready /tb_display_ip_top/wready /tb_display_ip_top/bvalid /tb_display_ip_top/bready
add wave -divider "AXI read"
add wave -radix hex /tb_display_ip_top/araddr
add wave /tb_display_ip_top/arvalid /tb_display_ip_top/arready
add wave -radix hex /tb_display_ip_top/rdata
add wave /tb_display_ip_top/rvalid /tb_display_ip_top/rready
run -all
# zoom on the first reads/writes (VERSION, CTRL), the FRAME_COUNT wait is 16.8 ms long
wave zoom range 0ns 1us
