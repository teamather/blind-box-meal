import { createRouter, createWebHistory } from 'vue-router'
import { useUserStore } from '../store/user'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('../views/LoginView.vue')
  },
  {
    path: '/',
    name: 'Home',
    component: () => import('../views/HomeView.vue'),
    meta: { customer: true }
  },
  {
    path: '/order/create',
    name: 'OrderCreate',
    component: () => import('../views/OrderCreateView.vue'),
    meta: { customer: true }
  },
  {
    path: '/reveal',
    name: 'Reveal',
    component: () => import('../views/RevealView.vue'),
    meta: { customer: true }
  },
  {
    path: '/orders',
    name: 'Orders',
    component: () => import('../views/OrdersView.vue'),
    meta: { customer: true }
  },
  {
    path: '/review',
    name: 'Review',
    component: () => import('../views/ReviewView.vue'),
    meta: { customer: true }
  },
  {
    // 商家端经典后台布局：Layout 提供侧边栏菜单 + 顶栏（店铺名 / 退出登录）
    path: '/merchant',
    component: () => import('../views/merchant/Layout.vue'),
    redirect: '/merchant/orders',
    meta: { merchant: true },
    children: [
      {
        path: 'orders',
        name: 'MerchantOrders',
        component: () => import('../views/merchant/OrdersView.vue'),
        meta: { merchant: true }
      },
      {
        path: 'dishes',
        name: 'MerchantDishes',
        component: () => import('../views/merchant/DishesView.vue'),
        meta: { merchant: true }
      },
      {
        path: 'tiers',
        name: 'MerchantTiers',
        component: () => import('../views/merchant/TiersView.vue'),
        meta: { merchant: true }
      },
      {
        path: 'stats',
        name: 'MerchantStats',
        component: () => import('../views/merchant/StatsView.vue'),
        meta: { merchant: true }
      }
    ]
  },
  {
    // 管理员后台：创建并管理各类角色
    path: '/admin',
    component: () => import('../views/admin/Layout.vue'),
    redirect: '/admin/users',
    meta: { admin: true },
    children: [
      {
        path: 'users',
        name: 'AdminUsers',
        component: () => import('../views/admin/UsersView.vue'),
        meta: { admin: true }
      },
      {
        path: 'orders',
        name: 'AdminOrders',
        component: () => import('../views/admin/OpsView.vue'),
        meta: { admin: true }
      }
    ]
  },
  {
    // 未知地址兜底，避免白屏
    path: '/:pathMatch(.*)*',
    redirect: '/'
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

// 各角色登录后的默认首页
function homeOf(store) {
  if (store.isAdmin) return '/admin/users'
  if (store.isMerchant) return '/merchant/orders'
  return '/'
}

router.beforeEach((to, from, next) => {
  const userStore = useUserStore()
  if (to.path === '/login') {
    if (userStore.isLoggedIn) {
      next(homeOf(userStore))
    } else {
      next()
    }
    return
  }

  if (!userStore.isLoggedIn) {
    next('/login')
    return
  }

  if (to.meta.customer && !userStore.isCustomer) {
    next(homeOf(userStore))
    return
  }

  if (to.meta.merchant && !userStore.isMerchant) {
    next(homeOf(userStore))
    return
  }

  if (to.meta.admin && !userStore.isAdmin) {
    next(homeOf(userStore))
    return
  }

  next()
})

export default router
