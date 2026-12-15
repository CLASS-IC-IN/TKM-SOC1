# arty_chip.tcl - Vivado project for the CHIP side of the two-board bring-up:
# Digilent Arty A7, top arty_chip_top (serv_soc only). See doc/TWO_BOARD.md.
#
#   vivado -mode batch -source fpga/vivado/arty_chip.tcl                       project only (100T)
#   vivado -mode batch -source fpga/vivado/arty_chip.tcl -tclargs 35t          Arty A7-35T
#   vivado -mode batch -source fpga/vivado/arty_chip.tcl -tclargs build        + bitstream
# Or in the Vivado Tcl console: set argv {}; source fpga/vivado/arty_chip.tcl
#
# Project: build/vivado/arty_chip/   Bitstream (build): build/bit/arty_chip.bit

set root [file normalize [file join [file dirname [info script]] .. ..]]
source [file join $root fpga vivado common.tcl]

set board 100t
set build 0
foreach a $argv {
    switch -- [string tolower $a] {
        35t     { set board 35t }
        100t    { set board 100t }
        build   { set build 1 }
        default { error "arty_chip.tcl: unknown argument '$a' (use 35t, 100t, build)" }
    }
}
set part [dict get {35t xc7a35ticsg324-1L 100t xc7a100tcsg324-1} $board]

tkm_new_project arty_chip $part

# chip RTL, in rtl/files.f order, plus the board top
tkm_add_chip_rtl
add_files -norecurse [list [file join $root fpga arty_chip_top.v]]

add_files -fileset constrs_1 -norecurse [list [file join $root fpga arty_chip.xdc]]

set_property top arty_chip_top [current_fileset]
update_compile_order -fileset sources_1

puts "arty_chip: project ready ($part), top arty_chip_top"
if {$build} { tkm_build arty_chip }
