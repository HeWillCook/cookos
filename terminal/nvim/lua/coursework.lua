vim.api.nvim_create_autocmd('FileType', {
  pattern = 'cs',
  group = vim.api.nvim_create_augroup('csharp-build', { clear = true }),
  callback = function(event)
    vim.keymap.set('n', '<leader>cb', function()
      if vim.fn.executable('dotnet') ~= 1 then
        vim.notify('dotnet SDK is not available on PATH', vim.log.levels.ERROR)
        return
      end
      local root = vim.fs.root(event.buf, function(name)
        return name:match('%.csproj$') ~= nil
      end)
      if not root then
        vim.notify('No C# project (.csproj) found above this file', vim.log.levels.WARN)
        return
      end
      local projects = vim.fn.globpath(root, '*.csproj', false, true)
      table.sort(projects)
      local function build(project)
        if not project or not vim.api.nvim_buf_is_valid(event.buf) then
          return
        end
        vim.api.nvim_buf_call(event.buf, function()
          vim.cmd.update()
        end)
        vim.cmd('botright 12new')
        local job = vim.fn.jobstart({ 'dotnet', 'build', project }, { term = true, cwd = root })
        if job <= 0 then
          vim.notify('Could not start dotnet build', vim.log.levels.ERROR)
          return
        end
        vim.cmd.startinsert()
      end
      if #projects == 1 then
        build(projects[1])
      else
        vim.ui.select(projects, {
          prompt = 'Build C# project:',
          format_item = vim.fs.basename,
        }, build)
      end
    end, { buffer = event.buf, desc = '[C]# [B]uild project' })
  end,
})
