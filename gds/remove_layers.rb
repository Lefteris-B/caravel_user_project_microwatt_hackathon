# KLayout Ruby script to remove layers 67/10, 68/10, 69/10
# Save as: remove_layers.rb
# Usage: klayout -b -r remove_layers.rb -rd input=input.gds -rd output=output.gds

# Get input/output filenames from command line
input_file = $input || "input.gds"
output_file = $output || "output_clean.gds"

puts "Reading: #{input_file}"
layout = RBA::Layout.new
layout.read(input_file)

# Layers to remove
layers_to_remove = [
  [67, 10],
  [68, 10],
  [69, 10]
]

puts "Removing layers..."
layers_to_remove.each do |layer_num, datatype|
  layer_index = layout.layer(layer_num, datatype)
  
  if layout.is_valid_layer?(layer_index)
    # Count shapes before removal
    total_shapes = 0
    layout.each_cell do |cell|
      total_shapes += cell.shapes(layer_index).size
    end
    
    if total_shapes > 0
      # Clear all shapes on this layer
      layout.each_cell do |cell|
        cell.shapes(layer_index).clear
      end
      puts "  Removed #{total_shapes} shapes from layer #{layer_num}/#{datatype}"
    end
    
    # Delete the empty layer
    layout.delete_layer(layer_index)
    puts "  Deleted layer #{layer_num}/#{datatype}"
  else
    puts "  Layer #{layer_num}/#{datatype} not found (skipping)"
  end
end

puts "Writing: #{output_file}"
layout.write(output_file)
puts "Done!"
