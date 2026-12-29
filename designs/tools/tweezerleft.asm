partdown 3
assembly "tweezerleft" {
  use grip_part = part("tweezerleft_grip.part")
  use steel_part = part("tweezerleft_steel.part")
  joint steel_joint = fixed(grip_part.base, steel_part.base, same_way: true)
}
