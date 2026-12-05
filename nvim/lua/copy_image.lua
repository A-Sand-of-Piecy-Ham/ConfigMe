-- Copy an image file to the system clipboard as an image, not as its path.
--
-- Neovim's clipboard provider carries text only (see polish.lua), so pasting
-- a figure into a browser or a document needs the file put on the clipboard
-- as image data, which each platform does with its own tool:
--
--   WSL / Windows  powershell Clipboard.SetImage (any format .NET can decode)
--   macOS          osascript, PNG or JPEG
--   Wayland        wl-copy --type <mime>
--   X11            xclip -t <mime>
--
-- The target is resolved the way the cursor suggests: the node under the
-- cursor in neo-tree, the buffer itself when it is an image (snacks opens
-- image files as buffers), otherwise the path under the cursor (<cfile>),
-- looked up relative to the current file first, as `gf` does, then the cwd.

local M = {}

local mime = {
  png = "image/png",
  jpg = "image/jpeg",
  jpeg = "image/jpeg",
  gif = "image/gif",
  bmp = "image/bmp",
  webp = "image/webp",
}

local function image_mime(path)
  local ext = path and path:match "%.(%w+)$"
  return ext and mime[ext:lower()]
end

local function readable(path) return path and path ~= "" and vim.fn.filereadable(path) == 1 end

--- The image path the cursor points at, or nil.
---@return string?
function M.target()
  if vim.bo.filetype == "neo-tree" then
    local ok, manager = pcall(require, "neo-tree.sources.manager")
    local state = ok and manager.get_state_for_window()
    local node = state and state.tree and state.tree:get_node()
    local path = node and node.path
    return image_mime(path) and readable(path) and path or nil
  end

  local name = vim.api.nvim_buf_get_name(0)
  if image_mime(name) and readable(name) then return name end

  local cfile = vim.fn.expand "<cfile>"
  if not image_mime(cfile) then return nil end
  for _, candidate in ipairs {
    vim.fs.joinpath(vim.fn.expand "%:p:h", cfile),
    vim.fn.fnamemodify(cfile, ":p"),
  } do
    if readable(candidate) then return vim.fs.normalize(candidate) end
  end
end

local function command(path, type)
  local function has(exe) return vim.fn.executable(exe) == 1 end
  local wsl, win = vim.fn.has "wsl" == 1, vim.fn.has "win32" == 1
  if wsl or win then
    if wsl then path = vim.trim(vim.fn.system { "wslpath", "-w", path }) end
    -- PowerShell single-quoted string: the only escape is '' for '.
    local quoted = "'" .. path:gsub("'", "''") .. "'"
    return {
      wsl and "powershell.exe" or "powershell",
      "-NoProfile",
      "-STA", -- the clipboard API needs a single-threaded apartment
      "-Command",
      "Add-Type -AssemblyName System.Windows.Forms,System.Drawing;"
        .. ("[Windows.Forms.Clipboard]::SetImage([Drawing.Image]::FromFile(%s))"):format(quoted),
    }
  elseif vim.fn.has "mac" == 1 then
    local class = ({ ["image/png"] = "PNGf", ["image/jpeg"] = "JPEG" })[type]
    if not class then return nil, "macOS clipboard takes PNG or JPEG only" end
    return {
      "osascript",
      "-e",
      ("set the clipboard to (read (POSIX file %q) as «class %s»)"):format(path, class),
    }
  elseif vim.env.WAYLAND_DISPLAY and has "wl-copy" then
    -- wl-copy reads the data from stdin; passed through sh so no file handle
    -- has to be managed here.
    return { "sh", "-c", 'exec wl-copy --type "$1" < "$2"', "sh", type, path }
  elseif vim.env.DISPLAY and has "xclip" then
    return { "xclip", "-selection", "clipboard", "-t", type, "-i", path }
  end
  return nil, "no image clipboard tool for this platform"
end

--- Copy `path` (default: the image under the cursor) to the clipboard.
---@param path string?
function M.copy(path)
  path = path or M.target()
  if not path then
    vim.notify("No image under the cursor", vim.log.levels.WARN)
    return
  end
  local cmd, err = command(path, image_mime(path))
  if not cmd then
    vim.notify("Copy image: " .. err, vim.log.levels.ERROR)
    return
  end
  local name = vim.fn.fnamemodify(path, ":t")
  -- Asynchronous: PowerShell takes about a second to start, and wl-copy
  -- stays in the background to serve the clipboard.
  vim.system(cmd, { text = true, detach = true }, function(out)
    vim.schedule(function()
      if out.code == 0 then
        vim.notify("Copied image " .. name)
      else
        vim.notify("Copy image failed: " .. vim.trim(out.stderr or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- `<Leader>yi`, and a "Copy image" entry in the right-click menu that is
--- shown only when the click lands on an image.
function M.setup()
  vim.keymap.set("n", "<Leader>yi", M.copy, { desc = "Copy image under cursor to clipboard" })

  vim.cmd [[nnoremenu PopUp.Copy\ image <Cmd>lua require("copy_image").copy()<CR>]]
  vim.api.nvim_create_autocmd("MenuPopup", {
    desc = "Show 'Copy image' in the right-click menu only over an image",
    callback = function()
      local state = M.target() and "enable" or "disable"
      vim.cmd(([[nmenu %s PopUp.Copy\ image]]):format(state))
    end,
  })
end

return M
