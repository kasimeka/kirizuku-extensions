local ext = require("init")

return {
  ["loads tiles and toggles enabled state through host"] = function(t)
    local toggled = nil
    t.with_host(function(_, name, args)
      if name == "list" then
        return {
          {
            component = "pkg/.TileA",
            label = "Tile A",
            enabled = false,
            icon_drawable = "ic_tile_shell",
          },
        }
      end
      toggled = args
    end, function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(#host.get_state().tiles, 1)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "change", id = "tile:pkg/.TileA", value = true })
      t.eq(host.get_state().tiles[1].enabled, true)
      t.deep_eq(toggled, { component = "pkg/.TileA", enabled = true })
    end)
  end,
}
