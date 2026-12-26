local ext = require("init")

return {
  ["mounts idle state and renders valid screen"] = function(t)
    t.with_host(function()
      return { ok = true }
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.falsy(st.busy)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
