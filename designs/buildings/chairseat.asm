partdown 3
assembly "Chair cushions" {
  use cloth_part = part("chairseat_cloth.part")
  use cord_part = part("chairseat_cord.part")
  joint cord_joint = fixed(cloth_part.base, cord_part.base, same_way: true)
}
