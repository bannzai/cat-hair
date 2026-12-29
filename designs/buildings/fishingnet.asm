partdown 3
assembly "Fishing net" {
  use cloth_part = part("fishingnet_cloth.part")
  use float_part = part("fishingnet_float.part")
  use rope_part = part("fishingnet_rope.part")
  joint float_joint = fixed(cloth_part.base, float_part.base, same_way: true)
  joint rope_joint = fixed(cloth_part.base, rope_part.base, same_way: true)
}
