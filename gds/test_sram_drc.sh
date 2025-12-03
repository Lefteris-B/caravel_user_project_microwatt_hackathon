#!/bin/bash
# Fixed SRAM DRC Test Script
# Tests SRAM GDS in isolation with both Magic and KLayout

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "=================================="
echo "SRAM Macro DRC Verification (Fixed)"
echo "=================================="

# Detect PDK location
if [ -z "$PDK_ROOT" ]; then
    echo -e "${YELLOW}PDK_ROOT not set, trying to detect...${NC}"
    
    # Common PDK locations
    POSSIBLE_PDKS=(
  "$HOME/asic_tools/caravel_user_project_2/dependencies/pdks"
    )
    
    for pdk_path in "${POSSIBLE_PDKS[@]}"; do
        if [ -d "$pdk_path/sky130A" ]; then
            export PDK_ROOT="$pdk_path"
            echo -e "${GREEN}Found PDK at: $PDK_ROOT${NC}"
            break
        fi
    done
    
    if [ -z "$PDK_ROOT" ]; then
        echo -e "${RED}Error: Could not find Sky130 PDK${NC}"
        echo "Please set PDK_ROOT environment variable:"
        echo "  export PDK_ROOT=/path/to/your/pdk"
        exit 1
    fi
fi

# Verify PDK exists
if [ ! -d "$PDK_ROOT/sky130A" ]; then
    echo -e "${RED}Error: Sky130A not found at $PDK_ROOT${NC}"
    exit 1
fi

echo -e "${GREEN}Using PDK:${NC} $PDK_ROOT/sky130A"

# Find SRAM GDS
SRAM_GDS=""
POSSIBLE_GDS_PATHS=(
"/home/iamme/asic_tools/caravel_user_project_2/gds/CF_SRAM_1024x32_wb_wrapper.gds"
)

for gds_path in "${POSSIBLE_GDS_PATHS[@]}"; do
    if [ -f "$gds_path" ]; then
        SRAM_GDS="$gds_path"
        break
    fi
done

if [ -z "$SRAM_GDS" ]; then
    echo -e "${RED}Error: SRAM GDS not found${NC}"
    echo "Searched in:"
    for path in "${POSSIBLE_GDS_PATHS[@]}"; do
        echo "  - $path"
    done
    echo ""
    echo "Please specify the path manually:"
    echo "  SRAM_GDS=/path/to/file.gds $0"
    exit 1
fi

SRAM_GDS=$(realpath "$SRAM_GDS")
echo -e "${GREEN}Found SRAM GDS:${NC} $SRAM_GDS"

# Create output directory
mkdir -p drc_checks
cd drc_checks

# ================================================
# Test 1: Magic DRC on SRAM alone
# ================================================
echo -e "\n${YELLOW}=== Test 1: Magic DRC (SRAM only) ===${NC}"

# Create Magic DRC script (without environment variables)
cat > magic_drc_check.tcl << EOF
# Magic DRC Check Script for SRAM

# Load technology file directly
tech load $PDK_ROOT/sky130A/libs.tech/magic/sky130A.tech

# Read GDS
puts "Reading GDS: $SRAM_GDS"
gds read "$SRAM_GDS"

# Find and load top cell
set top_cell [lindex [cellname list top] 0]
if {\$top_cell == ""} {
    puts "Error: No top cell found"
    quit -noprompt
}

puts "Loading top cell: \$top_cell"
load \$top_cell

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
puts "Total DRC violations: \$drc_count"

if {\$drc_count > 0} {
    puts ""
    puts "First 20 violations:"
    set count 0
    foreach error [drc list] {
        puts \$error
        incr count
        if {\$count >= 20} break
    }
    
    # Save full report
    set report_file "magic_sram_drc_full.txt"
    drc list > \$report_file
    puts ""
    puts "Full report saved to: \$report_file"
} else {
    puts ""
    puts "✅ No DRC violations found!"
}

puts "========================================"
quit -noprompt
EOF

# Run Magic DRC
if command -v magic &> /dev/null; then
    echo "Running Magic DRC..."
    magic -dnull -noconsole magic_drc_check.tcl 2>&1 | tee magic_output.log
    
    # Parse results
    if grep -q "Total DRC violations: 0" magic_output.log; then
        echo -e "${GREEN}✅ Magic DRC: PASSED (0 violations)${NC}"
    else
        violations=$(grep "Total DRC violations:" magic_output.log | awk '{print $4}')
        echo -e "${RED}❌ Magic DRC: FAILED ($violations violations)${NC}"
        echo "   Report: drc_checks/magic_sram_drc_full.txt"
    fi
else
    echo -e "${YELLOW}⚠️  Magic not found, skipping Magic DRC${NC}"
fi

# ================================================
# Test 2: KLayout DRC on SRAM alone
# ================================================
echo -e "\n${YELLOW}=== Test 2: KLayout DRC (SRAM only) ===${NC}"

# Find KLayout DRC deck
KLAYOUT_DRC_DECK=""
POSSIBLE_DRC_PATHS=(
    "$PDK_ROOT/sky130A/libs.tech/klayout/drc/sky130A.lydrc"
    "$PDK_ROOT/sky130A/libs.tech/klayout/sky130A.lydrc"
    "$PDK_ROOT/sky130A/libs.tech/klayout/drc/sky130A_mr.lydrc"
)

for drc_path in "${POSSIBLE_DRC_PATHS[@]}"; do
    if [ -f "$drc_path" ]; then
        KLAYOUT_DRC_DECK="$drc_path"
        break
    fi
done

if [ -z "$KLAYOUT_DRC_DECK" ]; then
    echo -e "${YELLOW}⚠️  KLayout DRC deck not found${NC}"
    echo "   Searched in: $PDK_ROOT/sky130A/libs.tech/klayout/"
else
    if command -v klayout &> /dev/null; then
        echo "Running KLayout DRC..."
        echo "DRC deck: $KLAYOUT_DRC_DECK"
        
        # Extract top cell name from GDS
        TOP_CELL="CF_SRAM_1024x32"
        
        klayout -b -r "$KLAYOUT_DRC_DECK" \
            -rd input="$SRAM_GDS" \
            -rd report=klayout_sram_drc.xml \
            -rd topcell="$TOP_CELL" \
            2>&1 | tee klayout_output.log || true
        
        # Parse results
        if [ -f klayout_sram_drc.xml ]; then
            # Count violations in XML (items that are not categories)
            violations=$(grep -c "<item>" klayout_sram_drc.xml 2>/dev/null || echo "0")
            
            if [ "$violations" -eq "0" ]; then
                echo -e "${GREEN}✅ KLayout DRC: PASSED (0 violations)${NC}"
            else
                echo -e "${RED}❌ KLayout DRC: FAILED ($violations violations)${NC}"
                echo "   Report: drc_checks/klayout_sram_drc.xml"
            fi
        else
            echo -e "${YELLOW}⚠️  KLayout DRC report not generated${NC}"
            echo "   Check klayout_output.log for errors"
        fi
    else
        echo -e "${YELLOW}⚠️  KLayout not found, skipping KLayout DRC${NC}"
    fi
fi

# ================================================
# Test 3: GDS Structure Analysis
# ================================================
echo -e "\n${YELLOW}=== Test 3: GDS Structure Analysis ===${NC}"

# Create analysis script (Python, not Ruby)
cat > analyze_gds_test.py << 'EOF'
import pya
import sys

gds_file = "/home/iamme/asic_tools/caravel_user_project_2/gds/CF_SRAM_1024x32_wb_wrapper.gds"

print("")
print("=" * 60)
print("GDS Structure Analysis")
print("=" * 60)

layout = pya.Layout()
layout.read(gds_file)

print(f"\nDatabase Unit: {layout.dbu} µm")

# Check DBU
if abs(layout.dbu - 0.001) > 1e-9:
    print(f"⚠️  WARNING: DBU is {layout.dbu}, expected 0.001")
else:
    print("✅ Database unit is correct")

# Top cells
print(f"\nTop Cells:")
for cell in layout.top_cells():
    print(f"  - {cell.name}")
    bbox = cell.bbox()
    if not bbox.empty():
        width = bbox.width() * layout.dbu
        height = bbox.height() * layout.dbu
        print(f"    Size: {width:.3f} µm × {height:.3f} µm")

# Layers
print(f"\nLayers Present:")
layer_map = {}
for info in layout.layer_infos():
    layer_map[(info.layer, info.datatype)] = info.name if info.name else "(unnamed)"

# Sort and display
problematic = []
for (layer, dtype) in sorted(layer_map.keys()):
    name = layer_map[(layer, dtype)]
    is_prob = (layer in [67, 68, 69] and dtype == 10)
    marker = "⚠️ " if is_prob else "   "
    print(f"{marker}Layer {layer:3d}/{dtype:2d} : {name}")
    if is_prob:
        problematic.append((layer, dtype))

# Summary
if problematic:
    print(f"\n⚠️  Found {len(problematic)} problematic layer(s):")
    for l, d in problematic:
        print(f"   - Layer {l}/{d}")
else:
    print("\n✅ No problematic layers found")

print("=" * 60)
EOF

if command -v klayout &> /dev/null; then
    klayout -b -r analyze_gds_test.py "$SRAM_GDS" 2>&1
else
    echo -e "${YELLOW}⚠️  KLayout not found, skipping GDS analysis${NC}"
fi

# ================================================
# Summary
# ================================================
echo -e "\n${BLUE}========================================"
echo "Summary"
echo "========================================${NC}"
echo "Tests completed. Results saved in: $(pwd)"
echo ""

# List generated files
if ls *.{log,txt,xml} 2>/dev/null | grep -q .; then
    echo "Generated files:"
    ls -lh *.{log,txt,xml} 2>/dev/null | awk '{print "  - " $9 " (" $5 ")"}'
else
    echo "No report files generated"
fi

echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "1. Review the DRC reports above"
echo "2. If Magic shows violations but KLayout doesn't:"
echo "   → Many violations are likely Magic false positives"
echo "3. Fix the GDS using the provided scripts"
echo "4. Re-run this test on the fixed GDS to verify"

cd ..
