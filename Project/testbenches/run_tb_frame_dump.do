# Questa script: run from the sim folder:  do run_tb_frame_dump.do
# Creates frame.ppm in the sim folder.
# Where are the design files? In the GitHub repo (Project/testbenches) they are in
# ../ip/display_ip/src, in the project folder they are in ../src. Use whichever exists.
if {[file exists ../ip/display_ip/src]} { set SRC ../ip/display_ip/src } else { set SRC ../src }
echo "Design files from: $SRC"
if {[file exists work]} { vdel -lib work -all }
vlib work
if {[file exists $SRC/vga_timing.vhd]} {
  echo "Using REAL design: $SRC/vga_timing.vhd"
  vcom -2008 $SRC/vga_timing.vhd
} else {
  echo "WARNING: $SRC/vga_timing.vhd not found, using vga_timing_standin.vhd (practice only)"
  vcom -2008 vga_timing_standin.vhd
}
vcom -2008 tb_frame_dump.vhd
vsim tb_frame_dump
run -all
