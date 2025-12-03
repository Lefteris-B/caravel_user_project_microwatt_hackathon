#!/usr/bin/env python3
"""
Fix CF_SRAM_1024x32 GDS Issues - Alternative Version
Works with KLayout standalone or system Python

Usage:
    # Method 1: Use KLayout's built-in Python (RECOMMENDED)
    klayout -b -r fix_sram_gds_v2.py -rd input=input.gds -rd output=output.gds
    
    # Method 2: Use system Python (if klayout module installed)
    python3 fix_sram_gds_v2.py input.gds output.gds
    
    klayout -b -r remove_layers.rb \                                                                      ─╯
  -rd input=CF_SRAM_1024x32_wb_wrapper.gds \
  -rd output=CF_SRAM_1024x32_wb_wrapper_clean.gds

"""

import sys
import os

def fix_with_klayout_batch():
    """Use KLayout in batch mode - most reliable method"""
    
    if len(sys.argv) != 3:
        print("Usage: python3 fix_sram_gds_v2.py input.gds output.gds")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    
    # Create a KLayout script
    script_content = f"""
import pya

input_file = "{input_file}"
output_file = "{output_file}"

print("="*60)
print("GDS Fixing Script")
print("="*60)
print(f"Input:  {{input_file}}")
print(f"Output: {{output_file}}")

# Load the GDS
layout = pya.Layout()
layout.read(input_file)

print(f"\\nOriginal database unit: {{layout.dbu}} µm")

# Analyze layers
print("\\nLayers present:")
problematic_layers = []
for info in layout.layer_infos():
    layer = info.layer
    dtype = info.datatype
    name = info.name if info.name else "(unnamed)"
    
    if layer in [67, 68, 69] and dtype == 10:
        problematic_layers.append((layer, dtype))
        print(f"  ⚠️  Layer {{layer}}/{{dtype}}: {{name}} (PROBLEMATIC)")
    else:
        print(f"      Layer {{layer}}/{{dtype}}: {{name}}")

# Fix database units if needed
target_dbu = 0.001
if abs(layout.dbu - target_dbu) > 1e-9:
    print(f"\\n🔧 Fixing database unit: {{layout.dbu}} → {{target_dbu}} µm")
    layout.dbu = target_dbu
    print("✅ Database unit corrected")
else:
    print(f"\\n✅ Database unit is correct: {{layout.dbu}} µm")

# Remove problematic layers
if problematic_layers:
    print(f"\\n🔧 Removing {{len(problematic_layers)}} problematic layers...")
    for layer, dtype in problematic_layers:
        layer_index = layout.layer(layer, dtype)
        if layer_index:
            # Clear all shapes on this layer
            for cell in layout.each_cell():
                shapes = cell.shapes(layer_index)
                shapes.clear()
            
            # Delete layer
            layout.delete_layer(layer_index)
            print(f"  ✅ Removed layer {{layer}}/{{dtype}}")
else:
    print("\\n✅ No problematic layers to remove")

# Save fixed GDS
print(f"\\n💾 Saving to {{output_file}}...")
layout.write(output_file)
print("✅ Successfully saved!")

# Verify the output
verify_layout = pya.Layout()
verify_layout.read(output_file)
print(f"\\n📊 Verification:")
print(f"  Database unit: {{verify_layout.dbu}} µm")
print(f"  Top cells: {{[c.name for c in verify_layout.top_cells()]}}")

# Count remaining layers
remaining_problematic = 0
for info in verify_layout.layer_infos():
    if info.layer in [67, 68, 69] and info.datatype == 10:
        remaining_problematic += 1

if remaining_problematic > 0:
    print(f"  ⚠️  Warning: {{remaining_problematic}} problematic layers still present")
else:
    print(f"  ✅ All problematic layers removed")

print("\\n" + "="*60)
print("DONE!")
print("="*60)
"""
    
    # Save the script to a temporary file
    script_file = "/tmp/klayout_fix_script.py"
    with open(script_file, 'w') as f:
        f.write(script_content)
    
    # Run KLayout in batch mode
    import subprocess
    
    print("Running KLayout in batch mode...")
    print(f"Input:  {input_file}")
    print(f"Output: {output_file}")
    print()
    
    try:
        result = subprocess.run(
            ['klayout', '-b', '-r', script_file],
            capture_output=False,
            text=True
        )
        
        if result.returncode == 0:
            print("\n✅ SUCCESS!")
            return True
        else:
            print(f"\n❌ KLayout exited with code {result.returncode}")
            return False
            
    except FileNotFoundError:
        print("❌ Error: 'klayout' command not found")
        print("\nPlease install KLayout:")
        print("  Ubuntu/Debian: sudo apt-get install klayout")
        print("  Or download from: https://www.klayout.de/")
        return False
    except Exception as e:
        print(f"❌ Error running KLayout: {e}")
        return False

def try_direct_import():
    """Try to import pya directly - works if klayout Python module is installed"""
    try:
        # Try different import paths
        try:
            import klayout.db as pya
            return pya
        except ImportError:
            import pya
            return pya
    except ImportError:
        return None

def fix_with_direct_import():
    """Use direct pya import if available"""
    
    pya = try_direct_import()
    if pya is None:
        return False
    
    if len(sys.argv) != 3:
        print("Usage: python3 fix_sram_gds_v2.py input.gds output.gds")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    
    print("="*60)
    print("GDS Fixing Script (Direct Import Mode)")
    print("="*60)
    print(f"Input:  {input_file}")
    print(f"Output: {output_file}")
    
    # Load the GDS
    layout = pya.Layout()
    layout.read(input_file)
    
    print(f"\nOriginal database unit: {layout.dbu} µm")
    
    # Analyze layers
    print("\nLayers present:")
    problematic_layers = []
    for info in layout.layer_infos():
        layer = info.layer
        dtype = info.datatype
        name = info.name if info.name else "(unnamed)"
        
        if layer in [67, 68, 69] and dtype == 10:
            problematic_layers.append((layer, dtype))
            print(f"  ⚠️  Layer {layer}/{dtype}: {name} (PROBLEMATIC)")
        else:
            print(f"      Layer {layer}/{dtype}: {name}")
    
    # Fix database units
    target_dbu = 0.001
    if abs(layout.dbu - target_dbu) > 1e-9:
        print(f"\n🔧 Fixing database unit: {layout.dbu} → {target_dbu} µm")
        layout.dbu = target_dbu
        print("✅ Database unit corrected")
    else:
        print(f"\n✅ Database unit is correct: {layout.dbu} µm")
    
    # Remove problematic layers
    if problematic_layers:
        print(f"\n🔧 Removing {len(problematic_layers)} problematic layers...")
        for layer, dtype in problematic_layers:
            layer_index = layout.layer(layer, dtype)
            if layer_index:
                for cell in layout.each_cell():
                    shapes = cell.shapes(layer_index)
                    shapes.clear()
                layout.delete_layer(layer_index)
                print(f"  ✅ Removed layer {layer}/{dtype}")
    else:
        print("\n✅ No problematic layers to remove")
    
    # Save
    print(f"\n💾 Saving to {output_file}...")
    layout.write(output_file)
    print("✅ Successfully saved!")
    
    print("\n" + "="*60)
    print("DONE!")
    print("="*60)
    
    return True

if __name__ == "__main__":
    # Try direct import first
    if try_direct_import() is not None:
        print("Using direct pya import...")
        success = fix_with_direct_import()
    else:
        print("Direct pya import not available, using KLayout batch mode...")
        success = fix_with_klayout_batch()
    
    if not success:
        sys.exit(1)
