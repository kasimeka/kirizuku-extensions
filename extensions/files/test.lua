local path_mod = require("path")
local prefs_mod = require("prefs")
local jobs_mod = require("jobs")
local properties_mod = require("properties")
local archives_mod = require("archives")
local conflicts_mod = require("conflicts")
local editor_mod = require("editor")
local ext = require("init")

local FOLDER_NAMES = { "Docs", "notes.txt" }

-- Mounts the extension over a host whose every folder has 9,000 files and hands over `names` of them.
local function with_folders(t, fn, names)
  local calls = { list = {}, open_with = {} }
  local entries = {}
  for i, name in ipairs(names or FOLDER_NAMES) do
    entries[i] = { name = name, directory = name == "Docs", mime = name:match("png$") and "image/png" or "text/plain" }
  end
  t.with_host(function(_, method, args)
    if method == "is_available" then
      return { available = true, privileged = false, mode = "local" }
    elseif method == "list" then
      calls.list[#calls.list + 1] = args
      return { ok = true, offset = args.offset, total = 9000, entries = entries }
    elseif method == "names" then
      return { names = { "Docs", "far.txt", "notes.txt" }, total = 9000 }
    elseif method == "open_with" then
      calls.open_with[#calls.open_with + 1] = args
      return { opened = false }
    elseif method == "read_text" then
      return { ok = true, text = "hello" }
    end
    return nil
  end, function(host)
    host.mount(ext)
    fn(host, calls)
  end)
end

return {
  ["path helpers handle join, basename, extensions, and breadcrumbs"] = function(t)
    t.eq(path_mod.join("/sdcard", "a.txt"), "/sdcard/a.txt")
    t.eq(path_mod.join("/sdcard/", "a.txt"), "/sdcard/a.txt")
    t.eq(path_mod.basename("/sdcard/Download/"), "Download")
    t.eq(path_mod.basename("/"), "/")
    t.eq(path_mod.extension_of("archive.TAR.GZ"), "tar.gz")
    t.eq(path_mod.extension_of("photo.JPG"), "jpg")
    t.eq(path_mod.extension_of(".hidden"), "")
    t.eq(path_mod.ensure_archive("backup"), "backup.zip")
    t.eq(path_mod.ensure_archive("backup.ZIP"), "backup.ZIP")
    t.eq(path_mod.ensure_archive("backup.tar.gz"), "backup.tar.gz")
    local crumbs = path_mod.breadcrumbs("/sdcard/Download")
    t.eq(#crumbs, 3)
    t.eq(crumbs[1].id, "crumb:/")
    t.eq(crumbs[3].id, "crumb:/sdcard/Download")
    t.eq(crumbs[3].label, "Download")
  end,

  ["prefs bookmarks and recents dedupe and enforce bounds"] = function(t)
    local valid_prefs = {
      get_bool = true,
      put_bool = true,
      get_str = true,
      put_str = true,
      get_json = true,
      put_json = true,
      delete = true,
      keys = true,
    }
    t.with_host(function(slice, method)
      if slice == "prefs" and not valid_prefs[method] then
        error("unknown prefs method: " .. tostring(method))
      end
      return nil
    end, function(host)
      local bm = {}
      local added
      bm, added = prefs_mod.toggle_bookmark(bm, "/sdcard/A")
      host.flush()
      t.truthy(added)
      t.truthy(prefs_mod.has_bookmark(bm, "/sdcard/A"))
      bm, added = prefs_mod.toggle_bookmark(bm, "/sdcard/A")
      host.flush()
      t.falsy(added)
      t.eq(#bm, 0)

      local rec = {}
      for i = 1, 25 do
        rec = prefs_mod.push_recent(rec, "/sdcard/d" .. i)
      end
      host.flush()
      t.eq(#rec, prefs_mod.RECENTS_MAX)
      t.eq(rec[1], "/sdcard/d25")
    end)
  end,

  ["jobs state union maps all wire states and properties toggle POSIX bits"] = function(t)
    t.has_tag(jobs_mod.from_wire({ state = "idle" }), "Idle")
    t.has_tag(jobs_mod.from_wire({ state = "running", op = "copy", done_count = 1, total_count = 3 }), "Running")
    local conflict =
      jobs_mod.from_wire({ state = "conflict", op = "move", source = "/a", dest = "/b", can_merge = true })
    t.has_tag(conflict, "Conflict")
    t.has_tag(jobs_mod.from_wire({ state = "done", op = "delete", changed_count = 2 }), "Done")
    t.has_tag(jobs_mod.from_wire({ state = "failed", op = "copy", message = "denied" }), "Failed")

    local mode = 420 -- 0644
    t.eq(properties_mod.octal_of(mode), "0644")
    mode = properties_mod.toggle_bit(mode, "ox")
    t.eq(properties_mod.octal_of(mode), "0744")
    mode = properties_mod.toggle_bit(mode, "ox")
    t.eq(properties_mod.octal_of(mode), "0644")
    t.eq(archives_mod.format_for_ext("logs.tar.gz"), "tar_gz")
    t.eq(archives_mod.format_for_ext("logs.tar"), "tar")
    t.eq(archives_mod.format_for_ext("logs.zip"), "zip")
  end,

  ["a folder shows its page as plain rows with no card around any"] = function(t)
    with_folders(t, function(host)
      local screen = host.view(ext)
      t.truthy(screen.top_bar.subtitle:find("Local", 1, true) ~= nil)
      t.eq(screen.body.type, "paged_list")
      t.eq(screen.body.total, 9000)
      t.eq(screen.body.offset, 0)
      for _, row in ipairs(screen.body.items) do
        t.eq(row.type, "list_item")
      end
    end)
  end,

  ["scrolling a long folder loads the window asked for and keeps no other row"] = function(t)
    with_folders(t, function(host, calls)
      local id = host.view(ext).body.id
      host.send(ext, { type = "window", id = id, offset = 4000, limit = 256 })
      local body = host.view(ext).body
      t.eq(calls.list[#calls.list].offset, 4000)
      t.falsy(calls.list[#calls.list].refresh)
      t.eq(body.offset, 4000)
      t.eq(#body.items, 2)

      host.send(ext, { type = "window", id = "another folder's list", offset = 10, limit = 256 })
      t.eq(calls.list[#calls.list].offset, 4000)
    end)
  end,

  ["back retraces the folders visited and then leaves"] = function(t)
    with_folders(t, function(host)
      t.eq(host.view(ext).top_bar.back_id, nil)
      host.send(ext, { type = "click", id = "item:Docs" })
      host.send(ext, { type = "click", id = "nav:/system" })
      t.eq(host.get_state().path, "/system")
      host.send(ext, { type = "click", id = host.view(ext).top_bar.back_id })
      t.eq(host.get_state().path, "/sdcard/Docs")
      host.send(ext, { type = "click", id = host.view(ext).top_bar.back_id })
      t.eq(host.get_state().path, "/sdcard")
      t.eq(host.view(ext).top_bar.back_id, nil)
    end)
  end,

  ["search, order and hidden files are asked of the host, and a new folder starts without a search"] = function(t)
    with_folders(t, function(host, calls)
      host.send(ext, { type = "change", id = host.view(ext).top_bar.search_id, value = "note" })
      host.send(ext, { type = "change", id = "sort_menu", value = "size" })
      host.send(ext, { type = "change", id = "sort_asc", value = false })
      host.send(ext, { type = "change", id = "show_hidden", value = true })
      local args = calls.list[#calls.list]
      t.eq(args.search, "note")
      t.eq(args.sort, "size")
      t.eq(args.descending, true)
      t.eq(args.show_hidden, true)

      local before = host.view(ext).top_bar.search_id
      host.send(ext, { type = "click", id = "item:Docs" })
      t.eq(calls.list[#calls.list].search, "")
      t.ne(host.view(ext).top_bar.search_id, before)
    end)
  end,

  ["selecting all selects rows that are not loaded"] = function(t)
    with_folders(t, function(host)
      host.send(ext, { type = "long_click", id = "item:notes.txt" })
      t.eq(host.view(ext).selection_top_bar.count, 1)
      host.send(ext, { type = "click", id = "sel_all" })
      t.eq(host.view(ext).selection_top_bar.count, 3)
      t.eq(host.toasts[1], "Selected the first 3 of 9000")
      host.send(ext, { type = "click", id = "sel_cut" })
      t.deep_eq(host.get_state().clipboard.paths, { "/sdcard/Docs", "/sdcard/far.txt", "/sdcard/notes.txt" })
    end)
  end,

  ["files that are not text open in another app and say so when none can"] = function(t)
    with_folders(t, function(host, calls)
      host.send(ext, { type = "click", id = "item:photo.png" })
      t.deep_eq(calls.open_with[1], { path = "/sdcard/photo.png", name = "photo.png", choose = false })
      t.eq(host.get_state().editor, nil)
      t.eq(host.toasts[1], "No app can open photo.png")

      host.send(ext, { type = "click", id = "item:notes.txt" })
      t.eq(host.get_state().editor.text, "hello")
      t.eq(#calls.open_with, 1)
    end, { "photo.png", "notes.txt" })
  end,

  ["a text file can be handed to an app the user picks"] = function(t)
    with_folders(t, function(host, calls)
      host.send(ext, { type = "long_click", id = "item:notes.txt" })
      host.send(ext, { type = "click", id = "sel_open_with" })
      t.deep_eq(calls.open_with[1], { path = "/sdcard/notes.txt", name = "notes.txt", choose = true })
    end)
  end,

  ["a folder that cannot be read says why and offers another try"] = function(t)
    t.with_host(function(_, method)
      if method == "list" then
        error("permission denied", 0)
      end
      return nil
    end, function(host)
      host.mount(ext)
      local body = host.view(ext).body
      t.eq(body.type, "error_card")
      t.eq(body.message, "permission denied")
      t.eq(body.action_id, "refresh")
    end)
  end,

  ["dialogs say what they are about"] = function(t)
    with_folders(t, function(host)
      host.send(ext, { type = "long_click", id = "item:notes.txt" })
      host.send(ext, { type = "click", id = "sel_delete" })
      t.eq(host.view(ext).dialog.message, "This cannot be undone.")
    end)
    local running =
      jobs_mod.render_progress(jobs_mod.from_wire({ state = "running", total_count = 2, current_name = "a" }))
    t.eq(running.caption, "a (0/2)")
    t.eq(running.cancellable, true)
    local failed =
      jobs_mod.render_progress(jobs_mod.from_wire({ state = "failed", message = "cannot remove /a/b: busy" }))
    t.eq(failed.message, "cannot remove /a/b: busy")
  end,

  ["all bottom sheets render using valid ui.bottom_sheet nodes"] = function(t)
    local ed = editor_mod.render_sheet({ path = "/sdcard/a.txt", text = "hi\nworld", dirty = true })
    t.eq(ed.type, "bottom_sheet")
    t.eq(ed.id, "editor_sheet")

    local cf = conflicts_mod.render_dialog({ source = "/a", dest = "/b", can_merge = true }, false)
    t.eq(cf.type, "bottom_sheet")
    t.eq(cf.id, "conflict_sheet")

    local pr = properties_mod.render_sheet({
      path = "/sdcard/a.txt",
      mode_bits = 420,
      entry = { entry_kind = "regular_file", size = 10, uid = 0, gid = 0, mode = 33188, mode_symbolic = "-rw-r--r--" },
    })
    t.eq(pr.type, "bottom_sheet")
    t.eq(pr.id, "prop_sheet")

    local ar = archives_mod.render_sheet({
      path = "/sdcard/a.zip",
      format = "zip",
      entries = { { path = "hello.txt", directory = false, size = 5 } },
    })
    t.eq(ar.type, "bottom_sheet")
    t.eq(ar.id, "archive_sheet")
  end,
}
