local ext = require("init")

return {
  ["mounts and renders loading screen before snapshot arrives"] = function(t)
    t.with_host(function(slice, method)
      if slice == "device.info" and method == "snapshot" then
        return nil
      end
      return nil
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
