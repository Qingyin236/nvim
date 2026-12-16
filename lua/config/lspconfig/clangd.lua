local lsp_common = require('config.lspconfig.init')
local project = require('config.project')

local home = vim.fs.normalize(vim.uv.os_homedir() or vim.fn.expand('~'))

-- 收紧 --query-driver 至本机已验证存在的工具链路径模式，替代过宽的 **
-- 如后续新增其他交叉工具链（例如 ESP32/S3 的 xtensa-esp-elf），可在此列表补充
local query_drivers = {
  -- 主机 GCC / G++（已验证：/usr/bin/gcc, /usr/bin/g++, /usr/bin/cc, /usr/bin/c++）
  '/usr/bin/gcc',
  '/usr/bin/g++',
  '/usr/bin/cc',
  '/usr/bin/c++',
  '/usr/bin/gcc-*',
  '/usr/bin/g++-*',
  -- ARM 裸机交叉编译（已验证：/usr/bin/arm-none-eabi-gcc, /usr/bin/arm-none-eabi-g++）
  '/usr/bin/arm-none-eabi-gcc',
  '/usr/bin/arm-none-eabi-g++',
  -- 嵌入式 Linux ARM 交叉编译（已从 EdgeWatchGateway / LinuxSmartTerminal 编译数据库验证）
  '/usr/local/arm/*/bin/arm-*linux-gnueabihf-gcc',
  '/usr/local/arm/*/bin/arm-*linux-gnueabihf-g++',
  -- ESP32-P4 RISC-V 交叉编译（已从 ESP-IDF v5.5.4 + ~/.espressif/tools/riscv32-esp-elf 验证）
  home .. '/.espressif/tools/riscv32-esp-elf/*/riscv32-esp-elf/bin/riscv32-esp-elf-gcc',
  home .. '/.espressif/tools/riscv32-esp-elf/*/riscv32-esp-elf/bin/riscv32-esp-elf-g++',
}

local base_on_attach = vim.lsp.config.clangd and vim.lsp.config.clangd.on_attach

vim.lsp.config('clangd', {
  capabilities = lsp_common.capabilities,
  on_attach = function(client, bufnr)
    if type(base_on_attach) == 'function' then
      base_on_attach(client, bufnr)
    end
    vim.keymap.set('n', '<leader>ch', '<cmd>LspClangdSwitchSourceHeader<CR>', {
      buffer = bufnr,
      silent = true,
      desc = 'Clangd: Switch Header / Source',
    })
  end,
  cmd = {
    'clangd',
    '--background-index',
    '--clang-tidy',
    '--header-insertion=iwyu',
    '--completion-style=detailed',
    '--fallback-style=llvm',
    '--query-driver=' .. table.concat(query_drivers, ','),
  },
  root_dir = function(bufnr, on_dir)
    local root = project.clangd_root_dir(bufnr)
    if root then
      on_dir(root)
    end
  end,
  -- 仅在无真实编译数据库时（如独立单文件练习）应用 C23 / C++23 回退标准，
  -- 避免有 compile_commands.json 的混合 C/C++ 项目在未匹配头文件上误用单一语言标准
  before_init = function(init_params, config)
    if config.root_dir and project.has_compilation_database(config.root_dir) then
      return
    end
    local ft = vim.bo.filetype
    local fallback = nil
    if ft == 'c' then
      fallback = { '-std=c23' }
    elseif ft == 'cpp' or ft == 'cc' or ft == 'cxx' then
      fallback = { '-std=c++23' }
    end
    if fallback then
      init_params.initializationOptions = vim.tbl_deep_extend(
        'force',
        init_params.initializationOptions or {},
        { fallbackFlags = fallback }
      )
      config.init_options = init_params.initializationOptions
    end
  end,
})

vim.lsp.enable('clangd')
