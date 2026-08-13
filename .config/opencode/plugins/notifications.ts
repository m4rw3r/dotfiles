import type { PluginInput, Hooks } from "@opencode-ai/plugin";
import type { Event, OpencodeClient } from "@opencode-ai/sdk";
import type {
  EventPermissionAsked,
  EventPermissionReplied,
  EventQuestionAsked,
  EventQuestionRejected,
  EventQuestionReplied,
} from "@opencode-ai/sdk/v2";

import process from "node:process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import crypto from "node:crypto";

interface Context {
  bunShell: PluginInput["$"],
  projectName: string;
  projectPath: string,
  client: OpencodeClient,
  questionNotifications: Map<string, RequestNotification>,
  permissionNotifications: Map<string, RequestNotification>,
  throttledUntil: number,
}

interface Info {
  title?: string,
  body: string,
}

interface RequestNotification {
  sessionID: string,
}

type SendNotification = (ctx: Context, info: Info) => Promise<void>;

let sendNotificationImpl: SendNotification = bellNotification;
let notifySendCommand: string | null | undefined = undefined;

if (process.env.OPENCODE_NOTIFY?.toLowerCase() === "false") {
  sendNotificationImpl = async () => {};
}
else if (process.env.TERM?.includes("kitty")) {
  sendNotificationImpl = kittyNotification;
}
else if (process.platform === "linux" && os.release().includes("microsoft")) {
  sendNotificationImpl = wslNotification;
}
else if (process.platform === "linux" && (notifySendCommand = (Bun.which("notify-send-focus") ?? Bun.which("notify-send")))) {
  sendNotificationImpl = linuxNotification;
}
else if (process.platform === "darwin") {
  sendNotificationImpl = macosNotification;
}

async function bellNotification(): Promise<void> {
  await Bun.write(Bun.stdout, "\x07");
}

const NOTIFICATION_GROUP = "OpenCode";
const NOTIFICATION_GROUP_PREFIX = "x-quickshell-group:";
const MAX_NOTIFICATION_GROUP_LABEL_LENGTH = 255;
const THROTTLE_MS = 5000;

async function sendNotification(ctx: Context, info: Info, throttle = true): Promise<void> {
  const now = Date.now();

  if (throttle && now < ctx.throttledUntil) {
    return;
  }

  if (throttle) {
    ctx.throttledUntil = now + THROTTLE_MS;
  }

  await sendNotificationImpl(ctx, info);
}

function notificationGroupLabel(value: string): string {
  const label = value.slice(0, MAX_NOTIFICATION_GROUP_LABEL_LENGTH);
  return /[\uD800-\uDBFF]$/.test(label) ? label.slice(0, -1) : label;
}

function notificationGroup(ctx: Context): string {
  let canonicalProjectPath = path.resolve(ctx.projectPath);

  try {
    canonicalProjectPath = fs.realpathSync.native(canonicalProjectPath);
  } catch {}

  const projectId = crypto.createHash("sha256").update(canonicalProjectPath).digest("hex");
  const projectName = path.basename(canonicalProjectPath) || ctx.projectName;

  return `${NOTIFICATION_GROUP_PREFIX}${JSON.stringify({
    version: 1,
    key: `oc:${projectId}`,
    label: notificationGroupLabel(`OC - ${projectName}`),
  })}`;
}

/**
 * Sends a desktop notification for the Kitty Terminal.
 *
 * @see https://sw.kovidgoyal.net/kitty/desktop-notifications/
 */
async function kittyNotification(ctx: Context, info: Info): Promise<void> {
  const identifier = crypto.randomUUID();
  const title = info.title ?? ctx.projectName;
  const category = Buffer.from(notificationGroup(ctx), "utf8").toString("base64");
  // a=focus is default
  const props = `i=${identifier}:o=unfocused:t=${category}`
  const titleEscape = `\x1b]99;${props}:d=0:p=title;${title}\x1b\\`;
  const bodyEscape = `\x1b]99;${props}:d=1:p=body;${info.body}\x1b\\`;

  await Bun.write(Bun.stdout, titleEscape + bodyEscape);
}

async function linuxNotification(ctx: Context, info: Info): Promise<void> {
  if (!notifySendCommand) {
    return bellNotification();
  }

  const title = info.title ?? ctx.projectName;

  Bun.spawn({
    cmd: [
      notifySendCommand,
      ...(notifySendCommand.includes("notify-send-focus") ? [
        "--pid",
        `${process.pid}`,
      ] : []),
      "--app-name",
      NOTIFICATION_GROUP,
      "--category",
      notificationGroup(ctx),
      "--icon",
      "utilities-terminal",
      title,
      info.body,
    ],
    stdin: "ignore",
    stdout: "ignore",
    stderr: "ignore",
  });
}

/**
 * Uses an exe calling PowerShell from inside WSL2. Has similar drawbacks
 * as the AppleScript solution; no clicking on notification, and no indication
 * of which window/tab is the source.
 *
 * @see https://github.com/stuartleeks/wsl-notify-send
 */
async function wslNotification(ctx: Context, info: Info): Promise<void> {
  const title = info.title ?? ctx.projectName;

  try {
    // console.error(`~/.config/opencode/wsl-notify-send.exe --appId "OpenCode" --category ${info.title ?? ctx.title} ${info.body}`);
    // --icon does not seem to work
    await ctx.bunShell`~/.config/opencode/wsl-notify-send.exe --appId "${NOTIFICATION_GROUP}" --category '${title}' '${info.body}'`.quiet();
  }
  catch (e) {
    console.error("Failed to run wsl-notify-send.exe", e);
  }
}

/**
 * Uses AppleScript to trigger a notification, the biggest drawbacks here is
 * that you cannot click the notification or figure out which window/tab it
 * belongs to.
 *
 * Mainly used as a fallback in case we are not using Kitty.
 */
async function macosNotification(ctx: Context, info: Info): Promise<void> {
  // Also send bell to make it easier to find
  bellNotification();

  try {
    const title = (info.title ?? ctx.projectName).replace(/'/g, `"'"`);
    const body = info.body.replace(/'/g, `"'"`);

    await ctx.bunShell`osascript -e 'display notification "${body}" with title "${title}"'`.quiet()
  }
  catch (e) {
    console.error("Failed to run osascript", e);
  }
}

function clearSessionRequests(ctx: Context, sessionID: string): void {
  for (const notifications of [ctx.questionNotifications, ctx.permissionNotifications]) {
    for (const [requestID, notification] of notifications) {
      if (notification.sessionID === sessionID) {
        notifications.delete(requestID);
      }
    }
  }
}

async function notifyRequest(
  ctx: Context,
  notifications: Map<string, RequestNotification>,
  request: { id: string, sessionID: string },
  body: string,
): Promise<void> {
  if (notifications.has(request.id)) {
    return;
  }

  const notification = { sessionID: request.sessionID };

  notifications.set(request.id, notification);

  try {
    const session = await ctx.client.session.get({ path: { id: request.sessionID } });

    if (notifications.get(request.id) !== notification) {
      return;
    }

    await sendNotification(ctx, { body, title: session.data?.title }, false);
  } catch (error) {
    if (notifications.get(request.id) === notification) {
      notifications.delete(request.id);
    }

    console.error("Failed to send request notification", error);
  }
}

type NotificationEvent =
  | Event
  | EventPermissionAsked
  | EventPermissionReplied
  | EventQuestionAsked
  | EventQuestionReplied
  | EventQuestionRejected;

async function onEvent(ctx: Context, event: NotificationEvent): Promise<void> {
  let session;

  switch (event.type) {
    case "session.idle":
      session = await ctx.client.session.get({ path: { id: event.properties.sessionID } });

      if (session.data?.parentID) {
        // Subagent
        return;
      }

      await sendNotification(ctx, {
        body: "Done",
        title: session.data?.title
      });

      break;
    case "session.error":
      if (event.properties.error?.name === "MessageAbortedError") {
        if (event.properties.sessionID) {
          clearSessionRequests(ctx, event.properties.sessionID);
        }

        return;
      }

      if (event.properties.sessionID) {
        session = await ctx.client.session.get({ path: { id: event.properties.sessionID } });
      }

      await sendNotification(ctx, {
        body: "Error",
        title: session?.data?.title,
      });

      break;
    case "session.deleted":
      clearSessionRequests(ctx, event.properties.info.id);
      break;
    case "question.asked":
      await notifyRequest(ctx, ctx.questionNotifications, event.properties, "Input required");
      break;
    case "question.replied":
    case "question.rejected":
      ctx.questionNotifications.delete(event.properties.requestID);
      break;
    case "permission.asked":
      await notifyRequest(
        ctx,
        ctx.permissionNotifications,
        event.properties,
        `Permission required: ${event.properties.permission}`,
      );
      break;
    case "permission.replied":
      ctx.permissionNotifications.delete(
        "requestID" in event.properties ? event.properties.requestID : event.properties.permissionID,
      );
  }
}

export async function NotificationPlugin({ project, client, $, directory, worktree }: PluginInput): Promise<Hooks> {
  const projectName = path.basename(directory);
  const context = {
    projectName,
    bunShell: $,
    client,
    projectPath: directory,
    questionNotifications: new Map<string, RequestNotification>(),
    permissionNotifications: new Map<string, RequestNotification>(),
    throttledUntil: 0,
  };

  return {
    event: ({ event }) => onEvent(context, event),
    dispose: async () => {
      context.questionNotifications.clear();
      context.permissionNotifications.clear();
    },
  };
}
