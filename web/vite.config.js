import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// dev 与 preview 共用同一套后端代理：部署脚本默认以 vite preview 提供构建产物，
// 若只配 server，preview 下 /api 与 /uploads 会 404
const proxy = {
  '/api': {
    target: 'http://localhost:8080',
    changeOrigin: true
  },
  '/uploads': {
    target: 'http://localhost:8080',
    changeOrigin: true
  }
}

export default defineConfig({
  plugins: [vue()],
  server: {
    port: 5173,
    proxy
  },
  preview: {
    port: 4173,
    proxy
  }
})
