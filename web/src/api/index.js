import axios from 'axios'
import { ElMessage } from 'element-plus'
import { useUserStore } from '../store/user'

const api = axios.create({
  baseURL: '/api',
  timeout: 10000
})

api.interceptors.request.use(
  (config) => {
    const userStore = useUserStore()
    if (userStore.token) {
      config.headers.Authorization = 'Bearer ' + userStore.token
    }
    return config
  },
  (error) => Promise.reject(error)
)

api.interceptors.response.use(
  (response) => {
    // blob / arraybuffer 响应（如文件下载）直接放行，不解析统一响应体
    if (response.config.responseType === 'blob' || response.config.responseType === 'arraybuffer') {
      return response
    }
    const data = response.data
    if (data.code !== 0) {
      ElMessage.error(data.msg || '请求失败')
      return Promise.reject(new Error(data.msg || '请求失败'))
    }
    return data.data
  },
  (error) => {
    const responseType = error.config?.responseType
    const dataMsg = error.response?.data?.msg
    let msg
    if (responseType === 'blob' || responseType === 'arraybuffer') {
      msg = dataMsg || error.message || '下载失败'
    } else if (dataMsg) {
      msg = dataMsg
    } else if (!error.response) {
      msg = '网络异常，请检查网络后重试'
    } else {
      msg = error.message || '请求失败'
    }
    if (error.response?.status === 401) {
      const userStore = useUserStore()
      userStore.logout()
      // 页面即将整页跳转，消息框会被刷新清掉，暂存到 sessionStorage 由登录页展示
      try {
        sessionStorage.setItem('blind_box_flash', msg)
      } catch (e) {
        // 忽略隐私模式等存储异常
      }
      if (window.location.pathname !== '/login') {
        window.location.href = '/login'
      }
      return Promise.reject(error)
    }
    // silent：调用方自行处理错误提示（如订单已创建但支付失败）
    if (!error.config?.silent) {
      ElMessage.error(msg)
    }
    return Promise.reject(error)
  }
)

export default api
