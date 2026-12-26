local ext = require("init")

return {
  ["loads monet theme state and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "monet" and method == "read_setting" then
        return { running = true, dark = true, source = "absent" }
      elseif slice == "monet" and method == "preview_styles" then
        return {}
      end
      return {}
    end, function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
