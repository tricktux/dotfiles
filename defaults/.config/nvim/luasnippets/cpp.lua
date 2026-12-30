local snippets = require('plugin.snippets')
local rows = {
  { 'author', 'Doxygen file header', [[
    /// @file $TM_FILENAME
    /// @brief ${1:description}
    /// @author Reinaldo Molina]] },
  { 'us', 'Unordered set', 'std::unordered_set<${1:int}> ${2:values};' },
  { 'um', 'Unordered map', 'std::unordered_map<${1:int}, ${2:double}> ${3:values};' },
  { 'str', 'String', 'std::string ${1:name};' },
  { 'vec', 'Vector', 'std::vector<${1:int}> ${2:values};' },
  { 'iss', 'Input string stream', 'std::istringstream ${1:iss};' },
  { 'oss', 'Output string stream', 'std::ostringstream ${1:oss};' },
  { 'ss', 'String stream', 'std::stringstream ${1:ss};' },
  { 'p', 'Print formatted line', [[printf("${1:hello}\\n"$2);]] },
  { 'out', 'Print expression', [[std::cout << ${1:value} << '\\n';]] },
  { 'limits', 'Numeric limits', 'std::numeric_limits<${1:int}>::${2|min,max,lowest|}()' },
  { 'copyctor', 'Delete copy and move constructors', [[
    ${1:Type}(const $1&) = delete;
    $1($1&&) = delete;]] },
  { 'copyagmnt', 'Delete copy and move assignment', [[
    ${1:Type}& operator=(const $1&) = delete;
    $1& operator=($1&&) = delete;]] },
  { 'ostream', 'Stream insertion operator', [[
    friend std::ostream& operator<<(std::ostream& os, const ${1:Type}& ${2:value}) {
        return os << $2.${3:member};
    }]] },
  { 'logue', 'Unreal Engine log', [[UE_LOG(Log${1:Temp}, ${2|Log,Warning,Error,Display,Verbose,Fatal|}, TEXT("${3:message}")$4);]] },
  { 'upd', 'UpdateStatusAreaEx', [[UpdateStatusAreaEx("${1:message}", ${2|COLOR_ERROR,COLOR_WARNING,COLOR_SUCCESS|});]] },
  { 'dlog', 'Debug log', [[DLOG(${1|INFO,WARNING,ERROR,FATAL|}) << "${2:message}";]] },
  { 'glog', 'Google log', [[LOG(${1|INFO,WARNING,ERROR,FATAL|}) << "[" << __func__ << "]: ${2:message}";]] },
  { 'ife', 'If and else', [[
    if (${1:condition}) {
        $2
    } else {
        $0
    }]] },
  { 'el', 'Else', 'else {\n    $0\n}' },
  { 'elif', 'Else if', 'else if (${1:condition}) {\n    $0\n}' },
  { 'ifi', 'Inline if', 'if (${1:condition}) $2;' },
  { 't', 'Conditional expression', '${1:condition} ? ${2:a} : ${3:b}' },
  { 'case', 'Switch case', 'case $1:\n    $0\n    break;' },
  { 'switchndef', 'Switch without default', [[
    switch (${1:value}) {
        case $2:
            $0
            break;
    }]] },
  { 'ret', 'Return', 'return $1;' },
  { 'wh', 'While loop', 'while (${1:condition}) {\n    $0\n}' },
  { 'inc', 'System include', '#include <${1:iostream}>' },
  { 'incl', 'Local include', '#include "${1:header.h}"' },
  { 'fn', 'Function', '${1:void} ${2:name}($3) {\n    $0\n}' },
  { 'rfor', 'Range-based for', 'for (const auto& ${1:item} : ${2:items}) {\n    $0\n}' },
  { 'lambda', 'Lambda expression', '[${1:&}]($2) {\n    $0\n}' },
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

    int main() {
        const auto start = std::chrono::steady_clock::now();
        ${1:// Code to measure}
        const auto stop = std::chrono::steady_clock::now();
        const auto elapsed = std::chrono::duration_cast<std::chrono::microseconds>(stop - start);
        std::cout << elapsed.count() << " microseconds\\n";
    }]] },
}
return vim.list_extend(snippets.logs(), snippets.templates(rows))
