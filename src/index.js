export function summarizeOrders(orders) {
  const total = orders.reduce((sum, order) => sum + order.total, 0);
  const pending = orders.filter((order) => order.status === "pending").length;

  return {
    count: orders.length,
    pending,
    total: Number(total.toFixed(2)),
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const summary = summarizeOrders([
    { id: "A100", status: "complete", total: 42.5 },
    { id: "A101", status: "pending", total: 18.25 },
    { id: "A102", status: "complete", total: 9.99 },
  ]);

  console.log(JSON.stringify(summary, null, 2));
}
