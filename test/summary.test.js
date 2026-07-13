import assert from "node:assert/strict";

import { summarizeOrders } from "../src/index.js";

const result = summarizeOrders([
  { id: "A100", status: "complete", total: 10 },
  { id: "A101", status: "pending", total: 5.5 },
]);

assert.deepEqual(result, {
  count: 2,
  pending: 1,
  total: 15.5,
  average: 7.75,
});

const empty = summarizeOrders([]);
assert.deepEqual(empty, {
  count: 0,
  pending: 0,
  total: 0,
  average: 0,
});

assert.equal(
  summarizeOrders([
    { id: "B1", status: "complete", total: 10 },
    { id: "B2", status: "complete", total: 10 },
    { id: "B3", status: "complete", total: 10 },
  ]).average,
  10,
);

assert.equal(
  summarizeOrders([
    { id: "C1", status: "complete", total: 1 },
    { id: "C2", status: "complete", total: 1 },
    { id: "C3", status: "complete", total: 1 },
  ]).average,
  1,
);

assert.equal(
  summarizeOrders([
    { id: "G1", status: "complete", total: 10 },
    { id: "G2", status: "complete", total: 10 },
    { id: "G3", status: "complete", total: 11 },
  ]).average,
  10.33,
);

console.log("summary.test.js passed");
