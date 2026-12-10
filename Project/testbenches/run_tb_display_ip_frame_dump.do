# Questa script: run from the sim folder:  do run_tb_display_ip_frame_dump.do
# Creates ip_frame1_bars.ppm and ip_frame2_fb.ppm in the sim folder.
# Needs the real design files (see SRC below). No waves are added: 67 ms of waves would be huge.
# Where are the design files? In the GitHub repo (Project/testbenches) they are in
# ../ip/display_ip/src, in the project folder they are in ../src. Use whichever exists.
if {[file exists ../ip/display_ip/src]} { set SRC ../ip/display_ip/src } else { set SRC ../src }
echo "Design files from: $SRC"
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -2008 $SRC/vga_timing.vhd
vcom -2008 $SRC/framebuffer_ram.vhd
vcom -2008 $SRC/display_ip_top.vhd
vcom -2008 tb_display_ip_frame_dump.vhd
# +acc keeps the internal signals "active" and "frame_start" visible for the external names
vsim -voptargs=+acc tb_display_ip_frame_dump
run -all
