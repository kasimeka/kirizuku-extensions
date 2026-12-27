local ext = require("init")
local ops = require("ops")

local ALPHA = "0:com.example.a"

local function answers(t, calls, set_mode)
  return function(namespace, name, args)
    if namespace == "core" then
      return name == "shizuku_status" and { running = true, uid = 2000 }
        or (args and args.key or "")
    end
    calls[name] = args
    if name == "copies" then
      return t.page { { user_id = 0, package_name = "com.example.a", label = "Alpha" } }
    elseif name == "list" then
      return t.page {}
    elseif name == "modes" then
      return { { user_id = 0, package_name = "com.example.a", mode = "ignore" } }
    elseif name == "set_mode" then
      return set_mode
    elseif name == "set_modes" then
      return { { user_id = 0, package_name = "com.example.a", mode = args.mode } }
    end
  end
end

return {
  ["curated ops table is non-empty and extension opens on per-permission tab"] = function(t)
    t.truthy(#ops > 0)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      t.eq(host.get_state().tab, 0)
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["an op shows every app's mode, and one that Android keeps goes back"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, t.fail("failed")), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "open_op:1" })
      t.deep_eq(
        calls.modes,
        { op = ops[1].name, apps = { { user_id = 0, package_name = "com.example.a" } } }
      )
      t.eq(host.get_state().op_modes[ALPHA], "ignore")
      host.send(
        ext,
        { type = "change", id = "setmode|" .. ops[1].name .. "|" .. ALPHA, value = "deny" }
      )
      t.eq(calls.set_mode.mode, "deny")
      t.eq(host.get_state().op_modes[ALPHA], "ignore")
      t.eq(host.toasts[1], "Android refused this. Nothing changed.")
    end)
  end,

  ["a bulk change counts what worked"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      host.mount(ext)
      for _, event in ipairs {
        { type = "long_click", id = "sel_toggle:" .. ALPHA },
        { type = "click", id = "bulk_open" },
        { type = "click", id = "bulk_op:1" },
        { type = "change", id = "bulk_mode", value = "allow" },
        { type = "click", id = "bulk_choose:confirm" },
        { type = "click", id = "bulk_confirm:confirm" },
      } do
        host.send(ext, event)
      end
      t.eq(host.get_state().bulk.stage, "result")
      t.eq(host.get_state().bulk.changed, 1)
      t.eq(host.get_state().bulk.failed, 0)
      t.deep_eq(calls.set_modes, {
        op = ops[1].name,
        mode = "allow",
        apps = { { user_id = 0, package_name = "com.example.a" } },
      })
    end)
  end,
}
