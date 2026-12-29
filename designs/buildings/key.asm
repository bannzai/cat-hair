partdown 3
assembly "Key" {
  use brass_part = part("key_brass.part")
  use tag_part = part("key_tag.part")
  joint tag_joint = fixed(brass_part.base, tag_part.base, same_way: true)
}
