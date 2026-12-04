-- Signal : événement interne (serveur ou client).
-- Contrairement à BindableEvent, les arguments sont transmis TELS QUELS : une table passée
-- à Fire est la même table chez les écouteurs (BindableEvent en ferait une copie).
--
--   local s = Signal.new()
--   local c = s:Connect(function(a, b) ... end)
--   s:Fire(1, 2)
--   c:Disconnect()

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _connections = {} }, Signal)
end

function Signal:Connect(callback: (...any) -> ())
	local connections = self._connections
	local connection = { Connected = true, _callback = callback }
	function connection:Disconnect()
		if not self.Connected then
			return
		end
		self.Connected = false
		local index = table.find(connections, self)
		if index then
			table.remove(connections, index)
		end
	end
	table.insert(connections, connection)
	return connection
end

function Signal:Once(callback: (...any) -> ())
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		callback(...)
	end)
	return connection
end

-- Chaque écouteur tourne dans son propre thread : une erreur chez l'un n'empêche pas les autres.
function Signal:Fire(...)
	for _, connection in table.clone(self._connections) do
		if connection.Connected then
			task.spawn(connection._callback, ...)
		end
	end
end

function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

return Signal
