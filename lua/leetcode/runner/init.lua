---@module 'plenary'

local log = require("leetcode.logger")
local interpreter = require("leetcode.api.interpreter")
local config = require("leetcode.config")
local Judge = require("leetcode.logger.spinner.judge")

---@type Path
local leetbody = config.storage.cache:joinpath("body")
leetbody:touch()

---@class lc.Runner
---@field question lc.ui.Question
local Runner = {}
Runner.__index = Runner

Runner.running = false

---@param self lc.Runner
---@param submit boolean
Runner.run = vim.schedule_wrap(function(self, submit)
    if Runner.running then
        return log.warn("Runner is busy")
    end

    local ok, err = pcall(Runner.handle, self, submit)
    if not ok then
        self:stop()
        log.error(err)
    end
end)

Runner.stop = function()
    Runner.running = false
end

function Runner:handle(submit)
    Runner.running = true
    local question = self.question
    local study_plan = require("leetcode.api.study_plan")
    local study_plan_slug = submit and study_plan.resolve_slug(question) or nil

    local body = {
        lang = question.lang,
        typed_code = self.question:editor_submit_lines(submit),
        question_id = question.q.id,
    }
    if submit then
        if study_plan_slug then
            body.study_plan_slug = study_plan_slug
        end
    else
        body.data_input = question.console.testcase:content()
    end

    local judge = Judge:init()
    local function callback(item, state, err)
        if err or item then
            self:stop()
        end

        if item then
            if item._.success then
                judge:success(item.status_msg)
                if submit then
                    if study_plan_slug or _Lc_state.study_plan_sidebar then
                        study_plan.invalidate_plans_cache()
                    end
                    if _Lc_state.study_plan_sidebar then
                        _Lc_state.study_plan_sidebar:mark_solved(
                            question.q.title_slug,
                            study_plan_slug
                        )
                    end
                end
            else
                judge:error(item.status_msg)
            end
        elseif state then
            judge:from_state(state)
        elseif err then
            judge:error(err.msg or "Something went wrong")
        end

        if item then
            question.console.result:handle(item)
        end
    end

    local req_opts
    if submit and study_plan_slug then
        req_opts = {
            headers = {
                ["Referer"] = ("https://leetcode.%s/problems/%s/?envType=study-plan-v2&envId=%s"):format(
                    config.domain,
                    question.q.title_slug,
                    study_plan_slug
                ),
            },
        }
    end

    leetbody:write(vim.json.encode(body), "w")
    interpreter.run(submit, question, leetbody:absolute(), callback, req_opts)
end

---@param question lc.ui.Question
function Runner:init(question)
    return setmetatable({ question = question }, self)
end

return Runner
