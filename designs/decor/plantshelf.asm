partdown 3
assembly "Plant shelf" {
  use board_part = part("plantshelf_board.part")
  use brass_part = part("plantshelf_brass.part")
  joint brass_joint = fixed(board_part.base, brass_part.base, same_way: true)
}
