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
