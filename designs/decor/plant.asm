partdown 3
assembly "Potted flower" {
  use leaf_part = part("plant_leaf.part")
  use petal_part = part("plant_petal.part")
  use pot_part = part("plant_pot.part")
  joint petal_joint = fixed(leaf_part.base, petal_part.base, same_way: true)
  joint pot_joint = fixed(leaf_part.base, pot_part.base, same_way: true)
}
