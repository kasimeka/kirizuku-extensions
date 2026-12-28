local ext = require("init")

local LINE = {
  id = 0,
  at = 0,
  time = "10:00:00",
  level = "E",
  pid = 1,
  tag = "Tag",
  message = "boom",
  crash = true,
}

local function answers(t, calls, status)
  return function(namespace, name, args)
    if namespace == "core" then
      return name == "shizuku_status" and { running = true, uid = 2000 }
        or (args and args.key or "")
    end
    calls[namespace .. "." .. name] = args
    if name == "entries" then
      return t.page {
        { id = "1 START", time = "09:00:00", level = "error", event = "START", line = "started" },
      }
    elseif name == "json" then
      return "{ }"
    elseif name == "capture" then
      return status
    elseif name == "sessions" then
      return t.page { { name = "a.log", started_at = 0, bytes = 2048, running = false } }
    elseif name == "read" then
      return t.page { LINE, LINE }
    elseif name == "delete" then
      return t.fail("failed")
    end
  end
end

return {
  ["mounts logcat viewer and renders valid screen"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, { running = false, bytes = 0, lines = {} }), function(host)
      host.mount(ext)
      t.eq(#host.get_state().app_entries, 1)
      -- Any other would wake it for every line.
      t.eq(calls["logcat.capture"].limit, 0)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "record:1" })
      t.eq(calls["app_log.json"].id, "1 START")
      t.eq(host.view(ext).dialog.content.text, "{ }")
    end)
  end,

  ["a capture that stopped by itself says why once"] = function(t)
    local calls = {}
    t.with_host(
      answers(t, calls, { running = false, bytes = 0, lines = {}, stopped_by = "size" }),
      function(host)
        host.mount(ext)
        t.eq(host.toasts[1], "Recording stopped: it reached the size limit.")
        t.truthy(calls["logcat.dismiss_stop"])
      end
    )
  end,

  ["a saved log opens, and one still written stays"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, { running = false, bytes = 0, lines = {} }), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "session_open:1" })
      t.eq(#host.get_state().open_session_lines, 2)
      t.eq(calls["logcat.read"].name, "a.log")
      host.send(ext, { type = "click", id = "session_del:1" })
      t.eq(host.toasts[1], "a.log is still being recorded.")
      host.send(ext, { type = "click", id = "cap_start" })
      t.deep_eq(calls["logcat.start"], {})
    end)
  end,
}
