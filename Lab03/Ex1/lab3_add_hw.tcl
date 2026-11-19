# Lab 3: adds 2x AXI GPIO + pwm_axi to the lab 2 block design
# run in tcl console: source {path/to/Lab03/lab3_add_hw.tcl}

set here    [file normalize [file dirname [info script]]]
set ip_repo [file normalize [file join $here .. .. Lab01 Ex3]]
puts "Lab03 script folder : $here"
puts "pwm_axi IP repo     : $ip_repo"

# make the lab 01 ip visible to this project
set repos [get_property ip_repo_paths [current_project]]
if {[lsearch -exact $repos $ip_repo] < 0} { lappend repos $ip_repo }
set_property ip_repo_paths $repos [current_project]
update_ip_catalog -rebuild

proc latest_vlnv {pattern} {
    set defs [lsort [get_ipdefs -all $pattern]]
    if {[llength $defs] == 0} { error "IP not found: $pattern" }
    return [lindex $defs end]
}
set gpio_vlnv [latest_vlnv xilinx.com:ip:axi_gpio:*]
set pwm_vlnv  [latest_vlnv *:pwm_axi:*]
puts "Using $gpio_vlnv and $pwm_vlnv"

# open the block design of lab 02
set bd_file [get_files -quiet design_microblaze.bd]
if {$bd_file eq ""} { error "design_microblaze.bd not found in this project" }
open_bd_design $bd_file

# add and configure the new blocks
# gpio 0: switches (in), leds (out)
set g0 [create_bd_cell -type ip -vlnv $gpio_vlnv axi_gpio_0]
set_property -dict [list \
    CONFIG.C_IS_DUAL      {1} \
    CONFIG.C_GPIO_WIDTH   {16} CONFIG.C_ALL_INPUTS    {1} \
    CONFIG.C_GPIO2_WIDTH  {16} CONFIG.C_ALL_OUTPUTS_2 {1} ] $g0

# gpio 1: segments, digit enables
set g1 [create_bd_cell -type ip -vlnv $gpio_vlnv axi_gpio_1]
set_property -dict [list \
    CONFIG.C_IS_DUAL      {1} \
    CONFIG.C_GPIO_WIDTH   {8} CONFIG.C_ALL_OUTPUTS   {1} \
    CONFIG.C_GPIO2_WIDTH  {8} CONFIG.C_ALL_OUTPUTS_2 {1} ] $g1

# pwm ip from lab 1
set pwm [create_bd_cell -type ip -vlnv $pwm_vlnv pwm_axi_0]

# connect axi, clock and reset (connection automation)
foreach cell {axi_gpio_0 axi_gpio_1 pwm_axi_0} {
    set s [get_bd_intf_pins -of_objects [get_bd_cells $cell] -filter {MODE == Slave}]
    apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
        Clk_master {Auto} Clk_slave {Auto} Clk_xbar {Auto} \
        Master {/microblaze_0 (Periph)} Slave [get_property PATH $s] \
        ddr_seg {Auto} intc_ip {/microblaze_0_axi_periph} master_apm {0}] $s
}

# external ports with the names used in the xdc
create_bd_port -dir I -from 15 -to 0 sw
create_bd_port -dir O -from 15 -to 0 led
create_bd_port -dir O -from 7  -to 0 seg
create_bd_port -dir O -from 7  -to 0 an
create_bd_port -dir O pwm_r
create_bd_port -dir O pwm_g
create_bd_port -dir O pwm_b
connect_bd_net [get_bd_ports sw]    [get_bd_pins axi_gpio_0/gpio_io_i]
connect_bd_net [get_bd_ports led]   [get_bd_pins axi_gpio_0/gpio2_io_o]
connect_bd_net [get_bd_ports seg]   [get_bd_pins axi_gpio_1/gpio_io_o]
connect_bd_net [get_bd_ports an]    [get_bd_pins axi_gpio_1/gpio2_io_o]
connect_bd_net [get_bd_ports pwm_r] [get_bd_pins pwm_axi_0/pwm_r]
connect_bd_net [get_bd_ports pwm_g] [get_bd_pins pwm_axi_0/pwm_g]
connect_bd_net [get_bd_ports pwm_b] [get_bd_pins pwm_axi_0/pwm_b]

# fixed base addresses (match the c code)
assign_bd_address
proc seg_of {cell} {
    set s [get_bd_addr_segs -quiet /microblaze_0/Data/SEG_${cell}_*]
    if {$s eq ""} { error "no address segment for $cell" }
    return [lindex $s 0]
}
set i 0
foreach cell {axi_gpio_0 axi_gpio_1 pwm_axi_0} {
    set_property offset [format 0x%08X [expr {0x4F000000 + $i * 0x10000}]] [seg_of $cell]
    incr i
}
set_property offset 0x40000000 [seg_of axi_gpio_0]
set_property offset 0x40010000 [seg_of axi_gpio_1]
set_property offset 0x44A00000 [seg_of pwm_axi_0]

# check and save
regenerate_bd_layout
validate_bd_design
save_bd_design

# make sure an hdl wrapper exists and is the top module
if {[get_files -quiet *design_microblaze_wrapper.*] eq ""} {
    puts "No HDL wrapper found, creating one"
    set wrapper [make_wrapper -files $bd_file -top]
    add_files -norecurse $wrapper
}
update_compile_order -fileset sources_1
set_property top design_microblaze_wrapper [current_fileset]

# add the lab 03 pin constraints
set xdc [file join $here lab3_io.xdc]
if {[get_files -quiet lab3_io.xdc] eq ""} {
    import_files -fileset constrs_1 -norecurse $xdc
}

puts ""
puts "================================================================"
puts " Lab 03 hardware added. Address map:"
foreach cell {axi_gpio_0 axi_gpio_1 pwm_axi_0} {
    set s [seg_of $cell]
    puts [format "   %-12s %s  range %s" $cell [get_property offset $s] [get_property range $s]]
}
puts " Next: Generate Bitstream, then File > Export > Export Hardware"
puts " (include bitstream)."
puts "================================================================"
