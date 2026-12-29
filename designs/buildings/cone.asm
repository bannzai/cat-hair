partdown 3
assembly "Road cone" {
  use band_part = part("cone_band.part")
  use shell_part = part("cone_shell.part")
  joint shell_joint = fixed(band_part.base, shell_part.base, same_way: true)
}
