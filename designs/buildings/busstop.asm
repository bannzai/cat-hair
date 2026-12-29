partdown 3
assembly "Bus stop" {
  use blue_part = part("busstop_blue.part")
  use coral_part = part("busstop_coral.part")
  use cream_part = part("busstop_cream.part")
  use navy_part = part("busstop_navy.part")
  use sky_part = part("busstop_sky.part")
  use wheel_part = part("busstop_wheel.part")
  joint coral_joint = fixed(blue_part.base, coral_part.base, same_way: true)
  joint cream_joint = fixed(blue_part.base, cream_part.base, same_way: true)
  joint navy_joint = fixed(blue_part.base, navy_part.base, same_way: true)
  joint sky_joint = fixed(blue_part.base, sky_part.base, same_way: true)
  joint wheel_joint = fixed(blue_part.base, wheel_part.base, same_way: true)
}
