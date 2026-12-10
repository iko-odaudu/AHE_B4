# Questa script: run from the sim folder:  do run_tb_frame_dump.do
# Creates frame.ppm in the sim folder.
if {[file exists work]} { vdel -lib work -all }
vlib work
if {[file exists ../src/vga_timing.vhd]} {
  echo "Using REAL design: ../src/vga_timing.vhd"
  vcom -2008 ../src/vga_timing.vhd
} else {
  echo "WARNING: ../src/vga_timing.vhd not found, using vga_timing_standin.vhd (practice only)"
  vcom -2008 vga_timing_standin.vhd
}
vcom -2008 tb_frame_dump.vhd
vsim tb_frame_dump
run -all
