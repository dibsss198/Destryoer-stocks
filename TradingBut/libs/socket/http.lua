
-- HTTP stub (use Python instead)
local http = {}

function http.request(url)
  error("Lua HTTP disabled. Use Python ML pipeline to fetch data.")
end

return http
