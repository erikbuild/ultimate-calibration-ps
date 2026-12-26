-- ABOUTME: Minimal test harness - registers named cases, runs them, reports pass/fail.
-- ABOUTME: Exits non-zero when any case fails so shell callers can gate on the result.

local M = {cases = {}}

function M.test(name, fn)
    table.insert(M.cases, {name = name, fn = fn})
end

function M.eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%s\n       expected: %s\n       actual:   %s",
                            msg or "values differ", tostring(expected), tostring(actual)), 2)
    end
end

function M.near(actual, expected, eps, msg)
    if math.abs(actual - expected) > eps then
        error(string.format("%s\n       expected: %s (+/- %s)\n       actual:   %s",
                            msg or "values differ", tostring(expected), tostring(eps),
                            tostring(actual)), 2)
    end
end

function M.run()
    local passed, failed = 0, 0
    for _, case in ipairs(M.cases) do
        local ok, err = pcall(case.fn)
        if ok then
            passed = passed + 1
            print(string.format("  ok   %s", case.name))
        else
            failed = failed + 1
            print(string.format("  FAIL %s\n       %s", case.name, err))
        end
    end
    print(string.format("\n%d passed, %d failed", passed, failed))
    os.exit(failed == 0 and 0 or 1)
end

return M
