partdown 3
assembly "tweezerright" {
  use grip_part = part("tweezerright_grip.part")
  use steel_part = part("tweezerright_steel.part")
  joint steel_joint = fixed(grip_part.base, steel_part.base, same_way: true)
}
