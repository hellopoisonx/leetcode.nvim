---@module 'plenary'

local utils = require("leetcode.api.utils")
local queries = require("leetcode.api.queries")
local config = require("leetcode.config")
local Spinner = require("leetcode.logger.spinner")
local t = require("leetcode.translator")

---@class lc.StudyPlan.Item
---@field slug string
---@field name string
---@field highlight string
---@field question_num integer
---@field finished_num? integer
---@field premium_only boolean
---@field on_going boolean
---@field category string

---@class lc.StudyPlan.Group
---@field slug string
---@field name string
---@field premium_only boolean
---@field finished_num integer
---@field past_solved_num integer
---@field question_num integer
---@field questions lc.cache.Question[]

---@class lc.StudyPlan.Detail
---@field slug string
---@field name string
---@field highlight string
---@field premium_only boolean
---@field on_going boolean
---@field progress_status? string
---@field question_num integer
---@field finished_num integer
---@field past_solved_num integer
---@field groups lc.StudyPlan.Group[]
---@field questions lc.cache.Question[]
---@class lc.StudyPlanApi
local StudyPlan = {}

StudyPlan.slugs = require("leetcode.command.arguments").studyplan.plan

---@type lc.StudyPlan.Item[]|nil
StudyPlan._plans_cache = nil

---@return Path
local function state_file()
    return config.storage.cache:joinpath(("study_plan%s"):format(config.is_cn and "_cn" or ""))
end

---@return string|nil
function StudyPlan.get_current_slug()
    if StudyPlan.current_slug and StudyPlan.current_slug ~= "" then
        return StudyPlan.current_slug
    end

    local f = state_file()
    if not f:exists() then
        return nil
    end

    local ok, raw = pcall(function()
        return vim.trim(f:read() or "")
    end)
    if ok and raw ~= "" then
        StudyPlan.current_slug = raw
        return raw
    end
end

---@param slug string
function StudyPlan.set_current_slug(slug)
    StudyPlan.current_slug = slug
    pcall(function()
        state_file():write(slug, "w")
    end)
end

function StudyPlan.invalidate_plans_cache()
    StudyPlan._plans_cache = nil
end

---@param link? string
---@return string|nil
local function parse_slug_from_link(link)
    if type(link) ~= "string" then
        return nil
    end
    if not link:find("envType=study%-plan%-v2") then
        return nil
    end
    local slug = link:match("[?&]envId=([^&#]+)")
    if slug and slug ~= "" then
        return slug
    end
end

---@param question lc.ui.Question
---@return string|nil
function StudyPlan.resolve_slug(question)
    local cache = question and question.cache
    if cache then
        if type(cache.study_plan_slug) == "string" and cache.study_plan_slug ~= "" then
            return cache.study_plan_slug
        end
        local from_link = parse_slug_from_link(cache.link)
        if from_link then
            return from_link
        end
    end

    local sidebar = _Lc_state.study_plan_sidebar
    local title_slug = (question and question.q and question.q.title_slug)
        or (cache and cache.title_slug)
    if sidebar and sidebar.active and sidebar.detail and title_slug then
        for _, q in ipairs(sidebar.detail.questions or {}) do
            if q.title_slug == title_slug then
                return sidebar.detail.slug
            end
        end
    end
end

---@param plans lc.StudyPlan.Item[]
local function sync_slugs(plans)
    local seen = {}
    for _, s in ipairs(StudyPlan.slugs) do
        seen[s] = true
    end
    for _, p in ipairs(plans) do
        if p.slug and not seen[p.slug] then
            seen[p.slug] = true
            table.insert(StudyPlan.slugs, p.slug)
        end
    end
end

---@param raw table
---@param category string
---@param finished_num? integer
---@return lc.StudyPlan.Item
local function normalize_plan(raw, category, finished_num)
    return {
        slug = raw.slug,
        name = raw.name or raw.slug,
        highlight = raw.highlight ~= vim.NIL and raw.highlight or "",
        question_num = raw.question_num ~= vim.NIL and tonumber(raw.question_num) or 0,
        finished_num = finished_num ~= vim.NIL and finished_num or nil,
        premium_only = raw.premium_only == true,
        on_going = raw.on_going == true,
        category = category,
    }
end

---@param diff string
---@return "Easy" | "Medium" | "Hard"
local function normalize_difficulty(diff)
    local map = {
        easy = "Easy",
        medium = "Medium",
        hard = "Hard",
    }
    return map[(diff or ""):lower()] or "Easy"
end

---@return table<string, lc.cache.Question>
local function cached_problems_by_slug()
    local cfile =
        config.storage.cache:joinpath(("problemlist%s"):format(config.is_cn and "_cn" or ""))
    if not cfile:exists() then
        return {}
    end

    local ok, list = pcall(function()
        return require("leetcode.cache.problemlist").get()
    end)
    if not ok or type(list) ~= "table" then
        return {}
    end

    local by_slug = {}
    for _, p in ipairs(list) do
        by_slug[p.title_slug] = p
    end
    return by_slug
end

---@param api_status any
---@param cached? lc.cache.Question
---@return "ac" | "past_ac" | "notac" | "todo"
local function normalize_status(api_status, cached)
    if api_status == "SOLVED" then
        return "ac"
    end
    if api_status == "PAST_SOLVED" then
        return "past_ac"
    end
    if api_status == "ATTEMPTED" then
        return "notac"
    end
    if api_status == "TO_DO" then
        return "todo"
    end
    if cached and (cached.status == "ac" or cached.status == "notac") then
        return cached.status == "ac" and "past_ac" or "notac"
    end
    return "todo"
end

---@param progress any
---@return table<string, string>, table<string, string>
local function progress_status_maps(progress)
    local by_group_slug, by_slug = {}, {}
    if not progress or progress == vim.NIL or not progress.detail or progress.detail == vim.NIL then
        return by_group_slug, by_slug
    end

    for _, sg in ipairs(progress.detail.sub_groups or {}) do
        local sg_slug = sg.slug ~= vim.NIL and sg.slug or ""
        for _, q in ipairs(sg.questions or {}) do
            if q.title_slug and q.status and q.status ~= vim.NIL then
                by_group_slug[sg_slug .. "\0" .. q.title_slug] = q.status
                by_slug[q.title_slug] = q.status
            end
        end
    end
    return by_group_slug, by_slug
end

---@param cb fun(plans: lc.StudyPlan.Item[]|nil, err: lc.err|nil)
---@param force? boolean
function StudyPlan.list(cb, force)
    if StudyPlan._plans_cache and not force then
        return cb(StudyPlan._plans_cache, nil)
    end

    local spinner = Spinner:start(t("Loading..."), "points")
    utils.query(queries.study_plan_catalogs, {}, {
        callback = function(res, err)
            if err or not res or not res.data then
                spinner:error((err or {}).msg or "Failed to fetch study plans")
                return cb(nil, err)
            end

            local data = res.data
            local plans, seen = {}, {}

            local function add_plan(raw, category, finished_num)
                if not raw or raw == vim.NIL or not raw.slug or seen[raw.slug] then
                    return
                end
                seen[raw.slug] = true
                table.insert(plans, normalize_plan(raw, category, finished_num))
            end

            local ongoing = data.my_ongoing
            if ongoing and ongoing ~= vim.NIL and type(ongoing.progresses) == "table" then
                for _, item in ipairs(ongoing.progresses) do
                    if item.plan and item.plan ~= vim.NIL then
                        item.plan.on_going = true
                        add_plan(item.plan, t("Ongoing"), item.finished_num)
                    end
                end
            end

            local catalogs = type(data.catalogs) == "table" and data.catalogs or {}
            local ad_features = type(data.ad_features) == "table" and data.ad_features or {}

            local function finish()
                for _, raw in ipairs(ad_features) do
                    add_plan(raw, t("Study Plan"))
                end
                StudyPlan._plans_cache = plans
                sync_slugs(plans)
                spinner:success(t("Finished"))
                cb(plans, nil)
            end

            if vim.tbl_isempty(catalogs) then
                return finish()
            end

            local fields = {}
            for i, cat in ipairs(catalogs) do
                fields[#fields + 1] = ([[
                    c_%d: studyPlansV2ByCatalog(catalogSlug: %q, offset: 0, limit: 50) {
                        plans: studyPlans {
                            slug
                            name
                            highlight
                            question_num: questionNum
                            premium_only: premiumOnly
                            on_going: onGoing
                        }
                    }
                ]]):format(i, cat.slug)
            end

            local batch_query = ("query studyPlansByCatalogBatch {\n%s\n}"):format(
                table.concat(fields, "\n")
            )

            utils.query(batch_query, {}, {
                callback = function(cres, cerr)
                    if not cerr and cres and cres.data then
                        for i, cat in ipairs(catalogs) do
                            local bucket = cres.data["c_" .. i]
                            if bucket and bucket ~= vim.NIL and type(bucket.plans) == "table" then
                                for _, raw in ipairs(bucket.plans) do
                                    add_plan(raw, cat.name)
                                end
                            end
                        end
                    end
                    finish()
                end,
            })
        end,
    })
end

---@param slug string
---@param cb fun(detail: lc.StudyPlan.Detail|nil, err: lc.err|nil)
---@param opts? { silent?: boolean }
function StudyPlan.detail(slug, cb, opts)
    local silent = opts and opts.silent
    local spinner = not silent and Spinner:start(t("Loading..."), "points") or nil

    utils.query(queries.study_plan_detail, { slug = slug }, {
        callback = function(res, err)
            if err or not res or not res.data then
                if spinner then
                    spinner:error((err or {}).msg or "Failed to fetch study plan")
                end
                return cb(nil, err)
            end

            local detail = res.data.detail
            if not detail or detail == vim.NIL then
                local not_found = { msg = ("Study plan `%s` not found"):format(slug) }
                if spinner then
                    spinner:error(not_found.msg)
                end
                return cb(nil, not_found)
            end

            local by_slug = cached_problems_by_slug()
            local progress = res.data.progress
            local prog_by_group, prog_by_slug = progress_status_maps(progress)

            local groups = {}
            local questions = {}
            local ac_count = 0
            local past_solved_count = 0

            for _, sg in ipairs(detail.sub_groups or {}) do
                local sg_slug = sg.slug ~= vim.NIL and sg.slug or ""
                local group_name = sg.name ~= vim.NIL and sg.name or sg_slug
                local group_questions = {}
                local group_ac = 0
                local group_past = 0

                for _, q in ipairs(sg.questions or {}) do
                    local cached = by_slug[q.title_slug]
                    local raw_status = prog_by_group[sg_slug .. "\0" .. q.title_slug]
                        or prog_by_slug[q.title_slug]
                        or q.status
                    local status = normalize_status(raw_status, cached)
                    if status == "ac" then
                        ac_count = ac_count + 1
                        group_ac = group_ac + 1
                    elseif status == "past_ac" then
                        past_solved_count = past_solved_count + 1
                        group_past = group_past + 1
                    end

                    local title_cn = (q.translated_title ~= vim.NIL and q.translated_title)
                        or (cached and cached.title_cn)
                        or ""

                    local item = {
                        id = tonumber(q.id) or (cached and cached.id) or 0,
                        frontend_id = tostring(
                            q.frontend_id or (cached and cached.frontend_id) or ""
                        ),
                        title = q.title or (cached and cached.title) or q.title_slug,
                        title_cn = title_cn,
                        title_slug = q.title_slug,
                        link = ("https://leetcode.%s/problems/%s/?envType=study-plan-v2&envId=%s"):format(
                            config.domain,
                            q.title_slug,
                            detail.slug
                        ),
                        paid_only = q.paid_only == true or sg.premium_only == true,
                        ac_rate = cached and cached.ac_rate or 0,
                        difficulty = normalize_difficulty(q.difficulty),
                        status = status,
                        topic_tags = cached and cached.topic_tags or {},
                        group_name = group_name,
                        group_slug = sg_slug,
                        study_plan_slug = detail.slug,
                    }

                    table.insert(group_questions, item)
                    table.insert(questions, item)
                end

                table.insert(groups, {
                    slug = sg_slug,
                    name = group_name,
                    premium_only = sg.premium_only == true,
                    finished_num = group_ac,
                    past_solved_num = group_past,
                    question_num = #group_questions,
                    questions = group_questions,
                })
            end

            local finished_num = ac_count
            local progress_status = nil
            if progress and progress ~= vim.NIL then
                if type(progress.finished_num) == "number" then
                    finished_num = progress.finished_num
                end
                if progress.status ~= vim.NIL then
                    progress_status = progress.status
                end
            end

            local question_num = tonumber(detail.question_num) or #questions
            if spinner then
                spinner:success(t("Finished"))
            end

            cb({
                slug = detail.slug,
                name = detail.name or detail.slug,
                highlight = detail.highlight ~= vim.NIL and detail.highlight or "",
                premium_only = detail.premium_only == true,
                on_going = detail.on_going == true,
                progress_status = progress_status,
                question_num = question_num,
                finished_num = finished_num,
                past_solved_num = past_solved_count,
                groups = groups,
                questions = questions,
            }, nil)
        end,
    })
end

return StudyPlan
