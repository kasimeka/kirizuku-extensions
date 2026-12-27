local ext = require("init")

return {
  ["renders status screen and refreshes via host call"] = function(t)
    local calls = 0
    t.with_host(function(namespace, name, args)
      if namespace == "ringer" and name == "status" then
        calls = calls + 1
        return {
          supported = true,
          enabled = true,
          locked = false,
          has_work = true,
          shizuku_running = true,
        }
      end
      return args and args.key or ""
    end, function(host)
      host.mount(ext)
      t.eq(host.get_state().supported, true)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "refresh" })
      t.eq(calls, 2)
      t.eq(ext.is_supported(), true)
      t.eq(ext.is_active(), true)
    end)
  end,
}
