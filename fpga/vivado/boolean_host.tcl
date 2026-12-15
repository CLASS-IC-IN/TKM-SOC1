# boolean_host.tcl - Vivado project for the HOST side of the two-board bring-up:
# Real Digital Boolean board (XC7S50), top boolean_host_top (clock/reset, ROM + RAM
# emulator, IR, status UART). See doc/TWO_BOARD.md.
#
#   vivado -mode batch -source fpga/vivado/boolean_host.tcl                    project only
#   vivado -mode batch -source fpga/vivado/boolean_host.tcl -tclargs build     + bitstream
#   ... -tclargs fw=build/tests/ir.hex build                                   other ROM image
# Or in the Vivado Tcl console: set argv {}; source fpga/vivado/boolean_host.tcl
#
# ROM image default: sw/selftest/selftest.hex (make it with: bash scripts/build_fw.sh).
# Project: build/vivado/boolean_host/   Bitstream (build): build/bit/boolean_host.bit

set root [file normalize [file join [file dirname [info script]] .. ..]]
source [file join $root fpga vivado common.tcl]

set fw    [file join $root sw selftest selftest.hex]
set build 0
foreach a $argv {
    if {[string match -nocase fw=* $a]} {
        set fw [file normalize [string range $a 3 end]]
    } elseif {[string equal -nocase $a build]} {
        set build 1
    } else {
        error "boolean_host.tcl: unknown argument '$a' (use build, fw=<file.hex>)"
    }
}
if {![file exists $fw]} {
    error "boolean_host.tcl: ROM image $fw not found - run: bash scripts/build_fw.sh"
}

tkm_new_project boolean_host xc7s50csga324-1

add_files -norecurse [list \
    [file join $root fpga boolean_host_top.v] \
    [file join $root fpga spi_mem_emu.v] \
    [file join $root fpga status_uart.v]]

# ROM image: a Memory File is copied next to synthesis, so $readmemh finds it by name
add_files -norecurse [list $fw]
set_property file_type {Memory File} [get_files [file tail $fw]]
set_property generic "FW_FILE=\"[file tail $fw]\"" [current_fileset]

add_files -fileset constrs_1 -norecurse [list [file join $root fpga boolean_host.xdc]]

set_property top boolean_host_top [current_fileset]
update_compile_order -fileset sources_1

puts "boolean_host: project ready, top boolean_host_top, ROM image [file tail $fw]"
if {$build} { tkm_build boolean_host }
