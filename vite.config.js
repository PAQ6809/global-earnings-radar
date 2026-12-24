import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  // 用絕對路徑：直接開 /company/NVDA 這類深層網址時，./assets 會被解析成 /company/assets 而載不到
  base: '/',
  build: {
    rollupOptions: {
      output: {
        // 把不常變動的第三方套件拆成獨立 chunk，部署更新時瀏覽器可沿用快取
        manualChunks: {
          react: ['react', 'react-dom', 'react-router-dom']
        }
      }
    }
  }
})
