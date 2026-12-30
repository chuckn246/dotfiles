-- Markdown wiki for Neovim 0.11+. Pickers require fzf and its Vim integration.
-- Optional: render-markdown.nvim for <leader>um and Marksman with an LSP
-- config (nvim-lspconfig or vim.lsp.config) for Markdown navigation.
local api, fn = vim.api, vim.fn
local group = api.nvim_create_augroup("MarkdownWiki", { clear = true })

if fn.executable("marksman") == 1 and vim.lsp.config.marksman then
  vim.lsp.enable("marksman")
end

local function relative(from, to)
  local parts = vim.split(from, "/", { plain = true })
  local target = vim.split(to, "/", { plain = true })
  table.remove(parts)
  local i = 1
  while parts[i] and parts[i] == target[i] do i = i + 1 end
  return string.rep("../", #parts - i + 1) .. table.concat(target, "/", i)
end

local function normalize(path)
  return vim.fs.normalize(path, { expand_env = false })
end

local function read(path, buf, limit)
  if buf and api.nvim_buf_is_loaded(buf) then
    return api.nvim_buf_get_lines(buf, 0, limit or -1, false)
  end
  local ok, lines = pcall(fn.readfile, path, "", limit or vim.v.maxcol)
  if ok then return lines end
end

-- Handle simple one-line YAML titles, including our own JSON-quoted template.
local function decode_title(value)
  if value:sub(1, 1) == '"' then
    local ok, decoded = pcall(vim.json.decode, value)
    if ok and type(decoded) == "string" then return decoded end
  end
  local single = value:match("^'(.*)'$")
  if single then return (single:gsub("''", "'")) end
  return value
end

local function title(path, buf)
  local lines = read(path, buf, 50)
  if not lines then return end
  local meta, name = lines[1] == "---", nil
  for i, line in ipairs(lines) do
    if meta then
      if i > 1 and (line == "---" or line == "...") then meta = false end
      local value = line:match("^title:%s*(.-)%s*$")
      if value and value ~= "" then
        name = decode_title(value):gsub("[\r\n\t]", " ")
      end
    elseif line:match("^#%s+") then
      return name or line:gsub("^#%s+", "")
    end
  end
  return name or fn.fnamemodify(path, ":t:r")
end

local function pick(prompt, items, accept)
  if #items == 0 then return vim.notify("No matching " .. prompt) end
  if fn.exists("*fzf#run") == 0 then
    return vim.notify("Load the fzf Vim integration to use wiki pickers", vim.log.levels.WARN)
  end
  fn["fzf#run"]({
    source = items, down = "45%",
    options = { "--no-multi", "--prompt=" .. prompt .. "> " },
    sink = function(item) vim.schedule(function() accept(item) end) end,
  })
end

-- Nearest marker wins. Override with vim.g.markdown_wiki_roots in init.lua.
-- Each entry has a marker, a content directory, a style and an optional build directory.
local defaults = {
  { ".wiki-root", ".", "markdown" },
  { ".obsidian", ".", "obsidian" },
  { "zensical.toml", "docs", "zensical", "site" },
  { "mkdocs.yml", "docs", "mkdocs", "site" },
  { "mkdocs.yaml", "docs", "mkdocs", "site" },
}

local function project(file)
  local rules = vim.g.markdown_wiki_roots or defaults
  for dir in vim.fs.parents(file) do
    for _, rule in ipairs(rules) do
      local marker, subdir, style, build = unpack(rule)
      local stat = vim.uv.fs_stat(vim.fs.joinpath(dir, marker))
      if stat and (marker ~= ".obsidian" or stat.type == "directory") then
        local docs = (subdir == "." and dir or vim.fs.joinpath(dir, subdir)):gsub("/$", "") .. "/"
        if file:sub(1, #docs) ~= docs then return end
        return { docs = docs, style = style, site = build and vim.fs.joinpath(dir, build) }
      end
    end
  end
end

-- Walk from the content root so mkdir cannot follow an existing link out of it.
local function prepare_parent(docs, name)
  local root = vim.uv.fs_realpath(docs)
  if not root then return false end
  root = normalize(root)
  local path = docs
  for part in name:gmatch("([^/]+)/") do
    path = vim.fs.joinpath(path, part)
    if not vim.uv.fs_lstat(path) then
      local made = vim.uv.fs_mkdir(path, 493) -- 0755 before umask
      if not made then return false end
    end
    local real = vim.uv.fs_realpath(path)
    if not real or fn.isdirectory(path) ~= 1 then return false end
    real = normalize(real)
    if real ~= root and not vim.startswith(real, root:gsub("/$", "") .. "/") then return false end
  end
  return true
end

local function encode(value)
  return (value:gsub("[ %%#()]", function(c) return ("%%%02X"):format(c:byte()) end))
end

-- Fallback for ATX headings. Renderers differ on Unicode and duplicate IDs.
local function source_sections(wiki, lines, add)
  local used, fence, meta = {}, nil, lines[1] == "---"
  for i, line in ipairs(lines) do
    local text = line:match("^ ? ? ?(.*)$")
    if meta then
      if i > 1 and (line == "---" or line == "...") then meta = false end
    elseif fence then
      if text:sub(1, #fence) == fence and text:sub(#fence + 1):match("^" .. fence:sub(1, 1) .. "*%s*$") then
        fence = nil
      end
    else
      fence = text:match("^```+") or text:match("^~~~+")
      local marks, label = text:match("^(#+)%s+(.+)$")
      if marks and #marks <= 6 then
        label = vim.trim(label:gsub("%s+#+%s*$", ""))
        local id = label:match("%s+{#([^}]+)}$")
        if id then label = vim.trim(label:gsub("%s+{#[^}]+}$", "")) end
        label = label:gsub("%[([^%]]+)%]%([^)]*%)", "%1"):gsub("[`*]", "")
        if wiki.style == "obsidian" then
          id = encode(label)
        elseif not id then
          local base = fn.tolower(label)
          -- Lua patterns are byte-based. Remove complete UTF-8 sequences.
          for _, mark in ipairs({ "“", "”", "‘", "’", "–", "—", "…", "«", "»" }) do
            base = base:gsub(mark, "")
          end
          base = base:gsub("[%c%p]", function(c)
            if c == "-" or c == "_" then return c end
            return ""
          end)
          local site = wiki.style == "zensical" or wiki.style == "mkdocs"
          base = site and vim.trim(base):gsub("[%s%-]+", "-") or base:gsub("%s", "-")
          id = base
          local n = 1
          while used[id] do
            id = base .. (site and "_" or "-") .. n
            n = n + 1
          end
        end
        if id ~= "" and not used[id] then
          used[id] = true
          add(id, label)
        end
      end
    end
  end
end

local function sections(wiki, path, buf, accept)
  local items, ids = {}, {}
  local function add(id, label)
    local item = label .. "  #" .. id
    items[#items + 1], ids[item] = item, { id, label }
  end
  if wiki.site and not (buf and api.nvim_buf_is_loaded(buf) and vim.bo[buf].modified) then
    local slug = path:gsub("%.md$", "")
    local dir = wiki.site .. "/" .. slug
    local html = dir .. "/index.html"
    if slug == "index" or slug:match("/index$") then html = dir .. ".html" end
    if fn.filereadable(html) == 0 then html = dir .. ".html" end
    if fn.filereadable(html) == 1 and fn.getftime(html) >= fn.getftime(wiki.docs .. path) then
      local text = table.concat(fn.readfile(html), " ")
      text = text:match("<article.-</article>") or text:match("<main.-</main>") or text
      for id, label in text:gmatch('<h[1-6][^>]-id="([^"]+)"[^>]*>(.-)</h[1-6]>') do
        label = vim.trim(label:gsub('<a[^>]-class="headerlink".-</a>', ""):gsub("<.->", "")
          :gsub("&amp;", "&"):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("¶$", ""))
        add(id, label)
      end
    end
  end
  local prompt = "Headings"
  if #items == 0 then
    prompt = "Source headings"
    local lines = read(wiki.docs .. path, buf)
    if not lines then return vim.notify("Unable to read " .. path) end
    source_sections(wiki, lines, add)
  end
  pick(prompt, items, function(item) accept(unpack(ids[item])) end)
end

local function visible(name)
  return not name:match("^%.") and not name:match("/%.")
end

-- Index open buffers once per picker, including pages that have no file yet.
local function page_list(docs)
  local files, items, pages = {}, {}, {}
  for name, kind in vim.fs.dir(docs, { depth = math.huge, skip = visible }) do
    if kind == "file" and visible(name) and name:match("%.md$") then files[name] = {} end
  end
  for _, buf in ipairs(api.nvim_list_bufs()) do
    if api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
      local file = normalize(api.nvim_buf_get_name(buf))
      local name = file:sub(#docs + 1)
      if file:sub(1, #docs) == docs and visible(name) and name:match("%.md$") then
        files[name] = { buf = buf }
      end
    end
  end
  for name, page in pairs(files) do
    local label = title(docs .. name, page.buf)
    if label then
      local item = label .. "    " .. name
      page.path, page.label = name, label
      items[#items + 1], pages[item] = item, page
    end
  end
  table.sort(items)
  return items, pages
end

local function attach(buf)
  local file = normalize(api.nvim_buf_get_name(buf))
  if vim.b[buf].wiki_keys then
    for _, key in ipairs(vim.b[buf].wiki_keys) do
      pcall(vim.keymap.del, key[1], key[2], { buffer = buf })
    end
    vim.b[buf].wiki_keys = nil
  end
  if not file:match("%.md$") or vim.bo[buf].buftype ~= "" then return end
  local wiki = project(file)
  if not wiki then return end
  local docs, keys = wiki.docs, {}
  local current = file:sub(#docs + 1)
  local function map(mode, key, action, desc)
    keys[#keys + 1] = { mode, key }
    vim.keymap.set(mode, key, action, { buffer = buf, desc = desc })
  end

  local function choose(kind, visual)
    local win, tick = api.nvim_get_current_win(), api.nvim_buf_get_changedtick(buf)
    local pos = api.nvim_win_get_cursor(win)
    local row, first = pos[1] - 1, pos[2]
    local line = api.nvim_get_current_line()
    local function after(col)
      return col + #fn.strcharpart(line:sub(col + 1), 0, 1)
    end
    local last, selected
    if visual then
      if fn.mode() ~= "v" or fn.line("v") ~= row + 1 then
        return vim.notify("Select text on one line with v")
      end
      local anchor = fn.col("v") - 1
      first, last = math.min(first, anchor), math.max(first, anchor)
      if vim.o.selection ~= "exclusive" or first == last then last = after(last) end
      selected = line:sub(first + 1, last)
      vim.cmd([[execute "normal! \<Esc>"]])
    else
      first = after(first)
      last = first
    end

    local function focus()
      if not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= buf
          or api.nvim_buf_get_changedtick(buf) ~= tick then
        vim.notify("Source changed. Pick the page again.")
        return false
      end
      api.nvim_set_current_win(win)
      return true
    end

    local items, pages = page_list(docs)
    pick("Wiki", items, function(item)
      local page = pages[item]
      if not page then return end
      local path, label = page.path, page.label
      if kind == "open" then
        if focus() then vim.cmd.edit(fn.fnameescape(docs .. path)) end
        return
      end
      local function insert(id, heading)
        if not focus() then return end
        local target = encode(relative(current, path))
        if id then target = (path == current and "" or target) .. "#" .. id end
        local caption = (selected or heading or label):gsub("([%[%]])", "\\%1")
        local link = "[" .. caption .. "](" .. target .. ")"
        api.nvim_buf_set_text(buf, row, first, row, last, { link })
        api.nvim_win_set_cursor(win, { row + 1, first + #link - 1 })
      end
      if kind == "heading" then sections(wiki, path, page.buf, insert) else insert() end
    end)
  end

  map("n", "<leader>mf", function() choose("open") end, "Find wiki page")
  for _, mode in ipairs({ "n", "x" }) do
    local visual = mode == "x"
    map(mode, "<leader>mi", function() choose("link", visual) end, "Insert wiki link")
    map(mode, "<leader>mh", function() choose("heading", visual) end, "Link wiki heading")
  end
  if fn.exists(":RenderMarkdown") == 2 then
    map("n", "<leader>um", "<cmd>RenderMarkdown toggle<cr>", "Toggle Markdown rendering")
  end
  map("n", "<leader>mn", function()
    local name = vim.trim(fn.input("New page relative to wiki root (omit .md): ",
      current:match("^.*/") or "")):gsub("%.md$", "")
    if name == "" then return end
    if not name:match("^[a-z0-9][a-z0-9/-]*$") or name:find("//") or name:match("/$") then
      return vim.notify("Use lowercase letters, numbers, hyphens and directory separators")
    end
    local path = docs .. name .. ".md"
    if vim.uv.fs_lstat(path) or fn.bufnr(path) ~= -1 then return vim.notify("Page already exists") end
    local heading = vim.trim(fn.input("Title: "))
    if heading == "" then return end
    local tag = name:match("([^/]+)/[^/]+$") or "reference"
    if not prepare_parent(docs, name) then
      return vim.notify("Cannot create directory safely inside the wiki", vim.log.levels.WARN)
    end
    vim.cmd.edit(fn.fnameescape(path))
    if not vim.bo.modified and api.nvim_buf_line_count(0) == 1 and api.nvim_get_current_line() == "" then
      api.nvim_buf_set_lines(0, 0, -1, false, {
        "---", "title: " .. vim.json.encode(heading), "tags: [" .. tag .. "]", "---", "",
        "# " .. heading, "", "---", "", "## Examples", "", "- ", "", "---", "", "## Links", "",
        "- [Related page](" .. encode(relative(name .. ".md", current)) .. ")",
      })
    end
  end, "New wiki page")
  vim.b[buf].wiki_keys = keys
end

api.nvim_create_autocmd({ "BufEnter", "BufFilePost" }, {
  group = group, callback = function(ev) attach(ev.buf) end,
})
api.nvim_create_autocmd("LspAttach", {
  group = group,
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client.name == "marksman" then
      vim.keymap.set("n", "gd", vim.lsp.buf.definition, { buffer = ev.buf, desc = "Follow Markdown link" })
    end
  end,
})

-- vim: ft=lua ts=2 sts=2 sw=2 et
