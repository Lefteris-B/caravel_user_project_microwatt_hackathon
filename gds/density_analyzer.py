#!/usr/bin/env python3
"""
Metal Density Analyzer for GDS files
Checks if metal density is within acceptable range (15-80% for SKY130)
"""

import gdspy
import sys

def analyze_density(gds_file, cell_name, tile_size=700):
    """
    Analyze metal density in GDS file
    tile_size: size in microns for density calculation (700um for SKY130)
    """
    
    # GDS layer numbers for SKY130
    metal_layers = {
        'met1': (68, 20),
        'met2': (69, 20),
        'met3': (70, 20),
        'met4': (71, 20),
        'met5': (72, 20),
    }
    
    # Load GDS
    gdsii = gdspy.GdsLibrary(infile=gds_file)
    cell = gdsii.cells.get(cell_name)
    
    if not cell:
        print(f"Error: Cell '{cell_name}' not found")
        return
    
    # Get bounding box
    bbox = cell.get_bounding_box()
    if bbox is None:
        print("Error: Could not get bounding box")
        return
        
    total_area = (bbox[1][0] - bbox[0][0]) * (bbox[1][1] - bbox[0][1])
    print(f"Design: {cell_name}")
    print(f"Total Area: {total_area:.2f} um²")
    print(f"Bbox: {bbox}\n")
    
    print("Metal Density Analysis:")
    print("-" * 60)
    
    for metal_name, layer in metal_layers.items():
        polygons = cell.get_polygons(by_spec=True).get(layer, [])
        
        if len(polygons) == 0:
            print(f"{metal_name.upper()}: No geometry found")
            continue
            
        # Calculate total metal area
        metal_area = 0
        for poly in polygons:
            # Simple polygon area calculation
            metal_area += gdspy.Polygon(poly).area()
        
        density = (metal_area / total_area) * 100
        status = "✓ OK" if 15 <= density <= 80 else "✗ FAIL"
        
        print(f"{metal_name.upper():6s}: {density:5.2f}% ({metal_area:10.2f} um²) {status}")
    
    print("-" * 60)

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 density_analyzer.py <gds_file> [cell_name]")
        sys.exit(1)
    
    gds_file = sys.argv[1]
    cell_name = sys.argv[2] if len(sys.argv) > 2 else "microwatt_wrapper"
    
    analyze_density(gds_file, cell_name)

