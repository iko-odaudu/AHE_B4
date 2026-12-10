# Questa script: run from the sim folder
#   In Questa: File > Change Directory... -> pick the sim folder, then type:  do run_tb_vga_timing.do
# Uses the real ../src/vga_timing.vhd if it exists, otherwise the stand-in in this folder.
if {[file exists work]} { vdel -lib work -all }
vlib work
if {[file exists ../src/vga_timing.vhd]} {
  echo "Using REAL design: ../src/vga_timing.vhd"
  vcom -2008 ../src/vga_timing.vhd
} else {
  echo "WARNING: ../src/vga_timing.vhd not found, using vga_timing_standin.vhd (practice only)"
  vcom -2008 vga_timing_standin.vhd
}
vcom -2008 tb_vga_timing.vhd
vsim -voptargs=+acc tb_vga_timing
add wave -radix unsigned /tb_vga_timing/hc /tb_vga_timing/vc
add wave /tb_vga_timing/rst /tb_vga_timing/hs /tb_vga_timing/vs /tb_vga_timing/act /tb_vga_timing/vb /tb_vga_timing/fs
run -all
wave zoom full
