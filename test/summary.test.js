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

const emptyResult = summarizeOrders([]);

assert.deepEqual(emptyResult, {
  count: 0,
  pending: 0,
  total: 0,
  average: 0,
});

const roundedResult = summarizeOrders([
  { id: "A200", status: "complete", total: 10 },
  { id: "A201", status: "complete", total: 10 },
  { id: "A202", status: "complete", total: 10 },
]);

assert.equal(roundedResult.average, 10);

const roundingResult = summarizeOrders([
  { id: "A300", status: "complete", total: 10 },
  { id: "A301", status: "complete", total: 10 },
  { id: "A302", status: "complete", total: 11 },
]);

assert.equal(roundingResult.average, 10.33);

console.log("summary.test.js passed");
