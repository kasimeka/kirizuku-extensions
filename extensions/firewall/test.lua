local ext = require("init")

local ALPHA = "0:com.example.a"
local STATUS = {
  supported = true,
  mobile_only_supported = true,
  gate_on = true,
  chain_on = true,
  blocked_count = 1,
}

local function answers(t, calls, overrides)
  return function(namespace, name, args)
    calls[name] = args
    if overrides and overrides[name] ~= nil then
      return overrides[name]
    elseif namespace == "apps" then
      return t.page {
        { user_id = 0, package_name = "com.example.a", label = "Alpha", system = false },
      }
    elseif namespace == "pins" then
      return t.page {}
    elseif namespace == "prefs" then
      return true
    elseif name == "status" then
      return STATUS
    elseif name == "rules" then
      return t.page {
        { user_id = 0, package_name = "com.example.a", blocked = true, mobile_only = false },
      }
    end
  end
end

return {
  ["loads apps and firewall state and renders valid screen"] = function(t)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.gate_on, true)
      t.eq(st.keep_in_place, true)
      t.eq(st.blocked[ALPHA], true)
      t.eq(st.mobile_only[ALPHA], nil)
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["the scope of a rule reaches the host"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "scope:" .. ALPHA, value = "mobile" })
      t.deep_eq(
        calls.set_mobile_only,
        { user_id = 0, package_name = "com.example.a", mobile_only = true }
      )
      t.eq(host.get_state().mobile_only[ALPHA], true)
    end)
  end,

  ["a rule that did not change is read again"] = function(t)
    t.with_host(answers(t, {}, { set_blocked = t.fail("failed") }), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "toggle:" .. ALPHA, value = false })
      t.eq(host.toasts[1], "Could not update firewall rule.")
      t.eq(host.get_state().blocked[ALPHA], true)
    end)
  end,

  ["its hooks answer from the status"] = function(t)
    t.with_host(answers(t, {}), function()
      t.eq(ext.is_supported(), true)
      t.eq(ext.is_active(), true)
      t.eq(ext.switch_is_on(), true)
      t.eq(ext.switch_apply(false), false)
    end)
    t.with_host(answers(t, {}, { set_chain = t.fail("unavailable") }), function()
      t.eq(ext.switch_apply(false), true)
    end)
  end,
}
