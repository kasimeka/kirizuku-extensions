local ext = require("init")

return {
  ["loads tiles and toggles enabled state through host"] = function(t)
    local toggled = nil
    t.with_host(function(slice, method, args)
      if slice == "quicktiles" and method == "list_app_tiles" then
        return {
          { component = "pkg/.TileA", label = "Tile A", enabled = false, icon_drawable = "ic_tile_shell" },
        }
      elseif slice == "quicktiles" and method == "set_tile_enabled" then
        toggled = args
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      end
      return true
    end, function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(#host.get_state().tiles, 1)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "change", id = "tile:pkg/.TileA", value = true })
      t.eq(host.get_state().tiles[1].enabled, true)
      t.truthy(toggled ~= nil)
      t.eq(toggled.component, "pkg/.TileA")
      t.eq(toggled.enabled, true)
    end)
  end,
}
