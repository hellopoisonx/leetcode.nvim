local fzf = require("fzf-lua")
local problemlist = require("leetcode.cache.problemlist")
local t = require("leetcode.translator")
local question_picker = require("leetcode.picker.question")
local Picker = require("leetcode.picker")

local deli = "\t"

return function(questions, opts)
    local items = question_picker.items(questions, opts)
    local by_slug = {}

    for i, item in ipairs(items) do
        by_slug[item.value.title_slug] = item.value
        items[i] = Picker.normalize({ item })[1] .. deli .. item.value.title_slug
    end

    local title = (opts and opts._title) or t("Select a Question")

    fzf.fzf_exec(items, {
        prompt = title .. "> ",
        winopts = {
            height = question_picker.height,
            width = question_picker.width,
        },
        fzf_opts = {
            ["--delimiter"] = deli,
            ["--nth"] = "1",
            ["--with-nth"] = "1",
        },
        actions = {
            ["default"] = function(selected)
                local slug = Picker.hidden_field(selected[1], deli)
                local question = by_slug[slug] or problemlist.get_by_title_slug(slug)
                question_picker.select(question)
            end,
        },
    })
end
