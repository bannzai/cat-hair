partdown 3
assembly "Shop" {
  use accent_part = part("shop_accent.part")
  use cream_part = part("shop_cream.part")
  use glass_part = part("shop_glass.part")
  use wall_part = part("shop_wall.part")
  use wood_part = part("shop_wood.part")
  joint cream_joint = fixed(accent_part.base, cream_part.base, same_way: true)
  joint glass_joint = fixed(accent_part.base, glass_part.base, same_way: true)
  joint wall_joint = fixed(accent_part.base, wall_part.base, same_way: true)
  joint wood_joint = fixed(accent_part.base, wood_part.base, same_way: true)
}
