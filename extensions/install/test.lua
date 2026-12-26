local ext = require("init")

return {
  ["loads installer options and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "installer" and method == "load_options" then
        return { replace = true, sdk = 35 }
      elseif slice == "installer" and method == "consume_pending_launch" then
        return nil
      end
      return {}
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
