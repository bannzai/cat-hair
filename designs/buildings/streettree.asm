partdown 3
assembly "Street tree" {
  use leaf_part = part("streettree_leaf.part")
  use wood_part = part("streettree_wood.part")
  joint wood_joint = fixed(leaf_part.base, wood_part.base, same_way: true)
}
