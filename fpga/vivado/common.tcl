# common.tcl - helpers shared by arty_chip.tcl and boolean_host.tcl (expects $root).

# Create (or re-create) build/vivado/<name> for the given part.
proc tkm_new_project {name part} {
    global root
    set dir [file join $root build vivado $name]
    create_project $name $dir -part $part -force
    set_property target_language Verilog [current_project]
}

# Add the chip RTL listed in rtl/files.f (paths relative to rtl/) and its include dir.
proc tkm_add_chip_rtl {} {
    global root
    set fh [open [file join $root rtl files.f] r]
    set files {}
    foreach line [split [read $fh] "\n"] {
        set line [string trim $line]
        if {$line eq "" || [string match "#*" $line] || [string match "//*" $line]} continue
        lappend files [file join $root rtl $line]
    }
    close $fh
    add_files -norecurse $files
    # serv_soc_wb.v `includes wb_common_params.v and wb_intercon.vh from here
    set_property include_dirs [list [file join $root rtl serv_soc_wb]] [current_fileset]
}

# Synthesis, implementation and bitstream; copies the .bit to build/bit/<name>.bit.
proc tkm_build {name} {
    global root
    set jobs 4
    catch {set jobs [expr {max(1, [get_param general.maxThreads])}]}
    launch_runs synth_1 -jobs $jobs
    wait_on_run synth_1
    if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
        error "$name: synthesis failed, see the synth_1 log"
    }
    launch_runs impl_1 -to_step write_bitstream -jobs $jobs
    wait_on_run impl_1
    if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
        error "$name: implementation failed, see the impl_1 log"
    }
    set bit [lindex [glob -nocomplain [file join [get_property DIRECTORY [get_runs impl_1]] *.bit]] 0]
    file mkdir [file join $root build bit]
    set out [file join $root build bit $name.bit]
    file copy -force $bit $out
    puts "$name: bitstream $out"
}
