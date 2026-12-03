local config = require("leetcode.config")
local log = require("leetcode.logger")

---@class lc.ui.Image
local M = {}

local ns = vim.api.nvim_create_namespace("leetcode_images")
local PLACEHOLDER = vim.fn.nr2char(0x10EEEE)

-- Official Kitty row/column diacritics (rowcolumn-diacritics.txt, 0-indexed via DIAC_CODES[idx + 1])
local DIAC_CODES = {
    0x0305, 0x030d, 0x030e, 0x0310, 0x0312, 0x033d, 0x033e, 0x033f, 0x0346, 0x034a, 0x034b, 0x034c,
    0x0350, 0x0351, 0x0352, 0x0357, 0x035b, 0x0363, 0x0364, 0x0365, 0x0366, 0x0367, 0x0368, 0x0369,
    0x036a, 0x036b, 0x036c, 0x036d, 0x036e, 0x036f, 0x0483, 0x0484, 0x0485, 0x0486, 0x0487, 0x0592,
    0x0593, 0x0594, 0x0595, 0x0597, 0x0598, 0x0599, 0x059c, 0x059d, 0x059e, 0x059f, 0x05a0, 0x05a1,
    0x05a8, 0x05a9, 0x05ab, 0x05ac, 0x05af, 0x05c4, 0x0610, 0x0611, 0x0612, 0x0613, 0x0614, 0x0615,
    0x0616, 0x0617, 0x0657, 0x0658, 0x0659, 0x065a, 0x065b, 0x065d, 0x065e, 0x06d6, 0x06d7, 0x06d8,
    0x06d9, 0x06da, 0x06db, 0x06dc, 0x06df, 0x06e0, 0x06e1, 0x06e2, 0x06e4, 0x06e7, 0x06e8, 0x06eb,
    0x06ec, 0x0730, 0x0732, 0x0733, 0x0735, 0x0736, 0x073a, 0x073d, 0x073f, 0x0740, 0x0741, 0x0743,
    0x0745, 0x0747, 0x0749, 0x074a, 0x07eb, 0x07ec, 0x07ed, 0x07ee, 0x07ef, 0x07f0, 0x07f1, 0x07f3,
    0x0816, 0x0817, 0x0818, 0x0819, 0x081b, 0x081c, 0x081d, 0x081e, 0x081f, 0x0820, 0x0821, 0x0822,
    0x0823, 0x0825, 0x0826, 0x0827, 0x0829, 0x082a, 0x082b, 0x082c, 0x082d, 0x0951, 0x0953, 0x0954,
    0x0f82, 0x0f83, 0x0f86, 0x0f87, 0x135d, 0x135e, 0x135f, 0x17dd, 0x193a, 0x1a17, 0x1a75, 0x1a76,
    0x1a77, 0x1a78, 0x1a79, 0x1a7a, 0x1a7b, 0x1a7c, 0x1b6b, 0x1b6d, 0x1b6e, 0x1b6f, 0x1b70, 0x1b71,
    0x1b72, 0x1b73, 0x1cd0, 0x1cd1, 0x1cd2, 0x1cda, 0x1cdb, 0x1ce0, 0x1dc0, 0x1dc1, 0x1dc3, 0x1dc4,
    0x1dc5, 0x1dc6, 0x1dc7, 0x1dc8, 0x1dc9, 0x1dcb, 0x1dcc, 0x1dd1, 0x1dd2, 0x1dd3, 0x1dd4, 0x1dd5,
    0x1dd6, 0x1dd7, 0x1dd8, 0x1dd9, 0x1dda, 0x1ddb, 0x1ddc, 0x1ddd, 0x1dde, 0x1ddf, 0x1de0, 0x1de1,
    0x1de2, 0x1de3, 0x1de4, 0x1de5, 0x1de6, 0x1dfe, 0x20d0, 0x20d1, 0x20d4, 0x20d5, 0x20d6, 0x20d7,
    0x20db, 0x20dc, 0x20e1, 0x20e7, 0x20e9, 0x20f0, 0x2cef, 0x2cf0, 0x2cf1, 0x2de0, 0x2de1, 0x2de2,
    0x2de3, 0x2de4, 0x2de5, 0x2de6, 0x2de7, 0x2de8, 0x2de9, 0x2dea, 0x2deb, 0x2dec, 0x2ded, 0x2dee,
    0x2def, 0x2df0, 0x2df1, 0x2df2, 0x2df3, 0x2df4, 0x2df5, 0x2df6, 0x2df7, 0x2df8, 0x2df9, 0x2dfa,
    0x2dfb, 0x2dfc, 0x2dfd, 0x2dfe, 0x2dff, 0xa66f, 0xa67c, 0xa67d, 0xa6f0, 0xa6f1, 0xa8e0, 0xa8e1,
    0xa8e2, 0xa8e3, 0xa8e4, 0xa8e5, 0xa8e6, 0xa8e7, 0xa8e8, 0xa8e9, 0xa8ea, 0xa8eb, 0xa8ec, 0xa8ed,
    0xa8ee, 0xa8ef, 0xa8f0, 0xa8f1, 0xaab0, 0xaab2, 0xaab3, 0xaab7, 0xaab8, 0xaabe, 0xaabf, 0xaac1,
    0xfe20, 0xfe21, 0xfe22, 0xfe23, 0xfe24, 0xfe25, 0xfe26, 0x10a0f, 0x10a38, 0x1d185, 0x1d186, 0x1d187,
    0x1d188, 0x1d189, 0x1d1aa, 0x1d1ab, 0x1d1ac, 0x1d1ad, 0x1d242, 0x1d243, 0x1d244,
}

local diac_cache = {}
local next_img_id = 30
local cell = { w = 10, h = 20 }
local cell_queried = false
local active_descs = setmetatable({}, { __mode = "k" })

---@type table<string, { path: string, w: integer, h: integer }>
local url_cache = {}
---@type table<string, fun(meta?: { path: string, w: integer, h: integer })[]>
local in_flight = {}

local function diac(idx)
    local ch = diac_cache[idx]
    if not ch then
        ch = vim.fn.nr2char(DIAC_CODES[idx + 1])
        diac_cache[idx] = ch
    end
    return ch
end

local function send_tty(seq)
    if not vim.api.nvim_ui_send then
        return
    end
    if vim.env.TMUX then
        seq = "\027Ptmux;" .. seq:gsub("\027", "\027\027") .. "\027\\"
    end
    pcall(vim.api.nvim_ui_send, seq)
end

local function query_cell_size()
    if cell_queried or not vim.api.nvim_ui_send then
        return
    end
    cell_queried = true

    vim.api.nvim_create_autocmd("TermResponse", {
        callback = function(ev)
            local resp = ev.data and ev.data.sequence or ""
            local h, w = resp:match("\027%[6;(%d+);(%d+)t")
            h, w = tonumber(h), tonumber(w)
            if h and w and h > 0 and w > 0 then
                cell.h, cell.w = h, w
                for desc in pairs(active_descs) do
                    if desc.bufnr and vim.api.nvim_buf_is_valid(desc.bufnr) then
                        M.render(desc)
                    end
                end
                return true
            end
        end,
    })

    send_tty("\027[16t")
end

local function magick_bin()
    if vim.fn.executable("magick") == 1 then
        return "magick"
    end
    if vim.fn.executable("convert") == 1 then
        return "convert"
    end
    return nil
end

local function is_kitty_terminal()
    if vim.env.KITTY_WINDOW_ID or vim.env.GHOSTTY_RESOURCES_DIR then
        return true
    end
    local term = (vim.env.TERM or ""):lower()
    return term:find("kitty", 1, true) ~= nil or term:find("ghostty", 1, true) ~= nil
end

---@return "image.nvim" | "kitty" | nil, any
function M.backend()
    local img_ok, image_api = pcall(require, "image")
    if img_ok and image_api then
        return "image.nvim", image_api
    end

    if
        vim.api.nvim_ui_send
        and is_kitty_terminal()
        and vim.fn.executable("curl") == 1
        and magick_bin() ~= nil
    then
        return "kitty", nil
    end

    return nil, nil
end

---@param path string
---@return integer?, integer?
local function png_dimensions(path)
    local f = io.open(path, "rb")
    if not f then
        return nil
    end
    local hdr = f:read(24)
    f:close()
    if not hdr or #hdr < 24 or hdr:sub(1, 8) ~= "\137PNG\r\n\26\n" then
        return nil
    end
    local b1, b2, b3, b4, b5, b6, b7, b8 = hdr:byte(17, 24)
    local w = b1 * 16777216 + b2 * 65536 + b3 * 256 + b4
    local h = b5 * 16777216 + b6 * 65536 + b7 * 256 + b8
    if w > 0 and h > 0 then
        return w, h
    end
end

local function cache_dir()
    local dir = config.storage.cache and config.storage.cache:joinpath("images"):absolute()
        or (vim.fn.stdpath("cache") .. "/leetcode/images")
    vim.fn.mkdir(dir, "p")
    return dir
end

---@param url string
---@param cb fun(meta?: { path: string, w: integer, h: integer })
local function fetch_png(url, cb)
    if url_cache[url] then
        cb(url_cache[url])
        return
    end

    local dst = cache_dir() .. "/" .. vim.fn.sha256(url) .. ".png"
    local w, h = png_dimensions(dst)
    if w and h then
        url_cache[url] = { path = dst, w = w, h = h }
        cb(url_cache[url])
        return
    end

    if in_flight[url] then
        table.insert(in_flight[url], cb)
        return
    end
    in_flight[url] = { cb }

    local function finish(meta)
        local cbs = in_flight[url] or {}
        in_flight[url] = nil
        if meta then
            url_cache[url] = meta
        end
        for _, fn in ipairs(cbs) do
            fn(meta)
        end
    end

    local stamp = tostring(vim.uv.hrtime())
    local ext = url:gsub("[?#].*$", ""):match("%.([%a%d]+)$")
    ext = ext and ext:lower()
    local suffix = (
            ext and vim.tbl_contains({ "png", "jpg", "jpeg", "gif", "webp", "svg", "bmp" }, ext)
        )
        and ("." .. ext)
        or ".tmp"
    local tmp_src = dst .. "." .. stamp .. suffix
    local tmp_png = dst .. "." .. stamp .. ".tmp.png"
    local conv = magick_bin()

    vim.system({ "curl", "-fsSL", "--max-time", "15", "-A", "Mozilla/5.0", "-o", tmp_src, url }, {}, function(res)
        if res.code ~= 0 or not conv then
            pcall(vim.uv.fs_unlink, tmp_src)
            vim.schedule(function()
                finish(nil)
            end)
            return
        end

        vim.system({
            conv,
            tmp_src .. "[0]",
            "-background",
            "white",
            "-alpha",
            "remove",
            "-alpha",
            "off",
            "png:" .. tmp_png,
        }, {}, function(mres)
            pcall(vim.uv.fs_unlink, tmp_src)
            vim.schedule(function()
                if mres.code ~= 0 then
                    pcall(vim.uv.fs_unlink, tmp_png)
                    finish(nil)
                    return
                end
                local pw, ph = png_dimensions(tmp_png)
                if not (pw and ph) then
                    pcall(vim.uv.fs_unlink, tmp_png)
                    finish(nil)
                    return
                end
                local ok = pcall(vim.uv.fs_rename, tmp_png, dst)
                if not ok then
                    pcall(vim.uv.fs_unlink, tmp_png)
                    finish(nil)
                    return
                end
                finish({ path = dst, w = pw, h = ph })
            end)
        end)
    end)
end

local function transmit_png(id, path)
    if vim.env.SSH_CONNECTION then
        local f = io.open(path, "rb")
        if not f then
            return
        end
        local data = vim.base64.encode(f:read("*a"))
        f:close()

        local chunk = 4096
        local pos = 1
        local len = #data
        while pos <= len do
            local part = data:sub(pos, pos + chunk - 1)
            local more = (pos + chunk <= len) and 1 or 0
            local header = pos == 1
                and string.format("a=t,f=100,t=d,i=%d,q=2,m=%d", id, more)
                or string.format("m=%d", more)
            send_tty("\027_G" .. header .. ";" .. part .. "\027\\")
            pos = pos + chunk
        end
    else
        send_tty(
            string.format("\027_Ga=t,f=100,t=f,i=%d,q=2;%s\027\\", id, vim.base64.encode(path))
        )
    end
end

local function place_virtual(id, cols, rows)
    send_tty(string.format("\027_Ga=p,U=1,i=%d,p=1,c=%d,r=%d,q=2\027\\", id, cols, rows))
end

local function delete_kitty_image(id)
    send_tty(string.format("\027_Ga=d,d=I,i=%d,q=2\027\\", id))
end

---@param img_w integer
---@param img_h integer
---@param winid integer
---@return integer cols, integer rows
local function fit_cells(img_w, img_h, winid)
    local win_w = math.max(4, vim.api.nvim_win_get_width(winid) - 4)
    local win_h = math.max(6, math.floor(vim.api.nvim_win_get_height(winid) * 0.6))
    local max_idx = #DIAC_CODES

    local nat_cols = img_w / cell.w
    local nat_rows = img_h / cell.h
    local scale = math.min(1, win_w / nat_cols, win_h / nat_rows)

    local cols = math.max(1, math.min(max_idx, math.floor(nat_cols * scale + 0.5)))
    local rows = math.max(1, math.min(max_idx, math.floor(nat_rows * scale + 0.5)))
    return cols, rows
end

local function build_virt_lines(id, cols, rows)
    local hl = "LeetImage" .. id
    vim.api.nvim_set_hl(0, hl, {
        fg = id,
        ctermfg = id <= 255 and id or nil,
        nocombine = true,
    })

    local virt_lines = {}
    for r = 0, rows - 1 do
        local rd = diac(r)
        local cells = {}
        for c = 0, cols - 1 do
            cells[c + 1] = PLACEHOLDER .. rd .. diac(c)
        end
        virt_lines[r + 1] = { { table.concat(cells), hl } }
    end
    return virt_lines
end

---@param bufnr integer
---@return { line: integer, url: string, key: string }[]
local function scan_images(bufnr)
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local items = {}
    local seen = {}

    for i, line in ipairs(lines) do
        for url in line:gmatch("!%b[]%((https?://[^%s%)]+)%)") do
            seen[url] = (seen[url] or 0) + 1
            table.insert(items, {
                line = i - 1,
                url = url,
                key = url .. "#" .. seen[url],
            })
        end
    end

    return items
end

---@param desc lc.ui.Description
---@param items { line: integer, url: string, key: string }[]
---@param image_api any
local function render_image_nvim(desc, items, image_api)
    desc.images = desc.images or {}
    local wanted = {}

    for _, item in ipairs(items) do
        wanted[item.key] = true
        local img = desc.images[item.key]

        if not img then
            desc.images[item.key] = {}
            image_api.from_url(item.url, {
                buffer = desc.bufnr,
                window = desc.winid,
                with_virtual_padding = true,
            }, function(image)
                if
                    not image
                    or desc._unmounted
                    or not (desc.bufnr and vim.api.nvim_buf_is_valid(desc.bufnr))
                    or not (desc.winid and vim.api.nvim_win_is_valid(desc.winid))
                then
                    if image then
                        pcall(image.clear, image, true)
                    end
                    return
                end

                desc.images[item.key] = image
                -- Re-scan in case lines shifted while downloading
                for _, cur in ipairs(scan_images(desc.bufnr)) do
                    if cur.key == item.key then
                        image:render({ y = cur.line + 1 })
                        return
                    end
                end
            end)
        elseif type(img) == "table" and img.render then
            img:render({ y = item.line + 1 })
        end
    end

    for key, img in pairs(desc.images) do
        if not wanted[key] then
            if type(img) == "table" and img.clear then
                pcall(img.clear, img, true)
            end
            desc.images[key] = nil
        end
    end
end

---@param desc lc.ui.Description
---@param items { line: integer, url: string, key: string }[]
local function render_kitty(desc, items)
    query_cell_size()
    active_descs[desc] = true
    desc._kitty_images = desc._kitty_images or {}

    local bufnr, winid = desc.bufnr, desc.winid
    vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)

    local wanted = {}
    local pending_urls = {}

    for _, item in ipairs(items) do
        wanted[item.key] = true
        local meta = url_cache[item.url]

        if meta then
            local entry = desc._kitty_images[item.key]
            if not entry then
                next_img_id = next_img_id + 1
                if next_img_id >= 0xFFFFFF then
                    next_img_id = 30
                end
                entry = { id = next_img_id, path = meta.path }
                desc._kitty_images[item.key] = entry
                transmit_png(entry.id, meta.path)
            end

            local cols, rows = fit_cells(meta.w, meta.h, winid)
            if entry.cols ~= cols or entry.rows ~= rows then
                entry.cols, entry.rows = cols, rows
                place_virtual(entry.id, cols, rows)
            end

            vim.api.nvim_buf_set_extmark(bufnr, ns, item.line, 0, {
                virt_lines = build_virt_lines(entry.id, cols, rows),
            })
        elseif not pending_urls[item.url] then
            pending_urls[item.url] = true
            fetch_png(item.url, function(fetched)
                if
                    not fetched
                    or desc._unmounted
                    or not (desc.bufnr and vim.api.nvim_buf_is_valid(desc.bufnr))
                    or not (desc.winid and vim.api.nvim_win_is_valid(desc.winid))
                then
                    return
                end
                M.render(desc)
            end)
        end
    end

    for key, entry in pairs(desc._kitty_images) do
        if not wanted[key] then
            delete_kitty_image(entry.id)
            desc._kitty_images[key] = nil
        end
    end
end

---@param desc lc.ui.Description
function M.render(desc)
    if not config.user.image_support or desc._unmounted then
        return
    end
    if
        not (desc.bufnr and vim.api.nvim_buf_is_valid(desc.bufnr))
        or not (desc.winid and vim.api.nvim_win_is_valid(desc.winid))
    then
        return
    end

    local kind, api = M.backend()
    if not kind then
        return
    end

    local items = scan_images(desc.bufnr)
    if kind == "image.nvim" then
        render_image_nvim(desc, items, api)
    elseif kind == "kitty" then
        render_kitty(desc, items)
    end
end

---@param desc lc.ui.Description
function M.clear(desc)
    active_descs[desc] = nil

    if desc.bufnr and vim.api.nvim_buf_is_valid(desc.bufnr) then
        vim.api.nvim_buf_clear_namespace(desc.bufnr, ns, 0, -1)
    end

    if desc._kitty_images then
        for _, entry in pairs(desc._kitty_images) do
            delete_kitty_image(entry.id)
        end
        desc._kitty_images = {}
    end

    if desc.images then
        for _, img in pairs(desc.images) do
            if type(img) == "table" and img.clear then
                pcall(img.clear, img, true)
            end
        end
        desc.images = {}
    end
end

function M.warn_if_unavailable()
    if config.user.image_support and not M.backend() then
        log.error(
            "image support enabled, but neither `image.nvim` nor Kitty graphics terminal (`curl` + ImageMagick) is available"
        )
    end
end

-- Exposed for self-checks/tests
M._png_dimensions = png_dimensions
M._scan_images = scan_images
M._fit_cells = fit_cells
M._build_virt_lines = build_virt_lines

return M
