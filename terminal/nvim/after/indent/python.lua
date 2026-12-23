-- python.vim indents the body of a backslash-continued header from its last
-- line, which puts it far too deep. Indent from the first line instead.
function _G.cook_python_indent()
  local lnum = vim.v.lnum
  local prev = vim.fn.prevnonblank(lnum - 1)
  local first = prev
  while first > 1 and vim.fn.getline(first - 1):sub(-1) == '\\' do
    first = first - 1
  end
  if first < prev and vim.fn.getline(prev):match(':%s*$') then
    return vim.fn.indent(first) + vim.fn.shiftwidth()
  end
  return vim.fn['python#GetIndent'](lnum)
end
vim.bo.indentexpr = 'v:lua.cook_python_indent()'
