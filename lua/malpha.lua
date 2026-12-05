local M = {}

-- vim.api.nvim_set_hl(0, "MyHighlight", {
--     fg = "#ff0000",        -- цвет текста
--     bg = "#0000ff",        -- цвет фона  
--     sp = "#ffff00",        -- цвет подчеркивания
--     ctermfg = 196,         -- терминальный цвет текста
--     ctermbg = 21,          -- терминальный цвет фона
--     bold = true,           -- жирный
--     italic = true,         -- курсив
--     underline = true,      -- подчеркивание
--     undercurl = true,      -- волнистое подчеркивание
--     strikethrough = true,  -- зачеркивание
--     reverse = true,        -- инвертировать цвета
--     blend = 50,            -- прозрачность (0-100)
--     default = false,       -- наследовать атрибуты
-- })

local v = vim.version()
local config_dir = vim.fn.stdpath('config')

-- Значения по умолчанию



local config = {
	title = "Start screen nvim "..v.major.."."..v.minor.."."..v.patch,
	footer = "© Tkachenkosi. 2026",
	color_title = "#3b77b3",
	color_footer = "#2f5e8c",
	color_sess = "#9fbddf",		-- цвет первого символа сессии #d68082 #9fbddf, если = "" выдиления не будет 
	count_recent = 20,
	add_filter = false,		-- доп. фильтрация последних открытых файлов не из сессий
	session_name = "/.session",
	update_pinned_mode = false,	-- true - добовлять к defaults, false - переписывать
	pinned = {},
}

-- значения по умолчанию
local defaults = {
	pinned = {
		{"i", config_dir .. "/init.lua"},
		{"c", config_dir .. "/options.lua"},
		{"m", config_dir .. "/keymaps.lua"},
		{"s", config_dir .. "/.session"},
	}
}


--- Проверяет, является ли путь существующим файлом (а не директорией).
--- @param path string Путь для проверки
--- @return boolean true  — если это существующий файл
--- boolean false — если это директория (или путь не файл)
local function ifFileExist(path)
  if type(path) ~= "string" or path == "" then
    return false
  end

  -- Разворачиваем ~ и переменные окружения, приводим к абсолютному виду
  local abs = vim.fn.fnamemodify(vim.fn.expand(path), ":p")

  -- Проверяем именно файл (не директорию) и его существование
  if vim.fn.filereadable(abs) == 1 and vim.fn.isdirectory(abs) == 0 then
    return true
  end

  -- Всё остальное (директория, несуществующий путь, спецфайл) — false
  return false
end


-- Утилита 1: Сократить путь (заменить $HOME)
local function file_shorten_path(path)
  local home = vim.fn.expand("~")
  return path:gsub("^" .. vim.pesc(home), "~")
end

-- проверяем что сессия существует
local function file_exists(file_path)
	return vim.fn.filereadable(file_path) == 1
end

local function edit(path)
	-- vim.cmd("edit "..path)
  vim.api.nvim_cmd({ cmd = "edit", args = { path } }, {})
end

-- Загрузить файл
local function load_path()
	local line = vim.api.nvim_get_current_line()
	local f =	string.sub(line, 1, 1)
	if f == ":" then
		-- загружаем сессию
		local dir
		local n = line:find("--", 1, true)		-- есть комментарий для этой сессии
		if n then
			dir = vim.fn.expand((string.sub(line, 3, n-1):gsub("%s+$", "")))
		else
			dir = vim.fn.expand((string.sub(line, 3):gsub("%s+$", "")))
		end
    if file_exists(dir..config.session_name) then
			-- local old_viminfo = vim.o.viminfo -- Сохраняем настройки
			-- vim.o.viminfo = ""	-- ВРЕМЕННО отключаем запись в историю
      vim.api.nvim_set_current_dir(dir)
			-- Безопастный source
      local ok, err = pcall(function() vim.cmd("source " .. string.sub(config.session_name, 2)) end)
      if not ok then
        vim.notify("Error load session: " .. err, vim.log.levels.ERROR)
      end
			-- vim.cmd("source "..string.sub(config.session_name, 2))
			-- vim.o.viminfo = old_viminfo
		end
	elseif f == "~" or f == "/" then
		local file = vim.fn.expand(line)
    if file_exists(file) then
			edit(file)
		end
	elseif f == "[" then
		local file = vim.fn.expand(string.sub(line, 5))
    if file_exists(file) then
			edit(file)
		else
			vim.cmd("enew")	-- новый файл
		end
	end
end

-- Функция запуска стартового экрана
function M.start()
  -- Создаём новый буфер
  vim.cmd("enew")
  local buf = vim.api.nvim_get_current_buf()
	-- local buf = vim.api.nvim_create_buf(false, true)

  -- Настраиваем его как "специальный"
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = true
  vim.bo[buf].filetype = "startscreen"
  vim.bo[buf].buflisted = false
  vim.bo[buf].textwidth = 0

	-- Заполняем массив сессий
	local dir_sessions = {}
	-- local file = io.open(vim.fn.expand("~/.config/nvim"..config.session_name), "r")
	local file = io.open(config_dir .. config.session_name, "r")
	if file then
		for line in file:lines() do
			table.insert(dir_sessions, line)
		end
		file:close()
	else
		-- table.insert(dir_sessions, "Error: cannot open the file " .. config.session_name)
		table.insert(dir_sessions, "Error: cannot open the file")
		table.insert(dir_sessions,  config_dir .. config.session_name)
	end

	-- Функция для проверки, принадлежит ли файл какому-либо проекту из sessions
	local function is_file_in_sessions(file_path)
		if config.add_filter then
			-- это служебное окно
			if string.find(file_path, 'NetrwTree', 1, true) then
				return true
			end
			-- это запускалось для gopass
			if string.find(file_path, 'gopass-edit', 1, true) then
				return true
			end
			for _, dir in ipairs(dir_sessions) do
				-- убираем коментарий
				local n = dir:find("--", 1, true)		-- есть комментарий для этой сессии
				local sdir
				if n then
					sdir = (string.sub(dir, 3, n-1):gsub("%s+$", ""))
				else
					sdir = (string.sub(dir, 3):gsub("%s+$", ""))
				end

				-- Проверяем, содержится ли короткий путь файла в путях сессий
				if string.find(file_path, sdir, 1, true) then
					return true
				end
			end
		end
		return false
	end


  local lines = {}

  --  Заголовок
  table.insert(lines, config.title)
  table.insert(lines, "")

  --  Новая сессия
  table.insert(lines, "[n] New file")
  table.insert(lines, "")

  -- 1. Последние открытые файлы кроме сессий

	-- local added_count = 0
	--  local oldfiles = vim.v.oldfiles or {}
	--  for i = 1, #oldfiles do
	-- 	if added_count >= config.count_recent then
	--      break
	--    end
	--
	-- 	local sf = file_shorten_path(oldfiles[i])
	-- 	if not is_file_in_sessions(sf) and ifFileExist(oldfiles[i]) then
	-- 		table.insert(lines, sf)
	-- 		added_count = added_count + 1
	-- 	end
	--  end

	local added_count = 0
	for _, f in ipairs(vim.v.oldfiles or {}) do
		if added_count >= config.count_recent then
      break
    end

		local sf = file_shorten_path(f)
		if not is_file_in_sessions(sf) and ifFileExist(f) then
			table.insert(lines, sf)
	 		added_count = added_count + 1
		end
	end
  table.insert(lines, "")
	added_count = added_count + 1

	-- 2. Добавление сессий в lines
  for _, dir in ipairs(dir_sessions) do
    table.insert(lines, string.format(": %s", dir))
		added_count = added_count + 1
  end
  table.insert(lines, "")

  -- 3. Закреплённые
  for _, pin in ipairs(config.pinned) do
    table.insert(lines, string.format("[%s] %s", pin[1], pin[2]))
  end
  table.insert(lines, "")
  table.insert(lines, config.footer)

	-- Добавляем строки ---
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

	-- устанавливаем hl
	vim.api.nvim_set_hl(0, "HlDashPath", {
		fg = "#ada085",      -- GUI цвет
		ctermfg = 180,       -- Терминальный цвет
		default = true,   -- наследовать отсутствующие атрибуты
	})

	-- устанавливаем hl для сессий
	vim.api.nvim_set_hl(0, "HlDashSess", {
		fg = config.color_sess,
		ctermfg = 180,
		default = true,
	})

	vim.api.nvim_set_hl(0, "HlDashTitle", {
		fg = config.color_title,
		ctermfg = 180,
		bold = true,
		default = true,
	})

	vim.api.nvim_set_hl(0, "HlDashFooter", {
		fg = config.color_footer,
		ctermfg = 180,
		default = true,
	})

	-- Создаем namespace для хайлайтов
  local ns = vim.api.nvim_create_namespace("start_dashboard")
	-- Очищаем старые хайлайты в этом namespace
  -- vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

	-- Проходим по всем строкам
	for i, line in ipairs(lines) do
		-- Ищем последний слэш в пути (для выделения имени файла)
		local last_slash_pos = line:find("/[^/]*$")

		if last_slash_pos then
			-- Выделяем путь ДО имени файла (от начала до последнего слэша)
			vim.api.nvim_buf_set_extmark(
				buf,           -- номер буфера
				ns,				     -- namespace
				i - 1,         -- строка (0-based)
				0,             -- колонка начала
				{
					end_row = i - 1,       -- конечная строка
					end_col = last_slash_pos, -- конечная колонка
					hl_group = "HlDashPath", -- группа хайлайта
					hl_eol = false,        -- не подсвечивать до конца строки
				})

			-- выделить первый символ у сессии
			if #config.color_sess > 0 and string.sub(line, 1, 1) == ":" then
				vim.api.nvim_buf_set_extmark(buf,	ns,	i - 1, 0,	{
						end_row = i - 1,
						end_col = 1,
						hl_group = "HlDashSess",
						hl_eol = false,
					})

					-- подсвечиваем коментарии
					local n = line:find("--", 1, true)		-- есть комментарий для этой сессии
					if n then
						vim.api.nvim_buf_set_extmark(buf,	ns,	i - 1, n - 1,	{
								end_row = i - 1,
								end_col = #line,
								hl_group = "HlDashPath",
								hl_eol = false,
							})
					end
			end
		end
	end

	-- выделяем первую строку
	vim.api.nvim_buf_set_extmark(buf, ns, 0, 0, {
			end_row = 0,
			end_col = #config.title,
			hl_group = "HlDashTitle",
			hl_eol = false,
		})

	-- выделяем последнею строку
	local last_line = vim.api.nvim_buf_line_count(buf) - 1
	vim.api.nvim_buf_set_extmark(buf, ns, last_line, 0, {
			end_row = last_line,
			end_col = #config.footer,
			hl_group = "HlDashFooter",
			hl_eol = false,
		})

  vim.bo[buf].modifiable = false

  -- Привязка клавиш
  local opts = { noremap = true, silent = true, buffer = buf }
  vim.keymap.set("n", "n", vim.cmd.enew, opts)

  -- recent files
  -- for i = 1, math.min(10, #oldfiles) do
  --   vim.keymap.set("n", tostring(i), function()
  --     vim.cmd("edit " .. oldfiles[i])
  --   end, opts)
  -- end

  -- pinned
  for _, pin in ipairs(config.pinned) do
    vim.keymap.set("n", pin[1], function() edit(pin[2]) end, opts)
  end

	-- vim.keymap.set("n", "q", "<cmd>qa<CR>", opts)
  vim.keymap.set("n", "q", vim.cmd.qa, opts)
	vim.keymap.set("n", "<CR>", function() load_path() end, opts)
end

function M.setup(options)
	options = options or {}

  config = vim.tbl_deep_extend("force", vim.deepcopy(config), vim.deepcopy(options))

	if config.update_pinned_mode then
		config.pinned = nil
		config.pinned = vim.list_extend(vim.deepcopy(defaults.pinned), options.pinned or {})
	end

	-- if options.pinned then
	-- 	config.pinned = nil
	-- 	if config.update_pinned_mode then
	-- 		config.pinned = vim.list_extend(vim.deepcopy(defaults.pinned), options.pinned)
	-- 	else
	-- 		config.pinned = options.pinned
	-- 	end
	-- else
	-- 	config.pinned = vim.deepcopy(defaults.pinned)
	-- end

	-- config = vim.tbl_deep_extend("force", config, options or {})
	-- валидаця
	if config.count_recent < 10 then
		config.count_recent = 10
		vim.notify("count_recent не может быть меньше 10", vim.log.levels.WARN)
	end
end

function M.enable_autostart()
	local group = vim.api.nvim_create_augroup("malpha.nvim", { clear = true })

	vim.api.nvim_create_autocmd("VimEnter", {
		group = group,
		callback = function()
			-- Запускаем только если:
			-- - Нет аргументов командной строки
			-- - Не восстанавливается сессия
			if vim.fn.argc() == 0 and vim.v.this_session == "" then
					M.start()
			end
		end,
		once = true, -- старт-скрин только один раз
	})
end

-- для настройки
-- vim.keymap.set('n', '<F9>', function() M.open() end, {})
return M

