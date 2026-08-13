import assert from "node:assert/strict";
import { test } from "node:test";

const spawnedNotifications = [];

process.env.TERM = "xterm-256color";
delete process.env.OPENCODE_NOTIFY;
globalThis.Bun = {
  spawn: ({ cmd }) => spawnedNotifications.push(cmd),
  stdout: {},
  which: (command) => command === "notify-send-focus" ? "/test/notify-send-focus" : null,
  write: async () => 0,
};

const { NotificationPlugin } = await import("./notifications.ts");

function questionAsked(id, sessionID = "session") {
  return {
    type: "question.asked",
    properties: { id, sessionID, questions: [] },
  };
}

function questionReplied(requestID, sessionID = "session") {
  return {
    type: "question.replied",
    properties: { requestID, sessionID, answers: [] },
  };
}

function questionRejected(requestID, sessionID = "session") {
  return {
    type: "question.rejected",
    properties: { requestID, sessionID },
  };
}

function permissionAsked(id, sessionID = "session", permission = id) {
  return {
    type: "permission.asked",
    properties: {
      id,
      sessionID,
      permission,
      patterns: [],
      metadata: {},
      always: [],
    },
  };
}

function permissionReplied(requestID, sessionID = "session") {
  return {
    type: "permission.replied",
    properties: { requestID, sessionID, reply: "once" },
  };
}

async function createPlugin(directory, getSession = async ({ path }) => ({ data: { id: path.id, title: path.id } })) {
  return NotificationPlugin({
    client: { session: { get: getSession } },
    directory,
  });
}

function countNotification(title, body) {
  return spawnedNotifications.filter((command) => command.at(-2) === title && command.at(-1) === body).length;
}

function deferred() {
  let resolve;
  const promise = new Promise((done) => {
    resolve = done;
  });
  return { promise, resolve };
}

test("notifies immediately for question and permission requests", async () => {
  const hooks = await createPlugin("/test/immediate", async () => ({ data: { title: "Immediate" } }));

  await hooks.event({ event: questionAsked("question-immediate") });
  await hooks.event({ event: permissionAsked("permission-immediate") });

  assert.equal(countNotification("Immediate", "Input required"), 1);
  assert.equal(countNotification("Immediate", "Permission required: permission-immediate"), 1);
  await hooks.dispose();
});

test("deduplicates questions until they are replied to or rejected", async () => {
  const hooks = await createPlugin("/test/questions", async () => ({ data: { title: "Questions" } }));
  const asked = questionAsked("question-lifecycle");

  await hooks.event({ event: asked });
  await hooks.event({ event: asked });
  await hooks.event({ event: questionReplied("question-lifecycle") });
  await hooks.event({ event: asked });
  await hooks.event({ event: questionRejected("question-lifecycle") });
  await hooks.event({ event: asked });

  assert.equal(countNotification("Questions", "Input required"), 3);
  await hooks.dispose();
});

test("deduplicates permissions until they are replied to", async () => {
  const hooks = await createPlugin("/test/permissions", async () => ({ data: { title: "Permissions" } }));
  const asked = permissionAsked("permission-lifecycle");

  await hooks.event({ event: asked });
  await hooks.event({ event: asked });
  await hooks.event({ event: permissionReplied("permission-lifecycle") });
  await hooks.event({ event: asked });

  assert.equal(countNotification("Permissions", "Permission required: permission-lifecycle"), 2);
  await hooks.dispose();
});

test("suppresses a request answered while its session lookup is in flight", async () => {
  const lookupStarted = deferred();
  const session = deferred();
  const hooks = await createPlugin("/test/in-flight-reply", () => {
    lookupStarted.resolve();
    return session.promise;
  });

  const notification = hooks.event({ event: permissionAsked("in-flight-reply") });
  await lookupStarted.promise;
  await hooks.event({ event: permissionReplied("in-flight-reply") });
  session.resolve({ data: { title: "In-flight reply" } });
  await notification;

  assert.equal(countNotification("In-flight reply", "Permission required: in-flight-reply"), 0);
  await hooks.dispose();
});

test("retries request notifications after a failed session lookup", async () => {
  let attempts = 0;
  const hooks = await createPlugin("/test/retry", async () => {
    attempts++;
    if (attempts === 1) throw new Error("transient failure");
    return { data: { title: "Retry" } };
  });
  const asked = questionAsked("retry");
  const originalConsoleError = console.error;
  console.error = () => {};

  try {
    await hooks.event({ event: asked });
    await hooks.event({ event: asked });
  } finally {
    console.error = originalConsoleError;
  }

  assert.equal(attempts, 2);
  assert.equal(countNotification("Retry", "Input required"), 1);
  await hooks.dispose();
});

test("suppresses an in-flight request notification when disposed", async () => {
  const lookupStarted = deferred();
  const session = deferred();
  const hooks = await createPlugin("/test/dispose", () => {
    lookupStarted.resolve();
    return session.promise;
  });

  const notification = hooks.event({ event: questionAsked("dispose") });
  await lookupStarted.promise;
  await hooks.dispose();
  session.resolve({ data: { title: "Disposed" } });
  await notification;

  assert.equal(countNotification("Disposed", "Input required"), 0);
});

test("keeps requests deduplicated when their session becomes idle", async () => {
  const hooks = await createPlugin("/test/idle", async ({ path }) => ({
    data: {
      id: path.id,
      parentID: path.id === "session-idle" ? "parent" : undefined,
      title: "Idle",
    },
  }));
  const asked = permissionAsked("idle", "session-idle");

  await hooks.event({ event: asked });
  await hooks.event({ event: { type: "session.idle", properties: { sessionID: "session-idle" } } });
  await hooks.event({ event: asked });

  assert.equal(countNotification("Idle", "Permission required: idle"), 1);
  await hooks.dispose();
});

test("clears request state when its session is deleted", async () => {
  const hooks = await createPlugin("/test/deleted", async () => ({ data: { title: "Deleted" } }));
  const asked = questionAsked("deleted", "session-deleted");

  await hooks.event({ event: asked });
  await hooks.event({ event: { type: "session.deleted", properties: { info: { id: "session-deleted" } } } });
  await hooks.event({ event: asked });

  assert.equal(countNotification("Deleted", "Input required"), 2);
  await hooks.dispose();
});

test("delivers request notifications despite the generic throttle", async () => {
  const hooks = await createPlugin("/test/throttle", async ({ path }) => ({
    data: { id: path.id, title: "Throttle" },
  }));

  await hooks.event({ event: { type: "session.idle", properties: { sessionID: "session-done" } } });
  await hooks.event({ event: questionAsked("question-throttle") });
  await hooks.event({ event: permissionAsked("permission-throttle") });

  assert.equal(countNotification("Throttle", "Done"), 1);
  assert.equal(countNotification("Throttle", "Input required"), 1);
  assert.equal(countNotification("Throttle", "Permission required: permission-throttle"), 1);
  await hooks.dispose();
});
