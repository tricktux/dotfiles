return require('plugin.snippets').templates({
  { 'main', 'Main function with entry point', [[
    def main():
        ${1:pass}


    if __name__ == "__main__":
        main()]] },
  { 'pr', 'Print value', 'print($1)' },
  { 'dbg', 'Debug expression with its name', [[print(f"{${1:value}=}")]] },
  { 'test', 'Pytest function', 'def test_${1:behavior}():\n    assert ${2:condition}' },
  { 'path', 'Read a UTF-8 file with pathlib', [[
    from pathlib import Path

    ${1:text} = Path("${2:file.txt}").read_text(encoding="utf-8")]] },
})
