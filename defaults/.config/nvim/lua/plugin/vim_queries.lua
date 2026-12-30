-- Vimscript parsers bundled with Nvim 0.12/0.13 use *_statement nodes
-- and a named (body) child. Newer grammars use *_clause and a body: field.
-- Only substitute a query if its installed version fails on this mismatch.
local fallback = {
  context = [[
    [
      (function_definition (body) @context.end)
      (if_statement (body) @context.end)
      (elseif_statement (body) @context.end)
      (else_statement (body) @context.end)
      (while_loop (body) @context.end)
      (for_loop (body) @context.end)
      (try_statement (body) @context.end)
      (catch_statement (body) @context.end)
      (finally_statement (body) @context.end)
    ] @context
  ]],
  textobjects = [[
    (function_definition (body) @function.inner) @function.outer
    (if_statement (body) @conditional.inner) @conditional.outer
    [
      (for_loop (body) @loop.inner)
      (while_loop (body) @loop.inner)
    ] @loop.outer
    (parameters [(identifier) (default_parameter)] @parameter.inner)
    (parameters "," @parameter.outer . (_) @parameter.outer)
    (parameters . (_) @parameter.outer . "," @parameter.outer)
    (_ (body) @block.inner) @block.outer
    (body (_) @statement.outer)
    (comment) @comment.outer
    (call_expression) @call.outer
    (return_statement (_)? @return.inner) @return.outer
    [(integer_literal) (float_literal)] @number.inner
    (let_statement (_) @assignment.lhs (_) @assignment.rhs @assignment.inner) @assignment.outer
    ((syntax_statement (pattern) @regex.outer @regex.inner)
      (#offset! @regex.inner 0 1 0 -1))
  ]],
}

local function ensure(name)
  local ts = vim.treesitter
  if not ts.language.add('vim') then return end
  local ok, err = pcall(ts.query.get, 'vim', name)
  if ok then return end

  local mismatch = name == 'context' and 'Invalid node type "elseif_clause"'
    or 'Invalid field name "body"'
  if tostring(err):find(mismatch, 1, true) and ts.language.inspect('vim').symbols.elseif_statement then
    ts.query.set('vim', name, fallback[name])
  end
end

return { ensure = ensure }
