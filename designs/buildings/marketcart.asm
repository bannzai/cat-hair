partdown 3
assembly "Market stall" {
  use bulb_part = part("marketcart_bulb.part")
  use canvas_part = part("marketcart_canvas.part")
  use leg_part = part("marketcart_leg.part")
  use panel_part = part("marketcart_panel.part")
  use stripe_part = part("marketcart_stripe.part")
  use wood_part = part("marketcart_wood.part")
  joint canvas_joint = fixed(bulb_part.base, canvas_part.base, same_way: true)
  joint leg_joint = fixed(bulb_part.base, leg_part.base, same_way: true)
  joint panel_joint = fixed(bulb_part.base, panel_part.base, same_way: true)
  joint stripe_joint = fixed(bulb_part.base, stripe_part.base, same_way: true)
  joint wood_joint = fixed(bulb_part.base, wood_part.base, same_way: true)
}
