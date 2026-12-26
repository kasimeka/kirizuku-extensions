local ext = require("init")

local BUNDLE = {
  bundle = "token",
  file_name = "game.apks",
  suggested_output = "game-merged.apk",
  device_defaults = { "base.apk", "arm64.apk" },
  splits = {
    { name = "base.apk", size = 1, base = true, matches_device = true },
    { name = "arm64.apk", size = 1, base = false, matches_device = true },
    { name = "x86.apk", size = 1, base = false, matches_device = false },
  },
}

local function with_bundle(t, calls, finished, fn)
  t.with_host(function(namespace, name, args)
    if namespace == "core" then
      return args and args.key or ""
    end
    calls[name] = args
    if name == "open" then
      return BUNDLE
    elseif name == "merge" then
      return { job = 3 }
    end
    return finished
  end, function(host)
    kiri.pick_open_document = function()
      return "content://picked/in"
    end
    kiri.pick_create_document = function()
      return "content://picked/out"
    end
    host.mount(ext)
    host.send(ext, { type = "click", id = "pick_bundle" })
    fn(host)
  end)
end

return {
  ["mounts idle state and renders valid screen"] = function(t)
    t.with_host(function()
      return ""
    end, function(host)
      host.mount(ext)
      t.falsy(host.get_state().busy)
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["what fits the device is merged into the file the user picked"] = function(t)
    local calls = {}
    with_bundle(t, calls, { state = "done", size = 2 }, function(host)
      t.eq(calls.open.uri, "content://picked/in")
      host.send(ext, { type = "click", id = "merge_save" })
      t.deep_eq(calls.merge, {
        bundle = "token",
        entries = { "base.apk", "arm64.apk" },
        target_uri = "content://picked/out",
      })
      t.eq(host.get_state().merging, false)
      t.deep_eq(host.get_state().notice, { text = "Merged APK saved.", error = false })
      host.send(ext, { type = "change", id = "mode", value = "universal" })
      t.eq(host.get_state().selected["x86.apk"], true)
    end)
  end,

  ["a merge that fails shows an error"] = function(t)
    with_bundle(t, {}, { state = "failed", message = "bad zip" }, function(host)
      host.send(ext, { type = "click", id = "merge_save" })
      t.eq(host.get_state().notice.error, true)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
