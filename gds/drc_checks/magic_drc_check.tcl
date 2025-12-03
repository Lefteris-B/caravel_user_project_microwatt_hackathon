# Magic DRC Check Script for SRAM

# Load technology file directly
tech load /home/iamme/asic_tools/caravel_user_project_2/dependencies/pdks/sky130A/libs.tech/magic/sky130A.tech

# Read GDS
puts "Reading GDS: /home/iamme/asic_tools/caravel_user_project_2/gds/CF_SRAM_1024x32_wb_wrapper.gds"
gds read "/home/iamme/asic_tools/caravel_user_project_2/gds/CF_SRAM_1024x32_wb_wrapper.gds"

# Find and load top cell
set top_cell [lindex [cellname list top] 0]
if {$top_cell == ""} {
    puts "Error: No top cell found"
    quit -noprompt
}

puts "Loading top cell: $top_cell"
load $top_cell

# Expand everything
select top cell
expand

# Configure DRC
drc euclidean on
drc style drc(full)

puts "Running DRC check..."
drc check

# Wait for DRC to complete
puts "Waiting for DRC to finish..."
drc catchup

# Get results
set drc_count [drc list count total]

puts ""
puts "========================================"
puts "Magic DRC Results (SRAM only)"
puts "========================================"
puts "Total DRC violations: $drc_count"

if {$drc_count > 0} {
    puts ""
    puts "First 20 violations:"
    set count 0
    foreach error [drc list] {
        puts $error
        incr count
        if {$count >= 20} break
    }
    
    # Save full report
    set report_file "magic_sram_drc_full.txt"
    drc list > $report_file
    puts ""
    puts "Full report saved to: $report_file"
} else {
    puts ""
    puts "✅ No DRC violations found!"
}

puts "========================================"
quit -noprompt
