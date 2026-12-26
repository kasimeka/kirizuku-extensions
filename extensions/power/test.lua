local ext = require("init")

return {
  ["confirmation dialog opens and triggers power action"] = function(t)
    local invoked = nil
    t.with_host(function(slice, method, args)
      if slice == "power.actions" then
        invoked = { method = method, args = args }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      end
      return true
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "click", id = "reboot" })
      t.eq(host.get_state().confirm_id, "reboot")
      t.truthy(host.view(ext).dialog ~= nil)

      host.send(ext, { type = "click", id = "confirm:dismiss" })
      t.eq(host.get_state().confirm_id, nil)

      host.send(ext, { type = "click", id = "reboot" })
      host.send(ext, { type = "click", id = "confirm:confirm" })
      t.truthy(invoked ~= nil)
      t.eq(invoked.method, "reboot")
      t.eq(invoked.args.mode, "normal")
    end)
  end,
}
