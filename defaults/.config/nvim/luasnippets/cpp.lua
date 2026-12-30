local snippets = require('plugin.snippets')
local rows = {
  { 'cout', 'Print a line', [[std::cout << "${1:description}\\n";]] },
  { 'singleton', 'Meyers singleton', [[
    class ${1:Singleton} {
    public:
        static $1& GetInstance() {
            static $1 instance;
            return instance;
        }
        $1(const $1&) = delete;
        $1& operator=(const $1&) = delete;

    private:
        $1() = default;
    };]] },
  { 'clock', 'Measure elapsed microseconds', [[
    #include <chrono>
    #include <iostream>

    const auto start = std::chrono::steady_clock::now();
    ${1:// Code to measure}
    const auto stop = std::chrono::steady_clock::now();
    const auto elapsed = std::chrono::duration_cast<std::chrono::microseconds>(stop - start);
    std::cout << elapsed.count() << " microseconds\\n";]] },
}
return vim.list_extend(snippets.logs(), snippets.templates(rows))
