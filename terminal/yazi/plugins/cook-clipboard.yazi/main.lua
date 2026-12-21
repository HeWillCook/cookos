local selection = ya.sync(function(_, action)
  local tab = cx.active
  local paths = {}
  if action ~= "paste" then
    for _, file in pairs(tab.selected) do
      paths[#paths + 1] = tostring(file.url)
    end
    if #paths == 0 and tab.current.hovered then
      paths[1] = tostring(tab.current.hovered.url)
    end
  end
  return tostring(tab.current.cwd), paths
end)

return {
  entry = function(_, job)
    local action = job.args[1]
    local cwd, paths = selection(action)
    local output, err = Command("cook"):arg("clipboard"):arg(action):arg(paths):cwd(cwd):output()
    local ok = output and output.status.success
    local message = output and (ok and output.stdout or output.stderr) or tostring(err)
    ya.notify { title = "Mac clipboard", content = message:gsub("%s+$", ""),
                level = ok and "info" or "error", timeout = 3 }
  end,
}
