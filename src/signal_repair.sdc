# Keep LibreLane's clock, timing exceptions, I/O loads and timing limits.
source $::env(FALLBACK_SDC)
# The general fanout repair stages insert data repeaters. Hold repair uses
# a separate OpenROAD process and retains its full set of legal delay cells.
if {$::env(STEP_ID) in {OpenROAD.RepairDesignPostGPL OpenROAD.RepairDesignPostGRT}} {
    set signal_buffers {
        sky130_fd_sc_hd__dlygate*
        sky130_fd_sc_hd__dlymetal*
        sky130_fd_sc_hd__clkdlybuf*
        sky130_fd_sc_hd__buf_1
        sky130_fd_sc_hd__clkbuf_*
        sky130_fd_sc_hd__*buf*_1
    }
    foreach pattern $signal_buffers {
        if {[llength [get_lib_cells -quiet */$pattern]]} {
            set_dont_use $pattern
        }
    }
    puts "Selected data-buffer exclusions during $::env(STEP_ID)"
}