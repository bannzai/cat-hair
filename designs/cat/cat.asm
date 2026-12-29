partdown 3
assembly "cat" {
  use fur_part = part("catbody_fur.part")
  use lining_part = part("catbody_lining.part")
  use muzzle_part = part("catbody_muzzle.part")
  use legs_part = part("catlegs_fur.part")
  joint lining_joint = fixed(fur_part.base, lining_part.base, same_way: true)
  joint muzzle_joint = fixed(fur_part.base, muzzle_part.base, same_way: true)
  joint legs_joint = fixed(fur_part.base, legs_part.base, same_way: true)
}
