import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// 环境变量不带 VITE_ 前缀（仓库约定）：构建期把进程环境映射进 import.meta.env，
// quanttide-auth 的 DEFAULT_BASE_URL 从这里取；未注入时正式构建回生产入口。
function injectEnv() {
  return {
    name: 'inject-env',
    config() {
      return {
        define: {
          'import.meta.env.QTCLOUD_AUTH_BASE_URL': JSON.stringify(
            process.env.QTCLOUD_AUTH_BASE_URL ?? '',
          ),
        },
      }
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), injectEnv()],
})
