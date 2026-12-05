/**
 * 估算某档位最多可出多少盒：
 * 每盒需要 dishCount 道不同的菜；单道菜每盒最多用 1 次、总用量不超过库存。
 * 通过二分答案 + 容量校验计算最大值。
 */
export function availableBoxes(dishes, dishCount) {
  const count = Number(dishCount) || 1
  const stocks = (dishes || [])
    .map(d => Number(d.stock))
    .filter(s => s > 0)
  if (stocks.length < count) return 0
  let lo = 0
  let hi = Math.floor(stocks.reduce((sum, s) => sum + s, 0) / count)
  while (lo < hi) {
    const mid = Math.ceil((lo + hi) / 2)
    const capacity = stocks.reduce((sum, s) => sum + Math.min(s, mid), 0)
    if (capacity >= mid * count) {
      lo = mid
    } else {
      hi = mid - 1
    }
  }
  return lo
}
