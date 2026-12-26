local path_mod = require("path")
local browser_mod = require("browser")
local prefs_mod = require("prefs")
local jobs_mod = require("jobs")
local properties_mod = require("properties")
local archives_mod = require("archives")
local conflicts_mod = require("conflicts")
local editor_mod = require("editor")
local ext = require("init")

local function names_of(list)
  local out = {}
  for _, e in ipairs(list) do
    out[#out + 1] = e.name
  end
  return out
end

return {
  ["path helpers handle root, join, basename, extensions, and breadcrumbs"] = function(t)
    t.eq(path_mod.parent_of("/"), nil)
    t.eq(path_mod.parent_of("/sdcard"), "/")
    t.eq(path_mod.parent_of("/sdcard/Android/data"), "/sdcard/Android")
    t.eq(path_mod.join("/sdcard", "a.txt"), "/sdcard/a.txt")
    t.eq(path_mod.join("/sdcard/", "a.txt"), "/sdcard/a.txt")
    t.eq(path_mod.basename("/sdcard/Download/"), "Download")
    t.eq(path_mod.basename("/"), "/")
    t.eq(path_mod.extension_of("archive.TAR.GZ"), "tar.gz")
    t.eq(path_mod.extension_of("photo.JPG"), "jpg")
    t.eq(path_mod.extension_of(".hidden"), "")
    t.eq(path_mod.ensure_zip("backup"), "backup.zip")
    t.eq(path_mod.ensure_zip("backup.ZIP"), "backup.ZIP")
    local crumbs = path_mod.breadcrumbs("/sdcard/Download")
    t.eq(#crumbs, 3)
    t.eq(crumbs[1].id, "crumb:/")
    t.eq(crumbs[3].id, "crumb:/sdcard/Download")
    t.eq(crumbs[3].label, "Download")
  end,

  ["browser sort maintains strict weak ordering on duplicates, descending, and nil directory"] = function(t)
    local entries = {
      { name = "alpha.txt", directory = false, size = 10, modified = 100 },
      { name = "alpha.txt", directory = false, size = 10, modified = 100 },
      { name = "Beta.txt", directory = nil, size = 10, modified = 100 },
      { name = "dirA", directory = true, size = 0, modified = 50 },
      { name = "dirB", directory = true, size = 0, modified = 50 },
      { name = "gamma.zip", directory = false, size = 500, modified = 200 },
      { name = ".dot", directory = false, size = 1, modified = 1 },
    }

    for _, key in ipairs({ "name", "size", "modified", "extension" }) do
      for _, order in ipairs({ "asc", "desc" }) do
        local sorted = browser_mod.filter_and_sort({
          entries = entries,
          sort_key = key,
          sort_order = order,
          hidden = "show",
          search_query = "",
        })
        t.eq(#sorted, 7, key .. "/" .. order .. " count")
        t.truthy(sorted[1].directory == true, key .. "/" .. order .. " dir first")
        t.truthy(sorted[2].directory == true, key .. "/" .. order .. " second dir")
      end
    end

    local hidden_filtered = browser_mod.filter_and_sort({
      entries = entries,
      sort_key = "name",
      sort_order = "asc",
      hidden = "hide",
      search_query = "",
    })
    t.eq(#hidden_filtered, 6)

    local searched = browser_mod.filter_and_sort({
      entries = entries,
      sort_key = "name",
      sort_order = "asc",
      hidden = "show",
      search_query = "gam",
    })
    t.deep_eq(names_of(searched), { "gamma.zip" })
  end,

  ["prefs bookmarks and recents dedupe and enforce bounds"] = function(t)
    local valid_prefs = { get_bool = true, put_bool = true, get_str = true, put_str = true, get_json = true, put_json = true, delete = true, keys = true }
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
    local conflict = jobs_mod.from_wire({ state = "conflict", op = "move", source = "/a", dest = "/b", can_merge = true })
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

  ["extension init/update/view handles navigation, search, local mode, and selection"] = function(t)
    t.with_host(function(slice, method)
      if slice == "files_read" and method == "is_available" then
        return { available = true, privileged = false, mode = "local" }
      elseif slice == "files_read" and method == "storages" then
        return { storages = { { path = "/sdcard", label = "Internal storage", kind = "internal" } } }
      elseif slice == "files_read" and method == "list" then
        return {
          ok = true,
          truncated = false,
          entries = {
            { name = "notes.txt", directory = false, size = 12, modified = 100, entry_kind = "regular_file", mode_symbolic = "-rw-r--r--" },
            { name = "Docs", directory = true, size = 0, modified = 200, entry_kind = "directory", mode_symbolic = "drwxr-xr-x" },
          },
        }
      end
      return { ok = true }
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.privileged, false)
      t.eq(#st.entries, 2)

      local screen = host.view(ext)
      t.eq(screen.type, "screen")
      t.truthy(screen.top_bar.subtitle:find("Local", 1, true) ~= nil)
      t.truthy(screen.breadcrumbs ~= nil)
      t.truthy(screen.fab_menu ~= nil)
      t.truthy(screen.drawer ~= nil)
      t.eq(screen.body.type, "list")
      t.eq(#screen.body.items, 2)
      t.eq(screen.body.items[1].child.headline, "Docs")
      t.eq(screen.body.items[2].child.headline, "notes.txt")

      host.send(ext, { type = "change", id = "sort_asc", value = false })
      host.send(ext, { type = "change", id = "search", value = "note" })
      screen = host.view(ext)
      t.eq(screen.type, "screen")

      host.send(ext, { type = "long_click", id = "item:notes.txt" })
      screen = host.view(ext)
      t.truthy(screen.selection_top_bar ~= nil)
      t.eq(screen.selection_top_bar.count, 1)

      host.send(ext, { type = "click", id = "crumb:/" })
      t.eq(host.get_state().path, "/")
    end)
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
