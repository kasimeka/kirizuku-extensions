local ext = require("init")

return {
  ["mounts and renders valid activities screen"] = function(t)
    t.with_host(function()
      return {}
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
