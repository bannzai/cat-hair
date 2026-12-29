partdown 3
assembly "Wheel" {
  use hub_part = part("cartwheel_hub.part")
  use tyre_part = part("cartwheel_tyre.part")
  joint tyre_joint = fixed(hub_part.base, tyre_part.base, same_way: true)
}
