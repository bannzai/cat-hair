partdown 3
assembly "wrist" {
  use cuff_part = part("wrist_cuff.part")
  use hem_part = part("wrist_hem.part")
  joint hem_joint = fixed(cuff_part.base, hem_part.base, same_way: true)
}
