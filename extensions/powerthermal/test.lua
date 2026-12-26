local ext = require("init")

local function telemetry(mode)
  return {
    uid = 0,
    can_set_profile = true,
    mode = mode,
    charging = true,
    profile = 10,
    throttle = { kind = "mi_thermald", worst_cap_percent = 70 },
    clusters = {
      {
        label = { kind = "numbered", index = 2 },
        first_core = 0,
        last_core = 3,
        hardware_max_khz = 2000000,
        capped = false,
      },
    },
  }
end

local function answers(calls, overrides)
  return function(namespace, name, args)
    if namespace == "core" then
      return name ~= "sleep" and (args and args.key or "") or false
    end
    calls[name] = args
    return overrides[name] or telemetry("balanced")
  end
end

return {
  ["loads thermal telemetry snapshot and renders valid screen"] = function(t)
    t.with_host(answers({}, {}), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.read_status, "ok")
      t.eq(st.profile_field, "10")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["without Shizuku it says what is missing"] = function(t)
    t.with_host(answers({}, { telemetry = t.fail("unavailable") }), function(host)
      host.mount(ext)
      t.eq(host.get_state().read_status, "no_shizuku")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["a mode and a profile say whether the device took them"] = function(t)
    local calls = {}
    local overrides = {
      set_mode = { confirmed = false, telemetry = telemetry("saver") },
      set_profile = { confirmed = true, telemetry = telemetry("saver") },
    }
    t.with_host(answers(calls, overrides), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "mode:performance" })
      t.deep_eq(calls.set_mode, { mode = "performance" })
      t.eq(host.get_state().notice.error, true)
      t.eq(host.get_state().telemetry.mode, "saver")
      host.send(ext, { type = "click", id = "profile_apply" })
      t.deep_eq(calls.set_profile, { profile = 10 })
      t.eq(host.get_state().notice.text, "sconfig written.")
    end)
  end,
}
