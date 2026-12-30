---@module c after ftplugin
---@author Reinaldo Molina
if vim.b.did_cpp_ftplugin then
  return
end

vim.b.did_cpp_ftplugin = 1
local fmt = string.format
local fn = vim.fn
local vks = vim.keymap.set
local log = require('utils.log')
local u = require('utils.utils')

local function repl()
  local comp = nil
  if fn.executable('clang++') > 0 then
    comp = 'clang++'
  elseif fn.executable('g++') > 0 then
    comp = 'g++'
  else
    vim.notify('[cpp.repl]: no compiler available', vim.log.levels.ERROR)
    return
  end

  local out = fn.tempname()
  local exec_out = fn.has('unix') > 0 and out or out .. '.exe'
  local filename = fn.shellescape(fn.expand('%:p'))
  local exe = fn.shellescape(exec_out)
  local cmd = fmt('%s %s -g -O3 -o %s && %s', comp, filename, exe, exe)
  log.info(fmt('repl.cpp.cmd = %s', cmd))
  u.term.exec(cmd)
end

local o = { desc = 'terminal_send_file' }
vks('n', '<plug>terminal_send_file', repl, o)
vks('n', '<plug>make_file', '<cmd>make<cr>', { desc = 'make_file' })
