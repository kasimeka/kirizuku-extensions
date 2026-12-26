local ext = require("init")

local function answers(calls, answer)
  return function(namespace, name, args)
    if namespace == "core" then
      return { running = true, uid = 2000 }
    end
    calls[#calls + 1] = { name = name, args = args }
    return answer
  end
end

return {
  ["confirmation dialog opens and triggers power action"] = function(t)
    local calls = {}
    t.with_host(answers(calls), function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "click", id = "reboot" })
      t.eq(host.get_state().confirm_id, "reboot")
      t.truthy(host.view(ext).dialog ~= nil)

      host.send(ext, { type = "click", id = "confirm:dismiss" })
      t.eq(host.get_state().confirm_id, nil)
      t.eq(#calls, 0)

      host.send(ext, { type = "click", id = "reboot" })
      host.send(ext, { type = "click", id = "confirm:confirm" })
      t.deep_eq(calls, { { name = "reboot", args = { mode = "normal" } } })
    end)
  end,

  ["the screen goes off without a question, and a refusal is said"] = function(t)
    local calls = {}
    t.with_host(answers(calls, t.fail("denied", "not allowed")), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "screen_off" })
      t.eq(calls[1].name, "screen_off")
      t.eq(host.toasts[1], "not allowed")
    end)
  end,
}
