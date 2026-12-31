local ext = require("init")

local function reading(next, lines)
  return {
    uid = 2000,
    running = false,
    shizuku_running = true,
    cwd = "/sdcard",
    next = next,
    lines = lines,
  }
end

local function line(id)
  return { id = id, text = "line " .. id, kind = "output" }
end

local function answers(t, calls, overrides)
  local prefs = {}
  local values = {
    open = reading(2, { line(0), line(1) }),
    output = reading(3, { line(2) }),
    run = { cleared = false },
    suggestions = { { label = "ls", detail = "", insert = "ls ", kind = "command" } },
    complete = "ls ",
    library = t.page {
      {
        command = "pm clear <package>",
        description = "",
        variables = { { name = "package", is_package = true } },
      },
    },
    installed = t.page { { user_id = 0, package_name = "com.example.a", label = "Alpha" } },
  }
  for name, value in pairs(overrides or {}) do
    values[name] = value
  end
  return function(namespace, name, args)
    if namespace == "core" then
      return args and args.key or ""
    elseif namespace == "prefs" then
      if name == "set" then prefs[args.key] = args.value end
      return prefs[args.key]
    end
    calls[name] = args
    return values[name]
  end
end

return {
  ["a command runs, its output is added once and it is remembered"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      host.mount(ext)
      t.eq(#host.get_state().lines, 2)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "change", id = "field", value = "ls" })
      host.send(ext, { type = "click", id = "sugg:1" })
      t.eq(host.get_state().field, "ls ")
      host.send(ext, { type = "click", id = "run_cmd" })
      t.eq(calls.run.command, "ls")
      t.eq(#host.get_state().lines, 3)
      t.eq(host.get_state().cursor, 3)
      host.send(ext, { type = "click", id = "open_history" })
      t.eq(host.get_state().history[1].command, "ls")
    end)
  end,

  ["output is shown as it comes, without what was shown already"] = function(t)
    local readings = { reading(3, { line(2) }), reading(5, { line(2), line(3), line(4) }) }
    local calls = {}
    local answer = answers(t, calls)
    t.with_host(function(namespace, name, args)
      if name ~= "output" then return answer(namespace, name, args) end
      calls[#calls + 1] = args.next
      local one = readings[#calls]
      one.running = #calls < #readings
      return one.running and t.more(one) or one
    end, function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "field", value = "ls" })
      host.send(ext, { type = "click", id = "run_cmd" })
      t.deep_eq({ calls[1], calls[2] }, { 2, 3 })
      t.eq(#host.get_state().lines, 5)
      t.eq(host.get_state().running, false)
      t.eq(host.get_state().following, false)
    end)
  end,

  ["an opening that answers after newer output does not take the screen back"] = function(t)
    local calls = {}
    local waiting ---@type thread?
    local answer = answers(t, calls)
    t.with_host(function(namespace, name, args)
      if name == "open" and calls.run then
        waiting = coroutine.running()
        coroutine.yield()
      end
      return answer(namespace, name, args)
    end, function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "field", value = "ls" })
      calls.run = {}
      host.send(ext, { type = "resume" })
      host.send(ext, { type = "click", id = "run_cmd" })
      t.eq(host.get_state().cursor, 3)
      assert(coroutine.resume(assert(waiting)))
      t.eq(host.get_state().cursor, 3)
      t.eq(#host.get_state().lines, 3)
      t.eq(host.get_state().history[1].command, "ls")
    end)
  end,

  ["a refused command stays in the field"] = function(t)
    t.with_host(answers(t, {}, { run = t.fail("denied", "not allowed") }), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "field", value = "id" })
      host.send(ext, { type = "click", id = "run_cmd" })
      t.eq(host.toasts[1], "not allowed")
      t.eq(host.get_state().field, "id")
    end)
  end,

  ["pasting takes the first command that was copied, and changes nothing when it is not allowed"] = function(
    t
  )
    t.with_host(answers(t, {}, { read = "\n  ls -l  \npwd\n" }), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "paste" })
      t.eq(host.get_state().field, "ls -l")
    end)
    t.with_host(answers(t, {}, { read = t.fail("denied") }), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "field", value = "id" })
      host.send(ext, { type = "click", id = "paste" })
      t.eq(host.get_state().field, "id")
    end)
  end,

  ["the app's own search button shows only while the output is searched"] = function(t)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      t.eq(host.view(ext).top_bar.search_id, nil)
      host.send(ext, { type = "click", id = "search_open" })
      t.eq(host.view(ext).top_bar.search_id, "search_query")
    end)
  end,

  ["the saved commands are listed newest first, with nothing above them"] = function(t)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      for _, command in ipairs { "ls", "pwd" } do
        host.send(ext, { type = "change", id = "field", value = command })
        host.send(ext, { type = "click", id = "bookmark_add" })
        host.send(ext, { type = "change", id = "bm_save:confirm", value = command })
      end
      host.send(ext, { type = "click", id = "open_bookmarks" })
      local shown = {}
      for i, row in ipairs(host.view(ext).sheet.content.items) do
        shown[i] = row.headline or row.id
      end
      t.deep_eq(shown, { "pwd", "ls" })
    end)
  end,

  ["more saved commands than an element can hold are listed"] = function(t)
    local saved = {}
    for i = 1, 300 do
      saved[i] = { id = "bm_" .. i, name = "command " .. i, command = "echo " .. i, added_at = i }
    end
    local answer = answers(t, {})
    t.with_host(function(namespace, name, args)
      if name == "get" and args.key == "bookmarks" then return saved end
      return answer(namespace, name, args)
    end, function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "open_bookmarks" })
      local content = host.view(ext).sheet.content
      t.eq(content.total, 300)
      t.eq(content.items[1].headline, "command 1")
      host.send(ext, { type = "click", id = "bm_del:1" })
      content = host.view(ext).sheet.content
      t.eq(content.total, 301)
      t.eq(content.items[2].id, "bm_use:1")
    end)
  end,

  ["the library fills in a package that is picked"] = function(t)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "open_library" })
      host.send(ext, { type = "click", id = "lib:1" })
      host.send(ext, { type = "click", id = "pick_var:package" })
      host.send(ext, { type = "click", id = "pick_pkg:1" })
      host.send(ext, { type = "click", id = "vars:confirm" })
      t.eq(host.get_state().field, "pm clear com.example.a")
    end)
  end,
}
