partdown 3
assembly "sponge" {
  use foam_part = part("sponge_foam.part")
  use scrub_part = part("sponge_scrub.part")
  joint scrub_joint = fixed(foam_part.base, scrub_part.base, same_way: true)
}
